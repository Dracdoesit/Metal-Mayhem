"""Helpers for building Metal Mayhem car bodies in Blender.

Everything is written in Godot coordinates (x right, y up, +z forward) so the numbers match
scripts/car_models.gd. finish() turns the result into Blender's frame and exports a .glb that
Godot imports with the car facing +Z. Material names are roles ("paint", "chrome", ...) that
car_models.gd swaps for the game's own shaders on import.
"""
import math
import bpy
import bmesh
from mathutils import Matrix, Vector, Euler

# Preview colors for Blender renders. The game replaces these by name.
ROLE_COLORS = {
    "paint": (0.6, 0.1, 0.05, 1), "paint2": (0.3, 0.05, 0.03, 1), "trim": (0.9, 0.9, 0.85, 1),
    "dark": (0.03, 0.03, 0.035, 1), "metal": (0.32, 0.31, 0.3, 1), "chrome": (0.85, 0.85, 0.88, 1),
    "glass": (0.02, 0.03, 0.04, 1), "glow": (1.0, 0.4, 0.1, 1), "head": (1, 0.95, 0.85, 1),
    "tail": (1, 0.05, 0.03, 1), "amber": (1, 0.7, 0.25, 1), "red": (0.75, 0.05, 0.05, 1),
    "blue": (0.1, 0.3, 1.0, 1), "gold": (0.85, 0.6, 0.18, 1), "hazard": (0.85, 0.65, 0.05, 1),
    "tank": (0.72, 0.72, 0.7, 1), "wood": (0.22, 0.12, 0.07, 1), "rubber": (0.04, 0.04, 0.04, 1),
    "orange": (0.95, 0.55, 0.05, 1),
}
EMISSIVE = {"glow", "head", "tail", "amber", "blue"}

_parts = []


def reset(paint=None, glow=None):
    """Clear the scene and set preview colors for this car."""
    global _parts
    _parts = []
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    if paint:
        ROLE_COLORS["paint"] = paint
        ROLE_COLORS["paint2"] = tuple(c * 0.55 for c in paint[:3]) + (1,)
    if glow:
        ROLE_COLORS["glow"] = glow


def mat(role):
    m = bpy.data.materials.get(role)
    if m:
        return m
    m = bpy.data.materials.new(role)
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    c = ROLE_COLORS.get(role, (0.5, 0.5, 0.5, 1))
    b.inputs["Base Color"].default_value = c
    metallic = {"chrome": 1.0, "metal": 0.9, "gold": 1.0, "tank": 0.95, "paint": 0.4, "paint2": 0.4, "glass": 0.8}.get(role, 0.1)
    rough = {"chrome": 0.1, "glass": 0.05, "paint": 0.3, "paint2": 0.35, "rubber": 0.9, "dark": 0.6}.get(role, 0.45)
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = rough
    if role in EMISSIVE:
        b.inputs["Emission Color"].default_value = c
        b.inputs["Emission Strength"].default_value = 4.0
    return m


def _obj(name, me, role):
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(mat(role))
    _parts.append(o)
    return o


def _apply_mods(o):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    old = o.data
    o.modifiers.clear()
    o.data = me
    if old.users == 0:
        bpy.data.meshes.remove(old)


def _smooth(o, angle=35):
    me = o.data
    for p in me.polygons:
        p.use_smooth = True
    try:
        me.set_sharp_from_angle(angle=math.radians(angle))
    except Exception:
        pass


def _place(o, pos=(0, 0, 0), rot=(0, 0, 0), scl=(1, 1, 1)):
    o.location = Vector(pos)
    o.rotation_euler = Euler(rot, "XYZ")
    o.scale = Vector(scl)


def loft(name, sections, role="paint", subdiv=2, crease=0.0, smooth_angle=35, cap=True):
    """Body shell from cross sections, back to front.

    Each section is (z, y0, y1, y2, wb, wm, wt): bottom, belt line and roof heights, with the
    half widths at bottom, belt and roof. Subdivision rounds it into a car shape; crease sharpens
    the long belt-line edges.
    """
    bm = bmesh.new()
    rings = []
    for (z, y0, y1, y2, wb, wm, wt) in sections:
        pts = [(-wb, y0), (wb, y0), (wm, y1), (wt, y2), (-wt, y2), (-wm, y1)]
        rings.append([bm.verts.new((x, y, z)) for (x, y) in pts])
    n = 6
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if crease:
        cl = bm.edges.layers.float.get("crease_edge") or bm.edges.layers.float.new("crease_edge")
        for e in bm.edges:
            zs = {round(v.co.z, 4) for v in e.verts}
            if len(zs) == 2:  # longitudinal edge
                ys = [v.co.y for v in e.verts]
                e[cl] = crease
            else:
                e[cl] = crease * 0.5
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = _obj(name, me, role)
    if subdiv:
        m = o.modifiers.new("sub", "SUBSURF")
        m.levels = subdiv
        m.render_levels = subdiv
        _apply_mods(o)
    _smooth(o, smooth_angle)
    return o


def hull(name, verts, faces, role="paint", bevel=0.0, smooth_angle=30):
    """Arbitrary faceted shape from vertex and face lists (for angular stealth panels)."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    o = _obj(name, me, role)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    if bevel:
        m = o.modifiers.new("bev", "BEVEL")
        m.width = bevel
        m.segments = 2
        m.limit_method = "ANGLE"
        _apply_mods(o)
    _smooth(o, smooth_angle)
    return o


def box(name, size, pos=(0, 0, 0), role="dark", rot=(0, 0, 0), bevel=0.05, segs=3, taper=None):
    """Bevelled box. taper=(tx, tz) scales the top face for wedge shapes."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
        if taper and v.co.y > 0:
            v.co.x *= taper[0]
            v.co.z *= taper[1]
            if len(taper) > 2:
                v.co.z += taper[2]
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = _obj(name, me, role)
    _place(o, pos, rot)
    if bevel:
        m = o.modifiers.new("bev", "BEVEL")
        m.width = min(bevel, min(size) * 0.45)
        m.segments = segs
        m.limit_method = "ANGLE"
        _apply_mods(o)
    _smooth(o, 40)
    return o


def cyl(name, r1, r2, length, pos=(0, 0, 0), role="metal", axis="y", verts=24, rot=(0, 0, 0), bevel=0.0):
    """Cylinder or cone along a Godot axis ('x', 'y' or 'z'), r1 at the negative end."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts, radius1=r1, radius2=r2, depth=length)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = _obj(name, me, role)
    base = {"z": (0, 0, 0), "y": (-math.pi / 2, 0, 0), "x": (0, math.pi / 2, 0)}[axis]
    o.location = Vector(pos)
    o.rotation_euler = Euler(rot, "XYZ")
    o.rotation_mode = "XYZ"
    m_base = Euler(base, "XYZ").to_matrix().to_4x4()
    o.matrix_world = Matrix.Translation(Vector(pos)) @ Euler(rot, "XYZ").to_matrix().to_4x4() @ m_base
    if bevel:
        m = o.modifiers.new("bev", "BEVEL")
        m.width = bevel
        m.segments = 2
        m.limit_method = "ANGLE"
        _apply_mods(o)
    _smooth(o, 40)
    return o


def tube(name, a, b, r, role="chrome", verts=12):
    a, b = Vector(a), Vector(b)
    d = b - a
    o = cyl(name, r, r, d.length, (0, 0, 0), role, "z", verts)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    o.matrix_world = Matrix.Translation((a + b) / 2) @ rot
    return o


def sphere(name, r, pos=(0, 0, 0), role="metal", scl=(1, 1, 1), segs=24):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=segs // 2, radius=r)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = _obj(name, me, role)
    _place(o, pos, (0, 0, 0), scl)
    _smooth(o, 80)
    return o


def torus(name, major, minor, pos=(0, 0, 0), role="chrome", axis="x", segs=24):
    bm = bmesh.new()
    rings = []
    for i in range(segs):
        a = math.tau * i / segs
        ring = []
        for j in range(10):
            b = math.tau * j / 10
            rr = major + minor * math.cos(b)
            ring.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), minor * math.sin(b))))
        rings.append(ring)
    for i in range(segs):
        for j in range(10):
            a, b = rings[i], rings[(i + 1) % segs]
            bm.faces.new((a[j], a[(j + 1) % 10], b[(j + 1) % 10], b[j]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = _obj(name, me, role)
    base = {"z": (0, 0, 0), "y": (-math.pi / 2, 0, 0), "x": (0, math.pi / 2, 0)}[axis]
    _place(o, pos, base)
    _smooth(o, 80)
    return o


def cut_arches(body, wheels, pad=0.12, depth=0.9):
    """Cut wheel arches out of a body shell. wheels: list of (x, y, z, r)."""
    for i, (x, y, z, r) in enumerate(wheels):
        c = cyl("arch_cut_%d" % i, r + pad, r + pad, depth, (x, y, z), "dark", "x", 32)
        _parts.remove(c)
        m = body.modifiers.new("arch%d" % i, "BOOLEAN")
        m.operation = "DIFFERENCE"
        m.object = c
    _apply_mods(body)
    for o in list(bpy.data.objects):
        if o.name.startswith("arch_cut_"):
            bpy.data.objects.remove(o, do_unlink=True)
    _smooth(body, 35)


def arch_flares(wheels, role="dark", thick=0.12, width=0.3):
    """Fender lips around each arch (half torus over the wheel)."""
    for i, (x, y, z, r) in enumerate(wheels):
        bm = bmesh.new()
        segs = 16
        prev = None
        R = r + 0.14
        rings = []
        for k in range(segs + 1):
            a = math.pi * k / segs
            cy, cz = math.sin(a) * R, math.cos(a) * R
            ring = []
            for (dx, dr) in [(-width / 2, 0), (width / 2, 0), (width / 2, thick), (-width / 2, thick)]:
                f = (R + dr) / R
                ring.append(bm.verts.new((x + dx, y + cy * f, z + cz * f)))
            rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for j in range(4):
                bm.faces.new((a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]))
        bm.faces.new(rings[0])
        bm.faces.new(list(reversed(rings[-1])))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new("flare%d" % i)
        bm.to_mesh(me)
        bm.free()
        o = _obj("flare%d" % i, me, role)
        _smooth(o, 50)


def preview_wheels(wheels):
    """Plain wheels for preview renders only (the game draws its own)."""
    for i, (x, y, z, r, w) in enumerate(wheels):
        o = cyl("pw%d" % i, r, r, w, (x, y, z), "rubber", "x", 32)
        _parts.remove(o)
        h = cyl("ph%d" % i, r * 0.6, r * 0.6, w + 0.02, (x, y, z), "metal", "x", 24)
        _parts.remove(h)
        for o2 in (o, h):
            o2.matrix_world = Matrix.Rotation(math.radians(90), 4, "X") @ o2.matrix_world


def finish(style, out_dir, preview_dir=None, wheels=None):
    """Join parts, rotate into Blender's frame, export .glb and optionally render previews."""
    objs = [o for o in _parts if o.name in bpy.data.objects]
    for o in objs:
        o.select_set(True)
    with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs, selected_objects=objs):
        bpy.ops.object.join()
    body = objs[0]
    body.name = "Body_" + style
    body.data.name = "Body_" + style
    # Godot frame to Blender frame: rotate +90 degrees about X.
    body.matrix_world = Matrix.Rotation(math.radians(90), 4, "X") @ body.matrix_world
    with bpy.context.temp_override(active_object=body, selected_editable_objects=[body], selected_objects=[body]):
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for o in bpy.context.scene.objects:
        o.select_set(o == body)
    bpy.context.view_layer.objects.active = body
    path = "%s/%s.glb" % (out_dir, style)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_materials="EXPORT")
    info = {"path": path, "tris": sum(len(p.vertices) - 2 for p in body.data.polygons),
            "dims": tuple(round(d, 2) for d in body.dimensions)}
    if preview_dir:
        if wheels:
            preview_wheels(wheels)
        info["previews"] = render_previews(style, preview_dir)
    return info


def render_previews(style, preview_dir):
    scn = bpy.context.scene
    for o in list(scn.objects):
        if o.type in {"CAMERA", "LIGHT"}:
            bpy.data.objects.remove(o, do_unlink=True)
    try:
        scn.render.engine = "BLENDER_EEVEE"
    except Exception:
        scn.render.engine = "BLENDER_EEVEE_NEXT"
    scn.render.resolution_x = 960
    scn.render.resolution_y = 600
    scn.render.film_transparent = False
    world = scn.world or bpy.data.worlds.new("World")
    scn.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.32, 0.34, 0.38, 1)
    bg.inputs["Strength"].default_value = 0.9
    sun_d = bpy.data.lights.new("sun", "SUN")
    sun_d.energy = 3.5
    sun = bpy.data.objects.new("sun", sun_d)
    scn.collection.objects.link(sun)
    sun.rotation_euler = Euler((math.radians(50), math.radians(10), math.radians(-35)))
    # ground
    if "ground" not in bpy.data.objects:
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=40)
        me = bpy.data.meshes.new("ground")
        bm.to_mesh(me)
        bm.free()
        g = bpy.data.objects.new("ground", me)
        scn.collection.objects.link(g)
        gm = bpy.data.materials.new("ground_preview")
        gm.use_nodes = True
        gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.18, 0.17, 0.16, 1)
        me.materials.append(gm)
    body = [o for o in scn.objects if o.name.startswith("Body_")][0]
    zmin = min((body.matrix_world @ Vector(c)).z for c in body.bound_box)
    bpy.data.objects["ground"].location.z = zmin - 0.45
    size = max(body.dimensions)
    cam_d = bpy.data.cameras.new("cam")
    cam_d.lens = 50
    cam = bpy.data.objects.new("cam", cam_d)
    scn.collection.objects.link(cam)
    scn.camera = cam
    out = []
    centre = Vector((0, 0, body.dimensions.z * 0.45))
    for tag, az, el in [("front", -40, 18), ("rear", 145, 22), ("side", -90, 5)]:
        d = size * 1.55 + 2.5
        a = math.radians(az)
        e = math.radians(el)
        cam.location = centre + Vector((math.sin(a) * math.cos(e) * d, -math.cos(a) * math.cos(e) * d, math.sin(e) * d))
        cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
        p = "%s/%s_%s.png" % (preview_dir, style, tag)
        scn.render.filepath = p
        bpy.ops.render.render(write_still=True)
        out.append(p)
    return out
