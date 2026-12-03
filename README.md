<div align="center">

# dotfiles

**A Hyprland desktop with its own Quickshell shell, on an endless desktop.**<br>
No workspaces: windows float where you put them and you move the view.

![Arch Linux](https://img.shields.io/badge/Arch_Linux-1793D1?style=flat-square&logo=archlinux&logoColor=white)
![Hyprland](https://img.shields.io/badge/Hyprland-0.57-58E1FF?style=flat-square&logo=hyprland&logoColor=black)
![Quickshell](https://img.shields.io/badge/Quickshell-QML-41CD52?style=flat-square&logo=qt&logoColor=white)

[Install](#install) · [Features](#features) · [Keys](#keys) · [Guide](docs/GUIDE.md) · [From an empty disk](INSTALL.md)

<img src="assets/desktop.jpg" alt="The desktop: top bar, two terminals and a live ASCII fractal wallpaper" width="100%">

</div>

> [!WARNING]
> **This project is AI-made.** The code, configs, patches and docs were written by an AI (Claude, through Claude Code)
> at the direction of the repo's owner. It has been used and tested on very few machines and has had no independent
> code review. The setup installs packages, replaces configs, patches a window manager plugin and can replace your
> login screen, with `sudo`. **Read the scripts before you run them**, keep backups, and use it at your own risk.

## Features

- **Endless desktop** (hypr-canvas): pan, zoom, an overview of everything, windows that never spawn on top of each other
- **A whole shell** in Quickshell: bar, launcher with calculator, emoji and clipboard, notifications, calendar, volume, tray, lock screen, power menu, screenshots and screen recording
- **Colours from the wallpaper:** shell, borders, terminal and GTK apps follow the picture
- **Live ASCII fractals:** wallpapers computed on the GPU that never end, move with the desktop and follow the mouse
- **Deep zooms:** scroll into Mandelbrot, Julia, Newton and other fractals, up to 25 powers of ten, as ASCII
- **Screen saver** that dives into a fractal, and an **Effects** page to tune it all
- **Animated login screen** (ly), optional

<table>
<tr>
<td width="50%"><img src="assets/wallpaper-pink.jpg" alt="A pink live ASCII fractal"></td>
<td width="50%"><img src="assets/wallpaper-red.jpg" alt="A red live ASCII fractal"></td>
</tr>
<tr>
<td align="center">Every colour on screen follows the wallpaper</td>
<td align="center">Make a new fractal in any colour from the picker</td>
</tr>
<tr>
<td><img src="assets/picker.jpg" alt="The wallpaper picker"></td>
<td><img src="assets/effects.jpg" alt="The Effects page"></td>
</tr>
<tr>
<td align="center">Wallpaper picker (Super+W)</td>
<td align="center">Effects and screen saver</td>
</tr>
<tr>
<td><img src="assets/launcher.jpg" alt="The launcher"></td>
<td><img src="assets/desktop.jpg" alt="Terminals on the desktop"></td>
</tr>
<tr>
<td align="center">Launcher (Super+Space)</td>
<td align="center">fish in kitty, with its own fastfetch</td>
</tr>
</table>

## Install

On Arch Linux, as your own user:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/MrPeanut3/dotfiles/main/get.sh)
```

That puts the files in `~/dotfiles` and runs the setup. It checks the system, asks for your keyboard layout, main monitor
and whether you want the login screen, shows what it is going to do and waits for your OK. Reboot when it's done.

To look first without changing anything, add `--dry-run` to the end of that line. Or do it by hand:

```bash
sudo pacman -S --needed git
git clone https://github.com/MrPeanut3/dotfiles ~/dotfiles
cd ~/dotfiles && ./setup.sh
```

> [!IMPORTANT]
> The setup replaces your Hyprland, kitty and fish configs. The old files are kept as `*.before-hyprland-config`,
> and `~/dotfiles/install.sh undo` puts them back.

| If you | Then |
|---|---|
| have no Arch yet | [INSTALL.md](INSTALL.md) starts from an empty disk |
| have Claude Code | paste the prompt in [PROMPT.md](PROMPT.md) |
| want the newest version | `~/dotfiles/update.sh` |
| want your old setup back | `~/dotfiles/install.sh undo` |

## Keys

| Keys | Does |
|---|---|
| Super+/ | show all the keys |
| Super+Q / Super+E / Super+B | terminal / files / Firefox |
| Super+Space | launcher |
| Super+C | close the window |
| Super+middle drag, Super+arrows | move around the desktop |
| Super+Tab | overview |
| Super+scroll | zoom while Super is held |
| Super+F | enlarge the window |
| Super+W | wallpaper picker and effects |
| Super+L | lock |
| Print / Shift+Print | screenshot / record the screen |

## Layout

| Folder / file | What |
|---|---|
| `get.sh` | the one-line installer |
| `setup.sh`, `packages.txt` | everything on a fresh Arch: packages, font, hypr-canvas, config, login screen |
| `update.sh` | pull the newest version and apply it |
| `install.sh` | only links the config (`undo` reverses it) |
| `quickshell/`, `hypr/`, `bin/`, `gtk/`, `terminal/`, `fonts/` | the desktop |
| `hypr-canvas/` | patches and `build.sh` for the endless desktop |
| `ly/` | the login screen |
| `docs/`, `assets/` | the guide and the screenshots |

A machine's own settings (monitors, keyboard) live outside the repo in `~/.config/hyprland-config/`.

## Credits and licence

Built on [Hyprland](https://hypr.land), [Quickshell](https://quickshell.org), [hypr-canvas](https://github.com/racconrad/hypr-canvas) (patched),
[ly](https://codeberg.org/fairyglade/ly), [Phosphor icons](https://phosphoricons.com), [Rubik](https://github.com/googlefonts/rubik) and many more:
**[CREDITS.md](CREDITS.md)** lists them with their licences.

[MIT](LICENSE) for what was written here. Bundled third-party files keep their own licences, and the painting behind the
login screen animation is not ours (see the credits).
