#!/usr/bin/env python3
"""Download remaining CC0 packs, including pages with individual .vox uploads."""
import http.cookiejar
import json
import pathlib
import re
import urllib.parse
import urllib.request

PACKS = [
    ("padadu_nature", "https://padadu.itch.io/voxel-pack-02-nature", "CC0"),
    ("padadu_medieval", "https://padadu.itch.io/voxel-pack-06-medieval-assets", "CC0"),
    ("padadu_fantasy", "https://padadu.itch.io/voxel-models-fantasybundle", "CC0"),
    ("padadu_spooktober", "https://padadu.itch.io/voxel-pack-08-spooktober", "CC0"),
    ("kytric_terrain", "https://kytric.itch.io/voxel-path-and-terrain", "CC0"),
]
OUT = pathlib.Path("assets/voxel_sources/bulk2")
MAX_FILES = 6


def opener_for(url):
    cj = http.cookiejar.CookieJar()
    op = urllib.request.build_opener(urllib.request.HTTPCookieProcessor(cj))
    op.open(url)
    return op


def fetch_upload(op, url, uid):
    parts = urllib.parse.urlparse(url)
    endpoint = f"{parts.scheme}://{parts.netloc}{parts.path}/file/{uid}"
    page = op.open(endpoint).read().decode("utf-8", "ignore")
    m = re.search(r'name="csrf_token" value="([^"]+)"', page)
    if not m:
        return None
    req = urllib.request.Request(endpoint, data=urllib.parse.urlencode(
        {"csrf_token": m.group(1)}).encode())
    res = json.loads(op.open(req).read().decode())
    if "url" not in res:
        return None
    return op.open(res["url"]).read()


def download(name, url, lic):
    op = opener_for(url)
    html = urllib.request.urlopen(url, timeout=30).read().decode("utf-8", "ignore")
    cfg = re.search(r"init_ViewGame\(['\"][^'\"]+['\"],\s*(\{.*?\})\);", html, re.S)
    data = json.loads(cfg.group(1).replace("\\/", "/"))
    gen = op.open(urllib.request.Request(
        data["generate_download_url"].replace("\\/", "/"),
        data=urllib.parse.urlencode({"upload_id": data["game"]["id"]}).encode(),
    )).read()
    page_url = json.loads(gen.decode())["url"]
    page = op.open(page_url).read().decode("utf-8", "ignore")
    uploads = re.findall(r'data-upload_id="(\d+)"[^>]*>.*?title="([^"]+)"', page, re.S)
    if not uploads:
        uploads = [(x, "") for x in re.findall(r'data-upload_id="(\d+)"', page)]
    if name == "kytric_terrain":
        uploads = [u for u in uploads if "vox" in u[1].lower()] or uploads
    dest = OUT / name
    dest.mkdir(parents=True, exist_ok=True)
    saved = []
    for uid, label in uploads[:MAX_FILES]:
        blob = fetch_upload(op, url, uid)
        if not blob:
            continue
        if blob.startswith(b"VOX "):
            target = dest / f"{label or uid}.vox".replace(" ", "_").replace("/", "_")
            target.write_bytes(blob)
            saved.append(str(target))
        elif blob.startswith(b"PK"):
            import zipfile, io
            z = zipfile.ZipFile(io.BytesIO(blob))
            for member in z.namelist():
                if member.lower().endswith(".vox"):
                    target = dest / pathlib.Path(member).name.replace(" ", "_")
                    target.write_bytes(z.read(member))
                    saved.append(str(target))
                    if len(saved) >= MAX_FILES:
                        break
        if len(saved) >= MAX_FILES:
            break
    print(name, len(saved), "vox")
    return {"name": name, "url": url, "license": lic, "files": saved}


def main():
    manifest = []
    for name, url, lic in PACKS:
        try:
            manifest.append(download(name, url, lic))
        except Exception as exc:
            print("FAIL", name, exc)
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
