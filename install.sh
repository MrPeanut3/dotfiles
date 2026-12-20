#!/bin/bash
# Install hyprland-config on this machine: symlinks into ~/.config and ~/.local/bin, so the repo stays
# the source. Anything already there is moved to <name>.before-hyprland-config first.
#   ./install.sh          install, then switch the running desktop over (Hyprland reload, new shell)
#   ./install.sh terminal only the terminal (kitty, fish, dl, fastfetch); leaves the running desktop alone
#   ./install.sh undo     put the old files back and switch back
# This only links the config. On a new machine run ./setup.sh instead (INSTALL.md): it installs the packages
# (packages.txt), the font and hypr-canvas, then calls this. The login screen (ly) is separate: ly/install.sh.
set -euo pipefail
repo="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
tag=before-hyprland-config

terminal=(
    "$repo/terminal/kitty.conf|$cfg/kitty/kitty.conf"
    "$repo/terminal/fish/config.fish|$cfg/fish/config.fish"
    "$repo/terminal/fish/fish_prompt.fish|$cfg/fish/functions/fish_prompt.fish"
    "$repo/terminal/fish/fish_greeting.fish|$cfg/fish/functions/fish_greeting.fish"
    "$repo/bin/hc-dl|$HOME/.local/bin/hc-dl"
    "$repo/terminal/fastfetch/config.jsonc|$cfg/fastfetch/config.jsonc"
)

links=(
    "$repo/quickshell|$cfg/quickshell/hyprland-config"
    "$repo/hypr|$cfg/hypr/hc"
    "$repo/hypr/hyprland.lua|$cfg/hypr/hyprland.lua"
    "$repo/hypr-canvas/config|$cfg/hypr-canvas/config"
    "$repo/bin/hc-wallpaper|$HOME/.local/bin/hc-wallpaper"
    "$repo/bin/hc-palette|$HOME/.local/bin/hc-palette"
    "$repo/bin/hc-ascii|$HOME/.local/bin/hc-ascii"
    "$repo/bin/hc-garden|$HOME/.local/bin/hc-garden"
    "$repo/bin/hc-library|$HOME/.local/bin/hc-library"
    "$repo/bin/hc-fractal|$HOME/.local/bin/hc-fractal"
    "$repo/bin/hc-orbit|$HOME/.local/bin/hc-orbit"
    "$repo/bin/hc-shell|$HOME/.local/bin/hc-shell"
    "$repo/bin/hc-hide|$HOME/.local/bin/hc-hide"
    "$repo/bin/hc-brightness|$HOME/.local/bin/hc-brightness"
    # Wallpaper Studio in the launcher
    "$repo/wallpaper-studio.desktop|${XDG_DATA_HOME:-$HOME/.local/share}/applications/wallpaper-studio.desktop"
    # Music (Super+U): its backend, launcher entry and the equalizer's user service
    "$repo/bin/hc-music|$HOME/.local/bin/hc-music"
    "$repo/music.desktop|${XDG_DATA_HOME:-$HOME/.local/share}/applications/music.desktop"
    "$repo/systemd/hc-music-eq.service|$cfg/systemd/user/hc-music-eq.service"
    # GTK 4 / libadwaita apps (Nautilus): bin/palette.py writes the stylesheet (wallpaper colours + gtk/gtk.css)
    "${XDG_STATE_HOME:-$HOME/.local/state}/hyprland-config/gtk.css|$cfg/gtk-4.0/gtk.css"
    "${terminal[@]}"
)
[ "${1:-}" = "terminal" ] && links=("${terminal[@]}")

# Files an older install linked one by one (now under ~/.config/hypr/hc); undo still restores what they replaced.
old=("$cfg/hypr/canvas.lua" "$cfg/hypr/alttab.lua" "$cfg/hypr/animations.lua")

switch_to_new() {
    # never reload a config that doesn't parse: a Lua error leaves Hyprland in emergency mode without binds
    if ! HC_VERIFY=1 Hyprland --verify-config -c "$cfg/hypr/hyprland.lua" 2>&1 | grep -q "config ok"; then
        echo "The Hyprland config has errors; not reloading. Check: Hyprland --verify-config -c $cfg/hypr/hyprland.lua" >&2
        exit 1
    fi
    pkill -f "qs -c wallpicker" 2>/dev/null || true
    pkill -x awww-daemon 2>/dev/null || true
    pgrep -f "qs -c hyprland-config" >/dev/null || setsid -f qs -c hyprland-config >/dev/null 2>&1 < /dev/null
    pgrep -f "wl-paste --type text --watch cliphist" >/dev/null || setsid -f wl-paste --type text --watch cliphist store >/dev/null 2>&1 < /dev/null
    pgrep -f "wl-paste --type image --watch cliphist" >/dev/null || setsid -f wl-paste --type image --watch cliphist store >/dev/null 2>&1 < /dev/null
    hyprctl reload >/dev/null
    # a reload turns floating windows back into tiled ones; every window floats on the endless desktop
    for a in $(hyprctl clients -j | jq -r '.[] | select(.floating == false) | .address'); do
        hyprctl dispatch "hl.dsp.window.float({ action = \"enable\", window = \"address:$a\" })" >/dev/null
    done
}

if [ "${1:-}" = "undo" ]; then
    for dst in "${old[@]}" $(for l in "${links[@]}"; do echo "${l#*|}"; done); do
        [ -L "$dst" ] && rm "$dst"
        [ -e "$dst.$tag" ] && mv "$dst.$tag" "$dst" && echo "restored $dst"
    done
    pkill -f "qs -c hyprland-config" 2>/dev/null || true
    hyprctl reload >/dev/null || true
    echo "Undone. Log out and back in to get the old autostart (awww, wallpicker) back."
    exit 0
fi

for l in "${links[@]}"; do
    src="${l%%|*}"; dst="${l#*|}"
    mkdir -p "$(dirname "$dst")"
    if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then continue; fi
    if [ -e "$dst" ] || [ -L "$dst" ]; then
        keep="$dst.$tag"
        if [ -e "$keep" ] || [ -L "$keep" ]; then keep="$dst.$tag.$(date +%s)"; fi
        mv "$dst" "$keep"
        echo "kept the old $dst as $keep"
    fi
    ln -s "$src" "$dst"
    echo "linked $dst"
done

if [ "${1:-}" = "terminal" ]; then
    echo "Terminal installed. New terminal windows use it."
    exit 0
fi

for f in "${old[@]}"; do
    [ -L "$f" ] && [[ "$(readlink -f "$f")" == "$repo/"* ]] && rm "$f" && echo "removed the old link $f"
done

# hypr-canvas: the daemon with the `windows` command the overview uses (patches in hypr-canvas/)
if [ -d "$HOME/src/hypr-canvas" ]; then
    make -s -C "$HOME/src/hypr-canvas" install >/dev/null && echo "hypr-canvas daemon rebuilt (the new one starts at the next login)"
fi

# colours: from the wallpapers already set, or the first image in ~/Pictures/Wallpapers
state="${XDG_STATE_HOME:-$HOME/.local/state}/hyprland-config"
if [ ! -s "$state/colours.json" ]; then
    walls="$HOME/Pictures/Wallpapers"
    mkdir -p "$walls"
    first="$(find -L "$walls" -maxdepth 2 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) | sort | sed -n 1p)"
    if [ -z "$first" ]; then
        first="$walls/hyprland-config.png"
        python "$repo/bin/default-wallpaper.py" "$first"
        echo "no wallpapers yet: made $first (add your own to $walls, then Super+W)"
    fi
    mon="${HC_PRIMARY:-$(head -n1 "$cfg/hyprland-config/primary" 2>/dev/null || true)}"
    "$repo/bin/hc-wallpaper" "${mon:-default}" "$first"
fi
[ -s "$state/gtk.css" ] || "$repo/bin/hc-wallpaper" --recolour >/dev/null 2>&1 || true   # older installs: write gtk.css once
# the Music app's equalizer is a user service: let systemd see a new or changed unit file
systemctl --user daemon-reload 2>/dev/null || true
# folders open in Nautilus (Super+E too)
xdg-mime default org.gnome.Nautilus.desktop inode/directory 2>/dev/null || true

if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    switch_to_new
    echo "Switched over: the new shell runs and Hyprland reloaded. Super+/ shows the keys."
fi
