extends Node
## Online play. One player hosts, the others join by address. Every player drives their own
## car on their own machine and sends its position 20 times a second; the other cars are
## "puppets" that follow those updates. Damage is decided on the shooter's machine and sent
## to the victim's machine, which applies it, so each car's armor has a single owner.

signal lobby_changed
signal match_start(level: String, roster: Dictionary, spawns: Dictionary)
signal failed(msg: String)
signal match_over(scores: Dictionary)

const PORT := 7777
const MAX_PLAYERS := 8
var time_limit := 300.0
var kill_limit := 10

var online := false
var is_host := false
var players := {}           # peer id -> {"name": String, "car": String}
var level := "downtown"
var my_name := "Player"
var my_car := "hornet"
var in_match := false
var cars := {}              # peer id -> Car, during a match
var scores := {}            # peer id -> {"kills": int, "deaths": int}
var applying := false       # true while applying damage another machine sent us
var _send_t := 0
var auto_start := 0         # test hook: host starts once this many players are in

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _reset(); failed.emit("Could not reach the host. Check the address, and that the host's firewall allows Metal Mayhem."))
	multiplayer.server_disconnected.connect(func(): var was := in_match; _reset(); failed.emit("The host left the game." if was else "Lost the connection to the host."))

func me() -> int:
	return multiplayer.get_unique_id() if online else 1

func host() -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_PLAYERS)
	if err != OK:
		return "Could not open port %d. Is another copy of the game already hosting?" % PORT
	multiplayer.multiplayer_peer = peer
	online = true
	is_host = true
	players = {1: {"name": my_name, "car": my_car}}
	lobby_changed.emit()
	return ""

func join(address: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address.strip_edges(), PORT)
	if err != OK:
		return "That address doesn't look right."
	multiplayer.multiplayer_peer = peer
	online = true
	is_host = false
	players = {}
	return ""

func leave() -> void:
	_reset()

func _reset() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	online = false
	is_host = false
	in_match = false
	players = {}
	cars = {}
	scores = {}

## The addresses friends can type to reach this machine.
func local_addresses() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out

# ---------------------------------------------------------------- lobby

func _on_connected() -> void:
	_hello.rpc_id(1, my_name, my_car)

func _on_peer_connected(_id: int) -> void:
	pass

func _on_peer_disconnected(id: int) -> void:
	players.erase(id)
	if cars.has(id):
		var M = MatchScene.current
		if M:
			M.net_remove(cars[id], id)
		cars.erase(id)
	if is_host:
		_lobby.rpc(players, level)
	lobby_changed.emit()

@rpc("any_peer", "reliable")
func _hello(pname: String, car: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if in_match:
		# late arrivals wait for the next round
		pass
	players[id] = {"name": pname.substr(0, 16), "car": car}
	_lobby.rpc(players, level)
	lobby_changed.emit()
	if auto_start > 0 and players.size() >= auto_start:
		get_tree().create_timer(1.0).timeout.connect(start_match)

@rpc("authority", "reliable")
func _lobby(p: Dictionary, lvl: String) -> void:
	players = p
	level = lvl
	lobby_changed.emit()

func set_level(lvl: String) -> void:
	level = lvl
	if is_host:
		_lobby.rpc(players, level)
	lobby_changed.emit()

func set_car(car: String) -> void:
	my_car = car
	if not online:
		return
	if is_host:
		players[1].car = car
		_lobby.rpc(players, level)
		lobby_changed.emit()
	else:
		_hello.rpc_id(1, my_name, my_car)

func start_match() -> void:
	if not is_host or in_match:
		return
	var ids := players.keys()
	ids.sort()
	var spawns := {}
	for i in ids.size():
		spawns[ids[i]] = i
	_start.rpc(level, players, spawns, time_limit, kill_limit)
	_start(level, players, spawns, time_limit, kill_limit)

@rpc("authority", "reliable")
func _start(lvl: String, roster: Dictionary, spawns: Dictionary, tl: float, kl: int) -> void:
	level = lvl
	time_limit = tl
	kill_limit = kl
	in_match = true
	cars = {}
	scores = {}
	for id in roster:
		scores[id] = {"kills": 0, "deaths": 0}
	match_start.emit(lvl, roster, spawns)

# ---------------------------------------------------------------- in the match

## Called every physics frame by the match: sends our car's state about 20 times a second.
func tick(car: Car) -> void:
	_send_t += 1
	if _send_t < 3 or car == null:
		return
	_send_t = 0
	var bits := (1 if car.inp.fire else 0) | (2 if car.boosting else 0) | (4 if car.dead else 0)
	_st.rpc(car.global_position, car.global_basis.get_rotation_quaternion(), car.linear_velocity, car.hp, bits, car.sel, car.frozen, car.shield, car.cloak)

@rpc("any_peer", "unreliable_ordered")
func _st(pos: Vector3, rot: Quaternion, vel: Vector3, hp: float, bits: int, sel: String, frozen: float, shield: float, cloak: float) -> void:
	var c: Car = cars.get(multiplayer.get_remote_sender_id())
	if c == null or not is_instance_valid(c) or not c.puppet:
		return
	c.net_snapshot(pos, rot, vel, hp, bits, sel, frozen, shield, cloak)

func send_damage(victim: Car, amount: float, kind: String) -> void:
	if victim.net_id > 0:
		_dmg.rpc_id(victim.net_id, amount, kind)

@rpc("any_peer", "reliable")
func _dmg(amount: float, kind: String) -> void:
	var M = MatchScene.current
	if M == null or M.player == null:
		return
	var src = cars.get(multiplayer.get_remote_sender_id())
	applying = true
	M.player.take_damage(amount, src, kind)
	applying = false

func send_freeze(victim: Car, t: float) -> void:
	if victim.net_id > 0:
		_frz.rpc_id(victim.net_id, t)

@rpc("any_peer", "reliable")
func _frz(t: float) -> void:
	var M = MatchScene.current
	if M and M.player:
		M.player.freeze(t)

## We fired a weapon or used a special: everyone else plays it on our puppet.
func send_use(w: String) -> void:
	_use.rpc(w)

@rpc("any_peer", "reliable")
func _use(w: String) -> void:
	var c: Car = cars.get(multiplayer.get_remote_sender_id())
	var M = MatchScene.current
	if c and is_instance_valid(c) and not c.dead and M:
		M.net_use(c, w)

func send_combo(id: String) -> void:
	_cmb.rpc(id)

@rpc("any_peer", "reliable")
func _cmb(id: String) -> void:
	var c: Car = cars.get(multiplayer.get_remote_sender_id())
	var M = MatchScene.current
	if c and is_instance_valid(c) and not c.dead and M:
		M.combo(c, id, false)

## Our car was wrecked: tell everyone, with who did it (0 = the arena).
func send_died(killer_id: int) -> void:
	_count_kill(me(), killer_id)
	_died.rpc(killer_id)

@rpc("any_peer", "reliable")
func _died(killer_id: int) -> void:
	var vid := multiplayer.get_remote_sender_id()
	_count_kill(vid, killer_id)
	var M = MatchScene.current
	var c: Car = cars.get(vid)
	if M and c and is_instance_valid(c) and not c.dead:
		var k = M.player if killer_id == me() else cars.get(killer_id)
		M.net_kill(c, k)

func _count_kill(victim: int, killer: int) -> void:
	if scores.has(victim):
		scores[victim].deaths += 1
	if killer != victim and scores.has(killer):
		scores[killer].kills += 1
	if is_host and scores.has(killer) and scores[killer].kills >= kill_limit:
		end_match()

func send_respawn(key: String, pos: Vector3, head: float) -> void:
	_resp.rpc(key, pos, head)

@rpc("any_peer", "reliable")
func _resp(key: String, pos: Vector3, head: float) -> void:
	var M = MatchScene.current
	if M:
		M.net_respawn(multiplayer.get_remote_sender_id(), key, pos, head)

func send_pad(i: int) -> void:
	_pad.rpc(i)

@rpc("any_peer", "reliable")
func _pad(i: int) -> void:
	var M = MatchScene.current
	if M:
		M.net_pad_taken(i)

func end_match() -> void:
	if not is_host or not in_match:
		return
	_over.rpc(scores)
	_over(scores)

@rpc("authority", "reliable")
func _over(s: Dictionary) -> void:
	if not in_match:
		return
	in_match = false
	scores = s
	cars = {}
	match_over.emit(s)

## Players sorted best first: [[id, name, kills, deaths], ...]
func ranking() -> Array:
	var out := []
	for id in scores:
		var nm: String = players[id].name if players.has(id) else "(left)"
		out.append([id, nm, int(scores[id].kills), int(scores[id].deaths)])
	out.sort_custom(func(a, b): return a[2] > b[2] or (a[2] == b[2] and a[3] < b[3]))
	return out
