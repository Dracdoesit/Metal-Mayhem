extends Node
## Static game data: drivers, bosses, weapons, arenas and the tournament ladder.
## Everything here is original to Metal Mayhem.

# stats shown as bars: speed, armor, handling, special
const DRIVERS := {
	"bulwark": {"car": "BULWARK", "driver": "Tomasz \"Big Tom\" Wrobel", "cls": "Armored road grader", "style": "grader", "power": "plow",
		"color": Color("e8b414"), "glow": Color("ffc030"), "max_speed": 30.0, "engine": 9.0, "steer": 0.4, "grip": 3.4,
		"hp": 360, "mass": 2800.0, "ram": 2.1, "size": Vector3(2.6, 2.2, 7.0), "cam_dist": 13.0, "cam_h": 5.6,
		"stats": [0.4, 1.0, 0.4, 0.85], "sp": "BLADE CHARGE",
		"spd": "Drops the blade and charges. For two seconds nothing stops you, and every car in your path gets shovelled aside and badly hurt.",
		"bio": "Big Tom built the roads into Haven with this grader, back when there was money for roads. The Syndicate tolled every one of them. He wants them back, and he has the right tool for the job.",
		"end": ["OPEN ROAD", "Tom tore down every toll gate in the county with the grader blade and paved over the holes himself. It took a year. He did not take a single day off.", "There is a road sign at the city limits now. It says FREE in letters three feet high. Tom painted it."]},
	"hornet": {"car": "HORNET", "driver": "Juno Park", "cls": "Electric hypercar", "style": "hyper", "power": "swarm",
		"color": Color("f2c40c"), "glow": Color("3aff6a"), "max_speed": 45.0, "engine": 13.5, "steer": 0.58, "grip": 4.5,
		"hp": 150, "mass": 900.0, "ram": 0.7, "size": Vector3(2.0, 1.1, 4.9), "cam_dist": 8.6, "cam_h": 3.3,
		"stats": [1.0, 0.32, 1.0, 0.8], "sp": "STING SWARM",
		"spd": "The rear spike splits open and releases six tiny drones that chase down the nearest enemies.",
		"bio": "Juno designed hypercars for a company that no longer exists, in a city that no longer exists. She kept the last prototype and the drone kit she was never allowed to ship. Fastest thing on four wheels. Also the most fragile.",
		"end": ["FULL CHARGE", "Juno turned the Syndicate's power plant into the first charging network in the Wastes. Within a year, half the cars in Haven were electric and humming.", "She still races on Sundays, alone, on the long straight outside town. Nobody has ever caught her."]},
	"volt": {"car": "VOLT", "driver": "Marisol \"Sparky\" Reyes", "cls": "Utility truck with a lightning coil", "style": "utility", "power": "arc",
		"color": Color("e6e6e0"), "glow": Color("5ac8ff"), "max_speed": 35.5, "engine": 10.5, "steer": 0.48, "grip": 3.7,
		"hp": 260, "mass": 1800.0, "ram": 1.25, "size": Vector3(2.2, 2.6, 5.9), "cam_dist": 10.5, "cam_h": 4.4,
		"stats": [0.62, 0.72, 0.62, 0.9], "sp": "CHAIN LIGHTNING",
		"spd": "The coil on the boom throws a bolt that jumps between up to four enemies and shorts out their weapons.",
		"bio": "Marisol kept the lights on in Haven for fifteen years with a bucket truck and a lot of nerve. When the Syndicate cut the power to her street she stopped fixing the lines and started weaponizing them.",
		"end": ["GRID UP", "Marisol rewired the whole city in one long weekend, pole by pole, with the coil folded down and the bucket up. On Monday morning every house in Haven had power.", "The truck still drives around at night. If your lights flicker, she is usually already on her way."]},
	"glacier": {"car": "GLACIER", "driver": "Freya Lindqvist", "cls": "Armored ice resurfacer", "style": "resurfacer", "power": "cryo",
		"color": Color("d8ecfa"), "glow": Color("6ae4ff"), "max_speed": 33.0, "engine": 9.8, "steer": 0.46, "grip": 3.6,
		"hp": 300, "mass": 2100.0, "ram": 1.4, "size": Vector3(2.4, 2.9, 5.4), "cam_dist": 11.0, "cam_h": 4.8,
		"stats": [0.52, 0.88, 0.55, 0.95], "sp": "WHITEOUT",
		"spd": "Blasts a wall of freezing mist ahead that locks enemies in ice and patches up your own armor.",
		"bio": "Freya kept the ice at the old Frostpeak rink perfect for twenty winters. Then the Syndicate shut the rink and turned it into a garage. She took the resurfacer, added armor and a cryo tank, and never looked back.",
		"end": ["FRESH ICE", "Freya reopened the rink on the first night of winter. The whole town came, skated until sunrise and fell asleep on the bleachers.", "The resurfacer goes round every evening at eight. Kids line up to ride on the back. She lets them."]},
	"cinder": {"car": "CINDER", "driver": "Otis Mbeki", "cls": "Garbage truck with an incinerator", "style": "garbage", "power": "flame",
		"color": Color("3d7a34"), "glow": Color("ff6a1a"), "max_speed": 31.5, "engine": 9.3, "steer": 0.43, "grip": 3.4,
		"hp": 330, "mass": 2500.0, "ram": 1.7, "size": Vector3(2.5, 2.8, 6.6), "cam_dist": 12.5, "cam_h": 5.4,
		"stats": [0.45, 0.95, 0.45, 0.9], "sp": "FURNACE BLAST",
		"spd": "Opens the incinerator through the roof nozzle and roasts everything in front of you for three seconds.",
		"bio": "Otis hauled Haven's trash for thirty years and burned it in a furnace he built himself. He says the Syndicate is just a bigger pile of garbage. He has the truck for it.",
		"end": ["CLEAN SWEEP", "Otis drove the Syndicate's records, ledgers and contracts to the dump in one load and fed them into the furnace page by page while a crowd cheered.", "The furnace heats the town's bathhouse now. Otis runs it. Entry is free if you bring a bag of litter."]},
	"gale": {"car": "GALE", "driver": "Remy Fontenot", "cls": "Fan-driven swamp buggy", "style": "airboat", "power": "cyclone",
		"color": Color("2a8c80"), "glow": Color("8affe6"), "max_speed": 40.0, "engine": 12.0, "steer": 0.54, "grip": 4.0,
		"hp": 200, "mass": 1200.0, "ram": 0.9, "size": Vector3(2.4, 3.3, 5.0), "cam_dist": 9.8, "cam_h": 4.2,
		"stats": [0.85, 0.5, 0.82, 0.85], "sp": "CYCLONE",
		"spd": "Reverses the giant fan into a hurricane blast that hurls every car in front of you away and into the air.",
		"bio": "Remy ran tours through the flooded south end until the Syndicate drained it for a parking lot. He bolted wheels to his airboat and drove it north. He talks to the fan. Sometimes it answers.",
		"end": ["HIGH WATER", "Remy broke the dam the Syndicate had built and let the river back into the south end. The marsh came back in one season, and so did the birds.", "He runs the tours again. On the last stop he points at a rusted tollbooth sticking out of the water and laughs every single time."]},
	"rampart": {"car": "RAMPART", "driver": "Sergeant Ada Okafor", "cls": "Six-wheel armored carrier", "style": "apc", "power": "mortar",
		"color": Color("6b7048"), "glow": Color("ffd04a"), "max_speed": 32.5, "engine": 9.8, "steer": 0.44, "grip": 3.5,
		"hp": 320, "mass": 2400.0, "ram": 1.6, "size": Vector3(2.7, 2.4, 6.6), "cam_dist": 12.5, "cam_h": 5.5,
		"stats": [0.5, 0.95, 0.5, 0.85], "sp": "BARRAGE",
		"spd": "The roof mortar lobs five explosive shells onto the area ahead, landing where your target is heading.",
		"bio": "Ada led the last militia that stood up to the Syndicate. They lost. She kept the carrier, the mortar and a list of names, and she has been planning this rematch for six years.",
		"end": ["STAND DOWN", "Ada parked the carrier in Haven's main square and turned the turret to face the sky. The militia came home, one by one, and handed in their weapons at the hatch.", "She runs the town watch now. Mostly they rescue cats from rooftops. She says that is the job she always wanted."]},
	"mirage": {"car": "MIRAGE", "driver": "Kai Silva", "cls": "Chrome tuner with hologram projectors", "style": "tuner", "power": "cloak",
		"color": Color("c8ccd4"), "glow": Color("ff3ad8"), "max_speed": 41.0, "engine": 12.4, "steer": 0.56, "grip": 4.3,
		"hp": 190, "mass": 1150.0, "ram": 0.9, "size": Vector3(2.2, 1.6, 4.4), "cam_dist": 9.0, "cam_h": 3.6,
		"stats": [0.9, 0.45, 0.9, 0.9], "sp": "HOLO DECOY",
		"spd": "Turns invisible and dashes forward while two hologram copies of the car speed off the other way. Missiles chase the fakes and your guns hit twice as hard.",
		"bio": "Kai ran the night markets with a car that could be anywhere at once. Light shows, street races, a little smuggling. The Syndicate wants the projectors. Kai wants the Syndicate to stop wanting things.",
		"end": ["NOW YOU SEE IT", "On the night of the final, the Syndicate tower lit up with a hologram of Kai's car the size of a building. By morning, the tower was empty and the deed was in the Haven town hall.", "Nobody is quite sure which car was real that night. Kai likes it that way."]},
}
const DRIVER_KEYS := ["bulwark", "hornet", "volt", "glacier", "cinder", "gale", "rampart", "mirage"]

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
	"homing": {"spd": 55.0, "max": 80.0, "turn": 5.5, "dmg": 20.0, "splash": 10.0, "life": 4.0, "home": true, "size": 1.0, "col": Color("ff3b22")},
	"fire": {"spd": 80.0, "max": 92.0, "turn": 2.6, "dmg": 24.0, "splash": 7.0, "life": 2.5, "home": true, "burn": 3.0, "size": 0.9, "col": Color("ff6a00")},
	"power": {"spd": 40.0, "max": 58.0, "turn": 2.2, "dmg": 60.0, "splash": 20.0, "life": 5.0, "home": true, "size": 1.8, "col": Color("ffd000")},
	"hell": {"spd": 84.0, "max": 98.0, "turn": 0.5, "dmg": 30.0, "splash": 7.0, "life": 2.5, "home": true, "burn": 4.0, "size": 1.0, "col": Color("ff4010")},
	"drone": {"spd": 42.0, "max": 58.0, "turn": 4.5, "dmg": 10.0, "splash": 3.0, "life": 4.5, "home": true, "size": 0.55, "col": Color("b06cff")},
	"ice": {"spd": 68.0, "max": 78.0, "turn": 2.6, "dmg": 8.0, "splash": 0.0, "life": 3.0, "home": true, "freeze": 2.0, "size": 0.8, "col": Color("80e0ff")},
	"bossmis": {"spd": 42.0, "max": 62.0, "turn": 2.2, "dmg": 12.0, "splash": 7.0, "life": 5.0, "home": true, "size": 1.1, "col": Color("ffb030")},
	"shell": {"spd": 95.0, "max": 95.0, "turn": 0.0, "dmg": 24.0, "splash": 9.0, "life": 2.0, "home": false, "size": 1.3, "col": Color("ff7a30")},
}

## Passive perks, drafted between Endless Mayhem waves.
const PERKS := {
	"vampire": {"name": "VAMPIRE BUMPER", "desc": "Rams heal you for 35% of the damage they deal."},
	"scorched": {"name": "SCORCHED TIRES", "desc": "Drifts longer than 1 second leave a trail of fire."},
	"overcharged": {"name": "OVERCHARGED CORE", "desc": "Special holds 1 charge, but for 3 s after you use it your specials and missiles hit 50% harder and wider."},
	"salvage": {"name": "SALVAGE MAGNET", "desc": "Your kills drop armor and a missile pack."},
	"hot_barrels": {"name": "HOT BARRELS", "desc": "2 seconds of gunfire on one car sets it on fire."},
	"nitro": {"name": "NITRO SURGE", "desc": "Turbo refills twice as fast, rams hit 35% harder."},
	"reactive": {"name": "REACTIVE ARMOR", "desc": "A hit over 30 fires a shockwave and a 2 s shield (12 s cooldown)."},
	"grudge": {"name": "GRUDGE MATCH", "desc": "+40% damage to your nemesis; every kill refills turbo."},
}

const COMBOS := [
	{"seq": "IIK", "cost": 35, "name": "FREEZE BLAST", "id": "freeze"},
	{"seq": "JLJ", "cost": 50, "name": "SHIELD", "id": "shield"},
	{"seq": "LLK", "cost": 25, "name": "REAR FIRE", "id": "rear"},
	{"seq": "JJK", "cost": 30, "name": "MINE DROP", "id": "mine"},
	{"seq": "KK", "cost": 15, "name": "JUMP", "id": "jump"},
]

const DIFF := {
	# dmg: damage the player takes from enemies; hp: enemy armour; wcd: enemy weapon cooldown;
	# gang: how many enemies may hunt the player at once
	"easy": {"dmg": 0.25, "aim": 0.14, "hp": 0.7, "boss": 0.7, "react": 1.8, "wcd": 2.4, "gang": 1},
	"normal": {"dmg": 0.38, "aim": 0.1, "hp": 0.8, "boss": 0.85, "react": 1.35, "wcd": 1.7, "gang": 2},
	"hard": {"dmg": 0.65, "aim": 0.05, "hp": 1.0, "boss": 1.05, "react": 0.9, "wcd": 1.0, "gang": 3},
}

# Arena layouts. obstacles in metres; zone types: lava, ice, cold, shock
const LEVELS := {
	"downtown": {"name": "SUNVALE DOWNTOWN", "flavor": "Twelve blocks of glass and concrete, closed off for the day. Rooftop ramps, a highway overpass and a plaza tower that sees everything.", "S": 270.0,
		"theme": {"sky_top": Color("2f6fd0"), "sky_hor": Color("b4daf6"), "ground_hor": Color("6c6c68"), "fog": Color("bcd4ea"), "fog_d": 0.0011, "ambient": Color("d0dcf0"), "sun": Color("fff2dc"), "sun_e": 2.3, "sun_rot": Vector3(-52, 35, 0),
			"ground": "asphalt_dry", "wall": "concrete", "weather": "clear", "exposure": 1.0, "stands": Color("555555"), "clouds": 0.45, "neon": false, "storm": false},
		"city": {"layout": "grid", "puddles": 40, "pitch": [64.0, 80.0], "tower_h": [16.0, 52.0], "park": 0.14, "hall": 0.1, "lot": 0.1, "ground_tex": "asphalt_02", "walk_tex": "concrete_pavement", "grass_tex": "grass_ground", "grass_tint": Color(0.85, 1.15, 0.7), "deck_tex": "metal_plate", "facades": ["concrete_tile_facade", "rectangular_facade_tiles", "brick_wall_02", "beige_wall_001"], "landmark": "tower", "edge": "wall",
			"palette": [Color("c9b79a"), Color("a8563c"), Color("7d8ea3"), Color("ded6c4"), Color("5d6670"), Color("b39470")], "block_ground": Color("a6a39c"), "grass": Color("4f8a34"), "leaf": Color("3f7a2a"),
			"props": ["kiosk", "billboard", "barrel", "kiosk"], "skyline": Color("8fa2b8")}},
	"docks": {"name": "BAYSIDE DOCKS", "flavor": "A working port on a bright morning. Container yards, cranes over the water and warehouses you can drive right through.", "S": 260.0,
		"theme": {"sky_top": Color("3a7ad8"), "sky_hor": Color("c4e2f6"), "ground_hor": Color("4a6070"), "fog": Color("c0d8ec"), "fog_d": 0.0012, "ambient": Color("d4e0ee"), "sun": Color("fff6e4"), "sun_e": 2.2, "sun_rot": Vector3(-46, -40, 0),
			"ground": "asphalt_dry", "wall": "containers", "weather": "clear", "exposure": 1.0, "stands": Color("444444"), "clouds": 0.6, "neon": false, "storm": false},
		"city": {"layout": "harbor", "puddles": 30, "pitch": [66.0, 82.0], "tower_h": [10.0, 26.0], "park": 0.05, "hall": 0.18, "lot": 0.26, "ground_tex": "asphalt_02", "walk_tex": "concrete_pavement", "grass_tex": "grass_ground", "grass_tint": Color(0.85, 1.15, 0.7), "deck_tex": "metal_plate", "facades": ["corrugated_iron", "container_side", "brick_wall_02", "rusty_metal_02"], "landmark": "crane", "edge": "water",
			"palette": [Color("9c3b2a"), Color("2f5d8a"), Color("c7b28c"), Color("6d7f86"), Color("3f7a62")], "block_ground": Color("8e8c86"), "grass": Color("5a8a3a"),
			"props": ["container", "container", "tank", "barrel"], "skyline": Color("7f93a6")}},
	"frostpeak": {"name": "FROSTPEAK RESORT", "flavor": "A ski town under a clear winter sky. Frozen ponds in the parks, chalets with rooftop ramps and a cliff wall all round.", "S": 240.0,
		"theme": {"sky_top": Color("3c80dc"), "sky_hor": Color("d6ecfa"), "ground_hor": Color("c8d4e0"), "fog": Color("dce8f4"), "fog_d": 0.0013, "ambient": Color("dce6f4"), "sun": Color("fff8ec"), "sun_e": 2.0, "sun_rot": Vector3(-38, 60, 0),
			"ground": "snow", "wall": "concrete", "weather": "snow_light", "exposure": 0.92, "stands": Color("555555"), "clouds": 0.5, "neon": false, "storm": false},
		"city": {"layout": "snowfield", "pitch": [60.0, 74.0], "tower_h": [9.0, 24.0], "park": 0.2, "hall": 0.1, "lot": 0.08, "ground_tex": "asphalt_snow", "ground_scale": 0.1, "walk_tex": "snow_02", "grass_tex": "snow_02", "deck_tex": "metal_plate", "facades": ["beige_wall_001", "brick_wall_02", "concrete_tile_facade"], "landmark": "statue", "edge": "cliff", "pond": true,
			"palette": [Color("7a4a2c"), Color("b8b0a4"), Color("8a2f2a"), Color("4e5f6e"), Color("d8d0c0")], "block_ground": Color("c8ccd2"), "grass": Color("dfe6ee"), "leaf": Color("2f5a3a"),
			"props": ["kiosk", "barrel", "tank"], "cliff_color": Color("8a8e96"), "skyline": Color("a8b4c4")}},
	"dustwater": {"name": "DUSTWATER JUNCTION", "flavor": "An oil town at high noon, boxed in by red canyon walls. Tank farms, adobe blocks and a radar dish in the square.", "S": 250.0,
		"theme": {"sky_top": Color("3d78c8"), "sky_hor": Color("e8d8b8"), "ground_hor": Color("a07850"), "fog": Color("e0cca8"), "fog_d": 0.0014, "ambient": Color("e8d8c0"), "sun": Color("fff0d0"), "sun_e": 2.4, "sun_rot": Vector3(-62, 20, 0),
			"ground": "dirt", "wall": "concrete", "weather": "clear", "exposure": 0.95, "stands": Color("555555"), "clouds": 0.25, "neon": false, "storm": false},
		"city": {"layout": "desert", "pitch": [62.0, 80.0], "tower_h": [8.0, 22.0], "park": 0.06, "hall": 0.14, "lot": 0.22, "ground_tex": "sand_01", "ground_scale": 0.08, "walk_tex": "concrete_pavement", "walk_tint": Color(1.0, 0.9, 0.78), "grass_tex": "sand_01", "deck_tex": "metal_plate", "facades": ["red_sandstone_wall", "beige_wall_001"], "landmark": "dish", "edge": "cliff",
			"palette": [Color("c89a6a"), Color("b0704a"), Color("d8c09a"), Color("8a5a3a"), Color("a88a6a")], "block_ground": Color("b89c78"), "grass": Color("8a8a4a"), "leaf": Color("6a7a3a"),
			"props": ["tank", "scrap", "barrel", "tank"], "cliff_color": Color("a0563a"), "skyline": Color("b07a5a")}},
	"neon": {"name": "NEON UNDERCITY", "flavor": "Downtown after dark, lit up like a pinball table. Rain on the asphalt, signs on every tower and a tunnel full of light.", "S": 250.0,
		"theme": {"sky_top": Color("140a34"), "sky_hor": Color("5a2a80"), "ground_hor": Color("10081c"), "fog": Color("2a1a4a"), "fog_d": 0.0022, "ambient": Color("c4b4f4"), "sun": Color("c8b8ff"), "sun_e": 1.5, "sun_rot": Vector3(-50, 20, 0),
			"ground": "asphalt", "wall": "facade", "weather": "rain", "exposure": 1.5, "stands": Color("1a1424"), "clouds": 0.7, "neon": true, "storm": false},
		"city": {"layout": "elevated", "puddles": 70, "pitch": [62.0, 78.0], "tower_h": [18.0, 56.0], "park": 0.08, "hall": 0.12, "lot": 0.1, "ground_tex": "asphalt_02", "ground_tint": Color(0.55, 0.55, 0.62), "walk_tex": "concrete_pavement", "walk_tint": Color(0.6, 0.6, 0.7), "grass_tex": "grass_ground", "grass_tint": Color(0.85, 1.15, 0.7), "deck_tex": "metal_plate", "facades": ["concrete_tile_facade", "rectangular_facade_tiles"], "landmark": "none", "edge": "wall", "night": true,
			"palette": [Color("3a3450"), Color("2c3a4c"), Color("4a3040"), Color("30303a")], "block_ground": Color("4a4858"), "grass": Color("2a5a3a"),
			"props": ["kiosk", "billboard", "barrel"], "skyline": Color("241c38")}},
	"ironworks": {"name": "IRONWORKS DISTRICT", "flavor": "The mill quarter at golden hour. Scaffolds, gas tanks, brick halls and a crane over the square.", "S": 250.0,
		"theme": {"sky_top": Color("3a5a9a"), "sky_hor": Color("f0b878"), "ground_hor": Color("6a5040"), "fog": Color("e0b088"), "fog_d": 0.0016, "ambient": Color("e0c8b0"), "sun": Color("ffd8a0"), "sun_e": 2.1, "sun_rot": Vector3(-24, -130, 0),
			"ground": "asphalt_dry", "wall": "steel", "weather": "clear", "exposure": 0.95, "stands": Color("444444"), "clouds": 0.6, "neon": false, "storm": false},
		"city": {"layout": "factory", "puddles": 30, "pitch": [64.0, 80.0], "tower_h": [12.0, 34.0], "park": 0.06, "hall": 0.18, "lot": 0.2, "ground_tex": "asphalt_02", "walk_tex": "concrete_pavement", "grass_tex": "grass_ground", "grass_tint": Color(0.85, 1.15, 0.7), "deck_tex": "metal_plate", "facades": ["brick_wall_02", "corrugated_iron", "rusty_metal_02"], "landmark": "crane", "edge": "wall",
			"palette": [Color("8a3e2a"), Color("6a6a6e"), Color("a0603a"), Color("4a4a50"), Color("b08860")], "block_ground": Color("8a8078"), "grass": Color("5a7a3a"),
			"props": ["scaffold", "tank", "barrel", "scrap"], "skyline": Color("8a7068")}},
	"furnace": {"name": "SMELTER SQUARE", "flavor": "Four blocks around the old smelter, with the Syndicate's tank parked in the middle. Bring missiles.", "S": 170.0, "boss": true,
		"theme": {"sky_top": Color("4a5a90"), "sky_hor": Color("f0a060"), "ground_hor": Color("6a4030"), "fog": Color("d89870"), "fog_d": 0.0018, "ambient": Color("e0c0a0"), "sun": Color("ffc890"), "sun_e": 2.0, "sun_rot": Vector3(-30, 120, 0),
			"ground": "asphalt_dry", "wall": "steel", "weather": "embers", "exposure": 0.95, "stands": Color("444444"), "clouds": 0.7, "neon": false, "storm": false},
		"city": {"layout": "river", "pitch": [74.0, 86.0], "tower_h": [10.0, 22.0], "park": 0.0, "hall": 0.0, "lot": 0.3, "ground_tex": "asphalt_02", "walk_tex": "concrete_pavement", "deck_tex": "metal_plate", "facades": ["brick_wall_02", "rusty_metal_02"], "landmark": "statue", "edge": "wall",
			"palette": [Color("8a3e2a"), Color("6a6a6e"), Color("a0603a")], "block_ground": Color("8a8078"),
			"props": ["tank", "scrap", "barrel"], "skyline": Color("8a6a5a")}},
	"throne": {"name": "THE CROWN", "flavor": "The Syndicate's own square on the hill, under a storm that never quite breaks. The Warden has never lost here.", "S": 180.0, "boss": true,
		"theme": {"sky_top": Color("2a2a50"), "sky_hor": Color("8a7aa8"), "ground_hor": Color("2a2438"), "fog": Color("6a5a80"), "fog_d": 0.0018, "ambient": Color("c8b8e0"), "sun": Color("e8d8ff"), "sun_e": 1.7, "sun_rot": Vector3(-42, 60, 0),
			"ground": "marble", "wall": "dark", "weather": "rain", "exposure": 1.15, "stands": Color("1c1424"), "clouds": 1.0, "neon": false, "storm": true},
		"city": {"layout": "pyramid", "pitch": [74.0, 86.0], "tower_h": [14.0, 30.0], "park": 0.0, "hall": 0.0, "lot": 0.2, "ground_tex": "marble_01", "ground_tint": Color(0.7, 0.68, 0.75), "walk_tex": "marble_01", "deck_tex": "metal_plate", "facades": ["concrete_tile_facade", "rectangular_facade_tiles"], "landmark": "fountain", "edge": "wall",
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
