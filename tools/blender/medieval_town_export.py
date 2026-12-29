"""Batch export of the medieval_town.py buildings (9 types x 3 levels) as GLB for Godot.

    blender -b --factory-startup -P medieval_town_export.py -- <output folder> [--only <Type>]

Uses the registered building builders from medieval_town.py (builder yard, guard post,
mill, bakery, smithy, school, healer, church, market) and the shared export helper from
medieval_export.py (join meshes, merge same-base materials, decimate to level budgets).
"""
import os
import sys
import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import medieval_town as town
import medieval_export as base

BUDGET = {"1": 19000, "2": 31000, "3": 58000}


def main(argv):
    folder = argv[0] if argv else "export/models"
    only = argv[argv.index("--only") + 1] if "--only" in argv else None
    os.makedirs(folder, exist_ok=True)
    town.register()
    for name, key, title, levels, builders in town.BUILDINGS:
        if only and name != only:
            continue
        props = getattr(bpy.context.scene, f"m{key}_props")
        for level in "123":
            props.level = level
            props.night = False
            props.seed = 1
            town.REGISTERED[key][2]()
            base.export(folder, f"BLD_{name}_L{level}", BUDGET[level], lod=True)
    town.unregister()


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
