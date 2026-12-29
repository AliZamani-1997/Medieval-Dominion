"""Buildings for the other jobs, three levels each: builder, guard, mill, bakery,
smithy, school, healer, church and market. Needs medieval_common.py."""
bl_info = {"name": "Medieval Town", "blender": (3, 6, 0),
           "category": "Add Mesh", "location": "View3D > Sidebar > House"}

import math
from contextlib import contextmanager
import bpy
from mathutils import Matrix, Vector

try:
    import medieval_common as mc
except ImportError:
    mc = bpy.data.texts["medieval_common.py"].as_module()

THATCH, SHINGLE = (.46, .31, .075), (.17, .085, .034)
RED, SLATE, GREEN = (.30, .055, .030), (.055, .075, .10), (.045, .11, .065)
STONE = (.28, .25, .21)
CLOTH_RED, CLOTH_GREEN, CLOTH_BLUE = (.34, .03, .02), (.04, .17, .07), (.03, .07, .24)


# ---------------------------------------------------------------- materials and shapes
def stone_mat(b, color=STONE):
    return b.mat("Stone", color, bump=.8, scale=12)


def plaster(b):
    return b.mat("Plaster", (.66, .55, .37), bump=.35, scale=30)


def bark(b):
    return b.mat("Log", (.085, .042, .018), bump=1, scale=20)


def dark(b):
    return b.mat("Dark", (.004, .003, .002), 1)


def fire(b):
    return b.mat("Fire", (1.0, .28, .02), glow=8.0)


def bronze(b):
    return b.mat("Bronze", (.55, .33, .09), .35, 1.0)


def paint(b, name, color):
    return b.mat(name, color, .8)


@contextmanager
def turned(b, degrees):
    """Rotate the enclosed parts about the current building centre."""
    before = set(b.col.objects)
    yield
    rot = Matrix.Rotation(math.radians(degrees), 3, "Z")
    for o in set(b.col.objects) - before:
        o.location = b.origin + rot @ (o.location - b.origin)
        o.rotation_euler = (rot @ o.rotation_euler.to_matrix()).to_euler()


def frustum(b, x, y, z0, z1, r0, r1, material, sides=14):
    points = [(x + r * math.cos(math.tau * i / sides), y + r * math.sin(math.tau * i / sides), z)
              for z, r in ((z0, r0), (z1, r1)) for i in range(sides)]
    faces = [(i, (i + 1) % sides, (i + 1) % sides + sides, i + sides) for i in range(sides)]
    faces += [tuple(range(sides))[::-1], tuple(range(sides, 2 * sides))]
    return b.poly(points, faces, material)


def pyramid(b, x, y, w, d, z, rise, material):
    points = [(x - w / 2, y - d / 2, z), (x + w / 2, y - d / 2, z),
              (x + w / 2, y + d / 2, z), (x - w / 2, y + d / 2, z), (x, y, z + rise)]
    b.poly(points, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (3, 2, 1, 0)], material)
    for p in points[:4]:
        b.rod(p, points[4], .09, mc.wood(b), False)


def disc(b, x, y, z, width, depth, material):
    """Round plate facing the front."""
    b.place("Disc", b.shared("cyl", material), (x, y, z), (width, width, depth),
            (math.pi / 2, 0, 0))


# ---------------------------------------------------------------- props
def sack(b, x, y, z=0):
    cloth = b.mat("Sack", (.45, .32, .15), bump=.8)
    b.ball((x, y, z + .24), (.46, .4, .52), cloth)
    b.ball((x, y, z + .53), (.15, .15, .14), cloth)


def crate(b, x, y, z=0, size=.55):
    b.box((x, y, z + size / 2), (size, size, size), mc.pale(b), bevel=.02)
    for dz in (.06, size - .06):
        b.box((x, y, z + dz), (size + .04, size + .04, .06), mc.wood(b))


def table(b, x, y, w=1.4, d=.7, h=.8):
    for dx in (-w / 2 + .08, w / 2 - .08):
        for dy in (-d / 2 + .08, d / 2 - .08):
            b.box((x + dx, y + dy, h / 2), (.09, .09, h), mc.wood(b))
    b.box((x, y, h + .03), (w, d, .09), mc.pale(b), bevel=.015)


def bench(b, x, y, length=1.6):
    for dx in (-length / 2 + .15, length / 2 - .15):
        b.box((x + dx, y, .18), (.12, .28, .36), mc.wood(b))
    b.box((x, y, .4), (length, .34, .08), mc.pale(b), bevel=.015)


def beams(b, x, y, layers, length=2.4):
    """Sawn timber stacked with spacers."""
    for layer in range(layers):
        z = .12 + layer * .22
        for i in range(4):
            b.box((x, y + (i - 1.5) * .21, z), (length + b.r.uniform(-.1, .1), .17, .15),
                  mc.pale(b), bevel=.012)
        for dx in (-length * .32, length * .32):
            b.box((x + dx, y, z + .105), (.09, .88, .06), mc.wood(b))


def blocks(b, x, y, base):
    for row in range(base):
        for i in range(base - row):
            stone = b.mat("Cut", b.shade((.44, .40, .33), .1), bump=.6, scale=14)
            b.box((x + (i - (base - row - 1) / 2) * .55, y, .17 + row * .32), (.52, .56, .31),
                  stone, (0, 0, b.r.uniform(-.04, .04)), bevel=.03)


def ladder(b, foot, top, width=.45):
    foot, top = Vector(foot), Vector(top)
    side = Vector((width / 2, 0, 0))
    for s in (-1, 1):
        b.rod(foot + side * s, top + side * s, .075, mc.wood(b), False)
    steps = int((top - foot).length / .3)
    for i in range(1, steps):
        p = foot.lerp(top, i / steps)
        b.rod(p - side, p + side, .05, mc.pale(b))


def scaffold(b, x, y, w, levels):
    """Poles and plank decks in front of a half-built wall."""
    for level in range(1, levels + 1):
        z = level * 1.15
        for i in range(3):
            b.box((x, y - .45 + i * .2, z), (w + .3, .18, .06), mc.pale(b), bevel=.008)
    for dx in (-w / 2, 0, w / 2):
        for dy in (-.55, .05):
            b.rod((x + dx, y + dy, 0), (x + dx, y + dy, levels * 1.15 + .6), .09, mc.wood(b))
    b.rod((x - w / 2, y - .55, 0), (x, y - .55, 1.15), .06, mc.wood(b))


def cart(b, x, y):
    wood = mc.pale(b)
    b.box((x, y, .52), (1.2, .7, .08), wood, bevel=.01)
    for s in (-1, 1):
        b.box((x, y + s * .34, .7), (1.2, .06, .3), wood, bevel=.01)
        disc(b, x + .15, y + s * .46, .36, .72, .09, mc.wood(b))
        disc(b, x + .15, y + s * .47, .36, .16, .12, mc.iron(b))
        b.rod((x - .55, y + s * .25, .52), (x - 1.35, y + s * .25, .12), .07, mc.wood(b))
    b.box((x + .58, y, .7), (.06, .68, .3), wood, bevel=.01)


def weapon_rack(b, x, y):
    for dx in (-.65, .65):
        b.box((x + dx, y, .65), (.11, .11, 1.3), mc.wood(b))
    for z in (.45, 1.15):
        b.box((x, y, z), (1.45, .09, .08), mc.wood(b))
    for i in range(5):
        px = x - .5 + i * .25
        b.rod((px, y - .12, 0), (px, y - .08, 1.85), .045, mc.pale(b))
        frustum(b, px, y - .08, 1.85, 2.1, .06, .005, mc.iron(b), 6)


def dummy(b, x, y):
    straw = b.mat("Stubble", (.68, .45, .08), bump=.8)
    b.rod((x, y, 0), (x, y, 1.5), .12, mc.wood(b))
    b.rod((x - .5, y, 1.2), (x + .5, y, 1.2), .09, mc.wood(b))
    b.ball((x, y, 1.05), (.45, .36, .62), straw)
    b.ball((x, y, 1.55), (.3, .3, .3), straw)
    disc(b, x - .5, y - .08, 1.15, .42, .05, paint(b, "Shield", CLOTH_RED))


def brazier(b, x, y):
    for i in range(3):
        a = math.tau * i / 3
        b.rod((x + .3 * math.cos(a), y + .3 * math.sin(a), 0), (x, y, .85), .05, mc.iron(b))
    frustum(b, x, y, .8, 1.02, .18, .3, mc.iron(b), 10)
    for i in range(6):
        a = math.tau * i / 6
        b.ball((x + .1 * math.cos(a), y + .1 * math.sin(a), 1.08), (.15, .15, .27), fire(b))


def banner(b, x, y, z, color):
    b.rod((x - .32, y, z), (x + .32, y, z), .05, bronze(b))
    b.poly([(x - .26, y, z - .03), (x + .26, y, z - .03), (x + .26, y, z - 1.15),
            (x, y, z - .9), (x - .26, y, z - 1.15)], [(0, 1, 2, 3, 4)],
           b.mat("Cloth", color, .9, bump=.3, scale=60))
    disc(b, x, y - .02, z - .45, .22, .03, bronze(b))


def palisade(b, a, c):
    a, c = Vector((*a, 0)), Vector((*c, 0))
    count = max(1, int((c - a).length / .27))
    for i in range(count + 1):
        p = a.lerp(c, i / count)
        h = 1.55 + b.r.uniform(-.1, .1)
        b.rod(p, p + Vector((0, 0, h)), .24, bark(b))
        frustum(b, p.x, p.y, h, h + .28, .12, .01, mc.pale(b), 8)


def battlements(b, w, d, z):
    stone = stone_mat(b)
    b.box((0, 0, z + .08), (w + .3, d + .3, .18), stone, bevel=.03)
    for length, depth, turn in ((w, d, 0), (d, w, 90), (w, d, 180), (d, w, 270)):
        with turned(b, turn):
            count = int(length / .7) + 1
            for i in range(count):
                u = -length / 2 + length * i / (count - 1)
                b.box((u, -depth / 2 - .04, z + .42), (.36, .28, .52), stone, bevel=.03)


def anvil(b, x, y):
    iron = mc.iron(b)
    b.rod((x, y, 0), (x, y, .45), .48, bark(b))
    b.box((x, y, .55), (.22, .2, .2), iron, bevel=.02)
    b.box((x, y, .72), (.52, .24, .17), iron, bevel=.02)
    b.box((x - .36, y, .73), (.26, .11, .1), iron, bevel=.03)
    b.rod((x + .1, y - .05, .84), (x + .45, y - .2, .84), .045, mc.pale(b))
    b.box((x + .1, y - .04, .87), (.11, .18, .11), iron, bevel=.015)


def forge(b, x, y, chimney_to):
    stone = stone_mat(b)
    b.box((x, y, .4), (1.3, 1.0, .8), stone, bevel=.05)
    b.box((x, y - .08, .82), (.85, .6, .07), dark(b))
    for _ in range(18):
        b.ball((x + b.r.uniform(-.32, .32), y - .08 + b.r.uniform(-.2, .2), .87),
               (.14, .14, .1), fire(b))
    frustum(b, x, y + .2, 1.5, 2.2, .7, .3, stone, 8)
    for dx in (-.55, .55):
        b.box((x + dx, y + .38, 1.15), (.16, .16, .75), stone)
    b.chimney(x, y + .25, 2.2, chimney_to)


def heap(b, x, y, color, radius, count, name="Coal"):
    material = b.mat(name, color, .7, bump=.8)
    for _ in range(count):
        r, a = b.r.random() * radius, b.r.uniform(0, math.tau)
        b.ball((x + r * math.cos(a), y + r * math.sin(a), .08 + (radius - r) * .45),
               (.24, .24, .19), material)


def oven(b, x, y, s):
    clay = b.mat("Clay", (.42, .17, .06), bump=.8, scale=9)
    b.box((x, y, .3 * s), (1.35 * s, 1.35 * s, .6 * s), stone_mat(b), bevel=.04)
    b.ball((x, y, .75 * s), (1.3 * s, 1.3 * s, 1.15 * s), clay)
    disc(b, x, y - .61 * s, .82 * s, .56 * s, .1, dark(b))
    b.ball((x, y - .66 * s, .7 * s), (.3 * s, .08, .14 * s), fire(b))
    frustum(b, x, y + .2 * s, 1.1 * s, 1.75 * s, .2 * s, .14 * s, clay, 10)


def loaves(b, x, y, z, count=8, spread=.55):
    crust = b.mat("Bread", (.48, .23, .05), .7, bump=.7, scale=30)
    for i in range(count):
        b.ball((x - spread + 2 * spread * (i % 4) / 3, y - .1 + .2 * (i // 4), z + .07),
               (.27, .17, .14), crust)


def goods(b, x, y, z, color, count=14):
    material = b.mat("Goods", color, .5)
    for _ in range(count):
        b.ball((x + b.r.uniform(-.24, .24), y + b.r.uniform(-.2, .2), z + b.r.uniform(.05, .14)),
               (.14, .14, .13), material)


def awning(b, x, y, z, w, d, color):
    count = max(4, int(w / .28))
    cream = paint(b, "Canvas", (.72, .66, .52))
    for i in range(count):
        material = paint(b, "Awning", color) if i % 2 else cream
        px = x - w / 2 + w / count * (i + .5)
        b.box((px, y, z), (w / count, d, .04), material, (.28, 0, 0))
        b.box((px, y - d * .49, z - d * .17), (w / count * .9, .03, .17), material)


def stall(b, x, y, color, wares):
    """wares: three colours, or None for bread."""
    for dx in (-.85, .85):
        b.box((x + dx, y - .45, .85), (.1, .1, 1.7), mc.wood(b))
        b.box((x + dx, y + .45, 1.1), (.1, .1, 2.2), mc.wood(b))
    table(b, x, y - .15, 1.7, .7, .75)
    for i, dx in enumerate((-.55, 0, .55)):
        if wares:
            crate(b, x + dx, y - .15, .83, .2)
            goods(b, x + dx, y - .15, 1.0, wares[i], 10)
        else:
            loaves(b, x + dx, y - .15, .83, 4, .2)
    awning(b, x, y, 1.95, 2.0, 1.35, color)


def cross(b, x, y, z, h):
    b.box((x, y, z + h / 2), (.11, .11, h), bronze(b), bevel=.015)
    b.box((x, y, z + h * .68), (h * .55, .1, .11), bronze(b), bevel=.015)


def arch_window(b, x, y, z, w, h, night):
    glass = b.mat("Glass", (.05, .11, .15), .15, glow=4.0 if night else 0.0)
    frame = stone_mat(b, (.48, .44, .36))
    b.box((x, y, z), (w, .06, h), glass)
    disc(b, x, y, z + h / 2, w, .06, glass)
    for dx in (-w / 2 - .05, 0, w / 2 + .05):
        b.box((x + dx, y - .04, z), (.11 if dx else .035, .1, h), frame)
    b.box((x, y - .05, z - h / 2 - .06), (w + .28, .18, .1), frame)
    previous = None
    for i in range(9):
        a = math.pi * i / 8
        p = (x + (w / 2 + .05) * math.cos(a), y - .04, z + h / 2 + (w / 2 + .05) * math.sin(a))
        if previous:
            b.rod(previous, p, .11, frame, False)
        previous = p


def side_windows(b, half_width, positions, z, w, h, night):
    for side in (-1, 1):
        with turned(b, 90 * side):
            for y in positions:
                arch_window(b, y * side, -half_width - .08, z, w, h, night)


def graves(b, spots):
    for x, y in spots:
        stone = stone_mat(b, (.33, .32, .29))
        tilt = b.r.uniform(-.12, .12)
        b.box((x, y, .28), (.38, .11, .56), stone, (0, tilt, 0), bevel=.04)
        b.ball((x + tilt * .28, y, .56), (.38, .11, .26), stone)


def herb_bed(b, x, y, w, d):
    b.box((x, y, .08), (w, d, .16), mc.wood(b), bevel=.02)
    b.box((x, y, .16), (w - .12, d - .12, .05), b.mat("Soil", (.08, .045, .018), bump=1, scale=14))
    leaf = b.mat("CropLeaf", (.05, .23, .03))
    flowers = [paint(b, "Petal", c) for c in ((.3, .08, .45), (.8, .6, .05), (.7, .7, .75))]
    for _ in range(int(w * d * 22)):
        px = x + b.r.uniform(-w / 2 + .14, w / 2 - .14)
        py = y + b.r.uniform(-d / 2 + .14, d / 2 - .14)
        h = b.r.uniform(.14, .3)
        b.ball((px, py, .18 + h / 2), (.13, .13, h), leaf)
        if b.r.random() < .3:
            b.ball((px, py, .2 + h), (.07, .07, .06), b.r.choice(flowers))


def drying_rack(b, x, y):
    for dx in (-.7, .7):
        b.box((x + dx, y, .8), (.09, .09, 1.6), mc.wood(b))
    b.rod((x - .75, y, 1.55), (x + .75, y, 1.55), .06, mc.wood(b))
    herb = b.mat("Herb", (.14, .20, .05), bump=.8)
    for i in range(6):
        px = x - .55 + i * .22
        b.rod((px, y, 1.53), (px, y, 1.35), .02, mc.pale(b))
        frustum(b, px, y, 1.0, 1.35, .11, .03, herb, 8)


def cauldron(b, x, y):
    iron = mc.iron(b)
    b.ball((x, y, .55), (.7, .7, .5), iron)
    b.ball((x, y, .74), (.52, .52, .08), paint(b, "Brew", (.08, .22, .06)))
    for i in range(3):
        a = math.tau * i / 3
        b.rod((x + .55 * math.cos(a), y + .55 * math.sin(a), 0), (x, y, 1.55), .05, iron)
        b.ball((x + .15 * math.cos(a), y + .15 * math.sin(a), .13), (.15, .15, .27), fire(b))


def well(b, x, y, color):
    for i in range(12):
        a = math.tau * i / 12
        b.box((x + .55 * math.cos(a), y + .55 * math.sin(a), .34), (.2, .3, .68),
              stone_mat(b), (0, 0, a), bevel=.03)
    for dx in (-.65, .65):
        b.box((x + dx, y, .95), (.1, .1, 1.9), mc.wood(b))
    b.rod((x - .65, y, 1.45), (x + .65, y, 1.45), .11, mc.wood(b))
    pyramid(b, x, y, 1.6, 1.3, 1.85, .55, b.mat("Ridge", color, bump=.5))


def millstones(b, x, y):
    stone = stone_mat(b, (.36, .34, .30))
    b.box((x, y, .25), (1.3, 1.3, .5), mc.wood(b), bevel=.04)
    frustum(b, x, y, .5, .68, .62, .62, stone)
    frustum(b, x, y, .72, .94, .55, .55, stone)
    frustum(b, x, y, .94, .96, .14, .14, dark(b), 10)
    b.rod((x + .38, y, .94), (x + .38, y, 1.3), .07, mc.wood(b))


def sails(b, x, y, z, length, width):
    """Four lattice sails, exported as a separate part so the game can turn them."""
    before = set(b.col.objects)
    wood = mc.wood(b)
    canvas = b.mat("Canvas", (.72, .66, .52), .95, bump=.3, scale=60)
    hub = Vector((x, y, z))
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        along = Vector((math.cos(a), 0, math.sin(a)))
        across = Vector((-math.sin(a), 0, math.cos(a)))
        b.rod(hub, hub + along * length, .11, wood, False)
        mid = hub + along * length * .61 + across * width / 2 + Vector((0, .04, 0))
        b.box(mid, (length * .76, .025, width * .92), canvas, (0, -a, 0))
        for k in range(6):
            p = hub + along * length * (.23 + .154 * k)
            b.rod(p, p + across * width, .045, wood, False)
        b.rod(hub + along * length * .23 + across * width,
              hub + along * length + across * width, .05, wood, False)
    b.rod((x, y - .16, z), (x, y + .16, z), .42, mc.iron(b))
    for o in set(b.col.objects) - before:
        o.name = "Spin"
    b.col["spin_pivot"] = tuple(b.origin + hub)
    b.rod((x, y + .1, z), (x, y + .75, z), .2, wood)      # fixed axle


def bell_turret(b, x, y, z):
    for dx in (-.35, .35):
        for dy in (-.35, .35):
            b.box((x + dx, y + dy, z + .45), (.11, .11, .9), mc.wood(b))
    b.box((x, y, z), (.95, .95, .12), mc.wood(b))
    frustum(b, x, y, z + .25, z + .65, .24, .09, bronze(b), 12)
    pyramid(b, x, y, 1.1, 1.1, z + .9, .75, b.mat("Ridge", SLATE, bump=.5))


# ---------------------------------------------------------------- builder
def builder_1(b, p):
    with mc.moved(b, -1.5, 1.1):
        mc.shed(b, 3.2, 2.4, 2.1, THATCH, "thatch")
        table(b, 0, 0, 1.9, .8)
    beams(b, 2.6, .9, 3)
    blocks(b, 2.7, -1.6, 3)
    ladder(b, (.55, -.9, 0), (.55, -.05, 2.3))
    crate(b, -3.6, -1.3)
    b.barrel(-3.7, -.3)


def builder_2(b, p):
    with mc.moved(b, -2.4, 1.6):
        mc.workshop(b, 3.6, 3.0, 2.7, p, SHINGLE, "shingle", .8)
        b.chimney(-1.0, .5, 2.7, 4.6)
    with mc.moved(b, 2.3, 2.2):
        mc.shed(b, 3.0, 2.2, 2.2, SHINGLE, "shingle")
        beams(b, 0, 0, 4)
    with mc.moved(b, 2.9, -.7):
        b.stone_wall(2.6, .5, 0, 1.5, STONE)
        scaffold(b, 0, -.15, 2.6, 1)
    blocks(b, -3.8, -2.3, 3)
    cart(b, -1.6, -2.9)
    b.barrel(1.2, -2.2)
    sack(b, 1.7, -2.5)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


def builder_3(b, p):
    with mc.moved(b, -2.2, 1.6):
        mc.workshop(b, 4.8, 3.6, 3.8, p, SLATE, "tile", 3.8)
        b.chimney(-1.6, .6, 3.8, 6.1)
        for x in (-1.5, 0, 1.5):
            b.window(x, -1.92, 2.95, .55, .7, p.night, shutters=False)
        banner(b, 1.0, -2.05, 2.55, CLOTH_BLUE)
    with mc.moved(b, 2.9, .2):
        b.stone_wall(3.0, .6, 0, 2.7, STONE)
        scaffold(b, 0, -.2, 3.0, 2)
    with mc.moved(b, 3.8, 2.6):          # hoist
        for dx in (-.6, .6):
            b.rod((dx, 0, 0), (0, 0, 4.2), .16, mc.wood(b), False)
        b.rod((0, 0, 4.2), (-1.6, -.6, 4.7), .14, mc.wood(b), False)
        b.rod((-1.6, -.6, 4.7), (-1.6, -.6, 3.4), .035, mc.iron(b))
        b.box((-1.6, -.6, 3.3), (1.3, .22, .2), mc.pale(b), bevel=.02)
    beams(b, -.4, -2.5, 4)
    blocks(b, -3.9, -2.6, 4)
    blocks(b, 2.2, -2.6, 2)
    cart(b, 4.3, -2.7)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


# ---------------------------------------------------------------- guard
def guard_1(b, p):
    """Wooden watch platform."""
    with mc.moved(b, 0, 1.0):
        for dx in (-1.0, 1.0):
            for dy in (-1.0, 1.0):
                b.rod((dx * 1.15, dy * 1.15, 0), (dx, dy, 2.8), .18, mc.wood(b), False)
                b.box((dx, dy, 3.75), (.12, .12, 1.9), mc.wood(b))
        for i in range(8):
            b.box((-.98 + i * .28, 0, 2.8), (.26, 2.3, .09), mc.pale(b), bevel=.01)
        for turn in (90, 180, 270):
            with turned(b, turn):
                for z in (3.25, 3.6):
                    b.rod((-1.05, -1.05, z), (1.05, -1.05, z), .07, mc.wood(b))
        for dy in (-1.0, 1.0):
            b.rod((-1.0, dy, .4), (1.0, dy, 2.5), .09, mc.wood(b), False)
        pyramid(b, 0, 0, 2.9, 2.9, 4.65, 1.2, b.mat("thatch", THATCH, bump=.9, scale=25))
        ladder(b, (0, -2.3, 0), (0, -1.15, 2.85))
    weapon_rack(b, -2.8, -.9)
    brazier(b, 2.4, -1.4)
    palisade(b, (-3.8, 3.4), (3.8, 3.4))


def guard_2(b, p):
    """Watchtower with a timber upper floor."""
    with mc.moved(b, 0, 1.2):
        b.stone_wall(2.8, 2.8, 0, 2.4, STONE, [(0, 1.0, 1.2, 2.1)])
        b.door(0, -1.5, .02, .95, 1.9, grand=True)
        b.box((0, 0, 3.4), (2.9, 2.9, 2.0), plaster(b))
        b.timber_frame(3.0, 3.0, 2.4, 4.4, mc.wood(b))
        b.window(0, -1.6, 3.45, .5, .65, p.night, shutters=False)
        b.box((0, 0, 4.5), (3.5, 3.5, .16), mc.pale(b), bevel=.02)
        for turn in (0, 90, 180, 270):
            with turned(b, turn):
                for u in (-1.6, -.55, .55):
                    b.box((u, -1.65, 5.3), (.12, .12, 1.5), mc.wood(b))
                b.rod((-1.65, -1.65, 5.1), (1.65, -1.65, 5.1), .09, mc.wood(b))
        pyramid(b, 0, 0, 4.0, 4.0, 6.05, 1.7, b.mat("shingle", SHINGLE, bump=.9, scale=25))
        b.lantern(.85, -1.62, 1.85, p.night)
    weapon_rack(b, -3.0, -1.0)
    dummy(b, 3.1, -1.6)
    brazier(b, 1.5, -2.2)
    palisade(b, (-4.6, 4.0), (4.6, 4.0))
    palisade(b, (-4.6, -1.8), (-4.6, 4.0))
    palisade(b, (4.6, 4.0), (4.6, -.2))


def guard_3(b, p):
    """Stone keep with walled yard."""
    with mc.moved(b, 0, 1.4):
        b.stone_wall(3.8, 3.8, 0, 6.0, STONE, [(0, 1.2, 1.6, 2.5)])
        b.door(0, -2.0, .02, 1.35, 2.3, grand=True)
        for z in (3.4, 4.9):
            for x in (-1.0, 1.0):
                arch_window(b, x, -2.0, z, .34, .7, p.night)
        battlements(b, 3.8, 3.8, 6.0)
        for x in (-1.3, 1.3):
            banner(b, x, -2.15, 2.9, CLOTH_RED)
        b.rod((0, 0, 6.0), (0, 0, 8.4), .09, mc.wood(b))
        b.poly([(0, 0, 8.35), (1.2, 0, 8.05), (0, 0, 7.75)], [(0, 1, 2)],
               paint(b, "Cloth", CLOTH_RED))
        for x in (-.95, .95):
            b.lantern(x, -2.12, 1.9, p.night)
    stone = stone_mat(b)
    for x, y, w, turn in ((0, 4.8, 9.8, 0), (-4.9, 1.4, 6.8, 90), (4.9, 1.4, 6.8, 90),
                          (-3.3, -2.0, 3.2, 0), (3.3, -2.0, 3.2, 0)):
        with mc.moved(b, x, y), turned(b, turn):
            b.stone_wall(w, .55, 0, 1.9, STONE)
            count = int(w / .75)
            for i in range(count):
                b.box((-w / 2 + w / count * (i + .5), 0, 2.08), (.38, .55, .36), stone, bevel=.03)
    for x in (-1.75, 1.75):
        with mc.moved(b, x, -2.0):
            b.stone_wall(.75, .75, 0, 3.0, STONE)
            pyramid(b, 0, 0, 1.0, 1.0, 3.0, .7, b.mat("tile", SLATE, bump=.9, scale=25))
    weapon_rack(b, -3.6, -.4)
    weapon_rack(b, -3.6, 1.2)
    dummy(b, 3.4, -.6)
    dummy(b, 3.4, .9)
    brazier(b, -1.6, -3.0)
    brazier(b, 1.6, -3.0)


# ---------------------------------------------------------------- mill
def mill_1(b, p):
    """Hand quern under a shelter."""
    with mc.moved(b, -.6, .8):
        mc.shed(b, 3.4, 2.6, 2.2, THATCH, "thatch")
        millstones(b, 0, 0)
    for x, y in ((2.0, .4), (2.45, .1), (2.15, -.25), (2.3, 1.3)):
        sack(b, x, y)
    table(b, 2.8, -1.7, 1.2, .6)
    goods(b, 2.8, -1.7, .85, (.75, .65, .42))
    b.barrel(-3.2, -.8)


def mill_2(b, p):
    """Post windmill."""
    wood, pale = mc.wood(b), mc.pale(b)
    with mc.moved(b, 0, 1.0):
        for turn in (45, 135):
            with turned(b, turn):
                b.box((0, 0, .18), (4.0, .28, .3), wood, bevel=.03)
        b.rod((0, 0, .2), (0, 0, 2.2), .42, wood, False)
        for x, y in ((-1.35, -1.35), (1.35, -1.35), (1.35, 1.35), (-1.35, 1.35)):
            b.rod((x, y, .3), (0, 0, 1.75), .17, wood, False)
        b.box((0, 0, 3.45), (2.4, 2.4, 2.5), pale, bevel=.03)
        for turn in (0, 90, 180, 270):
            with turned(b, turn):
                for i in range(9):
                    b.box((-1.2 + i * .3, -1.21, 3.45), (.035, .03, 2.5), wood)
        with turned(b, -90):
            b.gable_roof(2.4, 2.4, 4.7, 1.15, SHINGLE, "shingle", pale, wood)
        with turned(b, 90):
            b.door(0, -1.25, 2.2, .75, 1.5)
        ladder(b, (2.7, 0, 0), (1.35, 0, 2.2), .1)
        for i in range(7):
            f = (i + .5) / 7
            b.box((2.7 - 1.35 * f, 0, 2.2 * f), (.3, .8, .07), pale)
        sails(b, 0, -1.8, 3.85, 3.1, .7)
    for x, y in ((-2.6, -.6), (-3.0, -.2), (-2.5, .1)):
        sack(b, x, y)
    cart(b, -2.6, -2.6)
    b.barrel(3.4, -1.6)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


def mill_3(b, p):
    """Stone tower windmill with a grain store."""
    with mc.moved(b, -1.0, 1.2):
        frustum(b, 0, 0, 0, 5.4, 2.0, 1.45, stone_mat(b, (.36, .32, .26)), 20)
        for row in range(18):
            z = .15 + row * .3
            r = 2.0 - .55 * z / 5.4
            count = int(math.tau * r / .5)
            for i in range(count):
                a = math.tau * (i + .5 * (row % 2)) / count
                stone = b.mat("Stone", b.shade(STONE), bump=.8, scale=12)
                b.box((r * math.cos(a), r * math.sin(a), z), (.1, math.tau * r / count - .04, .27),
                      stone, (0, 0, a), bevel=.02)
        frustum(b, 0, 0, 5.4, 5.62, 1.65, 1.65, mc.wood(b), 20)
        frustum(b, 0, 0, 5.62, 7.2, 1.7, .06, b.mat("shingle", SHINGLE, bump=.9, scale=25), 20)
        b.door(0, -2.08, .02, 1.0, 1.95, grand=True)
        b.window(0, -1.86, 2.85, .5, .65, p.night, shutters=False)
        b.lantern(.8, -2.05, 1.8, p.night)
        sails(b, 0, -2.15, 5.25, 3.7, .85)
    with mc.moved(b, 3.3, 1.5):
        mc.workshop(b, 2.8, 2.8, 2.6, p, RED, "tile", .8)
    for x, y in ((2.2, -.7), (2.65, -.8), (3.1, -.65), (2.4, -1.2), (2.9, -1.2)):
        sack(b, x, y)
    cart(b, -3.4, -2.4)
    millstones(b, 4.3, -2.2)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


# ---------------------------------------------------------------- bakery
def bakery_1(b, p):
    oven(b, 1.7, .6, 1.3)
    with mc.moved(b, -1.7, .7):
        mc.shed(b, 2.6, 2.0, 2.0, THATCH, "thatch")
        table(b, 0, -.3, 1.8, .7)
        loaves(b, 0, -.3, .88)
    b.woodpile(3.5, .7)
    sack(b, -3.4, -.8)
    sack(b, -3.0, -1.0)


def bakery_2(b, p):
    with mc.moved(b, -1.5, 1.5):
        mc.workshop(b, 3.8, 3.0, 2.7, p, RED, "tile", .8)
        b.chimney(1.2, .5, 2.7, 4.8)
    oven(b, 2.3, 1.6, 1.3)
    stall(b, 2.5, -1.5, CLOTH_RED, None)
    b.woodpile(4.3, 1.6)
    for x, y in ((-4.2, -.4), (-3.8, -.7), (-4.3, -1.0)):
        sack(b, x, y)
    b.barrel(.9, .2)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


def bakery_3(b, p):
    with mc.moved(b, -1.7, 1.6):
        mc.workshop(b, 5.0, 3.6, 3.9, p, RED, "tile", 2.7)
        for x in (-1.6, 1.6):
            b.chimney(x, .6, 3.9, 6.5)
        for x in (-1.5, 0, 1.5):
            b.window(x, -1.95, 3.3, .6, .6, p.night, shutters=False)
        awning(b, 0, -2.35, 2.45, 2.0, 1.0, CLOTH_RED)
    with mc.moved(b, 3.3, 1.9):
        mc.shed(b, 2.8, 2.4, 2.5, RED, "tile")
        oven(b, 0, 0, 1.45)
    stall(b, 2.6, -1.9, CLOTH_RED, None)
    stall(b, -3.2, -2.2, CLOTH_RED, None)
    b.woodpile(4.8, -.2)
    for x, y in ((.9, .1), (1.3, -.1), (.95, -.4)):
        sack(b, x, y)
    cart(b, 4.3, -3.2)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


# ---------------------------------------------------------------- smithy
def smithy_1(b, p):
    with mc.moved(b, -.8, 1.0):
        mc.shed(b, 3.4, 2.6, 2.2, THATCH, "thatch")
        forge(b, -.8, .3, 3.9)
        anvil(b, .8, -.5)
    heap(b, 2.3, 1.0, (.012, .011, .012), .8, 45)
    b.barrel(1.9, -.7)
    crate(b, -3.4, -1.0)


def smithy_2(b, p):
    with mc.moved(b, -2.4, 1.7):
        mc.workshop(b, 3.4, 3.0, 2.7, p, SHINGLE, "shingle", 2.7)
    with mc.moved(b, 2.0, 1.4):
        mc.shed(b, 3.4, 2.8, 2.4, SHINGLE, "shingle")
        forge(b, -.6, .4, 4.6)
        anvil(b, .8, -.5)
    disc(b, -.2, -1.6, .62, .9, .2, stone_mat(b, (.38, .36, .32)))     # grindstone
    for dy in (-.18, .18):
        b.box((-.2, -1.6 + dy, .33), (.14, .09, .66), mc.wood(b))
    weapon_rack(b, -3.6, -1.6)
    heap(b, 4.4, .9, (.012, .011, .012), .8, 45)
    b.barrel(2.9, -.8)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


def smithy_3(b, p):
    with mc.moved(b, -2.2, 1.7):
        mc.workshop(b, 4.6, 3.6, 3.8, p, SLATE, "tile", 3.8)
        b.chimney(-1.5, .6, 3.8, 6.1)
        for x in (-1.3, 1.3):
            b.window(x, -1.92, 2.95, .6, .7, p.night, shutters=False)
        banner(b, 0, -2.05, 3.55, CLOTH_RED)
    with mc.moved(b, 2.7, 1.3):
        mc.shed(b, 4.2, 3.0, 2.6, SLATE, "tile")
        forge(b, -1.1, .5, 5.6)
        forge(b, .8, .5, 5.6)
        anvil(b, -.9, -.8)
        anvil(b, 1.0, -.8)
    weapon_rack(b, -3.9, -1.6)
    weapon_rack(b, -2.2, -1.6)
    ingot = b.mat("Iron", (.06, .06, .065), .4, 1.0)
    for row in range(3):
        for i in range(4 - row):
            b.box((1.8 + i * .28 + row * .14, -2.4, .08 + row * .13), (.24, .55, .12), ingot, bevel=.02)
    heap(b, 4.6, -1.5, (.012, .011, .012), .8, 45)
    b.barrel(.6, -1.2)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


# ---------------------------------------------------------------- school
def slate_board(b, x, y):
    for dx in (-.6, .6):
        b.box((x + dx, y, .65), (.09, .09, 1.3), mc.wood(b))
    b.box((x, y, 1.05), (1.35, .07, .75), paint(b, "Slate", (.012, .017, .022)))
    chalk = paint(b, "Chalk", (.75, .75, .7))
    for i in range(3):
        b.box((x - .15 + i * .08, y - .045, 1.22 - i * .17), (.6, .01, .025), chalk)


def school_1(b, p):
    with mc.moved(b, 0, 1.0):
        mc.shed(b, 4.2, 3.0, 2.3, THATCH, "thatch")
        slate_board(b, 0, .9)
        for y in (-.9, -.15):
            for x in (-1.0, 1.0):
                bench(b, x, y, 1.4)
    table(b, -3.3, .2, .9, .6, .85)
    for i, color in enumerate((CLOTH_RED, CLOTH_GREEN, CLOTH_BLUE)):
        b.box((-3.3, .2, .94 + i * .09), (.36, .26, .08), paint(b, "Book", color), (0, 0, i * .3))


def school_2(b, p):
    with mc.moved(b, -1.0, 1.6):
        mc.workshop(b, 4.6, 3.2, 2.9, p, SHINGLE, "shingle", .8)
        bell_turret(b, 1.3, 0, 4.35)
        b.chimney(-1.6, .5, 2.9, 4.9)
    slate_board(b, 3.6, .2)
    for y in (-1.0, -1.8, -2.6):
        bench(b, 3.5, y, 1.8)
    bench(b, -3.4, -1.6, 1.8)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


def school_3(b, p):
    with mc.moved(b, -1.3, 1.6):
        mc.workshop(b, 5.6, 3.8, 4.0, p, SLATE, "tile", 2.6)
        for x in (-1.8, -.6, .6, 1.8):
            arch_window(b, x, -1.98, 3.15, .55, .6, p.night)
        b.chimney(-2.0, .6, 4.0, 6.5)
    with mc.moved(b, 2.6, 1.2):
        b.stone_wall(1.9, 1.9, 0, 5.8, STONE, [(0, 1.0, 1.1, 2.0)])
        b.door(0, -1.05, .02, .85, 1.85)
        for z in (3.0, 4.6):
            arch_window(b, 0, -1.04, z, .42, .65, p.night)
        bell_turret(b, 0, 0, 5.9)
        pyramid(b, 0, 0, 2.3, 2.3, 5.75, .45, b.mat("tile", SLATE, bump=.9, scale=25))
    slate_board(b, -4.0, -1.0)
    for y in (-2.0, -2.8):
        for x in (-4.0, -2.0):
            bench(b, x, y, 1.6)
    well(b, 3.9, -2.4, SLATE)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


# ---------------------------------------------------------------- healer
def healer_1(b, p):
    with mc.moved(b, -1.2, 1.4):
        mc.workshop(b, 2.9, 2.6, 2.3, p, THATCH, "thatch", .5)
        b.chimney(-.8, .5, 2.3, 3.9)
    drying_rack(b, 2.2, 1.0)
    cauldron(b, 2.3, -.8)
    herb_bed(b, -3.2, -1.7, 1.8, 1.0)


def healer_2(b, p):
    with mc.moved(b, -1.4, 1.7):
        mc.workshop(b, 3.8, 3.0, 2.7, p, GREEN, "shingle", .7)
        b.chimney(-1.2, .5, 2.7, 4.8)
    drying_rack(b, 1.8, 1.8)
    cauldron(b, 1.6, -.2)
    for x, y in ((3.6, 1.2), (3.6, -.3), (-3.3, -1.5), (-3.3, -2.9)):
        herb_bed(b, x, y, 2.0, 1.0)
    well(b, 3.6, -2.5, GREEN)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


def healer_3(b, p):
    """Infirmary with a sick ward porch and a physic garden."""
    with mc.moved(b, -1.4, 1.9):
        mc.workshop(b, 6.0, 3.2, 3.4, p, GREEN, "tile", 1.4)
        for x in (-2.0, -.9, .9, 2.0):
            arch_window(b, x, -1.72, 2.6, .5, .45, p.night)
        for x in (-2.0, 2.0):
            b.chimney(x, .55, 3.4, 5.8)
    with mc.moved(b, 3.3, 1.3):
        mc.shed(b, 2.9, 3.0, 2.4, GREEN, "tile")
        for x in (-.65, .65):
            b.box((x, .1, .28), (.85, 1.8, .24), mc.wood(b), bevel=.02)
            b.box((x, 0, .46), (.8, 1.65, .14), paint(b, "Canvas", (.72, .66, .52)), bevel=.05)
            b.box((x, .68, .58), (.55, .32, .14), paint(b, "Pillow", (.8, .78, .7)), bevel=.06)
    for x, y in ((-4.2, -1.4), (-4.2, -2.9), (-2.0, -1.4), (-2.0, -2.9)):
        herb_bed(b, x, y, 1.8, 1.0)
    drying_rack(b, 2.0, -1.2)
    cauldron(b, 2.0, -2.9)
    well(b, 4.3, -2.3, GREEN)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


# ---------------------------------------------------------------- church
def nave(b, width, length, h, rise, color, kind, stone=True):
    """Hall with its ridge running front to back, gable end facing the path."""
    with turned(b, -90):
        if stone:
            b.stone_wall(length, width, 0, h, (.36, .32, .26))
            gable = stone_mat(b, (.36, .32, .26))
        else:
            gable = plaster(b)
            b.box((0, 0, h / 2), (length - .06, width - .06, h), gable)
            b.timber_frame(length, width, 0, h, mc.wood(b))
        b.gable_roof(length, width, h, rise, color, kind, gable, mc.wood(b))


def church_1(b, p):
    """Timber chapel."""
    with mc.moved(b, 0, .9):
        nave(b, 3.0, 4.0, 2.6, 1.8, SHINGLE, "shingle", stone=False)
        b.door(0, -2.13, .02, 1.0, 2.0, grand=True)
        side_windows(b, 1.5, (-.8, .9), 1.5, .4, .65, p.night)
        cross(b, 0, -2.3, 4.45, .9)
    graves(b, ((-3.1, .2), (-3.8, .5), (-3.3, 1.5), (-4.0, 1.9)))


def church_2(b, p):
    """Stone church with a bell tower."""
    with mc.moved(b, -.9, 1.3):
        nave(b, 3.6, 5.4, 3.2, 2.0, SLATE, "tile")
        b.door(0, -2.83, .02, 1.3, 2.3, grand=True)
        arch_window(b, 0, -2.86, 3.55, .65, .5, p.night)
        side_windows(b, 1.8, (-1.6, 0, 1.6), 1.75, .5, 1.1, p.night)
        cross(b, 0, -3.0, 5.3, .85)
    with mc.moved(b, 2.0, -.4):
        b.stone_wall(1.9, 1.9, 0, 6.0, (.36, .32, .26))
        for turn in (0, 90, 180, 270):
            with turned(b, turn):
                arch_window(b, 0, -1.04, 4.9, .55, .8, p.night)
        arch_window(b, 0, -1.04, 2.4, .35, .8, p.night)
        pyramid(b, 0, 0, 2.4, 2.4, 6.0, 2.4, b.mat("tile", SLATE, bump=.9, scale=25))
        cross(b, 0, 0, 8.3, .9)
    graves(b, ((-4.0, -.8), (-4.6, -.5), (-4.1, .6), (-4.7, 1.0), (-4.2, 2.1), (3.8, 2.2), (4.4, 2.6)))
    b.fence(5.6, -4.6, 4.8, gate=1.3)


def church_3(b, p):
    """Great church with twin spired towers."""
    stone = stone_mat(b, (.36, .32, .26))
    with mc.moved(b, 0, 1.2):
        nave(b, 4.0, 6.8, 4.4, 2.7, SLATE, "tile")
        side_windows(b, 2.0, (-1.3, .3, 1.9), 2.4, .6, 1.6, p.night)
        for side in (-1, 1):                              # buttresses
            for y in (-.5, 1.1, 2.7):
                b.box((side * 2.3, y, 1.6), (.55, .38, 3.2), stone, bevel=.04)
                b.rod((side * 2.45, y, 3.1), (side * 2.0, y, 3.9), .3, stone, False)
        b.door(0, -3.53, .02, 1.6, 2.6, grand=True)
        for i in range(2):
            b.box((0, -3.75 - i * .22, .1 - i * .05), (2.2 + i * .3, .28, .2 - i * .08), stone, bevel=.02)
        glass = b.mat("Glass", (.10, .05, .20), .15, glow=4.0 if p.night else 0.0)
        disc(b, 0, -3.55, 4.1, 1.35, .08, glass)
        for i in range(8):
            a = math.tau * i / 8
            rim = (.72 * math.cos(a), -3.6, 4.1 + .72 * math.sin(a))
            following = (.72 * math.cos(a + math.tau / 8), -3.6, 4.1 + .72 * math.sin(a + math.tau / 8))
            b.rod((0, -3.6, 4.1), rim, .06, stone, False)
            b.rod(rim, following, .12, stone, False)
        cross(b, 0, -3.7, 7.2, 1.0)
    for x in (-2.85, 2.85):
        with mc.moved(b, x, -1.45):
            b.stone_wall(1.7, 1.7, 0, 7.0, (.36, .32, .26))
            arch_window(b, 0, -.94, 2.2, .42, 1.0, p.night)
            for turn in (0, 90, 180, 270):
                with turned(b, turn):
                    arch_window(b, 0, -.94, 5.8, .5, .9, p.night)
            b.box((0, 0, 7.05), (2.05, 2.05, .16), stone, bevel=.03)
            pyramid(b, 0, 0, 1.9, 1.9, 7.1, 3.2, b.mat("tile", SLATE, bump=.9, scale=25))
            cross(b, 0, 0, 10.2, .85)
    graves(b, ((-4.6, .6), (-5.0, 1.6), (-4.5, 2.6), (-5.0, 3.6), (4.6, .6), (5.0, 1.6), (4.5, 2.6)))
    b.fence(5.6, -4.6, 4.8, gate=1.3)


# ---------------------------------------------------------------- market
APPLES, GREENS, ONIONS = (.6, .03, .01), (.12, .35, .05), (.6, .32, .07)
POTS, WOOL, PLUMS = (.35, .12, .04), (.7, .68, .6), (.16, .03, .22)


def market_1(b, p):
    stall(b, -1.6, .6, CLOTH_RED, (APPLES, GREENS, ONIONS))
    cart(b, 2.6, .5)
    crate(b, -3.6, .4)
    crate(b, -3.5, -.3, 0, .45)
    sack(b, 1.0, .9)
    sack(b, 1.45, 1.1)
    b.barrel(.6, 1.8)


def market_2(b, p):
    stall(b, -3.0, .4, CLOTH_RED, (APPLES, GREENS, ONIONS))
    stall(b, 0, 2.4, CLOTH_GREEN, (POTS, WOOL, POTS))
    stall(b, 3.0, .4, CLOTH_BLUE, (PLUMS, APPLES, GREENS))
    for x, y in ((-2.4, 2.6), (2.3, 2.5), (2.9, 2.7)):
        crate(b, x, y)
    for x, y in ((-4.2, 1.8), (-3.8, 2.0), (4.2, -1.2)):
        sack(b, x, y)
    cart(b, -2.8, -2.6)
    b.barrel(2.4, -2.2)
    b.barrel(3.0, -2.5)
    for x in (-1.5, 1.5):
        b.rod((x, -3.6, 0), (x, -3.6, 2.6), .1, mc.wood(b))
        banner(b, x, -3.7, 2.5, CLOTH_RED)


def market_3(b, p):
    """Covered market hall beside the merchant's house."""
    with mc.moved(b, -3.4, 2.0):
        mc.workshop(b, 3.0, 3.2, 3.8, p, RED, "tile", 1.0)
        b.chimney(-.9, .6, 3.8, 6.0)
        for x in (-.8, .8):
            b.window(x, -1.73, 2.95, .55, .7, p.night, flowers=True)
    with mc.moved(b, 1.8, 1.8):
        mc.shed(b, 5.6, 3.2, 3.0, RED, "tile")
        for x, wares in ((-1.5, (APPLES, ONIONS, GREENS)), (1.5, (POTS, WOOL, PLUMS))):
            table(b, x, -.5, 1.9, .75)
            for dx, color in zip((-.6, 0, .6), wares):
                goods(b, x + dx, -.5, .84, color, 12)
            crate(b, x, .8)
        for x in (-2.8, 0, 2.8):
            banner(b, x, -1.72, 2.75, CLOTH_BLUE)
    stall(b, -3.4, -2.0, CLOTH_GREEN, (GREENS, APPLES, PLUMS))
    stall(b, 3.4, -2.0, CLOTH_RED, None)
    stone = stone_mat(b, (.36, .32, .26))                  # market cross
    for i, r in enumerate((.85, .62, .4)):
        frustum(b, 1.3, -2.6, i * .16, (i + 1) * .16, r, r, stone, 8)
    b.rod((1.3, -2.6, .4), (1.3, -2.6, 2.3), .2, stone)
    cross(b, 1.3, -2.6, 2.3, .65)
    cart(b, -.4, -.9)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


# name, key, panel title, level names, level builders
BUILDINGS = (
    ("Builder", "builder", "Builder's yard", ("Shelter", "Workshop", "Guild yard"),
     (builder_1, builder_2, builder_3)),
    ("Guard", "guard", "Guard post", ("Watch platform", "Watchtower", "Keep"),
     (guard_1, guard_2, guard_3)),
    ("Mill", "mill", "Mill", ("Hand quern", "Post mill", "Tower mill"), (mill_1, mill_2, mill_3)),
    ("Bakery", "bakery", "Bakery", ("Clay oven", "Bakehouse", "Large bakery"),
     (bakery_1, bakery_2, bakery_3)),
    ("Smithy", "smithy", "Blacksmith", ("Open forge", "Smithy", "Armourer's works"),
     (smithy_1, smithy_2, smithy_3)),
    ("School", "school", "School", ("Teaching shelter", "Schoolhouse", "Academy"),
     (school_1, school_2, school_3)),
    ("Healer", "healer", "Healer", ("Herb hut", "Healer's house", "Infirmary"),
     (healer_1, healer_2, healer_3)),
    ("Church", "church", "Church", ("Timber chapel", "Stone church", "Great church"),
     (church_1, church_2, church_3)),
    ("Market", "market", "Market", ("Stall", "Market square", "Market hall"),
     (market_1, market_2, market_3)),
)

REGISTERED = {
    key: mc.register_building(f"MedievalTown{name}", key, title, levels,
                              dict(zip("123", builders)))
    for name, key, title, levels, builders in BUILDINGS}


def register():
    for reg, _, _ in REGISTERED.values():
        reg()


def unregister():
    for _, unreg, _ in reversed(list(REGISTERED.values())):
        unreg()


if __name__ == "__main__":
    register()
    REGISTERED["builder"][2]()
