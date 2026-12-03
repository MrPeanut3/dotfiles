#version 440
// The colour pass of the tulip: seen from the side, six tall petals standing in a cup (three outside, three inside) that opens a
// little, on an upright stem between two long blade leaves. The petals are nested shells (flower_shell.glsl).
#extension GL_GOOGLE_include_directive : require
#include "flower_base.glsl"

// petals are shells (flower_shell.glsl); these two are only needed by the shared petal marcher, which the tulip doesn't use
float halfWidth(Tepal t, float u) { return t.wid; }
float height(Tepal t, float u, float v) { return 0.0; }
// full, drawn to a soft point
float outline(float t) { float x = clamp((t - 0.45) / 0.55, 0.0, 1.0); return pow(max(1.0 - x * x, 0.0), 0.8); }

#include "flower_parts.glsl"
#include "flower_shell.glsl"

vec3 tulipColour(vec2 uv, float k) {
    float u = uv.x, v = uv.y, av = abs(v);
    vec3 base = petal.rgb;
    vec3 deep = base * base * 0.70;
    vec3 pale = mix(base, vec3(1.0, 0.95, 0.72), 0.55);
    vec3 c = mix(base, deep, 0.34 * exp(-v * v * 7.0) * smoothstep(0.1, 0.9, u));         // a dark flame up the middle
    c = mix(c, pale, smoothstep(0.55, 1.0, av) * (0.55 + 0.35 * sin(u * 23.0 + k * 3.0)));
    c = mix(c, vec3(0.98, 0.86, 0.35), smoothstep(0.34, 0.02, u));                          // yellow foot
    float vein = pow(0.5 + 0.5 * cos(v * 24.0 + 0.8 * sin(u * 5.0 + k)), 4.0);
    return c * (1.0 - 0.30 * vein * smoothstep(0.12, 0.45, u));
}

void main() {
    Scene c = begin(-1.30, 0.42);                                        // the axis points up the screen
    vec3 col = vec3(0.0);
    float depth = -10.0;

    stem(c, vec3(0.0, 0.0, -0.06), 0.95, col, depth);
    float l1 = smoothstep(1.6, 5.8, age), l2 = smoothstep(1.2, 5.0, age);
    vec3 flutter = swayAmt * vec3(0.030 * sin(time * 1.1 + 0.8), 0.015 * sin(time * 0.87), 0.0);
    vec3 foot = vec3(c.s2.x, -2.05, -0.5);
    if (l1 > 0.0) leaf(c.p, foot, mix(foot, vec3(-0.95, -1.35, -0.3), l1), mix(foot, vec3(-0.62, -0.18, -0.2) + flutter, l1), 0.21 * l1, vec3(0.28, 0.43, 0.32), col, depth);
    if (l2 > 0.0) leaf(c.p, foot, mix(foot, vec3(0.88, -1.50, -1.2), l2), mix(foot, vec3(0.78, -0.50, -1.1) - flutter, l2), 0.17 * l2, vec3(0.24, 0.37, 0.30), col, depth);

    float opened[SHELLS];
    for (int i = 0; i < 6; i++) {
        float k = float(i);
        bool inner = i >= 3;
        float f = k / 5.0;
        // petal 0 is the outermost: it opens first
        float open = smoothstep(5.6 + k * 0.32, 10.0 + k * 0.36, age);
        opened[i] = open;
        P[i].a = (inner ? PI / 3.0 : 0.0) + k * 2.0 * PI / 3.0 + 0.42 + 0.14 * (hash(k + 2.0) - 0.5);
        P[i].half_ = (inner ? 1.18 : 1.26) * (0.95 + 0.10 * hash(k + 23.0));
        float R = (inner ? 0.50 : 0.56) - 0.014 * (inner ? k - 3.0 : k);
        P[i].R = R * mix(0.84, 1.0, open);
        P[i].E = mix(0.0, 0.13 - 0.10 * f, open);
        P[i].tip = mix(0.20 - 0.08 * f, 0.66 - 0.18 * f, open);
    }
    int i; vec2 uv; float light; bool back;
    if (age >= 3.0 && shellsAt(c, 6, 0.50, 1.30, depth, i, uv, light, back)) {
        float k = float(i), open = opened[i];
        light *= 0.66 + 0.34 * smoothstep(0.0, 0.5, uv.x);
        light = clamp(light * 1.30, 0.62, 1.18) * grain(uv, k);
        light *= 1.0 - 0.34 * smoothstep(-0.2, -0.95, uv.y);                // each petal turns from light to shade across
        col = tulipColour(uv, k);
        col = mix(mix(vec3(0.34, 0.47, 0.28), petal.rgb, 0.25 + 0.65 * uv.x), col, smoothstep(0.0, 0.7, open));
        col *= light * (back ? 1.0 : 0.62) * (i >= 3 ? 0.86 : 1.0);
        float rim = max(smoothstep(0.80, 0.96, abs(uv.y)), smoothstep(0.93, 0.99, uv.x));
        col = mix(col, mix(petal.rgb, vec3(1.0, 0.93, 0.70), 0.5), 0.85 * rim * (0.35 + 0.65 * smoothstep(0.0, 0.7, open)));
    }

    finish(c, col, depth);
}
