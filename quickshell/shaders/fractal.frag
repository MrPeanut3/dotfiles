#version 440
// A live fractal for an .asciiwall pack with "live": "fractal": every texel is one sample of the fractal (the texture has 2x2 texels per
// character cell, so the ASCII pass gets a smoothed value). The maths is the same as fractals.py (the preview of the pack): keep them the same.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 centre;     // the point of the plane under the middle of the texture
    vec2 cpar;       // julia / sinejulia constant, kali's c
    float span;      // plane units top to bottom
    float theta;     // the plane is turned by this
    float aspect;    // texture width / height
    float kind;      // 0 julia, 1 sinejulia, 2 kali, 3 flow / smoke, 4 julia z^n + c, 5 newton on sin(z) (cpar.x = the relaxation)
    float power;     // juliapow's n
    float maxit;
    float scale;     // kali's grid size
    float bands;
    float phase;
    float gamma;     // the brightness curve of the bands
    vec4 dark;
    vec4 base;
    vec4 pale;
    vec4 w0; vec4 w1; vec4 w2; vec4 w3; vec4 w4; vec4 w5; vec4 w6; vec4 w7; vec4 w8; vec4 w9; vec4 w10;   // flow: (kx, ky, phase, amp)
};

vec2 cmul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }

float wave(vec4 w, vec2 a) { return w.w * sin(w.x * a.x + w.y * a.y + w.z); }

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 q = vec2((uv.x - 0.5) * span * aspect, (uv.y - 0.5) * span);
    vec2 rot = vec2(cos(theta), sin(theta));
    vec2 p = centre + vec2(q.x * rot.x - q.y * rot.y, q.x * rot.y + q.y * rot.x);
    float val = 0.0;
    bool inside = false;
    int k = int(kind + 0.5);
    if (k == 0) {
        vec2 z = p;
        float mu = 0.0;
        bool esc = false;
        for (int i = 0; i < 256; i++) {
            if (float(i) >= maxit) break;
            z = cmul(z, z) + cpar;
            float r2 = dot(z, z);
            if (r2 > 256.0) { mu = float(i) + 1.0 - log(max(log(max(sqrt(r2), 1.0001)), 1e-6)) / log(2.0); esc = true; break; }
        }
        val = esc ? log(1.0 + mu) : 0.0;
        inside = !esc;
    } else if (k == 1) {
        vec2 z = p;
        float mu = 0.0;
        bool esc = false;
        for (int i = 0; i < 128; i++) {
            if (float(i) >= maxit) break;
            float y = clamp(z.y, -60.0, 60.0);
            z = cmul(cpar, vec2(sin(z.x) * cosh(y), cos(z.x) * sinh(y)));
            float r = length(z);
            if (!(r < 1e30)) r = 80.0;
            if (r > 40.0) { mu = float(i) + 1.0 - log(log(max(r, 1.0001)) / log(40.0) + 1e-6) / 1.5; esc = true; break; }
        }
        val = esc ? log(1.0 + mu) : 0.0;
        inside = !esc;
    } else if (k == 2) {
        vec2 s = p / scale;
        vec2 z = abs(mod(s, 2.0) - 1.0);
        float m = 0.0;
        float prev = length(z);
        for (int i = 0; i < 6; i++) {
            float d = max(dot(z, z), 1e-4);
            z = abs(z) / d - cpar;
            float ln = length(z);
            m += abs(ln - prev);
            prev = ln;
        }
        val = log(1.0 + m) * 0.7;
    } else if (k == 4) {
        vec2 z = p;
        float mu = 0.0;
        bool esc = false;
        int n = int(power + 0.5);
        for (int i = 0; i < 160; i++) {
            if (float(i) >= maxit) break;
            vec2 zp = z;
            for (int j = 1; j < 6; j++) { if (j >= n) break; zp = cmul(zp, z); }
            z = zp + cpar;
            float r2 = dot(z, z);
            if (r2 > 256.0) { mu = float(i) + 1.0 - log(max(log(max(sqrt(r2), 1.0001)), 1e-6)) / log(float(n)); esc = true; break; }
        }
        val = esc ? log(1.0 + mu) : 0.0;
        inside = !esc;
    } else if (k == 5) {
        vec2 z = p;
        float root = 0.0;
        float its = maxit;
        bool done = false;
        for (int i = 0; i < 64; i++) {
            if (float(i) >= maxit) break;
            if (!done) {
                float y2 = clamp(2.0 * z.y, -60.0, 60.0);
                vec2 t = vec2(sin(2.0 * z.x), sinh(y2)) / (cos(2.0 * z.x) + cosh(y2));
                z = z - cpar.x * t;
                float yy = clamp(z.y, -60.0, 60.0);
                if (length(vec2(sin(z.x) * cosh(yy), cos(z.x) * sinh(yy))) < 1e-3) {
                    root = mod(floor(z.x / 3.14159265359 + 0.5), 4.0);
                    its = float(i);
                    done = true;
                }
            }
        }
        val = (root + 1.0 - exp(-0.2 * its)) * 0.9;
    } else {
        float a0 = wave(w0, p) + wave(w1, p) + wave(w2, p);
        float a1 = wave(w3, p.yx) + wave(w4, p.yx) + wave(w5, p.yx);
        vec2 uu = p + 2.4 * vec2(a0, a1);
        float f = wave(w6, uu) + wave(w7, uu) + wave(w8, uu) + wave(w9, uu) + wave(w10, uu);
        val = f * 0.5 + 0.5;
    }
    float i = 0.5 + 0.5 * sin(val * bands * 6.28318530718 + phase);
    i = pow(i, gamma);
    float lo = clamp(i * 1.8, 0.0, 1.0);
    float hi = clamp(i * 2.2 - 1.2, 0.0, 1.0);
    vec3 col = dark.rgb + (base.rgb - dark.rgb) * lo;
    col = col + (pale.rgb - col) * hi * 0.85;
    if (inside) col = dark.rgb * 0.5;
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
