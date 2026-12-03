"""Deep zooms into the Mandelbrot set, like the classic zoom videos, down to about 10^-26.

The shell cannot compute that live (a GPU's float32 turns blocky near 10^-4), so the whole dive is computed ONCE, here:
  1. find a target: a chain of ever smaller copies of the set ("minibrots"), each in the decorations of the one before. Their middles are
     found with high-precision integers (no extra library);
  2. bake a log-polar map (the heavy part: in C when gcc is there, see KERNEL) round the last one: across = the angle, down = the distance from the target, in equal RATIOS. Every zoom depth
     is a window into this one picture. Each sample follows the target's own orbit and iterates only the small difference from it
     (perturbation, with rebasing), which ordinary float64 does exactly enough at any depth;
  3. the shell (shaders/zoom.frag) draws any depth and any pan from the map, for next to no GPU work. `preview` is the same maths in numpy.
"""
import ctypes
import hashlib
import math
import os
import subprocess
import tempfile
from multiprocessing import Pool
from pathlib import Path

import numpy as np

B = 220                     # bits after the point of the fixed-point numbers: enough for targets far below 1e-26
ONE = 1 << B
WIDTH = 1024                # samples round the circle
R0 = 4.0                    # the map's outer radius
VMAX = 8.0                  # the value stored as 254 (255: inside the set)
TARGET = 1e-26              # dive until the last minibrot is smaller than this
START = [(-0.743643887, 0.131825904), (-0.745, 0.113), (-0.7453, -0.1127), (0.275, 0.006), (-0.088, 0.654), (-1.25066, 0.02012),
         (-0.16, 1.0405), (-0.7436, 0.1318)]
HOME_SPANS = (3e-2, 1e-5)   # the view's height at home (zoom level 0) is picked between these


def _fx(v):
    n, d = float(v).as_integer_ratio()
    return (n << B) // d


def _fl(v):
    return v / ONE


def _add(c, d):
    return (c[0] + _fx(d.real), c[1] + _fx(d.imag))


def _power(x, y, n):
    """(x + iy)^n in fixed point."""
    a, b = x, y
    for _ in range(n - 1):
        a, b = (a * x - b * y) >> B, (a * y + b * x) >> B
    return a, b


def _ball_period(c, r, maxp, n_=2):
    """The first n at which the image of the disc of radius r round c covers 0: the period of the biggest minibrot in it."""
    x = y = 0
    dz = 0j
    for n in range(1, maxp + 1):
        dz = n_ * complex(_fl(x), _fl(y)) ** (n_ - 1) * dz + 1
        x, y = _power(x, y, n_)
        x, y = x + c[0], y + c[1]
        z = complex(_fl(x), _fl(y))
        if abs(z) < r * abs(dz):
            return n
        if abs(z) > 4 or abs(dz) > 1e250:
            return None
    return None


def _nucleus(c, p, n=2):
    """Newton's method for the middle of the minibrot of period p near c."""
    cx, cy = c
    for _ in range(60):
        x = y = dx = dy = 0
        for _ in range(p):
            qx, qy = _power(x, y, n - 1) if n > 2 else (x, y)
            dx, dy = ((n * (qx * dx - qy * dy)) >> B) + ONE, (n * (qx * dy + qy * dx)) >> B
            x, y = _power(x, y, n)
            x, y = x + cx, y + cy
            if abs(x) > ONE << 8 or abs(y) > ONE << 8:
                return None
        d = dx * dx + dy * dy
        if not d:
            return None
        sx, sy = ((x * dx + y * dy) << B) // d, ((y * dx - x * dy) << B) // d
        cx -= sx
        cy -= sy
        if abs(sx) < 1 << 24 and abs(sy) < 1 << 24:
            return cx, cy
    return None


def orbit(c, p, n=2):
    """The nucleus's orbit as float64: it repeats every p steps."""
    x = y = 0
    out = np.zeros(p, complex)
    for k in range(p):
        out[k] = complex(_fl(x), _fl(y))
        x, y = _power(x, y, n)
        x, y = x + c[0], y + c[1]
    return out


def _size(o, n=2):
    """About how big the minibrot with this orbit is."""
    if np.any(o[1:] == 0):                                             # a shorter period in disguise
        return 0.0
    l = b = 1 + 0j
    for z in o[1:]:
        l *= n * z ** (n - 1)
        b += 1 / l
    return abs(1 / b) * abs(l) ** (-n / (n - 1))


def _starts(power):
    """Points on the boundary of the set of z^power + c, found on a coarse grid."""
    if power == 2:
        return START
    g = np.linspace(-1.5, 1.5, 241)
    c = (g[None, :] + 1j * g[:, None]).ravel()
    z, count = c.copy(), np.zeros(c.size)
    with np.errstate(all="ignore"):
        for _ in range(60):
            live = np.abs(z) < 2
            count[live] += 1
            z = np.where(live, z ** power + c, z)
    near = c[(count > 12) & (count < 60)]
    return [(float(v.real), float(v.imag)) for v in near]


def _chain(rng, target, power=2):
    """-> (nucleus, orbit, size) of the last minibrot of a dive, or None when a step found nothing."""
    starts = _starts(power)
    start = starts[int(rng.integers(len(starts)))]
    c, s, first, last_p = (_fx(start[0]), _fx(start[1])), 3e-3, True, 0
    while True:
        for _ in range(250):
            k, a = 10 ** rng.uniform(0.2, 1.6), rng.uniform(0, 2 * math.pi)
            way = complex(math.cos(a), math.sin(a))
            c0 = _add(c, way * s * (rng.uniform(0, 1) if first else k))
            p = _ball_period(c0, s * 0.03, 8000, power)
            if not p or p <= last_p:
                continue
            n = _nucleus(c0, p, power)
            if not n:
                continue
            o = orbit(n, p, power)
            ns = _size(o, power)
            if not (max(s ** 2.2 * 1e-2, target * 1e-3) < ns < s * 0.08):
                continue
            if abs(complex(_fl(n[0] - c[0]), _fl(n[1] - c[1]))) > s * 80:
                continue
            c, s, first, last_p = n, ns, False, p
            break
        else:
            return None
        if s < target:
            return c, o, s


def find_target(seed, target=TARGET, tries=40, power=2):
    rng = np.random.default_rng(seed)
    for _ in range(tries):
        found = _chain(rng, target, power)
        if found:
            return found
    raise RuntimeError("no deep zoom target found, try another seed")


def iterate(o, dc, maxit, power=2):
    """Smooth escape counts at offsets dc from the nucleus whose orbit is o; -1 = never escapes."""
    p = len(o)
    out = np.full(dc.size, -1.0)
    idx = np.arange(dc.size)
    d0 = dc.ravel().copy()
    dz = np.zeros_like(d0)
    m = np.zeros(dc.size, np.int32)
    for it in range(maxit):
        if power == 2:
            dz = (2 * o[m] + dz) * dz + d0
        else:                                                          # (Z + dz)^n - Z^n, expanded so nothing cancels
            Z = o[m]
            acc = dz + power * Z
            for k in range(power - 2, 0, -1):
                acc = acc * dz + math.comb(power, k) * Z ** (power - k)
            dz = acc * dz + d0
        m += 1
        m[m == p] = 0
        z = o[m] + dz
        az = z.real * z.real + z.imag * z.imag
        esc = az > 256
        if esc.any():
            out[idx[esc]] = it + 2 - np.log(np.log(np.sqrt(az[esc]))) / math.log(power)
            keep = ~esc
            idx, d0, dz, m, z, az = idx[keep], d0[keep], dz[keep], m[keep], z[keep], az[keep]
            if not idx.size:
                break
        rebase = az < dz.real * dz.real + dz.imag * dz.imag
        dz[rebase] = z[rebase]
        m[rebase] = 0
    return out.reshape(dc.shape)


_work = None


def _init(args):
    global _work
    _work = args


def _strip(a):
    job, rows, width, maxit = _work
    row = np.arange(a, min(a + 64, rows))
    r = R0 * np.exp(-row * 2 * math.pi / width)
    th = np.arange(width) * 2 * math.pi / width
    d = r[:, None] * np.exp(1j * th)[None, :]
    if job[0] == "nucleus":
        return iterate(job[1], d, maxit, job[2]).astype(np.float32)
    return plain(job[1], job[2], job[3] + d, maxit).astype(np.float32)


def _bake(job, rows, width, maxit, jobs):
    jobs = jobs or max(1, (os.cpu_count() or 2) - 2)
    starts = range(0, rows, 64)
    if jobs == 1:
        _init((job, rows, width, maxit))
        parts = [_strip(a) for a in starts]
    else:
        with Pool(jobs, _init, ((job, rows, width, maxit),)) as pool:
            parts = pool.map(_strip, starts, chunksize=1)
    return np.concatenate(parts)


# ---- the same perturbation in C, many times faster ------------------------------------------------------------------
# Compiled once per machine with gcc and kept in the cache; without a compiler the numpy loop above does the same, only slower.
KERNEL = r"""
#include <math.h>
#include <omp.h>
#define LANES 32
/* out[i]: smooth escape count at offset (dcr[i], dci[i]) from the nucleus whose orbit (re, im; period p) this is; -1: never.
   LANES points run side by side (their steps don't wait for each other, and the compiler can vectorize them); a finished one
   makes room for the next. */
void perturb(const double *re, const double *im, long p, const double *dcr, const double *dci, double *out, long n,
             long maxit, int power, int threads)
{
    #pragma omp parallel for num_threads(threads) schedule(dynamic, 1)
    for (long start = 0; start < n; start += 4096) {
        long next = start, end = start + 4096 < n ? start + 4096 : n;
        double x[LANES], y[LANES], cr[LANES], ci[LANES], zr[LANES], zi[LANES], r2[LANES];
        long m[LANES], it[LANES], who[LANES];
        int live = 0, flag[LANES];
        for (int l = 0; l < LANES; l++) {
            who[l] = next < end ? next++ : -1;
            live += who[l] >= 0;
            x[l] = y[l] = 0; m[l] = it[l] = 0;
            cr[l] = who[l] >= 0 ? dcr[who[l]] : 0; ci[l] = who[l] >= 0 ? dci[who[l]] : 0;
        }
        while (live) {
            int any = 0;
            if (power == 2) {
                #pragma omp simd reduction(|:any)
                for (int l = 0; l < LANES; l++) {
                    double ar = 2 * re[m[l]] + x[l], ai = 2 * im[m[l]] + y[l];
                    double nx = ar * x[l] - ai * y[l] + cr[l], ny = ar * y[l] + ai * x[l] + ci[l];
                    long k = m[l] + 1; if (k == p) k = 0;
                    double a = re[k] + nx, b = im[k] + ny, q = a * a + b * b;
                    int back = q < nx * nx + ny * ny;                   /* rebase: the difference outgrew the point */
                    x[l] = back ? a : nx; y[l] = back ? b : ny; m[l] = back ? 0 : k;
                    zr[l] = a; zi[l] = b; r2[l] = q; it[l] += 1;
                    flag[l] = (q > 256) | (it[l] >= maxit);
                    any |= flag[l];
                }
            } else {
                for (int l = 0; l < LANES; l++) {                       /* (Z + dz)^n - Z^n, expanded */
                    double Zr = re[m[l]], Zi = im[m[l]], pr = 1, pi = 0, hr = x[l] + power * Zr, hi = y[l] + power * Zi;
                    double comb = power;
                    for (int j = power - 2, d = 2; j > 0; j--, d++) {
                        double t = pr * Zr - pi * Zi; pi = pr * Zi + pi * Zr; pr = t;
                        t = pr * Zr - pi * Zi;
                        if (d == 2) { pr = Zr * Zr - Zi * Zi; pi = 2 * Zr * Zi; }
                        else if (d == 3) { double u = (Zr * Zr - Zi * Zi) * Zr - 2 * Zr * Zi * Zi; pi = (Zr * Zr - Zi * Zi) * Zi + 2 * Zr * Zi * Zr; pr = u; }
                        comb = comb * (power - d + 1) / d;
                        double ur = hr * x[l] - hi * y[l], ui = hr * y[l] + hi * x[l];
                        hr = ur + comb * pr; hi = ui + comb * pi;
                    }
                    double nx = hr * x[l] - hi * y[l] + cr[l], ny = hr * y[l] + hi * x[l] + ci[l];
                    long k = m[l] + 1; if (k == p) k = 0;
                    double a = re[k] + nx, b = im[k] + ny, q = a * a + b * b;
                    int back = q < nx * nx + ny * ny;
                    x[l] = back ? a : nx; y[l] = back ? b : ny; m[l] = back ? 0 : k;
                    zr[l] = a; zi[l] = b; r2[l] = q; it[l] += 1;
                    flag[l] = (q > 256) | (it[l] >= maxit);
                    any |= flag[l];
                }
            }
            if (!any) continue;
            for (int l = 0; l < LANES; l++) {
                if (!flag[l]) continue;
                flag[l] = 0;
                if (who[l] >= 0) {
                    out[who[l]] = r2[l] > 256 ? it[l] + 1 - log(log(sqrt(r2[l]))) / log((double)power) : -1.0;
                    live--;
                }
                who[l] = next < end ? next++ : -1;
                live += who[l] >= 0;
                x[l] = y[l] = 0; m[l] = it[l] = 0;
                cr[l] = who[l] >= 0 ? dcr[who[l]] : 0; ci[l] = who[l] >= 0 ? dci[who[l]] : 0;
            }
        }
    }
}
"""
_kernel = False                                                          # not tried yet


def kernel():
    """The compiled loop, or None (no compiler, or HC_NO_KERNEL set)."""
    global _kernel
    if _kernel is False:
        _kernel = None
        if os.environ.get("HC_NO_KERNEL"):
            return None
        try:
            cache = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "hyprland-config"
            flags = ["-O3", "-march=native", "-fno-math-errno", "-fno-trapping-math", "-mprefer-vector-width=512", "-fopenmp", "-shared", "-fPIC"]
            lib = cache / ("deepkernel-%s.so" % hashlib.sha1((KERNEL + " ".join(flags)).encode()).hexdigest()[:16])
            if not lib.is_file():
                cache.mkdir(parents=True, exist_ok=True)
                with tempfile.TemporaryDirectory(dir=cache) as tmp:
                    src, out = Path(tmp) / "kernel.c", Path(tmp) / "kernel.so"
                    src.write_text(KERNEL)
                    subprocess.run(["gcc", *flags, "-o", str(out), str(src), "-lm"], check=True, capture_output=True, timeout=120)
                    out.replace(lib)
            fn = ctypes.CDLL(str(lib)).perturb
            arr = np.ctypeslib.ndpointer(np.float64, flags="C")
            fn.argtypes = [arr, arr, ctypes.c_long, arr, arr, arr, ctypes.c_long, ctypes.c_long, ctypes.c_int, ctypes.c_int]
            fn.restype = None
            _kernel = fn
        except (OSError, subprocess.SubprocessError, AttributeError):
            _kernel = None
    return _kernel


def fast_iterate(o, dc, maxit, power=2, threads=1):
    """`iterate` with the C kernel when there is one."""
    fn = kernel()
    if not fn:
        return iterate(o, dc, maxit, power)
    flat = np.ascontiguousarray(dc.ravel(), np.complex128)
    out = np.empty(flat.size)
    fn(np.ascontiguousarray(o.real), np.ascontiguousarray(o.imag), len(o), np.ascontiguousarray(flat.real), np.ascontiguousarray(flat.imag),
       out, flat.size, int(maxit), int(power), int(threads))
    return out.reshape(dc.shape)


def raw_map(o, size, width=WIDTH, jobs=None, power=2):
    """The escape counts of the whole dive (rows, width). Row r is at distance R0 * exp(-r * 2 pi / width) from the target."""
    rows = int(math.log(R0 / (size * 0.2)) * width / (2 * math.pi))      # further in is the last minibrot's inside
    maxit = int(min(40000, max(1000, len(o) * 25)))
    if kernel():
        threads = jobs or max(1, (os.cpu_count() or 2) - 2)
        angle = np.exp(1j * np.arange(width) * 2 * math.pi / width)[None, :]
        parts = []
        for a in range(0, rows, 512):                                    # in pieces: not the whole map's offsets at once
            r = R0 * np.exp(-np.arange(a, min(a + 512, rows)) * 2 * math.pi / width)
            parts.append(fast_iterate(o, r[:, None] * angle, maxit, power, threads).astype(np.float32))
        return np.concatenate(parts)
    return _bake(("nucleus", o, power), rows, width, maxit, jobs)


def encode(m, closed=True):
    """Escape counts -> bytes. Counts grow without end on the way in, so each is measured from the lowest at its distance (the calm far
    field stays 0 = the black ground) on a log scale. 255: inside."""
    rows, width = m.shape
    inside = m < 0
    base = np.zeros(rows)
    low = 0.0
    for r in range(rows):
        out = m[r][~inside[r]]
        if out.size:
            low = float(np.percentile(out, 1))
        base[r] = low
    base = np.minimum.accumulate(base[::-1])[::-1]                       # never falls going inwards
    n = max(3, width // 6) | 1
    base = np.convolve(np.pad(base, n // 2, mode="edge"), np.ones(n) / n, mode="valid")[:rows]
    above = np.maximum(m - base[:, None], 0)
    step = 6 + base[:, None] * 0.04
    if not closed and (~inside).any():                                   # families whose counts stay close together would come out dim
        step = np.minimum(step, max(0.15, float(np.percentile(above[~inside], 97)) / 12))
    v = np.log1p(above / step)
    b = np.round(np.clip(v / VMAX, 0, 1) * 254).astype(np.uint8)
    b[inside] = 255
    if closed:
        b[-1] = 255                                                     # further in than the map: the last minibrot's inside
    return b


CYCLE = 0.62                # colour cycles per unit of the value
CURVE = 1.7                 # above 1: the dark end of the ramp gets more of each cycle, the bright colours stay accents


def colour(v, inside, palette, phase=0.0):
    """value -> RGB: up and down the five colours (ground .. pale) as a smooth ramp. Keep the same as shaders/zoom.frag."""
    pal = np.array(palette, np.float32)
    t = v * CYCLE + phase
    t = np.clip(1 - np.abs((t - np.floor(t / 2) * 2) - 1), 0, 1) ** CURVE * 4
    i = np.minimum(t.astype(int), 3)
    f = (t - i)[..., None]
    col = pal[i] * (1 - f) + pal[i + 1] * f
    col[inside] = pal[0]
    return col


def sample(data, q, ln_span, palette):
    """The picture at view points q (complex, in view heights from the target) when the view is exp(ln_span) tall, from the encoded map."""
    rows, width = data.shape
    r = np.maximum(np.abs(q), 1e-6)
    row = np.clip((math.log(R0) - ln_span - np.log(r)) * width / (2 * math.pi), 0, rows - 1.001)
    col = (np.angle(q) / (2 * math.pi) * width) % width
    r0 = row.astype(int)
    c0 = col.astype(int) % width
    fr, fc = row - r0, col - np.floor(col)
    out = 0
    for dr, wr in ((0, 1 - fr), (1, fr)):
        for dc, wc in ((0, 1 - fc), (1, fc)):
            b = data[r0 + dr, (c0 + dc) % width]
            out = out + colour(b * (VMAX / 254.0), b == 255, palette) * (wr * wc)[..., None]
    return out


def limits(size):
    """-> (deepest span, widest span): all the way in, the last minibrot fills about half the screen."""
    return size * 6.0, 3.0


def home_span(data, deep, lowest=HOME_SPANS[1]):
    """The view's height at home: the one with the most shapes in its emptiest quarter (the way in often starts beside a big black
    bulb, which is no picture to open on)."""
    grey = [(0.0,) * 3] + [(1.0,) * 3] * 4
    v, u = np.mgrid[0:36, 0:64]
    q = ((u + 0.5) / 64 - 0.5) * 16 / 9 + 1j * ((v + 0.5) / 36 - 0.5)
    best, best_score = HOME_SPANS[0], -1.0
    span = HOME_SPANS[0]
    while span >= max(lowest, deep * 100):                     # (down to the deepest span allowed)
        lit = sample(data, q, math.log(span), grey)[..., 0]
        edges = np.abs(np.diff(lit, axis=1))[:-1] + np.abs(np.diff(lit, axis=0))[:, :-1]    # shapes, not flat washes
        quarters = [edges[:17, :31], edges[:17, 32:], edges[18:, :31], edges[18:, 32:]]
        drawn = [float((x > 0.12).mean()) for x in quarters]
        score = min(drawn) + 0.25 * float(np.mean(drawn))
        if score > best_score * 1.05:                                  # a deeper one only when clearly better: more way to scroll
            best, best_score = span, score
        span *= 0.6
    return best


# ---- every other family: plain float64, down to about 1e-11 ------------------------------------------------------
# Julia sets, Newton's method and random formulas have no minibrots to chase. Their dive goes to a point on the boundary found by
# stepping inwards, each time onto a spot where the picture still changes; float64 is exact enough for about eleven powers of ten.

KINDS = ["formula", "deep", "julia", "juliapow", "mandelbrot", "multibrot", "newton", "sinejulia", "newtonsin"]   # flow, smoke, kali: no depth
PLAIN_DEEP = 1e-11
PLAIN_HOME = 5e-4                # these dives are shorter: don't open so far in that little is left to scroll


def plain(kind, P, z0, maxit):
    """Smooth counts at the points z0 in float64: steps to escape (julia, formulas) or to reach a root (Newton); -1 = never."""
    import fractals
    shape = z0.shape
    z = z0.ravel().astype(np.complex128)
    out = np.full(z.size, -1.0)
    idx = np.arange(z.size)
    prog = P.get("prog")
    if prog:
        mandel = P.get("mode") == "mandel"
        c = z.copy() if mandel else np.full(z.size, complex(*P["c"]))
        pix = z.copy()
        if mandel:
            z = np.full(z.size, complex(*P["z0"]))
    with np.errstate(all="ignore"):
        for it in range(maxit):
            if kind in ("julia", "juliapow"):
                z = z ** P["n"] + P["cc"] if P["n"] > 2 else z * z + P["cc"]
                a = np.abs(z)
                done = a > 16
                val = it + 2 - np.log(np.log(np.maximum(a[done], 1.0001))) / math.log(P["n"])
            elif kind == "sinejulia":
                z = complex(*P["c"]) * np.sin(z)
                a = np.abs(z)
                done = ~(a <= fractals.SINE_R)
                val = it + 1.0 - np.clip(np.nan_to_num(np.log(np.log(a[done]) / math.log(fractals.SINE_R)), posinf=1.0), 0, 1)
            elif kind in ("newton", "newtonsin"):
                before = z
                if kind == "newton":
                    n = P["n"]
                    z = z - (z ** n - 1) / (n * z ** (n - 1) + 1e-300)
                    err = np.abs(z ** n - 1)
                    root = np.round(np.angle(z) / (2 * math.pi / n)) % n
                else:
                    z = z - P["h"] * np.tan(z)
                    err = np.abs(np.sin(z))
                    root = np.round(z.real / math.pi) % 4
                z = np.where(np.isfinite(z), z, before + 1e-3)
                done = err < 1e-4
                frac = np.clip(np.log(np.maximum(err[done], 1e-300)) / math.log(1e-4) - 1, 0, 1)
                val = it + 1.0 - frac + 2.0 * root[done]
            else:                                                       # a formula program
                z = fractals.run_program(prog, z, c, pix)
                a = np.abs(z)
                z = np.where(np.isfinite(a), z, 1e6)
                a = np.where(np.isfinite(a), a, 1e6)
                done = a > P.get("R", 16.0)
                val = it + 1 - np.log(np.maximum(np.log(np.maximum(a[done], 1.0001)), 1e-6)) / math.log(2)
            if done.any():
                out[idx[done]] = np.maximum(val, 0.0)
                keep = ~done
                idx, z = idx[keep], z[keep]
                if prog:
                    c, pix = c[keep], pix[keep]
                if not idx.size:
                    break
    return out.reshape(shape)


def plain_params(kind, rng):
    """-> (params, start centre, start span, most iterations) for one dive of this family."""
    import fractals
    if kind in ("formula", "deep"):
        prog = fractals.deep_program(rng) if kind == "deep" else fractals.random_program(rng)
        m, a = 10 ** rng.uniform(-1.5, 0.4), rng.uniform(0, 2 * math.pi)
        mandel = kind == "deep" or rng.random() < 0.4
        P = {"prog": prog, "R": 16.0, "mode": "mandel" if mandel else "julia", "z0": [0.0, 0.0],
             "c": [round(m * math.cos(a) * fractals.Q) / fractals.Q, round(m * math.sin(a) * fractals.Q) / fractals.Q]}
        return P, 0j, 4.0, 700
    P, v = fractals.random_params(kind, rng)
    if kind == "julia":
        P = {"n": 2, "cc": complex(fractals.julia_c(P["t"], P["d"], P["dir"]))}
    elif kind == "juliapow":
        P = {"n": P["power"], "cc": complex(P["r"] * np.exp(1j * P["t"]))}
    span = 4.0 if kind in ("julia", "juliapow", "newton") else float(v[2])
    centre = 0j if kind in ("julia", "juliapow", "newton") else complex(v[0], v[1])
    return P, centre, span, {"newton": 700, "newtonsin": 700}.get(kind, 3000)


def descend(kind, P, centre, span, most, rng, deep=PLAIN_DEEP):
    """-> (point, iterations needed) after stepping inwards onto the boundary until the view is far smaller than `deep`; None when the
    picture goes flat on the way (nothing left to dive into)."""
    n = 56
    v, u = np.mgrid[0:n, 0:n]
    grid = (u / (n - 1) - 0.5) + 1j * (v / (n - 1) - 0.5)
    maxit = min(most, 120)
    while span > deep * 0.03:
        pts = centre + grid * span
        m = plain(kind, P, pts, maxit)
        w = np.where(m < 0, float(maxit), m)
        change = np.zeros_like(w)
        change[:-1] += np.abs(np.diff(w, axis=0))
        change[:, :-1] += np.abs(np.diff(w, axis=1))
        live = (m >= 0) & (change > 0.2)
        if live.mean() < 0.04:
            return None
        score = np.where(live, w, -1.0)
        ys, xs = np.nonzero((score >= np.quantile(score[live], 0.85)) & (np.abs(grid.real) < 0.35) & (np.abs(grid.imag) < 0.35))
        if not len(xs):
            return None
        k = int(rng.integers(len(xs)))
        centre = complex(pts[ys[k], xs[k]])
        need = float(np.quantile(m[m >= 0], 0.99))
        maxit = int(min(most, max(120, need * 1.6 + 60)))
        span *= 0.35
    return centre, int(min(most, maxit * 1.5 + 60))                     # room to spare: too few leaves a dot at the bottom


def detail(data, deep, home):
    """How much there is to see on the way in: the share of changing pixels at the poorest of five depths."""
    grey = [(0.0,) * 3] + [(1.0,) * 3] * 4
    v, u = np.mgrid[0:36, 0:64]
    q = ((u + 0.5) / 64 - 0.5) * 16 / 9 + 1j * ((v + 0.5) / 36 - 0.5)
    shares = []
    for span in np.geomspace(home, deep, 5):
        lit = sample(data, q, math.log(span), grey)[..., 0]
        edges = np.abs(np.diff(lit, axis=1))[:-1] + np.abs(np.diff(lit, axis=0))[:, :-1]
        shares.append(float((edges > 0.08).mean()))
    return 0.0 if max(shares) > 0.65 else min(shares)                    # edges nearly everywhere is static, not a picture


def _pack_params(P):
    return {k: {"complex": [v.real, v.imag]} if isinstance(v, complex) else v for k, v in P.items()}


def _unpack_params(P):
    return {k: complex(*v["complex"]) if isinstance(v, dict) and "complex" in v else v for k, v in P.items()}


def rebake(meta, width=WIDTH, jobs=None):
    """The full map of a draft: the same dive at full width (nothing is searched again)."""
    z = meta["zoom"]
    if "power" in z:                                                     # round a minibrot
        c = (int(z["centre"][0]), int(z["centre"][1]))
        return encode(raw_map(orbit(c, z["period"], z["power"]), z["size"], width=width, power=z["power"], jobs=jobs))
    rows = int(math.log(R0 / (z["deep"] * 0.004)) * width / (2 * math.pi))
    job = ("plain", meta["fractal"], _unpack_params(z["plain"]), complex(*z["centre"]))
    return encode(_bake(job, rows, width, z["maxit"], jobs), closed=False)


def plain_spec(seed, kind, deep=PLAIN_DEEP, width=WIDTH, jobs=None, tries=60):
    rng = np.random.default_rng([seed, KINDS.index(kind)])
    best = None
    baked = 0
    for _ in range(tries):
        P, centre, span, most = plain_params(kind, rng)
        found = descend(kind, P, centre, span, most, rng, deep)
        if not found:
            continue
        point, maxit = found
        inner = deep * 0.004                                            # the map's centre is a dot too small to see
        rows = int(math.log(R0 / inner) * width / (2 * math.pi))
        # a quarter-size bake first: most poor dives show there
        small = encode(_bake(("plain", kind, P, point), rows // 8, width // 8, maxit, 1), closed=False)
        home = home_span(small, deep, PLAIN_HOME)
        score = detail(small, deep, home)
        if score < 0.06:
            continue
        data = encode(_bake(("plain", kind, P, point), rows, width, maxit, jobs), closed=False)
        home = home_span(data, deep, PLAIN_HOME)
        score = detail(data, deep, home)
        baked += 1
        if best is None or score > best[0]:
            best = (score, data, home, point, maxit, P)
        if score >= 0.18 or baked >= 3:
            break
    if best is None:
        raise RuntimeError(f"no {kind} dive with enough to see, try another seed")
    score, data, home, point, maxit, P = best
    return {"zoom": {"r0": R0, "vmax": VMAX, "width": int(data.shape[1]), "rows": int(data.shape[0]), "deep": deep, "wide": 3.0,
                     "centre": [point.real, point.imag], "maxit": maxit, "detail": round(score, 3), "plain": _pack_params(P)}, "home": home}, data


def any_spec(seed, kind="mandelbrot", **kw):
    """-> (manifest part, map bytes) of a dive into any family that has depth. `formula` is Random: one of all of them."""
    if kind in (None, "formula"):
        rng = np.random.default_rng([seed, 99])
        kind = str(rng.choice(["mandelbrot", "multibrot", "julia", "juliapow", "newton", "sinejulia", "newtonsin", "deep", "random"]))
        kind = "formula" if kind == "random" else kind
    if kind not in KINDS:
        raise ValueError(f"no deep zoom for {kind}: its picture does not get new detail further in")
    if kind in ("mandelbrot", "multibrot"):
        power = 2 if kind == "mandelbrot" else int(np.random.default_rng([seed, 3]).choice([3, 4]))
        meta, data = spec(seed, power=power, **kw)
        meta["fractal"] = kind
        return meta, data
    part, data = plain_spec(seed, kind, **kw)
    return {"kind": "zoom", "fractal": kind, "seed": seed, "params": {}, "view": [0.0, 0.0, part["home"], 0.0], "zoom": part["zoom"]}, data


def spec(seed, target=None, power=2, width=WIDTH):
    """-> (manifest part, map bytes) of one deep zoom. Same seed = same dive."""
    rng = np.random.default_rng([seed, 7])
    target = target or float(10 ** rng.uniform(-26.5, -25.0))
    c, o, size = find_target(seed, target, power=power)
    data = encode(raw_map(o, size, width=width, power=power))
    deep, wide = limits(size)
    meta = {"kind": "zoom", "seed": seed, "params": {}, "view": [0.0, 0.0, home_span(data, deep), 0.0],
            "zoom": {"r0": R0, "vmax": VMAX, "width": int(data.shape[1]), "rows": int(data.shape[0]), "deep": deep, "wide": wide,
                     "size": size, "period": len(o), "power": power, "centre": [str(c[0]), str(c[1])], "bits": B}}
    return meta, data
