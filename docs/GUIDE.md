# Guide

[Back to the README](../README.md) · [Install from nothing](../INSTALL.md)

## Top bar

Right to left (POWER sits alone at the far left). Every cell has a [Phosphor](https://phosphoricons.com) icon (bold, 21 px, so its lines are 2 px like the rules) instead of a text label; the icons live in `quickshell/icons/` (add one: see `quickshell/icons/build.py`, which writes `quickshell/Icons.qml`). Only one menu is open at a time; click the cell again, click outside or press Esc to close it.

| Cell | Click | Double click / other |
|---|---|---|
| Clock | calendar, notifications | double click: time / date |
| System | CPU, RAM, GPU, disk, network bars (a row opens btop, nvtop, Mission Center or the connections), then bluetooth, night light and do not disturb buttons (right click bluetooth: Blueman) | double click: next stat |
| NOTIF | notifications (also Super+N) | |
| Tray icons | the app's own menu (submenus open in place, BACK row) | right click: open the app; middle click: its second action |
| VOL | output and input volume, device switcher (unplugged devices hidden) | scroll: volume |
| Brightness (only when a screen supports it) | a slider per screen (and one for all of them), night light; monitors over DDC/CI (`ddcutil`), laptop screens through their backlight (`bin/hc-brightness`) | scroll: all screens; brightness keys too |
| Zoom (only while that monitor is zoomed) | back to normal size (also Super+Ctrl+0) | scroll: zoom in / out |
| POWER (far left) | lock, sleep, log out, reboot, off; the last three ask SURE? first | Up/Down + Enter |

The system numbers come from `quickshell/data/stats.py` (test: `python test/test_stats.py`).

## Screenshot and screen recording

| Key | Does |
|---|---|
| Print | screenshot: drag a region, or pick Window / Screen in the bar; Copy, Save, Edit |
| Shift+Print | record the screen: pick the same way, with Sound (on) and Mic (off) in the bar |
| Shift+Print again, or the timer cell on the bar | stop; the video is saved in `~/Videos/Recordings` |

A recording keeps the area picked: it doesn't follow a window that moves, and reloading or restarting the shell ends it.

## Wallpaper effects and screen saver

In the wallpaper picker (Super+W), **Effects** has a switch and a slider for each effect of the ASCII wallpapers: live fractals moving on their own, the picture following the mouse, the pincushion bend and a vignette (off by default). They are kept in `~/.config/hyprland-config/effects.json`; **Reset to defaults** puts them all back.

**Deep zoom wallpapers:** Super+W, ASCII, **Fractal**, Zoom: **Deep zoom**. Super+Shift+scroll up then dives into the fractal. Mandelbrot and Multibrot go deepest (about 25 powers of ten, ending at a tiny copy of the whole set); Julia, Newton, Sine, Spirals and random formulas go about 11; Flow, Smoke and Kali have no deep zoom; scroll down comes back out, Super+Shift+0 returns to the start. The whole dive is computed once when you make it (usually seconds on a fast PC; much longer without a C compiler), so scrolling costs next to nothing. Mandelbrot and Multibrot dives are endless: they are computed live on the GPU, so panning the desktop moves through them without limit, scrolling zooms at the mouse (if there is nothing under it, the nearest detail is drawn in; down to about 28 powers of ten) and Super+Shift+0 goes back to the start. The other kinds are computed once and panning only nudges them. The **Normal** setting makes the other fractals, which Super+Shift+scroll zooms out of.

The **screen saver** (same page, on by default, after 5 minutes without input) covers every window with a live fractal slowly zooming in; any key, click or mouse move ends it. It needs at least one live fractal (Fractal, Live). A video that keeps the system awake holds it back.

    qs -c hyprland-config ipc call shell saver             # start it now
    qs -c hyprland-config ipc call shell fmotion toggle    # fractal movement: or off, on, 0.5 (half speed), 2

## Overview (Super+Tab)

Click a window to go there. Drag a window to move it (into the other monitor's box to send it there); dropped on another window it goes to the nearest free spot. Drag the background to pan, scroll to zoom.

## Terminal

Plain fish in kitty: the prompt is `path branch >` (the `>` turns red after a failed command). `fastfetch` shows the Arch logo beside a square box (`terminal/fastfetch/`). Install alone with `./install.sh terminal`.

| Do | With |
|---|---|
| Search history / files / folders | Ctrl+R / Ctrl+T / Alt+C |
| Copy the selection (else interrupt) | Ctrl+C |
| Paste | Ctrl+V or right click |
| Font bigger / smaller / reset | Ctrl+= / Ctrl+- / Ctrl+0 |
| Search the output | Ctrl+Shift+F |
| New tab / split here | Ctrl+Shift+T / Ctrl+Shift+Enter |
| Download with a progress bar (resumes) | `dl <url>` |
| Copy files with a progress bar | `cpv <from> <to>` |

A command that runs 15 s or longer sends a notification if the window isn't focused when it ends.
