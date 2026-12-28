bl_info = {"name": "Medieval Trees", "blender": (3, 6, 0),
           "category": "Add Mesh", "location": "View3D > Sidebar > Resources"}

import math
import random
import bpy
from mathutils import Vector
from bpy.props import EnumProperty, IntProperty, PointerProperty

try:
    import medieval_resource as res
except ImportError:
    res = bpy.data.texts["medieval_resource.py"].as_module()

LEVELS = ("Sapling", "Young", "Medium", "Large", "Giant")
SCALE = (.22, .42, .68, 1.0, 1.5)
BRANCHES = (3, 5, 8, 11, 15)
STATES = ("Standing", "Being chopped", "Broken", "Stump")
# radius, height, bark colour, leaf colours
KINDS = {
    "OAK": (.42, 3.2, (.085, .045, .020), ((.035, .13, .015), (.065, .19, .022), (.11, .22, .025))),
    "PINE": (.32, 5.4, (.11, .048, .022), ((.008, .060, .030), (.018, .095, .040), (.028, .12, .045))),
    "BIRCH": (.23, 4.5, (.66, .63, .55), ((.15, .30, .035), (.25, .38, .045), (.10, .23, .030))),
}
HITS, FALL, LAND, END = (18, 42, 66), 80, 128, 170


def heartwood(b):
    return b.mat("Heartwood", (.50, .29, .11), bump=.5, scale=30)


def trunk(b, points, radii, bark, sides=32):
    """Trunk with deep bark ridges."""
    verts, faces, rows = [], [], []
    for i in range(len(points) - 1):
        for k in range(5):
            t = k / 5
            rows.append((Vector(points[i]).lerp(Vector(points[i + 1]), t),
                         radii[i] + (radii[i + 1] - radii[i]) * t))
    rows.append((Vector(points[-1]), radii[-1]))
    for n, (p, r) in enumerate(rows):
        for k in range(sides):
            a = math.tau * k / sides
            rr = r * (1 + .08 * math.sin(a * 11 + math.sin(n * .7) * 2) + b.r.uniform(-.04, .04))
            verts.append((p[0] + rr * math.cos(a), p[1] + rr * math.sin(a), p[2]))
    for n in range(len(rows) - 1):
        for k in range(sides):
            j = (k + 1) % sides
            faces.append((n * sides + k, n * sides + j, (n + 1) * sides + j, (n + 1) * sides + k))
    return b.poly(verts, faces, bark, "Trunk")


def cluster(b, kind, material):
    """Shared clump of real leaves or needles."""
    key = (kind, material.name)
    if key not in b.meshes:
        verts, faces = [], []
        for i in range(380):
            while True:
                p = Vector([b.r.uniform(-1, 1) for _ in range(3)])
                if .25 < p.length <= 1:
                    break
            u = Vector([b.r.uniform(-1, 1) for _ in range(3)]).normalized()
            v = u.orthogonal().normalized()
            long, wide = (.2, .024) if kind == "PINE" else (.14, .07)
            p = p * .5
            verts += [p - u * long / 2, p + v * wide / 2, p + u * long / 2, p - v * wide / 2]
            faces.append(tuple(range(i * 4, i * 4 + 4)))
        mesh = bpy.data.meshes.new("Foliage")
        mesh.from_pydata(verts, [], faces)
        mesh.materials.append(material)
        b.meshes[key] = mesh
    return b.meshes[key]


def foliage(b, loc, size, kind, count=3):
    for _ in range(count):
        mat = b.mat("Foliage", b.r.choice(KINDS[kind][3]), .65)
        p = [c + b.r.uniform(-.22, .22) * size for c in loc]
        b.place("Leaves", cluster(b, kind, mat), p, (size, size, size * .8),
                (b.r.uniform(-.4, .4), b.r.uniform(-.4, .4), b.r.uniform(0, 6.3)))


def splinters(b, z, radius, up):
    """Jagged wood at the break."""
    wood = heartwood(b)
    for _ in range(38):
        a, d = b.r.uniform(0, math.tau), radius * math.sqrt(b.r.random()) * .9
        x, y = d * math.cos(a), d * math.sin(a)
        res.limb(b, [(x, y, z), (x * 1.04, y * 1.04, z + up * b.r.uniform(.06, .34))],
                 (radius * .17, .006), wood, 4, 0)


def crown(b, kind, level, top, radius, bark, cut):
    """Branches, twigs and leaves."""
    count = BRANCHES[level]
    if kind == "PINE":
        tiers = (3, 5, 7, 9, 12)[level]
        for tier in range(tiers):
            f = tier / tiers
            z = cut + .4 + (top - cut - .5) * f
            reach = 2.1 * (1 - f * .85)
            for i in range(7):
                a = math.tau * i / 7 + tier * .5 + b.r.uniform(-.15, .15)
                c, s = math.cos(a) * reach, math.sin(a) * reach
                res.limb(b, [(0, 0, z + .1), (c * .5, s * .5, z - .08), (c, s, z - .25)],
                         (.08, .045, .01), bark, 7)
                for k in (.5, .75, 1.0):
                    foliage(b, (c * k, s * k, z - .1 - .15 * k), reach * .3 + .18, kind, 2)
        foliage(b, (0, 0, top + .1), .65, kind)
        return
    spread = 1.15 if kind == "OAK" else .7
    for i in range(count):
        a, f = i * 2.4, i / count
        z = cut + .35 + (top - cut - .6) * f
        d = Vector((math.cos(a) * spread, math.sin(a) * spread, 0))
        start = Vector((0, 0, z))
        mid = start + d * .9 + Vector((0, 0, .5))
        end = start + d * 1.7 + Vector((0, 0, b.r.uniform(.7, 1.1)))
        res.limb(b, [start, mid, end], (radius * .34, radius * .19, .025), bark, 10)
        for side in (-1, 1, 0):
            base = start.lerp(mid, .7) if side else mid.lerp(end, .5)
            tip = base + Vector((-d[1] * side * .6 + d[0] * .25, d[0] * side * .6 + d[1] * .25,
                                 b.r.uniform(.25, .7)))
            res.limb(b, [base, base.lerp(tip, .5) + Vector((0, 0, .08)), tip],
                     (radius * .12, radius * .08, .012), bark, 6)
            foliage(b, tip, .75 + spread * .35, kind, 2)
        foliage(b, end, 1.0 + spread * .6, kind)
    foliage(b, (0, 0, top + .5), 1.8 * spread, kind, 4)


def new_since(b, before):
    return [o for o in b.col.objects if o not in before]


def empty(b, name, loc, parent=None):
    e = bpy.data.objects.new(name, None)
    b.col.objects.link(e)
    e.location, e.parent = loc, parent
    return e


def make_tree(b, level, kind, state, x):
    """Returns the hinge the upper tree turns on, plus sizes."""
    radius, top, color, _ = KINDS[kind]
    radius *= (.5, .7, .9, 1.0, 1.15)[level]
    s, cut = SCALE[level], .85
    bark = b.mat("Bark", color, .95, bump=1, scale=22)
    moss = b.mat("Moss", (.06, .13, .015), 1, bump=1)
    before = set(b.col.objects)
    for i in range(9):                                   # roots
        a = math.tau * i / 9 + b.r.uniform(-.2, .2)
        c, n = math.cos(a), math.sin(a)
        res.limb(b, [(c * radius * .5, n * radius * .5, .45),
                     (c * radius * 1.6, n * radius * 1.6, .1),
                     (c * radius * 2.9, n * radius * 2.9, -.03)],
                 (radius * .4, radius * .22, .015), bark, 9)
    trunk(b, [(0, 0, 0), (0, 0, .3), (0, 0, cut)], (radius * 1.45, radius * 1.05, radius * .95), bark)
    if level >= 3:                                       # old trees: moss and mushrooms
        for _ in range(45):
            a, z = b.r.uniform(1.6, 4.2), b.r.uniform(.05, .65)
            b.ball((radius * 1.05 * math.cos(a), radius * 1.05 * math.sin(a), z), (.16, .16, .07), moss)
        cap = b.mat("Mushroom", (.55, .10, .02), .4)
        for i in range(5):
            x0, y0 = radius * 1.5 + i * .09, -radius - b.r.uniform(0, .25)
            b.rod((x0, y0, 0), (x0, y0, .12), .035, b.mat("Stalk", (.7, .6, .4)))
            b.ball((x0, y0, .13), (.13, .13, .07), cap)
    if state >= 2:
        splinters(b, cut, radius, 1)
    lower = new_since(b, before)

    before = set(b.col.objects)
    if state < 3:
        trunk(b, [(0, 0, cut), (.04, .03, top * .5), (-.05, .05, top * .75), (0, 0, top)],
              (radius * .95, radius * .72, radius * .52, radius * .1), bark)
        for _ in range((0, 1, 2, 4, 6)[level]):          # knots
            a, z = b.r.uniform(0, math.tau), b.r.uniform(cut + .2, top * .5)
            b.ball((radius * .82 * math.cos(a), radius * .82 * math.sin(a), z),
                   (radius * .4, radius * .4, radius * .55), bark)
        if kind == "BIRCH":
            mark = b.mat("Mark", (.02, .015, .01))
            for _ in range(45):
                a, z = b.r.uniform(0, math.tau), b.r.uniform(cut, top * .7)
                r = radius * (1 - .4 * z / top)
                b.box((r * math.cos(a), r * math.sin(a), z),
                      (.035, b.r.uniform(.07, .2), .035), mark, (0, 0, a))
        crown(b, kind, level, top, radius, bark, cut + .5)
        if state >= 2:
            splinters(b, cut, radius, -1)
    upper = new_since(b, before)

    root = empty(b, "TreeRoot", (x, 0, 0))
    root.scale = (s, s, s)
    pivot = Vector((radius * .7, 0, cut))
    hinge = empty(b, "Hinge", pivot, root)
    for o in lower:
        o.parent = root
    for o in upper:
        o.parent = hinge
        o.location = o.location - pivot
    if state == 3:                                       # cut rings on the stump
        for i, k in enumerate((.85, .65, .6, .4, .36, .18)):
            before = set(b.col.objects)
            res.limb(b, [(0, 0, cut + .34 + i * .003), (0, 0, cut + .343 + i * .003)],
                     (radius * k,) * 2, heartwood(b) if i % 2 == 0
                     else b.mat("Ring", (.22, .10, .03)), 24, 0)
            for o in new_since(b, before):
                o.parent = root
    fall = min(math.acos(max(-1, min(1, (radius - cut) / (top - cut)))), math.radians(100))
    return root, hinge, radius, cut, fall


def chop_marks(b, root, radius, cut):
    before = set(b.col.objects)
    wood = heartwood(b)
    b.box((0, -radius * .93, cut), (radius * 1.35, radius * .3, .26), wood, bevel=.05)
    for _ in range(50):
        b.box((b.r.uniform(-.9, .9), b.r.uniform(-1.7, -.5), .02),
              (.14, .07, .025), wood, (0, 0, b.r.uniform(0, 3.1)))
    for o in new_since(b, before):
        o.parent = root


def axe(b, root, radius, cut):
    """Axe that swings around a point where the woodcutter would stand."""
    swing = empty(b, "AxeSwing", (0, -radius - .85, cut), root)
    before = set(b.col.objects)
    b.rod((0, 0, 0), (0, .8, 0), .07, res.mc.wood(b))
    b.box((0, .79, 0), (.24, .14, .09), res.mc.iron(b), bevel=.02)
    for o in new_since(b, before):
        o.parent = swing
    return swing


def angle_at(f, fall):
    """Tree angle (radians) on a given frame."""
    for hit in HITS:
        if hit <= f < hit + 10:
            return math.sin((f - hit) * 1.9) * .025 * (1 - (f - hit) / 10)
    if f < FALL:
        return 0
    if f < LAND:
        t = (f - FALL) / (LAND - FALL)
        return fall * (.12 * t + .88 * t ** 3)
    if f < LAND + 24:
        t = (f - LAND) / 24
        return fall - math.radians(7) * abs(math.sin(t * math.tau)) * (1 - t)
    return fall


def burst(b, root, start, center, material, count, size, speed):
    """Chips or leaves thrown in an arc, hidden before the moment."""
    before = set(b.col.objects)
    for _ in range(count):
        b.box(center, size, material, (b.r.uniform(0, 3), b.r.uniform(0, 3), 0))
    for o in new_since(b, before):
        o.parent = root
        v = Vector((b.r.uniform(-1, 1), b.r.uniform(-1.2, .3), b.r.uniform(.5, 1.6))) * speed
        full = o.scale.copy()
        o.scale = (0, 0, 0)
        o.keyframe_insert("scale", frame=start - 1)
        o.scale = full
        o.keyframe_insert("scale", frame=start)
        p = Vector(center)
        for i in range(0, 34, 3):
            o.location = p
            o.keyframe_insert("location", frame=start + i)
            v.z -= .14 * speed
            p = p + v * .2
            p.z = max(.03, p.z)


def animate(b, root, hinge, radius, cut, fall, level, kind):
    swing = axe(b, root, radius, cut)
    for f in range(1, END + 1):
        hinge.rotation_euler = (0, angle_at(f, fall), 0)
        hinge.keyframe_insert("rotation_euler", frame=f)
    # wind up, strike on each hit frame, then drop the axe out of the way
    keys = [(1, 0)] + [k for h in HITS for k in ((h - 9, -1.5), (h, 0), (h + 6, -.2))]
    for f, a in keys + [(FALL, -1.3)]:
        swing.rotation_euler = (0, 0, a)
        swing.keyframe_insert("rotation_euler", frame=f)
    for hit in HITS:
        burst(b, root, hit, (0, -radius, cut), heartwood(b), 14, (.13, .07, .03), .8)
    top = KINDS[kind][1]
    leaf = b.mat("Foliage", KINDS[kind][3][1], .65)
    landing = (radius + (top - cut) * .9, 0, .4)
    burst(b, root, LAND, landing, leaf, 20 + level * 20, (.14, .08, .01), 1.5)
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, END
    scene.frame_set(1)


def build(p, show_all=False, moving=False):
    res.mc.clear_all()
    b = res.mc.house.Builder("MedievalResource_tree", 0, p.seed)
    big = show_all or p.level == "4"
    res.ground(b, (.055, .10, .022), 34 if show_all else 22 if big or moving else 12)
    grass = b.mat("Tuft", (.07, .19, .025))
    for _ in range(350):
        x, y = b.r.uniform(-7, 7), b.r.uniform(-5, 5)
        b.rod((x, y, 0), (x + b.r.uniform(-.07, .07), y, b.r.uniform(.07, .2)), .015, grass, False)
    state = 2 if moving else int(p.state)      # animation needs the splintered break
    if show_all:
        for level, x in enumerate((-13, -10, -6, -.5, 8)):
            make_tree(b, level, p.kind, int(p.state), x)
    else:
        level = int(p.level)
        root, hinge, radius, cut, fall = make_tree(b, level, p.kind, state, 0)
        if moving:
            chop_marks(b, root, radius, cut)
            animate(b, root, hinge, radius, cut, fall, level, p.kind)
        elif state == 1:
            chop_marks(b, root, radius, cut)
            axe(b, root, radius, cut)
        elif state == 2:
            hinge.rotation_euler = (0, fall, 0)
    res.mc.house.stage(b, False, 19, 9)
    size = SCALE[int(p.level)] * KINDS[p.kind][1]
    target = Vector((0, 0, 3.5 if show_all else size * (.35 if moving else .5)))
    far = 42 if show_all else max(5, size * (3.4 if moving or state == 2 else 2.4))
    cam = bpy.context.scene.camera
    cam.location = target + Vector((-far * .25, -far, far * .28))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()


# ---------------------------------------------------------------- UI
class MT_Props(bpy.types.PropertyGroup):
    kind: EnumProperty(name="Type", items=[(k, k.title(), "") for k in KINDS])
    level: EnumProperty(name="Level", default="3", items=[
        (str(i), f"{i + 1} - {n}", "") for i, n in enumerate(LEVELS)])
    state: EnumProperty(name="State", items=[(str(i), n, "") for i, n in enumerate(STATES)])
    seed: IntProperty(name="Variation", default=1, min=0)


class MT_OT_tree(bpy.types.Operator):
    bl_idname = "mr.tree"
    bl_label = "Build tree"
    bl_options = {"REGISTER", "UNDO"}
    action: EnumProperty(items=[(k, k.title(), "") for k in
                                ("BUILD", "GROW", "ALL", "ANIMATE")])

    def execute(self, context):
        p = context.scene.mt_props
        if self.action == "GROW":
            p.level = str((int(p.level) + 1) % 5)
        build(p, self.action == "ALL", self.action == "ANIMATE")
        if self.action == "ANIMATE" and context.screen and not context.screen.is_animation_playing:
            bpy.ops.screen.animation_play()
        return {"FINISHED"}


class MT_OT_export(bpy.types.Operator):
    bl_idname = "mr.tree_export"
    bl_label = "Export GLB (with animation)"

    def execute(self, context):
        if not bpy.data.filepath:
            self.report({"ERROR"}, "Save the .blend file first")
            return {"CANCELLED"}
        bpy.ops.object.select_all(action="DESELECT")
        for col in bpy.data.collections:
            if col.name.startswith("MedievalResource_tree"):
                for o in col.objects:
                    o.select_set(o.type in {"MESH", "EMPTY"} and not o.name.startswith("Ground"))
        bpy.ops.export_scene.gltf(filepath=bpy.path.abspath("//tree.glb"),
                                  use_selection=True, export_apply=True)
        return {"FINISHED"}


class MT_PT_panel(bpy.types.Panel):
    bl_label = "Tree"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "Resources"

    def draw(self, context):
        p, layout = context.scene.mt_props, self.layout
        for name in ("kind", "level", "state", "seed"):
            layout.prop(p, name)
        for action, text in (("BUILD", "Build"), ("GROW", "Grow one level"),
                             ("ALL", "Show all 5 levels"), ("ANIMATE", "Animate chopping")):
            layout.operator("mr.tree", text=text).action = action
        layout.operator("mr.tree_export", icon="EXPORT")


CLASSES = (MT_Props, MT_OT_tree, MT_OT_export, MT_PT_panel)


def register():
    for c in CLASSES:
        bpy.utils.register_class(c)
    bpy.types.Scene.mt_props = PointerProperty(type=MT_Props)


def unregister():
    del bpy.types.Scene.mt_props
    for c in reversed(CLASSES):
        bpy.utils.unregister_class(c)


def build_default():
    build(bpy.context.scene.mt_props)


if __name__ == "__main__":
    register()
    build_default()
