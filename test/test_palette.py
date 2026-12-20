"""Tests for bin/palette.py and bin/hc-wallpaper --recolour. Run: python test/test_palette.py"""
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image

BIN = Path(__file__).resolve().parent.parent / "bin"
spec = importlib.util.spec_from_file_location("palette", BIN / "palette.py")
pal = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pal)


class Palette(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        self.img = self.root / "red.png"
        Image.new("RGB", (64, 36), (200, 20, 30)).save(self.img)
        (self.root / "state" / "hyprland-config").mkdir(parents=True)
        (self.root / "bin").mkdir()
        for tool in ("hyprctl", "pkill"):           # nothing of the running desktop is touched
            (self.root / "bin" / tool).write_text("#!/bin/sh\nexit 1\n")
            (self.root / "bin" / tool).chmod(0o755)
        self.look = self.root / "appearance.json"
        self.env = dict(os.environ, HC_APPEARANCE=str(self.look), HC_PRIMARY="A", XDG_CONFIG_HOME=str(self.root / "cfg"), XDG_STATE_HOME=str(self.root / "state"),
                        PATH=f"{self.root / 'bin'}:{os.environ['PATH']}")

    def recolour(self, colours=None):
        """What the desktop gets with these choices: colours.json, or None when it failed."""
        self.look.unlink(missing_ok=True)
        if colours is not None:
            self.look.write_text(json.dumps({"colours": colours}))
        r = subprocess.run([str(BIN / "hc-wallpaper"), "--recolour"], env=self.env, capture_output=True, text=True)
        return json.loads((self.root / "state" / "hyprland-config" / "colours.json").read_text()) if r.returncode == 0 else None

    def wallpaper(self, img):
        (self.root / "state" / "hyprland-config" / "wallpapers.json").write_text(json.dumps({"A": str(img)} if img else {}))

    def test_text_is_readable_on_any_background(self):
        steps = (0.0, 0.25, 0.5, 0.75, 1.0)
        bases = ["dark", "light"] + [(r, g, b) for r in steps for g in steps for b in steps]
        for accent in ("#e5484d", "#f5c542", "#3e82f7", "#9a9a9a", "#ffffff", "#000000"):
            for base in bases:
                p = pal.custom(pal.rgb(accent), base)
                with self.subTest(accent=accent, base=base):
                    self.assertGreaterEqual(pal.contrast(p["fg"], p["bg"]), 7)
                    self.assertGreaterEqual(pal.contrast(p["muted"], p["bg"]), 3)
                    self.assertGreaterEqual(pal.contrast(p["accent"], p["bg"]), 3)
                    self.assertGreaterEqual(pal.contrast(p["onAccent"], p["accent"]), 3)

    def test_follows_the_wallpaper_or_not(self):
        self.wallpaper(self.img)
        red = self.recolour()
        self.assertEqual(self.recolour({"source": "wallpaper", "accent": "#3e82f7"}), red)
        own = self.recolour({"source": "custom", "accent": "#3e82f7", "base": "dark"})
        self.assertEqual((own["accent"], own["mode"]), ("#3e82f7", "dark"))
        blue = self.root / "other.png"
        Image.new("RGB", (64, 36), (20, 160, 60)).save(blue)
        self.wallpaper(blue)
        self.assertEqual(self.recolour({"source": "custom", "accent": "#3e82f7", "base": "dark"}), own)
        self.assertNotEqual(self.recolour(), red)

    def test_theme_for_every_wallpaper(self):
        self.wallpaper(self.img)
        self.assertEqual(self.recolour({"mode": "light"})["mode"], "light")
        self.assertEqual(self.recolour({"mode": "dark"})["mode"], "dark")

    def test_no_wallpaper(self):
        self.wallpaper(None)
        self.assertIsNone(self.recolour())
        self.assertEqual(self.recolour({"source": "custom", "accent": "#e5484d"})["accent"], "#e5484d")

    def test_nonsense_is_ignored(self):
        self.wallpaper(self.img)
        red = self.recolour()
        for c in ({"source": "custom", "accent": "blue"}, {"source": "custom"}, [], "x"):
            self.assertEqual(self.recolour(c), red)
        self.look.write_text("{ broken")
        self.assertEqual(pal.rgb("#12345"), None)


if __name__ == "__main__":
    unittest.main()
