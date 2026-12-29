bl_info = {
    "name": "Medieval House Upgrades",
    "blender": (3, 6, 0),
    "category": "Add Mesh",
    "location": "View3D > Sidebar > House",
}

import math
import random
import bpy
import bmesh
from mathutils import Vector
from bpy.props import BoolProperty, EnumProperty, IntProperty, PointerProperty

COLLECTION = "MedievalHouse"
ROOFS = {"RED": (.30, .055, .030), "SLATE": (.055, .075, .10), "GREEN": (.045, .11, .065)}


class Builder:
    """Creates parts in one collection. The front of a house faces -Y."""

    def __init__(self, name, x, seed):
        self.col = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(self.col)
        self.origin = Vector((x, 0, 0))
        self.r = random.Random(seed)
        self.meshes = {}

    # ------------------------------------------------------------ materials
    def mat(self, name, color, rough=.8, metal=0.0, bump=0.0, scale=8, glow=0.0):
        full = "MH_%s_%02x%02x%02x_%d_%d_%d_%d_%d" % (
            name, *(int(c * 255) for c in color), glow,
            round(rough * 100), round(metal * 100), round(bump * 100), round(scale))
        m = bpy.data.materials.get(full)
        if m:
            return m
        m = bpy.data.materials.new(full)
        m.use_nodes = True
        nodes, links = m.node_tree.nodes, m.node_tree.links
        bsdf = nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = (*color, 1)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if glow:
            key = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
            bsdf.inputs[key].default_value = (1, .55, .18, 1)
            bsdf.inputs["Emission Strength"].default_value = glow
        if bump:
            coord = nodes.new("ShaderNodeTexCoord")
            tex = nodes.new("ShaderNodeTexNoise")
            tex.inputs["Scale"].default_value = scale
            node = nodes.new("ShaderNodeBump")
            node.inputs["Strength"].default_value = bump
            node.inputs["Distance"].default_value = .05
            links.new(coord.outputs["Object"], tex.inputs["Vector"])
            links.new(tex.outputs["Fac"], node.inputs["Height"])
            links.new(node.outputs["Normal"], bsdf.inputs["Normal"])
        m.diffuse_color = (*color, 1)
        if bump:                      # exported as glTF extras, rebuilt in Godot
            m["surface_bump"], m["surface_scale"] = float(bump), float(scale)
        return m

    def shade(self, color, amount=.18):
        """One of four slightly different tones, for stones and tiles."""
        k = 1 + amount * (self.r.randrange(4) - 1.5) / 1.5
        return tuple(min(1, c * k) for c in color)

    # ------------------------------------------------------------ primitives
    def place(self, name, mesh, loc, scale=(1, 1, 1), rot=None):
        obj = bpy.data.objects.new(name, mesh)
        self.col.objects.link(obj)
        obj.location = self.origin + Vector(loc)
        obj.scale = scale
        if rot:
            obj.rotation_euler = rot
        return obj

    def shared(self, kind, material):
        key = (kind, material.name)
        if key not in self.meshes:
            bm = bmesh.new()
            if kind == "box":
                bmesh.ops.create_cube(bm, size=1)
            elif kind == "cyl":
                bmesh.ops.create_cone(bm, cap_ends=True, segments=16,
                                      radius1=.5, radius2=.5, depth=1)
            else:
                bmesh.ops.create_icosphere(bm, subdivisions=2, radius=.5)
            mesh = bpy.data.meshes.new(kind)
            bm.to_mesh(mesh)
            bm.free()
            mesh.materials.append(material)
            self.meshes[key] = mesh
        return self.meshes[key]

    def box(self, loc, size, material, rot=None, name="Box", bevel=0.0):
        obj = self.place(name, self.shared("box", material), loc, size, rot)
        if bevel:
            mod = obj.modifiers.new("Bevel", "BEVEL")
            mod.width = bevel / max(size)
        return obj

    def ball(self, loc, size, material):
        return self.place("Ball", self.shared("ico", material), loc, size)

    def rod(self, a, b, width, material, round_=True):
        a, b = Vector(a), Vector(b)
        d = b - a
        rot = d.to_track_quat("Z", "Y").to_euler()
        kind = "cyl" if round_ else "box"
        return self.place("Rod", self.shared(kind, material), (a + b) / 2,
                          (width, width, d.length), rot)

    def poly(self, points, faces, material, name="Shape"):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(points, [], faces)
        mesh.update()
        mesh.materials.append(material)
        return self.place(name, mesh, (0, 0, 0))

    # ------------------------------------------------------------ parts
    def stone_wall(self, w, d, z0, z1, color, holes=()):
        """Mortar core covered with blocks. holes: (x, z, width, height) in front."""
        mortar = self.mat("Mortar", (.20, .17, .13), bump=.5)
        self.box((0, 0, (z0 + z1) / 2), (w - .1, d - .1, z1 - z0), mortar)
        rows = max(1, round((z1 - z0) / .28))
        h = (z1 - z0) / rows
        for side, length, depth in ((0, w, d), (1, d, w), (2, w, d), (3, d, w)):
            turn = side * math.pi / 2
            for row in range(rows):
                u = -length / 2
                while u < length / 2 - .01:
                    size = min(self.r.uniform(.32, .62), length / 2 - u)
                    if length / 2 - u - size < .18:
                        size = length / 2 - u
                    mid, z = u + size / 2, z0 + h * (row + .5)
                    u += size
                    if side == 0 and any(abs(mid - x) < (size + hw) / 2 and abs(z - hz) < (h + hh) / 2
                                         for x, hz, hw, hh in holes):
                        continue
                    c, s = math.cos(turn), math.sin(turn)
                    off = -depth / 2 + .03
                    loc = (mid * c - off * s, mid * s + off * c, z)
                    stone = self.mat("Stone", self.shade(color), bump=.8, scale=12)
                    self.box(loc, (size - .03, .13 + self.r.uniform(-.02, .02), h - .03),
                             stone, (0, 0, turn), bevel=.02)

    def timber_frame(self, w, d, z0, z1, beam):
        t = .16
        for side, length, depth in ((0, w, d), (1, d, w), (2, w, d), (3, d, w)):
            turn = side * math.pi / 2
            c, s = math.cos(turn), math.sin(turn)

            def at(u, z):
                off = -depth / 2
                return (u * c - off * s, u * s + off * c, z)

            half = length / 2
            for z in (z0 + t / 2, z1 - t / 2):
                self.rod(at(-half, z), at(half, z), t, beam, False)
            bays = max(2, round(length / 1.3))
            for i in range(bays + 1):
                u = -half + length * i / bays
                self.rod(at(u, z0), at(u, z1), t, beam, False)
            for a, b in ((-half, -half + length / bays), (half, half - length / bays)):
                self.rod(at(a, z0), at(b, z1), t * .7, beam, False)

    def gable_roof(self, w, d, z, rise, color, kind, gable_mat, beam):
        """Ridge runs along X. Covered with overlapping rows of tiles."""
        over_y, over_x = .42, .35
        half = d / 2
        for x in (-w / 2, w / 2):
            self.poly([(x, -half, z), (x, half, z), (x, 0, z + rise)], [(0, 1, 2)], gable_mat)
            self.rod((x * 1.002, -half, z), (x * 1.002, 0, z + rise), .14, beam, False)
            self.rod((x * 1.002, half, z), (x * 1.002, 0, z + rise), .14, beam, False)
            self.rod((x * 1.002, 0, z), (x * 1.002, 0, z + rise), .13, beam, False)
        slope = rise / half
        eave_y, eave_z = half + over_y, z - over_y * slope
        length = math.hypot(eave_y, z + rise - eave_z)
        angle = math.atan2(rise, half)
        wide = w + 2 * over_x
        under = self.mat("Underside", tuple(c * .45 for c in color))
        for side in (-1, 1):
            tilt = (-side * angle, 0, 0)
            mid = (0, side * eave_y / 2, (eave_z + z + rise) / 2)
            self.box(mid, (wide, length, .10), under, tilt)
            step, tile_w, thick = {"thatch": (.36, .16, .12), "shingle": (.30, .30, .05),
                                   "tile": (.26, .25, .055)}[kind]
            rows = int(length / step) + 1
            for row in range(rows):
                f = min(1.0, (row + .5) * step / length)
                y = side * eave_y * (1 - f)
                zz = eave_z + (z + rise - eave_z) * f + .09
                count = int(wide / tile_w)
                for i in range(count):
                    x = -wide / 2 + wide / count * (i + .5)
                    material = self.mat(kind, self.shade(color, .28), bump=.9, scale=25)
                    jitter = self.r.uniform(-.02, .02) * (3 if kind == "thatch" else 1)
                    self.box((x, y + jitter, zz),
                             (wide / count * .94, step * 1.3, thick * self.r.uniform(.8, 1.2)),
                             material, (-side * (angle - .07), 0, 0))
        ridge = self.mat("Ridge", tuple(c * .7 for c in color), bump=.5)
        self.rod((-wide / 2, 0, z + rise + .14), (wide / 2, 0, z + rise + .14), .24, ridge)

    def window(self, x, y, z, w, h, night, shutters=True, flowers=False):
        wood = self.mat("Frame", (.08, .038, .014), bump=.4)
        glass = self.mat("Glass", (.05, .11, .15), .15, glow=4.0 if night else 0.0)
        self.box((x, y, z), (w, .05, h), glass)
        for dx in (-w / 2, 0, w / 2):
            self.box((x + dx, y - .035, z), (.08 if dx else .035, .08, h + .08), wood)
        for dz in (-h / 2, 0, h / 2):
            self.box((x, y - .035, z + dz), (w + .08, .08, .08 if dz else .035), wood)
        self.box((x, y - .07, z - h / 2 - .06), (w + .22, .18, .07), wood)
        if shutters:
            paint = self.mat("Shutter", (.035, .10, .085), bump=.4)
            for s in (-1, 1):
                cx = x + s * (w * .75 + .08)
                self.box((cx, y - .04, z), (w / 2, .06, h), paint, bevel=.01)
                for dz in (-h * .3, h * .3):
                    self.box((cx, y - .08, z + dz), (w / 2, .03, .06), wood)
        if flowers:
            self.box((x, y - .17, z - h / 2 - .19), (w, .18, .18), wood, bevel=.02)
            leaf = self.mat("Leaf", (.035, .16, .025))
            petals = [self.mat("Petal", c) for c in ((.6, .02, .03), (.8, .45, .02), (.5, .5, .55))]
            for i in range(16):
                px = x + self.r.uniform(-w / 2, w / 2)
                pz = z - h / 2 - .08 + self.r.uniform(0, .06)
                self.ball((px, y - .18, pz), (.1, .1, .09), leaf)
                self.ball((px, y - .23, pz + .04), (.05,) * 3, self.r.choice(petals))

    def door(self, x, y, z, w, h, grand=False):
        wood = self.mat("Door", (.13, .055, .018), bump=.6, scale=20)
        frame = self.mat("Frame", (.08, .038, .014), bump=.4)
        iron = self.mat("Iron", (.06, .06, .065), .4, 1.0)
        planks = 6 if grand else 4
        for i in range(planks):
            self.box((x - w / 2 + w / planks * (i + .5), y, z + h / 2),
                     (w / planks - .012, .09, h), wood, bevel=.01)
        for dx in (-w / 2 - .07, w / 2 + .07):
            self.box((x + dx, y - .02, z + h / 2), (.14, .15, h), frame, bevel=.015)
        self.box((x, y - .02, z + h + .08), (w + .42, .18, .18), frame, bevel=.02)
        for dz in (h * .22, h * .75):
            self.box((x - w * .12, y - .06, z + dz), (w * .74, .025, .07), iron)
        self.ball((x + w * .3, y - .09, z + h * .48), (.09,) * 3, iron)

    def chimney(self, x, y, z0, z1):
        h = z1 - z0
        rows = int(h / .22)
        for row in range(rows):
            for dx in (-.15, .15):
                stone = self.mat("Stone", self.shade((.23, .20, .17)), bump=.8, scale=12)
                self.box((x + dx + (row % 2) * .02, y, z0 + h / rows * (row + .5)),
                         (.29, .55, h / rows - .02), stone, bevel=.02)
        self.box((x, y, z1 + .06), (.75, .68, .12), self.mat("Cap", (.12, .11, .10)), bevel=.02)

    def barrel(self, x, y):
        wood = self.mat("Barrel", (.16, .075, .022), bump=.6, scale=15)
        iron = self.mat("Iron", (.06, .06, .065), .4, 1.0)
        self.place("Barrel", self.shared("cyl", wood), (x, y, .42), (.62, .62, .84))
        for z in (.13, .42, .71):
            self.place("Hoop", self.shared("cyl", iron), (x, y, z), (.645, .645, .055))

    def woodpile(self, x, y):
        bark = self.mat("Log", (.085, .042, .018), bump=1, scale=20)
        for row, count in enumerate((4, 3, 2)):
            for i in range(count):
                cx = x + (i - (count - 1) / 2) * .22
                self.rod((cx, y - .4, .12 + row * .19), (cx, y + .4, .12 + row * .19), .21, bark)

    def fence(self, half_x, front, back, gate=1.1):
        wood = self.mat("Fence", (.15, .085, .035), bump=.6)
        sides = [((-half_x, front), (-gate, front)), ((gate, front), (half_x, front)),
                 ((half_x, front), (half_x, back)), ((half_x, back), (-half_x, back)),
                 ((-half_x, back), (-half_x, front))]
        for a, b in sides:
            a, b = Vector((*a, 0)), Vector((*b, 0))
            n = max(1, int((b - a).length / .9))
            for i in range(n + 1):
                p = a.lerp(b, i / n)
                self.box((p.x, p.y, .45), (.12, .12, .9), wood, bevel=.02)
            for z in (.35, .70):
                self.rod((a.x, a.y, z), (b.x, b.y, z), .07, wood)

    def lantern(self, x, y, z, night):
        iron = self.mat("Iron", (.06, .06, .065), .4, 1.0)
        light = self.mat("Lamp", (.9, .55, .15), glow=12.0 if night else .6)
        self.rod((x, y + .18, z + .2), (x, y - .05, z + .2), .035, iron)
        self.box((x, y - .05, z), (.14, .14, .2), light)
        for dz in (-.12, .12):
            self.box((x, y - .05, z + dz), (.2, .2, .04), iron)

    def yard(self):
        grass = self.mat("Grass", (.055, .12, .025), bump=.8, scale=3)
        path = self.mat("Path", (.22, .15, .085), bump=.7)
        self.box((0, 0, -.06), (12, 12, .1), grass, name="Ground")
        for i in range(11):
            stone = self.mat("Cobble", self.shade((.20, .18, .15)), bump=.8)
            self.ball((self.r.uniform(-.2, .2), -2.3 - i * .33, -.005),
                      (self.r.uniform(.5, .8), .34, .08), stone if i % 4 else path)
        blade = self.mat("Leaf", (.035, .16, .025))
        for _ in range(260):
            x, y = self.r.uniform(-5.8, 5.8), self.r.uniform(-5.8, 5.8)
            if abs(x) > 3.9 or y < -3.3 and abs(x) > 1:
                self.ball((x, y, .02), (.07, .07, self.r.uniform(.08, .2)), blade)


# ---------------------------------------------------------------- levels
def level_1(b, p):
    """Peasant hut: logs and thatch."""
    w, d, h = 4.2, 3.4, 2.3
    bark = b.mat("Log", (.085, .042, .018), bump=1, scale=20)
    fill = b.mat("Daub", (.17, .11, .055), bump=.8)
    b.box((0, 0, h / 2), (w - .2, d - .2, h), fill)
    for i in range(10):
        z = .13 + i * .23
        for y in (-d / 2 + .1, d / 2 - .1):
            b.rod((-w / 2 - .18, y, z), (w / 2 + .18, y, z), .25, bark)
        for x in (-w / 2 + .1, w / 2 - .1):
            b.rod((x, -d / 2 - .18, z + .11), (x, d / 2 + .18, z + .11), .25, bark)
    b.gable_roof(w, d, h + .05, 1.45, (.46, .31, .075), "thatch", bark, bark)
    front = -d / 2 - .05
    b.door(-.45, front, 0, .95, 1.9)
    b.window(1.15, front, 1.35, .55, .55, p.night, shutters=False)
    b.woodpile(2.75, .1)
    b.barrel(-2.55, -1.2)


def level_2(b, p):
    """Cottage: stone footing, timber frame, shingles and a chimney."""
    w, d, base, top = 5.4, 4.2, .65, 3.15
    beam = b.mat("Beam", (.07, .032, .012), bump=.6)
    plaster = b.mat("Plaster", (.66, .55, .37), bump=.35, scale=30)
    b.stone_wall(w + .2, d + .2, 0, base, (.26, .23, .19))
    b.box((0, 0, (base + top) / 2), (w - .06, d - .06, top - base), plaster)
    b.timber_frame(w, d, base, top, beam)
    b.gable_roof(w, d, top, 1.85, (.17, .085, .034), "shingle", plaster, beam)
    front = -d / 2 - .12
    b.door(0, front, .28, 1.05, 2.05)
    for i, z in enumerate((.09, .2)):
        b.box((0, front - .35 + i * .14, z), (1.7 - i * .2, .7 - i * .25, .13),
              b.mat("Step", (.22, .20, .17), bump=.7), bevel=.03)
    for x in (-1.72, 1.72):
        b.window(x, front, 1.85, .72, .85, p.night, flowers=True)
    b.chimney(1.7, .65, 3.2, 5.55)
    b.barrel(3.15, -1.55)
    b.woodpile(-3.15, .4)
    b.lantern(.8, front - .06, 1.95, p.night)
    b.fence(4.4, -3.9, 4.2)


def level_3(b, p):
    """Manor: stone ground floor, jettied upper floor, tiled roof."""
    w, d, low, top = 6.6, 4.6, 2.85, 5.45
    uw, ud = w + .4, d + .6
    beam = b.mat("Beam", (.07, .032, .012), bump=.6)
    plaster = b.mat("Plaster", (.72, .62, .43), bump=.35, scale=30)
    front = -d / 2 - .09
    holes = [(0, 1.2, 1.75, 2.6), (-2.15, 1.6, 1.0, 1.1), (2.15, 1.6, 1.0, 1.1)]
    b.stone_wall(w, d, 0, low, (.30, .28, .25), holes)
    for i in range(int(uw / .55) + 1):  # joists under the overhang
        x = -uw / 2 + .12 + i * (uw - .24) / int(uw / .55)
        b.box((x, -ud / 2 + .2, low - .02), (.14, .55, .18), beam, bevel=.015)
    b.box((0, 0, (low + top) / 2), (uw - .06, ud - .06, top - low), plaster)
    b.timber_frame(uw, ud, low, top, beam)
    color = ROOFS[p.roof]
    b.gable_roof(uw, ud, top, 2.5, color, "tile", plaster, beam)
    b.door(0, front, .05, 1.45, 2.3, grand=True)
    for x in (-2.15, 2.15):
        b.window(x, front, 1.6, .85, .95, p.night, shutters=False, flowers=True)
        b.lantern(x * .52, front - .06, 1.9, p.night)
    upper = -ud / 2 - .1
    for x in (-2.35, 0, 2.35):
        b.window(x, upper, 4.2, .72, 1.0, p.night, shutters=bool(x))
    # Dormers on the front slope
    for x in (-1.7, 1.7):
        y = -ud / 2 + .55
        b.box((x, y + .45, 6.3), (1.05, .9, .95), plaster)
        b.window(x, y - .03, 6.35, .55, .6, p.night, shutters=False)
        for s in (-1, 1):
            tile = b.mat("tile", color, bump=.9, scale=25)
            b.box((x + s * .33, y + .42, 7.01), (.82, 1.2, .09), tile, (0, s * .62, 0))
        b.poly([(x - .525, y, 6.775), (x + .525, y, 6.775), (x, y, 7.18)], [(0, 1, 2)], beam)
    for x in (-2.55, 2.55):
        b.chimney(x, .75, 5.6, 8.35)
    # Banners, well and yard goods
    cloth = b.mat("Banner", (.28, .012, .018), bump=.3, scale=60)
    gold = b.mat("Gold", (.75, .50, .11), .3, 1.0)
    for x in (-1.17, 1.17):
        b.rod((x - .28, upper - .12, 4.85), (x + .28, upper - .12, 4.85), .05, gold)
        b.poly([(x - .23, upper - .12, 4.83), (x + .23, upper - .12, 4.83),
                (x + .23, upper - .12, 3.65), (x, upper - .12, 3.88),
                (x - .23, upper - .12, 3.65)], [(0, 1, 2, 3, 4)], cloth)
        b.ball((x, upper - .14, 4.4), (.2, .04, .2), gold)
    stone = b.mat("Stone", (.26, .23, .19), bump=.8, scale=12)
    for i in range(12):  # well
        a = math.tau * i / 12
        b.box((4.55 + .55 * math.cos(a), -2.9 + .55 * math.sin(a), .36), (.2, .3, .72),
              stone, (0, 0, a), bevel=.03)
    for x in (3.9, 5.2):
        b.box((x, -2.9, 1.0), (.1, .1, 2.0), beam)
    for s in (-1, 1):
        b.box((4.55, -2.9 + s * .3, 2.08), (1.6, .72, .07),
              b.mat("tile", color, bump=.9, scale=25), (-s * .55, 0, 0))
    b.rod((3.9, -2.9, 1.55), (5.2, -2.9, 1.55), .12, beam)
    b.barrel(-3.75, -1.9)
    b.barrel(-4.35, -1.5)
    b.woodpile(-4.2, .8)
    b.fence(5.6, -4.6, 4.8, gate=1.3)


LEVELS = {"1": level_1, "2": level_2, "3": level_3}


# ---------------------------------------------------------------- scene
PREFIXES = ("MedievalHouse", "MedievalSawmill", "MedievalStonecutter",
            "MedievalFarm", "MedievalResource", "MedievalCharacter")


def clear_houses():
    """Remove everything any medieval_*.py generator has built."""
    for col in [c for c in bpy.data.collections if c.name.startswith(PREFIXES)]:
        for obj in list(col.objects):
            data = obj.data
            bpy.data.objects.remove(obj, do_unlink=True)
            if data and not data.users:
                if isinstance(data, bpy.types.Mesh):
                    bpy.data.meshes.remove(data)
                elif isinstance(data, bpy.types.Camera):
                    bpy.data.cameras.remove(data)
                elif isinstance(data, bpy.types.Light):
                    bpy.data.lights.remove(data)
                elif isinstance(data, bpy.types.Curve):
                    bpy.data.curves.remove(data)
                elif isinstance(data, bpy.types.Armature):
                    bpy.data.armatures.remove(data)
        bpy.data.collections.remove(col)


def stage(b, night, distance, height):
    cam = bpy.data.objects.new("HouseCamera", bpy.data.cameras.new("HouseCamera"))
    cam.data.lens = 55
    cam.location = (-distance * .45, -distance, height)
    cam.rotation_euler = (Vector((0, 0, 2.6)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    b.col.objects.link(cam)
    bpy.context.scene.camera = cam
    sun = bpy.data.objects.new("HouseSun", bpy.data.lights.new("HouseSun", "SUN"))
    sun.data.energy = .25 if night else 3.5
    sun.data.color = (.45, .55, 1.0) if night else (1.0, .93, .82)
    sun.rotation_euler = (math.radians(48), 0, math.radians(-30))
    b.col.objects.link(sun)
    world = bpy.data.worlds.get("MH_Sky") or bpy.data.worlds.new("MH_Sky")
    world.use_nodes = True
    back = world.node_tree.nodes["Background"]
    back.inputs[0].default_value = (.01, .018, .05, 1) if night else (.35, .52, .78, 1)
    back.inputs[1].default_value = .8
    bpy.context.scene.world = world


def build(p, show_all=False):
    clear_houses()
    levels = ["1", "2", "3"] if show_all else [p.level]
    for i, level in enumerate(levels):
        b = Builder(f"{COLLECTION}_Level{level}", (i - 1) * 12.5 if show_all else 0, p.seed)
        b.yard()
        LEVELS[level](b, p)
        if i == 0:
            stage(b, p.night, *((44, 17) if show_all else (19, 7.5)))


# ---------------------------------------------------------------- UI
class MH_Props(bpy.types.PropertyGroup):
    level: EnumProperty(name="Level", items=[
        ("1", "1 - Peasant hut", ""), ("2", "2 - Cottage", ""), ("3", "3 - Manor", "")])
    roof: EnumProperty(name="Manor roof", items=[(k, k.title(), "") for k in ROOFS])
    night: BoolProperty(name="Night (lit windows)")
    seed: IntProperty(name="Variation", default=1, min=0)


class MH_OT_build(bpy.types.Operator):
    bl_idname = "mh.build"
    bl_label = "Build house"
    bl_options = {"REGISTER", "UNDO"}

    def execute(self, context):
        build(context.scene.mh_props)
        return {"FINISHED"}


class MH_OT_step(bpy.types.Operator):
    bl_idname = "mh.step"
    bl_label = "Change level"
    bl_options = {"REGISTER", "UNDO"}
    step: IntProperty(default=1)

    def execute(self, context):
        p = context.scene.mh_props
        p.level = str(min(3, max(1, int(p.level) + self.step)))
        build(p)
        return {"FINISHED"}


class MH_OT_all(bpy.types.Operator):
    bl_idname = "mh.show_all"
    bl_label = "Show all 3 levels"
    bl_options = {"REGISTER", "UNDO"}

    def execute(self, context):
        build(context.scene.mh_props, show_all=True)
        return {"FINISHED"}


class MH_PT_panel(bpy.types.Panel):
    bl_label = "Medieval House"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "House"

    def draw(self, context):
        p, layout = context.scene.mh_props, self.layout
        for name in ("level", "roof", "night", "seed"):
            layout.prop(p, name)
        layout.operator("mh.build", icon="HOME")
        row = layout.row(align=True)
        row.operator("mh.step", text="Upgrade", icon="TRIA_UP").step = 1
        row.operator("mh.step", text="Downgrade", icon="TRIA_DOWN").step = -1
        layout.operator("mh.show_all", icon="COMMUNITY")


CLASSES = (MH_Props, MH_OT_build, MH_OT_step, MH_OT_all, MH_PT_panel)


def register():
    for cls in CLASSES:
        bpy.utils.register_class(cls)
    bpy.types.Scene.mh_props = PointerProperty(type=MH_Props)


def unregister():
    del bpy.types.Scene.mh_props
    for cls in reversed(CLASSES):
        bpy.utils.unregister_class(cls)


if __name__ == "__main__":
    register()
    build(bpy.context.scene.mh_props)
