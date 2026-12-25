# hypr-canvas patch

The endless desktop runs on hypr-canvas (github.com/racconrad/hypr-canvas): a daemon that pans
floating windows over Hyprland's IPC, plus a plugin for zoom. The upstream version handles one monitor.
The patches are the local commits on branch `multi-monitor` in `~/src/hypr-canvas`: two monitors (0001), the `windows` command the overview uses (0002), resizing from the bottom-right corner at any zoom (0003, 0004), opening new windows near the middle on a loose spiral (0005, 0006), the resize cursor on that corner (0007), a largest size for new windows (0008, set in `config` here), the `fullscreen` command behind Super+F / Super+Alt+F (0009), and a separate desktop per monitor, which replaces the linked cameras of 0001 (0010), and a fix so clicks on menus above a Super+F window reach the menu (0011), zoom steps that always come back to 1x (0012), zoom only while Super is held (0013), grow/shrink on the mouse side buttons (0014), no ghosts across monitors (0015), gliding pans and `cycle` for Alt+Tab (0016), and zoomed windows drawn without blur so the wallpaper behind them isn't a shifted copy (0017, test `tests/plugin/blur.sh`),
room between windows: no window goes over another, drags and corner resizes stop at the gap and snap to neighbours, grow and keyboard moves stop at them, and each app's size is remembered per monitor when a window closes (0018, `plugin/room.hpp`, tests `make test-room` and `tests/plugin/room.sh`), and drops that push instead of blocking: while held a window may go over others, let go on one it glides to the nearest free spot (0019), and `place`, which moves one window to a spot (or onto the other monitor) when it is dragged in the shell's overview (0020), corner resizes (0021), `watch` for the shell (0023), and `fullscreen full` setting the app's fullscreen state too, since hyprland.lua keeps an app's own fullscreen inside its window (0024), then hands sync_fullscreen back to that rule, because `fullscreen_state` turns it on above window rules (0025), and a sharp zoom out: windows shrunk with a real filter, borders whole on every side (0027, `plugin/shrink.hpp`, test `tests/plugin/sharp.sh`),
kept here so it isn't lost.

`./build.sh` in this folder does it all (setup.sh runs it): clones upstream to `~/src/hypr-canvas`, applies the
patches on branch `multi-monitor`, builds and installs the daemon and the plugin. Run it again after a Hyprland
update, then log out and in. `0014-zz-test-two-monitors.patch` is a test script that later patches change.

After new commits in `~/src/hypr-canvas`, export them here with `git format-patch`; every commit must be exported,
or the later ones stop applying.
