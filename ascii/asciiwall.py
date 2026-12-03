#!/usr/bin/env python3
"""asciiwall: bake an image or GIF into a detailed ASCII wallpaper pack.

    python asciiwall.py make <image|gif> [-o name.asciiwall] [--style match|ramp|halftone]
    python asciiwall.py fractal --color '#3aa0ff' [--seed N] [--kind deep|julia|...]   a random endless fractal in one colour
    python asciiwall.py fractal --color "#f98e09" --zoom                              a deep zoom (deepzoom.py; --kind picks the family)

A pack is a folder:
    manifest.json   size, style, parallax, frame rate ...
    glyphs.png      one pixel per cell = index into the atlas (grey 8 bit)
    colours.png     one pixel per cell = the cell's colour (RGB)
    atlas.png       every glyph in a row, white on black, drawn big so a shader can scale it
    source.png      the original picture, small (the desktop's colours come from it)
    overview.png    the whole canvas, small (for looking at it)
    preview.png     1920x1080 crop drawn the way the shader will (also the picker thumbnail)
Animated sources stack their frames downwards in glyphs.png / colours.png.
Packs are endless by default (edge: wrap, edges blended so the join is invisible); `asciiwall.py seamless <pack>` does that to an old pack.
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageSequence

RAMP = " .'`^\",:;Il!i><~+_-?][}{1)(|\\/tfjrxnuvczXYUJCLQ0OZmwqpdbkhao*#MW&8%B@$"
# glyphs for "match": symbols and a few dense characters. Letters are left out on purpose: in flat
# areas the matcher would fill whole fields with the same letter (rows of "mmmm") and it reads as text
MATCH_CHARS = list(" .'`^\",:;-_~=+*!|/\\()[]{}<>?1lIiTvxXYZ0OQ#%&8$@")
JITTER = {"formula": 0.06, "deep": 0.0, "julia": 0.03, "juliapow": 0.04, "newtonsin": 0.2, "sinejulia": 0.1}   # how far each cell of a live world strays from the base constant
SYMBOLS = " .'`,:;~-=+*!|/\\()[]{}<>?#%&$@"   # a ramp without letters: it reads as ASCII art, not as text
GAIN = 1.7  # glyph strokes cover about half a cell, so the renderer brightens them by this much
BIG = 2  # the atlas is drawn this many times bigger than a cell: at 1:1 the shader's bilinear sample is then an exact 2x2 average


def find_font(family):
    """Path of a monospace font file (fontconfig knows where it is)."""
    out = subprocess.run(["fc-match", "-f", "%{file}", family + ":mono"], capture_output=True, text=True)
    return out.stdout.strip()


def font_glyphs(chars, cw, ch, font_path):
    """Draw each character on a (cw*BIG, ch*BIG) canvas. Returns uint8 array (n, ch*BIG, cw*BIG)."""
    w, h = cw * BIG, ch * BIG
    size = 8
    font = ImageFont.truetype(font_path, size)
    # grow the font until one character is exactly as wide as a cell (monospace: all the same)
    while font.getlength("M") < w and size < 400:
        size += 1
        font = ImageFont.truetype(font_path, size)
    out = np.zeros((len(chars), h, w), np.uint8)
    for i, c in enumerate(chars):
        img = Image.new("L", (w, h), 0)
        ImageDraw.Draw(img).text((0, h // 2), c, fill=255, font=font, anchor="lm")
        out[i] = np.asarray(img)
    return out


def halftone_glyphs(cw, ch, steps=24):
    """Round dots that grow from nothing to filling the cell (the dot looks of the dither / halftone references)."""
    w, h = cw * BIG, ch * BIG
    yy, xx = np.mgrid[0:h, 0:w]
    r = np.hypot((xx + 0.5 - w / 2) / (w / 2), (yy + 0.5 - h / 2) / (h / 2))  # 0 centre .. 1 edge
    out = np.zeros((steps, h, w), np.uint8)
    for i in range(steps):
        radius = 1.15 * i / (steps - 1)
        out[i] = np.clip((radius - r) * (w / 2) + 0.5, 0, 1) * 255  # soft 1 px edge
    return out


def shrink(tiles, cw, ch):
    """Atlas tiles (n, h, w) averaged down to cell size, float 0..1: what one cell looks like at 1:1."""
    n, h, w = tiles.shape
    return tiles.reshape(n, ch, h // ch, cw, w // cw).mean(axis=(2, 4)) / 255.0


def prepare(img, width, height, detail):
    """Resize to the exact pixel size of the cell grid and sharpen, so small features survive."""
    img = img.convert("RGB").resize((width, height), Image.LANCZOS)
    if detail > 0:
        img = img.filter(ImageFilter.UnsharpMask(radius=1.2, percent=int(120 * detail), threshold=2))
        img = ImageEnhance.Contrast(img).enhance(1 + 0.15 * detail)
    return img


TONE = 4.0  # weight of the tone term in "match" (0 = shape only)


def levels_top(img, cols, rows, cw, ch):
    """The brightness that counts as full white: the 99.5th percentile of this picture (see convert_frame)."""
    rgb = np.asarray(prepare(img, cols * cw, rows * ch, 1.0), np.float32) / 255.0
    return max(float(np.percentile(rgb.max(axis=2), 99.5)), 0.05)


def convert_frame(img, cols, rows, cw, ch, cells, style, gamma=0.8, top=None):
    """One frame: returns glyph indices (rows, cols) uint8 and colours (rows, cols, 3) uint8."""
    rgb = np.asarray(prepare(img, cols * cw, rows * ch, 1.0), np.float32) / 255.0
    # auto levels: dark pictures (most wallpapers) would come out as empty cells, so stretch the
    # brightest 0.5 % to full, then lift the shadows with a gamma
    if top is None:
        top = max(float(np.percentile(rgb.max(axis=2), 99.5)), 0.05)
    rgb = np.clip(rgb / top, 0, 1) ** gamma
    value = rgb.max(axis=2)  # brightness as the eye gets it from a colour (HSV value)
    # per cell: the pixels it covers, and the mean colour
    blocks = value.reshape(rows, ch, cols, cw).transpose(0, 2, 1, 3)  # (rows, cols, ch, cw)
    mean_rgb = rgb.reshape(rows, ch, cols, cw, 3).mean(axis=(1, 3))
    peak = np.maximum(mean_rgb.max(axis=2, keepdims=True), 1e-4)
    colour = np.clip(mean_rgb / peak, 0, 1)  # full-brightness colour: the glyph's density supplies the brightness
    flat = blocks.reshape(rows * cols, ch * cw)
    n = len(cells)
    if style in ("ramp", "symbols"):
        # pick by average brightness only, along the glyphs sorted dark to light
        order = np.argsort(cells.reshape(n, -1).mean(axis=1))
        level = flat.mean(axis=1)
        idx = order[np.clip((level * (n - 1)).round().astype(int), 0, n - 1)]
    else:
        # "match" / "halftone": the glyph whose picture is closest to the cell's pixels
        g = cells.reshape(n, -1)
        target = flat * g.mean(axis=1).max()  # full brightness = the densest glyph
        gg = (g * g).sum(axis=1)
        # cost = shape error + extra weight on getting the overall tone right (flat areas then follow the ramp)
        gm = g.mean(axis=1)
        tone = TONE * g.shape[1]
        idx = np.empty(len(flat), np.int64)
        for a in range(0, len(flat), 40000):
            part = target[a:a + 40000]
            pm = part.mean(axis=1, keepdims=True)
            cost = gg[None, :] - 2 * part @ g.T + tone * (pm - gm[None, :]) ** 2
            idx[a:a + 40000] = np.argmin(cost, axis=1)
    return idx.reshape(rows, cols).astype(np.uint8), (colour * 255).round().astype(np.uint8)


def seamless_cells(g, c, band=0.2, seed=7):
    """Make a cell grid tile: near every edge each cell is, at random, the cell itself or the one from the picture rolled by half a canvas.
    At the very edge it is always the rolled one, and the rolled picture is continuous across the join, so wrapping shows no seam; glyphs
    can't be blended, so the change over the band is a dither (ASCII-native) and the middle (weight 1) is untouched."""
    rows, cols = g.shape
    def ramp(n):
        d = np.minimum(np.arange(n), np.arange(n)[::-1]) / n          # 0 at the edges .. 0.5 in the middle
        t = np.clip(d / band, 0, 1)
        return t * t * (3 - 2 * t)                                     # smoothstep: 0 at the edge, 1 from `band` in
    w = np.outer(ramp(rows), ramp(cols))
    keep = np.random.default_rng(seed).random((rows, cols)) < w
    rg = np.roll(g, (rows // 2, cols // 2), axis=(0, 1))
    rc = np.roll(c, (rows // 2, cols // 2), axis=(0, 1))
    return np.where(keep, g, rg), np.where(keep[..., None], c, rc)


def draw_crop(glyphs, colours, cells, x0, y0, cols, rows, cw, ch):
    """Draw cols x rows cells from (x0, y0) at 1:1, like the shader will."""
    gi = glyphs[y0:y0 + rows, x0:x0 + cols]
    co = colours[y0:y0 + rows, x0:x0 + cols].astype(np.float32) / 255.0
    tiles = cells[gi]  # (rows, cols, ch, cw)
    pix = np.clip(tiles * GAIN, 0, 1)[..., None] * co[:, :, None, None, :]  # (rows, cols, ch, cw, 3)
    pix = pix.transpose(0, 2, 1, 3, 4).reshape(rows * ch, cols * cw, 3)
    return Image.fromarray((np.clip(pix, 0, 1) * 255).round().astype(np.uint8))


def load_frames(path, limit):
    img = Image.open(path)
    if not getattr(img, "is_animated", False):
        return [img.copy()], 0.0
    frames = [f.copy() for f in ImageSequence.Iterator(img)]
    ms = img.info.get("duration", 100) or 100
    step = max(1, len(frames) // limit + (1 if len(frames) % limit else 0))
    return frames[::step], 1000.0 / (ms * step)


def make(args):
    src = Path(args.source)
    out = Path(args.output or src.stem.lower().replace(" ", "-") + ".asciiwall")
    cw, ch = args.cell
    w0, h0 = Image.open(src).size
    framed = getattr(args, "framed", False)
    if framed:                                          # a picture to be seen whole: a screen plus a small margin, no tiling
        args.edge, args.seamless = "clamp", False
    cols = args.cols or (round(FRAMED_PX / cw) if framed else 960)
    rows = round(cols * cw * h0 / w0 / ch)
    # frames are stacked downwards in one texture, and GPUs allow at most 16384 px: fewer frames for a tall canvas
    frames, fps = load_frames(src, max(1, min(args.max_frames, 16384 // rows)))
    if args.style == "halftone":
        atlas_tiles = halftone_glyphs(cw, ch)
    else:
        chars = list(RAMP) if args.style == "ramp" else list(SYMBOLS) if args.style == "symbols" else MATCH_CHARS
        atlas_tiles = font_glyphs(chars, cw, ch, args.font or find_font("JetBrains Mono"))
    cells = shrink(atlas_tiles, cw, ch)
    print(f"{src.name}: {len(frames)} frame(s), {cols}x{rows} cells of {cw}x{ch}px = {cols * cw}x{rows * ch}px, style {args.style}")
    # one brightness scale for the whole animation (per frame it would pump); "keep" leaves the picture's own levels
    top = 1.0 if args.levels == "keep" else levels_top(frames[0], cols, rows, cw, ch)
    gl, co = [], []
    for i, f in enumerate(frames):
        g, c = convert_frame(f, cols, rows, cw, ch, cells, args.style, args.gamma, top)
        if args.edge == "wrap" and args.seamless:
            g, c = seamless_cells(g, c)
        gl.append(g)
        co.append(c)
        print(f"  frame {i + 1}/{len(frames)}", end="\r")
    glyphs, colours = np.vstack(gl), np.vstack(co)
    out.mkdir(parents=True, exist_ok=True)
    Image.fromarray(glyphs, "L").save(out / "glyphs.png", optimize=True)
    Image.fromarray(colours, "RGB").save(out / "colours.png", optimize=True)
    n, th, tw = atlas_tiles.shape
    Image.fromarray(np.hstack(list(atlas_tiles)), "L").save(out / "atlas.png", optimize=True)
    pc, pr = min(cols, 1920 // cw), min(rows, 1080 // ch)
    draw_crop(gl[0], co[0], cells, (cols - pc) // 2, (rows - pr) // 2, pc, pr, cw, ch).save(out / "preview.png")
    # the original picture, small: the palette (colours of the desktop) comes from this, not from the glyphs
    first = frames[0].convert("RGB")
    first.thumbnail((960, 960))
    first.save(out / "source.png")
    # the whole canvas small, to judge the picture (not used by the renderer)
    ow, oh = 1600, round(1600 * rows * ch / (cols * cw))
    draw_crop(gl[0], co[0], cells, 0, 0, cols, rows, cw, ch).resize((ow, oh), Image.LANCZOS).save(out / "overview.png")
    manifest = {
        "format": 1, "name": out.stem, "style": args.style, "source": src.name,
        "cols": cols, "rows": rows, "cell": [cw, ch], "glyphs": n, "tile": [tw, th],
        "frames": len(frames), "fps": round(fps, 3),
        "gain": args.gain, "parallax": 0.12, "edge": args.edge, "seamless": bool(args.edge == "wrap" and args.seamless), "background": "#000000",
    }
    if framed:
        manifest["framed"] = True
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    size = sum(p.stat().st_size for p in out.iterdir()) / 1e6
    print(f"\nwrote {out}/ ({size:.1f} MB)")


def fractal_pack(args):
    """A random fractal in the given colour, baked like any picture, with the usual blended edges so that it wraps."""
    import tempfile
    import fractals
    rgb = fractals.hex_rgb(args.color)
    if args.zoom:
        return zoom_pack(args, rgb)
    if args.live:
        return live_pack(args, rgb)
    img, kind, seed = fractals.make_picture(rgb, args.seed, args.kind)
    tag = args.color.strip().lstrip("#").lower()
    name = f"fractal-{tag}-{seed}"
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / (name + ".png")
        Image.fromarray(img).save(src)
        make(argparse.Namespace(
            source=str(src), output=args.output or name + ".asciiwall", cell=[6, 12], cols=960, style="match", font=None,
            gamma=0.8, levels="keep", gain=1.35, edge="wrap", seamless=True, max_frames=1))
    mf = Path(args.output or name + ".asciiwall") / "manifest.json"
    m = json.loads(mf.read_text())
    m["fractal"], m["seed"] = kind, seed                           # which family Random picked (the picker shows it)
    m["colour"] = "#" + tag
    mf.write_text(json.dumps(m, indent=2) + "\n")
    print(f"fractal: {kind}, seed {seed}")
    return 0


def recolor_pack(pack, color=None, shuffle=False, palette=None):
    """Change a fractal pack's colours and nothing else. A live pack's colours are shader settings (the manifest; previews redrawn). A
    picture pack keeps every glyph where it is and repaints each cell from the new palette by how dense (bright) its glyph is."""
    import fractals
    mf = pack / "manifest.json"
    m = json.loads(mf.read_text())
    live = m.get("live") == "fractal"
    if not live and not m.get("fractal") and not pack.name.startswith("fractal-"):
        sys.exit("not a fractal pack: only fractals can be recoloured")
    old = color or m.get("colour")
    if not old:                                                        # picture packs made before the colour was stored: it is in the name
        old = "#" + pack.name.split("-")[1] if pack.name.startswith("fractal-") else "#3aa0ff"
    rgb = fractals.hex_rgb(old)
    harmony = m.get("harmony")
    if harmony is None:                                                # not stored yet: which one gives the palette it has?
        have = m.get("palette", [])
        harmony = next((h for h in range(3) if [fractals.hexs(c) for c in fractals.make_palette(rgb, h)] == have), 0)
    if shuffle:
        harmony = (harmony + 1) % len(fractals.HARMONIES)
    pal = fractals.make_palette(rgb, harmony)
    if palette:                                                        # five colours picked by hand
        own = palette.split(",")
        if len(own) != 5 or not all(len(c) == 7 and c[0] == "#" for c in own):
            sys.exit("a palette is five #rrggbb colours with commas between")
        pal = [fractals.hex_rgb(c) for c in own]
        rgb = pal[2]
    m.update(colour=fractals.hexs(rgb), harmony=harmony, palette=[fractals.hexs(c) for c in pal])
    if live:
        mf.write_text(json.dumps(m, indent=2) + "\n")                 # the shell watches it: the screen changes at once
        redo_preview(pack, m)
    else:
        repaint_cells(pack, m, pal)
        m["rev"] = m.get("rev", 0) + 1                                 # so the shell reloads the rewritten colours
        mf.write_text(json.dumps(m, indent=2) + "\n")
    print(f"recoloured: {m['colour']}, harmony {fractals.HARMONIES[harmony]}")
    return 0


def repaint_cells(pack, m, pal):
    glyphs = np.asarray(Image.open(pack / "glyphs.png"))
    atlas = np.asarray(Image.open(pack / "atlas.png"))
    tw, th = m["tile"]
    tiles = np.stack([atlas[:, i * tw:(i + 1) * tw] for i in range(m["glyphs"])])
    density = tiles.reshape(len(tiles), -1).mean(axis=1)
    rank = (density - density.min()) / max(float(np.ptp(density)), 1e-6)    # 0 the emptiest glyph .. 1 the densest
    stops = np.array(pal[1:], np.float32)                                  # shadow, your colour, light, pale
    x = np.interp(rank, [0.0, 0.45, 0.78, 1.0], [0, 1, 2, 3])
    k = np.clip(x.astype(int), 0, 2)
    per_glyph = stops[k] + (stops[k + 1] - stops[k]) * (x - k)[:, None]
    # the picture renderer shows the glyph in its cell's colour at the glyph's own density: use the colour at full strength
    per_glyph = per_glyph / np.maximum(per_glyph.max(axis=1, keepdims=True), 1e-4) * np.maximum(per_glyph.max(axis=1, keepdims=True), 0.55)
    colours = (np.clip(per_glyph[glyphs], 0, 1) * 255).round().astype(np.uint8)
    Image.fromarray(colours, "RGB").save(pack / "colours.png", optimize=True)
    cw, ch = m["cell"]
    cells = shrink(tiles, cw, ch)
    cols, rows = m["cols"], m["rows"]
    pc, pr = min(cols, 1920 // cw), min(rows, 1080 // ch)
    prev = draw_crop(glyphs[:rows], colours[:rows], cells, (cols - pc) // 2, (rows - pr) // 2, pc, pr, cw, ch)
    prev.save(pack / "preview.png")
    thumb = prev.copy()
    thumb.thumbnail((960, 960))
    thumb.save(pack / "source.png")


def redo_preview(pack, m):
    """preview.png and source.png of a live pack, drawn by the same pipeline as the shell (see fractals.render_live_preview)."""
    import fractals
    if m["kind"] == "zoom":
        return zoom_preview(pack, m)
    atlas = np.asarray(Image.open(pack / "atlas.png"))
    tw = m["tile"][0]
    tiles = [atlas[:, i * tw:(i + 1) * tw] for i in range(m["glyphs"])]
    small = np.stack([t.astype(float).reshape(t.shape[0] // 2, 2, t.shape[1] // 2, 2).mean(axis=(1, 3)) for t in tiles])
    shot = fractals.render_live_preview(m, small, gain=m.get("gain", LIVE_GAIN))
    Image.fromarray(shot).save(pack / "preview.png")
    thumb = Image.fromarray(shot)
    thumb.thumbnail((960, 960))
    thumb.save(pack / "source.png")


FRAMED_PX = 2016      # a framed picture's width: a 1080p screen and 5 %
DRAFT_WIDTH = 320     # samples round a draft deep zoom: seconds instead of minutes
LIVE_GAIN = 1.7        # how much the renderer brightens a live fractal's glyphs
LIVE_VERSION = 8        # 3: endless world of cells + octave zoom-out (shader uniforms home, cellsz, jitter, seed, spanBase); 4: the preview is the shell's own picture


def upgrade_live(pack):
    """Bring a live pack made before LIVE_VERSION up to date: a formula pack's shader is compiled again from its own formula with the
    current template, and every live pack gets the endless world (`world`, `jitter`) and the travelling parallax. The picture at home
    stays the one it was. Safe to run twice."""
    mf = pack / "manifest.json"
    if not mf.exists():
        print(f"{pack}: no manifest")
        return 1
    m = json.loads(mf.read_text())
    if m.get("live") != "fractal" or m.get("kind") == "zoom":
        print(f"{pack}: not a live pack that needs it")
        return 0
    if m.get("live_version", 0) >= LIVE_VERSION:
        print(f"{pack}: already up to date")
        return 0
    m["world"] = m.get("world") or round(m["view"][2] * 0.75, 3)
    m["jitter"] = JITTER.get(m["kind"], 0.1)
    m["parallax"] = 0.3
    if m.get("live_version", 0) < 5:                                   # 5: the softer colours
        import fractals
        m["bands"] = m["bands"] * 0.6
    if m.get("live_version", 0) < 6:                                   # 6: five-colour palettes
        import fractals
        m["palette"] = [fractals.hexs(c) for c in fractals.make_palette(fractals.hex_rgb(m["colour"]), m["seed"])]
        m["gain"] = LIVE_GAIN
        for k in ("dark", "base", "pale"):
            m.pop(k, None)
    if m.get("live_version", 0) < 8:                                   # 8: empty space is black
        m["palette"] = ["#000000"] + m["palette"][1:]
    m["gain"] = LIVE_GAIN                                              # 7: coloured characters on a dark ground, not filled cells
    if m["kind"] in ("formula", "deep"):
        m["shader"] = compile_formula_shader(m["params"], pack)
    m["live_version"] = LIVE_VERSION
    mf.write_text(json.dumps(m, indent=2) + "\n")
    redo_preview(pack, m)
    print(f"{pack}: upgraded ({m['kind']})")
    return 0


def compile_formula_shader(P, out):
    """Write the formula's GLSL and compile it with qsb (qt6-shadertools) into the pack: the shell loads it as the pack's own shader."""
    import shutil
    import subprocess
    import tempfile
    import fractals
    qsb = shutil.which("qsb") or "/usr/lib/qt6/bin/qsb"
    if not Path(qsb).exists():
        sys.exit("a random formula needs qsb (the qt6-shadertools package) to compile its shader")
    with tempfile.TemporaryDirectory() as tmp:
        frag = Path(tmp) / "fractal.frag"
        frag.write_text(fractals.formula_shader(P))
        r = subprocess.run([qsb, "--qt6", "--glsl", "100es,120,150,300es,330", "--hlsl", "50", "--msl", "12", "-o", str(out / "fractal.frag.qsb"), str(frag)],
                           capture_output=True, text=True)
        if r.returncode:
            sys.exit("could not compile the formula's shader:\n" + r.stderr[-800:])
    return "fractal.frag.qsb"


def live_pack(args, rgb):
    """A live fractal pack: no picture, just what the renderer's fractal shader needs (manifest) + the glyphs sorted by density
    (atlas.png: the shader picks one by brightness) + preview.png / source.png made from the same maths."""
    import shutil
    import tempfile
    import fractals
    if args.kind and args.kind not in fractals.LIVE:
        sys.exit(f"not a live family: {args.kind} (live: {', '.join(fractals.LIVE)})")
    spec = fractals.live_spec(rgb, args.seed, args.kind)
    tag = args.color.strip().lstrip("#").lower()
    name = f"live-{spec['kind']}-{tag}-{spec['seed']}"
    out = Path(args.output or name + ".asciiwall")
    img = fractals.render_spec(spec)
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "p.png"
        Image.fromarray(img).save(src)
        tmp_pack = Path(tmp) / "t.asciiwall"
        make(argparse.Namespace(source=str(src), output=str(tmp_pack), cell=[6, 12], cols=320, style="symbols", font=None, gamma=0.8,
                                levels="keep", gain=GAIN, edge="clamp", seamless=False, max_frames=1))
        out.mkdir(parents=True, exist_ok=True)
        for f in ("preview.png", "source.png"):
            shutil.copy(tmp_pack / f, out / f)
        m = json.loads((tmp_pack / "manifest.json").read_text())
        atlas = np.asarray(Image.open(tmp_pack / "atlas.png"))
        tw = m["tile"][0]
        tiles = [atlas[:, i * tw:(i + 1) * tw] for i in range(m["glyphs"])]
        tiles.sort(key=lambda t: float(t.mean()))                      # dark to light: the shader maps brightness to the index
        Image.fromarray(np.hstack(tiles), "L").save(out / "atlas.png", optimize=True)
        # the preview is the shell's own picture of this pack at home (the same pipeline as the shaders), not the converter's guess
        small = np.stack([t.reshape(t.shape[0] // 2, 2, t.shape[1] // 2, 2).mean(axis=(1, 3)) for t in tiles])
        world_spec = dict(spec, world=spec.get("world") or round(spec["view"][2] * 0.75, 3), jitter=JITTER.get(spec["kind"], 0.1))
        shot = fractals.render_live_preview(world_spec, small)
        Image.fromarray(shot).save(out / "preview.png")
        thumb = Image.fromarray(shot)
        thumb.thumbnail((960, 960))
        thumb.save(out / "source.png")
    shader = None
    if spec["kind"] in ("formula", "deep"):                                      # a random formula gets its own shader, compiled now
        shader = compile_formula_shader(spec["params"], out)
    manifest = {"format": 1, "name": out.stem, "live": "fractal", "cell": m["cell"], "glyphs": m["glyphs"], "tile": m["tile"],
                "frames": 1, "fps": 0.0, "gain": LIVE_GAIN, "parallax": 0.3, "background": "#000000",
                "world": round(spec["view"][2] * 0.75, 3), "jitter": JITTER.get(spec["kind"], 0.1), **spec}
    manifest["live_version"] = LIVE_VERSION
    if shader:
        manifest["shader"] = shader
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"live fractal: {spec['kind']}, seed {spec['seed']}")
    return 0


def save_previews(pack, shot):
    Image.fromarray(shot).save(pack / "preview.png")
    thumb = Image.fromarray(shot)
    thumb.thumbnail((960, 960))
    thumb.save(pack / "source.png")


def zoom_preview(pack, m):
    """A deep zoom at home as the shell draws it (zoom.frag's map lookup, then ascii_live.frag's glyphs)."""
    import deepzoom
    import fractals
    data = np.asarray(Image.open(pack / "map.png"))
    pal = [fractals.hex_rgb(c) for c in m["palette"]]
    cols, rows, (cw, ch) = 320, 90, m["cell"]
    v, u = np.mgrid[0:rows * 2, 0:cols * 2]
    q = ((u + 0.5) / (cols * 2) - 0.5) * (cols * cw) / (rows * ch) + 1j * ((v + 0.5) / (rows * 2) - 0.5)
    atlas = np.asarray(Image.open(pack / "atlas.png"))
    tw = m["tile"][0]
    tiles = np.stack([atlas[:, i * tw:(i + 1) * tw].astype(float).reshape(ch, 2, cw, 2).mean(axis=(1, 3)) for i in range(m["glyphs"])])
    tex = np.round(np.clip(deepzoom.sample(data, q, np.log(m["view"][2]), pal), 0, 1) * 255) / 255
    save_previews(pack, fractals.glyph_picture(tex, tiles, cols, rows, (cw, ch), m.get("gain", LIVE_GAIN)))


def zoom_pack(args, rgb):
    """A deep zoom pack: the whole dive baked into map.png (see deepzoom.py); the shell scrolls into it (Super+Shift+scroll)."""
    import deepzoom
    import fractals
    seed = args.seed if args.seed is not None else int(np.random.default_rng().integers(1, 10 ** 6))
    tag = args.color.strip().lstrip("#").lower()
    out = Path(args.output or f"zoom-{tag}-{seed}.asciiwall")
    try:
        meta, data = deepzoom.any_spec(seed, args.kind, **({"width": DRAFT_WIDTH} if args.draft else {}))
    except (ValueError, RuntimeError) as e:
        sys.exit(str(e))
    out.mkdir(parents=True, exist_ok=True)
    Image.fromarray(data, "L").save(out / "map.png")
    cw, ch = 6, 12
    tiles = list(font_glyphs(list(SYMBOLS), cw, ch, find_font("JetBrains Mono")))
    tiles.sort(key=lambda t: float(t.mean()))                          # dark to light: the shader maps brightness to the index
    Image.fromarray(np.hstack(tiles), "L").save(out / "atlas.png", optimize=True)
    harmony = 0                                                        # "drift": shadows turn toward purple, as in the zoom videos (Colours > Shuffle changes it)
    manifest = {"format": 1, "name": out.stem, "live": "fractal", "cell": [cw, ch], "glyphs": len(tiles), "tile": [cw * BIG, ch * BIG],
                "frames": 1, "fps": 0.0, "gain": LIVE_GAIN, "parallax": 0.3, "background": "#000000", "colour": fractals.hexs(rgb),
                "harmony": harmony, "palette": [fractals.hexs(c) for c in fractals.make_palette(rgb, harmony)], **meta}
    if args.draft:
        manifest["draft"] = True
    zoom_preview(out, manifest)
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(f"deep zoom: {meta['fractal']}, seed {seed}, down to {meta['zoom']['deep']:.0e}")
    return 0


def finish_pack(pack):
    """A draft deep zoom becomes the real one (full width). Safe on anything else."""
    import deepzoom
    mf = pack / "manifest.json"
    m = json.loads(mf.read_text())
    if not m.pop("draft", False):
        return 0
    data = deepzoom.rebake(m)
    Image.fromarray(data, "L").save(pack / "map.png")
    m["zoom"].update(width=int(data.shape[1]), rows=int(data.shape[0]))
    zoom_preview(pack, m)
    mf.write_text(json.dumps(m, indent=2) + "\n")
    print(f"{pack}: finished")
    return 0


def seamless_pack(pack):
    mf = pack / "manifest.json"
    m = json.loads(mf.read_text())
    if m.get("seamless"):
        print(f"{pack}: already seamless")
        return 0
    rows, frames = m["rows"], m["frames"]
    g = np.asarray(Image.open(pack / "glyphs.png"))
    c = np.asarray(Image.open(pack / "colours.png").convert("RGB"))
    gs, cs = [], []
    for i in range(frames):
        a, b = seamless_cells(g[i * rows:(i + 1) * rows], c[i * rows:(i + 1) * rows])
        gs.append(a)
        cs.append(b)
    Image.fromarray(np.vstack(gs), "L").save(pack / "glyphs.png", optimize=True)
    Image.fromarray(np.vstack(cs), "RGB").save(pack / "colours.png", optimize=True)
    m["edge"], m["seamless"] = "wrap", True
    mf.write_text(json.dumps(m, indent=2) + "\n")
    print(f"{pack}: {frames} frame(s) made seamless")
    return 0


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    m = sub.add_parser("make", help="bake an image or GIF into a pack")
    m.add_argument("source")
    m.add_argument("-o", "--output", help="pack folder (default: <name>.asciiwall here)")
    m.add_argument("--style", choices=["match", "ramp", "symbols", "halftone"], default="match",
                   help="match: best-fitting glyph by shape; ramp: by brightness only; symbols: by brightness, symbols only (no letters); halftone: round dots")
    m.add_argument("--cols", type=int, help="canvas width in cells (default 960 = three 1080p screens of 6 px cells; with --framed one screen and a margin)")
    m.add_argument("--framed", action="store_true", help="a picture seen whole: about one screen big, moves only a little with the pan, never tiles")
    m.add_argument("--cell", type=int, nargs=2, default=[6, 12], metavar=("W", "H"), help="cell size in pixels at 1:1")
    m.add_argument("--font", help="monospace font file (default: JetBrains Mono)")
    m.add_argument("--gamma", type=float, default=0.8, help="below 1 lifts the shadows (default 0.8)")
    m.add_argument("--levels", choices=["auto", "keep"], default="auto",
                   help="auto: stretch the brightest 0.5 %% to full (dark pictures); keep: leave the picture's own brightness (calm, dim animations)")
    m.add_argument("--gain", type=float, default=GAIN, help="how much the renderer brightens the glyphs (default %s; 1 = as dim as the picture)" % GAIN)
    m.add_argument("--edge", choices=["wrap", "clamp", "mirror"], default="wrap",
                   help="past the picture's edge: wrap (endless: the picture tiles, made seamless unless --no-seamless), clamp (stops dead), mirror")
    m.add_argument("--no-seamless", dest="seamless", action="store_false", help="with wrap: don't blend the edges (for art that already tiles)")
    m.add_argument("--max-frames", type=int, default=120)
    fr = sub.add_parser("fractal", help="make a random fractal wallpaper in one colour")
    fr.add_argument("--color", required=True, help="the colour, e.g. '#3aa0ff'")
    fr.add_argument("--seed", type=int, help="same colour + seed = same picture")
    fr.add_argument("--kind", choices=__import__("fractals").FAMILIES, help="default: random")
    fr.add_argument("--live", action="store_true", help="a live pack: the renderer computes the fractal on the GPU and the pan moves through it for ever (julia, juliapow, newtonsin, kali, flow, smoke)")
    fr.add_argument("--draft", action="store_true", help="with --zoom: a rough, quick map; `finish <pack>` computes the full one")
    fr.add_argument("--zoom", action="store_true", help="a deep zoom: Super+Shift+scroll dives into the fractal (computed once, seconds to minutes); --kind picks the family (not flow, smoke, kali)")
    fr.add_argument("-o", "--output", help="pack folder (default: fractal-<colour>-<seed>.asciiwall here)")
    up = sub.add_parser("upgrade", help="bring a live fractal pack made earlier up to date (new shader, endless world, zoom-out)")
    up.add_argument("pack", nargs="+")
    rc = sub.add_parser("recolor", help="new colours for a fractal pack; the fractal itself stays exactly as it is")
    rc.add_argument("pack")
    rc.add_argument("--color", help="the new main colour, e.g. '#34d399' (default: keep it)")
    rc.add_argument("--palette", help="all five colours, ground first: #000000,#...")
    rc.add_argument("--shuffle", action="store_true", help="the next harmony of the same colour (drift, mono, accent)")
    fi = sub.add_parser("finish", help="compute the full map of a draft deep zoom")
    fi.add_argument("pack")
    ps = sub.add_parser("palettes", help="the palettes round a colour (one per harmony), as JSON")
    ps.add_argument("--color", required=True)
    sm = sub.add_parser("seamless", help="make an existing pack endless (blend its edges, edge: wrap)")
    sm.add_argument("pack")
    args = p.parse_args(argv)
    if args.cmd == "seamless":
        return seamless_pack(Path(args.pack))
    if args.cmd == "recolor":
        return recolor_pack(Path(args.pack), args.color, args.shuffle, args.palette)
    if args.cmd == "finish":
        return finish_pack(Path(args.pack))
    if args.cmd == "palettes":
        import fractals
        rgb = fractals.hex_rgb(args.color)
        print(json.dumps([{"name": n, "colours": [fractals.hexs(c) for c in fractals.make_palette(rgb, i, n)]} for i, n in enumerate(fractals.HARMONIES)]))
        return 0
    if args.cmd == "upgrade":
        return sum(upgrade_live(Path(p)) for p in args.pack)
    if args.cmd == "fractal":
        return fractal_pack(args)
    make(args)


if __name__ == "__main__":
    sys.exit(main())
