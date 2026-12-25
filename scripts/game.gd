extends Node
## Global state: settings, save data, tournament progress and input bindings.

const SAVE_PATH := "user://metal_mayhem.save"

var settings := {"diff": "normal", "gfx": "medium", "dynres": true, "music": 0.7, "sfx": 0.9, "muted": false,
	"handling": "arcade", "steer_sens": 1.0, "cam_dist": 1.0, "aim_assist": "normal"}

## Handling presets for the player's car (AI cars always use arcade).
## grip: sideways tire assist. yaw: how hard the car follows the wheel. roll: anti-roll.
## rate: how fast the wheel turns. drift: handbrake rotation. slide: grip kept in a drift.
const HANDLING := {
	"beginner": {"grip": 1.9, "yaw": 2.6, "roll": 8.0, "rate": 4.5, "drift": 4.0, "slide": 1.1, "max_yaw": 1.6, "hint": "steady and forgiving, hard to spin"},
	"arcade": {"grip": 1.2, "yaw": 2.2, "roll": 4.5, "rate": 6.0, "drift": 7.5, "slide": 0.6, "hint": "the default balance"},
	"expert": {"grip": 0.75, "yaw": 1.6, "roll": 3.0, "rate": 8.0, "drift": 9.5, "slide": 0.35, "hint": "loose rear, long drifts, full control"},
}
const HANDLING_ORDER := ["beginner", "arcade", "expert"]
## Gun lock-on cone in radians for each aim assist level.
const AIM_CONE := {"off": 0.0, "low": 0.18, "normal": 0.3, "high": 0.5}
const AIM_ORDER := ["off", "low", "normal", "high"]

func handling() -> Dictionary:
	return HANDLING.get(settings.get("handling", "arcade"), HANDLING.arcade)

## Graphics presets: the height the 3D view is rendered at, before upscaling to the screen.
const GFX_TARGET := {"low": 720, "medium": 1080, "high": 1440, "ultra": 2160}
const GFX_ORDER := ["low", "medium", "high", "ultra"]

## High and Ultra turn on the costly effects (volumetric fog, spot shadows, big shadow maps).
const BUILD := "v42"
const FEEDBACK_HOME := "github.com/Dracdoesit/Metal-Mayhem/issues"

## Opens a new GitHub issue for playtest feedback, pre-filled with the build, device type and
## what was being played. Nothing personal goes in: no names, no save data.
## Quit without leaving sounds mid-play: a playing stream still holds its playback when the
## engine shuts down, which shows up as "resources still in use at exit".
func quit_clean(code := 0) -> void:
	for p in get_tree().root.find_children("*", "AudioStreamPlayer", true, false) \
			+ get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false) \
			+ get_tree().root.find_children("*", "AudioStreamPlayer2D", true, false):
		p.stop()
		p.stream = null
	# give the audio thread a mix or two to let go of the stopped playbacks
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(code)

func open_feedback(where: String) -> void:
	var plat := "Mac"
	if OS.has_feature("web"):
		plat = "Browser on " + ("Android" if OS.has_feature("web_android") else "iPhone/iPad" if OS.has_feature("web_ios") else "computer")
	var touch := "touch (%s layout)" % settings.get("touch_layout", "simple") if TouchControls.wanted() else "keyboard/mouse"
	var body := "**What happened, or what would make it better?**\n\n\n**How did the controls feel?**\n\n\n---\nBuild %s · %s · %s · graphics %s · %d fps\nWhere: %s · car %s\n" % [
		BUILD, plat, touch, str(settings.get("gfx", "medium")), Engine.get_frames_per_second(), where, driver]
	var url := "https://%s/new?title=%s&body=%s" % [FEEDBACK_HOME, ("Playtest feedback (" + BUILD + ")").uri_encode(), body.uri_encode()]
	OS.shell_open(url)

## Browser builds draw with WebGL, where each draw call and each extra light pass costs far
## more than on a desktop GPU: scenery is merged, positional lights and phone shadows go.
## The light mode for browsers: lamps, flashes, debris and scorch marks off, scenery merged.
## Measured in v42: desktop Chrome on an M-series Mac ran the full arena at about 5 fps in
## WebGL, so browsers stay light. The desktop app is the detailed version.
func lite() -> bool:
	return OS.has_feature("web") or OS.has_environment("MM_LITE")

## Browser builds of any kind: scenery is merged and effects are reused to keep WebGL
## draw calls down. This changes nothing on screen.
func web_batch() -> bool:
	return OS.has_feature("web") or OS.has_environment("MM_LITE")

func hq() -> bool:
	return settings.get("gfx", "medium") in ["high", "ultra"]
var unlocked_endings: Array = []
# tournament run
var mode := "tour"      # "tour" or "battle"
var driver := "hornet"
var stage := 0
var lives := 3
var battle_level := "downtown"
var battle_foes := 5
var mission := {}

# ---------------------------------------------------------------- progression
## Everything the player earns: coins, XP and level, stars per map, garage upgrades, owned
## drivers, daily challenges and the daily-bonus streak. Earned only by playing.
const STARTERS := ["hornet", "bulwark", "volt", "glacier"]
const DRIVER_PRICE := {"cinder": 800, "gale": 1100, "rampart": 1400, "mirage": 1800}
const UPGRADES := [
	["armor", "ARMOR PLATING", "+8% armor per level"],
	["engine", "ENGINE TUNE", "+4% top speed and acceleration per level"],
	["guns", "GUN DAMAGE", "+10% machine-gun damage per level"],
	["special", "SPECIAL RECHARGE", "special recharges 10% faster per level"],
]
const UPG_MAX := 5
const UPG_COST := [200, 400, 700, 1100, 1600]
const CHALLENGES := [
	{"id": "kills", "text": "Wreck %d cars", "goals": [6, 10, 15], "reward": 150},
	{"id": "wins", "text": "Win %d matches", "goals": [1, 2, 3], "reward": 200},
	{"id": "streak2", "text": "Get %d double kills", "goals": [1, 2, 3], "reward": 200},
	{"id": "streak3", "text": "Get a triple kill", "goals": [1], "reward": 300},
	{"id": "missiles", "text": "Fire %d missiles", "goals": [10, 20, 30], "reward": 120},
	{"id": "pickups", "text": "Collect %d pickups", "goals": [15, 25, 40], "reward": 120},
	{"id": "dmg", "text": "Deal %d damage", "goals": [1500, 3000, 5000], "reward": 150},
	{"id": "specials", "text": "Use your special %d times", "goals": [4, 8, 12], "reward": 150},
	{"id": "stars3", "text": "Earn 3 stars on any map", "goals": [1], "reward": 300},
	{"id": "flawless", "text": "Win without losing a life %d times", "goals": [1, 2], "reward": 250},
]
var profile := {"coins": 0, "xp": 0, "level": 1, "stars": {}, "best": {}, "upg": {"armor": 0, "engine": 0, "guns": 0, "special": 0},
	"owned": STARTERS.duplicate(), "daily": {}, "bonus_day": "", "bonus_streak": 0, "matches": 0}

static func xp_for(level: int) -> int:
	return 800 + level * 400

func upg(k: String) -> int:
	return int(profile.upg.get(k, 0))

func armor_mul() -> float:
	return 1.0 + 0.08 * upg("armor")

func engine_mul() -> float:
	return 1.0 + 0.04 * upg("engine")

func gun_mul() -> float:
	return 1.0 + 0.10 * upg("guns")

func special_mul() -> float:
	return 1.0 / (1.0 + 0.10 * upg("special"))

func owns(k: String) -> bool:
	return k in profile.owned

func buy_driver(k: String) -> bool:
	var price: int = DRIVER_PRICE.get(k, 0)
	if owns(k) or profile.coins < price:
		return false
	profile.coins -= price
	profile.owned.append(k)
	save()
	return true

## Garage perks: buy any Endless perk for good, equip one for Tournament, Missions and Battle.
const PERK_PRICE := 600

func owns_perk(id: String) -> bool:
	return Data.PERKS.has(id) and id in profile.get("owned_perks", [])

func buy_perk(id: String) -> bool:
	if not Data.PERKS.has(id) or owns_perk(id) or profile.coins < PERK_PRICE:
		return false
	profile.coins -= PERK_PRICE
	if not profile.has("owned_perks"):
		profile["owned_perks"] = []
	profile.owned_perks.append(id)
	profile["equip_perk"] = id
	save()
	return true

func equip_perk(id: String) -> void:
	profile["equip_perk"] = id if owns_perk(id) else ""
	save()

func equipped_perk() -> String:
	var id: String = profile.get("equip_perk", "")
	return id if owns_perk(id) else ""

func buy_upgrade(k: String) -> bool:
	var l := upg(k)
	if l >= UPG_MAX or profile.coins < UPG_COST[l]:
		return false
	profile.coins -= UPG_COST[l]
	profile.upg[k] = l + 1
	save()
	return true

static func today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d.year, d.month, d.day]

## Three challenges a day, picked from the date so they are the same all day.
func daily() -> Array:
	var t := today()
	if profile.daily.get("date", "") != t:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(t)
		var pool := range(CHALLENGES.size())
		var list := []
		for i in 3:
			var j: int = pool.pop_at(rng.randi() % pool.size())
			var c: Dictionary = CHALLENGES[j]
			var gi: int = rng.randi() % c.goals.size()
			var goal: int = c.goals[gi]
			list.append({"id": c.id, "text": c.text % goal if "%d" in c.text else c.text, "goal": goal, "n": 0,
				"reward": int(c.reward * (1.0 + 0.5 * gi)), "done": false})
		profile.daily = {"date": t, "list": list}
		save()
	return profile.daily.list

## Once a day: coins for coming back, growing with the streak of days in a row.
func claim_daily_bonus() -> int:
	var t := today()
	if profile.bonus_day == t:
		return 0
	var y := Time.get_date_dict_from_unix_time(int(Time.get_unix_time_from_system()) - 86400)
	var yest := "%04d-%02d-%02d" % [y.year, y.month, y.day]
	profile.bonus_streak = int(profile.bonus_streak) + 1 if profile.bonus_day == yest else 1
	profile.bonus_day = t
	var amt := 100 + 50 * mini(int(profile.bonus_streak) - 1, 6)
	profile.coins += amt
	save()
	return amt

static func stars_for(win: bool, st: Dictionary) -> int:
	if not win:
		return 0
	if st.has("mstars"):
		return int(st.mstars)
	var s := 1
	if st.get("lives_lost", 0) == 0:
		s += 1
	if st.get("best_streak", 0) >= 3 or st.get("kills", 0) >= 6:
		s += 1
	return s

## Bank a finished match. Returns what was earned, for the results screen.
func record_match(level_key: String, win: bool, st: Dictionary) -> Dictionary:
	var out := {"stars": stars_for(win, st), "old_stars": int(profile.stars.get(level_key, 0)), "done": [], "levels": 0}
	var score: int = st.get("score", 0)
	if win:
		score += 500
		if st.get("lives_lost", 0) == 0:
			score += 300
	out.score = score
	out.best = score > int(profile.best.get(level_key, 0))
	if out.best:
		profile.best[level_key] = score
	if out.stars > out.old_stars:
		profile.stars[level_key] = out.stars
	var star_bonus: int = maxi(0, out.stars - out.old_stars) * 100
	out.mission_bonus = 0
	if win and out.old_stars == 0 and st.has("mreward"):
		out.mission_bonus = int(st.mreward)
	out.coins = int(score / 10) + star_bonus + out.mission_bonus
	out.star_bonus = star_bonus
	profile.coins += out.coins
	profile.matches += 1
	# challenges
	var add := {"kills": st.get("kills", 0), "wins": 1 if win else 0, "streak2": st.get("doubles", 0), "streak3": 1 if st.get("best_streak", 0) >= 3 else 0,
		"missiles": st.get("missiles", 0), "pickups": st.get("pickups", 0), "dmg": int(st.get("dmg", 0)), "specials": st.get("specials", 0),
		"stars3": 1 if out.stars == 3 else 0, "flawless": 1 if win and st.get("lives_lost", 0) == 0 else 0}
	for c in daily():
		if c.done:
			continue
		c.n = mini(int(c.goal), int(c.n) + int(add.get(c.id, 0)))
		if c.n >= c.goal:
			c.done = true
			profile.coins += c.reward
			out.done.append(c)
	out.feats = mastery_update(driver, win, st)
	# xp and level-ups
	out.xp = score
	out.old_level = profile.level
	profile.xp += score
	while profile.xp >= xp_for(profile.level):
		profile.xp -= xp_for(profile.level)
		profile.level += 1
		profile.coins += 250
		out.levels += 1
	save()
	return out

## Driver mastery: five feats per car, each worth 300 coins once.
const FEATS := [
	{"id": "wrecker", "name": "WRECKER", "text": "Wreck 30 cars", "stat": "kills", "goal": 30},
	{"id": "specialist", "name": "SPECIALIST", "text": "Use your special 40 times", "stat": "specials", "goal": 40},
	{"id": "flawless", "name": "FLAWLESS", "text": "Win a match without losing a life", "stat": "flawless", "goal": 1},
	{"id": "avenger", "name": "AVENGER", "text": "Collect 5 nemesis bounties", "stat": "revenges", "goal": 5},
	{"id": "survivor", "name": "SURVIVOR", "text": "Clear wave 8 in Endless Mayhem", "stat": "wave", "goal": 8, "max": true},
]
const FEAT_REWARD := 300

func mastery(dk: String) -> Dictionary:
	if not profile.has("mastery"):
		profile["mastery"] = {}
	if not profile.mastery.has(dk):
		profile.mastery[dk] = {"done": [], "n": {}}
	return profile.mastery[dk]

## Adds this match to the driver's feat counters; returns the feats finished just now.
func mastery_update(dk: String, win: bool, st: Dictionary) -> Array:
	var m := mastery(dk)
	var got := []
	var add := {"kills": int(st.get("kills", 0)), "specials": int(st.get("specials", 0)), "revenges": int(st.get("revenges", 0)),
		"flawless": 1 if win and int(st.get("lives_lost", 0)) == 0 else 0, "wave": int(st.get("wave", 0))}
	for f in FEATS:
		if f.id in m.done:
			continue
		var cur := int(m.n.get(f.id, 0))
		cur = maxi(cur, add[f.stat]) if f.get("max", false) else cur + add[f.stat]
		m.n[f.id] = mini(cur, int(f.goal))
		if cur >= int(f.goal):
			m.done.append(f.id)
			profile.coins += FEAT_REWARD
			got.append(f)
	return got

## Garage paints. STOCK is each car's own colour; the starters are free; EMBER and CHROME
## come from Endless Mayhem (waves 5 and 10) and GOLD from finishing all five mastery feats.
const PAINTS := {
	"STOCK": {"color": null, "how": ""},
	"CRIMSON": {"color": Color(0.62, 0.04, 0.05), "how": ""},
	"COBALT": {"color": Color(0.06, 0.2, 0.65), "how": ""},
	"GRAPHITE": {"color": Color(0.11, 0.11, 0.12), "how": ""},
	"ARCTIC": {"color": Color(0.86, 0.88, 0.9), "how": ""},
	"EMBER": {"color": Color(0.95, 0.32, 0.04), "how": "Reach wave 5 in Endless Mayhem"},
	"CHROME": {"color": Color(0.78, 0.8, 0.84), "how": "Reach wave 10 in Endless Mayhem"},
	"GOLD": {"color": Color(0.85, 0.62, 0.12), "how": "Finish all 5 mastery feats"},
}

func paint_unlocked(dk: String, p: String) -> bool:
	if PAINTS[p].how == "":
		return true
	if p == "GOLD":
		return mastery(dk).done.size() >= FEATS.size()
	return p in profile.get("paints", {}).get(dk, [])

func paint_of(dk: String) -> String:
	var p: String = profile.get("paint_sel", {}).get(dk, "STOCK")
	return p if PAINTS.has(p) and paint_unlocked(dk, p) else "STOCK"

func set_paint(dk: String, p: String) -> void:
	if not profile.has("paint_sel"):
		profile["paint_sel"] = {}
	profile.paint_sel[dk] = p
	save()

## The car definition with the player's chosen paint applied.
func painted_def(dk: String) -> Dictionary:
	var d: Dictionary = Data.car_def(dk)
	var p := paint_of(dk)
	if p == "STOCK":
		return d
	var dd := d.duplicate()
	dd.color = PAINTS[p].color
	return dd

## Endless Mayhem: keeps the best wave per driver; returns the name of a paint unlocked
## by reaching wave 5 or 10 for the first time, or "".
const WAVE_PAINTS := {5: "EMBER", 10: "CHROME"}

func record_wave(driver: String, wave: int) -> String:
	if not profile.has("best_wave"):
		profile["best_wave"] = {}
	if not profile.has("paints"):
		profile["paints"] = {}
	var out := ""
	if wave > int(profile.best_wave.get(driver, 0)):
		profile.best_wave[driver] = wave
	var have: Array = profile.paints.get(driver, [])
	if WAVE_PAINTS.has(wave) and not (WAVE_PAINTS[wave] in have):
		have.append(WAVE_PAINTS[wave])
		profile.paints[driver] = have
		out = WAVE_PAINTS[wave]
	save()
	return out

func total_stars() -> int:
	var n := 0
	for k in profile.stars:
		n += int(profile.stars[k])
	return n

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_save()
	apply_binds()

func _setup_input() -> void:
	var map := {
		"accelerate": [KEY_W, KEY_UP, "j:7", "b:" + str(JOY_BUTTON_A)],
		"brake": [KEY_S, KEY_DOWN, "j:6", "b:" + str(JOY_BUTTON_X)],
		"steer_left": [KEY_A, KEY_LEFT, "a:-0"],
		"steer_right": [KEY_D, KEY_RIGHT, "a:+0"],
		"handbrake": [KEY_SPACE, "b:" + str(JOY_BUTTON_LEFT_SHOULDER)],
		"turbo": [KEY_SHIFT, "b:" + str(JOY_BUTTON_LEFT_STICK), "b:" + str(JOY_BUTTON_Y)],
		"fire_gun": ["m:1", KEY_E, KEY_ENTER, "b:" + str(JOY_BUTTON_RIGHT_SHOULDER)],
		"weapon_next": ["m:2", KEY_Q, KEY_TAB, "m:5", "b:" + str(JOY_BUTTON_B), "b:" + str(JOY_BUTTON_DPAD_RIGHT)],
		"weapon_prev": ["m:4", "b:" + str(JOY_BUTTON_DPAD_LEFT)],
		"use_special": [KEY_F, "m:3"],
		"quick_turn": [KEY_R, "b:" + str(JOY_BUTTON_DPAD_DOWN)],
		"look_back": [KEY_C, KEY_V, "b:" + str(JOY_BUTTON_RIGHT_STICK)],
		"pause": [KEY_ESCAPE, KEY_P, "b:" + str(JOY_BUTTON_START)],
		"mute": [KEY_M],
		# direct slots: 1-9 and 0 pick the ten backpack slots in order
		"slot_1": [KEY_1], "slot_2": [KEY_2], "slot_3": [KEY_3], "slot_4": [KEY_4], "slot_5": [KEY_5],
		"slot_6": [KEY_6], "slot_7": [KEY_7], "slot_8": [KEY_8], "slot_9": [KEY_9], "slot_10": [KEY_0],
		# energy moves on single keys (the I/J/K/L combos still work)
		"energy_shield": [KEY_Z], "energy_freeze": [KEY_X], "energy_jump": [KEY_G],
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.25)
		for e in map[action]:
			var ev: InputEvent
			if e is int:
				ev = InputEventKey.new()
				ev.physical_keycode = e
			elif e.begins_with("m:"):
				ev = InputEventMouseButton.new()
				ev.button_index = int(e.substr(2))
			elif e.begins_with("b:"):
				ev = InputEventJoypadButton.new()
				ev.button_index = int(e.substr(2))
			elif e.begins_with("j:"):
				ev = InputEventJoypadMotion.new()
				ev.axis = int(e.substr(2))
				ev.axis_value = 1.0
			elif e.begins_with("a:"):
				ev = InputEventJoypadMotion.new()
				ev.axis = int(e.substr(3))
				ev.axis_value = -1.0 if e[2] == "-" else 1.0
			InputMap.action_add_event(action, ev)

# ---------------------------------------------------------------- key remapping
## Actions the player can rebind, in menu order, with their names on the controls screen.
const REMAP := [["accelerate", "DRIVE"], ["brake", "BRAKE / REVERSE"], ["steer_left", "STEER LEFT"], ["steer_right", "STEER RIGHT"],
	["fire_gun", "FIRE"], ["weapon_next", "NEXT ITEM"], ["use_special", "USE SPECIAL"], ["quick_turn", "QUICK 180"], ["turbo", "TURBO"], ["handbrake", "DRIFT"], ["look_back", "LOOK BACK"], ["pause", "PAUSE"],
	["energy_shield", "ENERGY: SHIELD"], ["energy_freeze", "ENERGY: FREEZE BLAST"], ["energy_jump", "ENERGY: JUMP"]]
var _default_binds := {}

## The two keyboard/mouse slots of an action, as "k:<physical keycode>" or "m:<button>".
func binds_of(action: String) -> Array:
	var out := []
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			out.append("k:" + str(e.physical_keycode))
		elif e is InputEventMouseButton:
			out.append("m:" + str(e.button_index))
		if out.size() == 2:
			break
	while out.size() < 2:
		out.append("")
	return out

static func bind_name(code: String) -> String:
	if code == "":
		return "-"
	var n := int(code.substr(2))
	if code.begins_with("m:"):
		return {1: "LEFT CLICK", 2: "RIGHT CLICK", 3: "MIDDLE CLICK", 4: "WHEEL UP", 5: "WHEEL DOWN"}.get(n, "MOUSE " + str(n))
	return OS.get_keycode_string(n).to_upper()

func _ev(code: String) -> InputEvent:
	if code.begins_with("m:"):
		var m := InputEventMouseButton.new()
		m.button_index = int(code.substr(2))
		return m
	var k := InputEventKey.new()
	k.physical_keycode = int(code.substr(2))
	return k

## Replace the keyboard/mouse events of every remappable action with the saved ones; joypad
## buttons stay as they are.
func apply_binds() -> void:
	if _default_binds.is_empty():
		for r in REMAP:
			_default_binds[r[0]] = binds_of(r[0])
	var saved: Dictionary = settings.get("binds", {})
	for r in REMAP:
		var a: String = r[0]
		var slots: Array = saved.get(a, _default_binds[a])
		for e in InputMap.action_get_events(a):
			if e is InputEventKey or e is InputEventMouseButton:
				InputMap.action_erase_event(a, e)
		for code in slots:
			if code != "":
				InputMap.action_add_event(a, _ev(code))
	# the second mouse wheel direction stays on "previous item" unless the player took it
	for e in InputMap.action_get_events("weapon_prev"):
		if e is InputEventMouseButton:
			InputMap.action_erase_event("weapon_prev", e)
	if not _code_used("m:4"):
		InputMap.action_add_event("weapon_prev", _ev("m:4"))

func _code_used(code: String) -> bool:
	for r in REMAP:
		if code in binds_of(r[0]):
			return true
	return false

## Put code in slot of action; whichever action had it before loses it.
func set_bind(action: String, slot: int, code: String) -> void:
	var b: Dictionary = settings.get("binds", {})
	for r in REMAP:
		var a: String = r[0]
		var cur: Array = b.get(a, binds_of(a)).duplicate()
		for i in 2:
			if cur[i] == code and not (a == action and i == slot):
				cur[i] = ""
		b[a] = cur
	b[action][slot] = code
	settings.binds = b
	apply_binds()
	save()

func reset_binds() -> void:
	settings.erase("binds")
	apply_binds()
	save()

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		if d.has("settings"):
			for k in d.settings:
				settings[k] = d.settings[k]
			# the first v39 web build briefly stored STEERING as a word: back to the slider's number
			if not (settings.get("steer_sens", 1.0) is float or settings.get("steer_sens", 1.0) is int):
				settings.steer_sens = 1.0
		unlocked_endings = d.get("endings", [])
		if d.has("profile") and d.profile is Dictionary:
			for k in d.profile:
				profile[k] = d.profile[k]
			for k in ["armor", "engine", "guns", "special"]:
				if not profile.upg.has(k):
					profile.upg[k] = 0
			profile.level = int(profile.level)
			profile.coins = int(profile.coins)
			profile.xp = int(profile.xp)

func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"settings": settings, "endings": unlocked_endings, "profile": profile}))

func diff() -> Dictionary:
	var d: Dictionary = Data.DIFF[settings.diff]
	# steering with a thumb is harder than with keys, so offline phone players get a softer
	# fight: less damage taken and slower enemy weapons, and a gentle first match while the
	# touch guide is still teaching the controls
	if not Net.online and TouchControls.wanted() and settings.get("touch_layout", "simple") == "simple":
		d = d.duplicate()
		d.dmg *= 0.5 if not settings.get("touch_guide_done", false) else 0.75
		d.wcd *= 1.25
	return d

func start_tournament(key: String) -> void:
	mode = "tour"
	driver = key
	stage = 0
	lives = 3

func start_battle(key: String, level: String, foes: int) -> void:
	mode = "battle"
	driver = key
	battle_level = level
	battle_foes = foes
