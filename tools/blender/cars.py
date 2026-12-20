"""The eight Metal Mayhem driver cars, modelled in Godot coordinates (+z forward, y up).

Run inside Blender (for example through the Blender MCP):
    exec(open(".../tools/blender/cars.py").read()); build("muscle", out_dir, preview_dir)
Wheel positions match the wheel lists in scripts/car_models.gd, which keeps the physics as it was.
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


# ---------------------------------------------------------------- VIPER: supercharged muscle car
def muscle():
    L.reset((0.62, 0.06, 0.04, 1), (1.0, 0.35, 0.2, 1))
    wheels = [(-1.0, 0.0, 1.55, 0.44, 0.36), (1.0, 0.0, 1.55, 0.44, 0.36),
              (-1.02, 0.03, -1.5, 0.48, 0.48), (1.02, 0.03, -1.5, 0.48, 0.48)]
    # lower body: long hood, wide rear haunches, ducktail
    body = L.loft("body", [
        (-2.46, 0.30, 0.66, 0.86, 0.92, 1.00, 0.86),
        (-2.30, 0.17, 0.72, 0.93, 1.04, 1.10, 0.95),
        (-1.50, 0.14, 0.74, 0.90, 1.12, 1.16, 0.98),
        (-0.60, 0.14, 0.75, 0.88, 1.04, 1.09, 0.95),
        (0.60, 0.14, 0.76, 0.88, 1.04, 1.08, 0.95),
        (1.55, 0.15, 0.74, 0.86, 1.08, 1.12, 0.97),
        (2.20, 0.20, 0.62, 0.78, 1.00, 1.05, 0.90),
        (2.48, 0.28, 0.50, 0.64, 0.88, 0.92, 0.80),
    ], "paint", subdiv=2, crease=0.7)
    L.cut_arches(body, [(w[0], w[1], w[2], w[3]) for w in wheels], pad=0.1)
    L.arch_flares([(w[0], w[1], w[2], w[3]) for w in wheels], "paint", 0.1, 0.34)
    # fastback cabin: glass greenhouse with a painted roof skin and sail panels
    L.loft("glass", [
        (-1.75, 0.82, 0.86, 0.90, 0.88, 0.86, 0.80),
        (-0.90, 0.82, 0.95, 1.30, 0.90, 0.86, 0.66),
        (-0.15, 0.82, 0.98, 1.38, 0.90, 0.86, 0.66),
        (0.55, 0.82, 0.86, 0.92, 0.90, 0.88, 0.84),
    ], "glass", subdiv=2, crease=0.4)
    L.loft("roof", [
        (-0.95, 1.25, 1.27, 1.29, 0.52, 0.54, 0.5),
        (-0.15, 1.33, 1.35, 1.37, 0.56, 0.57, 0.53),
        (0.10, 1.29, 1.31, 1.33, 0.55, 0.56, 0.52),
    ], "paint", subdiv=2)
    # supercharger through the hood
    L.box("blower_base", (0.8, 0.18, 1.0), (0, 0.95, 1.15), "dark", bevel=0.05)
    L.box("blower", (0.66, 0.34, 0.86), (0, 1.15, 1.15), "chrome", bevel=0.08)
    for i in range(6):
        L.box("blower_rib%d" % i, (0.7, 0.03, 0.05), (0, 1.33, 0.82 + i * 0.13), "metal", bevel=0.01)
    L.box("scoop", (0.56, 0.2, 0.42), (0, 1.38, 1.3), "dark", bevel=0.06, taper=(0.95, 0.8, 0.05))
    _sym(lambda s: L.cyl("stack%d" % s, 0.12, 0.1, 0.22, (s * 0.15, 1.6, 1.32), "chrome", "y", 16))
    # racing stripes along hood, roof and deck
    _sym(lambda s: L.box("stripe_h%d" % s, (0.2, 0.02, 1.4), (s * 0.3, 0.885, 1.75), "trim", bevel=0.005))
    _sym(lambda s: L.box("stripe_d%d" % s, (0.2, 0.02, 0.7), (s * 0.3, 0.92, -2.0), "trim", bevel=0.005))
    # nose: grille, splitter, headlight pods
    L.box("grille", (1.5, 0.28, 0.1), (0, 0.5, 2.44), "dark", bevel=0.03)
    for i in range(5):
        L.box("grille_bar%d" % i, (1.45, 0.025, 0.04), (0, 0.4 + i * 0.05, 2.5), "chrome", bevel=0.005)
    L.box("splitter", (2.1, 0.06, 0.35), (0, 0.17, 2.4), "dark", bevel=0.02)
    _sym(lambda s: L.cyl("hl_pod%d" % s, 0.17, 0.17, 0.1, (s * 0.72, 0.6, 2.43), "chrome", "z", 20))
    _sym(lambda s: L.cyl("hl%d" % s, 0.13, 0.13, 0.04, (s * 0.72, 0.6, 2.49), "head", "z", 20))
    L.box("bumper_f", (2.15, 0.16, 0.18), (0, 0.3, 2.5), "chrome", bevel=0.06)
    # tail: ducktail wing, light bar, exhausts
    L.box("wing", (2.0, 0.06, 0.42), (0, 1.25, -2.18), "paint2", (-0.12, 0, 0), 0.02)
    _sym(lambda s: L.box("wing_end%d" % s, (0.05, 0.3, 0.5), (s * 1.0, 1.2, -2.18), "dark", bevel=0.01))
    _sym(lambda s: L.box("wing_post%d" % s, (0.07, 0.36, 0.16), (s * 0.7, 1.05, -2.15), "dark", bevel=0.01))
    L.box("tail_panel", (1.85, 0.22, 0.06), (0, 0.62, -2.47), "dark", bevel=0.02)
    L.box("tail_light", (1.7, 0.07, 0.04), (0, 0.64, -2.5), "tail", bevel=0.0)
    L.box("bumper_r", (2.1, 0.16, 0.16), (0, 0.32, -2.47), "dark", bevel=0.05)
    _sym(lambda s: L.cyl("exhaust%d" % s, 0.09, 0.09, 0.35, (s * 0.5, 0.24, -2.5), "chrome", "z", 16))
    # side pipes and armor
    _sym(lambda s: L.cyl("sidepipe%d" % s, 0.075, 0.075, 1.6, (s * 1.16, 0.22, 0.0), "chrome", "z", 14))
    _sym(lambda s: L.box("door_armor%d" % s, (0.06, 0.34, 1.3), (s * 1.12, 0.5, 0.0), "metal", bevel=0.02))
    for z in (-0.5, -0.2, 0.2, 0.5):
        _sym(lambda s: L.sphere("rivet%d_%s" % (s, z), 0.03, (s * 1.155, 0.62, z), "chrome", segs=8))
    _sym(lambda s: L.box("glowline%d" % s, (0.02, 0.04, 3.2), (s * 1.135, 0.36, 0.0), "glow", bevel=0.0))
    return wheels


# ---------------------------------------------------------------- PHANTOM: stealth wedge coupe
def coupe():
    L.reset((0.05, 0.06, 0.07, 1), (0.0, 0.9, 1.0, 1))
    wheels = [(-0.98, 0.0, 1.45, 0.42, 0.34), (0.98, 0.0, 1.45, 0.42, 0.34),
              (-1.0, 0.0, -1.45, 0.45, 0.42), (1.0, 0.0, -1.45, 0.45, 0.42)]
    # faceted wedge: no subdivision, every panel flat like a stealth aircraft
    body = L.loft("body", [
        (-2.35, 0.22, 0.62, 0.80, 0.90, 1.02, 0.80),
        (-1.60, 0.12, 0.62, 0.82, 1.02, 1.08, 0.86),
        (-0.40, 0.12, 0.58, 0.78, 0.98, 1.04, 0.82),
        (0.80, 0.12, 0.52, 0.66, 0.98, 1.04, 0.80),
        (1.60, 0.12, 0.44, 0.56, 1.00, 1.04, 0.80),
        (2.40, 0.16, 0.28, 0.34, 0.80, 0.84, 0.56),
    ], "paint", subdiv=0, smooth_angle=10)
    L.cut_arches(body, [(w[0], w[1], w[2], w[3]) for w in wheels], pad=0.08)
    # faceted canopy
    L.loft("canopy", [
        (-1.50, 0.76, 0.80, 0.84, 0.70, 0.66, 0.46),
        (-0.60, 0.74, 0.92, 1.10, 0.76, 0.68, 0.40),
        (0.10, 0.70, 0.86, 1.04, 0.76, 0.66, 0.36),
        (0.95, 0.62, 0.66, 0.68, 0.74, 0.64, 0.40),
    ], "glass", subdiv=0, smooth_angle=10)
    # spine and intakes
    L.box("spine", (0.3, 0.08, 0.8), (0, 0.85, -1.95), "paint2", bevel=0.01)
    _sym(lambda s: L.box("intake%d" % s, (0.22, 0.2, 0.9), (s * 0.88, 0.62, -0.35), "dark", (0, 0, s * -0.25), 0.01, taper=(0.6, 1.0)))
    # twin canted fins
    _sym(lambda s: L.box("fin%d" % s, (0.05, 0.5, 0.75), (s * 0.66, 1.04, -2.05), "paint", (0.4, 0, s * -0.35), 0.01, taper=(1.0, 0.5, -0.2)))
    _sym(lambda s: L.box("fin_glow%d" % s, (0.055, 0.04, 0.6), (s * 0.7, 1.0, -2.0), "glow", (0.4, 0, s * -0.35), 0.0))
    # blade splitter and rear diffuser
    L.box("splitter", (2.0, 0.04, 0.4), (0, 0.13, 2.3), "dark", bevel=0.01, taper=(0.85, 1.0))
    L.box("diffuser", (1.7, 0.12, 0.3), (0, 0.2, -2.35), "dark", bevel=0.01)
    for x in (-0.6, -0.3, 0.0, 0.3, 0.6):
        L.box("fin_d%s" % x, (0.03, 0.18, 0.32), (x, 0.2, -2.38), "metal", bevel=0.0)
    # light strips: slit headlights, full-width tail
    _sym(lambda s: L.box("hl%d" % s, (0.55, 0.035, 0.08), (s * 0.5, 0.34, 2.33), "head", (0, s * 0.18, 0), 0.0))
    L.box("tail", (1.6, 0.04, 0.04), (0, 0.78, -2.36), "tail", bevel=0.0)
    L.box("nose_glow", (1.2, 0.035, 0.04), (0, 0.3, 2.42), "glow", bevel=0.0)
    _sym(lambda s: L.box("sideglow%d" % s, (0.03, 0.04, 3.6), (s * 1.06, 0.3, 0.0), "glow", bevel=0.0))
    _sym(lambda s: L.cyl("exhaust%d" % s, 0.09, 0.07, 0.2, (s * 0.4, 0.32, -2.38), "glow", "z", 6))
    return wheels


# ---------------------------------------------------------------- RAZOR: stripped dune buggy
def buggy():
    L.reset((0.12, 0.55, 0.78, 1), (0.4, 0.88, 1.0, 1))
    wheels = [(-0.95, 0.0, 1.35, 0.45, 0.34), (0.95, 0.0, 1.35, 0.45, 0.34),
              (-1.0, 0.08, -1.2, 0.56, 0.52), (1.0, 0.08, -1.2, 0.56, 0.52)]
    L.box("floor", (1.3, 0.1, 3.0), (0, 0.2, -0.1), "dark", bevel=0.03)
    # wedge nose tub
    L.loft("nose", [
        (0.20, 0.16, 0.55, 0.72, 0.66, 0.68, 0.55),
        (1.00, 0.16, 0.50, 0.62, 0.62, 0.64, 0.50),
        (1.70, 0.20, 0.40, 0.48, 0.48, 0.50, 0.38),
        (2.05, 0.26, 0.32, 0.36, 0.30, 0.32, 0.22),
    ], "paint", subdiv=1, crease=0.8)
    L.box("skid", (0.9, 0.06, 0.8), (0, 0.18, 1.75), "metal", (0.35, 0, 0), 0.02)
    # bucket seat and steering
    L.box("seat", (0.6, 0.12, 0.6), (0, 0.38, -0.15), "dark", bevel=0.05)
    L.box("seat_back", (0.6, 0.75, 0.12), (0, 0.72, -0.48), "dark", (-0.18, 0, 0), 0.05)
    L.tube("column", (0, 0.55, 0.65), (0, 0.85, 0.3), 0.03, "metal")
    L.torus("wheel", 0.16, 0.025, (0, 0.88, 0.27), "dark", "z")
    # roll cage
    lo = [(-0.66, 0.28, 0.85), (0.66, 0.28, 0.85), (-0.66, 0.28, -1.0), (0.66, 0.28, -1.0)]
    hi = [(-0.52, 1.5, 0.3), (0.52, 1.5, 0.3), (-0.52, 1.5, -0.65), (0.52, 1.5, -0.65)]
    for i in range(4):
        L.tube("post%d" % i, lo[i], hi[i], 0.055, "paint")
    for a, b in [(0, 1), (2, 3), (0, 2), (1, 3), (0, 3)]:
        L.tube("bar%d%d" % (a, b), hi[a], hi[b], 0.055, "paint")
    L.tube("rail_l", lo[0], lo[2], 0.06, "paint")
    L.tube("rail_r", lo[1], lo[3], 0.06, "paint")
    _sym(lambda s: L.tube("brace_f%d" % s, (s * 0.66, 0.28, 0.85), (s * 0.3, 0.55, 1.95), 0.045, "paint"))
    _sym(lambda s: L.tube("brace_r%d" % s, (s * 0.52, 1.5, -0.65), (s * 0.55, 0.6, -1.75), 0.045, "paint"))
    _sym(lambda s: L.tube("side_bar%d" % s, (s * 0.66, 0.28, 0.85), (s * 0.66, 0.28, -1.0), 0.04, "paint"))
    _sym(lambda s: L.tube("door_x%d" % s, (s * 0.66, 0.28, 0.6), (s * 0.6, 0.95, -0.4), 0.04, "paint"))
    L.box("roof_net", (1.0, 0.03, 0.9), (0, 1.52, -0.17), "dark", bevel=0.01)
    # suspension: A-arms and long-travel shocks
    for (x, y, z, r, w) in wheels:
        s = 1 if x > 0 else -1
        L.tube("arm_%s_%s" % (x, z), (s * 0.45, 0.22, z + 0.15), (x - s * 0.15, y, z), 0.04, "dark")
        L.tube("arm2_%s_%s" % (x, z), (s * 0.45, 0.22, z - 0.15), (x - s * 0.15, y, z), 0.04, "dark")
        L.tube("shock_%s_%s" % (x, z), (x - s * 0.2, y + 0.05, z), (s * 0.5, 0.95, z * 0.85), 0.05, "chrome")
        L.cyl("spring_%s_%s" % (x, z), 0.08, 0.08, 0.3, ((x - s * 0.2 + s * 0.5) / 2, (y + 1.0) / 2, (z + z * 0.85) / 2), "glow", "y", 12)
    # engine and storm generator
    L.box("engine", (0.9, 0.5, 0.75), (0, 0.55, -1.3), "metal", bevel=0.06)
    for i in range(5):
        L.box("fin%d" % i, (0.95, 0.03, 0.7), (0, 0.38 + i * 0.08, -1.3), "dark", bevel=0.005)
    L.cyl("coil_core", 0.26, 0.26, 0.85, (0, 1.2, -1.3), "dark", "y", 20)
    for i in range(4):
        L.torus("coil%d" % i, 0.3, 0.045, (0, 0.92 + i * 0.18, -1.3), "glow", "y")
    L.cyl("rod", 0.03, 0.03, 0.55, (0, 1.85, -1.3), "chrome", "y", 8)
    L.sphere("orb", 0.18, (0, 2.12, -1.3), "glow")
    _sym(lambda s: L.cyl("cap%d" % s, 0.1, 0.1, 0.35, (s * 0.42, 0.75, -1.65), "chrome", "y", 12))
    L.cyl("exhaust", 0.07, 0.07, 0.6, (0.35, 0.55, -1.75), "chrome", "z", 12, rot=(0.4, 0, 0))
    # spare tire, light bar, flag
    L.cyl("spare", 0.34, 0.34, 0.22, (0, 1.05, -0.78), "rubber", "z", 24)
    L.cyl("spare_hub", 0.2, 0.2, 0.24, (0, 1.05, -0.78), "metal", "z", 16)
    L.box("lightbar", (1.0, 0.1, 0.12), (0, 1.6, 0.3), "dark", bevel=0.02)
    for x in (-0.33, 0.0, 0.33):
        L.cyl("lamp%s" % x, 0.07, 0.07, 0.05, (x, 1.6, 0.37), "amber", "z", 12)
    L.tube("flagpole", (-0.52, 1.5, -0.65), (-0.6, 2.7, -0.75), 0.015, "metal")
    L.box("flag", (0.02, 0.25, 0.4), (-0.6, 2.55, -0.95), "glow", bevel=0.0)
    _sym(lambda s: L.cyl("hl%d" % s, 0.09, 0.09, 0.05, (s * 0.28, 0.48, 2.0), "head", "z", 12))
    _sym(lambda s: L.box("tl%d" % s, (0.14, 0.08, 0.04), (s * 0.5, 0.5, -1.72), "tail", bevel=0.0))
    return wheels


# ---------------------------------------------------------------- BRUTUS: armored convoy hauler
def hauler():
    L.reset((0.8, 0.5, 0.1, 1), (1.0, 0.7, 0.2, 1))
    wheels = [(-1.15, 0.0, 2.0, 0.62, 0.5), (1.15, 0.0, 2.0, 0.62, 0.5),
              (-1.15, 0.0, -1.0, 0.62, 0.55), (1.15, 0.0, -1.0, 0.62, 0.55),
              (-1.15, 0.0, -2.35, 0.62, 0.55), (1.15, 0.0, -2.35, 0.62, 0.55)]
    W4 = [(w[0], w[1], w[2], w[3]) for w in wheels]
    L.box("frame", (1.5, 0.35, 6.2), (0, 0.45, -0.1), "dark", bevel=0.05)
    # cab-over with raked windshield
    L.box("cab", (2.5, 1.75, 1.8), (0, 1.6, 1.95), "paint", bevel=0.14, taper=(0.94, 0.8, -0.1))
    L.box("windshield", (2.2, 0.75, 0.06), (0, 2.0, 2.78), "glass", (-0.28, 0, 0), 0.02)
    _sym(lambda s: L.box("sidewin%d" % s, (0.05, 0.55, 0.8), (s * 1.2, 2.0, 2.05), "glass", (0, 0, s * 0.06), 0.02))
    L.box("visor", (2.3, 0.08, 0.35), (0, 2.42, 2.82), "dark", (0.15, 0, 0), 0.02)
    L.box("grille", (1.8, 0.7, 0.12), (0, 1.15, 2.87), "dark", bevel=0.04)
    for i in range(6):
        L.box("gbar%d" % i, (1.75, 0.05, 0.06), (0, 0.88 + i * 0.11, 2.93), "chrome", bevel=0.01)
    _sym(lambda s: L.box("hl_box%d" % s, (0.42, 0.26, 0.1), (s * 0.95, 1.05, 2.88), "chrome", bevel=0.03))
    _sym(lambda s: L.box("hl%d" % s, (0.34, 0.18, 0.04), (s * 0.95, 1.05, 2.94), "head", bevel=0.0))
    L.box("lightbar", (2.0, 0.14, 0.26), (0, 2.6, 2.4), "dark", bevel=0.03)
    for x in (-0.6, -0.2, 0.2, 0.6):
        L.box("lamp%s" % x, (0.22, 0.11, 0.04), (x, 2.6, 2.54), "amber", bevel=0.0)
    _sym(lambda s: L.box("step%d" % s, (0.15, 0.08, 0.6), (s * 1.32, 0.8, 1.95), "metal", bevel=0.01))
    _sym(lambda s: L.box("mirror%d" % s, (0.08, 0.4, 0.2), (s * 1.45, 2.0, 2.6), "dark", bevel=0.02))
    # armored cargo box with ribs and rivets
    L.box("cargo", (2.5, 1.65, 3.6), (0, 1.5, -1.2), "paint2", bevel=0.1)
    for z in (-2.85, -1.75, -0.65, 0.45):
        L.box("rib%s" % z, (2.62, 1.72, 0.14), (0, 1.5, z), "metal", bevel=0.03)
    for i in range(3):
        L.box("band%d" % i, (2.56, 0.08, 3.5), (0, 1.05 + i * 0.4, -1.2), "metal", bevel=0.02)
    _sym(lambda s: L.box("skirt%d" % s, (0.1, 0.5, 4.0), (s * 1.28, 0.68, -0.85), "dark", bevel=0.03))
    for z in (-2.6, -1.9, -1.2, -0.5, 0.2):
        _sym(lambda s: L.sphere("rivet%s%d" % (z, s), 0.045, (s * 1.34, 0.82, z), "chrome", segs=8))
    _sym(lambda s: L.cyl("tank%d" % s, 0.28, 0.28, 0.9, (s * 1.12, 0.65, 0.5), "chrome", "z", 20))
    L.box("tail_bar", (2.5, 0.2, 0.15), (0, 0.85, -3.02), "dark", bevel=0.03)
    _sym(lambda s: L.box("tl%d" % s, (0.4, 0.14, 0.05), (s * 1.0, 0.9, -3.1), "tail", bevel=0.0))
    L.box("doorline", (0.04, 1.4, 0.03), (0, 1.5, -3.01), "dark", bevel=0.0)
    # exhaust stacks
    _sym(lambda s: L.cyl("stack%d" % s, 0.11, 0.13, 2.4, (s * 1.18, 2.4, 0.85), "chrome", "y", 16))
    _sym(lambda s: L.cyl("stackcap%d" % s, 0.14, 0.11, 0.18, (s * 1.18, 3.65, 0.85), "dark", "y", 16))
    _sym(lambda s: L.cyl("horn%d" % s, 0.04, 0.09, 0.5, (s * 0.5, 2.62, 2.2), "chrome", "z", 12))
    # big hazard plow on hydraulic rams
    L.box("plow", (2.7, 1.2, 0.35), (0, 0.85, 3.35), "hazard", (-0.3, 0, 0), 0.05, taper=(1.0, 0.6, 0.12))
    _sym(lambda s: L.box("plow_wing%d" % s, (0.4, 1.1, 0.3), (s * 1.38, 0.85, 3.12), "hazard", (-0.3, s * 0.4, 0), 0.05))
    for x in (-1.0, 0.0, 1.0):
        L.box("plow_tooth%s" % x, (0.25, 0.25, 0.45), (x, 0.35, 3.6), "metal", bevel=0.03, taper=(0.4, 0.3))
    _sym(lambda s: L.tube("ram%d" % s, (s * 0.65, 0.65, 2.85), (s * 0.7, 0.9, 3.25), 0.08, "chrome"))
    L.arch_flares([(x, y, z, r) for (x, y, z, r) in W4], "dark", 0.12, 0.58)
    return wheels


# ---------------------------------------------------------------- MORTICIAN: armored hearse
def hearse():
    L.reset((0.12, 0.09, 0.15, 1), (0.69, 0.42, 1.0, 1))
    wheels = [(-1.0, 0.0, 1.75, 0.45, 0.36), (1.0, 0.0, 1.75, 0.45, 0.36),
              (-1.0, 0.0, -1.7, 0.47, 0.4), (1.0, 0.0, -1.7, 0.47, 0.4)]
    W4 = [(w[0], w[1], w[2], w[3]) for w in wheels]
    body = L.loft("body", [
        (-2.75, 0.30, 0.68, 0.84, 0.92, 0.98, 0.88),
        (-2.40, 0.16, 0.74, 0.90, 1.04, 1.10, 0.96),
        (-0.50, 0.14, 0.76, 0.92, 1.04, 1.10, 0.96),
        (1.20, 0.14, 0.74, 0.86, 1.04, 1.09, 0.96),
        (2.40, 0.18, 0.64, 0.78, 1.0, 1.05, 0.90),
        (2.72, 0.26, 0.52, 0.64, 0.9, 0.94, 0.82),
    ], "paint", subdiv=2, crease=0.8)
    L.cut_arches(body, W4, pad=0.1)
    # front glass then the long, tall coach compartment
    L.loft("windshield", [
        (0.15, 0.85, 0.9, 1.52, 0.96, 0.94, 0.82),
        (1.25, 0.85, 0.88, 0.92, 0.96, 0.94, 0.9),
    ], "glass", subdiv=1, crease=0.6)
    L.loft("coach", [
        (-2.55, 0.85, 0.9, 1.62, 0.92, 0.94, 0.86),
        (-2.35, 0.85, 0.9, 1.72, 0.96, 0.98, 0.9),
        (0.10, 0.85, 0.9, 1.74, 0.96, 0.98, 0.9),
        (0.35, 0.85, 0.9, 1.66, 0.96, 0.98, 0.88),
    ], "paint", subdiv=2, crease=0.9)
    _sym(lambda s: L.box("coachwin%d" % s, (0.04, 0.45, 1.9), (s * 0.97, 1.3, -1.05), "glass", bevel=0.02))
    _sym(lambda s: L.box("curtain%d" % s, (0.05, 0.05, 1.85), (s * 0.975, 1.08, -1.05), "glow", bevel=0.0))
    _sym(lambda s: L.torus("landau%d" % s, 0.26, 0.045, (s * 0.985, 1.3, -2.2), "chrome", "x"))
    _sym(lambda s: L.box("trim%d" % s, (0.03, 0.05, 5.0), (s * 1.1, 0.62, 0.0), "chrome", bevel=0.01))
    # tail fins
    _sym(lambda s: L.box("fin%d" % s, (0.1, 0.4, 1.1), (s * 0.92, 1.0, -2.3), "paint", (0, 0, 0), 0.04, taper=(0.5, 0.4, -0.35)))
    _sym(lambda s: L.cyl("lantern%d" % s, 0.09, 0.12, 0.28, (s * 0.92, 1.3, -2.55), "glow", "y", 10))
    # roof rack and coffin
    _sym(lambda s: L.tube("rail%d" % s, (s * 0.6, 1.82, -2.3), (s * 0.6, 1.82, 0.0), 0.03, "chrome"))
    for z in (-2.2, -1.1, -0.1):
        L.tube("cross%s" % z, (-0.6, 1.82, z), (0.6, 1.82, z), 0.025, "chrome")
        _sym(lambda s: L.tube("leg%s%d" % (z, s), (s * 0.6, 1.73, z), (s * 0.6, 1.82, z), 0.025, "chrome"))
    cv = [(-0.25, 0, -1.0), (0.25, 0, -1.0), (0.35, 0, 0.45), (0.2, 0, 1.0), (-0.2, 0, 1.0), (-0.35, 0, 0.45)]
    verts = [(x, 1.86 + y, -1.1 + z) for (x, y, z) in cv] + [(x, 2.2, -1.1 + z) for (x, y, z) in cv]
    faces = [[5, 4, 3, 2, 1, 0], [6, 7, 8, 9, 10, 11]] + [[i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i] for i in range(6)]
    L.hull("coffin", verts, faces, "wood", bevel=0.03)
    L.box("cross_v", (0.06, 0.02, 0.55), (0, 2.21, -0.95), "chrome", bevel=0.0)
    L.box("cross_h", (0.3, 0.02, 0.06), (0, 2.21, -0.8), "chrome", bevel=0.0)
    # grille teeth and bumpers
    L.box("grille", (1.6, 0.36, 0.1), (0, 0.55, 2.72), "dark", bevel=0.03)
    for i in range(9):
        L.box("tooth%d" % i, (0.06, 0.34, 0.12), (-0.72 + i * 0.18, 0.55, 2.76), "chrome", bevel=0.01, taper=(0.4, 1.0))
    L.box("bumper_f", (2.0, 0.18, 0.2), (0, 0.3, 2.76), "chrome", bevel=0.07)
    L.box("bumper_r", (1.95, 0.18, 0.2), (0, 0.32, -2.76), "chrome", bevel=0.07)
    _sym(lambda s: L.cyl("hl%d" % s, 0.13, 0.13, 0.05, (s * 0.78, 0.62, 2.72), "head", "z", 20))
    _sym(lambda s: L.box("tl%d" % s, (0.1, 0.3, 0.05), (s * 0.85, 0.62, -2.77), "tail", bevel=0.0))
    L.cyl("exhaust", 0.08, 0.08, 0.3, (0.6, 0.22, -2.78), "chrome", "z", 12)
    return wheels


# ---------------------------------------------------------------- INFERNO: fuel tanker
def tanker():
    L.reset((0.72, 0.22, 0.06, 1), (1.0, 0.54, 0.1, 1))
    wheels = [(-1.1, 0.0, 2.0, 0.6, 0.5), (1.1, 0.0, 2.0, 0.6, 0.5),
              (-1.1, 0.0, -1.3, 0.6, 0.5), (1.1, 0.0, -1.3, 0.6, 0.5),
              (-1.1, 0.0, -2.6, 0.6, 0.5), (1.1, 0.0, -2.6, 0.6, 0.5)]
    W4 = [(w[0], w[1], w[2], w[3]) for w in wheels]
    L.box("frame", (1.4, 0.3, 6.4), (0, 0.45, -0.1), "dark", bevel=0.05)
    # rounded conventional cab with a short sloping hood
    cab = L.loft("cab", [
        (1.05, 0.55, 1.2, 2.3, 1.12, 1.18, 1.0),
        (1.70, 0.55, 1.2, 2.35, 1.12, 1.18, 1.0),
        (2.15, 0.55, 1.25, 1.62, 1.1, 1.16, 0.96),
        (3.05, 0.55, 1.12, 1.4, 1.02, 1.06, 0.86),
        (3.25, 0.6, 0.95, 1.12, 0.9, 0.92, 0.74),
    ], "paint", subdiv=2, crease=0.85)
    L.cut_arches(cab, [W4[0], W4[1]], pad=0.1)
    L.box("windshield", (2.05, 0.6, 0.05), (0, 1.95, 2.17), "glass", (-0.45, 0, 0), 0.02)
    _sym(lambda s: L.box("sidewin%d" % s, (0.05, 0.5, 0.55), (s * 1.08, 1.85, 1.55), "glass", bevel=0.02))
    L.box("grille", (1.5, 0.55, 0.08), (0, 0.98, 3.24), "chrome", bevel=0.03)
    for i in range(7):
        L.box("gslot%d" % i, (0.08, 0.48, 0.05), (-0.6 + i * 0.2, 0.98, 3.28), "dark", bevel=0.0)
    _sym(lambda s: L.cyl("hl%d" % s, 0.13, 0.13, 0.05, (s * 0.82, 1.0, 3.2), "head", "z", 16))
    L.box("bumper", (2.4, 0.25, 0.25), (0, 0.6, 3.28), "chrome", bevel=0.06)
    _sym(lambda s: L.cyl("stack%d" % s, 0.09, 0.11, 2.0, (s * 1.15, 2.3, 1.15), "chrome", "y", 14))
    # flame turret on the cab roof
    L.box("turret", (0.75, 0.38, 0.9), (0, 2.6, 1.6), "dark", bevel=0.06)
    L.cyl("barrel", 0.16, 0.13, 1.5, (0, 2.62, 2.5), "metal", "z", 16)
    for i in range(3):
        L.torus("barrel_ring%d" % i, 0.17, 0.03, (0, 2.62, 2.0 + i * 0.4), "dark", "z")
    L.cyl("nozzle", 0.18, 0.24, 0.25, (0, 2.62, 3.3), "glow", "z", 16)
    L.tube("feed", (0, 2.3, 0.8), (0, 2.5, 1.2), 0.08, "chrome")
    # the tank: steel cylinder, domed ends, painted bands, catwalk and ladder
    L.cyl("tank", 1.15, 1.15, 3.9, (0, 1.75, -1.15), "tank", "z", 36)
    for z in (-3.1, 0.8):
        L.sphere("dome%s" % z, 1.15, (0, 1.75, z), "tank", (1, 1, 0.32), 32)
    for z in (-2.6, -1.15, 0.3):
        L.torus("band%s" % z, 1.17, 0.07, (0, 1.75, z), "paint", "z", 36)
    L.box("catwalk", (0.6, 0.06, 3.6), (0, 2.95, -1.15), "metal", bevel=0.01)
    _sym(lambda s: L.tube("handrail%d" % s, (s * 0.32, 3.25, -2.8), (s * 0.32, 3.25, 0.5), 0.025, "chrome"))
    for z in (-2.8, -1.15, 0.5):
        _sym(lambda s: L.tube("post%s%d" % (z, s), (s * 0.32, 2.95, z), (s * 0.32, 3.25, z), 0.025, "chrome"))
    for z in (-1.9, -0.4):
        L.cyl("hatch%s" % z, 0.25, 0.25, 0.12, (0, 2.98, z), "dark", "y", 16)
    _sym(lambda s: L.tube("ladder%d" % s, (s * 0.25, 0.7, -3.5), (s * 0.25, 2.9, -3.3), 0.025, "chrome"))
    for i in range(6):
        L.tube("rung%d" % i, (-0.25, 0.9 + i * 0.33, -3.48 + i * 0.03), (0.25, 0.9 + i * 0.33, -3.48 + i * 0.03), 0.02, "chrome")
    L.box("placard", (0.5, 0.5, 0.03), (0, 1.75, -3.47), "orange", (0, 0, PI / 4), 0.0)
    _sym(lambda s: L.box("valve%d" % s, (0.25, 0.25, 0.4), (s * 0.75, 0.5, -0.4), "metal", bevel=0.03))
    _sym(lambda s: L.box("mud%d" % s, (0.55, 0.05, 1.9), (s * 1.1, 0.68, -1.95), "dark", bevel=0.02))
    _sym(lambda s: L.box("tl%d" % s, (0.35, 0.14, 0.05), (s * 0.9, 0.8, -3.15), "tail", bevel=0.0))
    L.box("rear_bar", (2.3, 0.2, 0.15), (0, 0.6, -3.25), "dark", bevel=0.03)
    L.arch_flares([W4[2], W4[3], W4[4], W4[5]], "dark", 0.1, 0.55)
    return wheels


# ---------------------------------------------------------------- LAZARUS: armored ambulance
def ambulance():
    L.reset((0.9, 0.89, 0.86, 1), (1.0, 0.19, 0.25, 1))
    wheels = [(-1.05, 0.0, 1.7, 0.5, 0.4), (1.05, 0.0, 1.7, 0.5, 0.4),
              (-1.05, 0.0, -1.7, 0.52, 0.45), (1.05, 0.0, -1.7, 0.52, 0.45)]
    W4 = [(w[0], w[1], w[2], w[3]) for w in wheels]
    L.box("frame", (1.5, 0.3, 5.2), (0, 0.4, 0), "dark", bevel=0.04)
    cab = L.loft("cab", [
        (0.70, 0.3, 1.3, 2.05, 1.15, 1.2, 1.05),
        (1.10, 0.3, 1.3, 2.05, 1.15, 1.2, 1.05),
        (1.80, 0.3, 1.25, 1.55, 1.12, 1.17, 1.0),
        (2.55, 0.32, 1.0, 1.15, 1.05, 1.1, 0.92),
        (2.75, 0.38, 0.75, 0.9, 0.95, 1.0, 0.85),
    ], "paint", subdiv=2, crease=0.85)
    L.cut_arches(cab, [W4[0], W4[1]], pad=0.1)
    L.box("windshield", (2.05, 0.62, 0.05), (0, 1.62, 1.85), "glass", (-0.55, 0, 0), 0.02)
    _sym(lambda s: L.box("sidewin%d" % s, (0.05, 0.5, 0.6), (s * 1.17, 1.55, 1.25), "glass", bevel=0.02))
    # patient module
    box = L.box("module", (2.42, 2.05, 3.5), (0, 1.5, -0.95), "paint", bevel=0.12)
    L.cut_arches(box, [W4[2], W4[3]], pad=0.1)
    _sym(lambda s: L.box("stripe%d" % s, (0.03, 0.28, 3.42), (s * 1.215, 1.15, -0.95), "red", bevel=0.0))
    _sym(lambda s: L.box("cross_v%d" % s, (0.03, 0.6, 0.18), (s * 1.215, 1.85, -1.0), "red", bevel=0.0))
    _sym(lambda s: L.box("cross_h%d" % s, (0.03, 0.18, 0.6), (s * 1.215, 1.85, -1.0), "red", bevel=0.0))
    L.box("roof_cross_v", (0.6, 0.03, 0.18), (0, 2.53, -1.3), "red", bevel=0.0)
    L.box("roof_cross_h", (0.18, 0.03, 0.6), (0, 2.53, -1.3), "red", bevel=0.0)
    _sym(lambda s: L.box("modwin%d" % s, (0.04, 0.35, 0.5), (s * 1.215, 1.9, -2.1), "glass", bevel=0.02))
    L.box("rear_doors", (2.2, 1.7, 0.04), (0, 1.5, -2.71), "paint", bevel=0.01)
    L.box("door_split", (0.03, 1.7, 0.05), (0, 1.5, -2.73), "dark", bevel=0.0)
    _sym(lambda s: L.box("rearwin%d" % s, (0.6, 0.45, 0.03), (s * 0.5, 1.95, -2.74), "glass", bevel=0.01))
    L.box("rear_step", (1.8, 0.1, 0.35), (0, 0.45, -2.85), "metal", bevel=0.02)
    _sym(lambda s: L.tube("ladder%d" % s, (s * 0.95, 0.6, -2.75), (s * 0.95, 2.5, -2.75), 0.025, "chrome"))
    # light bars
    L.box("lightbar", (1.9, 0.18, 0.4), (0, 2.6, 0.55), "dark", bevel=0.04)
    L.box("lb_red", (0.8, 0.14, 0.34), (-0.48, 2.7, 0.55), "tail", bevel=0.03)
    L.box("lb_blue", (0.8, 0.14, 0.34), (0.48, 2.7, 0.55), "blue", bevel=0.03)
    for (x, z) in [(-1.12, -2.62), (1.12, -2.62)]:
        L.box("corner%s%s" % (x, z), (0.16, 0.2, 0.16), (x, 2.42, z), "tail", bevel=0.03)
    L.box("ac", (1.0, 0.25, 0.8), (0, 2.65, -1.95), "metal", bevel=0.04)
    for i in range(4):
        L.box("ac_fin%d" % i, (0.9, 0.04, 0.05), (0, 2.79, -2.25 + i * 0.2), "dark", bevel=0.0)
    # armored push bar and side skirts
    L.box("pushbar", (2.3, 0.65, 0.22), (0, 0.8, 2.85), "metal", bevel=0.05)
    for x in (-0.8, -0.4, 0.0, 0.4, 0.8):
        L.box("pb%s" % x, (0.08, 0.75, 0.3), (x, 0.8, 2.9), "dark", bevel=0.01)
    _sym(lambda s: L.tube("pb_post%d" % s, (s * 0.9, 0.5, 2.85), (s * 0.85, 1.3, 2.6), 0.06, "chrome"))
    _sym(lambda s: L.cyl("hl%d" % s, 0.14, 0.14, 0.05, (s * 0.8, 0.98, 2.68), "head", "z", 16))
    _sym(lambda s: L.box("skirt%d" % s, (0.1, 0.35, 1.9), (s * 1.24, 0.55, 0.0), "metal", bevel=0.03))
    _sym(lambda s: L.box("tl%d" % s, (0.2, 0.32, 0.05), (s * 1.0, 0.9, -2.75), "tail", bevel=0.0))
    return wheels


# ---------------------------------------------------------------- GOLIATH: monster truck
def monster():
    L.reset((0.23, 0.48, 0.16, 1), (0.6, 1.0, 0.23, 1))
    lift = 1.25
    wheels = [(-1.45, 0.15, 1.6, 1.0, 0.85), (1.45, 0.15, 1.6, 1.0, 0.85),
              (-1.45, 0.15, -1.6, 1.0, 0.85), (1.45, 0.15, -1.6, 1.0, 0.85)]
    # tube chassis and axles
    _sym(lambda s: L.box("rail%d" % s, (0.16, 0.25, 4.4), (s * 0.55, 0.65, 0), "dark", bevel=0.03))
    for z in (1.6, -1.6):
        L.cyl("axle%s" % z, 0.13, 0.13, 2.5, (0, 0.15, z), "metal", "x", 14)
        L.sphere("diff%s" % z, 0.3, (0, 0.15, z), "metal", (1, 0.9, 1.1), 16)
        for s in (-1, 1):
            L.tube("link%s%d" % (z, s), (s * 0.55, 0.6, z * 0.4), (s * 0.5, 0.2, z), 0.06, "dark")
            L.tube("shock%s%d" % (z, s), (s * 0.85, 0.2, z + 0.25), (s * 0.95, 1.45, z * 0.75), 0.07, "chrome")
            L.cyl("coil%s%d" % (z, s), 0.13, 0.13, 0.5, (s * 0.9, 0.85, z * 0.85 + 0.1), "glow", "y", 14)
    # lifted pickup body
    cab = L.loft("pickup", [
        (-2.35, lift + 0.05, lift + 0.7, lift + 0.82, 1.15, 1.2, 1.12),
        (-2.15, lift - 0.05, lift + 0.72, lift + 0.85, 1.2, 1.24, 1.16),
        (1.40, lift - 0.05, lift + 0.72, lift + 0.85, 1.2, 1.24, 1.16),
        (2.15, lift + 0.0, lift + 0.6, lift + 0.72, 1.17, 1.2, 1.1),
        (2.40, lift + 0.08, lift + 0.45, lift + 0.56, 1.1, 1.12, 1.0),
    ], "paint", subdiv=2, crease=0.85)
    L.loft("cabin", [
        (-0.75, lift + 0.8, lift + 0.85, lift + 1.62, 1.12, 1.12, 0.95),
        (0.35, lift + 0.8, lift + 0.85, lift + 1.62, 1.12, 1.12, 0.95),
        (0.95, lift + 0.8, lift + 0.85, lift + 0.95, 1.12, 1.12, 1.05),
    ], "paint", subdiv=1, crease=0.8)
    L.box("windshield", (1.95, 0.72, 0.05), (0, lift + 1.27, 0.66), "glass", (-0.75, 0, 0), 0.02)
    _sym(lambda s: L.box("sidewin%d" % s, (0.04, 0.48, 0.75), (s * 1.1, lift + 1.25, -0.1), "glass", bevel=0.02))
    # open bed with a mortar and roll bar
    L.box("bed_floor", (2.1, 0.06, 1.55), (0, lift + 0.6, -1.5), "dark", bevel=0.0)
    L.box("mortar_base", (1.0, 0.45, 1.0), (0, lift + 0.85, -1.5), "metal", bevel=0.05)
    L.cyl("mortar", 0.3, 0.36, 1.6, (0, lift + 1.4, -1.65), "dark", "y", 18, rot=(-0.5, 0, 0))
    L.torus("mortar_lip", 0.34, 0.05, (0, lift + 2.06, -2.0), "glow", "y")
    _sym(lambda s: L.tube("rollbar%d" % s, (s * 1.0, lift + 0.85, -0.85), (s * 0.85, lift + 1.75, -0.85), 0.07, "chrome"))
    L.tube("rollbar_top", (-0.85, lift + 1.75, -0.85), (0.85, lift + 1.75, -0.85), 0.07, "chrome")
    L.box("roof_bar", (1.9, 0.14, 0.3), (0, lift + 1.72, 0.25), "dark", bevel=0.03)
    for x in (-0.6, -0.2, 0.2, 0.6):
        L.cyl("lamp%s" % x, 0.1, 0.1, 0.06, (x, lift + 1.72, 0.42), "amber", "z", 14)
    L.box("scoop", (0.7, 0.22, 0.7), (0, lift + 0.95, 1.6), "dark", bevel=0.05, taper=(0.9, 0.7, 0.1))
    L.box("grille", (1.7, 0.45, 0.1), (0, lift + 0.32, 2.42), "chrome", bevel=0.03)
    for i in range(5):
        L.box("gbar%d" % i, (1.6, 0.04, 0.05), (0, lift + 0.16 + i * 0.08, 2.47), "dark", bevel=0.0)
    _sym(lambda s: L.cyl("hl%d" % s, 0.14, 0.14, 0.05, (s * 0.8, lift + 0.32, 2.45), "head", "z", 16))
    L.box("bumper", (2.6, 0.3, 0.3), (0, lift - 0.05, 2.45), "chrome", bevel=0.08)
    L.box("bumper_r", (2.5, 0.25, 0.25), (0, lift - 0.0, -2.4), "dark", bevel=0.05)
    _sym(lambda s: L.box("tl%d" % s, (0.3, 0.2, 0.05), (s * 0.9, lift + 0.4, -2.37), "tail", bevel=0.0))
    _sym(lambda s: L.cyl("exhaust%d" % s, 0.1, 0.1, 1.1, (s * 0.9, lift + 1.3, -0.65), "chrome", "y", 12))
    # flared fenders over the giant tires
    for (x, y, z, r, w) in wheels:
        s = 1 if x > 0 else -1
        L.box("fender%s%s" % (x, z), (0.7, 0.1, 2.1), (x, lift - 0.02, z), "dark", (0, 0, s * -0.12), 0.04)
    return wheels


BUILDERS = {"muscle": muscle, "coupe": coupe, "buggy": buggy, "hauler": hauler, "hearse": hearse,
            "tanker": tanker, "ambulance": ambulance, "monster": monster}
STYLES = list(BUILDERS.keys())


def build(style, out_dir, preview_dir=None):
    wheels = BUILDERS[style]()
    return L.finish(style, out_dir, preview_dir, wheels)
