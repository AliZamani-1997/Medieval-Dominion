bl_info = {"name": "Medieval Iron Mine", "blender": (3, 6, 0),
           "category": "Add Mesh", "location": "View3D > Sidebar > Resources"}

import math
import bpy

try:
    import medieval_resource as res
except ImportError:
    res = bpy.data.texts["medieval_resource.py"].as_module()


def draw(b, state, kind):
    ore = b.mat("IronOre", (.33, .09, .030), .55, .55, bump=.7, scale=16)
    res.ore_mine(b, state, ore)


register, unregister, build_default = res.register_resource("iron_mine", "Iron Mine", draw)

if __name__ == "__main__":
    register()
    build_default()
