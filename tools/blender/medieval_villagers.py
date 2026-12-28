"""Puts working villagers into the world. Used by medieval_terrain.py."""
bl_info = {"name": "Medieval Villagers", "blender": (3, 6, 0), "category": "Add Mesh"}

import math
import random
from types import SimpleNamespace
import bpy

LOOP = 480                       # frames: every animation repeats inside this (20 s at 24 fps)

# settings the character builder needs, before preset and job changes
DEFAULTS = dict(
    preset="CUSTOM", sex="MALE", body="AVERAGE", pose="RELAXED", expression="NEUTRAL",
    cloak="NONE", apron=False, gloves=False, shield="NONE", age="ADULT", seed=1,
    face_width=1.0, jaw=1.0, chin=.5, nose=.7, skin="OLIVE", eye_color="BROWN",
    hair_color="BROWN", hair_style="SHORT", beard="NONE", height=1.0, hat="NONE",
    shirt="TUNIC", shirt_color="BROWN", pants="TROUSERS", armor="NONE", helmet="AUTO",
    finish="STEEL", weapon="NONE", action="IDLE", auto_tool=True, all_actions=False)

# preset, site (None = world position), x, y, facing (0 = -Y), prop, changes
JOBS = [
    ("WOODCUTTER", None, 22, -19.6, 180, "tree", {}),
    ("CARPENTER", "sawmill", -2.95, -2.95, 180, None, {}),
    ("MINER", "iron", 2.2, -.45, 180, "iron", {}),
    ("MINER", "gold", -2.0, -.45, 180, "gold", {}),
    ("MINER", "quarry", -1.0, -.6, 180, "stone", {}),
    ("BLACKSMITH", None, 4.6, 1.9, 0, "anvil", {}),
    ("BLACKSMITH", "stonecutter", -1.0, -2.4, 180, "block", {}),
    ("COOK", None, -4.2, -3.6, 180, "cauldron", {"sex": "FEMALE"}),
    ("FARMER", None, -1.0, -16.6, 180, None, {}),
    ("REAPER", None, -12.5, -16.2, 180, None, {}),
    ("FARMER", None, -9.0, -16.0, 180, None,
     {"weapon": "SICKLE", "action": "HARVEST", "sex": "FEMALE", "shirt": "DRESS"}),
    ("PEASANT", "clay", 0, -2.9, 180, None, {"weapon": "SHOVEL", "action": "DIG", "hat": "CAP"}),
    ("FISHERMAN", "reed", 0, -3.3, 180, None, {}),
    ("HUNTER", "deer", 0, 0, 0, None, {}),
    ("PEASANT", None, -19, -21.5, 0, None, {"action": "IDLE"}),            # shepherd
    ("SOLDIER", None, .2, -20.5, 0, None, {"action": "GUARD"}),
    ("HALBERDIER", None, 4.4, -20.5, 0, None, {"action": "GUARD"}),
    ("KNIGHT", None, 5.6, -11.7, 0, None, {}),                             # sparring pair
    ("CHAMPION", None, 5.6, -13.4, 180, None, {"action": "BLOCK"}),
    ("MERCHANT", None, -1.4, -2.7, 90, None, {}),
    ("PEASANT", None, .1, -2.7, -90, None,
     {"action": "TALK", "weapon": "NONE", "sex": "FEMALE", "shirt": "DRESS", "hat": "NONE"}),
    ("PRIEST", None, -2.0, 2.2, 180, None, {}),
    ("ROYALTY", None, 1.4, 2.5, 0, None, {"action": "WAVE"}),
    ("PEASANT", None, 2.4, -4.2, 0, None,
     {"age": "CHILD", "action": "CHEER", "weapon": "NONE", "hat": "NONE"}),
]
# preset, changes, road points walked there and back
WALKERS = [
    ("PEASANT", {"weapon": "NONE", "action": "WALK"}, [(2, -18), (3, -8), (0, -2)]),
    ("PEASANT", {"action": "CARRY", "weapon": "NONE", "hat": "COIF"},
     [(13, 15.3), (7, 12), (6.4, 2)]),
    ("MERCHANT", {"action": "WALK"}, [(-23, -11), (-17, -12.5), (-16, -7), (-5, -7)]),
]
# where each tool lands, seen from the worker: (x, y, height)
STRIKE = {"tree": (.40, -.80, 1.1), "iron": (0, -.83, .76), "gold": (0, -.83, .76),
          "stone": (0, -.83, .76), "anvil": (-.39, -.76, .80), "block": (-.39, -.76, .80),
          "cauldron": (-.42, -.64, .62)}
ORE = {"iron": (.33, .09, .03), "gold": (1.0, .62, .07), "stone": (.45, .41, .33)}


def turned(x, y, degrees):
    a = math.radians(degrees)
    return x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)


def spot(job, sites, deer):
    """World position and facing of a standing worker."""
    _, site, x, y, face = job[:5]
    if site == "deer":                        # hunter: 12 m from the deer, aiming at it
        d = math.hypot(*deer)
        x, y = deer[0] * (1 - 12 / d), deer[1] * (1 - 12 / d)
        return x, y, math.degrees(math.atan2(deer[0] - x, y - deer[1]))
    if site:
        sx, sy, angle, _ = sites[site]
        dx, dy = turned(x, y, angle)
        return sx + dx, sy + dy, face + angle
    return x, y, face


def clearings(sites, deer):
    """Places where no random tree may grow."""
    out = [spot(job, sites, deer)[:2] for job in JOBS]
    hx, hy = out[[j[1] for j in JOBS].index("deer")]
    return out + [((hx + deer[0]) / 2, (hy + deer[1]) / 2)]


# ---------------------------------------------------------------- people
def make_crew(characters, seed):
    """Build everyone first, while the scene is light, because rigging is faster then."""
    characters.clear_characters()
    rng = random.Random(seed)
    people = [(job[0], job[6], job, None) for job in JOBS]
    people += [(w[0], w[1], None, w[2]) for w in WALKERS]
    crew = []
    for n, (preset, changes, job, path) in enumerate(people):
        female = changes.get("sex") == "FEMALE"
        looks = dict(
            skin=rng.choice(["FAIR", "FAIR", "OLIVE", "TAN", "DARK"]),
            hair_color=rng.choice(["BLACK", "BROWN", "BROWN", "BLOND", "RED", "GREY"]),
            hair_style=rng.choice(["LONG", "BUN", "PONYTAIL"] if female
                                  else ["SHORT", "SHORT", "MEDIUM", "BALD"]),
            beard=rng.choice(["NONE", "NONE", "SHORT", "LONG"]),
            body=rng.choice(["SLIM", "AVERAGE", "AVERAGE", "STRONG"]),
            expression=rng.choice(["NEUTRAL", "SMILE"]),
            height=rng.uniform(.95, 1.05), face_width=rng.uniform(.92, 1.08),
            jaw=rng.uniform(.88, 1.12), nose=rng.uniform(.55, 1.0), seed=seed + n)
        values = {**DEFAULTS, **characters.BASE, **characters.PRESETS[preset], **looks, **changes}
        name = f"MedievalCharacter_{n + 1}"
        characters.build(SimpleNamespace(**values), name, 0.0, stage=False, animated=True)
        objects = bpy.data.collections[name].objects
        crew.append(SimpleNamespace(
            job=job, path=path, action=values["action"],
            root=next(o for o in objects if o.name.startswith("CharacterRoot")),
            rig=next(o for o in objects if o.type == "ARMATURE")))
    return crew


# ---------------------------------------------------------------- props
def make_prop(b, res, kind, x, y, ground, top, face):
    turn = (0, 0, math.radians(face))
    iron = res.mc.iron(b)
    if kind == "anvil":
        b.rod((x, y, ground), (x, y, ground + top - .16), .46,
              b.mat("Log", (.085, .042, .018), bump=1, scale=20))
        b.box((x, y, ground + top - .08), (.46, .2, .16), iron, turn, bevel=.02)
        b.box((x, y, ground + top - .06), (.66, .09, .07), iron, turn, bevel=.02)
    elif kind == "block":
        b.box((x, y, ground + top / 2), (.62, .55, top),
              b.mat("Cut", (.45, .41, .33), bump=.6, scale=14), turn, bevel=.04)
    elif kind == "cauldron":
        b.ball((x, y, ground + top - .2), (.6, .6, .42), iron)
        for i in range(3):
            a = math.tau * i / 3
            b.rod((x + .5 * math.cos(a), y + .5 * math.sin(a), ground),
                  (x, y, ground + 1.35), .045, iron)
        fire = b.mat("Fire", (1.0, .28, .02), glow=8.0)
        for i in range(7):
            a = math.tau * i / 7
            b.ball((x + .13 * math.cos(a), y + .13 * math.sin(a), ground + .12), (.12, .12, .24), fire)
    elif kind in ORE:
        res.rock(b, (x, y, ground + top - .28), (.72, .62, .86),
                 b.mat("Cliff", (.16, .145, .125), bump=1, scale=7))
        ore = b.mat("Ore", ORE[kind], .4, .0 if kind == "stone" else .8, bump=.7)
        toward = turned(0, -.27, face)        # on the side facing the miner
        for _ in range(6):
            res.rock(b, (x + toward[0] + b.r.uniform(-.16, .16),
                         y + toward[1] + b.r.uniform(-.1, .1),
                         ground + top - b.r.uniform(-.1, .35)), (.15, .15, .13), ore)


# ---------------------------------------------------------------- movement
def walk(person, ground, n):
    """Move a walker along the road and back, at the pace of the walk cycle."""
    path, root = person.path, person.root
    legs = [(a, b, math.dist(a, b)) for a, b in zip(path, path[1:])]
    half = LOOP // 2
    distance = min(sum(leg[2] for leg in legs), .044 * root.scale[0] * half)
    root.animation_data_create().action = bpy.data.actions.new(f"MC_path_{n}")
    heading = None
    frames = sorted(set(range(1, LOOP + 1, 8)) | {half - 5, half + 7, LOOP - 7, LOOP + 1})
    for f in frames:
        back = half < f - 1 < LOOP
        s = remaining = distance * (1 - abs((f - 1) - half) / half)
        for a, b, length in legs:
            if remaining <= length:
                break
            remaining -= length
        t = min(1.0, remaining / length)
        x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
        angle = math.atan2(b[0] - a[0], a[1] - b[1]) + (math.pi if back else 0)
        if heading is not None:               # always turn the short way
            angle += math.tau * round((heading - angle) / math.tau)
        heading = angle
        root.location = (x, y, ground(x, y))
        root.rotation_euler = (0, 0, angle)
        root.keyframe_insert("location", frame=f)
        root.keyframe_insert("rotation_euler", frame=f)


def repeat(rig):
    """Loop a rig's current action over the whole timeline, so lengths can differ."""
    data = rig.animation_data
    if not data or not data.action:
        return
    action = data.action
    length = action.frame_range[1] - action.frame_range[0]
    if length <= 0:
        return
    count = max(1, round(LOOP / length))
    data.action = None
    for track in data.nla_tracks:
        track.mute = True
    strip = data.nla_tracks.new().strips.new(action.name, 1, action)
    strip.repeat = count
    strip.scale = LOOP / (count * length)     # a few percent, so the loop has no jump


def place(b, res, crew, ground, sites, deer, tree):
    """Stand everyone at work, add their props and start all animations."""
    for n, person in enumerate(crew):
        if person.path:
            walk(person, ground, n)
            if person.action == "CARRY":
                sack = b.ball((0, -.36, 1.08), (.52, .34, .38),
                              b.mat("Sack", (.45, .32, .15), bump=.8))
                sack.parent = person.root
            continue
        x, y, face = spot(person.job, sites, deer)
        person.root.location = (x, y, ground(x, y))
        person.root.rotation_euler = (0, 0, math.radians(face))
        kind = person.job[5]
        if not kind:
            continue
        lx, ly, top = STRIKE[kind]
        dx, dy = turned(lx, ly, face)
        px, py = x + dx, y + dy
        if kind != "tree":
            make_prop(b, res, kind, px, py, ground(px, py), top, face)
        elif tree:
            e = bpy.data.objects.new("ChopTree", None)
            e.instance_type, e.instance_collection = "COLLECTION", tree
            e.location = (px, py, ground(px, py) - .04)
            b.col.objects.link(e)
    scene = bpy.context.scene
    for o in scene.objects:                   # villagers and animals
        if o.type == "ARMATURE":
            repeat(o)
    scene.frame_start, scene.frame_end = 1, LOOP
    scene.frame_set(1)


def register():
    pass


def unregister():
    pass
