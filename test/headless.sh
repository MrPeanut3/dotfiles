#!/bin/bash
# Test the shell in a headless Hyprland, so the real desktop's keyboard and screens stay untouched.
#   test/headless.sh start          start Hyprland (2 outputs) and the shell
#   test/headless.sh qs             restart only the shell (after editing QML)
#   test/headless.sh ipc <fn> [arg] call the shell, e.g. ipc launcher apps
#   test/headless.sh shot <file> [output] [WxH+X+Y]   screenshot an output (default HEADLESS-1)
#   test/headless.sh hc <args>      hyprctl on the test Hyprland
#   test/headless.sh run <cmd...>   run an app inside it
#   test/headless.sh type <text> | key <keys>   type into it (wtype)
#   test/headless.sh canvas <args>  hypr-canvas on the test Hyprland (its own daemon)
#   test/headless.sh log | stop
set -u
here="$(cd "$(dirname "$0")" && pwd)"
rt="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
dir="$rt/hc-test"; mkdir -p "$dir"
env_file="$dir/env"
export HC_APPEARANCE="${HC_APPEARANCE:-$dir/appearance.json}"  # and so do colours and effects
real="${XDG_STATE_HOME:-$HOME/.local/state}"; [ "$real" = "$dir/state" ] && real="$HOME/.local/state"
export HC_SETTINGS="${HC_SETTINGS:-$dir/settings.json}"
export HC_EFFECTS="${HC_EFFECTS:-$dir/effects.json}"
export XDG_STATE_HOME="$dir/state"
export HC_KEYBINDS="${HC_KEYBINDS:-$dir/keybinds.json}"     # shortcuts changed in a test stay in the test
[ -f "$env_file" ] && . "$env_file"
hc() { HYPRLAND_INSTANCE_SIGNATURE=$SIG hyprctl "$@"; }
inside() { WAYLAND_DISPLAY=$ND HYPRLAND_INSTANCE_SIGNATURE=$SIG "$@"; }
canvas_bin="$HOME/src/hypr-canvas/target/release/hypr-canvas"
canvas() { XDG_RUNTIME_DIR="$dir/rt" HYPRLAND_INSTANCE_SIGNATURE=$SIG "$canvas_bin" "$@"; }
start_qs() {
    pkill -f "qs -p $here/../quickshell" 2>/dev/null; sleep 0.3
    inside env HC_CANVAS="env XDG_RUNTIME_DIR=$dir/rt HYPRLAND_INSTANCE_SIGNATURE=$SIG $canvas_bin" setsid qs -p "$here/../quickshell" >"$dir/qs.log" 2>&1 < /dev/null &
    sleep 1.5
}
case "${1:-}" in
start)
    rm -rf "$dir/state"; mkdir -p "$dir/state"; cp -r "$real/hyprland-config" "$dir/state/" 2>/dev/null   # a copy to recolour
    # The test Hyprland needs a real backend, so it opens as a window on the real desktop:
    # park that window far off-screen and never focus it.
    hyprctl eval 'hl.window_rule({ name = "hc-test-nested", match = { class = "aquamarine" }, float = true, no_initial_focus = true, no_focus = true })' >/dev/null
    HC_REPO="$here/.." HC_QS="qs -p $here/../quickshell" HC_CANVAS="env XDG_RUNTIME_DIR=$dir/rt $canvas_bin" AQ_BACKENDS=wayland,headless setsid Hyprland -c "$here/headless.lua" >"$dir/hl.log" 2>&1 < /dev/null &
    HPID=$!; echo "HPID=$HPID" > "$env_file"
    for _ in $(seq 40); do
        read -r SIG ND < <(hyprctl instances -j | jq -r --argjson p "$HPID" '.[] | select(.pid == $p) | "\(.instance) \(.wl_socket)"')
        [ -n "${SIG:-}" ] && [ -n "${ND:-}" ] && HYPRLAND_INSTANCE_SIGNATURE=$SIG hyprctl monitors >/dev/null 2>&1 && break
        sleep 0.25
    done
    echo "SIG=$SIG" >> "$env_file"; echo "ND=$ND" >> "$env_file"
    for _ in 1 2; do hc monitors | grep -q HEADLESS-2 || hc output create headless >/dev/null; done
    for _ in $(seq 20); do
        a=$(hyprctl clients -j | jq -r '.[] | select(.class=="aquamarine") | .address' | tail -1)
        [ -n "$a" ] && break; sleep 0.2
    done
    [ -n "$a" ] && hyprctl dispatch "hl.dsp.window.move({ window = \"address:$a\", x = -20000, y = -20000, relative = false })" >/dev/null
    sleep 0.5
    # its own hypr-canvas daemon, on its own control socket (the real one keeps $rt/hypr-canvas.sock)
    mkdir -p "$dir/rt"; ln -sfn "$rt/hypr" "$dir/rt/hypr"
    canvas daemon >"$dir/canvas.log" 2>&1 < /dev/null &
    echo "CPID=$!" >> "$env_file"
    hc dismissnotify >/dev/null
    start_qs
    hc monitors | grep -E "^Monitor|^\s+[0-9]+x[0-9]+@"
    ;;
qs) start_qs; grep -v INFO "$dir/qs.log" | head -20 ;;
ipc) shift; inside qs -p "$here/../quickshell" ipc call shell "$@" ;;
shot)
    out="${3:-HEADLESS-1}"
    if [ -n "${4:-}" ]; then inside grim -o "$out" - | magick - -crop "$4" "$2"; else inside grim -o "$out" "$2"; fi ;;
hc) shift; hc "$@" ;;
run) shift; inside setsid "$@" >/dev/null 2>&1 < /dev/null & ;;
type) shift; inside wtype "$*" ;;
key) shift; inside wtype "$@" ;;
canvas) shift; canvas "$@" ;;
log) grep -v INFO "$dir/qs.log" | tail -30 ;;
stop)
    pkill -f "qs -p $here/../quickshell" 2>/dev/null
    [ -n "${CPID:-}" ] && kill "$CPID" 2>/dev/null
    [ -n "${HPID:-}" ] && kill "$HPID" 2>/dev/null
    rm -f "$env_file"; echo stopped ;;
*) sed -n 2,11p "$0" ;;
esac
