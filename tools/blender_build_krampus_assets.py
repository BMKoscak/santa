"""Process Hyper3D Krampus & Perchten Helper GLBs and build 3 custom weapons/props
in Blender 5.3 for Saint Nicholas, Lord of Ash & Frost — Act II: Krampus.

Exports into assets/models/:
  1. krampus_boss.glb           - Normalized Hyper3D Krampus PBR mesh (~3.95m, feet y=0)
  2. krampus_helper.glb         - Normalized Hyper3D Perchten Helper PBR mesh (~1.55m, feet y=0)
  3. krampus_chain_hook.glb     - Alpine Punisher Scythe-Hook & Iron Birch Staff (~4.2m)
  4. helper_birch_cleaver.glb   - Iron-Bound Birch-Switch Cleaver (~1.35m)
  5. binding_shackle_pillar.glb - Cursed Iron Shackle Pillar (~2.85m)

Coordinate note (export_yup=True):
  Blender (X, Y, Z) -> Godot (X, Z, -Y)
  Blender +Z = Godot +Y (Up)
  Blender +Y = Godot -Z (Forward)

Run:
  blender.exe --background --python tools/blender_build_krampus_assets.py
"""

from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

REPO_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = REPO_ROOT / "assets" / "models"
SCRATCH_DIR = Path(r"C:\Users\kBen\.gemini\antigravity\brain\35dc0d2f-cf4c-4a1d-b1fd-9d9797d1c1b8\scratch")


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
    if smooth and len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = Euler(rotation, "XYZ")
    if mat is not None:
        obj.data.materials.append(mat)
    if parent is not None:
        obj.parent = parent
    return obj


def export_glb(filename: str) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUT_DIR / filename
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    print(f"[EXPORT] {out_path} ({out_path.stat().st_size} bytes)")


# ---------------------------------------------------------------------------
# 1 & 2. Normalize Hyper3D Character GLBs
# ---------------------------------------------------------------------------

def normalize_hyper3d_glb(src_name: str, dst_name: str, target_height: float, rotate_z_deg: float = 0.0, root_name: str = "HeroMesh") -> None:
    src_path = SCRATCH_DIR / src_name
    if not src_path.exists():
        print(f"[SKIP] Missing raw Hyper3D file: {src_path}")
        return
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=str(src_path))

    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not mesh_objs:
        print(f"[WARN] No mesh found in {src_path}")
        return

    # Join meshes into one clean object while preserving materials & UVs
    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    if len(mesh_objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = root_name

    # Clear any parent transforms
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Compute bounding box in world space
    corners = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    min_x = min(v.x for v in corners)
    max_x = max(v.x for v in corners)
    min_y = min(v.y for v in corners)
    max_y = max(v.y for v in corners)
    min_z = min(v.z for v in corners)
    max_z = max(v.z for v in corners)
    height = max(0.001, max_z - min_z)
    scale_factor = target_height / height

    obj.scale = (scale_factor, scale_factor, scale_factor)
    bpy.ops.object.transform_apply(scale=True)

    if abs(rotate_z_deg) > 0.01:
        obj.rotation_euler = Euler((0.0, 0.0, math.radians(rotate_z_deg)), "XYZ")
        bpy.ops.object.transform_apply(rotation=True)

    corners = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    cx = 0.5 * (min(v.x for v in corners) + max(v.x for v in corners))
    cy = 0.5 * (min(v.y for v in corners) + max(v.y for v in corners))
    min_z = min(v.z for v in corners)
    obj.location = (-cx, -cy, -min_z)
    bpy.ops.object.transform_apply(location=True)

    # Slight roughness tweak for crisp Forward+ specular sheen on iron/horns
    for mat in obj.data.materials:
        if mat and mat.node_tree:
            bsdf = mat.node_tree.nodes.get("Principled BSDF")
            if bsdf and "Roughness" in bsdf.inputs and not bsdf.inputs["Roughness"].is_linked:
                bsdf.inputs["Roughness"].default_value = min(0.75, float(bsdf.inputs["Roughness"].default_value))

    corners_after = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
    print(f"[NORM] {dst_name}: verts={len(obj.data.vertices)} tris={sum(len(p.vertices)-2 for p in obj.data.polygons)} "
          f"bbox_x=({min(v.x for v in corners_after):.2f},{max(v.x for v in corners_after):.2f}) "
          f"bbox_y=({min(v.y for v in corners_after):.2f},{max(v.y for v in corners_after):.2f}) "
          f"bbox_z=({min(v.z for v in corners_after):.2f},{max(v.z for v in corners_after):.2f})")
    export_glb(dst_name)


# ---------------------------------------------------------------------------
# 3. Krampus Punisher Scythe-Hook & Iron Birch Staff (~4.2m)
# ---------------------------------------------------------------------------

def build_krampus_chain_hook() -> None:
    clear_scene()
    iron = make_mat("DarkIron", (0.14, 0.13, 0.15, 1.0), metallic=0.92, roughness=0.42)
    rust_iron = make_mat("RustedIron", (0.28, 0.15, 0.11, 1.0), metallic=0.78, roughness=0.62)
    brass = make_mat("AgedBrass", (0.72, 0.50, 0.20, 1.0), metallic=0.90, roughness=0.34)
    ember = make_mat("HellfireRune", (1.0, 0.28, 0.06, 1.0), metallic=0.1, roughness=0.2,
                     emission=(1.0, 0.24, 0.04, 1.0), emission_strength=4.8)
    wood = make_mat("CharredAshWood", (0.16, 0.10, 0.08, 1.0), metallic=0.0, roughness=0.82)

    root = bpy.data.objects.new("KrampusChainHook", None)
    bpy.context.collection.objects.link(root)

    # Main twisted shaft along Blender +Z (Godot +Y), grip near Z=0, blade top near Z=3.35
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=14,
                          radius1=0.046, radius2=0.062, depth=4.0,
                          matrix=Matrix.Translation((0.0, 0.0, 1.25)))
    new_mesh_obj("HookShaft", bm, wood, root)

    # Iron binding bands & glowing ember runes along the upper shaft
    for idx, z in enumerate([-0.68, -0.15, 0.42, 1.15, 1.88, 2.55, 2.95]):
        bm = bmesh.new()
        r = 0.068 + (0.014 if idx >= 5 else 0.0)
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=16,
                              radius1=r, radius2=r * 1.04, depth=0.12 if idx < 6 else 0.24,
                              matrix=Matrix.Translation((0.0, 0.0, z)))
        new_mesh_obj(f"ShaftBand_{idx}", bm, iron if idx % 2 == 0 else rust_iron, root)
        if idx in (3, 5, 6):
            bm_r = bmesh.new()
            bmesh.ops.create_cone(bm_r, cap_ends=True, cap_tris=False, segments=16,
                                  radius1=r + 0.008, radius2=r + 0.008, depth=0.032,
                                  matrix=Matrix.Translation((0.0, 0.0, z)))
            new_mesh_obj(f"EmberRing_{idx}", bm_r, ember, root)

    # Spiked pommel cap
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=10,
                          radius1=0.012, radius2=0.075, depth=0.28,
                          matrix=Matrix.Translation((0.0, 0.0, -0.88)))
    new_mesh_obj("PommelSpike", bm, iron, root)

    # Sweeping curved Punisher Hook / Scythe Blade (extends forward into Blender +Y)
    bm = bmesh.new()
    steps = 18
    verts_rings = []
    for i in range(steps + 1):
        t = i / steps
        ang = t * math.pi * 0.92
        cy = math.sin(ang) * 0.88
        cz = 2.95 + (1.0 - math.cos(ang)) * 0.62 - t * 0.36
        # Taper from thick forged spine to razor curved tip
        thickness = 0.042 * (1.0 - 0.72 * t)
        width = 0.16 * (1.0 - 0.78 * (t ** 1.25)) + (0.04 * math.sin(t * math.pi))
        tangent = Vector((0.0, math.cos(ang), math.sin(ang) * 0.7)).normalized()
        normal = Vector((0.0, -tangent.z, tangent.y)).normalized()
        ring = [
            bm.verts.new(Vector((0.0, cy, cz)) + normal * width * 0.65),
            bm.verts.new(Vector((thickness, cy, cz)) + normal * width * 0.05),
            bm.verts.new(Vector((0.0, cy, cz)) - normal * width * 0.85),
            bm.verts.new(Vector((-thickness, cy, cz)) + normal * width * 0.05),
        ]
        verts_rings.append(ring)
    for i in range(steps):
        a, b = verts_rings[i], verts_rings[i + 1]
        for j in range(4):
            jn = (j + 1) % 4
            bm.faces.new((a[j], b[j], b[jn], a[jn]))
    bm.faces.new(verts_rings[0][::-1])
    bm.faces.new(verts_rings[-1])
    new_mesh_obj("PunisherBlade", bm, iron, root, smooth=False)

    # Glowing inner edge strip along the hook blade
    bm_e = bmesh.new()
    for i in range(1, steps - 1):
        t = i / steps
        ang = t * math.pi * 0.92
        cy = math.sin(ang) * 0.79
        cz = 2.92 + (1.0 - math.cos(ang)) * 0.56 - t * 0.34
        bmesh.ops.create_icosphere(bm_e, subdivisions=1, radius=0.022 * (1.0 - 0.4 * t),
                                   matrix=Matrix.Translation((0.0, cy, cz)))
    new_mesh_obj("BladeEmbers", bm_e, ember, root)

    # Rear forged spear/crown spike (for dramatic silhouette & counter-weight)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6,
                          radius1=0.075, radius2=0.01, depth=0.72,
                          matrix=Matrix.Translation((0.0, -0.34, 3.06)) @ Euler((math.radians(-74), 0.0, 0.0), "XYZ").to_matrix().to_4x4())
    new_mesh_obj("RearSpike", bm, rust_iron, root, smooth=False)

    # Top spear finial
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8,
                          radius1=0.08, radius2=0.008, depth=0.68,
                          matrix=Matrix.Translation((0.0, 0.0, 3.55)))
    new_mesh_obj("SpearFinial", bm, iron, root, smooth=False)

    # Wrapped chain links near collar
    for i in range(8):
        ang = i * (math.tau / 8.0)
        bm_c = bmesh.new()
        bmesh.ops.create_cone(bm_c, cap_ends=True, cap_tris=False, segments=10,
                              radius1=0.032, radius2=0.032, depth=0.14,
                              matrix=Matrix.Translation((math.cos(ang) * 0.11, math.sin(ang) * 0.11, 2.38 + (i % 2) * 0.09)) @
                              Euler((math.radians(40 * (1 if i % 2 == 0 else -1)), 0.0, ang), "XYZ").to_matrix().to_4x4())
        new_mesh_obj(f"WrappedChain_{i}", bm_c, rust_iron, root)

    # Dangling Hellbell on BellPivot
    bell_pivot = bpy.data.objects.new("BellPivot", None)
    bpy.context.collection.objects.link(bell_pivot)
    bell_pivot.parent = root
    bell_pivot.location = (0.0, -0.22, 2.75)

    bm_b = bmesh.new()
    bmesh.ops.create_cone(bm_b, cap_ends=True, cap_tris=False, segments=18,
                          radius1=0.135, radius2=0.055, depth=0.22,
                          matrix=Matrix.Translation((0.0, 0.0, -0.18)))
    new_mesh_obj("HellbellBody", bm_b, brass, bell_pivot)

    bm_g = bmesh.new()
    bmesh.ops.create_icosphere(bm_g, subdivisions=2, radius=0.052,
                               matrix=Matrix.Translation((0.0, 0.0, -0.28)))
    new_mesh_obj("HellbellCore", bm_g, ember, bell_pivot)

    export_glb("krampus_chain_hook.glb")


# ---------------------------------------------------------------------------
# 4. Helper Iron-Bound Birch-Switch Cleaver (~1.35m)
# ---------------------------------------------------------------------------

def build_helper_birch_cleaver() -> None:
    clear_scene()
    birch = make_mat("DarkBirch", (0.24, 0.17, 0.12, 1.0), metallic=0.0, roughness=0.86)
    iron = make_mat("HelperIron", (0.20, 0.17, 0.16, 1.0), metallic=0.86, roughness=0.52)
    brass = make_mat("HelperBrass", (0.68, 0.48, 0.18, 1.0), metallic=0.88, roughness=0.38)
    ember = make_mat("HelperEmber", (1.0, 0.34, 0.08, 1.0), emission=(1.0, 0.30, 0.06, 1.0), emission_strength=3.6)

    root = bpy.data.objects.new("HelperBirchCleaver", None)
    bpy.context.collection.objects.link(root)

    # Bundle of 5 slightly splayed birch rods forming the shaft
    for i in range(5):
        ang = i * (math.tau / 5.0)
        bm = bmesh.new()
        ox = math.cos(ang) * 0.022
        oy = math.sin(ang) * 0.022
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8,
                              radius1=0.015, radius2=0.012, depth=1.18,
                              matrix=Matrix.Translation((ox, oy, 0.44)) @ Euler((math.sin(ang) * 0.03, math.cos(ang) * 0.03, 0.0), "XYZ").to_matrix().to_4x4())
        new_mesh_obj(f"BirchRod_{i}", bm, birch, root)

    for z in [-0.08, 0.32, 0.72]:
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=12,
                              radius1=0.044, radius2=0.044, depth=0.065,
                              matrix=Matrix.Translation((0.0, 0.0, z)))
        new_mesh_obj(f"Strap_{z:.2f}", bm, brass if z > 0.5 else iron, root)

    # Jagged rustic cleaver head
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0,
                          matrix=Matrix.Translation((0.0, 0.14, 0.96)) @ Matrix.Diagonal((0.042, 0.28, 0.42, 1.0)))
    # Taper front edge slightly
    for v in bm.verts:
        if v.co.y > 0.22:
            v.co.x *= 0.25
        if v.co.z > 1.1:
            v.co.y *= 1.2
    new_mesh_obj("CleaverBlade", bm, iron, root, smooth=False)

    # Small hanging bell ring
    bm_b = bmesh.new()
    bmesh.ops.create_icosphere(bm_b, subdivisions=1, radius=0.055,
                               matrix=Matrix.Translation((0.0, -0.07, 0.78)))
    new_mesh_obj("CleaverBell", bm_b, brass, root)

    bm_e = bmesh.new()
    bmesh.ops.create_icosphere(bm_e, subdivisions=1, radius=0.025,
                               matrix=Matrix.Translation((0.0, -0.07, 0.73)))
    new_mesh_obj("CleaverEmber", bm_e, ember, root)

    export_glb("helper_birch_cleaver.glb")


# ---------------------------------------------------------------------------
# 5. Binding Shackle Pillar (for chaining Saint Nicholas)
# ---------------------------------------------------------------------------

def build_binding_shackle_pillar() -> None:
    clear_scene()
    iron = make_mat("ShackleIron", (0.12, 0.12, 0.15, 1.0), metallic=0.90, roughness=0.48)
    rune = make_mat("ShackleRune", (1.0, 0.26, 0.14, 1.0), emission=(1.0, 0.22, 0.08, 1.0), emission_strength=4.2)
    stone = make_mat("PlinthStone", (0.18, 0.18, 0.21, 1.0), metallic=0.05, roughness=0.88)

    root = bpy.data.objects.new("BindingShacklePillar", None)
    bpy.context.collection.objects.link(root)

    # Hexagonal stone & iron plinth
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6,
                          radius1=0.48, radius2=0.36, depth=0.44,
                          matrix=Matrix.Translation((0.0, 0.0, 0.22)))
    new_mesh_obj("Plinth", bm, stone, root, smooth=False)

    # Tall tapered gothic iron stake
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=8,
                          radius1=0.22, radius2=0.14, depth=2.30,
                          matrix=Matrix.Translation((0.0, 0.0, 1.48)))
    new_mesh_obj("IronStake", bm, iron, root, smooth=False)

    # Crowned spike finial
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6,
                          radius1=0.16, radius2=0.015, depth=0.48,
                          matrix=Matrix.Translation((0.0, 0.0, 2.86)))
    new_mesh_obj("StakeTip", bm, iron, root, smooth=False)

    # Glowing binding collar & shackle loop
    bm_r = bmesh.new()
    bmesh.ops.create_cone(bm_r, cap_ends=True, cap_tris=False, segments=12,
                          radius1=0.20, radius2=0.20, depth=0.12,
                          matrix=Matrix.Translation((0.0, 0.0, 1.92)))
    new_mesh_obj("BindingRuneBand", bm_r, rune, root)

    # Heavy shackle torus (approximated cleanly with ring of boxes/segments)
    bm_s = bmesh.new()
    ring_segs = 14
    for i in range(ring_segs):
        a = i * (math.tau / ring_segs)
        px = math.cos(a) * 0.16
        pz = 1.92 + math.sin(a) * 0.16
        bmesh.ops.create_cube(bm_s, size=0.065,
                              matrix=Matrix.Translation((px, 0.24, pz)) @ Euler((0.0, -a, 0.0), "XYZ").to_matrix().to_4x4())
    new_mesh_obj("ShackleLoop", bm_s, iron, root)

    # 4 corner iron buttress spurs
    for i in range(4):
        ang = i * (math.pi * 0.5) + math.pi * 0.25
        bm_sp = bmesh.new()
        bmesh.ops.create_cone(bm_sp, cap_ends=True, cap_tris=False, segments=6,
                              radius1=0.085, radius2=0.018, depth=0.95,
                              matrix=Matrix.Translation((math.cos(ang) * 0.26, math.sin(ang) * 0.26, 0.65)) @
                              Euler((-math.sin(ang) * 0.34, math.cos(ang) * 0.34, 0.0), "XYZ").to_matrix().to_4x4())
        new_mesh_obj(f"Spur_{i}", bm_sp, iron, root, smooth=False)

    export_glb("binding_shackle_pillar.glb")


def main() -> None:
    normalize_hyper3d_glb("krampus_boss_raw.glb", "krampus_boss.glb", target_height=3.95, rotate_z_deg=0.0, root_name="KrampusMesh")
    normalize_hyper3d_glb("krampus_helper_raw.glb", "krampus_helper.glb", target_height=1.55, rotate_z_deg=0.0, root_name="HelperMesh")
    build_krampus_chain_hook()
    build_helper_birch_cleaver()
    build_binding_shackle_pillar()
    print("[DONE] All Act II Krampus GLB assets built.")


if __name__ == "__main__":
    main()
