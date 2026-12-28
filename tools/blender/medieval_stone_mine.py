bl_info = {"name": "Medieval Stone Mine", "blender": (3, 6, 0),
           "category": "Add Mesh", "location": "View3D > Sidebar > Resources"}

import math
import bpy

try:
    import medieval_resource as res
except ImportError:
    res = bpy.data.texts["medieval_resource.py"].as_module()


def draw(b, state, kind):
    """Open quarry: stepped rock terraces that shrink as they are mined."""
    res.ground(b, (.19, .17, .13))
    rough = [b.mat("Quarry", c, .95, bump=1, scale=8) for c in
             ((.27, .25, .21), (.33, .30, .25), (.21, .20, .18))]
    cut = b.mat("Cut", (.45, .41, .33), .9, bump=.6, scale=18)
    for level in range((3, 2, 1)[state]):
        y, width = 1.0 + level * 1.1, 8 - level * 1.6
        for i in range(int(width / .75)):
            x = -width / 2 + .4 + i * .78 + b.r.uniform(-.1, .1)
            for depth in (0, .8):
                res.rock(b, (x, y + depth, .45 + level * .9),
                         (1.15, 1.2, 1.3), b.r.choice(rough))
            if b.r.random() < .5:
                b.box((x, y - .55, .2 + level * .9), (.6, .45, .38), cut,
                      (0, 0, b.r.uniform(-.2, .2)), bevel=.035)
    for row in range((4, 2, 0)[state]):
        for i in range(4 - row):
            b.box((-3.0 + i * .68 + row * .34, -2.0, .2 + row * .4), (.64, .75, .38),
                  cut, (0, 0, b.r.uniform(-.05, .05)), bevel=.035)
    for _ in range((45, 30, 60)[state]):
        s = b.r.uniform(.12, .4)
        res.rock(b, (b.r.uniform(-4, 4), b.r.uniform(-1.2, .5), s * .3),
                 (s, s, s * .8), b.r.choice(rough))
    wood, pale = res.mc.wood(b), res.mc.pale(b)
    if state < 2:                      # ladder, scaffold and sledge
        for x in (2.3, 2.8):
            b.rod((x, -.5, 0), (x, .65, 2.1), .08, wood, False)
        for i in range(1, 8):
            b.rod((2.3, -.5 + i * .144, i * .262), (2.8, -.5 + i * .144, i * .262), .05, pale)
        for x in (-2.6, -1.2):
            for y in (-.35, .3):
                b.box((x, y, .7), (.11, .11, 1.4), wood, bevel=.015)
        for i in range(4):
            b.box((-1.9, -.3 + i * .2, 1.43), (1.7, .18, .06), pale, bevel=.008)
        for x in (.6, 1.3):
            b.box((x, -2.4, .09), (.12, 1.4, .14), wood, bevel=.03)
        b.box((.95, -2.4, .42), (.85, .9, .5), cut, bevel=.05)
        res.pickaxe(b, -.4, -1.5)
    res.mc.house.Builder.barrel(b, 3.6, -2.0)


register, unregister, build_default = res.register_resource("stone_mine", "Stone Mine", draw)

if __name__ == "__main__":
    register()
    build_default()
