#!/bin/bash
# Install the ly "Wheel" login screen (design/ly/wheel.py): ly 1.5 or newer, the config and animation, kmscon
# for colours, and turn it on at boot on tty2 in place of any other login screen. Needs sudo.
# While Arch's ly is older than 1.5.0 (the config needs box_position_h/v), it is built from pkg/PKGBUILD.
#   ./install.sh          install and enable
#   ./install.sh undo     put the old config and login screen back
set -euo pipefail
here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
home="$(getent passwd "${SUDO_USER:-$(id -un)}" | cut -d: -f6)"   # the user's home, also when run with sudo
extra="$home/.config/hyprland-config/kmscon.conf"
before=/etc/ly/display-manager.before-hyprland-config
wants=/etc/systemd/system/multi-user.target.wants
. "$here/../bin/askpass.sh"

if [ "${1:-}" = undo ]; then
    sudo systemctl disable ly-kmsconvt@tty2
    # prefer the package's own newer default; else what was there before
    if [ -f /etc/ly/config.ini.pacnew ]; then sudo cp /etc/ly/config.ini.pacnew /etc/ly/config.ini
    elif [ -f /etc/ly/config.ini.before-hyprland-config ]; then sudo cp /etc/ly/config.ini.before-hyprland-config /etc/ly/config.ini; fi
    sudo rm -f /etc/kmscon/kmscon.conf
    if [ -s "$before" ]; then
        while read -r unit; do sudo systemctl enable "$unit" && echo "enabled $unit again"; done < "$before"
    fi
    echo "ly Wheel is off at the next boot. Stop it now: sudo systemctl stop ly-kmsconvt@tty2"
    exit
fi

too_old() { [ -z "$1" ] || [ "$(vercmp "$1" 1.5.0)" -lt 0 ]; }
have="$(pacman -Q ly 2>/dev/null | cut -d' ' -f2 || true)"
if too_old "$have"; then
    repo="$(LC_ALL=C pacman -Si ly 2>/dev/null | awk '/^Version/{print $3}' || true)"
    if ! too_old "$repo"; then
        sudo pacman -S --needed --noconfirm ly
    else
        [ "$EUID" -ne 0 ] || { echo "Run this as your user, not root: ly has to be built first (makepkg)." >&2; exit 1; }
        build="${XDG_CACHE_HOME:-$HOME/.cache}/hyprland-config/ly-build"
        mkdir -p "$build"
        cp "$here"/pkg/* "$build/"
        # The source and its libraries come from codeberg.org, which sometimes answers with errors for a while.
        # Downloads are kept between tries; the working copy isn't, or the patch would be applied twice.
        for try in 1 2 3 4 5; do
            rm -rf "$build/src/ly"
            (cd "$build" && makepkg -sf --noconfirm) && break
            [ "$try" -lt 5 ] || { echo "Building ly failed five times. Try again later." >&2; exit 1; }
            echo "Building ly failed; trying again in 30 s."
            sleep 30
        done
        pkg="$(cd "$build" && makepkg --packagelist | sed -n 1p)"
        sudo pacman -U --noconfirm "$pkg"
    fi
fi
sudo pacman -S --needed --noconfirm kmscon   # true colours and 256-colour animations; ly-kmsconvt@ runs ly inside it

sudo cp -n /etc/ly/config.ini /etc/ly/config.ini.before-hyprland-config || true
sudo install -m 644 "$here/config.ini" /etc/ly/config.ini
sudo install -m 644 "$here/wheel.dur" /etc/ly/wheel.dur
conf="$(mktemp)"
cat "$here/kmscon.conf" > "$conf"
[ -f "$extra" ] && cat "$extra" >> "$conf"
sudo install -D -m 644 "$conf" /etc/kmscon/kmscon.conf
rm -f "$conf"

# only one login screen: turn off the others (remembered for undo)
others=()
if [ -L /etc/systemd/system/display-manager.service ]; then
    others+=("$(basename "$(readlink /etc/systemd/system/display-manager.service)")")
fi
for u in "$wants"/ly@*.service; do [ -e "$u" ] && others+=("$(basename "$u")"); done
for unit in "${others[@]}"; do
    [[ "$unit" == ly-kmsconvt@* ]] && continue
    sudo systemctl disable "$unit"
    echo "$unit" | sudo tee -a "$before" >/dev/null
    echo "turned off $unit"
done
sudo systemctl enable ly-kmsconvt@tty2
echo
echo "Installed. ly shows on tty2 at the next boot."
echo "If it ever breaks: Ctrl+Alt+F3, log in, then run: $here/install.sh undo"
