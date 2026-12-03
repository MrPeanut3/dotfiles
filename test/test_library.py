"""Tests for bin/hc-library. Run: python test/test_library.py"""
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image

SCRIPT = Path(__file__).resolve().parent.parent / "bin" / "hc-library"


class Library(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        self.walls = self.root / "walls"
        (self.walls / "ASCII").mkdir(parents=True)
        Image.new("RGB", (32, 18), (220, 20, 20)).save(self.walls / "red.png")
        Image.new("RGB", (32, 18), (90, 90, 90)).save(self.walls / "stone.jpg")
        for name, manifest in (("still", {"frames": 1}), ("moving", {"live": "fractal"})):
            pack = self.walls / "ASCII" / (name + ".asciiwall")
            pack.mkdir()
            (pack / "manifest.json").write_text(json.dumps(manifest))
            Image.new("RGB", (32, 18), (20, 60, 230)).save(pack / "preview.png")
            Image.new("RGB", (4, 4)).save(pack / "atlas.png")
        (self.walls / "broken.png").write_text("not a picture")
        self.env = dict(os.environ, HC_WALLPAPER_DIR=str(self.walls), XDG_CONFIG_HOME=str(self.root / "cfg"), XDG_CACHE_HOME=str(self.root / "cache"))

    def run_it(self, *args):
        return subprocess.run([sys.executable, str(SCRIPT), *args], env=self.env, capture_output=True, text=True)

    def items(self):
        return {i["name"]: i for i in json.loads(self.run_it("list").stdout)}

    def test_tags_and_colours(self):
        got = self.items()
        self.assertEqual(sorted(got), ["moving", "red", "still", "stone"])           # packs not looked into, the broken file left out
        self.assertEqual(got["red"]["tags"], ["normal"])
        self.assertEqual(got["still"]["tags"], ["ascii"])
        self.assertEqual(got["moving"]["tags"], ["ascii", "live"])
        self.assertEqual(got["red"]["colours"], ["red"])
        self.assertEqual(got["stone"]["colours"], ["grey"])
        self.assertEqual(got["moving"]["colours"], ["blue"])
        self.assertEqual(self.items()["red"]["colours"], ["red"])                    # from the cache
        self.assertEqual({n: i["kind"] for n, i in got.items()}, {"red": "wallpaper", "stone": "wallpaper", "still": "wallpaper", "moving": "fractal"})

    def test_quick_access_marks(self):
        path = str(self.walls / "red.png")
        self.assertFalse(self.items()["red"]["quick"])
        self.assertEqual(self.run_it("quick", path, "on").returncode, 0)
        self.assertTrue(self.items()["red"]["quick"])
        self.run_it("quick", path, "off")
        self.assertFalse(self.items()["red"]["quick"])
        self.assertEqual(self.run_it("quick", str(self.walls / "gone.png"), "on").returncode, 1)


    def entry(self, path):
        return json.loads((self.root / "cfg" / "hyprland-config" / "wallpapers" / "library.json").read_text())[path]

    def test_settings_are_checked_and_kept_beside_the_picture(self):
        path = str((self.walls / "red.png").resolve())
        before = Path(path).read_bytes()
        self.assertEqual(self.run_it("set", path, "view", '{"mode": "fit", "zoom": 9}').returncode, 0)
        self.assertEqual(self.run_it("set", path, "view", '{"flipH": true}').returncode, 0)
        self.assertEqual(self.entry(path)["view"], {"mode": "fit", "zoom": 4, "flipH": True})       # clamped, merged
        for bad in (("view", '{"mode": "huge"}'), ("view", '{"nope": 1}'), ("ascii", '{"pack": "/etc"}'), ("colours", '{"accent": "red"}'), ("x", "{}")):
            self.assertEqual(self.run_it("set", path, *bad).returncode, 1, bad)
        self.assertEqual(Path(path).read_bytes(), before)

    def test_ascii_version(self):
        path = str((self.walls / "red.png").resolve())
        self.env["XDG_DATA_HOME"] = str(self.root / "data")
        self.run_it("set", path, "ascii", '{"on": true, "cell": "12x24", "style": "ramp", "parallax": 0.3}')
        made = self.run_it("ascii", path)
        self.assertEqual(made.returncode, 0, made.stderr)
        pack = Path(made.stdout.strip())
        m = json.loads((pack / "manifest.json").read_text())
        self.assertEqual((m["cell"], m["parallax"]), ([12, 24], 0.3))
        got = self.items()["red"]
        self.assertEqual((got["tags"], got["thumb"]), (["ascii"], str(pack / "preview.png")))
        self.run_it("set", path, "ascii", '{"gain": 2.5}')                                            # no new conversion
        self.assertEqual(json.loads((pack / "manifest.json").read_text())["gain"], 2.5)
        self.run_it("set", path, "ascii", '{"on": false}')
        self.assertEqual(self.items()["red"]["tags"], ["normal"])

    def test_own_accent_and_base_change_the_palette(self):
        path = str((self.walls / "red.png").resolve())
        palette = SCRIPT.parent / "palette.py"
        run = lambda: json.loads(subprocess.run([sys.executable, str(palette), path], env=self.env, capture_output=True, text=True).stdout)
        plain = run()
        self.run_it("set", path, "colours", '{"accent": "#20c060", "base": "light"}')
        mine = run()
        self.assertNotEqual(plain["accent"], mine["accent"])
        r, g, b = (int(mine["accent"][i:i + 2], 16) for i in (1, 3, 5))
        self.assertGreater(g, r)
        self.assertGreater(int(mine["bg"][1:3], 16), 150)


    def test_saved_gardens_are_listed_as_their_own_kind(self):
        g = self.walls / "Garden" / "rose.garden"
        g.mkdir(parents=True)
        (g / "settings.json").write_text("{}")
        Image.new("RGB", (32, 18), (20, 200, 60)).save(g / "source.png")
        got = self.items()["rose"]
        self.assertEqual((got["kind"], got["tags"], got["colours"]), ("garden", ["live"], ["green"]))
        Image.new("RGB", (32, 18), (220, 20, 20)).save(g / "preview.png")
        self.assertEqual(self.items()["rose"]["thumb"], str(g / "preview.png"))


    def test_videos(self):
        clip = self.walls / "clip.mp4"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", "color=c=0x1030e0:s=64x36:d=2", "-pix_fmt", "yuv420p", str(clip)], check=True)
        (self.walls / "broken.mp4").write_text("not a video")
        got = self.items()
        self.assertNotIn("broken", [n for n in got if got[n]["path"].endswith(".mp4")])
        v = got["clip"]
        self.assertEqual((v["kind"], v["tags"], v["colours"]), ("wallpaper", ["live"], ["blue"]))
        self.assertTrue(v["thumb"].endswith(".jpg"))
        path = v["path"]
        self.run_it("set", path, "play", '{"rate": 9, "mute": false}')
        self.assertEqual(self.entry(path)["play"], {"rate": 3, "mute": False})
        self.run_it("set", path, "ascii", '{"on": true}')
        self.assertEqual(self.items()["clip"]["tags"], ["ascii", "live"])
        self.assertEqual(self.run_it("ascii", path).returncode, 1)
        atlas, count = self.run_it("atlas", "6x12").stdout.split()
        self.assertEqual(Image.open(atlas).size, (int(count) * 12, 24))
        palette = subprocess.run([sys.executable, str(SCRIPT.parent / "palette.py"), path], env=self.env, capture_output=True, text=True)
        self.assertIn("accent", json.loads(palette.stdout))


if __name__ == "__main__":
    unittest.main()
