# Sourced by setup.sh and ly/install.sh. Without a terminal to type in (Claude Code runs commands that way) and
# with SUDO_ASKPASS set, every sudo, also the ones makepkg runs itself, asks through the askpass window.
if [ ! -t 0 ] && [ -n "${SUDO_ASKPASS:-}" ] && [ -z "${HC_ASKPASS:-}" ]; then
    HC_ASKPASS="$(mktemp -d)"
    export HC_ASKPASS
    printf '#!/bin/sh\nexec %s -A "$@"\n' "$(command -v sudo)" > "$HC_ASKPASS/sudo"
    chmod 700 "$HC_ASKPASS/sudo"
    export PATH="$HC_ASKPASS:$PATH"
    trap 'rm -rf "$HC_ASKPASS"' EXIT
fi
