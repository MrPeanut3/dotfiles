# Setup prompt for Claude Code

On your Arch Linux PC, install Claude Code (`curl -fsSL https://claude.ai/install.sh | bash`), start `claude` and paste:

```text
Set up these dotfiles on this PC: https://github.com/MrPeanut3/dotfiles
Clone them to ~/dotfiles (install git first if it's missing) and keep that folder there,
the desktop runs from it.

1. Read README.md, INSTALL.md, setup.sh, install.sh, update.sh and ly/install.sh.
2. Check this PC: Arch Linux, internet, sudo, GPU, connected monitors, keyboard layout,
   current login screen. If Arch isn't installed yet, walk me through INSTALL.md steps 1-2.
   Tell me about any problems, and which of my configs will be replaced, before we start.
3. setup.sh needs my sudo password and asks questions, so don't run it yourself. Tell me to
   run this in a normal terminal, then read the log:
   cd ~/dotfiles && ./setup.sh 2>&1 | tee ~/dotfiles-setup.log
4. Fix anything that failed (setup.sh is safe to run again). Don't reboot without asking.
5. After the reboot, check with me that the bar, wallpaper, Super+Q, Super+Space and
   Super+arrows work. Put my own settings in ~/.config/hyprland-config/, not in ~/dotfiles,
   so updates keep working.
```

Later, to get updates: `~/dotfiles/update.sh`.
