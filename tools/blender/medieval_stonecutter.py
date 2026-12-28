bl_info = {"name": "Medieval Stonecutter", "blender": (3, 6, 0),
           "category": "Add Mesh", "location": "View3D > Sidebar > House"}

import math
import bpy

try:
    import medieval_common as mc
except ImportError:
    mc = bpy.data.texts["medieval_common.py"].as_module()


def rock(b, x, y, size):
    stone = b.mat("Rock", b.shade((.22, .21, .19)), bump=1, scale=6)
    obj = b.ball((x, y, size * .3), (size, size * b.r.uniform(.7, 1.1),
                                     size * b.r.uniform(.6, 1.0)), stone)
    obj.rotation_euler = (b.r.uniform(-.4, .4), b.r.uniform(-.4, .4), b.r.uniform(0, 3))


def block(b, loc, size):
    stone = b.mat("Cut", b.shade((.44, .40, .33), .1), bump=.6, scale=14)
    b.box(loc, size, stone, (0, 0, b.r.uniform(-.04, .04)), bevel=.03)


def stack(b, x, y, base):
    """Stepped pile of cut blocks."""
    for row in range(base):
        for i in range(base - row):
            block(b, (x + (i - (base - row - 1) / 2) * .57, y, .17 + row * .33),
                  (.54, .6, .32))


def bench(b, x, y):
    """Block being carved, with mallet and chisel."""
    for dx in (-.4, .4):
        block(b, (x + dx, y, .22), (.3, .7, .44))
    block(b, (x, y, .68), (1.3, .75, .46))
    b.rod((x - .35, y, .98), (x + .05, y - .1, .98), .06, mc.wood(b))
    b.box((x - .38, y + .01, 1.0), (.17, .28, .17), mc.wood(b), bevel=.03)
    b.rod((x + .2, y + .1, .94), (x + .5, y - .12, .94), .035, mc.iron(b))


def crane(b, x, y, h, wheel):
    """Lifting crane; level 3 adds a treadwheel."""
    wood = mc.wood(b)
    for dy in (-.5, .5):
        b.rod((x, y + dy, 0), (x, y, h), .16, wood, False)
    b.rod((x, y, h), (x - 1.7, y - .5, h + .5), .15, wood, False)
    b.rod((x, y, h * .55), (x - .9, y - .26, h + .27), .1, wood, False)
    tip = (x - 1.7, y - .5)
    b.rod((*tip, h + .5), (*tip, 1.5), .03, mc.iron(b))
    block(b, (*tip, 1.25), (.55, .55, .4))
    if wheel:
        cx, cz, r = x + .35, 1.15, 1.05
        for i in range(14):
            a, c = math.tau * i / 14, math.tau * (i + 1) / 14
            for dy in (-.3, .3):
                p = (cx + r * math.cos(a), y + dy, cz + r * math.sin(a))
                q = (cx + r * math.cos(c), y + dy, cz + r * math.sin(c))
                b.rod(p, q, .1, wood, False)
                if i % 2 == 0:
                    b.rod((cx, y + dy, cz), p, .07, wood, False)
            b.box((cx + r * math.cos(a), y, cz + r * math.sin(a)),
                  (.06, .65, .3), mc.pale(b), (0, -a, 0))
        b.rod((cx, y - .5, cz), (cx, y + .5, cz), .14, mc.iron(b))


def column(b, x, y):
    stone = b.mat("Cut", (.44, .40, .33), bump=.6, scale=14)
    block(b, (x, y, .1), (.6, .6, .2))
    b.rod((x, y, .2), (x, y, 1.7), .34, stone)
    block(b, (x, y, 1.8), (.55, .55, .2))


def level_1(b, p):
    """Stone breaker's camp."""
    with mc.moved(b, -1.0, .8):
        mc.shed(b, 3.0, 2.4, 2.1, (.46, .31, .075), "thatch")
        bench(b, 0, 0)
    for x, y, s in ((2.4, .8, 1.6), (3.3, -.4, 1.0), (2.2, 2.2, 1.2), (3.6, 1.6, .8)):
        rock(b, x, y, s)
    stack(b, -3.2, -1.6, 2)
    b.barrel(-3.3, .8)


def level_2(b, p):
    """Mason's workshop with a lifting crane."""
    with mc.moved(b, -2.0, 1.4):
        mc.workshop(b, 3.6, 3.2, 2.7, p, (.17, .085, .034), "shingle", 2.7)
        b.chimney(-1.0, .5, 2.7, 4.7)
    with mc.moved(b, .9, -1.6):
        bench(b, 0, 0)
    crane(b, 3.8, .2, 3.0, wheel=False)
    stack(b, -3.6, -2.4, 3)
    for x, y, s in ((3.2, 2.8, 1.8), (4.6, 2.2, 1.4), (1.8, 3.4, 1.3)):
        rock(b, x, y, s)
    b.barrel(.1, .1)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


def level_3(b, p):
    """Master mason's yard with quarry face and treadwheel crane."""
    with mc.moved(b, -2.0, 1.0):
        mc.workshop(b, 4.8, 3.6, 3.8, p, (.055, .075, .10), "tile", 3.8)
        b.chimney(-1.6, .6, 3.8, 6.2)
        for x in (-1.5, 0, 1.5):
            b.window(x, -1.92, 2.95, .55, .7, p.night, shutters=False)
    for i in range(22):  # quarry face
        rock(b, b.r.uniform(1.4, 5.0), b.r.uniform(3.2, 4.3), b.r.uniform(1.0, 2.4))
    crane(b, 3.6, .3, 3.9, wheel=True)
    with mc.moved(b, -.2, -2.5):
        bench(b, 0, 0)
    stack(b, -3.7, -2.7, 4)
    stack(b, 3.6, -2.4, 3)
    column(b, 1.6, -3.4)
    column(b, -1.8, -3.4)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


register, unregister, build_default = mc.register_building(
    "MedievalStonecutter", "c", "Stonecutter",
    ("Stone breaker's camp", "Mason's workshop", "Master mason's yard"),
    {"1": level_1, "2": level_2, "3": level_3})

if __name__ == "__main__":
    register()
    build_default()
