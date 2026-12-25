# Install from nothing

From an empty PC to this desktop: Arch Linux, Hyprland, the shell, the terminal and the login screen.
Takes about 30-45 minutes, most of it waiting.

**You need:** a 64-bit PC (UEFI), a USB stick of 2 GB or more and internet.
**It's made for:** a real PC (not a virtual machine) with a 1920x1080 or bigger screen and a mouse with a middle
button. Installing Arch **erases the disk you pick**, so back up first. Dual-booting with Windows is possible but
not covered here: follow https://wiki.archlinux.org/title/Dual_boot_with_Windows.

## 1. Make the Arch USB stick

1. Download the ISO from https://archlinux.org/download/.
2. Write it to the stick with Rufus (Windows), balenaEtcher (any system) or `dd` (Linux). This erases the stick.
3. In the PC's BIOS, turn **Secure Boot off**, then boot from the stick.

## 2. Install Arch

In the black terminal that appears:

Cable internet works by itself. For Wi-Fi:

    iwctl
    station wlan0 scan
    station wlan0 get-networks
    station wlan0 connect "Network name"
    exit

Check it (`ping -c 3 archlinux.org`), then start the guided installer:

    archinstall

Set these (names can differ a little between versions), leave the rest as it is:

| Setting | Choose |
|---|---|
| Mirrors / region | your country |
| Disk configuration | best-effort partitioning on the right disk, ext4 |
| Bootloader | the default |
| Authentication | add a user, and answer **yes** to "sudo / superuser" |
| Profile | **Minimal** |
| Audio | **Pipewire** |
| Network configuration | **Use NetworkManager** |
| Timezone | yours |

Choose **Install**. When it finishes, reboot and take the stick out.

## 3. Log in and get the files

You get a text login. Log in with your user. For Wi-Fi, run `nmtui` and pick your network. Then:

    sudo pacman -S --needed git
    git clone https://github.com/MrPeanut3/dotfiles ~/dotfiles
    cd ~/dotfiles

The desktop runs **from this folder**, so keep it where it is.

## 4. Run the setup

    ./setup.sh

(Steps 3 and 4 in one line: `bash <(curl -fsSL https://raw.githubusercontent.com/MrPeanut3/dotfiles/main/get.sh)`)

It asks for your keyboard layout, your main monitor (if you have several) and whether you want the login screen,
then your password for `sudo`, and does the rest: updates the system, installs the packages in `packages.txt` and
your graphics driver, the font, hypr-canvas (compiled here), the config, and the login screen (also compiled here
while Arch's `ly` is older than 1.5). Answer `y` when pacman asks to proceed.

If something fails, read the red or yellow lines, fix the cause and run `./setup.sh` again. It's safe to repeat.

    systemctl reboot

On the login screen choose the **Hyprland** session (not the "uwsm" one) with the left and right arrows, type your
password, press Enter. Without the login screen: log in on the text screen and type `start-hyprland`.

## 5. First steps

There are no workspaces: every window floats on one endless desktop per monitor, and you move the view.

| Keys | Does |
|---|---|
| Super+/ | show all the keys |
| Super+Q / Super+E / Super+B | terminal / files / Firefox |
| Super+Space | launcher (apps, commands, windows, emoji, calculator, clipboard) |
| Super+C | close the window |
| Super+drag / Super+right drag | move a window / resize it |
| Super+middle drag | move around the desktop |
| Super+arrows | jump to the next window that way |
| Super+Tab | overview of everything |
| Alt+Tab | next window |
| Super+scroll | zoom; it stays until you scroll back or press Super+Ctrl+0 |
| Super+F / Super+Alt+F | enlarge / fullscreen |
| Super+H | back to the start |
| Super+W | wallpaper picker (images in `~/Pictures/Wallpapers`; colours follow the main monitor's) |
| Super+L | lock |
| Print / Shift+Print | screenshot / record the screen |
| Super+M | log out |

More about the bar, screenshots, effects and the terminal: [docs/GUIDE.md](docs/GUIDE.md).

## Your own settings

Edit these; updating never overwrites them.

| File in `~/.config/hyprland-config/` | For |
|---|---|
| `local.lua` | monitors (position, refresh rate, rotation), keyboard, mouse, touchpad, your own key binds |
| `primary` | name of the main monitor |
| `shell.fish`, `kitty.conf` | extra terminal settings |
| `settings.json`, `appearance.json`, `keybinds.json` | written by the Settings window; fine to edit by hand too |
| `kmscon.conf` | login screen, e.g. `screen=[DP-2]disabled` to keep a second monitor dark; then run `ly/install.sh` |

After changing `local.lua`, log out (Super+M) and in. List monitor names with `hyprctl monitors`.
Check the file for mistakes with `HC_VERIFY=1 Hyprland --verify-config`.

## Updating

- **The system:** `sudo pacman -Syu`. When that updated **Hyprland**, run `~/dotfiles/hypr-canvas/build.sh`,
  then log out and in. If the plugin no longer builds, the desktop works without zoom, corner resize and window
  snapping until an update fixes it.
- **These dotfiles:** `~/dotfiles/update.sh` pulls the newest version and runs the setup again, then log out and
  in. Don't edit files inside `~/dotfiles`, or the update stops; use the files under "Your own settings".

## If something breaks

| Problem | Do |
|---|---|
| Black screen or the login screen doesn't come up | Ctrl+Alt+F3 (or F1), log in, `~/dotfiles/ly/install.sh undo`, reboot, `start-hyprland` |
| The login screen failed to install | its source site (codeberg.org) is sometimes down: run `~/dotfiles/ly/install.sh` later |
| Only Super+Q, Super+R and Super+M work | Hyprland's emergency mode: the config has an error. `HC_VERIFY=1 Hyprland --verify-config` shows it |
| No bar or wallpaper | in a terminal: `qs -c hyprland-config` and read the errors |
| Windows don't move with Super+arrows, no zoom | `~/dotfiles/hypr-canvas/build.sh`, log out and in |
| Stuck on the lock screen | Ctrl+Alt+F3, log in, `pkill -x Hyprland` |
| Back to how it was | `~/dotfiles/install.sh undo` (old files come back; packages stay installed) |

## Known limits

- The system menu shows GPU use for NVIDIA cards only (others say "n/a").
- No battery indicator: on a laptop, check the charge with `cat /sys/class/power_supply/BAT*/capacity`.
- The login screen's picture is drawn for 1920x1080; on other sizes it sits centred.
- Super + the mouse's side buttons (grow, shrink) need a mouse that has them.
