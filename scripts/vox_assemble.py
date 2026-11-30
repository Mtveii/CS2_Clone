#!/usr/bin/env python3
"""Assemble several .vox props into one playable VMAP arena.

Usage: vox_assemble.py OUT.vmap SCALE FILE.vox[:OFFSET_X,OFFSET_Z] ... [--atlas]
Offsets are in scaled voxel units; default offsets spread props along X.
"""
import json
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tools" / "map-pipeline"))
import vox_to_map as conv  # noqa: E402

VOXEL_SIZE_MM = 200
MAX_RECORDS = 120000


def main():
    args = sys.argv[1:]
    atlas = '--atlas' in args
    args = [a for a in args if a != '--atlas']
    out = Path(args[0])
    scale = int(args[1])
    specs = args[2:]
    voxels = {}
    used = []
    palettes = []
    color_map = {}
    for i, spec in enumerate(specs):
        path, _, offsets = spec.partition(":")
        sx_off, sz_off = (0, 0)
        if offsets:
            parts = offsets.split(",")
            sx_off, sz_off = int(parts[0]), int(parts[1]) if len(parts) > 1 else 0
        else:
            sx_off = (i - (len(specs) - 1) / 2) * 48
        models, palette = conv.parse(path)
        if not models:
            continue
        if atlas:
            palettes.append(conv.normalized_palette(palette))
        m = models[0]
        if len(m["vox"]) > 6000:
            print(f"skip heavy {path}: {len(m['vox'])} vox")
            continue
        sx, sy, sz = m["size"]
        min_x = min(v[0] for v in m["vox"])
        min_y = min(v[1] for v in m["vox"])
        max_z = max(v[2] for v in m["vox"])
        ox = -sx * scale // 2 + int(sx_off)
        oz = -sy * scale // 2 + int(sz_off)
        pal = palettes[-1] if atlas else None
        for x, y, z, ci in m["vox"]:
            if atlas:
                safe_ci = max(1, min(255, int(ci)))
                rgba = bytes(pal[(safe_ci - 1) * 4:(safe_ci - 1) * 4 + 4])
                if rgba not in color_map:
                    color_map[rgba] = len(color_map) + 1
                mat = min(color_map[rgba], 255)
            else:
                mat = conv.MAT_WOOD if z >= max_z - 1 else conv.material_for(ci, palette)
            for dz in range(scale):
                for dy in range(scale):
                    for dx in range(scale):
                        key = (ox + (x - min_x) * scale + dx, (max_z - z) * scale + dz,
                               oz + (y - min_y) * scale + dy)
                        voxels[key] = mat
        used.append(Path(path).name)
    if not voxels:
        raise SystemExit("no voxels assembled")
    records = sorted((x, y, z, mat) for (x, y, z), mat in voxels.items())
    if len(records) > MAX_RECORDS:
        raise SystemExit(f"too many voxels: {len(records)} > {MAX_RECORDS}")
    out.parent.mkdir(parents=True, exist_ok=True)
    merged = bytearray(256 * 4)
    if atlas:
        for rgba, idx in color_map.items():
            if idx <= 255:
                merged[idx * 4:idx * 4 + 4] = rgba
    conv.write_vmap(str(out), records, 2 if atlas else 1, bytes(merged) if atlas else None)
    print(f"wrote {out}: {len(records)} voxels from {used}, atlas={atlas}")


if __name__ == "__main__":
    main()
