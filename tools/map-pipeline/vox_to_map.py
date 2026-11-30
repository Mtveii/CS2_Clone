#!/usr/bin/env python3
"""Конвертер MagicaVoxel .vox (v150) -> компактный VMAP для нашего движка.

Источник: Oasis by Hard Cover, CC0 (github.com/Phyronnaz/VoxelAssets).
Берём модель 0 (коробка карты 40x60x16) как basic map shell, масштабируем
каждый воксель блоком scale^3, переставляем оси MV Z-up -> наш Y-up.

Формат VMAP:
  v1: magic 'VMAP', version u32, voxel_size_mm u32, count u32,
      записи: int16 x, int16 y, int16 z, uint8 material
  v2 (--atlas): version=2, count u32, palette_count u16, RGBA[palette_count],
      записи: int16 x, int16 y, int16 z, uint8 palette_index
"""
import argparse
import struct
import sys
import os

SCALE = 3
VOXEL_SIZE_MM = 200
MAT_CONCRETE = 1
MAT_WOOD = 3


def read_dict(buf, o):
    d = {}
    n = struct.unpack_from('<i', buf, o)[0]
    o += 4
    for _ in range(n):
        kl = struct.unpack_from('<i', buf, o)[0]; o += 4
        k = buf[o:o + kl].decode('latin1'); o += kl
        vl = struct.unpack_from('<i', buf, o)[0]; o += 4
        v = buf[o:o + vl].decode('latin1'); o += vl
        d[k] = v
    return d


def parse(path):
    data = open(path, 'rb').read()
    assert data[:4] == b'VOX ', 'not a vox file'
    models = []
    palette = None

    def walk(o, end):
        nonlocal palette
        while o + 12 <= end:
            tag = data[o:o + 4].decode('latin1')
            cs, cc = struct.unpack_from('<ii', data, o + 4)
            body = o + 12
            child = body + cs
            if tag == 'SIZE':
                models.append({'size': struct.unpack_from('<iii', data, body), 'vox': []})
            elif tag == 'XYZI':
                n = struct.unpack_from('<i', data, body)[0]
                vox = []
                for i in range(n):
                    b = body + 4 + i * 4
                    vox.append((data[b], data[b + 1], data[b + 2], data[b + 3]))
                if models:
                    models[-1]['vox'] = vox
            elif tag == 'RGBA':
                palette = data[body:body + cs]
            if cc > 0:
                walk(child, child + cc)
            o = child + cc

    walk(8, len(data))
    return models, palette


def normalized_palette(palette):
    out = bytearray(256 * 4)
    if palette:
        n = min(len(palette), len(out))
        out[:n] = palette[:n]
    else:
        out[0:4] = b"\x00\x00\x00\x00"
        out[4:8] = b"\x99\x99\x99\xff"
    return bytes(out)


def write_vmap(path, records, version, palette=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb') as f:
        f.write(b'VMAP')
        f.write(struct.pack('<III', version, VOXEL_SIZE_MM, len(records)))
        if version == 2:
            pal = normalized_palette(palette)
            f.write(struct.pack('<H', 256))
            f.write(pal)
        for x, y, z, mat in records:
            f.write(struct.pack('<hhhB', x, y, z, mat))
    print(f'wrote {path}: {len(records)} voxels, v{version}, {os.path.getsize(path)/1024/1024:.2f} MB')


def material_for(ci, palette):
    if palette is None or (ci - 1) * 4 + 3 >= len(palette):
        return MAT_CONCRETE
    i = (ci - 1) * 4
    r, g, b = palette[i], palette[i + 1], palette[i + 2]
    if r > g and r > b:
        return MAT_WOOD
    return MAT_CONCRETE


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('src', nargs='?', default='oasis.vox')
    parser.add_argument('out', nargs='?', default='assets/maps/oasis.vmap')
    parser.add_argument('--scale', type=int, default=SCALE,
                        help='voxel expansion factor (1 for props, 3 for Oasis)')
    parser.add_argument('--model', type=int, default=0,
                        help='model index inside a multi-model .vox')
    parser.add_argument('--atlas', action='store_true',
                        help='write VMAP v2 with palette indices')
    args = parser.parse_args()
    scale = max(1, args.scale)
    out = args.out
    models, palette = parse(args.src)
    if not models:
        raise SystemExit('no models')
    if args.model >= len(models):
        raise SystemExit(f'model {args.model} out of range ({len(models)})')
    m = models[args.model]
    print(f'model {args.model} size={m["size"]} voxels={len(m["vox"])} palette={"yes" if palette else "no"} scale={scale}')

    sx, sy, sz = m['size']
    min_x = min(v[0] for v in m['vox'])
    min_y = min(v[1] for v in m['vox'])
    max_z = max(v[2] for v in m['vox'])
    ox = -sx * scale // 2
    oz = -sy * scale // 2
    records = []
    for x, y, z, ci in m['vox']:
        mat = MAT_WOOD if z >= max_z - 1 else material_for(ci, palette)
        index = max(1, min(255, int(ci)))
        for dz in range(scale):
            for dy in range(scale):
                for dx in range(scale):
                    wx = ox + (x - min_x) * scale + dx
                    wy = (max_z - z) * scale + dz
                    wz = oz + (y - min_y) * scale + dy
                    records.append((wx, wy, wz, index if args.atlas else mat))

    write_vmap(out, records, 2 if args.atlas else 1, palette)


if __name__ == '__main__':
    main()
