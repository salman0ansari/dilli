#!/usr/bin/env python3
"""Add bounded public building multipolygons and mapped trees to the CP excerpt."""
import argparse
import json
from pathlib import Path
from project_osm_excerpt import ATTRIBUTION, TAGS, project


def points(items):
    out = []
    for v in items:
        p = project(float(v["lon"]), float(v["lat"]))
        if max(abs(p[0]), abs(p[1])) > 1750:
            raise ValueError("out-of-scope mapped coordinate")
        if not out or out[-1] != p:
            out.append(p)
    return out


def rings(parts):
    remaining = [s[:] for s in parts if len(s) > 1]
    result = []
    while remaining:
        chain = remaining.pop(0)
        while chain[0] != chain[-1]:
            found = next(((index, True) for index, row in enumerate(remaining) if row[0] == chain[-1]), None)
            if found is None:
                found = next(((index, False) for index, row in enumerate(remaining) if row[-1] == chain[-1]), None)
            if found is None:
                break
            index, forward = found
            piece = remaining.pop(index)
            if not forward:
                piece.reverse()
            chain += piece[1:]
        if len(chain) >= 4 and chain[0] == chain[-1] and len({tuple(p) for p in chain}) >= 3:
            result.append(chain)
    return result


def contains(p, ring):
    x, z = p
    inside = False
    for a, b in zip(ring, ring[1:]):
        if (a[1] > z) != (b[1] > z):
            if x < (b[0]-a[0])*(z-a[1])/(b[1]-a[1])+a[0]:
                inside = not inside
    return inside


def update(base, response):
    rows = response["elements"]
    if not 1 <= len(rows) <= 12000 or base.get("attribution") != ATTRIBUTION:
        raise ValueError("unrecognized or oversized input")
    features = {r["id"]: r for r in base["features"]}
    valid_members = set()
    relations = []
    for r in rows:
        tags = r.get("tags", {})
        if r["type"] != "relation" or "building" not in tags:
            continue
        if tags.get("location") == "underground" or tags.get("layer","").startswith("-"):
            continue
        m = [x for x in r.get("members", []) if x.get("type") == "way" and x.get("geometry")]
        outer = rings([points(x["geometry"]) for x in m if x.get("role") in ("outer","")])
        inner = rings([points(x["geometry"]) for x in m if x.get("role") == "inner"])
        if not outer:
            continue
        name = tags.get("name")
        properties = {k:tags[k] for k in TAGS if k in tags}
        if name == "A-Block":
            properties["name"] = name
        for i, footprint in enumerate(outer):
            fid = f'relation/{r["id"]}' + (f":{i}" if len(outer)>1 else "")
            relations.append({"id":fid,"kind":"building","points":footprint,
                "holes":[hole for hole in inner if contains(hole[0], footprint)],"tags":properties,
                "facade":"unknown","source":"OpenStreetMap building relation"})
        # Avoid recreating member ways as independent building volumes.
        if len(outer) == 1:
            valid_members.update(x["ref"] for x in m if x.get("role") in ("outer",""))
    for member in valid_members:
        features.pop(f"way/{member}", None)
    for r in rows:
        tags = r.get("tags", {})
        fid = f'{r["type"]}/{r["id"]}'
        if r["type"] == "node" and tags.get("natural") == "tree":
            features[fid] = {"id":fid,"kind":"tree","points":points([r]),"tags":{"natural":"tree"}}
        elif r["type"] == "way" and "building" in tags and r["id"] not in valid_members and fid not in features:
            if tags.get("location") == "underground" or tags.get("layer","").startswith("-"):
                continue
            ring = points(r.get("geometry", []))
            if len(ring) >= 4 and ring[0] == ring[-1]:
                features[fid] = {"id":fid,"kind":"building","points":ring,
                    "tags":{k:tags[k] for k in TAGS if k in tags},"facade":"unknown"}
    for r in relations:
        features[r["id"]] = r
    base = dict(base)
    base["features"] = [features[k] for k in sorted(features)]
    base["source"] += "; separate public building and tree excerpt " + response["osm3s"]["timestamp_osm_base"]
    return base


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("base",type=Path)
    p.add_argument("ring_buildings",type=Path)
    p.add_argument("output",type=Path)
    a=p.parse_args()
    for path in [a.base,a.ring_buildings]:
        if not path.is_file() or path.stat().st_size > 24_000_000:
            raise SystemExit("expected a bounded regular JSON file")
    out=update(json.loads(a.base.read_bytes()),json.loads(a.ring_buildings.read_bytes()))
    with a.output.open("x",encoding="utf-8") as f:
        json.dump(out,f,separators=(",",":"),ensure_ascii=False)
        f.write("\n")
    print(len(out["features"]), "features")


if __name__=="__main__":
    main()
