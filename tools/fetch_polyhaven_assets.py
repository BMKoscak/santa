#!/usr/bin/env python3
"""
Downloads CC0 Poly Haven PBR textures & 3D glTF props for Saint Nicholas Gothic Cathedral.
Synthesizes high-detail seamless PBR fallbacks (numpy/scipy/PIL) if any asset fails to download.
Also generates an intricate Gothic Stained-Glass Rose Window (albedo RGBA + emission mask).
"""

import io
import json
import math
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parent.parent
PBR_DIR = ROOT / "assets" / "pbr" / "world"
PROPS_DIR = ROOT / "assets" / "props"
UA = "Mozilla/5.0 (compatible; SantaCathedralAssetFetcher/1.0)"

PBR_ASSETS = [
    ("castle_brick_broken_06", "2k", None),
    ("cobblestone_floor_05", "2k", None),
    ("snow_02", "1k", "asphalt_snow"),
    ("rusty_metal_02", "1k", None),
    ("fabric_leather_02", "1k", None),
]

GLTF_ASSETS = [
    "gothic_statue",
    "Chandelier_03",
    "coast_rocks_01",
]


def http_get(url: str, timeout: int = 35) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def http_get_json(url: str) -> dict:
    return json.loads(http_get(url, timeout=25).decode("utf-8"))


def save_image_bytes_as_png(data: bytes, out_path: Path) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img = Image.open(io.BytesIO(data))
    if img.mode not in ("RGB", "RGBA", "L"):
        img = img.convert("RGB")
    img.save(out_path, format="PNG", optimize=False)


# ---------------------------------------------------------------------------
# SEAMLESS PROCEDURAL PBR FALLBACKS (numpy + scipy + PIL)
# ---------------------------------------------------------------------------
def _tileable_fbm(size: int, octaves: int = 5, seed: int = 42) -> np.ndarray:
    rng = np.random.default_rng(seed)
    acc = np.zeros((size, size), dtype=np.float32)
    amp = 0.5
    tot = 0.0
    for i in range(octaves):
        sigma = max(1.0, (size / (2 ** (i + 2))))
        noise = rng.standard_normal((size, size)).astype(np.float32)
        layer = gaussian_filter(noise, sigma=sigma, mode="wrap")
        mn, mx = float(layer.min()), float(layer.max())
        if mx > mn:
            layer = (layer - mn) / (mx - mn)
        acc += layer * amp
        tot += amp
        amp *= 0.5
    return acc / max(tot, 1e-6)


def _height_to_normal(height: np.ndarray, strength: float = 3.2) -> np.ndarray:
    # OpenGL tangent-space normal map (+X right, +Y up, +Z out)
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -dx
    ny = dy  # OpenGL Y+ up (image row decreases upward)
    nz = np.ones_like(height)
    length = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    rgb = np.stack([(nx / length) * 0.5 + 0.5, (ny / length) * 0.5 + 0.5, (nz / length) * 0.5 + 0.5], axis=-1)
    return np.clip(rgb * 255.0, 0, 255).astype(np.uint8)


def synthesize_pbr_fallback(asset_id: str, out_dir: Path, size: int = 1024) -> None:
    print(f"  [fallback] synthesizing {size}x{size} PBR maps for {asset_id}...")
    out_dir.mkdir(parents=True, exist_ok=True)
    seed = abs(hash(asset_id)) % 100000
    fbm1 = _tileable_fbm(size, 6, seed)
    fbm2 = _tileable_fbm(size, 5, seed + 17)

    if "snow" in asset_id:
        h = np.clip(fbm1 * 0.72 + fbm2 * 0.28, 0.0, 1.0)
        # Sparkling micro-crystals
        rng = np.random.default_rng(seed + 9)
        glint = (rng.random((size, size)) > 0.996).astype(np.float32)
        base_r = np.clip(0.79 + h * 0.14 + glint * 0.07, 0, 1)
        base_g = np.clip(0.84 + h * 0.12 + glint * 0.06, 0, 1)
        base_b = np.clip(0.90 + h * 0.09 + glint * 0.05, 0, 1)
        albedo = np.stack([base_r, base_g, base_b], axis=-1)
        rough = np.clip(0.62 + (1.0 - h) * 0.26 - glint * 0.48, 0.12, 0.95)
        ao = np.clip(0.82 + h * 0.18, 0.0, 1.0)
        n_strength = 4.2
    elif "cobblestone" in asset_id or "brick" in asset_id:
        # Procedural stone grid with mortar joints + beveled edges
        y, x = np.mgrid[0:size, 0:size].astype(np.float32) / size
        rows = 8.0 if "brick" in asset_id else 6.0
        cols = 4.0 if "brick" in asset_id else 6.0
        ry = y * rows
        row_idx = np.floor(ry)
        rx = x * cols + (row_idx % 2) * 0.5 + (fbm2 - 0.5) * 0.08
        ry_warp = ry + (fbm1 - 0.5) * 0.06
        fx = np.abs(np.mod(rx, 1.0) - 0.5) * 2.0
        fy = np.abs(np.mod(ry_warp, 1.0) - 0.5) * 2.0
        edge = np.maximum(fx, fy)
        mortar = np.clip((0.92 - edge) / 0.12, 0.0, 1.0)
        h = np.clip(mortar * (0.58 + fbm1 * 0.35 + fbm2 * 0.18), 0.0, 1.0)
        tint = 0.20 + fbm1 * 0.18 + mortar * 0.10
        albedo = np.stack([tint * 0.96, tint * 0.98, tint * 1.08], axis=-1)
        albedo = np.clip(albedo, 0.0, 1.0)
        rough = np.clip(0.58 + (1.0 - fbm2) * 0.32 + (1.0 - mortar) * 0.15, 0.28, 0.98)
        ao = np.clip(0.32 + mortar * 0.62 + fbm1 * 0.08, 0.0, 1.0)
        n_strength = 9.0
    elif "metal" in asset_id:
        h = np.clip(fbm1 * 0.6 + fbm2 * 0.4, 0.0, 1.0)
        rust = np.clip((fbm2 - 0.56) * 3.0, 0.0, 1.0)
        r = 0.16 * (1 - rust) + 0.34 * rust + fbm1 * 0.06
        g = 0.17 * (1 - rust) + 0.16 * rust + fbm1 * 0.05
        b = 0.20 * (1 - rust) + 0.09 * rust + fbm1 * 0.04
        albedo = np.clip(np.stack([r, g, b], axis=-1), 0.0, 1.0)
        rough = np.clip(0.28 + rust * 0.56 + fbm1 * 0.14, 0.18, 0.95)
        ao = np.clip(0.65 + h * 0.35, 0.0, 1.0)
        n_strength = 5.5
    else:  # fabric/leather
        y, x = np.mgrid[0:size, 0:size].astype(np.float32)
        weave = (np.sin(x * 0.42) * np.sin(y * 0.42)) * 0.5 + 0.5
        h = np.clip(weave * 0.35 + fbm1 * 0.45 + fbm2 * 0.20, 0.0, 1.0)
        albedo = np.clip(np.stack([0.28 + fbm1 * 0.14, 0.07 + fbm1 * 0.05, 0.08 + fbm1 * 0.05], axis=-1), 0, 1)
        rough = np.clip(0.76 + (1.0 - weave) * 0.16, 0.6, 0.98)
        ao = np.clip(0.62 + h * 0.38, 0.0, 1.0)
        n_strength = 3.5

    Image.fromarray((albedo * 255).astype(np.uint8), "RGB").save(out_dir / "albedo.png")
    Image.fromarray(_height_to_normal(h, n_strength), "RGB").save(out_dir / "normal.png")
    Image.fromarray((rough * 255).astype(np.uint8), "L").save(out_dir / "rough.png")
    Image.fromarray((ao * 255).astype(np.uint8), "L").save(out_dir / "ao.png")


def _pick_map_entry(files_json: dict, map_keys: list[str], res_pref: str) -> dict | None:
    for mk in map_keys:
        node = files_json.get(mk)
        if not isinstance(node, dict):
            continue
        for res in [res_pref, "2k", "1k"]:
            res_node = node.get(res)
            if not isinstance(res_node, dict):
                continue
            for fmt in ["png", "jpg"]:
                fmt_node = res_node.get(fmt)
                if isinstance(fmt_node, dict) and "url" in fmt_node:
                    return fmt_node
    return None


def download_pbr_asset(asset_id: str, res_pref: str, fallback_id: str | None) -> None:
    out_dir = PBR_DIR / asset_id
    if (out_dir / "albedo.png").exists() and (out_dir / "normal.png").exists() and (out_dir / "rough.png").exists():
        print(f"[skip] PBR already present: {asset_id}")
        return

    candidates = [asset_id] + ([fallback_id] if fallback_id else [])
    for cid in candidates:
        try:
            print(f"[fetch] Poly Haven PBR: {cid} ({res_pref})...")
            data = http_get_json(f"https://api.polyhaven.com/files/{cid}")
            albedo_e = _pick_map_entry(data, ["Diffuse", "col", "Albedo"], res_pref)
            normal_e = _pick_map_entry(data, ["nor_gl", "Normal"], res_pref)
            rough_e = _pick_map_entry(data, ["Rough", "rough_ao"], res_pref)
            ao_e = _pick_map_entry(data, ["AO", "ao"], res_pref)

            if not (albedo_e and normal_e and rough_e):
                raise RuntimeError(f"Missing required maps for {cid} (keys={list(data.keys())[:10]})")

            out_dir.mkdir(parents=True, exist_ok=True)
            save_image_bytes_as_png(http_get(albedo_e["url"]), out_dir / "albedo.png")
            save_image_bytes_as_png(http_get(normal_e["url"]), out_dir / "normal.png")
            save_image_bytes_as_png(http_get(rough_e["url"]), out_dir / "rough.png")
            if ao_e:
                save_image_bytes_as_png(http_get(ao_e["url"]), out_dir / "ao.png")
            else:
                # Try ARM channel G=rough, R=ao if available
                arm_e = _pick_map_entry(data, ["arm"], res_pref)
                if arm_e:
                    arm_img = Image.open(io.BytesIO(http_get(arm_e["url"]))).convert("RGB")
                    arm_img.split()[0].save(out_dir / "ao.png", format="PNG")
                else:
                    w, h = Image.open(out_dir / "albedo.png").size
                    Image.new("L", (w, h), 255).save(out_dir / "ao.png", format="PNG")
            print(f"  [ok] saved {cid} -> {out_dir}")
            return
        except Exception as e:
            print(f"  [warn] failed {cid}: {e}")

    synthesize_pbr_fallback(asset_id, out_dir, 1024)


def download_gltf_asset(asset_id: str) -> None:
    out_dir = PROPS_DIR / asset_id
    gltf_path = out_dir / f"{asset_id}.gltf"
    if gltf_path.exists() and gltf_path.stat().st_size > 1000:
        print(f"[skip] glTF already present: {asset_id}")
        return

    try:
        print(f"[fetch] Poly Haven glTF prop: {asset_id} (1k)...")
        data = http_get_json(f"https://api.polyhaven.com/files/{asset_id}")
        gltf_root = data.get("gltf", {})
        entry = None
        for res in ["1k", "2k"]:
            cand = gltf_root.get(res, {}).get("gltf")
            if isinstance(cand, dict) and "url" in cand:
                entry = cand
                break
        if not entry:
            raise RuntimeError(f"No glTF 1k/2k entry found (keys={list(gltf_root.keys())})")

        out_dir.mkdir(parents=True, exist_ok=True)
        # Main .gltf file
        main_bytes = http_get(entry["url"], timeout=45)
        gltf_path.write_bytes(main_bytes)

        # ALL included subfiles (.bin + textures preserving relative paths!)
        includes = entry.get("include", {})
        if isinstance(includes, dict):
            for rel_path, info in includes.items():
                if not isinstance(info, dict) or "url" not in info:
                    continue
                dest = out_dir / rel_path
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes(http_get(info["url"], timeout=45))
        print(f"  [ok] saved {asset_id}.gltf + {len(includes) if isinstance(includes, dict) else 0} includes -> {out_dir}")
    except Exception as e:
        print(f"  [warn] glTF download failed for {asset_id}: {e} (procedural fallback will be used)")


# ---------------------------------------------------------------------------
# GOTHIC STAINED-GLASS ROSE WINDOW (1024x1024 RGBA + Emission)
# ---------------------------------------------------------------------------
def generate_rose_window() -> None:
    albedo_path = PBR_DIR / "rose_window_stained_glass.png"
    emis_path = PBR_DIR / "rose_window_emission.png"
    print("[gen] Crafting Gothic Dark-Fantasy Stained-Glass Rose Window (1024x1024 RGBA + emission)...")

    S = 2048
    cx = cy = S // 2
    R = int(S * 0.475)

    # Coordinate grids for rich analytical cathedral leaded glass & radial vignette
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    dx = (xx - cx) / float(R)
    dy = (yy - cy) / float(R)
    rad = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    # Multi-scale mottled antique glass noise (fast 512 -> upsampled to 2048)
    mottle1_s = _tileable_fbm(512, 5, seed=313)
    mottle2_s = _tileable_fbm(512, 4, seed=907)
    mottle1 = np.array(Image.fromarray((mottle1_s * 255).astype(np.uint8), "L").resize((S, S), Image.Resampling.BILINEAR), dtype=np.float32) / 255.0
    mottle2 = np.array(Image.fromarray((mottle2_s * 255).astype(np.uint8), "L").resize((S, S), Image.Resampling.BILINEAR), dtype=np.float32) / 255.0
    glass_mottle = 0.50 + mottle1 * 0.55 + mottle2 * 0.25

    alb = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    emi = Image.new("RGB", (S, S), (0, 0, 0))
    da = ImageDraw.Draw(alb)
    de = ImageDraw.Draw(emi)

    # Deep cathedral stone backing
    da.ellipse((cx - R, cy - R, cx + R, cy + R), fill=(14, 16, 22, 255))

    # Moody dark-fantasy Chartres palette (sapphire, oxblood ruby, antique amber, arctic slate)
    jewel_palette = [
        (22, 58, 138),   # deep Chartres sapphire
        (128, 18, 30),   # oxblood cathedral ruby
        (158, 92, 24),   # burnished sanctuary amber
        (24, 86, 112),   # arctic winter teal
        (86, 20, 44),    # dark wine crimson
        (126, 62, 18),   # hearth soot-gold
    ]

    num_petals = 12
    # Shattered openings framing the northern aurora/eclipse!
    shattered_petals = {8, 9, 10}  # upper broken arch section

    for i in range(num_petals):
        a0 = (i / num_petals) * 360.0
        a1 = ((i + 1) / num_petals) * 360.0
        a_mid = math.radians((a0 + a1) * 0.5)
        col = jewel_palette[i % len(jewel_palette)]
        col_in = jewel_palette[(i + 3) % len(jewel_palette)]

        if i in shattered_petals:
            # Jagged broken glass edge teeth clinging to the iron mullion frame
            rng = np.random.default_rng(100 + i)
            for sgn in (-1.0, 1.0):
                base_a = math.radians(a0 if sgn < 0 else a1)
                pts = [
                    (cx + math.cos(base_a) * R * 0.42, cy + math.sin(base_a) * R * 0.42),
                    (cx + math.cos(base_a) * R * 0.96, cy + math.sin(base_a) * R * 0.96),
                    (cx + math.cos(base_a - sgn * 0.14) * R * 0.95, cy + math.sin(base_a - sgn * 0.14) * R * 0.95),
                    (cx + math.cos(base_a - sgn * rng.uniform(0.05, 0.11)) * R * rng.uniform(0.68, 0.80),
                     cy + math.sin(base_a - sgn * rng.uniform(0.05, 0.11)) * R * rng.uniform(0.68, 0.80)),
                    (cx + math.cos(base_a - sgn * 0.04) * R * 0.52, cy + math.sin(base_a - sgn * 0.04) * R * 0.52),
                ]
                da.polygon(pts, fill=(col[0], col[1], col[2], 210))
                de.polygon(pts, fill=(int(col[0] * 0.85), int(col[1] * 0.85), int(col[2] * 0.85)))
            continue

        # Outer & middle leaded lancet wedges
        da.pieslice((cx - R * 0.95, cy - R * 0.95, cx + R * 0.95, cy + R * 0.95), a0 + 1.2, a1 - 1.2, fill=(*col, 238))
        de.pieslice((cx - R * 0.95, cy - R * 0.95, cx + R * 0.95, cy + R * 0.95), a0 + 1.2, a1 - 1.2, fill=col)

        da.pieslice((cx - R * 0.67, cy - R * 0.67, cx + R * 0.67, cy + R * 0.67), a0 + 1.6, a1 - 1.6, fill=(*col_in, 242))
        de.pieslice((cx - R * 0.67, cy - R * 0.67, cx + R * 0.67, cy + R * 0.67), a0 + 1.6, a1 - 1.6, fill=col_in)

        # Pointed gothic trefoil quatrefoil lobe inside outer bay
        mx = cx + math.cos(a_mid) * (R * 0.80)
        my = cy + math.sin(a_mid) * (R * 0.80)
        t_col = (min(255, int(col[0] * 1.45 + 18)), min(255, int(col[1] * 1.35 + 12)), min(255, int(col[2] * 1.3 + 12)))
        for k in range(3):
            ka = a_mid + (k - 1) * 1.05
            lx = mx + math.cos(ka) * (R * 0.042)
            ly = my + math.sin(ka) * (R * 0.042)
            lr = R * 0.056
            da.ellipse((lx - lr, ly - lr, lx + lr, ly + lr), fill=(*t_col, 245))
            de.ellipse((lx - lr, ly - lr, lx + lr, ly + lr), fill=t_col)

        # Slender inner lancet diamond
        ix = cx + math.cos(a_mid) * (R * 0.48)
        iy = cy + math.sin(a_mid) * (R * 0.48)
        perp = a_mid + math.pi * 0.5
        dpts = [
            (ix + math.cos(a_mid) * R * 0.13, iy + math.sin(a_mid) * R * 0.13),
            (ix + math.cos(perp) * R * 0.062, iy + math.sin(perp) * R * 0.062),
            (ix - math.cos(a_mid) * R * 0.13, iy - math.sin(a_mid) * R * 0.13),
            (ix - math.cos(perp) * R * 0.062, iy - math.sin(perp) * R * 0.062),
        ]
        i_col = (198, 128, 36) if i % 2 == 0 else (48, 118, 188)
        da.polygon(dpts, fill=(*i_col, 248))
        de.polygon(dpts, fill=i_col)

    # Central crimson-iron gothic rose oculus with ornate 12-ray snowflake tracery
    r_oc = int(R * 0.27)
    da.ellipse((cx - r_oc, cy - r_oc, cx + r_oc, cy + r_oc), fill=(116, 16, 26, 248))
    de.ellipse((cx - r_oc, cy - r_oc, cx + r_oc, cy + r_oc), fill=(148, 22, 32))

    # Inner amber glow core
    r_core = int(R * 0.11)
    da.ellipse((cx - r_core, cy - r_core, cx + r_core, cy + r_core), fill=(196, 122, 28, 250))
    de.ellipse((cx - r_core, cy - r_core, cx + r_core, cy + r_core), fill=(212, 134, 34))

    # Apply realistic leaded-glass mottling, concentric lead bands & grime vignette via NumPy
    alb_arr = np.array(alb, dtype=np.float32)
    emi_arr = np.array(emi, dtype=np.float32)

    # Fine diagonal diamond lead-came lattice mask (0=dark lead line, 1=glass)
    lead_u = np.abs(np.sin((dx * 22.0 + dy * 22.0) * math.pi))
    lead_v = np.abs(np.sin((dx * 22.0 - dy * 22.0) * math.pi))
    lead_grid = np.clip((np.minimum(lead_u, lead_v) - 0.06) / 0.06, 0.0, 1.0)
    # Concentric radial grime & outer shadow falloff
    vignette = np.clip(1.08 - np.power(np.clip(rad, 0.0, 1.0), 2.4) * 0.45, 0.35, 1.05)
    frost_dust = np.clip((mottle1 - 0.65) * 2.2, 0.0, 1.0) * np.clip(rad - 0.45, 0.0, 1.0) * 0.35

    for c in range(3):
        glass_c = alb_arr[:, :, c] * glass_mottle * vignette * (0.28 + 0.72 * lead_grid)
        alb_arr[:, :, c] = np.clip(glass_c + frost_dust * 185.0, 0, 255)
        emi_arr[:, :, c] = np.clip(emi_arr[:, :, c] * glass_mottle * vignette * lead_grid, 0, 255)

    alb = Image.fromarray(alb_arr.astype(np.uint8), "RGBA")
    emi = Image.fromarray(emi_arr.astype(np.uint8), "RGB")
    da = ImageDraw.Draw(alb)
    de = ImageDraw.Draw(emi)

    # Heavy blackened gothic stonework & wrought-iron tracery (sharp dark silhouettes!)
    iron = (16, 17, 22, 255)
    no_emit = (0, 0, 0)

    for ring_r, lw in [(0.982, 58), (0.915, 22), (0.675, 28), (0.31, 30), (0.14, 16)]:
        rr = int(R * ring_r)
        da.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), outline=iron, width=lw)
        de.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), outline=no_emit, width=lw)

    for i in range(num_petals):
        a = (i / num_petals) * math.tau
        a_mid = a + math.pi / num_petals
        p_in = (cx + math.cos(a) * R * 0.14, cy + math.sin(a) * R * 0.14)
        p_out = (cx + math.cos(a) * R * 0.99, cy + math.sin(a) * R * 0.99)
        da.line([p_in, p_out], fill=iron, width=26)
        de.line([p_in, p_out], fill=no_emit, width=26)

        # Delicate trefoil framing rings
        mx = cx + math.cos(a_mid) * (R * 0.80)
        my = cy + math.sin(a_mid) * (R * 0.80)
        for k in range(3):
            ka = a_mid + (k - 1) * 1.05
            lx = mx + math.cos(ka) * (R * 0.042)
            ly = my + math.sin(ka) * (R * 0.042)
            lr = R * 0.058
            da.ellipse((lx - lr, ly - lr, lx + lr, ly + lr), outline=iron, width=10)
            de.ellipse((lx - lr, ly - lr, lx + lr, ly + lr), outline=no_emit, width=10)

        # Inner diamond iron rim
        ix = cx + math.cos(a_mid) * (R * 0.48)
        iy = cy + math.sin(a_mid) * (R * 0.48)
        perp = a_mid + math.pi * 0.5
        dpts = [
            (ix + math.cos(a_mid) * R * 0.135, iy + math.sin(a_mid) * R * 0.135),
            (ix + math.cos(perp) * R * 0.066, iy + math.sin(perp) * R * 0.066),
            (ix - math.cos(a_mid) * R * 0.135, iy - math.sin(a_mid) * R * 0.135),
            (ix - math.cos(perp) * R * 0.066, iy - math.sin(perp) * R * 0.066),
        ]
        da.polygon(dpts, outline=iron, width=10)
        de.polygon(dpts, outline=no_emit, width=10)

    # Clear truly shattered alpha openings cleanly between iron mullions
    for i in shattered_petals:
        a_mid = ((i + 0.5) / num_petals) * math.tau
        hole_pts = []
        rng = np.random.default_rng(404 + i)
        for k in range(12):
            t = k / 12.0 * math.tau
            da_k = a_mid + math.cos(t) * 0.17
            rad_k = R * (0.68 + 0.18 * math.sin(t) + rng.uniform(-0.04, 0.04))
            hole_pts.append((cx + math.cos(da_k) * rad_k, cy + math.sin(da_k) * rad_k))
        da.polygon(hole_pts, fill=(0, 0, 0, 0))
        de.polygon(hole_pts, fill=(0, 0, 0))

    # Crisp circular outer alpha mask so corners are 100% transparent
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).ellipse((cx - R, cy - R, cx + R, cy + R), fill=255)
    alb_alpha = np.array(alb.split()[3], dtype=np.uint8)
    mask_arr = np.array(mask, dtype=np.uint8)
    alb.putalpha(Image.fromarray(np.minimum(alb_alpha, mask_arr), "L"))

    emi = emi.filter(ImageFilter.GaussianBlur(radius=2))

    alb_final = alb.resize((1024, 1024), Image.Resampling.LANCZOS)
    emi_final = emi.resize((1024, 1024), Image.Resampling.LANCZOS)
    PBR_DIR.mkdir(parents=True, exist_ok=True)
    alb_final.save(albedo_path, format="PNG")
    emi_final.save(emis_path, format="PNG")
    print(f"  [ok] saved {albedo_path} and {emis_path}")


def main() -> int:
    PBR_DIR.mkdir(parents=True, exist_ok=True)
    PROPS_DIR.mkdir(parents=True, exist_ok=True)

    for aid, res_pref, fallback in PBR_ASSETS:
        download_pbr_asset(aid, res_pref, fallback)

    for gid in GLTF_ASSETS:
        download_gltf_asset(gid)

    generate_rose_window()
    print("[done] All world PBR textures, props, and stained-glass rose window ready!")
    return 0


if __name__ == "__main__":
    sys.exit(main())
