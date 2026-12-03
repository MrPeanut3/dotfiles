"""Tests for bin/hc-fractal (makes small real fractals: needs numpy, pillow, qsb). Run: python test/test_fractal.py"""
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent.parent / "bin" / "hc-fractal"
PALETTE = "#000000,#111111,#ff0000,#00ff00,#ffffff"


class Fractal(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        self.env = dict(os.environ, XDG_CACHE_HOME=str(self.root / "cache"), HC_WALLPAPER_DIR=str(self.root / "walls"))

    def run_it(self, *args):
        return subprocess.run([sys.executable, str(SCRIPT), *args], env=self.env, capture_output=True, text=True, timeout=240)

    def test_variants_keep_and_paint(self):
        made = self.run_it("variants", "#3aa0ff", "--kind", "kali", "--count", "2")
        self.assertEqual(made.returncode, 0, made.stderr)
        packs = [l.split(" ", 1)[1] for l in made.stdout.splitlines() if l.startswith("variant ")]
        self.assertEqual(len(packs), 2)
        kept = self.run_it("keep", packs[0], "--palette", PALETTE)
        self.assertEqual(kept.returncode, 0, kept.stderr)
        out = Path(kept.stdout.strip().split(" ", 1)[1])
        self.assertEqual(out.parent, self.root / "walls" / "ASCII")
        self.assertEqual(json.loads((out / "manifest.json").read_text())["palette"], PALETTE.split(","))
        other = PALETTE.replace("#ff0000", "#0000ff")
        self.assertEqual(self.run_it("paint", str(out), "--palette", other).returncode, 0)
        self.assertEqual(json.loads((out / "manifest.json").read_text())["palette"][2], "#0000ff")

    def test_ticked_variants_survive_a_new_batch(self):
        def make(*extra):
            r = self.run_it("variants", "#3aa0ff", "--kind", "kali", "--count", "2", *extra)
            self.assertEqual(r.returncode, 0, r.stderr)
            return [l.split(" ", 1)[1] for l in r.stdout.splitlines() if l.startswith("variant ")]
        first = make()
        second = make("--keep", first[0])
        self.assertTrue(Path(first[0]).is_dir())
        self.assertFalse(Path(first[1]).exists())
        self.assertTrue(all(Path(p).is_dir() for p in second))

    def test_refuses_what_it_must(self):
        self.assertEqual(self.run_it("variants", "blue").returncode, 1)
        self.assertEqual(self.run_it("variants", "#3aa0ff", "--zoom", "--kind", "flow").returncode, 1)
        self.assertEqual(self.run_it("keep", str(self.root)).returncode, 1)
        got = json.loads(self.run_it("palettes", "#3aa0ff").stdout)
        self.assertEqual([len(p["colours"]) for p in got], [5, 5, 5])


if __name__ == "__main__":
    unittest.main()
