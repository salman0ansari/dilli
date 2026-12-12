#!/usr/bin/env python3
"""Check the pinned CP derivatives, including geometry before the surface pass."""
from collections import Counter
from hashlib import sha256
import json
from pathlib import Path

BASE = Path(__file__).resolve().parents[1] / "data" / "connaught-place"
EXTRA = ("service", "amenity", "crossing", "crossing:markings")
# Pre-enrichment canonical JSON digests. Update only on a reviewed map refresh.
ORIGINAL = {
    "excerpt.json": "51919f96e5b797b041c68dd00d9f772f5eb7ebb95c6b0bfd2f19afe73f34335e",
    "ring-excerpt.json": "c119fc6484321af79cd9c8894d2a64c56d671b875ca679234fb31a7b0314f786",
}


def verify(filename, expected_core):
    snapshot = json.loads((BASE / filename).read_bytes())
    counts = {k: Counter() for k in EXTRA}
    for row in snapshot["features"]:
        for key in EXTRA:
            if key in row["tags"]:
                counts[key][row["tags"].pop(key)] += 1
    core = json.dumps(snapshot, separators=(",", ":"), sort_keys=True, ensure_ascii=False)
    if sha256(core.encode("utf-8")).hexdigest() != expected_core:
        raise ValueError(f"{filename}: data changed outside optional surface tags")
    amenities = {"bank": 1, "place_of_worship": 3, "police": 1, "toilets": 6}
    if filename == "ring-excerpt.json":
        amenities["fire_station"] = 1
    if counts != {
        "service": {"driveway": 7, "parking_aisle": 11},
        "amenity": amenities,
        "crossing": {"uncontrolled": 19},
        "crossing:markings": {"yes": 19},
    }:
        raise ValueError(f"{filename}: unexpected surface tag counts")
    print(f"{filename}: {len(snapshot['features'])} features and surface tags verified")


if __name__ == "__main__":
    for name, digest in ORIGINAL.items():
        verify(name, digest)
