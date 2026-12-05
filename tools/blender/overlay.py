"""
overlay.py - check a model against a scale drawing.

    python3 overlay.py <silhouette.npy> <drawing.png> <view: side|top> <nose_x> <axis_y> <ppm_x> <ppm_y> <Z0> <out.png>

silhouette.npy comes from aircraft_kit.silhouette_dump (triangles in game metres: z, y, x). The drawing is a
screenshot of a three-view with the nose to the left; nose_x / axis_y are the nose tip's pixel column and the
thrust line's (side) or centreline's (top) pixel row; ppm_x / ppm_y are pixels per metre along and across.
The model is filled light red with a red outline over the drawing, so every difference shows.
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter


def overlay(npy, ref, view, nose_x, axis_y, ppm_x, ppm_y, Z0, out, tilt=0.0):
    """tilt: degrees the drawing's axis runs off level (image coords, + = tail lower)."""
    ct, st = np.cos(np.radians(tilt)), np.sin(np.radians(tilt))
    T = np.load(npy)
    im = Image.open(ref).convert("RGB")
    W, H = im.size
    mask = Image.new("L", (W, H), 0)
    dr = ImageDraw.Draw(mask)
    a = 1 if view == "side" else 2           # side: (z, y); top: (z, x); front: (x, y), nose_x = the centre column
    for tri in T:
        pts = []
        for p in tri:
            if view == "front":
                u, v = p[2] * ppm_x, -p[1] * ppm_y
            elif view == "front90":          # a front view drawn turned 90 degrees, the fin pointing right
                u, v = p[1] * ppm_x, -p[2] * ppm_y
            else:
                u, v = (p[0] - Z0) * ppm_x, -p[a] * ppm_y
            pts.append((nose_x + u * ct - v * st, axis_y + u * st + v * ct))
        dr.polygon(pts, fill=255)
    m = np.asarray(mask) > 127
    edge = np.asarray(mask.filter(ImageFilter.FIND_EDGES)) > 60
    ra = np.asarray(im).astype(float)
    ra[m] = ra[m] * 0.72 + np.array([255, 110, 110]) * 0.28
    ra[edge] = [225, 0, 0]
    Image.fromarray(ra.astype(np.uint8)).save(out)


if __name__ == "__main__":
    a = sys.argv[1:]
    overlay(a[0], a[1], a[2], float(a[3]), float(a[4]), float(a[5]), float(a[6]), float(a[7]), a[8])
