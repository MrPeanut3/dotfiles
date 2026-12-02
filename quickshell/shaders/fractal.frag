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
    float spanBase;  // the same at home (span / spanBase = how far zoomed out)
    float theta;     // the plane is turned by this
    float aspect;    // texture width / height
    float kind;      // 0 julia, 1 sinejulia, 2 kali, 3 flow / smoke, 4 julia z^n + c, 5 newton on sin(z) (cpar.x = the relaxation), 7 newton on z^n - 1, 8 mandelbrot
    float power;     // juliapow's n
    float maxit;
    float scale;     // kali's grid size
    float bands;
    float phase;
    float gamma;     // the brightness curve of the bands
    vec2 home;       // the view's centre at home: the middle of cell (0,0)
    float cellsz;    // size of one cell of the endless world, in plane units (0: no cells, the plain plane)
    float jitter;    // how far each cell's constant strays from the base one
    float seed;
    vec4 c0;         // the palette: ground, shadow, the picked colour, light, pale
    vec4 c1;
    vec4 c2;
    vec4 c3;
    vec4 c4;
    vec4 w0; vec4 w1; vec4 w2; vec4 w3; vec4 w4; vec4 w5; vec4 w6; vec4 w7; vec4 w8; vec4 w9; vec4 w10;   // flow: (kx, ky, phase, amp)
};

vec2 cmul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }

float wave(vec4 w, vec2 a) { return w.w * sin(w.x * a.x + w.y * a.y + w.z); }

// the fractal's value at plane point p for constant cc: (val, inside)
vec2 field(int k, vec2 p, vec2 cc) {
    float val = 0.0;
    bool inside = false;
    if (k == 0) {
        vec2 z = p;
        float mu = 0.0;
        bool esc = false;
        for (int i = 0; i < 256; i++) {
            if (float(i) >= maxit) break;
            z = cmul(z, z) + cc;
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
            z = cmul(cc, vec2(sin(z.x) * cosh(y), cos(z.x) * sinh(y)));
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
            z = abs(z) / d - cc;
            float ln = length(z);
            m += abs(ln - prev);
            prev = ln;
        }
        val = log(1.0 + m) * 0.7;
    } else if (k == 4 || k == 8) {
        vec2 z = p;
        if (k == 8) cc = p;
        float mu = 0.0;
        bool esc = false;
        int n = int(power + 0.5);
        for (int i = 0; i < 300; i++) {
            if (float(i) >= maxit) break;
            vec2 zp = z;
            for (int j = 1; j < 6; j++) { if (j >= n) break; zp = cmul(zp, z); }
            z = zp + cc;
            float r2 = dot(z, z);
            if (r2 > 256.0) { mu = float(i) + 1.0 - log(max(log(max(sqrt(r2), 1.0001)), 1e-6)) / log(float(n)); esc = true; break; }
        }
        val = esc ? log(1.0 + mu) : 0.0;
        inside = !esc;
    } else if (k == 7) {
        vec2 z = p;
        int n = int(power + 0.5);
        float root = 0.0;
        float its = maxit;
        for (int i = 0; i < 64; i++) {
            if (float(i) >= maxit) break;
            vec2 zq = z;                                   // z^(n-1)
            for (int j = 2; j < 8; j++) { if (j >= n) break; zq = cmul(zq, z); }
            vec2 d = float(n) * zq + vec2(1e-9, 0.0);
            vec2 f = cmul(zq, z) - vec2(1.0, 0.0);
            z -= cmul(f, vec2(d.x, -d.y) / max(dot(d, d), 1e-20));
            if (!(dot(z, z) < 1e30)) z = vec2(1.0, 0.0);
            vec2 zn = z;
            for (int j = 1; j < 8; j++) { if (j >= n) break; zn = cmul(zn, z); }
            if (length(zn - vec2(1.0, 0.0)) < 1e-4) {
                root = mod(floor(atan(z.y, z.x) / (6.28318530718 / float(n)) + 0.5), float(n));
                its = float(i);
                break;
            }
        }
        val = (root + 1.0 - exp(-0.18 * its)) * 0.9;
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
                z = z - cc.x * t;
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
    return vec2(val, inside ? 1.0 : 0.0);
}

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

// the whole world at plane point p: the plain plane (kali, flow), or the endless world of cells; (val, inside)
vec2 world(vec2 p) {
    int k = int(kind + 0.5);
    float val = 0.0;
    bool inside = false;
    if (k == 2 || k == 3 || cellsz <= 0.0) {          // kali and flow already go on for ever
        vec2 fv = field(k, p, cpar);
        val = fv.x;
        inside = fv.y > 0.5;
    } else {
        // An endless world of cells: cell (0,0) is the fractal as made; every other cell is its own variation of it (constant, size, turn
        // and place, from a hash of the cell), and the four cells around a point are blended, so travelling goes from one into the next.
        vec2 u = (p - home) / cellsz;
        vec2 i0 = floor(u);
        vec2 f = u - i0;
        vec2 w1 = smoothstep(vec2(0.3), vec2(0.7), f);
        float v = 0.0;
        float ins = 0.0;
        for (int n = 0; n < 4; n++) {
            vec2 o = vec2(float(n - (n / 2) * 2), float(n / 2));
            vec2 id = i0 + o;
            float wgt = (o.x > 0.5 ? w1.x : 1.0 - w1.x) * (o.y > 0.5 ? w1.y : 1.0 - w1.y);
            if (wgt < 0.001) continue;
            vec2 ra = hash22(id + seed);
            vec2 rb = hash22(id + seed + 17.31);
            vec2 rc = hash22(id + seed + 41.7);
            bool neutral = (abs(id.x) + abs(id.y)) < 0.5;
            vec2 jit = neutral ? vec2(0.0) : (ra - 0.5) * 0.5;
            float zr = neutral ? 1.0 : mix(0.8, 1.3, rb.x);
            float ang = neutral ? 0.0 : (rb.y - 0.5) * 6.2831853;
            vec2 cc = neutral ? cpar : cpar + jitter * (rc - 0.5) * 2.0;
            vec2 d = p - (home + (id + jit) * cellsz);
            vec2 r2 = vec2(cos(ang), sin(ang));
            vec2 zl = home + vec2(d.x * r2.x - d.y * r2.y, d.x * r2.y + d.y * r2.x) * zr;
            vec2 fv = field(k, zl, cc);
            v += wgt * fv.x;
            ins += wgt * fv.y;
        }
        val = v;
        return vec2(val, ins);                 // the blended weight of 'inside', not a yes/no: no hard edges between cells
    }
    return vec2(val, inside ? 1.0 : 0.0);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 q = vec2((uv.x - 0.5) * span * aspect, (uv.y - 0.5) * span);
    vec2 rot = vec2(cos(theta), sin(theta));
    vec2 p = centre + vec2(q.x * rot.x - q.y * rot.y, q.x * rot.y + q.y * rot.x);
    // Zooming out (Super+Shift+scroll) is endless: two octaves of the same world are blended, each scaled about the home view, so as the
    // blobs of one shrink the original fractal fades in again at a larger scale. Never static, at any zoom.
    float lz = log(span / max(spanBase, 1e-6)) / log(4.0);
    float kk = floor(lz);
    float fr = lz - kk;
    vec2 wa = world(home + (p - home) / pow(4.0, kk));
    vec2 wb = wa;
    float wt = smoothstep(0.0, 1.0, fr);
    if (wt > 0.002) wb = world(home + (p - home) / pow(4.0, kk + 1.0));
    float val = mix(wa.x, wb.x, wt);
    float insideW = mix(wa.y, wb.y, wt);
    float t = val * bands + phase / 6.28318530718;
    float i = abs(fract(t) * 2.0 - 1.0);       // the same steps as fractals.palette_gradient: ground gets most, accents least
    vec3 col = c0.rgb;
    col = mix(col, c1.rgb, smoothstep(0.43, 0.49, i));
    col = mix(col, c2.rgb, smoothstep(0.63, 0.69, i));
    col = mix(col, c3.rgb, smoothstep(0.79, 0.85, i));
    col = mix(col, c4.rgb, smoothstep(0.90, 0.96, i));
    col = mix(col, c0.rgb, smoothstep(0.3, 0.7, insideW));
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
