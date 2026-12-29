bl_info = {
    "name": "Medieval Character Creator",
    "blender": (3, 6, 0),
    "category": "Add Mesh",
    "location": "View3D > Sidebar > Medieval",
}

import math
import random
from types import SimpleNamespace
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler, Quaternion, noise
from bpy.props import BoolProperty, EnumProperty, FloatProperty, IntProperty, PointerProperty

COLLECTION = "MedievalCharacter"

SKIN_TONES = {"FAIR": (0.72, 0.45, 0.33), "OLIVE": (0.50, 0.29, 0.17),
              "TAN": (0.34, 0.18, 0.10), "DARK": (0.12, 0.055, 0.032)}
HAIR_COLORS = {"BLACK": (0.012, 0.008, 0.006), "BROWN": (0.09, 0.04, 0.015),
               "BLOND": (0.55, 0.36, 0.12), "RED": (0.30, 0.06, 0.012),
               "GREY": (0.32, 0.31, 0.29), "WHITE": (0.75, 0.73, 0.70)}
EYE_COLORS = {"BROWN": (0.09, 0.035, 0.012), "BLUE": (0.07, 0.18, 0.36),
              "GREEN": (0.07, 0.20, 0.08)}


# ---------------------------------------------------------------- helpers
GIRTH = 1.0  # limb and trunk thickness, set by the body type


def clear_characters():
    for col in [c for c in bpy.data.collections if c.name.startswith(COLLECTION)]:
        for obj in list(col.objects):
            data = obj.data
            bpy.data.objects.remove(obj, do_unlink=True)
            if isinstance(data, bpy.types.Mesh) and not data.users:
                bpy.data.meshes.remove(data)
            elif isinstance(data, bpy.types.Armature) and not data.users:
                bpy.data.armatures.remove(data)
        bpy.data.collections.remove(col)
    for action in list(bpy.data.actions):
        if action.name.startswith("MC_"):
            bpy.data.actions.remove(action)


def get_collection(name):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def mat(name, color, rough=0.6, metal=0.0, bump=0.0, scale=40):
    name = "MC_%s_%02x%02x%02x" % (name, *(int(c * 255) for c in color))
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    tree = m.node_tree
    tree.nodes.clear()
    out = tree.nodes.new("ShaderNodeOutputMaterial")
    bsdf = tree.nodes.new("ShaderNodeBsdfPrincipled")
    tree.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if bump:
        coord = tree.nodes.new("ShaderNodeTexCoord")
        tex = tree.nodes.new("ShaderNodeTexNoise")
        tex.inputs["Scale"].default_value = scale
        node = tree.nodes.new("ShaderNodeBump")
        node.inputs["Strength"].default_value = bump
        node.inputs["Distance"].default_value = 0.01
        tree.links.new(coord.outputs["Object"], tex.inputs["Vector"])
        tree.links.new(tex.outputs["Fac"], node.inputs["Height"])
        tree.links.new(node.outputs["Normal"], bsdf.inputs["Normal"])
    m.diffuse_color = (*color, 1)
    return m


def new_object(col, name, bm, material, smooth=True):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = smooth
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    return obj


def ellipsoid(col, name, loc, size, material, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    obj = new_object(col, name, bm, material)
    obj.location, obj.rotation_euler = loc, rot
    return obj


def rings(col, name, profile, material, segments=48, thickness=0.0):
    """Surface from horizontal ellipses: (z, radius_x, radius_y, center_y)."""
    bm = bmesh.new()
    loops = []
    for z, rx, ry, cy in profile:
        loops.append([bm.verts.new((rx * math.cos(a), cy + ry * math.sin(a), z))
                      for a in (math.tau * i / segments for i in range(segments))])
    for a, b in zip(loops, loops[1:]):
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = new_object(col, name, bm, material)
    if thickness:
        solid = obj.modifiers.new("Solidify", "SOLIDIFY")
        solid.thickness = thickness
        solid.offset = 0
    return obj


def tube(col, name, chains, material, voxel=0.008):
    """Organic mesh from chains of (point, radius), merged by voxel remesh."""
    bm = bmesh.new()

    def ball(p, r):
        m = Matrix.Translation(p)
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r, matrix=m)

    for chain in chains:
        for (p1, r1), (p2, r2) in zip(chain, chain[1:]):
            p1, p2 = Vector(p1), Vector(p2)
            steps = max(2, int((p2 - p1).length / (min(r1, r2) * 0.3)))
            for i in range(steps + 1):
                t = i / steps
                ball(p1.lerp(p2, t), r1 + (r2 - r1) * t)
    obj = new_object(col, name, bm, material)
    remesh = obj.modifiers.new("Remesh", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = voxel
    remesh.use_smooth_shade = True
    smooth = obj.modifiers.new("Smooth", "SMOOTH")
    smooth.factor = 0.6
    smooth.iterations = 6
    return obj


# ---------------------------------------------------------------- body
def chains(s, grow=0.0):
    """Body as sphere chains. grow inflates them, used to fit clothes."""
    def c(*pts):
        return [((x * s, y, z), r * GIRTH + grow) for x, y, z, r in pts]

    arm = c((.155, 0, 1.415, .062), (.215, 0, 1.38, .058), (.265, 0, 1.27, .047),
            (.315, .01, 1.14, .036), (.355, 0, 1.06, .042), (.425, -.01, .90, .025))
    leg = c((.085, 0, .93, .088), (.10, 0, .72, .070), (.11, -.005, .50, .048),
            (.118, .012, .37, .056), (.125, .01, .10, .033))
    foot = c((.125, .02, .055, .042), (.13, -.08, .04, .040), (.132, -.15, .03, .030))
    return arm, leg, foot


def torso(grow=0.0):
    out = []
    # two parallel columns give a flat, wide trunk instead of a round one
    for x in (-1, 1):
        out.append([((x * px, y, z), r * GIRTH + grow) for px, y, z, r in
                    ((.060, 0, .95, .100), (.040, 0, 1.08, .088),
                     (.070, 0, 1.28, .105), (.095, 0, 1.39, .075))])
    return out


def hand(s):
    wrist = ((.425 * s, -.01, .90), .025)
    out = [[wrist, ((.447 * s, -.01, .845), .030)]]
    for y, length in ((-.038, .070), (-.017, .082), (.004, .076), (.024, .060)):
        out.append([((.447 * s, y * .7, .85), .013), ((.466 * s, y, .805), .010),
                    (((.466 + length * .3) * s, y, .805 - length), .0075)])
    out.append([((.437 * s, -.025, .865), .016), ((.447 * s, -.062, .835), .011),
                ((.458 * s, -.070, .800), .009)])
    return out


def build_body(col, skin):
    parts = torso()
    parts.append([((0, .006, 1.40), .068), ((0, .006, 1.55), .055)])
    for s in (1, -1):  # trapezius: slope from neck to shoulder
        parts.append([((0, .012, 1.47), .058), ((.14 * s, .008, 1.42), .048)])
    for s in (1, -1):
        parts.extend(chains(s))
    tube(col, "Body", parts, skin, voxel=0.009)
    for s in (1, -1):
        tube(col, "Hand", hand(s), skin, voxel=0.004)


# ---------------------------------------------------------------- face
def bell(x, c, w):
    return math.exp(-((x - c) / w) ** 2)


def build_head(col, p, skin):
    """Sculpt one head mesh mathematically, so each face is different."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=6, radius=1)
    for v in bm.verts:
        x, y, z = v.co.copy()
        front = max(0.0, -y)
        width = .078 * p.face_width
        if z < 0:  # taper toward the chin
            width *= 1 - (1 - .68 * p.jaw) * (-z) ** 2
        pos = Vector((x * width, y * .096, z * .118))
        eyes = bell(x, .36, .17) + bell(x, -.36, .17)
        d = -.016 * eyes * bell(z, .06, .12)                    # eye sockets
        d += .006 * bell(z, .23, .09) * bell(x, 0, .6)          # brow ridge
        d += .006 * (bell(x, .55, .2) + bell(x, -.55, .2)) * bell(z, -.15, .15)
        d += p.nose * .030 * bell(x, 0, .11 + .05 * max(0, -z)) * (
            bell(z, -.22, .12) + .45 * bell(z, -.04, .18))      # nose
        d += .006 * bell(x, 0, .24) * (bell(z, -.43, .045) + bell(z, -.53, .045))
        d -= .004 * bell(x, 0, .28) * bell(z, -.48, .022)       # mouth line
        d += p.chin * .012 * bell(x, 0, .25) * bell(z, -.80, .14)
        if p.age == "OLD":
            for wz in (.40, .48, .56):                           # forehead
                d -= .0022 * bell(z, wz, .014) * bell(x, 0, .45)
            for side in (-1, 1):
                fold = side * (.14 + (-.22 - z) * .55)           # nose to mouth
                d -= .0032 * bell(x, fold, .035) * bell(z, -.37, .13)
                d -= .0022 * bell(x, side * .36, .16) * bell(z, -.07, .018)
                d -= .0050 * bell(x, side * .52, .20) * bell(z, -.42, .16)
        pos.y -= d * front ** 0.7
        v.co = pos + Vector((0, -.005, 1.645))
    bm.normal_update()
    head = new_object(col, "Head", bm, skin)

    def surface(x, z):
        hit, loc, _, _ = head.ray_cast((x, -.5, z), (0, 1, 0))
        return loc.y if hit else -.09

    white = mat("EyeWhite", (.75, .72, .68), .25)
    iris = mat("Iris", EYE_COLORS[p.eye_color], .15)
    hair = mat("Hair", HAIR_COLORS[p.hair_color], .55, bump=1.0, scale=300)
    lips = mat("Lips", tuple(c * k for c, k in zip(SKIN_TONES[p.skin], (.75, .42, .45))), .45)
    lid = .0065
    for s in (1, -1):
        x, z = .029 * p.face_width * s, 1.652
        y = surface(x, z)
        ellipsoid(col, "Eye", (x, y + .006, z), (.012, .010, lid), white)
        ellipsoid(col, "Iris", (x, y - .0038, z), (.0052, .002, .0052), iris)
        ellipsoid(col, "Pupil", (x, y - .0056, z), (.0022, .001, .0022),
                  mat("Pupil", (0, 0, 0), .1))
        ellipsoid(col, "Lid", (x, y - .001, z + lid), (.014, .006, .0028), skin)
        tilt = {"ANGRY": -.38, "SAD": .38}.get(p.expression, -.12)
        ellipsoid(col, "Brow", (x * 1.05, surface(x, 1.671) - .001, 1.671),
                  (.018, .003, .0028), hair, (0, tilt * s, .2 * s))
        ellipsoid(col, "Ear", (.077 * p.face_width * s, .006, 1.645),
                  (.008, .018, .030), skin, (0, 0, -.25 * s))
    curve = {"SMILE": .007, "SAD": -.006, "ANGRY": -.003}.get(p.expression, 0)
    width = .027 if p.expression == "SMILE" else .022
    line = []
    for i in range(7):
        u = i / 3 - 1
        x, z = u * width, 1.589 + curve * (u * u - .35)
        line.append(((x, surface(x, z) + .0006, z), .0033 - .0018 * u * u))
    tube(col, "Mouth", [line], lips, voxel=.0012)

    # Hair and beard are shells cut from the head surface
    def shell(name, keep, grow):
        bm = bmesh.new()
        bm.from_mesh(head.data)
        center = Vector((0, -.005, 1.645))
        drop = [v for v in bm.verts if not keep(v.co - center)]
        bmesh.ops.delete(bm, geom=drop, context="VERTS")
        bm.normal_update()
        for v in bm.verts:
            v.co += v.normal * (grow + .003 * noise.noise(v.co * 90))
        new_object(col, name, bm, hair)

    if p.hair_style != "BALD":
        shell("Hair", lambda c: c.z > .078 or (c.y > -.035 and c.z > .02)
              or (c.y > .025 and c.z > -.055), .008)
    if p.hair_style in {"LONG", "MEDIUM"}:
        locks = [(1.67, .082 * p.face_width, .095, .012), (1.56, .090, .075, .035),
                 (1.45, .095, .035, .082)]
        rings(col, "LongHair", locks[:3 if p.hair_style == "LONG" else 2], hair)
    if p.hair_style == "PONYTAIL":
        tube(col, "Ponytail", [[((0, .085, 1.68), .022), ((0, .14, 1.63), .030),
                                ((0, .135, 1.50), .008)]], hair, voxel=.004)
    if p.hair_style == "BUN":
        ellipsoid(col, "Bun", (0, .098, 1.665), (.045, .038, .042), hair)
    if p.beard != "NONE":
        top = -.035 if p.beard == "SHORT" else -.040
        shell("Beard", lambda c: c.y < -.015 and c.z < top and not
              (abs(c.x) < .026 and -.068 < c.z < -.048), .006)
    if p.beard == "LONG":
        tube(col, "LongBeard", [[((0, -.072, 1.555), .030), ((0, -.095, 1.50), .024),
                                 ((0, -.105, 1.44), .008)]], hair, voxel=.004)


# ---------------------------------------------------------------- clothes
def garment(col, name, material, grow, sleeves=False, legs=False, to_knee=False):
    parts = []
    if not legs:
        parts += torso(grow)
    for s in (1, -1):
        arm, leg, _ = chains(s, grow)
        if sleeves:
            parts.append(arm)
        if legs:
            parts.append(leg[:3] if to_knee else leg)
    if legs:
        parts.append([((-.07, 0, .94), .10 + grow), ((.07, 0, .94), .10 + grow)])
    tube(col, name, parts, material)


def skirt(col, name, material, top, bottom, flare, grow=0.0):
    mid = (top + bottom) / 2
    rings(col, name, [(top, .172 + grow, .112 + grow, 0),
                      (top - .09, .205 + grow, .130 + grow, 0),
                      (mid, .208 + grow, .134 + grow, 0),
                      (bottom, .206 + flare + grow, .125 + flare + grow, 0)],
          material, thickness=.007)


def belt(col, z, rx, ry):
    leather = mat("Belt", (.045, .022, .008), .5, bump=.4)
    rings(col, "Belt", [(z - .022, rx, ry, 0), (z + .022, rx, ry, 0)],
          leather, thickness=.008)
    ellipsoid(col, "Buckle", (0, -ry - .006, z), (.022, .006, .020),
              mat("Brass", (.6, .4, .12), .3, 1.0))


def build_clothes(col, p):
    colors = {"RED": (.22, .018, .012), "GREEN": (.025, .085, .025),
              "BLUE": (.015, .040, .13), "BROWN": (.10, .050, .020),
              "LINEN": (.46, .38, .25)}
    cloth = mat("Shirt", colors[p.shirt_color], .9, bump=.6, scale=250)
    dark = mat("Pants", (.045, .030, .020), .9, bump=.6, scale=250)
    leather = mat("Boots", (.055, .026, .010), .55, bump=.4, scale=80)

    garment(col, "Pants", dark, .012, legs=True, to_knee=p.pants == "BREECHES")
    if p.shirt != "NONE":
        garment(col, "Shirt", cloth, .015, sleeves=True)
        bottom, flare = {"TUNIC": (.66, .03), "SHORT": (.88, .03),
                         "DRESS": (.12, .13)}[p.shirt]
        skirt(col, "Hem", cloth, 1.02, bottom, flare, .006)
        if p.armor == "NONE":
            belt(col, 1.00, .186, .128)
    if p.gloves and p.armor != "FULL_PLATE":
        for s in (1, -1):
            parts = [[(pt, r + .0035) for pt, r in c] for c in hand(s)]
            tube(col, "Glove", parts, leather, voxel=.0035)
    if p.apron:
        hide = mat("Apron", (.13, .070, .028), .7, bump=.6, scale=120)
        panel(col, "Apron", [(1.02, .15, .150), (.91, .17, .176), (.55, .19, .200)],
              (1.25, 1.75), hide)
    if p.cloak != "NONE":
        wool = mat("Cloak", colors[p.cloak], .95, bump=.6, scale=200)
        panel(col, "Cloak", [(1.475, .17, .085), (1.40, .27, .150), (1.10, .29, .185),
                             (.75, .33, .230), (.35, .37, .290)], (.17, .83), wool, .045)
        for x in (-.09, .09):
            ellipsoid(col, "Clasp", (x, -.105, 1.44), (.019, .010, .019),
                      mat("Brass", (.6, .4, .12), .3, 1.0))
    if p.armor not in {"PLATE", "FULL_PLATE"}:
        ellipsoid(col, "Pouch", (.115, -.158, .945), (.040, .026, .048), leather)
    for s in (1, -1):
        _, leg, foot = chains(s, .014)
        start = 2 if p.pants == "HOSE" else 3
        tube(col, "Boot", [leg[start:], [leg[-1], foot[0]], foot], leather, .006)


def build_hat(col, p):
    felt = mat("Hat", (.10, .025, .015), .95, bump=.5, scale=200)
    if p.hat == "CAP":
        rings(col, "Cap", [(1.715, .092, .108, 0), (1.75, .100, .115, .01),
                           (1.79, .075, .085, .02), (1.805, .002, .002, .025)], felt)
    elif p.hat == "STRAW":
        straw = mat("Straw", (.55, .36, .09), .8, bump=1.0, scale=150)
        rings(col, "StrawHat", [(1.705, .20, .21, 0), (1.72, .096, .11, 0),
                                (1.79, .080, .092, 0), (1.80, .002, .002, 0)],
              straw, thickness=.008)
    elif p.hat == "CROWN":
        gold = mat("Gold", (.75, .50, .11), .25, 1.0)
        rings(col, "Crown", [(1.722, .091, .109, .004), (1.758, .095, .113, .004)],
              gold, thickness=.006)
        for i in range(8):
            a = math.tau * i / 8
            x, y = .094 * math.cos(a), .004 + .112 * math.sin(a)
            ellipsoid(col, "CrownPoint", (x, y, 1.774), (.010, .010, .024), gold)
            ellipsoid(col, "CrownGem", (x * 1.05, y * 1.05, 1.740), (.007,) * 3,
                      mat("Gem", (.35, .008, .02), .1))
    elif p.hat in {"HOOD", "COIF"}:
        if p.hat == "HOOD" and p.cloak != "NONE":
            felt = bpy.data.objects[[o.name for o in col.objects
                                     if o.name.startswith("Cloak")][0]].data.materials[0]
        if p.hat == "COIF":
            felt = mat("Coif", (.50, .43, .30), .9, bump=.5, scale=250)
        hood = rings(col, "Hood", [(1.43, .20, .14, .01), (1.52, .098, .11, .015),
                                   (1.65, .105, .125, .012), (1.75, .095, .115, .01),
                                   (1.795, .045, .06, .02), (1.805, .002, .002, .02)],
                     felt, segments=96, thickness=.006)
        bm = bmesh.new()                       # cut the face opening
        bm.from_mesh(hood.data)
        drop = [v for v in bm.verts if v.co.y < -.035
                and ((v.co.x / .085) ** 2 + ((v.co.z - 1.64) / .115) ** 2) < 1]
        bmesh.ops.delete(bm, geom=drop, context="VERTS")
        bm.to_mesh(hood.data)
        bm.free()


def panel(col, name, rows, span, material, folds=0.0, segments=40):
    """Open curved sheet. rows are (z, radius_x, radius_y); span is in half turns."""
    bm = bmesh.new()
    grid = []
    for z, rx, ry in rows:
        line = []
        for i in range(segments + 1):
            a = math.pi * (span[0] + (span[1] - span[0]) * i / segments)
            k = 1 + folds * math.sin(i * 1.4) * (1.47 - z)
            line.append(bm.verts.new((rx * k * math.cos(a), ry * k * math.sin(a), z)))
        grid.append(line)
    for a, b in zip(grid, grid[1:]):
        for i in range(segments):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    obj = new_object(col, name, bm, material)
    solid = obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness, solid.offset = .008, 0
    return obj


# ---------------------------------------------------------------- armor
def build_armor(col, p):
    if p.armor == "NONE":
        return
    steel = metal(p)
    if p.armor in {"STUDDED", "SCALE", "LAMELLAR", "BRIGANDINE", "SURCOAT"}:
        build_more_armor(col, p)
        return
    if p.armor in {"GAMBESON", "LEATHER"}:
        color = (.38, .27, .13) if p.armor == "GAMBESON" else (.075, .030, .010)
        body = mat(p.armor, color, .75, bump=.6, scale=90)
        garment(col, "Armor", body, .028, sleeves=p.armor == "GAMBESON")
        skirt(col, "ArmorSkirt", body, 1.01, .74, .03, .02)
        if p.armor == "LEATHER":
            for s in (1, -1):
                ellipsoid(col, "Pauldron", (.205 * s, 0, 1.43), (.090, .095, .050),
                          body, (0, .45 * s, 0))
            for z in (1.12, 1.20, 1.28, 1.36):
                for x in (-.06, .06):
                    ellipsoid(col, "Stud", (x, -.150, z), (.009, .009, .009), steel)
        return
    chain = mat("Chainmail", (.22, .23, .24), .45, 1.0, bump=1.0, scale=220)
    garment(col, "Mail", chain, .025, sleeves=True)
    skirt(col, "MailSkirt", chain, 1.01, .68, .025, .018)
    if p.armor in {"PLATE", "FULL_PLATE"}:
        rings(col, "Breastplate", [(1.04, .150, .122, 0), (1.15, .165, .135, -.004),
                                   (1.30, .195, .150, -.008), (1.40, .170, .120, 0),
                                   (1.45, .075, .070, 0)], steel, thickness=.008)
        skirt(col, "Fauld", steel, 1.04, .90, .025, .022)
        for s in (1, -1):
            arm, leg, foot = chains(s, .030)
            ellipsoid(col, "Pauldron", (.215 * s, 0, 1.42), (.105, .115, .085),
                      steel, (0, .5 * s, 0))
            tube(col, "Vambrace", [[arm[3], arm[4], arm[5]]], steel, .006)
            tube(col, "Greave", [leg[2:]], steel, .006)
            tube(col, "Cuisse", [leg[1:3]], steel, .006)
            ellipsoid(col, "Sabaton", (.131 * s, -.11, .045), (.062, .11, .048), steel)
        if p.armor == "FULL_PLATE":
            full_plate_extras(col, p)


# ---------------------------------------------------------------- weapons
def prism(col, name, outline, depth, material, bevel=.002):
    """Extrude an (x, z) outline along Y."""
    bm = bmesh.new()
    verts = [bm.verts.new((x, -depth / 2, z)) for x, z in outline]
    face = bm.faces.new(verts)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    top = [v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=top, vec=(0, depth, 0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    obj = new_object(col, name, bm, material, smooth=False)
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width, mod.segments = bevel, 2
    return obj


def cylinder(col, name, z1, z2, radius, material):
    return rings(col, name, [(z1, .001, .001, 0), (z1, radius, radius, 0),
                             (z2, radius, radius, 0), (z2, .001, .001, 0)],
                 material, segments=24)


def build_weapon(col, p):
    if p.weapon == "NONE":
        return
    steel = mat("Blade", (.55, .56, .58), .22, 1.0)
    iron = mat("Iron", (.16, .16, .17), .45, 1.0, bump=.2)
    wood = mat("Wood", (.14, .065, .022), .6, bump=.5, scale=30)
    grip = mat("Grip", (.040, .018, .008), .65, bump=.6, scale=150)
    if p.age == "CHILD":  # practice weapons are all wood
        steel = iron = wood
    before = set(col.objects)
    build_tool(col, p.weapon, steel, iron, wood, grip)
    # Built around the origin: grip at z = 0, weapon pointing up
    if p.weapon in {"SWORD", "DAGGER"}:
        length, w = (.80, .027) if p.weapon == "SWORD" else (.24, .020)
        prism(col, "Blade", [(-w, .07), (w, .07), (w * .7, .07 + length * .85),
                             (0, .07 + length), (-w * .7, .07 + length * .85)],
              .007, steel)
        g = .11 if p.weapon == "SWORD" else .055
        prism(col, "Guard", [(-g, .05), (g, .05), (g, .072), (-g, .072)], .024, iron, .006)
        cylinder(col, "Grip", -.065, .05, .016, grip)
        ellipsoid(col, "Pommel", (0, 0, -.082), (.027, .020, .025), iron)
    elif p.weapon == "MACE":
        cylinder(col, "Haft", -.12, .46, .017, wood)
        ellipsoid(col, "MaceHead", (0, 0, .50), (.052, .052, .060), iron)
        for i in range(6):
            flange = prism(col, "Flange", [(.035, .45), (.092, .50), (.035, .55)],
                           .010, iron)
            flange.rotation_euler.z = math.tau * i / 6
    elif p.weapon == "AXE":
        cylinder(col, "Haft", -.14, .55, .018, wood)
        prism(col, "AxeHead", [(-.04, .45), (.04, .47), (.15, .39), (.17, .48),
                               (.15, .58), (.04, .52), (-.04, .53)], .022, iron, .007)
    elif p.weapon == "SPEAR":
        cylinder(col, "Haft", -.76, .98, .016, wood)
        prism(col, "SpearHead", [(-.012, .96), (.012, .96), (.042, 1.05), (0, 1.22),
                                 (-.042, 1.05)], .012, steel)
    elif p.weapon == "HAMMER":
        cylinder(col, "Haft", -.12, .34, .017, wood)
        prism(col, "HammerHead", [(-.09, .31), (.09, .31), (.09, .41), (-.09, .41)],
              .085, iron, .012)
    elif p.weapon == "STAFF":
        cylinder(col, "Haft", -.76, .66, .019, wood)
        ellipsoid(col, "Knob", (0, 0, .69), (.038, .038, .045), wood)
    elif p.weapon == "BOW":
        limb = [((0, .14 * (i / 6) ** 2, .62 * i / 6), .017 - .0015 * abs(i))
                for i in range(-6, 7)]
        tube(col, "BowLimb", [limb], wood, voxel=.004)
        cylinder(col, "BowString", -.62, .62, .002, mat("String", (.5, .45, .35), .8))
        col.objects[-1].location.y = .14
    # Move into the right hand; long items are held upright
    upright = p.weapon in UPRIGHT
    hold = (Matrix.Translation((-.462, -.04, .80))
            @ Matrix.Rotation(math.radians(tilt_of(p.weapon)), 4, "X")
            @ Matrix.Rotation(math.radians(-3 if upright else -8), 4, "Y"))
    for obj in set(col.objects) - before:
        local = Matrix.LocRotScale(obj.location, obj.rotation_euler, obj.scale)
        obj.matrix_world = hold @ local
        obj["bone"] = "weapon.R"
    if p.weapon == "BOW":
        before = set(col.objects)            # nocked arrow, shown only while shooting
        cylinder(col, "NockShaft", 0, .72, .005, wood)
        cone(col, "NockTip", (0, 0, .72), (0, 0, 1), .06, .014, iron)
        cylinder(col, "NockFletch", .02, .10, .013, mat("Feather", (.6, .58, .5), .9))
        for obj in set(col.objects) - before:
            z = obj.location.z
            obj.location = (0, .14 - z, 0)
            obj.rotation_euler = (math.pi / 2, 0, 0)
            local = Matrix.LocRotScale(obj.location, obj.rotation_euler, obj.scale)
            obj.matrix_world = hold @ local
            obj["bone"] = "nock"
        before = set(col.objects)
        cylinder(col, "Quiver", -.22, .24, .052, grip)
        for i in range(5):
            x, y = .026 * math.cos(i * 2.4), .026 * math.sin(i * 2.4)
            for name, z1, z2, r, m in (("Arrow", .2, .36, .004, wood),
                                       ("Fletch", .33, .39, .011,
                                        mat("Feather", (.6, .58, .5), .9))):
                cylinder(col, name, z1, z2, r, m)
                col.objects[-1].location = (x, y, 0)
        back = (Matrix.Translation((0, .205, 1.22))
                @ Matrix.Rotation(math.radians(30), 4, "Y"))
        for obj in set(col.objects) - before:
            obj.matrix_world = back @ Matrix.Translation(obj.location)
            obj["bone"] = "chest"


def build_shield(col, p):
    if p.shield == "NONE":
        return
    wood = mat("ShieldWood", (.14, .065, .022), .6, bump=.5, scale=30)
    paint = mat("ShieldPaint", (.25, .02, .015), .55, bump=.2)
    iron = mat("Iron", (.16, .16, .17), .45, 1.0, bump=.2)
    before = set(col.objects)
    if p.shield == "ROUND":
        outline = [(.24 * math.cos(math.tau * i / 40), .24 * math.sin(math.tau * i / 40))
                   for i in range(40)]
        face = wood
    elif p.shield == "BUCKLER":
        outline = [(.14 * math.cos(math.tau * i / 32), .14 * math.sin(math.tau * i / 32))
                   for i in range(32)]
        face = metal(p)
    elif p.shield == "TOWER":
        outline = [(-.21, .36), (0, .40), (.21, .36), (.20, -.45), (0, -.52), (-.20, -.45)]
        face = paint
    elif p.shield == "HEATER":
        outline = [(-.20, .24), (.20, .24), (.19, .02), (.12, -.19), (0, -.31), (-.12, -.19),
                   (-.19, .02)]
        face = paint
    else:
        outline = [(-.19, .25), (0, .29), (.19, .25), (.17, .02), (.09, -.22),
                   (0, -.40), (-.09, -.22), (-.17, .02)]
        face = paint
    prism(col, "ShieldRim", outline, .020, iron, .005)
    prism(col, "ShieldFace", [(x * .91, z * .91) for x, z in outline], .032, face, .004)
    ellipsoid(col, "ShieldBoss", (0, -.022, 0), (.062, .040, .062), iron)
    for obj in set(col.objects) - before:
        obj.location += Vector((.455, -.085, .98))
        obj["bone"] = "shield.L"


# ---------------------------------------------------------------- extra gear
FINISH = {"STEEL": ((.42, .43, .45), .28), "IRON": ((.16, .16, .17), .5),
          "BLACK": ((.025, .025, .03), .3), "GILDED": ((.75, .50, .11), .22),
          "BRONZE": ((.45, .22, .08), .32)}
TORSO_SHELL = ((1.02, .160, .132), (1.15, .166, .138), (1.30, .196, .153),
               (1.40, .180, .128), (1.46, .105, .090))


def metal(p):
    color, rough = FINISH[p.finish]
    return mat("Metal", color, rough, 1.0, bump=.08)


def cone(col, name, base, direction, length, radius, material):
    obj = rings(col, name, [(0, .001, .001, 0), (0, radius, radius, 0), (length, .0005, .0005, 0)],
                material, segments=10)
    obj.location = base
    obj.rotation_euler = Vector(direction).to_track_quat("Z", "Y").to_euler()
    return obj


def plates(col, name, material, rows, count, size, square=False):
    """Many studs, scales or lames around the trunk, joined into one mesh."""
    bm = bmesh.new()
    for i in range(rows):
        z = 1.04 + .39 * i / max(1, rows - 1)
        for (z1, x1, y1), (z2, x2, y2) in zip(TORSO_SHELL, TORSO_SHELL[1:]):
            if z1 <= z <= z2:
                break
        t = (z - z1) / (z2 - z1)
        rx, ry = x1 + (x2 - x1) * t, y1 + (y2 - y1) * t
        for k in range(count):
            a = math.tau * (k + .5 * (i % 2)) / count
            m = (Matrix.Translation((rx * math.cos(a), ry * math.sin(a), z))
                 @ Matrix.Rotation(a, 4, "Z") @ Matrix.Diagonal((*size, 1)))
            if square:
                bmesh.ops.create_cube(bm, size=2, matrix=m)
            else:
                bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1, matrix=m)
    new_object(col, name, bm, material, smooth=not square)


def pauldrons(col, material, size=1.0):
    for s in (1, -1):
        ellipsoid(col, "Pauldron", (.212 * s, 0, 1.425), (.095 * size, .103 * size, .062 * size),
                  material, (0, .48 * s, 0))


def build_more_armor(col, p):
    """Armour types beyond the original five."""
    steel = metal(p)
    leather = mat("LeatherArmor", (.085, .034, .011), .7, bump=.6, scale=90)
    cloth = {"RED": (.22, .018, .012), "GREEN": (.025, .085, .025), "BLUE": (.015, .040, .13),
             "BROWN": (.10, .050, .020), "LINEN": (.46, .38, .25)}[p.shirt_color]
    color = mat("Tabard", cloth, .9, bump=.6, scale=200)
    if p.armor in {"STUDDED", "SCALE", "LAMELLAR", "BRIGANDINE"}:
        body = color if p.armor == "BRIGANDINE" else leather
        garment(col, "Armor", body, .028, sleeves=p.armor == "BRIGANDINE")
        skirt(col, "ArmorSkirt", body, 1.01, .74, .03, .02)
        if p.armor == "STUDDED":
            plates(col, "Studs", steel, 6, 22, (.008, .009, .009))
            pauldrons(col, leather)
        elif p.armor == "SCALE":
            plates(col, "Scales", steel, 13, 34, (.008, .020, .026))
            pauldrons(col, steel, .9)
        elif p.armor == "LAMELLAR":
            plates(col, "Lames", steel, 7, 40, (.006, .010, .034), square=True)
            pauldrons(col, leather, 1.05)
        else:
            plates(col, "Rivets", steel, 7, 24, (.006, .007, .007))
            pauldrons(col, steel, .85)
        belt(col, 1.00, .190, .150)
    elif p.armor == "SURCOAT":
        chain = mat("Chainmail", (.22, .23, .24), .45, 1.0, bump=1.0, scale=220)
        garment(col, "Mail", chain, .025, sleeves=True)
        skirt(col, "MailSkirt", chain, 1.01, .68, .025, .018)
        for span in ((1.3, 1.7), (.3, .7)):
            panel(col, "Tabard", [(1.40, .19, .150), (1.28, .205, .170), (1.02, .20, .172),
                                  (.80, .23, .205), (.58, .25, .225)], span, color)
        gold = mat("Gold", (.75, .50, .11), .25, 1.0)
        for size in ((.014, .006, .070), (.052, .006, .014)):
            ellipsoid(col, "Emblem", (0, -.172, 1.27), size, gold)
        belt(col, 1.00, .208, .182)


def full_plate_extras(col, p):
    steel = metal(p)
    rings(col, "Gorget", [(1.425, .125, .100, 0), (1.47, .082, .078, 0),
                          (1.515, .068, .070, .004)], steel, thickness=.007)
    for s in (1, -1):
        for k in range(3):
            ellipsoid(col, "Pauldron", (.235 * s + .012 * s * k, 0, 1.385 - .042 * k),
                      (.075, .098, .030), steel, (0, .62 * s, 0))
        _, leg, _ = chains(s, .03)
        ellipsoid(col, "Greave", (leg[2][0][0], -.055, leg[2][0][2]), (.048, .035, .055), steel)
        tube(col, "Glove", [[(pt, r + .006) for pt, r in c] for c in hand(s)], steel, voxel=.0035)


def dome(col, material, low=1.69):
    rings(col, "Helm", [(low, .106, .123, 0), (1.75, .099, .116, 0), (1.80, .066, .079, 0),
                        (1.838, .002, .002, 0)], material, thickness=.006)


def build_helmet(col, p):
    steel = metal(p)
    gold = mat("Gold", (.75, .50, .11), .25, 1.0)
    kind = p.helmet
    if kind in {"NASAL", "PLUMED"}:
        dome(col, steel)
        ellipsoid(col, "Helm", (0, -.119, 1.672), (.009, .005, .047), steel)
        if kind == "PLUMED":
            red = mat("Plume", (.45, .012, .008), .9, bump=1.0, scale=200)
            tube(col, "Helm", [[((0, 0, 1.84), .012), ((0, .05, 1.93), .034),
                                ((0, .15, 1.88), .030), ((0, .22, 1.74), .006)]], red, .005)
    elif kind == "KETTLE":
        dome(col, steel, 1.712)
        rings(col, "Helm", [(1.700, .175, .190, 0), (1.722, .104, .121, 0)], steel, thickness=.008)
    elif kind == "BASCINET":
        rings(col, "Helm", [(1.700, .108, .125, .004), (1.77, .092, .108, .012),
                            (1.83, .050, .060, .020), (1.875, .002, .002, .028)], steel,
              thickness=.007)
        rings(col, "Hood", [(1.44, .165, .130, 0), (1.52, .100, .112, .01),
                            (1.56, .094, .108, .016)],
              mat("Chainmail", (.22, .23, .24), .45, 1.0, bump=1.0, scale=220), thickness=.007)
        for s in (1, -1):
            ellipsoid(col, "Helm", (.094 * s, .004, 1.655), (.014, .070, .078), steel)
    elif kind == "GREAT":
        rings(col, "Helm", [(1.548, .104, .122, 0), (1.60, .112, .130, 0), (1.74, .108, .126, 0),
                            (1.785, .085, .100, 0), (1.80, .002, .002, 0)], steel, thickness=.006)
        dark = mat("Slit", (.002, .002, .002), 1.0)
        for s in (1, -1):
            ellipsoid(col, "Helm", (.042 * s, -.126, 1.665), (.034, .006, .007), dark)
        ellipsoid(col, "Helm", (0, -.130, 1.655), (.010, .006, .095), gold)
    elif kind == "HORNED":
        dome(col, steel)
        rings(col, "Helm", [(1.69, .109, .126, 0), (1.715, .109, .126, 0)], gold, thickness=.006)
        horn = mat("Horn", (.55, .45, .28), .5, bump=.5)
        for s in (1, -1):
            tube(col, "Helm", [[((.095 * s, 0, 1.73), .027), ((.17 * s, 0, 1.76), .019),
                                ((.20 * s, -.01, 1.84), .004)]], horn, .004)


def build_tool(col, kind, steel, iron, wood, grip):
    """New weapons and tools, built upright with the grip at z = 0."""
    def haft(z1, z2, r=.017):
        cylinder(col, "Haft", z1, z2, r, wood)

    def head(outline, depth=.022, material=iron, forward=True):
        obj = prism(col, "Head", outline, depth, material, .004)
        if forward:                       # blade edge leads the swing
            obj.rotation_euler.z = -math.pi / 2

    def bar(points, material):
        tube(col, "Bar", [points], material, voxel=.004)

    def spikes(center, r, count=16):
        ellipsoid(col, "Ball", center, (r, r, r), iron)
        for i in range(count):
            z = 1 - 2 * (i + .5) / count
            a, q = i * 2.399, math.sqrt(1 - z * z)
            d = Vector((q * math.cos(a), q * math.sin(a), z))
            cone(col, "Spike", Vector(center) + d * r * .85, d, r * .8, r * .2, steel)

    def hilt(guard, low):
        prism(col, "Guard", [(-guard, .05), (guard, .05), (guard, .074), (-guard, .074)],
              .024, iron, .006)
        cylinder(col, "Grip", low, .05, .016, grip)
        ellipsoid(col, "Pommel", (0, 0, low - .018), (.028, .021, .026), iron)

    if kind == "GREATSWORD":
        head([(-.034, .07), (.034, .07), (.027, .98), (0, 1.14), (-.027, .98)], .008, steel, False)
        hilt(.17, -.21)
    elif kind == "FALCHION":
        head([(-.02, .07), (.02, .07), (.028, .52), (.066, .70), (.034, .80), (-.014, .72),
              (-.022, .45)], .008, steel)
        hilt(.08, -.065)
    elif kind == "BATTLEAXE":
        haft(-.25, .80, .019)
        for s in (1, -1):
            head([(s * .012, .60), (s * .13, .52), (s * .18, .66), (s * .13, .80), (s * .012, .72)])
    elif kind == "WOOD_AXE":
        haft(-.2, .56)
        head([(-.05, .45), (.04, .46), (.13, .40), (.145, .57), (.04, .54), (-.05, .53)], .03)
    elif kind == "WARHAMMER":
        haft(-.2, .72)
        head([(-.02, .60), (.11, .60), (.11, .70), (-.02, .70)], .06)
        cone(col, "Spike", (0, .02, .65), (0, 1, 0), .12, .025, steel)
        cone(col, "Spike", (0, 0, .71), (0, 0, 1), .11, .018, steel)
    elif kind == "MORNINGSTAR":
        haft(-.12, .44)
        spikes((0, 0, .49), .055)
    elif kind == "FLAIL":
        haft(-.12, .36)
        for i in range(6):
            ellipsoid(col, "Chain", (0, -.032 * i, .37 + .024 * i - .007 * i * i),
                      (.012, .020, .012), iron)
        spikes((0, -.21, .24), .048, 14)
    elif kind == "HALBERD":
        haft(-.78, 1.36, .018)
        head([(0, 1.12), (.17, 1.05), (.21, 1.22), (.16, 1.40), (0, 1.30)])
        head([(0, 1.18), (-.11, 1.24), (-.13, 1.12), (-.08, 1.19)])
        head([(-.022, 1.34), (.022, 1.34), (0, 1.64)], .012, steel, False)
    elif kind in ("PIKE", "JAVELIN"):
        low, top, r = (-.78, 1.95, .016) if kind == "PIKE" else (-.45, .62, .011)
        haft(low, top, r)
        head([(-.012, top - .02), (.012, top - .02), (.034, top + .07), (0, top + .23),
              (-.034, top + .07)], .01, steel, False)
    elif kind == "CROSSBOW":
        prism(col, "Stock", [(-.024, -.28), (.024, -.28), (.022, .38), (-.022, .38)], .05, wood)
        bar([((x, 0, .34 - .08 * (x / .28) ** 2), .016 - .03 * abs(x) * .3)
             for x in (-.28, -.18, -.08, 0, .08, .18, .28)], iron)
        for s in (1, -1):
            bar([((.28 * s, 0, .26), .0025), ((0, -.02, .10), .0025)], grip)
        cylinder(col, "Bolt", .08, .44, .005, wood)
        col.objects[-1].location.y = -.032
    elif kind == "PICKAXE":
        haft(-.2, .62)
        bar([((0, -.25, .49), .005), ((0, -.11, .575), .022), ((0, 0, .59), .028),
             ((0, .11, .575), .022), ((0, .25, .49), .005)], iron)
    elif kind == "SHOVEL":
        haft(-.2, .63)
        head([(-.08, .60), (.08, .60), (.072, .83), (0, .90), (-.072, .83)], .012, iron, False)
    elif kind == "HOE":
        haft(-.2, .82)
        head([(0, .755), (.14, .70), (.155, .78), (0, .815)], .09)
    elif kind == "SICKLE":
        cylinder(col, "Grip", -.07, .09, .016, grip)
        bar([((0, -.13 * (1 - math.cos(a)), .09 + .15 * math.sin(a)), .010 - .0018 * a)
             for a in (i * .42 for i in range(10))], steel)
    elif kind == "SCYTHE":
        haft(-.78, .76, .018)
        head([(0, .76), (.20, .775), (.42, .69), (.53, .55), (.39, .64), (.2, .70), (0, .69)],
             .006, steel)
        cylinder(col, "Peg", -.02, .02, .045, wood)
    elif kind == "SAW":
        head([(-.015, .05), (.06, .05), (.035, .62), (-.015, .62)], .004, steel)
        for i in range(18):
            cone(col, "Tooth", (0, -.055 + .0014 * i, .08 + .03 * i), (0, -1, .4), .018, .007, steel)
        cylinder(col, "Grip", -.07, .06, .018, grip)
    elif kind == "FISHING_ROD":
        bar([((0, 0, -.18), .015), ((0, 0, .5), .010), ((0, -.04, 1.05), .006),
             ((0, -.13, 1.48), .003)], wood)
        cylinder(col, "Line", 0, .001, .001, grip)
        bar([((0, -.13, 1.48), .002), ((0, -.55, .95), .002)], grip)
    elif kind == "TORCH":
        haft(-.15, .36, .018)
        cylinder(col, "Wrap", .30, .40, .028, grip)
        for i, (color, size) in enumerate((((1, .16, .01), .045), ((1, .50, .03), .030))):
            fire = mat("Flame", color, .5)
            node = next(n for n in fire.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            key = "Emission Color" if "Emission Color" in node.inputs else "Emission"
            node.inputs[key].default_value = (*color, 1)
            node.inputs["Emission Strength"].default_value = 6
            ellipsoid(col, "Flame", (0, -.012 * i, .45 + .03 * i), (size, size, size * 2), fire)
    elif kind == "LADLE":
        haft(-.08, .38, .009)
        ellipsoid(col, "Bowl", (0, -.02, .41), (.038, .038, .026), wood)
    elif kind == "MUG":
        cylinder(col, "Mug", -.02, .11, .042, wood)
        cylinder(col, "Foam", .11, .125, .038, mat("Foam", (.85, .80, .65), .9))
        for z in (.0, .085):
            cylinder(col, "Band", z, z + .012, .044, iron)


# ---------------------------------------------------------------- actions
UPRIGHT = {"SPEAR", "STAFF", "BOW", "PIKE", "HALBERD", "JAVELIN", "SCYTHE", "TORCH",
           "FISHING_ROD", "MUG"}
# second hand: how far along the weapon from the first one
TWO_HANDS = {"GREATSWORD": -.14, "BATTLEAXE": .30, "WARHAMMER": .28, "HALBERD": .42,
             "PIKE": .45, "SPEAR": .42, "WOOD_AXE": .28, "PICKAXE": .30, "SHOVEL": -.17,
             "HOE": -.17, "SCYTHE": -.30, "CROSSBOW": .20, "FISHING_ROD": .18}


def tilt_of(weapon):
    """Angle from vertical at which the weapon is built into the hand."""
    return 6 if weapon in UPRIGHT else 100 if weapon == "CROSSBOW" else 55


SHORT_NAMES = {"P": "pelvis", "S": "spine", "C": "chest", "N": "neck", "H": "head",
               "uR": "upper_arm.R", "fR": "forearm.R", "hR": "hand.R",
               "uL": "upper_arm.L", "fL": "forearm.L", "hL": "hand.L",
               "tR": "thigh.R", "sR": "shin.R", "xR": "foot.R",
               "tL": "thigh.L", "sL": "shin.L", "xL": "foot.L"}


def key(**k):
    return k


def mirrored(pose):
    """The same pose with left and right swapped."""
    out = {}
    for name, v in pose.items():
        other = name[:-1] + {"L": "R", "R": "L"}[name[-1]] if name[-1] in "LR" else name
        out[other] = (v[0], -v[1], -v[2]) if isinstance(v, tuple) else v
    return out


def cycle(a, b):
    """Two half-strides become a whole walk cycle."""
    return [(0, a), (.25, b), (.5, mirrored(a)), (.75, mirrored(b))]


def legs(thigh, shin, **more):
    return dict(tL=thigh, sL=shin, tR=thigh, sR=shin, **more)


GUARD = key(uR=-20, fR=-60, uL=-38, fL=-55, tL=-15, sL=12, tR=10, sR=8, S=6)
KNEEL = key(tL=-85, sL=95, tR=5, sR=100, S=22)
STAND = key()
# name: (group, frames at 24 fps, tool, loops, [(time 0..1, pose)])
CLIPS = {
    "IDLE": ("General", 72, None, True, [(0, STAND), (.5, key(S=2, H=-3, uR=-3, uL=-3))]),
    "WALK": ("General", 32, None, True, cycle(
        key(tL=-28, sL=6, tR=22, sR=18, uL=20, uR=-20, fR=-18, fL=-6, S=3),
        key(tL=-2, sL=6, tR=-12, sR=58, uL=0, uR=0, fR=-10, fL=-10, S=4))),
    "RUN": ("General", 20, None, True, cycle(
        key(tL=-55, sL=30, tR=32, sR=55, uL=45, uR=-50, fL=-75, fR=-85, S=16, H=-8),
        key(tL=-5, sL=25, tR=-30, sR=110, uL=5, uR=-5, fL=-85, fR=-85, S=18, H=-8, lift=.07))),
    "JUMP": ("General", 30, None, False, [
        (0, STAND), (.25, legs(-60, 90, S=28, uR=35, uL=35)),
        (.5, legs(-25, 45, uR=-140, uL=-140, lift=.38)), (.75, legs(-55, 80, S=22)), (1, STAND)]),
    "SIT": ("General", 72, None, True, [
        (0, legs(-90, 90, uR=-25, uL=-25, fR=-40, fL=-40)),
        (.5, legs(-90, 90, uR=-25, uL=-25, fR=-40, fL=-40, S=3, H=-4))]),
    "WAVE": ("Social", 40, "NONE", True, [
        (0, key(uL=(0, -100, 0), fL=(0, -60, 0))), (.5, key(uL=(0, -100, 0), fL=(0, -105, 0)))]),
    "TALK": ("Social", 72, None, True, [
        (0, key(uL=-20, fL=-50)), (.3, key(uL=-35, fL=-75, uR=-10, fR=-30, H=(5, 0, 8))),
        (.65, key(uL=-10, fL=-35, uR=-30, fR=-70, H=(-3, 0, -8)))]),
    "CHEER": ("Social", 30, None, True, [
        (0, legs(-20, 30, uR=-110, uL=-110, fR=-60, fL=-60)),
        (.5, key(uR=-165, uL=-165, fR=-10, fL=-10, H=-15, lift=.08))]),
    "BOW_GREET": ("Social", 56, "NONE", False, [
        (0, STAND), (.4, key(S=35, C=14, H=12, uR=(-35, 25, 0), fR=-60)),
        (.65, key(S=35, C=14, H=12, uR=(-35, 25, 0), fR=-60)), (1, STAND)]),
    "PRAY": ("Social", 72, "NONE", True, [
        (0, dict(KNEEL, S=6, H=25, uR=-28, fR=-105, clasp=True, grip=(-.015, -.25, -.14))),
        (.5, dict(KNEEL, S=10, H=30, uR=-30, fR=-108, clasp=True, grip=(-.015, -.25, -.15)))]),
    "DRINK": ("Social", 60, "MUG", True, [
        (0, key(uR=-15, fR=-70)),
        (.3, key(uR=-45, fR=-108, H=-18, w=-55, grip=(-.01, -.19, .09))),
        (.55, key(uR=-48, fR=-110, H=-24, w=-75, grip=(-.01, -.17, .11))),
        (.8, key(uR=-15, fR=-70))]),

    "GUARD": ("Combat", 48, None, True, [(0, GUARD), (.5, dict(GUARD, S=9, fR=-64, fL=-59))]),
    "SLASH": ("Combat", 30, None, False, [
        (0, GUARD), (.35, key(C=(0, 0, -42), uR=(-100, 35, 0), fR=-70, uL=-35, fL=-50, tL=-15, sL=12, w=-45)),
        (.55, key(C=(0, 0, 45), S=12, uR=(-75, -30, 0), fR=-12, hR=40, uL=10, tL=-38, sL=38, tR=18, w=88)),
        (1, GUARD)]),
    "OVERHEAD": ("Combat", 36, None, False, [
        (0, GUARD), (.4, key(S=-12, uR=-165, fR=-45, uL=-60, fL=-40, tL=-18, sL=10, w=-60)),
        (.56, key(S=30, uR=-62, fR=-8, hR=55, uL=-20, tL=-40, sL=45, tR=20, sR=10, w=118)),
        (.72, key(S=30, uR=-58, fR=-8, hR=55, uL=-20, tL=-40, sL=45, tR=20, sR=10, w=122)),
        (1, GUARD)]),
    "THRUST": ("Combat", 30, None, False, [
        (0, GUARD), (.35, key(C=(0, 0, -30), uR=35, fR=-95, uL=-40, fL=-50, tL=-10, sL=20, w=88)),
        (.55, key(C=(0, 0, 25), S=14, uR=-75, fR=-8, uL=-10, tL=-48, sL=42, tR=25, sR=5, w=90)),
        (1, GUARD)]),
    "BLOCK": ("Combat", 36, None, False, [
        (0, GUARD), (.25, key(S=-6, H=8, uL=-85, fL=-65, uR=-45, fR=-95, tL=-18, sL=25, sR=15, w=12)),
        (.75, key(S=-8, H=8, uL=-90, fL=-62, uR=-45, fR=-95, tL=-18, sL=28, sR=18, w=12)), (1, GUARD)]),
    "HIT": ("Combat", 24, None, False, [
        (0, GUARD), (.3, key(S=-20, C=(-8, 0, 15), H=-24, uR=(10, -30, 0), uL=(10, 30, 0),
                             tR=18, sR=25)), (1, GUARD)]),
    "DIE": ("Combat", 48, None, False, [
        (0, STAND), (.3, legs(-30, 70, S=14, H=20, w="free")),
        (.65, key(P=-86, uR=(-20, 45, 0), uL=(-20, -45, 0), tL=-8, sL=20, H=10, w=-90)),
        (.75, key(P=-80, uR=(-25, 45, 0), uL=(-25, -45, 0), tL=-12, sL=25, w=-90)),
        (.9, key(P=-89, uR=(0, 55, 0), uL=(0, -55, 0), tR=-6, sR=10, H=-4, w=-90)),
        (1, key(P=-89, uR=(0, 55, 0), uL=(0, -55, 0), tR=-6, sR=10, H=-4, w=-90))]),
    "THROW": ("Combat", 36, "JAVELIN", False, [
        (0, STAND), (.4, key(C=(0, 0, -45), uR=-160, fR=-55, uL=-80, tL=-30, sL=15, tR=15, w=85)),
        (.6, key(C=(0, 0, 35), S=20, uR=-75, fR=-5, uL=20, tL=-45, sL=45, tR=28, w=100)),
        (1, STAND)]),

    "SNEAK": ("Hunting", 48, None, True, cycle(
        key(tL=-70, sL=55, tR=-12, sR=58, S=32, H=-24, uR=-30, fR=-50, uL=-20, fL=-60),
        key(tL=-42, sL=62, tR=-40, sR=95, S=34, H=-26, uR=-30, fR=-52, uL=-20, fL=-60))),
    "SHOOT_BOW": ("Hunting", 66, "BOW", False, [
        (0, key(P=(0, 0, 40), H=(0, 0, -35), uR=(-20, 20, 0), fR=-30, w=0, yaw=0, pull=.10)),
        (.3, key(P=(0, 0, 80), H=(0, 0, -74), uR=(0, 66, 0), tL=8, w=0, yaw=0, pull=.14, arrow=0)),
        (.55, key(P=(0, 0, 80), H=(0, 0, -76), uR=(0, 66, 0), tL=8, w=0, yaw=0, pull=.55, arrow=0)),
        (.7, key(P=(0, 0, 80), H=(0, 0, -76), uR=(0, 66, 0), tL=8, w=0, yaw=0, pull=.55, arrow=0)),
        (.76, key(P=(0, 0, 80), H=(0, 0, -76), uR=(0, 67, 0), tL=8, w=8, yaw=0, pull=.62, arrow=3.5)),
        (1, key(P=(0, 0, 40), H=(0, 0, -35), uR=(-20, 20, 0), fR=-30, w=0, yaw=0, pull=.10))]),
    "SHOOT_CROSSBOW": ("Hunting", 72, "CROSSBOW", False, [
        (0, key(uR=-15, fR=-55, w=140)), (.25, key(uR=(-30, 15, 0), fR=-95, S=4, H=10, w=90)),
        (.5, key(uR=(-30, 15, 0), fR=-95, S=4, H=12, w=90)),
        (.56, key(uR=(-22, 15, 0), fR=-108, S=-6, H=6, w=82)),
        (.75, key(uR=-10, fR=-60, S=20, H=15, w=160)), (1, key(uR=-15, fR=-55, w=140))]),
    "SKIN": ("Hunting", 36, "DAGGER", True, [
        (0, dict(KNEEL, S=42, uR=-35, fR=-35, uL=-55, fL=-20, H=15)),
        (.5, dict(KNEEL, S=46, uR=-60, fR=-10, uL=-55, fL=-20, H=18))]),

    "CHOP": ("Jobs", 36, "WOOD_AXE", True, [
        (0, key(C=(0, 0, -48), uR=-75, fR=-65, tL=-22, sL=20, tR=12, sR=10, w=-25)),
        (.45, key(C=(0, 0, 38), S=16, uR=-58, fR=-15, tL=-25, sL=28, tR=12, sR=10, w=95)),
        (.6, key(C=(0, 0, 36), S=16, uR=-58, fR=-15, tL=-25, sL=28, tR=12, sR=10, w=95))]),
    "MINE": ("Jobs", 34, "PICKAXE", True, [
        (0, key(S=-8, uR=-145, fR=-45, tL=-20, sL=15, w=-45)),
        (.4, key(S=36, uR=-52, fR=-12, tL=-30, sL=40, sR=18, w=125)),
        (.58, key(S=34, uR=-52, fR=-16, tL=-30, sL=40, sR=18, w=120))]),
    "SMITH": ("Jobs", 24, "HAMMER", True, [
        (0, key(S=14, H=15, uR=-35, fR=-100, uL=-35, fL=-45, tL=-12, sL=10, w=5)),
        (.45, key(S=22, H=18, uR=-28, fR=-40, uL=-35, fL=-45, tL=-12, sL=10, w=100)),
        (.62, key(S=20, H=18, uR=-30, fR=-52, uL=-35, fL=-45, tL=-12, sL=10, w=80))]),
    "BUILD": ("Jobs", 22, "HAMMER", True, [
        (0, dict(KNEEL, uR=-50, fR=-85, uL=-50, fL=-35, H=15, w=30)),
        (.5, dict(KNEEL, S=30, uR=-35, fR=-30, uL=-50, fL=-35, H=20, w=115))]),
    "DIG": ("Jobs", 48, "SHOVEL", True, [
        (0, key(S=42, uR=-55, fR=-15, tL=-35, sL=55, tR=8, sR=35, w=142)),
        (.25, key(S=52, uR=-68, fR=-5, tL=-40, sL=62, tR=8, sR=38, w=146)),
        (.55, key(S=15, uR=-40, fR=-50, tL=-18, sL=20, w=100)),
        (.75, key(C=(0, 0, 42), S=8, uR=-70, fR=-40, w=72))]),
    "HOE": ("Jobs", 36, "HOE", True, [
        (0, key(S=15, uR=-85, fR=-40, tL=-20, sL=20, w=65)),
        (.45, key(S=50, uR=-66, fR=-6, tL=-35, sL=55, tR=8, sR=35, w=145)),
        (.7, key(S=45, uR=-50, fR=-28, tL=-32, sL=50, tR=8, sR=32, w=145))]),
    "HARVEST": ("Jobs", 36, "SICKLE", True, [
        (0, legs(-75, 105, S=62, H=-20, uR=(-48, -30, 0), fR=-10, uL=-70, fL=-15, w=125)),
        (.45, legs(-75, 105, S=62, C=(0, 0, 22), H=-20, uR=(-45, 18, 0), fR=-25, uL=-62, fL=-35,
                   w=122))]),
    "SCYTHE": ("Jobs", 40, "SCYTHE", True, [
        (0, key(C=(0, 0, -42), S=36, uR=-75, fR=-20, tL=-35, sL=55, tR=8, sR=35, w=155)),
        (.5, key(C=(0, 0, 42), S=38, uR=-80, fR=-18, tL=-35, sL=55, tR=8, sR=35, w=153))]),
    "SOW": ("Jobs", 34, "NONE", True, [
        (0, key(uL=-15, fL=-90, uR=-25, fR=-95, tL=-18, sL=8, tR=14, sR=12, C=(0, 0, 18))),
        (.5, key(uL=-15, fL=-90, uR=(-60, 55, 0), fR=-12, tL=-18, sL=8, tR=14, sR=12,
                 C=(0, 0, -30)))]),
    "SAW": ("Jobs", 24, "SAW", True, [
        (0, key(S=28, H=12, uR=15, fR=-105, uL=-55, fL=-35, tL=-28, sL=30, tR=12, w=105)),
        (.5, key(S=36, H=14, uR=-55, fR=-30, uL=-55, fL=-35, tL=-28, sL=30, tR=12, w=115))]),
    "FISH": ("Jobs", 96, "FISHING_ROD", True, [
        (0, key(uR=-30, fR=-60, w=55)), (.15, key(uR=-120, fR=-70, S=-8, w=-35)),
        (.27, key(uR=-55, fR=-25, S=12, w=78)), (.45, key(uR=-30, fR=-60, w=60)),
        (.72, key(uR=-32, fR=-62, w=62, H=8)), (.8, key(uR=-60, fR=-90, S=-10, w=22))]),
    "COOK": ("Jobs", 32, "LADLE", True, [
        (i / 4, key(S=18, H=16, uR=(-42 + 9 * c, 9 * s, 0), fR=-55, uL=-20, fL=-70, w=158))
        for i, (c, s) in enumerate(((1, 0), (0, 1), (-1, 0), (0, -1)))]),
    "CARRY": ("Jobs", 36, "NONE", True, cycle(
        key(tL=-24, sL=6, tR=18, sR=16, uR=-25, uL=-25, fR=-85, fL=-85, S=-5),
        key(tL=-2, sL=6, tR=-10, sR=50, uR=-25, uL=-25, fR=-85, fL=-85, S=-5))),
}


def angles_of(pose):
    """Every bone's (x, y, z) degrees for one key pose."""
    out = {}
    for short, name in SHORT_NAMES.items():
        relax = {"uR": -12, "uL": 12}.get(short, 0)    # arms hang close to the body
        v = pose.get(short, 0)
        out[name] = v if isinstance(v, tuple) else (v, relax, 0)
        if isinstance(v, tuple) and relax and v[1] == 0:
            out[name] = (v[0], relax, v[2])
    return out


def sample(keys, loop, t, weapon):
    """Ease between the two key poses around time t."""
    keys = list(keys)
    if loop:
        keys.append((1, keys[0][1]))
    for (ta, a), (tb, b) in zip(keys, keys[1:]):
        if ta <= t <= tb:
            break
    else:
        ta, a = tb, b = keys[-1]
    u = (t - ta) / (tb - ta) if tb > ta else 0
    u = u * u * (3 - 2 * u)

    def lerp(x, y):
        return x + (y - x) * u

    one, two = angles_of(a), angles_of(b)
    angles = {n: tuple(lerp(x, y) for x, y in zip(one[n], two[n])) for n in one}
    default = tilt_of(weapon) if weapon in UPRIGHT else None
    wa, wb = a.get("w", default), b.get("w", default)
    aim = lerp(wa, wb) if isinstance(wa, (int, float)) and isinstance(wb, (int, float)) else (
        wa if u < .5 else wb)
    extra = dict(aim=None if aim == "free" else aim, lift=lerp(a.get("lift", 0), b.get("lift", 0)),
                 pull=lerp(a.get("pull", .14), b.get("pull", .14)),
                 yaw=a.get("yaw"), clasp=a.get("clasp", False),
                 arrow=lerp(a.get("arrow", 0), b.get("arrow", 0)) if "arrow" in a else None)
    grips = [pose["grip"] for pose in (a, b) if "grip" in pose]
    if grips:
        first, last = a.get("grip", grips[0]), b.get("grip", grips[-1])
        extra["grip"] = (tuple(lerp(x, y) for x, y in zip(first, last)),
                         lerp(float("grip" in a), float("grip" in b)))
    return angles, extra


def reach(rig, side, target, delta, extend=1.18):
    """Two-bone IK: deltas that bring one hand (side ".L" or ".R") to a point.
    extend 1.18 aims the palm at the target, 1.0 aims the wrist."""
    up, low = rig.data.bones["upper_arm" + side], rig.data.bones["forearm" + side]
    u1, u2 = up.tail_local - up.head_local, low.tail_local - low.head_local
    l1, l2 = u1.length, u2.length * extend
    shoulder = rig.pose.bones["upper_arm" + side].head
    line = target - shoulder
    dist = min(l1 + l2 - .002, max(abs(l1 - l2) + .002, line.length))
    ahead = line.normalized()
    pole = Vector((.7 if side == ".L" else -.7, .25, -1))
    bend = (pole - ahead * pole.dot(ahead)).normalized()
    cos = max(-1.0, min(1.0, (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist)))
    elbow = shoulder + (ahead * cos + bend * math.sqrt(1 - cos * cos)) * l1
    wrist = shoulder + ahead * dist
    first = u1.normalized().rotation_difference(delta.inverted() @ (elbow - shoulder).normalized())
    second = u2.normalized().rotation_difference(
        (delta @ first).inverted() @ (wrist - elbow).normalized())
    return {"upper_arm" + side: first, "forearm" + side: second}


def set_bone(rig, name, delta):
    pb = rig.pose.bones[name]
    rest = pb.bone.matrix_local.to_quaternion()
    q = rest.inverted() @ delta @ rest
    if q.dot(pb.rotation_quaternion) < 0:       # keep interpolation on the short way
        q.negate()
    pb.rotation_quaternion = q


def pose_frame(rig, angles, extra, p):
    """Set one frame: body, weapon, second hand, then stand it on the ground."""
    d = {name: turn(a) for name, a in angles.items()}
    trunk = d["pelvis"] @ d["spine"] @ d["chest"]
    arm = trunk @ d["upper_arm.R"] @ d["forearm.R"] @ d["hand.R"]
    hold, aim = arm, extra["aim"]
    if aim is not None:
        yaw = extra["yaw"]
        if yaw is None:
            yaw = sum(angles[n][2] for n in ("pelvis", "spine", "chest"))
        hold = turn((0, 0, yaw)) @ turn((aim - tilt_of(p.weapon), 0, 0))
    for name, q in d.items():
        set_bone(rig, name, q)
    set_bone(rig, "weapon.R", arm.inverted() @ hold)
    set_bone(rig, "shield.L", (d["spine"] @ d["chest"] @ d["upper_arm.L"] @ d["forearm.L"]).inverted())
    pelvis, nock = rig.pose.bones["pelvis"], rig.pose.bones["nock"]
    pelvis.location = (0, 0, 0)
    nock.location, nock.scale = (0, 0, 0), (0, 0, 0)
    bpy.context.view_layer.update()

    size = rig.data.bones["head"].tail_local.z / 1.76
    flight = max(0.0, extra["arrow"]) if extra["arrow"] is not None else 0.0

    def second_hand():
        """Where the left hand belongs, or None."""
        grip = rig.pose.bones["weapon.R"].head.copy()
        if p.weapon == "BOW" and (extra["arrow"] is not None or aim == 0):
            return grip + Vector((0, extra["pull"], .03)) * size
        if extra["clasp"]:
            return rig.pose.bones["weapon.R"].head + Vector((.03, 0, 0)) * size
        if p.weapon in TWO_HANDS and p.shield == "NONE" and p.anim_two:
            t = math.radians(tilt_of(p.weapon))
            axis = Vector((0, -math.sin(t), math.cos(t)))
            return grip + hold @ axis * (TWO_HANDS[p.weapon] * size)
        return None

    def move_right(wrist):
        nonlocal arm, hold
        d.update(reach(rig, ".R", wrist, trunk, 1.0))
        arm = trunk @ d["upper_arm.R"] @ d["forearm.R"] @ d["hand.R"]
        if aim is None:
            hold = arm
        for name in ("upper_arm.R", "forearm.R"):
            set_bone(rig, name, d[name])
        set_bone(rig, "weapon.R", arm.inverted() @ hold)
        bpy.context.view_layer.update()

    if "grip" in extra:
        spot, weight = extra["grip"]
        start = rig.pose.bones["weapon.R"].head.copy()
        goal = rig.pose.bones["neck"].head + trunk @ (Vector(spot) * size)
        goal = start + (goal - start) * weight
        for _ in range(4):
            off = rig.pose.bones["weapon.R"].head - rig.pose.bones["hand.R"].head
            move_right(goal - off)

    target = second_hand()
    if target is not None:
        bones = rig.data.bones
        longest = sum((bones[n + ".L"].tail_local - bones[n + ".L"].head_local).length * k
                      for n, k in (("upper_arm", 1), ("forearm", 1.18))) - .015
        for _ in range(4):
            gap = target - rig.pose.bones["upper_arm.L"].head
            if gap.length <= longest:
                break
            wrist = rig.pose.bones["hand.R"].head - gap.normalized() * (gap.length - longest)
            move_right(wrist)
            target = second_hand()
        for name, q in reach(rig, ".L", target, trunk).items():
            set_bone(rig, name, q)
        set_bone(rig, "hand.L", Quaternion())
    if p.weapon == "BOW" and extra["arrow"] is not None and flight < 3:
        nock.scale = (1, 1, 1)               # the arrow leaves the string, then vanishes
        offset = Vector((0, extra["pull"] - .14 - flight * 2.0, 0)) * size
        rest = nock.bone.matrix_local.to_quaternion()
        nock.location = rest.inverted() @ (hold.inverted() @ offset)
    bpy.context.view_layer.update()

    # the lowest joint rests on the ground, so crouching and falling work by themselves
    lows = []
    for name, end, floor in (("foot.L", "tail", None), ("foot.R", "tail", None),
                             ("shin.L", "head", .065), ("shin.R", "head", .065),
                             ("pelvis", "head", .12), ("chest", "tail", .12), ("head", "tail", .08)):
        rest = rig.data.bones[name].tail_local if floor is None else None
        need = rest.z if floor is None else floor * size
        lows.append(need - getattr(rig.pose.bones[name], end).z)
    rest = pelvis.bone.matrix_local.to_quaternion()
    pelvis.location = rest.inverted() @ Vector((0, 0, max(lows) + extra["lift"] * size))
    bpy.context.view_layer.update()


def animate(rig, p, names):
    """Bake each clip to an action on its own NLA track (one GLB animation each)."""
    meshes = [m for o in rig.children for m in o.modifiers if m.type == "ARMATURE"]
    for m in meshes:
        m.show_viewport = False               # far faster while posing
    data = rig.animation_data_create()
    for clip in names:
        group, frames, tool, loop, keys = CLIPS[clip]
        two = group != "General" and group != "Social"
        p.anim_two = two
        export = clip.lower() + ("-loop" if loop else "")
        action = bpy.data.actions.new(f"MC_{rig.name}_{export}")
        data.action = action
        for f in sorted(set(range(1, frames + 1, 2)) | {frames + 1}):
            angles, extra = sample(keys, loop, (f - 1) / frames, p.weapon)
            pose_frame(rig, angles, extra, p)
            for pb in rig.pose.bones:
                pb.keyframe_insert("rotation_quaternion", frame=f)
            rig.pose.bones["pelvis"].keyframe_insert("location", frame=f)
            rig.pose.bones["nock"].keyframe_insert("location", frame=f)
            rig.pose.bones["nock"].keyframe_insert("scale", frame=f)
        data.action = None
        track = data.nla_tracks.new()
        track.name = export
        track.strips.new(export, 1, action)
        track.mute = True
    for m in meshes:
        m.show_viewport = True


def show_clip(rig, clip):
    group, frames, tool, loop, keys = CLIPS[clip]
    action = bpy.data.actions.get(f"MC_{rig.name}_{clip.lower()}{'-loop' if loop else ''}")
    if not action:
        return False
    rig.animation_data.action = action
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, frames
    scene.frame_set(1)
    return True


def rigs():
    return [o for col in bpy.data.collections if col.name.startswith(COLLECTION)
            for o in col.objects if o.type == "ARMATURE"]


def change_clip(self, context):
    for rig in rigs():
        if self.action in CLIPS and rig.animation_data:
            show_clip(rig, self.action)


# ---------------------------------------------------------------- age and sex
def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def reshape(v, p):
    x, y, z = v
    if p.sex == "FEMALE":
        k = .5 if p.age == "CHILD" else 1.0
        if p.age != "CHILD" and y < 0:  # gentle chest shape under clothing
            y -= .022 * bell(z, 1.27, .065) * bell(abs(x), .07, .055)
        shift = (-.026 * bell(z, 1.42, .11) - .022 * bell(z, 1.12, .09)
                 + .020 * bell(z, .91, .10))
        x += math.copysign(k * shift * smooth(0, .12, abs(x)), x)
    wide, belly = {"SLIM": (-.014, 0), "AVERAGE": (0, 0), "STRONG": (.024, 0),
                   "HEAVY": (.042, .065)}[p.body]
    x += math.copysign(wide * bell(z, 1.28 if p.body == "STRONG" else 1.14, .22)
                       * smooth(0, .12, abs(x)), x)
    if y < 0:
        y -= belly * bell(z, 1.08, .13) * bell(x, 0, .17)
    if p.age == "OLD":  # stooped upper back
        y -= .085 * smooth(1.0, 1.65, z) ** 1.5
        z -= .025 * smooth(1.0, 1.65, z)
    if p.age == "CHILD":
        head = smooth(1.45, 1.53, z) * (1 - smooth(.14, .22, abs(x)))
        grow = 1 + .24 * head
        x, y = x * (.93 + (grow - .93) * head), y * (.93 + (grow - .93) * head)
        z = 1.48 + (z - 1.48) * grow
        if z < .95:  # shorter legs
            z *= .90
        else:
            z -= .095
    size = {"CHILD": .70, "ADULT": 1.0, "OLD": .97}[p.age]
    if p.sex == "FEMALE" and p.age != "CHILD":
        size *= .94
    return Vector((x, y, z)) * size


# name: (parent, head, tail, thickness); ".L" bones are mirrored to ".R"
SKELETON = {
    "pelvis": (None, (0, 0, .93), (0, 0, 1.06), .15),
    "spine": ("pelvis", (0, 0, 1.06), (0, 0, 1.25), .14),
    "chest": ("spine", (0, 0, 1.25), (0, 0, 1.45), .17),
    "neck": ("chest", (0, 0, 1.45), (0, 0, 1.53), .06),
    "head": ("neck", (0, 0, 1.53), (0, 0, 1.76), .10),
    "upper_arm.L": ("chest", (.19, 0, 1.40), (.315, .01, 1.14), .05),
    "forearm.L": ("upper_arm.L", (.315, .01, 1.14), (.425, -.01, .90), .04),
    "hand.L": ("forearm.L", (.425, -.01, .90), (.46, -.01, .78), .03),
    "thigh.L": ("pelvis", (.09, 0, .93), (.11, -.005, .50), .08),
    "shin.L": ("thigh.L", (.11, -.005, .50), (.125, .01, .09), .055),
    "foot.L": ("shin.L", (.125, .01, .09), (.132, -.15, .03), .05),
    # holders for gear: rotate these to aim a weapon or shield
    "shield.L": ("forearm.L", (.455, -.085, .98), (.455, -.085, 1.08), .01),
    "weapon.R": ("hand.R", (-.462, -.04, .80), (-.462, -.04, .92), .01),
    "nock": ("weapon.R", (-.462, .10, .80), (-.462, .10, .92), .01),
}


def all_bones():
    out = {}
    for name, (parent, head, tail, r) in SKELETON.items():
        out[name] = (parent, Vector(head), Vector(tail), r)
        if name.endswith(".L"):
            other = parent.replace(".L", ".R")
            out[name[:-2] + ".R"] = (other, Vector((-head[0], *head[1:])),
                                     Vector((-tail[0], *tail[1:])), r)
    return out


def near(co, bones):
    """Blend between the two closest bones."""
    scores = []
    for name, (_, a, b, r) in bones.items():
        if name.startswith(("shield", "weapon", "nock")):
            continue
        if (name.endswith(".L") and co.x < -.01) or (name.endswith(".R") and co.x > .01):
            continue
        ab = b - a
        t = min(1.0, max(0.0, (co - a).dot(ab) / ab.length_squared))
        scores.append((max((co - a - ab * t).length - r, .004) ** -4, name))
    scores.sort(reverse=True)
    total = scores[0][0] + scores[1][0]
    return {name: w / total for w, name in scores[:2]}


RIGID = ("Head", "Eye", "Iris", "Pupil", "Lid", "Brow", "Ear", "Mouth", "Hair",
         "LongHair", "Beard", "LongBeard", "Ponytail", "Bun", "Cap", "StrawHat",
         "Crown", "Helm", "Nasal", "NasalGuard")
SKIRTS = ("Hem", "MailSkirt", "ArmorSkirt", "Fauld", "Apron")
LIMB_GEAR = {"Hand": "hand", "Glove": "hand", "Vambrace": "forearm", "Cuisse": "thigh",
             "Greave": "shin", "Sabaton": "foot", "Pauldron": "upper_arm"}


def weights(obj, coords, bones):
    name = obj.name.split(".")[0]
    if "bone" in obj:
        return [{obj["bone"]: 1.0}] * len(coords)
    if name in SKIRTS:
        out = []
        for co in coords:
            leg = .85 * smooth(1.0, .72, co.z)
            left = smooth(-.07, .07, co.x)
            out.append({"pelvis": 1 - leg, "thigh.L": leg * left,
                        "thigh.R": leg * (1 - left)})
        return out
    if name in LIMB_GEAR:
        side = ".L" if sum(c.x for c in coords) > 0 else ".R"
        return [{LIMB_GEAR[name] + side: 1.0}] * len(coords)
    if name in RIGID:
        return [{"head": 1.0}] * len(coords)
    if name == "Tabard":
        return [near(c, bones) if c.z > 1.02 else
                {"pelvis": 1 - .7 * smooth(1.0, .7, c.z),
                 "thigh.L": .7 * smooth(1.0, .7, c.z) * smooth(-.07, .07, c.x),
                 "thigh.R": .7 * smooth(1.0, .7, c.z) * (1 - smooth(-.07, .07, c.x))}
                for c in coords]
    if name in ("Cloak", "Clasp", "Gorget", "Emblem"):
        return [{"chest": 1.0}] * len(coords)
    if name in ("Belt", "Buckle", "Pouch"):
        return [{"pelvis": 1.0}] * len(coords)
    if name == "Hood":
        return [{"head": 1.0} if c.z > 1.52 else {"chest": 1.0} for c in coords]
    return [near(c, bones) for c in coords]


def bake(col, p):
    """Apply modifiers, weight to the skeleton, then reshape everything together."""
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    done = [(o, bpy.data.meshes.new_from_object(o.evaluated_get(deps)),
             o.matrix_world.copy()) for o in col.objects if o.type == "MESH"]
    bones = all_bones()
    for obj, mesh, matrix in done:
        mesh.transform(matrix)
        rows = weights(obj, [v.co.copy() for v in mesh.vertices], bones)
        for v in mesh.vertices:
            v.co = reshape(v.co, p)
        old = obj.data
        obj.modifiers.clear()
        obj.data = mesh
        obj.matrix_world = Matrix()
        obj.vertex_groups.clear()
        grouped = {}
        for i, row in enumerate(rows):
            for bone, w in row.items():
                if w > .001:
                    grouped.setdefault((bone, round(w, 2)), []).append(i)
        for (bone, w), ids in grouped.items():
            group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
            group.add(ids, w, "REPLACE")
        if not old.users:
            bpy.data.meshes.remove(old)


def build_rig(col, p):
    data = bpy.data.armatures.new("Skeleton")
    rig = bpy.data.objects.new("Skeleton", data)
    col.objects.link(rig)
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (parent, head, tail, _) in all_bones().items():
        bone = data.edit_bones.new(name)
        bone.head, bone.tail = reshape(head, p), reshape(tail, p)
    for name, (parent, *_) in all_bones().items():
        if parent:
            data.edit_bones[name].parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for obj in col.objects:
        if obj.type == "MESH":
            obj.parent = rig
            obj.modifiers.new("Skeleton", "ARMATURE").object = rig
    rig.show_in_front = True
    return rig


# degrees about the world axes (x, y, z); -x swings a limb forward
RELAX = {"upper_arm.L": (0, 12, 0), "upper_arm.R": (0, -12, 0)}
POSES = {
    "A_POSE": {},
    "RELAXED": RELAX,
    "WALK": {"thigh.L": (-24, 0, 0), "shin.L": (10, 0, 0), "thigh.R": (18, 0, 0),
             "shin.R": (22, 0, 0), "upper_arm.L": (18, 10, 0),
             "upper_arm.R": (-18, -10, 0), "forearm.L": (-12, 0, 0)},
    "ATTACK": {"spine": (8, 0, 0), "upper_arm.R": (-125, -8, 0),
               "forearm.R": (-35, 0, 0), "upper_arm.L": (-35, 0, 0),
               "forearm.L": (-40, 0, 0), "thigh.L": (-30, 0, 0),
               "shin.L": (24, 0, 0), "thigh.R": (18, 0, 0)},
    "GUARD": {"upper_arm.R": (-20, -5, 0), "forearm.R": (-55, 0, 0),
              "upper_arm.L": (-35, 8, 0), "forearm.L": (-50, 0, 0),
              "thigh.L": (-12, -7, 0), "thigh.R": (8, 7, 0), "shin.L": (8, 0, 0)},
    "WAVE": {"upper_arm.L": (0, -75, 0), "forearm.L": (0, -75, 0),
             "upper_arm.R": (0, -12, 0)},
}


def turn(angles):
    return Euler([math.radians(a) for a in angles]).to_quaternion()


def apply_pose(rig, pose, weapon):
    angles = POSES[pose]

    def chain(*names):
        total = Quaternion()
        for name in names:
            total = total @ turn(angles.get(name, (0, 0, 0)))
        return total

    gear = {"shield.L": chain("spine", "upper_arm.L", "forearm.L").inverted()}
    arm = chain("spine", "upper_arm.R", "forearm.R").inverted()
    if weapon in UPRIGHT:  # long items stay upright
        thrust = 75 if pose == "ATTACK" and weapon == "SPEAR" else 0
        gear["weapon.R"] = arm @ turn((thrust, 0, 0))
    elif pose == "ATTACK":  # blade raised for a strike
        gear["weapon.R"] = arm @ turn((-80, 0, 0))
    for bone in rig.pose.bones:
        world = gear.get(bone.name, turn(angles.get(bone.name, (0, 0, 0))))
        rest = bone.bone.matrix_local.to_quaternion()
        bone.rotation_mode = "QUATERNION"
        bone.rotation_quaternion = rest.inverted() @ world @ rest
        bone.location = (0, 0, 0)
        bone.scale = (0, 0, 0) if bone.name == "nock" else (1, 1, 1)


def effective(props):
    """Copy of the settings, adjusted for age and sex."""
    names = [n for n in MC_Props.__annotations__]
    p = SimpleNamespace(**{n: getattr(props, n) for n in names})
    if p.sex == "FEMALE":
        p.jaw, p.chin, p.nose = p.jaw * .88, p.chin * .5, p.nose * .85
        p.face_width *= .96
        p.beard = "NONE"
    if p.age == "CHILD":
        p.jaw, p.chin, p.nose = p.jaw * .93, p.chin * .4, p.nose * .65
        p.beard = "NONE"
    if p.age == "OLD":
        p.hair_color = "GREY"
    tool = CLIPS[p.action][2] if p.action in CLIPS else None
    if p.auto_tool and tool:
        p.weapon, p.shield = tool, "NONE"
    if p.helmet == "AUTO":
        p.helmet = {"PLATE": "NASAL", "FULL_PLATE": "GREAT"}.get(p.armor, "NONE")
    p.anim_two = False
    if p.shirt == "NONE" and (p.sex == "FEMALE" or p.age == "CHILD"):
        p.shirt = "TUNIC"
    return p


# ---------------------------------------------------------------- scene
def build_stage(col):
    def aim(obj, target=Vector((0, 0, .95))):
        obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()

    cam = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    cam.data.lens = 70
    cam.location = (-1.3, -4.3, 1.35)
    col.objects.link(cam)
    aim(cam)
    bpy.context.scene.camera = cam
    for name, loc, energy in (("Key", (-2, -2.5, 3), 120), ("Fill", (2.5, -2, 1.5), 45),
                              ("Rim", (1, 2.5, 2.5), 110)):
        light = bpy.data.objects.new(name, bpy.data.lights.new(name, "AREA"))
        light.data.energy, light.data.size = energy, 1.5
        light.location = loc
        col.objects.link(light)
        aim(light)


def build(props, name=COLLECTION, x=0.0, stage=True, animated=True, clips=None):
    global GIRTH
    p = effective(props)
    GIRTH = {"SLIM": .90, "AVERAGE": 1.0, "STRONG": 1.14, "HEAVY": 1.22}[p.body]
    col = get_collection(name)
    skin = mat("Skin", SKIN_TONES[p.skin], .5, bump=.12, scale=350)
    build_body(col, skin)
    before = set(col.objects)
    build_head(col, p, skin)
    head_parts = set(col.objects) - before
    build_clothes(col, p)
    build_armor(col, p)
    if p.helmet == "NONE":
        build_hat(col, p)
    else:
        build_helmet(col, p)
    build_weapon(col, p)
    build_shield(col, p)
    # Seat the head and headgear lower on the neck
    head_parts |= {o for o in col.objects if o.name.startswith(
        ("Cap", "StrawHat", "Hood", "Helm", "Nasal", "Crown"))}
    for obj in head_parts:
        obj.location.z -= .022
    bake(col, p)
    rig = build_rig(col, p)
    apply_pose(rig, p.pose, p.weapon)
    if animated:
        if clips:
            names = [clip for clip in clips if clip in CLIPS]
        elif p.all_actions:
            names = list(CLIPS)
        else:
            names = [p.action] if p.action in CLIPS else []
        animate(rig, p, names)
        apply_pose(rig, p.pose, p.weapon)
    root = bpy.data.objects.new("CharacterRoot", None)
    col.objects.link(root)
    rig.parent = root
    root.scale = (p.height,) * 3
    root.location.x = x
    if stage:
        build_stage(col)
    if animated and p.action in CLIPS:
        show_clip(rig, p.action)


# ---------------------------------------------------------------- UI
def enum(name, *ids, default=None, update=None):
    items = [(i, i.replace("_", " ").title(), "") for i in ids]
    extra = {"update": update} if update else {}
    return EnumProperty(name=name, items=items, default=default or ids[0], **extra)


BASE = dict(shirt="TUNIC", shirt_color="BROWN", pants="TROUSERS", hat="NONE",
            armor="NONE", weapon="NONE", shield="NONE", cloak="NONE",
            apron=False, gloves=False, helmet="AUTO", finish="STEEL", action="IDLE")
PRESETS = {
    "PEASANT": dict(pants="HOSE", hat="STRAW", weapon="STAFF", action="WALK"),
    "FARMER": dict(shirt_color="LINEN", hat="STRAW", weapon="HOE", action="HOE"),
    "REAPER": dict(shirt_color="LINEN", hat="COIF", weapon="SCYTHE", action="SCYTHE"),
    "WOODCUTTER": dict(shirt_color="GREEN", hat="CAP", weapon="WOOD_AXE", gloves=True,
                       action="CHOP"),
    "MINER": dict(hat="HOOD", weapon="PICKAXE", gloves=True, action="MINE"),
    "BLACKSMITH": dict(shirt="SHORT", shirt_color="LINEN", apron=True, gloves=True,
                       weapon="HAMMER", action="SMITH"),
    "CARPENTER": dict(shirt="SHORT", apron=True, hat="CAP", weapon="SAW", action="SAW"),
    "FISHERMAN": dict(shirt_color="BLUE", hat="STRAW", pants="BREECHES", weapon="FISHING_ROD",
                      action="FISH"),
    "COOK": dict(shirt_color="LINEN", apron=True, hat="COIF", weapon="LADLE", action="COOK"),
    "PRIEST": dict(shirt="DRESS", hat="HOOD", cloak="BROWN", action="PRAY"),
    "MERCHANT": dict(shirt_color="BLUE", hat="CAP", cloak="RED", action="TALK"),
    "HUNTER": dict(shirt_color="GREEN", hat="HOOD", cloak="GREEN", weapon="BOW",
                   action="SHOOT_BOW"),
    "SOLDIER": dict(armor="CHAINMAIL", hat="COIF", weapon="SPEAR", shield="ROUND",
                    action="THRUST"),
    "CROSSBOWMAN": dict(armor="BRIGANDINE", shirt_color="RED", helmet="KETTLE",
                        weapon="CROSSBOW", action="SHOOT_CROSSBOW"),
    "HALBERDIER": dict(armor="SURCOAT", shirt_color="BLUE", helmet="KETTLE",
                       weapon="HALBERD", gloves=True, action="THRUST"),
    "KNIGHT": dict(armor="PLATE", weapon="SWORD", shield="KITE", cloak="RED",
                   gloves=True, helmet="PLUMED", action="SLASH"),
    "CHAMPION": dict(armor="FULL_PLATE", weapon="GREATSWORD", action="OVERHEAD"),
    "BLACK_KNIGHT": dict(armor="FULL_PLATE", finish="BLACK", weapon="MORNINGSTAR",
                         shield="HEATER", cloak="RED", action="SLASH"),
    "NORSE_WARRIOR": dict(armor="LAMELLAR", finish="IRON", helmet="HORNED", cloak="BROWN",
                          weapon="BATTLEAXE", action="OVERHEAD"),
    "ROYALTY": dict(shirt_color="RED", hat="CROWN", cloak="BLUE"),
}


def use_preset(self, context):
    if self.preset in PRESETS:
        for key, value in {**BASE, **PRESETS[self.preset]}.items():
            setattr(self, key, value)


class MC_Props(bpy.types.PropertyGroup):
    preset: enum("Job preset", "CUSTOM", *PRESETS, update=use_preset)
    sex: enum("Sex", "MALE", "FEMALE")
    body: enum("Body", "SLIM", "AVERAGE", "STRONG", "HEAVY", default="AVERAGE")
    pose: enum("Pose", "A_POSE", "RELAXED", "WALK", "ATTACK", "GUARD", "WAVE",
               default="RELAXED")
    expression: enum("Expression", "NEUTRAL", "SMILE", "ANGRY", "SAD")
    cloak: enum("Cloak", "NONE", "GREEN", "RED", "BLUE", "BROWN", "LINEN")
    apron: BoolProperty(name="Apron")
    gloves: BoolProperty(name="Gloves")
    shield: enum("Shield", "NONE", "ROUND", "KITE", "BUCKLER", "HEATER", "TOWER")
    age: EnumProperty(name="Age", default="ADULT", items=[
        ("CHILD", "Child", ""), ("ADULT", "Middle-aged", ""), ("OLD", "Elderly", "")])
    seed: IntProperty(name="Face seed", default=1, min=0)
    face_width: FloatProperty(name="Face width", default=1.0, min=.85, max=1.18)
    jaw: FloatProperty(name="Jaw width", default=1.0, min=.75, max=1.25)
    chin: FloatProperty(name="Chin", default=.5, min=0, max=1.2)
    nose: FloatProperty(name="Nose size", default=.7, min=.4, max=1.2)
    skin: enum("Skin", *SKIN_TONES, default="OLIVE")
    eye_color: enum("Eyes", *EYE_COLORS)
    hair_color: enum("Hair color", *HAIR_COLORS, default="BROWN")
    hair_style: enum("Hair", "SHORT", "MEDIUM", "LONG", "PONYTAIL", "BUN", "BALD")
    beard: enum("Beard", "NONE", "SHORT", "LONG")
    height: FloatProperty(name="Height", default=1.0, min=.85, max=1.15)
    hat: enum("Hat", "NONE", "CAP", "HOOD", "COIF", "STRAW", "CROWN")
    shirt: enum("Shirt", "TUNIC", "SHORT", "DRESS", "NONE")
    shirt_color: enum("Color", "GREEN", "RED", "BLUE", "BROWN", "LINEN")
    pants: enum("Pants", "TROUSERS", "HOSE", "BREECHES")
    armor: enum("Armor", "NONE", "GAMBESON", "LEATHER", "STUDDED", "CHAINMAIL", "SURCOAT",
                "SCALE", "LAMELLAR", "BRIGANDINE", "PLATE", "FULL_PLATE")
    helmet: enum("Helmet", "AUTO", "NONE", "NASAL", "PLUMED", "KETTLE", "BASCINET", "GREAT",
                 "HORNED")
    finish: enum("Metal", *FINISH)
    weapon: enum("Weapon / tool", "SWORD", "GREATSWORD", "FALCHION", "DAGGER", "MACE",
                 "MORNINGSTAR", "FLAIL", "AXE", "BATTLEAXE", "WARHAMMER", "SPEAR", "PIKE",
                 "HALBERD", "JAVELIN", "BOW", "CROSSBOW", "HAMMER", "WOOD_AXE", "PICKAXE",
                 "SHOVEL", "HOE", "SICKLE", "SCYTHE", "SAW", "FISHING_ROD", "LADLE", "MUG",
                 "TORCH", "STAFF", "NONE")
    action: EnumProperty(name="Action", default="IDLE", update=change_clip, items=[
        ("NONE", "Static pose", "")] + [
        (k, f"{v[0]}: {k.replace('_', ' ').title()}", "") for k, v in CLIPS.items()])
    auto_tool: BoolProperty(name="Tool follows action", default=True)
    all_actions: BoolProperty(name="Bake all actions (for export)", default=True)


class MC_OT_build(bpy.types.Operator):
    bl_idname = "mc.build"
    bl_label = "Build character"
    bl_options = {"REGISTER", "UNDO"}

    def execute(self, context):
        clear_characters()
        build(context.scene.mc_props)
        return {"FINISHED"}


class MC_OT_random_face(bpy.types.Operator):
    bl_idname = "mc.random_face"
    bl_label = "Random face"
    bl_options = {"REGISTER", "UNDO"}

    def execute(self, context):
        p = context.scene.mc_props
        p.seed = random.randrange(100000)
        r = random.Random(p.seed)
        p.face_width = r.uniform(.90, 1.12)
        p.jaw = r.uniform(.82, 1.20)
        p.chin = r.uniform(.1, 1.0)
        p.nose = r.uniform(.5, 1.05)
        p.skin = r.choice(list(SKIN_TONES))
        p.eye_color = r.choice(list(EYE_COLORS))
        p.hair_color = r.choice(list(HAIR_COLORS))
        p.hair_style = r.choice(["SHORT", "LONG", "BALD"])
        p.beard = r.choice(["NONE", "SHORT", "LONG"])
        if p.sex == "FEMALE":
            p.hair_style = r.choice(["LONG", "BUN", "PONYTAIL", "MEDIUM"])
        clear_characters()
        build(p)
        return {"FINISHED"}


class MC_OT_lineup(bpy.types.Operator):
    bl_idname = "mc.lineup"
    bl_label = "Show lineup (5 villagers)"
    bl_options = {"REGISTER", "UNDO"}

    def execute(self, context):
        clear_characters()
        keys = [k for k in MC_Props.__annotations__ if k != "preset"]
        props = context.scene.mc_props
        saved = {k: getattr(props, k) for k in keys}
        r = random.Random()
        jobs = r.sample(list(PRESETS), 5)
        for i, job in enumerate(jobs):
            values = {**saved, **BASE, **PRESETS[job]}
            values.update(
                sex=r.choice(["MALE", "FEMALE"]), body=r.choice(["SLIM", "AVERAGE", "HEAVY"]),
                age="ADULT" if "armor" in PRESETS[job] or job == "BLACKSMITH"
                else r.choice(["CHILD", "ADULT", "OLD"]),
                skin=r.choice(list(SKIN_TONES)), hair_color=r.choice(list(HAIR_COLORS)),
                hair_style=r.choice(["SHORT", "LONG", "PONYTAIL", "BUN"]),
                beard=r.choice(["NONE", "SHORT"]), seed=r.randrange(100000),
                face_width=r.uniform(.92, 1.10), jaw=r.uniform(.85, 1.15),
                nose=r.uniform(.55, 1.0), pose="RELAXED",
                expression=r.choice(["NEUTRAL", "SMILE"]))
            if values["age"] == "CHILD":
                values["weapon"] = values["shield"] = "NONE"
                values["action"] = "IDLE"
            values["all_actions"] = False
            person = SimpleNamespace(**values, preset="CUSTOM")
            build(person, f"{COLLECTION}_{i + 1}", (i - 2) * 1.2, stage=i == 0, animated=False)
        cam = context.scene.camera
        cam.location, cam.data.lens = (0, -11.5, 1.5), 60
        cam.rotation_euler = (Vector((0, 0, .95)) - cam.location).to_track_quat("-Z", "Y").to_euler()
        # stage lights were built around the first character; centre them
        for obj in bpy.data.collections[f"{COLLECTION}_1"].objects:
            if obj.type in {"LIGHT", "CAMERA"}:
                obj.parent = None
            if obj.type == "LIGHT":
                obj.data.energy *= 2.5
                obj.location *= 1.5
                obj.rotation_euler = (Vector((0, 0, .95)) - obj.location).to_track_quat("-Z", "Y").to_euler()
        return {"FINISHED"}


class MC_OT_export(bpy.types.Operator):
    """Export the character as GLB with every baked action"""
    bl_idname = "mc.export"
    bl_label = "Export GLB"

    def execute(self, context):
        if not bpy.data.filepath:
            self.report({"ERROR"}, "Save the .blend file first")
            return {"CANCELLED"}
        for rig in rigs():
            current = rig.animation_data.action if rig.animation_data else None
            tracks = rig.animation_data.nla_tracks if rig.animation_data else []
            if current:
                rig.animation_data.action = None
            apply_pose(rig, "A_POSE", "NONE")
            for track in tracks:
                track.mute = False
            bpy.ops.object.select_all(action="DESELECT")
            for o in [rig.parent, rig, *rig.children]:
                o.select_set(True)
            path = bpy.path.abspath(f"//character_{rig.name.lower().replace('.', '_')}.glb")
            bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_animations=True,
                                      export_animation_mode="NLA_TRACKS", export_apply=False)
            for track in tracks:
                track.mute = True
            if current:
                rig.animation_data.action = current
        return {"FINISHED"}


class MC_PT_panel(bpy.types.Panel):
    bl_label = "Medieval Character"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "Medieval"

    def draw(self, context):
        p = context.scene.mc_props
        self.layout.prop(p, "preset")
        groups = {"Character": ("sex", "age", "body", "height", "pose"),
                  "Face": ("expression", "face_width", "jaw", "chin", "nose", "skin", "eye_color",
                           "hair_style", "hair_color", "beard"),
                  "Outfit": ("hat", "shirt", "shirt_color", "pants", "cloak", "apron",
                             "gloves"),
                  "Combat": ("armor", "helmet", "finish", "weapon", "shield"),
                  "Actions": ("action", "auto_tool", "all_actions")}
        for title, names in groups.items():
            box = self.layout.box()
            box.label(text=title)
            for name in names:
                box.prop(p, name)
            if title == "Face":
                box.operator("mc.random_face", icon="FILE_REFRESH")
        self.layout.operator("mc.build", icon="ARMATURE_DATA")
        self.layout.operator("screen.animation_play", text="Play / pause", icon="PLAY")
        self.layout.operator("mc.lineup", icon="COMMUNITY")
        self.layout.operator("mc.export", icon="EXPORT")


CLASSES = (MC_Props, MC_OT_build, MC_OT_random_face, MC_OT_lineup, MC_OT_export, MC_PT_panel)


def register():
    for cls in CLASSES:
        bpy.utils.register_class(cls)
    bpy.types.Scene.mc_props = PointerProperty(type=MC_Props)


def unregister():
    del bpy.types.Scene.mc_props
    for cls in reversed(CLASSES):
        bpy.utils.unregister_class(cls)


if __name__ == "__main__":
    register()
    clear_characters()
    build(bpy.context.scene.mc_props)
