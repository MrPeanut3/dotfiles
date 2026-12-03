// Nested petals, for flowers whose petals wrap each other (rose, tulip). Every petal is part of a shell round one pivot on the axis:
// its distance from the pivot is R + E * t^3, where t runs from 0 at the bottom to 1 at its rim (polar angle `tip`, 0 = the axis).
// Petals CANNOT cross each other, whatever the bloom is doing, as long as from the outermost petal (index 0) inwards R, E, tip and
// how far each is open never grow: then every petal lies wholly inside the one before it. Keep it that way.
// Include after flower_parts.glsl; the flower defines outline(t) (the petal's width along it, 0..1).
struct Shell { float a; float half_; float R; float E; float tip; };
const int SHELLS = 18;
Shell P[SHELLS];

float shellT(Shell s, float psi) { return (PI - psi) / (PI - s.tip); }
float shellR(Shell s, float psi) { float t = clamp(shellT(s, psi), 0.0, 1.0); return s.R + s.E * t * t * t; }

// distance from the pivot, polar angle and azimuth; the axis is squeezed by `tall` so the shells can be egg shaped
vec3 polar(vec3 p, float pivot, float tall) {
    vec3 d = vec3(p.xy, (p.z - pivot) / tall);
    float r = max(length(d), 1e-4);
    return vec3(r, acos(clamp(d.z / r, -1.0, 1.0)), atan(d.y, d.x));
}

bool onShell(Shell s, vec3 q, out vec2 uv) {
    float t = shellT(s, q.y);
    if (t > 1.0) return false;
    // trembling in the wind: a petal only turns round the axis, so the shells still cannot cross
    float tremble = 0.010 * abs(blow) * gustAt(0.0, 0.0) * sin(time * 8.7 + s.a * 4.0) * t;
    float a = mod(q.z - s.a - tremble + PI, 2.0 * PI) - PI;
    float v = a / max(s.half_ * outline(t), 1e-3);
    uv = vec2(t, v);
    return abs(v) < 1.0;
}

// The nearest of the first n petals at this pixel, if nothing nearer is there already.
bool shellsAt(Scene c, int n, float pivot, float tall, inout float depth, out int which, out vec2 uv, out float light, out bool back) {
    vec2 q = (c.p - c.head.xy) / c.size;
    vec3 o = c.inv * vec3(q, 4.0), d = c.inv * vec3(0.0, 0.0, -1.0);
    float reach = 0.0;
    for (int k = 0; k < n; k++) reach = max(reach, P[k].R + P[k].E);
    reach *= max(tall, 1.0);
    vec3 oc = o - vec3(0.0, 0.0, pivot);
    float b = dot(oc, d), disc = b * b - dot(oc, oc) + reach * reach;
    if (disc <= 0.0) return false;
    float s0 = -b - sqrt(disc), s1 = -b + sqrt(disc);
    const int N = 90;
    float ds = (s1 - s0) / float(N);
    float prev[SHELLS];
    vec3 at = polar(o + d * s0, pivot, tall);
    for (int k = 0; k < n; k++) prev[k] = at.x - shellR(P[k], at.y);
    for (int i = 1; i <= N; i++) {
        float s = s0 + ds * float(i);
        at = polar(o + d * s, pivot, tall);
        float found = 1e3;
        for (int k = 0; k < n; k++) {
            float f = at.x - shellR(P[k], at.y);
            if (f * prev[k] <= 0.0) {
                float x = s - ds, y = s;
                for (int j = 0; j < 7; j++) {
                    float m = 0.5 * (x + y);
                    vec3 am = polar(o + d * m, pivot, tall);
                    if ((am.x - shellR(P[k], am.y)) * prev[k] > 0.0) x = m; else y = m;
                }
                vec2 w;
                if (y < found && onShell(P[k], polar(o + d * y, pivot, tall), w)) { found = y; which = k; uv = w; }
            }
            prev[k] = f;
        }
        if (found < 1e3) {
            float z = c.head.z + c.size * (4.0 - found);
            if (z <= depth) return false;
            depth = z;
            vec3 h = polar(o + d * found, pivot, tall);
            Shell sh = P[which];
            float t = clamp(shellT(sh, h.y), 0.0, 1.0);
            float slope = -3.0 * sh.E * t * t / (PI - sh.tip);               // how the radius changes with the polar angle
            vec3 er = vec3(sin(h.y) * cos(h.z), sin(h.y) * sin(h.z), cos(h.y));
            vec3 ep = vec3(cos(h.y) * cos(h.z), cos(h.y) * sin(h.z), -sin(h.y));
            vec3 nrm = er - ep * (slope / h.x);
            nrm.z /= tall;
            vec3 vn = c.M * normalize(nrm);
            back = vn.z > 0.0;                                       // the petal's outer side faces us
            if (vn.z < 0.0) vn = -vn;
            float diff = max(dot(vn, normalize(vec3(-0.45, 0.65, 0.62))), 0.0);
            light = 0.54 + 0.74 * diff * diff + 0.10 * diff;
            return true;
        }
    }
    return false;
}
