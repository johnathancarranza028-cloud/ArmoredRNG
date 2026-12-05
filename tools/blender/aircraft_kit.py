"""
aircraft_kit - smooth WW2 aircraft for ArmoredRNG, built in Blender from real dimensions.

Coordinates in the specs are the game's: x right, y up, z back (nose toward -z), metres. B() maps them to
Blender's (x right, y forward, z up). Each plane is a collection of objects named for the game:
  Body, LWing, RWing, Tail      the camouflaged skin (one painted texture each: camouflage + markings)
  Glass, Frames                 the canopy
  Prop1.., Spinner1..           spin in game (origin on the hub)
  EngineFace, Exhaust, Guns     small dark parts
The skin's texture is painted texel by texel from a colour function of the 3D surface point (camouflage
noise, underside, stars / roundels / fin flashes), so markings are crisp and wrap round the surface.
"""
import bpy, bmesh, math, os
import numpy as np
from mathutils import Vector, Matrix
from math import sin, cos, pi, sqrt, radians

OUT = os.path.join(os.path.expanduser("~"), "Documents", "ArmoredRNG Aircraft")
os.makedirs(OUT, exist_ok=True)


def B(x, y, z):
    return Vector((x, -z, y))


def rgb(r, g, b):
    return (r / 255.0, g / 255.0, b / 255.0)


# ---------------------------------------------------------------- collections / objects
def fresh_collection(name):
    c = bpy.data.collections.get(name)
    if c:
        for o in list(c.objects):
            bpy.data.objects.remove(o, do_unlink=True)
    else:
        c = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(c)
    return c


def mesh_obj(name, verts, faces, coll, smooth=True, sharp_deg=48):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.validate()
    me.update()
    if smooth:
        me.shade_smooth()
        try:
            me.set_sharp_from_angle(angle=radians(sharp_deg))
        except Exception:
            pass
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    return ob


def join(objs, name):
    """Joins objects into one mesh (bmesh, no operators: works without a 3D view)."""
    objs = [o for o in objs if o]
    if not objs:
        return None
    first = objs[0]
    bm = bmesh.new()
    for o in objs:
        me = o.data.copy()
        me.transform(o.matrix_world)
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    coll = first.users_collection[0]
    for o in objs:
        bpy.data.objects.remove(o, do_unlink=True)
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    return ob


def view3d_override():
    """A context with a 3D view in it, for the few operators that need one (UV unwrap, mode switches)."""
    win = bpy.context.window_manager.windows[0]
    scr = win.screen
    area = next((a for a in scr.areas if a.type == 'VIEW_3D'), None)
    if area is None:
        area = max(scr.areas, key=lambda a: a.width * a.height)
        area.type = 'VIEW_3D'
    region = next(r for r in area.regions if r.type == 'WINDOW')
    return dict(window=win, area=area, region=region, screen=scr)


# ---------------------------------------------------------------- shapes
def ring(z, hw, top, bot, n=24, e=2.4, cx=0.0, pinch=0.0, e_low=None):
    """A superellipse cross-section (game coords), starting at the top, going round toward +x.
    pinch narrows the upper half toward the top (0 = none; 0.4 = the shoulders 40% in, as on the Beaufighter's
    narrow upper fuselage); e_low gives the lower half its own squareness (a flat-sided belly)."""
    mid, h = (top + bot) / 2, (top - bot) / 2
    pts = []
    for i in range(n):
        a = 2 * pi * i / n
        s, c = sin(a), cos(a)
        ee = e if (c >= 0 or e_low is None) else e_low
        w = hw * (1 - pinch * c ** 0.6) if (c > 0 and pinch) else hw
        x = cx + w * math.copysign(abs(s) ** (2 / ee), s)
        y = mid + h * math.copysign(abs(c) ** (2 / ee), c)
        pts.append(B(x, y, z))
    return pts


def densify(stations, k=3, e=2.4):
    """Catmull-Rom through the stations' (z, hw, top, bot, e[, pinch, e_low]): k sub-steps between each pair, so
    the fuselage's long curves come out smooth instead of a polygon of hoops."""
    S = [_pad(s, e) for s in stations]
    out = []
    for i in range(len(S) - 1):
        p0, p1, p2, p3 = S[max(i - 1, 0)], S[i], S[i + 1], S[min(i + 2, len(S) - 1)]
        for j in range(k):
            t = j / k
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
                             for a, b, c, d in zip(p0, p1, p2, p3)))
    out.append(S[-1])
    return out


def _pad(s, e):
    """A station padded to (z, hw, top, bot, e, pinch, e_low)."""
    s = tuple(s)
    if len(s) < 5:
        s = s + (e,)
    if len(s) < 6:
        s = s + (0.0,)
    if len(s) < 7:
        s = s + (s[4],)
    return s


def loft(name, stations, coll, n=32, front=None, back=None, cx=0.0, e=2.4, k=3):
    """stations: (z, hw, top, bot[, e]) ; front/back: tip points (game coords) closing the ends."""
    stations = densify(stations, k, e) if k > 1 else [_pad(s, e) for s in stations]
    rings = [ring(s[0], s[1], s[2], s[3], n, s[4], cx, s[5], s[6]) for s in stations]
    verts, faces = [], []
    for r in rings:
        verts.extend(r)
    for i in range(len(rings) - 1):
        a, b = i * n, (i + 1) * n
        for j in range(n):
            j2 = (j + 1) % n
            faces.append((a + j, b + j, b + j2, a + j2))
    if front is not None:
        verts.append(B(*front))
        f = len(verts) - 1
        for j in range(n):
            faces.append((f, j, (j + 1) % n))
    if back is not None:
        verts.append(B(*back))
        t = len(verts) - 1
        last = (len(rings) - 1) * n
        for j in range(n):
            faces.append((t, last + (j + 1) % n, last + j))
    return mesh_obj(name, verts, faces, coll)


def airfoil(n=12, t=0.12, camber=0.02):
    """Closed airfoil loop (x along chord 0..1, y thickness), TE -> upper -> LE -> lower -> (TE)."""
    xs = [(1 - cos(pi * i / n)) / 2 for i in range(n + 1)]   # 0..1, cosine spaced
    def yt(x):
        return 5 * t * (0.2969 * sqrt(x) - 0.126 * x - 0.3516 * x ** 2 + 0.2843 * x ** 3 - 0.1036 * x ** 4)
    def yc(x):
        p = 0.4
        return camber / p ** 2 * (2 * p * x - x * x) if x < p else camber / (1 - p) ** 2 * ((1 - 2 * p) + 2 * p * x - x * x)
    up = [(x, yc(x) + yt(x)) for x in reversed(xs)]          # TE .. LE
    lo = [(x, yc(x) - yt(x)) for x in xs[1:-1]]              # after LE .. before TE
    return up + lo


def surface(name, coll, root, span, rc, tc, sweep=0.0, dih=0.0, t=0.12, side=1, vertical=False, segs=8,
            camber=0.02, round_tip=True, from_s=0.0, tip_t=0.7, washout=0.0, round_frac=None, le_bias=None):
    """A wing / tailplane / fin lofted from airfoil sections. root = (x, y, z) of the LE at s = 0 (game coords).
    round_frac: the outer fraction of the span that is rounded off (an elliptical tip); fins use a big one so
    their tops come out round as on the real aircraft, not cut flat. le_bias: how much of the rounding comes
    off the leading edge (1 = all of it, the trailing edge stays straight like a rudder hinge line)."""
    rf = round_frac if round_frac is not None else (0.35 if vertical else 0.08)
    lb = le_bias if le_bias is not None else (0.75 if vertical else 0.45)
    prof = airfoil(12, 1.0, camber if not vertical else 0.0)
    m = len(prof)
    d = radians(dih)
    if vertical:
        sdir = Vector((0, 1, 0)) if span > 0 else Vector((0, -1, 0))
        tdir = Vector((1, 0, 0))
    else:
        sdir = Vector((side * cos(d), sin(d), 0))
        tdir = Vector((-side * sin(d), cos(d), 0))
    S = abs(span)
    # spanwise stations: even, then bunched at the tip for the rounding
    us = [from_s / S + (1 - from_s / S) * i / segs for i in range(segs + 1)]
    if round_tip:
        nt = 4 if rf <= 0.1 else 8
        us = [u * (1 - rf) for u in us] + [1 - rf + rf * sin(pi / 2 * i / nt) for i in range(1, nt + 1)]
    verts, faces = [], []
    secs = 0
    for u in us:
        s = S * u
        c = rc + (tc - rc) * min(u, 1.0)
        le = Vector(root) + sdir * s + Vector((0, 0, sweep * u))
        if round_tip and u > 1 - rf + 1e-6:
            k = (u - (1 - rf)) / rf
            f = sqrt(max(0.0, 1 - k * k))
            cc = max(c * f, 0.04)
            le = le + Vector((0, 0, (c - cc) * lb))
            c = cc
        th = t * (1 - (1 - tip_t) * min(u, 1.0))
        tw = radians(washout * u)
        for (px, py) in prof:
            # chord along +z (back), thickness along tdir; a little washout twist about the LE
            zc = px * c
            yc_ = py * th * c
            pz = zc * cos(tw) + yc_ * sin(tw)
            py2 = -zc * sin(tw) + yc_ * cos(tw)
            p = le + Vector((0, 0, pz)) + tdir * py2
            verts.append(B(p.x, p.y, p.z))
        secs += 1
    for i in range(secs - 1):
        a, b = i * m, (i + 1) * m
        for j in range(m):
            j2 = (j + 1) % m
            if side > 0 or vertical:
                faces.append((a + j, a + j2, b + j2, b + j))
            else:
                faces.append((a + j, b + j, b + j2, a + j2))
    # close the root and the tip
    last = (secs - 1) * m
    faces.append(tuple(range(m)))
    faces.append(tuple(range(last + m - 1, last - 1, -1)))
    ob = mesh_obj(name, verts, faces, coll, sharp_deg=60)
    # (outward normals whatever the side)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.shade_smooth()
    try:
        ob.data.set_sharp_from_angle(angle=radians(60))
    except Exception:
        pass
    return ob


def _catmull(rows, k=2):
    """Catmull-Rom through tuples of numbers: k sub-steps between each pair (rounded tips come out smooth)."""
    out = []
    for i in range(len(rows) - 1):
        p0, p1, p2, p3 = rows[max(i - 1, 0)], rows[i], rows[i + 1], rows[min(i + 2, len(rows) - 1)]
        for j in range(k):
            t = j / k
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
                             for a, b, c, d in zip(p0, p1, p2, p3)))
    out.append(tuple(rows[-1]))
    return out


def planform(name, coll, stations, y0=0.0, side=1, dih=0.0, t=(0.14, 0.10), vertical=False, x0=0.0,
             camber=0.02, k=2):
    """A wing, tailplane or fin traced from a drawing: stations = [(s, le_z, te_z), ...] in game coords.
    Horizontal: s is the distance out from the centreline (x = side * s), the surface rising at `dih` degrees
    from the first station's y0. Vertical (fins): s is the height y, the surface standing at x = x0.
    t = thickness/chord at the first and the last station. Closed at both ends."""
    rows = _catmull([tuple(r) for r in stations], k) if k > 1 else [tuple(r) for r in stations]
    prof = airfoil(12, 1.0, 0.0 if vertical else camber)
    m = len(prof)
    s0, s1 = rows[0][0], rows[-1][0]
    td = math.tan(radians(dih))
    verts, faces = [], []
    for (s, le, te) in rows:
        u = (s - s0) / max(s1 - s0, 1e-6)
        th = t[0] + (t[1] - t[0]) * u
        c = max(te - le, 0.02)
        for (px, py) in prof:
            z = le + px * c
            if vertical:
                verts.append(B(x0 + py * th * c, s, z))
            else:
                y = y0 + (s - s0) * td
                # thickness along the surface normal (tilted by the dihedral)
                verts.append(B(side * s - side * py * th * c * math.sin(radians(dih)), y + py * th * c * math.cos(radians(dih)), z))
    n = len(rows)
    for i in range(n - 1):
        a, b = i * m, (i + 1) * m
        for j in range(m):
            j2 = (j + 1) % m
            faces.append((a + j, a + j2, b + j2, b + j))
    faces.append(tuple(range(m)))
    last = (n - 1) * m
    faces.append(tuple(range(last + m - 1, last - 1, -1)))
    ob = mesh_obj(name, verts, faces, coll, sharp_deg=60)
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    ob.data.shade_smooth()
    try:
        ob.data.set_sharp_from_angle(angle=radians(60))
    except Exception:
        pass
    return ob


def silhouette_dump(coll, path):
    """Every triangle of the collection's meshes projected for a side view (z, y) and a top view (z, x), in metres,
    written as a .npy (n, 3, 4): checked against scale drawings outside Blender."""
    out = []
    dg = bpy.context.evaluated_depsgraph_get()
    for o in coll.objects:
        if o.type != 'MESH':
            continue
        me = o.evaluated_get(dg).to_mesh()
        me.calc_loop_triangles()
        mw = o.matrix_world
        co = [mw @ v.co for v in me.vertices]
        for tri in me.loop_triangles:
            ps = [co[i] for i in tri.vertices]
            # game x = bx, y = bz, z = -by
            out.append([[-p.y, p.z, p.x, 0.0] for p in ps])
        o.evaluated_get(dg).to_mesh_clear()
    np.save(path, np.array(out, dtype=np.float32))
    return len(out)


def oval_fin(name, coll, cx, base_y, zmid, up, down, chord, t=0.08, n=12):
    """An oval end-plate fin (Pe-3, Potez 63): elliptical in side view, centred on (cx, base_y, zmid),
    reaching `up` above and `down` below, `chord` long at the base; symmetric airfoil, thickness along x."""
    prof = airfoil(12, 1.0, 0.0)
    m = len(prof)
    hs = []
    for i in range(n + 1):
        u = -1 + 2 * i / n
        hs.append(math.copysign(abs(u) ** 0.85, u))
    verts, faces = [], []
    for u in hs:
        H = up if u > 0 else down
        h = u * H
        f = sqrt(max(0.0, 1 - u * u))
        c = max(chord * f, 0.05)
        le_z = zmid - c * 0.45
        for (px, py) in prof:
            verts.append(B(cx + py * t * c, base_y + h, le_z + px * c))
    for i in range(len(hs) - 1):
        a, b = i * m, (i + 1) * m
        for j in range(m):
            j2 = (j + 1) % m
            faces.append((a + j, a + j2, b + j2, b + j))
    faces.append(tuple(range(m)))
    last = (len(hs) - 1) * m
    faces.append(tuple(range(last + m - 1, last - 1, -1)))
    ob = mesh_obj(name, verts, faces, coll, sharp_deg=60)
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    ob.data.shade_smooth()
    return ob


def canopy(name, coll, z0, z1, sill, prof, n=14, cx=0.0):
    """A glazed hood: prof = [(frac along, height above sill, half-width), ...]; arcs from sill to sill."""
    verts, faces = [], []
    rows = []
    for (f, h, w) in prof:
        z = z0 + (z1 - z0) * f
        row = []
        for i in range(n + 1):
            a = pi * i / n               # 0 = left sill .. pi = right sill
            x = cx - w * cos(a)
            y = sill + h * (sin(a) ** 0.6)
            row.append(len(verts))
            verts.append(B(x, y, z))
        rows.append(row)
    for r in range(len(rows) - 1):
        A, Bq = rows[r], rows[r + 1]
        for i in range(n):
            faces.append((A[i], A[i + 1], Bq[i + 1], Bq[i]))
    # front and back closed down to the sill
    faces.append(tuple(rows[0]))
    faces.append(tuple(reversed(rows[-1])))
    ob = mesh_obj(name, verts, faces, coll, sharp_deg=70)
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    ob.data.shade_smooth()
    return ob, rows, verts


def hood(name, coll, stations, n=6, sq=0.6, cx=0.0, frame_rows=(), frame_cols=(), col_span=None, r=0.02):
    """A framed canopy of flat panels, as on the real aircraft.
    stations: [(z, sill_y, height, half_width)] in game coords, front to back. Each section is a polygon of n
    segments from sill to sill (sq < 1 squares the shoulders). Returns (glass, frames): frames run round the
    sections listed in frame_rows and along the panel edges in frame_cols (over the rows in col_span, default
    all), plus the two sill rails."""
    def pt(st, i, k=1.0):
        z, sill, h, w = st
        a = pi * i / n
        return (cx - w * k * cos(a), sill + h * k * (sin(a) ** sq), z)
    verts, faces, rows = [], [], []
    for st in stations:
        row = []
        for i in range(n + 1):
            row.append(len(verts))
            verts.append(B(*pt(st, i)))
        rows.append(row)
    for a_, b_ in zip(rows[:-1], rows[1:]):
        for i in range(n):
            faces.append((a_[i], a_[i + 1], b_[i + 1], b_[i]))
    faces.append(tuple(rows[0]))
    faces.append(tuple(reversed(rows[-1])))
    g = mesh_obj(name, verts, faces, coll, smooth=False)
    bm = bmesh.new(); bm.from_mesh(g.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(g.data); bm.free()
    fr = []
    k = 1.0 + 0.6 * r / max(0.05, min(st[3] for st in stations))
    for ri in frame_rows:
        st = stations[ri]
        if st[2] < 0.03:
            continue
        fr.append(tube(f"{name}F{ri}", coll, [pt(st, i, k) for i in range(n + 1)], r, 5))
    span = col_span or (0, len(stations) - 1)
    for ci in list(frame_cols) + [0, n]:
        pts = [pt(stations[j], ci, k) for j in range(span[0], span[1] + 1)] if ci not in (0, n) else [pt(st, ci, k) for st in stations]
        if len(pts) > 1:
            fr.append(tube(f"{name}C{ci}", coll, pts, r if ci not in (0, n) else r * 1.25, 5))
    f = join(fr, name + "Frames") if fr else None
    return g, f


def crew(name, coll, seats, suit=(0.25, 0.22, 0.16), helmet=(0.27, 0.19, 0.12), plate=None):
    """Seated crew seen through the glass: seats = [(x, head_y, z, facing)] (facing -1 = forward, +1 = aft).
    A head in a leather helmet, shoulders, and (plate) an armoured headrest behind a forward-facing pilot."""
    obs = []
    for k, (x, hy, z, face) in enumerate(seats):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.105)
        me = bpy.data.meshes.new(f"{name}H{k}"); bm.to_mesh(me); bm.free()
        h = bpy.data.objects.new(f"{name}H{k}", me); coll.objects.link(h)
        h.location = B(x, hy, z)
        h.data.shade_smooth()
        flat_material(h, helmet, f"HelmetMat_{coll.name}", 0.7)
        obs.append(h)
        # flying goggles pushed up on the helmet's brow
        g = box(f"{name}G{k}", coll, (x, hy + 0.045, z + face * 0.085), (0.17, 0.045, 0.04), rot_x=-25 * face)
        flat_material(g, (0.16, 0.17, 0.16), f"GoggleMat_{coll.name}", 0.3)
        obs.append(g)
        sh = loft(f"{name}S{k}", [(z - 0.13, 0.1, hy - 0.12, hy - 0.2, 2.0), (z - 0.1, 0.2, hy - 0.11, hy - 0.42, 2.2),
                                    (z + 0.1, 0.2, hy - 0.11, hy - 0.42, 2.2), (z + 0.13, 0.1, hy - 0.12, hy - 0.2, 2.0)], coll, 12, cx=x, k=1)
        flat_material(sh, suit, f"SuitMat_{coll.name}", 0.85)
        obs.append(sh)
        if plate and face < 0:
            pz = z + 0.17
            p = loft(f"{name}P{k}", [(pz, 0.17, hy + 0.12, hy - 0.35, 3.0), (pz + 0.03, 0.17, hy + 0.12, hy - 0.35, 3.0)], coll, 12, cx=x, k=1)
            flat_material(p, plate, f"PlateMat_{coll.name}", 0.6, metal=0.3)
            obs.append(p)
    return obs


def pit_fn(colfn, pits, inner):
    """Paints the cockpit opening under the glass in the interior colour: pits = [(z0, z1, half_width, y_min)]."""
    inner = np.array(inner)
    def f(P, N):
        out = colfn(P, N)
        for (z0, z1, hw, ymin) in pits:
            sel = (P[:, 2] > z0) & (P[:, 2] < z1) & (np.abs(P[:, 0]) < hw) & (P[:, 1] > ymin)
            out[sel] = inner
        return out
    return f


def tube(name, coll, pts, r, n=6):
    """A thin tube along game-coord points."""
    P = [Vector(p) for p in pts]
    verts, faces = [], []
    for k, p in enumerate(P):
        t = (P[min(k + 1, len(P) - 1)] - P[max(k - 1, 0)]).normalized()
        a = t.cross(Vector((0, 1, 0)))
        if a.length < 1e-3:
            a = t.cross(Vector((1, 0, 0)))
        a.normalize()
        b = t.cross(a).normalized()
        for i in range(n):
            ang = 2 * pi * i / n
            q = p + (a * cos(ang) + b * sin(ang)) * r
            verts.append(B(q.x, q.y, q.z))
    for k in range(len(P) - 1):
        for i in range(n):
            i2 = (i + 1) % n
            faces.append((k * n + i, k * n + i2, (k + 1) * n + i2, (k + 1) * n + i))
    return mesh_obj(name, verts, faces, coll)


def cylinder(name, coll, a, b, r, n=16, cap=True):
    a, b = Vector(a), Vector(b)
    t = (b - a).normalized()
    u = t.cross(Vector((0, 1, 0)))
    if u.length < 1e-3:
        u = t.cross(Vector((1, 0, 0)))
    u.normalize()
    v = t.cross(u).normalized()
    verts, faces = [], []
    for p in (a, b):
        for i in range(n):
            ang = 2 * pi * i / n
            q = p + (u * cos(ang) + v * sin(ang)) * r
            verts.append(B(q.x, q.y, q.z))
    for i in range(n):
        i2 = (i + 1) % n
        faces.append((i, i2, n + i2, n + i))
    if cap:
        faces.append(tuple(range(n - 1, -1, -1)))
        faces.append(tuple(range(n, 2 * n)))
    ob = mesh_obj(name, verts, faces, coll, sharp_deg=40)
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    return ob


def spinner(name, coll, hub, r, length, n=24, rings=8, back=0.12, point=0.0):
    """A spinner: a half-ellipsoid nose forward of the hub (point > 0 draws it out to a pointed ogive), a short
    cylinder behind it."""
    hub = Vector(hub)
    verts, faces = [], []
    tip = hub + Vector((0, 0, -length))
    verts.append(B(tip.x, tip.y, tip.z))
    for k in range(1, rings + 1):
        f = k / rings
        ang = f * pi / 2
        rr = r * sin(ang)
        if point > 0:
            u = 1 - cos(ang)                       # 0 at the tip .. 1 at the hub
            rr = r * ((1 - point) * sin(ang) + point * u ** 0.6)
        zz = hub.z - length * cos(ang)
        for i in range(n):
            a = 2 * pi * i / n
            verts.append(B(hub.x + rr * cos(a), hub.y + rr * sin(a), zz))
    for i in range(n):
        verts.append(B(hub.x + r * cos(2 * pi * i / n), hub.y + r * sin(2 * pi * i / n), hub.z + back))
    for i in range(n):
        faces.append((0, 1 + (i + 1) % n, 1 + i))
    for k in range(rings):
        a, b = 1 + (k) * n, 1 + (k + 1) * n
        if k == rings - 1:
            pass
        for i in range(n):
            i2 = (i + 1) % n
            faces.append((a + i, a + i2, b + i2, b + i))
    last = 1 + rings * n
    faces.append(tuple(range(last, last + n)))
    ob = mesh_obj(name, verts, faces, coll, sharp_deg=60)
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    ob.data.shade_smooth()
    return ob


def blades(name, coll, hub, dia, count=3, root_c=0.22, tip_c=0.14, pitch=28, twist=22):
    """The blades of a propeller around a hub (game coords). Each blade, as on the real ones: a round shank
    leaving the hub, flaring into the blade by a third of the radius, widest at about 60%, then rounding off to
    an elliptical tip; thick at the root, thin at the tip; twisted from a coarse pitch at the root to a fine one
    at the tip. root_c: the widest chord (m); tip_c: the chord at 85% before the tip rounds off."""
    hub = Vector(hub)
    R = dia / 2
    # (fraction of R, chord, thickness/chord)
    sh = max(0.05, root_c * 0.38)
    rows = [(0.07, sh, 0.85), (0.14, sh, 0.8), (0.2, sh * 1.25, 0.55), (0.27, root_c * 0.78, 0.22), (0.36, root_c * 0.95, 0.14),
            (0.48, root_c, 0.11), (0.6, root_c, 0.09), (0.72, root_c * 0.5 + tip_c * 0.5, 0.08), (0.85, tip_c, 0.07)]
    for f in (0.91, 0.955, 0.985, 1.0):
        u = (f - 0.85) / 0.15
        rows.append((f, max(tip_c * max(0.0, 1 - u * u) ** 0.5, tip_c * 0.12), 0.07))
    n = 6
    verts, faces = [], []
    for b in range(count):
        ang = 2 * pi * b / count + pi / 2
        rd = Vector((cos(ang), sin(ang), 0))
        tg = Vector((-sin(ang), cos(ang), 0))
        base = len(verts)
        m = None
        for (f, c, t) in rows:
            prof = airfoil(n, t, 0.03 if t < 0.3 else 0.0)
            m = len(prof)
            rr = R * f
            th = radians(pitch + twist * (1 - f))
            for (px, py) in prof:
                cx = (px - 0.35) * c
                q = hub + rd * rr + tg * (cx * cos(th)) + Vector((0, 0, -cx * sin(th))) + Vector((0, 0, py * c * cos(th)))
                verts.append(B(q.x, q.y, q.z))
        for k in range(len(rows) - 1):
            for j in range(m):
                j2 = (j + 1) % m
                faces.append((base + k * m + j, base + k * m + j2, base + (k + 1) * m + j2, base + (k + 1) * m + j))
        faces.append(tuple(range(base + m - 1, base - 1, -1)))
        faces.append(tuple(range(base + (len(rows) - 1) * m, base + len(rows) * m)))
    ob = mesh_obj(name, verts, faces, coll, sharp_deg=60)
    bm = bmesh.new(); bm.from_mesh(ob.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(ob.data); bm.free()
    ob.data.shade_smooth()
    return ob


def stack(name, coll, base, d, length, w, h, n=10, flare=1.25):
    """An exhaust stub: an oval tube from `base` (game coords, set just inside the skin) along direction d,
    w across and h tall, flaring a little to its open end. Returns (stub, the dark bore inside its mouth)."""
    d = Vector(d).normalized()
    up = Vector((0, 1, 0))
    a = d.cross(up)
    if a.length < 1e-3:
        a = d.cross(Vector((1, 0, 0)))
    a.normalize()
    bvec = a.cross(d).normalized()
    p0 = Vector(base)
    verts, faces = [], []
    lips = [(0.0, 1.0), (0.6, 1.08), (1.0, flare)]
    for (t, k) in lips:
        c = p0 + d * (length * t)
        for i in range(n):
            ang = 2 * pi * i / n
            q = c + a * (w / 2 * k * cos(ang)) + bvec * (h / 2 * k * sin(ang))
            verts.append(B(q.x, q.y, q.z))
    # the lip folds in a little to make the wall's thickness visible
    c = p0 + d * (length * 0.97)
    for i in range(n):
        ang = 2 * pi * i / n
        q = c + a * (w / 2 * flare * 0.75 * cos(ang)) + bvec * (h / 2 * flare * 0.75 * sin(ang))
        verts.append(B(q.x, q.y, q.z))
    for r in range(3):
        for i in range(n):
            i2 = (i + 1) % n
            faces.append((r * n + i, (r + 1) * n + i, (r + 1) * n + i2, r * n + i2))     # (outward)
    faces.append(tuple(range(n)))
    st = mesh_obj(name, verts, faces, coll, sharp_deg=50)
    # the bore: a dark disc set down the mouth
    c = p0 + d * (length * 0.9)
    bv = []
    for i in range(n):
        ang = 2 * pi * i / n
        q = c + a * (w / 2 * flare * 0.76 * cos(ang)) + bvec * (h / 2 * flare * 0.76 * sin(ang))
        bv.append(B(q.x, q.y, q.z))
    bore = mesh_obj(name + "B", bv, [tuple(range(n - 1, -1, -1))], coll, smooth=False)     # (facing out of the mouth)
    return st, bore


def box(name, coll, centre, size, rot_x=0.0):
    """A box (game coords), optionally tilted about x (degrees, + = top leaning back)."""
    cx, cy, cz = centre
    sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
    t = radians(rot_x)
    verts = []
    for (x, y, z) in [(-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]:
        py, pz = y * sy, z * sz
        yy, zz = py * cos(t) - pz * sin(t), py * sin(t) + pz * cos(t)
        verts.append(B(cx + x * sx, cy + yy, cz + zz))
    faces = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (0, 4, 7, 3)]
    return mesh_obj(name, verts, faces, coll, smooth=False)


def set_origin(ob, game_pt):
    """Moves the object's origin to a game-coord point (the hub of a prop) without moving the mesh."""
    p = B(*game_pt)
    ob.data.transform(Matrix.Translation(-p))
    ob.location = p


# ---------------------------------------------------------------- painting the skin
def _star_inside(a, b, R, Ri):
    r = np.sqrt(a * a + b * b)
    th = np.arctan2(b, a)                      # 0 along the "up" axis
    sec = 2 * pi / 5
    t = np.mod(th + sec / 2, sec) - sec / 2    # -36..36 deg about a point
    x, y = r * np.cos(t), np.abs(r * np.sin(t))
    Tx, Ty = R, 0.0
    Ix, Iy = Ri * cos(pi / 5), Ri * sin(pi / 5)
    cross = (Ix - Tx) * (y - Ty) - (Iy - Ty) * (x - Tx)
    return (r <= R) & ((cross >= 0) | (r <= Ri * 0.98))


def marking_colours(P, N, marks, out):
    """P: k x 3 game-coord points; N: the face normal (game coords). marks: list of dicts. Writes into out."""
    for mk in marks:
        n = np.array(mk["n"], dtype=float)
        if float(np.dot(N, n)) < mk.get("face", 0.35):
            continue
        c = np.array(mk["c"], dtype=float)
        up = np.array(mk.get("up", (0, 1, 0)), dtype=float)
        up = up - n * np.dot(up, n)
        if np.linalg.norm(up) < 1e-6:          # (a mark on a face looking straight up or down: "up" is forward)
            up = np.array((0.0, 0.0, -1.0)) - n * np.dot((0.0, 0.0, -1.0), n)
        up /= np.linalg.norm(up)
        v = np.cross(up, n)
        d = P - c
        depth = np.abs(d @ n)
        a, b = d @ up, d @ v
        near = depth < mk.get("depth", 0.35)
        kind = mk["kind"]
        if kind == "roundel":
            r = np.sqrt(a * a + b * b)
            for (rad, col) in mk["rings"]:          # outer first: inner rings overwrite
                sel = near & (r <= rad)
                out[sel] = col
        elif kind == "star":
            R = mk["r"]
            sel = near & _star_inside(a, b, R, R * 0.382)
            if "border" in mk:
                selb = near & _star_inside(a, b, R * 1.18, R * 1.18 * 0.382) & ~sel
                out[selb] = mk["border"]
            out[sel] = mk.get("col", rgb(196, 30, 28))
        elif kind == "stripes":
            # vertical bands along the length (z, back), each w wide from z0 (relative to c), h tall about c
            w, b0, h = mk["w"], mk["b0"], mk["h"]
            dz = d[:, 2]
            for k, col in enumerate(mk["cols"]):
                sel = near & (dz >= b0 + k * w) & (dz < b0 + (k + 1) * w) & (np.abs(a) <= h / 2)
                out[sel] = col


def camo_fn(top, under, extra=None, scale=1.0, under_y=-0.25, line=None, body_x=0.9, nac=()):
    """top: list of (colour, weight) - a smooth multi-tone pattern from layered waves; under below.
    line: the fuselage (|x| < body_x) takes its underside below this y, a line along the body rather than
    wherever the facets turn down. nac: [(centre x, half-width, line y)] - engine nacelles, likewise painted to
    a line along their sides (surfaces facing steeply down there, the wing's underside, stay underside)."""
    tops = [np.array(c[0]) for c in top]
    under = np.array(under)
    def f(P, N):
        k = len(P)
        out = np.zeros((k, 3))
        x, y, z = P[:, 0] / scale, P[:, 1] / scale, P[:, 2] / scale
        v = (np.sin(x * 1.13 + z * 0.71 + 0.4) + np.sin(z * 1.37 - x * 0.53 + 1.9) * 0.9
             + np.sin((x + z) * 2.21 + 3.1) * 0.45 + np.sin(y * 1.7 + x * 0.9) * 0.35)
        if len(tops) == 1:
            out[:] = tops[0]
        elif len(tops) == 2:
            out[:] = np.where((v > top[1][1])[:, None], tops[1], tops[0])
        else:
            w = (np.sin(x * 0.83 - z * 1.21 + 2.2) + np.sin(z * 0.61 + x * 1.57) * 0.8)
            out[:] = tops[0]
            out[v > top[1][1]] = tops[1]
            out[w > top[2][1]] = tops[2]
        und = np.full(k, N[1] < under_y)
        if line is not None:
            body = np.abs(P[:, 0]) < body_x
            und[body] = P[body, 1] < line
        if N[1] > -0.8:
            for (ncx, nhw, nly) in nac:
                zone = np.abs(P[:, 0] - ncx) < nhw
                und[zone] = P[zone, 1] < nly
        out[und] = under
        if extra:
            extra(P, N, out)
        return out
    return f


def paint(ob, colfn, size=1024, name=None):
    """UV-unwrap the object, then paint its texture texel by texel from colfn(points, normal)."""
    name = name or ob.name
    for o in bpy.context.scene.objects:
        if o is not None:
            o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    with bpy.context.temp_override(**view3d_override(), active_object=ob, object=ob, selected_objects=[ob], edit_object=ob):
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.smart_project(angle_limit=radians(60), island_margin=0.004, area_weight=0.0, correct_aspect=True, scale_to_bounds=True)
        bpy.ops.object.mode_set(mode='OBJECT')
    me = ob.data
    me.calc_loop_triangles()
    uv = me.uv_layers.active.data
    img = np.zeros((size, size, 3), dtype=np.float32)
    filled = np.zeros((size, size), dtype=bool)
    mw = ob.matrix_world
    for tri in me.loop_triangles:
        uvs = np.array([uv[l].uv[:] for l in tri.loops]) * size
        ps = []
        for vi in tri.vertices:
            w = mw @ me.vertices[vi].co
            ps.append((w.x, w.z, -w.y))           # back to game coords
        ps = np.array(ps)
        nw = mw.to_3x3() @ tri.normal
        N = np.array((nw.x, nw.z, -nw.y))
        N /= (np.linalg.norm(N) + 1e-9)
        x0, y0 = np.floor(uvs.min(0)).astype(int) - 1
        x1, y1 = np.ceil(uvs.max(0)).astype(int) + 1
        x0, y0 = max(x0, 0), max(y0, 0)
        x1, y1 = min(x1, size - 1), min(y1, size - 1)
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        (ax, ay), (bx, by), (cx, cy) = uvs
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-9:
            continue
        l1 = ((by - cy) * (gx - cx) + (cx - bx) * (gy - cy)) / den
        l2 = ((cy - ay) * (gx - cx) + (ax - cx) * (gy - cy)) / den
        l3 = 1 - l1 - l2
        e = -0.02
        inside = (l1 >= e) & (l2 >= e) & (l3 >= e)
        if not inside.any():
            continue
        L = np.stack([l1[inside], l2[inside], l3[inside]], 1)
        P = L @ ps
        cols = colfn(P, N)
        yy = (gy[inside] - 0.5).astype(int)
        xx = (gx[inside] - 0.5).astype(int)
        img[yy, xx] = cols
        filled[yy, xx] = True
    # bleed the islands outward a few texels so mip-mapping never shows the black gaps
    for _ in range(6):
        if filled.all():
            break
        grow = np.zeros_like(filled)
        acc = np.zeros_like(img)
        cnt = np.zeros(filled.shape, dtype=np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sf = np.roll(filled, (dy, dx), (0, 1))
            si = np.roll(img, (dy, dx), (0, 1))
            m = sf & ~filled
            acc[m] += si[m]
            cnt[m] += 1
            grow |= m
        img[grow] = acc[grow] / cnt[grow][:, None]
        filled |= grow
    rgba = np.concatenate([img, np.ones((size, size, 1), dtype=np.float32)], 2)
    im = bpy.data.images.get(name + "_tex")
    if im:
        bpy.data.images.remove(im)
    im = bpy.data.images.new(name + "_tex", size, size, alpha=False)
    im.pixels.foreach_set(rgba.ravel())
    im.filepath_raw = os.path.join(OUT, name + ".png")
    im.file_format = 'PNG'
    im.save()
    mat = bpy.data.materials.new(name + "_mat")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = im
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.72
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    return im


def flat_material(ob, colour, name, rough=0.6, alpha=1.0, metal=0.0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*[c ** 2.2 for c in colour], 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if alpha < 1:
        bsdf.inputs["Alpha"].default_value = alpha
        try:
            mat.surface_render_method = 'BLENDED'
        except Exception:
            pass
    ob.data.materials.clear()
    ob.data.materials.append(mat)


# ---------------------------------------------------------------- export / renders
def export_glb(coll, name):
    for o in bpy.context.scene.objects:
        o.select_set(o.name in coll.objects)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format='GLB', export_apply=True,
                              export_yup=True, export_texcoords=True, export_normals=True, export_materials='EXPORT')
    return path


def render_views(coll, name, size=(1600, 1000)):
    scene = bpy.context.scene
    for c in bpy.data.collections:
        if c.users and c.name != coll.name:
            c.hide_render = True
    coll.hide_render = False
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.film_transparent = False
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs[0].default_value = (0.82, 0.86, 0.9, 1)
    bg.inputs[1].default_value = 0.9
    # bounds
    pts = [o.matrix_world @ Vector(cn) for o in coll.objects for cn in o.bound_box]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    ctr = (mn + mx) / 2
    ext = max(mx - mn)
    cam_data = bpy.data.cameras.get("ACCam") or bpy.data.cameras.new("ACCam")
    cam = bpy.data.objects.get("ACCam") or bpy.data.objects.new("ACCam", cam_data)
    if cam.name not in scene.collection.objects:
        scene.collection.objects.link(cam)
    sun_data = bpy.data.lights.get("ACSun") or bpy.data.lights.new("ACSun", 'SUN')
    sun_data.energy = 3.2
    sun = bpy.data.objects.get("ACSun") or bpy.data.objects.new("ACSun", sun_data)
    if sun.name not in scene.collection.objects:
        scene.collection.objects.link(sun)
    sun.rotation_euler = (radians(40), radians(15), radians(30))
    scene.camera = cam
    views = {
        "persp": (ctr + Vector((-0.75, 0.95, 0.45)) * ext * 1.05, False),
        "front": (ctr + Vector((0, 1, 0)) * ext * 2, True),
        "side": (ctr + Vector((-1, 0, 0)) * ext * 2, True),
        "top": (ctr + Vector((0, 0, 1)) * ext * 2, True),
    }
    paths = {}
    for k, (pos, ortho) in views.items():
        cam.location = pos
        d = (ctr - pos).normalized()
        up = Vector((0, 1, 0)) if k == "top" else Vector((0, 0, 1))
        cam.rotation_euler = d.to_track_quat('-Z', 'Y' if k != "top" else 'Y').to_euler()
        if k == "top":
            cam.rotation_euler = (0, 0, 0)
        cam_data.type = 'ORTHO' if ortho else 'PERSP'
        aspect = size[0] / size[1]
        dx, dy, dz = (mx - mn)
        if k == "top":
            fit = max(dx, dy * aspect)
        elif k == "side":
            fit = max(dy, dz * aspect)
        else:
            fit = max(dx, dz * aspect)
        cam_data.ortho_scale = fit * 1.1
        cam_data.lens = 50
        cam_data.clip_end = 1000
        scene.render.filepath = os.path.join(OUT, f"{name}_{k}.png")
        bpy.ops.render.render(write_still=True)
        paths[k] = scene.render.filepath
    return paths
