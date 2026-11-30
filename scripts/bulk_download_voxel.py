#!/usr/bin/env python3
"""Bulk-download CC0 voxel packs from itch.io using the page's own download flow.

Only free/public packs are listed. Source-only CC BY-ND packs are intentionally
excluded. For each pack we keep up to MAX_VOX files to keep the web build small.
"""
import http.cookiejar
import json
import pathlib
import re
import sys
import urllib.parse
import urllib.request
import zipfile

PACKS = [
    ("zaddyfi_dungeon", "https://zaddyfi.itch.io/dungeon-kit", "CC0"),
    ("zaddyfi_city", "https://zaddyfi.itch.io/city-vehicles", "CC0"),
    ("zaddyfi_town", "https://zaddyfi.itch.io/town-village", "CC0"),
    ("zaddyfi_nature", "https://zaddyfi.itch.io/nature-kit", "CC0"),
    ("zaddyfi_space", "https://zaddyfi.itch.io/space-kit", "CC0"),
    ("zaddyfi_farm", "https://zaddyfi.itch.io/cozy-farm", "CC0"),
    ("zaddyfi_survival", "https://zaddyfi.itch.io/survival-camp", "CC0"),
    ("padadu_dungeon", "https://padadu.itch.io/voxel-model-pack-08-modular-dungeon-set", "CC0"),
    ("austin_dungeon", "https://austin-io.itch.io/voxel-dungeon-set", "CC0"),
    ("ters_castle", "https://tersco.itch.io/voxel-castle-starter-kit-free", "free/commercial, no resale"),
]
MAX_VOX = 3
OUT = pathlib.Path("assets/voxel_sources/bulk")
TEMP = pathlib.Path("/tmp/opencode/voxel_bulk")


def download_pack(name, url):
    html = urllib.request.urlopen(url, timeout=30).read().decode("utf-8", "ignore")
    m = re.search(r"init_ViewGame\(['\"][^'\"]+['\"],\s*(\{.*?\})\);", html, re.S)
    if not m:
        return {"name": name, "url": url, "error": "no init_ViewGame"}
    data = json.loads(m.group(1).replace("\\/", "/"))
    cj = http.cookiejar.CookieJar()
    opener = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj))
    opener.open(url)
    req = urllib.request.Request(
        data["generate_download_url"].replace("\\/", "/"),
        data=urllib.parse.urlencode({"upload_id": data["game"]["id"]}).encode(),
    )
    generated = json.loads(opener.open(req).read().decode())
    if "url" not in generated:
        return {"name": name, "url": url, "error": str(generated)}
    page = opener.open(generated["url"]).read().decode("utf-8", "ignore")
    uid = re.search(r'data-upload_id="(\d+)"', page)
    csrf = re.search(r'name="csrf_token" value="([^"]+)"', page)
    if not uid or not csrf:
        return {"name": name, "url": url, "error": "no upload id/csrf"}
    req2 = urllib.request.Request(
        f"{urllib.parse.urlparse(url).scheme}://{urllib.parse.urlparse(url).netloc}/"
        f"{urllib.parse.urlparse(url).path.strip('/')}/file/{uid.group(1)}",
        data=urllib.parse.urlencode({"csrf_token": csrf.group(1)}).encode(),
    )
    final = json.loads(opener.open(req2).read().decode())
    if "url" not in final:
        return {"name": name, "url": url, "error": str(final)}
    blob = opener.open(final["url"]).read()
    if not blob.startswith(b"PK"):
        return {"name": name, "url": url, "error": f"not zip ({blob[:12]!r})"}
    TEMP.mkdir(parents=True, exist_ok=True)
    zip_path = TEMP / f"{name}.zip"
    zip_path.write_bytes(blob)
    return {"name": name, "url": url, "zip": str(zip_path), "bytes": len(blob)}


def extract_vox(name, zip_path, license_name, source_url):
    dest = OUT / name
    dest.mkdir(parents=True, exist_ok=True)
    z = zipfile.ZipFile(zip_path)
    kept = []
    for member in z.namelist():
        if not member.lower().endswith(".vox"):
            continue
        data = z.read(member)
        if len(data) > 8_000_000:
            continue
        target = dest / pathlib.Path(member).name.replace(" ", "_")
        target.write_bytes(data)
        kept.append({"file": str(target), "bytes": len(data), "source_member": member})
        if len(kept) >= MAX_VOX:
            break
    return {"name": name, "license": license_name, "source": source_url,
            "files": kept}


def main():
    manifest = []
    for name, url, lic in PACKS:
        try:
            res = download_pack(name, url)
            if "zip" not in res:
                print("FAIL", name, res.get("error"), file=sys.stderr)
                manifest.append({"name": name, "url": url, "error": res.get("error")})
                continue
            info = extract_vox(name, res["zip"], lic, url)
            print("OK", name, res["bytes"], "bytes,", len(info["files"]), "vox")
            manifest.append(info)
        except Exception as exc:
            print("FAIL", name, exc, file=sys.stderr)
            manifest.append({"name": name, "url": url, "error": str(exc)})
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
