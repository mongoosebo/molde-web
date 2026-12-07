#!/usr/bin/env python3
"""Close the open sides of a roof whose faces lie over one another.

Some large buildings come out of tools/roofs.py with roof faces that overlap in plan (a sloping roof that runs
in under a higher flat one). What one sees is the highest face at each point, but where that changes from one
face to another with a drop, nothing stood upright between them: one looked in under the higher roof
(Brunvoll, note of 25 Nov 2026).

close(rf, outline) adds the missing upright pieces to rf["s"], in the same form as the steps roofs.fit() makes:
[x0, z0, x1, z1, top at 0, top at 1, bottom, outward x, outward z].

Used by tools/build_map.py for buildings with "close_roof" in tools/overrides.py, and on its own:
  .venv/bin/python tools/roof_close.py 297520245        (works on world/buildings.json; --check only counts)
"""
import json
import sys

import numpy as np
from shapely.geometry import LineString, Point, Polygon

PIECE = 1.5        # longest upright piece, m
DROP = 0.35        # smaller drops than this are left alone
OUT = 0.3          # how far outside an edge the roof beside it is read


def _faces(rf):
    out = []
    for f in rf["f"]:
        m = (len(f) - 1) // 3
        P = np.array([(f[1 + i * 3], f[2 + i * 3], f[3 + i * 3]) for i in range(m)], float)
        poly = Polygon(P[:, [0, 2]])
        if m < 3 or not poly.is_valid or poly.area < 0.5:
            poly = poly.buffer(0)
            if poly.is_empty:
                continue
        A = np.c_[P[:, 0], P[:, 2], np.ones(m)]
        co = np.linalg.lstsq(A, P[:, 1], rcond=None)[0]
        out.append((poly, co, P))
    return out


def _top(faces, x, z, skip=-1):
    """Height of the highest face over a point (None where there is none)."""
    best = None
    pt = Point(x, z)
    for j, (poly, co, _P) in enumerate(faces):
        if j != skip and poly.contains(pt):
            y = co[0] * x + co[1] * z + co[2]
            if best is None or y > best:
                best = y
    return best


def gaps(rf, outline):
    """The upright pieces that are missing: a list of steps."""
    faces = _faces(rf)
    foot = Polygon(outline)
    have = [(LineString([(s[0], s[1]), (s[2], s[3])]), max(s[4], s[5]), s[6]) for s in rf["s"]]
    new = []
    for i, (poly, co, P) in enumerate(faces):
        ring = poly.exterior if poly.geom_type == "Polygon" else None
        if ring is None:
            continue
        pts = np.array(ring.coords)[:-1]
        if not ring.is_ccw:
            pts = pts[::-1]
        m = len(pts)
        for k in range(m):
            a, e = pts[k], pts[(k + 1) % m]
            d = e - a
            ln = float(np.hypot(*d))
            if ln < 0.3:
                continue
            t = d / ln
            n = np.array([t[1], -t[0]])                       # outward, for a ring that runs anticlockwise
            parts = max(1, int(np.ceil(ln / PIECE)))
            for q in range(parts):
                p0 = a + t * (ln * q / parts)
                p1 = a + t * (ln * (q + 1) / parts)
                mid = (p0 + p1) / 2
                inside = mid - n * OUT
                outside = mid + n * OUT
                here = co[0] * mid[0] + co[1] * mid[1] + co[2]
                over = _top(faces, inside[0], inside[1], i)
                if over is not None and over > here + 0.05:
                    continue                                   # another face lies over this one here: the edge is not seen
                if not foot.contains(Point(*outside)):
                    continue                                   # the outer wall's business
                lows = [_top(faces, *(p + n * OUT), i) for p in (p0, mid, p1)]
                lows = [v for v in lows if v is not None]
                if not lows:
                    continue
                low = min(lows)
                if here - low < DROP:
                    continue
                if any(line.distance(Point(*mid)) < 0.5 and top >= here - 0.4 and bottom <= low + 0.4 for line, top, bottom in have):
                    continue
                y0 = co[0] * p0[0] + co[1] * p0[1] + co[2]
                y1 = co[0] * p1[0] + co[1] * p1[1] + co[2]
                new.append([round(float(p0[0]), 2), round(float(p0[1]), 2), round(float(p1[0]), 2), round(float(p1[1]), 2),
                            round(float(y0), 2), round(float(y1), 2), round(float(low), 2), round(float(n[0]), 2), round(float(n[1]), 2)])
    return new


def close(rf, outline):
    """Add the missing upright pieces to rf["s"]; returns how many."""
    new = gaps(rf, outline)
    rf["s"] = list(rf["s"]) + new
    return len(new)


if __name__ == "__main__":
    ids = [int(a) for a in sys.argv[1:] if a.lstrip("-").isdigit()]
    path = "world/buildings.json"
    data = json.load(open(path))
    changed = 0
    for b in data:
        if b[10] in ids:
            outline = list(zip(b[5][0::2], b[5][1::2]))
            found = gaps(b[6], outline)
            area = sum((max(s[4], s[5]) - s[6]) * float(np.hypot(s[2] - s[0], s[3] - s[1])) for s in found)
            print("%s (%d): %d open pieces, %.0f m² of wall missing" % (b[9] or "building", b[10], len(found), area))
            if "--check" not in sys.argv and found:
                b[6]["s"] = list(b[6]["s"]) + found
                changed += 1
    if changed:
        json.dump(data, open(path, "w"), separators=(",", ":"), ensure_ascii=False)
        print("written", path)
