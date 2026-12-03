#version 440
// The colour pass of the sunflower: two rings of narrow petals round a wide domed head of seeds, which are laid in the two sets of
// spirals a real head has. See flower_parts.glsl for the shared parts.
#extension GL_GOOGLE_include_directive : require
#include "flower_base.glsl"

float halfWidth(Tepal t, float u) { return t.wid * pow(max(sin(PI * pow(clamp(u, 0.0, 1.0), 0.80)), 0.0), 0.75) + 0.004; }

float height(Tepal t, float u, float v) {
    float w = halfWidth(t, u);
    float h = t.lift * u - t.curl * u * u * u;
    h += t.cup * v * v * w;
    h -= 0.022 * (exp(-(v - 0.35) * (v - 0.35) * 90.0) + exp(-(v + 0.35) * (v + 0.35) * 90.0)) * (1.0 - u * u);     // two grooves
    return h - t.back;
}

#include "flower_parts.glsl"

const float DISC = 0.46;

vec3 petalColour(vec2 uv, float k) {
    float u = uv.x, v = uv.y;
    vec3 base = petal.rgb;
    vec3 c = mix(base * vec3(0.95, 0.66, 0.40), base, smoothstep(0.0, 0.45, u));           // warmer at the foot
    c = mix(c, mix(base, vec3(1.0, 0.98, 0.80), 0.40), smoothstep(0.55, 1.0, u));
    float groove = exp(-(abs(v) - 0.35) * (abs(v) - 0.35) * 70.0);
    c *= 1.0 - 0.32 * groove * (1.0 - u * 0.6);
    return c * (0.90 + 0.18 * hash(k + 5.0));
}

// the head: a low dome across the flower's axis, hit at (x, y) in flower space
void disc(Scene c, float grown, inout float best, inout vec3 col, inout float depth) {
    vec2 q = (c.p - c.head.xy) / c.size;
    vec3 o = c.inv * vec3(q, 4.0), d = c.inv * vec3(0.0, 0.0, -1.0);
    float radius = DISC * mix(0.55, 1.0, grown);
    float z = 0.16, s = 0.0;
    for (int i = 0; i < 4; i++) {
        s = (z - o.z) / d.z;
        vec2 at = (o + d * s).xy;
        z = 0.02 + 0.15 * max(1.0 - dot(at, at) / (radius * radius), 0.0);
    }
    vec2 at = (o + d * s).xy;
    float r = length(at) / radius;
    float seen = c.head.z + c.size * (4.0 - s);
    if (s <= 0.0 || r >= 1.0 || seen <= depth) return;
    best = s;
    depth = seen;
    float a = atan(at.y, at.x);
    float spiral = cos(13.0 * a + 17.0 * r) * cos(21.0 * a - 19.0 * r);                    // seeds where the two sets cross
    vec3 heart = mix(vec3(0.30, 0.30, 0.10), vec3(0.42, 0.20, 0.07), smoothstep(0.18, 0.45, r));
    heart = mix(heart, vec3(0.52, 0.27, 0.07), smoothstep(0.55, 0.78, r));
    vec3 seed_ = heart * (0.22 + 1.35 * smoothstep(-0.15, 0.55, spiral));
    // the ring of open florets: bright pollen
    float ring = exp(-(r - 0.76) * (r - 0.76) * 90.0);
    seed_ = mix(seed_, vec3(1.0, 0.74, 0.16), ring * smoothstep(-0.2, 0.35, spiral) * grown);
    seed_ *= 1.0 - 0.85 * smoothstep(0.86, 0.95, r);                  // a dark gap before the petals
    col = seed_ * (0.80 + 0.35 * dot(normalize(vec3(at * 0.9, 0.8)), normalize(vec3(-0.45, 0.65, 0.62))));
}

void main() {
    Scene c = begin(-0.42, -0.04);
    vec3 col = vec3(0.0);
    float depth = -10.0;

    stem(c, vec3(0.0, 0.0, -0.20), 1.45, col, depth);
    float l1 = smoothstep(1.9, 5.5, age), l2 = smoothstep(1.3, 4.8, age);
    vec3 flutter = swayAmt * vec3(0.035 * sin(time * 1.1 + 0.8), 0.030 * sin(time * 0.87), 0.0);
    vec3 knot = bez(c.s0, c.s1, c.s2, 0.74), knot2 = bez(c.s0, c.s1, c.s2, 0.84);
    if (l1 > 0.0) leaf(c.p, knot + vec3(0.0, 0.0, 0.02), mix(knot, knot + vec3(-0.65, 0.35, 0.2), l1), mix(knot, knot + vec3(-1.45, -0.10, 0.3) + flutter, l1), 0.36 * l1, vec3(0.30, 0.45, 0.24), col, depth);
    if (l2 > 0.0) leaf(c.p, knot2, mix(knot2, knot2 + vec3(0.62, 0.38, 0.2), l2), mix(knot2, knot2 + vec3(1.40, 0.02, 0.3) - flutter, l2), 0.32 * l2, vec3(0.27, 0.41, 0.24), col, depth);

    float best = 20.0;
    float opened = smoothstep(5.2, 10.5, age);
    if (age >= 3.0) disc(c, opened, best, col, depth);
    if (age >= 3.0 && opened < 1.0 && depth > -5.0) col = mix(vec3(0.34, 0.46, 0.22) * (0.5 + col.r * 1.4), col, opened);      // a green bud

    const int N = 15;
    for (int i = 0; i < 2 * N; i++) {
        if (age < 3.0) break;
        bool inner = i >= N;
        float k = float(i);
        float a = (k + (inner ? 0.5 : 0.0)) * 2.0 * PI / float(N) + 0.14 * (hash(k + 2.0) - 0.5);
        float turn = hash(k + 7.0);
        float open = smoothstep((inner ? 6.2 : 5.2) + turn * 1.6, (inner ? 10.0 : 8.8) + turn * 1.6, age);
        Tepal t;
        t.len = (inner ? 0.66 : 0.76) * (0.88 + 0.24 * hash(k + 11.0));
        t.wid = (inner ? 0.110 : 0.125) * (0.86 + 0.28 * hash(k + 23.0));
        t.lift = (inner ? 0.30 : 0.16) + 0.16 * (hash(k + 31.0) - 0.5);
        t.curl = 0.24 + 0.34 * hash(k + 41.0);
        t.cup = 0.50;
        t.back = inner ? 0.0 : 0.04;
        t.sweep = 0.16 * (hash(k + 47.0) - 0.5);
        t.phase = 6.28 * hash(k + 53.0);
        t.lift = mix(-0.10, t.lift, open) + 0.020 * swayAmt * sin(time * 1.25 + k * 1.9) * open;
        t.curl = mix(0.10, t.curl, open);
        t.len *= mix(0.72, 1.0, open);
        float beta = (1.0 - open) * (inner ? 1.95 : 1.75);               // closed: folded over the head
        float root = DISC * mix(0.55, 1.0, opened) - 0.07;
        vec2 uv; float light; bool back;
        if (!petalAt(c, t, a, beta, root, inner ? 0.05 : 0.0, best, depth, uv, light, back)) continue;
        light *= 0.45 + 0.55 * smoothstep(0.0, 0.35, uv.x);
        light = min(light, 0.98) * grain(uv, k);
        col = petalColour(uv, k);
        col = mix(mix(vec3(0.36, 0.48, 0.22), petal.rgb, 0.25 + 0.5 * uv.x), col, smoothstep(0.0, 0.7, open));
        col *= light * (back ? 0.76 : 1.0) * (inner ? 1.08 : 0.72);
        col += 0.16 * smoothstep(0.78, 0.99, abs(uv.y)) * petal.rgb * (inner ? 1.0 : 0.6);
    }

    finish(c, col, depth);
}
