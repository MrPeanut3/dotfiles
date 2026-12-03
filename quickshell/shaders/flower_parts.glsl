// Shared body of the garden flower shaders: marching a petal (needs the flower's halfWidth() and height()), curves for
// stamens and leaves, the stem, placing and lighting a petal, particles. See flower_base.glsl.
// p in the tepal's frame: x along it, y across, z out of its face
float side(Tepal t, vec3 p, out float u, out float v) {
    u = p.x / t.len;
    v = (p.y - t.sweep * u * u) / halfWidth(t, u);
    return p.z - height(t, clamp(u, 0.0, 1.0), clamp(v, -1.0, 1.0));
}

bool hitTepal(Tepal t, vec3 o, vec3 d, inout float best, out vec2 uv, out vec3 nrm) {
    vec3 lo = vec3(0.0, -t.wid - abs(t.sweep) - 0.02, -0.95), hi = vec3(t.len, t.wid + abs(t.sweep) + 0.02, 0.75);
    vec3 inv = 1.0 / (d + vec3(1e-5));
    vec3 a = (lo - o) * inv, b = (hi - o) * inv;
    float t0 = max(max(min(a.x, b.x), min(a.y, b.y)), min(a.z, b.z));
    float t1 = min(min(max(a.x, b.x), max(a.y, b.y)), max(a.z, b.z));
    t0 = max(t0, 0.0);
    t1 = min(t1, best);
    if (t1 <= t0) return false;
    const int N = 48;
    float dt = (t1 - t0) / float(N);
    float u, v, pu, pv;
    float prev = side(t, o + d * t0, pu, pv);
    for (int i = 1; i <= N; i++) {
        float s = t0 + dt * float(i);
        float f = side(t, o + d * s, u, v);
        if (f * prev <= 0.0) {
            float x = s - dt, y = s;
            for (int j = 0; j < 7; j++) {
                float m = 0.5 * (x + y);
                if (side(t, o + d * m, u, v) * prev > 0.0) x = m; else y = m;
            }
            side(t, o + d * y, u, v);
            if (u > 0.0 && u < 1.0 && abs(v) < 1.0) {
                best = y;
                uv = vec2(u, v);
                float e = 0.006, w = halfWidth(t, u);
                float hu = (height(t, min(u + e, 1.0), v) - height(t, max(u - e, 0.0), v)) / (2.0 * e * t.len);
                float hv = (height(t, u, min(v + 0.03, 1.0)) - height(t, u, max(v - 0.03, -1.0))) / (0.06 * w);
                nrm = normalize(vec3(-hu, -hv, 1.0));
                return true;
            }
        }
        prev = f;
    }
    return false;
}

// ---- curves on screen ----
vec3 bez(vec3 a, vec3 b, vec3 c, float t) { return mix(mix(a, b, t), mix(b, c, t), t); }
float seg(vec2 p, vec2 a, vec2 b, out float h) {
    vec2 pa = p - a, ba = b - a;
    h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

// a filament from the throat with an anther (or the pistil's knob) at its end, all given in flower space
void stamen(vec2 p, mat3 M, vec3 a, vec3 b, vec3 c, vec3 fil, vec3 head, vec2 headSize, inout vec3 col, inout float depth) {
    vec3 prev = M * a;
    for (int i = 1; i <= 12; i++) {
        float t = float(i) / 12.0;
        vec3 cur = M * bez(a, b, c, t);
        float h;
        float d = seg(p, prev.xy, cur.xy, h);
        float z = mix(prev.z, cur.z, h);
        float w = mix(0.022, 0.015, t);
        if (d < w && z > depth - 0.02) { depth = max(depth, z); col = fil * (1.05 - 0.3 * d / w); }
        else if (d < w * 1.9 && z > depth) col *= mix(0.45, 1.0, smoothstep(w, w * 1.9, d));
        prev = cur;
    }
    vec3 tip = M * c, near_ = M * bez(a, b, c, 0.9);
    vec2 dir = normalize(tip.xy - near_.xy + vec2(1e-4));
    vec2 q = p - tip.xy;
    vec2 r = vec2(dot(q, vec2(-dir.y, dir.x)), dot(q, dir));      // the anther lies across the filament
    float e = length(r / headSize);
    if (e < 1.0 && tip.z + 0.03 > depth) { depth = tip.z + 0.03; col = head * (1.25 - 0.45 * e + 0.25 * hash2(floor(p * 90.0))); }
    else if (e < 1.7 && tip.z > depth) col *= mix(0.25, 1.0, smoothstep(1.0, 1.7, e));
}

void leaf(vec2 p, vec3 a, vec3 b, vec3 c, float wid, vec3 tint, inout vec3 col, inout float depth) {
    // blown with the wind: the tip most, quivering the harder it blows
    float g = gustAt(c.x, 0.0), push = blow * g;
    float flap = abs(blow) * g * (0.012 * sin(time * 8.3 + c.x * 5.0) + 0.006 * sin(time * 13.7 + c.y * 9.0));
    b += vec3(0.032 * push, 0.5 * flap, 0.0);
    c += vec3(0.085 * push, 1.6 * flap - 0.016 * abs(push), 0.0);
    float best = 1e3, at = 0.0, sgn = 0.0, z = 0.0;
    vec2 prev = a.xy;
    for (int i = 1; i <= 20; i++) {
        vec2 cur = bez(a, b, c, float(i) / 20.0).xy;
        float h;
        float d = seg(p, prev, cur, h);
        if (d < best) {
            best = d;
            at = (float(i - 1) + h) / 20.0;
            vec2 t = cur - prev, q = p - prev;
            sgn = sign(t.x * q.y - t.y * q.x);
            z = bez(a, b, c, at).z;
        }
        prev = cur;
    }
    float w = wid * pow(max(sin(PI * pow(at, 0.7)), 0.0), 0.9);
    if (best < w && z > depth) {
        float v = best / w;
        depth = z;
        col = tint * (sgn > 0.0 ? 0.55 + 0.75 * sin(v * 2.6) : 0.30 + 0.45 * v) * (0.70 + 0.45 * at);
        col *= 1.0 - 0.30 * pow(0.5 + 0.5 * cos(v * 14.0 - at * 5.0), 5.0);      // parallel veins
        col = mix(col, tint * 1.5, exp(-v * v * 60.0));
    }
}

// ---- the scene ----
struct Scene {
    vec2 p;          // this pixel, in flower units, the flower's heart at (0, 0)
    vec2 blk;        // its block, for the scattering
    float grow;      // 0..1 the stem rising
    float size;      // the head swelling
    float wind;
    mat3 M, inv;     // flower space -> view and back
    vec3 sway;
    vec3 s0, s1, s2; // the stem: top, middle, foot
    vec3 head;       // where the head sits while the stem grows
};

// tilt: how the flower's axis leans (about -PI/2: it points up the screen); heart: how far below the lily's the heart sits
Scene begin(float tilt, float heart) {
    Scene c;
    float unit = min(screenPx.x, screenPx.y) / 3.0;
    vec2 px = qt_TexCoord0 * screenPx;
    vec2 p = vec2(px.x - screenPx.x * 0.5, screenPx.y * 0.44 - px.y) / unit;
    p.y += heart;
    c.grow = smoothstep(0.8, 5.0, age);
    c.size = mix(0.13, 1.0, smoothstep(3.2, 10.0, age));
    c.wind = swayAmt * (0.65 * sin(time * 0.71) + 0.35 * sin(time * 1.63 + 1.3));
    float lean = blow * gustAt(0.0, 0.35) * c.grow;                  // the head answers a moment after the gust, and swings on
    float spring = blow * c.grow * (0.10 * sin(time * 3.3) + 0.05 * sin(time * 5.2 + 1.0)) * gustAt(0.0, 0.0);
    float roll = -0.050 * (lean + spring);                           // the head tips over with the wind
    c.M = mat3(cos(roll), sin(roll), 0.0,  -sin(roll), cos(roll), 0.0,  0.0, 0.0, 1.0)
          * rotX(tilt + 0.030 * swayAmt * sin(time * 0.37) * c.grow) * rotY(0.20 + 0.15 * (hash(1.0) - 0.5) + 0.085 * min(swayAmt, 1.5) * sin(time * 0.23))
          * mat3(cos(0.028 * c.wind), sin(0.028 * c.wind), 0.0,  -sin(0.028 * c.wind), cos(0.028 * c.wind), 0.0,  0.0, 0.0, 1.0);
    c.inv = transpose(c.M);
    c.blk = floor(p * 30.0);
    p -= scatter * scatter * vec2((hash2(c.blk) - 0.5) * 1.1 + 0.55, (hash2(c.blk + 3.0) - 0.5) * 0.9 + 0.25);
    c.p = p;
    return c;
}

// The stem hangs straight down on the screen from `root` (flower space), behind the flower.
void stem(inout Scene c, vec3 root, float thick, inout vec3 col, inout float depth) {
    float bend = blow * gustAt(0.0, 0.12) * c.grow;
    float over = 0.105 * (bend + 0.8 * blow * c.grow * 0.12 * sin(time * 3.3 + 0.6));
    c.sway = vec3(0.075 * c.wind + over, 0.012 * swayAmt * sin(time * 1.42) - 0.22 * over * over, 0.0);      // bent over, so lower
    c.s0 = c.M * root + c.sway;
    c.s2 = vec3(-0.10, -2.0 - max(-c.s0.y - 0.3, 0.0), -0.9);
    c.s1 = vec3(0.16, -0.85, -0.9) + c.sway * 0.38;                  // the foot holds: the stem arches
    vec3 tipAt = bez(c.s0, c.s1, c.s2, 1.0 - c.grow);                 // the top of the stem as far as it has grown
    c.head = tipAt - c.M * (root * c.size);
    if (age <= 0.8) return;
    vec3 prev = tipAt;
    for (int i = 1; i <= 24; i++) {
        float t = mix(1.0 - c.grow, 1.0, float(i) / 24.0);
        vec3 cur = bez(c.s0, c.s1, c.s2, t);
        float h;
        float d = seg(c.p, prev.xy, cur.xy, h);
        float w = thick * mix(0.075, 0.050, smoothstep(0.0, 0.25, t - (1.0 - c.grow))) * (0.45 + 0.55 * c.grow);
        float z = mix(prev.z, cur.z, h);
        if (d < w && z > depth) {
            depth = z;
            float x = (c.p.x - mix(prev.x, cur.x, h)) / w;
            col = vec3(0.36, 0.47, 0.31) * (0.45 + 0.65 * sqrt(max(1.0 - x * x, 0.0)) - 0.2 * x);
        }
        prev = cur;
    }
}

// A petal: turned `a` round the flower's axis, its foot `out_` from the axis and `up` along it, raised `beta` (0 lies flat
// across the axis, about PI/2 stands along it). True when it is the nearest thing at this pixel; uv and the lit amount come back.
bool petalAt(Scene c, Tepal t, float a, float beta, float out_, float up, inout float best, inout float depth, out vec2 uv, out float light, out bool back) {
    vec2 q = (c.p - c.head.xy) / c.size;
    vec3 fo = c.inv * vec3(q, 4.0), fd = c.inv * vec3(0.0, 0.0, -1.0);
    mat3 hinge = mat3(cos(beta), 0.0, -sin(beta),  0.0, 1.0, 0.0,  sin(beta), 0.0, cos(beta));
    mat3 Ra = mat3(cos(a), -sin(a), 0.0,  sin(a), cos(a), 0.0,  0.0, 0.0, 1.0);
    mat3 R = hinge * Ra;
    vec3 to = hinge * (Ra * fo - vec3(out_, 0.0, up)), td = R * fd;
    vec3 n;
    float shake = abs(blow) * gustAt(0.0, 0.0);                      // petals tremble in the wind
    t.lift += 0.011 * shake * sin(time * 9.1 + a * 3.0);
    t.sweep += 0.010 * shake * sin(time * 7.3 + a * 5.0);
    float was = best;
    if (!hitTepal(t, to, td, best, uv, n)) return false;
    float z = c.head.z + c.size * (4.0 - best);
    if (z <= depth) { best = was; return false; }
    depth = z;
    vec3 vn = c.M * (transpose(R) * n);                    // normal in view space
    back = vn.z < 0.0;
    if (back) vn = -vn;
    float diff = max(dot(vn, normalize(vec3(-0.45, 0.65, 0.62))), 0.0);
    light = 0.54 + 0.74 * diff * diff + 0.10 * diff;
    return true;
}

float grain(vec2 uv, float k) { return 0.88 + 0.26 * hash2(floor(vec2(uv.x * 46.0, uv.y * 13.0) + k * 17.0)); }

// a position drifting with the wind, kept on screen (it wraps from one side to the other)
float drift(float x, float speed, float half_) { return mod(x + (time + surge()) * blow * speed + half_, 2.0 * half_) - half_; }

// stars, pollen, fireflies and the scattering at the end
void finish(Scene c, vec3 col, float depth) {
    vec2 p = c.p;
    float half_ = 0.5 * screenPx.x / (min(screenPx.x, screenPx.y) / 3.0) + 0.1;     // half the screen's width, flower units
    float on = smoothstep(4.0, 9.0, age);
    bool open_ = depth < -5.0;                                       // nothing of the flower here
    if (open_ && motes > 0.0) {                                      // stars behind, hidden by rain clouds
        vec2 g = p * 3.2;
        vec2 cell = floor(g);
        if (hash2(cell + 31.0) > 1.0 - 0.10 * motes) {
            vec2 at = vec2(hash2(cell + 1.3), hash2(cell + 2.9)) * 0.8 + 0.1;
            float tw = 0.30 + 0.70 * pow(0.5 + 0.5 * sin(time * (0.5 + hash2(cell) * 1.4) + 6.28 * hash2(cell + 5.0)), 3.0);
            if (length(fract(g) - at) < 0.035) col = vec3(0.75, 0.80, 0.92) * tw * on * 0.8 * max(1.0 - 0.55 * rain, 0.0);
        }
    }
    // pollen: rises from round the flower, swirls, and streams off with the wind; some passes in front
    for (int i = 0; i < 90; i++) {
        if (float(i) >= 32.0 * motes) break;
        float k = float(i);
        bool front = hash(k + 650.0) > 0.75;
        if (!front && !open_) continue;
        float life = fract(time * (0.018 + 0.026 * hash(k + 700.0)) + hash(k + 800.0));
        vec2 at = vec2((hash(k + 900.0) - 0.5) * 3.6, -1.4 + 3.0 * life);
        at += vec2(sin(time * (0.4 + 0.5 * hash(k + 910.0)) + k), 0.6 * cos(time * (0.3 + 0.4 * hash(k + 920.0)) + k * 1.7)) * (0.10 + 0.02 * abs(blow));
        at.x = drift(at.x, 0.07 + 0.09 * hash(k + 930.0), half_);
        vec2 q = p - at;
        q.x /= 1.0 + 0.55 * abs(blow);                               // smeared by speed
        float size = 0.008 + 0.007 * hash(k + 940.0);
        float glint = 0.65 + 0.35 * sin(time * (2.0 + 3.0 * hash(k + 950.0)) + k);
        if (length(q) < size) col = mix(vec3(1.0, 0.72, 0.30), vec3(1.0, 0.93, 0.70), hash(k + 960.0)) * sin(PI * life) * glint * on;
    }
    // petals torn loose in a strong wind: they tumble across, turning over as they go
    for (int i = 0; i < 14; i++) {
        if (float(i) >= 3.2 * (abs(blow) - 1.5)) break;
        float k = float(i);
        vec2 at = vec2((hash(k + 2100.0) - 0.5) * 2.0 * half_, 0.0);
        at.x = drift(at.x, 0.20 + 0.14 * hash(k + 2200.0), half_);
        float fall = fract(hash(k + 2300.0) - time * (0.035 + 0.030 * hash(k + 2400.0)));
        at.y = -1.7 + 3.4 * fall + 0.16 * sin(time * (1.1 + hash(k + 2500.0)) + k) + 0.07 * sin(time * 3.1 + k * 2.0);
        float turn = time * (1.5 + 2.5 * hash(k + 2600.0)) * sign(blow) + k;
        vec2 q = mat2(cos(turn), -sin(turn), sin(turn), cos(turn)) * (p - at);
        float len = 0.050 + 0.035 * hash(k + 2700.0);
        float flat_ = 0.22 + 0.34 * abs(sin(turn * 0.7 + k));               // seen edge on, then face on
        float e = length(q / vec2(len, len * flat_));
        if (e < 1.0 && (open_ || hash(k + 2800.0) > 0.6)) col = petal.rgb * (0.55 + 0.45 * (1.0 - e) + 0.30 * flat_) * on;
    }
    // fireflies: wander on looping paths, pulse, and light what is round them
    for (int i = 0; i < 45; i++) {
        if (float(i) >= 16.0 * flies) break;
        float k = float(i);
        float a = 0.17 + 0.23 * hash(k + 1100.0), b = 0.13 + 0.21 * hash(k + 1200.0);
        vec2 at = vec2((hash(k + 1300.0) - 0.5) * 2.0 * half_, -1.25 + 2.5 * hash(k + 1400.0));
        at += vec2(0.34 * sin(time * a + k) + 0.11 * sin(time * a * 3.7 + k * 2.1), 0.22 * sin(time * b * 1.9 + k * 3.3) + 0.08 * cos(time * b * 5.3 + k));
        at.x = drift(at.x, 0.035 + 0.035 * hash(k + 1500.0), half_);
        float d = length(p - at);
        if (d > 0.16) continue;
        float wave = sin(time * (0.7 + 0.9 * hash(k + 1600.0)) + 6.28 * hash(k + 1700.0));
        float lit = (0.10 + 0.90 * smoothstep(-0.15, 0.75, wave)) * on * max(1.0 - 0.18 * rain, 0.4);     // fewer shine in the rain
        float halo = exp(-d * d / 0.0022);
        col += vec3(0.62, 0.88, 0.16) * halo * lit * 0.75;
        if (d < 0.017) col = mix(col, vec3(0.97, 1.0, 0.60), lit);
    }
    col *= step(scatter * scatter, hash2(c.blk + 7.0)) * (1.0 - scatter * scatter * scatter);
    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * qt_Opacity;
}
