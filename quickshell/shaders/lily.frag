#version 440
// The colour pass of the lily: draws the flower on black into a small texture (2x4 texels per character cell); flower_ascii.frag turns
// that into characters. Each tepal is a height field in its own frame, ray-marched inside its bounding box; stamens, stem and leaves
// are curves projected on the screen. `age` runs the bloom: the stem rises, the bud swells, the tepals open in turn. One unit is a third of the shorter screen side; y is up, z is towards the viewer.
#extension GL_GOOGLE_include_directive : require
#include "flower_base.glsl"

float halfWidth(Tepal t, float u) { return t.wid * pow(max(sin(PI * pow(clamp(u, 0.0, 1.0), 0.78)), 0.0), 0.9) + 0.004; }

float height(Tepal t, float u, float v) {
    float w = halfWidth(t, u);
    float h = t.lift * u - t.curl * u * u * u;                          // rises from the throat, curls back at the tip
    h += t.cup * v * v * w;                                              // cupped across
    h += 0.035 * v * v * v * v * sin(u * 19.0 + t.phase + sign(v) * 1.7) * smoothstep(0.15, 0.5, u);     // wavy edge
    h -= 0.030 * exp(-v * v * 55.0) * (1.0 - u);                         // midrib groove
    return h - t.back;
}

#include "flower_parts.glsl"

vec3 tepalColour(vec2 uv, vec2 flat_, float k) {
    float u = uv.x, v = uv.y, av = abs(v);
    vec3 base = petal.rgb;
    vec3 deep = base * base * 0.75;
    vec3 pale = mix(base, vec3(1.0, 0.96, 0.93), 0.62);
    vec3 c = mix(base, pale, smoothstep(0.70, 1.0, av) * (0.60 + 0.40 * sin(u * 31.0 + k * 2.0 + v * 6.0)));   // pale margin
    c = mix(c, deep, 0.55 * exp(-pow((av - 0.22) * 4.2, 2.0)) * (1.0 - smoothstep(0.55, 0.95, u)));   // darker blaze beside the midrib
    c = mix(c, pale, exp(-v * v * 160.0) * (1.0 - u * 0.7));                        // midrib
    float vein = pow(0.5 + 0.5 * cos(v * 15.0 + 1.2 * sin(u * 3.0)), 4.0);
    c *= 1.0 - 0.55 * vein * smoothstep(0.1, 0.4, u) * (1.0 - av * 0.6);
    c = mix(c, vec3(0.78, 0.86, 0.32), smoothstep(0.36, 0.06, u));                  // green-gold throat
    c = mix(c, vec3(0.97, 0.98, 0.62), exp(-v * v * 40.0) * (1.0 - smoothstep(0.1, 0.55, u)));   // the nectar star
    // freckles
    vec2 g = flat_ * 10.5 + k * 13.0;
    vec2 cell = floor(g);
    vec2 off = vec2(hash2(cell), hash2(cell + 4.7)) * 0.5 + 0.25;
    float dot_ = 1.0 - smoothstep(0.24, 0.34, length(fract(g) - off));
    float where = smoothstep(0.10, 0.22, u) * (1.0 - smoothstep(0.40, 0.62, u)) * (1.0 - smoothstep(0.45, 0.75, av));
    c = mix(c, deep * 0.10, dot_ * where * step(0.30, hash2(cell + 9.1)));
    return c;
}

void main() {
    Scene c = begin(-0.50, 0.0);                                     // the flower's heart is at (0, 0)
    vec3 col = vec3(0.0);
    float depth = -10.0;

    // stem and leaves, behind the flower
    stem(c, vec3(0.0, 0.0, -0.22), 1.0, col, depth);
    vec3 s0 = c.s0, s1 = c.s1, s2 = c.s2;
    float l1 = smoothstep(1.9, 5.5, age), l2 = smoothstep(1.3, 4.8, age);
    vec3 flutter = swayAmt * vec3(0.035 * sin(time * 1.1 + 0.8), 0.030 * sin(time * 0.87), 0.0);
    vec3 knot = bez(s0, s1, s2, 0.62), knot2 = bez(s0, s1, s2, 0.78);
    if (l1 > 0.0) leaf(c.p, knot + vec3(0.0, 0.0, 0.02), mix(knot, vec3(-0.60, -0.80, -0.5), l1), mix(knot, vec3(-1.20, -1.10, -0.4) + flutter, l1), 0.13 * l1, vec3(0.31, 0.44, 0.30), col, depth);
    if (l2 > 0.0) leaf(c.p, knot2, mix(knot2, vec3(0.65, -1.05, -0.6), l2), mix(knot2, vec3(1.10, -0.72, -0.5) - flutter, l2), 0.11 * l2, vec3(0.27, 0.40, 0.30), col, depth);

    // tepals: three narrow outer ones behind, three wide inner ones in front
    float best = 20.0;
    for (int i = 0; i < 6; i++) {
        if (age < 3.0) break;
        bool inner = (i - (i / 2) * 2) == 1;
        float k = float(i);
        float a = k * PI / 3.0 + 0.05 + 0.16 * (hash(k + 2.0) - 0.5);
        Tepal t;
        t.len = (inner ? 1.20 : 1.27) * (0.94 + 0.12 * hash(k + 11.0));
        float low = max(-sin(a), 0.0);
        t.len *= 1.0 - 0.18 * low;
        t.wid = (inner ? 0.37 : 0.24) * (0.92 + 0.16 * hash(k + 23.0));
        t.lift = 0.78 + 0.16 * hash(k + 31.0);
        t.curl = 0.92 + 0.40 * hash(k + 41.0) + 0.24 * low;
        t.sweep = 0.34 * (hash(k + 47.0) - 0.5);
        t.cup = inner ? 0.42 : 0.55;
        t.back = inner ? 0.0 : 0.07;
        t.phase = 6.28 * hash(k + 53.0);
        // opening: the outer three first, then the inner three. Closed, a tepal stands almost along the axis, its tip curling inwards.
        float turn = float(i / 2) + (inner ? 3.0 : 0.0);
        float open = smoothstep(5.2 + turn * 0.65, 8.6 + turn * 0.65, age);
        t.lift = mix(0.16, t.lift, open) + 0.020 * swayAmt * sin(time * 1.25 + k * 1.9) * open;
        t.curl = mix(-0.12, t.curl, open);
        t.cup = mix(0.85, t.cup, open);
        t.sweep *= open;
        t.wid *= mix(inner ? 0.80 : 1.10, 1.0, open);
        t.back = mix(inner ? 0.05 : -0.02, t.back, open);
        vec2 uv; float light; bool back;
        if (!petalAt(c, t, a, (1.0 - open) * 1.36, 0.0, 0.0, best, depth, uv, light, back)) continue;
        light *= 0.72 + 0.28 * smoothstep(0.0, 0.45, uv.x);
        light = max(light, 0.62 * smoothstep(0.30, 0.05, uv.x));                       // shaded down in the throat
        light = min(light, 0.92) * grain(uv, k);
        col = tepalColour(uv, vec2(uv.x * t.len, uv.y * t.wid), k);
        col = mix(mix(vec3(0.40, 0.50, 0.30), petal.rgb, 0.35 + 0.5 * uv.x), col, smoothstep(0.0, 0.75, open));    // a bud is greener
        col *= light * (back ? 0.72 : 1.0);
        col += 0.07 * smoothstep(0.86, 0.99, abs(uv.y)) * petal.rgb;              // lit rim: the edges read as lines
    }

    // stamens and pistil, in the head's coordinates, growing out as the tepals part
    float st = smoothstep(7.4, 11.5, age);
    if (st > 0.0) {
        vec2 q = (c.p - c.head.xy) / c.size;
        float zq = (depth - c.head.z) / c.size;
        for (int i = 0; i < 6; i++) {
            float k = float(i);
            float a = k * PI / 3.0 + 0.55 + 0.5 * (hash(k + 61.0) - 0.5);
            float rr = (0.46 + 0.14 * hash(k + 71.0)) * mix(0.25, 1.0, st);
            vec3 tip = vec3(cos(a) * rr + 0.012 * swayAmt * sin(time * 1.7 + k), sin(a) * rr + 0.10 * st, (0.80 + 0.14 * hash(k + 81.0)) * mix(0.55, 1.0, st));
            stamen(q, c.M, vec3(0.0, 0.0, 0.08), vec3(tip.x * 0.25, tip.y * 0.25, 0.72 * st), tip, vec3(0.90, 0.98, 0.66), vec3(1.0, 0.46, 0.08), vec2(0.085, 0.038), col, zq);
        }
        stamen(q, c.M, vec3(0.0, 0.0, 0.08), vec3(0.02, -0.02, 0.85 * st), vec3(0.20, 0.12, 1.15) * mix(0.4, 1.0, st), vec3(0.62, 0.80, 0.38), vec3(0.72, 0.85, 0.42), vec2(0.070, 0.062), col, zq);
    }

    finish(c, col, depth);
}
