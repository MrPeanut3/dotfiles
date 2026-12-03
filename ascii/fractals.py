"""Random fractal pictures for asciiwall.py (`asciiwall.py fractal --color "#3aa0ff"`).

A picture is drawn in one colour (dark -> the colour -> a pale highlight), 16:9, as dense with detail as possible, so that when it is
baked into a pack every part of the (3 screens wide) canvas is busy. Views are wide: the whole shape is in the picture, not a detail of it.
Families (`FAMILIES`):
  formula      RANDOM: a new formula z -> F(z) + c invented from random operations (see "random formulas" below), coloured by escape time or
               by a random orbit trap: no two are alike
  deep         deep zooms into the boundary of a Mandelbrot-like set (spirals, seahorse tails, little copies of the whole set), or the Julia
               set of a point found there; Random is one of these about as often as not (DEEP_SHARE)
  julia        a Julia set of z^2 + c
  mandelbrot   a wide view of the Mandelbrot set's boundary
  multibrot    the same for z^3 + c / z^4 + c
  newton       Newton's method on z^n - 1: the basins' boundaries
  juliapow     the Julia set of z^n + c, n = 3..5: n-fold symmetric
  sinejulia    the Julia set of c*sin(z): an endless row of lace
  newtonsin    Newton's method on sin(z) (relaxed): basins round each root k*pi, an endless row
  kali         an inversion-fold fractal (abs(p)/dot(p,p) + c) on a mirrored grid: calm ornament that goes on for ever
  flow         domain-warped waves, busy marble
  smoke        the same with few, slow waves: calm
The view is picked among random candidates by how much boundary detail a small test render shows.

LIVE packs (`asciiwall.py fractal --live`) do not store a picture: the renderer computes the fractal per character cell on the GPU
(shaders/fractal.frag) and the pan moves through the fractal's plane, so it never ends. Only the `LIVE` families can be live: they are the
ones that stay dense wherever you go. Their maths is in this file (the preview) and in fractal.frag (the screen): keep them the same.
"""
import colorsys
import math

import numpy as np

W, H = 1920, 1080
FAMILIES = ["formula", "deep", "julia", "juliapow", "mandelbrot", "multibrot", "newton", "sinejulia", "newtonsin", "kali", "flow", "smoke"]
LIVE = list(FAMILIES)                                    # every family can be live
KALI_N = 6
SINE_R = 40.0
DEEP_SHARE = 0.5       # how often Random (`formula`) is a deep zoom instead of an invented formula


def hex_rgb(s):
    s = s.strip().lstrip("#")
    if len(s) == 3:
        s = "".join(c * 2 for c in s)
    return tuple(int(s[i:i + 2], 16) / 255 for i in (0, 2, 4))


def view(cx, cy, span, theta, w, h):
    """Complex coordinates of a w x h picture centred on (cx, cy), `span` tall, turned by theta."""
    v, u = np.mgrid[0:h, 0:w].astype(np.float32)
    x = (u / w - 0.5) * span * w / h
    y = (v / h - 0.5) * span
    return (cx + 1j * cy) + (x + 1j * y) * np.exp(1j * theta)


def escape(z0, c, maxit, power=2):
    """Smooth escape time of z -> z^power + c for every point; 0 inside the set."""
    z = z0.astype(np.complex64).ravel()
    cc = np.broadcast_to(c, z0.shape).astype(np.complex64).ravel()
    mu = np.zeros(z.shape, np.float32)
    alive = np.arange(z.size)
    for i in range(maxit):
        za, ca = z[alive], cc[alive]
        za = za ** power + ca if power != 2 else za * za + ca
        z[alive] = za
        out = (za.real * za.real + za.imag * za.imag) > 256.0
        if out.any():
            idx = alive[out]
            mod = np.abs(za[out])
            mu[idx] = i + 1 - np.log(np.maximum(np.log(np.maximum(mod, 1.0001)), 1e-6)) / math.log(power)
            alive = alive[~out]
            if alive.size == 0:
                break
    return mu.reshape(z0.shape)


# ---- random formulas -------------------------------------------------------------------------------------------------
# Random mode does not pick one of the families above: it invents an iteration z -> F(z) + c out of a few operations, with random complex
# constants, and keeps the one whose picture has the most real detail. A formula is a program in postfix: [[op, re, im], ...] (re, im are
# the constant of a "k" instruction). The same program runs in numpy (the preview, `run_program`) and as GLSL (`glsl_program`, compiled into the
# pack as its own shader), so the two do the same thing.
UNARY = {"neg": 1.5, "conj": 1.6, "sq": 3.0, "cube": 1.2, "pow4": 0.8, "fold": 1.5, "sin": 1.8, "cos": 1.4, "exp": 1.2, "inv": 1.0,
         "tan": 0.8, "log": 0.9, "sqrt": 0.9, "rabs": 0.8, "iabs": 0.8, "swap": 0.7}
BINARY = {"add": 2.0, "mul": 2.0, "sub": 1.0, "div": 0.8}
MAX_OPS = 48                                                     # longer programs would be too slow for the GPU every frame
Q = 1024.0                                                       # constants are multiples of 1/1024, so numpy and GLSL see the same number


def u_apply(op, a):
    if op == "neg":
        return -a
    if op == "conj":
        return np.conj(a)
    if op == "sq":
        return a * a
    if op == "cube":
        return a * a * a
    if op == "pow4":
        s = a * a
        return s * s
    if op == "fold":
        return np.abs(a.real) + 1j * np.abs(a.imag)
    if op == "sin":
        y = np.clip(a.imag, -40, 40)
        return np.sin(a.real) * np.cosh(y) + 1j * np.cos(a.real) * np.sinh(y)
    if op == "cos":
        y = np.clip(a.imag, -40, 40)
        return np.cos(a.real) * np.cosh(y) - 1j * np.sin(a.real) * np.sinh(y)
    if op == "exp":
        e = np.exp(np.clip(a.real, -20, 8))
        return e * np.cos(a.imag) + 1j * e * np.sin(a.imag)
    if op == "inv":
        return np.conj(a) / np.maximum(a.real * a.real + a.imag * a.imag, 1e-8)
    if op == "tan":
        x, y = 2 * a.real, np.clip(2 * a.imag, -40, 40)
        d = np.maximum(np.cos(x) + np.cosh(y), 1e-8)
        return np.sin(x) / d + 1j * np.sinh(y) / d
    if op == "log":
        return np.log(np.maximum(np.abs(a), 1e-8)) + 1j * np.angle(a)
    if op == "sqrt":
        return np.sqrt(np.abs(a)) * np.exp(0.5j * np.angle(a))
    if op == "rabs":
        return np.abs(a.real) + 1j * a.imag
    if op == "iabs":
        return a.real + 1j * np.abs(a.imag)
    if op == "swap":
        return a.imag + 1j * a.real
    raise ValueError(op)


def run_program(prog, z, c, p):
    st = []
    for op, x, y in prog:
        if op == "z":
            st.append(z)
        elif op == "c":
            st.append(c)
        elif op == "p":
            st.append(p)
        elif op == "k":
            st.append(np.complex64(complex(x, y)) + 0 * z)
        elif op in BINARY:
            b, a = st.pop(), st.pop()
            st.append(a + b if op == "add" else a * b if op == "mul" else a - b if op == "sub" else a * u_apply("inv", b))
        else:
            st.append(u_apply(op, st.pop()))
    return st[-1]


def random_program(rng):
    """z -> F(z) + c (now and then times c, or without c at all), F a random expression of z, c, constants and the pixel p, up to 5
    levels deep. Nothing is asked of it beyond using z."""
    def pick(table):
        names = list(table)
        w = np.array([table[n] for n in names])
        return names[int(rng.choice(len(names), p=w / w.sum()))]
    def const():
        m, a = 10 ** rng.uniform(-1.3, 0.45), rng.uniform(0, 2 * math.pi)
        return ["k", round(m * math.cos(a) * Q) / Q, round(m * math.sin(a) * Q) / Q]
    def gen(depth):
        r = rng.random()
        if depth == 0 or r < 0.15:
            r2 = rng.random()
            return [["z", 0, 0]] if r2 < 0.62 else [const()] if r2 < 0.86 else [["c", 0, 0]] if r2 < 0.93 else [["p", 0, 0]]
        if r < 0.6:
            return gen(depth - 1) + [[pick(UNARY), 0, 0]]
        return gen(depth - 1) + gen(depth - 1) + [[pick(BINARY), 0, 0]]
    while True:
        body = gen(int(rng.integers(1, 6)))
        if any(i[0] == "z" for i in body) and len(body) <= MAX_OPS:
            break
    r = rng.random()
    return body + ([["c", 0, 0], ["add", 0, 0]] if r < 0.84 else [["c", 0, 0], ["mul", 0, 0]] if r < 0.94 else [])


def glsl_program(prog):
    """The program as GLSL statements: a function body for `vec2 F(vec2 z, vec2 c, vec2 p)`."""
    lines, st = [], []
    for op, x, y in prog:
        n = len(lines)
        if op in ("z", "c", "p"):
            st.append(op)
            continue
        if op == "k":
            st.append("vec2(%.10f, %.10f)" % (x, y))
            continue
        if op in BINARY:
            b, a = st.pop(), st.pop()
            expr = {"add": f"({a} + {b})", "sub": f"({a} - {b})", "mul": f"cmul({a}, {b})", "div": f"cmul({a}, cinv({b}))"}[op]
        else:
            a = st.pop()
            expr = {"neg": f"(-{a})", "conj": f"vec2(({a}).x, -({a}).y)", "sq": f"cmul({a}, {a})", "cube": f"cmul(cmul({a}, {a}), {a})",
                    "pow4": f"csq(cmul({a}, {a}))", "fold": f"abs({a})", "sin": f"csin({a})", "cos": f"ccos({a})", "exp": f"cexp({a})", "inv": f"cinv({a})",
                    "tan": f"ctan({a})", "log": f"clog({a})", "sqrt": f"croot({a})", "rabs": f"vec2(abs(({a}).x), ({a}).y)",
                    "iabs": f"vec2(({a}).x, abs(({a}).y))", "swap": f"({a}).yx"}[op]
        lines.append(f"    vec2 t{n} = {expr};")
        st.append(f"t{n}")
    lines.append(f"    return {st[-1]};")
    return "\n".join(lines)


def trap_dist(za, mode, t):
    if mode == 1:                                                    # a point
        return np.abs(za - np.complex64(complex(t[0], t[1])))
    if mode == 2:                                                    # a cross
        return np.minimum(np.abs(za.real - t[0]), np.abs(za.imag - t[1]))
    if mode == 3:
        return np.abs(np.abs(za) - t[2])                             # a circle
    if mode == 4:
        return np.sqrt(np.minimum(np.abs(za.real * za.imag), 1e6))   # the two axes, as hyperbolas
    return np.abs((za.real - t[0]) - (za.imag - t[1]))               # a diagonal


def f_formula(p, P, c=None):
    prog = P["prog"]
    maxit, R, vmode = P.get("maxit", 100), P.get("R", 16.0), P.get("vmode", 0)
    if P.get("mode") == "mandel":
        c0, z0 = p.astype(np.complex64), np.complex64(complex(*P["z0"])) + 0 * p
    else:
        c0, z0 = (np.complex64(complex(*P["c"])) if c is None else c.astype(np.complex64)) + 0 * p, p.astype(np.complex64)
    z = z0.ravel().copy()
    cc, pp = c0.ravel(), p.astype(np.complex64).ravel()
    mu = np.zeros(z.shape, np.float32)
    trap = np.full(z.shape, 1e3, np.float32)
    alive = np.arange(z.size)
    with np.errstate(all="ignore"):
        for i in range(maxit):
            za = run_program(prog, z[alive], cc[alive], pp[alive])
            mod = np.abs(za)
            bad = ~np.isfinite(mod)
            mod = np.where(bad, 1e6, mod)
            za = np.where(bad, 1e6, za)
            z[alive] = za
            if vmode:
                trap[alive] = np.minimum(trap[alive], trap_dist(za, vmode, P["trap"]))
            out = mod > R
            if out.any():
                idx = alive[out]
                mu[idx] = i + 1 - np.log(np.maximum(np.log(np.maximum(mod[out], 1.0001)), 1e-6)) / math.log(2)
                alive = alive[~out]
                if alive.size == 0:
                    break
    if vmode:                                                        # orbit trap: every pixel (inside too) is coloured by how close its orbit came
        val = np.sqrt(np.minimum(trap, 50.0)) * P.get("vscale", 1.0)
        return val.reshape(p.shape), np.zeros(p.shape, bool)
    inside = np.zeros(z.shape, bool)
    inside[alive] = True
    return (np.maximum(np.log1p(np.maximum(mu, 0.0)) - P.get("floor", 0.0), 0.0) * P.get("vscale", 1.0)).reshape(p.shape), inside.reshape(p.shape)


# ---- the fields: (p complex plane, params) -> (value, inside) ------------------------------------------------------

def julia_c(t, d, direction):
    """The Julia constant: the main cardioid's boundary at angle t, pushed d outwards in direction `direction` (filigree, not solid)."""
    return np.exp(1j * t) / 2 - np.exp(2j * t) / 4 + d * np.exp(1j * direction)


def f_julia(p, P, c=None):
    mu = escape(p, julia_c(P["t"], P["d"], P["dir"]) if c is None else c, P.get("maxit", 160))
    return np.log1p(mu), mu == 0


def f_mandelbrot(p, P, c=None):
    mu = escape(p, p, P.get("maxit", 300), P.get("power", 2))
    return np.log1p(mu), mu == 0


def f_sinejulia(p, P, c=None):
    z = p.astype(np.complex64).ravel()
    c = np.complex64(complex(*P["c"])) if c is None else np.broadcast_to(c, p.shape).astype(np.complex64).ravel()
    mu = np.zeros(z.shape, np.float32)
    alive = np.arange(z.size)
    with np.errstate(all="ignore"):
        for i in range(P.get("maxit", 60)):
            za = (c if np.ndim(c) == 0 else c[alive]) * np.sin(z[alive])
            za = np.where(np.isfinite(za), za, SINE_R * 2)
            z[alive] = za
            out = np.abs(za) > SINE_R
            if out.any():
                idx = alive[out]
                mu[idx] = i + 1 - np.log(np.log(np.maximum(np.abs(za[out]), 1.0001)) / math.log(SINE_R) + 1e-6) / 1.5
                alive = alive[~out]
                if alive.size == 0:
                    break
    inside = np.zeros(z.shape, bool)
    inside[alive] = True
    return np.log1p(mu).reshape(p.shape), inside.reshape(p.shape)


def f_newton(p, P, c=None):
    n = P["n"]
    z = p.astype(np.complex64)
    root = np.zeros(z.shape, np.float32)
    its = np.full(z.shape, float(P.get("maxit", 40)), np.float32)
    done = np.zeros(z.shape, bool)
    with np.errstate(all="ignore"):
        for i in range(P.get("maxit", 40)):
            z = np.where(done, z, z - (z ** n - 1) / (n * z ** (n - 1) + 1e-9))
            z = np.where(np.isfinite(z), z, 1)
            near = (np.abs(z ** n - 1) < 1e-4) & ~done
            root[near] = np.round(np.angle(z[near]) / (2 * math.pi / n)) % n
            its[near] = i
            done |= near
    # the root picks a band, the iteration count shades inside it, so the boundaries glow
    return (root + 1 - np.exp(-0.18 * its)) * 0.9, np.zeros(z.shape, bool)


def f_juliapow(p, P, c=None):
    c = P["r"] * np.exp(1j * P["t"]) if c is None else c
    mu = escape(p, c, P.get("maxit", 120), P["power"])
    return np.log1p(mu), mu == 0


def f_newtonsin(p, P, c=None):
    h = P["h"] if c is None else c.real
    z = p.astype(np.complex64)
    root = np.zeros(z.shape, np.float32)
    its = np.full(z.shape, float(P.get("maxit", 30)), np.float32)
    done = np.zeros(z.shape, bool)
    with np.errstate(all="ignore"):
        for i in range(P.get("maxit", 30)):
            zn = z - h * np.tan(z)
            z = np.where(done, z, np.where(np.isfinite(zn), zn, z))
            near = (np.abs(np.sin(z)) < 1e-3) & ~done
            root[near] = np.round(z.real[near] / math.pi) % 4
            its[near] = i
            done |= near
    return (root + 1 - np.exp(-0.2 * its)) * 0.9, np.zeros(z.shape, bool)


def f_kali(p, P):
    qx, qy = (p.real / P["scale"]).astype(np.float32), (p.imag / P["scale"]).astype(np.float32)
    qx, qy = np.abs(np.mod(qx, 2.0) - 1.0), np.abs(np.mod(qy, 2.0) - 1.0)   # a mirrored grid: the picture goes on in every direction
    cx, cy = P["c"]
    m = np.zeros(qx.shape, np.float32)
    prev = np.sqrt(qx * qx + qy * qy)
    for _ in range(KALI_N):
        d = np.maximum(qx * qx + qy * qy, 1e-4)
        qx, qy = np.abs(qx) / d - cx, np.abs(qy) / d - cy
        ln = np.sqrt(qx * qx + qy * qy)
        m += np.abs(ln - prev)
        prev = ln
    return np.log1p(m) * 0.7, np.zeros(qx.shape, bool)


def f_flow(p, P):
    x, y = p.real.astype(np.float32), p.imag.astype(np.float32)
    groups = P["waves"]                                               # three groups of (kx, ky, phase, amp)
    def waves(a, b, g):
        out = np.zeros_like(a)
        for kx, ky, ph, amp in groups[g]:
            out += amp * np.sin(kx * a + ky * b + ph)
        return out
    u, v = x.copy(), y.copy()
    for _ in range(3):
        u, v = u + 0.8 * waves(x, y, 0), v + 0.8 * waves(y, x, 1)
    f = waves(u, v, 2)
    return f * 0.5 + 0.5, np.zeros(x.shape, bool)


FIELD = {"formula": f_formula, "julia": f_julia, "juliapow": f_juliapow, "newtonsin": f_newtonsin, "smoke": None, "mandelbrot": f_mandelbrot, "multibrot": f_mandelbrot, "newton": f_newton, "sinejulia": f_sinejulia,
         "kali": f_kali, "flow": f_flow, "deep": f_formula}
FIELD["smoke"] = f_flow


# ---- deep zooms -------------------------------------------------------------------------------------------------
# The spirals and seahorse tails of the classic zoom videos only show up far inside the boundary. A deep zoom starts at a known region (or the
# whole set) and steps inwards, each time onto a random point that is close to the set, until a random depth. The formula is z^2 + c or a
# relative of it (so not only the one set everybody knows), written as a program, so it gets a compiled shader like any random formula.
DEEP_SPOTS = [(-0.75, 0.1), (-0.745, 0.186), (0.28, 0.008), (-0.088, 0.654), (-1.25, 0.02), (-0.16, 1.035), (-1.768, 0.002), (0.36, 0.1)]
DEEP_MIN_SPAN = 8e-4                    # the shader's float32 turns blocky not far below this


def deep_program(rng):
    """z^2 + c, z^3 + c, z^2 plus a random extra term, or any random formula at all."""
    sq = [["z", 0, 0], ["sq", 0, 0]]
    r = rng.random()
    if r < 0.25:
        return random_program(rng)
    if r < 0.55:
        body = sq
    elif r < 0.65:
        body = [["z", 0, 0], ["cube", 0, 0]]
    else:
        m, a = 10 ** rng.uniform(-2.0, 0.1), rng.uniform(0, 2 * math.pi)
        k = ["k", round(m * math.cos(a) * Q) / Q, round(m * math.sin(a) * Q) / Q]
        extra = str(rng.choice(list(UNARY)))
        body = sq + [["z", 0, 0], [extra, 0, 0], k, ["mul", 0, 0], ["add", 0, 0]]
    return body + [["c", 0, 0], ["add", 0, 0]]


def deep_dive(prog, rng, target):
    """-> (cx, cy) of a view `target` tall on the boundary of the program's Mandelbrot-like set, or None where the dive found nothing."""
    plain = len(prog) == 4 and prog[1][0] == "sq"
    if plain and rng.random() < 0.85:
        x, y = DEEP_SPOTS[int(rng.integers(len(DEEP_SPOTS)))]
        y *= float(rng.choice([-1, 1]))
        span = 0.12
    else:
        x, y, span = (-0.5 if plain else 0.0), 0.0, 3.0
    P = {"prog": prog, "mode": "mandel", "z0": [0.0, 0.0], "R": 16.0}
    while True:
        pts = view(x, y, span, 0.0, 64, 36)
        P["maxit"] = deep_iterations(span)
        val, inside = f_formula(pts, P)
        out = val[~inside]
        if out.size < 50:
            return None
        near = (~inside) & (val >= np.quantile(out, 0.93))      # the slowest to escape: right by the set
        ys, xs = np.nonzero(near)
        if not len(xs):
            return None
        k = int(rng.integers(len(xs)))
        x, y = float(pts[ys[k], xs[k]].real), float(pts[ys[k], xs[k]].imag)
        if span <= target:
            return x, y
        span = max(target, span * 0.35)


def spiral_point(rng):
    """-> c where z^2 + c has a spiral: a point whose orbit lands on a repelling cycle (a Misiurewicz point) that turns much more than it
    grows, found by Newton's method from near the neck of a bulb of the main cardioid (seahorse valley and its sisters). The picture round it
    winds into that point, at every depth. None: no luck."""
    for _ in range(300):
        q = int(rng.choice([2, 3, 4, 5, 6, 7], p=[0.32, 0.22, 0.16, 0.12, 0.1, 0.08]))
        p = int(rng.choice([n for n in range(1, q) if math.gcd(n, q) == 1]))
        t = 2 * math.pi * p / q + float(rng.uniform(-0.12, 0.12)) / q
        d = 10 ** float(rng.uniform(-2.6, -1.3))
        edge = np.exp(1j * t) / 2 - np.exp(2j * t) / 4
        normal = np.exp(1j * t) * (1 - np.exp(1j * t))                       # outwards from the cardioid
        c = complex(edge + d * normal / max(abs(normal), 1e-9))
        per = 1 if rng.random() < 0.6 else q
        k = int(rng.integers(3, 28))
        start, step = c, 1.0
        for _ in range(30):
            z, dz, zk, dk = 0j, 0j, 0j, 0j
            for n in range(1, k + per + 1):
                z, dz = z * z + c, 2 * z * dz + 1
                if n == k:
                    zk, dk = z, dz
                if abs(z) > 1e3:
                    break
            if abs(z) > 1e3 or abs(dz - dk) < 1e-12:
                step = 1.0
                break
            step = (z - zk) / (dz - dk)
            c -= step
            if abs(step) < 1e-12:
                break
        if abs(step) > 1e-9 or abs(c - start) > 0.03:
            continue
        z, orbit = 0j, []
        for _ in range(k + per):
            z = z * z + c
            orbit.append(z)
        if abs(orbit[k - 2] - orbit[k - 2 + per]) < 1e-6:            # it lands earlier than asked (or c is a nucleus): no spiral here
            continue
        lam = 1 + 0j
        for z in orbit[k - 1:k - 1 + per]:
            lam *= 2 * z
        grow, turn = math.log(max(abs(lam), 1e-9)), abs(math.atan2(lam.imag, lam.real))
        if 0.02 < grow < 0.8 and turn / grow > 3.0:
            return c
    return None


def deep_iterations(span):
    return int(min(500, max(120, 130 - 110 * math.log10(span))))


def deep_params(rng):
    """-> (params, view) of one deep zoom, or None."""
    spiral = rng.random() < 0.5                  # half of them wind round a spiral point of z^2 + c
    prog = [["z", 0, 0], ["sq", 0, 0], ["c", 0, 0], ["add", 0, 0]] if spiral else deep_program(rng)
    span = float(10 ** rng.uniform(math.log10(DEEP_MIN_SPAN), -1.5 if spiral else 0.3))
    if spiral:
        c = spiral_point(rng)
        at = None if c is None else (c.real, c.imag)
    else:
        at = deep_dive(prog, rng, span)
    if at is None:
        return None
    P = {"prog": prog, "R": 16.0, "vmode": 0, "trap": [0.0, 0.0, 1.0], "vscale": 1.0, "c": [0.0, 0.0], "maxit": deep_iterations(span)}
    theta = float(rng.uniform(0, 2 * math.pi))
    if rng.random() < 0.25:                      # the Julia set of the point found: the same spirals, all over the plane
        P.update(mode="julia", c=[round(at[0] * Q * 64) / (Q * 64), round(at[1] * Q * 64) / (Q * 64)], maxit=300)
        span = float(rng.uniform(0.35, 1.6))
        v = (float(rng.uniform(-0.4, 0.4)), float(rng.uniform(-0.4, 0.4)), span, theta)
        if spiral:                               # the same spiral is at z = c in its Julia set
            span = float(10 ** rng.uniform(-1.8, -0.6))
            v = (at[0] + span * float(rng.uniform(-0.3, 0.3)), at[1] + span * float(rng.uniform(-0.2, 0.2)), span, theta)
    else:
        P.update(mode="mandel", z0=[0.0, 0.0])
        off = span * 0.3 if spiral else 0.0      # a spiral a little off the middle
        v = (at[0] + off * float(rng.uniform(-1, 1)), at[1] + off * 0.6 * float(rng.uniform(-1, 1)), span, theta)
    # as in the zoom videos: the far field is calm (the ground, flat), the colour bands crowd round the set. `floor` is where they start
    val, inside = f_formula(view(*v, 112, 63), P)
    out = val[~inside]
    if out.size < 200:
        return None
    lo, hi = np.quantile(out, [float(rng.uniform(0.0, 0.5)), 0.97])
    if hi - lo < 0.02:
        return None
    P["floor"], P["vscale"] = round(float(lo), 5), round(float(rng.uniform(2.6, 4.2) / (hi - lo)), 4)
    return P, v


def shapely(val, inside):
    """How much a deep zoom looks like the classic ones: shapes in every quarter, a good share of calm field, little static, not mostly
    the set's inside."""
    frac_in = float(inside.mean())
    if frac_in > 0.2:
        return 0.0
    m = np.where(inside, 0.0, val).astype(np.float32)
    blur = (np.roll(m, 1, 0) + np.roll(m, -1, 0) + np.roll(m, 1, 1) + np.roll(m, -1, 1)) / 4
    static = float((np.abs(m - blur) > 0.25).mean())
    drawn = (m > 0.05) | inside
    h, w = drawn.shape
    quarters = [drawn[:h // 2, :w // 2], drawn[:h // 2, w // 2:], drawn[h // 2:, :w // 2], drawn[h // 2:, w // 2:]]
    calm = 1.0 - float(drawn.mean())
    return float(min(q.mean() for q in quarters)) * max(0.05, 1.0 - abs(calm - 0.2) * 2.0) * max(0.05, 1.0 - static * 2.5) * (1.0 - frac_in * 2.0)


def pick_deep(rng, tries=3):
    """A deep zoom: the better of just a few (`shapely`), so odd ones get through."""
    best, best_s, found = None, -1.0, 0
    for _ in range(tries * 4):
        d = deep_params(rng)
        if d is None:
            continue
        found += 1
        s = shapely(*f_formula(view(*d[1], 160, 90), d[0]))
        if s > best_s:
            best, best_s = d, s
        if found >= tries:
            break
    if best is None:                             # practically never: a plain seahorse valley
        best = ({"prog": [["z", 0, 0], ["sq", 0, 0], ["c", 0, 0], ["add", 0, 0]], "mode": "mandel", "z0": [0.0, 0.0], "c": [0.0, 0.0], "R": 16.0,
                 "vmode": 0, "trap": [0.0, 0.0, 1.0], "floor": 4.2, "vscale": 2.0, "maxit": 320}, (-0.7453, 0.1127, 0.012, 0.0))
    return best


# ---- picking a view ----------------------------------------------------------------------------------------------

def busy(val, inside):
    """How much boundary detail a render shows: edges everywhere, neither empty nor solid."""
    frac_in = float(inside.mean())
    if frac_in > 0.4:
        return 0.0
    m = np.where(inside, 0.0, val)
    gx, gy = np.abs(np.diff(m, axis=1)), np.abs(np.diff(m, axis=0))
    edges = (gx[:-1] + gy[:, :-1]) > 0.3
    h, w = edges.shape
    quarters = [edges[:h // 2, :w // 2], edges[:h // 2, w // 2:], edges[h // 2:, :w // 2], edges[h // 2:, w // 2:]]
    # detail everywhere is good, static is not: a picture where a quarter of the pixels are edges is dust, not a fractal
    noise = float(edges.mean())
    if noise > 0.3:
        return 0.0                                                   # static
    return float(min(q.mean() for q in quarters)) * (1.0 - frac_in) / (1.0 + max(0.0, noise - 0.2) * 10.0)


def dense(val, inside):
    """How much of the picture is fine detail (filigree), not smooth bands and halos: the share of pixels that differ from their neighbours'
    average, the lowest of the four quarters. A live fractal's cells need this, or the endless world is blobs with empty space between."""
    if inside.mean() > 0.35:
        return 0.0
    m = np.where(inside, 0.0, val).astype(np.float32)
    blur = (np.roll(m, 1, 0) + np.roll(m, -1, 0) + np.roll(m, 1, 1) + np.roll(m, -1, 1)) / 4
    fine = np.abs(m - blur) > 0.04
    h, w = fine.shape
    q = [fine[:h // 2, :w // 2], fine[:h // 2, w // 2:], fine[h // 2:, :w // 2], fine[h // 2:, w // 2:]]
    noise = float(fine.mean())
    return float(min(x.mean() for x in q)) * (1.0 - float(inside.mean())) / (1.0 + max(0.0, noise - 0.6) * 6.0)


def random_params(kind, rng, live=False):
    """-> (params, view) with view = (cx, cy, span, theta). Wide views: the whole shape shows."""
    if kind == "formula":
        vmode = int(rng.integers(0, 6))                             # 0 escape time; 1 point / 2 cross / 3 circle / 4 axes / 5 diagonal trap
        P = {"prog": random_program(rng), "maxit": int(rng.integers(30, 220)), "R": float(round(10 ** rng.uniform(0.6, 3.0), 2)),
             "mode": "julia", "vmode": vmode, "vscale": float(10 ** rng.uniform(-0.4, 0.6)),
             "trap": [round(float(rng.uniform(-2, 2)) * Q) / Q, round(float(rng.uniform(-2, 2)) * Q) / Q, round(float(rng.uniform(0.05, 3.0)) * Q) / Q]}
        cm, ca = 10 ** rng.uniform(-1.5, 0.4), rng.uniform(0, 2 * math.pi)
        P["c"] = [round(cm * math.cos(ca) * Q) / Q, round(cm * math.sin(ca) * Q) / Q]
        if rng.random() < 0.4:                                      # a Mandelbrot-style one: c is the pixel
            P["mode"] = "mandel"
            P["z0"] = [0.0, 0.0] if rng.random() < 0.5 else [round(rng.uniform(-1.5, 1.5) * Q) / Q, round(rng.uniform(-1.5, 1.5) * Q) / Q]
        return P, (float(rng.uniform(-2, 2)), float(rng.uniform(-2, 2)), float(10 ** rng.uniform(-1.3, 1.1)), float(rng.uniform(0, 2 * math.pi)))
    if kind == "julia":
        return {"t": float(rng.uniform(0, 2 * math.pi)), "d": float(rng.uniform(0.0, 0.08)), "dir": float(rng.uniform(0, 2 * math.pi)), "maxit": 160}, (rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), rng.uniform(2.6, 3.8), rng.uniform(0, 2 * math.pi))
    if kind == "juliapow":
        n = int(rng.choice([3, 4, 5]))
        return ({"power": n, "r": float(rng.uniform(0.3, 0.85)), "t": float(rng.uniform(0, 2 * math.pi)), "maxit": 120},
                (rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), rng.uniform(2.4, 3.6), rng.uniform(0, 2 * math.pi)))
    if kind == "newtonsin":
        return {"h": float(rng.uniform(0.75, 1.25)), "maxit": 30}, (rng.uniform(-4, 4), rng.uniform(-0.6, 0.6), rng.uniform(4.0, 8.0), 0.0)
    if kind in ("mandelbrot", "multibrot"):
        power = 2 if kind == "mandelbrot" else int(rng.choice([3, 4]))
        if power == 2:
            pts = view(-0.7, 0.0, 2.6, 0.0, 160, 90)                 # a point on the boundary, found on a coarse grid
            mu = escape(pts, pts, 120)
            ys, xs = np.nonzero(mu > 18)
            k = rng.integers(len(xs)) if len(xs) else 0
            cp = pts[ys[k], xs[k]] if len(xs) else -0.75 + 0.1j
            return {"power": 2, "maxit": 300}, (float(cp.real), float(cp.imag), 10 ** rng.uniform(-1.3, 0.1), rng.uniform(0, 2 * math.pi))
        return {"power": power, "maxit": 200}, (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), rng.uniform(2.6, 3.4), rng.uniform(0, 2 * math.pi))
    if kind == "newton":
        n = int(rng.choice([3, 4, 5, 6, 7]))
        return {"n": n, "maxit": 40}, (0.0, 0.0, rng.uniform(2.6, 4.0), rng.uniform(0, 2 * math.pi))
    if kind == "sinejulia":
        c = rng.uniform(0.9, 1.4) * np.exp(1j * rng.uniform(0.2, 1.1)) * rng.choice([1, 1j])
        return {"c": [float(c.real), float(c.imag)], "maxit": 60}, (rng.uniform(-1, 1), rng.uniform(-0.5, 0.5), rng.uniform(5.0, 8.0), 0.0)
    if kind == "kali":
        return ({"scale": float(rng.uniform(2.2, 4.0)), "c": [float(rng.uniform(0.4, 0.8)), float(rng.uniform(0.4, 0.8))]},
                (rng.uniform(-3, 3), rng.uniform(-3, 3), rng.uniform(3.0, 6.0), 0.0))
    if kind in ("flow", "smoke"):
        lo, hi = (0.7, 3.2) if kind == "flow" else (0.4, 1.3)          # smoke: few, slow waves, so it is calm
        def group(n):
            return [[float(rng.uniform(lo, hi) * rng.choice([-1, 1])), float(rng.uniform(lo, hi) * rng.choice([-1, 1])),
                     float(rng.uniform(0, 2 * math.pi)), float(rng.uniform(0.3, 0.7))] for _ in range(n)]
        return {"waves": [group(3), group(3), group(5)]}, (rng.uniform(-9, 9), rng.uniform(-9, 9), rng.uniform(4.0, 7.0), 0.0)
    raise ValueError(kind)


DENSE_LIVE = ("julia", "juliapow")      # the escape-time families that need a dense view for an endless world


def live_view(kind, P, v, rng):
    """A live fractal's home view is zoomed into the part of the set where the filigree is, so every cell of the endless world is dense."""
    cx, cy, span, theta = v
    f = {"julia": 0.38, "juliapow": 0.4}[kind]
    return (cx + float(rng.uniform(-0.8, 0.8)), cy + float(rng.uniform(-0.8, 0.8)), span * f, theta)


def blank(val, inside):
    """Nothing to see: (nearly) the whole picture is one value, or only a smooth wash with no fine structure anywhere."""
    m = np.where(inside | ~np.isfinite(val), -1.0, val)
    _, n = np.unique(np.round(m * 8), return_counts=True)
    blur = (m[:-2, 1:-1] + m[2:, 1:-1] + m[1:-1, :-2] + m[1:-1, 2:]) / 4
    return float(n.max()) / m.size > 0.92 or float((np.abs(m[1:-1, 1:-1] - blur) > 0.12).mean()) < 0.025


def pick(kind, rng, tries=16, live=False):
    if kind == "deep":
        return pick_deep(rng)
    best, best_s = None, -1.0
    if kind == "formula":                                            # no taste applied: the first random one that shows anything at all
        for _ in range(400):
            P, v = random_params(kind, rng, live)
            if not blank(*FIELD[kind](view(*v, 112, 63), P)):
                break
        return P, v
    dense_live = live and kind in DENSE_LIVE
    if dense_live:
        tries = 80
    for _ in range(tries):
        P, v = random_params(kind, rng, live)
        if dense_live:
            v = live_view(kind, P, v, rng)
        val, inside = FIELD[kind](view(*v, 112, 63), P)
        s = dense(val, inside) if dense_live else busy(val, inside)
        if s > best_s:
            best, best_s = (P, v), s
    return best


# ---- colour ------------------------------------------------------------------------------------------------------

def colour_params(rng, kind):
    """The banding: how fast the value cycles and where it starts (the live shader gets the same numbers)."""
    lo, hi = {"formula": (0.7, 2.0), "deep": (1.2, 1.9), "flow": (1.2, 2.4), "smoke": (0.8, 1.6), "kali": (0.6, 1.4), "newton": (1.0, 2.0), "newtonsin": (1.0, 2.0)}.get(kind, (0.9, 1.6))
    # filament fractals glow on a dark ground (steep curve); the ones that fill the whole picture need a flatter one or they come out dim
    return {"bands": float(rng.uniform(lo, hi)) * 0.6, "phase": float(rng.uniform(0, 6.28)), "gamma": float(rng.uniform(1.1, 1.8)) if kind in ("formula", "deep") else 1.1 if kind in ("flow", "kali", "smoke") else 2.2}


# ---- palettes: five colours made round the colour you pick ---------------------------------------------------------
# Like a Coolors palette: you give the main colour, it makes the other four: black ground, rich shadow, YOUR colour, soft light, pale.
# Built in OKLCH (even steps to the eye) and offline: coolors.co has no public API, and colormind.io, which does, tends to mix in muddy
# olives and browns. Shadows drift toward plum / indigo (never olive), lights toward warm. Three harmonies, picked by the seed.
HARMONIES = ("drift", "mono", "accent")


def _to_oklch(rgb):
    lin = [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in rgb]
    l = (0.4122214708 * lin[0] + 0.5363325363 * lin[1] + 0.0514459929 * lin[2]) ** (1 / 3)
    m = (0.2119034982 * lin[0] + 0.6806995451 * lin[1] + 0.1073969566 * lin[2]) ** (1 / 3)
    s = (0.0883024619 * lin[0] + 0.2817188376 * lin[1] + 0.6299787005 * lin[2]) ** (1 / 3)
    L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    b = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    return L, math.hypot(a, b), math.degrees(math.atan2(b, a)) % 360


def _oklch_to_rgb(L, C, h):
    for _ in range(30):                          # out of the screen's range: less chroma, same lightness and hue
        a, b = C * math.cos(math.radians(h)), C * math.sin(math.radians(h))
        l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
        m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
        s = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
        lin = (4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
               -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
        if all(-0.001 <= v <= 1.001 for v in lin):
            break
        C *= 0.9
    return tuple(min(1.0, max(0.0, 12.92 * v if v <= 0.0031308 else 1.055 * max(v, 0) ** (1 / 2.4) - 0.055)) for v in lin)


def _toward(h, target, most):
    """h turned toward `target`, by at most `most` degrees (the short way round)."""
    d = (target - h + 180) % 360 - 180
    return h + max(-most, min(most, d))


def make_palette(rgb, seed=0, harmony=None):
    """Five colours (0..1 RGB) from the picked one: [ground, shadow, YOUR colour, light, pale]."""
    L0, C0, h = _to_oklch(rgb)
    harmony = harmony or HARMONIES[int(seed) % len(HARMONIES)]
    if harmony == "mono" and 35 < h < 130:       # one hue only turns warm yellows' shadows olive
        harmony = "drift"
    grey = C0 < 0.03                             # white / grey picked: a calm monochrome
    C = 0.0 if grey else min(C0, 0.17)
    if harmony == "mono" or grey:
        hues = (h, h, h, h)
    else:
        hues = (_toward(h, 290, 140), _toward(h, 290, 70), _toward(h, 90, 35), _toward(h, 90, 60))
    out = [(0.0, 0.0, 0.0),                       # the ground is black: empty space stays empty
            _oklch_to_rgb(max(0.34, min(0.46, L0 - 0.22)), C * 0.70, hues[1]),
           tuple(float(v) for v in rgb) if L0 >= 0.5 else _oklch_to_rgb(0.62, C, h),          # a dark pick would vanish in the ground
           _oklch_to_rgb(min(0.86, max(0.74, L0 + 0.10)), C * 0.55, hues[2]), _oklch_to_rgb(0.93, C * 0.22, hues[3])]
    if harmony == "accent" and not grey:         # one small accent from across the wheel, in the lightest, least used slot
        out[4] = _oklch_to_rgb(0.84, min(C, 0.12), h + 160)
    return out


def _smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


STOPS = (0.46, 0.66, 0.82, 0.93)        # where colour 2..5 begin: the ground gets most, then less and less (accents stay accents)


def palette_gradient(val, bands, phase, pal):
    """The banding as colour (the same steps as fractal.frag and FORMULA_FRAG): the value runs up and down the five colours, flat
    areas weighted ground-first (STOPS), with a short blend between them, so the palette's own colours show and never mix into mud."""
    t = val * bands + phase / (2 * math.pi)
    i = np.abs((t - np.floor(t)) * 2 - 1)                    # a triangle wave
    p = np.array(pal, np.float32)
    col = np.broadcast_to(p[0], i.shape + (3,)).copy()
    for k, e in enumerate(STOPS, 1):
        w = _smooth(e - 0.03, e + 0.03, i)[..., None]
        col = col + (p[k] - col) * w
    return col


def shade(val, inside, rgb, cp):
    pal = cp.get("palette") or make_palette(rgb)
    img = palette_gradient(val, cp["bands"], cp["phase"], pal)
    img[inside] = np.array(pal[0], np.float32)
    return (np.clip(img, 0, 1) * 255).astype(np.uint8)


def bright_colour_params(kind, rng, P, v, rgb):
    """The banding and the palette of one fractal."""
    harmony = int(rng.integers(0, 10 ** 6)) % len(HARMONIES)
    cp = dict(colour_params(rng, kind), palette=make_palette(rgb, harmony), harmony=harmony)
    if kind == "deep":
        cp["phase"] = math.pi                   # a value of 0 (the calm far field) is the ground
    return cp


def render(kind, P, v, rgb, cp, w=W, h=H):
    val, inside = FIELD[kind](view(*v, w, h), P)
    return shade(val, inside, rgb, cp)


def roll(kind, rng):
    """Random (no kind, or `formula`) is either an invented formula or a deep zoom."""
    if kind in (None, "formula"):
        return "deep" if rng.random() < DEEP_SHARE else "formula"
    return kind


def make_picture(rgb, seed=None, kind=None):
    """-> (RGB uint8 array H x W x 3, kind, seed). Same colour + seed = same picture."""
    seed = int(seed) if seed is not None else int(np.random.default_rng().integers(1, 10 ** 6))
    rng = np.random.default_rng(seed)
    kind = roll(kind, rng)
    P, v = pick(kind, rng)
    cp = bright_colour_params(kind, rng, P, v, rgb)
    return render(kind, P, v, rgb, cp), kind, seed


def hexs(a):
    return "#%02x%02x%02x" % tuple(int(round(float(x) * 255)) for x in a)


def live_spec(rgb, seed=None, kind=None):
    """What a LIVE pack's manifest stores: everything the shader needs to draw the fractal for ever (and the numpy preview: `render_spec`)."""
    seed = int(seed) if seed is not None else int(np.random.default_rng().integers(1, 10 ** 6))
    rng = np.random.default_rng(seed)
    kind = roll(kind, rng)
    P, v = pick(kind, rng, live=True)
    cp = bright_colour_params(kind, rng, P, v, rgb)
    # a deep zoom's cells are big, so the home screen shows the zoom itself, unblended; its neighbours are turned copies of it
    world = {"world": round(float(v[2]) * 1.9, 8)} if kind == "deep" else {}
    return {**world, "kind": kind, "seed": seed, "params": P, "view": [float(x) for x in v], "bands": cp["bands"], "phase": cp["phase"],
            "palette": [hexs(c) for c in cp["palette"]], "colour": hexs(rgb), "harmony": cp["harmony"]}


def render_spec(spec, w=W, h=H):
    """The picture a live spec shows with the pan at home (what the pack's preview is made from)."""
    return render(spec["kind"], spec["params"], tuple(spec["view"]), hex_rgb(spec["colour"]), {"bands": spec["bands"], "phase": spec["phase"], "palette": [hex_rgb(c) for c in spec["palette"]]}, w, h)


# ---- a random formula as its own GLSL shader ---------------------------------------------------------------------

FORMULA_FRAG = """#version 440
// Generated by fractals.py for ONE random formula (see the pack's manifest): the same iteration as run_program(), drawn on the GPU.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 centre;
    vec2 cpar;       // the constant c: the pan walks it round a small circle
    float span;
    float spanBase;  // span at home (span / spanBase = how far zoomed out)
    float theta;
    float aspect;
    float bands;
    float phase;
    float gamma;
    vec2 home;       // the view's centre at home: the middle of cell (0,0)
    float cellsz;    // size of one cell of the endless world, in plane units
    float jitter;    // how far each cell's constant strays from the base one
    float seed;
    vec4 c0;         // the palette: ground, shadow, the picked colour, light, pale
    vec4 c1;
    vec4 c2;
    vec4 c3;
    vec4 c4;
};
vec2 cmul(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
vec2 csq(vec2 a) { return cmul(a, a); }
vec2 csin(vec2 a) { float y = clamp(a.y, -40.0, 40.0); return vec2(sin(a.x) * cosh(y), cos(a.x) * sinh(y)); }
vec2 ccos(vec2 a) { float y = clamp(a.y, -40.0, 40.0); return vec2(cos(a.x) * cosh(y), -sin(a.x) * sinh(y)); }
vec2 cexp(vec2 a) { float e = exp(clamp(a.x, -20.0, 8.0)); return vec2(e * cos(a.y), e * sin(a.y)); }
vec2 cinv(vec2 a) { return vec2(a.x, -a.y) / max(dot(a, a), 1e-8); }
vec2 ctan(vec2 a) { float x = 2.0 * a.x; float y = clamp(2.0 * a.y, -40.0, 40.0); return vec2(sin(x), sinh(y)) / max(cos(x) + cosh(y), 1e-8); }
float carg(vec2 a) { return dot(a, a) > 0.0 ? atan(a.y, a.x) : 0.0; }
vec2 clog(vec2 a) { return vec2(log(max(length(a), 1e-8)), carg(a)); }
vec2 croot(vec2 a) { float h = 0.5 * carg(a); return sqrt(length(a)) * vec2(cos(h), sin(h)); }
vec2 F(vec2 z, vec2 c, vec2 p) {
@BODY@
}
float trapd(vec2 z) {
@TRAP@
}
vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}
// the formula's value at plane point pz for constant cc: (val, inside)
vec2 field(vec2 pz, vec2 cc) {
    vec2 c = @C@;
    vec2 z = @Z0@;
    vec2 p = pz;
    float mu = 0.0;
    float trap = 1000.0;
    bool esc = false;
    for (int i = 0; i < @MAXIT@; i++) {
        z = F(z, c, p);
        float r = length(z);
        if (!(r < 1e30)) { r = 1e6; z = vec2(1e6, 0.0); }
@TRAPSTEP@
        if (r > @R@) { mu = float(i) + 1.0 - log(max(log(max(r, 1.0001)), 1e-6)) / log(2.0); esc = true; break; }
    }
@VAL@
    return vec2(val, inside ? 1.0 : 0.0);
}
// the endless world at plane point pp: (val, inside)
vec2 world(vec2 pp) {
    // An endless world of cells: cell (0,0) is the fractal as made; every other cell is its own variation of it (constant, size, turn and
    // place, from a hash of the cell), and the four cells around a point are blended, so travelling goes from one into the next.
    vec2 u = (pp - home) / cellsz;
    vec2 i0 = floor(u);
    vec2 f = u - i0;
    vec2 w1 = smoothstep(vec2(0.3), vec2(0.7), f);
    float val = 0.0;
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
        vec2 d = pp - (home + (id + jit) * cellsz);
        vec2 r2 = vec2(cos(ang), sin(ang));
        vec2 zl = home + vec2(d.x * r2.x - d.y * r2.y, d.x * r2.y + d.y * r2.x) * zr;
        vec2 fv = field(zl, cc);
        val += wgt * fv.x;
        ins += wgt * fv.y;
    }
    return vec2(val, ins);                   // the blended weight of 'inside': no hard edges between cells
}
void main() {
    vec2 uv = qt_TexCoord0;
    vec2 q = vec2((uv.x - 0.5) * span * aspect, (uv.y - 0.5) * span);
    vec2 rot = vec2(cos(theta), sin(theta));
    vec2 pp = centre + vec2(q.x * rot.x - q.y * rot.y, q.x * rot.y + q.y * rot.x);
    // Zooming out (Super+Shift+scroll) is endless: two octaves of the same world are blended, each scaled about the home view, so as the
    // blobs of one shrink the original fractal fades in again at a larger scale. Never static, at any zoom.
    float lz = log(span / max(spanBase, 1e-6)) / log(4.0);
    float kk = floor(lz);
    float fr = lz - kk;
    vec2 wa = world(home + (pp - home) / pow(4.0, kk));
    vec2 wb = wa;
    float wt = smoothstep(0.0, 1.0, fr);
    if (wt > 0.002) wb = world(home + (pp - home) / pow(4.0, kk + 1.0));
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
"""


def formula_shader(P):
    """The GLSL source for a formula's params (the same numbers as f_formula)."""
    vmode = P.get("vmode", 0)
    t = P.get("trap", [0, 0, 1])
    trap_body = {1: f"    return length(z - vec2({t[0]:.10f}, {t[1]:.10f}));",
                 2: f"    return min(abs(z.x - {t[0]:.10f}), abs(z.y - {t[1]:.10f}));",
                 3: f"    return abs(length(z) - {t[2]:.10f});",
                 4: "    return sqrt(min(abs(z.x * z.y), 1000000.0));",
                 5: f"    return abs((z.x - {t[0]:.10f}) - (z.y - {t[1]:.10f}));"}.get(vmode, "    return 0.0;")
    if P.get("mode") == "mandel":
        c, z0 = "pz", "vec2(%.10f, %.10f)" % tuple(P["z0"])
    else:
        c, z0 = "cc", "pz"
    val = ("    float val = sqrt(min(trap, 50.0)) * %.10f;\n    bool inside = false;" % P["vscale"]) if vmode else \
          ("    float val = esc ? max(log(1.0 + max(mu, 0.0)) - %.10f, 0.0) * %.10f : 0.0;\n    bool inside = !esc;" % (P.get("floor", 0.0), P["vscale"]))
    return (FORMULA_FRAG.replace("@BODY@", glsl_program(P["prog"])).replace("@TRAP@", trap_body).replace("@C@", c).replace("@Z0@", z0)
            .replace("@MAXIT@", str(int(P.get("maxit", 100)))).replace("@R@", "%.4f" % P.get("R", 16.0))
            .replace("@TRAPSTEP@", "        trap = min(trap, trapd(z));" if vmode else "").replace("@VAL@", val))


# ---- the live picture as the shell draws it: the preview of a live pack ---------------------------------------------------------
# A numpy copy of the whole pipeline: fractal.frag's world of cells (hash, blend, per-cell variation) -> shading -> a texture of 2x2 texels
# per character cell -> ascii_live.frag (brightness -> glyph, hue -> colour). It is what the screen shows at home (pan 0, zoom 0), so the
# preview matches the wallpaper. Keep it the same as the shaders.

def _fract(x):
    return x - np.floor(x)


def _hash22(px, py):
    px, py = px.astype(np.float32), py.astype(np.float32)
    a, b, c = _fract(px * np.float32(0.1031)), _fract(py * np.float32(0.1030)), _fract(px * np.float32(0.0973))
    d = a * (b + np.float32(33.33)) + b * (c + np.float32(33.33)) + c * (a + np.float32(33.33))
    a, b, c = a + d, b + d, c + d
    return _fract((a + b) * c), _fract((a + c) * b)


def base_constant(spec):
    P, kind = spec["params"], spec["kind"]
    if kind == "julia":
        return complex(julia_c(P["t"], P["d"], P["dir"]))
    if kind == "juliapow":
        return complex(P["r"] * np.exp(1j * P["t"]))
    if kind == "newtonsin":
        return complex(P["h"], 0)
    if kind in ("sinejulia", "formula", "deep"):
        return complex(*P["c"])
    return 0j


def world_value(spec, p):
    """(val, insideW) of the live world at plane points p, as fractal.frag computes them at home zoom."""
    kind, P = spec["kind"], spec["params"]
    home = complex(*spec["view"][:2])
    world, jitter, seed = spec.get("world", 0), spec.get("jitter", 0.1), float((spec["seed"] % 997) + 0.5)
    if kind in ("kali", "flow", "smoke") or world <= 0:
        v, i = FIELD[kind](p, P)
        return v.astype(np.float32), i.astype(np.float32)
    cpar = base_constant(spec)
    u = (p - home) / world
    ux, uy = u.real.astype(np.float32), u.imag.astype(np.float32)
    i0x, i0y = np.floor(ux), np.floor(uy)
    wx, wy = _smooth(0.3, 0.7, ux - i0x), _smooth(0.3, 0.7, uy - i0y)
    val = np.zeros(p.shape, np.float32)
    ins = np.zeros(p.shape, np.float32)
    for n in range(4):
        ox, oy = n % 2, n // 2
        idx, idy = i0x + ox, i0y + oy
        wgt = (wx if ox else 1 - wx) * (wy if oy else 1 - wy)
        ra = _hash22(idx + seed, idy + seed)
        rb = _hash22(idx + seed + 17.31, idy + seed + 17.31)
        rc = _hash22(idx + seed + 41.7, idy + seed + 41.7)
        neutral = (np.abs(idx) + np.abs(idy)) < 0.5
        jit = np.where(neutral, 0j, ((ra[0] - 0.5) * 0.5) + 1j * ((ra[1] - 0.5) * 0.5))
        zr = np.where(neutral, 1.0, 0.8 + (1.3 - 0.8) * rb[0])
        ang = np.where(neutral, 0.0, (rb[1] - 0.5) * 6.2831853)
        cc = np.where(neutral, cpar, cpar + jitter * (((rc[0] - 0.5) * 2) + 1j * ((rc[1] - 0.5) * 2))).astype(np.complex64)
        d = p - (home + (idx + 1j * idy + jit) * world)
        zl = home + d * np.exp(1j * ang) * zr
        v, i = FIELD[kind](zl.astype(np.complex64), P, cc)
        val += wgt * np.where(np.isfinite(v), v, 0).astype(np.float32)
        ins += wgt * i.astype(np.float32)
    return val, ins


def shade_world(val, insideW, spec):
    pal = [hex_rgb(c) for c in spec["palette"]]
    col = palette_gradient(val, spec["bands"], spec["phase"], pal)
    w = _smooth(0.3, 0.7, insideW)[..., None]
    return col + (np.array(pal[0], np.float32) - col) * w


def render_live_preview(spec, tiles_small, cols=320, rows=90, cell=(6, 12), gain=1.7):
    """The picture the shell draws for a live pack at home (1920x1080 RGB uint8). tiles_small: (glyphs, 12, 6) coverage 0..255, dark to light."""
    cw, ch = cell
    tw, th = cols * 2, rows * 2
    cx, cy, span, theta = spec["view"]
    v, u = np.mgrid[0:th, 0:tw].astype(np.float32)
    uu, vv = (u + 0.5) / tw, (v + 0.5) / th
    q = ((uu - 0.5) * span * (cols * cw) / (rows * ch)) + 1j * ((vv - 0.5) * span)
    p = (complex(cx, cy) + q * np.exp(1j * theta)).astype(np.complex64)
    val, ins = world_value(spec, p)
    tex = np.round(np.clip(shade_world(val, ins, spec), 0, 1) * 255) / 255            # an 8-bit texture
    return glyph_picture(tex, tiles_small, cols, rows, cell, gain)


def glyph_picture(tex, tiles_small, cols, rows, cell, gain):
    """ascii_live.frag: a texture of 2x2 texels per cell (rows*2, cols*2, 3) -> the screen of characters, uint8."""
    cw, ch = cell
    c = tex.reshape(rows, 2, cols, 2, 3).mean(axis=(1, 3))                              # the bilinear sample between 4 texels
    lum = c.max(axis=2)
    ink = np.minimum(c * 1.2 + 0.06, 1.0)                                              # the TEXT carries the colour
    n = len(tiles_small)
    idx = np.clip(np.floor(np.power(lum, 0.8) * (n - 1) + 0.5).astype(int), 0, n - 1)
    cover = (tiles_small[idx] / 255.0).transpose(0, 2, 1, 3).reshape(rows * ch, cols * cw)
    ink_px = np.repeat(np.repeat(ink, ch, axis=0), cw, axis=1)
    out = ink_px * np.clip(cover * gain, 0, 1)[..., None]                              # on black: only the characters have colour
    return (np.clip(out, 0, 1) * 255).round().astype(np.uint8)
