"""Shared parts for the medieval buildings. Needs medieval_house.py."""
bl_info = {"name": "Medieval Common", "blender": (3, 6, 0), "category": "Add Mesh"}

import math
from contextlib import contextmanager
import bpy
from mathutils import Vector
from bpy.props import BoolProperty, EnumProperty, IntProperty, PointerProperty

try:
    import medieval_house as house          # installed as an add-on
except ImportError:                         # opened in the Text Editor
    house = bpy.data.texts["medieval_house.py"].as_module()

PREFIXES = ("MedievalHouse", "MedievalSawmill", "MedievalStonecutter", "MedievalFarm", "MedievalResource")


def clear_all():
    """Remove every generated building, so they never overlap."""
    for col in [c for c in bpy.data.collections if c.name.startswith(PREFIXES)]:
        for obj in list(col.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(col)


@contextmanager
def moved(b, x, y):
    """Build the enclosed parts around (x, y) instead of the centre."""
    old = b.origin.copy()
    b.origin = old + Vector((x, y, 0))
    yield
    b.origin = old


def wood(b):
    return b.mat("Beam", (.07, .032, .012), bump=.6)


def pale(b):
    return b.mat("Plank", (.42, .24, .085), bump=.5, scale=20)


def iron(b):
    return b.mat("Iron", (.06, .06, .065), .4, 1.0)


def shed(b, w, d, h, color, kind):
    beam = wood(b)
    for x in (-w / 2, 0, w / 2):
        for y in (-d / 2, d / 2):
            b.box((x, y, h / 2), (.18, .18, h), beam, bevel=.02)
    for y in (-d / 2, d / 2):
        b.rod((-w / 2, y, h), (w / 2, y, h), .18, beam, False)
    b.gable_roof(w, d, h, d * .32, color, kind, pale(b), beam)


def workshop(b, w, d, top, p, color, kind, stone_to):
    """Closed building: stone up to stone_to, timber frame above."""
    plaster = b.mat("Plaster", (.66, .55, .37), bump=.35, scale=30)
    front = -d / 2 - .12
    b.stone_wall(w + .1, d + .1, 0, stone_to, (.28, .25, .21),
                 [(0, 1.1, 1.3, 2.3)])
    if stone_to < top:
        b.box((0, 0, (stone_to + top) / 2), (w - .06, d - .06, top - stone_to), plaster)
        b.timber_frame(w, d, stone_to, top, wood(b))
    b.gable_roof(w, d, top, d * .45, color, kind, plaster, wood(b))
    b.door(0, front, .02, 1.05, 2.1, grand=True)
    for x in (-w * .33, w * .33):
        b.window(x, front, 1.6, .65, .75, p.night)
    b.lantern(.82, front - .06, 1.9, p.night)


def register_building(prefix, key, title, names, levels):
    """Make the settings, buttons and panel for one building type."""
    def build(p, show_all=False):
        clear_all()
        chosen = ["1", "2", "3"] if show_all else [p.level]
        for i, level in enumerate(chosen):
            x = (i - 1) * 12.5 if show_all else 0
            b = house.Builder(f"{prefix}_Level{level}", x, p.seed)
            b.yard()
            levels[level](b, p)
            if i == 0:
                house.stage(b, p.night, *((44, 17) if show_all else (19, 7.5)))

    attr = f"m{key}_props"
    Props = type(f"M{key.upper()}_Props", (bpy.types.PropertyGroup,), {"__annotations__": {
        "level": EnumProperty(name="Level", items=[
            (str(i + 1), f"{i + 1} - {n}", "") for i, n in enumerate(names)]),
        "night": BoolProperty(name="Night (lit windows)"),
        "seed": IntProperty(name="Variation", default=1, min=0)}})

    def run(self, context):
        p = getattr(context.scene, attr)
        if self.step:
            p.level = str(min(3, max(1, int(p.level) + self.step)))
        build(p, self.show_all)
        return {"FINISHED"}

    op = f"mh.build_{key}"
    Op = type(f"M{key.upper()}_OT_build", (bpy.types.Operator,), {
        "bl_idname": op, "bl_label": f"Build {title}",
        "bl_options": {"REGISTER", "UNDO"}, "execute": run,
        "__annotations__": {"step": IntProperty(), "show_all": BoolProperty()}})

    def draw(self, context):
        p, layout = getattr(context.scene, attr), self.layout
        for name in ("level", "night", "seed"):
            layout.prop(p, name)

        def button(where, text, step=0, show_all=False):
            o = where.operator(op, text=text)
            o.step, o.show_all = step, show_all

        button(layout, "Build")
        row = layout.row(align=True)
        button(row, "Upgrade", 1)
        button(row, "Downgrade", -1)
        button(layout, "Show all 3 levels", show_all=True)

    Panel = type(f"M{key.upper()}_PT_panel", (bpy.types.Panel,), {
        "bl_label": title, "bl_space_type": "VIEW_3D", "bl_region_type": "UI",
        "bl_category": "House", "draw": draw})
    classes = (Props, Op, Panel)

    def register():
        for c in classes:
            bpy.utils.register_class(c)
        setattr(bpy.types.Scene, attr, PointerProperty(type=Props))

    def unregister():
        delattr(bpy.types.Scene, attr)
        for c in reversed(classes):
            bpy.utils.unregister_class(c)

    def build_default():
        build(getattr(bpy.context.scene, attr))

    return register, unregister, build_default


def register():
    pass


def unregister():
    pass
