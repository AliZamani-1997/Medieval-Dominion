bl_info = {"name": "Medieval Sawmill", "blender": (3, 6, 0),
           "category": "Add Mesh", "location": "View3D > Sidebar > House"}

import math
import bpy

try:
    import medieval_common as mc
except ImportError:
    mc = bpy.data.texts["medieval_common.py"].as_module()


def bark(b):
    return b.mat("Log", (.085, .042, .018), bump=1, scale=20)


def logs(b, x, y, rows=(4, 3, 2), length=2.2):
    """Big trunks lying front to back, with pale cut ends."""
    for r, count in enumerate(rows):
        for i in range(count):
            cx, z = x + (i - (count - 1) / 2) * .42, .2 + r * .35
            b.rod((cx, y - length / 2, z), (cx, y + length / 2, z), .4, bark(b))
            for s in (-1, 1):
                end = y + s * length / 2
                b.rod((cx, end, z), (cx, end + s * .015, z), .32, mc.pale(b))


def planks(b, x, y, layers):
    for layer in range(layers):
        z = .1 + layer * .13
        for i in range(4):
            b.box((x + (i - 1.5) * .26, y + b.r.uniform(-.05, .05), z),
                  (.23, 1.8, .07), mc.pale(b), bevel=.008)
        for dy in (-.6, .6):
            b.box((x, y + dy, z + .065), (1.1, .08, .06), mc.wood(b))


def saw_bench(b, x, y):
    """A log on two trestles with a saw standing in the cut."""
    for dx in (-.8, .8):
        for s in (-1, 1):
            b.rod((x + dx, y + s * .35, 0), (x + dx, y - s * .1, .7), .1, mc.wood(b), False)
    b.rod((x - 1.3, y, .85), (x + 1.3, y, .85), .42, bark(b))
    b.box((x + .2, y, 1.1), (.04, 1.1, .2), mc.iron(b))
    for s in (-1, 1):
        b.rod((x + .2, y + s * .58, .95), (x + .2, y + s * .58, 1.4), .07, mc.pale(b))


def stump(b, x, y):
    b.rod((x, y, 0), (x, y, .45), .6, bark(b))
    b.rod((x, y, .45), (x, y, .47), .5, mc.pale(b))
    b.rod((x, y, .45), (x + .35, y, 1.05), .07, mc.wood(b))
    b.box((x + .03, y, .52), (.22, .06, .18), mc.iron(b), (0, -.55, 0))


def water_wheel(b, x, y, z, radius):
    """Wheel turning on the X axis, standing in a water channel."""
    water = b.mat("Water", (.03, .13, .19), .08)
    b.box((x, y, .02), (1.0, 7.0, .05), water)
    n = 16
    for i in range(n):
        a, c = math.tau * i / n, math.tau * (i + 1) / n
        for dx in (-.25, .25):
            p = (x + dx, y + radius * math.cos(a), z + radius * math.sin(a))
            q = (x + dx, y + radius * math.cos(c), z + radius * math.sin(c))
            b.rod(p, q, .12, mc.wood(b), False)
            if i % 2 == 0:
                b.rod((x + dx, y, z), p, .09, mc.wood(b), False)
        b.box((x, y + radius * math.cos(a), z + radius * math.sin(a)),
              (.65, .3, .05), mc.pale(b), (a, 0, 0))
    b.rod((x - 1.0, y, z), (x + .45, y, z), .2, mc.iron(b))


def level_1(b, p):
    """Woodcutter's shelter."""
    with mc.moved(b, -.8, .9):
        mc.shed(b, 3.4, 2.4, 2.1, (.46, .31, .075), "thatch")
        saw_bench(b, 0, 0)
    logs(b, 2.7, .3, (3, 2))
    stump(b, -2.2, -2.0)
    b.woodpile(-3.7, 1.0)


def level_2(b, p):
    """Sawing workshop with a covered bench."""
    with mc.moved(b, -2.0, 1.4):
        mc.workshop(b, 3.6, 3.2, 2.8, p, (.17, .085, .034), "shingle", .6)
        b.chimney(-1.0, .5, 2.8, 4.8)
    with mc.moved(b, 2.3, .8):
        mc.shed(b, 3.0, 2.6, 2.3, (.17, .085, .034), "shingle")
        saw_bench(b, 0, 0)
    logs(b, 4.3, -2.2, (3, 2))
    planks(b, -3.8, -2.3, 4)
    stump(b, 1.6, -2.3)
    b.barrel(-.1, -.6)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


def level_3(b, p):
    """Water-powered sawmill."""
    with mc.moved(b, -1.2, 1.6):
        mc.workshop(b, 5.0, 3.8, 3.9, p, (.30, .055, .030), "tile", 2.7)
        b.chimney(-1.7, .6, 3.9, 6.4)
    water_wheel(b, 2.35, 1.6, 1.5, 1.45)
    with mc.moved(b, -3.4, -2.2):
        mc.shed(b, 2.8, 1.8, 2.1, (.30, .055, .030), "tile")
        saw_bench(b, 0, 0)
    logs(b, 4.6, -.6, (3, 2, 1), 2.6)
    planks(b, 2.0, -2.7, 7)
    planks(b, 3.5, -2.7, 5)
    b.barrel(1.7, -.7)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


register, unregister, build_default = mc.register_building(
    "MedievalSawmill", "s", "Sawmill",
    ("Woodcutter's shelter", "Sawing workshop", "Water sawmill"),
    {"1": level_1, "2": level_2, "3": level_3})

if __name__ == "__main__":
    register()
    build_default()
