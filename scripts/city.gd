class_name City
extends RefCounted
## A whole-city battleground. Avenues run in a grid out to the boundary; every block between
## them is one of:
##   tower    one to four buildings with alleys between them
##   rooftop  a building with a ramp up to its roof; pairs are linked by a skybridge over the street
##   hall     a covered building you drive straight through
##   park     grass, trees, hills to jump and a few pickups
##   plaza    an open square with a landmark in the middle and pickups around it
##   lot      a yard or car park with props to blow up
##   vault    the secret: a sealed block with one hidden way in and rare pickups
## On top of the grid: an elevated highway with ramps at both ends, a covered tunnel street,
## pickups at the crossroads, and the street graph the AI navigates by.
##
## cfg (from the level's "city" entry):
##   pitch [min, max]   distance between avenues
##   tower_h [min, max] tower heights
##   park, hall, lot    share of blocks of that kind
##   palette            facade colours
##   night              lit windows, street lights; otherwise daylight glass
##   edge               "wall", "water" or "cliff": what lies past the boundary
##   block_ground       ground colour inside blocks (sidewalks, plazas)
##   grass              park colour
##   props              prop kinds for lots and street clutter
##   landmark           "fountain", "statue", "tower", "dish" or "crane"

const ROAD := 18.0
const SIDEWALK := 3.0

var A: Arena
var S := 260.0
var cfg: Dictionary
var rng := RandomNumberGenerator.new()
var xs: Array[float] = []     # avenue centre lines along x (streets running along z)
var zs: Array[float] = []     # avenue centre lines along z (streets running along x)
var blocks: Array = []        # {pos, size: Vector2, h, type}
var nav: Array[Vector3] = []
var spawns: Array[Vector3] = []
var spawn_heads: Array[float] = []
var secret_rect := Rect2()
var hw_i := -1                # index into xs of the highway street
var _mats := {}

func build(arena: Arena, s: float, seed_key: String, c: Dictionary) -> void:
	A = arena
	S = s
	cfg = c
	rng.seed = hash(seed_key + "city")
	_lines()
	hw_i = xs.size() / 2 if cfg.get("layout", "grid") == "grid" else -1
	var grid := []
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var x0 := xs[i] + ROAD / 2.0
			var x1 := xs[i + 1] - ROAD / 2.0
			var z0 := zs[j] + ROAD / 2.0
			var z1 := zs[j + 1] - ROAD / 2.0
			grid.append({"i": i, "j": j, "c": Vector3((x0 + x1) / 2.0, 0, (z0 + z1) / 2.0), "hx": (x1 - x0) / 2.0, "hz": (z1 - z0) / 2.0, "type": ""})
	_assign(grid)
	_layout_assign(grid)
	for b in grid:
		_block_ground(b)
		match b.type:
			"tower": _tower(b)
			"rooftop": _rooftop(b)
			"hall": _hall(b)
			"park": _park(b)
			"plaza": _plaza(b)
			"lot": _lot(b)
			"vault": _vault(b)
	_skybridges(grid)
	_boundary()
	if _layout() == "grid":
		_highway()
	_tunnel(grid)
	_streets()
	_layout_features(grid)
	_nav_and_spawns()
	_drop_hazard_points()

# ---------------------------------------------------------------- layout

func _lines() -> void:
	var span := 2.0 * S - ROAD
	var pitch: Array = cfg.get("pitch", [62.0, 78.0])
	var avg: float = (pitch[0] + pitch[1]) / 2.0
	for arr in [xs, zs]:
		var n := maxi(3, int(round(span / avg)))
		for k in n + 1:
			var t := -span / 2.0 + span * k / n
			if k > 0 and k < n:
				t += rng.randf_range(-1.0, 1.0) * (pitch[1] - pitch[0]) * 0.3
			arr.append(t)

func _assign(grid: Array) -> void:
	for b in grid:
		b.type = "tower"
	# the block nearest the centre is the plaza; corners can hold the vault
	var best = grid[0]
	for b in grid:
		if b.c.length() < best.c.length():
			best = b
	best.type = "plaza"
	var corners := grid.filter(func(b): return (b.i == 0 or b.i == xs.size() - 2) and (b.j == 0 or b.j == zs.size() - 2))
	corners[rng.randi_range(0, corners.size() - 1)].type = "vault"
	var free := grid.filter(func(b): return b.type == "tower")
	free.shuffle()
	var n := free.size()
	var quota := [["park", cfg.get("park", 0.14)], ["hall", cfg.get("hall", 0.12)], ["lot", cfg.get("lot", 0.12)]]
	var k := 0
	for q in quota:
		for m in int(round(n * q[1])):
			if k < free.size():
				free[k].type = q[0]
				k += 1
	# rooftop pairs: neighbours across a street running along z (not the highway street)
	var pairs := 0
	for b in grid:
		if pairs >= 4 or b.type != "tower" or b.i + 1 == hw_i:
			continue
		for o in grid:
			if o.i == b.i + 1 and o.j == b.j and o.type == "tower" and rng.randf() < 0.6:
				b.type = "rooftop"
				o.type = "rooftop"
				b.pair = o
				pairs += 1
				break
	for b in grid:
		if b.type == "tower" and rng.randf() < 0.1:
			b.type = "rooftop"

# ---------------------------------------------------------------- materials

func _mat(kind: String, col := Color.BLACK) -> Material:
	var key := kind + str(col)
	if _mats.has(key):
		return _mats[key]
	var night: bool = cfg.get("night", false)
	var m: Material
	match kind:
		"facade":
			var fl: Array = cfg.get("facades", [])
			if fl.size() > 0:
				var tex: String = fl[absi(hash(str(col))) % fl.size()]
				var lum := maxf(col.get_luminance(), 0.15)
				var tn := Color(1, 1, 1).lerp(Color(col.r / lum, col.g / lum, col.b / lum), 0.45) * clampf(lum * 2.2, 0.55, 1.25)
				m = MK.photo(tex, tn, 0.22, {"normal_strength": 1.2})
				_mats[key] = m
				return m
			m = MK.surf(col, {"roughness": 0.75, "panel": 3.5, "grime": 0.35, "variation": 0.35, "world": true, "tex_scale": 0.09, "normal_strength": 0.5, "edge_wear": 0.2})
		"window":
			if cfg.get("pane_windows", true):
				var wm := ShaderMaterial.new()
				wm.shader = load("res://shaders/window.gdshader")
				wm.set_shader_parameter("night", night)
				wm.set_shader_parameter("glass", cfg.get("glass", Color(0.16, 0.24, 0.32)))
				if night:
					wm.set_shader_parameter("lit_b", Color(1, 0.35, 0.8) if rng.randf() < 0.4 else Color(0.6, 0.85, 1.0))
				m = wm
			elif night:
				m = MK.glow([Color(1.0, 0.78, 0.45), Color(0.6, 0.85, 1.0), Color(1, 0.3, 0.8)][rng.randi_range(0, 2)], 2.8)
			else:
				var g := StandardMaterial3D.new()
				g.albedo_color = Color(0.16, 0.24, 0.32)
				g.metallic = 0.85
				g.roughness = 0.08
				g.emission_enabled = true
				g.emission = Color(0.1, 0.16, 0.22)
				m = g
		"sidewalk":
			if cfg.has("walk_tex"):
				m = MK.photo(cfg.walk_tex, cfg.get("walk_tint", Color.WHITE), 0.3)
				_mats[key] = m
				return m
			m = MK.surf(cfg.get("block_ground", Color(0.52, 0.5, 0.47)), {"roughness": 0.85, "panel": 2.0, "grime": 0.3, "variation": 0.3, "world": true, "tex_scale": 0.08, "normal_strength": 0.4})
		"grass":
			if cfg.has("grass_tex"):
				m = MK.photo(cfg.grass_tex, cfg.get("grass_tint", Color.WHITE), 0.2, {"macro": 0.45})
				_mats[key] = m
				return m
			m = MK.surf(cfg.get("grass", Color(0.24, 0.42, 0.16)), {"albedo3": cfg.get("grass", Color(0.24, 0.42, 0.16)).lightened(0.25), "roughness": 0.95, "variation": 0.6, "grime": 0.2, "world": true, "tex_scale": 0.07, "normal_strength": 0.7})
		"deck":
			if cfg.has("deck_tex"):
				m = MK.photo(cfg.deck_tex, Color.WHITE, 0.25)
				_mats[key] = m
				return m
			m = MK.surf(Color(0.36, 0.36, 0.38), {"roughness": 0.8, "panel": 4.0, "grime": 0.4, "world": true, "tex_scale": 0.1, "normal_strength": 0.5})
		"hazard":
			m = MK.surf(Color(0.9, 0.7, 0.05), {"stripes": 1.4, "stripe_color": Color(0.06, 0.05, 0.04), "roughness": 0.6, "grime": 0.4, "world": true, "edge_wear": 0.4})
		"paint":
			m = MK.glow(Color(0.92, 0.9, 0.8), 0.25) if not night else MK.glow(Color(0.9, 0.9, 1.0), 0.9)
		"yellow":
			m = MK.glow(Color(0.95, 0.75, 0.1), 0.3) if not night else MK.glow(Color(1.0, 0.75, 0.1), 1.2)
		"lamp":
			m = MK.glow(Color(1.0, 0.85, 0.6), 6.0 if night else 1.5)
		"trunk":
			m = MK.surf(Color(0.3, 0.2, 0.12), {"roughness": 0.95, "variation": 0.4})
		"leaf":
			m = MK.surf(cfg.get("leaf", Color(0.2, 0.45, 0.15)), {"roughness": 0.9, "variation": 0.7, "albedo3": cfg.get("leaf", Color(0.2, 0.45, 0.15)).lightened(0.3), "tex_scale": 0.8})
		"metal":
			m = MK.metal(Color(0.32, 0.32, 0.34), 0.5)
		"water":
			var w := StandardMaterial3D.new()
			w.albedo_color = Color(0.08, 0.3, 0.42)
			w.metallic = 0.3
			w.roughness = 0.05
			m = w
	_mats[key] = m
	return m

func _palette() -> Color:
	var p: Array = cfg.get("palette", [Color(0.6, 0.55, 0.5)])
	return p[rng.randi_range(0, p.size() - 1)]

# ---------------------------------------------------------------- helpers

func _box(size: Vector3, pos: Vector3, mat: Material, rot_y := 0.0, shadows := true) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = pos + Vector3(0, size.y / 2.0, 0)
	b.rotation.y = rot_y
	A.add_child(b)
	MK.add(b, MK.box(size), mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, shadows)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	return b

func _deco(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, shadows := false) -> void:
	MK.add(A, mesh, mat, pos, rot, Vector3.ONE, shadows)

func _light(pos: Vector3, col: Color, energy: float, r: float) -> void:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_color = col
	o.light_energy = energy
	o.omni_range = r
	o.omni_attenuation = 1.3
	A.add_child(o)

## Wedge ramp rising along local +z from 0 to h over length l; rotation y = a.
func _ramp(pos: Vector3, w: float, l: float, h: float, a: float) -> void:
	var wedge := MK.hull8([Vector3(-w / 2, 0, -l / 2), Vector3(w / 2, 0, -l / 2), Vector3(w / 2, 0, l / 2), Vector3(-w / 2, 0, l / 2),
		Vector3(-w / 2, 0.02, -l / 2), Vector3(w / 2, 0.02, -l / 2), Vector3(w / 2, h, l / 2), Vector3(-w / 2, h, l / 2)])
	A._static_mesh(wedge, _mat("deck"), pos, Vector3(0, a, 0))
	for sx in [-1, 1]:
		_deco(MK.box(Vector3(0.3, 0.3, sqrt(l * l + h * h))), _mat("hazard"), pos + Vector3(sx * (w / 2 + 0.15), h / 2.0 + 0.15, 0).rotated(Vector3.UP, a) - Vector3(0, 0, 0), Vector3(-atan2(h, l), a, 0))

func _pad(pos: Vector3, pool: Array) -> void:
	A._pad(pos, pool[rng.randi_range(0, pool.size() - 1)])

func _record(c: Vector3, hx: float, hz: float, h: float, type: String) -> void:
	blocks.append({"pos": c, "size": Vector2(hx * 2.0, hz * 2.0), "h": h, "type": type})

func _windows(c: Vector3, w: float, d: float, h: float) -> void:
	var win := _mat("window")
	var night: bool = cfg.get("night", false)
	var floors := int(h / 3.6)
	for f in range(1, floors):
		if night and rng.randf() < 0.15:
			continue
		var y := c.y + f * 3.6
		for s in [-1, 1]:
			_deco(MK.box(Vector3(w * 0.86, 1.6, 0.12)), win, Vector3(c.x, y, c.z + s * (d / 2.0 + 0.07)))
			_deco(MK.box(Vector3(0.12, 1.6, d * 0.86)), win, Vector3(c.x + s * (w / 2.0 + 0.07), y, c.z))

# ---------------------------------------------------------------- blocks

func _block_ground(b: Dictionary) -> void:
	var mat := _mat("grass") if b.type == "park" or (b.type == "open" and _layout() in ["snowfield", "desert"]) else _mat("sidewalk")
	_deco(MK.box(Vector3(b.hx * 2.0, 0.08, b.hz * 2.0)), mat, b.c + Vector3(0, 0.0, 0))
	# kerb edge line so blocks read from the street
	_deco(MK.box(Vector3(b.hx * 2.0 + 0.4, 0.1, 0.4)), _mat("paint"), b.c + Vector3(0, 0.01, b.hz))
	_deco(MK.box(Vector3(b.hx * 2.0 + 0.4, 0.1, 0.4)), _mat("paint"), b.c + Vector3(0, 0.01, -b.hz))
	_deco(MK.box(Vector3(0.4, 0.1, b.hz * 2.0)), _mat("paint"), b.c + Vector3(b.hx, 0.01, 0))
	_deco(MK.box(Vector3(0.4, 0.1, b.hz * 2.0)), _mat("paint"), b.c + Vector3(-b.hx, 0.01, 0))

func _tower(b: Dictionary) -> void:
	var hx: float = b.hx - SIDEWALK
	var hz: float = b.hz - SIDEWALK
	var th: Array = cfg.get("tower_h", [14.0, 40.0])
	# split into 1, 2 or 4 buildings with drivable alleys between them
	var split := rng.randi_range(0, 2)
	var alley := 9.0
	var parts := []
	if split == 0 or hx < 18.0 or hz < 18.0:
		parts.append([b.c, hx, hz])
	elif split == 1:
		var along_x := rng.randf() < 0.5
		for s in [-1, 1]:
			if along_x:
				parts.append([b.c + Vector3(s * (hx + alley / 2.0) / 2.0, 0, 0), (hx - alley / 2.0) / 2.0, hz])
			else:
				parts.append([b.c + Vector3(0, 0, s * (hz + alley / 2.0) / 2.0), hx, (hz - alley / 2.0) / 2.0])
		nav.append(b.c)
	else:
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				parts.append([b.c + Vector3(sx * (hx + alley / 2.0) / 2.0, 0, sz * (hz + alley / 2.0) / 2.0), (hx - alley / 2.0) / 2.0, (hz - alley / 2.0) / 2.0])
		nav.append(b.c)
		if rng.randf() < 0.5:
			_pad(b.c + Vector3(0, 0.02, 0), ["homing", "fire", "health", "turbo"])
	for p in parts:
		var h := rng.randf_range(th[0], th[1])
		var w: float = p[1] * 2.0
		var d: float = p[2] * 2.0
		var col := _palette()
		_box(Vector3(w, h, d), p[0], _mat("facade", col))
		_windows(p[0], w, d, h)
		# ground floor band and a roof rim
		_deco(MK.box(Vector3(w + 0.3, 3.2, d + 0.3)), _mat("facade", col.darkened(0.45)), p[0] + Vector3(0, 1.6, 0))
		_deco(MK.box(Vector3(w + 0.6, 0.8, d + 0.6)), _mat("facade", col.lightened(0.2)), p[0] + Vector3(0, h, 0))
		if rng.randf() < 0.6:
			_deco(MK.box(Vector3(minf(w, 6.0), 2.4, minf(d, 6.0))), _mat("metal"), p[0] + Vector3(rng.randf_range(-w / 4, w / 4), h + 1.6, rng.randf_range(-d / 4, d / 4)))
		_record(p[0], p[1], p[2], h, "tower")

func _rooftop(b: Dictionary) -> void:
	var h: float = b.get("h", 0.0)
	if h == 0.0:
		h = rng.randf_range(7.0, 9.5)
		b.h = h
		if b.has("pair"):
			b.pair.h = h
	var hx: float = b.hx - SIDEWALK
	var hz: float = b.hz - SIDEWALK
	var ramp_l := minf(30.0, hz * 2.0 - 16.0)
	var rw := 11.0
	# the ramp climbs from the block's -z street side onto the roof
	var deck_d := hz * 2.0 - ramp_l
	var deck_c: Vector3 = b.c + Vector3(0, 0, -hz + ramp_l + deck_d / 2.0)
	b.deck_z = deck_c.z
	var col := _palette()
	_box(Vector3(hx * 2.0, h, deck_d), deck_c, _mat("facade", col))
	_windows(deck_c, hx * 2.0, deck_d, h)
	# flanks beside the ramp so its sides are walls, not drops
	var flank_w := hx - rw / 2.0 - 0.5
	if flank_w > 2.0:
		for s in [-1, 1]:
			_box(Vector3(flank_w, h * 0.5, ramp_l), b.c + Vector3(s * (hx - flank_w / 2.0), 0, -hz + ramp_l / 2.0), _mat("facade", col.darkened(0.3)))
	_ramp(b.c + Vector3(0, 0, -hz + ramp_l / 2.0), rw, ramp_l, h, 0.0)
	var top := deck_c + Vector3(0, h + 0.05, 0)
	_pad(top + Vector3(0, 0, -deck_d * 0.2), ["power", "homing", "fire", "napalm", "freeze", "shield"])
	if deck_d > 26.0:
		_pad(top + Vector3(0, 0, deck_d * 0.25), ["health", "turbo", "ricochet"])
	# a kicker on the far edge to jump back down to the street
	var k := 7.0
	var kl := 7.0
	var wedge := MK.hull8([Vector3(-k / 2, 0, -kl / 2), Vector3(k / 2, 0, -kl / 2), Vector3(k / 2, 0, kl / 2), Vector3(-k / 2, 0, kl / 2),
		Vector3(-k / 2, 0.02, -kl / 2), Vector3(k / 2, 0.02, -kl / 2), Vector3(k / 2, 1.6, kl / 2), Vector3(-k / 2, 1.6, kl / 2)])
	A._static_mesh(wedge, _mat("deck"), deck_c + Vector3(rng.randf_range(-hx * 0.4, hx * 0.4), h, deck_d / 2.0 - kl / 2.0 - 0.5))
	# parapet posts at the roof corners
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(Vector3(1.2, 1.0, 1.2), deck_c + Vector3(sx * (hx - 0.6), h, sz * (deck_d / 2.0 - 0.6)), _mat("hazard"))
	if cfg.get("night", false):
		_light(top + Vector3(0, 5, 0), Color(1, 0.8, 0.5), 2.5, 20.0)
	_record(deck_c, hx, deck_d / 2.0, h, "rooftop")
	nav.append(b.c + Vector3(0, 0, -hz - SIDEWALK - 2.0))

func _skybridges(grid: Array) -> void:
	for b in grid:
		if not b.has("pair"):
			continue
		var o: Dictionary = b.pair
		var h: float = b.h
		var x0: float = b.c.x + b.hx - SIDEWALK
		var x1: float = o.c.x - o.hx + SIDEWALK
		var gap := x1 - x0
		var bc := Vector3((x0 + x1) / 2.0, h - 0.8, b.deck_z)
		_box(Vector3(gap + 2.0, 0.8, 10.0), bc, _mat("deck"))
		for sz in [-1, 1]:
			_box(Vector3(gap + 2.0, 1.0, 0.4), bc + Vector3(0, 0.8, sz * 4.8), _mat("hazard"))
		if cfg.get("night", false):
			_light(bc + Vector3(0, -2, 0), Color(1, 0.8, 0.5), 2.0, 16.0)

func _hall(b: Dictionary) -> void:
	var hx: float = b.hx - SIDEWALK
	var hz: float = b.hz - SIDEWALK
	var h := 9.0
	var t := 1.2
	var door := 13.0
	var col := _palette()
	var m := _mat("facade", col)
	# long walls along x, end walls with doors facing the x streets
	for sz in [-1, 1]:
		_box(Vector3(hx * 2.0, h, t), b.c + Vector3(0, 0, sz * (hz - t / 2.0)), m)
	var seg := (hz * 2.0 - door) / 2.0
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(Vector3(t, h, seg), b.c + Vector3(sx * (hx - t / 2.0), 0, sz * (door / 2.0 + seg / 2.0)), m)
		_deco(MK.box(Vector3(0.3, 0.7, door)), _mat("hazard"), b.c + Vector3(sx * (hx + 0.1), h - 0.7, 0))
	_box(Vector3(hx * 2.0, 0.8, hz * 2.0), b.c + Vector3(0, h, 0), _mat("deck"))
	_windows(b.c + Vector3(0, 1.0, 0), hx * 2.0, hz * 2.0, h - 1.0)
	for k in 4:
		var lx := rng.randf_range(-hx + 5.0, hx - 5.0)
		var lz := rng.randf_range(-hz + 4.0, -door / 2.0 - 1.0) if k % 2 == 0 else rng.randf_range(door / 2.0 + 1.0, hz - 4.0)
		_box(Vector3(2.6, 2.6, 2.6), b.c + Vector3(lx, 0, lz), MK.surf(Color(0.45, 0.33, 0.2), {"roughness": 0.8, "panel": 1.3, "grime": 0.5, "tex_scale": 0.5}), rng.randf() * 0.6)
	_pad(b.c + Vector3(-hx * 0.4, 0.02, 0), ["health", "mines", "ricochet", "homing"])
	_pad(b.c + Vector3(hx * 0.4, 0.02, 0), ["fire", "napalm", "turbo", "freeze"])
	for sx in [-0.5, 0.5]:
		_light(b.c + Vector3(sx * hx, h - 1.5, 0), Color(1.0, 0.88, 0.65), 3.0, 20.0)
		_deco(MK.box(Vector3(3.0, 0.2, 0.6)), _mat("lamp"), b.c + Vector3(sx * hx, h - 0.5, 0))
	_record(b.c, hx, hz, h, "hall")
	nav.append(b.c)

func _park(b: Dictionary) -> void:
	var hx: float = b.hx
	var hz: float = b.hz
	# trees: solid trunks, leafy crowns
	var n := int(hx * hz / 140.0)
	for k in n:
		var p: Vector3 = b.c + Vector3(rng.randf_range(-hx + 4, hx - 4), 0, rng.randf_range(-hz + 4, hz - 4))
		if p.distance_to(b.c) < 12.0:
			continue
		var th := rng.randf_range(3.5, 6.0)
		var trunk := A._static_mesh(MK.cyl(0.35, 0.5, th, 8), _mat("trunk"), p + Vector3(0, th / 2.0, 0), Vector3.ZERO, false)
		var cr := rng.randf_range(2.2, 3.6)
		MK.add(trunk, MK.sphere(cr, 10), _mat("leaf"), Vector3(0, th / 2.0 + cr * 0.6, 0), Vector3.ZERO, Vector3(1, rng.randf_range(0.8, 1.2), 1))
	# two jump hills facing opposite ways
	for s in [-1, 1]:
		var kp: Vector3 = b.c + Vector3(s * hx * 0.45, 0, -s * hz * 0.2)
		var kl := 10.0
		var wedge := MK.hull8([Vector3(-4, 0, -kl / 2), Vector3(4, 0, -kl / 2), Vector3(4, 0, kl / 2), Vector3(-4, 0, kl / 2),
			Vector3(-4, 0.02, -kl / 2), Vector3(4, 0.02, -kl / 2), Vector3(4, 2.2, kl / 2), Vector3(-4, 2.2, kl / 2)])
		A._static_mesh(wedge, _mat("grass"), kp, Vector3(0, PI / 2.0 if s > 0 else -PI / 2.0, 0))
	if cfg.get("pond", false):
		A.zones.append({"t": "ice", "x": b.c.x, "z": b.c.z, "r": minf(hx, hz) * 0.35})
		_deco(MK.cyl(minf(hx, hz) * 0.35, minf(hx, hz) * 0.35, 0.1, 32), MK.surf(Color(0.75, 0.88, 1.0), {"roughness": 0.08, "metallic": 0.2, "world": true, "tex_scale": 0.1}), b.c + Vector3(0, 0.06, 0))
	_pad(b.c + Vector3(0, 0.02, 0), ["power", "homing", "health"])
	_pad(b.c + Vector3(hx * 0.6, 0.02, hz * 0.6), ["turbo", "napalm", "freeze", "shield"])
	_pad(b.c + Vector3(-hx * 0.6, 0.02, -hz * 0.6), ["fire", "mines", "ricochet", "health"])
	_record(b.c, hx, hz, 0.0, "park")
	nav.append(b.c)

func _plaza(b: Dictionary) -> void:
	var hx: float = b.hx
	var hz: float = b.hz
	var col: Color = cfg.get("landmark_color", Color(0.75, 0.7, 0.62))
	var lm := MK.surf(col, {"roughness": 0.6, "metallic": 0.2, "grime": 0.3, "variation": 0.3, "panel": 2.0})
	match cfg.get("landmark", "fountain"):
		"fountain":
			A._static_mesh(MK.cyl(7.0, 7.4, 1.0, 32), lm, b.c + Vector3(0, 0.5, 0), Vector3.ZERO, true)
			_deco(MK.cyl(6.4, 6.4, 0.1, 32), _mat("water"), b.c + Vector3(0, 0.9, 0))
			_box(Vector3(1.6, 6.0, 1.6), b.c, lm)
			_deco(MK.sphere(1.4, 16), MK.glow(Color(1.0, 0.85, 0.4), 2.0), b.c + Vector3(0, 7.0, 0))
		"statue":
			_box(Vector3(6, 3, 6), b.c, lm)
			_box(Vector3(2.0, 9.0, 2.0), b.c + Vector3(0, 3, 0), MK.metal(Color(0.55, 0.42, 0.25), 0.35))
			_deco(MK.sphere(1.8, 16), MK.metal(Color(0.6, 0.45, 0.25), 0.3), b.c + Vector3(0, 13.5, 0))
		"tower":
			_box(Vector3(5, 46, 5), b.c, lm)
			_deco(MK.cyl(4.0, 1.0, 6.0, 8), MK.metal(Color(0.7, 0.7, 0.72), 0.3), b.c + Vector3(0, 49, 0))
			_deco(MK.sphere(0.9, 10), MK.glow(Color(1, 0.2, 0.1), 8.0), b.c + Vector3(0, 52.5, 0))
		"dish":
			_box(Vector3(4, 10, 4), b.c, lm)
			_deco(MK.sphere(7.0, 20), MK.metal(Color(0.85, 0.85, 0.88), 0.3), b.c + Vector3(0, 14, 0), Vector3(0.6, 0, 0))
		"crane":
			_box(Vector3(3, 30, 3), b.c, MK.surf(Color(0.85, 0.55, 0.1), {"metallic": 0.6, "roughness": 0.5, "grime": 0.4, "edge_wear": 0.4}))
			_deco(MK.box(Vector3(40, 2, 2)), MK.surf(Color(0.85, 0.55, 0.1), {"metallic": 0.6, "roughness": 0.5}), b.c + Vector3(10, 30, 0), Vector3.ZERO, true)
	for k in 4:
		var a := k * PI / 2.0 + PI / 4.0
		var r := minf(hx, hz) * 0.6
		_pad(b.c + Vector3(sin(a) * r, 0.02, cos(a) * r), ["power", "homing", "health", "turbo", "freeze", "shield"])
	var dkinds: Array = cfg.get("props", ["kiosk"])
	for k in 4:
		var a := k * PI / 2.0
		var r := minf(hx, hz) * 0.82
		A._prop(dkinds[rng.randi_range(0, dkinds.size() - 1)] if dkinds.has("kiosk") or dkinds.has("tank") else "barrel", b.c + Vector3(sin(a) * r, 0, cos(a) * r))
	if cfg.get("night", false):
		_light(b.c + Vector3(0, 10, 0), Color(1, 0.85, 0.5), 5.0, 40.0)
	_record(b.c, hx, hz, 0.0, "plaza")
	nav.append(b.c + Vector3(hx * 0.5, 0, hz * 0.5))
	nav.append(b.c - Vector3(hx * 0.5, 0, hz * 0.5))

func _lot(b: Dictionary) -> void:
	var hx: float = b.hx
	var hz: float = b.hz
	var kinds: Array = cfg.get("props", ["scrap", "barrel", "tank"])
	# low walls around, open on two sides
	for s in [-1, 1]:
		_box(Vector3(hx * 0.7, 1.4, 0.8), b.c + Vector3(-hx * 0.3, 0, s * (hz - 0.4)), _mat("facade", _palette().darkened(0.3)))
	var n := int(hx * hz / 120.0)
	for k in n:
		var p: Vector3 = b.c + Vector3(rng.randf_range(-hx + 5, hx - 5), 0, rng.randf_range(-hz + 5, hz - 5))
		if p.distance_to(b.c) < 8.0:
			continue
		var pr := A._prop(kinds[rng.randi_range(0, kinds.size() - 1)], p)
		pr.rotation.y = rng.randf() * TAU
	_pad(b.c + Vector3(0, 0.02, 0), ["turbo", "fire", "napalm", "health", "mines"])
	_pad(b.c + Vector3(hx * 0.5, 0.02, -hz * 0.5), ["homing", "ricochet", "freeze"])
	if cfg.get("night", false):
		_light(b.c + Vector3(0, 8, 0), Color(1, 0.8, 0.5), 3.0, 26.0)
	_record(b.c, hx, hz, 1.4, "lot")
	nav.append(b.c)

func _vault(b: Dictionary) -> void:
	var hx: float = b.hx - SIDEWALK
	var hz: float = b.hz - SIDEWALK
	var h := 10.0
	var t := 1.5
	var slot := 6.0
	var m := _mat("facade", _palette().darkened(0.35))
	# the slot faces the city centre along z
	var sgn := -signf(b.c.z)
	_box(Vector3(hx * 2.0, h, t), b.c + Vector3(0, 0, -sgn * (hz - t / 2.0)), m)
	var seg := (hx * 2.0 - slot) / 2.0
	for sx in [-1, 1]:
		_box(Vector3(seg, h, t), b.c + Vector3(sx * (slot / 2.0 + seg / 2.0), 0, sgn * (hz - t / 2.0)), m)
		_box(Vector3(t, h, hz * 2.0), b.c + Vector3(sx * (hx - t / 2.0), 0, 0), m)
	_box(Vector3(hx * 2.0, 0.8, hz * 2.0), b.c + Vector3(0, h, 0), _mat("deck"))
	for k in 3:
		A._prop("scrap", b.c + Vector3((k - 1) * 4.5, 0, sgn * (hz + 5.0)))
	A._pad(b.c + Vector3(-6.0, 0.02, -sgn * 4.0), "power")
	A._pad(b.c + Vector3(6.0, 0.02, -sgn * 4.0), "health")
	A._pad(b.c + Vector3(0.0, 0.02, 0.0), "power")
	A._pad(b.c + Vector3(0.0, 0.02, -sgn * 9.0), "shield")
	_light(b.c + Vector3(0, h - 2.0, 0), Color(1.0, 0.8, 0.2), 4.0, 24.0)
	_deco(MK.box(Vector3(hx * 2.0 - 4.0, 0.1, hz * 2.0 - 4.0)), MK.glow(Color(1.0, 0.75, 0.2), 1.2), b.c + Vector3(0, 0.1, 0))
	_record(b.c, hx, hz, h, "vault")
	secret_rect = Rect2(Vector2(b.c.x - hx, b.c.z - hz), Vector2(hx * 2.0, hz * 2.0))

# ---------------------------------------------------------------- city-wide features

func _boundary() -> void:
	var edge: String = cfg.get("edge", "wall")
	var h := 7.0 if edge != "cliff" else 22.0
	var wm := _mat("facade", _palette().darkened(0.4)) if edge != "cliff" else MK.photo("cliff_side", cfg.get("cliff_color", Color(0.6, 0.42, 0.28)).lightened(0.4), 0.06, {"normal_strength": 1.5}) if true else MK.surf(cfg.get("cliff_color", Color(0.6, 0.42, 0.28)), {"roughness": 0.95, "cracks": 0.8, "variation": 0.7, "grime": 0.4, "world": true, "tex_scale": 0.05, "normal_strength": 1.4})
	for side in 4:
		var a := side * PI / 2.0
		var c := Vector3(0, 0, S + 1.5).rotated(Vector3.UP, a)
		if edge == "water" and side == 0:
			# harbour side: a low quay wall with railings so the water is visible from
			# the streets; an invisible barrier keeps cars in at full height
			_box(Vector3(2.0 * S + 6.0, 1.3, 3.0), c, _mat("metal"), a)
			var inv := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(2.0 * S + 6.0, h, 3.0)
			cs.shape = bs
			cs.position = Vector3(0, h / 2.0, 0)
			inv.add_child(cs)
			inv.position = c
			inv.rotation.y = a
			A.add_child(inv)
			for k in 60:
				var t := -S + (2.0 * S) * (k + 0.5) / 60.0
				_deco(MK.cyl(0.08, 0.08, 1.1, 6), _mat("hazard"), c + Vector3(t, 1.85, -1.0).rotated(Vector3.UP, a))
			_deco(MK.box(Vector3(2.0 * S + 6.0, 0.12, 0.12)), _mat("hazard"), c + Vector3(0, 2.4, -1.0).rotated(Vector3.UP, a), Vector3(0, a, 0))
			continue
		_box(Vector3(2.0 * S + 6.0, h, 3.0), c, wm, a)
		if edge != "cliff":
			_deco(MK.box(Vector3(2.0 * S + 6.0, 0.9, 0.1)), _mat("hazard"), c + Vector3(0, 1.4, 0) + Vector3(0, 0, -1.56).rotated(Vector3.UP, a), Vector3(0, a, 0))
	# what lies beyond
	var far := MK.surf(cfg.get("skyline", Color(0.5, 0.52, 0.56)), {"roughness": 0.9, "grime": 0.2, "world": true, "tex_scale": 0.05, "panel": 4.0})
	for side in 4:
		var a := side * PI / 2.0
		if edge == "water" and side == 0:
			_deco(MK.box(Vector3(2.0 * S + 800.0, 0.1, 400.0)), _mat("water"), Vector3(0, 0.08, S + 205.0).rotated(Vector3.UP, a), Vector3(0, a, 0))
			continue
		for k in 14:
			var t := rng.randf_range(-S - 40.0, S + 40.0)
			var r := S + rng.randf_range(20.0, 90.0)
			var hh := rng.randf_range(20.0, 90.0) if edge != "cliff" else rng.randf_range(30.0, 70.0)
			var p := Vector3(t, hh / 2.0, r).rotated(Vector3.UP, a)
			var m: Material = far if edge != "cliff" else wm
			_deco(MK.box(Vector3(rng.randf_range(16, 40), hh, rng.randf_range(16, 40))), m, p, Vector3(0, a + rng.randf_range(-0.2, 0.2), 0))

func _highway() -> void:
	if hw_i <= 0 or hw_i >= xs.size() - 1:
		return
	var x := xs[hw_i]
	var h := 9.0
	var w := 14.0
	var z0 := zs[1]
	var z1 := zs[zs.size() - 2]
	var ramp_l := 44.0
	var deck_l := (z1 - z0) - 2.0 * ramp_l
	if deck_l < 40.0:
		return
	var zc := (z0 + z1) / 2.0
	_box(Vector3(w, 1.0, deck_l), Vector3(x, h - 1.0, zc), _mat("deck"))
	for s in [-1, 1]:
		_box(Vector3(0.6, 1.1, deck_l), Vector3(x + s * (w / 2.0 - 0.3), h, zc), _mat("hazard"))
		_ramp(Vector3(x, 0, zc + s * (deck_l / 2.0 + ramp_l / 2.0)), w, ramp_l, h, PI if s > 0 else 0.0)
	# pillars down the street edges
	var n := int(deck_l / 30.0)
	for k in n + 1:
		var z := zc - deck_l / 2.0 + deck_l * k / maxf(n, 1)
		for s in [-1, 1]:
			_box(Vector3(1.2, h - 1.0, 1.2), Vector3(x + s * (w / 2.0 - 1.2), 0, z), _mat("deck"))
	# lane paint and lamps on top
	for k in int(deck_l / 12.0):
		_deco(MK.box(Vector3(0.3, 0.05, 5.0)), _mat("paint"), Vector3(x, h + 0.03, zc - deck_l / 2.0 + 6.0 + k * 12.0))
	_pad(Vector3(x, h + 0.05, zc), ["power"])
	_pad(Vector3(x, h + 0.05, zc - deck_l * 0.35), ["homing", "turbo"])
	_pad(Vector3(x, h + 0.05, zc + deck_l * 0.35), ["health", "shield"])
	if cfg.get("night", false):
		for k in 3:
			_light(Vector3(x, h + 6.0, zc + (k - 1) * deck_l * 0.35), Color(1, 0.8, 0.5), 3.0, 26.0)

func _tunnel(grid: Array) -> void:
	# roof over one street segment running along x, between two tower blocks
	for tries in 20:
		var j := rng.randi_range(1, zs.size() - 2)
		var i := rng.randi_range(0, xs.size() - 2)
		if i == hw_i or i + 1 == hw_i:
			continue
		var x0 := xs[i] + ROAD / 2.0
		var x1 := xs[i + 1] - ROAD / 2.0
		var z := zs[j]
		var h := 7.0
		var l := x1 - x0
		_box(Vector3(l, 1.5, ROAD + 2.0 * SIDEWALK), Vector3((x0 + x1) / 2.0, h, z), _mat("facade", _palette().darkened(0.2)))
		for s in [-1, 1]:
			_box(Vector3(l, h, 1.0), Vector3((x0 + x1) / 2.0, 0, z + s * (ROAD / 2.0 + SIDEWALK - 0.5)), _mat("facade", _palette().darkened(0.35)))
		for k in 3:
			var px := x0 + l * (k + 0.5) / 3.0
			_light(Vector3(px, h - 1.0, z), Color(1.0, 0.75, 0.4), 3.0, 16.0)
			_deco(MK.box(Vector3(4.0, 0.2, 0.6)), _mat("lamp"), Vector3(px, h - 0.2, z))
		_pad(Vector3((x0 + x1) / 2.0, 0.02, z), ["power", "homing", "napalm"])
		return

func _streets() -> void:
	var night: bool = cfg.get("night", false)
	# centre-line dashes along every street, skipping the crossings
	for x in xs:
		for j in zs.size() - 1:
			var a := zs[j] + ROAD / 2.0 + 2.0
			var b := zs[j + 1] - ROAD / 2.0 - 2.0
			var n := int((b - a) / 8.0)
			for k in n:
				_deco(MK.box(Vector3(0.35, 0.04, 4.0)), _mat("yellow"), Vector3(x, 0.02, a + 4.0 + k * 8.0))
	for z in zs:
		for i in xs.size() - 1:
			var a := xs[i] + ROAD / 2.0 + 2.0
			var b := xs[i + 1] - ROAD / 2.0 - 2.0
			var n := int((b - a) / 8.0)
			for k in n:
				_deco(MK.box(Vector3(4.0, 0.04, 0.35)), _mat("yellow"), Vector3(a + 4.0 + k * 8.0, 0.02, z))
	# crosswalk stripes at each crossing
	for x in xs:
		for z in zs:
			for s in [-1, 1]:
				for k in 5:
					_deco(MK.box(Vector3(1.0, 0.04, 3.0)), _mat("paint"), Vector3(x - 6.0 + k * 3.0, 0.02, z + s * (ROAD / 2.0 - 1.5)))
	# street lamps at block corners (on the sidewalk, no collision)
	var post := MK.metal(Color(0.22, 0.22, 0.24), 0.5)
	var lit := 0
	for i in xs.size():
		for j in zs.size():
			if (i + j) % 2 == 1:
				continue
			var p := Vector3(xs[i] + ROAD / 2.0 + 1.2, 0, zs[j] + ROAD / 2.0 + 1.2)
			if absf(p.x) > S - 4.0 or absf(p.z) > S - 4.0:
				continue
			_deco(MK.cyl(0.18, 0.22, 8.0, 8), post, p + Vector3(0, 4.0, 0), Vector3.ZERO, true)
			_deco(MK.box(Vector3(1.6, 0.25, 0.6)), _mat("lamp"), p + Vector3(-0.6, 8.0, -0.6))
			if night and lit < 28:
				lit += 1
				_light(p + Vector3(-2, 7.0, -2), Color(1.0, 0.8, 0.55), 2.5, 24.0)
	# rain puddles in the lanes: they mirror cars, lights and signs
	var pud_n: int = cfg.get("puddles", 0)
	if pud_n > 0:
		var psh: Shader = load("res://shaders/puddle.gdshader")
		var pmats := []
		for k in 4:
			var pm := ShaderMaterial.new()
			pm.shader = psh
			pm.set_shader_parameter("noise_tex", MK.noise_tex())
			pm.set_shader_parameter("seed", k * 0.37)
			pmats.append(pm)
		for k in pud_n:
			var horiz := rng.randf() < 0.5
			var p: Vector3
			if horiz:
				p = Vector3(rng.randf_range(-S * 0.85, S * 0.85), 0.035, zs[rng.randi_range(0, zs.size() - 1)] + rng.randf_range(-ROAD * 0.35, ROAD * 0.35))
			else:
				p = Vector3(xs[rng.randi_range(0, xs.size() - 1)] + rng.randf_range(-ROAD * 0.35, ROAD * 0.35), 0.035, rng.randf_range(-S * 0.85, S * 0.85))
			var pq := PlaneMesh.new()
			var sz := rng.randf_range(3.0, 7.0)
			pq.size = Vector2(sz, sz * rng.randf_range(0.6, 1.4))
			_deco(pq, pmats[k % 4], p, Vector3(0, rng.randf() * TAU, 0))
	# parked cars along the kerbs, mid-block, and traffic lights at some crossings
	if cfg.get("parked", true):
		var kerb := ROAD / 2.0 - 1.6
		for i in xs.size():
			if i == hw_i:
				continue
			for j in zs.size() - 1:
				var seg := zs[j + 1] - zs[j] - ROAD
				if seg < 20.0:
					continue
				for side in [-1, 1]:
					if rng.randf() < 0.28:
						var z0 := zs[j] + ROAD / 2.0 + seg * rng.randf_range(0.3, 0.7)
						var pr: Prop = A._prop("parked", Vector3(xs[i] + side * kerb, 0, z0))
						pr.rotation.y = 0.0 if side > 0 else PI
		for j in zs.size():
			for i in xs.size() - 1:
				var seg := xs[i + 1] - xs[i] - ROAD
				if seg < 20.0:
					continue
				for side in [-1, 1]:
					if rng.randf() < 0.28:
						var x0 := xs[i] + ROAD / 2.0 + seg * rng.randf_range(0.3, 0.7)
						var pr: Prop = A._prop("parked", Vector3(x0, 0, zs[j] + side * kerb))
						pr.rotation.y = PI / 2.0 if side > 0 else -PI / 2.0
	var tl_post := MK.metal(Color(0.15, 0.15, 0.16), 0.5)
	var tl_cols := [Color(1, 0.1, 0.05), Color(1, 0.7, 0.05), Color(0.1, 1, 0.35)]
	for i in xs.size():
		for j in zs.size():
			if (i + j) % 2 == 0 or rng.randf() > 0.7:
				continue
			var p := Vector3(xs[i] - ROAD / 2.0 - 1.2, 0, zs[j] - ROAD / 2.0 - 1.2)
			if absf(p.x) > S - 4.0 or absf(p.z) > S - 4.0:
				continue
			_deco(MK.cyl(0.12, 0.14, 4.6, 8), tl_post, p + Vector3(0, 2.3, 0), Vector3.ZERO, true)
			_deco(MK.box(Vector3(0.45, 1.3, 0.4)), tl_post, p + Vector3(0, 4.6, 0))
			var on := rng.randi() % 3
			for k in 3:
				var lc: Color = tl_cols[k]
				_deco(MK.sphere(0.13, 8), MK.glow(lc, 5.0) if k == on else MK.paint(lc.darkened(0.8)), p + Vector3(0, 5.0 - k * 0.38, 0.21))
	# pickups at about half the crossings, props by the kerbs
	var pool := ["homing", "homing", "fire", "fire", "napalm", "mines", "ricochet", "power", "health", "health", "turbo", "freeze", "shield"]
	var kinds: Array = cfg.get("props", ["barrel"])
	for i in xs.size():
		for j in zs.size():
			if i == hw_i and (j <= 1 or j >= zs.size() - 2):
				continue
			if rng.randf() < 0.5:
				_pad(Vector3(xs[i], 0.02, zs[j]), pool)
			if rng.randf() < 0.3 and i > 0 and j > 0:
				A._prop(kinds[rng.randi_range(0, kinds.size() - 1)] if rng.randf() < 0.5 else "barrel", Vector3(xs[i] - ROAD / 2.0 + 2.0, 0, zs[j] - ROAD / 2.0 - 3.0))

func _nav_and_spawns() -> void:
	for i in xs.size():
		for j in zs.size():
			var p := Vector3(xs[i], 0, zs[j])
			nav.append(p)
			if j < zs.size() - 1:
				nav.append(Vector3(xs[i], 0, (zs[j] + zs[j + 1]) / 2.0))
			if i < xs.size() - 1:
				nav.append(Vector3((xs[i] + xs[i + 1]) / 2.0, 0, zs[j]))
	# spawns: mid-street points, facing along the street, away from the highway ramps
	for i in xs.size():
		for j in zs.size() - 1:
			if i == hw_i:
				continue
			var p := Vector3(xs[i], 0, (zs[j] + zs[j + 1]) / 2.0)
			spawns.append(p)
			spawn_heads.append(0.0 if p.z < 0.0 else PI)
	# shuffle in pairs so spawns spread over the whole map
	var order := range(spawns.size())
	var tmp_s: Array[Vector3] = []
	var tmp_h: Array[float] = []
	order.shuffle()
	for k in order:
		tmp_s.append(spawns[k])
		tmp_h.append(spawn_heads[k])
	spawns = tmp_s
	spawn_heads = tmp_h


# ---------------------------------------------------------------- per-map layouts
## Each map has its own shape on top of the street grid (city.layout):
##   grid       dense towers, highway and tunnel (Downtown)
##   harbor     a harbour basin of deep water, streets as causeways, piers (Docks)
##   snowfield  open snow, a frozen lake, humps and a ski jump (Frostpeak)
##   desert     a small town in open sand with mesas and dunes (Dustwater)
##   elevated   an elevated ring road over dense streets, electrified alleys (Neon)
##   factory    a giant open-sided steel hall with molten channels and catwalks (Ironworks)
##   river      a lava river with two bridges (Smelter Square)
##   pyramid    a stepped pyramid at the centre to fight over (The Crown)

func _layout() -> String:
	return cfg.get("layout", "grid")

func _centre_idx(arr: Array[float]) -> int:
	var best := 0
	for k in arr.size():
		if absf(arr[k]) < absf(arr[best]):
			best = k
	return best

## The arena's outline: false where a block lies outside the playable shape.
func _inside(c: Vector3) -> bool:
	var x := c.x / S
	var z := c.z / S
	match _layout():
		"grid":       # L-shaped city: the north-east quarter is a solid mass of buildings
			return not (x > 0.12 and z < -0.12)
		"harbor":     # a long strip of quays winding along the shore
			return absf(z - 0.42 * sin(x * 2.6)) < 0.36
		"snowfield":  # a round bowl in the mountains
			return x * x + z * z < 0.8
		"desert":     # a branching canyon
			var pts := [Vector2(-1.1, -0.55), Vector2(-0.35, -0.2), Vector2(0.0, 0.0), Vector2(0.45, 0.15), Vector2(1.1, -0.15)]
			var branch := [Vector2(0.0, 0.0), Vector2(0.05, 0.5), Vector2(-0.3, 1.1)]
			var q := Vector2(x, z)
			return _dist_poly(q, pts) < 0.3 or _dist_poly(q, branch) < 0.24
		"elevated":   # octagon: corners cut off
			return absf(x) + absf(z) < 1.45
		"factory":    # a cross of four wings around the central hall
			return absf(x) < 0.42 or absf(z) < 0.42
		"river":
			return x * x + z * z < 0.92
		"pyramid":    # diamond around the pyramid
			return absf(x) + absf(z) < 1.2
	return true

func _dist_poly(q: Vector2, pts: Array) -> float:
	var best := 1e9
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var t := clampf((q - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		best = minf(best, q.distance_to(a + (b - a) * t))
	return best

var _void_rects: Array = []   # Rect2 in x/z of the solid (or sea) cells outside the outline

func in_void(p: Vector3) -> bool:
	for r in _void_rects:
		if r.has_point(Vector2(p.x, p.z)):
			return true
	return false

func _layout_assign(grid: Array) -> void:
	var pitch: Array = cfg.get("pitch", [62.0, 78.0])
	var avg: float = (pitch[0] + pitch[1]) / 2.0
	var had_vault := false
	for b in grid:
		if not _inside(b.c):
			had_vault = had_vault or b.type == "vault"
			b.type = "void"
	# the secret vault moves to the playable block farthest from the centre
	if had_vault:
		var far = null
		for b in grid:
			if b.type in ["tower", "hall", "lot", "park", "rooftop"] and (far == null or b.c.length() > far.c.length()):
				far = b
		if far:
			far.type = "vault"
	match _layout():
		"harbor":
			pass
		"snowfield":
			for b in grid:
				if b.type == "vault" or b.type == "void":
					continue
				if b.c.length() < avg * 1.05:
					b.type = "open"
				elif b.type in ["tower", "rooftop"] and rng.randf() < 0.7:
					b.type = "open"
				elif b.type == "tower":
					b.type = "hall"
		"desert":
			for b in grid:
				if b.type in ["vault", "plaza", "void"]:
					continue
				if b.c.length() > avg * 1.3:
					b.type = "mesa" if rng.randf() < 0.45 else "open"
		"factory":
			var ci := _centre_idx(xs)
			var cj := _centre_idx(zs)
			for b in grid:
				if (b.i == ci - 1 or b.i == ci) and (b.j == cj - 1 or b.j == cj):
					b.type = "factory"
		"pyramid":
			# an open marble court around the pyramid, ringed by tiered stands
			for b in grid:
				if b.type == "plaza":
					b.type = "pyramid"
				elif b.type in ["tower", "rooftop", "hall", "park"]:
					b.type = "open"
		"river":
			# a slag yard: low sheds, open ground with molten pools
			for b in grid:
				if b.type in ["tower", "rooftop", "park"]:
					b.type = "open" if rng.randf() < 0.6 else "hall"
	for b in grid:
		if b.has("pair") and (b.type != "rooftop" or b.pair.type != "rooftop"):
			b.erase("pair")

func _layout_features(grid: Array) -> void:
	_carve(grid)
	_landmark(grid)
	match _layout():
		"harbor": _harbor(grid)
		"snowfield": _snowfield(grid)
		"desert": _desert(grid)
		"elevated": _ring_road()
		"factory": _factory(grid)
		"river":
			_river()
			for b in grid:
				if b.type == "open":
					A._zone({"t": "lava", "x": b.c.x + rng.randf_range(-6, 6), "z": b.c.z + rng.randf_range(-6, 6), "r": rng.randf_range(4.5, 7.0)})
					for k in 3:
						A._prop(["scrap", "barrel", "tank"][k], b.c + Vector3(rng.randf_range(-b.hx, b.hx) * 0.7, 0, rng.randf_range(-b.hz, b.hz) * 0.7))
		"pyramid":
			for b in grid:
				if b.type == "pyramid":
					_pyramid(b)
				elif b.type == "open":
					# obelisks for cover at the court's corners
					for sx in [-1, 1]:
						for sz in [-1, 1]:
							var op: Vector3 = b.c + Vector3(sx * b.hx * 0.55, 0, sz * b.hz * 0.55)
							_box(Vector3(2.4, 9.0, 2.4), op, _mat("sidewalk"))
							_deco(MK.box(Vector3(2.8, 0.5, 2.8)), MK.glow(Color(1.0, 0.8, 0.3), 3.0), op + Vector3(0, 9.0, 0))

## A raised deck from y0 to y0+h with ramps (length m) on the given sides (0 +z, 1 -z, 2 +x, 3 -x).
func _tier(c: Vector3, hw: float, hd: float, y0: float, h: float, m: float, mat: Material, sides := [0, 1, 2, 3], ramp_w := 14.0) -> void:
	_box(Vector3(hw * 2.0, h, hd * 2.0), Vector3(c.x, y0, c.z), mat)
	for sd in sides:
		var a: float = [PI, 0.0, -PI / 2.0, PI / 2.0][sd]
		var off: Vector3 = [Vector3(0, 0, hd + m / 2.0), Vector3(0, 0, -hd - m / 2.0), Vector3(hw + m / 2.0, 0, 0), Vector3(-hw - m / 2.0, 0, 0)][sd]
		var w := minf(ramp_w, (hw if sd < 2 else hd) * 2.0 * 0.8)
		var wedge := MK.hull8([Vector3(-w / 2, 0, -m / 2), Vector3(w / 2, 0, -m / 2), Vector3(w / 2, 0, m / 2), Vector3(-w / 2, 0, m / 2),
			Vector3(-w / 2, 0.02, -m / 2), Vector3(w / 2, 0.02, -m / 2), Vector3(w / 2, h, m / 2), Vector3(-w / 2, h, m / 2)])
		A._static_mesh(wedge, mat, Vector3(c.x, y0, c.z) + off, Vector3(0, a, 0))

## A low hump: two wedges back to back.
func _hump(p: Vector3, a: float, w := 10.0, l := 9.0, h := 1.8) -> void:
	var d := Vector3(0, 0, l / 2.0).rotated(Vector3.UP, a)
	_ramp(p - d, w, l, h, a)
	_ramp(p + d, w, l, h, a + PI)

func _slag_mat() -> Material:
	if not _mats.has("slag"):
		_mats["slag"] = MK.surf(Color(0.13, 0.1, 0.09), {"roughness": 0.9, "cracks": 1.0, "grime": 0.6, "variation": 0.6, "world": true, "tex_scale": 0.08, "emission": Color(1.0, 0.32, 0.05), "emission_energy": 0.35})
	return _mats["slag"]

func _rock_mat() -> Material:
	if not _mats.has("rock"):
		_mats["rock"] = MK.photo("cliff_side", cfg.get("cliff_color", Color(0.6, 0.42, 0.28)).lightened(0.3), 0.06, {"normal_strength": 1.5})
	return _mats["rock"]

func _harbor(grid: Array) -> void:
	# piers reach out into the sea from the quays, with a pickup at the end
	var made := 0
	for b in grid:
		if b.type != "void" or made >= 6:
			continue
		var land := _land_dir(grid, b)
		if land == Vector3.ZERO or rng.randf() < 0.35:
			continue
		made += 1
		var pl: float = (b.hz if absf(land.z) > 0.0 else b.hx) * 1.4
		var a := atan2(-land.x, -land.z)
		var start: Vector3 = b.c + land * ((b.hz if absf(land.z) > 0.0 else b.hx) + ROAD / 2.0)
		var mid := start - land * pl / 2.0
		_box(Vector3(9.0, 1.2, pl), mid, _mat("deck"), a)
		_pad(start - land * (pl - 3.0) + Vector3(0, 1.25, 0), ["power", "homing", "napalm", "health"])

## The side (unit vector) of block b that faces a playable neighbour, or zero.
func _land_dir(grid: Array, b: Dictionary) -> Vector3:
	for o in grid:
		if o.type == "void":
			continue
		if o.i == b.i and absi(o.j - b.j) == 1:
			return Vector3(0, 0, signf(o.c.z - b.c.z))
		if o.j == b.j and absi(o.i - b.i) == 1:
			return Vector3(signf(o.c.x - b.c.x), 0, 0)
	return Vector3.ZERO

## Fill every block outside the outline (and the streets between such blocks) with rock,
## sea or a mass of buildings, so each arena has its own shape instead of the square grid.
func _carve(grid: Array) -> void:
	var by := {}
	for b in grid:
		by[Vector2i(b.i, b.j)] = b
	var is_void := func(i: int, j: int) -> bool:
		if i < 0 or j < 0 or i >= xs.size() - 1 or j >= zs.size() - 1:
			return true
		return by[Vector2i(i, j)].type == "void"
	var lay := _layout()
	for b in grid:
		if b.type != "void":
			continue
		var x0: float = b.c.x - b.hx
		var x1: float = b.c.x + b.hx
		var z0: float = b.c.z - b.hz
		var z1: float = b.c.z + b.hz
		if is_void.call(b.i - 1, b.j):
			x0 = xs[b.i] if b.i > 0 else -S
		if is_void.call(b.i + 1, b.j):
			x1 = xs[b.i + 1] if b.i + 1 < xs.size() - 1 else S
		if is_void.call(b.i, b.j - 1):
			z0 = zs[b.j] if b.j > 0 else -S
		if is_void.call(b.i, b.j + 1):
			z1 = zs[b.j + 1] if b.j + 1 < zs.size() - 1 else S
		# outer street lines are the boundary: reach the wall
		if b.i == 0:
			x0 = -S
		if b.i == xs.size() - 2:
			x1 = S
		if b.j == 0:
			z0 = -S
		if b.j == zs.size() - 2:
			z1 = S
		var c := Vector3((x0 + x1) / 2.0, 0, (z0 + z1) / 2.0)
		var hx := (x1 - x0) / 2.0
		var hz := (z1 - z0) / 2.0
		_void_rects.append(Rect2(x0, z0, x1 - x0, z1 - z0))
		match lay:
			"harbor":
				A.zones.append({"t": "water", "x": c.x, "z": c.z, "hw": hx, "hd": hz})
				_deco(MK.box(Vector3(hx * 2.0, 0.1, hz * 2.0)), _mat("water"), c + Vector3(0, 0.55, 0))
				_record(c, hx, hz, 2.0, "sea")
			"snowfield", "desert":
				var h := rng.randf_range(16.0, 26.0)
				_box(Vector3(hx * 2.0, h, hz * 2.0), c, _rock_mat())
				_record(c, hx, hz, h, "rock")
			"river":
				# the smelter's slag walls glow from the cracks
				var h := rng.randf_range(12.0, 20.0)
				_box(Vector3(hx * 2.0, h, hz * 2.0), c, _slag_mat())
				_record(c, hx, hz, h, "rock")
			"pyramid":
				# tiered stands stepping up away from the court
				var stone := _mat("sidewalk")
				for t in 3:
					_box(Vector3(hx * 2.0 - t * 8.0, 5.0 + t * 5.0, hz * 2.0 - t * 8.0), c, stone)
				_deco(MK.box(Vector3(hx * 2.0 - 15.0, 0.4, hz * 2.0 - 15.0)), MK.glow(Color(0.7, 0.4, 1.0), 2.0), c + Vector3(0, 15.1, 0))
				_record(c, hx, hz, 15.0, "stands")
			"factory":
				# corrugated sheds with chimneys
				var h := rng.randf_range(16.0, 24.0)
				_box(Vector3(hx * 2.0, h, hz * 2.0), c, _mat("facade", _palette().darkened(0.45)))
				for k in rng.randi_range(1, 3):
					var cp := c + Vector3(rng.randf_range(-hx, hx) * 0.6, h, rng.randf_range(-hz, hz) * 0.6)
					_deco(MK.cyl(2.2, 2.8, 26.0, 16), _mat("metal"), cp + Vector3(0, 13.0, 0), Vector3.ZERO, true)
					_deco(MK.cyl(2.3, 2.3, 1.2, 16), MK.glow(Color(1.0, 0.45, 0.1), 2.5), cp + Vector3(0, 25.0, 0))
				_record(c, hx, hz, h, "mass")
			_:
				var h := rng.randf_range(22.0, 40.0)
				_box(Vector3(hx * 2.0, h, hz * 2.0), c, _mat("facade", _palette().darkened(0.3)))
				_windows(c, hx * 2.0, hz * 2.0, h)
				_record(c, hx, hz, h, "mass")
	# quay kerbs where the sea meets land
	if lay == "harbor":
		for r in _void_rects:
			for e in [[Vector3(r.position.x + r.size.x / 2.0, 0.15, r.position.y), Vector3(r.size.x, 0.35, 0.3)], [Vector3(r.position.x + r.size.x / 2.0, 0.15, r.end.y), Vector3(r.size.x, 0.35, 0.3)],
					[Vector3(r.position.x, 0.15, r.position.y + r.size.y / 2.0), Vector3(0.3, 0.35, r.size.y)], [Vector3(r.end.x, 0.15, r.position.y + r.size.y / 2.0), Vector3(0.3, 0.35, r.size.y)]]:
				_deco(MK.box(e[1]), _mat("hazard"), e[0])
	# anything the streets pass already placed inside the solid cells goes away
	for pd in A.pads.duplicate():
		if in_void(pd.pos):
			if is_instance_valid(pd.node):
				pd.node.queue_free()
			A.pads.erase(pd)
	for pr in A.props.duplicate():
		if is_instance_valid(pr) and in_void(pr.global_position if pr.is_inside_tree() else pr.position):
			pr.queue_free()
			A.props.erase(pr)

func _snowfield(grid: Array) -> void:
	var pitch: Array = cfg.get("pitch", [62.0, 78.0])
	var avg: float = (pitch[0] + pitch[1]) / 2.0
	var lake_r := avg * 0.95
	A._zone({"t": "ice", "x": 0.0, "z": 0.0, "r": lake_r})
	_pad(Vector3(0, 0.05, 0), ["power"])
	var jumped := false
	for b in grid:
		if b.type != "open":
			continue
		var d: float = b.c.length()
		if d < lake_r + 6.0:
			continue
		if not jumped and d < avg * 1.9:
			# ski jump: a long ramp aimed at the lake, high enough to clear a good part of it
			jumped = true
			var a := atan2(-b.c.x, -b.c.z)
			_ramp(b.c, 12.0, 34.0, 7.0, a)
			_deco(MK.box(Vector3(14.0, 0.4, 1.0)), _mat("hazard"), b.c + Vector3(0, 7.2, 17.0).rotated(Vector3.UP, a))
			continue
		for k in 2:
			var p: Vector3 = b.c + Vector3(rng.randf_range(-b.hx, b.hx) * 0.5, 0, rng.randf_range(-b.hz, b.hz) * 0.5)
			_hump(p, rng.randf() * TAU, 12.0, 9.0, rng.randf_range(1.4, 2.4))

func _desert(grid: Array) -> void:
	for b in grid:
		match b.type:
			"mesa":
				var hx: float = b.hx * 0.55
				var hz: float = b.hz * 0.55
				var h := rng.randf_range(6.0, 10.0)
				var side := rng.randi_range(0, 3)
				_tier(b.c, hx, hz, 0.0, h, h * 3.4, _rock_mat(), [side, (side + 2) % 4], 10.0)
				_pad(b.c + Vector3(0, h + 0.05, 0), ["power", "homing", "ricochet", "health"])
			"open":
				for k in 2:
					var p: Vector3 = b.c + Vector3(rng.randf_range(-b.hx, b.hx) * 0.5, 0, rng.randf_range(-b.hz, b.hz) * 0.5)
					_hump(p, rng.randf() * TAU, 14.0, 10.0, rng.randf_range(1.2, 2.2))

func _ring_road() -> void:
	var n := xs.size()
	var m := zs.size()
	if n < 4 or m < 4:
		return
	var h := 7.0
	var w := 14.0
	var deck := _mat("deck")
	var x0 := xs[1]
	var x1 := xs[n - 2]
	var z0 := zs[1]
	var z1 := zs[m - 2]
	var segs := [[Vector3(x0, h, (z0 + z1) / 2.0), Vector3(w, 1.0, z1 - z0 + w)], [Vector3(x1, h, (z0 + z1) / 2.0), Vector3(w, 1.0, z1 - z0 + w)],
		[Vector3((x0 + x1) / 2.0, h, z0), Vector3(x1 - x0 + w, 1.0, w)], [Vector3((x0 + x1) / 2.0, h, z1), Vector3(x1 - x0 + w, 1.0, w)]]
	var glow := MK.glow(Color(1.0, 0.2, 0.8), 4.0)
	for sg in segs:
		var c: Vector3 = sg[0]
		var sz: Vector3 = sg[1]
		_box(sz, c, deck)
		# neon edge strips along both sides
		var along_z: bool = sz.z > sz.x
		for s in [-1, 1]:
			var o := Vector3(s * (w / 2.0 - 0.2), 1.05, 0) if along_z else Vector3(0, 1.05, s * (w / 2.0 - 0.2))
			_deco(MK.box(Vector3(0.25, 0.15, sz.z) if along_z else Vector3(sz.x, 0.15, 0.25)), glow, c + o)
		# columns on the sidewalks, a beam under the deck
		var length: float = sz.z if along_z else sz.x
		for k in int(length / 24.0) + 1:
			var t := -length / 2.0 + w / 2.0 + k * 24.0
			var cc := c + (Vector3(0, 0, t) if along_z else Vector3(t, 0, 0))
			for s in [-1, 1]:
				var po := cc + (Vector3(s * (ROAD / 2.0 + 1.2), 0, 0) if along_z else Vector3(0, 0, s * (ROAD / 2.0 + 1.2)))
				_box(Vector3(1.2, h, 1.2), Vector3(po.x, 0, po.z), _mat("metal"))
			_deco(MK.box(Vector3(ROAD + 4.0, 0.6, 1.0) if along_z else Vector3(1.0, 0.6, ROAD + 4.0)), _mat("metal"), Vector3(cc.x, h - 0.3, cc.z))
	# on-ramps: from a cross street up to the ring, on all four sides
	var ri := n / 2
	var rj := m / 2
	_ramp(Vector3(x0 + w / 2.0 + 17.5, 0, zs[rj]), 12.0, 35.0, h + 1.0, -PI / 2.0)
	_ramp(Vector3(x1 - w / 2.0 - 17.5, 0, zs[rj]), 12.0, 35.0, h + 1.0, PI / 2.0)
	_ramp(Vector3(xs[ri], 0, z0 + w / 2.0 + 17.5), 12.0, 35.0, h + 1.0, PI)
	_ramp(Vector3(xs[ri], 0, z1 - w / 2.0 - 17.5), 12.0, 35.0, h + 1.0, 0.0)
	for k in 4:
		var c2: Vector3 = [Vector3(x0, h + 1.0, z0), Vector3(x1, h + 1.0, z0), Vector3(x0, h + 1.0, z1), Vector3(x1, h + 1.0, z1)][k]
		_pad(c2 + Vector3(0, 0.05, 0), ["power", "homing", "ricochet"])
	# electrified alleys: live cables on a few cross streets
	var made := 0
	for tries in 30:
		if made >= 4:
			break
		var i := rng.randi_range(1, n - 3)
		var j := rng.randi_range(2, m - 3)
		if j == rj:
			continue
		A._zone({"t": "shock", "x": (xs[i] + xs[i + 1]) / 2.0, "z": zs[j], "hw": 9.0, "hd": 4.0})
		made += 1

func _factory(grid: Array) -> void:
	var ci := _centre_idx(xs)
	var cj := _centre_idx(zs)
	if ci < 1 or cj < 1 or ci >= xs.size() - 1 or cj >= zs.size() - 1:
		return
	var x0 := xs[ci - 1]
	var x1 := xs[ci + 1]
	var z0 := zs[cj - 1]
	var z1 := zs[cj + 1]
	var roof_h := 20.0
	var steel := _mat("metal")
	# roof slabs with gaps for light, on columns at the block corners
	var cx := (x0 + x1) / 2.0
	var cz := (z0 + z1) / 2.0
	for k in 3:
		var zz := z0 + (z1 - z0) * (k + 0.5) / 3.0
		_box(Vector3(x1 - x0, 1.0, (z1 - z0) / 3.0 - 6.0), Vector3(cx, roof_h, zz), _mat("facade", _palette().darkened(0.3)))
		_light(Vector3(cx, roof_h - 2.0, zz), Color(1.0, 0.8, 0.55), 4.0, 40.0)
	for b in grid:
		if b.type != "factory":
			continue
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				_box(Vector3(1.6, roof_h, 1.6), b.c + Vector3(sx * (b.hx - 3.0), 0, sz * (b.hz - 3.0)), steel)
		# a molten channel across the outer side of the block
		var out := signf(b.c.z - cz)
		A._zone({"t": "lava", "x": b.c.x, "z": b.c.z + out * b.hz * 0.55, "hw": b.hx * 0.75, "hd": 2.6})
		# a catwalk deck with ramps on the inner side
		_tier(b.c - Vector3(0, 0, out * b.hz * 0.2), b.hx * 0.32, b.hz * 0.22, 0.0, 3.5, 11.0, _mat("deck"), [2, 3], 10.0)
		_pad(b.c - Vector3(0, 0, out * b.hz * 0.2) + Vector3(0, 3.55, 0), ["power", "fire", "napalm"])
	# a wrecking ball swings across the central crossroads
	A._wrecking_ball({"x": xs[ci], "z": zs[cj], "ax": "x", "amp": 11.0, "w": 0.9, "ph": 0.0})

func _river() -> void:
	var m := zs.size()
	var k := m / 2
	var z := (zs[k] + zs[k - 1]) / 2.0 if m % 2 == 0 else zs[k]
	z = zs[k]
	var hd := 7.0
	var bridges := [xs[1], xs[xs.size() - 2]]
	# lava everywhere along the street except under the two bridges
	var edges: Array = [-S]
	for bx in bridges:
		edges.append(bx - 9.0)
		edges.append(bx + 9.0)
	edges.append(S)
	for e in range(0, edges.size(), 2):
		var a: float = edges[e]
		var b2: float = edges[e + 1]
		if b2 - a > 2.0:
			A._zone({"t": "lava", "x": (a + b2) / 2.0, "z": z, "hw": (b2 - a) / 2.0, "hd": hd})
	for bx in bridges:
		_box(Vector3(14.0, 1.6, hd * 2.0 + 2.0), Vector3(bx, 0, z), _mat("deck"))
		for s in [-1, 1]:
			_ramp(Vector3(bx, 0, z + s * (hd + 1.0 + 5.0)), 14.0, 10.0, 1.6, PI if s > 0 else 0.0)
			_deco(MK.box(Vector3(0.4, 1.0, hd * 2.0 + 2.0)), _mat("hazard"), Vector3(bx + s * 7.2, 2.1, z))

func _pyramid(b: Dictionary) -> void:
	var c: Vector3 = b.c
	var base := minf(b.hx, b.hz) * 0.85
	var stone := _mat("sidewalk")
	var tiers := [[base, 0.0], [base * 0.62, 4.0], [base * 0.28, 8.0]]
	for t in tiers:
		_tier(c, t[0], t[0], t[1], 4.0, 10.0, stone, [0, 1, 2, 3], 10.0)
	var top := c + Vector3(0, 12.0, 0)
	# the crown itself: a gold band with eight points and jewels, big enough to see from anywhere
	var gold := MK.surf(Color(0.85, 0.62, 0.15), {"metallic": 1.0, "roughness": 0.22, "grime": 0.15, "edge_wear": 0.2})
	_deco(MK.torus(7.0, 8.2), gold, top + Vector3(0, 4.0, 0), Vector3.ZERO, true)
	_deco(MK.torus(7.0, 8.0), gold, top + Vector3(0, 0.6, 0), Vector3.ZERO, true)
	for k in 8:
		var a := TAU * k / 8.0
		var pp := top + Vector3(sin(a) * 7.6, 0, cos(a) * 7.6)
		_deco(MK.cyl(0.0, 1.1, 7.0, 6), gold, pp + Vector3(0, 7.5, 0), Vector3.ZERO, true)
		_deco(MK.box(Vector3(0.6, 3.6, 0.6)), gold, pp + Vector3(0, 2.3, 0))
		_deco(MK.sphere(0.7), MK.glow(Color(0.9, 0.1, 0.3) if k % 2 == 0 else Color(0.2, 0.5, 1.0), 4.0), pp + Vector3(0, 4.0, 0) + Vector3(sin(a), 0, cos(a)) * 0.9)
	_light(top + Vector3(0, 6, 0), Color(1.0, 0.8, 0.3), 6.0, 40.0)
	landmark_pos = c
	_pad(top + Vector3(0, 0.05, 0), ["power"])

## Nav and spawn points must not sit in deep water or lava.
func _drop_hazard_points() -> void:
	var keep_n: Array[Vector3] = []
	for p in nav:
		var z := A.in_zone(p)
		if z != "lava" and z != "water" and z != "shock" and not in_void(p):
			keep_n.append(p)
	nav = keep_n
	var ks: Array[Vector3] = []
	var kh: Array[float] = []
	for k in spawns.size():
		var z := A.in_zone(spawns[k])
		if z == "" and not in_void(spawns[k]):
			ks.append(spawns[k])
			kh.append(spawn_heads[k])
	spawns = ks
	spawn_heads = kh


# ---------------------------------------------------------------- landmarks
## One unique landmark per map, big enough to steer by from anywhere in the arena.
var landmark_pos := Vector3.ZERO

func _landmark(grid: Array) -> void:
	match _layout():
		"harbor": _lighthouse()
		"snowfield": _ski_lift()
		"desert":
			_rock_arch()
			_water_tower(grid)
		"elevated": _holo_pylon()
		"factory": _blast_furnace()
		"river": _crucible()

func _void_nearest(p: Vector3) -> Rect2:
	var best := Rect2()
	var bd := 1e9
	for r in _void_rects:
		var d: float = (r.get_center() - Vector2(p.x, p.z)).length()
		if d < bd:
			bd = d
			best = r
	return best

func _lighthouse() -> void:
	# out in the sea at the strip's far end, past the quays
	var r := _void_nearest(Vector3(S * 0.95, 0, 0.42 * sin(2.6 * 0.95) * S + S * 0.45))
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var white := MK.surf(Color(0.92, 0.9, 0.86), {"roughness": 0.5, "grime": 0.3})
	var red := MK.surf(Color(0.7, 0.06, 0.05), {"roughness": 0.5, "grime": 0.3})
	_box(Vector3(12.0, 2.0, 12.0), c, _mat("sidewalk"))
	for k in 6:
		var r0 := 3.6 - k * 0.35
		_deco(MK.cyl(r0 - 0.35, r0, 6.0, 20), white if k % 2 == 0 else red, c + Vector3(0, 2.0 + k * 6.0 + 3.0, 0), Vector3.ZERO, true)
	_deco(MK.cyl(2.0, 2.0, 3.0, 16), MK.cabin_glass(), c + Vector3(0, 39.5, 0))
	_deco(MK.sphere(1.3), MK.glow(Color(1.0, 0.9, 0.6), 9.0), c + Vector3(0, 39.5, 0))
	_deco(MK.cyl(0.2, 2.6, 2.0, 16), red, c + Vector3(0, 42.0, 0))
	_light(c + Vector3(0, 39.5, 0), Color(1.0, 0.9, 0.6), 8.0, 90.0)
	landmark_pos = c

func _ski_lift() -> void:
	# from the bowl's rim down to the frozen lake: pylons, a cable and hanging chairs
	var a := 0.7
	var p0 := Vector3(sin(a), 0, cos(a)) * S * 0.92
	var p1 := Vector3(sin(a), 0, cos(a)) * S * 0.38
	var h0 := 34.0
	var h1 := 12.0
	var steel := _mat("metal")
	var n := 6
	var tops: Array = []
	for k in n:
		var t := float(k) / (n - 1)
		var pp := p0.lerp(p1, t)
		var h := lerpf(h0, h1, t)
		_box(Vector3(1.0, h, 1.0), pp, steel)
		_deco(MK.box(Vector3(6.0, 0.5, 0.6)), steel, pp + Vector3(0, h, 0), Vector3(0, a, 0))
		tops.append(pp + Vector3(0, h, 0))
	var cable := MK.metal(Color(0.1, 0.1, 0.1), 0.5)
	for k in n - 1:
		for side in [-2.6, 2.6]:
			var o := Vector3(cos(a) * side, 0, -sin(a) * side)
			var q0: Vector3 = tops[k] + o
			var q1: Vector3 = tops[k + 1] + o
			var mid := (q0 + q1) / 2.0
			var len := q0.distance_to(q1)
			var mi := MK.add(A, MK.box(Vector3(0.12, 0.12, len)), cable, mid)
			mi.look_at_from_position(mid, q1, Vector3.UP)
			# a chair every few metres
			for c2 in int(len / 14.0):
				var cp := q0.lerp(q1, (c2 + 0.5) / maxf(1.0, int(len / 14.0)))
				_deco(MK.box(Vector3(0.1, 2.2, 0.1)), cable, cp - Vector3(0, 1.1, 0))
				_deco(MK.box(Vector3(1.6, 0.25, 0.9)), MK.auto_paint(Color(0.85, 0.1, 0.1)), cp - Vector3(0, 2.3, 0))
	# the station on the rim
	_box(Vector3(14.0, 8.0, 10.0), p0 - Vector3(sin(a), 0, cos(a)) * 6.0, _mat("facade", _palette()))
	landmark_pos = p0.lerp(p1, 0.5)

func _rock_arch() -> void:
	# a natural stone arch spanning the canyon
	var p := Vector3(-0.35, 0, -0.2) * S
	var d := Vector3(0.75, 0, 0.35).normalized()
	var perp := Vector3(-d.z, 0, d.x)
	var e0 := p
	var e1 := p
	for k in 60:
		if in_void(e0):
			break
		e0 -= perp * 3.0
	for k in 60:
		if in_void(e1):
			break
		e1 += perp * 3.0
	var span := e0.distance_to(e1)
	landmark_pos = (e0 + e1) / 2.0
	var mid := (e0 + e1) / 2.0
	var a := atan2(perp.x, perp.z)
	var rock := _rock_mat()
	var top_y := 30.0
	for e in [e0, e1]:
		_box(Vector3(10.0, top_y + 6.0, 10.0), e, rock)
	# the arch: stepped blocks rising to the crown
	for k in 7:
		var t := (k + 0.5) / 7.0
		var y := top_y + sin(t * PI) * 4.0
		var pp := e0.lerp(e1, t)
		MK.add(A, MK.box(Vector3(9.0, 5.0, span / 7.0 + 1.5)), rock, Vector3(pp.x, y + 2.5, pp.z), Vector3(0, a, 0), Vector3.ONE, true)

func _water_tower(grid: Array) -> void:
	var best = null
	for b in grid:
		if b.type in ["lot", "park", "hall"] and (best == null or b.c.length() < best.c.length()):
			best = b
	if best == null:
		return
	var c: Vector3 = best.c + Vector3(best.hx * 0.45, 0, best.hz * 0.45)
	var steel := _mat("metal")
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(Vector3(0.7, 16.0, 0.7), c + Vector3(sx * 3.2, 0, sz * 3.2), steel)
	var tank := MK.surf(Color(0.62, 0.55, 0.45), {"metallic": 0.6, "roughness": 0.55, "grime": 0.8, "edge_wear": 0.5})
	_deco(MK.cyl(5.0, 5.0, 7.0, 24), tank, c + Vector3(0, 19.5, 0), Vector3.ZERO, true)
	_deco(MK.cyl(0.0, 5.4, 2.5, 24), tank, c + Vector3(0, 24.2, 0), Vector3.ZERO, true)
	_deco(MK.box(Vector3(10.4, 1.4, 0.2)), MK.auto_paint(Color(0.8, 0.25, 0.1)), c + Vector3(0, 19.5, 5.05))

func _holo_pylon() -> void:
	var c := Vector3.ZERO
	var dark := _mat("metal")
	_box(Vector3(8.0, 3.0, 8.0), c, dark)
	_deco(MK.cyl(1.6, 2.6, 70.0, 12), dark, c + Vector3(0, 38.0, 0), Vector3.ZERO, true)
	var cols := [Color(1.0, 0.15, 0.8), Color(0.1, 0.9, 1.0), Color(0.6, 0.3, 1.0)]
	for k in 7:
		var y := 10.0 + k * 9.0
		_deco(MK.torus(4.0 + (k % 2) * 1.5, 4.5 + (k % 2) * 1.5), MK.glow(cols[k % 3], 6.0), c + Vector3(0, y, 0))
	_deco(MK.sphere(3.0), MK.glow(Color(1.0, 0.3, 0.9), 8.0), c + Vector3(0, 75.0, 0))
	_light(c + Vector3(0, 12, 0), Color(1.0, 0.25, 0.85), 7.0, 60.0)
	_light(c + Vector3(0, 70, 0), Color(0.3, 0.9, 1.0), 6.0, 90.0)
	landmark_pos = c

func _blast_furnace() -> void:
	var r := _void_nearest(Vector3(S * 0.45, 0, S * 0.45))
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var c2 := c.move_toward(Vector3.ZERO, minf(r.size.x, r.size.y) * 0.25)
	var iron := MK.surf(Color(0.2, 0.17, 0.15), {"metallic": 0.8, "roughness": 0.6, "grime": 0.9, "edge_wear": 0.6, "panel": 1.0})
	_deco(MK.cyl(9.0, 11.0, 30.0, 24), iron, c2 + Vector3(0, 15.0, 0), Vector3.ZERO, true)
	_deco(MK.cyl(6.0, 9.0, 14.0, 24), iron, c2 + Vector3(0, 37.0, 0), Vector3.ZERO, true)
	_deco(MK.cyl(3.0, 3.0, 22.0, 16), iron, c2 + Vector3(0, 55.0, 0), Vector3.ZERO, true)
	for k in 3:
		_deco(MK.torus(9.2 - k * 1.2, 9.8 - k * 1.2), MK.glow(Color(1.0, 0.4, 0.08), 3.0), c2 + Vector3(0, 8.0 + k * 10.0, 0))
	_deco(MK.cyl(3.2, 3.2, 1.0, 16), MK.glow(Color(1.0, 0.5, 0.1), 6.0), c2 + Vector3(0, 66.0, 0))
	_light(c2 + Vector3(0, 10, 0), Color(1.0, 0.45, 0.1), 8.0, 70.0)
	landmark_pos = c2
	var smoke := FX.particles("smoke", 24, 4.0, "mix", FX.tex_puff(), 6.0)
	smoke.position = c2 + Vector3(0, 67.0, 0)
	smoke.emitting = true
	A.add_child(smoke)

func _crucible() -> void:
	# a giant ladle on a gantry, tipped over the river and pouring molten metal into it
	var m := zs.size()
	var z := zs[m / 2]
	var c := Vector3(0, 0, z)
	var steel := MK.surf(Color(0.85, 0.5, 0.08), {"metallic": 0.7, "roughness": 0.5, "grime": 0.6, "edge_wear": 0.6})
	for s in [-1, 1]:
		_box(Vector3(2.0, 28.0, 2.0), c + Vector3(s * 14.0, 0, -10.0), steel)
		_box(Vector3(2.0, 28.0, 2.0), c + Vector3(s * 14.0, 0, 10.0), steel)
		_deco(MK.box(Vector3(2.0, 2.0, 22.0)), steel, c + Vector3(s * 14.0, 28.0, 0))
	_deco(MK.box(Vector3(30.0, 2.0, 2.0)), steel, c + Vector3(0, 28.0, 0))
	var iron := MK.surf(Color(0.16, 0.13, 0.12), {"metallic": 0.85, "roughness": 0.5, "grime": 0.8, "edge_wear": 0.5})
	MK.add(A, MK.cyl(6.0, 4.5, 8.0, 24), iron, c + Vector3(0, 20.0, -3.0), Vector3(0.6, 0, 0), Vector3.ONE, true)
	MK.add(A, MK.cyl(5.6, 5.6, 0.5, 24), MK.glow(Color(1.0, 0.45, 0.05), 6.0), c + Vector3(0, 23.6, -0.6), Vector3(0.6, 0, 0), Vector3.ONE, false)
	_deco(MK.cyl(1.4, 2.2, 19.0, 12), MK.glow(Color(1.0, 0.5, 0.08), 7.0), c + Vector3(0, 10.0, 2.0))
	_light(c + Vector3(0, 6, 2), Color(1.0, 0.45, 0.1), 9.0, 50.0)
	landmark_pos = c
	var sp := FX.flames(2.0)
	sp.position = c + Vector3(0, 0.6, 2.0)
	sp.emitting = true
	A.add_child(sp)
