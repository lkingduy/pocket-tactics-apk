#!/usr/bin/env python3
"""Build smooth 192x192 HD WebP champion portraits for ALL 211 unique champions.

NO pixelization, NO color quantization!
Sources (in priority order):
1. Official Riot DataDragon tile art (`380x380` JPG) for LoL champions.
2. Official CommunityDragon high-res TFT icon / loadscreen / splash art for TFT-exclusive units.
3. Fallback list written to `/tmp/hd_portraits_need_3d.json` so `render_3d_hd_animated.py`
   generates crisp 192x192 HD 3D headshot portraits for any remaining unit.
"""
from __future__ import annotations

import concurrent.futures
import io
import json
import pathlib
import re
import urllib.request
from typing import Any

from PIL import Image, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[1]
MAP_FILE = ROOT / "tools" / "champion_3d_map.json"
OUT_DIR = ROOT / "assets" / "portraits"
DD_BASE = "https://ddragon.leagueoflegends.com"
CD_BASE = "https://raw.communitydragon.org"
HEADERS = {"User-Agent": "Mozilla/5.0"}

SIZE = 192


def fetch(url: str, timeout: int = 20) -> bytes:
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def norm(s: str) -> str:
    return re.sub(r"[^a-z0-9]", "", s.lower())


def crop_and_save_hd(img: Image.Image, out_path: pathlib.Path) -> None:
    rgb = img.convert("RGB")
    w, h = rgb.size
    # Center-crop to square with subtle 4% zoom for crisp face framing
    side = min(w, h)
    crop_side = max(16, int(round(side * 0.92)))
    cx, cy = w / 2.0, h * 0.44  # slight upward bias favors faces/heads
    x0 = int(max(0, min(w - crop_side, round(cx - crop_side / 2.0))))
    y0 = int(max(0, min(h - crop_side, round(cy - crop_side / 2.0))))
    sq = rgb.crop((x0, y0, x0 + crop_side, y0 + crop_side))
    hd = sq.resize((SIZE, SIZE), Image.LANCZOS)
    hd = hd.filter(ImageFilter.UnsharpMask(radius=0.8, percent=65, threshold=3))
    hd.save(out_path, format="WEBP", quality=88, method=6)


def build_cd_icon_lookup() -> dict[str, list[str]]:
    """Scan cached CDragon vi_vn snapshots for TFT champion square/tile icon URLs."""
    cache = pathlib.Path("/tmp/cdragon_tft_cache")
    lookup: dict[str, list[str]] = {}
    for ver in ("latest", "16.1", "15.10", "14.22", "13.23", "13.11"):
        p = cache / f"vi_vn_{ver}.json"
        if not p.exists():
            continue
        data = json.loads(p.read_text(encoding="utf-8"))
        for sd in data.get("setData", []):
            for c in sd.get("champions", []):
                cname = norm(c.get("name") or "")
                if not cname:
                    continue
                for field in ("tileIcon", "squareIcon", "icon"):
                    val = c.get(field)
                    if not val:
                        continue
                    rel = val.lower().replace(".tex", ".png").replace(".dds", ".png")
                    if rel.endswith(".png"):
                        url = f"{CD_BASE}/{ver}/game/{rel}"
                        lookup.setdefault(cname, []).append(url)
    return lookup


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    cmap = json.loads(MAP_FILE.read_text(encoding="utf-8"))

    dd_ver = json.loads(fetch(f"{DD_BASE}/api/versions.json"))[0]
    dd_champs = json.loads(fetch(f"{DD_BASE}/cdn/{dd_ver}/data/en_US/champion.json"))["data"]
    dd_lookup: dict[str, str] = {}
    for k, v in dd_champs.items():
        dd_lookup[norm(k)] = k
        dd_lookup[norm(v["name"])] = k

    cd_icons = build_cd_icon_lookup()

    def process_one(item: tuple[str, dict[str, Any]]) -> tuple[str, str | None]:
        key, info = item
        out_path = OUT_DIR / f"hd_{key}.webp"
        if out_path.exists() and out_path.stat().st_size > 1000:
            return key, "cached"

        urls: list[str] = []
        dd_key = info.get("dd_key") or dd_lookup.get(key) or dd_lookup.get(norm(info.get("display", "")))
        if dd_key:
            urls.append(f"{DD_BASE}/cdn/img/champion/tiles/{dd_key}_0.jpg")
            urls.append(f"{DD_BASE}/cdn/{dd_ver}/img/champion/{dd_key}.png")
        # CommunityDragon TFT icon overrides
        if info.get("tft_icon_path"):
            ver = info.get("tft_icon_version") or "latest"
            rel = info["tft_icon_path"].lower().replace(".tex", ".png").replace(".dds", ".png")
            urls.append(f"{CD_BASE}/{ver}/game/{rel}")
        # Scanned CDragon icons
        for u in cd_icons.get(key, [])[:3]:
            urls.append(u)
        for u in cd_icons.get(norm(info.get("display", "")), [])[:2]:
            urls.append(u)
        # CDragon loadscreen art fallback (high-res vertical splash, great face crop)
        cd_char = info.get("cd_char", key)
        cd_ver = info.get("cd_version", "latest")
        urls.append(f"{CD_BASE}/{cd_ver}/game/assets/characters/{cd_char}/skins/base/{cd_char}loadscreen.png")

        for u in urls:
            try:
                raw = fetch(u, timeout=15)
                img = Image.open(io.BytesIO(raw))
                if min(img.size) >= 64:
                    crop_and_save_hd(img, out_path)
                    return key, u
            except Exception:
                continue
        return key, None

    ok = 0
    need_3d: list[str] = []
    with concurrent.futures.ThreadPoolExecutor(8) as ex:
        for key, src in ex.map(process_one, sorted(cmap.items())):
            if src:
                ok += 1
            else:
                need_3d.append(key)
                print(f"NEED_3D_FALLBACK: {key}")

    pathlib.Path("/tmp/hd_portraits_need_3d.json").write_text(json.dumps(need_3d, indent=2))
    print(f"HD portraits DONE: ok={ok}/{len(cmap)}, need_3d_fallback={len(need_3d)}")


if __name__ == "__main__":
    main()
