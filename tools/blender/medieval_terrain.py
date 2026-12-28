bl_info = {"name": "Medieval World", "blender": (3, 6, 0),
           "category": "Add Mesh", "location": "View3D > Sidebar > World"}

import importlib
import math
import os
import random
import sys
import bpy
from mathutils import Vector, noise
from bpy.props import BoolProperty, EnumProperty, IntProperty, PointerProperty


# Find the other project files next to this one, so only this file must be opened.
for text in bpy.data.texts:
    if text.filepath:
        folder = os.path.dirname(bpy.path.abspath(text.filepath))
        if folder not in sys.path:
            sys.path.append(folder)
for name in [n for n in sys.modules if n.startswith("medieval_") and n != __name__]:
    del sys.modules[name]            # pick up files that were replaced


def load(name):
    """Project file, installed as an add-on or opened in the Text Editor."""
    try:
        return importlib.import_module(name)
    except ImportError:
        text = bpy.data.texts.get(name + ".py")
        return text.as_module() if text else None


res = load("medieval_resource")
house = res.mc.house
# size: (half width in metres, grid resolution, most trees)
SIZES = {"SMALL": (42.0, 210, 130), "LARGE": (80.0, 320, 380), "HUGE": (120.0, 390, 600)}
HALF, N, TREES = SIZES["LARGE"]
WATER_DROP = .25             # how low ducks sit in the reed pond

# name: (x, y, turn in degrees, flat radius)
SITES = {
    "manor": (0, 8, 0, 7.2), "cottage": (-12, 3, 90, 6.3), "hut": (11.5, 1, -90, 4.3),
    "wheat": (-11, -13, 0, 5.2), "cabbage": (-1, -14, 0, 4.4),
    "sawmill": (15, -11, 0, 7.4), "stonecutter": (-23, -6, 0, 7.4),
    "iron": (-13, 19, 0, 5.6), "gold": (13, 19, 0, 5.6), "quarry": (24, 8, -90, 5.8),
    "clay": (28, -7, -90, 6.3), "reed": (13, -27, -90, 6.3), "coal": (-28, 12, 90, 6.3),
    "pasture": (-19, -24, 180, 7.0),
}
PATCHES = ("clay", "reed", "coal")    # these bring their own piece of ground

# kind, x, y, coat, male, young
ANIMALS = [
    ("COW", -21, -23, 0, False, False), ("COW", -17, -22, 1, True, False),
    ("SHEEP", -20.5, -26, 0, False, False), ("SHEEP", -18, -25.5, 1, False, False),
    ("SHEEP", -16.5, -26.5, 0, False, True), ("HORSE", -15.5, -23, 0, True, False),
    ("DOG", 1.8, -1.2, 0, True, False), ("CAT", -2.6, 2.6, 1, False, False),
    ("PIG", 12, -3.8, 0, False, False), ("CHICKEN", 5, -4, 0, False, False),
    ("CHICKEN", 5.9, -4.7, 1, False, False), ("CHICKEN", 4.6, -5.1, 0, True, False),
    ("DUCK", 12.3, -26.6, 0, True, False), ("DUCK", 13.6, -27.3, 1, False, False),
    ("DEER", -30, -32, 0, True, False), ("DEER", -32.5, -29.5, 0, False, False),
    ("BOAR", 31, -28, 0, True, False), ("WOLF", -33, 33, 0, True, False),
]
SQUARE = (0, -2)
ROADS = [
    [(3, -42), (-1, -28), (2, -20), (3, -8), SQUARE],
    [SQUARE, (0, 2.8)], [SQUARE, (-5.5, 0), (-7.3, 3)], [SQUARE, (8.4, 1)],
    [SQUARE, (-5, -7), (-11, -9)], [(3, -8), (-1, -11)],
    [(3, -8), (7.5, -10), (9, -17.5), (15, -16.2)],
    [(-5, -7), (-16, -7), (-17, -12.5), (-23, -11)],
    [(-5.5, 0), (-6.4, 10), (-13, 15.3)], [SQUARE, (6.4, 2), (7, 12), (13, 15.3)],
    [(6.4, 2), (18.5, 8)],
    [(18.5, 8), (21.5, 1), (23.5, -6.5)], [(2, -20), (6, -25), (8.5, -26.5)],
    [(-16, -7), (-17, -1), (-19, 4), (-23, 11.5)], [(-17, -12.5), (-19, -18.5)],
]
SEGMENTS = []


def resize(size):
    """Set the map size; bigger maps get roads that run on to the borders."""
    global HALF, N, TREES
    HALF, N, TREES = SIZES[size]
    roads = list(ROADS)
    if HALF > 50:
        roads += [
            [(3, -42), (-3, -HALF * .72), (4, -HALF)],
            [(21.5, 1), (33, 1), (HALF * .62, -7), (HALF, -2)],
            [(-17, -12.5), (-32, -12), (-HALF * .65, -3), (-HALF, -9)],
        ]
    SEGMENTS[:] = [(a, b) for road in roads for a, b in zip(road, road[1:])]


def animal_spots():
    """Wild animals move further out as the map grows."""
    m = 1 + .7 * (HALF / 42 - 1)
    return [(k, x * m, y * m, *rest) if k in ("DEER", "BOAR", "WOLF") else (k, x, y, *rest)
            for k, x, y, *rest in ANIMALS]


resize("LARGE")


# ---------------------------------------------------------------- shape
def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def fbm(x, y, z, scale):
    return noise.fractal(Vector((x * scale, y * scale, z)), 1.0, 2.0, 4)


def hills(x, y, seed):
    far = smooth(19, 38, math.hypot(x, y + 3))
    h = .25 * fbm(x, y, seed, .08) + far * (3.2 + 3.6 * fbm(x, y, seed + 7, .055))
    if HALF > 50:                            # mountains round the border, open at the roads
        rim = smooth(HALF * .6, HALF * .96, max(abs(x), abs(y)))
        if rim:
            h += (rim * smooth(3, 15, road_distance(x, y))
                  * max(0.0, 10 + 8 * fbm(x, y, seed + 13, .04)))
    return h


def edge(x, seed):
    """Where the northern cliff starts."""
    wander = smooth(40, 70, abs(x)) * 12 * fbm(x, 0, seed + 9, .03)
    return max(23.0, 24.3 + 2.2 * fbm(x, 0, seed + 3, .12) + wander)


def height(x, y, seed):
    """Ground height anywhere: also useful for placing game objects."""
    h = hills(x, y, seed)
    for sx, sy, _, r in SITES.values():          # level a pad under each site
        w = 1 - smooth(r, r + 3.5, math.hypot(x - sx, y - sy))
        if w:
            h += (hills(sx, sy, seed) - h) * w
    e = edge(x, seed)
    return h + 6.5 * smooth(e, e + 1.4, y) + .35 * fbm(x, y, seed, .4) * smooth(e, e + 1, y)


def road_distance(x, y):
    best = 99.0
    for (ax, ay), (bx, by) in SEGMENTS:
        dx, dy = bx - ax, by - ay
        t = min(1.0, max(0.0, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
        best = min(best, math.hypot(x - ax - dx * t, y - ay - dy * t))
    return best


def mix(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def make_ground(b, seed, pits=()):
    step = 2 * HALF / N
    points = [(-HALF + i * step, -HALF + j * step) for j in range(N + 1) for i in range(N + 1)]
    zs = [height(x, y, seed) for x, y in points]
    for k, (x, y) in enumerate(points):          # sit just under the pieces with own ground
        if any(math.hypot(x - SITES[n][0], y - SITES[n][1]) < 6.2 for n in PATCHES):
            zs[k] -= .03
    colors = []
    for k, ((x, y), z) in enumerate(zip(points, zs)):
        i, j = k % (N + 1), k // (N + 1)
        dx = zs[k + (i < N)] - zs[k - (i > 0)]
        dy = zs[k + (N + 1 if j < N else 0)] - zs[k - (N + 1 if j > 0 else 0)]
        slope = math.hypot(dx, dy) / (2 * step)
        n = fbm(x, y, seed + 11, .22)
        c = mix((.045, .115, .018), (.13, .19, .035), smooth(-.5, .6, n))
        road = road_distance(x, y) + .35 * fbm(x, y, seed, .9)
        dirt = mix((.21, .13, .062), (.14, .085, .04), smooth(-.4, .4, fbm(x, y, seed, 1.7)))
        c = mix(c, dirt, 1 - smooth(.6, 1.35, road))
        strata = .5 + .5 * math.sin(z * 4.3 + n * 2)
        c = mix(c, mix((.10, .085, .07), (.25, .21, .16), strata), smooth(.65, 1.15, slope))
        grain = 1 + .16 * noise.noise(Vector((x * 5, y * 5, 0)))
        colors.append(tuple(v * grain for v in c))
    faces = [(k, k + 1, k + N + 2, k + N + 1)
             for j in range(N) for k in range(j * (N + 1), j * (N + 1) + N)]
    for name in pits:                            # open the ground where a pit goes down
        px, py = SITES[name][0], SITES[name][1]
        faces = [f for f in faces if math.hypot(
            sum(points[i][0] for i in f) / 4 - px, sum(points[i][1] for i in f) / 4 - py) > 4.27 - step * .707]
    mat = bpy.data.materials.get("MW_Ground")
    if not mat:
        mat = b.mat("Ground", (.07, .14, .03), .95, bump=.7, scale=5).copy()
        mat.name = "MW_Ground"
        attr = mat.node_tree.nodes.new("ShaderNodeAttribute")
        attr.attribute_name = "Col"
        mat.node_tree.links.new(attr.outputs["Color"],
                                mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    obj = b.poly([(x, y, z) for (x, y), z in zip(points, zs)], faces, mat, "Terrain")
    layer = obj.data.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for k, c in enumerate(colors):
        layer.data[k].color = (*c, 1)
    for poly in obj.data.polygons:
        poly.use_smooth = True


# ---------------------------------------------------------------- dressing
def grass_mesh(b, seed):
    rng = b.r
    mats = [b.mat("Blade", c, .8) for c in ((.05, .14, .02), (.09, .20, .03), (.17, .21, .05))]
    verts, faces, used = [], [], []

    def tuft(x, y, blades):
        z, s, m = height(x, y, seed) - .02, rng.uniform(.7, 1.35), rng.randrange(3)
        for _ in range(blades):
            px, py = x + rng.uniform(-.16, .16) * s, y + rng.uniform(-.16, .16) * s
            a, h = rng.uniform(0, math.tau), rng.uniform(.12, .3) * s
            sx, sy, n = math.cos(a) * .018 * s, math.sin(a) * .018 * s, len(verts)
            verts.extend(((px - sx, py - sy, z), (px + sx, py + sy, z),
                          (px - sy * 4, py + sx * 4, z + h)))
            faces.append((n, n + 1, n + 2))
            used.append(m)

    for _ in range(6000):                    # thick around the village
        x, y = rng.uniform(-32, 32), rng.uniform(-34, 34)
        if open_spot(x, y, seed):
            tuft(x, y, 11)
    if HALF > 50:                            # thinner further away
        for _ in range(min(18000, int(HALF * HALF * 2))):
            x, y = rng.uniform(3 - HALF, HALF - 3), rng.uniform(3 - HALF, HALF - 3)
            if (abs(x) > 32 or abs(y) > 34) and open_spot(x, y, seed):
                tuft(x, y, 6)
    mesh = bpy.data.meshes.new("Grass")
    mesh.from_pydata(verts, [], faces)
    for m in mats:
        mesh.materials.append(m)
    mesh.polygons.foreach_set("material_index", used)
    b.place("Grass", mesh, (0, 0, 0))


def open_spot(x, y, seed, road=1.4, keep=.75):
    e = edge(x, seed)
    return (road_distance(x, y) > road and not e - .8 < y < e + 2.2 and
            all(math.hypot(x - sx, y - sy) > r * keep for name, (sx, sy, _, r) in SITES.items()
                if name != "pasture" or keep > 1))


def dress(b, seed):
    rng = b.r
    grass_mesh(b, seed)
    petals = [b.mat("Petal", c) for c in ((.85, .75, .1), (.8, .8, .85), (.55, .03, .04))]
    reach = 28 if HALF < 50 else HALF * .75
    for _ in range(int(reach * 3.2)):         # flower patches
        cx, cy = rng.uniform(-reach, reach), rng.uniform(-reach, reach)
        colour = rng.choice(petals)
        for _ in range(7):
            x, y = cx + rng.uniform(-.7, .7), cy + rng.uniform(-.7, .7)
            if open_spot(x, y, seed):
                b.ball((x, y, height(x, y, seed) + .16), (.08, .08, .05), colour)
    stones = [b.mat("Cliff", c, .95, bump=1, scale=5) for c in
              ((.17, .14, .11), (.23, .19, .14), (.12, .11, .095))]
    x = -HALF + 1
    while x < HALF - 1:                       # layered rocks on the cliff face
        e = edge(x, seed)
        base = height(x, e - .5, seed)
        for row in range(4):
            y = e + .25 + row * .32 + rng.uniform(-.3, .3)
            res.rock(b, (x + rng.uniform(-.5, .5), y, base + .7 + row * 1.65),
                     (rng.uniform(1.8, 3.0), rng.uniform(1.4, 2.0), rng.uniform(1.7, 2.6)),
                     rng.choice(stones))
        for _ in range(2):                    # fallen debris
            s, px = rng.uniform(.3, 1.0), x + rng.uniform(-.8, .8)
            py = e - rng.uniform(.4, 2.0)
            if open_spot(px, e - 3, seed, 1.5, 1.0):
                res.rock(b, (px, py, height(px, py, seed) + s * .15), (s, s, s * .7),
                         rng.choice(stones))
        x += rng.uniform(1.3, 1.9)
    cobble = b.mat("Cobble", (.22, .18, .13), bump=.8)
    lengths = [math.dist(a, c) for a, c in SEGMENTS]
    for a, c in rng.choices(SEGMENTS, weights=lengths,   # pebbles on the roads
                            k=min(2500, int(sum(lengths) * 3.5))):
        t = rng.random()
        x = a[0] + (c[0] - a[0]) * t + rng.uniform(-.7, .7)
        y = a[1] + (c[1] - a[1]) * t + rng.uniform(-.7, .7)
        s = rng.uniform(.08, .26)
        b.ball((x, y, height(x, y, seed)), (s, s, s * .4), cobble)
    if HALF > 50:                             # boulders in the wild
        for _ in range(int(HALF * 3)):
            x, y = rng.uniform(2 - HALF, HALF - 2), rng.uniform(2 - HALF, HALF - 2)
            s = rng.uniform(.4, 2.4)
            if math.hypot(x, y) > 38 and open_spot(x, y, seed, 3.0):
                res.rock(b, (x, y, height(x, y, seed) + s * .12), (s, s, s * .7),
                         rng.choice(stones))


def forest(b, seed, clear=()):
    trees = load("medieval_tree")
    if not trees:
        return
    scene_col, rng, templates = b.col, b.r, []
    for kind, level in (("OAK", 2), ("PINE", 3), ("BIRCH", 2), ("OAK", 1)):
        b.col = bpy.data.collections.new(f"MedievalResource_terrain_{kind}{level}")
        trees.make_tree(b, level, kind, 0, 0)
        templates.append(b.col)
    b.col = scene_col
    cells, count, animals = {}, 0, animal_spots()
    for _ in range(TREES * 40):
        x, y = rng.uniform(2 - HALF, HALF - 2), rng.uniform(2 - HALF, HALF - 2)
        if math.hypot(x, y + 3) <= 21 or (HALF > 50 and fbm(x, y, seed + 21, .045) < -.12):
            continue                          # village, or a meadow between the woods
        i, j = int(x // 3.2), int(y // 3.2)
        near = (p for di in (-1, 0, 1) for dj in (-1, 0, 1) for p in cells.get((i + di, j + dj), ()))
        if (any(math.hypot(x - a, y - c) <= 3.2 for a, c in near)
                or any(math.hypot(x - a[1], y - a[2]) <= 3 for a in animals)
                or any(math.hypot(x - a, y - c) <= 3.5 for a, c in clear)
                or not open_spot(x, y, seed, 2.5, 1.25)):
            continue
        cells.setdefault((i, j), []).append((x, y))
        e = bpy.data.objects.new("Tree", None)
        e.instance_type, e.instance_collection = "COLLECTION", rng.choice(templates)
        e.location = (x, y, height(x, y, seed) - .08)
        e.rotation_euler = (0, 0, rng.uniform(0, math.tau))
        e.scale = (rng.uniform(.8, 1.25),) * 3
        b.col.objects.link(e)
        count += 1
        if count == TREES:
            break
    return templates[0]


# ---------------------------------------------------------------- village
def make_animals(module, seed):
    """Built first, while the scene is still empty, because rigging is much faster then."""
    for n, (kind, x, y, coat, male, young) in enumerate(animal_spots()):
        rig = module.create(kind, coat, male, young, seed + n, high=False, clip="IDLE")
        z = height(x, y, seed)
        if kind == "DUCK":
            z -= WATER_DROP
        rig.location = (x, y, z)
        rig.rotation_euler.z = random.Random(seed * 31 + n).uniform(-math.pi, math.pi)


def village(b, p):
    farm, saw, cutter = load("medieval_farm"), load("medieval_sawmill"), load("medieval_stonecutter")
    look = type("Look", (), {"night": p.night, "roof": "RED"})()
    jobs = {"manor": lambda: house.level_3(b, look),
            "cottage": lambda: house.level_2(b, look),
            "hut": lambda: house.level_1(b, look)}
    if farm:
        jobs["wheat"] = lambda: farm.plot(b, "WHEAT", 3, "3")
        jobs["cabbage"] = lambda: farm.plot(b, "CABBAGE", 3, "2")
    if saw:
        jobs["sawmill"] = lambda: saw.level_3(b, look)
    if cutter:
        jobs["stonecutter"] = lambda: cutter.level_2(b, look)
    for key, name in (("iron", "medieval_iron_mine"), ("gold", "medieval_gold_mine"),
                      ("quarry", "medieval_stone_mine")):
        mine = load(name)
        if mine:
            jobs[key] = lambda mine=mine: mine.draw(b, 0, "DEFAULT")
    raw = load("medieval_raw_materials")
    if raw:
        jobs["clay"] = lambda: raw.draw_clay(b, 0, "RED CLAY")
        jobs["reed"] = lambda: raw.draw_reed(b, 0, "CATTAIL")
        jobs["coal"] = lambda: raw.draw_coal(b, 0, "DRIFT MINE")
    jobs["pasture"] = lambda: house.Builder.fence(b, 6, -4.5, 4.5, gate=1.4)
    for key, job in jobs.items():
        x, y, angle, _ = SITES[key]
        world = b.col                        # one collection per site
        b.col = bpy.data.collections.new(f"MedievalResource_terrain_{key}")
        bpy.context.scene.collection.children.link(b.col)
        job()
        new = list(b.col.objects)
        holder = bpy.data.objects.new(f"Site_{key}", None)
        b.col.objects.link(holder)
        holder.location = (x, y, height(x, y, p.seed))
        holder.rotation_euler = (0, 0, math.radians(angle))
        for o in new:
            if o.name.startswith("Ground"):      # drop the old flat plates
                bpy.data.objects.remove(o, do_unlink=True)
            elif o.parent is None:
                o.parent = holder
        b.col = world


def build(p):
    resize(p.size)
    zoo = load("medieval_animals")
    if zoo:
        zoo.clear()                          # also removes old rigs and actions
        if p.animals:
            make_animals(zoo, p.seed)
    else:
        res.mc.clear_all()
    people, folk = load("medieval_character"), load("medieval_villagers")
    if people:
        people.clear_characters()
    crew, clear = [], ()
    deer = next((x, y) for kind, x, y, *_ in animal_spots() if kind == "DEER")
    if p.villagers and p.buildings and folk and hasattr(people, "CLIPS"):
        crew = folk.make_crew(people, p.seed)
        clear = folk.clearings(SITES, deer)
    b = house.Builder("MedievalResource_terrain", 0, p.seed)
    pits = ("clay", "reed") if p.buildings and load("medieval_raw_materials") else ()
    make_ground(b, p.seed, pits)
    dress(b, p.seed)
    tree = forest(b, p.seed, clear)
    if p.buildings:
        village(b, p)
    if crew:
        folk.place(b, res, crew, lambda x, y: height(x, y, p.seed), SITES, deer, tree)
    house.stage(b, p.night, 19, 9)
    cam = bpy.context.scene.camera
    cam.data.lens = 45
    cam.data.clip_end = 2000
    cam.location = Vector((-24, -58, 40)) * (HALF / 42)
    cam.rotation_euler = (Vector((0, 1, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()


# ---------------------------------------------------------------- UI
class MW_Props(bpy.types.PropertyGroup):
    size: EnumProperty(name="Map size", default="LARGE", items=[
        ("SMALL", "Small (84 m)", ""), ("LARGE", "Large (160 m)", ""), ("HUGE", "Huge (240 m)", "")])
    buildings: BoolProperty(name="Place the village", default=True)
    animals: BoolProperty(name="Animals", default=True)
    villagers: BoolProperty(name="Villagers at work", default=True)
    night: BoolProperty(name="Night")
    seed: IntProperty(name="Variation", default=1, min=0, max=999)


class MW_OT_build(bpy.types.Operator):
    bl_idname = "mw.build"
    bl_label = "Build world"
    bl_options = {"REGISTER", "UNDO"}

    def execute(self, context):
        build(context.scene.mw_props)
        return {"FINISHED"}


class MW_OT_export(bpy.types.Operator):
    bl_idname = "mw.export"
    bl_label = "Export terrain GLB"

    def execute(self, context):
        if not bpy.data.filepath:
            self.report({"ERROR"}, "Save the .blend file first")
            return {"CANCELLED"}
        bpy.ops.object.select_all(action="DESELECT")
        for o in context.scene.objects:
            o.select_set(o.name.startswith("Terrain"))
        bpy.ops.export_scene.gltf(filepath=bpy.path.abspath("//terrain.glb"), use_selection=True)
        return {"FINISHED"}


class MW_PT_panel(bpy.types.Panel):
    bl_label = "Medieval World"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "World"

    def draw(self, context):
        for name in ("size", "buildings", "villagers", "animals", "night", "seed"):
            self.layout.prop(context.scene.mw_props, name)
        self.layout.operator("mw.build", icon="WORLD")
        self.layout.operator("mw.export", icon="EXPORT")


CLASSES = (MW_Props, MW_OT_build, MW_OT_export, MW_PT_panel)


def register():
    for c in CLASSES:
        bpy.utils.register_class(c)
    bpy.types.Scene.mw_props = PointerProperty(type=MW_Props)


def unregister():
    del bpy.types.Scene.mw_props
    for c in reversed(CLASSES):
        bpy.utils.unregister_class(c)


if __name__ == "__main__":
    register()
    build(bpy.context.scene.mw_props)
