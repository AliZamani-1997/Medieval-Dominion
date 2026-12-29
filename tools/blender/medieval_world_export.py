"""Batch export of world props for M05/M06: trees (VEG_Tree_*) and animals (CHR_Animal_*).

    blender -b --factory-startup -P medieval_world_export.py -- <output folder> [--only <name>]

Trees reuse medieval_tree.build (static standing trees) and the shared mesh export helper.
Animals reuse medieval_animals.create and export each skinned animal with all its clips
on NLA tracks.
"""
import os
import sys
from types import SimpleNamespace
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medieval_common as mc
import medieval_tree as tree
import medieval_animals as animals
import medieval_export as base

TREES = [
    ("VEG_Tree_Oak_A", dict(kind="OAK", level="3", state="0", seed=1), 12000),
    ("VEG_Tree_Pine_A", dict(kind="PINE", level="3", state="0", seed=2), 12000),
    ("VEG_Tree_Birch_A", dict(kind="BIRCH", level="2", state="0", seed=3), 9000),
]

# name, species kind, male, seed, high detail
ANIMALS = [
    ("CHR_Animal_Deer_A", "DEER", True, 1, True),
    ("CHR_Animal_Boar_A", "BOAR", True, 2, True),
    ("CHR_Animal_Rabbit_A", "RABBIT", True, 3, False),
    ("CHR_Animal_Wolf_A", "WOLF", True, 4, True),
    ("CHR_Animal_Cow_A", "COW", False, 5, True),
    ("CHR_Animal_Sheep_A", "SHEEP", False, 6, True),
    ("CHR_Animal_Chicken_A", "CHICKEN", False, 7, False),
]


def export_animal(folder, name, kind, male, seed, high):
    animals.clear()
    rig = animals.create(kind, coat=0, male=male, young=False, seed=seed, high=high,
                         clip="IDLE", animated=True)
    rig.location, rig.rotation_euler = (0, 0, 0), (0, 0, 0)
    data = rig.animation_data
    if data and data.action:
        data.action = None
    animals.set_pose(rig, {})
    tracks = data.nla_tracks if data else []
    for track in tracks:
        track.mute = False
    bpy.ops.object.select_all(action="DESELECT")
    for obj in [rig, *rig.children]:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    triangles = 0
    for obj in rig.children:
        if obj.type == "MESH":
            obj.data.calc_loop_triangles()
            triangles += len(obj.data.loop_triangles)
    path = os.path.join(folder, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_animations=True,
                              export_animation_mode="NLA_TRACKS", export_apply=False)
    print(f"EXPORT {name}: {triangles} triangles, {len(tracks)} clips, "
          f"{os.path.getsize(path) / 1024:.0f} KB")


def main(argv):
    folder = argv[0] if argv else "export/models"
    only = argv[argv.index("--only") + 1] if "--only" in argv else None
    os.makedirs(folder, exist_ok=True)
    for name, props, budget in TREES:
        if only and name != only:
            continue
        tree.build(SimpleNamespace(**props))
        base.export(folder, name, budget)
    mc.clear_all()
    for name, kind, male, seed, high in ANIMALS:
        if only and name != only:
            continue
        export_animal(folder, name, kind, male, seed, high)
    animals.clear()


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
