"""Food plants: berry bushes, mushrooms, fruit trees and medicinal herbs.
States: Full, Half used (half picked), Depleted (picked).
Needs medieval_resource.py, medieval_common.py, medieval_house.py and medieval_raw_materials.py."""
bl_info = {"name": "Medieval Food Plants", "blender": (3, 6, 0),
           "category": "Add Mesh", "location": "View3D > Sidebar > Resources"}

import math
import bpy
from mathutils import Vector, noise

try:
    import medieval_resource as res
except ImportError:
    res = bpy.data.texts["medieval_resource.py"].as_module()
try:
    import medieval_raw_materials as raw
except ImportError:
    raw = bpy.data.texts["medieval_raw_materials.py"].as_module()

V = Vector
Paint, mix, shade, smooth, clamp = raw.Paint, raw.mix, raw.shade, raw.smooth, raw.clamp
UP = V((0, 0, 1))
LEFT = (1.0, .45, .04)          # share of the harvest still there: full, half, picked


def rand_dir(r):
    return V((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized()


def leaf(p, base, direction, length, width, col, fold=.14):
    """Folded leaf with a paler midrib."""
    d = V(direction).normalized()
    side = d.cross(UP)
    side = side.normalized() if side.length > 1e-4 else V((1, 0, 0))
    n = side.cross(d)
    base = V(base)
    if width > length * .4:                   # broad leaf: rounder outline
        lift = n * width * fold
        def at(t, s):
            return base + d * length * t + side * width * s / 2 + lift * abs(s)
        verts = [base, at(.24, -.85), at(.62, -.9), at(1.0, 0) - lift * .5, at(.62, .9),
                 at(.24, .85), at(.46, 0) - lift * .6]
        p.add(verts, [(i, (i + 1) % 6, 6) for i in range(6)],
              [shade(col, k) for k in (.75, .95, 1.1, 1.25, 1.0, .85, 1.18)])
        return
    mid = base + d * length * .48
    lift = n * width * fold
    verts = [base, mid - side * width / 2 + lift - d * length * .06, base + d * length - lift * .6,
             mid + side * width / 2 + lift - d * length * .06, mid - lift]
    p.add(verts, [(0, 1, 4), (1, 2, 4), (4, 2, 3), (0, 4, 3)],
          [shade(col, .75), col, shade(col, 1.25), shade(col, .92), shade(col, 1.18)])


def turned(p, base, profile, colours, sides=16, axis=UP, wave=0.0, seed=0.0):
    """Lathe shape along a leaning axis: stems, caps, pears. wave ruffles the wider rings."""
    axis = V(axis).normalized()
    x = axis.orthogonal().normalized()
    y = axis.cross(x)
    widest = max(rad for rad, _ in profile)
    verts, faces, cols = [], [], []
    for (rad, z), col in zip(profile, colours):
        for k in range(sides):
            a = math.tau * k / sides
            w = wave * (rad / widest) ** 3 * (math.sin(a * 5 + seed) + .5 * math.sin(a * 9 - seed))
            verts.append(V(base) + axis * (z + w * rad * .45) + (x * math.cos(a) + y * math.sin(a))
                         * rad * (1 + w * .35))
            cols.append(col)
    for i in range(len(profile) - 1):
        for k in range(sides):
            j = (k + 1) % sides
            faces.append((i * sides + k, i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k))
    faces.append(tuple(range(sides))[::-1])
    p.add(verts, faces, cols)


def limb(p, b, a, c, r0, r1, col, sides=7, bend=.12, parts=3):
    """Slightly crooked tapered branch. Returns its points."""
    a, c = V(a), V(c)
    length = (c - a).length
    pts = [a]
    for i in range(1, parts):
        pts.append(a.lerp(c, i / parts) + rand_dir(b.r) * length * bend * .5)
    pts.append(c)
    radii = [r0 + (r1 - r0) * i / parts for i in range(parts + 1)]
    p.tube(pts, radii, [shade(col, b.r.uniform(.8, 1.2)) for _ in pts], sides)
    return pts


def meadow_floor(b, radius, tufts, tall, soil=(.085, .055, .030)):
    """Ground under the plant. Named Ground, so it stays out of the GLB."""
    off = V([b.r.uniform(-20, 20) for _ in range(3)])
    segs, rings = 96, 22
    g = Paint(b)
    verts, cols, faces = [V((0, 0, 0))], [soil], []
    for i in range(1, rings + 1):
        for k in range(segs):
            a = math.tau * k / segs
            edge = radius * (1 + .1 * noise.noise(V((math.cos(a) * 2, math.sin(a) * 2, 0)) + off))
            q = V((math.cos(a), math.sin(a), 0)) * edge * i / rings
            n = noise.noise(q * 2.2 + off)
            verts.append(q)
            bare = smooth(.75, .35, q.length / radius + n * .35)
            cols.append(mix(raw.meadow(q.x, q.y), shade(soil, 1 + n * .5), bare))
    for k in range(segs):
        faces.append((0, 1 + k, 1 + (k + 1) % segs))
    for i in range(rings - 1):
        for k in range(segs):
            j = (k + 1) % segs
            a0, a1 = 1 + i * segs, 1 + (i + 1) * segs
            faces.append((a0 + k, a1 + k, a1 + j, a0 + j))
    g.add(verts, faces, cols)
    g.finish("Ground", .95, True)
    grass = Paint(b)
    for _ in range(tufts):
        a, d = b.r.uniform(0, math.tau), radius * math.sqrt(b.r.uniform(.12, 1.0))
        x, y = d * math.cos(a), d * math.sin(a)
        col = b.r.choice(((.07, .16, .025), (.12, .20, .035), (.20, .22, .05)))
        for _ in range(5):
            q = V((x + b.r.uniform(-.05, .05), y + b.r.uniform(-.05, .05), 0))
            top = q + V((b.r.uniform(-.05, .05), b.r.uniform(-.05, .05), tall * b.r.uniform(.4, 1.0)))
            grass.add([q + V((-.01, 0, 0)), q + V((.01, 0, 0)), top], [(0, 1, 2)],
                      [col, col, shade(col, 1.6)])
    grass.finish("GroundGrass")


def stones(b, p, count, inner, outer, size=(.05, .16)):
    for _ in range(count):
        a, d = b.r.uniform(0, math.tau), b.r.uniform(inner, outer)
        s = b.r.uniform(*size)
        p.lump((d * math.cos(a), d * math.sin(a), s * .2), (s, s, s * .65),
               b.r.choice(((.17, .16, .13), (.24, .21, .16), (.11, .12, .09))), .22, 2)


# ---------------------------------------------------------------- berry bushes
def draw_berries(b, state, kind):
    r = b.r
    meadow_floor(b, 1.45, 240, .16)
    wood, leaves, fruit, rock = Paint(b), Paint(b), Paint(b), Paint(b)
    share = LEFT[state]
    blue, currant = kind == "BLUEBERRY", kind == "REDCURRANT"
    greens = {"RASPBERRY": ((.045, .14, .022), (.075, .19, .03), (.11, .22, .035)),
              "BLUEBERRY": ((.035, .11, .035), (.06, .17, .045), (.10, .19, .04)),
              "REDCURRANT": ((.055, .16, .020), (.09, .22, .025), (.14, .26, .035))}[kind]
    bark = (.11, .055, .022)
    size = .72 if blue else 1.0
    spots = []                                        # places on the outer leaves
    canes = 30 if blue else 24
    for i in range(canes):
        a = i * 2.4 + r.uniform(-.3, .3)
        out = r.uniform(.25, .72) * size
        tall = r.uniform(.75, 1.25) * (.62 if blue else 1.0)
        base = V((math.cos(a) * .12, math.sin(a) * .12, 0))
        top = V((math.cos(a) * out, math.sin(a) * out, tall * (1.0 - .35 * out)))
        mid = base.lerp(top, .5) + V((0, 0, tall * .22))
        wood.tube([base, mid, top], [.022, .014, .006], shade(bark, r.uniform(.8, 1.3)), 6)
        for t in (.35, .52, .68, .84, 1.0):
            q = base.lerp(mid, t * 2) if t < .5 else mid.lerp(top, t * 2 - 1)
            twig = q + (rand_dir(r) + V((math.cos(a), math.sin(a), .3))) * .11 * size
            wood.tube([q, twig], [.007, .003], bark, 3)
            for _ in range(7 if blue else 6):
                d = (rand_dir(r) + V((math.cos(a), math.sin(a), .2)) * .7).normalized()
                at = q.lerp(twig, r.random()) + d * .025
                length = r.uniform(.07, .10) if blue else r.uniform(.11, .17)
                leaf(leaves, at, d + V((0, 0, -.35)), length,
                     length * (.55 if blue else .88 if currant else .68), r.choice(greens))
            spots.append((twig, V((math.cos(a), math.sin(a), 0))))
    for _ in range(420):                              # inner foliage for depth
        d = rand_dir(r)
        at = V((d.x * .42 * size, d.y * .42 * size, .38 * size + d.z * .30 * size))
        if at.z > .06:
            leaf(leaves, at, d, .12 * size, .08 * size, shade(greens[0], r.uniform(.6, 1.0)))
    outer = [s for s in spots if s[0].z > .2]
    r.shuffle(outer)
    ripe = int((70 if blue else 58) * share)
    for i, (q, out) in enumerate(outer[:ripe + 9]):
        green = i >= ripe                             # a few unripe ones always stay
        q = q + out * .05 + V((r.uniform(-.04, .04), r.uniform(-.04, .04), -.02))
        if currant:                                   # hanging strings
            end = q + out * .03 + V((0, 0, -.17))
            wood.tube([q, q.lerp(end, .5) + out * .025, end], [.004, .003, .002], (.16, .22, .04), 3)
            for k in range(3 if green else 10):
                t = (k + 1) / 11
                at = q.lerp(end, t) + out * .025 * math.sin(t * 3.1) + rand_dir(r) * .017
                fruit.lump(at, (.034,) * 3, (.25, .36, .05) if green else (.62, .012, .010), .02, 2)
        else:
            for _ in range(2 if green else 4 if blue else 3):
                at = q + V((r.uniform(-.05, .05), r.uniform(-.05, .05), r.uniform(-.05, .025)))
                wood.tube([q, at + V((0, 0, .02))], [.003, .002], (.16, .22, .04), 3)
                if blue:
                    col = (.28, .36, .08) if green else r.choice(((.035, .055, .22), (.09, .13, .34),
                                                                  (.02, .025, .11)))
                    fruit.lump(at, (.042, .042, .040), col, .02, 2)
                    fruit.lump(at + out * .019 + V((0, 0, -.008)), (.014,) * 3, (.015, .012, .03), .1)
                else:                                 # raspberry: a knot of tiny beads
                    col = (.45, .30, .05) if green else r.choice(((.58, .012, .045), (.42, .006, .035)))
                    for k in range(11):
                        ang, h = k * 2.4, k / 10
                        rad = .020 * math.sin(math.pi * (.22 + .66 * h))
                        fruit.lump(at + V((rad * math.cos(ang), rad * math.sin(ang), -h * .046)),
                                   (.022,) * 3, col, .02, 1)
                    for k in range(5):
                        ang = math.tau * k / 5
                        leaf(leaves, at + V((0, 0, .008)), (math.cos(ang), math.sin(ang), -.25),
                             .032, .012, (.12, .24, .05))
    stones(b, rock, 14, .55, 1.15)
    wood.finish("Wood", .9)
    leaves.finish("Leaves", .65)
    fruit.finish("Fruit", .28, True)
    rock.finish("Stones", .92)
    raw.merge(b)


# ---------------------------------------------------------------- mushrooms
def toadstool(b, caps, stems, kind, pos, k, lean, young):
    """One mushroom of height about 0.2 * k."""
    r = b.r
    axis = V((lean.x, lean.y, 1)).normalized()
    pos, seed = V(pos), r.uniform(0, 6.3)

    def prof(pairs):
        return [(a * k, z * k) for a, z in pairs]

    if kind == "PORCINI":
        flesh = (.66, .55, .36)
        turned(stems, pos, prof(((.040, 0), (.058, .030), (.052, .075), (.036, .125), (.032, .155))),
               [shade(flesh, .7), flesh, flesh, shade(flesh, 1.1), flesh], 14, axis)
        brown = r.choice(((.20, .060, .012), (.30, .11, .022), (.13, .042, .010)))
        wide = .62 if young else 1.0
        cap = ((.028, .140), (.088 * wide, .133), (.102 * wide, .150), (.094 * wide, .178),
               (.068 * wide, .202), (.034 * wide, .218), (.002, .222))
        turned(caps, pos, prof(cap), [(.62, .48, .16), (.55, .38, .12), shade(brown, 1.8),
                                      brown, brown, shade(brown, .8), shade(brown, .7)], 20, axis, .05, seed)
    elif kind == "CHANTERELLE":
        gold = r.choice(((.80, .33, .006), (.88, .45, .010), (.70, .26, .005)))
        wave = .10 if young else .24
        shape = ((.020, 0), (.022, .045), (.034, .085), (.062, .125), (.094, .150), (.100, .160),
                 (.078, .158), (.040, .140), (.002, .122))
        turned(caps, pos, prof(shape), [shade(gold, v) for v in
                                        (.75, .9, .95, .85, 1.0, 1.35, 1.15, .95, .8)], 30, axis, wave, seed)
    else:
        fly = kind == "FLY AGARIC"
        pale = (.82, .79, .68)
        turned(stems, pos, prof(((.036, 0), (.040, .022), (.024, .055), (.019, .120), (.020, .165))),
               [shade(pale, .75), pale, pale, pale, shade(pale, .9)], 14, axis)
        if not young:                                 # ring on the stem
            turned(stems, pos, prof(((.020, .120), (.038, .100), (.034, .096), (.019, .112))),
                   [pale] * 4, 18, axis, .12, seed)
        tall = 1.0 if young else .0
        cap = [(.022, .148), (.092 - .035 * tall, .148 - .02 * tall), (.098 - .035 * tall, .162),
               (.084 - .028 * tall, .185 + .01 * tall), (.052 - .016 * tall, .203 + .025 * tall),
               (.002, .212 + .035 * tall)]
        top = (.68, .022, .006) if fly else r.choice(((.82, .78, .66), (.72, .66, .52)))
        under = (.80, .76, .62) if fly else (.34, .15, .09)
        turned(caps, pos, prof(cap), [under, shade(under, .8), shade(top, 1.25), top, top,
                                      shade(top, .85)], 22, axis, .04, seed)
        if fly:                                       # white warts
            for i in range(20):
                a, t = i * 2.4, r.uniform(.12, 1.0)
                j = 2 + min(2, int(t * 3))
                f = t * 3 - min(2, int(t * 3))
                rad = cap[j][0] + (cap[j + 1][0] - cap[j][0]) * f
                z = cap[j][1] + (cap[j + 1][1] - cap[j][1]) * f
                x = axis.orthogonal().normalized()
                y = axis.cross(x)
                at = pos + (axis * z + (x * math.cos(a) + y * math.sin(a)) * rad) * k
                caps.lump(at, (.017 * k, .017 * k, .008 * k), (.86, .83, .72), .2)


def fern(p, b, x, y, size):
    r = b.r
    for i in range(9):
        a = i * math.tau / 9 + r.uniform(-.25, .25)
        out = V((math.cos(a), math.sin(a), 0))
        side = out.cross(UP)
        reach = size * r.uniform(.75, 1.2)
        pts = [V((x, y, 0)) + out * reach * t + UP * size * 1.5 * (t - .78 * t * t)
               for t in (j / 9 for j in range(10))]
        p.tube(pts, [.008 * (1 - j / 11) for j in range(10)], (.10, .17, .03), 4)
        for j in range(1, 10):
            ahead = (pts[j] - pts[j - 1]).normalized()
            for s in (-1, 1):
                leaf(p, pts[j], side * s + ahead * .6, size * .27 * (1 - j / 12), size * .075,
                     r.choice(((.045, .15, .022), (.08, .20, .03))), .05)


def draw_mushrooms(b, state, kind):
    r = b.r
    meadow_floor(b, 1.35, 120, .11, (.060, .038, .018))
    caps, stems, bits, green, rock = Paint(b), Paint(b), Paint(b), Paint(b), Paint(b)
    bark, pale = (.085, .045, .020), (.55, .37, .16)
    # fallen mossy log
    a, c = V((-.95, .55, .16)), V((.55, .80, .14))
    limb(bits, b, a, c, .175, .14, bark, 18, .05, 6)
    for end, rad, d in ((a, .15, (a - c).normalized()), (c, .12, (c - a).normalized())):
        for k, tone in ((1.0, pale), (.66, shade(pale, .7)), (.33, shade(pale, 1.15))):
            turned(bits, end + d * .004 * (1.4 - k), ((rad * k, 0), (.001, .004 + .004 * (1 - k))),
                   (tone, tone), 16, d)
    # old stump with roots
    stump = V((.82, .12, 0))
    turned(bits, stump, ((.23, 0), (.18, .10), (.165, .34), (.17, .36)), [bark] * 4, 18, UP, .05, 2)
    turned(bits, stump + V((0, 0, .361)), ((.155, 0), (.10, .004), (.04, .006), (.001, .008)),
           (pale, shade(pale, .7), shade(pale, 1.15), shade(pale, .6)), 18)
    for i in range(6):
        ang = i * 1.07
        limb(bits, b, stump + V((0, 0, .10)), stump + V((math.cos(ang) * .42, math.sin(ang) * .42, .01)),
             .065, .012, bark, 7)
    for _ in range(170):                              # moss
        t = r.random()
        q = a.lerp(c, t) + V((r.uniform(-.03, .03), r.uniform(-.10, .10), r.uniform(.12, .17)))
        green.lump(q, (.075, .06, .035), r.choice(((.07, .15, .012), (.12, .22, .02))), .4)
    for x, y, s in ((-.75, .95, .42), (.35, 1.05, .36), (1.1, -.25, .30)):
        fern(green, b, x, y, s)
    for _ in range(150):                              # leaf litter
        ang, d = r.uniform(0, math.tau), r.uniform(.1, 1.15)
        leaf(bits, (d * math.cos(ang), d * math.sin(ang), .012 + r.random() * .012),
             (r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-.1, .1)), r.uniform(.06, .11), .05,
             r.choice(((.30, .11, .015), (.45, .24, .02), (.17, .075, .018))))
    spots = []
    for cx, cy, n, spread in ((-.45, -.35, 11, .34), (.35, -.55, 8, .26), (-.05, .28, 6, .22),
                              (.82, -.28, 4, .15), (-.90, .12, 4, .18)):
        placed = 0
        for _ in range(200):
            ang, d = r.uniform(0, math.tau), spread * math.sqrt(r.random())
            q = V((cx + d * math.cos(ang), cy + d * math.sin(ang), 0))
            if all((q - o).length > .13 for o, _, _, _ in spots):
                k = r.uniform(.55, 1.35)
                spots.append((q, k, V((q.x - cx, q.y - cy, 0)) * 1.1, k < .8))
                placed += 1
                if placed == n:
                    break
    order = list(range(len(spots)))
    r.shuffle(order)
    keep = set(order[:int(len(spots) * (1.0, .45, .0)[state])])
    for i, (q, k, lean, young) in enumerate(spots):
        if i in keep:
            toadstool(b, caps, stems, kind, q, k * 1.25, lean, young)
        else:                                         # cut stalk
            turned(stems, q, ((.024 * k, 0), (.021 * k, .012), (.001, .011)),
                   ((.16, .10, .045), (.34, .24, .12), (.22, .14, .06)), 8)
    for q, k, lean, _ in spots[:3]:                   # tiny new buttons
        toadstool(b, caps, stems, kind, q + V((.085, -.05, 0)), .36, lean, True)
    stones(b, rock, 16, .7, 1.2, (.04, .12))
    caps.finish("Caps", .42, True)
    stems.finish("Stems", .75, True)
    bits.finish("Wood", .9)
    green.finish("Plants", .8)
    rock.finish("Stones", .92)
    raw.merge(b)


# ---------------------------------------------------------------- fruit trees
def apple(p, b, at, size, col, blush):
    """Round fruit, coloured more strongly on one side."""
    start = len(p.verts)
    p.lump(at, (size, size, size * .92), col, .015, 2)
    base = p.cols[start]
    sun = V((-.5, -.7, .5)).normalized()
    for i in range(start, len(p.verts)):
        t = smooth(-.3, .8, (p.verts[i] - at).normalized().dot(sun)) if blush else 0
        p.cols[i] = mix(base, blush, t) if blush else base


def draw_tree(b, state, kind):
    r = b.r
    meadow_floor(b, 2.6, 520, .17)
    wood, leaves, fruit, rock = Paint(b), Paint(b), Paint(b), Paint(b)
    cherry, pom = kind == "CHERRY", kind == "POMEGRANATE"
    pear = kind == "PEAR"
    bark = {"APPLE": (.10, .058, .028), "PEAR": (.085, .060, .040), "CHERRY": (.12, .040, .024),
            "POMEGRANATE": (.17, .105, .055)}[kind]
    greens = {"APPLE": ((.050, .14, .020), (.085, .20, .028), (.14, .25, .035)),
              "PEAR": ((.035, .12, .028), (.065, .18, .038), (.11, .22, .045)),
              "CHERRY": ((.040, .13, .022), (.070, .19, .030), (.12, .24, .040)),
              "POMEGRANATE": ((.055, .15, .018), (.10, .23, .022), (.17, .28, .030))}[kind]
    tips = []

    def grow(start, direction, length, radius, depth):
        end = start + direction * length
        pts = limb(wood, b, start, end, radius, radius * .66, bark, 12 if radius > .08 else 6, .14, 4)
        if depth == 0:
            tips.append(end)
            return
        if depth == 1:
            tips.append(pts[2])
        first = r.uniform(0, math.tau)
        x = direction.orthogonal().normalized()
        y = direction.cross(x)
        n = 3
        for i in range(n):
            a = first + math.tau * i / n
            d = direction * .65 + (x * math.cos(a) + y * math.sin(a)) * r.uniform(.6, .95)
            d.z = d.z * (.75 if pear else .65) + (.42 if pear else .30)
            grow(end, d.normalized(), length * r.uniform(.68, .82), radius * .58, depth - 1)

    if pom:                                           # several slim stems
        for i in range(4):
            a = i * 1.7
            grow(V((math.cos(a) * .10, math.sin(a) * .10, 0)),
                 V((math.cos(a) * .42, math.sin(a) * .42, 1)).normalized(), .95, .075, 2)
    else:
        top = V((r.uniform(-.08, .08), r.uniform(-.08, .08), 1.15 if pear else .95))
        limb(wood, b, (0, 0, 0), top, .20, .13, bark, 16, .07, 5)
        for i in range(4):
            a = i * math.tau / 4 + r.uniform(-.35, .35)
            d = V((math.cos(a) * (.55 if pear else .95), math.sin(a) * (.55 if pear else .95), .75))
            grow(top + V((0, 0, -.06 * i)), d.normalized(), .80, .095, 2)
        grow(top, V((.05, .03, 1)).normalized(), .95 if pear else .7, .09, 2)
    for i in range(7):                                # roots
        a = i * .9 + r.uniform(-.2, .2)
        limb(wood, b, (0, 0, .17), (math.cos(a) * .48, math.sin(a) * .48, .0),
             .085 if not pom else .045, .012, bark, 8)

    hanging = []
    for tip in tips:
        for _ in range(68):
            d = rand_dir(r)
            at = tip + V((d.x, d.y, d.z * .8)) * r.uniform(.08, .34)
            length = r.uniform(.085, .13) if pom else r.uniform(.12, .17)
            leaf(leaves, at, d * .8 + V((0, 0, -.45)), length,
                 length * (.34 if pom else .52 if cherry else .66), r.choice(greens))
        for _ in range(6):
            a = r.uniform(0, math.tau)
            q = tip + V((math.cos(a) * r.uniform(.22, .42), math.sin(a) * r.uniform(.22, .42),
                         r.uniform(-.36, -.08)))
            hanging.append((tip, q))
    r.shuffle(hanging)
    count = {"APPLE": 80, "PEAR": 75, "CHERRY": 130, "POMEGRANATE": 40}[kind]
    ripe = int(count * LEFT[state])

    def one(at, unripe):
        if kind == "APPLE":
            apple(fruit, b, at, .13, (.34, .42, .03) if unripe else
                  r.choice(((.72, .30, .012), (.60, .06, .008), (.55, .40, .02))),
                  None if unripe else (.55, .008, .006))
        elif pear:
            col = (.22, .34, .04) if unripe else r.choice(((.68, .48, .025), (.50, .44, .03)))
            turned(fruit, at + V((0, 0, -.095)), ((.025, 0), (.065, .022), (.078, .060), (.063, .100),
                   (.038, .135), (.028, .165), (.005, .181)),
                   [shade(col, v) for v in (.7, .9, 1.0, 1.1, 1.0, .9, .75)], 14)
        elif pom:
            col = (.42, .28, .03) if unripe else r.choice(((.55, .022, .018), (.66, .09, .015)))
            apple(fruit, b, at, .135, col, None if unripe else (.34, .004, .012))
            for i in range(6):                        # crown
                a = math.tau * i / 6
                base = at + V((math.cos(a) * .018, math.sin(a) * .018, -.060))
                fruit.tube([base, base + V((math.cos(a) * .018, math.sin(a) * .018, -.038))],
                           [.011, .001], shade(col, .8), 4)

    for i, (tip, q) in enumerate(hanging[:ripe + 10]):
        unripe = i >= ripe
        if cherry:                                    # pairs on long stalks
            knot = q + V((0, 0, .06))
            wood.tube([tip, knot], [.004, .004], (.13, .20, .03), 3)
            for s in (-1, 1):
                at = q + V((s * .030, r.uniform(-.02, .02), r.uniform(-.075, -.035)))
                wood.tube([knot, at + V((0, 0, .025))], [.003, .0025], (.15, .24, .04), 3)
                col = (.55, .32, .03) if unripe else r.choice(((.55, .006, .010), (.26, .002, .012)))
                fruit.lump(at, (.068, .068, .064), col, .012, 2)
        else:
            stalk = .075 if pear else .05 if kind == "APPLE" else .06
            wood.tube([q.lerp(tip, .5), q + V((0, 0, stalk + .03)), q + V((0, 0, stalk - .01))],
                      [.007, .006, .005], bark, 4)
            one(q, unripe)
            leaf(leaves, q + V((0, 0, stalk)), (r.uniform(-1, 1), r.uniform(-1, 1), .25), .09, .05,
                 greens[2])
    if state < 2 and not cherry:                      # windfalls
        for _ in range((11, 5)[state]):
            a, d = r.uniform(0, math.tau), r.uniform(.45, 1.5)
            one(V((d * math.cos(a), d * math.sin(a), .065)), False)
    for _ in range(160):                              # fallen leaves
        a, d = r.uniform(0, math.tau), r.uniform(.25, 1.7)
        leaf(leaves, (d * math.cos(a), d * math.sin(a), .015), (r.uniform(-1, 1), r.uniform(-1, 1), 0),
             .09, .055, r.choice(((.24, .17, .02), (.30, .12, .015), greens[2])))
    stones(b, rock, 16, .6, 2.1, (.06, .18))
    wood.finish("Wood", .92)
    leaves.finish("Leaves", .6)
    fruit.finish("Fruit", .3, True)
    rock.finish("Stones", .92)
    raw.merge(b)


# ---------------------------------------------------------------- medicinal herbs
def daisy(p, b, at, radius, petals, col, heart, layers=1):
    tilt = V((b.r.uniform(-.3, .3), b.r.uniform(-.3, .3) - .15, 0))
    for layer in range(layers):
        for i in range(petals):
            a = math.tau * (i + layer * .5) / petals
            d = V((math.cos(a), math.sin(a), 0))
            d.z = d.dot(tilt) + .05 + layer * .25
            leaf(p, at, d, radius * (1 - layer * .25), radius * .36,
                 shade(col, b.r.uniform(.9, 1.1)), .06)
    p.lump(at + V((0, 0, radius * .12)), (radius * .62, radius * .62, radius * .45), heart, .12, 2)


def herb(b, p, petals, pos, kind, picked):
    r = b.r
    pos = V(pos)
    stems = {"CHAMOMILE": 10, "LAVENDER": 20, "SAGE": 10, "CALENDULA": 8}[kind]
    stem_col = (.20, .25, .13) if kind == "LAVENDER" else (.10, .20, .035)
    for i in range(stems):
        a = i * 2.4 + r.uniform(-.3, .3)
        out = V((math.cos(a), math.sin(a), 0))
        lean = out * r.uniform(.03, .17)
        tall = r.uniform(.28, .44) * {"SAGE": .9, "LAVENDER": 1.15}.get(kind, 1.0)
        if picked:
            tall = r.uniform(.05, .12)
        mid = pos + lean * .35 + UP * tall * .55
        top = pos + lean + UP * tall
        p.tube([pos, mid, top], [.0075, .006, .005 if not picked else .006], stem_col, 4)
        if picked:
            p.lump(top, (.012, .012, .006), (.45, .40, .18), .1)
        for j in range(3 if picked else 7):           # leaves up the stem
            t = r.uniform(.05, .75)
            q = pos.lerp(mid, t * 2) if t < .5 else mid.lerp(top, t * 2 - 1)
            d = rand_dir(r)
            d.z = abs(d.z) * .5
            if kind == "CHAMOMILE":                   # feathery
                for _ in range(2):
                    leaf(p, q, d + rand_dir(r) * .5, r.uniform(.04, .07), .008, (.09, .21, .035), .02)
            elif kind == "LAVENDER":
                leaf(p, q * 1.0, d + UP, r.uniform(.07, .11), .013, (.17, .24, .15), .05)
            elif kind == "SAGE":
                leaf(p, q, d + out * .5, r.uniform(.11, .17), .062,
                     r.choice(((.16, .24, .16), (.22, .31, .21), (.12, .20, .12))), .2)
            else:
                leaf(p, q, d + out * .4, r.uniform(.10, .15), .045,
                     r.choice(((.07, .18, .025), (.11, .23, .03))), .12)
        if picked:
            continue
        if kind == "CHAMOMILE":
            daisy(petals, b, top, r.uniform(.040, .055), 13, (.90, .89, .80), (.90, .55, .006))
        elif kind == "CALENDULA":
            gold = r.choice(((.90, .25, .004), (.95, .45, .006), (.88, .16, .003)))
            daisy(petals, b, top, r.uniform(.055, .072), 17, gold, (.30, .075, .004), 2)
        elif kind == "LAVENDER" or i % 2 == 0:        # flower spikes
            d = (top - mid).normalized()
            colour = r.choice(((.17, .045, .38), (.26, .08, .50), (.11, .035, .27))) \
                if kind == "LAVENDER" else r.choice(((.24, .10, .42), (.34, .17, .55)))
            end = top + d * .13
            p.tube([top, end], [.004, .002], stem_col, 3)
            for k in range(12):
                h = k / 11
                ang = k * 2.4
                rad = .016 * (1 - h * .6)
                at = top.lerp(end, h) + V((rad * math.cos(ang), rad * math.sin(ang), 0))
                petals.lump(at, (.025, .025, .032), shade(colour, r.uniform(.8, 1.4)), .15)


def draw_herbs(b, state, kind):
    r = b.r
    meadow_floor(b, 1.35, 190, .10, (.095, .060, .032))
    green, petals, rock, wood = Paint(b), Paint(b), Paint(b), Paint(b)
    spots = []
    wanted = 12 if kind in ("SAGE", "LAVENDER") else 17
    for _ in range(900):
        a, d = r.uniform(0, math.tau), .82 * math.sqrt(r.random())
        q = V((d * math.cos(a), d * math.sin(a), 0))
        if len(spots) < wanted and all((q - o).length > .25 for o in spots):
            spots.append(q)
    cut = sorted(spots, key=lambda q: q.x + q.y * .3 + r.uniform(-.2, .2), reverse=True)
    cut = cut[:int(len(spots) * (0, .55, 1.0)[state])]
    for q in spots:
        herb(b, green, petals, q, kind, any(q == o for o in cut))
    for i in range(30):                               # ring of stones around the bed
        a = math.tau * i / 30
        if r.random() < .82:
            s = r.uniform(.10, .17)
            rock.lump((math.cos(a) * 1.02, math.sin(a) * 1.02, s * .22), (s * 1.2, s, s * .7),
                      r.choice(((.19, .17, .13), (.27, .23, .17), (.13, .13, .10))), .2, 2)
    green.finish("Plants", .75)
    petals.finish("Flowers", .6)
    rock.finish("Stones", .92)
    wood.finish("Wood", .9)
    raw.merge(b)


# ---------------------------------------------------------------- UI
ASSETS = (
    res.register_resource("berry_bush", "Berry Bush", draw_berries,
                          ("Raspberry", "Blueberry", "Redcurrant")),
    res.register_resource("mushrooms", "Mushroom Patch", draw_mushrooms,
                          ("Porcini", "Chanterelle", "Field mushroom", "Fly agaric")),
    res.register_resource("fruit_tree", "Fruit Tree", draw_tree,
                          ("Apple", "Pear", "Cherry", "Pomegranate")),
    res.register_resource("herbs", "Medicinal Herbs", draw_herbs,
                          ("Chamomile", "Lavender", "Sage", "Calendula")))


def register():
    for asset in ASSETS:
        asset[0]()


def unregister():
    for asset in reversed(ASSETS):
        asset[1]()


if __name__ == "__main__":
    register()
    ASSETS[0][2]()
