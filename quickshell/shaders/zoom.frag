#version 440
// A deep zoom (an .asciiwall pack with "kind": "zoom"): any depth is a window into the pack's log-polar map (across = angle, down =
// distance from the target in equal ratios; see deepzoom.py, which computes it once). Drawn like fractal.frag into 2x2 texels per
// character cell, then ascii_live.frag. Keep the colours and the lookup the same as deepzoom.py (the preview).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 mapSize;    // samples round the circle, rows
    vec2 offset;     // the view's middle from the target, in view heights
    float lnSpan;    // ln of the view's height in plane units (a logarithm: the depth is far beyond float32 otherwise)
    float lnR0;      // ln of the map's outer radius
    float vmax;      // the value stored as 254 (255: inside the set)
    float theta;     // the view is turned by this
    float aspect;
    float phase;     // shifts the colour cycle
    vec4 c0;         // the palette: ground, shadow, the picked colour, light, pale
    vec4 c1;
    vec4 c2;
    vec4 c3;
    vec4 c4;
};
layout(binding = 1) uniform sampler2D map;

vec3 colourAt(float col, float row) {
    float b = texture(map, (vec2(mod(col, mapSize.x), row) + 0.5) / mapSize).r * 255.0;
    if (b > 254.5) return c0.rgb;                          // inside the set
    float t = b * vmax / 254.0 * 0.62 + phase;
    float s = pow(clamp(1.0 - abs(mod(t, 2.0) - 1.0), 0.0, 1.0), 1.7) * 4.0;   // the dark end gets more of each cycle
    if (s < 1.0) return mix(c0.rgb, c1.rgb, s);
    if (s < 2.0) return mix(c1.rgb, c2.rgb, s - 1.0);
    if (s < 3.0) return mix(c2.rgb, c3.rgb, s - 2.0);
    return mix(c3.rgb, c4.rgb, s - 3.0);
}

void main() {
    vec2 q = vec2((qt_TexCoord0.x - 0.5) * aspect, qt_TexCoord0.y - 0.5);
    vec2 rot = vec2(cos(theta), sin(theta));
    q = vec2(q.x * rot.x - q.y * rot.y, q.x * rot.y + q.y * rot.x) + offset;
    float r = max(length(q), 1e-6);
    float row = clamp((lnR0 - lnSpan - log(r)) * mapSize.x / 6.28318530718, 0.0, mapSize.y - 1.001);
    float col = mod(atan(q.y, q.x + (r <= 1e-6 ? 1e-6 : 0.0)) / 6.28318530718 * mapSize.x, mapSize.x);
    float r0 = floor(row), k0 = floor(col);
    float fr = row - r0, fc = col - k0;
    vec3 a = mix(colourAt(k0, r0), colourAt(k0 + 1.0, r0), fc);
    vec3 b = mix(colourAt(k0, r0 + 1.0), colourAt(k0 + 1.0, r0 + 1.0), fc);
    fragColor = vec4(mix(a, b, fr), 1.0) * qt_Opacity;
}
