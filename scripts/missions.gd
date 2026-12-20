class_name Missions
extends RefCounted
## The missions campaign: objective missions across the city maps, unlocked one after another,
## plus two special missions that change every week.
##
## Types:
##   wreck   - wreck `goal` cars before the clock runs out (waves keep coming)
##   hunt    - take out the marked `target` (extra armor) while its guards defend it
##   convoy  - destroy every armored truck in the convoy before it gets away
##   survive - stay alive until the clock runs out while waves keep coming
##   boss    - beat the boss

const LIST := [
	{"id": "m1", "name": "STREET SWEEPER", "level": "downtown", "type": "wreck", "goal": 3, "foes": 3, "time": 240, "reward": 200,
		"brief": "A gang has moved into Sunvale. Wreck 3 of their cars before the police show up."},
	{"id": "m2", "name": "MARKED CAR", "level": "downtown", "type": "hunt", "target": "hornet", "foes": 2, "time": 240, "reward": 250,
		"brief": "A bounty is out on one driver. Find the marked car and wreck it. Its two guards will try to stop you."},
	{"id": "m3", "name": "CARGO RUN", "level": "docks", "type": "convoy", "trucks": ["rampart", "cinder", "bulwark"], "foes": 2, "time": 210, "reward": 300,
		"brief": "Three armored trucks are carrying stolen parts through the docks. Destroy all three before they get away."},
	{"id": "m4", "name": "DOCKSIDE SIEGE", "level": "docks", "type": "survive", "foes": 4, "time": 90, "k3": 5, "reward": 300,
		"brief": "They have you cornered at the waterfront. Stay alive for 90 seconds while wave after wave comes for you."},
	{"id": "m5", "name": "COLD SNAP", "level": "frostpeak", "type": "wreck", "goal": 6, "foes": 4, "time": 210, "reward": 350,
		"brief": "Frostpeak's ice racers want you gone. Wreck 6 of them on the frozen streets."},
	{"id": "m6", "name": "ICE QUEEN", "level": "frostpeak", "type": "hunt", "target": "glacier", "foes": 3, "time": 210, "reward": 400,
		"brief": "The queen of Frostpeak drives a heavily armored resurfacer. Bring her down through her three guards."},
	{"id": "m7", "name": "THE DREADNOUGHT", "level": "furnace", "type": "boss", "boss": "dreadnought", "foes": 2, "time": 300, "reward": 600,
		"brief": "A walking fortress guards Smelter Square. Destroy the Dreadnought."},
	{"id": "m8", "name": "DUST DEVILS", "level": "dustwater", "type": "convoy", "trucks": ["rampart", "bulwark", "cinder", "rampart"], "foes": 3, "time": 240, "reward": 450,
		"brief": "A four-truck convoy is crossing the desert town with an escort. Stop every truck."},
	{"id": "m9", "name": "LAST STAND", "level": "dustwater", "type": "survive", "foes": 5, "time": 120, "k3": 7, "reward": 450,
		"brief": "Out of road and out of friends. Survive two minutes against everything Dustwater throws at you."},
	{"id": "m10", "name": "NEON NIGHTS", "level": "neon", "type": "wreck", "goal": 8, "foes": 5, "time": 240, "reward": 500,
		"brief": "The night crews run the neon district. Wreck 8 of them before sunrise."},
	{"id": "m11", "name": "GHOST IN THE LIGHTS", "level": "neon", "type": "hunt", "target": "mirage", "foes": 4, "time": 240, "reward": 550,
		"brief": "A hologram trickster has been robbing the district. Catch the real car, not the decoys."},
	{"id": "m12", "name": "SCRAP TRAIN", "level": "ironworks", "type": "convoy", "trucks": ["bulwark", "rampart", "cinder", "rampart", "bulwark"], "foes": 3, "time": 270, "reward": 600,
		"brief": "Five armored haulers are moving the Crown's war chest through the ironworks. Wreck them all."},
	{"id": "m13", "name": "MELTDOWN", "level": "ironworks", "type": "survive", "foes": 6, "time": 150, "k3": 9, "reward": 600,
		"brief": "The furnaces are about to blow and every driver in town is after you. Last two and a half minutes."},
	{"id": "m14", "name": "THE CROWN", "level": "throne", "type": "boss", "boss": "warden", "foes": 3, "time": 360, "reward": 1000,
		"brief": "The Warden holds the Scrap Crown. Take it."},
]

const TYPE_NAME := {"wreck": "WRECK", "hunt": "HUNT", "convoy": "CONVOY", "survive": "SURVIVE", "boss": "BOSS"}
const MODS := {
	"double": {"name": "DOUBLE TROUBLE", "text": "50% more enemies"},
	"glass": {"name": "GLASS CANNON", "text": "you have 40% less armor but your guns hit 50% harder"},
	"arsenal": {"name": "ARSENAL", "text": "start with a full backpack of missiles"},
	"rush": {"name": "RUSH HOUR", "text": "30% less time"},
}

static func by_id(id: String) -> Dictionary:
	for m in LIST:
		if m.id == id:
			return m
	for m in weekly():
		if m.id == id:
			return m
	return {}

static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i].id == id:
			return i
	return -1

static func stars(id: String) -> int:
	return int(Game.profile.stars.get("m:" + id, 0))

static func unlocked(i: int) -> bool:
	return i == 0 or stars(LIST[i - 1].id) > 0

static func week_key() -> String:
	var days := int(Time.get_unix_time_from_system() / 86400.0)
	return "w" + str((days + 3) / 7)     # weeks start on Monday

## Two special missions built from the week number: a remix of a campaign mission on a
## different map with a modifier and a big first-clear reward.
static func weekly() -> Array:
	var wk := week_key()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(wk)
	var out := []
	var mods := MODS.keys()
	var maps := ["downtown", "docks", "frostpeak", "dustwater", "neon", "ironworks"]
	var pool := LIST.filter(func(m): return m.type != "boss")
	for i in 2:
		var base: Dictionary = pool[rng.randi() % pool.size()].duplicate(true)
		var mod: String = mods[rng.randi() % mods.size()]
		base.id = wk + "_" + str(i)
		base.level = maps[rng.randi() % maps.size()]
		base.mod = mod
		base.name = MODS[mod].name + ": " + base.name
		base.reward = 700 + 200 * i
		base.weekly = true
		base.brief = base.brief + "  This week: " + MODS[mod].text + "."
		if mod == "rush":
			base.time = int(base.time * 0.7)
		out.append(base)
	return out

static func objective(m: Dictionary) -> String:
	match m.type:
		"wreck":
			return "Wreck %d cars in %s" % [m.goal, clock(m.time)]
		"hunt":
			return "Wreck the marked %s within %s" % [Data.DRIVERS[m.target].car, clock(m.time)]
		"convoy":
			return "Destroy all %d convoy trucks within %s" % [m.trucks.size(), clock(m.time)]
		"survive":
			return "Survive for %s" % clock(m.time)
		"boss":
			return "Defeat the boss"
	return ""

static func star_text(m: Dictionary) -> String:
	var third := "finish with a third of the time left"
	if m.type == "survive":
		third = "wreck %d cars" % m.k3
	elif m.type == "boss":
		third = "finish within %s" % clock(int(m.time * 0.6))
	return "★ Complete    ★ Don't lose a life    ★ " + third.capitalize()

static func clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]
