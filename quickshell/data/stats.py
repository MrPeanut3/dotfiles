#!/usr/bin/env python3
"""The system monitor's numbers: one JSON line every INTERVAL seconds (Stats.qml reads them).
CPU, RAM, GPU (nvidia-smi), the root disk, and the speed of the default network connection."""
import json, os, subprocess, sys, time

INTERVAL = 2.0


def cpu_times(text):
    """(busy, total) jiffies from /proc/stat; idle and iowait count as not busy."""
    f = [int(v) for v in text.split("\n", 1)[0].split()[1:9]]
    return sum(f) - f[3] - f[4], sum(f)


def cpu_pct(before, after):
    total = after[1] - before[1]
    return round(100 * (after[0] - before[0]) / total) if total > 0 else 0


def usage(used, total):
    return {"pct": round(100 * used / total) if total else 0, "used": used, "total": total}


def ram(text):
    kb = {l.split(":")[0]: int(l.split()[1]) for l in text.splitlines() if ":" in l}
    return usage((kb["MemTotal"] - kb["MemAvailable"]) * 1024, kb["MemTotal"] * 1024)


def gpu(text):
    try:
        pct, used, total = (int(v) for v in text.strip().split("\n")[0].split(","))
    except ValueError:
        return None
    return {"pct": pct, "used": used * 2**20, "total": total * 2**20}


def disk(path="/"):
    s = os.statvfs(path)
    used = (s.f_blocks - s.f_bfree) * s.f_frsize
    # like df: the blocks reserved for root don't count as space
    return usage(used, used + s.f_bavail * s.f_frsize)


def default_iface(table):
    """The interface of the default route with the lowest metric, from /proc/net/route."""
    routes = [(int(f[6]), f[0]) for f in (l.split() for l in table.splitlines()[1:]) if len(f) > 7 and f[1] == "00000000"]
    return min(routes)[1] if routes else ""


def net_bytes(text, iface):
    """(received, sent) bytes of an interface, from /proc/net/dev."""
    for line in text.splitlines():
        name, sep, rest = line.partition(":")
        if sep and name.strip() == iface:
            f = rest.split()
            return int(f[0]), int(f[8])
    return None


def net_pct(down, up, link, peak):
    """The busier direction against the link speed, or the recent peak when the link doesn't report one."""
    top = link or peak
    return min(100, round(100 * max(down, up) / top)) if top else 0


def read(path):
    try:
        with open(path) as f:
            return f.read()
    except OSError:
        return ""


def nvidia():
    try:
        return subprocess.run(["nvidia-smi", "--query-gpu=utilization.gpu,memory.used,memory.total", "--format=csv,noheader,nounits"],
                              capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def main():
    cpu = cpu_times(read("/proc/stat"))
    iface, counted, then, peak = "", None, time.monotonic(), 0
    time.sleep(0.3)
    while True:
        now_cpu = cpu_times(read("/proc/stat"))
        new_iface = default_iface(read("/proc/net/route"))
        now_counted = net_bytes(read("/proc/net/dev"), new_iface)
        now = time.monotonic()
        down = up = 0
        if new_iface != iface:
            peak = 0
        elif counted and now_counted:
            down, up = (max(0, round((b - a) / (now - then))) for a, b in zip(counted, now_counted))
        peak = max(peak, down, up)
        net = None
        if new_iface:
            speed = read(f"/sys/class/net/{new_iface}/speed").strip()   # Mb/s; unreadable on wifi
            link = int(speed) * 125_000 if speed.isdigit() else 0
            net = {"wifi": os.path.isdir(f"/sys/class/net/{new_iface}/wireless"), "iface": new_iface,
                   "down": down, "up": up, "link": link, "pct": net_pct(down, up, link, peak)}
        print(json.dumps({"cpu": cpu_pct(cpu, now_cpu), "ram": ram(read("/proc/meminfo")), "gpu": gpu(nvidia()),
                          "disk": disk(), "net": net}), flush=True)
        cpu, iface, counted, then = now_cpu, new_iface, now_counted, now
        time.sleep(INTERVAL)


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, BrokenPipeError):
        sys.exit(0)
