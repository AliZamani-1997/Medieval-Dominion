"""Batch export of the M08 character models (villagers and soldiers) as GLB for Godot.

    blender -b --factory-startup -P medieval_character_export.py -- <output folder> [--only <name>]

Reuses medieval_character.py (rigged, animated character builder). Every asset becomes
one GLB named CHR_* containing the character root, its armature, skinned meshes and the
selected animation clips as NLA tracks (idle-loop, walk-loop, guard-loop, <work>-loop).
"""
import os
import sys
from types import SimpleNamespace
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medieval_character as mc

# Settings the character builder needs, before preset and per-model overrides
# (same defaults as medieval_villagers.py).
DEFAULTS = dict(
    preset="CUSTOM", sex="MALE", body="AVERAGE", pose="RELAXED", expression="NEUTRAL",
    cloak="NONE", apron=False, gloves=False, shield="NONE", age="ADULT", seed=1,
    face_width=1.0, jaw=1.0, chin=.5, nose=.7, skin="OLIVE", eye_color="BROWN",
    hair_color="BROWN", hair_style="SHORT", beard="NONE", height=1.0, hat="NONE",
    shirt="TUNIC", shirt_color="BROWN", pants="TROUSERS", armor="NONE", helmet="AUTO",
    finish="STEEL", weapon="NONE", action="IDLE", auto_tool=True, all_actions=False)

# name, preset, overrides, clips (clip ids from medieval_character.CLIPS)
MODELS = [
    ("CHR_Civilian_Male_A", "PEASANT", dict(
        sex="MALE", weapon="NONE", action="IDLE", hat="NONE", shirt="TUNIC",
        shirt_color="BROWN", pants="TROUSERS", hair_style="SHORT", beard="SHORT",
        height=1.0, seed=11), ["IDLE", "WALK"]),
    ("CHR_Civilian_Female_A", "PEASANT", dict(
        sex="FEMALE", weapon="NONE", action="IDLE", hat="NONE", shirt="DRESS",
        shirt_color="LINEN", hair_style="LONG", height=0.96, seed=12), ["IDLE", "WALK"]),
    ("CHR_Civilian_Child_A", "PEASANT", dict(
        age="CHILD", weapon="NONE", action="IDLE", hat="NONE", height=0.72, seed=13),
        ["IDLE", "WALK"]),
    ("CHR_Civilian_Farmer_A", "FARMER", dict(sex="MALE", seed=21), ["IDLE", "WALK", "HOE"]),
    ("CHR_Civilian_Woodcutter_A", "WOODCUTTER", dict(sex="MALE", seed=22), ["IDLE", "WALK", "CHOP"]),
    ("CHR_Civilian_Quarryman_A", "MINER", dict(sex="MALE", seed=23), ["IDLE", "WALK", "MINE"]),
    ("CHR_Civilian_Builder_A", "BLACKSMITH", dict(sex="MALE", hat="NONE", seed=24),
        ["IDLE", "WALK", "SMITH"]),
    ("CHR_Civilian_Guard_A", "PEASANT", dict(
        sex="MALE", weapon="SPEAR", action="GUARD", shirt="TUNIC", shirt_color="BLUE",
        pants="TROUSERS", hat="CAP", seed=25), ["IDLE", "WALK", "GUARD"]),
    ("CHR_Soldier_Infantry_Base", "SOLDIER", dict(sex="MALE", seed=31),
        ["IDLE", "WALK", "GUARD", "THRUST"]),
    ("CHR_Militia_Spear_Base", "PEASANT", dict(
        sex="MALE", weapon="SPEAR", action="GUARD", shirt="TUNIC", shirt_color="BROWN",
        pants="TROUSERS", hat="CAP", seed=32), ["IDLE", "WALK", "GUARD"]),
]


# Characters are built at very high voxel resolution (200k+ triangles); collapse them to a
# game-ready budget before export. Vertex groups (skin weights) survive the collapse.
DECIMATE_RATIO = 0.08


def decimate_meshes(rig):
    for obj in [o for o in rig.children if o.type == "MESH"]:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        mod = obj.modifiers.new("Decimate", "DECIMATE")
        mod.ratio = DECIMATE_RATIO
        bpy.ops.object.modifier_move_to_index(modifier=mod.name, index=0)
        bpy.ops.object.modifier_apply(modifier=mod.name)


def export_model(folder, name, preset, overrides, clips):
    mc.clear_characters()
    values = {**DEFAULTS, **mc.BASE, **mc.PRESETS[preset], **overrides}
    collection_name = f"MedievalCharacter_{name}"
    mc.build(SimpleNamespace(**values), collection_name, 0.0, stage=False, animated=True,
             clips=clips)
    col = bpy.data.collections[collection_name]
    rig = next(o for o in col.objects if o.type == "ARMATURE")
    decimate_meshes(rig)
    data = rig.animation_data
    if data and data.action:
        data.action = None
    mc.apply_pose(rig, "A_POSE", "NONE")
    tracks = data.nla_tracks if data else []
    for track in tracks:
        track.mute = False
    bpy.ops.object.select_all(action="DESELECT")
    parts = [rig.parent, rig, *rig.children]
    for obj in parts:
        if obj is not None:
            obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    triangles = 0
    materials = set()
    for obj in rig.children:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            triangles += len(obj.data.loop_triangles)
            for slot in obj.material_slots:
                if slot.material is not None:
                    materials.add(slot.material.name)
    path = os.path.join(folder, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_animations=True,
                              export_animation_mode="NLA_TRACKS", export_apply=False)
    print(f"EXPORT {name}: {triangles} triangles, {len(materials)} materials, "
          f"{len(tracks)} clips, {os.path.getsize(path) / 1024:.0f} KB")


def main(argv):
    folder = argv[0] if argv else "export/characters"
    only = argv[argv.index("--only") + 1] if "--only" in argv else None
    os.makedirs(folder, exist_ok=True)
    for name, preset, overrides, clips in MODELS:
        if only and name != only:
            continue
        export_model(folder, name, preset, overrides, clips)
    mc.clear_characters()


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
