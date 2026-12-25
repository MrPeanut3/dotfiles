# Update log

## 2026-12-25: Lighter

Same desktop, fewer resources. Get it with `~/dotfiles/update.sh`, then log out and in.

- The shell uses about 40% less memory (380 MB to 225 MB in our test).
- The system monitor no longer starts `nvidia-smi` every two seconds, only while the GPU or disk numbers are showing.
- Video decoding loads only when a wallpaper is a video.
- The equalizer service sleeps until a sound starts instead of checking twice a second.

## 2026-12-25: Zoom

Super+scroll got a rework. Get it with `~/dotfiles/update.sh`, then log out and in.

**New**
- The zoom stays when you let go of Super, so you can work in the windows while zoomed out. Scroll back or press
  Super+Ctrl+0 to return to normal size.
- The bar shows how far a monitor is zoomed, for example 80%. Click it to reset, or scroll on it to zoom. It's hidden at
  normal size.
- Text is sharp at every zoom level, in and out: apps redraw themselves at the zoomed size instead of being stretched.
  It snaps into focus a moment after you stop scrolling. Works in Firefox, Chromium, Electron and GTK apps. Turn it off
  with `zoom_redraw = false` in the same config file.
- Want the old way back? Set `zoom_hold = true` in `~/.config/hypr-canvas/config`, then log out and in.

**Fixed**
- Windows no longer get pixelated when you zoom out.
- Window borders stay whole. The right or bottom side used to disappear.
- Rounded corners and shadows shrink with the window.
- Selecting text, menus, drag and drop, and X11 apps follow the mouse correctly at any zoom.
- Blur behind see-through windows stays on while zoomed.

**Known issues**
- Terminals and X11 apps are still resized pictures, so their text is a little softer when zoomed. (A terminal that
  redraws would wrap its lines differently at every zoom level.)
- Some hardware-decoded video still uses the old, rougher scaling.
- X11 apps (Steam, for example) get no clicks when they sit far left of or above the starting point. Pan them closer.
