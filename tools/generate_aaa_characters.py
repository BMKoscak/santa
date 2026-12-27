"""Generate seamless 1024x1024 PBR texture sets for Saint Nicholas & Pilgrim Knight.

Outputs OpenGL tangent-space normal maps (+Y up), sRGB albedo maps, linear roughness,
and linear metallic maps into `assets/textures/characters/`.

Sets:
  - gothic_steel_*
  - crimson_frost_iron_*
  - chainmail_*
  - woven_cloak_*
  - wolf_fur_*
"""

from __future__ import annotations

import os
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

SIZE = 1024
OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "textures" / "characters"


def _periodic_fbm(
    size: int,
    octaves: list[tuple[float, float]],
    seed: int,
    aniso_xy: tuple[float, float] = (1.0, 1.0),
) -> np.ndarray:
    """Truly seamless multi-octave Gaussian-filtered white noise (mode='wrap')."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((size, size), dtype=np.float32)
    total_w = 0.0
    ax, ay = aniso_xy
    for sigma, weight in octaves:
        n = rng.standard_normal((size, size)).astype(np.float32)
        layer = gaussian_filter(n, sigma=(sigma * ay, sigma * ax), mode="wrap")
        std = float(np.std(layer))
        if std > 1e-6:
            layer /= std
        acc += layer * weight
        total_w += weight
    if total_w > 0.0:
        acc /= total_w
    lo, hi = float(np.percentile(acc, 1.0)), float(np.percentile(acc, 99.0))
    return np.clip((acc - lo) / max(hi - lo, 1e-6), 0.0, 1.0)


def _height_to_normal_gl(height: np.ndarray, strength: float = 4.0) -> np.ndarray:
    """Convert periodic heightmap [0,1] into OpenGL tangent-space normal map uint8 RGB."""
    dh_dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    # In image coords row increases downward; OpenGL +Y points UP -> negate row derivative
    dh_dy = -(np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -dh_dx
    ny = -dh_dy
    # Verify: on bottom edge of a bump h[r+1] < h[r-1] => dh_dy > 0 => ny < 0 (points down). Correct!
    nz = np.ones_like(height, dtype=np.float32)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack(
        [
            (nx * inv_len) * 0.5 + 0.5,
            (ny * inv_len) * 0.5 + 0.5,
            (nz * inv_len) * 0.5 + 0.5,
        ],
        axis=-1,
    )
    return np.clip(rgb * 255.0, 0.0, 255.0).astype(np.uint8)


def _save_set(
    name: str,
    albedo: np.ndarray,
    height: np.ndarray,
    roughness: np.ndarray,
    metallic: np.ndarray,
    normal_strength: float,
) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    alb_u8 = np.clip(albedo * 255.0, 0.0, 255.0).astype(np.uint8)
    rgh_u8 = np.clip(roughness * 255.0, 0.0, 255.0).astype(np.uint8)
    met_u8 = np.clip(metallic * 255.0, 0.0, 255.0).astype(np.uint8)
    nrm_u8 = _height_to_normal_gl(height, strength=normal_strength)

    Image.fromarray(alb_u8, mode="RGB").save(OUT_DIR / f"{name}_albedo.png", compress_level=5)
    Image.fromarray(nrm_u8, mode="RGB").save(OUT_DIR / f"{name}_normal.png", compress_level=5)
    Image.fromarray(rgh_u8, mode="L").save(OUT_DIR / f"{name}_roughness.png", compress_level=5)
    Image.fromarray(met_u8, mode="L").save(OUT_DIR / f"{name}_metallic.png", compress_level=5)
    print(f"  [ok] {name}: albedo/normal/roughness/metallic (1024x1024)")


def _make_uv(size: int) -> tuple[np.ndarray, np.ndarray]:
    lin = np.linspace(0.0, 1.0, size, endpoint=False, dtype=np.float32)
    return np.meshgrid(lin, lin)


def _lerp3(a: np.ndarray | tuple[float, float, float], b: np.ndarray | tuple[float, float, float], t: np.ndarray) -> np.ndarray:
    av = np.asarray(a, dtype=np.float32)
    bv = np.asarray(b, dtype=np.float32)
    return av + (bv - av) * t[..., None]


def generate_gothic_steel() -> None:
    u, v = _make_uv(SIZE)
    tau = 2.0 * np.pi

    # Hammered steel dimples + Damascus wavy grain + fine brushed anisotropy
    macro = _periodic_fbm(SIZE, [(48, 0.45), (20, 0.35), (8, 0.20)], seed=101)
    warp_x = _periodic_fbm(SIZE, [(36, 0.6), (14, 0.4)], seed=102)
    warp_y = _periodic_fbm(SIZE, [(36, 0.6), (14, 0.4)], seed=103)
    damascus = 0.5 + 0.5 * np.sin(
        tau * (u * 5.0 + v * 3.0) + 6.0 * (warp_x - 0.5) + 4.0 * (warp_y - 0.5)
    )
    damascus_fine = 0.5 + 0.5 * np.sin(
        tau * (u * 14.0 - v * 9.0) + 8.5 * (macro - 0.5)
    )
    brush = _periodic_fbm(SIZE, [(1.2, 0.55), (3.0, 0.45)], seed=104, aniso_xy=(12.0, 0.6))
    scratches = _periodic_fbm(SIZE, [(0.8, 0.6), (1.8, 0.4)], seed=105, aniso_xy=(18.0, 0.45))
    scratches_mask = np.clip((scratches - 0.72) / 0.22, 0.0, 1.0)
    # Subtle hammered steel micro-pitting (gentle dark patina, never speckled granite)
    pits = np.clip((_periodic_fbm(SIZE, [(3.5, 0.55), (9.0, 0.45)], seed=106) - 0.78) / 0.22, 0.0, 1.0) * 0.45

    # Subtle gothic filigree diamond tracery & border rivets (tileable 4x4 motif)
    tx = (u * 4.0) % 1.0
    ty = (v * 4.0) % 1.0
    d1 = np.abs(np.abs(tx - 0.5) + np.abs(ty - 0.5) - 0.44)
    d2 = np.abs(np.abs(tx - 0.5) + np.abs(ty - 0.5) - 0.35)
    filigree = np.clip(1.0 - d1 / 0.015, 0.0, 1.0) * 0.45 + np.clip(1.0 - d2 / 0.010, 0.0, 1.0) * 0.32
    # Ornate quatrefoil rosette at diamond centers
    rc = np.sqrt((tx - 0.5) ** 2 + (ty - 0.5) ** 2)
    ang = np.arctan2(ty - 0.5, tx - 0.5)
    petal = np.abs(rc - (0.095 + 0.032 * np.cos(4.0 * ang)))
    rosette = np.clip(1.0 - petal / 0.012, 0.0, 1.0) * 0.48
    engrave = np.clip(filigree + rosette, 0.0, 1.0) * 0.55

    # Tiny raised rivets along cell corners
    rx = ((u * 8.0) % 1.0) - 0.5
    ry = ((v * 8.0) % 1.0) - 0.5
    rdist = np.sqrt(rx * rx + ry * ry)
    rivet = np.clip(1.0 - np.abs(rdist) / 0.09, 0.0, 1.0) ** 1.6
    # Only show rivets along diamond horizontal/vertical bands
    band_mask = np.clip(1.0 - np.minimum(np.abs(tx - 0.5), np.abs(ty - 0.5)) / 0.06, 0.0, 1.0)
    rivet = rivet * (band_mask * 0.85)

    # Color: cool gunmetal hammered steel with dark filigree patina & bright scratches
    dark_steel = (0.20, 0.22, 0.26)
    mid_steel = (0.50, 0.53, 0.58)
    bright_steel = (0.76, 0.79, 0.84)
    albedo = _lerp3(dark_steel, mid_steel, 0.45 + 0.35 * damascus + 0.2 * macro)
    albedo = _lerp3(albedo, bright_steel, damascus_fine * 0.16 + brush * 0.14 + scratches_mask * 0.42 + rivet * 0.45)
    albedo = _lerp3(albedo, (0.08, 0.09, 0.11), engrave * 0.72 + pits * 0.55)

    height = (
        0.42
        + 0.18 * (macro - 0.5)
        + 0.09 * (damascus - 0.5)
        + 0.06 * (brush - 0.5)
        - 0.24 * engrave
        - 0.18 * pits
        - 0.10 * scratches_mask
        + 0.32 * rivet
    )
    height = np.clip(height, 0.0, 1.0)

    roughness = np.clip(
        0.26
        + 0.18 * (1.0 - brush)
        + 0.26 * engrave
        + 0.30 * pits
        - 0.14 * scratches_mask
        + 0.10 * (1.0 - damascus),
        0.10,
        0.82,
    )
    metallic = np.clip(0.95 - 0.32 * engrave - 0.38 * pits, 0.45, 0.98)

    _save_set("gothic_steel", albedo, height, roughness, metallic, normal_strength=6.5)


def generate_crimson_frost_iron() -> None:
    u, v = _make_uv(SIZE)
    tau = 2.0 * np.pi

    macro = _periodic_fbm(SIZE, [(44, 0.45), (18, 0.35), (7, 0.20)], seed=201)
    pitting = _periodic_fbm(SIZE, [(2.0, 0.45), (5.0, 0.35), (12.0, 0.20)], seed=202)
    enamel_var = _periodic_fbm(SIZE, [(26, 0.55), (9, 0.45)], seed=203)
    frost_noise = _periodic_fbm(SIZE, [(18, 0.35), (6, 0.40), (2.2, 0.25)], seed=204)

    # Organic hammered crimson-iron plate with subtle blackened forged veins (no wallpaper zig-zag)
    forge_warp = _periodic_fbm(SIZE, [(24, 0.55), (10, 0.45)], seed=206)
    vein_field = np.abs(_periodic_fbm(SIZE, [(14, 0.6), (6, 0.4)], seed=207) - 0.5)
    iron_vein = np.clip(1.0 - vein_field / 0.075, 0.0, 1.0) * 0.85
    # Subtle hammered plate edge patina bands along warped U/V
    edge_u = np.abs(np.sin(tau * (u * 2.0 + 0.08 * forge_warp)))
    edge_v = np.abs(np.sin(tau * (v * 2.0 - 0.08 * forge_warp)))
    iron_mask = np.clip(
        np.maximum.reduce([
            np.clip(1.0 - edge_u / 0.08, 0.0, 1.0) * 0.75,
            np.clip(1.0 - edge_v / 0.07, 0.0, 1.0) * 0.65,
            iron_vein * 0.70,
        ]),
        0.0,
        1.0,
    )
    iron_smooth = gaussian_filter(iron_mask, sigma=3.5, mode="wrap")

    # Frost rime clings organically in forged crevices & recessed iron seams
    seam_mask = np.clip((iron_smooth - 0.16) * (0.82 - iron_smooth) * 3.8, 0.0, 1.0)
    pit_mask = np.clip((0.34 - pitting) / 0.30, 0.0, 1.0) * 0.65
    frost_mask = np.clip((frost_noise * 0.82 + seam_mask * 0.38 + pit_mask * 0.24 - 0.66) / 0.30, 0.0, 1.0)
    sparkle = np.clip((_periodic_fbm(SIZE, [(1.2, 1.0)], seed=205) - 0.76) / 0.22, 0.0, 1.0) * frost_mask

    # Deep oxblood-crimson enamel with warm forged variation
    crimson_dark = (0.14, 0.025, 0.032)
    crimson_rich = (0.40, 0.058, 0.070)
    black_iron = (0.10, 0.105, 0.125)
    iron_edge = (0.30, 0.32, 0.36)
    frost_col = (0.74, 0.88, 0.98)

    albedo = _lerp3(crimson_dark, crimson_rich, 0.35 + 0.65 * enamel_var)
    wear = np.clip((macro - 0.58) / 0.38, 0.0, 1.0) * 0.38
    albedo = _lerp3(albedo, (0.52, 0.11, 0.09), wear)
    iron_col = _lerp3(black_iron, iron_edge, np.clip(pitting * 0.85 + 0.15 * np.sin(tau * u * 16.0), 0.0, 1.0))
    albedo = _lerp3(albedo, iron_col, iron_smooth * 0.88)
    albedo = _lerp3(albedo, frost_col, frost_mask * 0.72)
    albedo = _lerp3(albedo, (0.94, 0.99, 1.0), sparkle * 0.55)

    height = (
        0.34
        + 0.12 * (macro - 0.5)
        - 0.20 * pit_mask * (1.0 - frost_mask * 0.5)
        + 0.44 * iron_smooth
        + 0.12 * frost_mask
    )
    height = np.clip(height, 0.0, 1.0)

    roughness = np.clip(
        0.26 * (1.0 - iron_smooth)
        + 0.48 * iron_smooth
        + 0.22 * pit_mask
        + 0.38 * frost_mask
        - 0.28 * sparkle,
        0.14,
        0.92,
    )
    metallic = np.clip(
        0.58 * (1.0 - iron_smooth) + 0.92 * iron_smooth - 0.72 * frost_mask,
        0.04,
        0.96,
    )

    _save_set("crimson_frost_iron", albedo, height, roughness, metallic, normal_strength=7.5)


def generate_chainmail() -> None:
    """True interlocking 4-in-1 medieval steel ring heightfield, fully seamless."""
    u, v = _make_uv(SIZE)
    tiles_x = 18
    tiles_y = 22
    height = np.zeros((SIZE, SIZE), dtype=np.float32)
    ring_id = np.zeros((SIZE, SIZE), dtype=np.float32)

    r_major = 0.44
    r_tube = 0.145

    # Tile centers with staggered rows and alternating tilt angles (+/- 28 deg)
    # Sample nearest neighboring centers on periodic torus grid
    gx = u * tiles_x
    gy = v * tiles_y

    for row_off in (-1, 0, 1):
        for col_off in (-1, 0, 1):
            ri = np.floor(gy).astype(np.int32) + row_off
            stagger = (ri & 1).astype(np.float32) * 0.5
            ci = np.floor(gx - stagger).astype(np.int32) + col_off

            cx = ci.astype(np.float32) + stagger + 0.5
            cy = ri.astype(np.float32) + 0.5

            dx = gx - cx
            dy = (gy - cy) * 0.86

            # Alternating lean direction gives true woven 4-in-1 overlap
            parity = np.where((ri & 1) == 0, 1.0, -1.0).astype(np.float32)
            # Elliptical foreshortening for angled ring
            ex = dx
            ey = dy * 1.12
            dist = np.sqrt(ex * ex + ey * ey)
            ring_d = np.abs(dist - r_major)
            in_tube = np.clip(1.0 - (ring_d / r_tube) ** 2, 0.0, 1.0)
            tube_z = np.sqrt(in_tube)

            # Tilt along X so left half passes over neighbor and right half passes under
            tilt = 0.24 * parity * np.clip(ex / max(r_major, 1e-4), -1.0, 1.0)
            # Plus subtle weave wave along Y
            weave = 0.14 * parity * np.clip(ey / max(r_major, 1e-4), -1.0, 1.0)
            z = np.where(tube_z > 0.02, 0.30 + 0.52 * tube_z + tilt + weave, 0.0)

            better = z > height
            height = np.where(better, z, height)
            seed_val = ((ri * 73 + ci * 197) & 31).astype(np.float32) / 31.0
            ring_id = np.where(better, seed_val, ring_id)

    height = np.clip(height, 0.0, 1.0)
    grime = _periodic_fbm(SIZE, [(18, 0.5), (6, 0.35), (2.5, 0.15)], seed=301)
    ring_mask = np.clip((height - 0.12) / 0.18, 0.0, 1.0)
    ridge = np.clip((height - 0.48) / 0.42, 0.0, 1.0)

    gap_col = (0.04, 0.04, 0.05)
    oiled_iron = (0.22, 0.23, 0.26)
    bright_ring = (0.64, 0.67, 0.72)

    albedo = _lerp3(gap_col, oiled_iron, ring_mask)
    albedo = _lerp3(albedo, bright_ring, ridge * (0.65 + 0.25 * ring_id) * (1.0 - 0.32 * grime))
    # Subtle warm rust specks in crevices
    rust = np.clip((grime - 0.68) / 0.25, 0.0, 1.0) * (1.0 - ridge) * ring_mask
    albedo = _lerp3(albedo, (0.30, 0.16, 0.09), rust * 0.65)

    roughness = np.clip(0.88 * (1.0 - ring_mask) + (0.48 - 0.24 * ridge + 0.22 * grime) * ring_mask, 0.18, 0.96)
    metallic = np.clip(0.92 * ring_mask - 0.42 * rust, 0.0, 0.96)

    _save_set("chainmail", albedo, height, roughness, metallic, normal_strength=9.0)


def generate_woven_cloak() -> None:
    """Deep obsidian-charcoal wool cloak with centered antique-gold astrological sun-clock/compass sigil and frosted hem."""
    u, v = _make_uv(SIZE)
    tau = 2.0 * np.pi

    # Heavy obsidian twill wool weave
    warp = 0.5 + 0.5 * np.sin(tau * u * 128.0 + 0.35 * np.sin(tau * (u + v) * 64.0))
    weft = 0.5 + 0.5 * np.sin(tau * v * 128.0 - 0.35 * np.sin(tau * (u + v) * 64.0))
    weave = warp * 0.55 + weft * 0.45
    slub = _periodic_fbm(SIZE, [(2.0, 0.55), (5.0, 0.45)], seed=401, aniso_xy=(4.5, 1.0))
    folds = _periodic_fbm(SIZE, [(58, 0.55), (24, 0.30), (10, 0.15)], seed=402, aniso_xy=(0.65, 2.0))
    weather = _periodic_fbm(SIZE, [(42, 0.55), (18, 0.30), (6.0, 0.15)], seed=403)

    # Centered Astrological Sun-Clock / Compass Rose Sigil on the back (u=0.5, v=0.38)
    # Note: image row 0 is top (v=0), row 1 is bottom (v=1).
    dx = u - 0.50
    dy = (v - 0.38) * 1.0
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    def _ring(rad: float, width: float) -> np.ndarray:
        return np.clip(1.0 - np.abs(r - rad) / width, 0.0, 1.0)

    outer_ring = _ring(0.245, 0.008)
    inner_ring = _ring(0.195, 0.006)
    core_ring = _ring(0.088, 0.006)
    # 12 Roman-clock degree ticks between inner & outer ring
    tick_ang = np.abs(np.sin(ang * 6.0))
    tick_band = np.clip(1.0 - np.abs(r - 0.220) / 0.024, 0.0, 1.0)
    ticks = np.clip(1.0 - tick_ang / 0.10, 0.0, 1.0) * tick_band
    # 24 fine minute ticks
    mtick_band = np.clip(1.0 - np.abs(r - 0.205) / 0.010, 0.0, 1.0)
    mticks = np.clip(1.0 - np.abs(np.sin(ang * 12.0)) / 0.12, 0.0, 1.0) * mtick_band * 0.7
    # 8-pointed compass rose star rays (4 long cardinal, 4 medium diagonal)
    ray4 = np.clip(1.0 - np.abs(np.sin(ang * 2.0)) / (0.14 * np.clip(1.0 - r / 0.29, 0.15, 1.0)), 0.0, 1.0)
    ray4 *= np.clip(1.0 - (r - 0.285) / 0.018, 0.0, 1.0) * (r > 0.03)
    ray_diag = np.clip(1.0 - np.abs(np.cos(ang * 2.0)) / (0.13 * np.clip(1.0 - r / 0.22, 0.18, 1.0)), 0.0, 1.0)
    ray_diag *= np.clip(1.0 - (r - 0.205) / 0.016, 0.0, 1.0) * (r > 0.04) * 0.85
    # Central crescent-sun disc & 8-spoke wheel
    sun_disc = np.clip(1.0 - r / 0.056, 0.0, 1.0)
    crescent = np.clip(1.0 - np.sqrt((dx - 0.018) ** 2 + (dy + 0.008) ** 2) / 0.042, 0.0, 1.0)
    sun_emblem = np.clip(sun_disc - crescent * 0.82, 0.0, 1.0)
    # 12 tiny outer stars around halo
    halo_stars = np.clip(1.0 - np.abs(r - 0.285) / 0.012, 0.0, 1.0) * np.clip(1.0 - np.abs(np.sin(ang * 6.0)) / 0.18, 0.0, 1.0)
    # Ornate lower vertical stitching border & double gold hem stripe
    hem_stripe = np.clip(1.0 - np.abs(v - 0.86) / 0.009, 0.0, 1.0) + np.clip(1.0 - np.abs(v - 0.895) / 0.006, 0.0, 1.0) * 0.8
    side_trim = np.clip(1.0 - np.abs(np.abs(u - 0.5) - 0.44) / 0.009, 0.0, 1.0) * 0.72

    gold_sigil = np.clip(
        np.maximum.reduce([outer_ring, inner_ring, core_ring, ticks, mticks, ray4, ray_diag, sun_emblem, halo_stars, hem_stripe, side_trim]),
        0.0,
        1.0,
    )
    # Subtle cloth wear across the gold thread so it looks authentically antique & embroidered
    gold_wear = 0.65 + 0.35 * weave
    gold_sigil_worn = np.clip(gold_sigil * (0.78 + 0.26 * (1.0 - weather * 0.4)), 0.0, 1.0)

    # Frosted snowy hem creeping upward from v=0.70..1.0
    frost_noise = _periodic_fbm(SIZE, [(18, 0.5), (6.0, 0.32), (2.2, 0.18)], seed=404)
    frost_hem = np.clip(((v - 0.66) * 2.8 + (frost_noise - 0.48) * 1.15), 0.0, 1.0) ** 1.35
    # Gentle upper-back ash dusting
    ash_wisp = (np.clip((weather - 0.58) / 0.42, 0.0, 1.0) ** 1.7) * 0.24

    obsidian = (0.045, 0.048, 0.062)
    charcoal = (0.095, 0.098, 0.122)
    gold_dark = (0.56, 0.40, 0.16)
    gold_bright = (0.94, 0.76, 0.36)
    frost_col = (0.76, 0.86, 0.96)

    albedo = _lerp3(obsidian, charcoal, 0.28 + 0.55 * folds + 0.18 * weave * slub)
    albedo = _lerp3(albedo, (0.28, 0.29, 0.34), ash_wisp)
    gold_col = _lerp3(gold_dark, gold_bright, gold_wear * (0.65 + 0.35 * slub))
    albedo = _lerp3(albedo, gold_col, gold_sigil_worn * 0.95)
    albedo = _lerp3(albedo, frost_col, frost_hem * 0.78)

    height = np.clip(
        0.28 + 0.24 * weave + 0.12 * (slub - 0.5) + 0.16 * (folds - 0.5) + 0.42 * gold_sigil_worn + 0.10 * frost_hem,
        0.0,
        1.0,
    )
    roughness = np.clip(
        0.88 - 0.56 * gold_sigil_worn + 0.08 * (1.0 - weave) - 0.10 * frost_hem,
        0.24,
        0.97,
    )
    metallic = np.clip(0.88 * gold_sigil_worn, 0.0, 0.90)

    _save_set("woven_cloak", albedo, height, roughness, metallic, normal_strength=5.8)


def generate_crimson_velvet_coat() -> None:
    """Rich deep-crimson heavy velvet weave with ornate gold-and-ember runic hem embroidery."""
    u, v = _make_uv(SIZE)
    tau = 2.0 * np.pi

    nap = _periodic_fbm(SIZE, [(1.4, 0.5), (3.5, 0.35), (8.0, 0.15)], seed=601, aniso_xy=(2.2, 0.75))
    folds = _periodic_fbm(SIZE, [(52, 0.55), (20, 0.30), (8.0, 0.15)], seed=602, aniso_xy=(0.70, 2.0))
    soot = _periodic_fbm(SIZE, [(34, 0.6), (12, 0.4)], seed=603)
    weave = (0.5 + 0.5 * np.sin(tau * u * 160.0)) * 0.5 + (0.5 + 0.5 * np.sin(tau * v * 160.0)) * 0.5

    # Ornate repeating gold-and-ember runic hem border along bottom (v=0.72..0.95) and lapel edge
    border_band = np.clip(1.0 - np.abs(v - 0.84) / 0.095, 0.0, 1.0)
    trim_top = np.clip(1.0 - np.abs(v - 0.745) / 0.010, 0.0, 1.0)
    trim_bot = np.clip(1.0 - np.abs(v - 0.935) / 0.012, 0.0, 1.0)
    # Nordic geometric runes & scrollwork repeating 10x across U inside border band
    tx = (u * 10.0) % 1.0
    ty = (v - 0.76) / 0.16
    in_ty = (ty >= 0.0) & (ty <= 1.0)
    dia = np.abs(np.abs(tx - 0.5) + np.abs(ty - 0.5) - 0.38)
    rune_dia = np.clip(1.0 - dia / 0.055, 0.0, 1.0) * in_ty.astype(np.float32)
    rune_v = np.clip(1.0 - np.abs(tx - 0.5) / 0.045, 0.0, 1.0) * np.clip(1.0 - np.abs(ty - 0.5) / 0.36, 0.0, 1.0)
    rune_x = np.clip(1.0 - np.abs(np.abs(tx - 0.5) - np.abs(ty - 0.5) * 0.65) / 0.042, 0.0, 1.0) * np.clip(1.0 - np.abs(ty - 0.5) / 0.28, 0.0, 1.0)
    embroidery = np.clip(np.maximum.reduce([trim_top, trim_bot, rune_dia, rune_v * 0.9, rune_x * 0.7]), 0.0, 1.0)

    # Subtle damask velvet floral diamond motif across body
    bx = (u * 6.0) % 1.0
    by = (v * 6.0) % 1.0
    bd = np.abs(np.abs(bx - 0.5) + np.abs(by - 0.5) - 0.42)
    damask = np.clip(1.0 - bd / 0.032, 0.0, 1.0) * (1.0 - border_band * 0.8) * 0.35

    crimson_shadow = (0.14, 0.018, 0.025)
    crimson_velvet = (0.40, 0.042, 0.052)
    crimson_sheen = (0.58, 0.095, 0.092)
    gold_emb = (0.86, 0.62, 0.26)
    ember_accent = (0.94, 0.36, 0.12)

    albedo = _lerp3(crimson_shadow, crimson_velvet, 0.25 + 0.62 * folds + 0.13 * nap)
    albedo = _lerp3(albedo, crimson_sheen, np.clip((nap - 0.52) * 1.6, 0.0, 1.0) * 0.38 + damask * 0.45)
    # Charred ash/soot darkening toward lower coat
    soot_mask = np.clip((soot - 0.52) * 1.4, 0.0, 1.0) * (0.28 + 0.42 * v)
    albedo = _lerp3(albedo, (0.08, 0.05, 0.055), soot_mask * 0.65)
    # Ornate gold & ember thread overlay
    emb_col = _lerp3(gold_emb, ember_accent, np.clip(rune_x + rune_v * 0.4, 0.0, 1.0) * 0.55)
    albedo = _lerp3(albedo, emb_col, embroidery * 0.94)

    height = np.clip(0.32 + 0.22 * weave + 0.16 * (nap - 0.5) + 0.14 * (folds - 0.5) + 0.12 * damask + 0.40 * embroidery, 0.0, 1.0)
    roughness = np.clip(0.82 - 0.14 * nap - 0.50 * embroidery + 0.08 * soot_mask, 0.24, 0.96)
    metallic = np.clip(0.80 * embroidery, 0.0, 0.85)

    _save_set("crimson_velvet_coat", albedo, height, roughness, metallic, normal_strength=5.6)


def generate_burlap_sack() -> None:
    """Coarse stitched hemp/burlap sack weave with heavy vertical seam & rope-stitch relief."""
    u, v = _make_uv(SIZE)
    tau = 2.0 * np.pi

    # Coarse chunky over-under basket weave (hemp strands)
    freq = 44.0
    wu = np.sin(tau * u * freq)
    wv = np.sin(tau * v * freq)
    jitter = _periodic_fbm(SIZE, [(12, 0.6), (4.0, 0.4)], seed=701)
    strand_u = np.clip(0.5 + 0.5 * np.sin(tau * (u * freq + 0.06 * jitter)), 0.0, 1.0) ** 0.65
    strand_v = np.clip(0.5 + 0.5 * np.sin(tau * (v * freq - 0.06 * jitter)), 0.0, 1.0) ** 0.65
    checker = ((np.floor(u * freq) + np.floor(v * freq)) % 2.0) > 0.5
    hemp_h = np.where(checker, strand_u * 0.85 + strand_v * 0.25, strand_v * 0.85 + strand_u * 0.25)

    # Heavy coarse stitching seam down the center & bottom
    seam_line = np.clip(1.0 - np.abs(u - 0.5) / 0.022, 0.0, 1.0)
    stitch_dash = np.clip(np.sin(tau * v * 18.0) * 1.4, 0.0, 1.0)
    stitch = np.clip(1.0 - np.abs(np.abs(u - 0.5) - 0.020) / 0.014, 0.0, 1.0) * stitch_dash
    grime = _periodic_fbm(SIZE, [(38, 0.55), (14, 0.30), (4.5, 0.15)], seed=702)
    soot_patch = np.clip((grime - 0.48) / 0.45, 0.0, 1.0)

    gap_col = (0.11, 0.082, 0.055)
    hemp_mid = (0.38, 0.29, 0.19)
    hemp_hi = (0.54, 0.43, 0.29)
    cord_col = (0.24, 0.18, 0.12)

    albedo = _lerp3(gap_col, hemp_mid, np.clip(hemp_h * 1.15, 0.0, 1.0))
    albedo = _lerp3(albedo, hemp_hi, np.clip((hemp_h - 0.55) * 1.8, 0.0, 1.0) * (0.55 + 0.45 * jitter))
    albedo = _lerp3(albedo, (0.12, 0.095, 0.075), soot_patch * 0.52 + seam_line * 0.45)
    albedo = _lerp3(albedo, cord_col, stitch * 0.85)

    height = np.clip(0.18 + 0.62 * hemp_h - 0.22 * seam_line + 0.36 * stitch + 0.10 * (jitter - 0.5), 0.0, 1.0)
    roughness = np.clip(0.95 - 0.10 * hemp_h, 0.78, 0.99)
    metallic = np.zeros_like(height, dtype=np.float32)

    _save_set("burlap_sack", albedo, height, roughness, metallic, normal_strength=7.8)


def generate_wolf_fur() -> None:
    """Directional layered silver-white wolf fur with deep dark undercoat."""
    u, v = _make_uv(SIZE)
    tau = 2.0 * np.pi

    # Layered anisotropic hair streaks flowing vertically along +V
    warp = _periodic_fbm(SIZE, [(28, 0.65), (12, 0.35)], seed=501, aniso_xy=(1.5, 2.2))
    # Create coarse clumps, medium tufts, and crisp fine guard hairs
    coarse = _periodic_fbm(SIZE, [(4.5, 0.55), (11.0, 0.45)], seed=502, aniso_xy=(0.45, 5.5))
    medium = _periodic_fbm(SIZE, [(1.6, 0.60), (3.2, 0.40)], seed=503, aniso_xy=(0.35, 9.5))
    fine = _periodic_fbm(SIZE, [(0.8, 0.65), (1.3, 0.35)], seed=504, aniso_xy=(0.25, 16.0))

    # Add gentle combed wave using wrapped row/col displacement
    disp_px = ((warp - 0.5) * 18.0).astype(np.int32)
    idx_x = (np.arange(SIZE)[None, :] + disp_px) % SIZE
    idx_y = np.arange(SIZE)[:, None] * np.ones((1, SIZE), dtype=np.int32)
    coarse_w = coarse[idx_y, idx_x]
    medium_w = medium[idx_y, idx_x]
    fine_w = fine[idx_y, idx_x]

    # Periodic tuft scalloped tips along V
    tip_wave = 0.5 + 0.5 * np.sin(tau * (v * 6.0 + 0.35 * coarse_w))
    height = np.clip(0.18 + 0.34 * coarse_w + 0.28 * medium_w + 0.22 * fine_w + 0.08 * tip_wave, 0.0, 1.0)
    guard_hairs = np.clip((fine_w - 0.55) / 0.35, 0.0, 1.0) * np.clip(coarse_w * 1.15, 0.0, 1.0)

    undercoat = (0.28, 0.29, 0.34)
    ash_mid = (0.60, 0.62, 0.66)
    silver_tip = (0.90, 0.92, 0.96)
    frost_tip = (0.84, 0.93, 0.99)

    albedo = _lerp3(undercoat, ash_mid, np.clip((height - 0.16) / 0.45, 0.0, 1.0))
    albedo = _lerp3(albedo, silver_tip, np.clip((height - 0.52) / 0.38, 0.0, 1.0))
    albedo = _lerp3(albedo, frost_tip, guard_hairs * 0.42)

    roughness = np.clip(0.94 - 0.24 * guard_hairs - 0.08 * coarse_w, 0.62, 0.98)
    metallic = np.zeros_like(height, dtype=np.float32)

    _save_set("wolf_fur", albedo, height, roughness, metallic, normal_strength=6.8)


def main() -> None:
    print(f"Generating 7 seamless {SIZE}x{SIZE} PBR character texture sets in {OUT_DIR} ...")
    generate_gothic_steel()
    generate_crimson_frost_iron()
    generate_chainmail()
    generate_woven_cloak()
    generate_crimson_velvet_coat()
    generate_burlap_sack()
    generate_wolf_fur()
    print("Done! Files:", len(os.listdir(OUT_DIR)))


if __name__ == "__main__":
    main()
