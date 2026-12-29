"""Batch export of the buildings and farm fields as GLB for Godot.

    blender -b --factory-startup -P medieval_export.py -- <output folder>

Each asset becomes one mesh object, without the ground plate, camera or lights.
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


def export(folder, name):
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
    asset.data.calc_loop_triangles()
    print(f"EXPORT {name}: {len(asset.data.loop_triangles)} triangles, "
          f"{len(asset.data.materials)} materials")
    bpy.ops.export_scene.gltf(filepath=os.path.join(folder, name + ".glb"),
                              use_selection=True, export_apply=True, export_extras=True)


def main(folder):
    os.makedirs(folder, exist_ok=True)
    house = mc.house
    for level in "123":
        house.build(SimpleNamespace(level=level, roof=next(iter(house.ROOFS)),
                                    night=False, seed=1))
        export(folder, f"BLD_House_L{level}")
    for title, module, attr in (("Sawmill", sawmill, "ms_props"),
                                ("Stonecutter", stonecutter, "mc_props")):
        module.register()
        for level in "123":
            getattr(bpy.context.scene, attr).level = level
            module.build_default()
            export(folder, f"BLD_{title}_L{level}")
    for level in "123":
        for crop in farm.CROPS:
            for stage in range(len(farm.STAGES)):
                farm.build(SimpleNamespace(crop=crop, level=level, stage=str(stage),
                                           show_all=False, night=False, seed=1))
                export(folder, f"BLD_Farm_{crop.title()}_L{level}_S{stage}")
    mc.clear_all()


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "export")
