"""Shared parts for resource assets. Needs medieval_common.py and medieval_house.py."""
bl_info = {"name": "Medieval Resource Core", "blender": (3, 6, 0), "category": "Add Mesh"}

import math
import bpy
import bmesh
from mathutils import Vector, noise
from bpy.props import EnumProperty, IntProperty, PointerProperty

try:
    import medieval_common as mc
except ImportError:
    mc = bpy.data.texts["medieval_common.py"].as_module()

STATES = ("Full", "Half used", "Depleted")


# ---------------------------------------------------------------- shapes
def rock(b, loc, size, material, turn=True):
    """Chiselled boulder: noisy sphere with flat fracture planes."""
    key = ("rock", material.name, b.r.randrange(6))
    if key not in b.meshes:
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=4, radius=.5)
        offset = Vector([b.r.uniform(-20, 20) for _ in range(3)])
        planes = [(Vector([b.r.uniform(-1, 1) for _ in range(3)]).normalized(),
                   b.r.uniform(.33, .46)) for _ in range(11)]
        for v in bm.verts:
            v.co *= 1 + .45 * noise.noise(v.co * 2.6 + offset) + .12 * noise.noise(v.co * 9 + offset)
            for n, d in planes:
                over = v.co.dot(n) - d
                if over > 0:
                    v.co -= n * over
        mesh = bpy.data.meshes.new("Rock")
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(material)
        b.meshes[key] = mesh
    rot = (b.r.uniform(-.3, .3), b.r.uniform(-.3, .3), b.r.uniform(0, 6.3)) if turn else None
    return b.place("Rock", b.meshes[key], loc, size, rot)


def limb(b, points, radii, material, sides=12, rough=.12):
    """Tapered, slightly gnarled tube through the points."""
    pts = [Vector(p) for p in points]
    verts, faces = [], []
    for i, (p, r) in enumerate(zip(pts, radii)):
        axis = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = axis.orthogonal().normalized()
        up = axis.cross(side)
        for k in range(sides):
            a = math.tau * k / sides
            rr = r * (1 + b.r.uniform(-rough, rough))
            verts.append(p + (side * math.cos(a) + up * math.sin(a)) * rr)
    for i in range(len(pts) - 1):
        for k in range(sides):
            j = (k + 1) % sides
            faces.append((i * sides + k, i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k))
    faces.append(tuple(range(sides))[::-1])
    faces.append(tuple(range((len(pts) - 1) * sides, len(pts) * sides)))
    return b.poly(verts, faces, material, "Limb")


def pickaxe(b, x, y, z=0):
    wood, iron = mc.wood(b), mc.iron(b)
    b.rod((x, y, z), (x + .22, y + .12, z + .85), .06, wood)
    top = (x + .22, y + .12, z + .85)
    for s in (-1, 1):
        limb(b, [top, (top[0] + s * .2, top[1], top[2] + .01),
                 (top[0] + s * .36, top[1], top[2] - .09)], (.05, .032, .004), iron, 6, 0)


def cart(b, x, y, ore, amount):
    wood, iron = mc.pale(b), mc.iron(b)
    b.box((x, y, .34), (.7, 1.0, .08), wood, bevel=.01)
    for s in (-1, 1):
        for i in range(3):
            b.box((x + s * (.36 + i * .025), y, .46 + i * .14), (.06, 1.04, .13), wood, bevel=.01)
        b.box((x, y + s * .51, .6), (.72, .06, .42), wood, bevel=.01)
        for dy in (-.3, .3):
            b.rod((x + s * .39, y + dy, .18), (x + s * .47, y + dy, .18), .34, iron)
        for dy in (-.45, .45):
            b.box((x + s * .42, y + dy, .6), (.04, .07, .46), iron)
    for _ in range(amount):
        rock(b, (x + b.r.uniform(-.25, .25), y + b.r.uniform(-.35, .35),
                 .72 + b.r.uniform(0, .14)), (.24, .24, .2), ore)


def ground(b, color=(.13, .085, .045), size=11):
    dirt = b.mat("Dirt", color, bump=1, scale=9)
    b.box((0, 0, -.07), (size, size, .12), dirt, name="Ground")
    grey = b.mat("Gravel", (.16, .15, .13), bump=.8)
    for _ in range(140):
        s = b.r.uniform(.05, .17)
        rock(b, (b.r.uniform(-size / 2, size / 2) * .95,
                 b.r.uniform(-size / 2, size / 2) * .95, .01), (s, s, s * .7), grey)


def ore_mine(b, state, ore):
    """Rock hill with a timbered tunnel, rails, cart and ore veins."""
    ground(b)
    stone = [b.mat("Cliff", c, .95, bump=1, scale=7) for c in
             ((.115, .105, .095), (.16, .145, .125), (.085, .08, .075))]
    for x, z, sx, sz in ((-2.3, .7, 2.6, 2.4), (2.3, .7, 2.6, 2.2), (-1.6, 2.1, 2.4, 1.9),
                         (1.6, 2.0, 2.5, 2.0), (0, 2.95, 3.0, 1.6), (-3.5, .3, 1.8, 1.5),
                         (3.6, .3, 1.7, 1.4), (0, 3.6, 1.8, 1.4)):
        rock(b, (x, 1.7 + b.r.uniform(-.2, .3), z), (sx, 2.4, sz), b.r.choice(stone))
    for _ in range(70):
        x = b.r.uniform(-3.8, 3.8)
        s = b.r.uniform(.4, 1.1)
        rock(b, (x, b.r.uniform(1.6, 3.4), max(.1, b.r.uniform(0, 3.4 - abs(x) * .6))),
             (s, s, s), b.r.choice(stone))
    dark = b.mat("Dark", (.004, .003, .002), 1)
    b.box((0, .65, .95), (1.5, .5, 1.9), dark)
    beam, iron = mc.wood(b), mc.iron(b)
    for y in (.3, -.15):
        for x in (-.85, .85):
            b.box((x, y, 1.0), (.22, .22, 2.0), beam, bevel=.03)
            b.rod((x, y - .12, 1.6), (x * .55, y - .12, 2.0), .11, beam, False)
        b.box((0, y, 2.1), (2.15, .26, .24), beam, bevel=.03)
        for x in (-.85, .85):
            b.ball((x, y - .13, 2.1), (.09, .07, .09), iron)
    for i in range(9):
        b.box((0, .3 - i * .5, .025), (1.05, .16, .05), beam, bevel=.008)
    for x in (-.36, .36):
        b.box((x, -1.7, .08), (.06, 4.3, .07), iron)
    for x in (-1.15, 1.15):
        mc.house.Builder.lantern(b, x, -.2, 1.65, False)
    veins, chunks = ((34, 26), (14, 10), (0, 0))[state]
    for i in range(veins):
        x = b.r.choice((-1, 1)) * b.r.uniform(1.25, 3.2)
        z = b.r.uniform(.25, 2.7 - abs(x) * .3)
        for _ in range(4):
            rock(b, (x + b.r.uniform(-.2, .2), .55 + b.r.uniform(-.08, .12),
                     z + b.r.uniform(-.14, .14)), (.24, .3, .2), ore)
    for _ in range(chunks * 2):
        r, a = b.r.random() * .8, b.r.uniform(0, math.tau)
        rock(b, (-2.6 + r * math.cos(a), -1.6 + r * math.sin(a), .55 * (1 - r)),
             (.3, .3, .24), ore)
    if state < 2:
        cart(b, 0, -2.1, ore, chunks)
        pickaxe(b, 1.7, -.9)
    else:                      # worked out: boarded up, fallen stones
        for z, tilt in ((.7, .22), (1.25, -.18), (1.65, .06)):
            b.box((0, -.32, z), (2.0, .08, .2), mc.pale(b), (0, tilt, 0), bevel=.01)
        for _ in range(12):
            rock(b, (b.r.uniform(-1, 1), b.r.uniform(-1.3, -.3), .12),
                 (.45, .4, .35), stone[1])
    for x, y in ((2.6, -1.7), (3.15, -1.35)):
        mc.house.Builder.barrel(b, x, y)
    b.box((2.5, -2.6, .25), (.6, .6, .5), mc.pale(b), (0, 0, .3), bevel=.03)


# ---------------------------------------------------------------- UI
def register_resource(key, title, draw, kinds=("Default",)):
    """draw(builder, state 0-2, kind) builds one asset."""
    attr = f"mr_{key}"

    def build(p, show_all=False):
        mc.clear_all()
        for i in (range(3) if show_all else [int(p.state)]):
            b = mc.house.Builder(f"MedievalResource_{key}_{STATES[i]}",
                                 (i - 1) * 12 if show_all else 0, p.seed)
            draw(b, i, p.kind)
            if i == 0 or not show_all:
                mc.house.stage(b, False, 19, 9)
        if show_all:
            cam = bpy.context.scene.camera
            cam.location = (-5, -48, 24)
            cam.rotation_euler = (Vector((0, 0, 1.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()

    def run(self, context):
        p = getattr(context.scene, attr)
        if self.action == "NEXT":
            p.state = str((int(p.state) + 1) % 3)
        build(p, self.action == "ALL")
        return {"FINISHED"}

    def export(self, context):
        """Export the visible asset (without ground, camera, lights) as GLB."""
        if not bpy.data.filepath:
            self.report({"ERROR"}, "Save the .blend file first")
            return {"CANCELLED"}
        bpy.ops.object.select_all(action="DESELECT")
        for col in bpy.data.collections:
            if col.name.startswith(f"MedievalResource_{key}"):
                for o in col.objects:
                    o.select_set(o.type == "MESH" and not o.name.startswith("Ground"))
        path = bpy.path.abspath(f"//{key}_{getattr(context.scene, attr).state}.glb")
        bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True)
        self.report({"INFO"}, path)
        return {"FINISHED"}

    Props = type(f"MR_{key}_Props", (bpy.types.PropertyGroup,), {"__annotations__": {
        "kind": EnumProperty(name="Type", items=[(k.upper(), k, "") for k in kinds]),
        "state": EnumProperty(name="State", items=[(str(i), s, "") for i, s in enumerate(STATES)]),
        "seed": IntProperty(name="Variation", default=1, min=0)}})
    Op = type(f"MR_OT_{key}", (bpy.types.Operator,), {
        "bl_idname": f"mr.{key}", "bl_label": f"Build {title}",
        "bl_options": {"REGISTER", "UNDO"}, "execute": run,
        "__annotations__": {"action": EnumProperty(items=[
            (k, k.title(), "") for k in ("BUILD", "NEXT", "ALL")])}})
    Export = type(f"MR_OT_export_{key}", (bpy.types.Operator,), {
        "bl_idname": f"mr.export_{key}", "bl_label": "Export GLB", "execute": export})

    def panel(self, context):
        p, layout = getattr(context.scene, attr), self.layout
        for name in (("kind",) if len(kinds) > 1 else ()) + ("state", "seed"):
            layout.prop(p, name)
        for action, text in (("BUILD", "Build"), ("NEXT", "Next state"), ("ALL", "Show all states")):
            layout.operator(f"mr.{key}", text=text).action = action
        layout.operator(f"mr.export_{key}", icon="EXPORT")

    Panel = type(f"MR_PT_{key}", (bpy.types.Panel,), {
        "bl_label": title, "bl_space_type": "VIEW_3D", "bl_region_type": "UI",
        "bl_category": "Resources", "draw": panel})
    classes = (Props, Op, Export, Panel)

    def register():
        for c in classes:
            bpy.utils.register_class(c)
        setattr(bpy.types.Scene, attr, PointerProperty(type=Props))

    def unregister():
        delattr(bpy.types.Scene, attr)
        for c in reversed(classes):
            bpy.utils.unregister_class(c)

    return register, unregister, lambda: build(getattr(bpy.context.scene, attr))


def register():
    pass


def unregister():
    pass
