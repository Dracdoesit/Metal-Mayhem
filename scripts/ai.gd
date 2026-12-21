class_name AIDriver
extends RefCounted
## State-machine driver: patrol, attack, seek pickups, unstick, plus boss behaviours.

var car: Car
var state := "patrol"
var target: Car
var goal := Vector3.ZERO
var pad = null
var think_t := 0.0
var stuck_t := 0.0
var rev_t := 0.0
var rev_steer := 1.0
var sp_cd := 2.0
var aim_err := 0.0
var wander := Vector3.ZERO
var player_bias := 0.45
var close_t := 0.0
var run_t := 0.0
var run_pt := Vector3.ZERO
var route_pt := Vector3.ZERO
var route_for := Vector3(INF, 0, 0)
var route_t := 0.0
var passive := false     # convoy trucks: drive the streets, never pick fights
var style := "hunter"    # hunter: all-rounder; brawler: rams and stays close; sniper: keeps its distance and shoots
var orbit := 1.0

func _init(c: Car) -> void:
	car = c
	sp_cd = randf_range(2.0, 4.0)
	orbit = 1.0 if randf() < 0.5 else -1.0
	# heavy cars like to ram, light ones like to keep away and shoot
	if c.def.ram >= 1.5:
		style = "brawler" if randf() < 0.7 else "hunter"
	elif c.def.ram <= 0.95:
		style = "sniper" if randf() < 0.7 else "hunter"
	else:
		style = ["hunter", "hunter", "brawler", "sniper"].pick_random()
	if c.is_boss:
		c.boss_state = {"fire_t": 3.0, "salvo_t": 6.0, "charge_t": 9.0, "charging": 0.0, "phase": 1, "turret_yaw": 0.0, "summon": 0, "flame_cd": 4.0}

func think(dt: float, M) -> void:
	if car.dead:
		return
	if car.is_boss:
		_boss(dt, M)
		return
	var D: Dictionary = Game.diff()
	# A crate can disappear between decisions, either taken or timed out.
	if state == "seek" and pad != null and pad.type == "crate" and (pad.taken or pad.life <= 0.0):
		pad = null
		route_t = 0.0
		think_t = 0.0
	think_t -= dt
	sp_cd -= dt
	if think_t <= 0.0:
		think_t = randf_range(0.2, 0.4) * D.react
		_choose(M)
	var inp := car.inp
	var p := car.global_position
	var dest := goal
	var lead := Vector3.ZERO
	if state == "attack" and is_instance_valid(target) and not target.dead:
		var d := p.distance_to(target.global_position)
		lead = target.linear_velocity * clampf(d / 60.0, 0.0, 0.8)
		dest = target.global_position + lead
		if style == "sniper" and d < 34.0 and not M.arena.district:
			# back off sideways to a firing spot instead of closing in
			var away := (p - target.global_position)
			away.y = 0.0
			dest = target.global_position + (away.normalized().rotated(Vector3.UP, 0.9 * orbit)) * 45.0
		elif style == "sniper" and d < 26.0:
			var away2 := (p - target.global_position)
			away2.y = 0.0
			dest = p + away2.normalized().rotated(Vector3.UP, 0.6 * orbit) * 25.0
	elif state == "seek" and pad != null:
		dest = pad.pos
	# no shoving matches: after a few seconds stuck nose-to-nose, peel off and come back for another pass
	if state == "attack" and is_instance_valid(target):
		if p.distance_to(target.global_position) < 10.0 and car.speed() < 9.0:
			close_t += dt
		else:
			close_t = maxf(0.0, close_t - dt * 0.5)
		if close_t > (3.2 if style == "brawler" else 1.6) and run_t <= 0.0:
			close_t = 0.0
			run_t = randf_range(1.6, 2.4)
			var side := car.global_basis.x * (1.0 if randf() < 0.5 else -1.0)
			run_pt = p + side * 30.0 + car.forward() * 10.0
			var S: float = M.level.S * 0.8
			run_pt.x = clampf(run_pt.x, -S, S)
			run_pt.z = clampf(run_pt.z, -S, S)
	if run_t > 0.0:
		run_t -= dt
		dest = run_pt
	# around buildings: follow the street graph when the destination is out of sight
	route_t -= dt
	if M.arena.district and p.distance_to(dest) > 18.0:
		if route_t <= 0.0 or dest.distance_to(route_for) > 12.0:
			route_t = 0.35
			route_for = dest
			route_pt = M.arena.route(p, dest)
		dest = route_pt
	var local := car.to_local(dest)
	var ang := atan2(local.x, local.z)
	var dist := Vector2(local.x, local.z).length()
	var steer := clampf(ang * 2.2, -1.0, 1.0)
	var throttle := 1.0
	var hand := false
	var boost := false
	var spd := car.fwd_speed()
	# obstacle avoidance with three feelers
	var look := 10.0 + absf(spd) * 0.55
	var fwd := car.forward()
	var left := car.global_basis.x
	var origin := p + Vector3(0, 1.0, 0)
	var c_hit := _ray(M, origin, origin + fwd * look)
	var l_hit := _ray(M, origin, origin + (fwd + left * 0.6).normalized() * look * 0.8)
	var r_hit := _ray(M, origin, origin + (fwd - left * 0.6).normalized() * look * 0.8)
	var target_close := state == "attack" and dist < 14.0
	if (c_hit or l_hit or r_hit) and not target_close:
		if l_hit and not r_hit:
			steer = -1.0
		elif r_hit and not l_hit:
			steer = 1.0
		elif c_hit:
			steer = 1.0 if steer >= 0.0 else -1.0
		if c_hit and spd > 18.0:
			throttle = 0.3
	# avoid hazard zones (lava / shock) ahead
	var ahead := p + fwd * (8.0 + absf(spd) * 0.4)
	var hz: String = M.arena.in_zone(ahead)
	if hz == "lava" or hz == "shock" or hz == "water":
		steer = 1.0 if steer >= 0.0 else -1.0
		throttle = 0.5
	# turning hard: drift or three-point turn
	if absf(ang) > 1.3 and spd > 14.0 and dist < 60.0:
		hand = true
	if absf(ang) > 2.4 and absf(spd) < 6.0 and dist < 30.0:
		rev_t = 0.8
		rev_steer = -signf(ang)
	# stuck detection
	if throttle > 0.0 and absf(spd) < 2.0 and rev_t <= 0.0:
		stuck_t += dt
		if stuck_t > 1.1:
			stuck_t = 0.0
			rev_t = randf_range(0.8, 1.3)
			rev_steer = -signf(steer) if steer != 0.0 else 1.0
			if car.energy >= 15.0 and randf() < 0.35:
				M.combo(car, "jump")
	else:
		stuck_t = maxf(0.0, stuck_t - dt)
	if rev_t > 0.0:
		rev_t -= dt
		throttle = -1.0
		steer = rev_steer
		hand = false
	if state == "attack" and absf(ang) < 0.3 and (dist > 35.0 or dist < 16.0) and car.boost > 25.0:
		boost = true
	if style == "brawler" and state == "attack" and absf(ang) < 0.25 and dist < 45.0 and car.boost > 10.0:
		boost = true
	if style == "sniper" and state == "attack" and dist < 30.0:
		boost = false
	if state == "seek" and car.hp < car.max_hp * 0.3 and absf(ang) < 0.3 and car.boost > 30.0:
		boost = true
	inp.throttle = throttle
	inp.steer = steer
	inp.handbrake = hand
	inp.boost = boost
	# weapons
	inp.fire = false
	inp.special = false
	if state == "attack" and is_instance_valid(target) and not target.dead and target.cloak <= 0.0:
		var to_t := target.center() - car.center()
		var fa := absf(car.forward().signed_angle_to(Vector3(to_t.x, 0, to_t.z), Vector3.UP))
		var d2 := to_t.length()
		var los := _los(M, target)
		if fa < 0.3 + D.aim + (0.1 if style == "sniper" else 0.0) and d2 < (120.0 if style == "sniper" else 100.0) and los:
			inp.fire = true
		if sp_cd <= 0.0 and los:
			var pick := _pick_weapon(d2, fa)
			if pick != "":
				car.sel = pick
				inp.special = true
				sp_cd = randf_range(1.0, 2.2) * D.wcd
		# energy moves
		if car.energy >= 35.0 and fa < 0.2 and d2 < 60.0 and los and randf() < 0.004 and Game.settings.diff != "easy":
			M.combo(car, "freeze")
		elif car.energy >= 50.0 and car.last_dmg_t < 1.0 and car.hp < car.max_hp * 0.5 and randf() < 0.05:
			M.combo(car, "shield")

func _pick_weapon(d: float, fa: float) -> String:
	if car.sig.n >= 1 and _sig_ready(d, fa):
		return "special"
	var w := car.weapons
	if w.power > 0 and fa < 0.3 and d < 70.0:
		return "power"
	if w.homing > 0 and d < 100.0 and fa < 1.0:
		return "homing"
	if w.fire > 0 and fa < 0.12 and d < 70.0:
		return "fire"
	if w.ricochet > 0 and fa < 0.2 and d < 40.0:
		return "ricochet"
	if w.napalm > 0 and fa < 0.25 and d > 14.0 and d < 45.0:
		return "napalm"
	if w.mines > 0 and fa > 2.4 and d < 25.0:
		return "mines"
	if w.shield > 0 and car.hp < car.max_hp * 0.35 and car.shield <= 0.0:
		return "shield"
	if w.freeze > 0 and fa < 0.2 and d < 60.0:
		return "freeze"
	return ""

func _sig_ready(d: float, fa: float) -> bool:
	match car.def.get("power", car.key):
		"plow":
			return fa < 0.2 and d < 22.0
		"cryo", "cyclone":
			return fa < 0.25 and d < 35.0
		"arc":
			return fa < 0.9 and d < 45.0
		"swarm":
			return d < 80.0
		"flame":
			return fa < 0.3 and d < 22.0
		"mortar":
			return fa < 0.4 and d > 20.0 and d < 80.0
		"cloak":
			return car.hp < car.max_hp * 0.6 and car.last_dmg_t < 1.0
	return false

func _choose(M) -> void:
	if passive:
		state = "patrol"
		target = null
		if wander == Vector3.ZERO or car.global_position.distance_to(wander) < 15.0:
			wander = M.arena.random_nav_point() if M.arena.district else Vector3(randf_range(-80, 80), 0, randf_range(-80, 80))
		goal = wander
		return
	# Reserve at most two drivers per drop. Compare by identity, not contents.
	for drop in M.drops:
		if drop.type != "crate" or drop.taken or drop.life <= 0.0:
			continue
		if car.global_position.distance_squared_to(drop.pos) >= 130.0 * 130.0:
			continue
		var racers := 0
		for other in M.ais:
			if other != self and other.state == "seek" and is_same(other.pad, drop) and is_instance_valid(other.car) and not other.car.dead:
				racers += 1
		if racers < 2:
			state = "seek"
			pad = drop
			return
	# survival first
	if car.hp < car.max_hp * 0.35:
		var hp_pad = M.nearest_pad(car.global_position, ["health"])
		if hp_pad != null:
			state = "seek"
			pad = hp_pad
			return
	var total := 0
	for k in car.weapons:
		total += car.weapons[k]
	if total == 0 and car.sig.n < 1 and randf() < 0.5:
		var wp = M.nearest_pad(car.global_position, ["homing", "fire", "power", "napalm", "mines", "ricochet"])
		if wp != null and wp.pos.distance_to(car.global_position) < 70.0:
			state = "seek"
			pad = wp
			return
	# pick a target
	var best: Car = null
	var best_s := 1e9
	var on_player := 0
	for a in M.ais:
		if a != self and a.state == "attack" and a.target == M.player and not a.car.dead:
			on_player += 1
	# the last few survivors come looking for the player, so a match never ends in a long search
	var left := 0
	for a in M.ais:
		if not a.car.dead and not a.passive:
			left += 1
	var endgame: bool = left <= 2 and M.player != null and not M.player.dead
	for c in M.cars:
		if c == car or c.dead or c.cloak > 0.0:
			continue
		if car.minion and not c.is_player:
			continue
		var s := car.global_position.distance_to(c.global_position)
		if endgame and c.is_player:
			s *= 0.05
		if c.is_player:
			s *= player_bias if on_player < int(Game.diff().gang) or target == c else 4.0
		if c == car.last_attacker and car.last_dmg_t < 4.0:
			s *= 0.25
		if c.is_boss:
			s *= 1.8
		if s < best_s:
			best_s = s
			best = c
	if best:
		target = best
		state = "attack"
	else:
		state = "patrol"
		if wander == Vector3.ZERO or car.global_position.distance_to(wander) < 15.0:
			if M.arena.district:
				wander = M.arena.random_nav_point()
			else:
				var S: float = M.level.S * 0.75
				wander = Vector3(randf_range(-S, S), 0, randf_range(-S, S))
		goal = wander

func _ray(M, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1 | 4)
	return not M.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _los(M, t: Car) -> bool:
	var q := PhysicsRayQueryParameters3D.create(car.center() + Vector3(0, 0.5, 0), t.center() + Vector3(0, 0.5, 0), 1)
	return M.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# ------------------------------------------------------------------ bosses

func _boss(dt: float, M) -> void:
	var B := car.boss_state
	var inp := car.inp
	var D: Dictionary = Game.diff()
	var pl: Car = M.player
	inp.fire = false
	inp.special = false
	inp.handbrake = false
	if pl == null or pl.dead:
		inp.throttle = 0.0
		return
	if B.phase == 1 and car.hp < car.max_hp * 0.5:
		B.phase = 2
		M.boss_phase(car)
	# minion calls for the Warden
	if car.key == "warden":
		if B.summon == 0 and car.hp < car.max_hp * 0.66:
			B.summon = 1
			M.summon_minions(car, 2)
		elif B.summon == 1 and car.hp < car.max_hp * 0.33:
			B.summon = 2
			M.summon_minions(car, 3)
	var tgt := pl
	if pl.cloak > 0.0:
		tgt = null
	var dest := pl.global_position if tgt else car.global_position + car.forward() * 20.0
	var local := car.to_local(dest)
	var ang := atan2(local.x, local.z)
	var dist := car.global_position.distance_to(pl.global_position)
	inp.steer = clampf(ang * 2.0, -1.0, 1.0)
	inp.throttle = 1.0 if dist > 18.0 else 0.6
	# bosses steer around pillars and walls too
	var origin := car.global_position + Vector3(0, 1.5, 0)
	var fwd := car.forward()
	var left := car.global_basis.x
	var look := 14.0 + absf(car.fwd_speed()) * 0.6
	var l_hit := _ray(M, origin + left * 2.5, origin + left * 2.5 + fwd * look)
	var r_hit := _ray(M, origin - left * 2.5, origin - left * 2.5 + fwd * look)
	if dist > 14.0:
		if l_hit and not r_hit:
			inp.steer = -1.0
		elif r_hit and not l_hit:
			inp.steer = 1.0
		elif l_hit and r_hit:
			inp.steer = 1.0 if ang >= 0.0 else -1.0
	inp.boost = false
	# stuck
	if absf(car.fwd_speed()) < 1.5 and rev_t <= 0.0:
		stuck_t += dt
		if stuck_t > 1.0:
			stuck_t = 0.0
			rev_t = randf_range(1.4, 2.2)
			rev_steer = 1.0 if randf() < 0.5 else -1.0
	if rev_t > 0.0:
		rev_t -= dt
		inp.throttle = -1.0
		inp.steer = rev_steer
	# charge
	B.charge_t -= dt
	if B.charge_t <= 0.0 and absf(ang) < 0.35 and dist < 70.0:
		B.charge_t = 10.0 if B.phase == 1 else 7.0
		B.charging = 2.2
		M.toast_world(car.display_name() + " IS CHARGING!")
		Sfx.play("horn", car.global_position, 2.0)
	if B.charging > 0.0:
		B.charging -= dt
		inp.boost = true
		car.boost = 100.0
		inp.throttle = 1.0
	# turret tracks the player
	var to_p := pl.center() - car.center()
	var want := atan2(to_p.x, to_p.z) - car.heading()
	B.turret_yaw = lerp_angle(B.turret_yaw, want, clampf(dt * (1.6 if B.phase == 1 else 2.4), 0.0, 1.0))
	if car.build.turret and car.key == "dreadnought":
		car.build.turret.rotation.y = B.turret_yaw
	elif car.build.turret:
		car.build.turret.rotation.y += dt * (1.0 if B.phase == 1 else 2.5)
	var los := tgt != null and _los(M, pl)
	var aim_dir := Vector3(sin(car.heading() + B.turret_yaw), 0, cos(car.heading() + B.turret_yaw))
	B.fire_t -= dt
	B.salvo_t -= dt
	if car.key == "dreadnought":
		if B.fire_t <= 0.0 and los and dist < 110.0:
			B.fire_t = (3.2 if B.phase == 1 else 2.2) / D.boss
			var lead_pos := pl.center() + pl.linear_velocity * (dist / 95.0)
			var mz: Vector3 = car.to_global(Vector3(0, 3.1, 0)) + aim_dir * 7.8
			M.launch(car, "shell", mz, (lead_pos - mz).normalized(), null)
			M.fx.flash(mz, Color(1, 0.6, 0.2), 10.0, 20.0, 0.2)
			M.fx.puff(mz, 2.0)
			Sfx.play("explode_small", mz, 0.0, 0.7)
			if dist < 60.0:
				M.shake(0.3)
		if B.salvo_t <= 0.0 and los:
			B.salvo_t = (8.0 if B.phase == 1 else 5.5) / D.boss
			var n := 3 if B.phase == 1 else 5
			for i in n:
				var a = car.heading() + B.turret_yaw + (i - (n - 1) / 2.0) * 0.32
				M.launch(car, "bossmis", car.to_global(Vector3(0, 5.0, -1.0)), Vector3(sin(a), 0.5, cos(a)).normalized(), pl)
			Sfx.play("missile", car.global_position, 3.0)
		inp.fire = los and absf(ang) < 0.25 and dist < 70.0
	else:
		# The Warden: flamethrowers up close, missile salvos at range, guns always
		B.flame_cd -= dt
		if dist < 26.0 and absf(ang) < 0.5 and B.flame_cd <= 0.0:
			car.flame_t = 2.0
			B.flame_cd = 7.0 if B.phase == 1 else 5.0
		if B.salvo_t <= 0.0 and los and dist > 20.0:
			B.salvo_t = (7.0 if B.phase == 1 else 4.5) / D.boss
			var n := 4 if B.phase == 1 else 6
			for i in n:
				var a := car.heading() + (i - (n - 1) / 2.0) * 0.28
				M.launch(car, "bossmis", car.to_global(Vector3(randf_range(-1.5, 1.5), 7.0, -2.0)), Vector3(sin(a), 0.6, cos(a)).normalized(), pl)
			Sfx.play("missile", car.global_position, 3.0)
		inp.fire = los and absf(ang) < 0.3 and dist < 80.0
