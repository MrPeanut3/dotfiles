#!/bin/bash
# Get hypr-canvas, apply this folder's patches, build and install it (daemon + zoom plugin).
# Safe to run again; run it after a Hyprland update (then log out and in).
# Exit 3: the daemon is installed but the plugin didn't build (no zoom, no corner resize or window snapping).
set -euo pipefail
export LC_ALL=C   # the patches apply in plain byte order
here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
url=https://github.com/racconrad/hypr-canvas
base=6db350e
src="$HOME/src/hypr-canvas"
patches=("$here"/*.patch)
want="$(cat "${patches[@]}" | sha256sum | cut -d' ' -f1)"

fresh() {
    local tmp="$src.new"
    rm -rf "$tmp"
    git clone -q "$url" "$tmp"
    git -C "$tmp" checkout -q "$base" -b multi-monitor
    git -C "$tmp" -c user.name=hyprland-config -c user.email=hyprland-config@localhost -c commit.gpgsign=false am -q "${patches[@]}"
    echo "$want" > "$tmp/.git/hyprland-config-patches"
    if [ -e "$src" ]; then
        local keep="$src.old.$(date +%s)"
        mv "$src" "$keep"
        echo "kept the old source as $keep"
    fi
    mv "$tmp" "$src"
}

mkdir -p "$(dirname "$src")"
if [ ! -e "$src" ]; then
    fresh
elif [ -f "$src/.git/hyprland-config-patches" ]; then
    [ "$(cat "$src/.git/hyprland-config-patches")" = "$want" ] || fresh   # newer patches than last time
else
    # a clone made by hand (where the patches are written): build it as it is, if it has the newest patch
    last="$(git mailinfo /dev/null /dev/null < "${patches[-1]}" | sed -n 's/^Subject: //p')"
    subjects="$(git -C "$src" log --format=%s "$base..HEAD" 2>/dev/null || true)"
    grep -qxF -- "$last" <<< "$subjects" || { echo "$src exists but doesn't have these patches. Move it away and run this again." >&2; exit 1; }
fi

# rustup without a toolchain has a cargo that can't build
if ! cargo --version >/dev/null 2>&1; then
    command -v rustup >/dev/null || { echo "cargo is missing: sudo pacman -S rust" >&2; exit 1; }
    rustup default stable
fi
make -s -C "$src" install
echo "hypr-canvas daemon installed: ~/.local/bin/hypr-canvas"
make -s -C "$src/plugin" clean   # its Makefile doesn't notice new Hyprland headers
if ! make -s -C "$src" install-plugin; then
    echo "The zoom plugin didn't build, probably because this Hyprland ($(pacman -Q hyprland 2>/dev/null | cut -d' ' -f2)) is newer than the patches (written for 0.57)." >&2
    exit 3
fi
echo "hypr-canvas plugin installed: ~/.local/lib/hypr-canvas/hypr-canvas.so"
