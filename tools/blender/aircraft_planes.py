"""
aircraft_planes - the five aircraft for ArmoredRNG, built with aircraft_kit from real dimensions.
	import aircraft_planes as AP; AP.build("MiG3")
Every outline is traced from a scale three-view (stations in metres from the nose: Wikimedia Commons for the
MiG-3, Pe-3 and Beaufighter, the-blueprints.com for the Potez 631 and Ki-44), scaled to the published length and
span, then overlaid on the drawing again to check it (silhouette_dump + tools/blender/overlay.py).
Game coordinates: x right, y up, z back (nose toward -z), metres.
"""
import bpy
import aircraft_kit as K
import aircraft_detail as D
import numpy as np
from aircraft_kit import rgb
from math import radians, pi

SPEC = {}
DARKMETAL = rgb(34, 34, 32)


def radial(coll, centre, r, n=7, rows=2, name="Cyl"):
    """The front of a radial engine seen through the cowling: n cylinders per row, each a short finned barrel
    lying radially, the rows staggered by half a pitch and set 0.07 m apart, round a crankcase nose."""
    cx, cy, cz = centre
    parts = []
    for row in range(rows):
        off = (pi / n) * row
        z = cz + 0.07 * row
        for i in range(n):
            a = 2 * pi * i / n + off + pi / 2
            ca, sa = np.cos(a), np.sin(a)
            parts.append(K.cylinder(f"{name}{row}_{i}", coll, (cx + ca * r * 0.42, cy + sa * r * 0.42, z),
                                    (cx + ca * r * 0.9, cy + sa * r * 0.9, z), r * 0.13, 8))
    parts.append(K.cylinder(f"{name}Nose", coll, (cx, cy, cz - 0.1), (cx, cy, cz + 0.05), r * 0.36, 16))
    return K.join(parts, "Cylinders")


def side_x(st, d, y, cx=0.0):
    """How far out (x) a lofted body's skin is at station d (m from the nose) and height y: stations are
    (d, half-width, top, bottom[, squareness, pinch, belly squareness]) as given to K.loft."""
    S = [tuple(s) + (2.4,) * (5 - len(s)) if len(s) < 5 else tuple(s) for s in st]
    for a, b in zip(S[:-1], S[1:]):
        if a[0] <= d <= b[0]:
            u = (d - a[0]) / (b[0] - a[0])
            hw, tp, bt, e = [a[k] + (b[k] - a[k]) * u for k in (1, 2, 3, 4)]
            mid, h = (tp + bt) / 2, (tp - bt) / 2
            v = min(1.0, abs(y - mid) / h)
            return hw * max(0.0, 1 - v ** e) ** (1 / e)
    return 0.0


def soot(colfn, banks):
    """Exhaust staining: banks = [(centre x, side, y0, y1, z0, zf, z1)] - the skin on that side between y0 and
    y1 is darkened from the first stub (z0) to just past the last one (zf), then fades out by z1."""
    dark = np.array(rgb(30, 28, 26))
    def f(P, N):
        out = colfn(P, N)
        if abs(N[1]) > 0.8 or abs(N[0]) < 0.2:          # (only the sides, not the wing beside a nacelle)
            return out
        for (cx, side, y0, y1, z0, zf, z1) in banks:
            sel = (np.sign(P[:, 0] - cx) == side) & (np.abs(P[:, 0] - cx) > 0.12) & (np.abs(P[:, 0] - cx) < 0.9) \
                & (P[:, 1] > y0) & (P[:, 1] < y1) & (P[:, 2] > z0) & (P[:, 2] < z1)
            if sel.any():
                z = P[sel, 2]
                k = np.where(z < zf, 0.72, 0.72 * (1 - (z - zf) / (z1 - zf)) ** 1.3)
                k *= 1 - np.abs((P[sel, 1] - (y0 + y1) / 2) / ((y1 - y0) / 2)) ** 2.5
                out[sel] = out[sel] * (1 - k[:, None]) + dark * k[:, None]
        return out
    return f


# instrument layouts, as (x, y below the coaming) for each dial: the RAF's "basic six" blind-flying panel with
# the engine gauges either side for the twins; a central cluster with a column either side for the others
DIALS = {
    "raf_twin": [(x, y) for y in (0.08, 0.155) for x in (-0.075, 0.0, 0.075)] + [(x, y) for x in (-0.2, 0.2) for y in (0.08, 0.155)],
    "single": [(x, y) for y in (0.08, 0.155) for x in (-0.07, 0.0, 0.07)] + [(x, 0.11) for x in (-0.16, 0.16)],
    "twin": [(x, y) for y in (0.08, 0.155) for x in (-0.07, 0.0, 0.07)] + [(x, y) for x in (-0.19, 0.19) for y in (0.08, 0.155)],
}


def panel(coll, z, y_top, hw, k, layout="single"):
    """The pilot's instrument panel under its padded coaming, with the reflector sight on top, seen through the
    windscreen: z = the panel's station (game z), y_top = the coaming's top, hw = half the cockpit's width.
    Returns (panel parts, dial faces)."""
    w = hw * 1.7
    parts = [K.box(f"Pan{k}", coll, (0, y_top - 0.15, z), (w, 0.24, 0.025), rot_x=-14),
             K.box(f"Coam{k}", coll, (0, y_top - 0.02, z - 0.04), (w, 0.05, 0.14)),
             K.box(f"Sight{k}", coll, (0, y_top + 0.05, z - 0.02), (0.06, 0.09, 0.11)),
             K.box(f"SightG{k}", coll, (0, y_top + 0.12, z - 0.05), (0.075, 0.07, 0.006), rot_x=-35)]
    t = np.tan(np.radians(14))
    dials = []
    for i, (x, yb) in enumerate(DIALS[layout]):
        if abs(x) + 0.03 > w / 2:
            continue
        y = y_top - 0.03 - yb
        zf = z + 0.013 - (y - (y_top - 0.15)) * t          # (on the panel's face, which leans back 14 degrees)
        dials.append(K.cylinder(f"Dial{k}_{i}", coll, (x, y, zf), (x, y, zf + 0.006), 0.028, 10))
    return parts, dials


def common_bits(coll, props, faces=(), exh=(), guns=(), exh_col=rgb(70, 54, 44), masts=(), mast_col=None, radials=(),
                panels=()):
    """props: [(hub, dia, spinner r, spinner len, blades, blade colour, spinner colour[, opts])]
    opts: root_c / tip_c (blade chords, m) and tip (a colour painted on the outer 12% of each blade).
    exh: exhaust stubs [(base, direction, length, width, height[, flare])]. panels: [(z, coaming top y, half-width)]."""
    for i, pr in enumerate(props, 1):
        hub, dia, sr, sl, nb, bc, sc = pr[:7]
        o = pr[7] if len(pr) > 7 else {}
        b = K.blades(f"Prop{i}", coll, hub, dia, nb, o.get("root_c", 0.22), o.get("tip_c", 0.14))
        if o.get("tip"):
            hx, hy, R, tc, bcol = hub[0], hub[1], dia / 2, np.array(o["tip"]), np.array(bc)
            def bfn(P, N, hx=hx, hy=hy, R=R, tc=tc, bcol=bcol):
                r = np.sqrt((P[:, 0] - hx) ** 2 + (P[:, 1] - hy) ** 2)
                out = np.tile(bcol, (len(P), 1)).astype(float)
                out[r > R * 0.88] = tc
                return out
            K.paint(b, bfn, 128, f"{coll.name}_Prop{i}")
        else:
            K.flat_material(b, bc, f"BladeMat{i}_{coll.name}", 0.5)
        K.set_origin(b, hub)
        s = K.spinner(f"Spinner{i}", coll, hub, sr, sl, point=o.get("point", 0.0))
        K.set_origin(s, hub)
        K.flat_material(s, sc, f"SpinMat{i}_{coll.name}", 0.45)
    fs = [K.cylinder(f"EF{i}", coll, (c[0], c[1], c[2] - 0.03), (c[0], c[1], c[2] + 0.06), r, 32) for i, (c, r) in enumerate(faces)]
    if fs:
        f = K.join(fs, "EngineFace")
        K.flat_material(f, DARKMETAL, f"FaceMat_{coll.name}", 0.55, metal=0.4)
    cy_ = [radial(coll, c, r, n, rows, f"Cyl{i}_") for i, (c, r, n, rows) in enumerate(radials)]
    if cy_:
        cyl = K.join(cy_, "Cylinders")
        K.flat_material(cyl, rgb(78, 78, 74), f"CylMat_{coll.name}", 0.5, metal=0.5)
    ex, bores = [], []
    for i, e in enumerate(exh):
        st_, bo = K.stack(f"Exh{i}", coll, e[0], e[1], e[2], e[3], e[4], 10, e[5] if len(e) > 5 else 1.25)
        ex.append(st_); bores.append(bo)
    if ex:
        e = K.join(ex, "Exhaust")
        K.flat_material(e, exh_col, f"ExhMat_{coll.name}", 0.75, metal=0.4)
        b = K.join(bores, "ExhaustBore")
        K.flat_material(b, rgb(16, 14, 12), f"BoreMat_{coll.name}", 0.9)
    pp, dd = [], []
    for k, pnl in enumerate(panels):
        a, b = panel(coll, pnl[0], pnl[1], pnl[2], k, pnl[3] if len(pnl) > 3 else "single")
        pp += a; dd += b
    if pp:
        pn = K.join(pp, "Panel")
        K.flat_material(pn, rgb(36, 36, 34), f"PanelMat_{coll.name}", 0.7)
    if dd:
        dl = K.join(dd, "Dials")
        K.flat_material(dl, rgb(96, 98, 94), f"DialMat_{coll.name}", 0.4)
    # radio masts: a tapered post (base, top)
    ms = []
    for i, (a, b) in enumerate(masts):
        mid = tuple(a[k] + (b[k] - a[k]) * 0.5 for k in range(3))
        ms.append(K.cylinder(f"MastA{i}", coll, a, mid, 0.03, 8))
        ms.append(K.cylinder(f"MastB{i}", coll, mid, b, 0.018, 8))
    if ms:
        m = K.join(ms, "Mast")
        K.flat_material(m, mast_col or rgb(40, 40, 38), f"MastMat_{coll.name}", 0.6)
    gs = [K.cylinder(f"Gun{i}", coll, a, b, r, 8) for i, (a, b, r) in enumerate(guns)]
    if gs:
        g = K.join(gs, "Guns")
        K.flat_material(g, rgb(52, 52, 50), f"GunMat_{coll.name}", 0.45, metal=0.6)


def glass(coll, z0, z1, sill, prof, frames_at, cx=0.0, frame_col=None, name="Glass"):
    g, rows, verts = K.canopy(name, coll, z0, z1, sill, prof, 16, cx)
    K.flat_material(g, rgb(120, 150, 170), f"GlassMat_{coll.name}", 0.05, alpha=0.35)
    fr = []
    for r in frames_at:
        pts = [(verts[vi].x, verts[vi].z + 0.012, -verts[vi].y) for vi in rows[r]]
        fr.append(K.tube(f"F{r}", coll, pts, 0.022, 6))
    for side in (0, -1):
        pts = [(verts[row[side]].x, verts[row[side]].z, -verts[row[side]].y) for row in rows]
        fr.append(K.tube(f"S{side}", coll, pts, 0.025, 6))
    f = K.join(fr, name + "Frames")
    K.flat_material(f, frame_col or rgb(40, 44, 36), f"FrameMat_{name}_{coll.name}", 0.6)
    return g, f


def cockpit(coll, Z0, st, rows, cols, frame_col, name="Glass", n=6, sq=0.6, col_span=None, r=0.014):
    """A framed canopy from stations (d, sill, height, half_width), d in metres from the nose."""
    g, f = K.hood(name, coll, [(d + Z0, sl, h, w) for (d, sl, h, w) in st], n, sq, 0.0, rows, cols, col_span, r)
    K.flat_material(g, rgb(150, 176, 190), f"GlassMat_{coll.name}", 0.05, alpha=0.22)
    if f:
        K.flat_material(f, frame_col, f"FrameMat_{name}_{coll.name}", 0.6)
    # the opening under it, painted in the interior colour (with the glass part-transparent in game)
    d0, d1 = st[0][0], st[-1][0]
    return (d0 + Z0, d1 + Z0, max(x[3] for x in st) * 0.92, min(x[1] for x in st) - 0.3)


def regions(coll, body, lwing, rwing, tail, colfn, sizes=(2048, 1024, 1024, 1024), pits=None, inner=rgb(70, 74, 64)):
    """colfn: (body colour fn, wings-and-tail colour fn) - the body's underside line only applies to the body.
    pits: cockpit openings (from cockpit()) painted in the interior colour."""
    cb, cw = colfn if isinstance(colfn, tuple) else (colfn, colfn)
    if pits:
        cb = K.pit_fn(cb, pits, inner)
    out = []
    for parts, name, sz in zip((body, lwing, rwing, tail), ("Body", "LWing", "RWing", "Tail"), sizes):
        ob = K.join(parts, name)
        if ob:
            K.paint(ob, cb if name == "Body" else cw, sz, f"{coll.name}_{name}")
        out.append(ob)
    return out


def camo_pair(top, under, marks_or_fn, scale, line, body_x=0.9, nac=()):
    extra = marks_or_fn if callable(marks_or_fn) else marks_fn(marks_or_fn)
    return (K.camo_fn(top, under, extra=extra, scale=scale, line=line, body_x=body_x, nac=nac),
            K.camo_fn(top, under, extra=extra, scale=scale, nac=nac))


def skin(Z0, base, under, marks, line, body_x=0.9, nac=(), top=(), side=(), lines=None, walk=(), jitter=0.03):
    """The paint, in order: the base colour over the underside colour (fuselage to a line, nacelles to theirs),
    the camouflage pattern laid out as polygons (top: plan view (x, d); side: side view (d, y)), the markings,
    panel lines and control-surface gaps, then light wear. Returns (fuselage fn, wings-and-tail fn)."""
    def mk(line_, walk_):
        f = K.camo_fn([(base, 0)], under, extra=None, scale=1.0, line=line_, body_x=body_x, nac=nac)
        if top or side:
            f = D.pattern_fn(f, Z0, top, side, body_x=body_x, jitter=jitter, under=under)
        f = with_marks(f, marks)
        if lines:
            f = D.lines_fn(f, Z0, **lines)
        return D.wear_fn(f, Z0, walk_)
    return mk(line, ()), mk(None, walk)          # (the walkway scuffs are on the wing roots only)


def with_marks(f, marks):
    def g(P, N):
        out = f(P, N)
        if callable(marks):
            marks(P, N, out)
        elif marks:
            K.marking_colours(P, N, marks, out)
        return out
    return g


def flat_y(y0, s_break=0.0, dih=0.0):
    t = float(np.tan(np.radians(dih)))
    return lambda s: y0 + np.maximum(0.0, np.asarray(s) - s_break) * t


def marks_fn(marks):
    return lambda P, N, o: K.marking_colours(P, N, marks, o)


# ---------------------------------------------------------------------------------------- measured layout
# Each aircraft below is traced from a scale three-view: every station is (d, ...) with d = metres back from the
# nose (spinner tip), converted to game z by the plane's Z0. Heights are from the thrust line (singles) or the
# nose (twins), half-spans s from the centreline. Sources are listed on each plane.
def _fus(Z0, st):
    return [(d + Z0,) + tuple(r) for (d, *r) in st]


def _pf(Z0, st):
    return [(s, le + Z0, te + Z0) for (s, le, te) in st]


# ======================================================================================== MiG-3
# Wikimedia Commons "Mikoyan-Gurevich MiG-3 3-view.svg" (length 8.25 m, span 10.20 m).
def mig3():
    c = K.fresh_collection("MiG3")
    Z0 = -4.2
    G, BL, U = rgb(74, 90, 50), rgb(36, 38, 32), rgb(132, 162, 178)
    star = rgb(198, 30, 28)
    marks = []
    for s in (-1, 1):
        marks.append(dict(kind="star", c=(s * 0.3, 0.04, 6.2 + Z0), n=(s, 0, 0), r=0.34, col=star))
        marks.append(dict(kind="star", c=(s * 0.04, 0.9, 7.68 + Z0), n=(s, 0, 0), r=0.24, col=star, depth=0.12))
        marks.append(dict(kind="star", c=(s * 3.7, -0.3, 3.2 + Z0), n=(0, -1, 0), up=(0, 0, -1), r=0.42, col=star))
    col = camo_pair([(G, 0), (BL, 0.45)], U, marks, 1.05, -0.25)
    st = [(0.5, 0.27, 0.27, -0.26, 2.0), (0.62, 0.33, 0.33, -0.31, 2.0), (1.0, 0.42, 0.45, -0.42, 2.1),
          (1.5, 0.47, 0.50, -0.50, 2.2), (2.0, 0.50, 0.52, -0.55, 2.3), (2.7, 0.52, 0.53, -0.60), (3.4, 0.52, 0.55, -0.63),
          (4.0, 0.50, 0.57, -0.65), (4.5, 0.47, 0.62, -0.64), (4.9, 0.43, 0.70, -0.62), (5.5, 0.35, 0.62, -0.6),
          (6.0, 0.28, 0.55, -0.54), (6.5, 0.21, 0.48, -0.47), (7.0, 0.15, 0.41, -0.39), (7.5, 0.10, 0.33, -0.3),
          (8.0, 0.06, 0.22, -0.13)]
    fus = K.loft("Fus", _fus(Z0, st), c, 32, back=(0, 0.04, 8.25 + Z0))
    rad = K.loft("Rad", _fus(Z0, [(3.1, 0.12, -0.58, -0.66, 3), (3.35, 0.32, -0.58, -0.9, 3), (4.0, 0.36, -0.58, -0.95, 3),
                                  (4.4, 0.32, -0.58, -0.9, 3), (4.85, 0.12, -0.55, -0.66, 3)]), c, 20, k=2)
    cen = [(0.45, 2.2, 5.0), (0.6, 2.22, 4.72), (0.8, 2.25, 4.55), (1.0, 2.27, 4.47), (1.5, 2.33, 4.33)]
    out = [(1.5, 2.33, 4.33), (2.5, 2.45, 4.2), (3.5, 2.6, 3.97), (4.5, 2.78, 3.72), (4.85, 2.9, 3.55), (5.02, 3.04, 3.36), (5.1, 3.18, 3.2)]
    yb = -0.45
    lw, rw = [], []
    for sd, L in ((-1, lw), (1, rw)):
        L.append(K.planform(f"Wc{sd}", c, _pf(Z0, cen), yb, sd, 0, (0.15, 0.145)))
        L.append(K.planform(f"Wo{sd}", c, _pf(Z0, out), yb, sd, 6, (0.145, 0.09)))
    tp = [(0.2, 6.3, 7.95), (0.55, 6.42, 7.9), (1.0, 6.75, 7.88), (1.4, 7.0, 7.85), (1.62, 7.12, 7.78), (1.75, 7.22, 7.65), (1.81, 7.33, 7.47)]
    fin = [(0.2, 6.6, 8.24), (0.45, 6.82, 8.22), (0.75, 7.0, 8.22), (1.0, 7.13, 8.21), (1.1, 7.2, 8.19), (1.25, 7.3, 8.12),
           (1.35, 7.4, 8.03), (1.43, 7.52, 7.88), (1.47, 7.64, 7.74)]
    tl = [K.planform(f"Tp{sd}", c, _pf(Z0, tp), 0.05, sd, 0, (0.1, 0.08), camber=0) for sd in (-1, 1)]
    tl.append(K.planform("Fin", c, _pf(Z0, fin), vertical=True, t=(0.1, 0.08)))
    # windscreen with a flat armoured front panel, the sliding hood (two hoops) and the fixed glazing behind it
    pit = cockpit(c, Z0, [(3.75, 0.55, 0.02, 0.3), (3.97, 0.55, 0.2, 0.33), (4.25, 0.55, 0.215, 0.335), (4.6, 0.55, 0.21, 0.33),
                          (4.9, 0.56, 0.14, 0.27)], [1, 2, 3, 4], [2, 4], G, col_span=(0, 1))
    # the synchronised guns above the engine (a 12.7 mm BS between two 7.62 mm ShKAS) lie in open troughs let into
    # the top of the cowling, their barrels showing along the trough from the muzzle back
    def cowl_top(d, x):
        S = [(s[0], s[1], s[2], s[3], s[4] if len(s) > 4 else 2.4) for s in st]
        for a, b in zip(S[:-1], S[1:]):
            if a[0] <= d <= b[0]:
                u = (d - a[0]) / (b[0] - a[0])
                hw, tp, bt, e = [a[k] + (b[k] - a[k]) * u for k in (1, 2, 3, 4)]
                mid, h = (tp + bt) / 2, (tp - bt) / 2
                return mid + h * max(0.0, 1 - (abs(x) / hw) ** e) ** (1 / e)
        return st[-1][2]
    guns = [(-0.1, 0.017, 0.035), (0.0, 0.024, 0.045), (0.1, 0.017, 0.035)]     # (x, barrel radius, trough half-width)
    G0, G1 = 0.9, 1.75
    def troughs(colfn):
        dark = np.array(rgb(16, 17, 15))
        def f(P, N):
            out = colfn(P, N)
            d = P[:, 2] - Z0
            for (gx, r, tw) in guns:
                sel = (np.abs(P[:, 0] - gx) < tw) & (d > G0) & (d < G1) & (P[:, 1] > 0.25)
                out[sel] = dark
            return out
        return f
    # 1941 factory scheme: AMT-4 green with large soft-edged AMT-6 black patches over the upper surfaces
    # (laid out in the style of the period photos and profiles; patterns varied aircraft to aircraft)
    top = [(BL, [(-0.5, 0.9), (0.5, 1.35), (0.52, 2.45), (-0.1, 2.15), (-0.52, 1.8)]),
           (BL, [(-0.35, 4.3), (-1.6, 3.4), (-2.7, 3.55), (-2.5, 4.6), (-1.1, 5.2), (-0.35, 5.15)]),
           (BL, [(-3.2, 3.15), (-4.3, 3.25), (-5.3, 3.55), (-5.3, 4.35), (-4.1, 4.15), (-3.4, 3.9)]),
           (BL, [(0.9, 3.0), (2.2, 3.15), (3.4, 3.55), (3.65, 4.5), (2.6, 4.65), (1.4, 4.15), (0.85, 3.6)]),
           (BL, [(4.3, 3.9), (5.3, 3.35), (5.3, 4.05), (4.6, 4.25)]),
           (BL, [(-0.5, 5.6), (0.5, 6.2), (0.55, 7.1), (-0.45, 6.75)]),
           (BL, [(-0.3, 7.35), (-1.9, 7.3), (-1.9, 7.95), (-0.3, 8.1)]),
           (BL, [(0.3, 7.7), (1.2, 7.55), (1.9, 7.6), (1.9, 7.95), (0.3, 8.1)])]
    side = [(BL, [(0.9, 0.55), (1.65, 0.55), (2.35, 0.0), (2.05, -0.32), (1.3, -0.1), (0.9, 0.22)]),
            (BL, [(3.0, 0.75), (3.85, 0.75), (4.65, 0.1), (4.25, -0.32), (3.3, 0.0)]),
            (BL, [(5.35, 0.7), (6.4, 0.62), (7.05, 0.0), (6.65, -0.28), (5.8, 0.08), (5.2, 0.38)]),
            (BL, [(7.15, 1.6), (8.35, 1.6), (8.35, 0.9), (7.6, 0.68), (7.15, 1.0)])]
    lines = dict(surfaces=[
        dict(st=cen + out, yfn=flat_y(yb, 1.5, 6), chord=[(0.14, 0.45, 5.1), (0.42, 0.45, 1.5), (0.1, 3.05, 4.65)],
             ribs=[1.5, (2.9, -0.1, 0.74)], cs=[(2.9, 4.95, 0.74, None), (0.45, 2.9, 0.78, "bot")]),
        dict(st=tp, yfn=flat_y(0.05), half=0.12, cs=[(0.2, 1.81, 0.6, None)]),
        dict(st=fin, vertical=True, x0=0.0, half=0.12, cs=[(0.2, 1.47, 0.55, None)])],
        rings=[0.62, 1.05, 1.75, 2.45, 3.1, 3.75, 4.95, 6.2, 7.3], longs=[(0.12, 0.62, 3.1), (-0.35, 0.62, 3.1), (0.2, 4.95, 7.6)])
    col = skin(Z0, G, U, marks, -0.25, top=top, side=side, lines=lines, walk=[(0.35, 1.0, 3.7, 4.5)], jitter=0.045)
    EX = [(1.22 + k * 0.2, 0.3) for k in range(6)]          # (d, y): the AM-35A's six stubs a side
    exh = [((s * (side_x(st, d, y) - 0.02), y, d + Z0), (s * 0.38, -0.1, 1.0), 0.13, 0.05, 0.085) for s in (-1, 1) for (d, y) in EX]
    banks = [(0, s, 0.18, 0.42, 1.25 + Z0, 2.5 + Z0, 3.6 + Z0) for s in (-1, 1)]
    regions(c, [fus, rad], lw, rw, tl, (soot(troughs(col[0]), banks), col[1]), pits=[pit], inner=rgb(96, 102, 94))
    K.crew("Crew", c, [(0, 0.64, 4.38 + Z0, -1)], suit=rgb(70, 62, 46), plate=rgb(60, 64, 58))
    common_bits(c, [((0, 0, 0.5 + Z0), 3.0, 0.27, 0.5, 3, rgb(30, 30, 30), G, dict(point=0.75, root_c=0.24, tip_c=0.17))],
                exh=exh, panels=[(4.02 + Z0, 0.58, 0.27)],
                guns=[((gx, cowl_top(G0, gx) - 0.004, G0 - 0.07 + Z0), (gx, cowl_top(G1 - 0.2, gx) - 0.004, G1 - 0.2 + Z0), r)
                      for (gx, r, tw) in guns],
                masts=[((0, 0.52, 3.15 + Z0), (0, 1.25, 3.25 + Z0))], mast_col=G)
    return c


# ======================================================================================== Pe-3
# Wikimedia Commons "Petljakov Pe-3 draw.gif" (length 12.66 m, span 17.16 m), then checked against War Thunder's
# Pe-2-110 on Sketchfab (the Pe-3 is the Pe-2 airframe): it set the wing trailing edge, the tail and the fins (2.5 m out).
def pe3():
    c = K.fresh_collection("Pe3")
    Z0 = -6.3
    G, BL, U = rgb(74, 90, 50), rgb(36, 38, 32), rgb(132, 162, 178)
    star = rgb(198, 30, 28)
    TPD = 7.0
    tip_y = 0.05 + 2.45 * 0.1228          # the tailplane tip, where the fins stand
    marks = []
    for s in (-1, 1):
        marks.append(dict(kind="star", c=(s * 0.42, 0.06, 9.15 + Z0), n=(s, 0, 0), r=0.4, col=star))
        marks.append(dict(kind="star", c=(s * 2.5, tip_y + 0.3, 11.27 + Z0), n=(s, 0, 0), r=0.3, col=star, depth=0.1))
        marks.append(dict(kind="star", c=(s * 6.2, 0.0, 4.6 + Z0), n=(0, -1, 0), up=(0, 0, -1), r=0.55, col=star))
    col = camo_pair([(G, 0), (BL, 0.5)], U, marks, 1.5, -0.3)
    st = [(0.15, 0.15, 0.13, -0.14, 2.0), (0.4, 0.3, 0.27, -0.3, 2.0), (0.8, 0.43, 0.42, -0.44, 2.1), (1.2, 0.5, 0.52, -0.52, 2.2),
          (1.6, 0.54, 0.58, -0.56, 2.3), (2.2, 0.58, 0.62, -0.58), (3.0, 0.62, 0.68, -0.62), (4.0, 0.63, 0.71, -0.64),
          (5.0, 0.63, 0.69, -0.62), (6.0, 0.60, 0.66, -0.56), (7.0, 0.55, 0.60, -0.50), (8.0, 0.48, 0.55, -0.43),
          (9.0, 0.42, 0.48, -0.36), (10.0, 0.33, 0.38, -0.27), (11.0, 0.22, 0.28, -0.16), (12.0, 0.10, 0.16, -0.06)]
    fus = K.loft("Fus", _fus(Z0, st), c, 32, front=(0, 0.0, 0.0 + Z0), back=(0, 0.04, 12.66 + Z0))
    cen = [(0.6, 3.15, 6.75), (1.0, 3.16, 6.6), (1.5, 3.18, 6.45), (2.3, 3.2, 6.32), (3.2, 3.28, 6.2)]
    out = [(3.2, 3.28, 6.2), (4.0, 3.45, 6.07), (5.0, 3.62, 5.88), (6.0, 3.78, 5.72), (7.0, 3.97, 5.55), (7.8, 4.12, 5.38),
           (8.2, 4.23, 5.26), (8.45, 4.33, 5.08), (8.58, 4.5, 4.85)]
    yb = -0.05
    NAC = [(1.38, 0.34, 0.06, -0.5, 2.0), (1.7, 0.47, 0.11, -0.74, 2.1), (2.2, 0.55, 0.1, -1.0, 2.2), (3.0, 0.58, 0.06, -1.12, 2.4),
           (4.0, 0.55, 0.0, -1.12, 2.6), (4.8, 0.5, -0.06, -1.0, 2.6), (5.6, 0.38, -0.12, -0.86, 2.4), (6.3, 0.18, -0.2, -0.55, 2.2)]
    lw, rw = [], []
    for sd, L in ((-1, lw), (1, rw)):
        L.append(K.planform(f"Wc{sd}", c, _pf(Z0, cen), yb, sd, 0, (0.16, 0.15)))
        L.append(K.planform(f"Wo{sd}", c, _pf(Z0, out), yb, sd, 5, (0.15, 0.1)))
        cx = sd * 2.3
        L.append(K.loft(f"Nac{sd}", _fus(Z0, NAC), c, 28, back=(cx, -0.34, 6.75 + Z0), cx=cx))
    tp = [(0.25, 10.2, 12.15), (1.0, 10.3, 12.15), (1.5, 10.45, 12.09), (2.0, 10.5, 12.02), (2.5, 10.6, 11.97)]
    tl = []
    for sd in (-1, 1):
        tl.append(K.planform(f"Tp{sd}", c, _pf(Z0, tp), 0.05, sd, TPD, (0.1, 0.09), camber=0))
        tl.append(K.oval_fin(f"Fin{sd}", c, sd * 2.5, tip_y, 11.27 + Z0, 1.45 - tip_y, tip_y + 0.2, 1.62, 0.08))
    pit = cockpit(c, Z0, [(1.45, 0.56, 0.02, 0.4), (1.75, 0.56, 0.36, 0.44), (2.1, 0.56, 0.45, 0.45), (2.45, 0.56, 0.46, 0.45),
                          (2.8, 0.56, 0.46, 0.45), (3.05, 0.56, 0.44, 0.44), (3.3, 0.56, 0.16, 0.42)], [1, 2, 3, 4, 5, 6], [2, 3, 4], G, n=8, sq=0.55)
    tur = cockpit(c, Z0, [(3.3, 0.68, 0.02, 0.3), (3.5, 0.68, 0.17, 0.32), (3.85, 0.68, 0.04, 0.26)], [1], [4], G, name="Turret", n=8)
    top = [(BL, [(-0.6, 3.5), (0.6, 4.3), (0.6, 5.6), (-0.6, 5.0)]),
           (BL, [(-0.5, 7.4), (0.5, 8.2), (0.45, 9.5), (-0.4, 9.0)]),
           (BL, [(-0.6, 5.4), (-2.0, 4.0), (-3.5, 4.0), (-3.7, 5.2), (-2.2, 6.3), (-0.6, 6.5)]),
           (BL, [(-5.0, 3.6), (-6.6, 3.8), (-8.7, 4.4), (-8.7, 5.1), (-6.8, 5.4), (-5.2, 4.9)]),
           (BL, [(1.0, 3.4), (2.8, 3.3), (4.6, 3.8), (5.6, 4.6), (5.2, 5.8), (3.8, 5.6), (2.0, 4.8)]),
           (BL, [(7.0, 4.0), (8.7, 4.3), (8.7, 5.0), (7.4, 5.2)]),
           (BL, [(-0.3, 10.1), (-2.7, 10.3), (-2.7, 11.5), (-0.3, 12.1)])]
    side = [(BL, [(3.9, 0.75), (5.4, 0.75), (6.2, 0.2), (5.6, -0.25), (4.6, 0.1)]),
            (BL, [(7.6, 0.6), (8.8, 0.55), (9.4, 0.0), (8.8, -0.25), (8.0, 0.1)]),
            (BL, [(10.6, 0.4), (11.6, 0.35), (12.5, 0.0), (11.4, -0.1)])]
    lines = dict(surfaces=[
        dict(st=cen + out, yfn=flat_y(yb, 3.2, 5), chord=[(0.15, 0.6, 8.6), (0.45, 0.6, 3.2)], ribs=[3.2, (5.2, -0.1, 0.72), 7.0],
             cs=[(5.2, 8.45, 0.72, None), (0.6, 5.2, 0.76, None)]),
        dict(st=tp, yfn=flat_y(0.05, 0.25, TPD), half=0.12, cs=[(0.25, 2.45, 0.6, None)])],
        rings=[0.8, 1.45, 3.3, 4.4, 5.5, 6.6, 7.7, 8.8, 9.9, 11.0], longs=[(0.0, 3.3, 11.5)],
        nac_rings=[(s * 2.3, dd) for s in (-1, 1) for dd in (1.7, 2.4, 3.2)])
    col = skin(Z0, G, U, marks, -0.3, top=top, side=side, lines=lines, walk=[(0.5, 1.1, 4.2, 5.3)], jitter=0.05)
    exh = [((s * 2.3 + d * (side_x(NAC, dd, -0.08) - 0.02), -0.08, dd + Z0), (d * 0.4, -0.1, 1.0), 0.12, 0.05, 0.08)
           for s in (-1, 1) for d in (-1, 1) for dd in [1.9 + k * 0.19 for k in range(6)]]
    banks = [(s * 2.3, d, -0.2, 0.04, 1.92 + Z0, 3.0 + Z0, 4.4 + Z0) for s in (-1, 1) for d in (-1, 1)]
    regions(c, [fus], lw, rw, tl, (col[0], soot(col[1], banks)), pits=[pit], inner=rgb(96, 102, 94))
    K.crew("Crew", c, [(0, 0.88, 2.05 + Z0, -1), (0.12, 0.86, 2.95 + Z0, 1)], suit=rgb(70, 62, 46))
    common_bits(c, [((s * 2.3, -0.22, 1.35 + Z0), 3.0, 0.2, 0.4, 3, rgb(30, 30, 30), G, dict(root_c=0.26, tip_c=0.2)) for s in (-1, 1)],
                exh=exh, panels=[(1.62 + Z0, 0.62, 0.3, "twin")],
                guns=[((x, y, 0.55 + Z0), (x, y, 0.1 + Z0), r) for (x, y, r) in ((-0.1, 0.02, 0.035), (0.1, 0.02, 0.035), (0, -0.1, 0.025))],
                masts=[((0, 0.98, 2.95 + Z0), (0, 1.5, 3.0 + Z0))], mast_col=G)
    return c


# ======================================================================================== Beaufighter Mk IC
# Wikimedia Commons "Bristol Beaufighter.svg" (Mk I(F) side, TF X plan and front: length 12.70 m, span 17.63 m,
# engines 2.72 m out), then checked against War Thunder's Beaufighter Mk X on Sketchfab, whose three views agree
# with each other: it set the nose (0.78 m behind the spinners), the rear fuselage line, the fin height and the
# 8 degree outer-wing dihedral. The Mk IC keeps its flat tailplane.
def beaufighter():
    c = K.fresh_collection("Beaufighter")
    Z0 = -6.35
    DE, MS, AZ = rgb(104, 80, 54), rgb(182, 150, 98), rgb(110, 150, 190)
    BLU, RED, WHT, YEL = rgb(34, 52, 112), rgb(172, 32, 34), rgb(232, 232, 226), rgb(222, 184, 40)
    OD = 8.0
    yb = -0.15
    def wy(s):          # the wing's height at span s (outer panels rise from s = 3.7)
        return yb + max(0.0, s - 3.7) * 0.1405
    marks = []
    for s in (-1, 1):
        marks.append(dict(kind="roundel", c=(s * 6.4, wy(6.4) + 0.3, 3.75 + Z0), n=(0, 1, 0), rings=[(0.8, BLU), (0.32, RED)]))
        marks.append(dict(kind="roundel", c=(s * 6.4, wy(6.4) - 0.3, 3.75 + Z0), n=(0, -1, 0), rings=[(0.68, BLU), (0.41, WHT), (0.14, RED)]))
        marks.append(dict(kind="roundel", c=(s * 0.58, 0.2, 8.0 + Z0), n=(s, 0, 0), rings=[(0.55, YEL), (0.47, BLU), (0.28, WHT), (0.1, RED)], face=0.1))
        marks.append(dict(kind="stripes", c=(s * 0.05, 1.35, 11.1 + Z0), n=(s, 0, 0), up=(0, 1, 0), w=0.2, b0=-0.3,
                          h=0.65, cols=[RED, WHT, BLU], depth=0.12))
    col = camo_pair([(MS, 0), (DE, 0.2)], AZ, marks, 1.6, -0.18, 1.0, nac=[(s * 2.72, 0.78, -0.3) for s in (-1, 1)])
    # fuselage: War Thunder's Beaufighter (Sketchfab) side, plan and front views, which agree with each other; the
    # nose reaches 0.78 m behind the spinners (hidden behind the engines in a side view, so not on the side drawing)
    # (d, half-width, top, bottom, squareness, pinch, belly squareness): the upper fuselage narrows to about
    # 0.42 m either side of the cockpit and the spine (War Thunder front view), the belly over the cannon bay is
    # flat-sided, and the top dips under the pilot's hood so the hood stands proud of it
    st = [(0.85, 0.25, 0.42, -0.12, 2.0, 0.2, 2.2), (1.0, 0.39, 0.54, -0.34, 2.1, 0.25, 2.6), (1.25, 0.48, 0.65, -0.5, 2.2, 0.3, 3.0),
          (1.5, 0.56, 0.75, -0.6, 2.3, 0.34, 3.2), (2.0, 0.64, 0.9, -0.68, 2.4, 0.4, 3.4), (2.6, 0.68, 1.06, -0.75, 2.6, 0.43, 3.6),
          (3.3, 0.70, 1.2, -0.8, 2.8, 0.43, 3.6), (4.0, 0.71, 1.28, -0.8, 2.8, 0.43, 3.6), (5.0, 0.72, 1.25, -0.78, 2.8, 0.43, 3.4),
          (6.0, 0.72, 1.21, -0.74, 2.7, 0.42, 3.2), (7.0, 0.67, 1.16, -0.69, 2.6, 0.4, 3.0), (8.0, 0.58, 0.98, -0.63, 2.5, 0.36, 2.8),
          (9.0, 0.50, 0.86, -0.56, 2.4, 0.32, 2.6), (10.0, 0.37, 0.74, -0.47, 2.3, 0.28, 2.4), (11.0, 0.22, 0.6, -0.32, 2.2, 0.22, 2.2),
          (11.8, 0.12, 0.45, -0.2, 2.1, 0.15, 2.1)]
    fus = K.loft("Fus", _fus(Z0, st), c, 32, front=(0, 0.16, 0.76 + Z0), back=(0, 0.15, 12.25 + Z0))
    cen = [(0.7, 2.12, 6.1), (0.85, 2.12, 5.95), (1.0, 2.12, 5.75), (1.5, 2.12, 5.6), (2.3, 2.13, 5.48), (3.7, 2.17, 5.33)]
    out = [(3.7, 2.17, 5.33), (4.5, 2.27, 5.18), (5.5, 2.37, 5.0), (6.5, 2.48, 4.83), (7.5, 2.6, 4.66), (8.2, 2.69, 4.52),
           (8.5, 2.75, 4.42), (8.68, 2.88, 4.25), (8.77, 3.02, 4.08), (8.815, 3.25, 3.85)]
    lw, rw = [], []
    for sd, L in ((-1, lw), (1, rw)):
        L.append(K.planform(f"Wc{sd}", c, _pf(Z0, cen), yb, sd, 0, (0.16, 0.15)))
        L.append(K.planform(f"Wo{sd}", c, _pf(Z0, out), yb, sd, OD, (0.15, 0.1)))
        cx = sd * 2.72
        # the Hercules cowling (a cylinder 1.4 m across, its lip rolled in), the nacelle keeping its width back to
        # the wing, its belly over the undercarriage bay tapering up into the wing's underside by the trailing edge
        L.append(K.loft(f"Nac{sd}", _fus(Z0, [(0.6, 0.6, 0.6, -0.6, 2.0), (0.68, 0.67, 0.67, -0.68, 2.0), (0.8, 0.7, 0.7, -0.72, 2.0),
                                              (1.65, 0.71, 0.71, -0.75, 2.0), (1.8, 0.69, 0.68, -0.78, 2.1), (2.4, 0.64, 0.6, -0.9, 2.4),
                                              (3.2, 0.58, 0.48, -0.96, 2.6), (3.9, 0.5, 0.36, -0.9, 2.7), (4.6, 0.4, 0.22, -0.66, 2.6),
                                              (5.3, 0.26, 0.1, -0.4, 2.4)]),
                        c, 32, back=(cx, -0.16, 5.7 + Z0), cx=cx))
        # the carburettor air scoop on top of each cowling, and the oil-cooler intake in the leading edge outboard
        L.append(K.loft(f"Scoop{sd}", _fus(Z0, [(1.05, 0.2, 0.86, 0.62, 3.5), (1.15, 0.23, 0.89, 0.6, 3.5), (1.8, 0.23, 0.9, 0.6, 3.5),
                                                (2.3, 0.12, 0.72, 0.58, 3.0)]), c, 16, cx=cx, k=2))
        oy = wy(3.85)
        L.append(K.loft(f"OilIn{sd}", _fus(Z0, [(1.85, 0.13, oy + 0.05, oy - 0.13, 4.0), (2.1, 0.15, oy + 0.07, oy - 0.15, 4.0),
                                                (2.6, 0.08, oy + 0.03, oy - 0.08, 3.0)]), c, 12, cx=sd * 3.7, k=2))
    tp = [(0.2, 10.25, 12.0), (1.0, 10.25, 11.98), (2.0, 10.27, 11.97), (2.6, 10.3, 11.95), (2.85, 10.38, 11.85), (2.98, 10.55, 11.6), (3.05, 10.85, 11.25)]
    fin = [(-0.1, 11.0, 12.35), (0.15, 10.6, 12.55), (0.55, 10.2, 12.65), (0.72, 10.15, 12.65), (1.15, 10.5, 12.6), (1.65, 11.0, 12.45),
           (1.95, 11.35, 12.3), (2.15, 11.65, 12.18), (2.25, 11.95, 12.05)]
    tl = [K.planform(f"Tp{sd}", c, _pf(Z0, tp), 0.58, sd, 0, (0.1, 0.08), camber=0) for sd in (-1, 1)]
    tl.append(K.planform("Fin", c, _pf(Z0, fin), vertical=True, t=(0.1, 0.08)))
    # the pilot's hood: a flat bullet-proof windscreen between two side panels, a low framed hood behind it
    pit = cockpit(c, Z0, [(1.95, 0.9, 0.02, 0.36), (2.3, 0.92, 0.33, 0.33), (2.75, 0.95, 0.43, 0.3), (3.25, 0.97, 0.41, 0.28),
                          (3.6, 1.0, 0.28, 0.27)], [1, 2, 3, 4], [2, 4], DE, sq=0.35, r=0.012)
    # the observer's clear dome, framed only at its base
    dome = cockpit(c, Z0, [(5.9, 1.17, 0.02, 0.3), (6.15, 1.17, 0.22, 0.38), (6.4, 1.17, 0.29, 0.4), (6.65, 1.17, 0.25, 0.38),
                          (6.9, 1.17, 0.04, 0.3)], [], [], DE, name="Dome", n=10, sq=0.8, r=0.012)
    # Desert scheme, Middle Stone and Dark Earth: the fuselage sides traced from a profile of T4767, BT-T of
    # 252 Squadron (Wikimedia Commons, "Beaufighter 252 Squadron"); the upper surfaces laid out to continue
    # its bands over the top in the Air Ministry style
    side = [(DE, [(2.5, 1.7), (2.85, 1.7), (2.85, 1.37), (3.98, 0.7), (3.9, 0.2), (3.99, -0.5), (3.93, -1.0), (3.35, -1.0),
                  (3.05, -0.39), (2.5, 0.3)]),
            (DE, [(4.68, 1.7), (7.8, 1.7), (7.8, 0.3), (8.3, 0.0), (8.4, -1.0), (5.49, -1.0), (5.78, -0.26), (5.73, 0.0),
                  (5.15, 0.55), (4.68, 1.28)]),
            (DE, [(9.09, 2.6), (12.9, 2.6), (12.9, -1.0), (9.5, -1.0), (9.37, -0.06), (9.08, 0.34), (8.83, 0.91), (8.95, 1.43)])]
    top = [(DE, [(-1.0, 2.5), (1.0, 2.55), (1.0, 3.05), (-1.0, 3.0)]),
           (DE, [(-1.0, 4.7), (1.0, 4.65), (1.0, 7.8), (-1.0, 7.85)]),
           (DE, [(-1.0, 8.95), (1.0, 8.9), (1.0, 13.0), (-1.0, 13.0)]),
           (DE, [(-0.7, 4.7), (-0.7, 6.3), (-2.0, 6.2), (-3.4, 5.1), (-4.6, 3.5), (-5.3, 2.1), (-3.6, 2.0), (-2.6, 3.5), (-1.6, 4.4)]),
           (DE, [(-6.4, 4.9), (-9.0, 4.2), (-9.0, 3.0), (-7.2, 3.5)]),
           (DE, [(0.7, 2.0), (2.4, 2.0), (3.4, 3.0), (2.6, 4.6), (1.6, 5.7), (0.7, 5.1)]),
           (DE, [(4.6, 2.1), (6.6, 2.3), (7.8, 3.1), (9.0, 3.1), (9.0, 4.0), (6.4, 4.95), (5.0, 4.2)]),
           (DE, [(-0.5, 9.9), (-3.3, 9.9), (-3.3, 11.2), (-1.6, 12.3), (-0.5, 12.3)]),
           (DE, [(0.5, 11.2), (3.3, 11.0), (3.3, 12.3), (0.5, 12.3)])]
    lines = dict(surfaces=[
        dict(st=cen + out, yfn=lambda s: yb + np.maximum(0.0, np.asarray(s) - 3.7) * 0.1405, chord=[(0.15, 0.7, 8.8), (0.42, 0.7, 3.7)],
             ribs=[3.7, (5.8, -0.1, 0.74), 7.4], cs=[(5.8, 8.55, 0.74, None), (0.7, 5.8, 0.77, "bot")]),
        dict(st=tp, yfn=flat_y(0.58), half=0.12, cs=[(0.2, 2.98, 0.6, None)]),
        dict(st=fin, vertical=True, x0=0.0, half=0.12, cs=[(0.25, 2.2, 0.55, None)])],
        rings=[1.25, 3.7, 4.8, 5.9, 7.1, 8.3, 9.5, 10.7, 11.6], longs=[(0.35, 3.7, 11.6)],
        nac_rings=[(s * 2.72, dd) for s in (-1, 1) for dd in (1.78, 2.45, 3.3)])
    col = skin(Z0, MS, AZ, marks, -0.18, 1.0, nac=[(s * 2.72, 0.78, -0.3) for s in (-1, 1)], top=top, side=side, lines=lines,
               walk=[(0.75, 1.4, 5.0, 6.0)], jitter=0.012)
    exh = [((s * (2.72 + 0.57), -0.45, 1.75 + Z0), (s * 0.05, -0.02, 1.0), 1.1, 0.13, 0.13, 1.1) for s in (-1, 1)]
    banks = [(s * 2.72, s, -0.58, -0.3, 2.8 + Z0, 3.1 + Z0, 4.8 + Z0) for s in (-1, 1)]
    regions(c, [fus], lw, rw, tl, (col[0], soot(col[1], banks)), pits=[pit, dome], inner=rgb(92, 98, 84))
    K.crew("Crew", c, [(0, 1.24, 2.95 + Z0, -1), (0, 1.32, 6.4 + Z0, 1)], suit=rgb(64, 58, 44), plate=rgb(60, 62, 56))
    common_bits(c, [((s * 2.72, 0.0, 0.36 + Z0), 3.89, 0.14, 0.33, 3, rgb(26, 26, 26), rgb(26, 26, 26),
                      dict(root_c=0.3, tip_c=0.26, tip=rgb(222, 184, 40))) for s in (-1, 1)],
                faces=[((s * 2.72, 0.0, 0.78 + Z0), 0.62) for s in (-1, 1)] + [((s * 2.72, 0.75, 1.09 + Z0), 0.15) for s in (-1, 1)]
                + [((s * 3.7, wy(3.85) - 0.04, 1.87 + Z0), 0.1) for s in (-1, 1)],
                guns=[((x, -0.63, 2.45 + Z0), (x, -0.63, 2.2 + Z0), 0.045) for x in (-0.36, -0.14, 0.14, 0.36)]
                + [((x, wy(abs(x)) - 0.02, 2.75 + Z0), (x, wy(abs(x)) - 0.02, 2.45 + Z0), 0.025) for x in (4.2, 4.5, 4.8, 5.1, -4.4, -4.7)],
                masts=[((0, 1.26, 4.6 + Z0), (0, 2.0, 4.75 + Z0))], mast_col=DE,
                radials=[((s * 2.72, 0.0, 0.7 + Z0), 0.62, 7, 2) for s in (-1, 1)], exh=exh, panels=[(2.3 + Z0, 1.0, 0.27, "raf_twin")])
    return c


# ======================================================================================== Potez 631
# the-blueprints.com "Potez 631" (length 11.07 m, span 16.00 m).
def potez63():
    c = K.fresh_collection("Potez63")
    Z0 = -5.5
    KH, BR, BG, LG = rgb(98, 96, 64), rgb(82, 62, 46), rgb(84, 96, 108), rgb(168, 178, 184)
    BLU, WHT, RED = rgb(30, 56, 124), rgb(234, 234, 228), rgb(182, 36, 36)
    coc = [(1.0, BLU), (0.66, WHT), (0.33, RED)]
    yb, OD = -0.35, 7.0
    def wy(s):
        return yb + max(0.0, s - 2.8) * 0.1228
    marks = []
    for s in (-1, 1):
        marks.append(dict(kind="roundel", c=(s * 6.0, wy(6.0) + 0.3, 3.5 + Z0), n=(0, 1, 0), rings=[(0.58 * f, k) for f, k in coc]))
        marks.append(dict(kind="roundel", c=(s * 6.0, wy(6.0) - 0.3, 3.5 + Z0), n=(0, -1, 0), rings=[(0.58 * f, k) for f, k in coc]))
        marks.append(dict(kind="roundel", c=(s * 0.36, 0.15, 7.6 + Z0), n=(s, 0, 0), rings=[(0.3 * f, k) for f, k in coc]))
        # the rudder stripes on each fin, outside: blue at the front
        marks.append(dict(kind="stripes", c=(s * 2.55, 0.62, 10.1 + Z0), n=(s, 0, 0), up=(0, 1, 0), w=0.18, b0=0.0,
                          h=1.3, cols=[BLU, WHT, RED], depth=0.1))
    col = camo_pair([(KH, 0), (BR, 0.35), (BG, 1.0)], LG, marks, 1.4, -0.25)
    # side profile: the-blueprints.com's second Potez 631 C3 drawing, drawn level (the first one sits in its ground
    # attitude); plan view from the first drawing, which matches helijah's Potez 630 model on Sketchfab
    st = [(0.15, 0.12, 0.17, -0.08, 2.0), (0.3, 0.22, 0.28, -0.2, 2.0), (0.6, 0.34, 0.42, -0.3, 2.1), (1.0, 0.43, 0.52, -0.37, 2.2),
          (1.4, 0.48, 0.55, -0.41, 2.3), (2.5, 0.52, 0.56, -0.44), (3.5, 0.53, 0.58, -0.45), (4.5, 0.52, 0.6, -0.42),
          (5.5, 0.48, 0.59, -0.37), (6.5, 0.42, 0.56, -0.3), (7.5, 0.36, 0.52, -0.23), (8.5, 0.30, 0.48, -0.17),
          (9.3, 0.25, 0.44, -0.11), (10.0, 0.2, 0.39, -0.05), (10.6, 0.12, 0.32, 0.0)]
    fus = K.loft("Fus", _fus(Z0, st), c, 32, front=(0, 0.05, 0.0 + Z0), back=(0, 0.15, 11.07 + Z0))
    gon = K.loft("Gondola", _fus(Z0, [(2.0, 0.12, -0.38, -0.46, 2.5), (2.3, 0.24, -0.38, -0.66, 2.5), (3.4, 0.26, -0.38, -0.7, 2.5),
                                      (4.1, 0.12, -0.38, -0.48, 2.5)]), c, 20, k=2)
    cen = [(0.5, 2.1, 4.85), (1.6, 2.02, 4.85), (2.8, 2.17, 4.85)]
    out = [(2.8, 2.17, 4.85), (4.0, 2.42, 4.62), (5.0, 2.58, 4.42), (6.0, 2.75, 4.2), (7.0, 2.93, 3.97), (7.6, 3.02, 3.82),
           (7.85, 3.12, 3.7), (7.97, 3.3, 3.5)]
    lw, rw = [], []
    for sd, L in ((-1, lw), (1, rw)):
        L.append(K.planform(f"Wc{sd}", c, _pf(Z0, cen), yb, sd, 0, (0.15, 0.145)))
        L.append(K.planform(f"Wo{sd}", c, _pf(Z0, out), yb, sd, OD, (0.145, 0.1)))
        cx = sd * 1.88
        L.append(K.loft(f"Nac{sd}", _fus(Z0, [(0.92, 0.32, -0.03, -0.69, 2.0), (1.05, 0.40, 0.05, -0.8, 2.0), (1.6, 0.42, 0.07, -0.88, 2.0),
                                              (2.1, 0.36, 0.05, -0.92, 2.3), (3.0, 0.32, 0.0, -0.88, 2.5), (3.6, 0.22, -0.05, -0.74, 2.5),
                                              (4.3, 0.12, -0.15, -0.52, 2.4)]),
                        c, 28, back=(cx, -0.32, 4.7 + Z0), cx=cx))
    tp = [(0.25, 9.2, 10.75), (1.0, 9.3, 10.72), (2.0, 9.45, 10.65), (2.55, 9.55, 10.6)]
    tl = []
    for sd in (-1, 1):
        tl.append(K.planform(f"Tp{sd}", c, _pf(Z0, tp), 0.25, sd, 0, (0.1, 0.09), camber=0))
        tl.append(K.oval_fin(f"Fin{sd}", c, sd * 2.55, 0.25, 10.1 + Z0, 1.05, 0.3, 1.15, 0.08))
    pit = cockpit(c, Z0, [(1.45, 0.55, 0.02, 0.36), (1.9, 0.55, 0.3, 0.38), (2.25, 0.55, 0.4, 0.38), (2.7, 0.55, 0.4, 0.38),
                          (3.15, 0.55, 0.4, 0.38), (3.6, 0.55, 0.4, 0.38), (4.05, 0.55, 0.39, 0.37), (4.4, 0.55, 0.3, 0.34),
                          (4.65, 0.56, 0.05, 0.25)], [1, 2, 3, 4, 5, 6, 7], [2, 4], KH, n=6, sq=0.5)
    # 1940 three-tone scheme: kaki with terre foncee and gris-bleu fonce bands (laid out in the period style;
    # each factory and aircraft differed)
    top = [(BR, [(-0.6, 0.4), (0.6, 1.2), (0.6, 2.6), (-0.6, 1.8)]),
           (BR, [(-0.5, 5.2), (0.5, 6.2), (0.45, 7.6), (-0.45, 6.8)]),
           (BG, [(-0.45, 7.8), (0.4, 8.6), (0.35, 9.8), (-0.35, 9.2)]),
           (BR, [(-0.55, 4.6), (-2.6, 3.1), (-4.0, 3.0), (-3.6, 4.4), (-1.8, 5.6), (-0.55, 5.8)]),
           (BG, [(-4.4, 2.9), (-6.0, 3.0), (-8.1, 3.5), (-8.1, 4.2), (-6.2, 4.3), (-4.6, 4.0)]),
           (BG, [(0.55, 3.0), (2.4, 2.8), (3.8, 3.2), (3.2, 4.6), (1.4, 5.0), (0.55, 4.4)]),
           (BR, [(4.2, 3.0), (6.0, 3.2), (8.1, 3.6), (8.1, 4.2), (5.6, 4.4), (4.4, 3.9)]),
           (BR, [(-0.3, 9.1), (-1.6, 9.2), (-2.7, 9.7), (-2.7, 10.7), (-0.3, 10.7)]),
           (BG, [(0.3, 9.6), (1.4, 9.3), (2.7, 9.6), (2.7, 10.4), (0.3, 10.5)])]
    side = [(BR, [(0.3, 0.45), (1.3, 0.6), (1.9, 0.0), (1.2, -0.3), (0.4, -0.2)]),
            (BG, [(5.2, 0.65), (6.4, 0.65), (7.2, 0.0), (6.6, -0.3), (5.6, 0.0)]),
            (BR, [(7.6, 0.55), (8.8, 0.5), (9.6, 0.0), (9.0, -0.2), (8.0, 0.1)]),
            (BG, [(9.8, 0.45), (10.9, 0.4), (11.1, 0.0), (10.2, -0.05)])]
    lines = dict(surfaces=[
        dict(st=cen + out, yfn=lambda s: yb + np.maximum(0.0, np.asarray(s) - 2.8) * 0.1228, chord=[(0.15, 0.5, 8.0), (0.42, 0.5, 2.8)],
             ribs=[2.8, (4.8, -0.1, 0.72), 6.6], cs=[(4.8, 7.85, 0.72, None), (0.5, 4.8, 0.78, "bot")]),
        dict(st=tp, yfn=flat_y(0.25), half=0.12, cs=[(0.25, 2.55, 0.6, None)])],
        rings=[1.0, 1.45, 4.65, 5.6, 6.6, 7.6, 8.6, 9.6], longs=[(0.1, 4.65, 10.2)],
        nac_rings=[(s * 1.88, dd) for s in (-1, 1) for dd in (1.05, 1.6, 2.3)])
    col = skin(Z0, KH, LG, marks, -0.25, top=top, side=side, lines=lines, walk=[(0.55, 1.1, 3.6, 4.5)], jitter=0.015)
    exh = [((s * (1.88 + 0.26), -0.78, 1.6 + Z0), (s * 0.18, -0.12, 1.0), 0.32, 0.09, 0.09, 1.1) for s in (-1, 1)]
    banks = [(s * 1.88, s, -0.92, -0.6, 1.85 + Z0, 2.1 + Z0, 3.4 + Z0) for s in (-1, 1)]
    regions(c, [fus, gon], lw, rw, tl, (col[0], soot(col[1], banks)), pits=[pit], inner=rgb(98, 104, 100))
    K.crew("Crew", c, [(0, 0.82, 2.2 + Z0, -1), (0, 0.82, 3.3 + Z0, -1), (0, 0.8, 4.15 + Z0, 1)], suit=rgb(64, 60, 50))
    common_bits(c, [((s * 1.88, -0.35, 0.8 + Z0), 2.8, 0.21, 0.5, 3, rgb(30, 30, 30), DARKMETAL, dict(point=0.6, root_c=0.2, tip_c=0.13)) for s in (-1, 1)],
                faces=[((s * 1.88, -0.35, 0.95 + Z0), 0.3) for s in (-1, 1)],
                guns=[((x, -0.6, 2.6 + Z0), (x, -0.6, 2.0 + Z0), 0.05) for x in (-0.12, 0.12)],
                masts=[((0, 0.94, 3.7 + Z0), (0, 1.6, 3.8 + Z0))], mast_col=KH, exh=exh, panels=[(1.72 + Z0, 0.6, 0.3, "twin")])
    return c


# ======================================================================================== Ki-44-II
# the-blueprints.com "Nakajima Ki-44-IIb Otsu Shoki" (length 8.79 m, span 9.45 m), then War Thunder's Ki-44-II Hei on
# Sketchfab for the wing, tail, fin and canopy.
def ki44():
    c = K.fresh_collection("Ki44")
    Z0 = -4.4
    G, U, Y = rgb(60, 70, 42), rgb(166, 166, 150), rgb(222, 160, 36)
    RED, WHT = rgb(182, 28, 34), rgb(236, 234, 226)
    yb = -0.5
    def wy(s):
        return yb + s * 0.1051
    marks = []
    for s in (-1, 1):
        marks.append(dict(kind="roundel", c=(s * 3.1, wy(3.1) + 0.25, 2.45 + Z0), n=(0, 1, 0), rings=[(0.5, RED)]))
        marks.append(dict(kind="roundel", c=(s * 3.1, wy(3.1) - 0.25, 2.45 + Z0), n=(0, -1, 0), rings=[(0.5, RED)]))
        marks.append(dict(kind="roundel", c=(s * 0.3, 0.06, 6.1 + Z0), n=(s, 0, 0), rings=[(0.36, WHT), (0.29, RED)], face=0.1))
    def extra(P, N, out):
        # the yellow-orange IFF strip on the inner leading edges
        x, y, z = P[:, 0], P[:, 1], P[:, 2]
        sel = (abs(x) > 0.75) & (abs(x) < 3.4) & (z < 2.05 + Z0) & (y < 0.0) & (y > -0.8)
        out[sel] = Y
        # the anti-glare panel along the top of the nose, cowling to windscreen
        glare = (z > 0.6 + Z0) & (z < 2.78 + Z0) & (np.abs(x) < 0.34) & (y > 0.45) & (N[1] > 0.55)
        out[glare] = (0.12, 0.13, 0.15)
        K.marking_colours(P, N, marks, out)
    col = camo_pair([(G, 0)], U, extra, 1.2, -0.22)
    st = [(0.6, 0.58, 0.55, -0.55, 2.0), (0.75, 0.64, 0.62, -0.62, 2.0), (1.0, 0.68, 0.68, -0.68, 2.0), (1.45, 0.68, 0.72, -0.7, 2.0),
          (2.0, 0.63, 0.74, -0.7, 2.1), (2.5, 0.58, 0.75, -0.7, 2.2), (3.0, 0.53, 0.75, -0.69, 2.3), (3.5, 0.48, 0.74, -0.67),
          (4.0, 0.44, 0.72, -0.65), (4.5, 0.40, 0.68, -0.61), (5.0, 0.35, 0.62, -0.56), (5.5, 0.31, 0.55, -0.5),
          (6.0, 0.26, 0.5, -0.44), (6.5, 0.22, 0.44, -0.37), (7.0, 0.18, 0.39, -0.31), (7.5, 0.14, 0.33, -0.24),
          (8.0, 0.11, 0.27, -0.17), (8.5, 0.06, 0.2, -0.07)]
    fus = K.loft("Fus", _fus(Z0, st), c, 32, back=(0, 0.12, 8.79 + Z0))
    oil = K.loft("Oil", _fus(Z0, [(1.05, 0.12, -0.6, -0.66, 2.5), (1.3, 0.22, -0.62, -0.86, 2.5), (1.9, 0.22, -0.62, -0.86, 2.5),
                                  (2.25, 0.1, -0.6, -0.66, 2.5)]), c, 16, k=2)
    # wing and tail: War Thunder's Ki-44-II Hei (Sketchfab) plan view, which agrees with the wartime recognition
    # silhouette: both put the wing and tail about 0.2 m further forward than the blueprint
    wing = [(0.55, 1.5, 3.9), (0.75, 1.58, 3.73), (0.95, 1.66, 3.67), (1.2, 1.73, 3.63), (1.6, 1.77, 3.55), (2.0, 1.77, 3.54),
            (2.5, 1.77, 3.34), (3.0, 1.77, 3.21), (3.5, 1.77, 3.09), (4.0, 1.77, 2.96), (4.3, 1.79, 2.85), (4.5, 1.84, 2.71),
            (4.6, 1.9, 2.62), (4.68, 1.98, 2.43), (4.725, 2.15, 2.25)]
    lw = [K.planform("WL", c, _pf(Z0, wing), yb, -1, 6, (0.15, 0.09))]
    rw = [K.planform("WR", c, _pf(Z0, wing), yb, 1, 6, (0.15, 0.09))]
    tp = [(0.25, 6.65, 7.75), (0.6, 6.75, 7.74), (0.9, 6.85, 7.69), (1.2, 6.94, 7.65), (1.4, 7.01, 7.62), (1.55, 7.06, 7.6),
          (1.65, 7.1, 7.55), (1.72, 7.15, 7.48), (1.76, 7.24, 7.38)]
    fin = [(0.1, 6.9, 8.6), (0.45, 7.0, 8.76), (0.7, 7.32, 8.78), (0.9, 7.58, 8.72), (1.1, 7.82, 8.6), (1.2, 7.95, 8.52),
           (1.28, 8.05, 8.42), (1.33, 8.15, 8.3), (1.35, 8.23, 8.23)]
    tl = [K.planform(f"Tp{sd}", c, _pf(Z0, tp), 0.05, sd, 0, (0.1, 0.08), camber=0) for sd in (-1, 1)]
    tl.append(K.planform("Fin", c, _pf(Z0, fin), vertical=True, t=(0.1, 0.08)))
    # three-piece windscreen, a sliding hood with two hoops, then the fixed rear glazing tapering into the spine
    pit = cockpit(c, Z0, [(2.75, 0.72, 0.02, 0.27), (3.05, 0.72, 0.25, 0.3), (3.4, 0.72, 0.28, 0.3), (3.95, 0.72, 0.27, 0.29),
                          (4.4, 0.71, 0.15, 0.22), (4.85, 0.68, 0.02, 0.1)], [1, 3], [2, 4], G, col_span=(0, 1))
    lines = dict(surfaces=[
        dict(st=wing, yfn=lambda s: yb + (np.asarray(s) - 0.55) * 0.1051, chord=[(0.15, 0.55, 4.7), (0.45, 0.55, 1.6)],
             ribs=[1.6, (2.9, -0.1, 0.72)], cs=[(2.9, 4.6, 0.72, None), (0.55, 2.9, 0.78, "bot")]),
        dict(st=tp, yfn=flat_y(0.05), half=0.12, cs=[(0.25, 1.76, 0.6, None)]),
        dict(st=fin, vertical=True, x0=0.0, half=0.12, cs=[(0.2, 1.35, 0.55, None)])],
        rings=[1.55, 2.1, 2.75, 4.85, 5.9, 7.0, 8.0], longs=[(-0.2, 2.75, 8.2)])
    col = tuple(D.wear_fn(D.lines_fn(f, Z0, **lines), Z0, w) for f, w in zip(col, ((), [(0.45, 1.0, 2.2, 3.1)])))
    exh = [((s * (side_x(st, 1.62, -0.28) - 0.035), -0.28, 1.62 + Z0), (s * 0.2, -0.05, 1.0), 0.07, 0.11, 0.2, 1.05) for s in (-1, 1)]
    banks = [(0, s, -0.5, -0.08, 1.62 + Z0, 1.95 + Z0, 4.2 + Z0) for s in (-1, 1)]
    regions(c, [fus, oil], lw, rw, tl, (soot(col[0], banks), col[1]), pits=[pit], inner=rgb(104, 110, 84))
    K.crew("Crew", c, [(0, 0.88, 3.65 + Z0, -1)], suit=rgb(84, 74, 52), plate=rgb(64, 66, 56))
    common_bits(c, [((0, 0, 0.52 + Z0), 3.0, 0.26, 0.52, 3, rgb(112, 84, 52), rgb(112, 84, 52), dict(point=0.5, root_c=0.26, tip_c=0.2))],
                faces=[((0, 0, 0.62 + Z0), 0.5)],
                exh=exh, panels=[(3.0 + Z0, 0.76, 0.26)],
                guns=[((x, 0.58, 1.1 + Z0), (x, 0.58, 0.85 + Z0), 0.025) for x in (-0.12, 0.12)]
                + [((x, wy(1.8) - 0.02, 1.95 + Z0), (x, wy(1.8) - 0.02, 1.65 + Z0), 0.03) for x in (-1.8, 1.8)],
                masts=[((0, 0.72, 2.25 + Z0), (0, 1.32, 2.35 + Z0))], mast_col=G)
    return c


SPEC.update(MiG3=mig3, Pe3=pe3, Beaufighter=beaufighter, Potez63=potez63, Ki44=ki44)


def build(name):
    return SPEC[name]()
