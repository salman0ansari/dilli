#!/usr/bin/env python3
"""Project a bounded OSM Overpass vector excerpt to metre-scale game inputs."""
import argparse
from collections import Counter
import json
import math
from pathlib import Path

RADIUS = 6_371_008.8
ORIGIN = (77.2167, 28.6314)
AREA = (77.2117, 28.6288, 77.2217, 28.6356)
ATTRIBUTION = "© OpenStreetMap contributors"
PUBLIC = {"Central Park", "Connaught Place", "Rajiv Chowk", "Palika Bazaar"}
ROAD = {"primary", "secondary", "tertiary", "unclassified", "residential", "service", "pedestrian", "footway"}
# Tuple order is part of the serialized snapshot. Unlike an unordered set,
# it is stable across interpreters and PYTHONHASHSEED values. The building
# and tree supplement imports the very same allow-list.
TAGS = (
    "height", "building:levels", "building", "building:material", "highway",
    "surface", "width", "lanes", "leisure", "railway", "access", "footway",
    "location", "level", "layer", "tunnel", "bridge", "service", "amenity",
    "crossing", "crossing:markings",
)


def project(lon, lat):
    if not (math.isfinite(lon) and math.isfinite(lat)):
        raise ValueError("expected finite WGS84 coordinates")
    base_lon, base_lat = ORIGIN
    x = math.radians(lon - base_lon) * RADIUS * math.cos(math.radians(base_lat))
    z = math.radians(base_lat - lat) * RADIUS
    # Stored at one centimetre precision, not building survey accuracy.
    return [round(x, 2), round(z, 2)]


def category(tags):
    if "building" in tags:
        if tags.get("location") == "underground" or tags.get("layer","").startswith("-"):
            return None
        return "building"
    if tags.get("highway") in ROAD:
        return "path" if tags["highway"] in {"footway", "pedestrian"} else "road"
    if tags.get("leisure") == "park":
        return "park"
    if tags.get("railway") == "subway_entrance" or tags.get("name") in PUBLIC:
        return "landmark"
    return None


def normalize(body):
    raw = body["elements"]
    if not 1 <= len(raw) <= 12_000:
        raise ValueError("expected a bounded nonempty OSM excerpt")
    seen = set()
    features = []
    for r in raw:
        osm_type = r.get("type")
        if osm_type not in {"node", "way"}:
            continue
        tags = r.get("tags", {})
        label = category(tags)
        if not label:
            continue
        fid = f'{osm_type}/{int(r["id"])}'
        if fid in seen:
            continue
        seen.add(fid)
        raw_points = r.get("geometry") if osm_type == "way" else [r]
        if not raw_points or len(raw_points) > 2_048:
            continue
        points = []
        for p in raw_points:
            point = project(float(p["lon"]), float(p["lat"]))
            if max(abs(point[0]), abs(point[1])) > 1_750:
                raise ValueError("feature extends beyond the expected local excerpt")
            if not points or point != points[-1]:
                points.append(point)
        if label in {"building", "park"} and (len(points) < 4 or points[0] != points[-1]):
            continue
        if label in {"road", "path"} and len(points) < 2:
            continue
        retained = {k: tags[k] for k in TAGS if k in tags}
        if tags.get("name") in PUBLIC:
            retained["name"] = tags["name"]
        feature = {"id": fid, "kind": label, "points": points, "tags": retained}
        if label == "building":
            feature["facade"] = "unknown"
        features.append(feature)
    if not any(x["kind"] == "road" for x in features) or not any(x["kind"] == "building" for x in features):
        raise ValueError("no mapped roads or buildings")
    features.sort(key=lambda r: r["id"])
    return {
        "name": "Connaught Place, New Delhi",
        "origin": list(ORIGIN),
        "source": "OpenStreetMap Overpass vector excerpt, " + body.get("osm3s", {}).get("timestamp_osm_base", "date unconfirmed"),
        "attribution": ATTRIBUTION,
        "features": features,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    if not args.input.is_file() or args.input.stat().st_size > 24_000_000:
        raise SystemExit("expected a regular OSM JSON file <=24 MB")
    value = normalize(json.loads(args.input.read_text(encoding="utf-8")))
    with args.output.open("x", encoding="utf-8") as file:
        json.dump(value, file, separators=(",", ":"), ensure_ascii=False)
        file.write("\n")
    print(dict(Counter(v["kind"] for v in value["features"])))


if __name__ == "__main__":
    main()
