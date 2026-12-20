class_name ItemIcon
extends Control
## Picture icons for every item: drawn with vector shapes in a 100 x 100 box, scaled to the
## control. Used in the weapon bar and, rendered once to textures, above the floor pickups.

var type := "mg"
var dim := false

static var _tex_cache := {}

static func make(t: String, px := 44.0) -> ItemIcon:
	var i := ItemIcon.new()
	i.type = t
	i.custom_minimum_size = Vector2(px, px)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i

## A texture of the icon, for Sprite3Ds over pickups. Rendered once per type and kept.
static func texture(t: String, parent: Node) -> Texture2D:
	if _tex_cache.has(t) and is_instance_valid(_tex_cache[t].vp):
		return _tex_cache[t].vp.get_texture()
	var vp := SubViewport.new()
	vp.size = Vector2i(128, 128)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var ic := make(t, 128)
	ic.size = Vector2(128, 128)
	vp.add_child(ic)
	parent.add_child(vp)
	_tex_cache[t] = {"vp": vp}
	return vp.get_texture()

func _ready() -> void:
	resized.connect(queue_redraw)

func _p(x: float, y: float) -> Vector2:
	var s := minf(size.x, size.y) / 100.0
	var o := (size - Vector2(100, 100) * s) / 2.0
	return o + Vector2(x, y) * s

func _k() -> float:
	return minf(size.x, size.y) / 100.0

func _poly(pts: Array, col: Color) -> void:
	var a := PackedVector2Array()
	for q in pts:
		a.append(_p(q.x, q.y))
	draw_colored_polygon(a, _c(col))
	var outline := a.duplicate()
	outline.append(a[0])
	draw_polyline(outline, _c(Color(0, 0, 0, 0.85)), 2.5 * _k(), true)

func _circ(x: float, y: float, r: float, col: Color, outline := true) -> void:
	draw_circle(_p(x, y), r * _k(), _c(col))
	if outline:
		draw_arc(_p(x, y), r * _k(), 0, TAU, 32, _c(Color(0, 0, 0, 0.85)), 2.5 * _k(), true)

func _line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	draw_line(_p(a.x, a.y), _p(b.x, b.y), _c(col), w * _k(), true)

func _c(col: Color) -> Color:
	if dim:
		var g := col.get_luminance()
		return Color(g, g, g, col.a * 0.45)
	return col

## A missile pointing up-right: body length L, radius r, centred at (cx, cy).
func _missile(cx: float, cy: float, L: float, r: float, body: Color, nose: Color, fins: Color) -> void:
	var d := Vector2(1, -1).normalized()
	var n := Vector2(d.y * -1, d.x) * -1.0
	n = Vector2(-d.y, d.x)
	var c := Vector2(cx, cy)
	var tail := c - d * L * 0.5
	var head := c + d * L * 0.3
	var tip := c + d * L * 0.5
	# fins
	_poly([tail + n * r, tail + n * r * 2.6 - d * r * 0.6, tail + d * r * 1.8 + n * r], fins)
	_poly([tail - n * r, tail - n * r * 2.6 - d * r * 0.6, tail + d * r * 1.8 - n * r], fins)
	_poly([tail + n * r, head + n * r, head - n * r, tail - n * r], body)
	_poly([head + n * r, tip, head - n * r], nose)

func _draw() -> void:
	match type:
		"mg":
			# twin gun barrels firing
			_poly([Vector2(14, 58), Vector2(50, 58), Vector2(50, 74), Vector2(26, 74), Vector2(20, 86), Vector2(10, 86), Vector2(14, 70)], Color(0.35, 0.35, 0.38))
			_poly([Vector2(48, 54), Vector2(86, 54), Vector2(86, 60), Vector2(48, 60)], Color(0.7, 0.7, 0.72))
			_poly([Vector2(48, 64), Vector2(86, 64), Vector2(86, 70), Vector2(48, 70)], Color(0.7, 0.7, 0.72))
			for i in 3:
				_poly([Vector2(60 + i * 12, 30 + i * 2), Vector2(68 + i * 12, 30 + i * 2), Vector2(70 + i * 12, 34 + i * 2), Vector2(68 + i * 12, 38 + i * 2), Vector2(60 + i * 12, 38 + i * 2)], Color(1.0, 0.8, 0.3))
			_circ(90, 62, 6, Color(1.0, 0.85, 0.3, 0.9), false)
		"special":
			# lightning bolt: the driver's own power
			_circ(50, 50, 40, Color(0.35, 0.2, 0.02, 0.6), false)
			_poly([Vector2(58, 8), Vector2(26, 56), Vector2(46, 56), Vector2(38, 92), Vector2(74, 40), Vector2(54, 40), Vector2(62, 8)], Color(1.0, 0.82, 0.15))
		"homing":
			# curving dashed path into a target, missile on it
			for i in 6:
				var t := i / 6.0
				var a := Vector2(10 + t * 60, 88 - t * 40 - sin(t * PI) * 26)
				var t2 := (i + 0.5) / 6.0
				var b := Vector2(10 + t2 * 60, 88 - t2 * 40 - sin(t2 * PI) * 26)
				_line(a, b, Color(1, 1, 1, 0.85), 4.0)
			draw_arc(_p(80, 26), 14 * _k(), 0, TAU, 32, _c(Color(1, 0.25, 0.15)), 4 * _k(), true)
			_line(Vector2(80, 6), Vector2(80, 46), Color(1, 0.25, 0.15), 3)
			_line(Vector2(60, 26), Vector2(100, 26), Color(1, 0.25, 0.15), 3)
			_missile(56, 46, 44, 6, Color(0.95, 0.95, 0.92), Color(1.0, 0.23, 0.13), Color(1.0, 0.23, 0.13))
		"fire":
			# rocket with a big flame tail
			_poly([Vector2(8, 92), Vector2(22, 60), Vector2(40, 78)], Color(1.0, 0.55, 0.05))
			_poly([Vector2(16, 86), Vector2(26, 66), Vector2(36, 76)], Color(1.0, 0.9, 0.3))
			_missile(56, 44, 56, 8, Color(0.3, 0.1, 0.06), Color(1.0, 0.42, 0.0), Color(1.0, 0.42, 0.0))
		"power":
			# fat striped warhead with a blast behind it
			var burst := []
			for i in 16:
				var a := TAU * i / 16.0
				var r := 44.0 if i % 2 == 0 else 30.0
				burst.append(Vector2(50 + cos(a) * r, 50 + sin(a) * r))
			_poly(burst, Color(1.0, 0.6, 0.1, 0.85))
			_missile(50, 50, 64, 13, Color(0.15, 0.15, 0.16), Color(1.0, 0.82, 0.0), Color(1.0, 0.82, 0.0))
			var d := Vector2(1, -1).normalized()
			var n := Vector2(-d.y, d.x)
			for k in 2:
				var c := Vector2(50, 50) - d * (6 - k * 12)
				_poly([c + n * 13, c + n * 13 + d * 5, c - n * 13 + d * 5, c - n * 13], Color(1.0, 0.82, 0.0))
		"napalm":
			# red fuel can with a burning rag
			_poly([Vector2(28, 36), Vector2(72, 36), Vector2(74, 92), Vector2(26, 92)], Color(0.78, 0.1, 0.06))
			_poly([Vector2(26, 58), Vector2(74, 58), Vector2(74, 68), Vector2(26, 68)], Color(1.0, 0.8, 0.1))
			_poly([Vector2(44, 26), Vector2(56, 26), Vector2(56, 36), Vector2(44, 36)], Color(0.4, 0.4, 0.42))
			_poly([Vector2(50, 0), Vector2(64, 18), Vector2(58, 28), Vector2(42, 28), Vector2(36, 16)], Color(1.0, 0.5, 0.05))
			_poly([Vector2(50, 10), Vector2(57, 20), Vector2(50, 27), Vector2(43, 20)], Color(1.0, 0.92, 0.4))
		"mines":
			# spiked disc with a red light
			for i in 8:
				var a := TAU * i / 8.0
				var c := Vector2(50, 56)
				var dd := Vector2(cos(a), sin(a) * 0.55)
				var pp := Vector2(-dd.y, dd.x).normalized()
				_poly([c + dd * 30 + pp * 5, c + dd * 44, c + dd * 30 - pp * 5], Color(0.7, 0.7, 0.72))
			draw_set_transform(_p(50, 56), 0.0, Vector2(1.0, 0.6))
			draw_circle(Vector2.ZERO, 32 * _k(), _c(Color(0.2, 0.2, 0.22)))
			draw_arc(Vector2.ZERO, 32 * _k(), 0, TAU, 32, _c(Color(1.0, 0.8, 0.1)), 5 * _k(), true)
			draw_set_transform(Vector2.ZERO)
			_circ(50, 52, 8, Color(1.0, 0.1, 0.12))
		"ricochet":
			# zig-zag bounce path ending in a spiked green ball
			_line(Vector2(6, 30), Vector2(26, 86), Color(0.5, 1.0, 0.6, 0.8), 4)
			_line(Vector2(26, 86), Vector2(44, 40), Color(0.5, 1.0, 0.6, 0.8), 4)
			_line(Vector2(44, 40), Vector2(58, 72), Color(0.5, 1.0, 0.6, 0.8), 4)
			for i in 6:
				var a := TAU * i / 6.0
				_poly([Vector2(70, 56) + Vector2(cos(a), sin(a)) * 20 + Vector2(-sin(a), cos(a)) * 5, Vector2(70, 56) + Vector2(cos(a), sin(a)) * 30, Vector2(70, 56) + Vector2(cos(a), sin(a)) * 20 - Vector2(-sin(a), cos(a)) * 5], Color(0.7, 0.7, 0.72))
			_circ(70, 56, 21, Color(0.15, 0.45, 0.25))
			_circ(64, 50, 6, Color(0.6, 1.0, 0.7), false)
		"freeze":
			# snowflake
			var c := Vector2(50, 50)
			for i in 6:
				var a := TAU * i / 6.0 - PI / 2
				var d := Vector2(cos(a), sin(a))
				var pp := Vector2(-d.y, d.x)
				_line(c, c + d * 42, Color(0.05, 0.15, 0.3), 11)
				_line(c, c + d * 42, Color(0.6, 0.92, 1.0), 6)
				for b in [0.55, 0.8]:
					var q: Vector2 = c + d * 42 * b
					_line(q, q + (d + pp) * 9, Color(0.6, 0.92, 1.0), 4)
					_line(q, q + (d - pp) * 9, Color(0.6, 0.92, 1.0), 4)
			_circ(50, 50, 8, Color(0.85, 0.97, 1.0))
		"shield":
			_poly([Vector2(50, 6), Vector2(88, 20), Vector2(84, 56), Vector2(50, 94), Vector2(16, 56), Vector2(12, 20)], Color(0.15, 0.45, 0.95))
			_poly([Vector2(50, 18), Vector2(76, 28), Vector2(73, 54), Vector2(50, 80), Vector2(27, 54), Vector2(24, 28)], Color(0.45, 0.8, 1.0))
			_poly([Vector2(50, 18), Vector2(76, 28), Vector2(73, 54), Vector2(50, 80)], Color(0.3, 0.65, 1.0))
		"health":
			# wrench crossed over a green cross
			_poly([Vector2(36, 10), Vector2(64, 10), Vector2(64, 36), Vector2(90, 36), Vector2(90, 64), Vector2(64, 64), Vector2(64, 90), Vector2(36, 90), Vector2(36, 64), Vector2(10, 64), Vector2(10, 36), Vector2(36, 36)], Color(0.2, 0.9, 0.35))
			_poly([Vector2(42, 16), Vector2(58, 16), Vector2(58, 42), Vector2(84, 42), Vector2(84, 58), Vector2(58, 58), Vector2(58, 84), Vector2(42, 84), Vector2(42, 58), Vector2(16, 58), Vector2(16, 42), Vector2(42, 42)], Color(0.6, 1.0, 0.65))
		"turbo":
			# double chevron with a flame edge
			_poly([Vector2(14, 20), Vector2(42, 50), Vector2(14, 80), Vector2(30, 80), Vector2(58, 50), Vector2(30, 20)], Color(0.3, 0.6, 1.0))
			_poly([Vector2(44, 20), Vector2(72, 50), Vector2(44, 80), Vector2(60, 80), Vector2(88, 50), Vector2(60, 20)], Color(0.55, 0.85, 1.0))
		_:
			_circ(50, 50, 30, Color(0.7, 0.7, 0.7))
