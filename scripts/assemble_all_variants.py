#!/usr/bin/env python3
"""Assemble three compact VMAP arenas per downloaded CC0 voxel pack."""
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MANIFESTS = [ROOT / "assets/voxel_sources/bulk/manifest.json",
             ROOT / "assets/voxel_sources/bulk2/manifest.json"]
OUT = ROOT / "assets/maps"
VARIANTS = 3

DISPLAY = {
    "zaddyfi_dungeon": "Dungeon Lab", "zaddyfi_city": "City Block",
    "zaddyfi_town": "Town Corner", "zaddyfi_nature": "Nature Oasis",
    "zaddyfi_space": "Space Outpost", "zaddyfi_farm": "Cozy Farm",
    "zaddyfi_survival": "Survival Camp", "padadu_dungeon": "Dungeon Store",
    "austin_dungeon": "Dungeon Hall", "ters_castle": "Castle Yard",
    "zaddyfi_animals": "Animal Kingdom", "zaddyfi_scifi_lab": "Sci-Fi Lab",
    "padadu_nature": "Wild Nature", "padadu_medieval": "Medieval Fort",
    "padadu_fantasy": "Fantasy Realm", "padadu_spooktober": "Spook crypt",
    "kytric_terrain": "Terrain Crossing",
}


def main():
    packs = []
    for path in MANIFESTS:
        if path.exists():
            packs.extend(json.loads(path.read_text(encoding="utf-8")))
    manifest = []
    for pack in packs:
        raw_files = [f["file"] if isinstance(f, dict) else f
                     for f in pack.get("files", [])]
        files = [Path(f) for f in raw_files if Path(f).exists()]
        if not files:
            continue
        name = pack["name"]
        for v in range(VARIANTS):
            subset = files[v::VARIANTS] if len(files) > VARIANTS else files
            if not subset:
                continue
            out = OUT / f"{name}_v{v + 1}.vmap"
            cmd = ["python3", str(ROOT / "scripts/vox_assemble.py"), str(out), "2"]
            cmd += [str(p) for p in subset]
            result = subprocess.run(cmd, capture_output=True, text=True)
            if result.returncode != 0 or not out.exists():
                print("FAIL", out.name, result.stderr.strip())
                continue
            manifest.append({
                "id": out.stem,
                "name": f"{DISPLAY.get(name, name)} {v + 1}",
                "file": out.name,
                "license": pack.get("license", "CC0"),
                "source": pack.get("url", ""),
            })
    (OUT / "variants.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"assembled {len(manifest)} maps")


if __name__ == "__main__":
    main()
