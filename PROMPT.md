# Setup prompt for Claude Code

Claude runs the whole setup. Your sudo password goes into a popup window (askpass), never into the chat.

## Before the prompt (fresh Arch)

Install Arch with [INSTALL.md](INSTALL.md) steps 1-2 and log in. On Wi-Fi, connect with `nmtui`.

The popup and Claude's login need a graphical session, so get a plain one first:

    sudo pacman -Syu --needed hyprland kitty zenity firefox git ttf-jetbrains-mono-nerd

NVIDIA card (GTX 16 / RTX 20 or newer): also `sudo pacman -S nvidia-open nvidia-utils`. Then:

    reboot

Log in on the text screen, run `start-hyprland`, press Super+Q for a terminal and run:

    curl -fsSL https://claude.ai/install.sh | bash
    mkdir -p ~/.local/bin
    printf '#!/bin/sh\nexec zenity --password --title="${1:-sudo password}" 2>/dev/null\n' > ~/.local/bin/sudo-askpass
    chmod +x ~/.local/bin/sudo-askpass
    export SUDO_ASKPASS="$HOME/.local/bin/sudo-askpass" PATH="$HOME/.local/bin:$PATH"
    claude

(Already have askpass? Skip the three askpass lines, just have `SUDO_ASKPASS` set.) Log in to Claude
(Firefox opens), then paste:

## The prompt

```text
Set up these dotfiles on this PC: https://github.com/MrPeanut3/dotfiles
This is Arch Linux and askpass works: use `sudo -A` for your own sudo commands, never ask me
for the password in chat. The setup scripts use askpass by themselves when you run them.

1. Clone to ~/dotfiles and keep that folder there, the desktop runs from it.
2. Read README.md, INSTALL.md, setup.sh, install.sh, update.sh, bin/askpass.sh and ly/install.sh.
3. Check this PC: internet, GPU and driver, connected monitors, keyboard layout, current login
   screen. Tell me about problems and which of my configs will be replaced. Ask me for my
   keyboard layout, main monitor and whether I want the ly login screen, then start.
4. Run it yourself, in the background because it can take over 10 minutes, and follow the log:
   cd ~/dotfiles && env -u HYPRLAND_INSTANCE_SIGNATURE ./setup.sh --yes --keyboard <layout> \
     --primary <monitor> <--ly or --no-ly> > ~/dotfiles-setup.log 2>&1
   Warn me first: a few password popups will appear during the run, one can come late.
5. Check the end of the log and fix anything that failed (setup.sh is safe to run again).
6. Add `set -gx SUDO_ASKPASS $HOME/.local/bin/sudo-askpass` (or my askpass path) to
   ~/.config/hyprland-config/shell.fish, so askpass keeps working in the new terminal.
7. Ask me before rebooting. After the reboot, check with me that the bar, wallpaper, Super+Q,
   Super+Space and Super+arrows work. My own settings go in ~/.config/hyprland-config/,
   never in ~/dotfiles, so updates keep working.
```

Later, to get updates: `~/dotfiles/update.sh`.
