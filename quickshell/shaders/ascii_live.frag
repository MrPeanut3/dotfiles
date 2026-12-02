#version 440
// The ASCII pass of a live fractal: the character grid is locked to the screen; every cell reads the fractal texture (2x2 texels per cell,
// averaged by the bilinear filter), takes its brightness as the glyph (the atlas is sorted dark to light) and its hue as the colour.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 screenPx;   // the window, in pixels
    vec2 gridPx;     // the fractal texture covers this many pixels (whole cells: a little more than the window)
    vec2 cellPx;     // one cell, in pixels
    vec2 tilePx;     // one atlas tile, in atlas pixels
    float tiles;     // glyphs in the atlas
    float gain;
    vec4 bg;
    float bend;      // pincushion strength (0: flat)
};
layout(binding = 1) uniform sampler2D fractal;
layout(binding = 2) uniform sampler2D atlas;

// the pincushion: each pixel reads from a point pulled towards the middle, the more the further out, so straight lines bow inwards and the
// corners stretch away. Never reads outside the screen.
vec2 pincushion(vec2 px) {
    vec2 h = screenPx * 0.5;
    vec2 d = px - h;
    return h + d * (1.0 - bend * dot(d, d) / dot(h, h));
}

void main() {
    vec2 px = pincushion(qt_TexCoord0 * screenPx);
    vec2 ci = floor(px / cellPx);
    vec2 f = fract(px / cellPx);
    vec3 c = texture(fractal, (ci + 0.5) * cellPx / gridPx).rgb;
    float l = max(c.r, max(c.g, c.b));
    vec3 ink = min(c * 1.2 + 0.06, vec3(1.0));         // the CHARACTER carries the colour ...
    float idx = floor(pow(l, 0.8) * (tiles - 1.0) + 0.5);
    vec2 e = 0.5 / tilePx;
    float cover = texture(atlas, vec2((idx + clamp(f.x, e.x, 1.0 - e.x)) / tiles, clamp(f.y, e.y, 1.0 - e.y))).r;
    fragColor = vec4(mix(bg.rgb, ink, clamp(cover * gain, 0.0, 1.0)), 1.0) * qt_Opacity;   // ... on the pack's background (black): empty space is empty
}
