#!/usr/bin/env python3
"""Packs the garden's vector parts (parts-play.json) into the file the app ships, GardenParts.bin.

Usage: pack-parts.py parts-play.json GardenParts.bin

Layout, little endian. Every coordinate in the art has one decimal place, so it is stored as tenths in an Int16.
  "PGP1", UInt32 part count
  per part: UInt8 name length, name, Int16 L, Int16 box x4, UInt32 offset of its layers
  per part's layers: UInt8 layer count, then per layer: r, g, b, ink (UInt8 each), UInt16 sub-path count,
  then per sub-path: UInt16 number count, Int16 numbers (moveTo x, y, then cubic segments)
"""
import json
import struct
import sys


def tenths(value):
    scaled = round(value * 10)
    if abs(value * 10 - scaled) > 1e-6 or not -32768 <= scaled <= 32767:
        raise SystemExit(f"{value} does not fit in tenths")
    return scaled


def main(source, target):
    parts = json.load(open(source))
    names = sorted(parts)
    bodies = []
    for name in names:
        layers = parts[name]["layers"]
        body = struct.pack("<B", len(layers))
        for layer in layers:
            fill = layer["f"]
            body += bytes.fromhex(fill[1:]) + struct.pack("<BH", 1 if layer.get("ink") else 0, len(layer["p"]))
            for sub in layer["p"]:
                if len(sub) < 2 or (len(sub) - 2) % 6:
                    raise SystemExit(f"{name}: sub-path of {len(sub)} numbers is not a moveTo plus cubic segments")
                body += struct.pack(f"<H{len(sub)}h", len(sub), *map(tenths, sub))
        bodies.append(body)
    index_size = sum(1 + len(n.encode()) + 10 + 4 for n in names)
    offset = 8 + index_size
    out = b"PGP1" + struct.pack("<I", len(names))
    for name, body in zip(names, bodies):
        part = parts[name]
        raw = name.encode()
        out += struct.pack("<B", len(raw)) + raw + struct.pack("<5hI", tenths(part["L"]), *map(tenths, part["box"]), offset)
        offset += len(body)
    out += b"".join(bodies)
    open(target, "wb").write(out)
    print(f"{len(names)} parts, {len(out)} bytes")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(sys.argv[1], sys.argv[2])
