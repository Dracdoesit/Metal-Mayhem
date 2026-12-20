class_name Reticle
extends Control
## Target bracket drawn over the current auto-aim or missile lock target.

var _pos := Vector2.ZERO
var _on := false
var _lock := false
var _t := 0.0
var _name := ""
var _hp := 1.0

func set_target(c: Car, cam: Camera3D, lock: bool) -> void:
	_on = false
	if c != null and cam != null and not cam.is_position_behind(c.center()):
		_pos = cam.unproject_position(c.center() + Vector3(0, 1.0, 0))
		_on = true
		_lock = lock
		_name = c.def.car
		_hp = c.hp / c.max_hp
	queue_redraw()

func _process(dt: float) -> void:
	_t += dt

func _draw() -> void:
	if not _on:
		return
	var s := 34.0 + (sin(_t * 10.0) * 4.0 if _lock else 0.0)
	var col := Color(1, 0.2, 0.1, 0.95) if _lock else Color(1, 0.85, 0.3, 0.8)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var c := _pos + Vector2(sx * s, sy * s)
			draw_line(c, c - Vector2(sx * 12, 0), col, 3.0)
			draw_line(c, c - Vector2(0, sy * 12), col, 3.0)
	draw_rect(Rect2(_pos + Vector2(-s, -s - 14), Vector2(s * 2, 6)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(_pos + Vector2(-s, -s - 14), Vector2(s * 2 * _hp, 6)), Color(1, 0.3, 0.15).lerp(Color(0.3, 1, 0.4), _hp))
	draw_string(UI.title_font(), _pos + Vector2(-s, -s - 20), _name + ("  LOCKED" if _lock else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
