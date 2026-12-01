#!/usr/bin/env python3
"""Tests for bin/hc-dl against a local server that supports Range and If-Range. Run: python test/test_dl.py"""
import http.server, os, subprocess, sys, tempfile, threading, unittest
from pathlib import Path

DL = Path(__file__).resolve().parent.parent / "bin" / "hc-dl"
DATA = os.urandom(300_000)
ETAG = '"v1"'
seen = []


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_GET(self):
        seen.append(dict(self.headers))
        if self.path == "/missing":
            return self.send_error(404)
        start = 0
        rng = self.headers.get("Range")
        if rng and self.headers.get("If-Range") == ETAG:
            start = int(rng.split("=")[1].rstrip("-"))
        body = DATA[start:]
        self.send_response(206 if start else 200)
        if start:
            self.send_header("Content-Range", f"bytes {start}-{len(DATA) - 1}/{len(DATA)}")
        if self.path == "/named":
            self.send_header("Content-Disposition", 'attachment; filename="../../.evil.bin"')
        self.send_header("ETag", ETAG)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body[:100_000] if self.path == "/cut" else body)


class Line(unittest.TestCase):
    def test_the_bar_stays_in_narrow_windows(self):
        for columns in (40, 60, 120):
            for name in ("a.iso", "a-very-long-file-name-of-some-release-x86_64.iso"):
                r = subprocess.run([sys.executable, "-c", (
                    "import runpy, sys; m = runpy.run_path(sys.argv[1]);"
                    "print(m['line'](sys.argv[2], 900 << 20, 4000 << 20, 12 << 20))"), str(DL), name],
                    capture_output=True, text=True, env={**os.environ, "COLUMNS": str(columns)})
                out = r.stdout.rstrip("\n")
                self.assertIn("━", out, (columns, name, r.stderr))
                self.assertIn("22%", out)
                self.assertLess(len(out), columns, out)


class Download(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        threading.Thread(target=cls.server.serve_forever, daemon=True).start()
        cls.url = f"http://127.0.0.1:{cls.server.server_port}"

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)
        seen.clear()

    def tearDown(self):
        self.tmp.cleanup()

    def dl(self, *args):
        return subprocess.run([sys.executable, str(DL), *args], cwd=self.dir, capture_output=True, text=True)

    def files(self):
        return sorted(p.name for p in self.dir.iterdir())

    def test_downloads_under_the_url_name(self):
        r = self.dl(f"{self.url}/some%20file.bin?x=1")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual((self.dir / "some file.bin").read_bytes(), DATA)
        self.assertIn("100%", r.stderr)
        self.assertEqual(self.files(), ["some file.bin"])

    def test_never_overwrites(self):
        (self.dir / "a.tar.gz").write_text("mine")
        self.assertEqual(self.dl(f"{self.url}/a.tar.gz").returncode, 0)
        self.assertEqual((self.dir / "a.tar.gz").read_text(), "mine")
        self.assertEqual((self.dir / "a-1.tar.gz").read_bytes(), DATA)

    def test_server_name_cannot_leave_the_folder_or_hide(self):
        self.assertEqual(self.dl(f"{self.url}/named").returncode, 0)
        self.assertEqual(self.files(), ["evil.bin"])

    def test_output_name(self):
        self.assertEqual(self.dl("-o", "out.bin", f"{self.url}/x").returncode, 0)
        self.assertEqual(self.files(), ["out.bin"])

    def test_cut_download_is_kept_and_resumed(self):
        r = self.dl("-o", "f", f"{self.url}/cut")
        self.assertEqual(r.returncode, 1)
        self.assertEqual(self.files(), ["f.part", "f.part.tag"])
        r = self.dl("-o", "f", f"{self.url}/whole")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(seen[-1].get("Range"), "bytes=100000-")
        self.assertEqual((self.dir / "f").read_bytes(), DATA)
        self.assertEqual(self.files(), ["f"])

    def test_a_part_without_a_tag_starts_over(self):
        (self.dir / "f.part").write_bytes(b"junk")
        self.assertEqual(self.dl("-o", "f", f"{self.url}/x").returncode, 0)
        self.assertNotIn("Range", seen[-1])
        self.assertEqual((self.dir / "f").read_bytes(), DATA)

    def test_errors_are_one_line_and_the_rest_still_download(self):
        r = self.dl(f"{self.url}/missing", f"{self.url}/ok")
        self.assertEqual(r.returncode, 1)
        self.assertIn("404", r.stderr)
        self.assertNotIn("Traceback", r.stderr)
        self.assertEqual(self.files(), ["ok"])

    def test_only_web_addresses(self):
        r = self.dl("file:///etc/hostname")
        self.assertEqual(r.returncode, 1)
        self.assertEqual(self.files(), [])


if __name__ == "__main__":
    unittest.main()
