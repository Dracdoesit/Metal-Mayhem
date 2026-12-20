extends Node
## Static game data: drivers, bosses, weapons, arenas and the tournament ladder.
## Everything here is original to Metal Mayhem.

# stats shown as bars: speed, armor, handling, special
const DRIVERS := {
	"brutus": {"car": "BRUTUS", "driver": "Mags Okonkwo", "cls": "Armored convoy hauler", "style": "hauler",
		"color": Color("d08a1c"), "glow": Color("ffb030"), "max_speed": 31.0, "engine": 9.0, "steer": 0.42, "grip": 3.4,
		"hp": 340, "mass": 2600.0, "ram": 1.9, "size": Vector3(2.6, 1.9, 6.0), "cam_dist": 12.5, "cam_h": 5.4,
		"stats": [0.45, 1.0, 0.45, 0.8], "sp": "QUAKE SLAM",
		"spd": "Launches the rig into the air and slams down, sending a shockwave through every car nearby.",
		"bio": "Mags ran convoy escort across the Glass Wastes for twenty years and never lost a load. Then the Syndicate took her route, her rig and her crew. She welded Brutus together from what they left behind.",
		"end": ["THE LONG HAUL", "Mags rolled the deed to Haven into a tube and drove it straight through the city gates. By spring, convoys were running again: water out to the settlements, scrap and grain back in, every truck escorted by a rig she built herself.", "The Syndicate sent trucks to take the routes back. Mags met them at the county line with forty drivers behind her. They turned around. They always do now."]},
	"viper": {"car": "VIPER", "driver": "Dex Romero", "cls": "Supercharged muscle car", "style": "muscle",
		"color": Color("c8281e"), "glow": Color("ff5a3a"), "max_speed": 38.0, "engine": 11.0, "steer": 0.5, "grip": 3.8,
		"hp": 230, "mass": 1500.0, "ram": 1.15, "size": Vector3(2.2, 1.25, 4.8), "cam_dist": 9.5, "cam_h": 3.8,
		"stats": [0.72, 0.62, 0.72, 0.7], "sp": "TWIN HELLFIRE",
		"spd": "Fires two fast incendiary rockets straight ahead that set their target burning.",
		"bio": "Dex was the fastest courier in the Dust Belt until a Syndicate checkpoint burned his garage with his brother inside. He kept the car, painted it red and stopped delivering anything but trouble.",
		"end": ["RED LINE", "Dex walked into the Syndicate tower holding the deed and walked out holding the keys to every checkpoint on the Dust Belt. He tore the gates down himself, one by one, at a hundred and forty miles an hour.", "He opened a garage in Haven and named it after his brother. The sign is red. So is every car that leaves it."]},
	"razor": {"car": "RAZOR", "driver": "Kit \"Sparks\" Moreno", "cls": "Stripped dune buggy", "style": "buggy",
		"color": Color("1f97c8"), "glow": Color("66e0ff"), "max_speed": 44.0, "engine": 13.0, "steer": 0.58, "grip": 4.4,
		"hp": 160, "mass": 950.0, "ram": 0.75, "size": Vector3(2.0, 1.3, 3.9), "cam_dist": 8.6, "cam_h": 3.5,
		"stats": [1.0, 0.38, 1.0, 0.75], "sp": "ARC LIGHTNING",
		"spd": "A bolt that jumps between up to three enemies, frying their electronics for a moment.",
		"bio": "Seventeen, fearless and wired on salvaged capacitors, Kit rebuilt a dead buggy around a stolen storm generator. Nobody in the pits takes her seriously. That is usually their last mistake.",
		"end": ["LIGHTS ON", "Haven had clean water, but its power grid had been dark for a decade. Kit climbed the old substation with a toolbox and the generator from her buggy, and on the third night the whole city lit up at once.", "They put her name on the substation. She painted over it with a lightning bolt and went back to work."]},
	"mortician": {"car": "MORTICIAN", "driver": "Silas Vane", "cls": "Armored hearse", "style": "hearse",
		"color": Color("2a2233"), "glow": Color("b06cff"), "max_speed": 36.5, "engine": 10.5, "steer": 0.48, "grip": 3.7,
		"hp": 250, "mass": 1700.0, "ram": 1.2, "size": Vector3(2.2, 1.6, 5.4), "cam_dist": 10.0, "cam_h": 4.0,
		"stats": [0.66, 0.7, 0.66, 0.85], "sp": "GRAVE SWARM",
		"spd": "Releases five small homing drones that hunt the nearest enemies.",
		"bio": "Silas buried half the drivers who ever entered the Scrap Crown. He kept notes. Every name, every rig, every way it went wrong. This year he decided to stop burying the drivers and start burying the Syndicate.",
		"end": ["LAST RITES", "Silas read the names out loud on the steps of the Syndicate tower, every driver the tournament had ever killed. It took nine hours. Nobody interrupted him.", "Then he signed the deed over to the families of the dead and drove off into the Wastes. The hearse still turns up at funerals out there, uninvited, always on time."]},
	"inferno": {"car": "INFERNO", "driver": "Ruby Ash", "cls": "Fuel tanker", "style": "tanker",
		"color": Color("b83a10"), "glow": Color("ff8a1a"), "max_speed": 32.0, "engine": 9.4, "steer": 0.43, "grip": 3.4,
		"hp": 320, "mass": 2400.0, "ram": 1.6, "size": Vector3(2.5, 2.0, 6.2), "cam_dist": 12.0, "cam_h": 5.2,
		"stats": [0.5, 0.95, 0.48, 0.95], "sp": "DRAGON BREATH",
		"spd": "Turns the tanker into a flamethrower, roasting everything in front of it for a few seconds.",
		"bio": "Ruby hauled fuel for the Syndicate until they started paying her in promises. She kept the last full tank as severance and bolted a nozzle to the front.",
		"end": ["CONTROLLED BURN", "Ruby found the Syndicate fuel reserves under Haven: enough to run the city for fifty years. She sold it to the settlements at cost and burned the Syndicate ledgers in a bonfire you could see from three counties away.", "When asked if she regretted anything, she said she wished the fire had been bigger."]},
	"lazarus": {"car": "LAZARUS", "driver": "Doc Imani Hale", "cls": "Armored ambulance", "style": "ambulance",
		"color": Color("e8e6df"), "glow": Color("ff3040"), "max_speed": 35.0, "engine": 10.0, "steer": 0.46, "grip": 3.6,
		"hp": 280, "mass": 1900.0, "ram": 1.3, "size": Vector3(2.4, 2.1, 5.4), "cam_dist": 10.8, "cam_h": 4.6,
		"stats": [0.6, 0.85, 0.6, 0.8], "sp": "CRYO PULSE",
		"spd": "Blasts a freezing wave ahead that locks enemies in ice and patches up your own armor.",
		"bio": "The only doctor for two hundred miles, Imani patched up drivers after every Scrap Crown for free. This year the Syndicate cut off her medicine. She armored the ambulance and signed up.",
		"end": ["FIRST DO NO HARM", "Haven got its first real hospital in a former Syndicate barracks. Imani ran it for thirty years and never turned anyone away, including the Syndicate drivers she had beaten.", "The ambulance sits outside the front doors. The siren still works. On the anniversary of the final, she lets the kids turn it on."]},
	"goliath": {"car": "GOLIATH", "driver": "Hoss Bramble", "cls": "Monster truck", "style": "monster",
		"color": Color("3a7a2a"), "glow": Color("9aff3a"), "max_speed": 33.5, "engine": 10.0, "steer": 0.45, "grip": 3.5,
		"hp": 300, "mass": 2300.0, "ram": 1.7, "size": Vector3(2.8, 1.6, 4.8), "cam_dist": 12.0, "cam_h": 5.6,
		"stats": [0.55, 0.9, 0.55, 0.85], "sp": "MORTAR RAIN",
		"spd": "Lobs a volley of four explosive shells onto the area ahead.",
		"bio": "Hoss used to crush cars for crowds at county fairs, before there were counties or fairs. He misses the cheering. The Scrap Crown is the last place that still has any.",
		"end": ["THE BIG SHOW", "Hoss turned the Syndicate arena into a fairground. Monster trucks, demolition derbies, a ferris wheel made from crane parts, and nobody dies anymore. Admission is one bucket of clean water.", "On opening night forty thousand people came. Hoss stood on the hood of Goliath and cried through the whole first show."]},
	"phantom": {"car": "PHANTOM", "driver": "Nyx", "cls": "Stealth coupe", "style": "coupe",
		"color": Color("101418"), "glow": Color("00e5ff"), "max_speed": 41.5, "engine": 12.4, "steer": 0.55, "grip": 4.2,
		"hp": 190, "mass": 1150.0, "ram": 0.9, "size": Vector3(2.1, 1.1, 4.6), "cam_dist": 9.0, "cam_h": 3.5,
		"stats": [0.9, 0.45, 0.9, 0.9], "sp": "SHADOW SHIFT",
		"spd": "Cloaks the car and dashes forward. Enemies lose track of you and your guns hit twice as hard.",
		"bio": "Nobody knows where Nyx came from. Nobody has seen a face. The Syndicate has a file on her that is one page long and every line is redacted except the last one: do not engage.",
		"end": ["NO RECORD", "The deed was signed, sealed and recorded. When the Syndicate lawyers came to read the winner's name, the line was blank, and every file they had on the tournament had been wiped overnight.", "Haven belongs to Haven now. Some people say they still see a black coupe parked outside the water works at night, lights off, watching."]},
}
const DRIVER_KEYS := ["brutus", "viper", "razor", "mortician", "inferno", "lazarus", "goliath", "phantom"]

const BOSSES := {
	"dreadnought": {"car": "DREADNOUGHT", "driver": "Syndicate siege engine", "style": "dreadnought",
		"color": Color("5a5d52"), "glow": Color("ff2a10"), "max_speed": 22.0, "engine": 7.0, "steer": 0.34, "grip": 4.0,
		"hp": 1500, "mass": 9000.0, "ram": 3.0, "size": Vector3(5.6, 3.2, 10.0), "boss": true,
		"intro": "Sixty tons of armor plate and a cannon the size of a drainpipe. Nobody has ever seen who drives it."},
	"warden": {"car": "THE WARDEN", "driver": "Keeper of the Crown", "style": "warden",
		"color": Color("2a1d2e"), "glow": Color("ffc030"), "max_speed": 25.0, "engine": 8.0, "steer": 0.34, "grip": 4.0,
		"hp": 2600, "mass": 12000.0, "ram": 3.2, "size": Vector3(6.2, 3.8, 13.0), "boss": true,
		"intro": "The Syndicate war rig has never lost a final. When it gets hurt, it calls for help."},
}

const WEAPONS := {
	"homing": {"name": "HOMING MISSILES", "ammo": 4, "color": Color("ff3b22")},
	"fire": {"name": "FIRE MISSILES", "ammo": 5, "color": Color("ff6a00")},
	"power": {"name": "POWER MISSILE", "ammo": 1, "color": Color("ffd000")},
	"napalm": {"name": "NAPALM", "ammo": 3, "color": Color("ff8a20")},
	"mines": {"name": "PROXIMITY MINES", "ammo": 3, "color": Color("ff2040")},
	"ricochet": {"name": "RICOCHET BOMBS", "ammo": 3, "color": Color("40ff90")},
	"freeze": {"name": "FREEZE BLAST", "ammo": 2, "color": Color("80e0ff")},
	"shield": {"name": "SHIELD", "ammo": 1, "color": Color("40c0ff")},
}
## Backpack order: right click cycles through it. The machine gun never runs out.
const WEAPON_ORDER := ["mg", "special", "homing", "fire", "power", "napalm", "mines", "ricochet", "freeze", "shield"]
const BACKPACK_MAX := 20

# projectile tuning (speeds in m/s)
const PROJ := {
	"homing": {"spd": 52.0, "max": 76.0, "turn": 3.0, "dmg": 20.0, "splash": 10.0, "life": 4.0, "home": true, "size": 1.0, "col": Color("ff3b22")},
	"fire": {"spd": 80.0, "max": 92.0, "turn": 0.0, "dmg": 24.0, "splash": 7.0, "life": 2.5, "home": false, "burn": 3.0, "size": 0.9, "col": Color("ff6a00")},
	"power": {"spd": 36.0, "max": 54.0, "turn": 0.8, "dmg": 60.0, "splash": 20.0, "life": 5.0, "home": true, "size": 1.8, "col": Color("ffd000")},
	"hell": {"spd": 84.0, "max": 98.0, "turn": 0.5, "dmg": 30.0, "splash": 7.0, "life": 2.5, "home": true, "burn": 4.0, "size": 1.0, "col": Color("ff4010")},
	"drone": {"spd": 42.0, "max": 58.0, "turn": 4.5, "dmg": 10.0, "splash": 3.0, "life": 4.5, "home": true, "size": 0.55, "col": Color("b06cff")},
	"ice": {"spd": 68.0, "max": 78.0, "turn": 2.6, "dmg": 8.0, "splash": 0.0, "life": 3.0, "home": true, "freeze": 3.5, "size": 0.8, "col": Color("80e0ff")},
	"bossmis": {"spd": 42.0, "max": 62.0, "turn": 2.2, "dmg": 12.0, "splash": 7.0, "life": 5.0, "home": true, "size": 1.1, "col": Color("ffb030")},
	"shell": {"spd": 95.0, "max": 95.0, "turn": 0.0, "dmg": 24.0, "splash": 9.0, "life": 2.0, "home": false, "size": 1.3, "col": Color("ff7a30")},
}

const COMBOS := [
	{"seq": "IIK", "cost": 35, "name": "FREEZE BLAST", "id": "freeze"},
	{"seq": "JLJ", "cost": 50, "name": "SHIELD", "id": "shield"},
	{"seq": "LLK", "cost": 25, "name": "REAR FIRE", "id": "rear"},
	{"seq": "JJK", "cost": 30, "name": "MINE DROP", "id": "mine"},
	{"seq": "KK", "cost": 15, "name": "JUMP", "id": "jump"},
]

const DIFF := {
	"easy": {"dmg": 0.4, "aim": 0.09, "hp": 0.85, "boss": 0.8, "react": 1.6},
	"normal": {"dmg": 0.6, "aim": 0.06, "hp": 1.0, "boss": 1.0, "react": 1.0},
	"hard": {"dmg": 0.85, "aim": 0.035, "hp": 1.15, "boss": 1.2, "react": 0.7},
}

# Arena layouts. obstacles in metres; zone types: lava, ice, cold, shock
const LEVELS := {
	"downtown": {"name": "SUNVALE DOWNTOWN", "flavor": "Twelve blocks of glass and concrete, closed off for the day. Rooftop ramps, a highway overpass and a plaza tower that sees everything.", "S": 270.0,
		"theme": {"sky_top": Color("2f6fd0"), "sky_hor": Color("b4daf6"), "ground_hor": Color("6c6c68"), "fog": Color("bcd4ea"), "fog_d": 0.0011, "ambient": Color("d0dcf0"), "sun": Color("fff2dc"), "sun_e": 2.3, "sun_rot": Vector3(-52, 35, 0),
			"ground": "asphalt_dry", "wall": "concrete", "weather": "clear", "exposure": 1.0, "stands": Color("555555"), "clouds": 0.45, "neon": false, "storm": false},
		"city": {"pitch": [64.0, 80.0], "tower_h": [16.0, 52.0], "park": 0.14, "hall": 0.1, "lot": 0.1, "landmark": "tower", "edge": "wall",
			"palette": [Color("c9b79a"), Color("a8563c"), Color("7d8ea3"), Color("ded6c4"), Color("5d6670"), Color("b39470")], "block_ground": Color("a6a39c"), "grass": Color("4f8a34"), "leaf": Color("3f7a2a"),
			"props": ["kiosk", "billboard", "barrel", "kiosk"], "skyline": Color("8fa2b8")}},
	"docks": {"name": "BAYSIDE DOCKS", "flavor": "A working port on a bright morning. Container yards, cranes over the water and warehouses you can drive right through.", "S": 260.0,
		"theme": {"sky_top": Color("3a7ad8"), "sky_hor": Color("c4e2f6"), "ground_hor": Color("4a6070"), "fog": Color("c0d8ec"), "fog_d": 0.0012, "ambient": Color("d4e0ee"), "sun": Color("fff6e4"), "sun_e": 2.2, "sun_rot": Vector3(-46, -40, 0),
			"ground": "asphalt_dry", "wall": "containers", "weather": "clear", "exposure": 1.0, "stands": Color("444444"), "clouds": 0.6, "neon": false, "storm": false},
		"city": {"pitch": [66.0, 82.0], "tower_h": [10.0, 26.0], "park": 0.05, "hall": 0.18, "lot": 0.26, "landmark": "crane", "edge": "water",
			"palette": [Color("9c3b2a"), Color("2f5d8a"), Color("c7b28c"), Color("6d7f86"), Color("3f7a62")], "block_ground": Color("8e8c86"), "grass": Color("5a8a3a"),
			"props": ["container", "container", "tank", "barrel"], "skyline": Color("7f93a6")}},
	"frostpeak": {"name": "FROSTPEAK RESORT", "flavor": "A ski town under a clear winter sky. Frozen ponds in the parks, chalets with rooftop ramps and a cliff wall all round.", "S": 240.0,
		"theme": {"sky_top": Color("3c80dc"), "sky_hor": Color("d6ecfa"), "ground_hor": Color("c8d4e0"), "fog": Color("dce8f4"), "fog_d": 0.0013, "ambient": Color("dce6f4"), "sun": Color("fff8ec"), "sun_e": 2.0, "sun_rot": Vector3(-38, 60, 0),
			"ground": "snow", "wall": "concrete", "weather": "snow_light", "exposure": 0.92, "stands": Color("555555"), "clouds": 0.5, "neon": false, "storm": false},
		"city": {"pitch": [60.0, 74.0], "tower_h": [9.0, 24.0], "park": 0.2, "hall": 0.1, "lot": 0.08, "landmark": "statue", "edge": "cliff", "pond": true,
			"palette": [Color("7a4a2c"), Color("b8b0a4"), Color("8a2f2a"), Color("4e5f6e"), Color("d8d0c0")], "block_ground": Color("c8ccd2"), "grass": Color("dfe6ee"), "leaf": Color("2f5a3a"),
			"props": ["kiosk", "barrel", "tank"], "cliff_color": Color("8a8e96"), "skyline": Color("a8b4c4")}},
	"dustwater": {"name": "DUSTWATER JUNCTION", "flavor": "An oil town at high noon, boxed in by red canyon walls. Tank farms, adobe blocks and a radar dish in the square.", "S": 250.0,
		"theme": {"sky_top": Color("3d78c8"), "sky_hor": Color("e8d8b8"), "ground_hor": Color("a07850"), "fog": Color("e0cca8"), "fog_d": 0.0014, "ambient": Color("e8d8c0"), "sun": Color("fff0d0"), "sun_e": 2.4, "sun_rot": Vector3(-62, 20, 0),
			"ground": "dirt", "wall": "concrete", "weather": "clear", "exposure": 0.95, "stands": Color("555555"), "clouds": 0.25, "neon": false, "storm": false},
		"city": {"pitch": [62.0, 80.0], "tower_h": [8.0, 22.0], "park": 0.06, "hall": 0.14, "lot": 0.22, "landmark": "dish", "edge": "cliff",
			"palette": [Color("c89a6a"), Color("b0704a"), Color("d8c09a"), Color("8a5a3a"), Color("a88a6a")], "block_ground": Color("b89c78"), "grass": Color("8a8a4a"), "leaf": Color("6a7a3a"),
			"props": ["tank", "scrap", "barrel", "tank"], "cliff_color": Color("a0563a"), "skyline": Color("b07a5a")}},
	"neon": {"name": "NEON UNDERCITY", "flavor": "Downtown after dark, lit up like a pinball table. Rain on the asphalt, signs on every tower and a tunnel full of light.", "S": 250.0,
		"theme": {"sky_top": Color("140a34"), "sky_hor": Color("5a2a80"), "ground_hor": Color("10081c"), "fog": Color("2a1a4a"), "fog_d": 0.0022, "ambient": Color("c4b4f4"), "sun": Color("c8b8ff"), "sun_e": 1.5, "sun_rot": Vector3(-50, 20, 0),
			"ground": "asphalt", "wall": "facade", "weather": "rain", "exposure": 1.5, "stands": Color("1a1424"), "clouds": 0.7, "neon": true, "storm": false},
		"city": {"pitch": [62.0, 78.0], "tower_h": [18.0, 56.0], "park": 0.08, "hall": 0.12, "lot": 0.1, "landmark": "tower", "edge": "wall", "night": true,
			"palette": [Color("3a3450"), Color("2c3a4c"), Color("4a3040"), Color("30303a")], "block_ground": Color("4a4858"), "grass": Color("2a5a3a"),
			"props": ["kiosk", "billboard", "barrel"], "skyline": Color("241c38")}},
	"ironworks": {"name": "IRONWORKS DISTRICT", "flavor": "The mill quarter at golden hour. Scaffolds, gas tanks, brick halls and a crane over the square.", "S": 250.0,
		"theme": {"sky_top": Color("3a5a9a"), "sky_hor": Color("f0b878"), "ground_hor": Color("6a5040"), "fog": Color("e0b088"), "fog_d": 0.0016, "ambient": Color("e0c8b0"), "sun": Color("ffd8a0"), "sun_e": 2.1, "sun_rot": Vector3(-24, -130, 0),
			"ground": "asphalt_dry", "wall": "steel", "weather": "clear", "exposure": 0.95, "stands": Color("444444"), "clouds": 0.6, "neon": false, "storm": false},
		"city": {"pitch": [64.0, 80.0], "tower_h": [12.0, 34.0], "park": 0.06, "hall": 0.18, "lot": 0.2, "landmark": "crane", "edge": "wall",
			"palette": [Color("8a3e2a"), Color("6a6a6e"), Color("a0603a"), Color("4a4a50"), Color("b08860")], "block_ground": Color("8a8078"), "grass": Color("5a7a3a"),
			"props": ["scaffold", "tank", "barrel", "scrap"], "skyline": Color("8a7068")}},
	"furnace": {"name": "SMELTER SQUARE", "flavor": "Four blocks around the old smelter, with the Syndicate's tank parked in the middle. Bring missiles.", "S": 170.0, "boss": true,
		"theme": {"sky_top": Color("4a5a90"), "sky_hor": Color("f0a060"), "ground_hor": Color("6a4030"), "fog": Color("d89870"), "fog_d": 0.0018, "ambient": Color("e0c0a0"), "sun": Color("ffc890"), "sun_e": 2.0, "sun_rot": Vector3(-30, 120, 0),
			"ground": "asphalt_dry", "wall": "steel", "weather": "embers", "exposure": 0.95, "stands": Color("444444"), "clouds": 0.7, "neon": false, "storm": false},
		"city": {"pitch": [74.0, 86.0], "tower_h": [10.0, 22.0], "park": 0.0, "hall": 0.0, "lot": 0.3, "landmark": "statue", "edge": "wall",
			"palette": [Color("8a3e2a"), Color("6a6a6e"), Color("a0603a")], "block_ground": Color("8a8078"),
			"props": ["tank", "scrap", "barrel"], "skyline": Color("8a6a5a")}},
	"throne": {"name": "THE CROWN", "flavor": "The Syndicate's own square on the hill, under a storm that never quite breaks. The Warden has never lost here.", "S": 180.0, "boss": true,
		"theme": {"sky_top": Color("2a2a50"), "sky_hor": Color("8a7aa8"), "ground_hor": Color("2a2438"), "fog": Color("6a5a80"), "fog_d": 0.0018, "ambient": Color("c8b8e0"), "sun": Color("e8d8ff"), "sun_e": 1.7, "sun_rot": Vector3(-42, 60, 0),
			"ground": "marble", "wall": "dark", "weather": "rain", "exposure": 1.15, "stands": Color("1c1424"), "clouds": 1.0, "neon": false, "storm": true},
		"city": {"pitch": [74.0, 86.0], "tower_h": [14.0, 30.0], "park": 0.0, "hall": 0.0, "lot": 0.2, "landmark": "fountain", "edge": "wall",
			"palette": [Color("4a4258"), Color("6a6070"), Color("3a3446")], "block_ground": Color("6a6478"),
			"props": ["kiosk", "barrel"], "skyline": Color("4a4060")}},
}
const ARENA_ORDER := ["downtown", "docks", "frostpeak", "dustwater", "neon", "ironworks", "furnace", "throne"]
const TOURNAMENT := [
	{"level": "downtown", "foes": 6},
	{"level": "docks", "foes": 6},
	{"level": "frostpeak", "foes": 7},
	{"level": "furnace", "boss": "dreadnought", "foes": 2},
	{"level": "dustwater", "foes": 7},
	{"level": "neon", "foes": 7},
	{"level": "ironworks", "foes": 7},
	{"level": "throne", "boss": "warden", "foes": 3},
]

func car_def(key: String) -> Dictionary:
	if DRIVERS.has(key):
		return DRIVERS[key]
	return BOSSES[key]

## Non-boss arenas: the authored layout is the central coliseum, and a district of streets,
## rooftops and buildings surrounds it out to DISTRICT_SCALE times its half-size.
const DISTRICT_SCALE := 1.75
var _lvl_cache := {}

func level(key: String) -> Dictionary:
	if _lvl_cache.has(key):
		return _lvl_cache[key]
	var L: Dictionary = LEVELS[key].duplicate(true)
	if L.has("city"):
		for k in ["plateaus", "kickers", "pillars", "zones", "barrels", "pads", "dest", "lights"]:
			if not L.has(k):
				L[k] = []
		_lvl_cache[key] = L
		return L
	var k := 1.0 if not L.get("boss", false) else 0.92
	if L.get("boss", false):
		# open floor so the bosses never wedge on the centre deck
		L.plateaus = []
	L.S = L.S * k
	if not L.get("boss", false):
		# the authored layout is the central coliseum; a city district rings it out to S
		L.S_in = L.S
		L.S = roundf(L.S * DISTRICT_SCALE)
	for p in L.plateaus:
		p.x *= k
		p.z *= k
		p.hw = maxf(6.0, p.hw * k)
		p.hd = maxf(6.0, p.hd * k)
	for q in L.kickers:
		q.x *= k
		q.z *= k
	for i in L.pillars.size():
		L.pillars[i] = [L.pillars[i][0] * k, L.pillars[i][1] * k, L.pillars[i][2]]
	for z in L.zones:
		z.x *= k
		z.z *= k
		if z.has("r"):
			z.r = maxf(5.0, z.r * k)
		else:
			z.hw = maxf(2.5, z.hw * k)
			z.hd = z.hd * k
	for i in L.barrels.size():
		L.barrels[i] = [L.barrels[i][0] * k, L.barrels[i][1] * k]
	for i in L.pads.size():
		L.pads[i] = [L.pads[i][0] * k, L.pads[i][1] * k, L.pads[i][2]]
	for d in L.dest:
		d.x *= k
		d.z *= k
	for i in L.lights.size():
		var l: Array = L.lights[i]
		L.lights[i] = [l[0] * k, l[1], l[2] * k, l[3], l[4], l[5]]
	if L.has("balls"):
		for b in L.balls:
			b.x *= k
			b.z *= k
			b.amp *= k
	_lvl_cache[key] = L
	return L
