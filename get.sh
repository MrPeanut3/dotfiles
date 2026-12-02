#!/bin/bash
# One line from a plain Arch Linux login to this desktop:
#   bash <(curl -fsSL https://raw.githubusercontent.com/MrPeanut3/dotfiles/main/get.sh)
# It installs git, puts these dotfiles in ~/dotfiles (or updates them there) and runs ./setup.sh.
# Options are passed on to setup.sh (see ./setup.sh --help), e.g. ... get.sh) --dry-run
# $DOTFILES_DIR: another folder. $DOTFILES_URL: another repo.
set -euo pipefail

main() {   # a function, so a half-downloaded script runs nothing
    local url="${DOTFILES_URL:-https://github.com/MrPeanut3/dotfiles}"
    local dir="${DOTFILES_DIR:-$HOME/dotfiles}"
    die() { printf 'error: %s\n' "$*" >&2; exit 1; }

    [ "$EUID" -ne 0 ] || die "run this as your own user, not as root or with sudo."
    command -v pacman >/dev/null || die "this is for Arch Linux (or a distro with pacman and Arch's packages)."
    command -v sudo >/dev/null || die "sudo is missing. As root: pacman -S sudo, then add your user to the wheel group."

    if ! command -v git >/dev/null; then
        echo "Installing git ..."
        sudo pacman -Sy --needed --noconfirm git
    fi

    if [ -d "$dir/.git" ]; then
        [ -x "$dir/setup.sh" ] || die "$dir is some other git repository. Move it away, or set DOTFILES_DIR."
        echo "Updating $dir ..."
        git -C "$dir" pull --ff-only || die "couldn't update $dir (files changed by hand?). See: git -C $dir status"
    elif [ -e "$dir" ] && [ -n "$(ls -A "$dir" 2>/dev/null)" ]; then
        die "$dir already exists and isn't these dotfiles. Move it away, or set DOTFILES_DIR."
    else
        echo "Downloading into $dir ..."
        git clone "$url" "$dir"
    fi

    # piped into bash, stdin is the script: hand setup.sh the keyboard back so it can ask its questions
    if [ ! -t 0 ] && { : < /dev/tty; } 2>/dev/null; then exec "$dir/setup.sh" "$@" < /dev/tty; fi
    exec "$dir/setup.sh" "$@"
}
main "$@"
