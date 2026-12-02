#!/usr/bin/env python3
"""Print the mouse position ("x y", layout pixels) whenever it changes, for the wallpaper's mouse parallax (Cursor.qml).

Asks Hyprland's request socket directly, so nothing is started per reading: 30 times a second while the mouse moves, 10 when it rests.
"""
import os
import socket
import time


def ask(path):
    with socket.socket(socket.AF_UNIX) as s:
        s.settimeout(1)
        s.connect(path)
        s.sendall(b"cursorpos")
        x, y = s.recv(64).decode().split(",")
        return int(float(x)), int(float(y))


def main():
    path = os.path.join(os.environ["XDG_RUNTIME_DIR"], "hypr", os.environ["HYPRLAND_INSTANCE_SIGNATURE"], ".socket.sock")
    last, moved = None, 0.0
    shell = os.getppid()
    while os.getppid() == shell:                    # a killed shell leaves its children running: go with it
        try:
            now = ask(path)
        except (OSError, ValueError):
            time.sleep(1)
            continue
        if now != last:
            last, moved = now, time.monotonic()
            print(now[0], now[1], flush=True)
        time.sleep(1 / 30 if time.monotonic() - moved < 1 else 0.1)


if __name__ == "__main__":
    main()
