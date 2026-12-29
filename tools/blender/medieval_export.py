"""Batch export of buildings, farm fields and single crop plants as GLB for Godot.

    blender -b --factory-startup -P medieval_export.py -- <output folder> [--fields]

Default: buildings (BLD_*) and one plant per crop and growth stage (VEG_Crop_*)
for Godot MultiMesh placement. Pass --fields to also export whole farm fields
(BLD_Farm_<Crop>_L<level>_S<stage>) for testing only.

Each asset becomes one mesh object, without the ground plate, camera or lights.
Materials with the same base name are merged into one material (near-identical
colour shades collapse) and buildings are decimated to the Design Decisions
triangle budget for their level.
"""
import os
import sys
from types import SimpleNamespace
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medieval_common as mc
import medieval_farm as farm
import medieval_sawmill as sawmill
import medieval_stonecutter as stonecutter

# Upper triangle budget per building level (docs/rules/Medieval_Dominion_Design_Decisions.md)
BUDGET = {"1": 19000, "2": 31000, "3": 58000}
# Material budget per building (New_Roadmap S1) and reduced distant-view proxy (LOD1)
MAX_BUILDING_MATERIALS = 10
LOD1_RATIO = 0.25
LOD1_MATERIALS = 4


def base_name(name):
    """MH_Stone_3a342b_0_80_0_80_12 -> MH_Stone; other names stay unchanged."""
    parts = name.split("_")
    if len(parts) >= 3 and parts[0] == "MH" and len(parts[2]) == 6:
        return "%s_%s" % (parts[0], parts[1])
    return name


def merge_materials(obj):
    """Collapse materials sharing a base name into one, averaging their colours."""
    mesh = obj.data
    counts = [0] * len(mesh.materials)
    for poly in mesh.polygons:
        counts[poly.material_index] += 1
    groups = {}
    for idx, mat in enumerate(mesh.materials):
        if mat is None:
            continue
        groups.setdefault(base_name(mat.name), []).append(idx)
    remap, merged = {}, []
    for key, idxs in groups.items():
        if len(idxs) == 1:
            remap[idxs[0]] = len(merged)
            merged.append(mesh.materials[idxs[0]])
            continue
        r = g = b = total = 0.0
        for i in idxs:
            bsdf = mesh.materials[i].node_tree.nodes.get("Principled BSDF")
            color = bsdf.inputs["Base Color"].default_value
            weight = max(1, counts[i])
            r, g, b = r + color[0] * weight, g + color[1] * weight, b + color[2] * weight
            total += weight
        mat = mesh.materials[idxs[0]].copy()
        mat.name = key
        color = (r / total, g / total, b / total, 1.0)
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = color
        mat.diffuse_color = color
        for i in idxs:
            remap[i] = len(merged)
        merged.append(mat)
    # clear() resets every polygon material_index, so remember them first
    poly_mats = [poly.material_index for poly in mesh.polygons]
    mesh.materials.clear()
    for mat in merged:
        mesh.materials.append(mat)
    for poly, old in zip(mesh.polygons, poly_mats):
        poly.material_index = remap.get(old, 0)
    collapse_materials(obj, MAX_BUILDING_MATERIALS)


def _to_srgb(c):
    """Linear colour channel to sRGB for perceptual comparisons and name hex."""
    c = max(0.0, min(1.0, c))
    return 12.92 * c if c <= 0.0031308 else 1.055 * (c ** (1.0 / 2.4)) - 0.055


def _material_profile(mat):
    """Base colour (linear RGB), roughness, metallic and glow strength of a material."""
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    color = tuple(bsdf.inputs["Base Color"].default_value[:3])
    rough = bsdf.inputs["Roughness"].default_value
    metal = bsdf.inputs["Metallic"].default_value
    glow = bsdf.inputs["Emission Strength"].default_value if "Emission Strength" in bsdf.inputs else 0.0
    return color, rough, metal, glow


def _shade_distance(a, b):
    """Distance between two material profiles: sRGB colour plus roughness/metallic/glow."""
    ca, ra, ma, ga = a
    cb, rb, mb, gb = b
    colour = sum((_to_srgb(ca[i]) - _to_srgb(cb[i])) ** 2 for i in range(3)) ** 0.5
    glow = 1.5 if (ga > 0.0) != (gb > 0.0) else abs(ga - gb) * 0.05
    return colour + abs(ra - rb) * 0.15 + abs(ma - mb) * 0.35 + glow


def _set_base_color(mat, color, suffix=""):
    """Set the base colour and rename the material to <Prefix>_<Type>_<hex><suffix>.

    The hex suffix keeps shared material files in res://materials/ unambiguous: two
    materials share a name only when they carry the same averaged shade.
    """
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    mat.diffuse_color = (color[0], color[1], color[2], 1.0)
    hex_colour = "%02x%02x%02x" % tuple(
        max(0, min(255, round(_to_srgb(c) * 255))) for c in color)
    parts = mat.name.split("_")
    base = parts[0].split(".")[0]
    kind = parts[1].split(".")[0] if len(parts) >= 2 else ""
    if len(kind) == 6 and all(ch in "0123456789abcdef" for ch in kind.lower()):
        kind = ""            # already a colour hex from an earlier collapse
    head = "%s_%s" % (base, kind) if kind else base
    mat.name = "%s_%s%s" % (head, hex_colour, suffix)


def collapse_materials(obj, limit=MAX_BUILDING_MATERIALS, suffix=""):
    """Merge the closest shades until the mesh uses at most `limit` materials.

    Materials are clustered by colour distance (with roughness, metallic and glow as
    small penalties); each cluster averages its members' base colours weighted by face
    count and keeps the dominant member's surface settings and bump extras.
    """
    mesh = obj.data
    if len(mesh.materials) <= limit:
        return
    counts = [0] * len(mesh.materials)
    for poly in mesh.polygons:
        counts[poly.material_index] += 1
    clusters = []
    for idx, mat in enumerate(mesh.materials):
        if mat is None:
            continue
        weight = max(1, counts[idx])
        color, rough, metal, glow = _material_profile(mat)
        clusters.append({
            "source": mat, "members": [idx], "faces": weight, "weight": weight,
            "color": [c * weight for c in color], "profile": (color, rough, metal, glow),
        })
    while len(clusters) > limit:
        best = None
        for i in range(len(clusters)):
            for j in range(i + 1, len(clusters)):
                distance = _shade_distance(clusters[i]["profile"], clusters[j]["profile"])
                if best is None or distance < best[0]:
                    best = (distance, i, j)
        _, i, j = best
        a = clusters[i]
        b = clusters.pop(j)
        keep = a if a["faces"] >= b["faces"] else b
        weight = a["weight"] + b["weight"]
        color = tuple((a["color"][k] + b["color"][k]) / weight for k in range(3))
        _, rough, metal, glow = keep["profile"]
        clusters[i] = {
            "source": keep["source"], "members": a["members"] + b["members"],
            "faces": a["faces"] + b["faces"], "weight": weight,
            "color": [color[k] * weight for k in range(3)],
            "profile": (color, rough, metal, glow),
        }
    poly_mats = [poly.material_index for poly in mesh.polygons]
    remap, merged = {}, []
    for new_index, cluster in enumerate(clusters):
        mat = cluster["source"].copy()
        _set_base_color(mat, cluster["profile"][0], suffix)
        merged.append(mat)
        for old in cluster["members"]:
            remap[old] = new_index
    mesh.materials.clear()
    for mat in merged:
        mesh.materials.append(mat)
    for poly, old in zip(mesh.polygons, poly_mats):
        poly.material_index = remap.get(old, 0)


def decimate(obj, budget):
    """Reduce the mesh to the triangle budget; returns the triangle count before."""
    mesh = obj.data
    mesh.calc_loop_triangles()
    before = len(mesh.loop_triangles)
    if before <= budget:
        return before
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    mod = obj.modifiers.new("Budget", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = budget / float(before)
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.calc_loop_triangles()
    return before


def export_lod1(asset, folder, name):
    """Reduced distant-view proxy: LOD1_RATIO of the triangles and LOD1_MATERIALS materials."""
    bpy.ops.object.select_all(action="DESELECT")
    lod = asset.copy()
    lod.data = asset.data.copy()
    lod.name = lod.data.name = name + "_LOD1"
    bpy.context.scene.collection.objects.link(lod)
    lod.select_set(True)
    bpy.context.view_layer.objects.active = lod
    lod.data.calc_loop_triangles()
    triangles = len(lod.data.loop_triangles)
    mod = lod.modifiers.new("LOD1", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = LOD1_RATIO
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    collapse_materials(lod, LOD1_MATERIALS, "_LOD1")
    lod.data.calc_loop_triangles()
    print(f"EXPORT {name}_LOD1: {len(lod.data.loop_triangles)} triangles (from {triangles}), "
          f"{len(lod.data.materials)} materials")
    bpy.ops.export_scene.gltf(filepath=os.path.join(folder, name + "_LOD1.glb"),
                              use_selection=True, export_apply=True, export_extras=True)
    mesh = lod.data
    bpy.data.objects.remove(lod, do_unlink=True)
    if mesh.users == 0:
        bpy.data.meshes.remove(mesh)


def export(folder, name, budget=None, lod=False):
    scene = bpy.context.scene
    parts = [o for o in scene.objects
             if o.type == "MESH" and not o.name.startswith("Ground")]
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.convert(target="MESH")          # applies bevels, unshares meshes
    bpy.ops.object.join()
    asset = bpy.context.view_layer.objects.active
    # pivot at the centre of the plot on ground level, rotation and scale applied
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    asset.name = asset.data.name = name
    merge_materials(asset)
    before = decimate(asset, budget) if budget else 0
    asset.data.calc_loop_triangles()
    from_note = f" (from {before})" if before else ""
    print(f"EXPORT {name}: {len(asset.data.loop_triangles)} triangles{from_note}, "
          f"{len(asset.data.materials)} materials")
    bpy.ops.export_scene.gltf(filepath=os.path.join(folder, name + ".glb"),
                              use_selection=True, export_apply=True, export_extras=True)
    if lod:
        export_lod1(asset, folder, name)
    # join() moves the asset into the master collection, which clear_all() does not touch
    mesh = asset.data
    bpy.data.objects.remove(asset, do_unlink=True)
    if mesh.users == 0:
        bpy.data.meshes.remove(mesh)
    bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)


def export_buildings(folder):
    house = mc.house
    for level in "123":
        house.build(SimpleNamespace(level=level, roof=next(iter(house.ROOFS)),
                                    night=False, seed=1))
        export(folder, f"BLD_House_L{level}", BUDGET[level], lod=True)
    for title, module, attr in (("Sawmill", sawmill, "ms_props"),
                                ("Stonecutter", stonecutter, "mc_props")):
        module.register()
        for level in "123":
            getattr(bpy.context.scene, attr).level = level
            module.build_default()
            export(folder, f"BLD_{title}_L{level}", BUDGET[level], lod=True)
    mc.clear_all()


def build_plant(crop, stage):
    """One plant of the crop at the given growth stage, rooted at the origin."""
    mc.clear_all()
    b = mc.house.Builder("MedievalFarm_Plant", 0, 1)
    farm.W, farm.D = farm.LEVELS["2"][:2]
    if stage == 0:
        b.ball((0, 0, .12), (.13, .13, .07), b.mat("Mound", (.14, .07, .025), bump=1))
        b.ball((0, 0, .165), (.03, .03, .022), b.mat("Seed", (.75, .55, .22)))
    elif stage < 4:
        farm.CROPS[crop][0](b, 0.0, 0.0, stage)
    elif crop == "WHEAT":
        straw = b.mat("Stubble", (.50, .34, .09))
        for dx in (-.04, 0, .04):
            b.rod((dx, 0, .08), (dx * 1.6, 0, .2), .018, straw, False)
    else:
        b.ball((0, 0, .1), (.14, .14, .03), b.mat("Hole", (.035, .016, .006)))
        farm.leaf(b, 0.0, 0.0, .13, .18, 0.0, 0.0, b.mat("Dry", (.24, .19, .04)))


def export_plants(folder):
    for crop in farm.CROPS:
        for stage in range(len(farm.STAGES)):
            build_plant(crop, stage)
            export(folder, f"VEG_Crop_{crop.title()}_S{stage}")
    mc.clear_all()


def export_fields(folder):
    for level in "123":
        for crop in farm.CROPS:
            for stage in range(len(farm.STAGES)):
                farm.build(SimpleNamespace(crop=crop, level=level, stage=str(stage),
                                           show_all=False, night=False, seed=1))
                export(folder, f"BLD_Farm_{crop.title()}_L{level}_S{stage}")
    mc.clear_all()


def main(argv):
    folder = argv[0] if argv else "export"
    fields = "--fields" in argv
    os.makedirs(folder, exist_ok=True)
    export_buildings(folder)
    export_plants(folder)
    if fields:
        export_fields(folder)


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
