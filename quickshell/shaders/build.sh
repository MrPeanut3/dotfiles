#!/bin/bash
# Compile the ASCII wallpaper shaders (ascii.frag draws the glyphs of a baked pack, fractal.frag + ascii_live.frag a live fractal) (needs qt6-shadertools). The .qsb is committed, so only edits to ascii.frag need this.
set -euo pipefail
cd "$(dirname "$0")"
for f in ascii ascii_live fractal; do
    /usr/lib/qt6/bin/qsb --qt6 --glsl "100es,120,150,300es,330" --hlsl 50 --msl 12 -o $f.frag.qsb $f.frag
done
