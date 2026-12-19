extends Node
## Playing together on the same network: finding games, the lobby, and keeping every PC's town the same.
## The host decides everything that matters (who walks where, who gets hurt, what breaks); the others
## show it, each with their own gore settings. Shots are aimed on the shooter's own PC.

signal lobby_changed                  # somebody came, left or changed their looks or the rules
signal refused(why: String)           # could not join
signal begin                          # load the town
signal go                             # everybody has loaded it
signal ended(message: String)
signal said(who: String, text: String)

const VERSION := 9
const PORT := 47624
const FIND_PORT := 47625
const ASK := "town-square?"
const MAX_PLAYERS := 4
const RATE := 20.0                    # snapshots per second
const HALF := 2000                    # numbers from here on are legs without a body
const SPAN := 400.0                   # places are sent as 1/400 m
const BASE_ANIMS := ["idle", "walk", "run", "talk", "wave", "cower", "moves/lie", "moves/hands_up"]
const DEATHS := ["respawn", "revive", "watch"]
## What the host may have everybody do to a person (see Npc._show).
const SHOWN := ["_say", "_shout", "_quiet_now", "_limp", "_dead", "_torn", "_rise", "_anew", "_patched", "_snap", "_ooze", "_hold_at", "_catch_fire", "_fire_out", "_hide_away", "_scrub", "_take_mop", "_speak", "_remember", "_draw", "_aims", "_fires"]

var me := 1                           # my number; the host is 1
var connected := false                # in a lobby or a game
var is_host := false
var playing := false                  # the town of this game is there
## Only while playing:
var online: bool:
	get: return playing
var hosting: bool:
	get: return playing and is_host
var joined: bool:
	get: return playing and not is_host

var anims: Array = []                 # every movement has a number
var players := {}                     # number -> {name, head, clothes, seat}
var rules := {"map": "town", "people": 25, "weapons": range(16).map(func(_i: int) -> bool: return true), "friendly_fire": true, "police": true, "death": "respawn"}
var stats := {}                       # number -> {kills, headshots, limbs}
var cast: Array = []                  # [model, name] of every townsperson
var games := {}                       # what find_games() has found: key -> details
var last_piece := 0
var game: Node3D

var tunnel: Tunnel                    # hosting for the internet: its join code
var _closing := false
var _password := ""
var _nonces := {}
var _knocking := {}                   # connecting: number -> seconds left
var _me_before := {}
var _loaded := {}
var _finder: PacketPeerUDP
var _answerer: PacketPeerUDP
var _ask_again := 0.0
var _game_id := 0
var _offset := -INF                   # host's clock minus mine
var _since := 0.0
var _since_move := 0.0
var _pieces := {}                     # number -> RigidBody3D
var _piece_goals := {}
var _halves := {}                     # number -> Half
var _resting := {}                    # ids of bodies that lie still: already told
var _all_dead := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	anims = BASE_ANIMS + Person.moves().keys().map(func(n: String) -> String: return "moves/" + n)
	var api := multiplayer as SceneMultiplayer
	api.server_relay = false
	api.auth_callback = _on_auth
	api.auth_timeout = 10.0
	api.peer_authenticating.connect(_on_knock)
	api.peer_authentication_failed.connect(func(id: int) -> void:
		_nonces.erase(id)
		if not is_host and not connected:
			_fail("The game did not answer."))
	api.peer_connected.connect(_on_peer)
	api.peer_disconnected.connect(_on_gone)
	api.connection_failed.connect(func() -> void: _fail("Could not reach that game."))
	api.server_disconnected.connect(func() -> void:
		if connected:
			var was := playing
			leave()
			ended.emit("The host left the game." if was else "The host closed the lobby."))


static func blank_stats() -> Dictionary:
	return {"kills": 0, "headshots": 0, "limbs": 0}


# -- hosting, finding and joining ------------------------------------------------------------------------

## `internet`: over web sockets, the only thing a Cloudflare tunnel carries; those on the same network join that way too.
func host(looks: Dictionary, password: String, internet := false) -> bool:
	leave()
	var peer: MultiplayerPeer
	if internet:
		peer = _web_peer()
		if peer.create_server(PORT) != OK:
			return false
		tunnel = Tunnel.new()
		tunnel.port = PORT
		tunnel.changed.connect(func() -> void: lobby_changed.emit())
		add_child(tunnel)
	else:
		peer = ENetMultiplayerPeer.new()
		if peer.create_server(PORT, MAX_PLAYERS - 1 + 2) != OK:       # two more, to be told that it is full
			return false
	multiplayer.multiplayer_peer = peer
	multiplayer.refuse_new_connections = false
	_password = password
	_game_id = randi()
	me = 1
	is_host = true
	connected = true
	players = {1: _clean(looks)}
	players[1].seat = 0
	_answerer = PacketPeerUDP.new()
	if _answerer.bind(FIND_PORT) != OK:
		_answerer = null
	lobby_changed.emit()
	return true


func join(address: String, looks: Dictionary, password: String) -> void:
	leave()
	var link := web_link(address)
	if link != "":
		var web := _web_peer()
		if web.create_client(link) != OK:
			_fail("That is not a join code.")
			return
		_password = password
		_me_before = _clean(looks)
		multiplayer.multiplayer_peer = web
		return
	var to := where(address)
	var ip: String = to[0] if to[0].is_valid_ip_address() else IP.resolve_hostname(to[0], IP.TYPE_IPV4) if to[0] != "" else ""
	var peer := ENetMultiplayerPeer.new()
	if ip == "" or peer.create_client(ip, to[1]) != OK:
		_fail("That is not an address.")
		return
	_password = password
	_me_before = _clean(looks)
	multiplayer.multiplayer_peer = peer


static func _web_peer() -> WebSocketMultiplayerPeer:
	var peer := WebSocketMultiplayerPeer.new()
	peer.inbound_buffer_size = 1 << 20            # the start of a game is one big message
	peer.outbound_buffer_size = 1 << 20
	peer.handshake_timeout = 10.0
	return peer


## The web socket behind a join code ("some-words-like-these"), its whole link, or ws://; "" when it is none of them.
static func web_link(address: String) -> String:
	var text := address.strip_edges().to_lower().trim_suffix("/")
	if text.begins_with("ws://"):
		return text
	text = text.trim_prefix("https://").trim_prefix("wss://").trim_suffix(".trycloudflare.com")
	return "wss://%s.trycloudflare.com" % text if RegEx.create_from_string("^[a-z0-9]+(-[a-z0-9]+)+$").search(text) else ""


## "192.168.1.5", or "name.ply.gg:12345" as playit.gg and the like give: [host, port]. ["", 0] when it is neither.
static func where(address: String) -> Array:
	var text := address.strip_edges()
	if "://" in text:
		text = text.get_slice("://", 1)
	text = text.trim_suffix("/")
	if text.count(":") != 1:                # no port, or an IPv6 address
		return [text, PORT]
	var port := text.get_slice(":", 1)
	if not port.is_valid_int() or int(port) < 1 or int(port) > 65535:
		return ["", 0]
	return [text.get_slice(":", 0), int(port)]


## Out of the lobby or the game, and back to being alone.
func leave() -> void:
	connected = false
	is_host = false
	playing = false
	_closing = false
	me = 1
	if tunnel:
		tunnel.queue_free()
		tunnel.close()
		tunnel = null
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if _answerer:
		_answerer.close()
		_answerer = null
	players.clear()
	_nonces.clear()
	_offset = -INF


func _fail(why: String) -> void:
	leave()
	refused.emit(why)


func find_games(on: bool) -> void:
	games.clear()
	if _finder:
		_finder.close()
		_finder = null
	if on:
		_finder = PacketPeerUDP.new()
		_finder.bind(0)
		_finder.set_broadcast_enabled(true)
		_ask_again = 0.0


func _look_for_games(delta: float) -> void:
	_ask_again -= delta
	if _ask_again < 0.0:
		_ask_again = 1.0
		var to := {"255.255.255.255": true, "127.0.0.1": true}
		for address in IP.get_local_addresses():
			if address.count(".") == 3 and not address.begins_with("127."):
				to[address.substr(0, address.rfind(".")) + ".255"] = true
		for address: String in to:
			_finder.set_dest_address(address, FIND_PORT)
			_finder.put_packet(ASK.to_utf8_buffer())
	while _finder.get_available_packet_count() > 0:
		var text := _finder.get_packet().get_string_from_utf8()
		var address := _finder.get_packet_ip()
		var found = JSON.parse_string(text) if text.length() < 500 else null
		if found is Dictionary and found.get("town") is String:
			var key := str(found.get("id"))
			if games.has(key):
				address = games[key].address
			elif found.get("web", false):
				address = "ws://%s:%d" % [address, PORT]
			games[key] = {"town": _short(found.town, 40), "players": int(found.get("players", 0)), "locked": bool(found.get("locked", false)),
				"started": bool(found.get("started", false)), "version": int(found.get("version", 0)), "address": address, "seen": Time.get_ticks_msec()}
	for key: String in games.keys():
		if Time.get_ticks_msec() - games[key].seen > 3500:
			games.erase(key)


func _answer() -> void:
	while _answerer.get_available_packet_count() > 0:
		var asked := _answerer.get_packet()
		if asked.get_string_from_utf8() != ASK:
			continue
		_answerer.set_dest_address(_answerer.get_packet_ip(), _answerer.get_packet_port())
		_answerer.put_packet(JSON.stringify({"town": players[1].name + "'s town", "id": _game_id, "players": players.size(),
			"locked": _password != "", "started": playing, "version": VERSION, "web": tunnel != null}).to_utf8_buffer())


# Before anybody counts as connected: the host sends a riddle, they answer it with the password.

func _on_knock(id: int) -> void:
	if multiplayer.multiplayer_peer is WebSocketMultiplayerPeer:
		multiplayer.multiplayer_peer.get_peer(id).set_no_delay(true)        # small messages go at once
	if is_host:
		_nonces[id] = Crypto.new().generate_random_bytes(16).hex_encode()
		multiplayer.send_auth(id, JSON.stringify({"riddle": _nonces[id], "version": VERSION}).to_utf8_buffer())


func _on_auth(id: int, data: PackedByteArray) -> void:
	var text = JSON.parse_string(data.get_string_from_utf8()) if data.size() < 1000 else null
	if not text is Dictionary:
		return
	if is_host:
		var why := ""
		if text.get("version") != float(VERSION):
			why = "You and the host have different versions of the game."
		elif playing:
			why = "That game has already started."
		elif players.size() >= MAX_PLAYERS:
			why = "That game is full."
		elif text.get("answer") != (str(_nonces.get(id)) + _password).sha256_text():
			why = "Wrong password."
		multiplayer.send_auth(id, JSON.stringify({"no": why} if why else {"yes": true}).to_utf8_buffer())
		_nonces.erase(id)
		if why == "":
			multiplayer.complete_auth(id)
	elif text.has("riddle"):
		if text.get("version") != float(VERSION):
			_fail.call_deferred("You and the host have different versions of the game.")
			return
		multiplayer.send_auth(id, JSON.stringify({"answer": (str(text.riddle) + _password).sha256_text(), "version": VERSION}).to_utf8_buffer())
	elif text.has("no"):
		_fail.call_deferred(_short(str(text.no), 120))
	elif text.has("yes"):
		multiplayer.complete_auth(id)


func _on_peer(id: int) -> void:
	if is_host:
		if players.size() + _knocking.size() >= MAX_PLAYERS or playing:
			multiplayer.disconnect_peer(id)
		else:
			_knocking[id] = 5.0
	elif id == 1:
		connected = true
		me = multiplayer.get_unique_id()
		_introduce.rpc_id(1, _me_before)


func _on_gone(id: int) -> void:
	_knocking.erase(id)
	if not is_host or _closing or not players.has(id):
		return
	var who: String = players[id].name
	players.erase(id)
	_loaded.erase(id)
	if playing:
		_tell_gone.rpc(id)
		_remove(id)
	_share_table()
	_heard.rpc("", who + " left")
	said.emit("", who + " left")


@rpc("any_peer", "reliable")
func _introduce(looks: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not is_host or playing or not (_knocking.has(id) or players.has(id)):
		return
	_knocking.erase(id)
	var seats := players.values().map(func(p: Dictionary) -> int: return p.seat)
	var seat: int = players[id].seat if players.has(id) else range(MAX_PLAYERS).filter(func(s: int) -> bool: return not s in seats)[0]
	players[id] = _clean(looks)
	players[id].seat = seat
	_share_table()


## Change my name or looks while in the lobby.
func change_looks(looks: Dictionary) -> void:
	if is_host:
		players[1] = _clean(looks)
		players[1].seat = 0
		_share_table()
	elif connected:
		_introduce.rpc_id(1, _clean(looks))


func change_rules() -> void:
	if is_host:
		_share_table()


func _share_table() -> void:
	if connected:
		_table.rpc(players, rules)
		lobby_changed.emit()


@rpc("authority", "reliable")
func _table(p_players: Dictionary, p_rules: Dictionary) -> void:
	players = p_players
	rules = p_rules
	lobby_changed.emit()


## Never trust what comes in: only names that exist, and nothing long or strange.
func _clean(looks: Dictionary) -> Dictionary:
	var out := {"name": _short(str(looks.get("name", "")), 16), "head": str(looks.get("head", "")), "clothes": str(looks.get("clothes", ""))}
	if out.name == "":
		out.name = "Player"
	var discord := str(looks.get("discord", ""))
	if discord.is_valid_int() and discord.length() <= 20:     # their Discord id: the call list knows them
		out.discord = discord
	if not Person.info_of(out.head):
		out.head = "Male_Adult_05"
	if not out.clothes in Person.wardrobe(out.head):
		out.clothes = out.head
	return out


func _short(text: String, length: int) -> String:
	return text.strip_escapes().strip_edges().left(length)


# -- starting and ending ---------------------------------------------------------------------------------

func start() -> void:
	var worn := players.values().map(func(p: Dictionary) -> String: return p.head)
	var models := Person.infos().map(func(i: Dictionary) -> String: return i.name).filter(func(n: String) -> bool: return not n in worn)
	models = models.filter(func(n: String) -> bool: return not n in Npc.CLEANERS + Police.COPS + Police.MEDICS)
	models.shuffle()
	var names := {"female": Npc.NAMES.female.duplicate(), "male": Npc.NAMES.male.duplicate()}
	cast = []
	for model: String in models.slice(0, int(rules.people)):
		cast.append([model, names[Person.info_of(model).sex].pop_back()])
	if rules.get("map", "town") in ["town", "night"]:          # only there are houses to live in
		cast.append_array(Npc.residents(roundi(rules.people * 0.5) + Npc.POOL, names))
	cast.append_array(Npc.on_call(names))
	_start.rpc(players, rules, cast)
	_start(players, rules, cast)


@rpc("authority", "reliable")
func _start(p_players: Dictionary, p_rules: Dictionary, p_cast: Array) -> void:
	players = p_players
	rules = p_rules
	cast = p_cast
	stats = {}
	for id: int in players:
		stats[id] = blank_stats()
	_loaded = {}
	_pieces.clear()
	_halves.clear()
	_piece_goals.clear()
	_resting.clear()
	_all_dead = 0.0
	last_piece = 0
	game = null
	playing = true
	begin.emit()


## The town is there on this PC.
func loaded(p_game: Node3D) -> void:
	game = p_game
	if is_host:
		_is_loaded(1)
	else:
		_tell_loaded.rpc_id(1)


@rpc("any_peer", "reliable")
func _tell_loaded() -> void:
	if hosting:
		_is_loaded(multiplayer.get_remote_sender_id())


func _is_loaded(id: int) -> void:
	_loaded[id] = true
	_everybody_there()


func _everybody_there() -> void:
	if hosting and players.keys().all(func(p: int) -> bool: return _loaded.has(p)) and not _loaded.has("go"):
		_loaded["go"] = true
		_go.rpc()
		_go()


@rpc("authority", "reliable")
func _go() -> void:
	go.emit()


## The host stops the game for everybody.
func finish() -> void:
	_closing = true
	_over.rpc()
	await get_tree().create_timer(0.4).timeout       # let the message get out
	leave()
	ended.emit("")


@rpc("authority", "reliable")
func _over() -> void:
	leave()
	ended.emit("The host ended the game.")


@rpc("authority", "reliable")
func _tell_gone(id: int) -> void:
	_remove(id)


func _remove(id: int) -> void:
	if game and game.friends.has(id):
		game.friends[id].queue_free()
		game.friends.erase(id)
	_everybody_there()


func score(by: int, what: String, count := 1) -> void:
	if what == "kills" and by == me and count > 0:
		Song.first_kill()
	if hosting and stats.has(by) and count > 0:
		stats[by][what] += count
		_stats.rpc(stats)


@rpc("authority", "reliable")
func _stats(p_stats: Dictionary) -> void:
	stats = p_stats


# -- chat ------------------------------------------------------------------------------------------------

func say(text: String) -> void:
	text = _short(text, 120)
	if text == "":
		return
	if is_host:
		_heard.rpc(players[1].name, text)
		said.emit(players[1].name, text)
	else:
		_say.rpc_id(1, text)


@rpc("any_peer", "reliable")
func _say(text: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if is_host and players.has(id) and _short(text, 120) != "":
		_heard.rpc(players[id].name, _short(text, 120))
		said.emit(players[id].name, _short(text, 120))


@rpc("authority", "reliable")
func _heard(who: String, text: String) -> void:
	said.emit(who, text)


# -- what happens ----------------------------------------------------------------------------------------

func show_everybody(npc: Npc, what: StringName, args: Array) -> void:
	_resting.erase(npc.net_id)
	_shown.rpc(npc.net_id, String(what), args)


@rpc("authority", "reliable")
func _shown(id: int, what: String, args: Array) -> void:
	var npc := _who(id)
	if npc and what in SHOWN:
		npc.callv(what, args)


func _who(id: int) -> Npc:
	return game.by_id(id) if game else null


## The player behind a message, if they are in this game and on their feet.
func _shooter(weapon: int) -> Friend:
	if not hosting or not game:
		return null
	var friend: Friend = game.friends.get(multiplayer.get_remote_sender_id())
	return friend if friend and not friend.down() and (weapon < 0 or rules.weapons[weapon]) else null


func tell_shot(npc: Npc, hit: Dictionary, dir: Vector3) -> void:
	if hosting:
		_resting.erase(npc.net_id)
		_shot_seen.rpc(npc.net_id, hit, dir)
	else:
		_shot.rpc_id(1, npc.net_id, hit, dir)


@rpc("any_peer", "reliable")
func _shot(id: int, hit: Dictionary, dir: Vector3) -> void:
	var npc := _who(id)
	if not _shooter(-1) or hit.has("melee") and (not hit.melee is int or not _shooter(clampi(hit.melee, 0, Weapon.COUNT - 1))) or not npc or not _is_hit(hit, npc) or not dir.is_normalized():
		return
	var by := multiplayer.get_remote_sender_id()
	if npc is Friend and not rules.friendly_fire:
		return
	npc._wound(hit, dir)
	for other: int in players:
		if other != 1 and other != by:
			_shot_seen.rpc_id(other, id, hit, dir)
	_resting.erase(id)
	npc.hurt(hit, dir, by)


@rpc("authority", "reliable")
func _shot_seen(id: int, hit: Dictionary, dir: Vector3) -> void:
	var npc := _who(id)
	if npc:
		npc._wound(hit, dir)


func _is_hit(hit: Dictionary, npc: Npc) -> bool:
	for key: String in ["a", "b", "from", "to"]:
		if not hit.get(key) is Vector3 or not hit[key].is_finite():
			return false
	for key: String in ["bone_in", "bone_out"]:
		if not hit.get(key) is int or hit[key] < 0 or hit[key] >= npc.body.skeleton.get_bone_count():
			return false
	if not hit.get("burst", 0) is int or not hit.get("pellets", 0) is int or hit.get("pellets", 0) < 0 or hit.get("pellets", 0) > Weapon.PELLETS:
		return false
	if not hit.get("power", 1.0) is float or not hit.get("distance") is float or hit.get("power", 1.0) < 0.4 or hit.get("power", 1.0) > 2.5:
		return false
	if not hit.get("tears", 0.0) is float or hit.get("tears", 0.0) < 0.0 or hit.get("tears", 0.0) > 1.2:
		return false
	if hit.has("melee") and (not (hit.melee in Weapon.BLADES or hit.melee is int and hit.melee == Weapon.FIST) or not hit.get("line") is Vector3 or not hit.line.is_finite()):
		return false
	if hit.get("pellets", 0) > 0:
		if not hit.get("more") is PackedVector3Array or not hit.get("bones") is PackedInt32Array or hit.more.size() != hit.bones.size() or hit.more.size() > Weapon.PELLETS:
			return false
		for at: Vector3 in hit.more:
			if not at.is_finite():
				return false
		for bone: int in hit.bones:
			if bone < 0 or bone >= npc.body.skeleton.get_bone_count():
				return false
	elif hit.has("more") or hit.has("bones"):
		return false
	return hit.get("group") is int and hit.group >= -1 and hit.group <= 4


## Pull somebody by this bone to there. The host moves the body.
func drag(npc: Npc, bone: String, to: Vector3) -> void:
	if joined:
		_drag.rpc_id(1, npc.net_id, bone, to)
	else:
		npc.drag(bone, to)


@rpc("any_peer", "unreliable")
func _drag(id: int, bone: String, to: Vector3) -> void:
	var npc := _who(id)
	var friend := _shooter(-1)
	if friend and npc and not npc is Friend and npc.state == Npc.State.DEAD and npc.body.doll and bone in ["forearm_L", "forearm_R", "shin_L", "shin_R", "chest"] and to.is_finite() and to.distance_to(friend.global_position) < 4.0:
		_resting.erase(id)
		npc.drag(bone, to)


## Into the nearest bin or cupboard with them.
func stash(npc: Npc) -> void:
	if joined:
		_stash.rpc_id(1, npc.net_id)
		return
	var place := Stash.near(npc.middle_of()) if npc.body.doll else null
	if place and npc.state == Npc.State.DEAD:
		place.full = true
		_stashed(Stash.all.find(place))
		if hosting:
			_stashed.rpc(Stash.all.find(place))
		npc._show("_hide_away")


@rpc("any_peer", "reliable")
func _stash(id: int) -> void:
	var npc := _who(id)
	var friend := _shooter(-1)
	if friend and npc and not npc is Friend and friend.global_position.distance_to(npc.middle_of()) < 4.0:
		stash(npc)


@rpc("authority", "reliable")
func _stashed(which: int) -> void:
	if which >= 0 and which < Stash.all.size():
		Stash.all[which].full = true
		Gore.here.sound("sounds/door.wav", Stash.all[which].at, 0.0, 0.8)
		Gore.here.sound("sounds/fall_road.wav", Stash.all[which].at, 2.0, 0.8)


func tell_weather(rain: bool) -> void:
	_weather_is.rpc(rain)


@rpc("authority", "reliable")
func _weather_is(rain: bool) -> void:
	if game and game.weather:
		game.weather.turn(rain)


func ask_tase(npc: Npc, at: Vector3, dir: Vector3) -> void:
	_tase.rpc_id(1, npc.net_id, at, dir)


@rpc("any_peer", "reliable")
func _tase(id: int, at: Vector3, dir: Vector3) -> void:
	var npc := _who(id)
	if _shooter(Weapon.TASER) and npc and at.is_finite() and dir.is_normalized() and (rules.friendly_fire or not npc is Friend):
		npc.tase(at, dir)


func ask_ignite(npc: Npc) -> void:
	_ignite.rpc_id(1, npc.net_id)


@rpc("any_peer", "reliable")
func _ignite(id: int) -> void:
	var npc := _who(id)
	var friend := _shooter(Weapon.FLAMER)
	if friend and npc and (rules.friendly_fire or not npc is Friend) and friend.middle_of().distance_to(npc.middle_of()) < Weapon.FLAME_RANGE + 3.0:
		npc.ignite(friend.number)


## Everything the others see and hear of my shot, besides the people it hits.
func tell_fired(shot: Dictionary) -> void:
	if hosting:
		_fired_seen.rpc(1, shot)
	elif joined:
		_fired.rpc_id(1, shot)


@rpc("any_peer", "reliable")
func _fired(shot: Dictionary) -> void:
	var by := multiplayer.get_remote_sender_id()
	if not shot.get("weapon") is int or shot.weapon < 0 or shot.weapon >= Weapon.COUNT or not _shooter(shot.weapon):
		return
	for key: String in ["from", "end", "normal"]:
		if not shot.get(key) is Vector3 or not shot[key].is_finite():
			return
	if not shot.get("stain") is float or not shot.get("target") is int or not shot.get("silenced") is bool:
		return
	if not shot.get("holes") is Array or shot.holes.size() > Weapon.PELLETS:
		return
	for hole: Variant in shot.holes:
		if not hole is Array or hole.size() != 2 or not hole[0] is Vector3 or not hole[1] is Vector3 or not hole[0].is_finite() or not hole[1].is_normalized():
			return
	for other: int in players:
		if other != 1 and other != by:
			_fired_seen.rpc_id(other, by, shot)
	_fired_seen(by, shot)
	game._on_shot(shot.from, Weapon.SILENCED if shot.silenced and shot.weapon in Weapon.TUBES else Weapon.LOUDNESS[shot.weapon])


@rpc("authority", "reliable")
func _fired_seen(by: int, shot: Dictionary) -> void:
	if game and game.friends.has(by):
		game.friends[by].fire(shot)


func tell_boom(at: Vector3, normal: Vector3) -> void:
	_boom.rpc(at, normal)


@rpc("authority", "reliable")
func _boom(at: Vector3, normal: Vector3) -> void:
	if game:
		game.boom(at, normal)


## Cars, bags and news of the police.
func tell_police(what: StringName, args: Array) -> void:
	_police.rpc(what, args)


@rpc("authority", "reliable")
func _police(what: StringName, args: Array) -> void:
	if game and game.police and String(what) in Police.SHOWN:
		game.police.callv(what, args)


## A light switch, a tap, a television.
func use_thing(number: int) -> void:
	if joined:
		_use_thing.rpc_id(1, number)
		return
	var thing := Thing.all[number]
	thing.turn(not thing.on)
	if hosting:
		_thing_is.rpc(number, thing.on)


@rpc("any_peer", "reliable")
func _use_thing(number: int) -> void:
	var friend := _shooter(-1)
	if friend and number >= 0 and number < Thing.all.size() and friend.global_position.distance_to(Thing.all[number].global_position) < 5.0:
		use_thing(number)


@rpc("authority", "reliable")
func _thing_is(number: int, on: bool) -> void:
	if game and number >= 0 and number < Thing.all.size():
		Thing.all[number].turn(on)


## I walked into somebody.
func bump(npc: Npc) -> void:
	if joined:
		_bump.rpc_id(1, npc.net_id)
	else:
		npc.mind.bumped(npc.game.player.global_position)


@rpc("any_peer", "unreliable")
func _bump(id: int) -> void:
	var npc := _who(id)
	var friend := _shooter(-1)
	if friend and npc and not npc is Friend and friend.global_position.distance_to(npc.global_position) < 1.8:
		npc.mind.bumped(friend.global_position)


func greet(npc: Npc) -> void:
	if joined:
		_greet.rpc_id(1, npc.net_id)
	else:
		npc.greet()


@rpc("any_peer", "reliable")
func _greet(id: int) -> void:
	var npc := _who(id)
	if _shooter(-1) and npc and not npc is Friend and npc.state < Npc.State.GREET:
		npc.greet()


func revive(friend: Friend) -> void:
	if joined:
		_revive.rpc_id(1, friend.net_id)
	else:
		friend.help_up()


@rpc("any_peer", "reliable")
func _revive(id: int) -> void:
	var helper := _shooter(-1)
	var friend := _who(id) as Friend
	if helper and friend and rules.death == "revive" and helper.global_position.distance_to(friend.middle_of()) < 4.0:
		friend.help_up()


## A clean town with nobody dead in it.
func fresh_town() -> void:
	_clean_up.rpc()
	_clean_up()
	for npc: Npc in game.people:
		if npc.state == Npc.State.DEAD:
			npc.renew()
	for friend: Friend in game.friends.values():
		if friend.state == Npc.State.DEAD:
			friend.come_back(game.start_place(friend.seat))


@rpc("authority", "reliable")
func _clean_up() -> void:
	Gore.here.clear()


# -- where everybody is ----------------------------------------------------------------------------------

## The host's clock, in seconds.
func now() -> float:
	return Time.get_ticks_msec() / 1000.0 + (_offset if joined and _offset > -INF else 0.0)


func know_half(number: int, half: Half) -> void:
	if online:
		_halves[number] = half


func know_piece(number: int, piece: RigidBody3D) -> void:
	if online:
		_pieces[number] = piece


func _process(delta: float) -> void:
	if _finder:
		_look_for_games(delta)
	if _answerer:
		_answer()
	for id: int in _knocking.keys():
		_knocking[id] -= delta
		if _knocking[id] < 0.0:
			_knocking.erase(id)
			multiplayer.disconnect_peer(id)
	if not playing or not game or not game.ready_to_play:
		return
	_since += delta
	if _since > 1.0 / RATE:
		_since = fmod(_since, 1.0 / RATE)
		if hosting:
			_send_snapshot()
	_since_move += delta
	if joined and _since_move > 1.0 / 30.0:
		_since_move = fmod(_since_move, 1.0 / 30.0)
		if _keeps_up(1):
			_move.rpc_id(1, (game.friends[me] as Friend).write())
	if hosting and rules.death != "respawn" and not game.friends.is_empty():
		var alive: bool = game.friends.values().any(func(f: Friend) -> bool: return f.state != Npc.State.DEAD)
		_all_dead = 0.0 if alive else _all_dead + delta
		if _all_dead > 6.0:
			_all_dead = 0.0
			fresh_town()


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _move(bytes: PackedByteArray) -> void:
	if hosting and game and bytes.size() == Friend.BYTES:
		var friend: Friend = game.friends.get(multiplayer.get_remote_sender_id())
		if friend:
			friend.read(bytes, now())


static func put_place(b: StreamPeerBuffer, at: Vector3) -> void:
	for k in 3:
		b.put_16(clampi(roundi(at[k] * SPAN), -32767, 32767))


static func get_place(b: StreamPeerBuffer) -> Vector3:
	var x := b.get_16() / SPAN
	var y := b.get_16() / SPAN
	return Vector3(x, y, b.get_16() / SPAN)


static func put_turn(b: StreamPeerBuffer, q: Quaternion) -> void:
	if q.w < 0.0:
		q = -q
	b.put_16(roundi(q.x * 32767))
	b.put_16(roundi(q.y * 32767))
	b.put_16(roundi(q.z * 32767))


static func get_turn(b: StreamPeerBuffer) -> Quaternion:
	var x := b.get_16() / 32767.0
	var y := b.get_16() / 32767.0
	var z := b.get_16() / 32767.0
	return Quaternion(x, y, z, sqrt(maxf(0.0, 1.0 - x * x - y * y - z * z))).normalized()


func _packet() -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.put_u32(Time.get_ticks_msec())
	return b


## Where everybody is, to all. Over the internet not to who is behind: late places would only make them later.
func _tell_places(bytes: PackedByteArray) -> void:
	for id: int in multiplayer.get_peers():
		if _keeps_up(id):
			_snapshot.rpc_id(id, bytes)


func _keeps_up(id: int) -> bool:
	var web := multiplayer.multiplayer_peer as WebSocketMultiplayerPeer
	return web == null or web.get_peer(id).get_current_outbound_buffered_amount() < 32768


func _send_snapshot() -> void:
	if players.size() < 2:
		return
	var b := _packet()
	for friend: Friend in game.friends.values():
		b.put_u8(1)
		b.put_32(friend.number)
		b.put_u8(maxi(friend.health, 0))
		b.put_data(friend.write())
	for npc: Npc in game.people:
		if npc.body.doll or npc.state == Npc.State.GETUP:
			continue
		b.put_u8(2)
		b.put_u8(npc.net_id)
		b.put_u8(npc.state)
		b.put_u8(maxi(0, anims.find(String(npc._anim.assigned_animation))))
		b.put_u8(roundi(npc._anim.speed_scale * 100.0))
		put_place(b, npc.global_position)
		b.put_16(roundi(wrapf(npc.rotation.y, -PI, PI) * 10000.0))
	_tell_places(b.data_array)
	b = _packet()
	var lying := []                 # [number, body, state]
	for npc: Npc in game.everyone():
		if npc.body.doll:
			lying.append([npc.net_id, npc.body, npc.state])
	for number: int in _halves.keys():
		if is_instance_valid(_halves[number]):
			lying.append([HALF + number, _halves[number].body, 0])
		else:
			_halves.erase(number)
	for one: Array in lying:
		var id: int = one[0]
		var body: Body = one[1]
		var moving := false
		for part: PhysicalBone3D in body.doll.get_children():
			moving = moving or (part.collision_layer != 0 and (part.linear_velocity.length_squared() > 0.0009 or part.angular_velocity.length_squared() > 0.004))
		if moving:
			_resting.erase(id)
		elif _resting.get(id, 0) >= 10:      # it has been told often enough
			continue
		else:
			_resting[id] = _resting.get(id, 0) + 1
		var pose := body.pose()
		b.put_u8(3)
		b.put_u16(id)
		b.put_u8(one[2])
		put_place(b, pose[body.skeleton.find_bone("pelvis")].origin)
		put_place(b, pose[body.skeleton.find_bone("spine")].origin)
		for bone: String in Ragdoll.PARTS:
			put_turn(b, pose[body.skeleton.find_bone(bone)].basis.get_rotation_quaternion())
		if b.get_size() > 1100:
			_tell_places(b.data_array)
			b = _packet()
	for number: int in _pieces.keys():
		var piece = _pieces[number]
		if not is_instance_valid(piece):
			_pieces.erase(number)
		elif not piece.sleeping:
			b.put_u8(4)
			b.put_u16(number)
			put_place(b, piece.global_position)
			put_turn(b, piece.global_basis.get_rotation_quaternion())
			if b.get_size() > 1100:
				_tell_places(b.data_array)
				b = _packet()
	if b.get_size() > 4:
		_tell_places(b.data_array)


@rpc("authority", "unreliable", "call_remote", 2)
func _snapshot(bytes: PackedByteArray) -> void:
	if not joined or not game or not game.ready_to_play:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var time := b.get_u32() / 1000.0
	# the quickest packets tell best what time it is over there
	_offset = maxf(_offset - 0.0002, time - Time.get_ticks_msec() / 1000.0)
	while b.get_available_bytes() > 0:
		match b.get_u8():
			1:
				var friend: Friend = game.friends.get(b.get_32())
				var health := b.get_u8()
				var data: PackedByteArray = b.get_data(Friend.BYTES)[1]
				if friend:
					friend.health = health
					if not friend.mine:
						friend.read(data, time)
			2:
				var npc := _who(b.get_u8())
				var data := {"state": b.get_u8(), "anim": anims[b.get_u8() % anims.size()], "speed": b.get_u8() / 100.0}
				var place := get_place(b)
				var yaw := b.get_16() / 10000.0
				if npc:
					npc.shown(place.y > -20.0)
					npc._track.add(time, place, yaw, data)
			3:
				var id := b.get_u16()
				var npc := _who(id)
				var state := b.get_u8()
				var hips := get_place(b)
				var spine := get_place(b)
				var turns := {}
				for bone: String in Ragdoll.PARTS:
					turns[bone] = get_turn(b)
				if npc and npc.body.doll and time > npc.told_at:
					npc.told_at = time
					npc.state = state as Npc.State
					npc.body.doll.aim_for(_pose_of(npc.body.skeleton, hips, spine, turns))
				elif id >= HALF and is_instance_valid(_halves.get(id - HALF)):
					var body: Body = _halves[id - HALF].body
					body.doll.aim_for(_pose_of(body.skeleton, hips, spine, turns))
			4:
				var number := b.get_u16()
				var place := get_place(b)
				_piece_goals[number] = [Transform3D(Basis(get_turn(b)), place), Time.get_ticks_msec()]
			_:
				return


func _pose_of(skeleton: Skeleton3D, hips: Vector3, spine: Vector3, turns: Dictionary) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		var place := Transform3D(Basis.IDENTITY, hips) if parent < 0 else out[parent] * skeleton.get_bone_rest(bone)
		if turns.has(skeleton.get_bone_name(bone)):
			place.basis = Basis(turns[skeleton.get_bone_name(bone)])
		if skeleton.get_bone_name(bone) == "spine":
			place.origin = spine
		out.append(place)
	return out


func _physics_process(_delta: float) -> void:
	for number: int in _piece_goals.keys():         # torn off limbs go where they went on the host's PC
		var piece = _pieces.get(number)
		var goal: Transform3D = _piece_goals[number][0]
		if not is_instance_valid(piece):
			if Time.get_ticks_msec() - _piece_goals[number][1] > 3000:
				_piece_goals.erase(number)
			continue
		var off: Vector3 = goal.origin - piece.global_position
		var turn: Quaternion = (goal.basis * piece.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
		if turn.w < 0.0:
			turn = -turn
		if off.length() < 0.01 and turn.get_angle() < 0.05 and Time.get_ticks_msec() - _piece_goals[number][1] > 400:
			_piece_goals.erase(number)
			continue
		piece.linear_velocity = off * 18.0
		piece.angular_velocity = turn.get_axis() * turn.get_angle() * 18.0 if turn.get_angle() > 0.01 else Vector3.ZERO
