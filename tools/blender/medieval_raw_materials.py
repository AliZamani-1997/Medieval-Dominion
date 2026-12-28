"""Raw materials: clay pit, reed bed and coal mine, each Full / Half used / Depleted.
Needs medieval_resource.py, medieval_common.py and medieval_house.py."""
bl_info = {"name": "Medieval Raw Materials", "blender": (3, 6, 0),
           "category": "Add Mesh", "location": "View3D > Sidebar > Resources"}

import math
import bpy
import bmesh
from mathutils import Vector, Matrix, noise

try:
    import medieval_resource as res
except ImportError:
    res = bpy.data.texts["medieval_resource.py"].as_module()

mc = res.mc
V = Vector
THATCH = (.46, .31, .075)
CLAY = {"RED CLAY": (.40, .105, .035), "GREY CLAY": (.23, .23, .21), "WHITE CLAY": (.60, .52, .38)}


def clamp(x, a=0.0, b=1.0):
    return min(b, max(a, x))


def smooth(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def shade(c, k):
    return tuple(clamp(v * k) for v in c)


def paint_material(name, rough):
    """Material coloured by vertex colours, which carry over to GLB and Godot."""
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    attr = nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    return m


def template(kind, level):
    bm = bmesh.new()
    if kind == "ico":
        bmesh.ops.create_icosphere(bm, subdivisions=level, radius=.5)
    else:                                       # box with chamfered edges
        bmesh.ops.create_cube(bm, size=1)
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=.07, segments=1,
                        affect="EDGES", profile=.5)
    bm.verts.ensure_lookup_table()
    bm.verts.index_update()
    out = ([v.co.copy() for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    return out


class Paint:
    """Many small parts gathered into one mesh, one colour per vertex."""
    cache = {}

    def __init__(self, b):
        self.b, self.verts, self.faces, self.cols = b, [], [], []

    def add(self, verts, faces, col):
        n = len(self.verts)
        self.verts += [V(v) for v in verts]
        self.cols += col if isinstance(col, list) else [col] * len(verts)
        self.faces += [[i + n for i in f] for f in faces]

    def shape(self, kind, level=1):
        key = (kind, level)
        if key not in self.cache:
            self.cache[key] = template(kind, level)
        return self.cache[key]

    def block(self, loc, size, col, turn=0.0, jitter=0.0, tilt=(0, 0)):
        verts, faces = self.shape("box")
        r = self.b.r
        m = Matrix.Rotation(turn, 3, "Z") @ Matrix.Rotation(tilt[0], 3, "X") \
            @ Matrix.Rotation(tilt[1], 3, "Y")
        out = [V(loc) + m @ V([v[i] * size[i] * (1 + r.uniform(-jitter, jitter)) for i in range(3)])
               for v in verts]
        self.add(out, faces, col)

    def lump(self, loc, size, col, rough=.3, level=1):
        """Irregular stone, clod or piece of coal."""
        verts, faces = self.shape("ico", level)
        r = self.b.r
        m = Matrix.Rotation(r.uniform(0, 6.3), 3, "Z") @ Matrix.Rotation(r.uniform(-.5, .5), 3, "X")
        off = V([r.uniform(-9, 9) for _ in range(3)])
        out = []
        for v in verts:
            k = 1 + rough * noise.noise(v * 3.1 + off) * 2 + r.uniform(-rough, rough) * .4
            out.append(V(loc) + m @ V((v.x * size[0] * k, v.y * size[1] * k, v.z * size[2] * k)))
        self.add(out, faces, shade(col, r.uniform(.85, 1.15)))

    def heap(self, loc, radius, height, count, size, col, level=1):
        r = self.b.r
        for _ in range(count):
            d, a = math.sqrt(r.random()) * radius, r.uniform(0, math.tau)
            z = height * (1 - d / radius) * r.uniform(.35, 1.0)
            s = size * r.uniform(.65, 1.3)
            self.lump((loc[0] + d * math.cos(a), loc[1] + d * math.sin(a), loc[2] + z),
                      (s, s, s * .75), col, .25, level)

    def tube(self, pts, radii, col, sides=5):
        pts = [V(p) for p in pts]
        verts, faces, cols = [], [], []
        for i, (p, rad) in enumerate(zip(pts, radii)):
            axis = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            side = axis.orthogonal().normalized()
            up = axis.cross(side)
            for k in range(sides):
                a = math.tau * k / sides
                verts.append(p + (side * math.cos(a) + up * math.sin(a)) * rad)
                cols.append(col[i] if isinstance(col, list) else col)
        for i in range(len(pts) - 1):
            for k in range(sides):
                j = (k + 1) % sides
                faces.append((i * sides + k, i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k))
        faces.append(tuple(range(sides))[::-1])
        faces.append(tuple(range((len(pts) - 1) * sides, len(pts) * sides)))
        self.add(verts, faces, cols)

    def ribbon(self, pts, widths, side, col, tip):
        side = V(side).normalized()
        verts, cols = [], []
        for i, (p, w) in enumerate(zip(pts, widths)):
            verts += [V(p) - side * w / 2, V(p) + side * w / 2]
            cols += [mix(col, tip, i / (len(pts) - 1))] * 2
        self.add(verts, [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(len(pts) - 1)], cols)

    def lathe(self, loc, profile, col, sides=20):
        """Turned shape from (radius, height) pairs: pots."""
        verts, faces = [], []
        for rad, z in profile:
            verts += [V(loc) + V((rad * math.cos(math.tau * k / sides),
                                  rad * math.sin(math.tau * k / sides), z)) for k in range(sides)]
        for i in range(len(profile) - 1):
            for k in range(sides):
                j = (k + 1) % sides
                faces.append((i * sides + k, i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k))
        faces.append(tuple(range(sides))[::-1])
        self.add(verts, faces, col)

    def finish(self, name, rough=.9, smooth_faces=False):
        if not self.verts:
            return
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.verts, [], self.faces)
        mesh.materials.append(paint_material(f"MRM_{int(rough * 100)}", rough))
        for p in mesh.polygons:
            p.use_smooth = smooth_faces
        attr = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        attr.data.foreach_set("color", [v for c in self.cols for v in (*c, 1.0)])
        mesh.update()
        self.b.place(name, mesh, (0, 0, 0))


def merge(b):
    """Join the loose boxes and rods into one mesh, so the game has less to draw."""
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    verts, faces, used, smooth_faces, materials = [], [], [], [], []
    old = [o for o in b.col.objects if o.type == "MESH" and "Col" not in o.data.color_attributes
           and not o.name.startswith(("Ground", "Water"))]
    for o in old:
        ev = o.evaluated_get(deps)
        mesh = ev.to_mesh()
        n = len(verts)
        verts += [o.matrix_world @ v.co - b.origin for v in mesh.vertices]
        for face in mesh.polygons:
            mat = mesh.materials[face.material_index].original
            if mat not in materials:
                materials.append(mat)
            faces.append([i + n for i in face.vertices])
            used.append(materials.index(mat))
            smooth_faces.append(face.use_smooth)
        ev.to_mesh_clear()
    if not old:
        return
    mesh = bpy.data.meshes.new("Parts")
    mesh.from_pydata(verts, [], faces)
    for mat in materials:
        mesh.materials.append(mat)
    mesh.polygons.foreach_set("material_index", used)
    mesh.polygons.foreach_set("use_smooth", smooth_faces)
    mesh.update()
    for o in old:
        bpy.data.objects.remove(o, do_unlink=True)
    b.place("Parts", mesh, (0, 0, 0))


# ---------------------------------------------------------------- landscape
def terrain(b, height, colour, clear, radius=4.7, soft=True):
    """Round patch with its own relief. clear(x, y) says where grass may grow.
    The flat rim is named Ground, so it is left out of the GLB."""
    segs, rings, seed = 170, 84, b.r.uniform(0, 50)

    def edge(a):
        return radius * (1 + .09 * noise.noise(V((math.cos(a) * 2.2, math.sin(a) * 2.2, seed))))

    for name, lo, hi, steps in (("Patch", 0.0, 1.0, rings), ("Ground", 1.0, 1.22, 5)):
        p = Paint(b)
        verts, cols, faces = [], [], []
        for i in range(steps + 1):
            for k in range(segs):
                a = math.tau * k / segs
                d = edge(a) * (lo + (hi - lo) * i / steps)
                x, y = d * math.cos(a), d * math.sin(a)
                fade = smooth(edge(a), edge(a) * .86, d)
                z = height(x, y) * fade
                verts.append((x, y, z))
                cols.append(colour(x, y, z))
        for i in range(steps):
            for k in range(segs):
                j = (k + 1) % segs
                if lo == 0 and i == 0:
                    faces.append((0, segs + k, segs + j))
                else:
                    faces.append((i * segs + k, (i + 1) * segs + k, (i + 1) * segs + j, i * segs + j))
        p.add(verts, faces, cols)
        p.finish(name, .95, soft)

        grass = Paint(b)
        for _ in range(750 if name == "Patch" else 200):
            a = b.r.uniform(0, math.tau)
            d = edge(a) * math.sqrt(b.r.uniform(lo * lo, hi * hi))
            x, y = d * math.cos(a), d * math.sin(a)
            if not clear(x, y):
                continue
            z = height(x, y) * smooth(edge(a), edge(a) * .86, d)
            base = b.r.choice(((.07, .16, .025), (.12, .20, .035), (.20, .22, .05)))
            for _ in range(5):
                q = V((x + b.r.uniform(-.06, .06), y + b.r.uniform(-.06, .06), z - .01))
                top = q + V((b.r.uniform(-.07, .07), b.r.uniform(-.07, .07), b.r.uniform(.07, .19)))
                grass.add([q + V((-.014, 0, 0)), q + V((.014, 0, 0)), top], [(0, 1, 2)],
                          [base, base, shade(base, 1.6)])
            if b.r.random() < .07:               # little flowers
                grass.lump((x, y, z + .13), (.05, .05, .035),
                           b.r.choice(((.85, .65, .02), (.8, .8, .72), (.45, .10, .40))), .1)
        grass.finish("Grass" if name == "Patch" else "GroundGrass")


def meadow(x, y):
    return mix((.075, .125, .028), (.15, .17, .045), clamp(.5 + noise.noise(V((x, y, 0)) * .9)))


def water(b, cx, cy, rx, ry, z):
    mat = b.mat("Water", (.025, .11, .12), .06, bump=.12, scale=5)
    n = 72
    pts = [b_pt for b_pt in ((cx + rx * math.cos(math.tau * i / n),
                              cy + ry * math.sin(math.tau * i / n), z) for i in range(n))]
    b.poly(pts, [tuple(range(n))], mat, "Water")


def shovel(b, x, y, z, lean=.25):
    top = (x + lean, y + lean * .4, z + 1.05)
    b.rod((x + lean * .2, y + lean * .1, z + .25), top, .05, mc.wood(b))
    b.rod((top[0] - .11, top[1], top[2]), (top[0] + .11, top[1], top[2]), .045, mc.wood(b))
    b.box((x + lean * .1, y, z + .16), (.24, .05, .34), mc.iron(b), (-lean * .4, lean * .5, 0),
          bevel=.02)


def wheelbarrow(b, p, x, y, load_col, amount):
    wood, iron, pale = mc.wood(b), mc.iron(b), mc.pale(b)
    for i in range(14):                                   # wheel with spokes
        a, c = math.tau * i / 14, math.tau * (i + 1) / 14
        q = (x + .24 * math.cos(a), y - .62, .25 + .24 * math.sin(a))
        b.rod(q, (x + .24 * math.cos(c), y - .62, .25 + .24 * math.sin(c)), .055, wood, False)
        if i % 3 == 0:
            b.rod((x, y - .62, .25), q, .032, pale)
    b.rod((x - .26, y - .62, .25), (x + .26, y - .62, .25), .045, iron)
    b.box((x, y - .1, .36), (.52, .72, .05), pale, bevel=.01)
    for s in (-1, 1):
        b.box((x + s * .29, y - .1, .49), (.05, .76, .24), pale, (0, s * .22, 0), bevel=.01)
        b.rod((x + s * .24, y - .62, .25), (x + s * .27, y + .72, .55), .055, wood)
        b.box((x + s * .23, y + .24, .17), (.07, .07, .36), wood, bevel=.01)
    for dy in (-.47, .27):
        b.box((x, y + dy, .49), (.60, .05, .24), pale, bevel=.01)
    for _ in range(amount):
        p.lump((x + b.r.uniform(-.17, .17), y - .1 + b.r.uniform(-.24, .24),
                .52 + b.r.uniform(0, .14)), (.19, .19, .15), load_col, .25)


def ladder(b, foot, top, wide=.42):
    foot, top = V(foot), V(top)
    side = V((wide / 2, 0, 0))
    for s in (-1, 1):
        b.rod(foot + side * s, top + side * s, .065, mc.wood(b), False)
    n = max(3, int((top - foot).length / .24))
    for i in range(1, n):
        q = foot.lerp(top, i / n)
        b.rod(q - side, q + side, .04, mc.pale(b))


# ---------------------------------------------------------------- clay pit
def draw_clay(b, state, kind):
    clay = CLAY[kind]
    depth = (.75, 1.25, 1.75)[state]
    off = V([b.r.uniform(-20, 20) for _ in range(3)])

    def reach(x, y):
        return math.hypot(x / 3.0, (y - .55) / 2.35) + .09 * noise.noise(V((x, y, 0)) * 1.1 + off)

    def height(x, y):
        q = reach(x, y)
        t = clamp((1 - q) / .36)
        steps = t * depth / .40
        stepped = .40 * (math.floor(steps) + smooth(.70, 1.0, steps - math.floor(steps)))
        z = -min(depth, stepped)
        ramp = smooth(.75, .35, abs(x + 1.1)) * (1 if y < .55 else 0)
        z = z * (1 - ramp) - depth * clamp((1 - q) / .62) * ramp
        if q < 1.0:
            z += .045 * noise.noise(V((x, y, z)) * 4 + off) * min(1, t * 5)
        return z

    def colour(x, y, z):
        q, n = reach(x, y), noise.noise(V((x, y, z)) * 6 + off)
        if z > -.035:
            trodden = smooth(1.32, 1.12, q + n * .08)
            return mix(meadow(x, y), shade(mix((.14, .085, .04), clay, .35), 1 + n * .3), trodden)
        slope = math.hypot(height(x + .05, y) - height(x - .05, y),
                           height(x, y + .05) - height(x, y - .05)) / .1
        steep = smooth(.45, 1.5, slope)
        if z > -.19:
            return shade((.070, .038, .017), 1 + n * .35)
        band = (1.3, .62, 1.0, .48)[int((-z + .06 * noise.noise(V((x, y, 0)) * 1.7)) / .13) % 4]
        wall = shade(clay, band * .72 + n * .18)
        floor = shade(mix(clay, (.55, .36, .20), .18), 1.05 + n * .16)
        col = mix(floor, wall, steep)
        return mix(col, shade(clay, .42), smooth(depth - .12, depth - .02, -z) * (.7 if state == 2 else .25))

    terrain(b, height, colour, lambda x, y: reach(x, y) > 1.14, soft=False)
    p, wet = Paint(b), Paint(b)

    # cut blocks on the floor of the pit
    for _ in range((14, 9, 2)[state]):
        x, y = b.r.uniform(-1.2, 1.4), b.r.uniform(-.1, 1.3)
        p.block((x, y, height(x, y) + .1), (.36, .22, .19), shade(clay, b.r.uniform(.8, 1.2)),
                b.r.uniform(0, 3.1), .06)
    if state < 2:
        shovel(b, .5, .9, height(.5, .9))
        res.pickaxe(b, -.5, 1.0, height(-.5, 1.0))
    ladder(b, (1.55, .8, height(1.55, .8)), (1.9, 2.9, .28))

    if state == 2:                                   # flooded and abandoned
        water(b, 0, .55, 2.45, 1.85, -depth + .2)
        for _ in range(22):
            x, y = b.r.uniform(-2.5, 2.8), b.r.uniform(-3.4, -2.0)
            p.lump((x, y, .02), (.17, .14, .035), shade(clay, .75), .45)
        for x in (-.4, .2, .9):
            b.box((x, -2.05, .06), (.16, 1.1, .05), mc.wood(b), (0, 0, b.r.uniform(-.7, .7)))

    # stacked bricks of fresh clay
    base = (5, 3, 0)[state]
    for row in range(base):
        for i in range(base - row):
            for j in range(2):
                p.block((-3.35 + (i + row * .5) * .39, -2.05 + j * .27, .11 + row * .2),
                        (.36, .24, .19), shade(clay, b.r.uniform(.85, 1.2)), b.r.uniform(-.06, .06), .03)
    # raw clay heap, wetter than the walls
    if state < 2:
        wet.heap((-3.55, .2, 0), .75 - .2 * state, .65 - .2 * state, 90 - 45 * state, .24,
                 shade(clay, .85), 2)
    wheelbarrow(b, p, -1.65, -2.75, clay, (26, 12, 0)[state])

    # drying shed
    with mc.moved(b, 2.55, -2.45):
        mc.shed(b, 2.1, 1.15, 1.35, THATCH, "thatch")
        for level, z in enumerate((.28, .66, 1.02)):
            b.box((0, 0, z), (2.0, .9, .045), mc.pale(b), bevel=.008)
    dried = mix(clay, (.55, .42, .28), .35)
    for level, z in enumerate((.35, .73, 1.09)):
        for i in range(9):
            for j in range(3):
                if b.r.random() < (.93, .55, .07)[state]:
                    p.block((1.73 + i * .205, -2.72 + j * .27, z), (.16, .23, .09),
                            shade(dried, b.r.uniform(.85, 1.15)), b.r.uniform(-.08, .08), .03)

    # pots, jugs and bowls
    jug = ((.09, 0), (.17, .06), (.21, .19), (.17, .32), (.085, .40), (.08, .48), (.115, .52),
           (.09, .52), (.06, .47))
    urn = ((.10, 0), (.20, .10), (.24, .28), (.22, .42), (.14, .50), (.17, .55), (.14, .55), (.12, .50))
    bowl = ((.08, 0), (.17, .04), (.23, .15), (.20, .15), (.14, .07))
    spots = ((-.1, -3.15, urn, 1.0), (.42, -3.0, jug, 1.0), (.8, -3.35, bowl, 1.0),
             (.2, -3.62, jug, .75), (-.55, -3.4, bowl, .8), (1.3, -3.45, urn, .72))
    glaze = ((.28, .07, .02), (.05, .13, .09), (.45, .26, .07))
    for n, (x, y, shape, k) in enumerate(spots[:(6, 4, 1)[state]]):
        col = mix(dried, glaze[n % 3], .0 if n % 2 else .75)
        p.lathe((x, y, 0), [(r * k, z * k) for r, z in shape], col)
        if shape is jug:
            p.tube([(x + k * r, y, k * z) for r, z in
                    ((.08, .46), (.20, .45), (.24, .34), (.19, .26))], [.022 * k] * 4, col, 7)
    if state == 2:                                   # broken pots
        for _ in range(26):
            p.block((.3 + b.r.uniform(-.7, .9), -3.3 + b.r.uniform(-.4, .4), .02),
                    (.11, .08, .022), shade(dried, b.r.uniform(.7, 1.2)), b.r.uniform(0, 3), .4,
                    (b.r.uniform(-.5, .5), b.r.uniform(-.5, .5)))
    p.finish("ClayGoods", .85)
    wet.finish("RawClay", .45, True)
    merge(b)


# ---------------------------------------------------------------- reed bed
def reed_clump(b, p, x, y, z, cattail, scale=1.0):
    r = b.r
    tall = (1.25 if cattail else 1.65) * scale
    for _ in range(r.randrange(7, 11)):               # stems with heads
        q = V((x + r.uniform(-.17, .17), y + r.uniform(-.17, .17), z))
        lean = V((r.uniform(-.2, .2), r.uniform(-.2, .2), 0))
        h = tall * r.uniform(.72, 1.18)
        mid, top = q + lean * .35 + V((0, 0, h * .55)), q + lean + V((0, 0, h))
        stem = (.11, .19, .035) if cattail else r.choice(((.42, .30, .08), (.26, .27, .06)))
        p.tube([q, mid, top], [.016, .012, .008], stem, 3)
        if r.random() < (.62 if cattail else .85):
            d = (top - mid).normalized()
            if cattail:
                brown = shade((.105, .032, .008), r.uniform(.8, 1.4))
                p.tube([top - d * .24, top - d * .22, top - d * .02, top],
                       [.012, .038, .038, .012], brown, 8)
                p.tube([top, top + d * .14], [.008, .002], (.45, .33, .10), 4)
            else:                                     # feathery plume
                col = r.choice(((.34, .19, .13), (.55, .40, .20), (.25, .13, .10)))
                drift = V((.10, .02, -.03))
                for i in range(11):
                    s = top - d * (.22 * i / 11)
                    out = V((r.uniform(-.06, .06), r.uniform(-.06, .06), r.uniform(.0, .09)))
                    p.ribbon([s, s + out + drift * .4, s + out * 1.5 + drift], [.028, .022, .003],
                             (r.uniform(-1, 1), 1, 0), col, shade(col, 1.5))
    for _ in range(r.randrange(11, 17)):              # long leaves
        q = V((x + r.uniform(-.2, .2), y + r.uniform(-.2, .2), z))
        a = r.uniform(0, math.tau)
        out = V((math.cos(a), math.sin(a), 0))
        h = tall * r.uniform(.45, .9)
        bend = r.uniform(.06, .16) if cattail else r.uniform(.18, .42)
        pts = [q, q + out * bend * .2 + V((0, 0, h * .5)), q + out * bend * .6 + V((0, 0, h * .85)),
               q + out * bend * 1.2 + V((0, 0, h * (.98 if cattail else .80)))]
        col = (.035, .12, .025) if cattail else (.09, .17, .035)
        p.ribbon(pts, [.05, .045, .03, .003], out.cross(V((0, 0, 1))), col,
                 (.22, .34, .06) if cattail else (.45, .38, .10))


def bundle(b, p, start, end, col, stems=34):
    start, end = V(start), V(end)
    d = (end - start).normalized()
    side = d.orthogonal().normalized()
    up = d.cross(side)
    for _ in range(stems):
        a, rad = b.r.uniform(0, math.tau), math.sqrt(b.r.random()) * .11
        off = side * math.cos(a) * rad + up * math.sin(a) * rad
        c = shade(col, b.r.uniform(.75, 1.3))
        p.tube([start + off * 1.25 - d * b.r.uniform(0, .06), start.lerp(end, .5) + off * .8,
                end + off * 1.5 + d * b.r.uniform(-.08, .12)], [.015, .014, .009], c, 3)
    for t in (.28, .72):                              # twine
        mid = start.lerp(end, t)
        ring = [mid + (side * math.cos(i * math.tau / 12) + up * math.sin(i * math.tau / 12)) * .11
                for i in range(13)]
        p.tube(ring, [.013] * 13, (.10, .055, .02), 5)


def lily(p, x, y, z, rad, turn, flower):
    n = 14
    ring = [(x + rad * math.cos(turn + .25 + i * (math.tau - .5) / n),
             y + rad * math.sin(turn + .25 + i * (math.tau - .5) / n), z) for i in range(n + 1)]
    p.add([(x, y, z + .004)] + ring, [(0, i, i + 1) for i in range(1, n + 1)],
          [(.11, .24, .04)] + [(.04, .13, .025)] * (n + 1))
    if flower:
        for i in range(9):
            a = math.tau * i / 9
            p.ribbon([(x, y, z + .015), (x + math.cos(a) * .06, y + math.sin(a) * .06, z + .065),
                      (x + math.cos(a) * .11, y + math.sin(a) * .11, z + .08)], [.02, .05, .004],
                     (-math.sin(a), math.cos(a), 0), (.85, .55, .60), (.92, .88, .85))
        p.lump((x, y, z + .05), (.05, .05, .04), (.9, .6, .02), .1)


def boat(b, x, y, turn):
    """Flat-bottomed punt for working among the reeds."""
    p = Paint(b)
    m = Matrix.Rotation(turn, 3, "Z")
    ribs = []
    for s, wide in ((-1.0, .10), (-.7, .32), (-.25, .40), (.25, .40), (.7, .33), (1.0, .14)):
        lift = .12 * s * s
        ribs.append([V((x, y, 0)) + m @ V(c) for c in
                     ((-wide, s, .08 + lift), (-wide * .72, s, -.09 + lift),
                      (wide * .72, s, -.09 + lift), (wide, s, .08 + lift))])
    for a, c in zip(ribs, ribs[1:]):
        for i, tone in ((0, 1.0), (1, .7), (2, 1.0)):
            p.add([a[i], a[i + 1], c[i + 1], c[i]], [(0, 1, 2, 3)],
                  shade((.17, .08, .028), tone * b.r.uniform(.85, 1.15)))
        for i in (0, 3):
            p.tube([a[i], c[i]], [.035, .035], (.09, .042, .015), 6)
    for i in (0, -1):
        p.add(ribs[i], [(0, 1, 2, 3)], (.14, .065, .024))
    for s in (-.3, .45):                              # seats
        p.block(V((x, y, .06)) + m @ V((0, s, 0)), (.74, .16, .04), (.30, .17, .06), turn)
    p.tube([V((x, y, .10)) + m @ V((.1, -.9, 0)), V((x, y, .16)) + m @ V((-.2, 1.15, 0))],
           [.025, .025], (.33, .20, .08), 7)
    p.finish("Boat")


def draw_reed(b, state, kind):
    cattail = kind == "CATTAIL"
    off = V([b.r.uniform(-20, 20) for _ in range(3)])
    cx, cy, rx, ry = 0, .45, 3.35, 2.65

    def reach(x, y):
        return math.hypot((x - cx) / rx, (y - cy) / ry) + .11 * noise.noise(V((x, y, 0)) * .9 + off)

    def height(x, y):
        return -.55 * smooth(1.08, .55, reach(x, y))

    def colour(x, y, z):
        q, n = reach(x, y), noise.noise(V((x, y, 0)) * 7 + off)
        if z < -.09:
            return shade((.045, .032, .016), 1 + n * .3)
        return mix(shade((.11, .07, .032), 1 + n * .4), meadow(x, y), smooth(1.05, 1.2, q + n * .07))

    terrain(b, height, colour, lambda x, y: reach(x, y) > 1.07)
    water(b, cx, cy, rx * 1.06, ry * 1.06, -.085)
    live, cut, pads, stones = Paint(b), Paint(b), Paint(b), Paint(b)

    places = []
    while len(places) < 62:                           # clumps, leaving the front open
        x, y = b.r.uniform(-3.7, 3.7), b.r.uniform(-1.9, 3.4)
        q = reach(x, y)
        if not .48 < q < 1.08 or (y < -.4 and -2.1 < x < 1.6):
            continue
        if all(math.hypot(x - u, y - v) > .38 for u, v in places):
            places.append((x, y))
    for x, y in places:
        z = min(-.04, height(x, y))
        side = x + .5 * noise.noise(V((x, y, 1)) * 1.3 + off)
        standing = state == 0 or (state == 1 and side < .2) or (state == 2 and y > 2.3 and x < -.8)
        if standing:
            reed_clump(b, live, x, y, z, cattail, 1.0 if state < 2 else .6)
        else:                                         # stubble with pale cut ends
            for _ in range(15):
                q = V((x + b.r.uniform(-.17, .17), y + b.r.uniform(-.17, .17), z))
                top = q + V((b.r.uniform(-.03, .03), b.r.uniform(-.03, .03), b.r.uniform(.14, .27)))
                cut.tube([q, top], [.016, .014], [(.16, .14, .04), (.60, .47, .20)], 4)

    dry = (.40, .28, .09) if not cattail else (.30, .27, .07)
    if state:                                         # harvest: a stook and a stack
        for cxs, cys in ((2.35, -2.9),) + (((3.25, -1.9),) if state == 2 else ()):
            for i in range(7):
                a = math.tau * i / 7
                bundle(b, cut, (cxs + .36 * math.cos(a), cys + .36 * math.sin(a), .03),
                       (cxs + .03 * math.cos(a), cys + .03 * math.sin(a), 1.25), dry)
        for row, count in enumerate((4, 3, 2)[:state + 1]):
            for i in range(count):
                px = .2 + (i + row * .5) * .27
                bundle(b, cut, (px, -3.55, .12 + row * .21), (px, -2.35, .12 + row * .21), dry)

    for i in range(10):                               # jetty
        b.box((-1.15 + b.r.uniform(-.03, .03), -2.55 + i * .2, .07), (1.0, .17, .055),
              mc.pale(b), (0, 0, b.r.uniform(-.04, .04)), bevel=.012)
    for y in (-2.5, -1.65, -.8):
        for x in (-1.68, -.62):
            b.rod((x, y, -.55), (x, y, .24), .11, mc.wood(b))
    hook = [(-.95 + .16 * math.cos(a), -1.35 + .16 * math.sin(a), .12)
            for a in (i * .42 for i in range(9))]
    cut.tube(hook, [.02] * 7 + [.012, .003], (.09, .09, .10), 6)
    b.rod((-.79, -1.35, .12), (-.70, -1.60, .12), .04, mc.wood(b))
    boat(b, .35, -.45, -.45 if state < 2 else .9)

    for _ in range(30):
        x, y = b.r.uniform(-2.6, 2.6), b.r.uniform(-1.4, 2.6)
        if reach(x, y) < .72 and math.hypot(x - .35, y + .45) > 1.25 and x > -.45:
            lily(pads, x, y, -.075, b.r.uniform(.11, .2), b.r.uniform(0, 6.3), b.r.random() < .2)
    for _ in range(46):
        a = b.r.uniform(0, math.tau)
        x, y = cx + rx * 1.02 * math.cos(a), cy + ry * 1.02 * math.sin(a)
        s = b.r.uniform(.12, .36)
        stones.lump((x, y, height(x, y) + s * .15), (s, s, s * .65),
                    b.r.choice(((.17, .16, .14), (.25, .22, .17), (.11, .12, .09))), .22, 1)
    live.finish("Reeds", .8)
    cut.finish("Harvest", .85)
    pads.finish("LilyPads", .5)
    stones.finish("Stones", .9)
    merge(b)


# ---------------------------------------------------------------- coal mine
COAL = (.008, .008, .010)


def sack(b, p, coal, x, y):
    """Slumped burlap sack, rolled open and full of coal."""
    cloth = (.34, .25, .12)
    off = V([b.r.uniform(-9, 9) for _ in range(3)])
    sides, verts, faces, cols = 18, [], [], []
    profile = ((.17, 0), (.27, .05), (.27, .17), (.22, .32), (.19, .42), (.23, .47), (.20, .49))
    for i, (rad, z) in enumerate(profile):
        for k in range(sides):
            a = math.tau * k / sides
            q = V((math.cos(a) * rad, math.sin(a) * rad * .82, z))
            n = noise.noise(q * 7 + off)
            q.x *= 1 + n * .35
            q.y *= 1 + n * .35
            q.z *= 1 + noise.noise(q * 5 - off) * .12
            verts.append(V((x, y, 0)) + q)
            cols.append(shade(cloth, 1 + n * .7 - (.25 if i == 3 else 0)))
    for i in range(len(profile) - 1):
        for k in range(sides):
            j = (k + 1) % sides
            faces.append((i * sides + k, i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k))
    p.add(verts, faces, cols)
    coal.heap((x, y, .40), .18, .16, 20, .11, COAL)


def basket(b, p, coal, x, y, full):
    wicker = (.28, .15, .04)
    p.lathe((x, y, 0), ((.18, 0), (.27, .32), (.24, .32), (.16, .04)), wicker, 16)
    for z, rad in ((.08, .205), (.18, .235), (.32, .272)):
        ring = [(x + rad * math.cos(i * math.tau / 16), y + rad * math.sin(i * math.tau / 16), z)
                for i in range(17)]
        p.tube(ring, [.022] * 17, shade(wicker, .7), 5)
    if full:
        coal.heap((x, y, .29), .21, .17, 22, .13, COAL)


def coal_cart(b, coal, x, y, amount, tipped=False):
    wood, iron = mc.pale(b), mc.iron(b)
    if tipped:                                        # lies broken on its side
        b.box((x, y, .30), (.08, 1.0, .58), wood, (0, .15, .3), bevel=.01)
        b.box((x + .3, y, .08), (.55, .95, .07), wood, (0, 0, .3), bevel=.01)
        for dx, dy in ((-.5, .45), (.75, -.5)):
            b.rod((x + dx, y + dy, .04), (x + dx, y + dy, .12), .36, iron)
        return
    b.box((x, y, .32), (.62, .95, .08), wood, bevel=.01)
    for s in (-1, 1):
        for i in range(3):
            b.box((x + s * (.33 + i * .03), y, .43 + i * .13), (.055, 1.0, .12), wood, bevel=.01)
        b.box((x, y + s * .49, .55), (.70, .055, .40), wood, bevel=.01)
        for dy in (-.3, .3):
            b.rod((x + s * .34, y + dy, .2), (x + s * .42, y + dy, .2), .32, iron)
            b.box((x + s * .395, y + dy * 1.45, .55), (.04, .06, .44), iron)
    if amount:
        coal.heap((x, y, .62), .34, .26, amount, .17, COAL)


def draw_coal(b, state, kind):
    bell = kind == "BELL PIT"
    off = V([b.r.uniform(-20, 20) for _ in range(3)])

    def side(x):
        return smooth(4.3, 2.6, abs(x))

    def height(x, y):
        rough = noise.noise(V((x, y, 0)) * 1.4 + off)
        if bell:                                      # shaft inside a ring of spoil
            d = math.hypot(x, y - .4)
            heap = .5 * math.exp(-((d - 1.85) / .42) ** 2) * smooth(-.55, .25, (y - .4) / max(d, .1))
            return -1.5 * smooth(.86, .66, d) + heap * (1 + .5 * rough)
        hill = smooth(1.38, 1.75, y) * (2.55 + .4 * rough - .3 * smooth(2.2, 4.2, y))
        return hill * side(x)

    def colour(x, y, z):
        n = noise.noise(V((x, y, z)) * 5 + off)
        d = math.hypot(x, y - .4) if bell else math.hypot(x * .7, y + .5)
        dirt = shade((.075, .055, .037), 1 + n * .4)
        col = mix(meadow(x, y), dirt, smooth(3.1, 2.2, d + n * .4) * (1 if bell or y < 1.6 else 0))
        if bell:
            if z < -.05:
                return shade((.05, .032, .018), max(.04, 1 + z * 1.1))
            col = mix(col, shade((.045, .04, .035), 1 + n * .5), smooth(.12, .3, z))
        dust = smooth(.0, .45, noise.noise(V((x, y, 0)) * 1.8 + off))
        return mix(col, (.018, .016, .015), dust * smooth(2.8, 1.6, d) * (1 if z < .3 else 0))

    def grassy(x, y):
        if bell:
            return math.hypot(x, y - .4) > 2.5
        return y > 2.0 or math.hypot(x * .7, y + .5) > 2.7

    terrain(b, height, colour, grassy)
    p, coal, rock, soft = Paint(b), Paint(b), Paint(b), Paint(b)
    wood, pale, iron = mc.wood(b), mc.pale(b), mc.iron(b)
    stones = ((.20, .15, .09), (.15, .13, .11), (.25, .18, .10), (.10, .095, .09))

    if not bell:
        # rock face in layers; some layers are coal seams
        z, layer = 0.0, 0
        while z < 2.55:
            seam = layer in (1, 3, 5)
            thick = (.24 if seam else b.r.uniform(.30, .44))
            x = -3.7
            while x < 3.7:
                wide = b.r.uniform(.28, .5) if seam else b.r.uniform(.45, .95)
                mx, back = x + wide / 2, 1.12 + z * .14
                x += wide
                top = 2.55 * side(mx)
                if z + thick * .5 > top or (abs(mx) < .82 + wide / 2 and z < 1.85):
                    continue
                pos = (mx, back + b.r.uniform(-.07, .09), z + thick / 2)
                if not seam or top < z + thick + .35:   # no seam at the crumbling ends
                    tone = b.r.choice(stones)
                    rock.block((pos[0], pos[1] + .12, pos[2]), (wide * .94, .45, thick * .94), tone,
                               b.r.uniform(-.07, .07), .13)
                    for k in range(2):
                        rock.lump((mx + (k - .5) * wide * .45 + b.r.uniform(-.08, .08),
                                   pos[1] - .12 + b.r.uniform(-.09, .07), pos[2] + b.r.uniform(-.06, .06)),
                                  (wide * b.r.uniform(.62, .85), .48, thick * b.r.uniform(1.0, 1.3)),
                                  tone, .17, 2)
                    continue
                left = state == 0 or (state == 1 and b.r.random() < .5)
                if left:
                    coal.block((pos[0], pos[1] - .04, pos[2]), (wide, .56, thick), COAL,
                               b.r.uniform(-.1, .1), .2)
                    for _ in range(3):
                        coal.lump((mx + b.r.uniform(-wide, wide) * .4, back - .32,
                                   z + b.r.uniform(.05, thick)), (.17, .14, .13), COAL, .3)
                else:                                 # dug out hollow
                    rock.block((mx, back + .24, pos[2]), (wide, .3, thick), (.025, .02, .016),
                               0, .1)
            z += thick * .96
            layer += 1
        for _ in range(150):                          # turf hanging over the edge
            x = b.r.uniform(-3.4, 3.4)
            q = V((x, 1.56 + b.r.uniform(-.14, .22), 2.54 * side(x) + b.r.uniform(-.05, .05)))
            soft.lump(q, (.26, .3, .11), meadow(x, q.y), .35, 1)
            for _ in range(7):                        # trailing grass
                a = q + V((b.r.uniform(-.13, .13), -.1, .04))
                tip = a + V((b.r.uniform(-.06, .06), b.r.uniform(-.14, -.04), b.r.uniform(-.24, .08)))
                soft.add([a + V((-.016, 0, 0)), a + V((.016, 0, 0)), tip], [(0, 1, 2)],
                         (.11, .19, .035))

        # timbered tunnel
        b.box((0, 1.42, .92), (1.55, .34, 1.84), b.mat("Dark", (.003, .002, .002), 1))
        for y in (.86, .48):
            for x in (-.82, .82):
                b.box((x, y, .93), (.2, .2, 1.86), wood, (0, -.03 * x, 0), bevel=.035)
                b.rod((x, y - .1, 1.45), (x * .5, y - .1, 1.9), .1, wood, False)
            b.box((0, y, 1.95), (2.15, .24, .22), wood, bevel=.035)
            for x in (-.82, .82):
                b.ball((x, y - .13, 1.95), (.08, .06, .08), iron)
        for i in range(12):
            b.box((-.0, .95 - i * .38, .035), (.98, .15, .055), wood,
                  (0, 0, b.r.uniform(-.06, .06)), bevel=.008)
        for x in (-.34, .34):
            b.box((x, -1.15, .095), (.055, 4.3, .065), iron)
        mc.house.Builder.lantern(b, -1.08, .6, 1.5, False)
        if state < 2:
            coal_cart(b, coal, 0, -1.55, (75, 34)[state])
        else:
            for z, tilt in ((.5, .2), (1.05, -.17), (1.55, .08)):
                b.box((0, .32, z), (1.95, .07, .19), pale, (0, tilt, 0), bevel=.01)
            coal_cart(b, coal, .25, -1.7, 0, True)
            for _ in range(38):
                rock.lump((b.r.uniform(-1.6, 1.6), b.r.uniform(-.5, .45), .08),
                          (.32, .28, .24), b.r.choice(stones), .3)
        heap_at, shed_at = (-2.7, -.75), None
    else:
        # windlass over the shaft
        for i in range(18):                           # stone and timber collar
            a = math.tau * i / 18
            rock.block((.9 * math.cos(a), .4 + .9 * math.sin(a), .07), (.2, .34, .15),
                       b.r.choice(stones), a, .15)
        if state < 2:
            for x in (-1.12, 1.12):
                for dy in (-.45, .45):
                    b.rod((x, .4 + dy, 0), (x, .4, 1.45), .12, wood, False)
                b.box((x, .4, .5), (.11, .66, .09), wood, bevel=.015)
            b.rod((-1.3, .4, 1.4), (1.3, .4, 1.4), .09, iron)
            b.rod((-.75, .4, 1.4), (.75, .4, 1.4), .3, pale)
            b.rod((1.3, .4, 1.4), (1.3, .4, 1.1), .06, iron)
            b.rod((1.3, .4, 1.1), (1.55, .4, 1.1), .065, wood)
            rope = (.33, .23, .09)
            for i in range(12):
                x = -.42 + i * .05
                p.tube([(x, .4 + .165 * math.cos(k * math.tau / 14), 1.4 + .165 * math.sin(k * math.tau / 14))
                        for k in range(15)], [.022] * 15, rope, 5)
            p.tube([(0, .24, 1.4), (0, .24, .72)], [.02, .02], rope, 6)
            p.lathe((0, .24, .28), ((.19, 0), (.25, .30), (.23, .30), (.17, .03)), (.16, .075, .022), 14)
            p.tube([(-.24, .24, .58), (0, .24, .74), (.24, .24, .58)], [.016] * 3, (.05, .05, .055), 6)
            coal.heap((0, .24, .53), .19, .14, 20, .12, COAL)
            ladder(b, (-.25, .95, -1.35), (-.45, 1.25, .42), .34)
        else:
            for x in (-.6, -.2, .2, .6):
                b.box((x, .4, .17), (.3, 1.85, .07), pale, (0, 0, b.r.uniform(-.12, .12)), bevel=.01)
            for y in (-.05, .85):
                b.box((0, y, .24), (1.7, .14, .08), wood, (0, 0, b.r.uniform(-.2, .2)), bevel=.015)
            b.rod((-2.0, -1.2, .15), (-.7, -1.75, .15), .3, pale)
            for y in (-2.1, -2.3):
                b.rod((.6, y, .07), (2.1, y + .5, .07), .12, wood, False)
        heap_at, shed_at = (-2.35, -1.55), (2.5, -1.6)

    if shed_at:
        with mc.moved(b, *shed_at):
            mc.shed(b, 1.7, 1.25, 1.35, THATCH, "thatch")
        for i in range((3, 2, 0)[state]):
            sack(b, soft, coal, shed_at[0] - .48 + i * .48, shed_at[1])

    # stores of dug coal
    if state < 2:
        big = state == 0
        coal.heap((*heap_at, 0), 1.0 if big else .65, .85 if big else .48, 260 if big else 110,
                  .21, COAL)
        res.pickaxe(b, 1.55, -.55)
        shovel(b, heap_at[0] + .9, heap_at[1] - .35, 0, -.3)
    else:
        for _ in range(30):
            coal.lump((heap_at[0] + b.r.uniform(-1, 1), heap_at[1] + b.r.uniform(-.8, .8), .03),
                      (.11, .11, .07), COAL, .3)
    for i, (x, y) in enumerate(((1.45, -1.9), (2.0, -1.2), (1.2, -2.6))):
        if not bell:
            basket(b, p, coal, x, y - .25, i < (3, 1, 0)[state])
    if not bell:
        for i in range((3, 2, 0)[state]):
            sack(b, soft, coal, 2.55 + (i % 2) * .5, -1.9 - i * .28)
    else:
        for i in range((3, 1, 0)[state]):
            basket(b, p, coal, -.55 + i * .65, -2.3, state < 2)
    for _ in range(90):                               # spilled stones
        x, y = b.r.uniform(-3, 3), b.r.uniform(-3, .6)
        if bell and math.hypot(x, y - .4) < 1.15:
            continue
        s = b.r.uniform(.05, .13)
        (coal if b.r.random() < (.45, .3, .1)[state] else rock).lump(
            (x, y, s * .25), (s, s, s * .7), COAL if b.r.random() < .3 else b.r.choice(stones), .3)
    p.finish("Goods", .85)
    coal.finish("Coal", .22)
    rock.finish("Rocks", .92)
    soft.finish("Soft", .95, True)
    merge(b)


# ---------------------------------------------------------------- UI
ASSETS = (res.register_resource("clay_pit", "Clay Pit", draw_clay,
                                ("Red clay", "Grey clay", "White clay")),
          res.register_resource("reed_bed", "Reed Bed", draw_reed, ("Common reed", "Cattail")),
          res.register_resource("coal_mine", "Coal Mine", draw_coal, ("Drift mine", "Bell pit")))


def register():
    for asset in ASSETS:
        asset[0]()


def unregister():
    for asset in reversed(ASSETS):
        asset[1]()


if __name__ == "__main__":
    register()
    ASSETS[0][2]()
