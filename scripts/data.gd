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
	"ice": {"spd": 70.0, "max": 70.0, "turn": 0.6, "dmg": 6.0, "splash": 0.0, "life": 2.2, "home": true, "freeze": 2.6, "size": 0.8, "col": Color("80e0ff")},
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
	"scrapyard": {"name": "SCRAPYARD COLISEUM", "flavor": "Where the Scrap Crown has opened for eleven straight winters. Lava pits, glowing barrels, no rules.", "S": 110.0,
		"theme": {"sky_top": Color("2a1608"), "sky_hor": Color("8a4418"), "ground_hor": Color("0b0806"), "fog": Color("3a2414"), "fog_d": 0.0045, "ambient": Color("9a8676"), "sun": Color("ffc796"), "sun_e": 1.6, "sun_rot": Vector3(-28, 35, 0),
			"ground": "dirt", "wall": "concrete", "weather": "embers", "exposure": 1.0, "stands": Color("5a2e16"), "clouds": 0.6, "neon": false, "storm": false},
		"plateaus": [{"x": 0, "z": 0, "hw": 11, "hd": 11, "m": 14, "h": 5.5}],
		"kickers": [{"x": -72, "z": -26, "a": 0.0}, {"x": 72, "z": 26, "a": PI}, {"x": -26, "z": 72, "a": PI / 2}, {"x": 26, "z": -72, "a": -PI / 2}],
		"pillars": [[17.6, 42.5, 3.2], [42.5, 17.6, 3.2], [42.5, -17.6, 3.2], [17.6, -42.5, 3.2], [-17.6, -42.5, 3.2], [-42.5, -17.6, 3.2], [-42.5, 17.6, 3.2], [-17.6, 42.5, 3.2], [60, 60, 4], [-60, -60, 4]],
		"zones": [{"t": "lava", "x": 82, "z": -82, "r": 10}, {"t": "lava", "x": -82, "z": 82, "r": 10}],
		"barrels": [[32, 4], [-32, -4], [4, -34], [-4, 34], [68, -94], [94, -68], [-68, 94], [-94, 68], [56, -22], [-56, 22]],
		"pads": [[0, 0, "power"], [0, -56, "health"], [0, 56, "health"], [56, 0, "napalm"], [-56, 0, "mines"], [-88, -88, "turbo"], [88, 88, "turbo"], [40, 78, "homing"], [-40, -78, "homing"], [78, -40, "fire"], [-78, 40, "ricochet"]],
		"dest": [{"t": "scrap", "x": 96, "z": -12}, {"t": "scrap", "x": -96, "z": 12}, {"t": "scrap", "x": -14, "z": -97}, {"t": "scrap", "x": 14, "z": 97}, {"t": "tank", "x": 30, "z": -62}, {"t": "tank", "x": -30, "z": 62}],
		"lights": [[82, 4, -82, Color("ff5a14"), 8.0, 40], [-82, 4, 82, Color("ff5a14"), 8.0, 40], [0, 12, 0, Color("ff3010"), 6.0, 40]]},
	"harbor": {"name": "FROSTLINE HARBOR", "flavor": "A frozen shipping port. Ice in the channel, black water under it, and container stacks waiting to fall.", "S": 115.0,
		"theme": {"sky_top": Color("0a1830"), "sky_hor": Color("4a6888"), "ground_hor": Color("05080c"), "fog": Color("2a3c50"), "fog_d": 0.0048, "ambient": Color("a8c0e0"), "sun": Color("c8dcff"), "sun_e": 1.5, "sun_rot": Vector3(-24, -50, 0),
			"ground": "snow", "wall": "containers", "weather": "snow", "exposure": 1.05, "stands": Color("2a3440"), "clouds": 0.8, "neon": false, "storm": false},
		"plateaus": [{"x": -46, "z": 0, "hw": 13, "hd": 42, "m": 12, "h": 4}, {"x": 46, "z": 0, "hw": 13, "hd": 42, "m": 12, "h": 4}],
		"kickers": [{"x": 0, "z": -82, "a": 0.0}, {"x": 0, "z": 82, "a": PI}],
		"pillars": [[-22, -64, 1.4], [22, 64, 1.4], [-22, 64, 1.4], [22, -64, 1.4], [96, 96, 2.5], [-96, -96, 2.5]],
		"zones": [{"t": "ice", "x": 0, "z": 0, "hw": 12, "hd": 100}, {"t": "cold", "x": 0, "z": -34, "r": 7}, {"t": "cold", "x": 0, "z": 34, "r": 7}],
		"barrels": [[-46, -46], [46, 46], [-92, 40], [92, -40], [60, -95], [-60, 95]],
		"pads": [[-46, 0, "homing"], [46, 0, "power"], [-46, -34, "health"], [46, 34, "health"], [-95, -90, "turbo"], [95, 90, "turbo"], [0, 0, "fire"], [-90, 30, "napalm"], [90, -30, "mines"], [62, 88, "ricochet"], [-62, -88, "homing"]],
		"dest": [{"t": "container", "x": -46, "z": 22}, {"t": "container", "x": 46, "z": -22}, {"t": "container", "x": -88, "z": -62}, {"t": "container", "x": 88, "z": 62}, {"t": "container", "x": -30, "z": 100, "rot": 1}, {"t": "container", "x": 30, "z": -100, "rot": 1}, {"t": "tank", "x": -100, "z": 0}, {"t": "tank", "x": 100, "z": 0}],
		"lights": [[-22, 9, -64, Color("ffd0a0"), 6.0, 35], [22, 9, 64, Color("ffd0a0"), 6.0, 35], [0, 8, 0, Color("60b0ff"), 5.0, 40]]},
	"furnace": {"name": "THE FURNACE", "flavor": "A smelting pit the Syndicate keeps for special guests. Something big is waiting inside.", "S": 92.0, "boss": true,
		"theme": {"sky_top": Color("3a0a02"), "sky_hor": Color("a03008"), "ground_hor": Color("100402"), "fog": Color("4a1206"), "fog_d": 0.0042, "ambient": Color("a06040"), "sun": Color("ff9a60"), "sun_e": 1.3, "sun_rot": Vector3(-35, 120, 0),
			"ground": "scorch", "wall": "steel", "weather": "embers", "exposure": 1.0, "stands": Color("3a1208"), "clouds": 0.9, "neon": false, "storm": false},
		"plateaus": [{"x": 0, "z": 0, "hw": 9, "hd": 9, "m": 12, "h": 4}],
		"kickers": [{"x": -60, "z": -14, "a": 0.0}, {"x": 60, "z": 14, "a": PI}],
		"pillars": [[32, 0, 3.6], [-32, 0, 3.6], [0, 32, 3.6], [0, -32, 3.6]],
		"zones": [{"t": "lava", "x": 52, "z": 52, "r": 10}, {"t": "lava", "x": -52, "z": -52, "r": 10}, {"t": "lava", "x": 52, "z": -52, "r": 9}, {"t": "lava", "x": -52, "z": 52, "r": 9}],
		"barrels": [[20, -46], [-20, 46], [46, 20], [-46, -20], [75, 0], [-75, 0]],
		"pads": [[0, 0, "power"], [0, -70, "health"], [0, 70, "health"], [70, -70, "homing"], [-70, 70, "turbo"], [70, 70, "napalm"], [-70, -70, "homing"]],
		"dest": [{"t": "tank", "x": 20, "z": 20}, {"t": "tank", "x": -20, "z": -20}, {"t": "scrap", "x": -82, "z": 30}, {"t": "scrap", "x": 82, "z": -30}],
		"lights": [[52, 4, 52, Color("ff5a14"), 8.0, 38], [-52, 4, -52, Color("ff5a14"), 8.0, 38], [52, 4, -52, Color("ff5a14"), 7.0, 35], [-52, 4, 52, Color("ff5a14"), 7.0, 35]]},
	"neon": {"name": "NEON UNDERCITY", "flavor": "Six blocks of downtown the Syndicate closed for the night. Live rails, glass kiosks and billboards that do not stay up for long.", "S": 115.0,
		"theme": {"sky_top": Color("0a0420"), "sky_hor": Color("3a1250"), "ground_hor": Color("030208"), "fog": Color("1e1036"), "fog_d": 0.0045, "ambient": Color("b8a0f0"), "sun": Color("b0a0ff"), "sun_e": 1.2, "sun_rot": Vector3(-45, 20, 0),
			"ground": "asphalt", "wall": "facade", "weather": "rain", "exposure": 1.3, "stands": Color("1a1424"), "clouds": 0.7, "neon": true, "storm": false},
		"plateaus": [{"x": 0, "z": -56, "hw": 62, "hd": 8, "m": 14, "h": 5}, {"x": 0, "z": 56, "hw": 62, "hd": 8, "m": 14, "h": 5}],
		"kickers": [{"x": -40, "z": 0, "a": PI / 2}, {"x": 40, "z": 0, "a": -PI / 2}],
		"pillars": [[0, 0, 6], [-95, -95, 2], [95, 95, 2], [95, -95, 2], [-95, 95, 2]],
		"zones": [{"t": "shock", "x": -74, "z": 0, "hw": 3.5, "hd": 30}, {"t": "shock", "x": 74, "z": 0, "hw": 3.5, "hd": 30}],
		"barrels": [[-20, -20], [20, 20], [-90, -60], [90, 60]],
		"pads": [[0, -56, "power"], [0, 56, "homing"], [-60, -25, "health"], [60, 25, "health"], [-100, 0, "turbo"], [100, 0, "turbo"], [25, -25, "fire"], [-25, 25, "napalm"], [-55, 90, "mines"], [55, -90, "ricochet"], [0, -95, "homing"]],
		"dest": [{"t": "kiosk", "x": -30, "z": -30}, {"t": "kiosk", "x": 30, "z": 30}, {"t": "kiosk", "x": -30, "z": 30}, {"t": "kiosk", "x": 30, "z": -30}, {"t": "kiosk", "x": -95, "z": -30}, {"t": "kiosk", "x": 95, "z": 30}, {"t": "billboard", "x": -58, "z": -90}, {"t": "billboard", "x": 58, "z": 90}, {"t": "billboard", "x": 90, "z": -60}, {"t": "billboard", "x": -90, "z": 60}],
		"lights": [[-74, 6, 0, Color("00e5ff"), 8.0, 40], [74, 6, 0, Color("00e5ff"), 8.0, 40], [0, 10, 0, Color("ff2bd6"), 8.0, 45], [-60, 8, -90, Color("ff2bd6"), 6.0, 35], [60, 8, 90, Color("ffb000"), 6.0, 35]]},
	"foundry": {"name": "SKY FOUNDRY", "flavor": "A steel mill hanging off the old dam. Molten channels, swinging wrecking balls and scaffolds that come down with the right push.", "S": 110.0,
		"theme": {"sky_top": Color("2a1808"), "sky_hor": Color("9a5a1a"), "ground_hor": Color("0a0604"), "fog": Color("3a2410"), "fog_d": 0.005, "ambient": Color("b09070"), "sun": Color("ffb070"), "sun_e": 1.2, "sun_rot": Vector3(-32, -140, 0),
			"ground": "steel", "wall": "steel", "weather": "embers", "exposure": 0.85, "stands": Color("2e2620"), "clouds": 0.7, "neon": false, "storm": false},
		"plateaus": [{"x": -55, "z": 32, "hw": 6, "hd": 6, "m": 8, "h": 3.2}, {"x": 0, "z": 32, "hw": 6, "hd": 6, "m": 8, "h": 3.2}, {"x": 55, "z": 32, "hw": 6, "hd": 6, "m": 8, "h": 3.2}, {"x": -55, "z": -32, "hw": 6, "hd": 6, "m": 8, "h": 3.2}, {"x": 0, "z": -32, "hw": 6, "hd": 6, "m": 8, "h": 3.2}, {"x": 55, "z": -32, "hw": 6, "hd": 6, "m": 8, "h": 3.2}],
		"kickers": [{"x": -90, "z": -50, "a": 0.0}, {"x": 90, "z": 50, "a": PI}],
		"pillars": [[-85, 0, 4], [85, 0, 4], [0, -85, 4], [0, 85, 4]],
		"zones": [{"t": "lava", "x": -27.5, "z": 32, "hw": 21, "hd": 3.5}, {"t": "lava", "x": 27.5, "z": 32, "hw": 21, "hd": 3.5}, {"t": "lava", "x": -27.5, "z": -32, "hw": 21, "hd": 3.5}, {"t": "lava", "x": 27.5, "z": -32, "hw": 21, "hd": 3.5}, {"t": "lava", "x": -86, "z": 32, "hw": 20, "hd": 3.5}, {"t": "lava", "x": 86, "z": 32, "hw": 20, "hd": 3.5}, {"t": "lava", "x": -86, "z": -32, "hw": 20, "hd": 3.5}, {"t": "lava", "x": 86, "z": -32, "hw": 20, "hd": 3.5}],
		"balls": [{"x": 0, "z": 0, "ax": "x", "amp": 26, "w": 0.9, "ph": 0.0}, {"x": -55, "z": -70, "ax": "z", "amp": 16, "w": 1.1, "ph": 1.0}, {"x": 55, "z": 70, "ax": "z", "amp": 16, "w": 1.1, "ph": 2.5}],
		"barrels": [[-30, 0], [30, 0], [-70, -75], [70, 75], [-100, -100], [100, 100]],
		"pads": [[0, 0, "power"], [0, -70, "health"], [0, 70, "health"], [-60, 0, "homing"], [60, 0, "fire"], [-95, 95, "turbo"], [95, -95, "turbo"], [-30, -80, "napalm"], [30, 80, "mines"], [-80, -50, "ricochet"], [80, 50, "homing"]],
		"dest": [{"t": "scaffold", "x": -28, "z": -15}, {"t": "scaffold", "x": 28, "z": 15}, {"t": "scaffold", "x": -80, "z": -90}, {"t": "scaffold", "x": 80, "z": 90}, {"t": "tank", "x": -45, "z": 85}, {"t": "tank", "x": 45, "z": -85}],
		"lights": [[0, 4, 32, Color("ff6a10"), 8.0, 45], [0, 4, -32, Color("ff6a10"), 8.0, 45], [-80, 4, 32, Color("ff6a10"), 6.0, 35], [80, 4, -32, Color("ff6a10"), 6.0, 35]]},
	"throne": {"name": "THE CROWN", "flavor": "The Syndicate's own ring, under a storm that never ends. The Warden has never lost here.", "S": 95.0, "boss": true,
		"theme": {"sky_top": Color("100820"), "sky_hor": Color("4a2450"), "ground_hor": Color("040208"), "fog": Color("24163a"), "fog_d": 0.005, "ambient": Color("9a80b0"), "sun": Color("d8c0ff"), "sun_e": 1.0, "sun_rot": Vector3(-40, 60, 0),
			"ground": "marble", "wall": "dark", "weather": "rain", "exposure": 1.05, "stands": Color("1c1424"), "clouds": 1.0, "neon": false, "storm": true},
		"plateaus": [{"x": 0, "z": 0, "hw": 9, "hd": 9, "m": 10, "h": 3}],
		"kickers": [{"x": -50, "z": -62, "a": PI / 2}, {"x": 50, "z": 62, "a": -PI / 2}],
		"pillars": [[0, 55, 3], [38.9, 38.9, 3], [55, 0, 3], [38.9, -38.9, 3], [0, -55, 3], [-38.9, -38.9, 3], [-55, 0, 3], [-38.9, 38.9, 3]],
		"zones": [{"t": "shock", "x": 0, "z": -30, "r": 6}, {"t": "shock", "x": 0, "z": 30, "r": 6}, {"t": "lava", "x": -75, "z": -75, "r": 8}, {"t": "lava", "x": 75, "z": 75, "r": 8}],
		"barrels": [[30, -55], [-30, 55], [55, 30], [-55, -30], [80, -30], [-80, 30]],
		"pads": [[0, 0, "power"], [40, 0, "health"], [-40, 0, "health"], [0, -75, "homing"], [0, 75, "homing"], [75, -75, "turbo"], [-75, 75, "turbo"], [60, -30, "fire"], [-60, 30, "napalm"]],
		"dest": [{"t": "tank", "x": 35, "z": -35}, {"t": "tank", "x": -35, "z": 35}, {"t": "tank", "x": 35, "z": 35}, {"t": "tank", "x": -35, "z": -35}],
		"lights": [[0, 10, 0, Color("ffb030"), 8.0, 45], [-75, 4, -75, Color("ff5a14"), 6.0, 30], [75, 4, 75, Color("ff5a14"), 6.0, 30]]},
}
const ARENA_ORDER := ["scrapyard", "harbor", "neon", "foundry", "furnace", "throne"]
const TOURNAMENT := [
	{"level": "scrapyard", "foes": 5},
	{"level": "harbor", "foes": 6},
	{"level": "furnace", "boss": "dreadnought", "foes": 0},
	{"level": "neon", "foes": 6},
	{"level": "foundry", "foes": 7},
	{"level": "throne", "boss": "warden", "foes": 0},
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
