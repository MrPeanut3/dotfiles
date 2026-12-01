#!/bin/bash
# Compile the ASCII wallpaper shaders (ascii.frag draws glyphs; blit.frag shows the pre-rendered canvas) (needs qt6-shadertools). The .qsb is committed, so only edits to ascii.frag need this.
set -euo pipefail
cd "$(dirname "$0")"
for f in ascii blit; do
    /usr/lib/qt6/bin/qsb --qt6 --glsl "100es,120,150,300es,330" --hlsl 50 --msl 12 -o $f.frag.qsb $f.frag
done
