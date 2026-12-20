"""Tests for bin/hc-music (the Music app's backend), without Spotify or PipeWire. Run: python test/test_music.py"""
import importlib.machinery
import importlib.util
import json
import os
import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

SCRIPT = Path(__file__).resolve().parent.parent / "bin" / "hc-music"


def load(env):
    """bin/hc-music as a module, with its folders under a temporary home."""
    with mock.patch.dict(os.environ, env):
        loader = importlib.machinery.SourceFileLoader("hc_music", str(SCRIPT))
        spec = importlib.util.spec_from_loader("hc_music", loader)
        mod = importlib.util.module_from_spec(spec)
        loader.exec_module(mod)
    return mod


class Base(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        self.env = {"HOME": str(self.root), "XDG_CONFIG_HOME": str(self.root / "cfg"), "XDG_STATE_HOME": str(self.root / "state"),
                    "XDG_RUNTIME_DIR": str(self.root / "run")}
        (self.root / "run").mkdir()
        self.m = load(self.env)


class Shapes(Base):
    TRACK = {"uri": "spotify:track:1", "id": "1", "name": "Song", "duration_ms": 61000, "explicit": True, "track_number": 3,
             "artists": [{"name": "A", "uri": "spotify:artist:a"}, {"name": "B", "uri": "spotify:artist:b"}],
             "album": {"name": "Album", "uri": "spotify:album:x", "images": [
                 {"url": "big", "width": 640}, {"url": "mid", "width": 300}, {"url": "small", "width": 64}]}}

    def test_track(self):
        t = self.m.track(self.TRACK, "2026-11-21T19:06:41Z")
        self.assertEqual(t["artist"], "A, B")
        self.assertEqual((t["image"], t["imageBig"]), ("small", "mid"))
        self.assertEqual((t["album"], t["albumUri"], t["added"], t["number"]), ("Album", "spotify:album:x", "2026-11-21T19:06:41Z", 3))
        self.assertTrue(t["explicit"] and t["playable"])

    def test_local_and_missing_tracks(self):
        self.assertIsNone(self.m.track(None))
        self.assertIsNone(self.m.track({"name": "no uri"}))
        self.assertFalse(self.m.track(dict(self.TRACK, is_local=True))["playable"])

    def test_album_track_takes_the_album_it_is_listed_in(self):
        t = dict(self.TRACK)
        del t["album"]
        self.assertEqual(self.m.track(t, album={"name": "Outer", "uri": "spotify:album:o", "images": []})["album"], "Outer")

    def test_image_picks_smallest_big_enough(self):
        imgs = [{"url": "a", "width": 640}, {"url": "b", "width": 300}, {"url": "c", "width": 64}]
        self.assertEqual(self.m.image(imgs, 100), "b")
        self.assertEqual(self.m.image(imgs, 1000), "a")        # nothing that big: the first (biggest)
        self.assertEqual(self.m.image([], 64), "")
        self.assertEqual(self.m.image([{"url": "n"}], 64), "n")  # no sizes given

    def test_cards(self):
        p = self.m.playlist_card({"uri": "spotify:playlist:p", "name": "Mix", "owner": {"display_name": "Me", "id": "me1"},
                                  "items": {"total": 12}, "description": "<b>hi</b>"}, 4)
        self.assertEqual((p["sub"], p["ownerId"], p["total"], p["order"], p["description"]), ("Playlist · Me", "me1", 12, 4, "hi"))
        a = self.m.album_card({"uri": "spotify:album:x", "name": "X", "artists": [{"name": "A", "uri": "u"}], "release_date": "2013-05-17",
                               "album_type": "single"}, "2026-01-01")
        self.assertEqual((a["sub"], a["type"], a["added"]), ("A", "single", "2026-01-01"))

    def test_plain_strips_session(self):
        self.assertEqual(self.m.plain("spotify:playlist:63G4?sessionId=1&mode=enhanced"), "spotify:playlist:63G4")
        self.assertEqual(self.m.uri_id("spotify:playlist:63G4?sessionId=1"), "63G4")
        self.assertEqual(self.m.plain(None), "")


class Settings(Base):
    def test_reads_plucks_config(self):
        (self.root / "cfg" / "pluck").mkdir(parents=True)
        (self.root / "cfg" / "pluck" / "config.toml").write_text('client_id = "abc123"\nport = 9000\n# comment\n')
        c = self.m.read_config()
        self.assertEqual((c["client_id"], c["port"], c["device"]), ("abc123", 9000, "pluck"))

    def test_own_settings_win(self):
        (self.root / "cfg" / "pluck").mkdir(parents=True)
        (self.root / "cfg" / "pluck" / "config.toml").write_text('client_id = "abc123"\n')
        (self.root / "cfg" / "hyprland-config").mkdir(parents=True)
        (self.root / "cfg" / "hyprland-config" / "music.json").write_text(json.dumps({"client_id": "mine", "device": "Desk"}))
        c = self.m.read_config()
        self.assertEqual((c["client_id"], c["device"]), ("mine", "Desk"))

    def test_token_prefers_own_login(self):
        self.assertIsNone(self.m.token_file())
        pluck = self.root / "cfg" / "pluck" / "token.json"
        pluck.parent.mkdir(parents=True)
        pluck.write_text("{}")
        self.assertEqual(self.m.token_file(), str(pluck))
        own = self.root / "cfg" / "hyprland-config" / "music" / "token.json"
        own.parent.mkdir(parents=True)
        own.write_text("{}")
        self.assertEqual(self.m.token_file(), str(own))

    def test_refresh_writes_the_new_token_back(self):
        pluck = self.root / "cfg" / "pluck" / "token.json"
        pluck.parent.mkdir(parents=True)
        pluck.write_text(json.dumps({"client_id": "c", "access_token": "old", "refresh_token": "r1", "expires_at": 0}))
        with mock.patch.object(self.m, "post_form", return_value={"access_token": "new", "refresh_token": "r2", "expires_in": 3600}) as post:
            self.assertEqual(self.m.Spotify().bearer(), "new")
        self.assertEqual(post.call_args[0][1]["refresh_token"], "r1")
        saved = json.loads(pluck.read_text())
        self.assertEqual((saved["access_token"], saved["refresh_token"]), ("new", "r2"))
        self.assertGreater(saved["expires_at"], time.time() + 3000)
        self.assertEqual(oct(pluck.stat().st_mode & 0o777), "0o600")


class Equalizer(Base):
    def test_defaults(self):
        s = self.m.eq_load()
        self.assertEqual((s["on"], s["preset"], s["bands"], s["scope"]), (False, "Flat", [0.0] * 10, "music"))

    def test_presets_have_ten_bands_in_range(self):
        for name, bands in self.m.PRESETS.items():
            self.assertEqual(len(bands), 10, name)
            self.assertTrue(all(-12 <= b <= 12 for b in bands), name)

    def test_change_saves_and_names_the_preset(self):
        with mock.patch.object(self.m, "eq_service_active", return_value=False):
            s = self.m.eq_change(preset="Rock")
            self.assertEqual((s["preset"], s["bands"][0]), ("Rock", 5.0))
            s = self.m.eq_change(bands=[20, -20, 1.24] + [0] * 7)     # clamped, rounded, no preset matches
            self.assertEqual((s["preset"], s["bands"][:3]), ("Custom", [12.0, -12.0, 1.2]))
            s = self.m.eq_change(bands=self.m.PRESETS["Vocal"])
            self.assertEqual(s["preset"], "Vocal")
            s = self.m.eq_change(scope="all")
            self.assertEqual(s["scope"], "all")
            self.assertEqual(self.m.eq_change(scope="nonsense")["scope"], "all")
        self.assertEqual(json.loads((self.root / "state" / "hyprland-config" / "music-eq.json").read_text())["scope"], "all")

    def test_turning_on_starts_the_service(self):
        calls = []
        with mock.patch.object(self.m, "eq_service_active", return_value=False), \
             mock.patch.object(self.m, "systemctl", side_effect=lambda *a: calls.append(a) or True):
            self.assertEqual(self.m.eq_change(on=True)["error"], "")
            self.m.eq_change(on=False)
        self.assertEqual(calls, [("enable", "--now", "hc-music-eq.service"), ("disable", "--now", "hc-music-eq.service")])

    def test_live_change_only_while_on(self):
        with mock.patch.object(self.m, "eq_service_active", return_value=True), \
             mock.patch.object(self.m, "eq_apply_live") as live:
            self.m.eq_change(bands=[1] * 10)
            live.assert_not_called()                                   # saved, but off
            with mock.patch.object(self.m, "systemctl", return_value=True):
                self.m.eq_change(on=True)
            self.m.eq_change(bands=[2] * 10)
            live.assert_called_once()

    def test_preamp_keeps_boosts_from_clipping(self):
        self.assertAlmostEqual(self.m.eq_preamp([0] * 10), 1.0)
        self.assertAlmostEqual(self.m.eq_preamp([-6] * 10), 1.0)
        self.assertAlmostEqual(self.m.eq_preamp([6, 0, 0, 0, 0, 0, 0, 0, 0, 0]), 10 ** (-6 / 20))

    def test_conf_is_a_chain_of_the_ten_bands(self):
        s = dict(self.m.eq_load(), bands=[3, 0, 0, 0, 0, 0, 0, 0, 0, -2.5])
        conf = self.m.eq_conf(s)
        self.assertIn('node.name = "hc_music_eq" media.class = Audio/Sink', conf)
        self.assertIn('name = b0 label = bq_lowshelf control = { "Freq" = 32.0 "Q" = 0.70 "Gain" = 3.00 }', conf)
        self.assertIn('name = b9 label = bq_highshelf control = { "Freq" = 16000.0 "Q" = 0.70 "Gain" = -2.50 }', conf)
        self.assertEqual(conf.count("bq_peaking"), 8)
        self.assertIn('{ output = "pre:Out" input = "b0:In" }', conf)
        self.assertIn('{ output = "b8:Out" input = "b9:In" }', conf)
        self.assertIn('"Mult" = 0.70795', conf)

    def test_music_streams(self):
        self.assertTrue(self.m.is_music({"application.process.binary": "librespot"}))
        self.assertTrue(self.m.is_music({"application.name": "Spotify"}))
        self.assertFalse(self.m.is_music({"application.name": "Firefox", "application.process.binary": "firefox"}))


class Lyrics(Base):
    def test_synced_lines(self):
        hit = {"syncedLyrics": "[00:01.50] First\n[01:02.00] Second\nnot a line\n[02:00.25]", "plainLyrics": "x"}
        with mock.patch.object(self.m.urllib.request, "urlopen", return_value=FakeResponse(hit)):
            got = self.m.lyrics("Song", "A, B", "Album", 200000)
        self.assertTrue(got["synced"])
        self.assertEqual(got["lines"], [{"t": 1500, "text": "First"}, {"t": 62000, "text": "Second"}, {"t": 120250, "text": ""}])

    def test_plain_and_instrumental(self):
        with mock.patch.object(self.m.urllib.request, "urlopen", return_value=FakeResponse({"plainLyrics": "a\nb"})):
            got = self.m.lyrics("Song", "A", "", 0)
        self.assertEqual((got["synced"], [l["text"] for l in got["lines"]]), (False, ["a", "b"]))
        with mock.patch.object(self.m.urllib.request, "urlopen", return_value=FakeResponse({"instrumental": True})):
            self.assertTrue(self.m.lyrics("Song", "A", "", 0)["instrumental"])


class FakeResponse:
    def __init__(self, data):
        self.body = json.dumps(data).encode()

    def read(self, *a):
        return self.body

    def __enter__(self):
        return self

    def __exit__(self, *a):
        return False


if __name__ == "__main__":
    unittest.main()
