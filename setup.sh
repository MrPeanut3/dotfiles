#!/bin/bash
# From a plain Arch Linux install to this desktop. The whole walk-through is in INSTALL.md.
#   ./setup.sh                      ask a few questions, then install everything
#   ./setup.sh --yes                no questions: detected keyboard layout and monitor, with the login screen
#   ./setup.sh --dry-run            only show what it would do; changes nothing
#   options: --keyboard <layout>    e.g. us, cz, us,cz
#            --primary <monitor>    the monitor whose wallpaper sets the colours, e.g. DP-1
#            --ly | --no-ly         the animated ly login screen
# Safe to run again (after an update, or if something failed halfway).
set -euo pipefail
repo="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
mine="$cfg/hyprland-config"
data="${XDG_DATA_HOME:-$HOME/.local/share}"

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then B=$'\e[1m' DIM=$'\e[2m' RED=$'\e[31m' GRN=$'\e[32m' YEL=$'\e[33m' CYN=$'\e[36m' R=$'\e[0m'
else B="" DIM="" RED="" GRN="" YEL="" CYN="" R=""; fi
step=0 steps=8 current="the checks"
say()  { step=$((step + 1)); current="$*"; printf '\n%s[%d/%d]%s %s%s%s\n' "$CYN" "$step" "$steps" "$R" "$B" "$*" "$R"; }
ok()   { printf '  %sok%s    %s\n' "$GRN" "$R" "$*"; }
warn() { printf '  %swarn%s  %s\n' "$YEL" "$R" "$*" >&2; warnings+=("$*"); }
die()  { printf '  %serror%s %s\n' "$RED" "$R" "$*" >&2; exit 1; }
warnings=()
trap 'code=$?; printf "\n%sSetup stopped during: %s%s\nFix what is shown above and run ./setup.sh again; it is safe to repeat.\n" "$RED" "$current" "$R" >&2; exit $code' ERR

yes=0 dry=0 keyboard="" primary="" ly=""
while [ $# -gt 0 ]; do
    case "$1" in
        --yes) yes=1 ;;
        --dry-run) dry=1 ;;
        --keyboard) keyboard="${2:?--keyboard needs a layout}"; shift ;;
        --primary) primary="${2:?--primary needs a monitor name}"; shift ;;
        --ly) ly=y ;;
        --no-ly) ly=n ;;
        -h|--help) sed -n 2,10p "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) die "unknown option $1 (see ./setup.sh --help)" ;;
    esac
    shift
done

[ "$EUID" -ne 0 ] || die "Run this as your own user, not with sudo. It asks for sudo when needed."
command -v pacman >/dev/null || die "This is for Arch Linux (or a distro with pacman and Arch's packages)."
command -v sudo >/dev/null || die "sudo is missing. As root: pacman -S sudo, then add your user to the wheel group (INSTALL.md)."
. "$repo/bin/askpass.sh"
[ -t 0 ] || [ "$yes" = 1 ] || [ "$dry" = 1 ] || die "No terminal to answer questions in: use --yes with --keyboard, --primary and --ly or --no-ly."

ask() {  # ask <question> <default>  -> the answer, or the default
    local a=""
    [ "$yes" = 1 ] || [ "$dry" = 1 ] || read -rp "  $1 [$2]: " a
    echo "${a:-$2}"
}

default_keyboard() {
    local l k
    l="$(sed -n 's/^XKBLAYOUT="\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' /etc/vconsole.conf 2>/dev/null || true)"
    if [ -z "$l" ]; then
        k="$(sed -n 's/^KEYMAP="\{0,1\}\([a-z]*\).*/\1/p' /etc/vconsole.conf 2>/dev/null || true)"
        case "$k" in uk) l=gb ;; ??) l="$k" ;; *) l=us ;; esac
    fi
    echo "$l"
}

monitors() {  # connected outputs by the names Hyprland uses (DP-1, HDMI-A-1, eDP-1)
    local s n
    for s in /sys/class/drm/card*-*/status; do
        [ -r "$s" ] && [ "$(cat "$s")" = connected ] || continue
        n="$(basename "$(dirname "$s")")"
        echo "${n#card*-}"
    done
}

cat <<BANNER

  ${B}dotfiles${R}  ${DIM}Hyprland + Quickshell on an endless desktop${R}

  Installing from ${B}$repo${R}
  The desktop runs from this folder, so don't move or delete it afterwards.
  ${YEL}AI-made:${R} an AI wrote this. Read the scripts before running them; use at your own risk.

BANNER

# ---- checks, before anything is changed
printf '%sChecks%s\n' "$B" "$R"
ok "$(. /etc/os-release 2>/dev/null && echo "${PRETTY_NAME:-pacman found}"), user $(id -un)"
if command -v curl >/dev/null && curl -fsS --max-time 8 -o /dev/null https://archlinux.org; then ok "internet"
else warn "archlinux.org didn't answer: the downloads will fail without internet"; fi
free=$(df -Pk "$HOME" | awk 'NR==2 {print int($4 / 1048576)}')
if [ "$free" -ge 8 ]; then ok "${free} GB free"; else warn "only ${free} GB free in $HOME: packages and building need about 8 GB"; fi

# ---- questions first, so the long part runs on its own
found="$(monitors | tr '\n' ' ')"
if [ ! -f "$mine/local.lua" ]; then
    keyboard="${keyboard:-$(ask "Keyboard layout (us, cz, de, ... or two like us,cz: Alt+Shift switches)" "$(default_keyboard)")}"
    [[ "$keyboard" =~ ^[a-z]+(,[a-z]+)*$ ]] || die "not a keyboard layout: $keyboard"
fi
if [ -z "$primary" ] && [ ! -s "$mine/primary" ]; then
    first="${found%% *}"
    if [ "$(wc -w <<< "$found")" -gt 1 ]; then
        echo "  Connected monitors: $found"
        primary="$(ask "Main monitor (its wallpaper sets the colours)" "$first")"
    else
        primary="$first"
    fi
fi
if [ -z "$ly" ]; then
    case "$(ask "Install the animated login screen (ly)? It replaces your current one (y/n)" y)" in [yY]*) ly=y ;; *) ly=n ;; esac
fi

# ---- the plan; on a first install, one last chance to stop
first_run=0
[ -f "$mine/local.lua" ] || first_run=1
cat <<PLAN

${B}This will${R}
  1. update the system and install the packages in packages.txt, plus your graphics driver
  2. install the Rubik font
  3. build hypr-canvas, the endless desktop
  4. write this machine's settings in $mine$([ "$first_run" = 1 ] && echo " (keyboard: $keyboard${primary:+, main monitor: $primary})" || echo " (yours are kept)")
  5. link the config; your old Hyprland, kitty and fish files are kept as *.before-hyprland-config
  6. set a dark app theme and turn on Bluetooth
  7. $([ "$ly" = y ] && echo "replace your login screen with ly" || echo "leave your login screen as it is")
PLAN
if [ "$dry" = 1 ]; then printf '\n%sDry run: nothing was changed.%s\n' "$DIM" "$R"; exit 0; fi
if [ "$first_run" = 1 ] && [ "$yes" = 0 ]; then
    case "$(ask "Continue? (y/n)" y)" in [yY]*) ;; *) echo "Nothing was changed."; exit 0 ;; esac
fi

# ---- packages
say "Packages (full system update first, as Arch requires)"
mapfile -t want < <(sed 's/#.*//' "$repo/packages.txt" | awk 'NF {print $1}')

# graphics drivers, from the cards in this machine
vendors="$(cat /sys/class/drm/card*/device/vendor 2>/dev/null | sort -u || true)"
grep -q 0x1002 <<< "$vendors" && want+=(mesa vulkan-radeon)
grep -q 0x8086 <<< "$vendors" && want+=(mesa vulkan-intel intel-media-driver)
if grep -q 0x10de <<< "$vendors" && ! command -v nvidia-smi >/dev/null; then
    if pacman -Qq linux >/dev/null 2>&1 &&
       [[ "$(ask "NVIDIA card without NVIDIA's driver. Install nvidia-open (GTX 16 / RTX 20 or newer) (y/n)" y)" == [yY]* ]]; then
        want+=(nvidia-open nvidia-utils)
    else
        warn "NVIDIA driver not installed. See https://wiki.archlinux.org/title/NVIDIA"
    fi
fi

# keep what already provides a package (quickshell-git for quickshell, rustup for rust)
command -v cargo >/dev/null && mapfile -t want < <(printf '%s\n' "${want[@]}" | grep -vx rust)
mapfile -t need < <(pacman -T "${want[@]}" || true)
confirm=()
[ "$yes" = 1 ] && confirm=(--noconfirm)
sudo pacman -Syu --needed "${confirm[@]}" "${need[@]}"

# ---- font
say "Rubik font"
mkdir -p "$data/fonts/hyprland-config"
cp "$repo"/fonts/*.ttf "$repo/fonts/OFL.txt" "$data/fonts/hyprland-config/"
fc-cache -f "$data/fonts" >/dev/null
echo "installed in $data/fonts/hyprland-config"

# ---- hypr-canvas
say "hypr-canvas (the endless desktop; compiling takes a minute)"
rc=0; "$repo/hypr-canvas/build.sh" || rc=$?
case "$rc" in
    0) ;;
    3) warn "The zoom plugin didn't build: panning works, but no zoom, corner resize or window snapping." ;;
    *) die "hypr-canvas failed to install (the endless desktop needs it). Fix the error above and run ./setup.sh again." ;;
esac

# ---- this machine's settings (never overwritten)
say "This machine's settings: $mine"
mkdir -p "$mine"
if [ ! -f "$mine/local.lua" ]; then
    options=""
    [[ "$keyboard" == *,* ]] && options="grp:alt_shift_toggle"
    cat > "$mine/local.lua" <<LUA
-- This machine's settings for hyprland-config. Written once by setup.sh; yours to edit.
-- Loaded after the main config. To apply changes, log out (Super+M) and back in.
-- Monitors connected when this was written: ${found:-none found}   (list them: hyprctl monitors)

hl.config({ input = { kb_layout = "$keyboard", kb_options = "$options" } })

-- Monitors work as they are (best mode, placed left to right). To arrange them yourself, one line each:
-- hl.monitor({ output = "DP-1", mode = "1920x1080@144", position = "0x0", scale = 1 })
-- hl.monitor({ output = "HDMI-A-1", mode = "1920x1080@60", position = "1920x0", scale = 1, transform = 1 })  -- vertical

-- Touchpad scrolling like on a phone:
-- hl.config({ input = { touchpad = { natural_scroll = true } } })

-- Slower or faster mouse (-1 to 1):
-- hl.config({ input = { sensitivity = -0.3 } })
LUA
    echo "wrote $mine/local.lua (keyboard: $keyboard)"
else
    echo "kept your $mine/local.lua"
fi
if [ -n "$primary" ]; then echo "$primary" > "$mine/primary"; echo "main monitor: $primary"; fi

# ---- link the config
say "Config"
"$repo/install.sh"

# ---- GTK apps: dark, Papirus icons
say "App theme"
gs() {
    if [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then gsettings set org.gnome.desktop.interface "$1" "$2"
    else dbus-run-session -- gsettings set org.gnome.desktop.interface "$1" "$2"; fi
}
{ gs color-scheme prefer-dark && gs gtk-theme adw-gtk3-dark && gs icon-theme Papirus-Dark && echo "dark theme, Papirus icons"; } ||
    warn "Couldn't set the GTK theme. In the desktop run: gsettings set org.gnome.desktop.interface color-scheme prefer-dark"

# ---- services
say "Services"
if [ -d /run/systemd/system ]; then
    sudo systemctl enable --now bluetooth.service || warn "bluetooth.service didn't start"
    # monitor brightness over DDC/CI (bar slider): ddcutil loads i2c-dev at boot, this is for now
    sudo modprobe i2c-dev || true
    systemctl is-active --quiet NetworkManager ||
        warn "NetworkManager isn't running, so the bar's network settings window won't manage your connection (INSTALL.md)."
else
    echo "no systemd here, skipped"
fi

# ---- login screen
say "Login screen"
if [ "$ly" = y ]; then
    "$repo/ly/install.sh" || { ly=failed; warn "The login screen failed to install; everything else is fine. Try again with: $repo/ly/install.sh"; }
else
    echo "left as it is (add it later with $repo/ly/install.sh)"
fi

printf '\n%sDone%s in %d min %d s.\n' "$GRN$B" "$R" $((SECONDS / 60)) $((SECONDS % 60))
if [ "${#warnings[@]}" -gt 0 ]; then
    echo "Look at these:"
    printf '  - %s\n' "${warnings[@]}"
fi
if [ "$ly" = y ]; then
    echo "Reboot (systemctl reboot), pick the Hyprland session on the login screen and log in."
else
    echo "Reboot (systemctl reboot), log in, and start the desktop with: start-hyprland"
fi
echo "Super+/ shows all the keys. Super+Q opens a terminal, Super+Space the launcher."
