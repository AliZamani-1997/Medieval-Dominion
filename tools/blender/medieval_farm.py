bl_info = {"name": "Medieval Farm", "blender": (3, 6, 0),
           "category": "Add Mesh", "location": "View3D > Sidebar > House"}

import math
import bpy
from mathutils import Vector
from bpy.props import BoolProperty, EnumProperty, IntProperty, PointerProperty

try:
    import medieval_common as mc
except ImportError:
    mc = bpy.data.texts["medieval_common.py"].as_module()

STAGES = ("Planted", "Sprout", "Growing", "Ready", "Harvested")
W, D = 3.0, 2.2          # field size, set by the level
# level: (width, depth, soil colour, plant vigour)
LEVELS = {"1": (3.0, 2.4, (.24, .16, .085), .82),
          "2": (4.6, 3.6, (.12, .06, .022), 1.0),
          "3": (6.4, 5.0, (.045, .022, .009), 1.16)}


def green(b):
    return b.mat("CropLeaf", (.05, .23, .03))


def leaf(b, x, y, z, length, angle, lift, material=None):
    obj = b.ball((x + math.cos(angle) * length * .4, y + math.sin(angle) * length * .4, z),
                 (length, length * .42, length * .12), material or green(b))
    obj.rotation_euler = (0, -lift, angle)


def rosette(b, x, y, z, count, length, lift, material=None):
    start = b.r.uniform(0, math.tau)
    for i in range(count):
        leaf(b, x, y, z, length, start + math.tau * i / count, lift, material)


def spots(b, cols, rows):
    """Plant positions inside a plot, slightly irregular."""
    for j in range(rows):
        for i in range(cols):
            yield ((i + .5) / cols * W - W / 2 + b.r.uniform(-.03, .03),
                   (j + .5) / rows * D - D / 2 + b.r.uniform(-.03, .03))


def soil(b, rows, level):
    dirt = b.mat("Soil", LEVELS[level][2], bump=1, scale=14)
    b.box((0, 0, .03), (W + .3, D + .3, .08), dirt)
    for j in range(rows):
        y = (j + .5) / rows * D - D / 2
        b.rod((-W / 2, y, .05), (W / 2, y, .05), .2, dirt)
    if level == "1":         # poor soil: stones and weeds
        for _ in range(14):
            x, y = b.r.uniform(-W / 2, W / 2), b.r.uniform(-D / 2, D / 2)
            b.ball((x, y, .1), (.12, .09, .07), b.mat("Pebble", (.28, .25, .21)))
            rosette(b, x + .15, y, .1, 3, .08, .6, b.mat("Weed", (.20, .19, .05)))
        for x in (-W / 2 - .2, W / 2 + .2):
            for y in (-D / 2 - .2, D / 2 + .2):
                b.box((x, y, .2), (.08, .08, .4), mc.wood(b))
        return
    edge = (mc.wood(b) if level == "2"
            else b.mat("Edge", (.30, .28, .25), bump=.8))
    for y in (-D / 2 - .22, D / 2 + .22):
        b.box((0, y, .1), (W + .56, .13, .2), edge, bevel=.02)
    for x in (-W / 2 - .22, W / 2 + .22):
        b.box((x, 0, .1), (.13, D + .32, .2), edge, bevel=.02)
    if level == "3":         # irrigation channel and compost heap
        water = b.mat("Water", (.03, .13, .19), .08)
        b.box((-W / 2 - .65, 0, .03), (.4, D + 1.0, .06), water)
        for x in (-W / 2 - .9, -W / 2 - .4):
            b.box((x, 0, .07), (.12, D + 1.0, .14), edge, bevel=.02)
        b.ball((W / 2 + .9, D / 2 - .4, .08), (1.0, .9, .6),
               b.mat("Compost", (.035, .018, .006), bump=1))


def basket(b, x, y, color, size):
    wicker = b.mat("Wicker", (.30, .17, .05), bump=1, scale=60)
    b.place("Basket", b.shared("cyl", wicker), (x, y, .26), (.55, .55, .32))
    produce = b.mat("Produce", color, .5)
    for _ in range(9):
        b.ball((x + b.r.uniform(-.16, .16), y + b.r.uniform(-.16, .16),
                .43 + b.r.uniform(0, .08)), (size,) * 3, produce)


# ---------------------------------------------------------------- crops
# Each draws one plant for stages 1 (sprout), 2 (growing) and 3 (ready).
def wheat(b, x, y, s):
    color = {1: (.10, .34, .04), 2: (.09, .26, .035), 3: (.68, .45, .08)}[s]
    stem = b.mat("Wheat", color)
    height = (0, .14, .42, .72)[s]
    for _ in range(4):
        px, py = x + b.r.uniform(-.07, .07), y + b.r.uniform(-.07, .07)
        top = (px + b.r.uniform(-.06, .06), py + b.r.uniform(-.06, .06),
               .1 + height * b.r.uniform(.85, 1.1))
        b.rod((px, py, .1), top, .018, stem, False)
        if s == 3:
            b.ball((top[0], top[1], top[2] + .06), (.055, .055, .17), stem)


def carrot(b, x, y, s):
    for i in range((0, 2, 5, 8)[s]):
        a, h = i * 2.4, (0, .1, .24, .34)[s]
        top = (x + math.cos(a) * h * .45, y + math.sin(a) * h * .45, .13 + h)
        b.rod((x, y, .11), top, .015, green(b), False)
        b.ball(top, (h * .3, h * .3, h * .18), green(b))
    if s == 3:
        b.ball((x, y, .14), (.13, .13, .11), b.mat("Carrot", (.85, .22, .01), .6))


def cabbage(b, x, y, s):
    if s == 1:
        rosette(b, x, y, .14, 3, .12, .3)
        return
    pale = b.mat("Cabbage", (.22, .42, .13))
    rosette(b, x, y, .14, 6, .25 if s == 2 else .36, .25, pale)
    size = .14 if s == 2 else .32
    b.ball((x, y, .12 + size * .45), (size, size, size * .85), pale)
    if s == 3:
        rosette(b, x, y, .24, 4, .24, 1.0, pale)


def pumpkin(b, x, y, s):
    rosette(b, x, y, .15, (0, 2, 5, 7)[s], (0, .14, .30, .38)[s], .2)
    if s == 2:
        b.ball((x + .1, y - .1, .19), (.16, .16, .14), b.mat("Young", (.20, .36, .03), .5))
        b.ball((x - .12, y + .08, .28), (.09, .09, .06), b.mat("Flower", (.9, .55, .02)))
    if s == 3:
        orange = b.mat("Pumpkin", (.82, .23, .01), .5)
        for i in range(6):
            a = math.tau * i / 6
            b.ball((x + .08 * math.cos(a), y + .08 * math.sin(a), .27), (.28, .28, .34), orange)
        b.rod((x, y, .4), (x + .04, y, .53), .055, mc.wood(b))


def onion(b, x, y, s):
    for i in range((0, 2, 4, 5)[s]):
        a, h = i * 2.4, (0, .13, .32, .36)[s]
        droop = .5 if s == 3 else .2
        b.rod((x, y, .11), (x + math.cos(a) * h * droop, y + math.sin(a) * h * droop, .11 + h),
              .025, green(b))
    if s == 3:
        b.ball((x, y, .16), (.17, .17, .15), b.mat("Onion", (.55, .28, .09), .4))


def lettuce(b, x, y, s):
    light = b.mat("Lettuce", (.22, .52, .05))
    if s == 1:
        rosette(b, x, y, .13, 3, .11, .35, light)
        return
    k = .7 if s == 2 else 1.0
    rosette(b, x, y, .13, 8, .30 * k, .35, light)
    rosette(b, x, y, .17, 6, .22 * k, .8, light)
    b.ball((x, y, .19), (.15 * k, .15 * k, .13 * k), light)


def tomato(b, x, y, s):
    h = (0, .16, .45, .72)[s]
    b.rod((x, y, .1), (x, y, .1 + h), .025, green(b))
    for i in range((0, 1, 3, 5)[s]):
        rosette(b, x, y, .16 + h * i / 6, 3, .2 if s > 1 else .11, .3)
    if s > 1:
        b.rod((x + .06, y, .08), (x + .06, y, .95), .03, mc.wood(b))
    if s == 3:
        red = b.mat("Tomato", (.75, .025, .008), .3)
        for i in range(7):
            a = i * 2.4
            b.ball((x + .12 * math.cos(a), y + .12 * math.sin(a), .25 + i * .075),
                   (.11, .11, .10), red)


# name: (draw, columns, rows, produce colour, produce size)
CROPS = {
    "WHEAT": (wheat, 12, 6, None, 0),
    "CARROT": (carrot, 8, 4, (.85, .22, .01), .12),
    "CABBAGE": (cabbage, 5, 3, (.22, .42, .13), .2),
    "PUMPKIN": (pumpkin, 3, 2, (.82, .23, .01), .22),
    "ONION": (onion, 8, 4, (.55, .28, .09), .13),
    "LETTUCE": (lettuce, 6, 4, (.22, .52, .05), .17),
    "TOMATO": (tomato, 5, 3, (.75, .025, .008), .12),
}


def plot(b, crop, stage, level):
    global W, D
    W, D, _, vigour = LEVELS[level]
    draw, cols, rows, color, size = CROPS[crop]
    cols, rows = round(cols * W / 3), round(rows * D / 2.3)
    soil(b, rows, level)
    for x, y in spots(b, cols, rows):
        if stage == 0:       # fresh mounds with visible seeds
            b.ball((x, y, .12), (.13, .13, .07), b.mat("Mound", (.14, .07, .025), bump=1))
            b.ball((x, y, .165), (.03, .03, .022), b.mat("Seed", (.75, .55, .22)))
        elif stage < 4:
            before = set(b.col.objects)
            draw(b, x, y, stage)
            base = b.origin + Vector((x, y, .1))
            for o in set(b.col.objects) - before:
                o.location = base + (o.location - base) * vigour
                o.scale = Vector(o.scale) * vigour
        elif crop == "WHEAT":
            straw = b.mat("Stubble", (.50, .34, .09))
            for dx in (-.04, 0, .04):
                b.rod((x + dx, y, .08), (x + dx * 1.6, y, .2), .018, straw, False)
        else:                # holes and left-over leaves
            b.ball((x, y, .1), (.14, .14, .03), b.mat("Hole", (.035, .016, .006)))
            if b.r.random() < .4:
                leaf(b, x, y, .13, .18, b.r.uniform(0, math.tau), 0,
                     b.mat("Dry", (.24, .19, .04)))
    if stage == 4:
        if crop == "WHEAT":  # sheaves
            straw = b.mat("Stubble", (.68, .45, .08))
            for x in (-.8, 0, .8):
                for i in range(14):
                    a, r = i * 2.4, .02 + .012 * (i % 8)
                    top = (x - math.cos(a) * r, -math.sin(a) * r, .8)
                    b.rod((x + math.cos(a) * r * 2, math.sin(a) * r * 2, .1), top, .025, straw, False)
                    b.ball(top, (.06, .06, .15), straw)
                b.box((x, 0, .46), (.17, .17, .06), mc.wood(b))
        else:
            basket(b, W / 2 - .4, -D / 2 + .4, color, size)


def scarecrow(b):
    cloth = b.mat("Rag", (.28, .03, .02), bump=.6)
    straw = b.mat("Stubble", (.68, .45, .08))
    b.rod((0, 0, 0), (0, 0, 1.6), .1, mc.wood(b))
    b.rod((-.65, 0, 1.25), (.65, 0, 1.25), .08, mc.wood(b))
    b.box((0, 0, 1.08), (.5, .24, .6), cloth, bevel=.08)
    for x in (-.68, .68):
        b.ball((x, 0, 1.25), (.2, .14, .14), straw)
    b.ball((0, 0, 1.6), (.34, .34, .36), b.mat("Sack", (.45, .32, .15), bump=.8))
    b.place("Brim", b.shared("cyl", straw), (0, 0, 1.76), (.65, .65, .05))
    b.ball((0, 0, 1.8), (.32, .32, .24), straw)


def label(b, text, x, y):
    curve = bpy.data.curves.new("Label", "FONT")
    curve.body, curve.size, curve.align_x = text, .42, "CENTER"
    curve.materials.append(b.mat("Text", (.9, .85, .7)))
    b.place("Label", curve, (x, y, .03))


def build(p):
    mc.clear_all()
    b = mc.house.Builder("MedievalFarm", 0, p.seed)
    grass = b.mat("Grass", (.055, .12, .025), bump=.8, scale=3)
    w, d = LEVELS[p.level][:2]
    if p.show_all:           # the chosen crop in all five stages
        step = w + 2.2
        b.box((0, 0, -.06), (step * 5 + 1, d + 5, .1), grass, name="Ground")
        for s, text in enumerate(STAGES):
            x = (s - 2) * step
            label(b, text, x, -d / 2 - 1.4)
            with mc.moved(b, x, 0):
                plot(b, p.crop, s, p.level)
        far = step * 5.3
    else:
        b.box((0, 0, -.06), (w + 5, d + 4, .1), grass, name="Ground")
        plot(b, p.crop, int(p.stage), p.level)
        if p.level != "1":
            with mc.moved(b, w / 2 + 1.3, -.3):
                scarecrow(b)
        far = w * 1.6 + 5
    mc.house.stage(b, p.night, 19, 13)
    cam = bpy.context.scene.camera
    cam.location = (0 if p.show_all else -far * .4, -far * .75, far * .65)
    cam.rotation_euler = (-Vector(cam.location)).to_track_quat("-Z", "Y").to_euler()


# ---------------------------------------------------------------- UI
class MF_Props(bpy.types.PropertyGroup):
    crop: EnumProperty(name="Crop", items=[(k, k.title(), "") for k in CROPS])
    level: EnumProperty(name="Level", items=[
        ("1", "1 - Small, poor soil", ""), ("2", "2 - Medium, good soil", ""),
        ("3", "3 - Large, rich soil", "")])
    stage: EnumProperty(name="Stage", default="3", items=[
        (str(i), s, "") for i, s in enumerate(STAGES)])
    show_all: BoolProperty(name="Show every stage")
    night: BoolProperty(name="Night")
    seed: IntProperty(name="Variation", default=1, min=0)


class MF_OT_build(bpy.types.Operator):
    bl_idname = "mf.build"
    bl_label = "Build farm"
    bl_options = {"REGISTER", "UNDO"}
    action: EnumProperty(items=[(k, k.title(), "") for k in
                                ("BUILD", "GROW", "HARVEST", "UP", "DOWN")])

    def execute(self, context):
        p = context.scene.mf_props
        s, level = int(p.stage), int(p.level)
        if self.action == "GROW":        # after harvest comes replanting
            p.stage = str((s + 1) % 5)
        elif self.action == "HARVEST" and s == 3:
            p.stage = "4"
        elif self.action in {"UP", "DOWN"}:
            p.level = str(min(3, max(1, level + (1 if self.action == "UP" else -1))))
        build(p)
        return {"FINISHED"}


class MF_PT_panel(bpy.types.Panel):
    bl_label = "Farm"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "House"

    def draw(self, context):
        p, layout = context.scene.mf_props, self.layout
        for key in ("crop", "level", "stage", "show_all", "night", "seed"):
            layout.prop(p, key)
        for action, text in (("BUILD", "Build"), ("GROW", "Next stage"),
                             ("HARVEST", "Harvest"), ("UP", "Upgrade"),
                             ("DOWN", "Downgrade")):
            layout.operator("mf.build", text=text).action = action


CLASSES = (MF_Props, MF_OT_build, MF_PT_panel)


def register():
    for c in CLASSES:
        bpy.utils.register_class(c)
    bpy.types.Scene.mf_props = PointerProperty(type=MF_Props)


def unregister():
    del bpy.types.Scene.mf_props
    for c in reversed(CLASSES):
        bpy.utils.unregister_class(c)


if __name__ == "__main__":
    register()
    build(bpy.context.scene.mf_props)
