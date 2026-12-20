class_name Radar
extends Control
## Minimap: arena walls, plateaus, hazards, pickups, cars. Rotates with the player.

var M: MatchScene

func _draw() -> void:
	if M == null or M.player == null:
		return
	var sz := size
	var c := sz / 2.0
	var R := sz.x / 2.0
	draw_circle(c, R, Color(0.03, 0.03, 0.03, 0.72))
	draw_arc(c, R - 1, 0, TAU, 64, Color(1, 0.55, 0.1, 0.9), 2.0, true)
	var S: float = M.level.S
	var city: bool = M.arena.district is City
	# whole-city maps: show about 170 m around the player instead of the whole map
	var sc := (R - 8) / ((S if not city else 90.0) * 1.05)
	var p := M.player
	var pp := p.global_position
	var yaw := p.heading()
	var xf := func(v: Vector3) -> Vector2:
		var d := Vector2(v.x - pp.x, v.z - pp.z) * 0.55
		var r := d.rotated(yaw)
		return c + Vector2(-r.x, -r.y) * sc
	# walls
	var corners := [Vector3(-S, 0, -S), Vector3(S, 0, -S), Vector3(S, 0, S), Vector3(-S, 0, S)]
	for i in 4:
		var a: Vector2 = xf.call(corners[i])
		var b: Vector2 = xf.call(corners[(i + 1) % 4])
		_seg(a, b, c, R, Color(0.8, 0.7, 0.6, 0.8), 2.0)
	if city:
		for bl in M.arena.district.blocks:
			if bl.h < 1.0:
				continue
			var hs: Vector2 = bl.size / 2.0
			var poly := PackedVector2Array()
			var inside := false
			for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var q: Vector2 = xf.call(bl.pos + Vector3(k.x * hs.x, 0, k.y * hs.y))
				poly.append(q)
				inside = inside or q.distance_to(c) < R
			if inside:
				var tall: bool = bl.h > 11.0
				draw_colored_polygon(poly, Color(0.55, 0.55, 0.6, 0.45) if tall else Color(0.45, 0.6, 0.75, 0.4))
	for pl in M.level.plateaus:
		var q: Vector2 = xf.call(Vector3(pl.x, 0, pl.z))
		if q.distance_to(c) < R:
			draw_circle(q, maxf(pl.hw, pl.hd) * sc * 0.55, Color(0.5, 0.45, 0.4, 0.35))
	for z in M.arena.zones:
		var q: Vector2 = xf.call(Vector3(z.x, 0, z.z))
		if q.distance_to(c) < R:
			var col := Color(1, 0.35, 0.05, 0.5) if z.t == "lava" else (Color(0.3, 0.9, 1, 0.45) if z.t == "shock" else Color(0.7, 0.85, 1, 0.3))
			draw_circle(q, (z.r if z.has("r") else minf(z.hw, z.hd)) * sc * 0.55 + 2, col)
	for pad in M.arena.pads:
		if pad.t > 0.0:
			continue
		var q: Vector2 = xf.call(pad.pos)
		if q.distance_to(c) < R - 4:
			draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), pad.col)
	for car in M.cars:
		if car.dead or car == p:
			continue
		if car.cloak > 0.0:
			continue
		var q: Vector2 = xf.call(car.global_position)
		var off := q.distance_to(c) > R - 6
		if off:
			q = c + (q - c).normalized() * (R - 6)
		var col := Color(1, 0.2, 0.15) if not car.is_boss else Color(1, 0.75, 0.1)
		var s := 6.0 if not car.is_boss else 10.0
		if car.marked:
			col = Color(1, 0.85, 0.2)
			s = 9.0
			draw_arc(q, 9.0 + sin(Time.get_ticks_msec() * 0.008) * 2.0, 0, TAU, 20, Color(1, 0.85, 0.2, 0.9), 2.0)
		var ang := -(car.heading() - yaw)
		var pts := PackedVector2Array([q + Vector2(0, -s).rotated(ang), q + Vector2(-s * 0.7, s * 0.7).rotated(ang), q + Vector2(s * 0.7, s * 0.7).rotated(ang)])
		draw_colored_polygon(pts, col)
	# player arrow
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(-6, 7), c + Vector2(6, 7)]), Color(0.3, 1.0, 0.5))

func _seg(a: Vector2, b: Vector2, c: Vector2, R: float, col: Color, w: float) -> void:
	# draw only the part inside the circle (sampled)
	var n := 24
	for i in n:
		var p0 := a.lerp(b, float(i) / n)
		var p1 := a.lerp(b, float(i + 1) / n)
		if p0.distance_to(c) < R - 2 and p1.distance_to(c) < R - 2:
			draw_line(p0, p1, col, w)
