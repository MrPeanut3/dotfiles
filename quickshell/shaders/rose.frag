#version 440
// The colour pass of the rose: eighteen broad petals placed by the golden angle, each a shell inside the one before it. The outer
// ones open wide and roll their rims back; those further in wrap tighter round the heart. See flower_shell.glsl.
#extension GL_GOOGLE_include_directive : require
#include "flower_base.glsl"

// petals are shells (flower_shell.glsl); these two are only needed by the shared petal marcher, which the rose doesn't use
float halfWidth(Tepal t, float u) { return t.wid; }
float height(Tepal t, float u, float v) { return 0.0; }
// wide most of the way, with a round rim
float outline(float t) { float x = clamp((t - 0.58) / 0.42, 0.0, 1.0); return sqrt(max(1.0 - x * x, 0.0)) * mix(0.75, 1.0, smoothstep(0.0, 0.5, t)); }

#include "flower_parts.glsl"
#include "flower_shell.glsl"

vec3 roseColour(vec2 uv, float k, float f) {
    float u = uv.x, av = abs(uv.y);
    vec3 base = petal.rgb;
    vec3 deep = base * base * 0.55;
    vec3 pale = mix(base, vec3(1.0, 0.90, 0.88), 0.38);
    vec3 c = mix(deep, min(base * 1.18, vec3(1.0)), smoothstep(0.10, 0.75, u));
    c = mix(c, pale, smoothstep(0.72, 1.0, max(u, av * 0.95)) * (0.75 - 0.35 * f));
    float vein = pow(0.5 + 0.5 * cos(uv.y * 19.0 + 1.5 * sin(u * 4.0 + k)), 5.0);
    c *= 1.0 - 0.28 * vein * smoothstep(0.15, 0.5, u);
    return c * (0.90 + 0.20 * hash(k + 5.0));
}

void main() {
    Scene c = begin(-0.48, 0.0);
    vec3 col = vec3(0.0);
    float depth = -10.0;

    stem(c, vec3(0.0, 0.0, -0.95), 1.0, col, depth);                 // the foot of the outer shell: not seen through the heart
    float l1 = smoothstep(1.9, 5.5, age), l2 = smoothstep(1.3, 4.8, age);
    vec3 flutter = swayAmt * vec3(0.035 * sin(time * 1.1 + 0.8), 0.030 * sin(time * 0.87), 0.0);
    vec3 knot = bez(c.s0, c.s1, c.s2, 0.50), knot2 = bez(c.s0, c.s1, c.s2, 0.70);
    if (l1 > 0.0) leaf(c.p, knot + vec3(0.0, 0.0, 0.02), mix(knot, knot + vec3(-0.50, 0.22, 0.2), l1), mix(knot, knot + vec3(-1.15, 0.02, 0.3) + flutter, l1), 0.27 * l1, vec3(0.24, 0.38, 0.25), col, depth);
    if (l2 > 0.0) leaf(c.p, knot2, mix(knot2, knot2 + vec3(0.48, 0.26, 0.2), l2), mix(knot2, knot2 + vec3(1.10, 0.10, 0.3) - flutter, l2), 0.25 * l2, vec3(0.22, 0.35, 0.25), col, depth);

    const int N = 18;
    float opened[SHELLS];
    for (int i = 0; i < N; i++) {
        float k = float(i);
        float f = k / float(N - 1);                                      // 0 the outermost petal, 1 the innermost
        // the outer petals open first, so an inner one is never further open than the one round it
        float open = smoothstep(5.0 + f * 3.0, 8.4 + f * 3.2, age);
        opened[i] = open;
        P[i].a = k * 2.39996 + 0.22 * (hash(k + 2.0) - 0.5);
        P[i].half_ = mix(1.12, 1.45, f) * (0.92 + 0.16 * hash(k + 23.0));
        P[i].R = mix(mix(0.50, 0.19, f), mix(0.70, 0.22, f), open);
        P[i].E = mix(0.0, 0.52 * pow(1.0 - f, 1.6), open);
        P[i].tip = mix(mix(0.56, 0.24, f), mix(1.38, 0.46, pow(f, 0.8)), open);
    }
    int i; vec2 uv; float light; bool back;
    if (age >= 3.0 && shellsAt(c, N, -0.34, 1.0, depth, i, uv, light, back)) {
        float k = float(i), f = k / float(N - 1), open = opened[i];
        light *= 0.30 + 0.95 * smoothstep(0.30, 0.95, uv.x);             // dark between the petals
        light = min(light, 1.18) * grain(uv, k);
        col = roseColour(uv, k, f);
        col = mix(mix(vec3(0.30, 0.44, 0.24), petal.rgb, 0.30 + 0.6 * uv.x), col, smoothstep(0.0, 0.7, open));
        col *= light * (back ? 0.86 : 1.0);
        float rim = max(smoothstep(0.84, 0.97, abs(uv.y)), smoothstep(0.90, 0.98, uv.x));
        col = mix(col, mix(petal.rgb, vec3(1.0, 0.72, 0.74), 0.45), rim * (0.80 - 0.25 * f) * (0.35 + 0.65 * smoothstep(0.0, 0.7, open)));
    }

    finish(c, col, depth);
}
