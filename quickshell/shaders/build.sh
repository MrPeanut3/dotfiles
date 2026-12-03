#!/bin/bash
# Compile the ASCII wallpaper shaders (ascii.frag draws the glyphs of a baked pack, fractal.frag + ascii_live.frag a live fractal) (needs qt6-shadertools). The .qsb is committed, so only edits to ascii.frag need this.
# lily/rose/sunflower/tulip.frag (shared parts: flower_base.glsl, flower_parts.glsl, flower_shell.glsl) + flower_ascii.frag draw the garden flowers.
set -euo pipefail
cd "$(dirname "$0")"
for f in ascii ascii_live fractal zoom; do
    /usr/lib/qt6/bin/qsb --qt6 --glsl "100es,120,150,300es,330" --hlsl 50 --msl 12 -o $f.frag.qsb $f.frag
done
/usr/lib/qt6/bin/qsb --glsl "300es,320es,330" -o zoomlive.frag.qsb zoomlive.frag    # texelFetch: not for the old ES --qt6 adds
for f in lily rose sunflower tulip flower_ascii; do
    /usr/lib/qt6/bin/qsb --qt6 --glsl "300es,330" --hlsl 50 --msl 12 -o $f.frag.qsb $f.frag
done
