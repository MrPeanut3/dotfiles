# Credits

This repo stands on other people's work. Thank you.

The MIT licence in [LICENSE](LICENSE) covers what was written for this repo. **It does not cover** the things below:
each keeps its own licence and authors.

## Included in this repo

| What | Where | By | Licence |
|---|---|---|---|
| [Rubik](https://github.com/googlefonts/rubik) font | `fonts/` | The Rubik Project Authors | [SIL OFL 1.1](fonts/OFL.txt) |
| [Phosphor](https://phosphoricons.com) icons (bold) | `quickshell/icons/`, `quickshell/Icons.qml` | Phosphor Icons | [MIT](quickshell/icons/LICENSE) |
| Emoji list, made from `emoji-test.txt` | `quickshell/data/emoji.tsv` | [Unicode, Inc.](https://unicode.org) | [Unicode License](https://www.unicode.org/license.txt) |
| Patches for [hypr-canvas](https://github.com/racconrad/hypr-canvas), which is downloaded and built at install | `hypr-canvas/` | hypr-canvas contributors (the original) | MIT, below |
| Build recipe for [ly](https://codeberg.org/fairyglade/ly) and one patch to it | `ly/pkg/` | adapted from [Arch Linux's package](https://gitlab.archlinux.org/archlinux/packaging/packages/ly); ly by fairyglade and contributors | ly: WTFPL |
| Login screen animation | `ly/wheel.dur` | redrawn as animated ASCII from a painting found on a wallpaper site. **Artist unknown to us** | not ours, not covered by MIT |

If the painting is yours, or you know whose it is, open an issue: it will be credited or removed.

## Installed from Arch and used

| Project | Used for | Licence |
|---|---|---|
| [Hyprland](https://github.com/hyprwm/Hyprland), [hyprsunset](https://github.com/hyprwm/hyprsunset), xdg-desktop-portal-hyprland | the compositor, night light, portals | BSD-3-Clause |
| [Quickshell](https://quickshell.org) | the whole shell | LGPL-3.0 |
| [ly](https://codeberg.org/fairyglade/ly), [kmscon](https://github.com/kmscon/kmscon) | login screen | WTFPL, MIT |
| [kitty](https://github.com/kovidgoyal/kitty), [fish](https://fishshell.com) | terminal and shell | GPL-3.0, GPL-2.0 |
| [fzf](https://github.com/junegunn/fzf), [eza](https://github.com/eza-community/eza), [zoxide](https://github.com/ajeetdsouza/zoxide), [fastfetch](https://github.com/fastfetch-cli/fastfetch), [lazygit](https://github.com/jesseduffield/lazygit) | terminal tools (fastfetch draws the Arch logo) | their own |
| [grim](https://gitlab.freedesktop.org/emersion/grim), [slurp](https://github.com/emersion/slurp), [satty](https://github.com/gabm/satty), [gpu-screen-recorder](https://git.dec05eba.com/gpu-screen-recorder) | screenshots and recording | their own |
| [wl-clipboard](https://github.com/bugaevc/wl-clipboard), [cliphist](https://github.com/sentriz/cliphist), [Qalculate!](https://qalculate.github.io), [jq](https://jqlang.org) | clipboard, calculator, plumbing | their own |
| [Pillow](https://python-pillow.org), [NumPy](https://numpy.org), [ImageMagick](https://imagemagick.org) | colours and ASCII wallpapers | their own |
| [PipeWire](https://pipewire.org) filter-chain, [WirePlumber](https://gitlab.freedesktop.org/pipewire/wireplumber) | Music's equalizer, the volume and device menus | MIT |
| [Papirus](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme), [adw-gtk3](https://github.com/lassekongo83/adw-gtk3), [JetBrains Mono](https://www.jetbrains.com/lp/mono/) Nerd Font, [Noto](https://fonts.google.com/noto) | icons, theme, fonts | their own |
| [Firefox](https://www.mozilla.org/firefox/), [Nautilus](https://apps.gnome.org/Nautilus/), [btop](https://github.com/aristocratos/btop), [nvtop](https://github.com/Syllo/nvtop), [Mission Center](https://missioncenter.io), [Blueman](https://github.com/blueman-project/blueman) | apps | their own |

The full list is [packages.txt](packages.txt).

## Services

Music asks [Spotify's Web API](https://developer.spotify.com/documentation/web-api) for your library and to control playback,
and [LRCLIB](https://lrclib.net) for synced lyrics (it sends the song's title, artist, album and length). Its Spotify
code started as a port of [Pluck](https://github.com/MrPeanut3/pluck), by the same author.

## Ideas

- [lilith](https://github.com/ohto121/lilith) by ohto121: a video of its desktop inspired the fractal wallpapers that move with the desktop.

## AI

Written with [Claude Code](https://claude.com/claude-code) (Anthropic). See the warning in the [README](README.md).

## hypr-canvas licence

```text
MIT License

Copyright (c) 2026 hypr-canvas contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
