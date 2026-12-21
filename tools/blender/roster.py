"""The second Metal Mayhem roster: eight new vehicles, modelled in Godot coordinates
(+z forward, y up). Wheel lists here must match scripts/car_models.gd.

Run with Blender in the background:
    Blender -b --factory-startup --python-expr "CARS_DIR='.../tools/blender'; exec(open(CARS_DIR + '/roster.py').read()); build_all(out, previews)"
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else CARS_DIR)
import importlib
import carlib as L
importlib.reload(L)

PI = math.pi


def _sym(fn):
    for s in (-1, 1):
        fn(s)


def _w4(wheels):
    return [(w[0], w[1], w[2], w[3]) for w in wheels]


# ---------------------------------------------------------------- BULWARK: armored road grader
# Long frame, tall cab at the back, a huge blade slung under the middle and a ripper at the nose.
def grader():
    L.reset((0.92, 0.68, 0.08, 1), (1.0, 0.75, 0.2, 1))
    wheels = [(-1.15, 0.05, 2.7, 0.6, 0.5), (1.15, 0.05, 2.7, 0.6, 0.5),
              (-1.2, 0.05, -1.5, 0.65, 0.55), (1.2, 0.05, -1.5, 0.65, 0.55),
              (-1.2, 0.05, -2.9, 0.65, 0.55), (1.2, 0.05, -2.9, 0.65, 0.55)]
    # arched spine running from the nose to the cab
    L.loft("spine", [
        (-0.6, 0.9, 1.25, 1.45, 0.42, 0.44, 0.36),
        (0.6, 1.05, 1.45, 1.7, 0.36, 0.38, 0.3),
        (1.8, 1.0, 1.35, 1.55, 0.34, 0.36, 0.28),
        (3.0, 0.75, 1.05, 1.2, 0.4, 0.42, 0.34),
    ], "paint", subdiv=1)
    L.box("nose", (1.3, 0.7, 0.8), (0, 0.9, 3.05), "paint", bevel=0.1)
    L.box("nose_plate", (1.4, 0.4, 0.1), (0, 0.85, 3.47), "hazard", bevel=0.02)
    _sym(lambda s: L.box("hl%d" % s, (0.24, 0.16, 0.05), (s * 0.45, 1.1, 3.47), "head", bevel=0.0))
    # engine deck and cab at the rear
    L.box("deck", (2.3, 0.9, 2.6), (0, 1.0, -2.2), "paint", bevel=0.1)
    for i in range(5):
        L.box("vent%d" % i, (1.6, 0.04, 0.12), (0, 1.47, -3.0 + i * 0.22), "dark", bevel=0.01)
    L.box("cab", (2.0, 1.5, 1.6), (0, 2.15, -1.25), "paint", bevel=0.1, taper=(0.92, 0.92))
    L.box("cab_glass_f", (1.7, 0.95, 0.06), (0, 2.3, -0.44), "glass", (-0.12, 0, 0), 0.02)
    _sym(lambda s: L.box("cab_glass_s%d" % s, (0.05, 0.9, 1.2), (s * 0.98, 2.3, -1.25), "glass", bevel=0.02))
    L.box("roof", (2.2, 0.12, 1.85), (0, 2.95, -1.25), "dark", bevel=0.03)
    L.box("beacon_base", (0.3, 0.1, 0.3), (0, 3.05, -1.25), "dark", bevel=0.02)
    L.cyl("beacon", 0.12, 0.12, 0.2, (0, 3.18, -1.25), "amber", "y", 12)
    # roll cage over the cab
    for z in (-0.4, -2.1):
        _sym(lambda s: L.tube("cage%d%s" % (s, z), (s * 1.08, 1.45, z), (s * 1.08, 3.0, z), 0.06, "dark"))
    _sym(lambda s: L.cyl("stack%d" % s, 0.09, 0.11, 1.4, (s * 0.85, 2.2, -2.9), "chrome", "y", 12))
    # the blade: wide curved moldboard under the spine, on a turntable
    L.torus("turntable", 0.75, 0.08, (0, 0.62, 0.7), "metal", "y", 24)
    L.loft("blade", [
        (0.55, 0.2, 0.55, 0.95, 1.95, 1.95, 1.95),
        (0.7, 0.18, 0.5, 0.92, 1.95, 1.95, 1.95),
        (0.85, 0.2, 0.62, 1.0, 1.95, 1.95, 1.95),
    ], "hazard", subdiv=0)
    L.box("blade_edge", (4.0, 0.12, 0.2), (0, 0.18, 0.88), "chrome", bevel=0.02)
    _sym(lambda s: L.box("blade_end%d" % s, (0.1, 0.85, 0.45), (s * 2.0, 0.6, 0.72), "dark", bevel=0.02))
    _sym(lambda s: L.tube("lift%d" % s, (s * 0.35, 1.5, 1.4), (s * 1.1, 0.95, 0.8), 0.07, "chrome"))
    # ripper teeth behind
    L.box("ripper_bar", (1.8, 0.18, 0.2), (0, 0.6, -3.55), "dark", bevel=0.03)
    for x in (-0.6, 0.0, 0.6):
        L.box("tooth%s" % x, (0.14, 0.6, 0.2), (x, 0.35, -3.6), "metal", (0.3, 0, 0), 0.02, taper=(0.5, 0.6))
    _sym(lambda s: L.box("tl%d" % s, (0.3, 0.12, 0.05), (s * 0.85, 1.2, -3.52), "tail", bevel=0.0))
    _sym(lambda s: L.box("glow%d" % s, (0.03, 0.05, 2.4), (s * 1.16, 1.05, -2.2), "glow", bevel=0.0))
    L.arch_flares(_w4(wheels)[2:], "dark", 0.12, 0.6)
    return wheels


# ---------------------------------------------------------------- HORNET: electric hypercar
# Wide-arch fastback with twin gun fairings and a central swarm launcher.
def hyper():
    L.reset((0.95, 0.78, 0.05, 1), (0.2, 1.0, 0.4, 1))
    wheels = [(-1.0, 0.0, 1.5, 0.4, 0.38), (1.0, 0.0, 1.5, 0.4, 0.38),
              (-1.02, 0.0, -1.45, 0.43, 0.46), (1.02, 0.0, -1.45, 0.43, 0.46)]
    # One bevel segment on small trim keeps the mesh light in multi-car matches.
    def panel(name, size, *args, **kwargs):
        return L.box(name, size, *args, segs=1 if min(size) < .1 else 2, **kwargs)

    # Wide haunches over the existing suspension. Keep the waist narrow for the intakes.
    body = L.loft("monocoque", [
        (-2.34, .08, .53, .67, .86, 1.02, .90),
        (-2.25, .04, .58, .73, .96, 1.14, .98),
        (-1.65, .03, .64, .80, 1.10, 1.29, 1.06),
        (-1.18, .02, .61, .77, 1.08, 1.26, 1.00),
        (-.65, .02, .50, .65, .94, 1.00, .80),
        (.38, .02, .48, .61, .88, .96, .77),
        (1.06, .02, .52, .64, 1.01, 1.18, .96),
        (1.55, .02, .55, .66, 1.06, 1.24, 1.00),
        (1.95, .03, .45, .49, 1.02, 1.16, .98),
        (2.32, .04, .32, .38, .94, 1.02, .82),
        (2.44, .06, .27, .31, .81, .88, .70),
    ], "paint", subdiv=2, crease=.72)
    L.cut_arches(body, _w4(wheels), pad=.095)

    # Fastback cockpit and centre spine.
    L.loft("windscreen", [
        (-1.61, .57, .70, .76, .58, .53, .42),
        (-.75, .55, .87, 1.11, .73, .67, .49),
        (-.42, .50, .91, 1.16, .76, .67, .51),
        (.10, .49, .90, 1.13, .75, .66, .48),
        (.83, .49, .67, .78, .71, .64, .45),
        (1.13, .51, .58, .63, .63, .58, .42),
    ], "glass", subdiv=2, crease=.48)
    panel("roof", (1.0, .065, .67), (0, 1.12, -.27), "paint", bevel=.031, taper=(.88, .8))
    panel("roof_inlay", (.28, .012, .61), (0, 1.153, -.27), "dark", bevel=.005)
    panel("deck", (1.15, .09, 1.0), (0, .77, -1.67), "dark", bevel=.04)
    for i in range(5):
        panel("louvre", (1.02, .045, .105), (0, .82 + i*.043, -1.89+i*.17),
              "paint", (-.18, 0, 0), .012)
    panel("splitter", (2.05, .065, .53), (0, .025, 2.21), "dark", bevel=.028, taper=(.91, .92))
    panel("nose", (.75, .17, .16), (0, .15, 2.39), "dark", bevel=.025, taper=(.68, .85))
    panel("nose_light", (.36, .024, .025), (0, .20, 2.47), "glow", bevel=.006)

    L.loft("bonnet_inlay", [
        (.94, .52, .61, .67, .21, .20, .17),
        (1.43, .54, .65, .68, .22, .21, .19),
        (1.62, .53, .63, .65, .21, .19, .17),
        (2.08, .33, .46, .48, .14, .13, .12),
        (2.39, .25, .33, .34, .11, .10, .09),
    ], "dark", subdiv=1, crease=.8)

    # Twin pylons leave the swarm launch point clear above the wing.
    panel("wing", (2.28, .065, .43), (0, 1.19, -2.07), "dark", (-.14, 0, 0), .024)
    panel("wing_lip", (2.28, .045, .065), (0, 1.18, -2.28), "paint", bevel=.014)
    panel("tail_mask", (1.97, .27, .15), (0, .49, -2.31), "dark", bevel=.055)
    panel("diffuser", (1.99, .14, .48), (0, .09, -2.21), "dark", bevel=.04)
    L.cyl("swarm_socket", .16, .19, .22, (0, .49, -2.39), "metal", "z", 8)
    L.cyl("swarm_light", .14, .14, .055, (0, .49, -2.51), "glow", "z", 8)
    L.cyl("stinger", .012, .115, .43, (0, .49, -2.75), "dark", "z", 8)
    for s in (-1, 1):
        L.tube("buttress", (s*.49, 1.08, -.53), (s*.74, .73, -1.66), .064, "paint", 8)
        L.tube("pillar", (s*.48, 1.105, .02), (s*.69, .57, .94), .032, "paint", 8)
        panel("sill", (.32, .13, 1.92), (s*.96, .07, .04), "dark", bevel=.04)
        panel("sill_light", (.025, .028, 1.72), (s*1.118, .087, .04), "glow", bevel=.008)
        panel("duct", (.23, .36, 1.28), (s*.95, .33, -.15), "dark", bevel=.06,
              taper=(.77, .66, -.16))
        panel("blade", (.15, .105, 1.68), (s*1.05, .38, .01), "paint", (.24, 0, 0), .041)
        for i in range(3):
            panel("gill", (.05, .26, .066), (s*1.065, .29, -.60+i*.14),
                  "paint2", (-.39, 0, 0), .012)
        # Armoured receivers surround the two live gun nodes at x=±0.6, z=1.5.
        panel("receiver", (.38, .22, 1.05), (s*.60, .624, 1.38), "dark", (.12, 0, 0), .05)
        panel("cowling", (.34, .112, .79), (s*.60, .782, 1.30), "paint", (.065, 0, 0), .035,
              taper=(.75, .9))
        for i in range(3):
            panel("gun_vent", (.21, .018, .052), (s*.6, .852-i*.008, 1.15+i*.12),
                  "dark", (.065, 0, 0), .006)
        L.cyl("barrel_shroud", .104, .089, .34, (s*.6, .71, 1.86), "metal", "z", 12)
        L.cyl("charge_ring", .092, .092, .032, (s*.6, .71, 2.01), "glow", "z", 12)
        panel("lamp_mask", (.62, .18, .19), (s*.675, .292, 2.355),
              "dark", (0, s*.29, 0), .046)
        for j in range(2):
            panel("led", (.47-j*.13, .029, .029), (s*.708, .33-j*.067, 2.452),
                  "head", (0, s*.29, 0), .009)
        panel("canard", (.15, .20, .43), (s*.955, .135, 2.18), "paint",
              (.22, s*.12, 0), .024)
        panel("stay", (.091, .49, .16), (s*.57, .966, -2.01), "dark",
              (-.32, 0, 0), .02)
        panel("endplate", (.065, .28, .62), (s*1.12, 1.15, -2.06), "paint",
              (-.15, 0, -s*.18), .023, taper=(1, .65, -.08))
        for i in range(3):
            panel("tail", (.195, .072, .035), (s*(.34+i*.23), .49+i*.025, -2.39),
                  "tail", (0, 0, s*.12), .012)
            panel("strake", (.043, .21, .53), (s*(.23+i*.29), .13, -2.26),
                  "dark", (.18, 0, 0), .013)
    return wheels


# ---------------------------------------------------------------- VOLT: utility truck with a lightning coil
# Square cab, open bed with tool boxes, a folding boom carrying a Tesla coil on top.
def utility():
    L.reset((0.92, 0.92, 0.88, 1), (0.35, 0.75, 1.0, 1))
    wheels = [(-1.05, 0.0, 1.75, 0.5, 0.4), (1.05, 0.0, 1.75, 0.5, 0.4),
              (-1.08, 0.0, -1.65, 0.52, 0.48), (1.08, 0.0, -1.65, 0.52, 0.48)]
    L.box("frame", (1.5, 0.3, 5.4), (0, 0.45, 0), "dark", bevel=0.04)
    L.box("hood", (2.1, 0.75, 1.3), (0, 0.95, 2.05), "paint", bevel=0.1, taper=(0.96, 0.95))
    L.box("cab", (2.15, 1.35, 1.5), (0, 1.55, 0.75), "paint", bevel=0.1, taper=(0.94, 0.85, -0.05))
    L.box("windshield", (1.85, 0.7, 0.06), (0, 1.85, 1.43), "glass", (-0.3, 0, 0), 0.02)
    _sym(lambda s: L.box("sidewin%d" % s, (0.05, 0.55, 0.95), (s * 1.06, 1.85, 0.7), "glass", bevel=0.02))
    L.box("grille", (1.6, 0.45, 0.08), (0, 0.95, 2.72), "dark", bevel=0.02)
    for i in range(4):
        L.box("gbar%d" % i, (1.55, 0.04, 0.05), (0, 0.8 + i * 0.1, 2.76), "chrome", bevel=0.0)
    _sym(lambda s: L.box("hl%d" % s, (0.3, 0.2, 0.05), (s * 0.75, 1.0, 2.73), "head", bevel=0.0))
    L.box("bumper_f", (2.2, 0.2, 0.2), (0, 0.55, 2.78), "hazard", bevel=0.04)
    L.box("lightbar", (1.7, 0.12, 0.22), (0, 2.27, 0.8), "dark", bevel=0.02)
    for x in (-0.55, 0.0, 0.55):
        L.box("lamp%s" % x, (0.3, 0.09, 0.04), (x, 2.27, 0.92), "amber", bevel=0.0)
    # bed with side tool boxes
    L.box("bed", (2.15, 0.25, 2.9), (0, 0.85, -1.45), "dark", bevel=0.03)
    _sym(lambda s: L.box("toolbox%d" % s, (0.5, 0.85, 2.8), (s * 0.85, 1.35, -1.45), "paint", bevel=0.06))
    for z in (-2.4, -1.45, -0.5):
        _sym(lambda s: L.box("handle%d%s" % (s, z), (0.04, 0.05, 0.3), (s * 1.11, 1.45, z), "chrome", bevel=0.0))
    _sym(lambda s: L.box("stripe%d" % s, (0.02, 0.18, 5.1), (s * 1.1, 0.95, -0.1), "hazard", bevel=0.0))
    # boom: turret, folded arm, coil
    L.cyl("turret", 0.45, 0.45, 0.35, (0, 1.15, -2.1), "metal", "y", 20)
    L.box("arm1", (0.32, 0.32, 2.2), (0, 1.75, -1.3), "paint", (-0.35, 0, 0), 0.04)
    L.box("arm2", (0.28, 0.28, 1.6), (0, 2.25, -1.4), "paint", (0.45, 0, 0), 0.04)
    _sym(lambda s: L.tube("hyd%d" % s, (s * 0.22, 1.25, -2.0), (s * 0.22, 2.0, -1.1), 0.05, "chrome"))
    L.cyl("coil_base", 0.3, 0.22, 0.3, (0, 2.55, -1.9), "dark", "y", 16)
    for i in range(6):
        L.torus("coil%d" % i, 0.2, 0.04, (0, 2.75 + i * 0.1, -1.9), "gold", "y", 16)
    L.cyl("coil_rod", 0.05, 0.05, 0.8, (0, 3.0, -1.9), "chrome", "y", 10)
    L.torus("coil_halo", 0.34, 0.09, (0, 3.45, -1.9), "chrome", "y", 24)
    L.sphere("coil_orb", 0.16, (0, 3.45, -1.9), "glow", segs=16)
    # insulators along the bed
    for z in (-2.7, -0.3):
        _sym(lambda s: L.cyl("ins%d%s" % (s, z), 0.06, 0.08, 0.3, (s * 0.55, 1.9, z), "blue", "y", 10))
    _sym(lambda s: L.box("tl%d" % s, (0.24, 0.3, 0.05), (s * 0.85, 1.1, -2.92), "tail", bevel=0.0))
    L.box("tail_bar", (2.1, 0.18, 0.15), (0, 0.6, -2.95), "dark", bevel=0.03)
    L.arch_flares(_w4(wheels), "dark", 0.1, 0.5)
    return wheels


# ---------------------------------------------------------------- GLACIER: armored ice resurfacer
# Tall boxy body with rounded corners, driver up top, a snow tank and a wide shaver at the back.
def resurfacer():
    L.reset((0.82, 0.9, 0.97, 1), (0.5, 0.9, 1.0, 1))
    wheels = [(-1.0, 0.0, 1.45, 0.48, 0.42), (1.0, 0.0, 1.45, 0.48, 0.42),
              (-1.0, 0.0, -1.35, 0.48, 0.42), (1.0, 0.0, -1.35, 0.48, 0.42)]
    L.box("tub", (2.3, 1.5, 4.4), (0, 1.0, 0), "paint", bevel=0.35, segs=4)
    L.box("skirt", (2.36, 0.35, 4.3), (0, 0.45, 0), "blue", bevel=0.1)
    # snow tank: rounded dome over the rear
    L.box("tank", (2.1, 0.9, 2.5), (0, 2.1, -0.75), "trim", bevel=0.35, segs=4, taper=(0.9, 0.9))
    for i in range(4):
        L.box("tank_rib%d" % i, (2.12, 0.92, 0.08), (0, 2.1, -1.7 + i * 0.6), "blue", bevel=0.03, taper=(0.9, 1.0))
    # driver perch at the front left, windshield wrap
    L.box("dash", (2.2, 0.4, 1.2), (0, 1.95, 1.35), "paint", bevel=0.15)
    L.box("windshield", (2.0, 0.65, 0.06), (0, 2.45, 1.92), "glass", (-0.2, 0, 0), 0.02)
    _sym(lambda s: L.box("sideshield%d" % s, (0.05, 0.6, 0.8), (s * 1.05, 2.45, 1.5), "glass", bevel=0.02))
    L.box("seat", (0.6, 0.7, 0.5), (-0.4, 2.35, 0.95), "dark", bevel=0.08)
    L.box("canopy", (2.2, 0.1, 1.6), (0, 3.05, 1.3), "blue", bevel=0.04)
    _sym(lambda s: L.tube("post%d" % s, (s * 1.0, 2.15, 2.0), (s * 1.0, 3.0, 1.9), 0.05, "chrome"))
    _sym(lambda s: L.tube("postb%d" % s, (s * 1.0, 2.15, 0.6), (s * 1.0, 3.0, 0.6), 0.05, "chrome"))
    # front ice ram with frost glow
    L.box("ram", (2.4, 0.6, 0.35), (0, 0.8, 2.35), "chrome", (-0.25, 0, 0), 0.06, taper=(1.0, 0.5, 0.1))
    for x in (-0.8, -0.4, 0.0, 0.4, 0.8):
        L.box("ice_tooth%s" % x, (0.18, 0.4, 0.22), (x, 0.55, 2.55), "glow", bevel=0.02, taper=(0.3, 0.3))
    _sym(lambda s: L.box("hl%d" % s, (0.3, 0.18, 0.05), (s * 0.7, 1.25, 2.22), "head", bevel=0.0))
    # rear shaver and cryo nozzles
    L.box("shaver", (2.5, 0.45, 0.6), (0, 0.45, -2.45), "dark", bevel=0.06)
    L.box("shaver_glow", (2.3, 0.06, 0.06), (0, 0.25, -2.76), "glow", bevel=0.0)
    for x in (-0.7, 0.0, 0.7):
        L.cyl("nozzle%s" % x, 0.12, 0.16, 0.35, (x, 2.75, -1.9), "chrome", "y", 12)
    _sym(lambda s: L.box("tl%d" % s, (0.3, 0.15, 0.05), (s * 0.8, 1.2, -2.22), "tail", bevel=0.0))
    _sym(lambda s: L.box("glowline%d" % s, (0.03, 0.06, 3.6), (s * 1.17, 0.85, 0.0), "glow", bevel=0.0))
    return wheels


# ---------------------------------------------------------------- CINDER: garbage truck with an incinerator
# Cab-over front, compactor body, a furnace hopper at the back with glowing grates and a chimney.
def garbage():
    L.reset((0.22, 0.45, 0.2, 1), (1.0, 0.45, 0.1, 1))
    wheels = [(-1.15, 0.0, 2.05, 0.6, 0.5), (1.15, 0.0, 2.05, 0.6, 0.5),
              (-1.15, 0.0, -1.2, 0.6, 0.55), (1.15, 0.0, -1.2, 0.6, 0.55),
              (-1.15, 0.0, -2.5, 0.6, 0.55), (1.15, 0.0, -2.5, 0.6, 0.55)]
    L.box("frame", (1.5, 0.35, 6.4), (0, 0.45, -0.1), "dark", bevel=0.05)
    L.box("cab", (2.45, 1.7, 1.6), (0, 1.55, 2.25), "trim", bevel=0.15, taper=(0.95, 0.85, -0.05))
    L.box("windshield", (2.15, 0.8, 0.06), (0, 1.95, 3.0), "glass", (-0.15, 0, 0), 0.02)
    _sym(lambda s: L.box("sidewin%d" % s, (0.05, 0.6, 0.8), (s * 1.2, 1.95, 2.3), "glass", bevel=0.02))
    L.box("grille", (1.9, 0.55, 0.1), (0, 1.0, 3.07), "dark", bevel=0.03)
    for i in range(4):
        L.box("gbar%d" % i, (1.85, 0.05, 0.05), (0, 0.82 + i * 0.12, 3.12), "chrome", bevel=0.0)
    _sym(lambda s: L.box("hl%d" % s, (0.34, 0.2, 0.05), (s * 0.95, 1.0, 3.08), "head", bevel=0.0))
    L.box("bumper", (2.5, 0.25, 0.3), (0, 0.55, 3.15), "hazard", bevel=0.05)
    # compactor body: tall, slightly tapered, ribbed
    L.box("body", (2.5, 2.2, 3.3), (0, 1.85, -0.25), "paint", bevel=0.15, taper=(0.92, 0.96))
    for z in (-1.7, -0.9, -0.1, 0.7):
        L.box("rib%s" % z, (2.58, 2.25, 0.12), (0, 1.85, z), "paint2", bevel=0.03, taper=(0.92, 1.0))
    _sym(lambda s: L.box("panel%d" % s, (0.04, 0.9, 2.4), (s * 1.25, 1.6, -0.5), "trim", bevel=0.01))
    # rear hopper / furnace
    L.box("hopper", (2.5, 2.0, 1.4), (0, 1.55, -2.55), "dark", (0.15, 0, 0), 0.12)
    L.box("furnace_door", (1.9, 1.1, 0.08), (0, 1.35, -3.25), "metal", (0.15, 0, 0), 0.03)
    for i in range(5):
        L.box("grate%d" % i, (1.7, 0.08, 0.06), (0, 0.95 + i * 0.2, -3.3 + i * 0.03), "glow", (0.15, 0, 0), 0.0)
    _sym(lambda s: L.tube("hinge%d" % s, (s * 1.1, 2.5, -2.3), (s * 1.1, 2.0, -3.1), 0.07, "chrome"))
    # chimney and flame nozzle on the roof
    L.cyl("chimney", 0.22, 0.18, 1.6, (0.7, 3.4, -1.6), "metal", "y", 16)
    L.cyl("chimney_cap", 0.26, 0.24, 0.12, (0.7, 4.25, -1.6), "dark", "y", 16)
    L.cyl("chimney_glow", 0.17, 0.17, 0.04, (0.7, 4.2, -1.6), "glow", "y", 16)
    L.box("nozzle_base", (0.5, 0.35, 0.6), (0, 2.6, 2.3), "dark", bevel=0.04)
    L.cyl("nozzle", 0.12, 0.17, 0.9, (0, 2.65, 2.85), "chrome", "z", 16)
    L.tube("fuel_line", (0.0, 2.6, 2.0), (0.4, 3.0, 0.0), 0.06, "dark")
    _sym(lambda s: L.box("tl%d" % s, (0.3, 0.16, 0.05), (s * 1.05, 0.85, -3.3), "tail", bevel=0.0))
    _sym(lambda s: L.box("step%d" % s, (0.2, 0.06, 0.6), (s * 1.3, 0.75, -2.9), "metal", bevel=0.01))
    L.arch_flares(_w4(wheels), "dark", 0.12, 0.6)
    return wheels


# ---------------------------------------------------------------- GALE: swamp buggy with a giant fan
# Flat hull on fat tyres, raised seat, and a caged propeller standing at the back.
def airboat():
    L.reset((0.18, 0.55, 0.5, 1), (0.6, 1.0, 0.9, 1))
    wheels = [(-1.1, 0.05, 1.45, 0.55, 0.55), (1.1, 0.05, 1.45, 0.55, 0.55),
              (-1.15, 0.05, -1.25, 0.6, 0.62), (1.15, 0.05, -1.25, 0.6, 0.62)]
    # boat hull: raked bow, flat deck
    L.loft("hull", [
        (-2.0, 0.35, 0.8, 0.9, 0.95, 1.0, 1.0),
        (-0.5, 0.3, 0.8, 0.9, 0.95, 1.02, 1.02),
        (1.0, 0.32, 0.8, 0.9, 0.85, 0.95, 0.95),
        (2.0, 0.6, 0.85, 0.92, 0.5, 0.75, 0.75),
        (2.4, 0.85, 0.9, 0.95, 0.2, 0.45, 0.45),
    ], "paint", subdiv=1, crease=0.8)
    L.box("deck", (1.9, 0.06, 3.6), (0, 0.93, 0.0), "wood", bevel=0.02)
    _sym(lambda s: L.box("rub%d" % s, (0.1, 0.14, 4.2), (s * 1.02, 0.86, 0.0), "dark", bevel=0.03))
    _sym(lambda s: L.box("stripe%d" % s, (0.02, 0.12, 3.8), (s * 1.0, 0.6, 0.1), "trim", bevel=0.0))
    # raised seat tower
    _sym(lambda s: L.tube("seat_leg%d" % s, (s * 0.4, 0.95, 0.1), (s * 0.35, 1.85, -0.2), 0.05, "chrome"))
    L.box("seat", (0.9, 0.18, 0.7), (0, 1.9, -0.2), "dark", bevel=0.05)
    L.box("seat_back", (0.9, 0.7, 0.12), (0, 2.25, -0.55), "dark", (0.15, 0, 0), 0.04)
    L.box("console", (0.7, 0.5, 0.4), (0, 1.2, 0.9), "dark", bevel=0.05)
    L.box("shield", (1.2, 0.5, 0.05), (0, 1.65, 1.1), "glass", (-0.3, 0, 0), 0.02)
    # engine block and fan cage at the back
    L.box("engine", (0.9, 0.7, 0.9), (0, 1.35, -1.25), "metal", bevel=0.08)
    _sym(lambda s: L.cyl("exh%d" % s, 0.06, 0.06, 0.5, (s * 0.35, 1.85, -1.05), "chrome", "y", 10))
    L.torus("cage_ring", 1.25, 0.06, (0, 2.3, -1.95), "chrome", "z", 32)
    L.torus("cage_ring2", 1.25, 0.06, (0, 2.3, -2.35), "chrome", "z", 32)
    for i in range(8):
        a = math.tau * i / 8
        L.tube("cage_bar%d" % i, (math.cos(a) * 1.25, 2.3 + math.sin(a) * 1.25, -1.95),
               (math.cos(a) * 1.25, 2.3 + math.sin(a) * 1.25, -2.35), 0.04, "chrome")
    for i in range(6):
        a = math.tau * i / 6
        L.tube("grill%d" % i, (0, 2.3, -2.36), (math.cos(a) * 1.25, 2.3 + math.sin(a) * 1.25, -2.36), 0.025, "chrome")
    L.cyl("hub", 0.18, 0.18, 0.3, (0, 2.3, -2.1), "dark", "z", 16)
    for i in range(3):
        a = math.tau * i / 3
        L.box("blade%d" % i, (0.22, 1.05, 0.04), (math.cos(a) * 0.55, 2.3 + math.sin(a) * 0.55, -2.15), "wood",
              (0.25, 0, a - PI / 2), 0.02)
    _sym(lambda s: L.tube("cage_strut%d" % s, (s * 0.45, 0.95, -1.4), (s * 0.9, 1.4, -1.95), 0.05, "chrome"))
    # rudders
    _sym(lambda s: L.box("rudder%d" % s, (0.04, 1.1, 0.5), (s * 0.5, 2.0, -2.65), "paint", bevel=0.01))
    _sym(lambda s: L.box("hl%d" % s, (0.24, 0.14, 0.05), (s * 0.35, 1.0, 2.38), "head", bevel=0.0))
    _sym(lambda s: L.box("tl%d" % s, (0.2, 0.14, 0.05), (s * 0.8, 0.8, -2.02), "tail", bevel=0.0))
    L.box("glow_bow", (0.6, 0.04, 0.04), (0, 0.98, 2.3), "glow", bevel=0.0)
    return wheels


# ---------------------------------------------------------------- RAMPART: six-wheel armored carrier
# Angular sloped hull, raised mortar turret, side vision blocks, spare wheel on the back door.
def apc():
    L.reset((0.42, 0.45, 0.3, 1), (1.0, 0.85, 0.3, 1))
    wheels = [(-1.25, 0.05, 2.0, 0.6, 0.5), (1.25, 0.05, 2.0, 0.6, 0.5),
              (-1.25, 0.05, 0.1, 0.6, 0.5), (1.25, 0.05, 0.1, 0.6, 0.5),
              (-1.25, 0.05, -1.8, 0.6, 0.5), (1.25, 0.05, -1.8, 0.6, 0.5)]
    # faceted hull
    V = [(-1.2, 0.45, -2.9), (1.2, 0.45, -2.9), (1.2, 0.45, 2.6), (-1.2, 0.45, 2.6),
         (-1.3, 1.25, -2.9), (1.3, 1.25, -2.9), (1.3, 1.25, 2.1), (-1.3, 1.25, 2.1),
         (-1.0, 2.0, -2.7), (1.0, 2.0, -2.7), (1.0, 2.0, 1.3), (-1.0, 2.0, 1.3),
         (-1.1, 0.7, 3.1), (1.1, 0.7, 3.1)]
    F = [(0, 1, 2, 3), (3, 2, 13, 12), (12, 13, 6, 7), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 13), (3, 12, 7),
         (0, 3, 7, 4), (4, 8, 9, 5), (5, 9, 10, 6), (6, 10, 11, 7), (7, 11, 8, 4), (8, 11, 10, 9)]
    L.hull("hull", V, F, "paint", bevel=0.05, smooth_angle=20)
    # turret
    L.cyl("turret_ring", 0.8, 0.8, 0.15, (0, 2.07, -0.6), "dark", "y", 24)
    L.box("turret", (1.3, 0.55, 1.5), (0, 2.4, -0.6), "paint", bevel=0.06, taper=(0.8, 0.8))
    L.cyl("mortar", 0.22, 0.2, 1.3, (0, 2.85, -1.2), "dark", "z", 16, (-0.9, 0, 0))
    L.cyl("mortar_lip", 0.26, 0.26, 0.12, (0, 3.35, -1.6), "metal", "z", 16, (-0.9, 0, 0))
    # vision blocks and hatches
    for z in (1.0, 0.1, -0.8):
        _sym(lambda s: L.box("vision%d%s" % (s, z), (0.05, 0.18, 0.35), (s * 1.18, 1.6, z), "glass", (0, 0, s * 0.35), 0.01))
    L.box("windshield", (1.6, 0.35, 0.05), (0, 1.55, 1.75), "glass", (-0.6, 0, 0), 0.01)
    L.box("hatch", (0.7, 0.08, 0.7), (0, 2.05, 0.7), "dark", bevel=0.03)
    # armor details
    for z in (2.4, 1.0, -0.9, -2.4):
        _sym(lambda s: L.box("plate%d%s" % (s, z), (0.08, 0.5, 0.9), (s * 1.3, 0.95, z), "paint2", bevel=0.02))
    L.box("bumper", (2.4, 0.3, 0.3), (0, 0.6, 3.15), "dark", bevel=0.04)
    L.box("winch", (0.6, 0.25, 0.25), (0, 0.85, 3.2), "metal", bevel=0.03)
    _sym(lambda s: L.box("hl_guard%d" % s, (0.32, 0.25, 0.08), (s * 0.85, 0.95, 2.9), "dark", bevel=0.02))
    _sym(lambda s: L.box("hl%d" % s, (0.24, 0.15, 0.04), (s * 0.85, 0.95, 2.95), "head", bevel=0.0))
    L.cyl("spare", 0.5, 0.5, 0.3, (0, 1.2, -3.1), "rubber", "z", 24)
    L.cyl("spare_hub", 0.28, 0.28, 0.32, (0, 1.2, -3.1), "metal", "z", 16)
    _sym(lambda s: L.box("tl%d" % s, (0.25, 0.12, 0.05), (s * 1.0, 1.0, -2.93), "tail", bevel=0.0))
    _sym(lambda s: L.cyl("antenna%d" % s, 0.02, 0.01, 1.6, (s * 0.8, 2.8, -2.4), "dark", "y", 6))
    _sym(lambda s: L.box("glow%d" % s, (0.03, 0.05, 4.6), (s * 1.31, 1.25, -0.2), "glow", bevel=0.0))
    return wheels


# ---------------------------------------------------------------- MIRAGE: chrome tuner with hologram projectors
# Wide-body hatchback, deep-dish wheels, mirror paint, projector dishes on the roof.
def tuner():
    L.reset((0.7, 0.72, 0.78, 1), (1.0, 0.25, 0.85, 1))
    wheels = [(-0.98, 0.0, 1.35, 0.4, 0.38), (0.98, 0.0, 1.35, 0.4, 0.38),
              (-1.0, 0.0, -1.3, 0.42, 0.44), (1.0, 0.0, -1.3, 0.42, 0.44)]
    body = L.loft("body", [
        (-2.0, 0.22, 0.7, 0.85, 0.88, 0.95, 0.85),
        (-1.85, 0.14, 0.72, 0.9, 1.05, 1.12, 0.95),
        (-0.8, 0.14, 0.72, 0.88, 1.0, 1.06, 0.92),
        (0.6, 0.14, 0.7, 0.84, 1.0, 1.04, 0.9),
        (1.5, 0.15, 0.62, 0.74, 1.02, 1.06, 0.9),
        (2.1, 0.2, 0.48, 0.55, 0.85, 0.88, 0.7),
    ], "paint", subdiv=2, crease=0.7)
    L.cut_arches(body, _w4(wheels), pad=0.08)
    L.arch_flares(_w4(wheels), "paint", 0.12, 0.4)
    # hatchback greenhouse
    L.loft("glass", [
        (-1.85, 0.84, 0.95, 1.2, 0.86, 0.8, 0.7),
        (-0.9, 0.84, 1.05, 1.35, 0.88, 0.82, 0.7),
        (0.1, 0.84, 1.0, 1.32, 0.88, 0.82, 0.7),
        (0.75, 0.82, 0.86, 0.9, 0.86, 0.84, 0.8),
    ], "glass", subdiv=2, crease=0.3)
    L.loft("roof", [
        (-1.7, 1.18, 1.2, 1.22, 0.66, 0.67, 0.64),
        (0.0, 1.33, 1.35, 1.37, 0.68, 0.69, 0.66),
    ], "paint", subdiv=1)
    # roof projector dishes
    _sym(lambda s: L.cyl("proj_base%d" % s, 0.1, 0.1, 0.18, (s * 0.35, 1.45, -0.6), "dark", "y", 12))
    _sym(lambda s: L.sphere("proj%d" % s, 0.22, (s * 0.35, 1.6, -0.6), "chrome", (1, 0.45, 1), 16))
    _sym(lambda s: L.sphere("proj_lens%d" % s, 0.09, (s * 0.35, 1.68, -0.6), "glow", segs=12))
    # big wing, canards, wide splitter
    L.box("wing", (2.0, 0.05, 0.45), (0, 1.45, -1.85), "dark", (-0.1, 0, 0), 0.02)
    _sym(lambda s: L.box("wing_post%d" % s, (0.06, 0.3, 0.12), (s * 0.6, 1.3, -1.8), "dark", bevel=0.01))
    _sym(lambda s: L.box("canard%d" % s, (0.3, 0.03, 0.2), (s * 0.95, 0.45, 2.0), "dark", (0, 0, s * 0.2), 0.0))
    L.box("splitter", (2.1, 0.05, 0.4), (0, 0.13, 2.0), "dark", bevel=0.01)
    # neon graphics and lights
    _sym(lambda s: L.box("neon%d" % s, (0.02, 0.05, 3.6), (s * 1.07, 0.55, 0.0), "glow", bevel=0.0))
    L.box("underglow", (1.6, 0.03, 3.4), (0, 0.12, 0.0), "glow", bevel=0.0)
    _sym(lambda s: L.box("hl%d" % s, (0.42, 0.1, 0.06), (s * 0.6, 0.55, 2.08), "head", (0, s * 0.2, 0), 0.0))
    L.box("tail", (1.7, 0.08, 0.04), (0, 0.85, -2.02), "tail", bevel=0.0)
    _sym(lambda s: L.cyl("exhaust%d" % s, 0.11, 0.11, 0.25, (s * 0.25, 0.25, -2.05), "chrome", "z", 16))
    return wheels


BUILDERS = {"grader": grader, "hyper": hyper, "utility": utility, "resurfacer": resurfacer,
            "garbage": garbage, "airboat": airboat, "apc": apc, "tuner": tuner}
STYLES = list(BUILDERS.keys())


def build(style, out_dir, preview_dir=None):
    wheels = BUILDERS[style]()
    return L.finish(style, out_dir, preview_dir, wheels)


def build_all(out_dir, preview_dir=None, only=None):
    import traceback
    for st in (only or STYLES):
        try:
            print("BUILT", st, build(st, out_dir, preview_dir))
        except Exception:
            print("FAILED", st)
            traceback.print_exc()
