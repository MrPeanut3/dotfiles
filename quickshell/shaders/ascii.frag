#version 440
// Draws an .asciiwall pack: every pixel finds its cell on the canvas, the cell's glyph (from the atlas) and colour.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 screenPx;   // the window, in pixels
    vec2 grid;       // canvas size in cells
    vec2 cellPx;     // one cell, in canvas pixels
    vec2 tilePx;     // one atlas tile, in atlas pixels
    vec2 offsetPx;   // canvas pixel under the window's middle
    float scale;     // on-screen pixels per canvas pixel
    float tiles;     // glyphs in the atlas
    float frame;
    float frames;
    float gain;
    float edge;      // 0: the edge cells repeat, 1: mirrored past the edge, 2: wraps round (tiling art)
    vec4 bg;
    float bend;      // pincushion strength (0: flat)
};
layout(binding = 1) uniform sampler2D glyphs;
layout(binding = 2) uniform sampler2D colours;
layout(binding = 3) uniform sampler2D atlas;

// the pincushion: each pixel reads from a point pulled towards the middle, the more the further out, so straight lines bow inwards and the
// corners stretch away. Never reads outside the screen.
vec2 pincushion(vec2 px) {
    vec2 h = screenPx * 0.5;
    vec2 d = px - h;
    return h + d * (1.0 - bend * dot(d, d) / dot(h, h));
}

void main() {
    vec2 px = pincushion(qt_TexCoord0 * screenPx);
    vec2 canvas = (px - screenPx * 0.5) / scale + offsetPx;
    vec2 c = canvas / cellPx;
    vec2 ci = floor(c);
    // past the canvas edge: 0 repeats the edge cells, 1 mirrors (cell numbers run 0..N-1, N-1..0, ...; only which cell is read,
    // so glyphs are never drawn flipped), 2 wraps. The renderer normally keeps the view inside the canvas ("soft" edge).
    vec2 cell = clamp(ci, vec2(0.0), grid - 1.0);
    if (edge > 1.5) {
        cell = mod(ci, grid);
    } else if (edge > 0.5) {
        vec2 m = mod(ci, 2.0 * grid);
        cell = mix(m, 2.0 * grid - 1.0 - m, step(grid, m));
    }
    vec2 f = fract(c);
    float fr = mod(floor(frame + 0.5), max(frames, 1.0));   // never past the last frame, whatever the pack before had
    vec2 guv = vec2((cell.x + 0.5) / grid.x, (cell.y + fr * grid.y + 0.5) / (grid.y * frames));
    float idx = floor(texture(glyphs, guv).r * 255.0 + 0.5);
    // stay half a texel inside the tile so a neighbour glyph never bleeds in
    vec2 e = 0.5 / tilePx;
    float cover = texture(atlas, vec2((idx + clamp(f.x, e.x, 1.0 - e.x)) / tiles, clamp(f.y, e.y, 1.0 - e.y))).r;
    vec3 col = texture(colours, guv).rgb;
    fragColor = vec4(mix(bg.rgb, col, clamp(cover * gain, 0.0, 1.0)), 1.0) * qt_Opacity;
}
