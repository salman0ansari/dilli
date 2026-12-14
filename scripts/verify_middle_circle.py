#!/usr/bin/env python3
"""Offline geometric proof for the local Middle Circle preview (no exporter)."""
import argparse
import hashlib
import json
import math
import re
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
CUT = 87.49456787109375
FLOOR_CUT = CUT - 3.65
HALF = 0.78
MAP_SHA = "3f9878ce46c40a519259c37a81e9836e3d02a7d647c7ae187e66e082edba03c4"
SCENE_SHA = "222ed2a2231fb2e33343313f55d2d602a4051afd2891eb04f30345db665e3fc1"
# ODbL source ways, versions and zero-based ordered vertices.
WAYS = [
    (1514833516, 1, slice(None, None, -1)),
    (1514833517, 1, slice(None, None, -1)),
    (1494413074, 2, slice(None, None, -1)),
    (1466288327, 3, slice(8, None, -1)),
    (1466377052, 3, slice(None)),
    (1466288326, 4, slice(0, 15)),
]
FITS = {0: 0.20, 1: 0.35, 8: -0.64, 9: -1.10, 10: -0.34}


def v_add(a, b):
    return a[0] + b[0], a[1] + b[1]


def v_sub(a, b):
    return a[0] - b[0], a[1] - b[1]


def scale(p, n):
    return p[0] * n, p[1] * n


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1]


def cross(a, b):
    return a[0] * b[1] - a[1] * b[0]


def unit(p):
    return scale(p, 1.0 / math.hypot(*p))


def segments(points):
    return list(zip(points, points[1:]))


def intersect_cut(a, b, x):
    return x, a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])


def clip(points, x, closed):
    out = []
    for a, b in segments(points + [points[0]] if closed else points):
        if a[0] <= x:
            out.append(a)
        if (a[0] <= x) != (b[0] <= x):
            out.append(intersect_cut(a, b, x))
    if not closed and points[-1][0] <= x:
        out.append(points[-1])
    return out


def area(points):
    return 0.5 * sum(cross(a, b) for a, b in segments(points + [points[0]]))


def rim(points, sign):
    out = []
    for i, p in enumerate(points):
        previous = unit(v_sub(p, points[i - 1])) if i else unit(v_sub(points[1], p))
        following = unit(v_sub(points[i + 1], p)) if i + 1 < len(points) else previous
        tangent = unit(v_add(previous, following))
        offset = scale((tangent[1], -tangent[0]), sign * HALF / dot(tangent, previous))
        out.append(v_add(p, offset))
    return out


def closest(p, a, b):
    axis = v_sub(b, a)
    t = min(1, max(0, dot(v_sub(p, a), axis) / (dot(axis, axis) or 1.0)))
    return v_add(a, scale(axis, t))


def gap(a, b, c, d):
    u, v = v_sub(b, a), v_sub(d, c)
    x = v_sub(c, a)
    den = cross(u, v)
    if abs(den) > 1e-12 and 0 <= cross(x, v) / den <= 1 and 0 <= cross(x, u) / den <= 1:
        return 0.0
    return min(
        *(math.dist(p, closest(p, c, d)) for p in [a, b]),
        *(math.dist(p, closest(p, a, b)) for p in [c, d]),
    )


def route(source):
    raw = source.read_bytes()
    assert hashlib.sha256(raw).hexdigest() == MAP_SHA
    body = json.loads(raw)
    assert body["origin"] == [77.2167, 28.6314]
    ways = {item["id"]: item for item in body["features"]}
    raw_path = []
    for key, version, section in WAYS:
        obj = ways[f"way/{key}"]
        tags = obj["tags"]
        assert tags["highway"] == "footway"
        assert not any(tag in tags for tag in ["tunnel", "bridge", "layer", "level", "access"])
        pts = [tuple(p) for p in obj["points"][section]]
        if key == 1466288326:
            pts = [(round(x + FITS.get(i, 0), 2), z) for i, (x, z) in enumerate(pts)]
            assert version == 4
        if raw_path and obj["id"] != "way/1466288326":
            assert pts[0] == raw_path[-1]
        elif raw_path:
            assert math.dist(pts[0], raw_path[-1]) < 0.21
            # The shared crossing landing moves with the A-side fit.
            raw_path[-1] = pts[0]
        raw_path.extend(pts[1 if raw_path else 0:])
    return raw_path, ways


def gem(line):
    code = (BASE / "godot/middle_circle_loop.gd").read_text()
    const, rest = code.split("const LINE := [", 1)
    num = r"(-?\d+(?:\.\d+)?)"
    vector = rf"Vector2\({num}, {num}\)"
    anchor = re.search(r"const ANCHOR := " + vector, const).groups()
    gd = [tuple(map(float, p)) for p in re.findall(vector, rest.split("\n]", 1)[0])]
    assert [tuple(map(float, anchor)), *gd, tuple(map(float, anchor))] == line
    left, right = (rim(line, side) for side in [-1, 1])
    sides = [clip(r, CUT, False) for r in [left, right]]
    ends = [sides[0][0][1], sides[1][0][1], sides[1][-1][1], sides[0][-1][1]]
    matches = [-263.515520, -261.727207, -258.519340, -255.235048]
    assert all(abs(a - b) < 1e-6 for a, b in zip(ends, matches))
    assert len(sides[0]) == 30 and len(sides[1]) == 32
    faces = [
        poly for i in range(len(line) - 1)
        if (poly := clip([left[i], left[i + 1], right[i + 1], right[i]], CUT, True))
    ]
    tris = [[p[0], p[i], p[i + 1]] for p in faces for i in range(1, len(p) - 1)]
    assert len(faces) == 31 and len(tris) == 62
    assert min(abs(area(p)) for p in tris) > 0.07
    assert abs(sum(abs(area(p)) for p in tris) - 667.203885419) < 1e-6
    for chain in sides:
        s = segments(chain)
        assert all(gap(a, b, c, d) > 1e-6 for i, (a, b) in enumerate(s) for c, d in s[i+2:])
    rim_gap = min(gap(a, b, c, d) for a, b in segments(sides[0]) for c, d in segments(sides[1]))
    assert abs(rim_gap - 1.56) < 1e-6
    length = sum(math.dist(a, b) for a, b in segments(line))
    west = sum(math.dist(a, b) for a, b in segments(clip(line, CUT, False)))
    assert abs(length - 435.435671802) < 1e-6 and abs(west - 427.684724876) < 1e-6
    return sides, faces, tris, length, west


def floor_check(line, tris):
    boxes = []
    for a, b in segments(clip(line, FLOOR_CUT, False)):
        boxes.append((scale(v_add(a, b), 0.5), unit(v_sub(b, a)), (math.dist(a, b) + 1.76) / 2))
    samples = 0
    for a, b, c in tris:
        subdivisions = max(1, math.ceil(max(math.dist(a, b), math.dist(b, c), math.dist(c, a)) / 0.16))
        for i in range(subdivisions + 1):
            for j in range(subdivisions + 1 - i):
                p = v_add(v_add(scale(a, 1 - (i + j) / subdivisions), scale(b, i / subdivisions)), scale(c, j / subdivisions))
                if p[0] >= CUT - 4.0:
                    continue
                for centre, axis, half in boxes:
                    delta = v_sub(p, centre)
                    if abs(dot(delta, axis)) <= half and abs(cross(delta, axis)) <= 1.025:
                        break
                else:
                    raise AssertionError(("floor gap", p))
                samples += 1
    return samples


def clearances(path, sides, ways, sidecar):
    walls = []
    for f in sidecar["buildings"]:
        pts = [tuple(p) for p in f["outer"]]
        if min(p[0] for p in pts) < 116 and max(p[0] for p in pts) > 22 and min(p[1] for p in pts) < -35 and max(p[1] for p in pts) > -293:
            walls.extend(segments(pts + [pts[0]]))
    exteriors = min(gap(a, b, c, d) for side in sides for a, b in segments(side) for c, d in walls)
    assert exteriors > 0.27
    line = [tuple(p) for p in ways["way/23133600"]["points"]]
    left, right = (rim(path, side) for side in [-1, 1])
    road = min(
        gap(a, b, c, d) - 2.90
        for r in [left, right] for i, (a, b) in enumerate(segments(r)) if 4 <= i <= 12 or i >= 17
        for c, d in segments(line)
    )
    assert road > 0.18
    return exteriors, road


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sidecar", type=Path, required=True)
    args = parser.parse_args()
    raw = args.sidecar.read_bytes()
    assert hashlib.sha256(raw).hexdigest() == SCENE_SHA
    sidecar = json.loads(raw)
    assert sidecar["bounds"][0] == CUT
    line, ways = route(BASE / "data/connaught-place/ring-excerpt.json")
    sides, faces, tris, total, west = gem(line)
    samples = floor_check(line, tris)
    buildings, roads = clearances(line, sides, ways, sidecar)
    print(
        f"DILLI_MIDDLE_CIRCLE_GEOMETRY_OK total={total:.3f}m west={west:.3f}m "
        f"faces={len(faces)} triangles={len(tris)} floor_samples={samples} "
        f"rim_building={buildings:.3f}m rim_estimated_road={roads:.3f}m"
    )


if __name__ == "__main__":
    main()
