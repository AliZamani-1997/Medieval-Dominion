"""Medieval animals: sculpted, painted, skinned and animated.
Needs medieval_resource.py, medieval_common.py and medieval_house.py. Animals face -Y."""
bl_info = {"name": "Medieval Animals", "blender": (3, 6, 0),
           "category": "Add Mesh", "location": "View3D > Sidebar > Resources"}

import math
import random
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Quaternion, Euler, noise
from mathutils.bvhtree import BVHTree
from bpy.props import BoolProperty, EnumProperty, IntProperty, PointerProperty

try:
    import medieval_resource as res
except ImportError:
    res = bpy.data.texts["medieval_resource.py"].as_module()

PREFIX = "MedievalResource_animal"
V = Vector
SOFT, HARD, GLOSS = 0, 1, 2


# ================================================================ species
def quad(group, torso, neck, head, front, back, tail, **extra):
    """torso: (y, z, half width, half height); other chains: (y, z, radius);
    front / back: (x, [hip, elbow, wrist, fetlock, toe])."""
    d = dict(body="quad", group=group, torso=torso, neck=neck, head=head, front=front,
             back=back, tail=tail, foot="paw", ears=("point", .1, .05, .8),
             fur=None, horns=None, mane=None, extra=(), eye=(.035, .016, .006), jaw=False)
    d.update(extra)
    return d


def scaled(base, k, width=1.0, legs=1.0, **extra):
    """A new species made from an existing one."""
    d = dict(base)
    low = base["torso"][1][1] - base["torso"][1][3]          # belly height

    def z(v):
        return v * legs if v < low else v + low * (legs - 1)

    d["torso"] = [(y * k, z(h) * k, w * k * width, t * k * width) for y, h, w, t in base["torso"]]
    for key in ("neck", "head", "tail"):
        d[key] = [(y * k, z(h) * k, r * k * width) for y, h, r in base[key]]
    for key in ("front", "back"):
        x, pts = base[key]
        d[key] = (x * k * width, [(y * k, z(h) * k, r * k * width) for y, h, r in pts])
    d["ears"] = (base["ears"][0], base["ears"][1] * k, base["ears"][2] * k, base["ears"][3])
    if base["fur"]:
        d["fur"] = (base["fur"][0] * k, base["fur"][1])
    d.update(extra)
    return d


HORSE = quad(
    "Domestic",
    [(-.50, 1.18, .15, .23), (-.33, 1.14, .24, .33), (0, 1.13, .27, .31),
     (.28, 1.18, .24, .28), (.50, 1.21, .25, .29), (.68, 1.20, .13, .19)],
    [(-.44, 1.22, .21), (-.63, 1.47, .135), (-.77, 1.68, .095)],
    [(-.84, 1.73, .12), (-.97, 1.61, .095), (-1.12, 1.45, .062), (-1.18, 1.38, .064)],
    (.16, [(-.40, 1.12, .14), (-.38, .84, .092), (-.41, .48, .053), (-.41, .16, .042), (-.45, .06, .056)]),
    (.17, [(.50, 1.14, .185), (.40, .84, .12), (.66, .58, .066), (.62, .18, .046), (.58, .06, .056)]),
    [(.70, 1.32, .06), (.82, 1.24, .04), (.88, 1.10, .02)],
    foot="hoof", ears=("point", .17, .075, .85), mane=("long", .30), extra=("tailhair",))

COW = quad(
    "Domestic",
    [(-.55, .98, .19, .28), (-.36, .93, .30, .39), (0, .86, .36, .41),
     (.34, .93, .33, .36), (.60, 1.02, .28, .27), (.73, 1.03, .15, .18)],
    [(-.50, 1.02, .24), (-.72, 1.08, .17), (-.85, 1.15, .13)],
    [(-.93, 1.16, .165), (-1.07, 1.05, .12), (-1.18, .95, .092), (-1.23, .91, .10)],
    (.21, [(-.43, .84, .14), (-.43, .60, .09), (-.45, .34, .058), (-.45, .12, .05), (-.47, .06, .062)]),
    (.22, [(.53, .92, .17), (.44, .64, .115), (.67, .42, .066), (.64, .13, .052), (.61, .06, .062)]),
    [(.76, 1.14, .045), (.86, .92, .028), (.87, .55, .02), (.87, .34, .018)],
    foot="cloven", ears=("leaf", .20, .10, .1), horns="cow", extra=("tailtuft", "udder", "dewlap"))

SHEEP = quad(
    "Domestic",
    [(-.30, .56, .14, .18), (-.16, .55, .22, .24), (.08, .54, .24, .25),
     (.30, .57, .21, .22), (.41, .57, .11, .14)],
    [(-.26, .60, .13), (-.40, .74, .085)],
    [(-.45, .79, .095), (-.54, .73, .072), (-.61, .66, .048), (-.64, .64, .044)],
    (.12, [(-.22, .48, .08), (-.22, .35, .048), (-.23, .20, .027), (-.23, .08, .024), (-.25, .035, .032)]),
    (.13, [(.28, .50, .11), (.22, .36, .065), (.36, .23, .033), (.34, .08, .025), (.32, .035, .032)]),
    [(.43, .62, .06), (.50, .50, .045)],
    foot="cloven", ears=("leaf", .13, .065, -.05), horns="ram", extra=("wool",))

GOAT = quad(
    "Domestic",
    [(-.30, .58, .10, .15), (-.14, .56, .15, .21), (.10, .55, .17, .20),
     (.30, .60, .135, .165), (.39, .61, .075, .10)],
    [(-.25, .63, .11), (-.34, .75, .07), (-.40, .86, .058)],
    [(-.44, .90, .083), (-.53, .83, .062), (-.61, .76, .04), (-.64, .74, .036)],
    (.095, [(-.22, .51, .072), (-.21, .37, .042), (-.23, .21, .023), (-.23, .08, .021), (-.25, .035, .03)]),
    (.105, [(.28, .54, .092), (.21, .39, .056), (.36, .25, .029), (.34, .08, .022), (.32, .035, .03)]),
    [(.39, .68, .035), (.47, .76, .018)],
    foot="cloven", ears=("leaf", .14, .06, -.1), horns="goat", fur=(.045, 1100),
    extra=("beard", "udder"), eye=(.55, .30, .02))

PIG = quad(
    "Domestic",
    [(-.34, .50, .16, .20), (-.18, .48, .24, .27), (.10, .47, .26, .28),
     (.33, .50, .235, .255), (.45, .50, .12, .15)],
    [(-.30, .52, .19), (-.45, .55, .155)],
    [(-.49, .57, .155), (-.59, .52, .115), (-.66, .49, .082), (-.69, .48, .078)],
    (.145, [(-.26, .40, .10), (-.26, .28, .062), (-.27, .16, .042), (-.27, .07, .035), (-.29, .032, .04)]),
    (.155, [(.31, .43, .13), (.26, .29, .08), (.37, .18, .048), (.35, .07, .037), (.33, .032, .04)]),
    [(.47, .58, .022), (.54, .62, .016), (.56, .57, .012), (.53, .55, .01), (.57, .53, .006)],
    foot="cloven", ears=("leaf", .15, .11, .55), extra=("snout",))

BOAR = scaled(
    PIG, 1.08, group="Game", fur=(.07, 2200), ears=("point", .13, .075, .8),
    torso=[(-.38, .58, .17, .26), (-.20, .57, .25, .34), (.10, .52, .23, .29),
           (.34, .52, .20, .24), (.48, .51, .10, .14)],
    head=[(-.54, .60, .155), (-.66, .53, .11), (-.77, .47, .072), (-.81, .46, .068)],
    extra=("snout", "tusks", "bristles"), mane=("ridge", .10))

WOLF = quad(
    "Predator",
    [(-.34, .63, .10, .16), (-.20, .62, .155, .23), (.06, .65, .125, .165),
     (.29, .67, .13, .17), (.41, .66, .075, .10)],
    [(-.30, .70, .14), (-.40, .80, .11), (-.49, .86, .09)],
    [(-.55, .90, .112), (-.64, .86, .068), (-.75, .835, .043), (-.79, .83, .034)],
    (.105, [(-.26, .57, .085), (-.23, .40, .048), (-.26, .17, .029), (-.27, .08, .028), (-.30, .032, .038)]),
    (.115, [(.29, .61, .108), (.19, .42, .068), (.38, .24, .032), (.35, .08, .029), (.32, .032, .038)]),
    [(.42, .70, .05), (.60, .61, .085), (.78, .48, .075), (.91, .38, .018)],
    ears=("point", .15, .10, .9), fur=(.062, 2800), eye=(.75, .42, .02), jaw=True)

FOX = scaled(
    WOLF, .56, legs=.85, ears=("point", .12, .082, .9),
    tail=[(.24, .37, .045), (.38, .33, .088), (.52, .27, .085), (.66, .23, .02)],
    fur=(.05, 1900), eye=(.8, .35, .01))

DOG = scaled(
    WOLF, .74, width=1.04, group="Domestic",
    tail=[(.31, .53, .038), (.43, .60, .036), (.46, .72, .03), (.40, .77, .016)],
    fur=(.026, 2200), eye=(.09, .035, .008), ears=("leaf", .13, .085, -.55),
    head=[(-.405, .68, .092), (-.475, .645, .056), (-.54, .63, .039), (-.565, .628, .032)])

BEAR = quad(
    "Predator",
    [(-.45, .73, .21, .28), (-.24, .76, .33, .40), (.08, .68, .32, .35),
     (.36, .70, .32, .35), (.54, .67, .17, .21)],
    [(-.40, .80, .26), (-.62, .85, .19)],
    [(-.73, .89, .175), (-.85, .83, .12), (-.95, .805, .088), (-.99, .80, .07)],
    (.23, [(-.34, .66, .18), (-.33, .42, .125), (-.38, .18, .095), (-.40, .09, .09), (-.47, .055, .082)]),
    (.24, [(.37, .64, .20), (.29, .42, .14), (.43, .20, .10), (.40, .09, .095), (.31, .055, .082)]),
    [(.55, .74, .06), (.61, .68, .035)],
    ears=("round", .135, .14, .92), fur=(.085, 2600), jaw=True, extra=("claws",))

CAT = quad(
    "Domestic",
    [(-.135, .235, .052, .068), (-.07, .232, .072, .086), (.045, .236, .064, .074),
     (.135, .243, .07, .08), (.18, .24, .043, .05)],
    [(-.12, .26, .058), (-.175, .32, .045)],
    [(-.20, .35, .075), (-.245, .327, .045), (-.262, .322, .026), (-.268, .320, .018)],
    (.046, [(-.11, .21, .037), (-.10, .14, .023), (-.112, .065, .017), (-.114, .037, .017), (-.13, .019, .022)]),
    (.054, [(.125, .225, .052), (.08, .15, .035), (.17, .095, .019), (.15, .037, .018), (.132, .019, .022)]),
    [(.19, .27, .025), (.28, .31, .023), (.33, .42, .021), (.30, .52, .016)],
    ears=("point", .062, .05, .9), fur=(.018, 1500), eye=(.45, .55, .03), jaw=True,
    extra=("whiskers",))

LYNX = scaled(
    CAT, 2.05, width=1.06, legs=1.2, group="Predator",
    tail=[(.38, .57, .048), (.47, .52, .04)], fur=(.04, 2000),
    extra=("whiskers", "eartuft", "ruff"), eye=(.8, .55, .02))

DEER = quad(
    "Game",
    [(-.40, .99, .12, .18), (-.23, .97, .185, .25), (.04, .99, .17, .215),
     (.31, 1.02, .18, .225), (.47, 1.02, .10, .14)],
    [(-.34, 1.04, .14), (-.47, 1.25, .085), (-.57, 1.45, .062)],
    [(-.62, 1.52, .093), (-.72, 1.46, .062), (-.83, 1.39, .037), (-.87, 1.37, .033)],
    (.105, [(-.31, .91, .09), (-.29, .70, .047), (-.32, .40, .027), (-.32, .13, .022), (-.34, .045, .03)]),
    (.115, [(.33, .95, .118), (.23, .70, .066), (.45, .48, .031), (.42, .13, .023), (.39, .045, .03)]),
    [(.48, 1.12, .045), (.57, 1.02, .022)],
    foot="cloven", ears=("leaf", .18, .085, .55), horns="antler", extra=("rump",))

DONKEY = scaled(
    HORSE, .74, legs=.92, width=1.05, ears=("point", .25, .085, .85), mane=("short", .11),
    extra=("tailtuft",))

RABBIT = quad(
    "Game",
    [(-.062, .135, .048, .058), (-.01, .145, .07, .082), (.07, .162, .092, .108),
     (.13, .152, .072, .082)],
    [(-.062, .165, .06), (-.095, .215, .048)],
    [(-.115, .248, .064), (-.165, .232, .044), (-.197, .218, .026), (-.205, .215, .018)],
    (.042, [(-.065, .12, .034), (-.066, .085, .021), (-.075, .048, .015), (-.082, .028, .014), (-.10, .015, .018)]),
    (.070, [(.09, .14, .07), (.025, .075, .045), (.135, .04, .024), (.075, .022, .02), (.0, .017, .022)]),
    [(.17, .17, .036), (.215, .19, .032)],
    ears=("long", .17, .058, .95), fur=(.02, 1800), extra=("whiskers",), gait="hop")


def bird(group, torso, neck, head, beak, leg, **extra):
    """head: (y, z, radius); beak: (length, width, flatness); leg: (x, height, thickness)."""
    d = dict(body="bird", group=group, torso=torso, neck=neck, head=head, beak=beak,
             leg=leg, tail=("short", .12), comb=False, web=False, fur=None)
    d.update(extra)
    return d


CHICKEN = bird(
    "Domestic",
    [(.13, .40, .045, .06), (.06, .36, .105, .11), (-.04, .35, .125, .13), (-.11, .37, .092, .105)],
    [(-.10, .41, .072), (-.16, .51, .042), (-.185, .58, .034)],
    (-.20, .61, .05), (.062, .026, 1.0), (.058, .27, .014), comb=True, tail=("cock", .20))

DUCK = bird(
    "Domestic",
    [(.21, .25, .035, .03), (.09, .22, .11, .095), (-.05, .21, .132, .11), (-.15, .23, .09, .09)],
    [(-.14, .26, .062), (-.185, .35, .038), (-.195, .42, .037)],
    (-.215, .445, .055), (.085, .035, .42), (.062, .15, .016), web=True, tail=("short", .10))

GOOSE = bird(
    "Domestic",
    [(.31, .42, .045, .045), (.15, .38, .15, .135), (-.06, .37, .18, .165), (-.21, .40, .12, .125)],
    [(-.21, .45, .085), (-.31, .60, .044), (-.31, .78, .036)],
    (-.34, .83, .055), (.095, .04, .65), (.082, .27, .022), web=True, tail=("short", .15))

PHEASANT = bird(
    "Game",
    [(.14, .36, .04, .045), (.06, .33, .085, .09), (-.04, .33, .10, .105), (-.11, .35, .072, .082)],
    [(-.10, .38, .058), (-.16, .46, .033), (-.175, .52, .03)],
    (-.19, .545, .044), (.052, .022, .9), (.046, .25, .012), tail=("long", .55))

SPECIES = dict(
    HORSE=HORSE, DONKEY=DONKEY, COW=COW, SHEEP=SHEEP, GOAT=GOAT, PIG=PIG, DOG=DOG, CAT=CAT,
    CHICKEN=CHICKEN, DUCK=DUCK, GOOSE=GOOSE,
    DEER=DEER, BOAR=BOAR, RABBIT=RABBIT, PHEASANT=PHEASANT,
    WOLF=WOLF, FOX=FOX, BEAR=BEAR, LYNX=LYNX)


# ================================================================ coats (linear RGB)
def c(name, base, **kw):
    return dict(name=name, base=base, **kw)


BLACK, WHITE, CREAM = (.012, .010, .009), (.80, .77, .70), (.62, .50, .33)
PINK, TAN = (.62, .25, .20), (.45, .24, .08)

COATS = {
    "HORSE": [
        c("Bay", (.20, .060, .014), socks=BLACK, mane=BLACK, muzzle=(.05, .025, .015), back=(.12, .034, .01)),
        c("Black", (.016, .012, .010), mane=(.006, .005, .005), blaze=WHITE),
        c("Grey", (.45, .45, .44), patch=((.22, .22, .23), 9, .12), mane=(.62, .61, .58), socks=(.12, .12, .12), muzzle=(.08, .07, .07)),
        c("Chestnut", (.30, .080, .012), mane=(.45, .20, .045), blaze=WHITE, socks=(.75, .70, .60)),
        c("Pinto", (.17, .065, .018), patch=(WHITE, 2.6, .08), mane=(.5, .45, .35))],
    "DONKEY": [
        c("Grey", (.17, .15, .13), belly=CREAM, muzzle=(.6, .52, .40), mane=(.03, .025, .02), back=(.11, .095, .085)),
        c("Brown", (.085, .040, .018), belly=CREAM, muzzle=(.55, .45, .32), mane=(.02, .012, .008))],
    "COW": [
        c("Holstein", (.80, .77, .70), patch=(BLACK, 2.3, .03), muzzle=PINK),
        c("Brown", (.19, .060, .018), belly=(.35, .15, .05), muzzle=(.55, .36, .25)),
        c("Red and white", (.28, .060, .015), patch=(WHITE, 2.0, .1), blaze=WHITE, muzzle=PINK),
        c("Highland red", (.36, .11, .020), muzzle=(.22, .10, .07), shag=True),
        c("Black", (.014, .012, .011), muzzle=(.09, .07, .06))],
    "SHEEP": [
        c("White, black face", (.76, .71, .58), face=BLACK, socks=BLACK, sockh=.75),
        c("White", (.80, .76, .65), face=(.68, .52, .40), socks=(.55, .42, .30), sockh=.75),
        c("Brown", (.13, .068, .030), face=(.035, .018, .01), socks=(.035, .018, .01), sockh=.75),
        c("Black", (.022, .018, .016), face=BLACK, socks=BLACK, sockh=.75)],
    "GOAT": [
        c("Brown", (.21, .085, .024), belly=CREAM, socks=BLACK, back=(.06, .025, .01), muzzle=(.5, .4, .28)),
        c("White", (.78, .74, .65), muzzle=PINK),
        c("Black and white", (.018, .014, .012), patch=(WHITE, 4.0, .06), blaze=WHITE)],
    "PIG": [
        c("Pink", (.66, .30, .23), muzzle=(.55, .17, .15)),
        c("Spotted", (.62, .29, .21), patch=((.03, .02, .018), 5.0, .22)),
        c("Black", (.040, .028, .026), muzzle=(.14, .07, .06))],
    "DOG": [
        c("Shepherd", (.34, .17, .045), back=BLACK, muzzle=BLACK, belly=(.55, .38, .18)),
        c("Black and white", (.014, .012, .012), belly=WHITE, chest=WHITE, blaze=WHITE, socks=WHITE, tip=WHITE),
        c("Golden", (.50, .25, .060), belly=(.68, .46, .20)),
        c("Spotted hound", (.76, .72, .62), patch=((.13, .050, .015), 6.0, .1))],
    "CAT": [
        c("Tabby", (.19, .12, .060), stripes=((.020, .014, .010), 120), belly=(.5, .42, .28), muzzle=CREAM),
        c("Ginger", (.55, .20, .024), stripes=((.30, .072, .008), 120), belly=CREAM, muzzle=CREAM),
        c("Black", (.012, .010, .011)),
        c("Calico", (.78, .74, .65), patch=((.45, .15, .018), 11, .1), patch2=(BLACK, 13, .2))],
    "CHICKEN": [
        c("Red", (.33, .080, .012), neck=(.60, .25, .028), wing=(.19, .040, .010), tail=(.012, .045, .030)),
        c("White", (.80, .76, .66), neck=(.82, .78, .68), wing=(.70, .66, .56), tail=(.66, .62, .52)),
        c("Black", (.014, .016, .020), neck=(.020, .032, .035), wing=(.012, .020, .024), tail=(.008, .030, .026)),
        c("Speckled", (.45, .40, .32), neck=(.62, .55, .40), wing=(.25, .22, .18), tail=(.03, .03, .03), speckle=BLACK)],
    "DUCK": [
        c("Mallard", (.27, .23, .18), head=(.008, .13, .055), breast=(.12, .030, .012), wing=(.12, .085, .055), tail=BLACK, beak=(.72, .48, .015), ring=WHITE),
        c("White", (.82, .79, .70), wing=(.74, .71, .62), beak=(.85, .33, .008)),
        c("Brown", (.19, .095, .035), wing=(.12, .055, .022), head=(.13, .065, .028), beak=(.45, .20, .02), speckle=(.04, .02, .01))],
    "GOOSE": [
        c("White", (.82, .80, .73), wing=(.74, .72, .66), beak=(.85, .28, .008)),
        c("Greylag", (.21, .18, .14), belly=(.55, .50, .40), wing=(.12, .10, .08), beak=(.80, .24, .015))],
    "PHEASANT": [
        c("Ringneck", (.36, .095, .014), head=(.006, .060, .080), ring=WHITE, wing=(.27, .15, .060), tail=(.30, .17, .050), speckle=BLACK, beak=(.55, .45, .22), face=(.55, .008, .005))],
    "DEER": [
        c("Red deer", (.25, .080, .016), belly=(.50, .33, .17), rump=(.68, .52, .30), socks=(.10, .040, .012), muzzle=(.055, .028, .018), back=(.14, .042, .010)),
        c("Fallow", (.38, .16, .040), belly=CREAM, rump=WHITE, spots=((.78, .70, .52), 150), back=(.20, .075, .020), muzzle=(.10, .06, .04)),
        c("Winter", (.14, .085, .050), belly=(.38, .30, .22), rump=(.62, .52, .36), socks=(.07, .04, .025))],
    "BOAR": [
        c("Dark", (.050, .029, .018), back=(.016, .010, .008), muzzle=(.11, .060, .048), socks=BLACK),
        c("Grizzled", (.13, .095, .065), back=(.040, .027, .018), muzzle=(.14, .08, .06), socks=(.02, .014, .01))],
    "RABBIT": [
        c("Wild brown", (.25, .15, .070), belly=(.72, .65, .50), back=(.12, .068, .030), tip=WHITE),
        c("Grey", (.27, .26, .25), belly=WHITE, tip=WHITE),
        c("White", (.84, .81, .75), muzzle=(.70, .42, .36))],
    "WOLF": [
        c("Grey", (.23, .21, .18), back=(.045, .040, .037), belly=(.62, .55, .43), muzzle=(.55, .47, .35), socks=(.45, .37, .24)),
        c("Black", (.022, .020, .020), back=(.008, .008, .008), belly=(.070, .062, .055)),
        c("Arctic", (.78, .76, .70), back=(.50, .48, .44)),
        c("Timber", (.29, .17, .065), back=(.055, .033, .018), belly=(.66, .54, .34), muzzle=(.55, .42, .24))],
    "FOX": [
        c("Red", (.55, .145, .008), chest=(.82, .76, .62), belly=(.82, .76, .62), muzzle=(.82, .76, .62), socks=(.025, .014, .010), sockh=.55, tip=WHITE),
        c("Silver", (.040, .038, .040), back=(.015, .014, .016), chest=(.16, .15, .15), tip=WHITE),
        c("Arctic", (.80, .79, .74))],
    "BEAR": [
        c("Brown", (.095, .040, .013), muzzle=(.33, .18, .068), back=(.070, .028, .009)),
        c("Black", (.014, .011, .010), muzzle=(.24, .13, .055)),
        c("Cinnamon", (.27, .095, .020), muzzle=(.45, .24, .085), socks=(.09, .030, .008))],
    "LYNX": [
        c("Spotted", (.42, .23, .075), belly=(.75, .67, .48), muzzle=(.75, .67, .48), spots=((.055, .027, .010), 260), tip=BLACK),
        c("Winter", (.35, .29, .21), belly=(.78, .73, .62), muzzle=(.76, .70, .58), spots=((.11, .08, .05), 160), tip=BLACK)],
}


# ================================================================ geometry
def clamp(x, a=0.0, b=1.0):
    return min(b, max(a, x))


def smooth(a, b, x):
    t = clamp((x - a) / (b - a))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def shade(col, k):
    return tuple(clamp(v * k) for v in col)


def ico(level):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=level, radius=1)
    bm.verts.ensure_lookup_table()
    out = ([v.co.copy() for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
    bm.free()
    return out


ICO = {n: ico(n) for n in (1, 2, 3)}


class Geo:
    """Collects every part of one animal, so it becomes a single skinned mesh."""

    def __init__(self):
        self.verts, self.faces, self.cols, self.wts, self.mats = [], [], [], [], []
        self.norms = {}                        # vertex -> normal of the skin below

    def add(self, verts, faces, col, w, mat=SOFT, normal=None):
        """col: one colour or one per vertex. w: bone name, weight dict or one per vertex."""
        n = len(self.verts)
        count = len(verts)
        self.verts += [V(v) for v in verts]
        if normal:
            self.norms.update((n + i, normal) for i in range(count))
        self.cols += list(col) if isinstance(col, list) else [col] * count
        if isinstance(w, str):
            w = {w: 1.0}
        self.wts += w if isinstance(w, list) else [w] * count
        for f in faces:
            f = [i + n for i in f]
            if normal:                        # locks and feathers must face away from the skin
                a = self.verts[f[0]]
                if (self.verts[f[1]] - a).cross(self.verts[f[2]] - a).dot(normal) < 0:
                    f.reverse()
            self.faces.append(f)
        self.mats += [mat] * len(faces)

    def ball(self, p, size, col, w, mat=HARD, level=2, rot=None):
        verts, faces = ICO[level]
        size = V((size,) * 3) if isinstance(size, (int, float)) else V(size)
        out = []
        for v in verts:
            q = V((v.x * size.x, v.y * size.y, v.z * size.z))
            if rot:
                q.rotate(rot)
            out.append(V(p) + q)
        self.add(out, faces, col, w, mat)

    def tube(self, pts, radii, col, w, mat=HARD, sides=8, ridge=0.0):
        pts = [V(p) for p in pts]
        verts, faces, cols, wts = [], [], [], []
        side = None
        for i, (p, r) in enumerate(zip(pts, radii)):
            axis = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            side = axis.orthogonal().normalized() if side is None else \
                (side - axis * side.dot(axis)).normalized()
            up = axis.cross(side)
            rr = r * (1 + ridge * (i % 2))
            for k in range(sides):
                a = math.tau * k / sides
                verts.append(p + (side * math.cos(a) + up * math.sin(a)) * rr)
                cols.append(col[i] if isinstance(col, list) else col)
                wts.append(w[i] if isinstance(w, list) else w)
        for i in range(len(pts) - 1):
            for k in range(sides):
                j = (k + 1) % sides
                faces.append((i * sides + k, i * sides + j, (i + 1) * sides + j, (i + 1) * sides + k))
        faces.append(tuple(range(sides))[::-1])
        faces.append(tuple(range((len(pts) - 1) * sides, len(pts) * sides)))
        wts = [{x: 1.0} if isinstance(x, str) else x for x in wts]
        self.add(verts, faces, cols, wts, mat)

    def leaf(self, pts, widths, up, col, w, mat=SOFT, tip=None, normal=None):
        """Flat strip with a slight crease: feathers, hair locks."""
        pts, up = [V(p) for p in pts], V(up).normalized()
        verts, cols = [], []
        for i, (p, wide) in enumerate(zip(pts, widths)):
            axis = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
            side = axis.cross(up)
            side = side.normalized() if side.length > 1e-6 else axis.orthogonal().normalized()
            crease = up * wide * .18
            verts += [p - side * wide / 2, p + crease, p + side * wide / 2]
            k = i / max(1, len(pts) - 1)
            cc = mix(col, tip, k) if tip else col
            cols += [shade(cc, .92), cc, shade(cc, 1.06)]
        faces = []
        for i in range(len(pts) - 1):
            a = i * 3
            faces += [(a, a + 1, a + 4, a + 3), (a + 1, a + 2, a + 5, a + 4)]
        self.add(verts, faces, cols, w, mat, normal)


# ================================================================ organic body
class Blob:
    """Body described by many ellipsoids, each belonging to a bone."""

    def __init__(self):
        self.balls = []                        # centre, radii, bone

    def ball(self, p, radii, bone):
        radii = V((radii,) * 3) if isinstance(radii, (int, float)) else V(radii)
        self.balls.append((V(p), radii, bone))

    def chain(self, pts, radii, bones, step=.28):
        """radii: number or (x, y, z) per point; bones: one per segment."""
        for i, (p, q) in enumerate(zip(pts, pts[1:])):
            a, b = radii[i], radii[i + 1]
            a = V((a,) * 3) if isinstance(a, (int, float)) else V(a)
            b = V((b,) * 3) if isinstance(b, (int, float)) else V(b)
            p, q = V(p), V(q)
            n = max(2, int((q - p).length / max(min(min(a), min(b)) * step, 1e-4)) + 1)
            for k in range(n + 1):
                t = k / n
                self.ball(p.lerp(q, t), a.lerp(b, t), bones[i])

    def mesh(self, voxel, target):
        """Fuse the ellipsoids into one smooth skin of about `target` triangles."""
        out_v, out_f = [], []
        for p, r, _ in self.balls:
            verts, faces = ICO[3 if max(r) > .07 else 2]
            n = len(out_v)
            out_v += [(p.x + v.x * r.x, p.y + v.y * r.y, p.z + v.z * r.z) for v in verts]
            out_f += [[i + n for i in f] for f in faces]
        mesh = bpy.data.meshes.new("Blob")
        mesh.from_pydata(out_v, [], out_f)
        obj = bpy.data.objects.new("Blob", mesh)
        bpy.context.scene.collection.objects.link(obj)
        remesh = obj.modifiers.new("Remesh", "REMESH")
        remesh.mode, remesh.voxel_size = "VOXEL", voxel
        sm = obj.modifiers.new("Smooth", "SMOOTH")
        sm.factor, sm.iterations = .5, 9

        def evaluate():
            deps = bpy.context.evaluated_depsgraph_get()
            return bpy.data.meshes.new_from_object(obj.evaluated_get(deps))

        fused = evaluate()                    # remesh once, then thin out the result
        tris = sum(len(p.vertices) - 2 for p in fused.polygons)
        obj.modifiers.clear()
        obj.data = fused
        dec = obj.modifiers.new("Decimate", "DECIMATE")
        dec.ratio = min(1.0, target / max(1, tris))
        done = evaluate()
        verts = [v.co.copy() for v in done.vertices]
        normals = [v.normal.copy() for v in done.vertices]
        faces = [list(p.vertices) for p in done.polygons]
        bpy.data.objects.remove(obj, do_unlink=True)
        for temp in (mesh, fused, done):
            bpy.data.meshes.remove(temp)
        return verts, normals, faces

    def weights(self, verts, soft):
        """Weights from the distance to each bone's ellipsoids."""
        pts = np.array(verts)
        names = sorted({b for _, _, b in self.balls})
        dist = np.empty((len(pts), len(names)))
        for j, name in enumerate(names):
            balls = [(p, r) for p, r, b in self.balls if b == name]
            best = np.full(len(pts), 1e9)
            for p, r in balls:
                d = (np.linalg.norm((pts - np.array(p)) / np.array(r), axis=1) - 1) * min(r)
                np.minimum(best, d, out=best)
            dist[:, j] = best
        w = np.exp(-(dist - dist.min(axis=1, keepdims=True)) / soft)
        out = []
        for row in w:
            top = [(names[j], row[j]) for j in np.argsort(row)[::-1][:3] if row[j] > .04]
            total = sum(v for _, v in top)
            out.append({n: float(v / total) for n, v in top})
        return out


class Surface:
    """Ray and sampling queries on a finished skin."""

    def __init__(self, verts, normals, faces, wts, cols):
        self.verts, self.normals, self.faces, self.wts, self.cols = verts, normals, faces, wts, cols
        self.tree = BVHTree.FromPolygons(verts, faces)
        areas = []
        for f in faces:
            a = verts[f[0]]
            areas.append(sum(((verts[f[i]] - a).cross(verts[f[i + 1]] - a)).length
                             for i in range(1, len(f) - 1)))
        self.areas = areas

    def hit(self, origin, direction):
        """(point, normal, face index) of the first hit, or None."""
        p, n, i, _ = self.tree.ray_cast(V(origin), V(direction).normalized())
        return None if p is None else (p, n, i)

    def near(self, p):
        q, n, i, _ = self.tree.find_nearest(V(p))
        return q, n, i

    def weight_at(self, face):
        return self.wts[self.faces[face][0]]

    def color_at(self, face):
        f = self.faces[face]
        return tuple(sum(self.cols[i][k] for i in f) / len(f) for k in range(3))

    def samples(self, r, count):
        for i in r.choices(range(len(self.faces)), weights=self.areas, k=count):
            f = self.faces[i]
            j = r.randrange(1, len(f) - 1)
            a, b = r.random(), r.random()
            if a + b > 1:
                a, b = 1 - a, 1 - b
            p0, p1, p2 = self.verts[f[0]], self.verts[f[j]], self.verts[f[j + 1]]
            n = (self.normals[f[0]] + self.normals[f[j]] + self.normals[f[j + 1]]).normalized()
            yield p0 + (p1 - p0) * a + (p2 - p0) * b, n, i


# ================================================================ painting
class Painter:
    """Colour of every skin vertex from the coat description."""

    def __init__(self, coat, r, info):
        self.coat, self.info = coat, info
        self.off = V([r.uniform(-30, 30) for _ in range(3)])
        self.off2 = V([r.uniform(-30, 30) for _ in range(3)])

    def __call__(self, p, n, bone):
        k, i = self.coat, self.info
        h, col = i["h"], k["base"]
        leg = bone[:2] in ("f_", "b_", "le")
        head = bone in ("head", "jaw")
        torso = bone in ("hips", "spine", "chest", "neck")
        wob = noise.noise(p / h * 7 + self.off)

        def put(key, amount):
            nonlocal col
            if key in k and amount > 0:
                col = mix(col, k[key], clamp(amount))

        if torso or bone.startswith("tail"):
            put("back", smooth(.35, .95, n.z + wob * .25))
        if "belly" in k:
            put("belly", smooth(.05, -.65, n.z + wob * .2) * (0 if head else 1))
            if leg and p.x * n.x < 0:
                put("belly", smooth(.3 * h, .55 * h, p.z) * .8)
            if head:
                put("belly", smooth(-.1, -.7, n.z))
        if "stripes" in k:
            color, freq = k["stripes"]
            f = freq * .42 / i["scale"]
            wave = math.sin((p.y if not leg else p.z) * f + wob * 3 + abs(p.x) * 9)
            col = mix(col, color, smooth(.35, .75, wave) * smooth(-.5, .1, n.z))
        for key in ("patch", "patch2"):
            if key in k:
                color, freq, level = k[key]
                off = self.off if key == "patch" else self.off2
                v = noise.noise(p * freq + off) + .25 * noise.noise(p * freq * 3 + off)
                col = mix(col, color, smooth(level - .04, level + .04, v))
        if "spots" in k and (torso or leg and p.z > .4 * h):
            color, freq = k["spots"]
            v = noise.noise(p * freq * .13 / i["scale"] + self.off2)
            col = mix(col, color, smooth(.36, .50, v) * smooth(-.6, 0, n.z))
        if "chest" in k and bone in ("chest", "neck", "head", "jaw"):
            put("chest", smooth(.15, -.45, n.y * .75 + n.z + wob * .2) * (1 if not head else .6))
        if "rump" in k and bone in ("hips", "tail1"):
            put("rump", smooth(.35, .75, n.y + wob * .2) * smooth(.62 * h, .78 * h, p.z))
        if "face" in k and head:
            col = k["face"]
        if "blaze" in k and head and n.z > -.2:
            put("blaze", smooth(i["head_r"] * .42, i["head_r"] * .2, abs(p.x) + wob * .02 * h)
                * smooth(.4, -.1, n.y + n.z * -.3))
        if "muzzle" in k and bone in ("head", "jaw"):
            d = (p - i["muzzle"]).length
            put("muzzle", smooth(i["muzzle_r"], i["muzzle_r"] * .55, d))
        if "socks" in k and leg:
            top = h * k.get("sockh", .36)
            put("socks", smooth(top + .06 * h, top - .06 * h, p.z + wob * .06 * h))
        if "tip" in k and bone.startswith("tail"):
            put("tip", smooth(i["tail_tip"] * .65, i["tail_tip"] * .45, (p - i["tail_end"]).length))
        if "speckle" in k and torso:
            v = noise.noise(p * 55 + self.off)
            col = mix(col, k["speckle"], smooth(.3, .45, v) * .8)
        return shade(col, 1 + .14 * noise.noise(p / h * 17 + self.off) + .07 * noise.noise(p / h * 60))


# ================================================================ quadrupeds
HORN, HOOF, SKIN_DARK = (.50, .40, .24), (.022, .017, .013), (.015, .010, .009)
MOUTH, TOOTH = (.13, .012, .012), (.78, .72, .56)
EARS = {"point": (.72, 1.0, .92, .72, .48, .24, .02), "round": (.8, 1.0, 1.05, 1.0, .85, .58, .08),
        "leaf": (.36, .74, 1.0, .96, .76, .46, .04), "long": (.42, .70, .95, 1.0, .90, .66, .08)}


def eye(g, surf, r, side, skull, hr, size, iris, lid_colour=None):
    """Eyeball set into the skin, with pupil, glint and upper lid."""
    hit = surf.hit((side * 3, skull.y - hr * .45, skull.z + hr * .22), (-side, 0, 0))
    if not hit:
        return skull
    p, n, face = hit
    n = (n + V((0, -.35, 0))).normalized()
    c = p - n * size * .42
    g.ball(c, size, iris, "head", GLOSS)
    turn = n.to_track_quat("Z", "Y")
    g.ball(c + n * size * .80, (size * .58, size * .62, size * .28), (.002, .002, .002), "head",
           GLOSS, rot=turn)
    g.ball(c + n * size * 1.02 + V((0, -size * .25, size * .30)), size * .13, (1, 1, 1), "head",
           GLOSS, 1)
    front = (V((0, -1, 0)) - n * -n.y).normalized()
    up = V((0, 0, 1)) - n * n.z
    up.normalize()
    lid = lid_colour or shade(surf.color_at(face), .55)
    arc = [c + n * size * .55 + front * math.cos(a) * size * 1.08 + up * math.sin(a) * size * .98
           for a in (math.pi * i / 8 for i in range(9))]
    g.tube(arc, [size * k for k in (.08, .17, .22, .26, .26, .26, .22, .17, .08)], lid, "head",
           SOFT, 6)
    return c


def ear(g, base, direction, length, width, kind, colour, inner, bone):
    d = V(direction).normalized()
    facing = V((0, -1, 0)) - d * -d.y
    facing.normalize()
    across = d.cross(facing).normalized()
    profile = EARS[kind]
    for depth, col, shrink in ((0.0, colour, 1.0), (.10, inner, .70)):
        verts, faces, cols = [], [], []
        for i, k in enumerate(profile):
            u = i / (len(profile) - 1)
            for j in range(7):
                v = j / 3 - 1
                cup = (v * v - .75) * width * .34 * k
                p = V(base) + d * (length * u * (1 if depth == 0 else .93)) \
                    + across * (v * width / 2 * k * shrink) + facing * (cup + depth * width * (1 - v * v) * k)
                verts.append(p)
                cols.append(shade(col, .75 if depth and u < .3 else 1))
        for i in range(len(profile) - 1):
            for j in range(6):
                a = i * 7 + j
                faces.append((a, a + 1, a + 8, a + 7))
        g.add(verts, faces, cols, bone, SOFT)


def path_point(pts, t):
    """Point and segment index at fraction t of a polyline."""
    lengths = [(q - p).length for p, q in zip(pts, pts[1:])]
    d = clamp(t) * sum(lengths)
    for i, ln in enumerate(lengths):
        if d <= ln or i == len(lengths) - 1:
            return pts[i].lerp(pts[i + 1], clamp(d / max(ln, 1e-6))), i
        d -= ln


def strand(g, r, start, mid, end, width, colour, bone, up=(1, 0, 0)):
    k = r.uniform(.75, 1.25)
    g.leaf([start, mid, end], [width, width * .85, width * .08], up, shade(colour, k), bone,
           tip=shade(colour, k * 1.25))


def jit(r, a):
    return V((r.uniform(-a, a), r.uniform(-a, a), r.uniform(-a, a)))


def fur(g, surf, r, count, length, info, eyes):
    """Small tapered locks lying along the skin."""
    h, tip = info["h"], info["muzzle"]
    for p, n, face in surf.samples(r, count):
        w = surf.weight_at(face)
        bone = max(w, key=w.get)
        leg = bone[:2] in ("f_", "b_")
        if (p - tip).length < info["head_r"] * 1.15 or p.z < h * (.16 if leg else .08):
            continue
        if any((p - e).length < info["eye"] * 2.6 for e in eyes):
            continue
        ln = length * r.uniform(.6, 1.3)
        if leg:
            flow, ln = V((0, .25, -1)), ln * .55
        elif bone in ("head", "jaw"):
            flow, ln = (p - tip).normalized() + V((0, 0, -.25)), ln * .5
        elif bone.startswith("tail"):
            flow, ln = info["tail_end"] - info["tail_start"] + V((0, 0, -.1)), ln * 1.6
        elif bone == "neck":
            flow, ln = V((0, .6, -.8)), ln * 1.15
        else:
            flow = V((0, 1, -.55))
        flow = flow - n * flow.dot(n)
        if flow.length < 1e-5:
            flow = n.orthogonal()
        d = (flow.normalized() * .96 + n * r.uniform(.12, .30)).normalized()
        side = d.cross(n)
        side = side.normalized() * ln * .19 if side.length > 1e-5 else d.orthogonal() * ln * .17
        base = p - n * ln * .06
        col = shade(surf.color_at(face), r.uniform(.94, 1.07))
        g.add([base - side, base + n * ln * .10, base + side, base + d * ln],
              [(0, 1, 3), (1, 2, 3)], [col, col, col, shade(col, 1.1)], w, SOFT, n)


def build_quad(g, sp, coat, r, o):
    male, young, high = o["male"], o["young"], o["high"]
    girth = r.uniform(.95, 1.08)
    sq = .86 if young else 1.0                       # young animals are short and big-headed
    big = 1.14 if male and not young else 1.0
    torso = [(V((0, y * sq, z)), V((w * girth, min(w, t) * .9, t * girth)))
             for y, z, w, t in sp["torso"]]
    neck = [V((0, y, z)) for y, z, _ in sp["neck"]]
    nr = [rad * big for _, _, rad in sp["neck"]]
    if len(neck) == 2:
        neck.insert(1, neck[0].lerp(neck[1], .5))
        nr.insert(1, (nr[0] + nr[1]) / 2 * .93)
    shift = V((0, neck[0].y * (sq - 1), 0))
    neck = [p + shift for p in neck]
    head = [V((0, y, z)) + shift for y, z, _ in sp["head"]]
    hr_list = [rad for _, _, rad in sp["head"]]
    if young:
        root_p = neck[-1]
        head = [root_p + (p - root_p) * 1.18 for p in head]
        hr_list = [v * 1.22 for v in hr_list]
    skull, tip, hr, mr = head[0], head[-1], hr_list[0], hr_list[-1]
    tail = [V((0, y * sq, z)) for y, z, _ in sp["tail"]]
    tr = [rad for _, _, rad in sp["tail"]]
    h = neck[0].z
    ys = [p.y for p, _ in torso]
    y0, y1 = min(ys), max(ys)
    s1, s2 = y0 + (y1 - y0) * .36, y0 + (y1 - y0) * .68

    def z_at(y):
        for (p, _), (q, _) in zip(torso, torso[1:]):
            if p.y <= y <= q.y:
                return p.lerp(q, (y - p.y) / (q.y - p.y)).z
        return torso[0][0].z

    def torso_bone(p):
        return "chest" if p.y < s1 else "spine" if p.y < s2 else "hips"

    bones = {"root": (None, V((0, 0, 0)), V((0, 0, h * .12))),
             "hips": ("root", V((0, y1 * .75, z_at(y1 * .75))), V((0, s2, z_at(s2)))),
             "spine": ("hips", V((0, s2, z_at(s2))), V((0, s1, z_at(s1)))),
             "chest": ("spine", V((0, s1, z_at(s1))), neck[0]),
             "neck1": ("chest", neck[0], neck[1]), "neck": ("neck1", neck[1], neck[2]),
             "head": ("neck", neck[2], tip)}

    blob = Blob()
    for (p, a), (q, b) in zip(torso, torso[1:]):
        blob.chain([p, q], [a, b], ["x"], .2)
    blob.balls = [(p, rad, torso_bone(p)) for p, rad, _ in blob.balls]
    neck_r = [(v * .80, v, v) for v in nr]
    blob.chain(neck, neck_r, ["neck1", "neck"])
    blob.chain([neck[2], skull], [neck_r[2], (hr * .9, hr, hr)], ["neck"])
    blob.chain(head, [(v * .90, v, v * (.82 if sp["jaw"] else 1)) for v in hr_list], ["head"] * len(head))
    for side in (-1, 1):                     # brow and cheek
        blob.ball(skull + V((side * hr * .45, -hr * .35, hr * .28)), hr * .5, "head")
        blob.ball(skull + V((side * hr * .40, -hr * .15, -hr * .30)), hr * .58, "head")

    nt = len(tail) - 1
    tb = [f"tail{1 + min(2, i * 3 // nt)}" for i in range(nt)]
    blob.chain(tail, tr, tb)
    prev = "hips"
    for name in sorted(set(tb)):
        ids = [i for i, b in enumerate(tb) if b == name]
        bones[name] = (prev, tail[ids[0]], tail[ids[-1] + 1])
        prev = name

    legs = []
    for pre, parent, key in (("f", "chest", "front"), ("b", "hips", "back")):
        x, pts = sp[key]
        for suf, side in (("L", -1), ("R", 1)):
            pp = [V((side * x * (.82 if i == 0 else 1), y * sq, z)) for i, (y, z, _) in enumerate(pts)]
            rr = [rad * (1.18 if young and i else 1.0) for i, (_, _, rad) in enumerate(pts)]
            up, low, foot = (f"{pre}_{n}.{suf}" for n in ("up", "low", "foot"))
            blob.chain(pp, [(rr[0] * .75, rr[0], rr[0])] + rr[1:], [up, low, foot, foot])
            blob.ball(pp[0].lerp(pp[1], .28), (rr[0] * .72, rr[0] * 1.15, rr[0] * 1.3), up)
            for i in (1, 2, 3):                  # joints
                blob.ball(pp[i] + V((0, rr[i] * (.18 if i < 3 else 0), 0)), rr[i] * 1.14,
                          (up, low, foot)[i - 1])
            bones[up] = (parent, pp[0], pp[1])
            bones[low] = (up, pp[1], pp[2])
            bones[foot] = (low, pp[2], pp[4])
            legs.append((foot, side, pp[4], rr[4], rr[3]))

    k = h / .62
    if "wool" in sp["extra"]:
        shell = [(p, rad, b) for p, rad, b in blob.balls if b in ("hips", "spine", "chest", "neck1")]
        for _ in range(1100):
            p, rad, b = r.choice(shell)
            d = V((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 1))).normalized()
            if d.z < -.75:
                continue
            blob.ball(p + V((d.x * rad.x, d.y * rad.y, d.z * rad.z)) * .98,
                      r.uniform(.022, .036) * k * (.7 if young else 1), b)
        for i in range(14):                       # top knot
            blob.ball(skull + V((r.uniform(-.6, .6) * hr, r.uniform(-.1, .7) * hr, hr * .75)),
                      hr * r.uniform(.22, .34), "head")
    if "dewlap" in sp["extra"]:
        blob.chain([neck[0] + V((0, -.02, -nr[0])), neck[2] + V((0, .05, -nr[2] * 1.2))],
                   [(.04 * k / 2, .09, .10), (.02, .05, .05)], ["neck1"], .5)
    if "bristles" in sp["extra"]:
        blob.ball(torso[1][0] + V((0, 0, torso[1][1].z * .45)), torso[1][1] * .75, "chest")

    min_r = min(min(v[4] for v in legs) * 1.1, hr)
    voxel = max(.0025, min(h / (95 if high else 60), min_r * (.55 if high else .8)))
    verts, normals, faces = blob.mesh(voxel, 15000 if high else 4000)
    wts = blob.weights(verts, h * .022)
    info = dict(h=h, head_r=hr, muzzle=tip, muzzle_r=(tip - skull).length * .66, scale=h,
                eye=hr * (.23 if young else .18), tail_start=tail[0], tail_end=tail[-1],
                tail_tip=sum((q - p).length for p, q in zip(tail, tail[1:])))
    paint = Painter(coat, r, info)
    cols = [paint(p, n, max(w, key=w.get)) for p, n, w in zip(verts, normals, wts)]
    g.add(verts, faces, cols, wts, SOFT)
    surf = Surface(verts, normals, faces, wts, cols)

    def tone(p, bone):
        return paint(V(p), V((0, -1, 0)), bone)

    # ---- face
    size = info["eye"]
    eyes = [eye(g, surf, r, s, skull, hr, size, sp["eye"]) for s in (-1, 1)]
    face_dir = (tip - skull).normalized()
    nose_col = coat.get("nose", SKIN_DARK)
    if "snout" in sp["extra"]:
        disc = coat.get("muzzle", shade(coat["base"], .8))
        g.tube([tip + face_dir * mr * .55, tip + face_dir * mr * 1.15], [mr * .96, mr * 1.04],
               disc, "head", SOFT, 16)
        for s in (-1, 1):
            g.ball(tip + face_dir * mr * 1.14 + V((s * mr * .42, 0, 0)), (mr * .2, mr * .1, mr * .3),
                   SKIN_DARK, "head", rot=face_dir.to_track_quat("-Y", "Z"))
    elif sp["foot"] == "paw":
        g.ball(tip + face_dir * mr * .72 + V((0, 0, mr * .18)), (mr * .56, mr * .42, mr * .40),
               nose_col, "head", GLOSS)
    else:
        for s in (-1, 1):
            hit = surf.hit(tip + face_dir * 2 + V((s * mr * .5, 0, mr * .15)), -face_dir)
            if hit:
                g.ball(hit[0], (mr * .17, mr * .13, mr * .26), SKIN_DARK, "head")
    mouth = []
    for i in range(7):
        t = i / 6
        p = tip.lerp(skull, .05 + .55 * t) + V((0, 0, -mr * (.42 + .25 * t)))
        mouth.append(p)
    if sp["jaw"]:
        a = skull + V((0, -hr * .15, -hr * .55))
        b = tip + V((0, mr * .15, -mr * .80))
        jaw_pts = [a, a.lerp(b, .5), b]
        radii = [hr * .48, mr * .80, mr * .48]
        g.tube(jaw_pts, radii, [tone(p, "jaw") for p in jaw_pts], "jaw", SOFT, 10)
        g.tube([p + V((0, 0, rad * .72)) for p, rad in zip(jaw_pts, radii)],
               [rad * .55 for rad in radii], MOUTH, "jaw", SOFT, 8)
        bones["jaw"] = ("head", a, b)
        for s in (-1, 1):
            for t, ln in ((.68, .38), (.82, .72), (.94, .30)):
                p = a.lerp(b, t) + V((s * mr * .48, 0, mr * .40))
                g.tube([p, p + V((0, 0, mr * ln))], [mr * .12, mr * .01], TOOTH, "jaw", HARD, 5)
                q = a.lerp(b, t - .07) + V((s * mr * .56, 0, mr * 1.05))
                g.tube([q, q + V((0, 0, -mr * ln))], [mr * .12, mr * .01], TOOTH, "head", HARD, 5)
    else:
        for s in (-1, 1):
            line = []
            for p in mouth:
                hit = surf.hit((s * 3, p.y, p.z), (-s, 0, 0))
                if hit:
                    line.append(hit[0] + V((s * mr * .02, 0, 0)))
            if len(line) > 2:
                g.tube(line, [mr * .055] * len(line), shade(SKIN_DARK, 1.5), "head", SOFT, 5)

    # ---- ears
    kind, elen, ewid, lift = sp["ears"]
    if young:
        elen, ewid = elen * 1.05, ewid * 1.1
    for suf, s in (("L", -1), ("R", 1)):
        up = kind in ("point", "long", "round")
        x, y = s * hr * (.62 if up else .80), skull.y + hr * .22
        hit = surf.hit((x, y, skull.z + 3), (0, 0, -1)) if up else \
            surf.hit((s * 3, y, skull.z + hr * .42), (-s, 0, 0))
        base = hit[0] - hit[1] * ewid * .18 if hit else skull + V((x, 0, hr * .7))
        d = V((s * (1 - lift * .72), .12, lift))
        col = coat.get("face", coat.get("ears", tone(base, "head")))
        inner = mix(col, (.55, .22, .18), .55)
        ear(g, base, d, elen, ewid, kind, col, inner, "ear." + suf)
        bones["ear." + suf] = ("head", base, base + d.normalized() * elen)
        end = base + d.normalized() * elen * .9
        if "eartuft" in sp["extra"]:
            for _ in range(14):
                strand(g, r, end, end + V((s * .015, 0, .04)) + jit(r, .006),
                       end + V((s * .02, .01, .09)) + jit(r, .012), .012, BLACK, "ear." + suf)

    # ---- feet
    for foot, s, toe, rad, ankle in legs:
        hoof_col = coat.get("hoof", HOOF)
        if sp["foot"] == "hoof":
            g.tube([(toe.x, toe.y - rad * .20, .001), (toe.x, toe.y - rad * .10, rad * .45),
                    (toe.x, toe.y + rad * .12, toe.z + rad * .55)],
                   [rad * 1.34, rad * 1.22, rad * .98], hoof_col, foot, HARD, 14)
        elif sp["foot"] == "cloven":
            for d in (-1, 1):
                g.tube([(toe.x + d * rad * .52, toe.y - rad * .50, .001),
                        (toe.x + d * rad * .46, toe.y - rad * .22, rad * .65),
                        (toe.x + d * rad * .32, toe.y + rad * .10, toe.z + rad * .60)],
                       [rad * .50, rad * .66, rad * .56], hoof_col, foot, HARD, 8)
            for d in (-1, 1):                    # dew claws
                g.ball((toe.x + d * rad * .45, toe.y + ankle * 1.1, toe.z + rad * 1.1), rad * .24,
                       hoof_col, foot, level=1)
        else:
            col = tone((toe.x, toe.y, toe.z), foot)
            for i, d in enumerate((-.78, -.28, .28, .78)):
                fwd = rad * (.95 if i in (1, 2) else .72)
                p = V((toe.x + d * rad, toe.y - fwd, rad * .46))
                g.ball(p, (rad * .34, rad * .50, rad * .44), col, foot, SOFT)
                claw = rad * (.85 if "claws" in sp["extra"] else .38)
                q = p + V((0, -rad * .40, rad * .08))
                g.tube([q, q + V((0, -claw * .7, -claw * .15)), q + V((0, -claw, -rad * .42))],
                       [rad * .10, rad * .07, rad * .005], shade(SKIN_DARK, 2), foot, HARD, 5)

    extras(g, surf, r, sp, coat, o, bones, dict(neck=neck, nr=nr, skull=skull, tip=tip, hr=hr,
                                                mr=mr, tail=tail, torso=torso, h=h, big=big))

    fur_spec = sp["fur"]
    if coat.get("shag"):
        fur_spec = (.15, 3200)
    if fur_spec:
        length, count = fur_spec
        length *= .6 if young else 1
        fur(g, surf, r, count if high else count // 4, length * (1 if high else 1.6), info, eyes)
    info["width"] = max(a.x for _, a in torso)
    info["centre"] = sum(p.z for p, _ in torso) / len(torso)
    info["jaw"] = sp["jaw"]
    info["gait"] = sp.get("gait", "walk")
    return bones, info


def extras(g, surf, r, sp, coat, o, bones, f):
    """Manes, horns, udders and other features of single species."""
    male, young, high = o["male"], o["young"], o["high"]
    ex, neck, skull, tip, hr, mr, h = (sp["extra"], f["neck"], f["skull"], f["tip"], f["hr"],
                                       f["mr"], f["h"])
    tail = f["tail"]
    many = 1.0 if high else .35
    mane_col = coat.get("mane", shade(coat["base"], .4))

    def on_top(y, x=0.0):
        hit = surf.hit((x, y, 5), (0, 0, -1))
        return hit

    if sp["mane"]:
        style, length = sp["mane"]
        length *= .5 if young else 1
        start = skull.y + hr * .35
        end = neck[0].y + .08 if style != "ridge" else f["torso"][-2][0].y
        for i in range(int((260 if style == "long" else 190) * many)):
            t = i / max(1, int((260 if style == "long" else 190) * many) - 1)
            hit = on_top(start + (end - start) * t, r.uniform(-.018, .018))
            if not hit:
                continue
            p, n, face = hit
            w = surf.weight_at(face)
            if style == "long":
                s = 1 if r.random() < .85 else -1
                ln = length * r.uniform(.7, 1.15)
                strand(g, r, p - n * .01, p + V((s * .07, .05, .005)) + jit(r, .012),
                       p + V((s * r.uniform(.10, .15), .10, -ln)) + jit(r, .025), .030, mane_col, w,
                       (s, 0, .3))
            else:
                ln = length * r.uniform(.7, 1.2)
                d = (n + V((0, .55, 0))).normalized()
                strand(g, r, p - n * .01, p + d * ln * .55 + jit(r, .008), p + d * ln + jit(r, .015),
                       .022, mane_col, w, (1, 0, 0))
        if style != "ridge":                     # forelock
            for _ in range(int(40 * many)):
                p = skull + V((r.uniform(-.5, .5) * hr, r.uniform(-.2, .5) * hr, hr * .85))
                strand(g, r, p, p + V((0, -hr * .7, hr * .15)) + jit(r, .012),
                       p + V((0, -hr * 1.25, -hr * .45 * (1 if style == "long" else .1))) + jit(r, .02),
                       .022, mane_col, "head", (0, 0, 1))

    if "tailhair" in ex or "tailtuft" in ex:
        full = "tailhair" in ex
        for _ in range(int((230 if full else 70) * many)):
            t = r.uniform(0, 1) if full else r.uniform(.8, 1.0)
            p, seg = path_point(tail, t)
            bone = "tail%d" % (1 + min(2, seg * 3 // (len(tail) - 1)))
            ln = (r.uniform(.45, .80) if full else r.uniform(.14, .26)) * (.5 if young else 1)
            side = jit(r, 1)
            p = p + V((side.x, side.y, side.z * .5)) * .025
            strand(g, r, p, p + V((side.x * .09, .13 if full else .04, -ln * .30)),
                   p + V((side.x * .13, (.15 if full else .06) + side.y * .05, -ln)),
                   .028, mane_col if full else coat.get("tuft", shade(coat["base"], .45)), bone)

    horns = sp["horns"]
    horned = horns and not young and (male or horns in ("cow", "goat"))
    if horned:
        k = 1.0 if male else .65
        for s in (-1, 1):
            def rel(x, y, z):
                return skull + V((s * x * hr, y * hr, z * hr))

            if horns == "cow":
                pts = [rel(.55, .15, .70), rel(1.35, .10, .98), rel(1.85, -.20, 1.35 * k + .2),
                       rel(1.90, -.55 * k, 1.85 * k + .2), rel(1.72, -.75 * k, 2.20 * k + .2)]
                g.tube(pts, [hr * v * k for v in (.24, .19, .14, .08, .01)],
                       [HORN, HORN, HORN, shade(HORN, .5), BLACK], "head", HARD, 10)
            elif horns == "ram":
                pts = []
                for i in range(22):
                    a = i * .235
                    rad = hr * 1.05 * (1 - i * .014)
                    pts.append(rel(.55 + i * .038, .15 + math.sin(a) * rad / hr,
                                   -.08 + math.cos(a) * rad / hr * .95))
                g.tube(pts, [hr * (.40 - .0165 * i) for i in range(22)], HORN, "head", HARD, 10, .13)
            elif horns == "goat":
                pts = [rel(.35 + .9 * t * t, .10 + 2.6 * t * t * k + .4 * t,
                           .75 + 2.4 * k * math.sin(t * 2.1) / 1.15) for t in (i / 11 for i in range(12))]
                g.tube(pts, [hr * (.27 - .022 * i) * (.6 + .4 * k) for i in range(12)],
                       shade(HORN, .7), "head", HARD, 8, .16)
            else:                                # antlers
                main = [rel(.45, .20, .75), rel(1.25, .85, 2.2), rel(2.25, .95, 3.7),
                        rel(2.55, .15, 5.0), rel(2.15, -.55, 6.0)]
                g.tube(main, [hr * v for v in (.25, .20, .16, .11, .015)], HORN, "head", HARD, 9)
                for i, dx, dy, dz, ln in ((0, .15, -1.6, 1.1, 1.0), (1, .35, -1.3, 1.2, 1.0),
                                          (2, .1, -1.1, 1.3, 1.0), (3, .7, .5, 1.1, .9)):
                    a = main[i].lerp(main[i + 1], .15)
                    b = a + V((s * dx, dy * .55, dz * .5)) * hr * ln
                    end = b + V((s * dx * .4, dy * .35, dz * .85)) * hr * ln
                    g.tube([a, b, end], [hr * .14, hr * .09, hr * .012],
                           [HORN, HORN, shade(HORN, 1.5)], "head", HARD, 7)

    if "tusks" in ex and not young:
        for s in (-1, 1):
            a = tip.lerp(skull, .18) + V((s * mr * .80, 0, -mr * .35))
            g.tube([a, a + V((s * mr * .55, -mr * .25, mr * .25)),
                    a + V((s * mr * .50, -mr * .15, mr * (1.25 if male else .55)))],
                   [mr * .20, mr * .14, mr * .015], TOOTH, "head", HARD, 8)

    if "beard" in ex and not young:
        chin = tip.lerp(skull, .42) + V((0, 0, -hr * .50))
        for _ in range(int((90 if male else 40) * many)):
            p = chin + V((r.uniform(-.25, .25) * hr, r.uniform(-.2, .25) * hr, r.uniform(0, .2) * hr))
            ln = hr * r.uniform(1.0, 2.0) * (1 if male else .6)
            strand(g, r, p, p + V((0, hr * .15, -ln * .55)) + jit(r, .006),
                   p + V((0, hr * .1, -ln)) + jit(r, .012), hr * .18,
                   coat.get("beard", shade(coat.get("belly", coat["base"]), .8)), "head", (0, -1, 0))

    if "udder" in ex and not male and not young:
        x, pts = sp["back"]
        y, z = pts[0][0] - pts[0][2] * 1.1, f["torso"][-3][0].z - f["torso"][-3][1].z
        k = h / 1.02
        g.ball((0, y, z + .02 * k), (.14 * k, .17 * k, .12 * k), PINK, "hips", SOFT, 3)
        for dx in (-.06, .06):
            for dy in (-.07, .06):
                a = V((dx * k, y + dy * k, z - .06 * k))
                g.tube([a, a + V((0, 0, -.085 * k))], [.022 * k, .015 * k], shade(PINK, .8), "hips",
                       SOFT, 8)

    if "ruff" in ex:
        for s in (-1, 1):
            for _ in range(int(60 * many)):
                p = skull + V((s * hr * r.uniform(.60, .80), r.uniform(-.2, .35) * hr,
                               -hr * r.uniform(.1, .7)))
                strand(g, r, p, p + V((s * hr * .45, hr * .1, -hr * .35)) + jit(r, .008),
                       p + V((s * hr * .50, hr * .2, -hr * .62)) + jit(r, .010), hr * .16,
                       coat.get("belly", coat["base"]), "head", (0, -1, 0))

    if "whiskers" in ex:
        for s in (-1, 1):
            for dz, dy in ((.25, 0), (.0, .15), (-.22, .1)):
                a = tip + V((s * mr * .55, mr * .2, mr * dz))
                g.tube([a, a + V((s * mr * 2.0, mr * .2, mr * dz)),
                        a + V((s * mr * 3.6, mr * (.9 + dy), mr * (dz * 2 - .5)))],
                       [mr * .035, mr * .025, mr * .004], (.75, .72, .65), "head", SOFT, 3)


# ================================================================ birds
def build_bird(g, sp, coat, r, o):
    male, young, high = o["male"], o["young"], o["high"]
    girth = r.uniform(.95, 1.07)
    torso = [(V((0, y, z)), V((w * girth, min(w, t) * .9, t * girth))) for y, z, w, t in sp["torso"]]
    neck = [V((0, y, z)) for y, z, _ in sp["neck"]]
    nr = [v for _, _, v in sp["neck"]]
    hy, hz, hr = sp["head"]
    skull = V((0, hy, hz))
    drop = sp["leg"][1] * .28 if young else 0
    if young:                                 # round body, short neck and legs, big head
        hr *= 1.45
        for p, _ in torso:
            p.z -= drop
        base = neck[0] - V((0, 0, drop))
        neck = [base] + [base + (p - neck[0]) * .45 for p in neck[1:]]
        nr = [v * 1.3 for v in nr]
        skull = base + (skull - V((0, 0, drop)) - base) * .52
    blen, bwide, flat = sp["beak"]
    if young:
        blen *= .7
    leg_x, leg_h, thick = sp["leg"]
    leg_h -= drop
    h = neck[0].z
    ys = [p.y for p, _ in torso]
    y0, y1 = min(ys), max(ys)
    mid = (y0 + y1) / 2
    z_mid = sum(p.z for p, _ in torso) / len(torso)
    tip = skull + V((0, -hr * .8 - blen, -hr * .35))

    bones = {"root": (None, V((0, 0, 0)), V((0, 0, h * .15))),
             "hips": ("root", V((0, .03, z_mid - .03)), V((0, mid, z_mid))),
             "chest": ("hips", V((0, mid, z_mid)), neck[0]),
             "neck1": ("chest", neck[0], neck[1]), "neck": ("neck1", neck[1], neck[2]),
             "head": ("neck", neck[2], tip)}

    blob = Blob()
    for (p, a), (q, b) in zip(torso, torso[1:]):
        blob.chain([p, q], [a, b], ["x"], .2)
    blob.balls = [(p, rad, "chest" if p.y < mid else "hips") for p, rad, _ in blob.balls]
    blob.chain(neck, nr, ["neck1", "neck"])
    blob.chain([neck[2], skull], [nr[2], hr * .85], ["neck"])
    blob.ball(skull, (hr * .88, hr, hr * .94), "head")
    blob.ball(skull + V((0, -hr * .5, -hr * .2)), hr * .58, "head")
    voxel = h / (95 if high else 55)
    verts, normals, faces = blob.mesh(max(.0025, voxel), 8000 if high else 2200)
    wts = blob.weights(verts, h * .03)
    info = dict(h=h, head_r=hr, muzzle=tip, muzzle_r=hr, scale=h, eye=hr * (.24 if young else .19),
                tail_start=torso[0][0], tail_end=torso[0][0], tail_tip=.1)
    paint = BirdPainter(coat, r, info)
    cols = [paint(p, n, max(w, key=w.get)) for p, n, w in zip(verts, normals, wts)]
    g.add(verts, faces, cols, wts, SOFT)
    surf = Surface(verts, normals, faces, wts, cols)

    for s in (-1, 1):
        eye(g, surf, r, s, skull, hr, info["eye"], coat.get("iris", (.30, .07, .005)))

    # ---- beak
    beak = coat.get("beak", (.75, .38, .03))
    base = skull + V((0, -hr * .72, -hr * .22))

    def mandible(a, b, wide, bone, colour):
        start = len(g.verts)
        pts = [a, a.lerp(b, .5), a.lerp(b, .86), b]
        radii = [wide, wide * (.72 if flat > .6 else .85), wide * (.45 if flat > .6 else .78), wide * .12]
        g.tube(pts, radii, colour, bone, HARD, 10)
        for i in range(start, len(g.verts)):
            axis_z = a.z + (b.z - a.z) * clamp((a.y - g.verts[i].y) / max(a.y - b.y, 1e-5))
            g.verts[i].z = axis_z + (g.verts[i].z - axis_z) * flat

    mandible(base + V((0, 0, bwide * .15)), tip, bwide * .72, "head", beak)
    mandible(base + V((0, 0, -bwide * .40)), tip + V((0, blen * .14, -bwide * .25)), bwide * .5,
             "jaw", shade(beak, .72))
    bones["jaw"] = ("head", base, tip)

    if sp["comb"] and not young:
        red = (.50, .010, .006)
        k = 1.0 if male else .55
        for i, (dy, tall) in enumerate(((-.62, .55), (-.28, .85), (.08, .95), (.42, .75), (.72, .45))):
            p = skull + V((0, dy * hr, hr * math.sqrt(max(.1, 1 - dy * dy * .8)) * .88))
            g.ball(p + V((0, .08 * hr * k, tall * hr * k * .45)),
                   (hr * .10, hr * .24 * k, tall * hr * k * .62), red, "head", SOFT)
            g.ball(p + V((0, .15 * hr * k, tall * hr * k)), (hr * .06, hr * .12 * k, hr * .12 * k),
                   red, "head", SOFT, 1)
        for s in (-1, 1):
            g.ball(skull + V((s * hr * .22, -hr * .72, -hr * .98 - hr * .35 * k)),
                   (hr * .14, hr * .24, hr * .55 * k), red, "head", SOFT)
    if "face" in coat and male and not young:
        for s in (-1, 1):
            hit = surf.hit((s * 3, skull.y - hr * .40, skull.z), (-s, 0, 0))
            if hit:
                g.ball(hit[0] - hit[1] * hr * .06, (hr * .14, hr * .45, hr * .40), coat["face"],
                       "head", SOFT)

    # ---- body feathers
    span = max(ys) - min(ys)
    if not young:
        for p, n, face in surf.samples(r, 1900 if high else 400):
            w = surf.weight_at(face)
            bone = max(w, key=w.get)
            if bone in ("head", "jaw"):
                continue
            ln = span * r.uniform(.11, .18) * (.55 if bone.startswith("neck") else 1)
            flow = V((0, .5, -.85)) if bone.startswith("neck") else V((0, 1, -.3))
            flow = (flow - n * flow.dot(n)).normalized()
            col = shade(surf.color_at(face), r.uniform(.86, 1.14))
            g.leaf([p - n * .002, p + flow * ln * .55 + n * ln * .13, p + flow * ln + n * ln * .10],
                   [ln * .28, ln * .42, ln * .08], n, col, w, normal=n)
    else:
        fur(g, surf, r, 2200 if high else 600, span * .085, info, [])

    # ---- wings
    wing_col = coat.get("wing", shade(coat["base"], .75))
    for suf, s in (("L", -1), ("R", 1)):
        bone = "wing." + suf
        root_y, root_z = y0 + span * .24, z_mid + torso[2][1].z * .45
        hit = surf.hit((s * 3, root_y, root_z), (-s, 0, 0))
        x0 = abs(hit[0].x) if hit else torso[2][1].x
        pivot = V((s * x0 * .9, root_y, root_z))
        bones[bone] = ("chest", pivot, pivot + V((0, span * .45, -.02)))
        g.ball((s * x0 * .93, root_y + span * .14, root_z - span * .09),
               (span * .045, span * .24, span * .13), wing_col, bone, SOFT, 3)
        if young:
            continue
        rows = ((12, .06, .26, .00, 1.00, .014), (10, .00, .34, -.09, .86, .022),
                (9, .03, .52, -.15, .72, .028))
        for count, start, ln, drop, tone, off in rows:
            for i in range(count):
                t = i / (count - 1)
                y = root_y + span * (start + .30 * t)
                z = root_z + span * (drop * .7 + .10 - .20 * t)
                length = span * ln * (.75 + .45 * t)
                pts, x = [], x0
                for k in range(4):
                    py, pz = y + length * k / 3, z - length * k / 3 * .22 * (1 - t)
                    hit = surf.hit((s * 3, py, pz), (-s, 0, 0))
                    x = abs(hit[0].x) if hit else x * .80
                    pts.append(V((s * (x + span * off + span * .008 * k), py, pz)))
                colour = shade(wing_col, tone * r.uniform(.86, 1.14))
                g.leaf(pts, [span * v for v in (.07, .10, .075, .012)], (s, 0, .25), colour, bone,
                       tip=shade(colour, .8 if i % 2 else 1.15))

    # ---- tail
    style, length = sp["tail"]
    if style == "long" and not male:
        length *= .6
    if style == "cock" and not male:
        style, length = "short", .11
    start = torso[0][0] + V((0, -torso[0][1].y * .2, torso[0][1].z * .5))
    bones["tail1"] = ("hips", start, start + V((0, length, length * .3)))
    tail_col = coat.get("tail", wing_col)
    if not young:
        for i in range(16 if style != "short" else 11):
            t = r.uniform(-1, 1) if style != "short" else i / 5 - 1
            ln = length * r.uniform(.7, 1.15)
            a = start + V((t * .022, 0, r.uniform(-.015, .015)))
            if style == "cock":
                pts = [a, a + V((t * .03, ln * .25, ln * .75)), a + V((t * .05, ln * .80, ln * .95)),
                       a + V((t * .07, ln * 1.30, ln * r.uniform(.15, .65)))]
                wide = [ln * v for v in (.10, .17, .13, .012)]
            elif style == "long":
                pts = [a, a + V((t * .02, ln * .33, ln * .09)), a + V((t * .03, ln * .68, ln * .07)),
                       a + V((t * .04, ln, -ln * r.uniform(.0, .12)))]
                wide = [ln * v for v in (.09, .09, .055, .006)]
            else:
                pts = [a, a + V((t * .035, ln * .4, ln * .18)), a + V((t * .065, ln * .7, ln * .28)),
                       a + V((t * .09, ln, ln * .32))]
                wide = [ln * v for v in (.22, .30, .22, .03)]
            colour = shade(tail_col, r.uniform(.8, 1.2))
            g.leaf(pts, wide, (t * .3, -.2, 1), colour, "tail1",
                   tip=shade(colour, .55) if style == "long" and i % 2 else shade(colour, 1.2))

    # ---- legs
    leg_col = coat.get("leg", beak)
    for suf, s in (("L", -1), ("R", 1)):
        up, low = f"leg_up.{suf}", f"leg_low.{suf}"
        hip = V((s * leg_x, .0, leg_h))
        hock = V((s * leg_x, .035, leg_h * .52))
        foot = V((s * leg_x, -.005, thick * .9))
        g.tube([hip, hip.lerp(hock, .55), hock], [thick * 2.2, thick * 1.5, thick * .9],
               [coat.get("thigh", coat["base"])] * 2 + [leg_col], up, SOFT, 10)
        g.tube([hock, hock.lerp(foot, .5), foot], [thick, thick * .75, thick * .85], leg_col, low,
               HARD, 9, .06)
        ln = thick * 4.6
        ends = []
        for dx, dy in ((-.62, -.80), (0, -1.0), (.62, -.80), (0, .55)):
            end = V((foot.x + dx * ln, foot.y + dy * ln, thick * .28))
            g.tube([foot, foot.lerp(end, .5) + V((0, 0, thick * .35)), end],
                   [thick * .60, thick * .42, thick * .25], leg_col, low, HARD, 7)
            g.tube([end, end + V((dx * thick, dy * thick, -thick * .26))], [thick * .20, thick * .02],
                   SKIN_DARK, low, HARD, 5)
            ends.append(end)
        if sp["web"]:
            z = V((0, 0, -thick * .05))
            g.add([foot + z] + [e + z for e in ends[:3]], [(0, 1, 2), (0, 2, 3)],
                  shade(leg_col, .85), low, SOFT)
        bones[up] = ("hips", hip, hock)
        bones[low] = (up, hock, foot + V((0, -ln, 0)))
    info.update(width=torso[2][1].x, centre=z_mid, jaw=True, gait="walk")
    return bones, info


class BirdPainter(Painter):
    def __call__(self, p, n, bone):
        k, h = self.coat, self.info["h"]
        col = super().__call__(p, n, bone)
        wob = noise.noise(p / h * 9 + self.off2)
        if "neck" in k and bone in ("neck", "neck1", "head"):
            col = mix(col, k["neck"], smooth(h * .96, h * 1.12, p.z + wob * .03 * h))
        if "head" in k and bone in ("head", "jaw", "neck"):
            col = mix(col, k["head"], smooth(h * 1.17, h * 1.25, p.z))
        if "ring" in k and bone in ("neck", "neck1"):
            col = mix(col, k["ring"], smooth(h * .06, h * .03, abs(p.z - h * 1.20)))
        if "breast" in k and bone in ("chest", "neck1"):
            col = mix(col, k["breast"], smooth(-.1, -.6, n.y) * smooth(h * 1.15, h * 1.02, p.z))
        return col


# ================================================================ rig and mesh
def material(name, rough, spec=.3):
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
    key = "Specular IOR Level" if "Specular IOR Level" in bsdf.inputs else "Specular"
    bsdf.inputs[key].default_value = spec
    m.use_backface_culling = False
    return m


def make_rig(col, name, bones):
    data = bpy.data.armatures.new("MA_" + name)
    rig = bpy.data.objects.new(name, data)
    col.objects.link(rig)
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for bname, (_, head, tail) in bones.items():
        bone = data.edit_bones.new(bname)
        bone.head, bone.tail = head, tail
    for bname, (parent, _, _) in bones.items():
        if parent:
            data.edit_bones[bname].parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return rig


def make_mesh(col, name, g, rig):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(g.verts, [], g.faces)
    mesh.materials.append(material("MA_Coat", .82, .15))
    mesh.materials.append(material("MA_Hard", .48, .3))
    mesh.materials.append(material("MA_Gloss", .06, .6))
    for poly, mat in zip(mesh.polygons, g.mats):
        poly.material_index = mat
        poly.use_smooth = True
    attr = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    attr.data.foreach_set("color", [v for c in g.cols for v in (*c, 1.0)])
    mesh.update()
    if g.norms:                              # zero keeps Blender's own normal
        if hasattr(mesh, "use_auto_smooth"):
            mesh.use_auto_smooth = True
        mesh.normals_split_custom_set_from_vertices(
            [g.norms.get(i, (0, 0, 0)) for i in range(len(g.verts))])
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    groups = {}
    for i, w in enumerate(g.wts):
        for bone, value in w.items():
            groups.setdefault((bone, round(value, 2)), []).append(i)
    for (bone, value), ids in groups.items():
        group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
        group.add(ids, value, "REPLACE")
    obj.parent = rig
    obj.modifiers.new("Skeleton", "ARMATURE").object = rig
    return obj


# ================================================================ animation
# clip name: (frames at 24 fps). "-loop" makes Godot loop the clip.
CLIPS = {"IDLE": ("idle-loop", 96), "WALK": ("walk-loop", 32), "RUN": ("run-loop", 18),
         "EAT": ("eat-loop", 72), "ATTACK": ("attack", 30), "DIE": ("die", 40)}


def set_pose(rig, angles, offset=(0, 0, 0)):
    """angles: bone -> rotation in radians about the world axes."""
    for pb in rig.pose.bones:
        rest = pb.bone.matrix_local.to_quaternion()
        turn = Euler(angles.get(pb.name, (0, 0, 0))).to_quaternion()
        pb.rotation_quaternion = rest.inverted() @ turn @ rest
        if pb.name == "root":
            pb.location = rest.inverted() @ V(offset)


def solve_eat(rig, info, bird):
    """Find how far to tip the body and neck so the mouth reaches the ground."""
    bpy.context.view_layer.update()
    feet = [b.name for b in rig.pose.bones if b.name.startswith(("f_foot", "leg_low"))]
    rest_z = rig.pose.bones[feet[0]].tail.z
    best = None
    for tilt in (0, .1, .2, .3, .42, .55, .7, .85):
        for neck in (i * .14 for i in range(18)):
            for head in (-.5, -.2, .1, .4):
                a = {"neck1": (neck * .55, 0, 0), "neck": (neck * .45, 0, 0), "head": (head, 0, 0),
                     ("hips" if bird else "chest"): (tilt, 0, 0)}
                if bird:
                    a.update({f"leg_up.{s}": (-tilt, 0, 0) for s in "LR"})
                set_pose(rig, a)
                bpy.context.view_layer.update()
                z = rig.pose.bones["head"].tail.z
                cost = abs(z - info["h"] * .05) + info["h"] * (.07 * tilt + .012 * neck + .02 * abs(head))
                if best is None or cost < best[0]:
                    best = (cost, tilt, neck, head)
    _, tilt, neck, head = best
    bend = 0
    if not bird and tilt:
        def foot_z(k):
            a = {"chest": (tilt, 0, 0)}
            for s in "LR":
                a.update({f"f_up.{s}": (-tilt - k * .5, 0, 0), f"f_low.{s}": (k, 0, 0),
                          f"f_foot.{s}": (-k * .5, 0, 0)})
            set_pose(rig, a)
            bpy.context.view_layer.update()
            return rig.pose.bones[feet[0]].tail.z

        bend = min((i * .05 for i in range(30)), key=lambda k: abs(foot_z(k) - rest_z))
    set_pose(rig, {})
    return tilt, neck, head, bend


def pulse(t, start, end):
    return math.sin(math.pi * clamp((t - start) / (end - start)))


def pose_at(clip, t, kind, info, eat, bird):
    """Bone angles and root offset at time t (0..1) of a clip."""
    h, tau = info["h"], math.tau
    s, c2 = math.sin(tau * t), math.cos(tau * t)
    a, off = {}, V((0, 0, 0))

    def rot(bone, x=0.0, y=0.0, z=0.0):
        old = a.get(bone, (0, 0, 0))
        a[bone] = (old[0] + x, old[1] + y, old[2] + z)

    def legs(end, up, low, foot=0.0, side="LR"):
        for d in side:
            if bird:
                rot(f"leg_up.{d}", up)
                rot(f"leg_low.{d}", low)
            else:
                rot(f"{end}_up.{d}", up)
                rot(f"{end}_low.{d}", low)
                rot(f"{end}_foot.{d}", foot)

    def wings(lift, out):
        for d, side in (("L", -1), ("R", 1)):
            rot("wing." + d, 0, -side * lift, -side * out)

    def tail(x, z, lag=.6):
        for i in (1, 2, 3):
            rot(f"tail{i}", x, 0, z * math.sin(tau * t * 2 - i * lag))

    if clip == "IDLE":
        look = pulse(t, .12, .48) - pulse(t, .58, .92)
        breathe = math.sin(tau * t * 3)
        rot("neck1", .03 * breathe, 0, look * .22)
        rot("neck", .02 * s, 0, look * .22)
        rot("head", -.02 * breathe, look * .06, look * .12)
        rot("chest", .008 * breathe)
        tail(0, .5 if kind == "DOG" else .16)
        if kind == "DOG":
            rot("tail1", 0, 0, .4 * math.sin(tau * t * 8))
        flick = pulse(t, .30, .36) + pulse(t, .37, .43) + pulse(t, .74, .80)
        rot("ear.L", -.25 * flick, -.2 * flick)
        rot("ear.R", -.2 * pulse(t, .62, .68), .2 * pulse(t, .62, .68))
        if bird:
            rot("head", 0, .28 * (pulse(t, .5, .7)))
            wings(.6 * pulse(t, .80, .98) * abs(math.sin(tau * t * 16)), .1 * pulse(t, .80, .98))

    elif clip in ("WALK", "RUN"):
        fast = clip == "RUN"
        amp, flex = (.62, 1.15) if fast else (.34, .75)
        if bird:
            for d, ph in (("L", 0), ("R", .5)):
                p = tau * (t + ph)
                lift = max(0, -math.cos(p))
                legs("", amp * math.sin(p), flex * lift * .9, side=d)
                rot(f"leg_low.{d}", -amp * math.sin(p) * .35)
            off.z = h * .025 * abs(math.sin(tau * t * 2))
            rot("hips", .22 if fast else .03, .05 * s, .05 * s)
            rot("neck1", .13 * math.sin(tau * t * 2) + (.3 if fast else 0))
            rot("head", -.13 * math.sin(tau * t * 2) - (.2 if fast else 0))
            if fast:
                wings(.5 + .55 * math.sin(tau * t * 2), .35)
            rot("tail1", .08 * math.sin(tau * t * 2))
        else:
            if info["gait"] == "hop":
                phase = dict(b=(0, .03), f=(.42, .46))
                amp, flex = amp * 1.3, flex * 1.1
            elif fast:
                phase = dict(b=(0, .12), f=(.50, .62))
            else:
                phase = dict(b=(0, .50), f=(.25, .75))
            for end in "bf":
                for d, ph in zip("LR", phase[end]):
                    p = tau * (t + ph)
                    lift = max(0, -math.cos(p))
                    swing = amp * math.sin(p)
                    if end == "f":
                        legs(end, swing, -.30 * flex * lift, 1.35 * flex * lift, side=d)
                    else:
                        legs(end, swing * .82, .75 * flex * lift, -.30 * flex * lift, side=d)
            if info["gait"] == "hop":
                off.z = h * (.55 if fast else .25) * max(0, math.sin(tau * t))
                rot("hips", .16 * c2)
                rot("neck1", -.1 * c2)
                rot("ear.L", -.3 - .2 * s)
                rot("ear.R", -.3 - .2 * s)
            elif fast:
                off.z = h * .09 * max(0, math.sin(tau * t + .6))
                rot("hips", .06 * math.sin(tau * t + 1.0))
                rot("spine", .08 * math.sin(tau * t + 2.6))
                rot("neck1", .14 + .12 * s)
                rot("head", -.14 - .06 * s)
                tail(.25, .1)
            else:
                off.z = h * .012 * abs(math.sin(tau * t * 2))
                rot("chest", 0, 0, .025 * s)
                rot("hips", 0, .02 * s, -.025 * s)
                rot("neck1", .06 * math.sin(tau * t * 2))
                rot("head", -.04 * math.sin(tau * t * 2))
                tail(0, .2)

    elif clip == "EAT":
        tilt, neck, head, bend = eat
        k = smooth(0, .18, t) * smooth(1.0, .82, t)
        bite = pulse(t, .24, .34) + pulse(t, .42, .52) + pulse(t, .60, .70)
        if bird:
            k = min(1.0, bite * 1.15)
        rot("hips" if bird else "chest", tilt * k)
        rot("neck1", neck * .55 * k)
        rot("neck", neck * .45 * k)
        rot("head", head * k + (0 if bird else .14 * bite), 0, 0 if bird else .08 * s * k)
        rot("jaw", .18 * abs(math.sin(tau * t * 9)) * k)
        if bird:
            legs("", -tilt * k, 0)
        else:
            legs("f", (-tilt - bend * .5) * k, bend * k, -bend * .5 * k)
        tail(0, .22)

    elif clip == "ATTACK":
        wind, strike = pulse(t, 0, .42), pulse(t, .30, .82)
        off = V((0, -h * .55 * strike + h * .12 * wind, h * .20 * strike - h * .06 * wind))
        if bird:
            wings(1.1 * pulse(t, .05, .95) + .45 * math.sin(tau * t * 5) * pulse(t, .05, .95),
                  1.2 * pulse(t, .05, .95))
            rot("hips", -.25 * wind + .30 * strike)
            rot("neck1", -.3 * wind + .5 * strike)
            rot("head", -.3 * strike)
            rot("jaw", .5 * pulse(t, .2, .7))
            legs("", -.3 * strike, .4 * wind)
        elif info["jaw"]:
            rot("hips", .10 * wind - .12 * strike)
            rot("neck1", .25 * wind - .10 * strike)
            rot("head", -.15 * wind - .10 * strike)
            rot("jaw", .75 * pulse(t, .18, .66))
            rot("ear.L", -.5 * strike)
            rot("ear.R", -.5 * strike)
            legs("f", -.95 * strike + .25 * wind, -.35 * wind, .5 * wind)
            legs("b", .65 * strike - .35 * wind, .7 * wind, -.4 * wind)
            tail(.2 * strike, .15)
        else:                        # head down and charge, then toss up
            toss = pulse(t, .58, .95)
            rot("neck1", .55 * wind + .50 * strike - .55 * toss)
            rot("head", .25 * wind + .15 * strike - .45 * toss)
            legs("f", -.45 * strike, -.25 * strike, .45 * strike)
            legs("b", .40 * strike - .25 * wind, .5 * wind, -.25 * wind)
            tail(.5 * strike, .2)

    elif clip == "DIE":
        fall = smooth(.12, .68, t) ** 1.6
        bounce = math.sin(math.pi * clamp((t - .68) / .2)) * .08
        angle = 1.50 * fall - bounce
        hc, half = info["centre"], info["width"]
        off = V((-hc * math.sin(angle), 0, hc * (1 - fall) + half * .95 * fall - hc * math.cos(angle)))
        rot("root", 0, angle)
        buckle = pulse(t, .02, .5)
        rot("neck1", .25 * buckle - .12 * fall, 0, 0)
        rot("head", .35 * fall)
        rot("jaw", .3 * fall)
        rot("tail1", .3 * fall)
        if bird:
            wings(.9 * pulse(t, .1, .85) + .25 * fall, .5 * fall)
            legs("", -.4 * fall, .7 * fall)
        else:
            legs("f", -.45 * fall, .55 * buckle + .3 * fall, .6 * fall)
            legs("b", .25 * fall, .45 * buckle + .35 * fall, -.2 * fall)
    return a, off


class Ground:
    """Skins the vertices with numpy to find the lowest point of a pose."""

    def __init__(self, g):
        self.co = np.array(g.verts)
        parts = {}
        for i, w in enumerate(g.wts):
            for bone, value in w.items():
                ids, values = parts.setdefault(bone, ([], []))
                ids.append(i)
                values.append(value)
        self.parts = {b: (np.array(i), np.array(v)[:, None]) for b, (i, v) in parts.items()}
        main = [max(w, key=w.get) for w in g.wts]
        self.body = np.array([not b.startswith(("head", "jaw", "ear", "tail")) for b in main])
        self.torso = np.array([b in ("hips", "spine", "chest") for b in main])

    def low(self, rig, mask):
        out = np.zeros_like(self.co)
        for bone, (ids, value) in self.parts.items():
            pb = rig.pose.bones[bone]
            m = np.array(pb.matrix @ pb.bone.matrix_local.inverted())
            out[ids] += (self.co[ids] @ m[:3, :3].T + m[:3, 3]) * value
        return float(out[mask, 2].min())


def animate(rig, kind, info, bird, g):
    """One action per clip, each stored on its own NLA track for export."""
    eat = solve_eat(rig, info, bird)
    ground = Ground(g)
    bpy.context.view_layer.update()
    floor = ground.low(rig, ground.body)
    anim = rig.animation_data_create()
    for clip, (name, frames) in CLIPS.items():
        action = bpy.data.actions.new(f"MA_{rig.name}_{name}")
        anim.action = action
        step = 1 if frames < 45 else 2
        for f in sorted(set(range(1, frames + 1, step)) | {frames + 1}):
            angles, off = pose_at(clip, (f - 1) / frames, kind, info, eat, bird)
            set_pose(rig, angles, off)
            bpy.context.view_layer.update()
            dz = max(0.0, floor - ground.low(rig, ground.body))
            if clip == "DIE":                # the fallen body rests on the ground
                fall = smooth(.3, .75, (f - 1) / frames)
                dz = dz * (1 - fall) - ground.low(rig, ground.torso) * fall
            set_pose(rig, angles, off + V((0, 0, dz)))
            for pb in rig.pose.bones:
                pb.keyframe_insert("rotation_quaternion", frame=f)
            rig.pose.bones["root"].keyframe_insert("location", frame=f)
        anim.action = None
        track = anim.nla_tracks.new()
        track.name = name
        track.strips.new(name, 1, action)
        track.mute = True
    set_pose(rig, {})


def show_clip(rig, clip):
    name, frames = CLIPS[clip]
    rig.animation_data.action = bpy.data.actions.get(f"MA_{rig.name}_{name}")
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, frames
    scene.frame_set(1)


# ================================================================ scene
def clear():
    res.mc.clear_all()
    for block, items in (("actions", bpy.data.actions), ("meshes", bpy.data.meshes),
                         ("armatures", bpy.data.armatures)):
        for item in list(items):
            if item.name.startswith("MA_") and (block == "actions" or not item.users):
                items.remove(item)


def create(kind, coat=0, male=True, young=False, seed=1, high=True, clip="IDLE", animated=True):
    """Build one skinned animal. Returns its armature object."""
    sp = SPECIES[kind]
    r = random.Random(seed * 1009 + list(SPECIES).index(kind))
    look = dict(COATS[kind][coat % len(COATS[kind])])
    if young and kind == "DEER":
        look["spots"] = ((.80, .72, .55), 170)
    if young and kind == "BOAR":
        look["base"], look["stripes"] = (.24, .12, .045), ((.62, .48, .26), 75)
        look.pop("back", None)
    if sp["body"] == "bird":
        if young:
            yellow = (.90, .66, .07) if kind != "PHEASANT" else (.35, .22, .07)
            look = dict(name="Chick", base=yellow, beak=(.75, .30, .02))
        elif not male and kind in ("DUCK", "PHEASANT"):
            look = dict(COATS["DUCK"][2], name="Hen")
    g = Geo()
    build = build_bird if sp["body"] == "bird" else build_quad
    bones, info = build(g, sp, look, r, dict(male=male, young=young, high=high))
    col = bpy.data.collections.new(f"{PREFIX}_{kind.lower()}")
    bpy.context.scene.collection.children.link(col)
    name = f"{kind.lower()}_{seed}"
    rig = make_rig(col, name, bones)
    if animated:
        animate(rig, kind, info, sp["body"] == "bird", g)
    make_mesh(col, "MA_" + name, g, rig)
    size = r.uniform(.95, 1.05) * (.56 if young else 1.0 if male else .93)
    rig.scale = (size,) * 3
    rig["coat"] = look["name"]
    rig["height"] = max(v.z for v in g.verts) * size
    rig["length"] = (max(v.y for v in g.verts) - min(v.y for v in g.verts)) * size
    if animated:
        show_clip(rig, clip)
    return rig


def stage(center, distance, size, angle=38):
    """Ground, grass, soft lights and a camera looking at `center`."""
    b = res.mc.house.Builder(PREFIX + "_stage", 0, 3)
    grass = b.mat("Grass", (.075, .13, .030), bump=.7, scale=5)
    b.box((0, 0, -.05), (size * 4, size * 4, .1), grass, name="Ground")
    blade = [b.mat("Tuft", c, .9) for c in ((.09, .19, .03), (.14, .23, .045))]
    for _ in range(int(size * 55)):
        x, y = b.r.uniform(-size, size), b.r.uniform(-size * .7, size * .9)
        for _ in range(3):
            tall = b.r.uniform(.03, .09) * min(1, distance / 4)
            b.rod((x, y, 0), (x + b.r.uniform(-.03, .03), y + b.r.uniform(-.03, .03), tall), .006,
                  b.r.choice(blade), False)
    res.mc.house.stage(b, False, 19, 9)
    sun = next(o for o in b.col.objects if o.type == "LIGHT")
    sun.data.energy, sun.data.angle = 3.2, math.radians(12)
    sun.rotation_euler = (math.radians(48), 0, math.radians(18 - angle))
    fill = bpy.data.objects.new("Fill", bpy.data.lights.new("Fill", "SUN"))
    fill.data.energy, fill.data.color = 1.1, (.75, .85, 1.0)
    fill.rotation_euler = (math.radians(65), 0, math.radians(-75))
    b.col.objects.link(fill)
    cam = bpy.context.scene.camera
    cam.data.lens = 70
    a = math.radians(angle)
    target = V(center)
    cam.location = target + V((-math.sin(a) * distance, -math.cos(a) * distance, distance * .26))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()


def build(p, show_all=False, herd=False):
    clear()
    high, clip = p.high, p.clip
    rnd = random.Random(p.seed)
    if show_all:
        kinds = [k for k, v in SPECIES.items() if p.group == "ALL" or v["group"].upper() == p.group]
        animals = [create(k, p.coat, p.male, p.young, p.seed, False, clip) for k in kinds]
        animals.sort(key=lambda o: o["height"], reverse=True)
    elif herd:
        animals = [create(p.kind, rnd.randrange(8), i == 0 or rnd.random() < .25,
                          i > 2 and rnd.random() < .4, p.seed + i, high, clip)
                   for i in range(p.count)]
    else:
        animals = [create(p.kind, p.coat, p.male, p.young, p.seed, high, clip)]

    per_row = max(1, math.ceil(math.sqrt(len(animals) * 1.3)))
    wide = max(a["length"] for a in animals) * 1.05
    rows = [animals[i:i + per_row] for i in range(0, len(animals), per_row)]
    for j, row in enumerate(rows):
        for i, rig in enumerate(row):
            rig.location = ((i - (len(row) - 1) / 2) * wide, ((len(rows) - 1) / 2 - j) * wide * .9, 0)
            if len(animals) > 1:
                rig.rotation_euler.z = -1.0 if show_all else rnd.uniform(-2.4, .4)
    tall = max(a["height"] for a in animals)
    extent = max(wide * per_row, tall * 1.6)
    distance = extent * (1.85 if len(animals) > 1 else 2.1) + .3
    stage((0, 0, tall * .40), distance, max(extent * .8, 1.0), 12 if len(animals) > 1 else 48)
    if len(animals) > 1:
        cam = bpy.context.scene.camera
        cam.location.z += distance * .25
        cam.rotation_euler = (V((0, 0, tall * .25)) - cam.location).to_track_quat("-Z", "Y").to_euler()


# ================================================================ UI
def rigs():
    return [o for col in bpy.data.collections if col.name.startswith(PREFIX)
            for o in col.objects if o.type == "ARMATURE"]


def change_clip(self, context):
    for rig in rigs():
        if rig.animation_data:
            show_clip(rig, self.clip)


class MA_Props(bpy.types.PropertyGroup):
    kind: EnumProperty(name="Animal", items=[
        (k, f"{k.title()}  ({v['group']})", "") for k, v in SPECIES.items()])
    clip: EnumProperty(name="Action", items=[(k, k.title(), "") for k in CLIPS], update=change_clip)
    coat: IntProperty(name="Coat", default=0, min=0, max=7)
    male: BoolProperty(name="Male", default=True)
    young: BoolProperty(name="Young")
    high: BoolProperty(name="High detail", default=True,
                       description="Turn off for distant animals and large herds")
    seed: IntProperty(name="Variation", default=1, min=0)
    count: IntProperty(name="Herd size", default=6, min=2, max=30)
    group: EnumProperty(name="Show", items=[(k, k.title(), "") for k in
                                            ("ALL", "DOMESTIC", "GAME", "PREDATOR")])


class MA_OT_build(bpy.types.Operator):
    bl_idname = "ma.build"
    bl_label = "Build animals"
    bl_options = {"REGISTER", "UNDO"}
    mode: EnumProperty(items=[(k, k.title(), "") for k in ("ONE", "HERD", "ALL", "RANDOM")])

    def execute(self, context):
        p = context.scene.ma_props
        if self.mode == "RANDOM":
            p.seed += 1
            p.coat = random.randrange(len(COATS[p.kind]))
            p.male = random.random() < .5
        build(p, self.mode == "ALL", self.mode == "HERD")
        return {"FINISHED"}


class MA_OT_export(bpy.types.Operator):
    """Export every built animal as its own GLB with all actions"""
    bl_idname = "ma.export"
    bl_label = "Export GLB (all actions)"

    def execute(self, context):
        if not bpy.data.filepath:
            self.report({"ERROR"}, "Save the .blend file first")
            return {"CANCELLED"}
        done = 0
        for rig in rigs():
            bpy.ops.object.select_all(action="DESELECT")
            where, turn = rig.location.copy(), rig.rotation_euler.copy()
            rig.location, rig.rotation_euler = (0, 0, 0), (0, 0, 0)
            current = rig.animation_data.action
            rig.animation_data.action = None
            set_pose(rig, {})
            for track in rig.animation_data.nla_tracks:
                track.mute = False
            for o in [rig, *rig.children]:
                o.select_set(True)
            coat = rig["coat"].lower().replace(" ", "_").replace(",", "")
            path = bpy.path.abspath(f"//{rig.name}_{coat}.glb")
            bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_animations=True,
                                      export_animation_mode="NLA_TRACKS", export_apply=False)
            for track in rig.animation_data.nla_tracks:
                track.mute = True
            rig.animation_data.action = current
            rig.location, rig.rotation_euler = where, turn
            done += 1
        self.report({"INFO"}, f"Exported {done} animal(s) next to the .blend file")
        return {"FINISHED"}


class MA_PT_panel(bpy.types.Panel):
    bl_label = "Animals"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "Resources"

    def draw(self, context):
        p, layout = context.scene.ma_props, self.layout
        layout.prop(p, "kind")
        row = layout.row()
        row.prop(p, "coat")
        row.label(text=COATS[p.kind][p.coat % len(COATS[p.kind])]["name"])
        for name in ("male", "young", "high", "seed", "clip"):
            layout.prop(p, name)
        layout.operator("ma.build", text="Build").mode = "ONE"
        layout.operator("ma.build", text="Random look").mode = "RANDOM"
        layout.prop(p, "count")
        layout.operator("ma.build", text="Build herd").mode = "HERD"
        layout.prop(p, "group")
        layout.operator("ma.build", text="Show species").mode = "ALL"
        layout.operator("screen.animation_play", text="Play / pause", icon="PLAY")
        layout.operator("ma.export", icon="EXPORT")


CLASSES = (MA_Props, MA_OT_build, MA_OT_export, MA_PT_panel)


def register():
    for cls in CLASSES:
        bpy.utils.register_class(cls)
    bpy.types.Scene.ma_props = PointerProperty(type=MA_Props)


def unregister():
    del bpy.types.Scene.ma_props
    for cls in reversed(CLASSES):
        bpy.utils.unregister_class(cls)


if __name__ == "__main__":
    register()
    build(bpy.context.scene.ma_props)
