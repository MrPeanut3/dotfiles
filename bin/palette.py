#!/usr/bin/env python3
"""The desktop's colours, taken straight from a wallpaper's pixels (no Material tones, which turned a
black + red wallpaper into brown, pink and salmon).

  palette.py <image> [auto|dark|light]    print the shell colours as JSON (previews); with a theme, that one counts instead of the saved one
  palette.py <image> --write <dir>    also write colours.json, colours.lua, kitty.conf and gtk.css into <dir>;
                                      with colours of one's own (below) the image is not used and may be `-`
  palette.py --custom <#accent> [base]    print the colours made from an accent: base is `dark`, `light` or a hex colour

accent  the wallpaper's own strong colour: its most common saturated hue, at the lightness it mostly has
bg      the base: the wallpaper's hue, as deep and as saturated as the wallpaper is (a dark teal picture gives a
        deep teal base, not black); a bright wallpaper (median lightness > 0.62) gives a light base
fg      text, tinted with the same hue (dark on a light base)
muted   secondary text and inactive borders, tinted the same way
A black-and-white wallpaper gives only greys: nothing invents a colour that isn't there.

Settings > Appearance keeps the choice in ~/.config/hyprland-config/appearance.json ($HC_APPEARANCE overrides the file):
  "colours": { "source": "wallpaper", "mode": "auto" | "dark" | "light" }                         follow the wallpaper
  "colours": { "source": "custom", "accent": "#e5484d", "base": "dark" | "light" | "#1b2a3a" }     never mind the wallpaper
Without a mode there, ~/.config/hyprland-config/base counts: `light`, `dark`, `auto` (the default) or a hex colour, which
becomes the base, and the rest follows from it (accent still from the wallpaper).
"""
import colorsys
import io
import json
import os
import subprocess
import sys
from pathlib import Path


def hex_(rgb):
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(c * 255))) for c in rgb)


def hls(h, l, s):
    return colorsys.hls_to_rgb(h % 1.0, max(0.0, min(1.0, l)), max(0.0, min(1.0, s)))


def luminance(rgb):
    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (lin(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    la, lb = sorted((luminance(a), luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def config():
    return Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "hyprland-config"


def rgb(text):
    """'#1b2a3a' (the # may be missing) as (r, g, b), or None."""
    s = str(text).strip().lstrip("#")
    try:
        return tuple(int(s[i:i + 2], 16) / 255 for i in (0, 2, 4)) if len(s) == 6 else None
    except ValueError:
        return None


def base_of(text):
    """'light', 'dark', a colour, or None for anything else (auto)."""
    s = str(text).strip().lower()
    return s if s in ("light", "dark") else rgb(s)


def chosen():
    """The colours part of appearance.json; {} without one."""
    try:
        c = json.loads(Path(os.environ.get("HC_APPEARANCE") or config() / "appearance.json").read_text())["colours"]
        return c if isinstance(c, dict) else {}
    except (OSError, ValueError, KeyError, TypeError):
        return {}


def base_choice():
    """The base picked by hand for every wallpaper: 'light', 'dark', a colour, or None (auto)."""
    mode = chosen().get("mode")
    if mode:
        return base_of(mode)
    try:
        return base_of((config() / "base").read_text().split()[0])
    except (OSError, IndexError):
        return None


def still(path):
    """A picture of the wallpaper: itself, or a frame of a video."""
    if Path(path).suffix.lower() not in (".mp4", ".webm", ".mkv", ".mov"):
        return path
    for at in ("1", "0"):
        r = subprocess.run(["ffmpeg", "-v", "error", "-ss", at, "-i", str(path), "-frames:v", "1", "-vf", "scale=640:-2", "-f", "image2pipe", "-c:v", "png", "-"],
                           capture_output=True, timeout=60)
        if r.stdout:
            return io.BytesIO(r.stdout)
    raise SystemExit(f"no picture in {path}")


def own_choice(path):
    """The accent and base picked for this one wallpaper in Wallpaper Studio: (rgb or None, 'light' / 'dark' / None)."""
    try:
        c = json.loads((config() / "wallpapers" / "library.json").read_text())[str(Path(path).resolve())]["colours"]
    except (OSError, ValueError, KeyError, TypeError):
        return None, None
    return rgb(c.get("accent", "")), c.get("base") if c.get("base") in ("light", "dark") else None


def lighten_for(c, bg, need=3.5):
    """Raise an accent's lightness until it stands out from a dark base."""
    h, l, s = colorsys.rgb_to_hls(*c)
    while contrast(c, bg) < need and l < 0.9:
        l += 0.03
        c = hls(h, l, s)
    return c


def darken_for(c, bg, need=3.5):
    """Lower an accent's lightness until it stands out from a light base."""
    h, l, s = colorsys.rgb_to_hls(*c)
    while contrast(c, bg) < need and l > 0.1:
        l -= 0.03
        c = hls(h, l, s)
    return c


def palette(path, theme=None):
    """The colours of a wallpaper, with the saved theme or the given one."""
    from PIL import Image
    im = Image.open(still(path)).convert("RGB")
    im.thumbnail((320, 320))
    data = im.get_flattened_data() if hasattr(im, "get_flattened_data") else im.getdata()
    px = [(r / 255, g / 255, b / 255) for r, g, b in data]
    hl = [colorsys.rgb_to_hls(*p) for p in px]  # (h, l, s)

    # saturated, not too dark or light: the colour the wallpaper is "about"
    vivid = [(h, l, s) for h, l, s in hl if s > 0.35 and 0.12 < l < 0.85]
    colourful = len(vivid) > 0.02 * len(hl)
    if colourful:
        bins = [0.0] * 36
        for h, l, s in vivid:
            bins[int(h * 36) % 36] += s
        top = max(range(36), key=lambda i: bins[i])
        near = [(h, l, s) for h, l, s in vivid if min(abs(int(h * 36) - top), 36 - abs(int(h * 36) - top)) <= 1]
        hue = sorted(h for h, _, _ in near)[len(near) // 2]
        light = sorted(l for _, l, _ in near)[int(len(near) * 0.85)]  # strong, not the darkest shade
        sat = sorted(s for _, _, s in near)[len(near) // 2]
        accent = hls(hue, max(light, 0.38), max(sat, 0.55))
        tint = min(sat, 0.9)
    else:  # muted or grey: a light accent from the wallpaper's own tones, tinted only as much as it is
        mids = [(h, l, s) for h, l, s in hl if 0.12 < l < 0.95] or [(0.0, 0.75, 0.0)]
        tinted = [(h, l, s) for h, l, s in mids if s > 0.06]
        if len(tinted) > 0.2 * len(mids):
            bins = [0.0] * 36
            for h, l, s in tinted:
                bins[int(h * 36) % 36] += s
            top = max(range(36), key=lambda i: bins[i])
            near = [h for h, l, s in tinted if min(abs(int(h * 36) - top), 36 - abs(int(h * 36) - top)) <= 1]
            hue = sorted(near)[len(near) // 2]
            tint = min(sorted(s for _, _, s in tinted)[len(tinted) // 2], 0.35)
        else:
            hue, tint = 0.0, 0.0
        light = sorted(l for _, l, _ in mids)[int(len(mids) * 0.8)]
        accent = hls(hue, max(light, 0.62), tint)

    picked, own_base = own_choice(path)
    if picked:                                          # an accent chosen by hand: the rest follows from its hue
        h, _, s = colorsys.rgb_to_hls(*picked)
        accent, hue, tint = picked, h, min(s, 0.9)
    wl = sorted(l for _, l, _ in hl)[len(hl) // 2]  # how bright the wallpaper is, overall
    return build(hue, tint, accent, wl, own_base or (base_of(theme) if theme else base_choice()))


def custom(accent, base):
    """The colours made from an accent and a base ('light', 'dark' or a colour), without any wallpaper."""
    h, _, s = colorsys.rgb_to_hls(*accent)
    if not isinstance(base, tuple):
        return build(h, min(s, 0.9), accent, 0.75 if base == "light" else 0.15, base or "dark")
    # text has to stay readable: a middling background moves, as little as it takes, to the side it is closer to
    bh, bl, bs = colorsys.rgb_to_hls(*base)
    bright = luminance(base) > 0.3
    bl = max(bl, 0.51) if bright else min(bl, 0.5)
    while True:
        p = build(h, min(s, 0.9), accent, 0.75 if bright else 0.15, hls(bh, bl, bs))
        if (contrast(p["fg"], p["bg"]) >= 7 and contrast(p["muted"], p["bg"]) >= 3.5) or not 0 < bl < 1:
            return p
        bl += 0.01 if bright else -0.01


def build(hue, tint, accent, wl, forced):
    """Everything from the hue, how strong it is, the accent, the wallpaper's lightness and a base picked by hand (or None)."""
    light = wl > 0.62
    bg_hue, bg_tint = hue, tint
    if isinstance(forced, tuple):  # a colour picked as the base: take its hue, saturation and lightness
        bh, bl, bs = colorsys.rgb_to_hls(*forced)
        light = bl > 0.5
        bg_hue, bg_tint = bh, bs
        bg = forced
    elif forced in ("light", "dark"):
        light = forced == "light"
    if not isinstance(forced, tuple):
        # a deeper, more saturated base for a coloured wallpaper; a grey one stays grey
        if light:
            bg = hls(hue, 0.88 + 0.07 * min(1.0, (wl - 0.4)), min(0.75, tint * 0.9))
        else:
            bg = hls(hue, 0.045 + 0.20 * min(wl, 0.5), min(0.5, 0.12 + tint * 0.5) if tint > 0.05 else 0.0)
    t = min(bg_tint, 0.9) if tint > 0.05 or isinstance(forced, tuple) else 0.0
    if light:
        fg = hls(bg_hue, 0.11, t * 0.55)
        muted = hls(bg_hue, 0.40, t * 0.30)
        accent = darken_for(accent, bg)
    else:
        fg = hls(bg_hue, 0.90, t * 0.45)
        muted = hls(bg_hue, 0.62, t * 0.28)
        accent = lighten_for(accent, bg)
    # the outline round panels, the bar and focused windows: the wallpaper's hue, bright and clearly coloured
    # (light on a dark base, dark on a light one); grey for a grey wallpaper
    outline = hls(bg_hue, 0.20 if light else (0.72 if t > 0.05 else 0.88), min(0.85, t))
    on_accent = fg if contrast(accent, fg) >= contrast(accent, bg) else bg
    return {"hue": hue, "tint": tint, "accent": accent, "bg": bg, "fg": fg, "muted": muted, "onAccent": on_accent, "outline": outline,
            "light": light}


# ANSI slots 1-6 keep their meaning (red, green, yellow, blue, magenta, cyan): ls, git, errors and
# btop rely on telling them apart. Lukas (2026-11-30): the hue-only version left the terminal black and white.
ANSI_HUES = [0.01, 0.31, 0.11, 0.59, 0.84, 0.50]
PULL = 0.20  # how far each colour leans toward the wallpaper's hue (0 = plain ANSI)


def lean(base, toward, amount):
    d = (toward - base + 0.5) % 1.0 - 0.5  # shortest way round the colour wheel
    return base + d * amount


def term_base(p):
    """The terminal's own background, text and muted text: always dark. Same as the shell's on a dark base."""
    if not p["light"]:
        return p["bg"], p["fg"], p["muted"]
    h, t = p["hue"], min(p["tint"], 0.9) if p["tint"] > 0.05 else 0.0
    return hls(h, 0.045, t * 0.4), hls(h, 0.90, t * 0.45), hls(h, 0.62, t * 0.28)


def terminal(p):
    """16 terminal colours: real ANSI hues, soft enough for a near-black bg, leaning a little toward the wallpaper."""
    h, t = p["hue"], p["tint"]
    pull = PULL if t > 0.05 else 0.0
    hues = [lean(b, h, pull) for b in ANSI_HUES]
    ln, lb = 0.62, 0.72  # the terminal is always dark, even on a light base
    normal = [hls(x, ln, 0.58) for x in hues]
    bright = [hls(x, lb, 0.65) for x in hues]
    tb, tf, tm = term_base(p)
    cols = {0: tb, 7: tf, 8: tm, 15: tf}
    for i in range(6):
        cols[1 + i] = normal[i]
        cols[9 + i] = bright[i]
    return cols


def write(p, d):
    d = Path(d)
    d.mkdir(parents=True, exist_ok=True)
    five = {k: hex_(p[k]) for k in ("bg", "fg", "muted", "accent", "onAccent", "outline")}
    (d / "colours.json").write_text(json.dumps({**five, "mode": "light" if p["light"] else "dark"}, indent=2) + "\n")
    shadow = hex_(mix(p["bg"], (0, 0, 0), 0.75))  # a dark shadow with the base's tint
    lua = "".join(f'    {k:<7} = "{five[k][1:]}",\n' for k in ("bg", "fg", "muted", "accent", "outline"))
    lua += f'    shadow  = "{shadow[1:]}",\n'
    (d / "colours.lua").write_text("-- Generated from the wallpaper by bin/palette.py (hyprland-config). Do not edit.\nreturn {\n" + lua + "}\n")
    tb, tf, tm = term_base(p)
    tacc = lighten_for(p["accent"], tb) if p["light"] else p["accent"]
    k = ["# Generated from the wallpaper by bin/palette.py (hyprland-config). Do not edit.",
         f"foreground {hex_(tf)}", f"background {hex_(tb)}", f"cursor {hex_(tacc)}",
         f"cursor_text_color {hex_(tb)}", f"selection_background {hex_(tacc)}",
         f"selection_foreground {hex_(tb)}", f"url_color {hex_(tacc)}",
         f"active_border_color {hex_(tacc)}"]
    k += [f"color{i} {hex_(c)}" for i, c in sorted(terminal(p).items())]
    (d / "kitty.conf").write_text("\n".join(k) + "\n")
    (d / "gtk.css").write_text(gtk(p, five))


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def gtk(p, five):
    """libadwaita's colour variables from the wallpaper, then the repo's gtk/gtk.css (the blocky style)."""
    fg = p["fg"]
    rgba = lambda c, a: "rgba(%d, %d, %d, %.2f)" % (*(round(x * 255) for x in c), a)
    acc = p["accent"]
    raised, popover = hex_(mix(mix(p["bg"], fg, 0.04), acc, 0.07)), hex_(mix(mix(p["bg"], fg, 0.07), acc, 0.10))
    line = rgba(mix(p["outline"], p["bg"], 0.5), 0.35)
    v = {
        "window-bg-color": five["bg"], "window-fg-color": five["fg"],
        "view-bg-color": five["bg"], "view-fg-color": five["fg"],
        "headerbar-bg-color": five["bg"], "headerbar-fg-color": five["fg"],
        "headerbar-backdrop-color": five["bg"], "headerbar-border-color": five["outline"],
        "headerbar-shade-color": line,
        "sidebar-bg-color": raised, "sidebar-fg-color": five["fg"], "sidebar-backdrop-color": raised,
        "sidebar-border-color": line, "sidebar-shade-color": "rgba(0, 0, 0, 0.25)",
        "secondary-sidebar-bg-color": raised, "secondary-sidebar-fg-color": five["fg"],
        "secondary-sidebar-backdrop-color": raised, "secondary-sidebar-border-color": line,
        "card-bg-color": rgba(acc, 0.08), "card-fg-color": five["fg"],
        "popover-bg-color": popover, "popover-fg-color": five["fg"],
        "dialog-bg-color": popover, "dialog-fg-color": five["fg"],
        "thumbnail-bg-color": popover, "thumbnail-fg-color": five["fg"],
        "accent-bg-color": five["accent"], "accent-fg-color": five["onAccent"], "accent-color": five["accent"],
        "border-color": line, "hc-outline": five["outline"], "hc-hover": rgba(acc, 0.16),
    }
    style = (Path(__file__).resolve().parent.parent / "gtk" / "gtk.css").read_text()
    return ("/* Generated from the wallpaper by bin/palette.py (hyprland-config). Do not edit: change gtk/gtk.css. */\n"
            ":root {\n" + "".join(f"    --{k}: {c};\n" for k, c in v.items()) + "}\n\n" + style)


if __name__ == "__main__":
    args = sys.argv[1:]
    if args[:1] == ["--custom"] and len(args) in (2, 3) and rgb(args[1]):
        p = custom(rgb(args[1]), base_of(args[2]) if len(args) == 3 else None)
    elif len(args) == 1 and not args[0].startswith("-"):
        p = palette(args[0])
    elif len(args) == 2 and args[1] in ("auto", "dark", "light"):
        p = palette(*args)
    elif len(args) == 3 and args[1] == "--write":
        own = chosen()
        if own.get("source") == "custom" and rgb(own.get("accent", "")):
            p = custom(rgb(own["accent"]), base_of(own.get("base", "")))
        elif args[0] == "-":
            sys.exit("no wallpaper set")
        else:
            p = palette(args[0])
        write(p, args[2])
    else:
        sys.exit(__doc__)
    print(json.dumps({k: hex_(p[k]) for k in ("bg", "fg", "muted", "accent", "onAccent", "outline")}))
