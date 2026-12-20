class_name Controls
## Control help, built from the current key bindings so it always matches the game.

static func _k(action: String) -> String:
	var names := []
	for b in Game.binds_of(action):
		if b != "":
			names.append(Game.bind_name(b))
	return " or ".join(names) if names.size() > 0 else "(unbound)"

static func text() -> String:
	return ("Drive: %s / %s      Steer: %s / %s      Drift: %s      Turbo: %s\n" % [_k("accelerate"), _k("brake"), _k("steer_left"), _k("steer_right"), _k("handbrake"), _k("turbo")]
		+ "Fire the selected item: %s (the machine gun never runs out)      Next item: %s\n" % [_k("fire_gun"), _k("weapon_next")]
		+ "Use your special: %s      Quick 180: %s      Look back: %s      Pause: %s\n" % [_k("use_special"), _k("quick_turn"), _k("look_back"), _k("pause")]
		+ "Energy moves (purple bar, tap quickly): I I K freeze blast,  J L J shield,  L L K rear fire,  J J K mine,  K K jump")
