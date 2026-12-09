#!/bin/bash
# Get the newest version of these dotfiles and apply it. Your own settings (~/.config/hyprland-config/) stay.
#   ./update.sh
set -euo pipefail

main() {   # a function, so the pull can't change this script while it runs
    local repo ly=--no-ly
    repo="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
    cd "$repo"
    git pull --ff-only || {
        echo "Couldn't update: files here were changed by hand. See them with: git status" >&2
        echo "To keep them aside and update anyway: git stash && ./update.sh" >&2
        exit 1
    }
    [ -e /etc/systemd/system/multi-user.target.wants/ly-kmsconvt@tty2.service ] && ly=--ly
    local quiet=()
    [ -t 0 ] || quiet=(--yes)   # no terminal to ask in (Claude Code): sudo asks through askpass
    ./setup.sh "$ly" "${quiet[@]}"
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
        pkill -f "^qs -c hyprland-config" || true
        sleep 0.5
        setsid -f "$HOME/.local/bin/hc-shell" >/dev/null 2>&1 < /dev/null
    fi
    echo "Up to date. Log out (Super+M) and in again so everything new is loaded."
}
main "$@"; exit
