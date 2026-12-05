"""
aircraft_detail - surface detail painted into the aircraft textures (no extra polygons):
panel lines, control-surface gaps, camouflage patterns laid out as polygons, and light wear.

Every function wraps a colour function f(P, N) -> colours (P: k x 3 game-coord points, N: the face normal),
as used by aircraft_kit.paint, and returns another. Distances are metres; d = metres back from the nose,
game z = d + Z0.
"""
import numpy as np


# ------------------------------------------------------------------ geometry helpers
def _interp_st(st, s):
    """Planform stations [(s, le_d, te_d)] -> (le, te) at span s (clamped)."""
    S = np.array(st, dtype=float)
    o = np.argsort(S[:, 0])
    S = S[o]
    return np.interp(s, S[:, 0], S[:, 1]), np.interp(s, S[:, 0], S[:, 2])


def inside(poly, a, b):
    """Even-odd point-in-polygon for points (a, b) against poly [(a, b), ...]."""
    P = np.asarray(poly, dtype=float)
    res = np.zeros(len(a), dtype=bool)
    n = len(P)
    for i in range(n):
        a1, b1 = P[i]
        a2, b2 = P[(i + 1) % n]
        crosses = ((b1 > b) != (b2 > b))
        with np.errstate(divide="ignore", invalid="ignore"):
            at = a1 + (b - b1) * (a2 - a1) / (b2 - b1)
        res ^= crosses & (a < at)
    return res


def _noise(P, scale, seed=0.0):
    """Smooth pseudo-noise in about [-1, 1] at roughly `scale` metres (layered sines; no state)."""
    x, y, z = P[:, 0] / scale + seed, P[:, 1] / scale, P[:, 2] / scale
    return (np.sin(x * 1.7 + z * 0.9 + 0.3) * np.sin(z * 1.3 - y * 0.7 + 1.1) +
            np.sin(x * 3.1 - z * 2.3 + y * 1.9 + 2.0) * 0.5 +
            np.sin(z * 4.7 + x * 0.6 + 4.1) * np.sin(y * 3.3 + x * 2.9) * 0.35) / 1.4


def _hash(P, cell):
    """A value in [0, 1) per `cell`-metre cell: speckle for chipped paint."""
    q = np.floor(P / cell)
    v = np.sin(q[:, 0] * 12.9898 + q[:, 1] * 78.233 + q[:, 2] * 37.719) * 43758.5453
    return v - np.floor(v)


# ------------------------------------------------------------------ camouflage by polygons
def pattern_fn(colfn, Z0, top_polys=(), side_polys=(), body_x=1.0, jitter=0.025, under=None):
    """Replaces the upper-surface colours with a laid-out pattern.
    top_polys: [(colour, [(x, d), ...])] in plan view (x right, d back from the nose), painted on faces that
    look up or out; side_polys: [(colour, [(d, y), ...])] in side view, painted on the fuselage (|x| < body_x)
    where its face looks sideways. Later polygons paint over earlier ones; anything outside them keeps the
    colour colfn gave. Points already in the underside colour (`under`) are left alone. Edges are roughened by
    `jitter` metres, like a sprayed edge."""
    under = None if under is None else np.array(under)
    def f(P, N):
        out = colfn(P, N)
        keep = np.ones(len(P), dtype=bool)
        if under is not None:
            keep = np.abs(out - under).sum(1) > 0.02
        if not keep.any():
            return out
        j = (_noise(P, 0.24, 3.0) * 0.8 + _noise(P, 0.06, 5.0) * 0.2) * jitter     # (a wavy, sprayed edge)
        x, y, d = P[:, 0] + j, P[:, 1] + j * 0.7, P[:, 2] - Z0 - j
        side = abs(N[0]) > abs(N[1]) * 1.1
        body = np.abs(P[:, 0]) < body_x
        if side_polys and side:
            for col, poly in side_polys:
                sel = keep & body & inside(poly, d, y)
                out[sel] = col
        if top_polys:
            use = keep & ~(body & side) if side_polys else keep
            for col, poly in top_polys:
                sel = use & inside(poly, x, d)
                out[sel] = col
        return out
    return f


# ------------------------------------------------------------------ panel lines and control surfaces
def lines_fn(colfn, Z0, surfaces=(), rings=(), longs=(), nac_rings=(), w=0.012, gap=0.02, dark=0.62, gap_dark=0.42):
    """Panel lines.
    surfaces: dicts for wings / tailplanes / fins:
      st [(s, le_d, te_d)], vertical (bool), x0 (fin), yfn (s -> surface y, horizontal), half (thickness half
      band), chord [u...] spanwise lines, ribs [s...] chordwise lines, cs [(s0, s1, u_hinge, 'top'|'bot'|None)]
      control surfaces (hinge line and end gaps), mirror (both sides, default True).
    rings: [d...] joints round the fuselage; longs: [(y, d0, d1)] lines along it;
    nac_rings: [(cx, d)] joints round a nacelle (|x - cx| < 0.75, away from the wing)."""
    def f(P, N):
        out = colfn(P, N)
        k = np.ones(len(P))
        x, y, z = P[:, 0], P[:, 1], P[:, 2]
        d = z - Z0
        on_surface = np.zeros(len(P), dtype=bool)
        for S in surfaces:
            if S.get("vertical"):
                s = y
                band = np.abs(x - S.get("x0", 0.0)) < S.get("half", 0.25)
            else:
                s = np.abs(x) if S.get("mirror", True) else x
                band = np.abs(y - S["yfn"](s)) < S.get("half", 0.3)
            st = S["st"]
            smin, smax = min(r[0] for r in st), max(r[0] for r in st)
            le, te = _interp_st(st, np.clip(s, smin, smax))
            c = np.maximum(te - le, 0.05)
            u = (d - le) / c
            here = band & (s >= smin - 0.01) & (s <= smax + 0.01) & (u > -0.03) & (u < 1.03)
            if not here.any():
                continue
            on_surface |= here
            for cl in S.get("chord", ()):
                ul, s0, s1 = cl if isinstance(cl, tuple) else (cl, -1e9, 1e9)
                k[here & (np.abs(u - ul) * c < w / 2) & (s >= s0) & (s <= s1)] *= dark
            for rl in S.get("ribs", ()):
                sl, u0, u1 = rl if isinstance(rl, tuple) else (rl, -1.0, 2.0)
                k[here & (np.abs(s - sl) < w / 2) & (u >= u0) & (u <= u1)] *= dark
            for (s0, s1, uh, face) in S.get("cs", ()):
                if face == "top" and N[1] < 0.2 and not S.get("vertical"):
                    continue
                if face == "bot" and N[1] > -0.2 and not S.get("vertical"):
                    continue
                span = here & (s >= s0) & (s <= s1)
                k[span & (np.abs(u - uh) * c < gap / 2)] *= gap_dark
                k[here & (u > uh) & ((np.abs(s - s0) < gap / 2) | (np.abs(s - s1) < gap / 2))] *= gap_dark
        body = ~on_surface
        for dl in rings:
            k[body & (np.abs(d - dl) < w / 2) & (np.abs(x) < 1.0)] *= dark
        for (yl, d0, d1) in longs:
            if abs(N[0]) > 0.3:
                k[body & (np.abs(y - yl) < w / 2) & (d > d0) & (d < d1) & (np.abs(x) < 1.0)] *= dark
        for (cx, dl) in nac_rings:
            k[body & (np.abs(x - cx) < 0.75) & (np.abs(d - dl) < w / 2)] *= dark
        return out * k[:, None]
    return f


# ------------------------------------------------------------------ wear
def wear_fn(colfn, Z0, walk=(), chip=(0.66, 0.67, 0.66), amount=1.0):
    """Light weathering: a mottle of slightly uneven paint, sun-faded upper surfaces, and chipped paint
    where crews walked (walk: [(x0, x1, d0, d1)] areas of the wing roots, upper faces only)."""
    chip = np.array(chip)
    def f(P, N):
        out = colfn(P, N)
        m = 1 + (_noise(P, 0.45, 1.0) * 0.035 + _noise(P, 0.07, 7.0) * 0.018) * amount
        if N[1] > 0.4:
            m = m * (1 + 0.035 * amount * N[1])
        out = out * m[:, None]
        if N[1] > 0.3:
            d = P[:, 2] - Z0
            ax = np.abs(P[:, 0])
            for (x0, x1, d0, d1) in walk:
                sel = (ax > x0) & (ax < x1) & (d > d0) & (d < d1)
                if sel.any():
                    h = _hash(P[sel] + _noise(P[sel], 0.05)[:, None] * 0.01, 0.018)
                    sp = h > 1 - 0.025 * amount
                    idx = np.nonzero(sel)[0][sp]
                    out[idx] = out[idx] * 0.55 + chip * 0.45
        return np.clip(out, 0, 1)
    return f
