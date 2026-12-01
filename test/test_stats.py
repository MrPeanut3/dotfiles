#!/usr/bin/env python3
"""Tests for quickshell/data/stats.py (the system monitor's numbers). Run: python test/test_stats.py"""
import importlib.util, unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location("stats", Path(__file__).resolve().parent.parent / "quickshell" / "data" / "stats.py")
stats = importlib.util.module_from_spec(spec)
spec.loader.exec_module(stats)


class Stats(unittest.TestCase):
    def test_cpu_busy_between_two_samples(self):
        a = stats.cpu_times("cpu  100 0 100 700 100 0 0 0 0 0\ncpu0 1 1 1 1\n")
        b = stats.cpu_times("cpu  150 0 150 750 150 0 0 0 0 0\n")
        self.assertEqual(stats.cpu_pct(a, b), 50)

    def test_cpu_without_change_is_zero(self):
        self.assertEqual(stats.cpu_pct((10, 100), (10, 100)), 0)

    def test_ram_uses_available_not_free(self):
        r = stats.ram("MemTotal: 1000 kB\nMemFree: 100 kB\nMemAvailable: 750 kB\n")
        self.assertEqual(r, {"pct": 25, "used": 250 * 1024, "total": 1000 * 1024})

    def test_gpu_line_from_nvidia_smi(self):
        self.assertEqual(stats.gpu("36, 401, 12288\n"), {"pct": 36, "used": 401 * 2**20, "total": 12288 * 2**20})

    def test_gpu_unreadable_is_none(self):
        self.assertIsNone(stats.gpu(""))
        self.assertIsNone(stats.gpu("[N/A], 1, 2"))

    def test_default_interface_has_lowest_metric(self):
        table = ("Iface Destination Gateway Flags RefCnt Use Metric Mask\n"
                 "wlp7s0 00000000 0101A8C0 0003 0 0 600 00000000\n"
                 "enp8s0 00000000 0101A8C0 0003 0 0 100 00000000\n"
                 "docker0 000011AC 00000000 0001 0 0 0 0000FFFF\n")
        self.assertEqual(stats.default_iface(table), "enp8s0")
        self.assertEqual(stats.default_iface("Iface Destination\n"), "")

    def test_net_bytes_of_one_interface(self):
        dev = "h\nh\n    lo: 5 0 0 0 0 0 0 0 5 0 0 0 0 0 0 0\nenp8s0: 1000 1 0 0 0 0 0 0 2000 1 0 0 0 0 0 0\n"
        self.assertEqual(stats.net_bytes(dev, "enp8s0"), (1000, 2000))
        self.assertIsNone(stats.net_bytes(dev, "gone"))

    def test_net_pct_against_link_speed(self):
        # 1000 Mb/s = 125 MB/s
        self.assertEqual(stats.net_pct(12_500_000, 0, link=125_000_000, peak=0), 10)

    def test_net_pct_against_peak_when_link_unknown(self):
        self.assertEqual(stats.net_pct(50, 100, link=0, peak=200), 50)
        self.assertEqual(stats.net_pct(0, 0, link=0, peak=0), 0)


if __name__ == "__main__":
    unittest.main()
