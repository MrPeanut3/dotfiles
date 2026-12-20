"""bin/hc-garden: settings are cleaned, atlases made, gardens kept in the library. Run: python test/test_garden.py"""
import importlib.machinery
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "bin" / "hc-garden"
sys.dont_write_bytecode = True
loader = importlib.machinery.SourceFileLoader("hc_garden", str(SCRIPT))
spec = importlib.util.spec_from_loader("hc_garden", loader)
garden = importlib.util.module_from_spec(spec)
loader.exec_module(garden)


class Saved(unittest.TestCase):
    def test_a_garden_is_saved_as_a_wallpaper_and_rewritten(self):
        root = Path(tempfile.mkdtemp())
        env = dict(os.environ, XDG_STATE_HOME=str(root / "state"), XDG_CONFIG_HOME=str(root / "cfg"), HC_WALLPAPER_DIR=str(root / "walls"), HOME=str(root))
        run = lambda *a: subprocess.run([sys.executable, str(SCRIPT), *a], env=env, capture_output=True, text=True)
        first = run("save", json.dumps({"flower": "rose", "seed": 7, "colour": "#112233"}))
        self.assertEqual(first.returncode, 0, first.stderr)
        folder = Path(first.stdout.strip())
        self.assertEqual((folder.parent, folder.name), ((root / "walls" / "Garden").resolve(), "rose-112233-7.garden"))
        self.assertNotEqual(run("save", json.dumps({"flower": "rose", "seed": 7, "colour": "#112233"})).stdout.strip(), str(folder))
        self.assertEqual(run("save", json.dumps({"flower": "tulip"}), str(folder)).returncode, 0)
        self.assertEqual(json.loads((folder / "settings.json").read_text())["flower"], "tulip")
        self.assertNotEqual(run("save", "{}", str(root)).returncode, 0)

    def test_the_old_pickers_gardens_move_into_the_library(self):
        root = Path(tempfile.mkdtemp())
        env = dict(os.environ, XDG_STATE_HOME=str(root / "state"), HC_WALLPAPER_DIR=str(root / "walls"), HOME=str(root))
        old = root / "state" / "hyprland-config" / "garden"
        for name, extra in (("DP-1", None), ("DP-2", None), ("DP-3", "notes.txt")):
            (old / f"{name}.garden").mkdir(parents=True)
            (old / f"{name}.garden" / "settings.json").write_text(json.dumps({"flower": "sunflower", "seed": 3, "day": 1}))
            (old / f"{name}.garden" / "source.png").write_bytes(b"")
            if extra:
                (old / f"{name}.garden" / extra).write_text("mine")
        run = subprocess.run([sys.executable, str(SCRIPT), "import"], env=env, capture_output=True, text=True)
        self.assertEqual(run.returncode, 0, run.stderr)
        kept = list((root / "walls" / "Garden").glob("*.garden"))
        self.assertEqual([k.name for k in kept], ["sunflower-e8508a-3.garden"])           # the same settings: one garden
        self.assertNotIn("day", json.loads((kept[0] / "settings.json").read_text()))
        self.assertEqual(sorted(p.name for p in old.glob("*.garden")), ["DP-3.garden"])    # a folder with something else in it stays
        self.assertEqual(subprocess.run([sys.executable, str(SCRIPT), "import"], env=env, capture_output=True).returncode, 0)
        self.assertEqual(len(list((root / "walls" / "Garden").glob("*.garden"))), 1)

    def test_keeping_the_same_settings_twice_finds_the_first(self):
        root = Path(tempfile.mkdtemp())
        garden.WALLS = root
        a = garden.keep(garden.clean({"flower": "rose", "seed": 9}))
        self.assertEqual(garden.keep(garden.clean({"flower": "rose", "seed": 9})), a)
        self.assertNotEqual(garden.keep(garden.clean({"flower": "rose", "seed": 10})), a)


class Settings(unittest.TestCase):
    def test_nonsense_falls_back_to_the_defaults(self):
        self.assertEqual(garden.clean("no"), garden.DEFAULTS)
        self.assertEqual(garden.clean({"colour": "red; rm", "cell": 5, "bloom": "fast", "wind": True, "winddir": 0, "rain": "wet"}), garden.DEFAULTS)

    def test_values_are_kept_inside_their_limits(self):
        got = garden.clean({"bloom": 1, "wind": 99, "colour": "#AABBCC", "cell": 8})
        self.assertEqual((got["bloom"], got["wind"], got["colour"], got["cell"]), (3, 5, "#aabbcc", 8))

    def test_weather_adds_up(self):
        got = garden.clean({"wind": 2.5, "winddir": -1, "rain": 1, "fireflies": 2.5, "particles": 1})
        self.assertEqual((got["wind"], got["winddir"], got["rain"], got["fireflies"], got["particles"]), (2.5, -1, 1, 2.5, 1))

    def test_an_old_sway_setting_becomes_wind(self):
        self.assertEqual(garden.clean({"sway": 0})["wind"], 0)
        self.assertEqual(garden.clean({"sway": 2.5, "wind": 1})["wind"], 1)
        self.assertNotIn("sway", garden.clean({"sway": 2.5}))

    def test_every_flower_can_be_picked(self):
        for flower in ("lily", "rose", "sunflower", "tulip"):
            self.assertEqual(garden.clean({"flower": flower})["flower"], flower)

    def test_an_unknown_flower_is_a_lily(self):
        for odd in ("lavender", "../lily", 3, None):
            self.assertEqual(garden.clean({"flower": odd})["flower"], "lily")

    def test_every_flower_has_a_built_shader(self):
        shaders = SCRIPT.parent.parent / "quickshell" / "shaders"
        for flower in garden.FLOWERS:
            self.assertTrue((shaders / f"{flower}.frag.qsb").is_file(), flower)

    def test_atlas_tiles_are_whole(self):
        from PIL import Image
        with tempfile.TemporaryDirectory() as tmp:
            garden.STATE = Path(tmp)
            garden.atlas()
            for cw, ch in garden.CELLS.items():
                w, h = Image.open(Path(tmp) / f"atlas-{cw}.png").size
                self.assertEqual((w % (cw * 2), h), (0, ch * 2))

    def test_a_bad_monitor_name_writes_nothing(self):
        with tempfile.TemporaryDirectory() as tmp:
            run = subprocess.run([sys.executable, str(SCRIPT), "set", "../x", "{}"], env={**os.environ, "XDG_STATE_HOME": tmp}, capture_output=True)
            self.assertNotEqual(run.returncode, 0)
            self.assertEqual(list(Path(tmp).rglob("*")), [])


if __name__ == "__main__":
    unittest.main()
