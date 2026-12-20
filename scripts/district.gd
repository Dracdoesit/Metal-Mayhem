class_name District
extends RefCounted
## The outer district around each arena's central coliseum: a ring of city blocks between the
## coliseum wall and the outer boundary. Streets run around and between the blocks.
## Block types:
##   tower    solid building, cover and landmarks
##   garage   a ramp up to a rooftop deck with a pickup, linked by a skybridge to its neighbour
##   hall     a covered building you drive straight through (a shortcut between streets)
##   yard     an open lot with low walls, props and a pickup
##   vault    the secret: a sealed building with one narrow hidden entrance and rare pickups
## Also builds the street navigation graph the AI uses to find its way around buildings.

const PITCH := 44.0       # block + street, along a side
const BLOCK_W := 30.0     # block width along a side (streets between blocks are 14 m)
const ROAD := 16.0        # ring roads inside and outside the block band

var A: Arena
var S_in := 110.0
var S := 190.0
var b0 := 0.0             # inner edge of the block band (distance from centre)
var b1 := 0.0             # outer edge
var rng := RandomNumberGenerator.new()
var blocks: Array = []    # {pos: Vector3, size: Vector2 (x, z), h, type}
var nav: Array[Vector3] = []
var secret_rect := Rect2()
var _mats := {}

func build(arena: Arena, s_in: float, s_out: float, seed_key: String) -> void:
	A = arena
	S_in = s_in
	S = s_out
	b0 = S_in + 3.0 + ROAD
	b1 = S - ROAD
	rng.seed = hash(seed_key)
	_inner_wall()
	var depth := b1 - b0
	var rc := (b0 + b1) / 2.0
	# block slots along each side; sides 0 and 2 also own the corners
	var slots: Array = []
	for side in 4:
		var span := b1 if side % 2 == 0 else b0 - 8.0
		var n := int(floor((span * 2.0 + PITCH - BLOCK_W) / PITCH))
		if n % 2 == 1:
			n -= 1   # even count keeps a street on the centre line, lined up with the gates
		for i in n:
			var t := (i - (n - 1) / 2.0) * PITCH
			if absf(t) + BLOCK_W / 2.0 > span + 0.5:
				continue
			slots.append({"side": side, "t": t, "corner": absf(t) > b0})
	# pick types: per side one garage pair, one hall, one yard; one vault on a corner
	var by_side := [[], [], [], []]
	for s in slots:
		by_side[s.side].append(s)
	var vault_side := rng.randi_range(0, 1) * 2
	for side in 4:
		var list: Array = by_side[side]
		for s in list:
			s.type = "tower"
		var free := list.filter(func(s): return not s.corner)
		free.shuffle()
		if side == vault_side:
			var corners := list.filter(func(s): return s.corner)
			if corners.size() > 0:
				corners[rng.randi_range(0, corners.size() - 1)].type = "vault"
		# garage pair: two neighbours
		for s in list:
			var nb = _neighbour(list, s)
			if s.type == "tower" and nb != null and nb.type == "tower" and not s.corner and not nb.corner:
				s.type = "garage"
				nb.type = "roof"
				s.pair = nb
				break
		for want in ["hall", "yard", "hall" if side % 2 == 0 else "yard"]:
			for s in free:
				if s.type == "tower":
					s.type = want
					break
	for s in slots:
		var a: float = s.side * PI / 2.0
		var c := Vector3(s.t, 0, rc).rotated(Vector3.UP, a)
		match s.type:
			"tower": _tower(c, a, depth)
			"garage": _garage(c, a, depth, s)
			"roof": _roof_block(c, a, depth)
			"hall": _hall(c, a, depth)
			"yard": _yard(c, a, depth)
			"vault": _vault(c, a, depth)
	_street_props()
	_nav_nodes()

func _neighbour(list: Array, s: Dictionary):
	for o in list:
		if absf(o.t - s.t - PITCH) < 1.0:
			return o
	return null

# ---------------------------------------------------------------- materials

func _mat(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var th: Dictionary = A.theme
	var m: Material
	match kind:
		"wall":
			match th.wall:
				"containers":
					m = MK.surf(Color(0.36, 0.42, 0.5), {"metallic": 0.6, "roughness": 0.55, "panel": 6.0, "grime": 0.55, "edge_wear": 0.4, "world": true, "tex_scale": 0.12})
				"facade":
					m = MK.surf(Color(0.16, 0.15, 0.2), {"roughness": 0.5, "panel": 3.0, "grime": 0.4, "variation": 0.5, "world": true, "tex_scale": 0.1, "wet": 0.6})
				"steel":
					m = MK.surf(Color(0.34, 0.27, 0.22), {"metallic": 0.7, "roughness": 0.6, "panel": 4.0, "grime": 0.65, "edge_wear": 0.5, "world": true, "tex_scale": 0.1})
				_:
					m = MK.surf(Color(0.46, 0.42, 0.37), {"roughness": 0.9, "cracks": 0.7, "grime": 0.6, "variation": 0.5, "panel": 4.0, "world": true, "tex_scale": 0.1, "normal_strength": 1.0})
		"wall2":
			var c := Color(0.55, 0.3, 0.16) if th.wall != "facade" else Color(0.22, 0.2, 0.3)
			if th.wall == "containers":
				c = Color(0.62, 0.22, 0.12)
			m = MK.surf(c, {"roughness": 0.7, "panel": 3.0, "grime": 0.6, "variation": 0.4, "world": true, "tex_scale": 0.1, "edge_wear": 0.4})
		"deck":
			m = A._deck_mat()
		"hazard":
			m = MK.surf(Color(0.85, 0.65, 0.05), {"stripes": 1.4, "stripe_color": Color(0.06, 0.05, 0.04), "roughness": 0.6, "grime": 0.6, "world": true, "edge_wear": 0.5})
		"window":
			var wc := Color(1.0, 0.75, 0.4)
			if th.neon:
				wc = [Color(1, 0.2, 0.8), Color(0.1, 0.9, 1.0), Color(1.0, 0.7, 0.2)][rng.randi_range(0, 2)]
			m = MK.glow(wc, 2.5 if not th.neon else 4.0)
		"lamp":
			m = MK.glow(Color(1.0, 0.8, 0.5), 6.0)
	_mats[kind] = m
	return m

# ---------------------------------------------------------------- geometry helpers

## Solid box with collision. pos is the bottom centre; a is the side rotation.
func _box(size: Vector3, pos: Vector3, a: float, mat: Material, shadows := true) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.position = pos + Vector3(0, size.y / 2.0, 0)
	b.rotation.y = a
	A.add_child(b)
	var mi := MK.add(b, MK.box(size), mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, shadows)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	return b

func _deco(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> void:
	MK.add(A, mesh, mat, pos, rot, Vector3.ONE, false)

func _local(c: Vector3, a: float, lx: float, lz: float, y := 0.0) -> Vector3:
	return c + Vector3(lx, y, lz).rotated(Vector3.UP, a)

func _light(pos: Vector3, col: Color, energy: float, rng_m: float) -> void:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_color = col
	o.light_energy = energy
	o.omni_range = rng_m
	o.omni_attenuation = 1.3
	A.add_child(o)

func _record(c: Vector3, a: float, w: float, d: float, h: float, type: String) -> void:
	var sx := w if int(round(a / (PI / 2.0))) % 2 == 0 else d
	var sz := d if int(round(a / (PI / 2.0))) % 2 == 0 else w
	blocks.append({"pos": c, "size": Vector2(sx, sz), "h": h, "type": type})

# ---------------------------------------------------------------- the coliseum wall, with gates

func _inner_wall() -> void:
	var h := 5.0
	var thick := 2.5
	var gates := [0.0, -S_in * 0.62, S_in * 0.62]
	var gate_w := 18.0
	for side in 4:
		var a := side * PI / 2.0
		var r := S_in + thick / 2.0
		# wall segments between gates
		var cuts: Array = [-S_in - thick]
		for g in gates:
			cuts.append(g - gate_w / 2.0)
			cuts.append(g + gate_w / 2.0)
		cuts.append(S_in + thick)
		cuts.sort()
		for i in range(0, cuts.size(), 2):
			var t0: float = cuts[i]
			var t1: float = cuts[i + 1]
			if t1 - t0 < 1.0:
				continue
			var mid := (t0 + t1) / 2.0
			var c := Vector3(mid, 0, r).rotated(Vector3.UP, a)
			_box(Vector3(t1 - t0, h, thick), c, a, _mat("wall"))
			_deco(MK.box(Vector3(t1 - t0, 0.8, 0.1)), _mat("hazard"), c + Vector3(0, 1.2, 0) + Vector3(0, 0, -thick / 2.0 - 0.06).rotated(Vector3.UP, a), Vector3(0, a, 0))
		# gate posts with lights
		for g in gates:
			for s in [-1, 1]:
				var p := Vector3(g + s * (gate_w / 2.0 + 0.8), 0, r).rotated(Vector3.UP, a)
				_box(Vector3(1.6, h + 2.5, thick + 0.6), p, a, MK.metal(Color(0.25, 0.23, 0.21), 0.5))
				_deco(MK.cyl(0.35, 0.35, 0.3, 10), _mat("lamp"), p + Vector3(0, h + 2.7, 0))
			_light(Vector3(g, h + 3.0, r).rotated(Vector3.UP, a), Color(1, 0.7, 0.4), 3.0, 22.0)

# ---------------------------------------------------------------- block types

func _tower(c: Vector3, a: float, depth: float) -> void:
	var w := BLOCK_W - rng.randf_range(0.0, 4.0)
	var d := depth - rng.randf_range(2.0, 10.0)
	var h := rng.randf_range(12.0, 30.0)
	var mat := _mat("wall") if rng.randf() < 0.65 else _mat("wall2")
	_box(Vector3(w, h, d), c, a, mat)
	_record(c, a, w, d, h, "tower")
	# window bands on the street faces
	var win := _mat("window")
	var floors := int(h / 4.0)
	for f in range(1, floors):
		if rng.randf() < 0.45:
			continue
		var y := f * 4.0 + 0.5
		for s in [-1, 1]:
			_deco(MK.box(Vector3(w * 0.8, 0.6, 0.1)), win, _local(c, a, 0, s * (d / 2.0 + 0.06), y), Vector3(0, a, 0))
	# rooftop clutter
	_deco(MK.box(Vector3(4, 2.5, 4)), MK.metal(Color(0.3, 0.3, 0.3), 0.6), _local(c, a, rng.randf_range(-w / 4, w / 4), rng.randf_range(-d / 4, d / 4), h + 1.25))
	if A.theme.neon and rng.randf() < 0.6:
		var sign_c: Color = [Color(1, 0.15, 0.8), Color(0.1, 0.9, 1.0), Color(1.0, 0.6, 0.1)][rng.randi_range(0, 2)]
		_deco(MK.box(Vector3(0.4, 6.0, 1.6)), MK.glow(sign_c, 5.0), _local(c, a, w / 2.0 + 0.3, -d / 2.0 + 3.0, h * 0.5), Vector3(0, a, 0))

func _garage(c: Vector3, a: float, depth: float, s: Dictionary) -> void:
	# ramp on the coliseum side rising to a rooftop deck at h; deck links to the neighbour roof
	var h := 7.0
	var w := BLOCK_W
	var ramp_len := 22.0
	var deck_d := depth - ramp_len
	var deck_c := _local(c, a, 0, -depth / 2.0 + ramp_len + deck_d / 2.0)
	_box(Vector3(w, h, deck_d), deck_c, a, _mat("wall2"))
	_record(deck_c, a, w, deck_d, h, "garage")
	# ramp wedge (rises toward +local z, away from the coliseum)
	var rw := 12.0
	var wedge := MK.hull8([Vector3(-rw / 2, 0, -ramp_len / 2), Vector3(rw / 2, 0, -ramp_len / 2), Vector3(rw / 2, 0, ramp_len / 2), Vector3(-rw / 2, 0, ramp_len / 2),
		Vector3(-rw / 2, 0.02, -ramp_len / 2), Vector3(rw / 2, 0.02, -ramp_len / 2), Vector3(rw / 2, h, ramp_len / 2), Vector3(-rw / 2, h, ramp_len / 2)])
	A._static_mesh(wedge, _mat("deck"), _local(c, a, 0, -depth / 2.0 + ramp_len / 2.0), Vector3(0, a, 0))
	for sx in [-1, 1]:
		_deco(MK.box(Vector3(0.3, 0.3, ramp_len + 0.6)), _mat("hazard"), _local(c, a, sx * (rw / 2 + 0.15), -depth / 2.0 + ramp_len / 2.0, h / 2.0 + 0.15), Vector3(-atan2(h, ramp_len), a, 0))
	# roof deck pickup and parapets with gaps
	var top := deck_c + Vector3(0, h, 0)
	A._pad(top + Vector3(0, 0.05, 0), ["homing", "fire", "napalm", "power"][rng.randi_range(0, 3)])
	for sx in [-1, 1]:
		_box(Vector3(0.6, 1.0, deck_d * 0.5), _local(deck_c, a, sx * (w / 2.0 - 0.3), deck_d * 0.2, h), a, _mat("hazard"))
	# skybridge across the street to the neighbour roof
	var pair: Dictionary = s.pair
	var gap := PITCH - w
	var bridge_c := _local(deck_c, a, w / 2.0 + gap / 2.0, 0, h - 0.8)
	_box(Vector3(gap + 2.0, 0.8, 9.0), bridge_c, a, _mat("deck"))
	for sz in [-1, 1]:
		_deco(MK.box(Vector3(gap + 2.0, 0.6, 0.25)), _mat("hazard"), _local(bridge_c, a, 0, sz * 4.4, 0.9), Vector3(0, a, 0))
	for k in 2:
		_deco(MK.cyl(0.25, 0.25, 0.3, 8), _mat("lamp"), _local(deck_c, a, (k * 2 - 1) * (w / 2.0 - 1.0), -deck_d / 2.0 + 1.0, h + 0.2))
	_light(top + Vector3(0, 4, 0), Color(1, 0.7, 0.4), 2.5, 18.0)

func _roof_block(c: Vector3, a: float, depth: float) -> void:
	# the far end of a skybridge: a flat-roofed building at the same height, with a jump ramp off the end
	var h := 7.0
	var w := BLOCK_W
	var d := depth - 22.0
	var rc := _local(c, a, 0, -depth / 2.0 + 22.0 + d / 2.0)
	_box(Vector3(w, h, d), rc, a, _mat("wall"))
	_record(rc, a, w, d, h, "roof")
	A._pad(rc + Vector3(0, h + 0.05, 0), ["health", "turbo"][rng.randi_range(0, 1)])
	# jump ramp pointing back toward the coliseum, launching off the roof's inner edge
	var k := 7.0
	var kl := 8.0
	var kh := 1.8
	var wedge := MK.hull8([Vector3(-k / 2, 0, -kl / 2), Vector3(k / 2, 0, -kl / 2), Vector3(k / 2, 0, kl / 2), Vector3(-k / 2, 0, kl / 2),
		Vector3(-k / 2, 0.02, -kl / 2), Vector3(k / 2, 0.02, -kl / 2), Vector3(k / 2, kh, kl / 2), Vector3(-k / 2, kh, kl / 2)])
	A._static_mesh(wedge, _mat("deck"), _local(rc, a, 0, -d / 2.0 + kl / 2.0 + 0.5, h), Vector3(0, a + PI, 0))
	# the space in front (where the garage ramp would be) is a low loading dock
	_box(Vector3(w, 1.2, 4.0), _local(c, a, 0, -depth / 2.0 + 20.0), a, _mat("deck"))

func _hall(c: Vector3, a: float, depth: float) -> void:
	# covered drive-through: open at both ends along the side (local x), roof overhead
	var h := 9.0
	var w := BLOCK_W
	var d := depth - 6.0
	var t := 1.2
	var door := 12.0
	# long walls (front and back faces)
	for sz in [-1, 1]:
		_box(Vector3(w, h, t), _local(c, a, 0, sz * (d / 2.0 - t / 2.0)), a, _mat("wall"))
	# end walls with a door each
	var seg := (d - door) / 2.0
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(Vector3(t, h, seg), _local(c, a, sx * (w / 2.0 - t / 2.0), sz * (door / 2.0 + seg / 2.0)), a, _mat("wall"))
		_deco(MK.box(Vector3(0.3, 0.6, door)), _mat("hazard"), _local(c, a, sx * (w / 2.0 + 0.1), 0, h - 0.6), Vector3(0, a, 0))
	# roof
	_box(Vector3(w, 0.8, d), _local(c, a, 0, 0, h), a, _mat("deck"))
	_record(c, a, w, d, h, "hall")
	# inside: crates for cover, a pickup and work lights
	for k in 3:
		var lx := rng.randf_range(-w / 2.0 + 4.0, w / 2.0 - 4.0)
		var lz := rng.randf_range(-d / 2.0 + 4.0, -3.0) if k % 2 == 0 else rng.randf_range(3.0, d / 2.0 - 4.0)
		_box(Vector3(2.4, 2.4, 2.4), _local(c, a, lx, lz), a + rng.randf() * 0.6, MK.surf(Color(0.4, 0.3, 0.18), {"roughness": 0.8, "panel": 1.0, "grime": 0.5, "tex_scale": 0.5}))
	A._pad(c + Vector3(0, 0.02, 0), ["health", "mines", "ricochet", "homing"][rng.randi_range(0, 3)])
	for sx in [-0.5, 0.5]:
		_light(_local(c, a, sx * w * 0.6, 0, h - 1.5), Color(1.0, 0.85, 0.6), 3.0, 18.0)
		_deco(MK.box(Vector3(3.0, 0.2, 0.6)), _mat("lamp"), _local(c, a, sx * w * 0.6, 0, h - 0.5), Vector3(0, a, 0))

func _yard(c: Vector3, a: float, depth: float) -> void:
	var w := BLOCK_W
	var d := depth - 4.0
	# low broken perimeter wall
	for sz in [-1, 1]:
		for sx in [-1, 1]:
			_box(Vector3(w * 0.32, 1.4, 1.0), _local(c, a, sx * w * 0.3, sz * (d / 2.0 - 0.5)), a, _mat("wall2"))
	for k in 3:
		A._prop(["barrel", "barrel", "scrap", "tank"][rng.randi_range(0, 3)], _local(c, a, rng.randf_range(-w / 3, w / 3), rng.randf_range(-d / 3, d / 3)))
	A._pad(c + Vector3(0, 0.02, 0), ["turbo", "fire", "napalm", "health"][rng.randi_range(0, 3)])
	_record(c, a, w, d, 1.4, "yard")
	_light(c + Vector3(0, 7, 0), Color(1, 0.7, 0.4), 2.0, 20.0)

func _vault(c: Vector3, a: float, depth: float) -> void:
	# sealed building; the only way in is a narrow slot on the outer-road face, behind crates
	var h := 8.0
	var w := BLOCK_W
	var d := depth - 4.0
	var t := 1.5
	var slot := 5.0
	_box(Vector3(w, h, t), _local(c, a, 0, -(d / 2.0 - t / 2.0)), a, _mat("wall"))
	var seg := (w - slot) / 2.0
	for sx in [-1, 1]:
		_box(Vector3(seg, h, t), _local(c, a, sx * (slot / 2.0 + seg / 2.0), d / 2.0 - t / 2.0), a, _mat("wall"))
		_box(Vector3(t, h, d), _local(c, a, sx * (w / 2.0 - t / 2.0), 0), a, _mat("wall"))
	_box(Vector3(w, 0.8, d), _local(c, a, 0, 0, h), a, _mat("wall2"))
	_record(c, a, w, d, h, "vault")
	# crates screening the slot from the street
	for k in 3:
		A._prop("scrap", _local(c, a, (k - 1) * 4.0, d / 2.0 + 5.0))
	# the prize
	A._pad(_local(c, a, -5.0, -3.0, 0.02), "power")
	A._pad(_local(c, a, 5.0, -3.0, 0.02), "health")
	A._pad(_local(c, a, 0.0, 4.0, 0.02), "power")
	_light(c + Vector3(0, h - 2.0, 0), Color(1.0, 0.8, 0.2), 4.0, 20.0)
	_deco(MK.box(Vector3(w - 4.0, 0.1, d - 4.0)), MK.glow(Color(1.0, 0.75, 0.2), 1.2), c + Vector3(0, 0.03, 0))
	var half := Vector2(w, d) / 2.0
	if int(round(a / (PI / 2.0))) % 2 == 1:
		half = Vector2(d, w) / 2.0
	secret_rect = Rect2(Vector2(c.x, c.z) - half, half * 2.0)

func _street_props() -> void:
	# street lamps along the ring roads
	var post := MK.metal(Color(0.2, 0.2, 0.22), 0.5)
	for side in 4:
		var a := side * PI / 2.0
		for k in range(-3, 3):
			var t := (k + 0.5) * PITCH * 1.5
			for r in [S_in + 4.0, S - 3.0]:
				var p := Vector3(t, 0, r).rotated(Vector3.UP, a)
				_box(Vector3(0.4, 7.0, 0.4), p, a, post)
				_deco(MK.box(Vector3(1.4, 0.25, 0.7)), _mat("lamp"), p + Vector3(0, 7.0, 0))
		for k in [-2, 0, 2]:
			_light(Vector3(k * PITCH * 1.5, 6.5, S - 8.0).rotated(Vector3.UP, a), Color(1.0, 0.78, 0.5), 2.5, 26.0)

# ---------------------------------------------------------------- navigation

func _nav_nodes() -> void:
	var r_in := S_in + 3.0 + ROAD / 2.0
	var r_out := S - ROAD / 2.0
	var r_mid := (b0 + b1) / 2.0
	for side in 4:
		var a := side * PI / 2.0
		for k in range(-4, 5):
			var t := k * PITCH
			if absf(t) > b1:
				continue
			for r in [r_in, r_out]:
				nav.append(Vector3(t, 0, r).rotated(Vector3.UP, a))
			nav.append(Vector3(t, 0, r_mid).rotated(Vector3.UP, a))
		# corners of both ring roads
		for r in [r_in, r_out]:
			nav.append(Vector3(r, 0, r).rotated(Vector3.UP, a))
		# through the coliseum gates, both sides
		for g in [0.0, -S_in * 0.62, S_in * 0.62]:
			nav.append(Vector3(g, 0, S_in - 10.0).rotated(Vector3.UP, a))
			nav.append(Vector3(g, 0, S_in + 10.0).rotated(Vector3.UP, a))
	nav.append(Vector3(0, 0, 0))
