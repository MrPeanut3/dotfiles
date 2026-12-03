"""Tests for bin/hc-orbit. Run: python test/test_orbit.py"""
import json
import math
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "ascii"))
import deepzoom


class Orbit(unittest.TestCase):
    def test_references_are_exact_and_move(self):
        c, o, size = deepzoom.find_target(5, target=1e-8)
        target = [str(c[0]), str(c[1])]
        env = {"XDG_RUNTIME_DIR": tempfile.mkdtemp(), "PATH": "/usr/bin"}
        p = subprocess.Popen([sys.executable, str(ROOT / "bin" / "hc-orbit")], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env=env)

        def ask(**q):
            p.stdin.write(json.dumps(dict({"target": target, "from": target, "dx": 0, "dy": 0, "span": 1e-6, "power": 2, "period": len(o)}, **q)) + "\n")
            p.stdin.flush()
            return json.loads(p.stdout.readline())

        def read(r):
            img = np.asarray(Image.open(r["orbit"]))
            part = lambda row: np.concatenate([img[row], img[row + 1, :, :1]], axis=1).copy().view(np.float32).ravel()
            return part(0) + 1j * part(2)

        home = ask(id=1)
        self.assertTrue(home["periodic"])
        self.assertEqual(home["length"], len(o))
        np.testing.assert_allclose(read(home), o.astype(np.complex64))
        moved = ask(id=2, dx=3e-3, dy=-1e-3)
        self.assertFalse(moved["periodic"])
        self.assertAlmostEqual((int(moved["centre"][0]) - c[0]) / deepzoom.ONE, 3e-3, places=12)
        z, cc = 0j, complex(int(moved["centre"][0]) / deepzoom.ONE, int(moved["centre"][1]) / deepzoom.ONE)
        for k, got in enumerate(read(moved)[:30]):
            self.assertAlmostEqual(abs(got - np.complex64(z)), 0, delta=1e-3 * max(1, abs(z)))
            z = z * z + cc
        self.assertGreaterEqual(moved["base"], 0)
        self.assertEqual(len(home["pull"]), 2)
        left, right = ask(id=6, at=[-0.8, 0.0])["pull"], ask(id=7, at=[0.8, 0.0])["pull"]
        self.assertLess(left[0], right[0])                                  # the detail nearest the mouse
        far = ask(id=5, dx=1.5, dy=1.5, span=1e-5)                       # open space: nothing in view
        self.assertTrue(far["empty"])
        self.assertIn("error", ask(id=3, span=0))
        self.assertIn("error", ask(id=4, power=9))
        p.stdin.close()
        self.assertEqual(p.wait(timeout=30), 0)


if __name__ == "__main__":
    unittest.main()
