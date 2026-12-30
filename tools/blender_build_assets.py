"""Build AAA procedural/sculpted 3D GLB assets in Blender 5.3 for
Saint Nicholas, Lord of Ash & Frost (Godot 4.8 Forward+).

Exports into assets/models/:
  1. player_greatsword.glb   - Ashen Hearthfire Greatsword (~1.58m)
  2. santa_halberd.glb       - Cinderfrost War-Crook Halberd (~4.40m, with LanternPivot)
  3. player_knight.glb       - Pilgrim Knight Gothic Plate Set (named pivot sub-meshes)
  4. santa_boss.glb          - Saint Nicholas Hero Sculpt & Reliquary Set (named sub-meshes)
  5. sleigh_throne.glb       - The Cursed Iron Sleigh-Throne (~6.2m, facing Godot +Z)
  6. gothic_brazier.glb      - Tripod Wrought-Iron Cathedral Brazier (~1.32m to rim)
  7. cathedral_gargoyle.glb  - Weathered Stone Horned Gargoyle Sentinel (~2.4m)
  8. coiled_hearth_sword.glb - Helical Coiled Bonfire Sword (~1.95m)

Coordinate note (export_yup=True):
  Blender (X, Y, Z) -> Godot (X, Z, -Y)
  Blender +Z = Godot +Y (Up)
  Blender +Y = Godot -Z (Forward)
  Blender -Y = Godot +Z (Back)
  Blender +X = Godot +X (Right)

Run:
  blender.exe --background --python tools/blender_build_assets.py
"""

from __future__ import annotations

import math
import os
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "models"


# ---------------------------------------------------------------------------
# Scene & Material Helpers (Blender 5.3 safe)
# ---------------------------------------------------------------------------

def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_bsdf_input(bsdf, names: tuple[str, ...], value) -> None:
    for n in names:
        if n in bsdf.inputs:
            bsdf.inputs[n].default_value = value
            return


def make_mat(
    name: str,
    color: tuple[float, float, float, float],
    metallic: float = 0.0,
    roughness: float = 0.5,
    emission: tuple[float, float, float, float] | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    mat = bpy.data.materials.new(name=name)
    if mat.node_tree is None:
        mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    set_bsdf_input(bsdf, ("Base Color",), color)
    set_bsdf_input(bsdf, ("Metallic",), metallic)
    set_bsdf_input(bsdf, ("Roughness",), roughness)
    if emission is not None and emission_strength > 0.0:
        set_bsdf_input(bsdf, ("Emission Color", "Emission"), emission)
        set_bsdf_input(bsdf, ("Emission Strength",), emission_strength)
    return mat


def new_mesh_obj(
    name: str,
    bm: bmesh.types.BMesh,
    mat: bpy.types.Material | None = None,
    parent: bpy.types.Object | None = None,
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rotation: tuple[float, float, float] = (0.0, 0.0, 0.0),
    smooth: bool = True,
) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    if smooth:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    else:
        mesh.polygons.foreach_set("use_smooth", [False] * len(mesh.polygons))
    mesh.update()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = rotation
    if mat is not None:
        obj.data.materials.append(mat)
    if parent is not None:
        obj.parent = parent
    return obj


def finalize_bevel(obj: bpy.types.Object, width: float = 0.004, segments: int = 2, angle_deg: float = 35.0) -> None:
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(angle_deg)
    mod.harden_normals = False


def export_glb(filename: str) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    filepath = str(OUT_DIR / filename)
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_tangents=True,
        export_materials="EXPORT",
    )
    size_kb = os.path.getsize(filepath) / 1024.0
    print(f"  [GLB] {filename} ({size_kb:.1f} KB)")


# ---------------------------------------------------------------------------
# Procedural BMesh Geometry Primitives
# ---------------------------------------------------------------------------

def bm_lathe(
    profile: list[tuple[float, float]],
    segs: int = 28,
    squash_xy: tuple[float, float] = (1.0, 1.0),
    flute_amp: float = 0.0,
    flute_freq: int = 0,
    cap_bottom: bool = True,
    cap_top: bool = True,
    u_scale: float = 1.0,
    v_scale: float = 1.0,
    twist_total: float = 0.0,
) -> bmesh.types.BMesh:
    """Revolve a (radius, z) profile around Blender +Z with clean UVs."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    pcount = len(profile)
    arc = [0.0]
    total = 0.0
    for i in range(1, pcount):
        dr = profile[i][0] - profile[i - 1][0]
        dz = profile[i][1] - profile[i - 1][1]
        total += math.hypot(dr, dz)
        arc.append(total)
    total = max(total, 1e-4)

    rings = []
    for i, (r, z) in enumerate(profile):
        v_frac = i / max(1, pcount - 1)
        twist = twist_total * v_frac
        ring = []
        for j in range(segs):
            th = (j / segs) * math.tau + twist
            mod = 1.0 + (flute_amp * math.cos((j / segs) * math.tau * flute_freq) if flute_freq > 0 else 0.0)
            rx = r * squash_xy[0] * mod
            ry = r * squash_xy[1] * mod
            ring.append(bm.verts.new((math.sin(th) * rx, math.cos(th) * ry, z)))
        rings.append(ring)

    for i in range(pcount - 1):
        v0 = (arc[i] / total) * v_scale
        v1 = (arc[i + 1] / total) * v_scale
        r0 = rings[i]
        r1 = rings[i + 1]
        for j in range(segs):
            jn = (j + 1) % segs
            u0 = (j / segs) * u_scale
            u1 = ((j + 1) / segs) * u_scale
            f = bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u1, v0)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u0, v1)

    if cap_bottom and profile[0][0] > 0.002:
        cb = bm.verts.new((0.0, 0.0, profile[0][1]))
        rb = rings[0]
        for j in range(segs):
            jn = (j + 1) % segs
            f = bm.faces.new((cb, rb[jn], rb[j]))
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.5)

    if cap_top and profile[-1][0] > 0.002:
        ct = bm.verts.new((0.0, 0.0, profile[-1][1]))
        rt = rings[-1]
        for j in range(segs):
            jn = (j + 1) % segs
            f = bm.faces.new((ct, rt[j], rt[jn]))
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.5)

    return bm


def bezier_pts(p0: Vector, p1: Vector, p2: Vector, p3: Vector, steps: int = 16) -> list[Vector]:
    out = []
    for i in range(steps + 1):
        t = i / steps
        u = 1.0 - t
        out.append((u ** 3) * p0 + 3 * (u ** 2) * t * p1 + 3 * u * (t ** 2) * p2 + (t ** 3) * p3)
    return out


def bm_tube(
    points: list[Vector],
    radii: list[float],
    segs: int = 16,
    cap_ends: bool = True,
    braid_amp: float = 0.0,
    braid_freq: float = 0.0,
    flute_amp: float = 0.0,
    flute_freq: int = 0,
    u_scale: float = 1.0,
    v_scale: float = 1.0,
    twist_turns: float = 0.0,
) -> bmesh.types.BMesh:
    """Sweep a circular/fluted tube along 3D points using parallel transport frames."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    n = len(points)
    arc = [0.0]
    total = 0.0
    for i in range(1, n):
        total += (points[i] - points[i - 1]).length
        arc.append(total)
    total = max(total, 1e-4)

    rings = []
    prev_r = Vector((1.0, 0.0, 0.0))
    for i, p in enumerate(points):
        if i == 0:
            t_vec = (points[1] - points[0]).normalized()
        elif i == n - 1:
            t_vec = (points[-1] - points[-2]).normalized()
        else:
            t_vec = (points[i + 1] - points[i - 1]).normalized()
        if t_vec.length_squared < 1e-6:
            t_vec = Vector((0.0, 0.0, 1.0))

        if i == 0:
            ref = Vector((1.0, 0.0, 0.0)) if abs(t_vec.dot(Vector((1.0, 0.0, 0.0)))) < 0.9 else Vector((0.0, 1.0, 0.0))
            u_vec = t_vec.cross(ref).normalized()
            r_vec = u_vec.cross(t_vec).normalized()
        else:
            r_vec = prev_r - t_vec * prev_r.dot(t_vec)
            if r_vec.length_squared < 1e-6:
                ref = Vector((1.0, 0.0, 0.0)) if abs(t_vec.dot(Vector((1.0, 0.0, 0.0)))) < 0.9 else Vector((0.0, 1.0, 0.0))
                r_vec = ref.cross(t_vec).normalized()
            else:
                r_vec.normalize()
            u_vec = t_vec.cross(r_vec).normalized()
        prev_r = r_vec

        v_frac = arc[i] / total
        rad = radii[i]
        ring = []
        for j in range(segs):
            th = (j / segs) * math.tau
            mod = 1.0
            if braid_amp > 0.0 and braid_freq > 0.0:
                mod += braid_amp * math.sin(th * 3.0 + v_frac * braid_freq * math.tau)
            if flute_amp > 0.0 and flute_freq > 0:
                mod += flute_amp * math.cos(th * flute_freq + v_frac * twist_turns * math.tau)
            offset = (r_vec * math.cos(th) + u_vec * math.sin(th)) * (rad * mod)
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    for i in range(n - 1):
        v0 = (arc[i] / total) * v_scale
        v1 = (arc[i + 1] / total) * v_scale
        r0 = rings[i]
        r1 = rings[i + 1]
        for j in range(segs):
            jn = (j + 1) % segs
            u0 = (j / segs) * u_scale
            u1 = ((j + 1) / segs) * u_scale
            f = bm.faces.new((r0[j], r0[jn], r1[jn], r1[j]))
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u1, v0)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u0, v1)

    if cap_ends:
        c0 = bm.verts.new(points[0])
        for j in range(segs):
            jn = (j + 1) % segs
            f = bm.faces.new((c0, rings[0][jn], rings[0][j]))
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.0)
        ct = bm.verts.new(points[-1])
        for j in range(segs):
            jn = (j + 1) % segs
            f = bm.faces.new((ct, rings[-1][j], rings[-1][jn]))
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 1.0)

    return bm


def bm_loft(
    rings: list[list[Vector]],
    closed_ring: bool = True,
    cap_bottom: bool = True,
    cap_top: bool = True,
    u_scale: float = 1.0,
    v_scale: float = 1.0,
) -> bmesh.types.BMesh:
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    vrings = [[bm.verts.new(p) for p in r] for r in rings]
    nrings = len(vrings)
    segs = len(vrings[0])
    steps = segs if closed_ring else segs - 1
    for i in range(nrings - 1):
        v0 = (i / max(1, nrings - 1)) * v_scale
        v1 = ((i + 1) / max(1, nrings - 1)) * v_scale
        for j in range(steps):
            jn = (j + 1) % segs if closed_ring else j + 1
            u0 = (j / max(1, steps)) * u_scale
            u1 = ((j + 1) / max(1, steps)) * u_scale
            f = bm.faces.new((vrings[i][j], vrings[i][jn], vrings[i + 1][jn], vrings[i + 1][j]))
            f.loops[0][uv_layer].uv = (u0, v0)
            f.loops[1][uv_layer].uv = (u1, v0)
            f.loops[2][uv_layer].uv = (u1, v1)
            f.loops[3][uv_layer].uv = (u0, v1)

    if cap_bottom and closed_ring:
        c = sum(rings[0], Vector()) / segs
        cv = bm.verts.new(c)
        for j in range(segs):
            jn = (j + 1) % segs
            f = bm.faces.new((cv, vrings[0][jn], vrings[0][j]))
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 0.0)
    if cap_top and closed_ring:
        c = sum(rings[-1], Vector()) / segs
        cv = bm.verts.new(c)
        for j in range(segs):
            jn = (j + 1) % segs
            f = bm.faces.new((cv, vrings[-1][j], vrings[-1][jn]))
            for lp in f.loops:
                lp[uv_layer].uv = (0.5, 1.0)
    return bm


def bm_box(sx: float, sy: float, sz: float, center: tuple[float, float, float] = (0, 0, 0)) -> bmesh.types.BMesh:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(center) @ Matrix.Diagonal((sx, sy, sz, 1.0)))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for i, lp in enumerate(f.loops):
            lp[uv_layer].uv = ((i in (1, 2)), (i in (2, 3)))
    return bm


def bm_crystal(length: float, radius: float, sides: int = 6, seed: int = 1) -> bmesh.types.BMesh:
    rings = []
    for i in range(5):
        v = i / 4.0
        z = v * length
        if v < 0.16:
            taper = 0.65 + 0.35 * (v / 0.16)
        elif v > 0.60:
            taper = max(0.015, 1.0 - ((v - 0.60) / 0.40) ** 1.08)
        else:
            taper = 1.0
        ring = []
        for j in range(sides):
            th = (j / sides) * math.tau
            asym = 0.84 + 0.28 * math.sin(th * 2.0 + seed * 1.9 + v * 2.2)
            rx = radius * taper * asym
            ry = radius * taper * (0.74 + 0.22 * math.cos(th * 3.0 - seed))
            ring.append(Vector((math.sin(th) * rx, math.cos(th) * ry, z)))
        rings.append(ring)
    return bm_loft(rings, closed_ring=True, cap_bottom=True, cap_top=True)


def bm_dome_shell(
    width: float,
    depth: float,
    height: float,
    segs: int = 32,
    layers: int = 10,
    ridge_count: int = 6,
    ridge_amp: float = 0.055,
    cathedral: bool = False,
) -> bmesh.types.BMesh:
    """Create a fluted gothic pauldron shell dome."""
    rings = []
    for i in range(layers):
        v = i / (layers - 1)
        ang = -0.24 + v * (math.pi * 0.48 + 0.24)
        rr = math.cos(ang)
        zz = math.sin(ang) * height
        ring = []
        for j in range(segs):
            th = (j / segs) * math.tau
            sx = math.sin(th)
            cy = math.cos(th)
            if cathedral:
                rib = 1.0 + ridge_amp * abs(math.cos(th * ridge_count * 0.5))
                flare = 1.0 + 0.15 * ((1.0 - v) ** 2.0) * max(0.0, sx)
                peak_z = (max(0.0, 1.0 - abs(cy)) ** 2.4) * 0.18 * v
            else:
                rib = 1.0 + ridge_amp * math.cos(th * ridge_count) * (1.0 - v * 0.45)
                flare = 1.0
                peak_z = 0.0
            ring.append(Vector((sx * width * rr * rib * flare, cy * depth * rr * rib, zz + peak_z)))
        rings.append(ring)
    return bm_loft(rings, closed_ring=True, cap_bottom=False, cap_top=True)


def linear_radii(r0: float, r1: float, steps: int, bulge: float = 0.0) -> list[float]:
    return [max(0.002, r0 + (r1 - r0) * (i / steps) + math.sin((i / steps) * math.pi) * bulge) for i in range(steps + 1)]


# ---------------------------------------------------------------------------
# 1. player_greatsword.glb — Ashen Hearthfire Greatsword (~1.58m)
# ---------------------------------------------------------------------------

def build_player_greatsword() -> None:
    clear_scene()
    steel = make_mat("GreatswordSteel", (0.64, 0.67, 0.72, 1.0), metallic=0.97, roughness=0.22)
    dark_iron = make_mat("GreatswordDarkIron", (0.14, 0.15, 0.18, 1.0), metallic=0.92, roughness=0.38)
    brass = make_mat("GreatswordBrass", (0.72, 0.54, 0.25, 1.0), metallic=0.90, roughness=0.28)
    leather = make_mat("GreatswordLeather", (0.13, 0.07, 0.045, 1.0), metallic=0.05, roughness=0.78)
    ember = make_mat(
        "GreatswordEmber",
        (1.0, 0.52, 0.14, 1.0),
        metallic=0.1,
        roughness=0.2,
        emission=(1.0, 0.42, 0.06, 1.0),
        emission_strength=4.5,
    )

    # Faceted Gothic wheel-and-plummet pommel + crimson ember gem
    pommel_prof = [
        (0.004, -0.32), (0.018, -0.305), (0.042, -0.275),
        (0.052, -0.242), (0.046, -0.212), (0.028, -0.188), (0.020, -0.178),
    ]
    new_mesh_obj("Pommel", bm_lathe(pommel_prof, 16, flute_amp=0.07, flute_freq=8), dark_iron, smooth=False)
    for sy in (-1.0, 1.0):
        gem = bm_crystal(0.030, 0.018, 6, 3)
        new_mesh_obj(
            f"PommelGem_{'F' if sy > 0 else 'B'}",
            gem,
            ember,
            location=(0.0, sy * 0.036, -0.244),
            rotation=(math.radians(-90.0 * sy), 0.0, 0.0),
            smooth=False,
        )

    # Spiral-wrapped leather grip + 3 ornate brass wire collars
    grip_prof = [
        (0.020, -0.178), (0.025, -0.14), (0.023, -0.10), (0.026, -0.06),
        (0.024, -0.02), (0.027, 0.02), (0.030, 0.052),
    ]
    new_mesh_obj("Grip", bm_lathe(grip_prof, 24, squash_xy=(1.12, 0.86), flute_amp=0.06, flute_freq=3, twist_total=math.tau * 2.2), leather)
    for ci, cz in enumerate((-0.15, -0.065, 0.018)):
        cp = [(0.024, cz - 0.010), (0.033, cz), (0.024, cz + 0.010)]
        new_mesh_obj(f"GripCollar_{ci}", bm_lathe(cp, 20, squash_xy=(1.12, 0.86)), brass)

    # Guard block + S-curved Gothic quillons + pierced side rings
    gp = [(0.032, 0.048), (0.054, 0.072), (0.046, 0.098), (0.026, 0.122)]
    new_mesh_obj("CrossguardCore", bm_lathe(gp, 16, squash_xy=(1.55, 0.88)), dark_iron)
    for side in (-1.0, 1.0):
        sfx = "R" if side > 0 else "L"
        q_pts = bezier_pts(
            Vector((side * 0.035, 0.0, 0.075)),
            Vector((side * 0.14, side * 0.022, 0.068)),
            Vector((side * 0.225, side * 0.016, 0.112)),
            Vector((side * 0.268, -side * 0.010, 0.175)),
            16,
        )
        new_mesh_obj(f"Quillon_{sfx}", bm_tube(q_pts, linear_radii(0.023, 0.008, 16, 0.005), 12), dark_iron)
        # Brass terminal finial
        fin = bm_lathe([(0.006, -0.016), (0.016, 0.0), (0.005, 0.018)], 10)
        new_mesh_obj(f"QuillonFinial_{sfx}", fin, brass, location=tuple(q_pts[-1]))
        # Protective side ring
        ring_pts = bezier_pts(
            Vector((side * 0.065, 0.0, 0.076)),
            Vector((side * 0.095, side * 0.072, 0.076)),
            Vector((-side * 0.055, side * 0.072, 0.076)),
            Vector((-side * 0.065, 0.0, 0.076)),
            16,
        )
        new_mesh_obj(f"SideRing_{sfx}", bm_tube(ring_pts, linear_radii(0.009, 0.009, 16, 0.003), 10), brass)

    # Leather ricasso wrap & twin flamberge parrying lugs (Z=0.10..0.28)
    ric_prof = [(0.058, 0.10), (0.054, 0.18), (0.052, 0.25)]
    new_mesh_obj("RicassoWrap", bm_lathe(ric_prof, 16, squash_xy=(1.0, 0.36)), leather)
    for side in (-1.0, 1.0):
        l_pts = bezier_pts(
            Vector((side * 0.044, 0.0, 0.255)),
            Vector((side * 0.088, 0.0, 0.245)),
            Vector((side * 0.125, 0.0, 0.278)),
            Vector((side * 0.145, 0.0, 0.335)),
            10,
        )
        new_mesh_obj(f"ParryLug_{'R' if side > 0 else 'L'}", bm_tube(l_pts, linear_radii(0.015, 0.004, 10, 0.003), 8), dark_iron)

    # Hollow-ground diamond-section blade (Z=0.09..1.38)
    blade_rings = []
    sects = 24
    for i in range(sects + 1):
        v = i / sects
        z = 0.09 + v * 1.29
        if v < 0.80:
            t = v / 0.80
            # Subtle medieval waist + slight flare near parrying hooks
            w = 0.112 + (0.068 - 0.112) * t + math.sin(t * math.pi * 2.5) * 0.003
            th = 0.029 + (0.017 - 0.029) * t
        else:
            t = (v - 0.80) / 0.20
            w = 0.068 + (0.002 - 0.068) * (t ** 1.15)
            th = 0.017 + (0.002 - 0.017) * (t ** 1.15)
        hw = w * 0.5
        ht = th * 0.5
        # 6-point hollow-ground diamond bevel for razor edge glints
        blade_rings.append([
            Vector((-hw, 0.0, z)),
            Vector((-hw * 0.34, ht * 0.62, z)),
            Vector((0.0, ht, z)),
            Vector((hw * 0.34, ht * 0.62, z)),
            Vector((hw, 0.0, z)),
            Vector((hw * 0.34, -ht * 0.62, z)),
            Vector((0.0, -ht, z)),
            Vector((-hw * 0.34, -ht * 0.62, z)),
        ])
    new_mesh_obj("Blade", bm_loft(blade_rings, closed_ring=True, cap_bottom=True, cap_top=True, u_scale=1.0, v_scale=2.5), steel, smooth=False)

    # Recessed glowing hearthfire ember fuller core + inlaid chevron runes
    fuller_rings = []
    for i in range(14):
        v = i / 13.0
        z = 0.14 + v * 0.78
        w = 0.020 * (1.0 - v * 0.55)
        th = 0.032 * (1.0 - v * 0.38)
        fuller_rings.append([
            Vector((-w * 0.5, 0.0, z)),
            Vector((0.0, th * 0.5, z)),
            Vector((w * 0.5, 0.0, z)),
            Vector((0.0, -th * 0.5, z)),
        ])
    new_mesh_obj("EmberFuller", bm_loft(fuller_rings, closed_ring=True, cap_bottom=True, cap_top=True), ember, smooth=False)

    for ri in range(5):
        rz = 0.28 + ri * 0.155
        rw = 0.028 - ri * 0.003
        for sy in (-1.0, 1.0):
            pts = [Vector((-rw, sy * 0.013, rz)), Vector((0.0, sy * 0.015, rz + 0.022)), Vector((rw, sy * 0.013, rz))]
            new_mesh_obj(f"BladeRune_{ri}_{'F' if sy > 0 else 'B'}", bm_tube(pts, [0.0045, 0.006, 0.0045], 6), ember)

    export_glb("player_greatsword.glb")


# ---------------------------------------------------------------------------
# 2. santa_halberd.glb — Cinderfrost War-Crook Halberd (~4.40m)
# ---------------------------------------------------------------------------

def build_santa_halberd() -> None:
    clear_scene()
    candy_mat = make_mat("CandyStripeMat", (0.72, 0.09, 0.10, 1.0), metallic=0.05, roughness=0.28)
    iron = make_mat("HalberdIron", (0.16, 0.18, 0.22, 1.0), metallic=0.94, roughness=0.34)
    gold = make_mat("HalberdGold", (0.76, 0.52, 0.18, 1.0), metallic=0.92, roughness=0.26)
    ice = make_mat(
        "WarIceBlade",
        (0.24, 0.62, 0.85, 1.0),
        metallic=0.15,
        roughness=0.14,
        emission=(0.24, 0.72, 1.0, 1.0),
        emission_strength=1.2,
    )
    ember = make_mat(
        "LanternCoalCore",
        (1.0, 0.58, 0.18, 1.0),
        metallic=0.0,
        roughness=0.25,
        emission=(1.0, 0.45, 0.10, 1.0),
        emission_strength=3.6,
    )

    # Exact crook curve matching SantaSculptor.build_crook() (converted Godot -> Blender: y_bl = -z_gd, z_bl = y_gd)
    path = [
        Vector((0.0, 0.0, -0.88)),
        Vector((0.0, 0.0, 0.0)),
        Vector((0.0, 0.0, 0.90)),
        Vector((0.0, 0.0, 1.80)),
        Vector((0.0, 0.0, 2.55)),
    ]
    for i in range(1, 17):
        a = (i / 16.0) * math.pi * 1.18
        z_gd = 0.50 - math.cos(a) * 0.50
        y_gd = 2.75 + math.sin(a) * 0.62
        path.append(Vector((0.0, -z_gd, y_gd)))
    radii = [0.078 if i < 5 else 0.082 + (0.052 - 0.082) * ((i - 5) / max(1, len(path) - 6)) for i in range(len(path))]
    new_mesh_obj(
        "CandyShaft",
        bm_tube(path, radii, segs=22, cap_ends=True, flute_amp=0.045, flute_freq=6, twist_turns=3.0),
        candy_mat,
    )

    # Dark gothic iron butt-spike
    new_mesh_obj(
        "PommelSpike",
        bm_crystal(0.56, 0.105, 6, 4),
        iron,
        location=(0.0, 0.0, -0.82),
        rotation=(math.pi, 0.0, 0.0),
        smooth=False,
    )

    # Ornate wrought-gold holly-ridged collars
    for ci, cz in enumerate((-0.52, 0.45, 1.88, 2.50)):
        cp = [
            (0.080, cz - 0.075), (0.104, cz - 0.045), (0.118, cz),
            (0.104, cz + 0.045), (0.080, cz + 0.075),
        ]
        new_mesh_obj(f"Collar_{ci}", bm_lathe(cp, 24, flute_amp=0.08, flute_freq=8), gold)

    # Wicked scalloped Gothic crescent FrostBlade extending toward Godot -Z (Blender +Y)
    # UV.x runs 0.0 (spine) -> 1.0 (razor cutting edge) for war_ice.gdshader!
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    steps = 22
    spine_pts = []
    edge_pts = []
    mid_l = []
    mid_r = []
    for i in range(steps + 1):
        t = i / steps
        sn = (t - 0.5) * 2.0
        arc = 1.0 - sn * sn
        scallop = 0.055 * math.sin(t * math.pi * 6.0) * arc
        z = sn * 0.78 + 0.09 * arc
        y_spine = 0.12 + 0.16 * (1.0 - arc)
        y_edge = 0.28 + 0.64 * (arc ** 0.72) + scallop
        y_mid = y_spine + (y_edge - y_spine) * 0.60
        thick = 0.040 * (0.34 + 0.66 * arc)
        spine_pts.append(bm.verts.new((0.0, y_spine, z)))
        edge_pts.append(bm.verts.new((0.0, y_edge, z)))
        mid_l.append(bm.verts.new((-thick, y_mid, z)))
        mid_r.append(bm.verts.new((thick, y_mid, z)))
    for i in range(steps):
        v0 = i / steps
        v1 = (i + 1) / steps
        for a, b, c, d, ua, ub in (
            (spine_pts[i], mid_l[i], mid_l[i + 1], spine_pts[i + 1], 0.0, 0.52),
            (mid_l[i], edge_pts[i], edge_pts[i + 1], mid_l[i + 1], 0.52, 1.0),
            (mid_r[i], spine_pts[i], spine_pts[i + 1], mid_r[i + 1], 0.52, 0.0),
            (edge_pts[i], mid_r[i], mid_r[i + 1], edge_pts[i + 1], 1.0, 0.52),
        ):
            f = bm.faces.new((a, b, c, d))
            f.loops[0][uv_layer].uv = (ua, v0)
            f.loops[1][uv_layer].uv = (ub, v0)
            f.loops[2][uv_layer].uv = (ub, v1)
            f.loops[3][uv_layer].uv = (ua, v1)
    new_mesh_obj("FrostBlade", bm, ice, location=(0.0, -0.10, 2.30), smooth=False)

    # Armor-piercing raven's-beak RearFluke toward Blender -Y (Godot +Z)
    fluke_pts = bezier_pts(
        Vector((0.0, -0.06, 2.34)),
        Vector((0.0, -0.26, 2.40)),
        Vector((0.0, -0.44, 2.34)),
        Vector((0.0, -0.58, 2.12)),
        12,
    )
    new_mesh_obj("RearFluke", bm_tube(fluke_pts, linear_radii(0.068, 0.008, 12, 0.012), 6), iron, smooth=False)

    # Towering glacial SpearTip crowning the crook apex
    new_mesh_obj(
        "SpearTip",
        bm_crystal(0.72, 0.092, 6, 9),
        ice,
        location=(0.0, -0.42, 3.28),
        rotation=(math.radians(14.0), 0.0, 0.0),
        smooth=False,
    )

    # Hanging hexagonal wrought-iron censer lantern under the crook hook
    hook = path[-1]
    lantern_pivot = bpy.data.objects.new("LanternPivot", None)
    bpy.context.collection.objects.link(lantern_pivot)
    lantern_pivot.location = (hook.x, hook.y, hook.z - 0.10)

    cage_parts = []
    # Cap dome + hook ring + base foot
    cap = bm_lathe([(0.19, -0.045), (0.12, 0.03), (0.06, 0.09), (0.018, 0.13)], 6)
    cage_parts.append(new_mesh_obj("LanternCap", cap, iron, parent=lantern_pivot, smooth=False))
    foot = bm_lathe([(0.02, -0.52), (0.09, -0.45), (0.15, -0.41), (0.18, -0.36)], 6)
    cage_parts.append(new_mesh_obj("LanternFoot", foot, iron, parent=lantern_pivot, smooth=False))
    for i in range(6):
        a = (i / 6.0) * math.tau
        bx = math.sin(a) * 0.155
        by = math.cos(a) * 0.155
        bar = bm_tube([Vector((bx, by, -0.38)), Vector((bx * 0.94, by * 0.94, -0.03))], [0.012, 0.012], 6)
        new_mesh_obj(f"LanternBar_{i}", bar, iron, parent=lantern_pivot)
    # Glowing coal ember core inside cage
    coal = bm_lathe([(0.03, -0.34), (0.098, -0.27), (0.090, -0.17), (0.045, -0.10), (0.012, -0.05)], 10, flute_amp=0.14, flute_freq=5)
    new_mesh_obj("LanternCore", coal, ember, parent=lantern_pivot, smooth=False)

    export_glb("santa_halberd.glb")


# ---------------------------------------------------------------------------
# 3. player_knight.glb — Pilgrim Knight Gothic Plate Set (pivot-aligned)
# ---------------------------------------------------------------------------

def build_player_knight() -> None:
    clear_scene()
    steel = make_mat("KnightSteel", (0.50, 0.54, 0.60, 1.0), metallic=0.96, roughness=0.26)
    dark_steel = make_mat("KnightDarkSteel", (0.16, 0.18, 0.22, 1.0), metallic=0.92, roughness=0.35)
    brass = make_mat("KnightBrass", (0.72, 0.54, 0.25, 1.0), metallic=0.88, roughness=0.30)

    # SalletHelm (local origin at HeadPivot, facing Blender +Y / Godot -Z)
    segs = 36
    prof_z = [0.00, 0.04, 0.09, 0.14, 0.19, 0.23, 0.265, 0.285]
    prof_r = [0.134, 0.132, 0.136, 0.134, 0.122, 0.094, 0.050, 0.004]
    prof_tail = [0.135, 0.105, 0.062, 0.028, 0.008, 0.0, 0.0, 0.0]
    prof_beak = [0.020, 0.044, 0.062, 0.032, 0.010, 0.0, 0.0, 0.0]
    rings = []
    for i, z in enumerate(prof_z):
        r = prof_r[i]
        tail = prof_tail[i]
        beak = prof_beak[i]
        ring = []
        for j in range(segs):
            th = (j / segs) * math.tau
            sx = math.sin(th)
            cy = math.cos(th)
            # In Blender, +Y is Godot -Z (front); -Y is rear tail!
            front_fac = max(0.0, cy) ** 2.8
            back_fac = max(0.0, -cy) ** 2.1
            x = sx * r * 0.94
            y = cy * r * 1.06 + front_fac * beak - back_fac * tail
            rz = z - back_fac * (1.0 - i / 7.0) * 0.038
            ring.append(Vector((x, y, rz)))
        rings.append(ring)
    helm = new_mesh_obj("SalletHelm", bm_loft(rings, True, False, True, 1.8, 1.4), steel)
    finalize_bevel(helm, 0.003, 1, 50.0)

    # Helm brass brow rim & raised Gothic comb
    brow_pts = bezier_pts(Vector((-0.11, 0.09, 0.125)), Vector((-0.04, 0.175, 0.13)), Vector((0.04, 0.175, 0.13)), Vector((0.11, 0.09, 0.125)), 14)
    new_mesh_obj("SalletBrowTrim", bm_tube(brow_pts, linear_radii(0.007, 0.007, 14, 0.004), 8), brass)

    # MaximilianCuirass (local origin at TorsoPivot)
    cuirass_prof = [
        (0.168, 0.14), (0.178, 0.24), (0.214, 0.36),
        (0.244, 0.47), (0.228, 0.56), (0.166, 0.625),
    ]
    new_mesh_obj(
        "MaximilianCuirass",
        bm_lathe(cuirass_prof, 40, squash_xy=(1.05, 0.74), flute_amp=0.042, flute_freq=14),
        steel,
    )
    keel_pts = bezier_pts(Vector((0.0, 0.128, 0.18)), Vector((0.0, 0.172, 0.34)), Vector((0.0, 0.182, 0.48)), Vector((0.0, 0.122, 0.59)), 12)
    new_mesh_obj("CuirassKeel", bm_tube(keel_pts, linear_radii(0.013, 0.017, 12, 0.009), 8), dark_steel)

    # WingedPauldronL & WingedPauldronR (origin at LeftArmPivot / RightArmPivot)
    for side in (-1.0, 1.0):
        sfx = "L" if side < 0 else "R"
        p_scale = 1.12 if side < 0 else 1.0
        sh = bm_dome_shell(0.132 * p_scale, 0.128 * p_scale, 0.118 * p_scale, 28, 9, 6, 0.055)
        new_mesh_obj(
            f"WingedPauldron_{sfx}",
            sh,
            steel,
            location=(side * 0.042, 0.0, 0.025),
            rotation=(0.0, math.radians(-side * 22.0), 0.0),
        )
        # Sculpted articulated gauntlet cuff
        g_prof = [(0.058, -0.09), (0.054, -0.025), (0.068, 0.055)]
        new_mesh_obj(
            f"ArticulatedGauntlet_{sfx}",
            bm_lathe(g_prof, 18, squash_xy=(1.06, 0.78), flute_amp=0.05, flute_freq=8),
            dark_steel,
            location=(side * 0.05, 0.14, -0.49),
            rotation=(math.radians(24.0), 0.0, 0.0),
        )
        # FlutedGreaveL / R (origin at KneeL / KneeR)
        gr_prof = [(0.054, -0.43), (0.062, -0.34), (0.078, -0.18), (0.080, -0.08), (0.072, -0.01)]
        new_mesh_obj(
            f"FlutedGreave_{sfx}",
            bm_lathe(gr_prof, 28, squash_xy=(0.94, 1.08), flute_amp=0.04, flute_freq=8),
            steel,
        )

    export_glb("player_knight.glb")


# ---------------------------------------------------------------------------
# 4. santa_boss.glb — Saint Nicholas Hero Sculpt & Reliquary Set
# ---------------------------------------------------------------------------

def build_santa_boss() -> None:
    clear_scene()
    frost_steel = make_mat("SantaFrostSteel", (0.36, 0.44, 0.56, 1.0), metallic=0.95, roughness=0.26)
    dark_iron = make_mat("SantaDarkIron", (0.10, 0.12, 0.16, 1.0), metallic=0.92, roughness=0.38)
    gold = make_mat("SantaRelicGold", (0.76, 0.52, 0.18, 1.0), metallic=0.90, roughness=0.28)
    leather = make_mat("LedgerLeather", (0.16, 0.06, 0.04, 1.0), metallic=0.05, roughness=0.72)
    parchment = make_mat("LedgerPages", (0.78, 0.70, 0.54, 1.0), metallic=0.0, roughness=0.88)

    # CathedralPauldronL & CathedralPauldronR (mounted onto LeftArmPivot / RightArmPivot)
    for side in (-1.0, 1.0):
        sfx = "L" if side < 0 else "R"
        shell = bm_dome_shell(0.60, 0.52, 0.44, 32, 11, 6, 0.075, cathedral=True)
        new_mesh_obj(
            f"CathedralPauldron_{sfx}",
            shell,
            frost_steel,
            location=(-side * 0.14, -0.02, 0.08),
            rotation=(0.0, math.radians(-side * 6.0), 0.0),
        )
        # Decorative gothic buttress trim lip
        lip_pts = bezier_pts(
            Vector((side * 0.12, -0.40, 0.18)),
            Vector((side * 0.46, -0.20, 0.24)),
            Vector((side * 0.46, 0.20, 0.24)),
            Vector((side * 0.12, 0.40, 0.18)),
            16,
        )
        new_mesh_obj(f"PauldronTrim_{sfx}", bm_tube(lip_pts, linear_radii(0.026, 0.026, 16, 0.012), 8), gold)

    # CrownCirclet (mounted on CrownSocket on HeadPivot)
    crown_pts = []
    segs = 32
    for i in range(segs + 1):
        th = (i / segs) * math.tau
        crown_pts.append(Vector((math.sin(th) * 0.34, math.cos(th) * 0.34, 0.04 + abs(math.cos(th * 4.0)) * 0.06)))
    new_mesh_obj("FrostCrownCirclet", bm_tube(crown_pts, [0.026] * len(crown_pts), 8, cap_ends=False), dark_iron)
    for k in range(8):
        th = (k / 8.0) * math.tau
        sp = bm_crystal(0.24 if k % 2 == 0 else 0.14, 0.036, 4, k + 2)
        new_mesh_obj(
            f"CrownSpire_{k}",
            sp,
            frost_steel,
            location=(math.sin(th) * 0.34, math.cos(th) * 0.34, 0.08),
            rotation=(math.cos(th) * -0.14, math.sin(th) * 0.14, 0.0),
            smooth=False,
        )

    # NaughtyLedgerTome (thick chained iron-bound book at Santa's hip on TorsoPivot)
    tome = bpy.data.objects.new("NaughtyLedgerTome", None)
    bpy.context.collection.objects.link(tome)
    new_mesh_obj("LedgerCover", bm_box(0.42, 0.13, 0.56), leather, parent=tome, smooth=False)
    new_mesh_obj("LedgerPages", bm_box(0.38, 0.105, 0.51, (0.015, 0.0, 0.0)), parchment, parent=tome, smooth=False)
    # Brass corner bosses & locking clasps
    for sz in (-0.255, 0.255):
        for sx in (-0.185, 0.185):
            new_mesh_obj("LedgerBoss", bm_box(0.06, 0.145, 0.06, (sx, 0.0, sz)), gold, parent=tome, smooth=False)
    for sz in (-0.13, 0.13):
        new_mesh_obj("LedgerClasp", bm_box(0.04, 0.145, 0.075, (0.215, 0.0, sz)), gold, parent=tome, smooth=False)
    # Hanging chain rising to belt
    chain_pts = bezier_pts(Vector((-0.18, 0.0, 0.28)), Vector((-0.26, 0.06, 0.44)), Vector((-0.18, 0.08, 0.58)), Vector((-0.05, 0.02, 0.68)), 10)
    new_mesh_obj("LedgerChain", bm_tube(chain_pts, [0.022] * len(chain_pts), 6), dark_iron, parent=tome)

    # FurnaceIronFrame (dorsal wrought-iron cage hugging CoalSack on FurnaceMantleSocket)
    frame = bpy.data.objects.new("FurnaceIronFrame", None)
    bpy.context.collection.objects.link(frame)
    for hz, hr in ((-0.76, 0.78), (-0.34, 0.80), (0.08, 0.60)):
        hoop = []
        for j in range(29):
            th = (j / 28.0) * math.tau
            hoop.append(Vector((0.12 + math.sin(th) * hr * 1.06, -0.22 + math.cos(th) * hr * 0.86, hz)))
        new_mesh_obj("FurnaceHoop", bm_tube(hoop, [0.032] * len(hoop), 8, cap_ends=False), dark_iron, parent=frame)
    for k in range(6):
        th = (k / 6.0) * math.tau + 0.25
        rib = [
            Vector((0.12 + math.sin(th) * 0.66, -0.22 + math.cos(th) * 0.54, -0.96)),
            Vector((0.12 + math.sin(th) * 0.81, -0.22 + math.cos(th) * 0.67, -0.52)),
            Vector((0.12 + math.sin(th) * 0.76, -0.22 + math.cos(th) * 0.62, -0.14)),
            Vector((0.12 + math.sin(th) * 0.42, -0.22 + math.cos(th) * 0.34, 0.30)),
        ]
        new_mesh_obj(f"FurnaceRib_{k}", bm_tube(rib, linear_radii(0.028, 0.022, 3), 6), dark_iron, parent=frame)

    export_glb("santa_boss.glb")


# ---------------------------------------------------------------------------
# 5. sleigh_throne.glb — The Cursed Iron Sleigh-Throne (~6.2m, facing Godot +Z)
# ---------------------------------------------------------------------------

def build_sleigh_throne() -> None:
    clear_scene()
    iron = make_mat("ThroneIron", (0.10, 0.11, 0.14, 1.0), metallic=0.92, roughness=0.38)
    wood = make_mat("ThroneCharWood", (0.07, 0.04, 0.028, 1.0), metallic=0.04, roughness=0.58)
    velvet = make_mat("ThroneVelvet", (0.42, 0.025, 0.035, 1.0), metallic=0.05, roughness=0.84)
    gold = make_mat("ThroneGold", (0.76, 0.54, 0.20, 1.0), metallic=0.90, roughness=0.28)
    bone = make_mat("ThroneSkullBone", (0.72, 0.68, 0.60, 1.0), metallic=0.04, roughness=0.62)

    # Note: Throne faces Godot +Z -> Blender -Y!
    # Sweeping forged-iron sleigh runners curling forward (-Y) into horned prows
    for side in (-1.0, 1.0):
        rx = side * 1.48
        runner_pts = bezier_pts(
            Vector((rx, 1.35, 0.06)),
            Vector((rx, -0.45, 0.06)),
            Vector((rx, -2.05, 0.06)),
            Vector((rx, -2.42, 0.92)),
            20,
        )
        new_mesh_obj(f"SleighRunner_{'R' if side > 0 else 'L'}", bm_tube(runner_pts, linear_radii(0.11, 0.07, 20, 0.02), 10), iron)
        # Curled prow horn tip
        horn_pts = bezier_pts(
            Vector((rx, -2.42, 0.92)),
            Vector((rx, -2.48, 1.55)),
            Vector((rx, -2.05, 1.88)),
            Vector((rx, -1.78, 1.56)),
            12,
        )
        new_mesh_obj(f"SleighProw_{'R' if side > 0 else 'L'}", bm_tube(horn_pts, linear_radii(0.072, 0.018, 12), 10), gold)
        # Struts supporting throne base from runner
        for sy in (-0.95, 0.0, 0.85):
            st_pts = [Vector((rx, sy, 0.12)), Vector((rx * 0.92, sy, 0.85))]
            new_mesh_obj("SleighStrut", bm_tube(st_pts, [0.065, 0.055], 8), iron)

    # Stepped throne seat base & tufted deep-crimson velvet cushion
    new_mesh_obj("ThroneSeatBase", bm_box(3.0, 2.2, 0.95, (0.0, 0.0, 0.88)), wood, smooth=False)
    new_mesh_obj("ThroneSeatTrim", bm_box(3.16, 2.34, 0.12, (0.0, 0.0, 1.38)), gold, smooth=False)
    cushion = bm_lathe([(0.05, 1.38), (1.05, 1.42), (1.28, 1.58), (1.16, 1.72), (0.05, 1.78)], 24, squash_xy=(1.05, 0.82))
    new_mesh_obj("ThroneCushion", cushion, velvet)

    # High Gothic cathedral-lancet backrest (at Blender +Y = +0.86)
    new_mesh_obj("ThroneBackPanel", bm_box(2.68, 0.24, 3.15, (0.0, 0.86, 2.95)), wood, smooth=False)
    new_mesh_obj("ThroneBackVelvet", bm_box(1.92, 0.14, 2.75, (0.0, 0.72, 2.98)), velvet, smooth=False)
    # Pointed lancet crest arch sweeping up to Z=6.05
    for side in (-1.0, 1.0):
        arch_pts = bezier_pts(
            Vector((side * 1.36, 0.82, 3.75)),
            Vector((side * 1.24, 0.82, 4.95)),
            Vector((side * 0.56, 0.82, 5.75)),
            Vector((0.0, 0.82, 6.08)),
            14,
        )
        new_mesh_obj(f"ThroneArch_{'R' if side > 0 else 'L'}", bm_tube(arch_pts, linear_radii(0.14, 0.08, 14), 10), gold)
    # Inner dark wooden lancet backing triangle
    gable_rings = [
        [Vector((-1.32, 0.94, 4.42)), Vector((1.32, 0.94, 4.42)), Vector((1.32, 0.74, 4.42)), Vector((-1.32, 0.74, 4.42))],
        [Vector((-0.02, 0.94, 6.02)), Vector((0.02, 0.94, 6.02)), Vector((0.02, 0.74, 6.02)), Vector((-0.02, 0.74, 6.02))],
    ]
    new_mesh_obj("ThroneGable", bm_loft(gable_rings, True, True, True), wood, smooth=False)

    # Ornate corner spires, scrollwork armrests, & draped iron chains
    for side in (-1.0, 1.0):
        sfx = "R" if side > 0 else "L"
        new_mesh_obj(
            f"BackPost_{sfx}",
            bm_lathe([(0.16, 0.42), (0.14, 1.4), (0.15, 2.8), (0.12, 4.45), (0.19, 4.62), (0.03, 5.18)], 12),
            iron,
            location=(side * 1.38, 0.86, 0.0),
        )
        new_mesh_obj(
            f"FrontPost_{sfx}",
            bm_lathe([(0.14, 0.42), (0.12, 1.2), (0.13, 1.98), (0.17, 2.15), (0.04, 2.38)], 12),
            gold,
            location=(side * 1.38, -0.96, 0.0),
        )
        arm_pts = bezier_pts(
            Vector((side * 1.38, 0.82, 2.08)),
            Vector((side * 1.44, 0.25, 2.16)),
            Vector((side * 1.44, -0.45, 2.04)),
            Vector((side * 1.38, -0.96, 2.06)),
            12,
        )
        new_mesh_obj(f"Armrest_{sfx}", bm_tube(arm_pts, linear_radii(0.11, 0.09, 12, 0.02), 10), wood)
        # Draped chain from backrest spire to prow horn
        ch_pts = bezier_pts(
            Vector((side * 1.38, 0.65, 3.8)),
            Vector((side * 1.62, -0.35, 2.25)),
            Vector((side * 1.62, -1.25, 1.55)),
            Vector((side * 1.48, -2.02, 1.56)),
            14,
        )
        new_mesh_obj(f"ThroneChain_{sfx}", bm_tube(ch_pts, [0.035] * len(ch_pts), 6), iron)

    # Crowned Reindeer-Skull crest finial at apex
    skull = bm_lathe([(0.05, 5.15), (0.18, 5.32), (0.22, 5.55), (0.14, 5.75), (0.04, 5.82)], 12, squash_xy=(0.82, 1.15))
    new_mesh_obj("CrestSkull", skull, bone, location=(0.0, 0.64, 0.0))
    for side in (-1.0, 1.0):
        ant = bezier_pts(
            Vector((side * 0.14, 0.64, 5.66)),
            Vector((side * 0.56, 0.62, 5.88)),
            Vector((side * 0.78, 0.60, 6.18)),
            Vector((side * 0.54, 0.58, 6.45)),
            10,
        )
        new_mesh_obj(f"CrestAntler_{'R' if side > 0 else 'L'}", bm_tube(ant, linear_radii(0.046, 0.012, 10), 8), bone)

    export_glb("sleigh_throne.glb")


# ---------------------------------------------------------------------------
# 6. gothic_brazier.glb — Tripod Wrought-Iron Cathedral Brazier (~1.32m)
# ---------------------------------------------------------------------------

def build_gothic_brazier() -> None:
    clear_scene()
    iron = make_mat("BrazierIron", (0.12, 0.13, 0.16, 1.0), metallic=0.92, roughness=0.40)
    brass = make_mat("BrazierBrass", (0.68, 0.48, 0.20, 1.0), metallic=0.88, roughness=0.34)
    ember = make_mat("BrazierEmbers", (1.0, 0.28, 0.05, 1.0), metallic=0.0, roughness=0.8, emission=(1.0, 0.28, 0.05, 1.0), emission_strength=2.4)

    # Central stepped octagonal stone/iron foot ring
    new_mesh_obj("FootRing", bm_lathe([(0.52, 0.0), (0.48, 0.12), (0.34, 0.20), (0.28, 0.90)], 12, flute_amp=0.06, flute_freq=6), iron)

    # 3 sweeping clawed tripod legs & curved scroll brackets
    for i in range(3):
        a = (i / 3.0) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        leg_pts = bezier_pts(
            Vector((sa * 0.58, ca * 0.58, 0.02)),
            Vector((sa * 0.42, ca * 0.42, 0.35)),
            Vector((sa * 0.52, ca * 0.52, 0.78)),
            Vector((sa * 0.62, ca * 0.62, 1.18)),
            12,
        )
        new_mesh_obj(f"TripodLeg_{i}", bm_tube(leg_pts, linear_radii(0.052, 0.036, 12, 0.01), 8), iron)
        # Claw pad
        new_mesh_obj(f"ClawFoot_{i}", bm_crystal(0.14, 0.068, 5, i + 1), brass, location=(sa * 0.58, ca * 0.58, 0.04), smooth=False)

    # Riveted fire cauldron bowl (rim at Z=1.32)
    bowl_prof = [
        (0.20, 0.84), (0.44, 0.92), (0.60, 1.06), (0.66, 1.24),
        (0.71, 1.30), (0.66, 1.34), (0.58, 1.26), (0.32, 1.02), (0.04, 0.98),
    ]
    new_mesh_obj("CauldronBowl", bm_lathe(bowl_prof, 24, flute_amp=0.04, flute_freq=12), iron)
    # Brass rim band & rivets
    new_mesh_obj("RimBand", bm_lathe([(0.65, 1.19), (0.70, 1.25), (0.65, 1.31)], 24), brass)
    # Inner glowing ember bed
    new_mesh_obj("EmberBed", bm_lathe([(0.02, 1.04), (0.38, 1.08), (0.54, 1.22), (0.02, 1.24)], 16), ember)

    export_glb("gothic_brazier.glb")


# ---------------------------------------------------------------------------
# 7. cathedral_gargoyle.glb — Weathered Stone Horned Gargoyle (~2.4m)
# ---------------------------------------------------------------------------

def build_cathedral_gargoyle() -> None:
    clear_scene()
    stone = make_mat("GargoyleStone", (0.28, 0.30, 0.35, 1.0), metallic=0.04, roughness=0.88)

    # Crouching plinth slab (facing Blender +Y = Godot -Z)
    new_mesh_obj("Plinth", bm_box(0.88, 1.35, 0.22, (0.0, 0.0, 0.11)), stone, smooth=False)

    # Haunched body arching forward along +Y
    spine = bezier_pts(
        Vector((0.0, -0.45, 0.42)),
        Vector((0.0, -0.15, 0.92)),
        Vector((0.0, 0.28, 1.12)),
        Vector((0.0, 0.62, 1.28)),
        14,
    )
    new_mesh_obj("Body", bm_tube(spine, [0.22, 0.28, 0.32, 0.34, 0.32, 0.28, 0.27, 0.28, 0.30, 0.29, 0.26, 0.22, 0.18, 0.15, 0.14], 12), stone)

    # Snarling horned grotesque head
    head = bm_lathe([(0.06, -0.14), (0.20, -0.04), (0.24, 0.12), (0.18, 0.26), (0.06, 0.32)], 12, squash_xy=(0.88, 1.22))
    new_mesh_obj("Head", head, stone, location=(0.0, 0.72, 1.34), rotation=(math.radians(68.0), 0.0, 0.0))
    # Swept Krampus/gargoyle horns
    for side in (-1.0, 1.0):
        hp = bezier_pts(
            Vector((side * 0.14, 0.62, 1.48)),
            Vector((side * 0.38, 0.42, 1.78)),
            Vector((side * 0.44, 0.05, 1.98)),
            Vector((side * 0.28, -0.22, 1.88)),
            10,
        )
        new_mesh_obj(f"Horn_{'R' if side > 0 else 'L'}", bm_tube(hp, linear_radii(0.062, 0.012, 10), 8), stone)

        # Crouching legs & foreclaws gripping plinth
        leg = bezier_pts(
            Vector((side * 0.26, -0.35, 0.56)),
            Vector((side * 0.40, -0.22, 0.72)),
            Vector((side * 0.38, -0.05, 0.42)),
            Vector((side * 0.34, 0.08, 0.22)),
            8,
        )
        new_mesh_obj(f"HindLeg_{'R' if side > 0 else 'L'}", bm_tube(leg, linear_radii(0.14, 0.08, 8), 8), stone)
        arm = bezier_pts(
            Vector((side * 0.28, 0.42, 1.08)),
            Vector((side * 0.42, 0.56, 0.72)),
            Vector((side * 0.36, 0.64, 0.42)),
            Vector((side * 0.32, 0.58, 0.22)),
            8,
        )
        new_mesh_obj(f"ForeArm_{'R' if side > 0 else 'L'}", bm_tube(arm, linear_radii(0.11, 0.068, 8), 8), stone)

        # Swept folded gothic bat-wings rising dramatically behind shoulders
        wing_lead = bezier_pts(
            Vector((side * 0.22, 0.24, 1.18)),
            Vector((side * 0.64, -0.10, 1.88)),
            Vector((side * 0.96, -0.45, 2.28)),
            Vector((side * 1.12, -0.78, 1.72)),
            12,
        )
        new_mesh_obj(f"WingBone_{'R' if side > 0 else 'L'}", bm_tube(wing_lead, linear_radii(0.072, 0.022, 12), 8), stone)
        # Wing membrane fan
        wrings = [
            wing_lead,
            [Vector((p.x * 0.78, p.y - 0.14, max(0.45, p.z - 0.52))) for p in wing_lead],
            [Vector((side * 0.18, -0.35 + (i / 12.0) * 0.55, 0.72)) for i in range(13)],
        ]
        new_mesh_obj(f"WingMembrane_{'R' if side > 0 else 'L'}", bm_loft(wrings, closed_ring=False, cap_bottom=False, cap_top=False), stone)

    export_glb("cathedral_gargoyle.glb")


# ---------------------------------------------------------------------------
# 8. coiled_hearth_sword.glb — Helical Coiled Bonfire Sword (~1.95m)
# ---------------------------------------------------------------------------

def build_coiled_hearth_sword() -> None:
    clear_scene()
    iron = make_mat("CoiledIron", (0.14, 0.13, 0.15, 1.0), metallic=0.92, roughness=0.44)
    ember = make_mat(
        "CoiledEmber",
        (1.0, 0.52, 0.14, 1.0),
        metallic=0.1,
        roughness=0.25,
        emission=(1.0, 0.44, 0.08, 1.0),
        emission_strength=4.2,
    )

    # True helical-twisted coiled iron blade rising from ash mound (Z=0.0..1.42)
    blade_pts = []
    blade_r = []
    steps = 36
    for i in range(steps + 1):
        t = i / steps
        z = t * 1.42
        ang = t * math.tau * 2.1
        rad = 0.028 * math.sin(t * math.pi)
        blade_pts.append(Vector((math.cos(ang) * rad, math.sin(ang) * rad, z)))
        blade_r.append(0.036 + 0.018 * t)
    new_mesh_obj(
        "CoiledBlade",
        bm_tube(blade_pts, blade_r, segs=8, flute_amp=0.22, flute_freq=4, twist_turns=2.4),
        iron,
    )

    # Straight glowing molten ember core running up the helical center
    new_mesh_obj("EmberCore", bm_tube([Vector((0, 0, 0.04)), Vector((0, 0, 1.38))], [0.022, 0.018], 8), ember)

    # Spiral iron crossguard
    guard_pts = []
    for i in range(25):
        t = (i / 24.0 - 0.5) * 2.0
        guard_pts.append(Vector((t * 0.28, math.sin(t * math.pi) * 0.06, 1.42 + (t * t) * 0.05)))
    new_mesh_obj("CoiledGuard", bm_tube(guard_pts, [0.026] * len(guard_pts), 8), iron)

    # Slightly bent grip & iconic ring pommel
    new_mesh_obj("Grip", bm_tube([Vector((0, 0, 1.42)), Vector((0.02, 0, 1.84))], [0.032, 0.028], 12, flute_amp=0.08, flute_freq=3, twist_turns=1.6), iron)
    ring_pts = [Vector((0.02 + math.sin(a) * 0.075, 0.0, 1.91 + math.cos(a) * 0.075)) for a in [(i / 20.0) * math.tau for i in range(21)]]
    new_mesh_obj("RingPommel", bm_tube(ring_pts, [0.018] * len(ring_pts), 8, cap_ends=False), ember)

    export_glb("coiled_hearth_sword.glb")


def main() -> None:
    print(f"Building 8 AAA Blender 5.3 GLB assets into {OUT_DIR} ...")
    build_player_greatsword()
    build_santa_halberd()
    build_player_knight()
    build_santa_boss()
    build_sleigh_throne()
    build_gothic_brazier()
    build_cathedral_gargoyle()
    build_coiled_hearth_sword()
    print("Done! All 8 GLB assets exported.")


if __name__ == "__main__":
    main()
