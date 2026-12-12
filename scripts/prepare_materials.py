#!/usr/bin/env python3
"""Prepare pinned CC0 artwork before a local Godot build; not used at runtime."""
import hashlib
import json
from pathlib import Path
from urllib.parse import urlparse
from urllib.request import Request, urlopen

MAX_BYTES = 1_600_000
ROOT = Path(__file__).resolve().parents[1] / "godot/assets/surfaces"
KINDS = {f"{surface}_{channel}.jpg" for surface in ("asphalt", "plaster", "brick") for channel in ("albedo", "normal", "rough")}


def main():
    config = json.loads((ROOT / "manifest.json").read_text(encoding="utf-8"))
    if len(config) != len(KINDS) or {x["file"] for x in config} != KINDS:
        raise SystemExit("unexpected material manifest")
    for row in config:
        u = urlparse(row["source"])
        if u.scheme != "https" or u.netloc != "dl.polyhaven.org" or row["license"] != "CC0-1.0":
            raise SystemExit("unexpected material source")
        path = ROOT / row["file"]
        if path.exists():
            if hashlib.sha256(path.read_bytes()).hexdigest() != row["sha256"]:
                raise SystemExit(f"existing {path.name} does not match the pinned source")
            continue
        req = Request(row["source"], headers={"User-Agent": "Dilli development preview/1.0"})
        with urlopen(req, timeout=40) as receiver:
            data = receiver.read(MAX_BYTES + 1)
        if len(data) > MAX_BYTES or not data.startswith(b"\xff\xd8\xff") or hashlib.sha256(data).hexdigest() != row["sha256"]:
            raise SystemExit(f"unexpected bytes for {path.name}")
        with path.open("xb") as handle:
            handle.write(data)
        print(path.name)


if __name__ == "__main__":
    main()
