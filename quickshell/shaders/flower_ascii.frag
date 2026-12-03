#version 440
// The ASCII pass of a garden flower: the character grid is locked to the screen. A cell's brightness picks the glyph (the atlas ramp is
// sorted dark to light) and its colour stays the cell's; on a strong edge one of - \ | / (the last four tiles) follows the edge instead.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 screenPx;
    vec2 gridPx;     // the flower texture covers this many pixels (whole cells)
    vec2 cellPx;
    vec2 tilePx;
    float tiles;     // all glyphs in the atlas, the four edge ones included
    float gain;
    float time;
    float blow;      // the wind, signed (> 0 to the right)
    float rain;      // 0 dry, 1 light, 2.5 heavy
};
layout(binding = 1) uniform sampler2D flower;
layout(binding = 2) uniform sampler2D atlas;

vec3 cellColour(vec2 ci) {      // the average of the cell's 2x4 texels (two bilinear reads)
    vec2 a = (ci + vec2(0.5, 0.25)) * cellPx / gridPx;
    vec2 b = (ci + vec2(0.5, 0.75)) * cellPx / gridPx;
    return 0.5 * (texture(flower, a).rgb + texture(flower, b).rgb);
}
float lum(vec2 ci) { vec3 c = cellColour(ci); return dot(c, vec3(0.299, 0.587, 0.114)); }

float rnd(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

// Rain, one drop streak per cell at most, in three depths. The streaks lie along their fall, which the wind slants.
// Returns how bright the drop in this cell is.
float drops(vec2 mid) {
    float slope = blow * 0.17;                                     // pixels sideways per pixel down
    float best = 0.0;
    for (int i = 0; i < 3; i++) {
        float k = float(i);
        float speed = 1150.0 - 270.0 * k, period = 520.0 - 70.0 * k, column = 2.5 * cellPx.x;
        float u = mid.x - slope * mid.y + k * 977.0;               // the same all along a streak
        float lane = floor(u / column);
        float v = mid.y - time * speed * (0.85 + 0.30 * rnd(vec2(lane, k))) + rnd(vec2(lane, k + 9.0)) * period;
        float n = floor(v / period);
        if (rnd(vec2(lane + n * 31.0, k + 3.0)) > 0.32 * rain) continue;
        float at = (0.2 + 0.6 * rnd(vec2(lane + n * 7.0, k + 5.0))) * column;
        float along = fract(v / period) * period, len = 52.0 - 12.0 * k;
        if (abs(u - lane * column - at) < 0.5 * cellPx.x && along < len) best = max(best, (0.30 + 0.70 * along / len) * (1.0 - 0.27 * k));
    }
    return best;
}

// the same gusts as flower_base.glsl
float gustOf(float t) { return 1.0 + 0.40 * sin(t * 0.47) + 0.28 * sin(t * 1.13 + 1.7) + 0.16 * sin(t * 2.71 + 0.4) + 0.07 * sin(t * 6.1); }

// The air itself: thin wavy streaks that rush past while a gust is on them. x: how bright in this cell, y: the line's slope there.
vec2 air(vec2 mid) {
    float dir = sign(blow);
    float flowerUnit = min(screenPx.x, screenPx.y) / 3.0;
    float g = gustOf(time - (mid.x - 0.5 * screenPx.x) / flowerUnit * dir * 0.22);
    float force = clamp((abs(blow) * g - 1.3) / 5.0, 0.0, 1.0);
    if (force <= 0.0) return vec2(0.0);
    float bandH = 74.0;
    vec2 best = vec2(0.0);
    float home = floor(mid.y / bandH);
    for (int j = -1; j <= 1; j++) {                          // a wave may leave its band
        float band = home + float(j);
        float period = 900.0 + 700.0 * rnd(vec2(band, 21.0));
        float x = mid.x * dir - time * (520.0 + 380.0 * rnd(vec2(band, 22.0))) * (0.5 + 0.1 * abs(blow)) + rnd(vec2(band, 23.0)) * period;
        float n = floor(x / period), along = fract(x / period) * period;
        if (rnd(vec2(band + n * 17.0, 24.0)) > 0.25 + 0.60 * force) continue;
        float len = 110.0 + 260.0 * rnd(vec2(band + n, 25.0));
        if (along > len) continue;
        float phase = x * 0.021 + band * 2.0, amp = 7.0 + 15.0 * rnd(vec2(band, 26.0));
        float y = (band + 0.2 + 0.6 * rnd(vec2(band + n, 27.0))) * bandH + amp * sin(phase);
        if (abs(mid.y - y) > 0.5 * cellPx.y) continue;
        float bright = sin(3.14159 * along / len) * (0.45 + 0.55 * force);
        if (bright > best.x) best = vec2(bright, amp * 0.021 * cos(phase) * dir);
    }
    return best;
}

void main() {
    vec2 px = qt_TexCoord0 * screenPx;
    vec2 ci = floor(px / cellPx);
    vec2 f = fract(px / cellPx);
    vec3 c = cellColour(ci);
    float l = max(c.r, max(c.g, c.b));
    float ramp = tiles - 4.0;
    float idx = floor(pow(l, 0.72) * (ramp - 1.0) + 0.5);

    float tl = lum(ci + vec2(-1, -1)), t = lum(ci + vec2(0, -1)), tr = lum(ci + vec2(1, -1));
    float ml = lum(ci + vec2(-1, 0)),                              mr = lum(ci + vec2(1, 0));
    float bl = lum(ci + vec2(-1, 1)),  b = lum(ci + vec2(0, 1)),  br = lum(ci + vec2(1, 1));
    float gx = (tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl);
    float gy = (bl + 2.0 * b + br) - (tl + 2.0 * t + tr);
    gx *= cellPx.y / cellPx.x;                                     // cells are tall: per pixel, not per cell
    // a lone speck (a star, a grain of pollen) is not an edge: it needs lit cells round it
    float lit = step(0.05, tl) + step(0.05, t) + step(0.05, tr) + step(0.05, ml) + step(0.05, mr) + step(0.05, bl) + step(0.05, b) + step(0.05, br);
    if (length(vec2(gx, gy)) > 1.85 && l > 0.14 && lit >= 3.0) {
        float ang = mod(degrees(atan(gy, gx)) + 90.0 + 22.5, 180.0);   // the edge runs across the gradient (y down)
        idx = ramp + floor(ang / 45.0);                            // 0 "-", 1 "\", 2 "|", 3 "/"
    }

    vec2 e = 0.5 / tilePx;
    float cover = texture(atlas, vec2((idx + clamp(f.x, e.x, 1.0 - e.x)) / tiles, clamp(f.y, e.y, 1.0 - e.y))).r;
    vec3 ink = mix(c, c / max(l, 0.45), 0.60);              // lift dim cells a little; dark markings must stay dark
    vec3 outc = ink * clamp(cover * gain, 0.0, 1.0);
    if (blow != 0.0 && l < 0.05) {                         // behind the flower
        vec2 w = air((ci + 0.5) * cellPx);
        if (w.x > 0.0) {
            float glyph = ramp + (w.y > 0.20 ? 1.0 : w.y < -0.20 ? 3.0 : 0.0);      // \\ / -
            float c3 = texture(atlas, vec2((glyph + clamp(f.x, e.x, 1.0 - e.x)) / tiles, clamp(f.y, e.y, 1.0 - e.y))).r;
            outc = max(outc, vec3(0.72, 0.82, 0.88) * w.x * clamp(c3 * gain, 0.0, 1.0));
        }
    }
    float drop = rain > 0.0 ? drops((ci + 0.5) * cellPx) : 0.0;
    if (drop > 0.0) {
        float slope = blow * 0.17;
        float glyph = ramp + (slope > 0.22 ? 1.0 : slope < -0.22 ? 3.0 : 2.0);     // \ / |
        float c2 = texture(atlas, vec2((glyph + clamp(f.x, e.x, 1.0 - e.x)) / tiles, clamp(f.y, e.y, 1.0 - e.y))).r;
        vec3 water = vec3(0.66, 0.70, 0.76) * drop;
        outc = mix(outc * 0.55, water, clamp(c2 * gain, 0.0, 1.0));
    }
    fragColor = vec4(outc, 1.0) * qt_Opacity;
}
