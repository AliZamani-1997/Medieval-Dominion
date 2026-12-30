"""Decorations: bushes, flowers, fallen logs and loose rocks.
Each one is a single low-poly mesh with one material, with its origin on the ground.
Needs medieval_raw_materials.py, medieval_resource.py, medieval_common.py and medieval_house.py."""
bl_info = {"name": "Medieval Decorations", "blender": (3, 6, 0),
           "category": "Add Mesh", "location": "View3D > Sidebar > Resources"}

import math
import random
import bpy
from mathutils import Vector, Matrix, noise
from bpy.props import EnumProperty, IntProperty, PointerProperty

try:
    import medieval_raw_materials as raw
except ImportError:
    raw = bpy.data.texts["medieval_raw_materials.py"].as_module()

mc = raw.mc
V = Vector
mix, shade, smooth, clamp = raw.mix, raw.shade, raw.smooth, raw.clamp
UP = V((0, 0, 1))
PREFIX = "MedievalResource_decor"

KINDS = {"BUSH": ("Round", "Wild rose", "Juniper", "Fern", "Dry"),
         "FLOWERS": ("Poppy", "Daisy", "Bluebell", "Tulip", "Mixed", "Tall grass"),
         "LOG": ("Mossy log", "Birch log", "Hollow log", "Dead branch", "Stump"),
         "ROCK": ("Boulder", "Cluster", "Slabs", "Standing stone", "Pebbles")}
MOSS = (.055, .11, .012)
STONE = ((.20, .18, .15), (.27, .23, .17), (.14, .14, .13), (.23, .22, .21))


def rand_dir(r):
    return V((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized()


def around(r, radius):
    a, d = r.uniform(0, math.tau), radius * math.sqrt(r.random())
    return V((d * math.cos(a), d * math.sin(a), 0))


def leaf(p, base, direction, length, width, col, fold=.18):
    """Two triangles folded along the middle."""
    d = V(direction).normalized()
    side = d.cross(UP)
    side = side.normalized() if side.length > 1e-4 else V((1, 0, 0))
    n = side.cross(d)
    base = V(base)
    mid = base + d * length * .48 + n * width * fold
    p.add([base, mid - side * width / 2, base + d * length, mid + side * width / 2],
          [(0, 1, 2), (0, 2, 3)],
          [shade(col, .75), col, shade(col, 1.3), shade(col, 1.08)])


def blades(p, r, centre, count, spread, height, colours):
    """Tuft of bent grass blades."""
    for _ in range(count):
        q = V(centre) + around(r, spread)
        lean = around(r, height * .45)
        h = height * r.uniform(.5, 1.15)
        a = r.uniform(0, math.tau)
        w = V((math.cos(a), math.sin(a), 0)) * .011
        mid, tip = q + lean * .35 + UP * h * .65, q + lean + UP * h
        col = r.choice(colours)
        p.add([q - w, q + w, mid + w * .7, mid - w * .7, tip], [(0, 1, 2, 3), (3, 2, 4)],
              [shade(col, .7), shade(col, .7), col, col, shade(col, 1.6)])


GRASS = ((.07, .17, .025), (.12, .21, .035), (.19, .22, .05))


def rock(p, r, loc, size, col, moss=0.0, level=3):
    """Chiselled stone with flat fracture faces, lichen and moss on top."""
    verts, faces = p.shape("ico", level)
    off = V([r.uniform(-20, 20) for _ in range(3)])
    planes = [(rand_dir(r), r.uniform(.33, .46)) for _ in range(9)]
    turn = Matrix.Rotation(r.uniform(0, math.tau), 3, "Z") @ Matrix.Rotation(r.uniform(-.2, .2), 3, "X")
    out, cols = [], []
    for v in verts:
        q = v * (1 + .5 * noise.noise(v * 2.4 + off) + .16 * noise.noise(v * 7 + off))
        for n, d in planes:
            over = q.dot(n) - d
            if over > 0:
                q -= n * over
        at = turn @ V((q.x * size[0], q.y * size[1], q.z * size[2]))
        out.append(V(loc) + at)
        n = noise.noise(v * 4 + off)
        c = shade(col, 1 + n * .55 + v.z * .35)
        c = mix(c, (.45, .44, .30), smooth(.28, .48, noise.noise(v * 7 - off)) * .7)   # lichen
        c = mix(c, shade(MOSS, 1 + n), smooth(.34 - moss * .5, .48 - moss * .5, v.z + n * .2)
                * (1 if moss else 0))
        cols.append(c)
    p.add(out, faces, cols)


def trunk(p, r, pts, radii, col, moss=0.0, sides=12, rough=.10, cap=False):
    """Bark tube coloured per vertex, mossy where it faces up."""
    pts = [V(q) for q in pts]
    off = V([r.uniform(-20, 20) for _ in range(3)])
    verts, faces, cols = [], [], []
    for i, (q, rad) in enumerate(zip(pts, radii)):
        axis = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        x = axis.orthogonal().normalized()
        y = axis.cross(x)
        for k in range(sides):
            a = math.tau * k / sides
            d = x * math.cos(a) + y * math.sin(a)
            at = q + d * rad * (1 + r.uniform(-rough, rough))
            verts.append(at)
            n = noise.noise(at * 6 + off)
            c = shade(col, (1.25 if k % 2 else .75) + n * .4)
            if moss:
                c = mix(c, shade(MOSS, 1 + n * 1.5), smooth(.55, .95, d.z + n * .9) * moss)
            cols.append(c)
    for i in range(len(pts) - 1):
        for k in range(sides):
            j = (k + 1) % sides
            faces.append((i * sides + k, i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k))
    p.add(verts, faces, cols)
    if cap:                                           # pale broken wood at the tip
        p.add(verts[-sides:], [tuple(range(sides))], (.40, .27, .12))


def cut_end(p, r, centre, axis, radius, inner=0.0, sides=12):
    """Sawn face with growth rings; inner > 0 leaves a hole."""
    axis = V(axis).normalized()
    x = axis.orthogonal().normalized()
    y = axis.cross(x)
    wood = (.55, .36, .15)
    if inner:
        rings = [(radius, (.07, .035, .015)), (radius * .9, wood), (radius * inner, shade(wood, .55))]
    else:
        rings = [(radius, (.07, .035, .015)), (radius * .88, wood), (radius * .64, shade(wood, .62)),
                 (radius * .52, shade(wood, 1.1)), (radius * .26, shade(wood, .6)),
                 (.004, shade(wood, .8))]
    verts, cols = [], []
    for i, (rad, c) in enumerate(rings):
        for k in range(sides):
            a = math.tau * k / sides
            verts.append(V(centre) + axis * .004 * i + (x * math.cos(a) + y * math.sin(a)) * rad)
            cols.append(c)
    faces = [(i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides,
              (i + 1) * sides + k) for i in range(len(rings) - 1) for k in range(sides)]
    p.add(verts, faces, cols)


# ---------------------------------------------------------------- bushes
def bush(b, p, kind):
    r = b.r
    bark = (.11, .06, .025)
    if kind == "Fern":
        for i in range(11):
            a = i * math.tau / 11 + r.uniform(-.25, .25)
            out = V((math.cos(a), math.sin(a), 0))
            side = out.cross(UP)
            reach, rise = r.uniform(.45, .75), r.uniform(1.1, 1.6)
            pts = [out * reach * t + UP * rise * (t - .72 * t * t) for t in (j / 8 for j in range(9))]
            p.tube(pts[::2], [.011, .008, .006, .004, .002], (.09, .16, .03), 3)
            col = r.choice(((.05, .17, .022), (.09, .23, .03)))
            for j in range(1, 9):
                ahead = (pts[j] - pts[j - 1]).normalized()
                for s in (-1, 1):
                    leaf(p, pts[j], side * s + ahead * .7, .17 * (1 - j / 11), .055, col, .08)
        return
    if kind == "Dry":
        def twig(a, d, length, rad, depth):
            c = a + d * length
            p.tube([a, a.lerp(c, .5) + rand_dir(r) * length * .09, c], [rad, rad * .8, rad * .55],
                   shade((.24, .15, .08), r.uniform(.7, 1.3)), 4)
            if depth:
                for _ in range(3):
                    twig(c, (d + rand_dir(r) * .9 + UP * .25).normalized(), length * .68, rad * .55,
                         depth - 1)
            elif r.random() < .6:
                leaf(p, c, rand_dir(r), .060, .032, r.choice(((.45, .20, .02), (.30, .12, .015))))
        for i in range(5):
            a = i * 1.3
            twig(V((0, 0, 0)), V((math.cos(a) * .7, math.sin(a) * .7, 1)).normalized(), .30, .025, 2)
        blades(p, r, (0, 0, 0), 25, .25, .18, ((.45, .34, .08), (.30, .24, .06)))
        return
    if kind == "Juniper":
        for cx, cy, tall, wide in ((0, 0, 1.45, .34), (.27, .13, .92, .25), (-.24, -.12, .68, .23)):
            p.tube([(cx, cy, 0), (cx, cy, tall * .9)], [.045, .008], bark, 5)
            for h, wd in ((.14, .72), (.36, .66), (.58, .48), (.77, .30)):
                p.lump((cx, cy, tall * h), (wide * wd * 1.5, wide * wd * 1.5, tall * .3),
                       (.012, .055, .03), .25, 2)
            for _ in range(int(230 * tall)):
                t = r.random() ** 1.2
                a = r.uniform(0, math.tau)
                rad = wide * (1 - t) ** .7 * (.75 + .35 * r.random()) + .02
                at = V((cx + math.cos(a) * rad, cy + math.sin(a) * rad, .06 + t * tall * .93))
                leaf(p, at, (math.cos(a) * .5, math.sin(a) * .5, 1), r.uniform(.09, .15), .032,
                     r.choice(((.025, .11, .06), (.05, .17, .09), (.09, .22, .10))))
            for _ in range(12):
                a, t = r.uniform(0, math.tau), r.uniform(.1, .6)
                p.lump((cx + math.cos(a) * wide * (1 - t), cy + math.sin(a) * wide * (1 - t), t * tall),
                       (.035,) * 3, (.06, .09, .28), .05)
        return
    rose = kind == "Wild rose"
    greens = ((.06, .18, .025), (.10, .24, .03), (.16, .30, .04))
    for q, s in (((0, 0, .34), .62), ((.26, .08, .27), .44), ((-.24, .12, .28), .46),
                 ((.02, -.24, .26), .42), ((-.04, .06, .55), .40)):
        p.lump(q, (s * .70, s * .70, s * .64), (.028, .10, .016), .25, 2)
    for _ in range(520):
        d = rand_dir(r)
        if d.z < -.45:
            continue
        lumpy = 1 + .28 * noise.noise(d * 2.4 + V((b.r.random(), 3, 7)) * .2)
        at = V((d.x * .52, d.y * .52, .36 + d.z * .40)) * lumpy
        leaf(p, at, d * .55 + rand_dir(r) * .6 + V((0, 0, -.25)), r.uniform(.10, .15), .082,
             r.choice(greens))
    if rose:
        for i in range(7):                            # long arching canes
            a = i * .9 + r.uniform(-.2, .2)
            out = V((math.cos(a), math.sin(a), 0))
            pts = [out * .2 + UP * .4, out * .55 + UP * .92, out * .88 + UP * .66]
            p.tube(pts, [.012, .008, .003], (.14, .09, .03), 4)
            for t in (.3, .55, .8, 1.0):
                at = pts[0].lerp(pts[1], t * 2) if t < .5 else pts[1].lerp(pts[2], t * 2 - 1)
                for s in (-1, 1):
                    leaf(p, at, out + out.cross(UP) * s, .10, .06, r.choice(greens))
        for i in range(34):
            d = rand_dir(r)
            d.z = abs(d.z)
            at = V((d.x * .60, d.y * .60, .38 + d.z * .50))
            x = d.orthogonal().normalized()
            y = d.cross(x)
            pink = r.choice(((.90, .34, .45), (.95, .55, .62), (.80, .18, .32)))
            for k in range(5):
                a = math.tau * k / 5
                leaf(p, at, x * math.cos(a) + y * math.sin(a) + d * .35, .075, .070, pink, .05)
            p.lump(at + d * .014, (.028,) * 3, (.90, .55, .01), .1)
    blades(p, r, (0, 0, 0), 30, .55, .15, GRASS)


# ---------------------------------------------------------------- flowers
def flower(p, r, pos, kind):
    pos = V(pos)
    h = r.uniform(.20, .36) * (1.15 if kind == "Tulip" else 1.0)
    lean = around(r, .07)
    mid, top = pos + lean * .3 + UP * h * .6, pos + lean + UP * h
    stem = (.09, .20, .03)
    if kind == "Bluebell":
        arch = V((r.uniform(-1, 1), r.uniform(-1, 1), 0)).normalized()
        pts = [pos, mid + UP * .03, top, top + arch * .07 - UP * .02, top + arch * .12 - UP * .08]
        p.tube(pts, [.006, .005, .004, .003, .002], stem, 3)
        blue = r.choice(((.06, .09, .55), (.14, .12, .62), (.10, .20, .65)))
        for i in range(4):
            at = pts[2].lerp(pts[4], i / 3) - UP * .012
            p.tube([at, at - UP * .022, at - UP * .050], [.006, .019, .027],
                   [shade(blue, .7), blue, shade(blue, 1.6)], 6)
        for _ in range(2):
            leaf(p, pos, around(r, 1) + UP * 1.6, .17, .025, (.07, .19, .03))
        return
    p.tube([pos, mid, top], [.007, .006, .005], stem, 3)
    if kind == "Tulip":
        col = r.choice(((.72, .015, .012), (.92, .55, .004), (.45, .03, .32), (.90, .20, .10)))
        for k in range(6):
            a = math.tau * k / 6
            out = V((math.cos(a), math.sin(a), 0))
            wide = out.cross(UP) * .030
            low, high = top + out * .036 + UP * .035, top + out * (.022 if k % 2 else .034) + UP * .095
            p.add([top, low - wide, high, low + wide], [(0, 1, 2, 3)],
                  [shade(col, .6), col, shade(col, 1.25), col])
        for _ in range(2):
            leaf(p, pos, around(r, .7) + UP * 1.3, r.uniform(.17, .25), .055, (.07, .20, .08), .3)
        return
    if kind == "Poppy":
        col = r.choice(((.78, .012, .006), (.90, .05, .004)))
        for k in range(5):
            a = math.tau * k / 5 + r.uniform(-.15, .15)
            leaf(p, top, (math.cos(a), math.sin(a), .55), .075, .085, col, -.1)
        p.lump(top + UP * .012, (.030, .030, .024), (.012, .008, .010), .15)
    else:                                             # daisy or buttercup
        gold = kind == "Buttercup"
        n = 5 if gold else 11
        for k in range(n):
            a = math.tau * k / n
            leaf(p, top, (math.cos(a), math.sin(a), .45 if gold else .12), .040 if gold else .052,
                 .040 if gold else .018, (.95, .70, .005) if gold else (.90, .90, .84), .02)
        p.lump(top + UP * .008, (.026, .026, .018), (.80, .35, .005) if gold else (.92, .58, .004), .1)
    leaf(p, mid, around(r, 1) + UP * .5, .09, .025, (.10, .23, .035))


def flowers(b, p, kind):
    r = b.r
    if kind == "Tall grass":
        blades(p, r, (0, 0, 0), 170, .36, .62, ((.11, .19, .035), (.22, .26, .06), (.40, .33, .09)))
        for _ in range(20):                           # seed heads
            q = around(r, .3)
            top = q + around(r, .16) + UP * r.uniform(.55, .80)
            p.tube([q, top], [.004, .003], (.35, .30, .09), 3)
            p.tube([top, top + UP * .045, top + UP * .09], [.004, .016, .002], (.55, .38, .13), 4)
        return
    placed = []
    for _ in range(300):
        q = around(r, .42)
        if len(placed) < 17 and all((q - o).length > .12 for o in placed):
            placed.append(q)
    for q in placed:
        flower(p, r, q, r.choice(("Poppy", "Daisy", "Bluebell", "Buttercup", "Tulip"))
               if kind == "Mixed" else kind)
    blades(p, r, (0, 0, 0), 95, .50, .17, GRASS)


# ---------------------------------------------------------------- logs
def log(b, p, kind):
    r = b.r
    if kind == "Stump":
        bark = (.10, .052, .022)
        pts = [(0, 0, -.03), (0, 0, .09), (0, 0, .26), (0, 0, .46)]
        trunk(p, r, pts, [.36, .27, .235, .23], bark, .7, 16, .07)
        cut_end(p, r, (0, 0, .46), (0, 0, 1), .232, sides=16)
        for i in range(7):
            a = i * .9 + r.uniform(-.25, .25)
            out = V((math.cos(a), math.sin(a), 0))
            far = out * r.uniform(.5, .72)
            trunk(p, r, [out * .12 + UP * .17, out * .34 + UP * .06, far - UP * .025],
                  [.10, .065, .012], bark, .5, 6, cap=True)
        for _ in range(9):                            # splinters
            a, d = r.uniform(1.8, 3.4), r.uniform(.15, .22)
            at = V((d * math.cos(a), d * math.sin(a), .455))
            p.tube([at, at + UP * r.uniform(.06, .17)], [.035, .002], (.45, .29, .12), 4)
        blades(p, r, (0, 0, 0), 45, .65, .17, GRASS)
        return
    if kind == "Dead branch":
        wood = (.27, .20, .13)

        def limb(a, d, length, rad, depth):
            c = a + d * length
            c.z = max(.02, c.z)
            m = a.lerp(c, .5) + rand_dir(r) * length * .09
            trunk(p, r, [a, m, c], [rad, rad * .82, rad * .6], wood, .3 if depth == 3 else 0, 7, cap=True)
            if depth:
                for s in (-1, 1):
                    turn = Matrix.Rotation(s * r.uniform(.35, .85), 3, "Z")
                    nd = turn @ d
                    nd.z = r.uniform(-.05, .5)
                    limb(c if s > 0 else m, nd.normalized(), length * .66, rad * .6, depth - 1)

        limb(V((-.9, 0, .09)), V((1, .05, .02)).normalized(), .85, .11, 3)
        blades(p, r, (0, 0, 0), 30, .8, .14, GRASS)
        return
    birch, hollow = kind == "Birch log", kind == "Hollow log"
    length = r.uniform(1.8, 2.4)
    rad = {"Mossy log": .23, "Birch log": .17, "Hollow log": .34}[kind]
    xs = [-length / 2 + length * i / 8 for i in range(9)]
    pts = [V((x, .08 * noise.noise(V((x * 1.3, r.random(), 0))), rad * .86)) for x in xs]
    radii = [rad * (1.08 - .16 * i / 8) for i in range(9)]
    bark = (.72, .70, .62) if birch else (.095, .048, .022)
    trunk(p, r, pts, radii, bark, 0 if birch else .9, 14, .025 if birch else .09)
    for i, d, k in ((0, -1, 0), (8, 1, 8)):
        cut_end(p, r, pts[i], (d, 0, 0), radii[k], .72 if hollow else 0.0, 14)
    if hollow:
        inner = [rad2 * .72 for rad2 in radii]
        trunk(p, r, pts, inner, (.045, .022, .009), 0, 14, .04)
    if birch:                                         # dark dashes in the bark
        for _ in range(55):
            i = r.randrange(8)
            a = r.uniform(-.4, 3.6)
            out = V((0, math.cos(a), math.sin(a)))
            at = pts[i].lerp(pts[i + 1], r.random()) + out * radii[i] * 1.005
            w = V((.010, 0, 0))
            t = out.cross(V((1, 0, 0))) * r.uniform(.025, .065)
            p.add([at - t, at - w, at + t, at + w], [(0, 1, 2, 3)], (.025, .022, .018))
    else:
        for _ in range(34):                           # moss cushions
            i = r.randrange(8)
            q = pts[i].lerp(pts[i + 1], r.random())
            p.lump(q + V((0, r.uniform(-.5, .5) * rad, rad * .9)), (.12, .10, .055),
                   r.choice((MOSS, (.14, .25, .02))), .35)
    for i in range(3):                                # broken side branches
        q = pts[2 + i * 2]
        out = V((r.uniform(-.3, .3), r.choice((-1, 1)), r.uniform(.1, .9))).normalized()
        trunk(p, r, [q + out * rad * .7, q + out * (rad + r.uniform(.09, .26))], [.055, .030], bark, 0, 6, cap=True)
    if not birch and not hollow:                      # bracket fungi
        for i in range(8):
            at = pts[2].lerp(pts[5], i / 7) + V((0, -rad * .95, r.uniform(-.08, .06)))
            p.lump(at, (.11, .09, .030), r.choice(((.55, .24, .03), (.70, .45, .12))), .15, 2)
    blades(p, r, (-length * .25, -rad, 0), 30, .35, .18, GRASS)
    blades(p, r, (length * .3, rad, 0), 30, .35, .22, GRASS)


# ---------------------------------------------------------------- rocks
def rocks(b, p, kind):
    r = b.r
    col = r.choice(STONE)
    if kind == "Boulder":
        rock(p, r, (0, 0, .34), (1.35, 1.15, 1.0), col, .25, 4)
        for _ in range(4):
            a, s = r.uniform(0, math.tau), r.uniform(.2, .45)
            rock(p, r, (math.cos(a) * .8, math.sin(a) * .7, s * .2), (s, s, s * .8), col, .25, 3)
        blades(p, r, (0, -.55, 0), 40, .35, .20, GRASS)
        blades(p, r, (.6, .2, 0), 30, .30, .24, GRASS)
    elif kind == "Cluster":
        for q, s in (((0, 0), .80), ((.55, .15), .52), ((-.48, .22), .60), ((.2, -.45), .38),
                     ((-.3, -.38), .28), ((.75, -.3), .22)):
            tall = s * r.uniform(.65, 1.05)
            rock(p, r, (q[0], q[1], tall * .3), (s, s * r.uniform(.75, 1.1), tall),
                 shade(col, r.uniform(.8, 1.2)), .2, 3)
        blades(p, r, (0, 0, 0), 60, .75, .18, GRASS)
    elif kind == "Slabs":
        z = 0.0
        for i, s in enumerate((1.3, 1.1, .85, .55)):
            rock(p, r, (r.uniform(-.12, .12) * i, r.uniform(-.1, .1) * i, z + .09), (s, s * .8, .27),
                 shade(col, r.uniform(.8, 1.25)), .35 if i == 3 else 0, 3)
            z += .165
        rock(p, r, (.85, -.25, .07), (.55, .45, .2), col, .2, 3)
        blades(p, r, (0, 0, 0), 55, .85, .17, GRASS)
    elif kind == "Standing stone":
        rock(p, r, (0, 0, .78), (.70, .42, 2.0), col, .15, 4)
        for i in range(7):
            a, s = i * .9, r.uniform(.14, .30)
            rock(p, r, (math.cos(a) * .48, math.sin(a) * .40, s * .2), (s, s, s * .7), col, .3, 2)
        blades(p, r, (0, 0, 0), 80, .50, .24, GRASS)
    else:
        for _ in range(38):
            s = r.uniform(.06, .17)
            q = around(r, .65)
            rock(p, r, (q.x, q.y, s * .18), (s, s * r.uniform(.7, 1.2), s * .65),
                 r.choice(STONE), 0, 2)
        blades(p, r, (0, 0, 0), 22, .65, .13, GRASS)


MAKERS = {"BUSH": bush, "FLOWERS": flowers, "LOG": log, "ROCK": rocks}


def make(b, category, kind, seed, pos=(0, 0, 0)):
    """One decoration as one object."""
    b.r = random.Random(seed * 1009 + sum(map(ord, kind)))
    b.origin = V(pos)
    p = raw.Paint(b)
    MAKERS[category](b, p, kind)
    if category != "LOG":                     # each variation has its own shape and tone
        sx, sy, sz = b.r.uniform(.82, 1.18), b.r.uniform(.82, 1.18), b.r.uniform(.75, 1.25)
        p.verts = [V((v.x * sx, v.y * sy, v.z * sz)) for v in p.verts]
        warm, light = b.r.uniform(.85, 1.3), b.r.uniform(.88, 1.12)
        p.cols = [shade((c[0] * (warm if c[1] > c[0] * 1.5 else 1), c[1], c[2]), light) for c in p.cols]
    name = f"decor_{kind}_{seed}".lower().replace(" ", "_")
    before = set(b.col.objects)
    p.finish(name, .85)
    obj = (set(b.col.objects) - before).pop()
    obj["file"] = name
    return obj


# ---------------------------------------------------------------- scenes
def lawn(b, radius, path):
    """Preview ground. Named Ground, so it is never exported."""
    b.origin = V((0, 0, 0))
    p = raw.Paint(b)
    segs, rings = 120, 60
    verts, cols, faces = [], [], []
    for i in range(rings + 1):
        for k in range(segs):
            a = math.tau * k / segs
            d = radius * i / rings
            x, y = d * math.cos(a), d * math.sin(a)
            col = mix((.065, .115, .025), (.15, .17, .045), clamp(.5 + noise.noise(V((x, y, 0)) * .7)))
            if path:
                far = abs(y - math.sin(x * .55) * 1.1)
                col = mix(col, (.19, .12, .060), smooth(.75, .35, far + noise.noise(V((x, y, 0)) * 2) * .3))
            verts.append((x, y, -.012))
            cols.append(col)
    for i in range(rings):
        for k in range(segs):
            j = (k + 1) % segs
            faces.append((i * segs + k, (i + 1) * segs + k, (i + 1) * segs + j, i * segs + j))
    p.add(verts, faces, cols)
    p.finish("Ground", .95, True)


def start_scene(seed):
    mc.clear_all()
    for mesh in list(bpy.data.meshes):
        if mesh.name.startswith("decor_") and not mesh.users:
            bpy.data.meshes.remove(mesh)
    return mc.house.Builder(PREFIX, 0, seed)


def camera(b, distance, height=.4):
    mc.house.stage(b, False, 19, 9)
    cam = bpy.context.scene.camera
    target = V((0, 0, height))
    cam.location = target + V((-.4, -.85, .48)).normalized() * distance
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()


def build(category, kind, seed, count=1):
    """One decoration, or `count` variations of it."""
    b = start_scene(seed)
    cols = math.ceil(math.sqrt(count))
    step = {"BUSH": 1.8, "FLOWERS": 1.3, "LOG": 2.8, "ROCK": 2.3}[category]
    made = []
    for i in range(count):
        x = (i % cols - (cols - 1) / 2) * step
        y = ((math.ceil(count / cols) - 1) / 2 - i // cols) * step
        made.append(make(b, category, kind, seed + i, (x, y, 0)))
    size = max(max(o.dimensions.x, o.dimensions.z * 1.2) for o in made)
    lawn(b, max(size, cols * step) * 1.1 + 1, False)
    camera(b, size * 2.6 if count == 1 else cols * step * 2.1 + 1, size * .2)
    return made


def build_all(seed):
    """One of every kind, a row per category."""
    b = start_scene(seed)
    made = []
    for j, (category, kinds) in enumerate(KINDS.items()):
        for i, kind in enumerate(kinds):
            made.append(make(b, category, kind, seed,
                             ((i - (len(kinds) - 1) / 2) * 2.4, (1.5 - j) * 2.5, 0)))
    lawn(b, 12, False)
    camera(b, 18, 0)
    return made


def scatter(seed, count):
    """A dressed meadow with a path. Copies share their meshes, so they stay cheap."""
    radius = max(5.0, math.sqrt(count) * .86)
    b = start_scene(seed)
    protos = {}
    r = random.Random(seed)
    weights = {"FLOWERS": 45, "BUSH": 22, "ROCK": 23, "LOG": 10}
    taken = []
    queue = [(c, k) for c in ("LOG", "ROCK", "BUSH", "FLOWERS") for k in KINDS[c]]   # one of each first
    for _ in range(count * 40):
        if len(taken) >= count:
            break
        if queue:
            category, kind = queue[0]
        else:
            category = r.choices(list(weights), list(weights.values()))[0]
            kind = r.choice(KINDS[category])
        x, y = r.uniform(-radius, radius), r.uniform(-radius, radius)
        room = {"FLOWERS": .45, "BUSH": .65, "ROCK": .85, "LOG": 1.1}[category]
        if math.hypot(x, y) > radius or abs(y - math.sin(x * .55) * 1.1) < room * .8 + .45:
            continue
        if any(math.hypot(x - u, y - v) < room + w for u, v, w in taken):
            continue
        taken.append((x, y, room))
        if queue:
            queue.pop(0)
        if (category, kind) not in protos:
            protos[category, kind] = obj = make(b, category, kind, seed, (x, y, 0))
        else:
            source = protos[category, kind]
            obj = bpy.data.objects.new(source["file"], source.data)
            obj["file"] = source["file"]
            obj.location = (x, y, 0)
            b.col.objects.link(obj)
        obj.rotation_euler.z = r.uniform(0, math.tau)
        obj.scale = (r.uniform(.8, 1.2),) * 3
    lawn(b, radius + 1.5, True)
    camera(b, radius * 2.7, 0)


def decorations():
    return [o for col in bpy.data.collections if col.name.startswith(PREFIX)
            for o in col.objects if o.type == "MESH" and not o.name.startswith("Ground")]


def export(folder):
    """Every different decoration in the scene as its own GLB, centred on the origin."""
    done = {}
    for obj in decorations():
        if obj["file"] in done:
            continue
        keep = obj.location.copy(), obj.rotation_euler.copy(), obj.scale.copy()
        obj.location, obj.rotation_euler, obj.scale = (0, 0, 0), (0, 0, 0), (1, 1, 1)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        done[obj["file"]] = bpy.path.abspath(f"{folder}{obj['file']}.glb")
        bpy.ops.export_scene.gltf(filepath=done[obj["file"]], use_selection=True)
        obj.location, obj.rotation_euler, obj.scale = keep
    return done


# ---------------------------------------------------------------- UI
def items(category):
    return [(k, k, "") for k in KINDS[category]]


class MD_Props(bpy.types.PropertyGroup):
    category: EnumProperty(name="Group", items=[
        ("BUSH", "Bushes", ""), ("FLOWERS", "Flowers", ""), ("LOG", "Fallen logs", ""),
        ("ROCK", "Loose rocks", "")])
    bush: EnumProperty(name="Type", items=items("BUSH"))
    flowers: EnumProperty(name="Type", items=items("FLOWERS"))
    log: EnumProperty(name="Type", items=items("LOG"))
    rock: EnumProperty(name="Type", items=items("ROCK"))
    seed: IntProperty(name="Variation", default=1, min=0)
    count: IntProperty(name="How many", default=6, min=2, max=36)
    scattered: IntProperty(name="Scatter amount", default=90, min=10, max=250)


class MD_OT_build(bpy.types.Operator):
    bl_idname = "md.build"
    bl_label = "Build decorations"
    bl_options = {"REGISTER", "UNDO"}
    mode: EnumProperty(items=[(k, k.title(), "") for k in ("ONE", "VARIANTS", "ALL", "SCATTER")])

    def execute(self, context):
        p = context.scene.md_props
        if self.mode == "ALL":
            build_all(p.seed)
        elif self.mode == "SCATTER":
            scatter(p.seed, p.scattered)
        else:
            kind = getattr(p, p.category.lower())
            build(p.category, kind, p.seed, p.count if self.mode == "VARIANTS" else 1)
        meshes = {o.data for o in decorations()}
        tris = [sum(len(f.vertices) - 2 for f in m.polygons) for m in meshes]
        self.report({"INFO"}, f"{len(meshes)} models, {min(tris)} to {max(tris)} triangles each")
        return {"FINISHED"}


class MD_OT_export(bpy.types.Operator):
    """Export each different decoration as its own GLB next to the .blend file"""
    bl_idname = "md.export"
    bl_label = "Export GLB"

    def execute(self, context):
        if not bpy.data.filepath:
            self.report({"ERROR"}, "Save the .blend file first")
            return {"CANCELLED"}
        self.report({"INFO"}, f"Exported {len(export('//'))} GLB file(s)")
        return {"FINISHED"}


class MD_PT_panel(bpy.types.Panel):
    bl_label = "Decorations"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "Resources"

    def draw(self, context):
        p, layout = context.scene.md_props, self.layout
        for name in ("category", p.category.lower(), "seed"):
            layout.prop(p, name)
        layout.operator("md.build", text="Build").mode = "ONE"
        layout.prop(p, "count")
        layout.operator("md.build", text="Build variations").mode = "VARIANTS"
        layout.operator("md.build", text="Show every type").mode = "ALL"
        layout.prop(p, "scattered")
        layout.operator("md.build", text="Scatter a meadow").mode = "SCATTER"
        layout.operator("md.export", icon="EXPORT")


CLASSES = (MD_Props, MD_OT_build, MD_OT_export, MD_PT_panel)


def register():
    for c in CLASSES:
        bpy.utils.register_class(c)
    bpy.types.Scene.md_props = PointerProperty(type=MD_Props)


def unregister():
    del bpy.types.Scene.md_props
    for c in reversed(CLASSES):
        bpy.utils.unregister_class(c)


if __name__ == "__main__":
    register()
    build("BUSH", "Round", 1)
