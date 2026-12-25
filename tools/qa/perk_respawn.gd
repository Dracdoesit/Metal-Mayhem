extends SceneTree
## Run in an isolated test profile with --auto=ironworks:hornet, with and without --endless.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game = root.get_node("Game")
	game.profile.owned_perks = ["overcharged"]
	game.profile.equip_perk = "overcharged"
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	while not current_scene.match_node or current_scene.match_node.state != "play":
		await process_frame
	var match_scene = current_scene.match_node
	var car = match_scene.player
	var expected := [] if match_scene.endless else ["overcharged"]
	var ok: bool = car.perks == expected and car.sig.max == (2 if match_scene.endless else 1)
	print("START ", game.mode, " ", car.perks, " cap ", car.sig.max)
	if match_scene.endless:
		for reward in ["nitro", "plating", "plating", "rounds"]:
			match_scene._endless_pick(reward)
	match_scene._respawn_player()
	var replacement = match_scene.player
	print("RESPAWN ", replacement.perks, " armor ", replacement.hp, " expected ", car.max_hp)
	ok = ok and replacement.perks == car.perks and replacement.sig.max == car.sig.max
	ok = ok and replacement.upgrades == car.upgrades and replacement.dmg_mul == car.dmg_mul
	ok = ok and replacement.max_hp == car.max_hp and replacement.hp == car.max_hp
	root.get_node("Game").quit_clean(0 if ok else 1)
