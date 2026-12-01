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
    float mirror;    // 1: past the canvas edge the picture is mirrored (endless), 0: the edge cells repeat
    vec4 bg;
};
layout(binding = 1) uniform sampler2D glyphs;
layout(binding = 2) uniform sampler2D colours;
layout(binding = 3) uniform sampler2D atlas;

void main() {
    vec2 px = qt_TexCoord0 * screenPx;
    vec2 canvas = (px - screenPx * 0.5) / scale + offsetPx;
    vec2 c = canvas / cellPx;
    vec2 ci = floor(c);
    // mirrored: cell numbers run 0..N-1, N-1..0, 0..N-1 ... (only which cell is read, so glyphs are never drawn flipped)
    vec2 m = mod(ci, 2.0 * grid);
    vec2 mi = mix(m, 2.0 * grid - 1.0 - m, step(grid, m));
    vec2 cell = mix(clamp(ci, vec2(0.0), grid - 1.0), mi, mirror);
    vec2 f = fract(c);
    vec2 guv = vec2((cell.x + 0.5) / grid.x, (cell.y + frame * grid.y + 0.5) / (grid.y * frames));
    float idx = floor(texture(glyphs, guv).r * 255.0 + 0.5);
    // stay half a texel inside the tile so a neighbour glyph never bleeds in
    vec2 e = 0.5 / tilePx;
    float cover = texture(atlas, vec2((idx + clamp(f.x, e.x, 1.0 - e.x)) / tiles, clamp(f.y, e.y, 1.0 - e.y))).r;
    vec3 col = texture(colours, guv).rgb;
    fragColor = vec4(mix(bg.rgb, col, clamp(cover * gain, 0.0, 1.0)), 1.0) * qt_Opacity;
}
