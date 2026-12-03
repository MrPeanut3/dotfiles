#version 440
// The endless deep zoom: Mandelbrot / Multibrot computed live, anywhere. Perturbation: bin/hc-orbit gives one reference orbit in high
// precision; every point iterates only its small difference from it (float32 is enough for that), going back to the orbit's start
// whenever the difference outgrows it. Same colours as zoom.frag. Drawn into 2x2 texels per character cell, then ascii_live.frag.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 offset;       // the view's middle from the reference, in view heights
    float span;        // view height in plane units
    float aspect;
    float len;         // steps in the reference orbit
    float periodic;    // 1: it is a loop
    float maxit;
    float power;
    float base;        // colours are measured from this escape count
    vec4 c0;
    vec4 c1;
    vec4 c2;
    vec4 c3;
    vec4 c4;
};
layout(binding = 1) uniform sampler2D orbit;

float word(int m, int row) {
    uvec3 a = uvec3(texelFetch(orbit, ivec2(m, row), 0).rgb * 255.0 + 0.5);
    uint d = uint(texelFetch(orbit, ivec2(m, row + 1), 0).r * 255.0 + 0.5);
    return uintBitsToFloat(a.r | (a.g << 8) | (a.b << 16) | (d << 24));
}
vec2 Z(int m) { return vec2(word(m, 0), word(m, 2)); }
vec2 mul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }

void main() {
    vec2 q = vec2((qt_TexCoord0.x - 0.5) * aspect, qt_TexCoord0.y - 0.5) + offset;
    vec2 dc = q * span;
    vec2 dz = vec2(0.0);
    int m = 0, n = int(len + 0.5), most = int(maxit + 0.5), k = int(power + 0.5);
    bool loop = periodic > 0.5;
    vec2 here = Z(0);
    for (int i = 0; i < most; i++) {
        if (k == 2) dz = mul(2.0 * here + dz, dz) + dc;
        else if (k == 3) dz = mul(mul(dz + 3.0 * here, dz) + 3.0 * mul(here, here), dz) + dc;
        else {
            vec2 h2 = mul(here, here);
            dz = mul(mul(mul(dz + 4.0 * here, dz) + 6.0 * h2, dz) + 4.0 * mul(h2, here), dz) + dc;
        }
        m++;
        if (loop && m == n) m = 0;
        here = Z(m);
        vec2 z = here + dz;
        float r2 = dot(z, z);
        if (r2 > 256.0) {
            float mu = float(i) + 2.0 - log(log(sqrt(r2))) / log(power);
            float v = log(1.0 + max(mu - base, 0.0) / (6.0 + base * 0.04));
            float t = v * 0.62;
            float s = pow(clamp(1.0 - abs(mod(t, 2.0) - 1.0), 0.0, 1.0), 1.7) * 4.0;
            vec3 col = s < 1.0 ? mix(c0.rgb, c1.rgb, s) : s < 2.0 ? mix(c1.rgb, c2.rgb, s - 1.0) : s < 3.0 ? mix(c2.rgb, c3.rgb, s - 2.0) : mix(c3.rgb, c4.rgb, s - 3.0);
            fragColor = vec4(col, 1.0) * qt_Opacity;
            return;
        }
        // (compared without squares: those would underflow this deep)
        if (max(abs(z.x), abs(z.y)) < max(abs(dz.x), abs(dz.y)) || (!loop && m == n - 1)) { dz = z; m = 0; here = Z(0); }
    }
    fragColor = vec4(c0.rgb, 1.0) * qt_Opacity;
}
