extends SceneTree
# Headless probe for the decks of vehicles on the client (docs/design/vehicles.md,
# slice 1c): the real player body, remote bodies, vehicle node, managers and
# click picking, against a model of the server that sails an airship and walks
# whoever is on her deck, 20 times a second on a clock of its own. (The walk's
# own arithmetic, on bad links, is tools/probe_deck_walker.gd's; that it is the
# server's step for step, tools/check_deck_step.gd's.)
#
#   - an airship drawn: a click box over her hull, one at each seat and each
#     gangway, and walls only the camera reads;
#   - from the ground a right-click on any of them asks for a place aboard;
#   - put on her deck by the server, the body stands where the server has it,
#     on its feet, and fights nobody;
#   - it runs across the deck at a run, crouched at half of one, its Moves in
#     the deck's frame, and the server never has to correct it, whether she
#     lies still or turns and climbs under way; standing still on her while she
#     does, it stays on the same plank every frame and turns with her;
#   - its feet go by its steps on the deck and not by the ship's way;
#   - a jump rises over the deck and comes down on it, the ship climbing;
#   - it sits down on the deck, memorizes a spell there with the ship under
#     way, and gets up at a key;
#   - a right-click on a free seat takes that one, on a gangway steps ashore; a
#     taken seat is not clicked; the sit key, or a walking key pressed since,
#     gets up again, and the key still held from walking there does not;
#   - at the wheel it stands, and the keys fly her; in a seat it is turned with
#     her;
#   - in the cabin the camera stays in the cabin;
#   - other people on the deck are drawn where the server had them on it a
#     moment ago, whatever she does, their feet by their steps, their jumps by
#     their height over the deck;
#   - a Teleport sets the body down at once, and an airship that leaves view
#     leaves nobody on her.
# Exits 1 on any miss, 2 when it is not run at the fixed frame rate:
#   godot --headless --path . --fixed-fps 60 -s tools/probe_decks.gd
# The probe counts the frames it steps and hands that count to the vehicles as
# their clock (`RemoteVehicleManager.clock_source`), so the ship and everyone
# on her are drawn by the frames stepped. On the wall clock a busy machine
# moves her further in one frame than the frame says, and the checks that
# measure a frame's worth of movement then fail on some runs and not others.

const PLAYER_SCENE := "res://scenes/player.tscn"
const ME := 7
const PEER := 42
const OTHER := 43
const OWNER := 99
const TICK := VehicleStep.TICK_SECS
const DECK := VehicleDefinitions.ON_DECK
const STARBOARD := Vector3(1.8, 1.6, 3.0)

# The frame rate the probe is run at (--fixed-fps 60), and the last frame's
# own length.
const FRAME_SECS := 1.0 / 60.0
var _frame_secs := 0.0
var _fails := 0
var _requests: Array = []
var _lines: Array[String] = []
var _clock := 0.0
var _net: Node = null
var _vehicles: Node = null
var _player: CharacterBody3D = null
var _ship: Node3D = null
var _server: Server = null
# What `_frame` keeps of the body on the deck since `_watch`.
var _seen: Watch = null


# The server's side: an airship under way, and who is on her deck.
class Server extends RefCounted:
	var net: Node
	var id := 0
	var deck: DeckWalk
	var pos := Vector3.ZERO
	var yaw := 0.0
	# How she goes, m/s in the world, and turns, radians a second.
	var way := Vector3.ZERO
	var turn := 0.0
	var seq := 0
	# Where it has the local body aboard: -1 on foot, else a seat or DECK.
	var seat := -1
	var body := DeckWalk.Body.new()
	var facing := 0.0
	var run := 5.0
	var taken := 0
	var dir := Vector3.ZERO
	var was_jump := false
	var jump := false
	var next_tick := 0.0
	var driven := false
	# The Moves since the last look, as they went out.
	var moves: Array[Dictionary] = []
	# Somebody else walking a round of the deck: [id, where, facing, seq].
	var others: Array = []

	func hear(sequence: int, direction: Vector3, jumping: bool, sent_yaw: float, crouching: bool, frame: int) -> void:
		moves.append({"seq": sequence, "dir": direction, "jump": jumping, "yaw": sent_yaw,
			"crouch": crouching, "frame": frame})
		taken = sequence
		if seat != DECK or frame != 2:
			dir = Vector3.ZERO
			was_jump = false
			return
		dir = direction
		facing = sent_yaw
		if jumping and not was_jump:
			jump = true
		was_jump = jumping

	func run_to(now: float) -> void:
		while next_tick <= now:
			next_tick += TICK
			if not driven:
				pos += way * TICK
				yaw = wrapf(yaw + turn * TICK, -PI, PI)
				seq += 1
				net.world_vehicle_position.emit(id, pos, yaw, seq, 0)
			if seat == DECK:
				deck.step(body, dir.x * run * TICK, dir.z * run * TICK, jump, TICK)
				jump = false
				net.world_passenger_position.emit(ME, id, body.pos, facing, taken)
			for o in others:
				o[4].call(o)
				net.world_passenger_position.emit(o[0], id, o[1], o[2], o[3])

	# Puts the local body in a place aboard, as the server's word.
	func put(new_seat: int, at := Vector3.ZERO, new_facing := 0.0) -> void:
		seat = new_seat
		body = DeckWalk.Body.new()
		body.pos = at
		facing = new_facing
		dir = Vector3.ZERO
		was_jump = false
		jump = false
		net.world_player_aboard.emit(ME, id, seat, at, new_facing)


# The body on the deck, frame by frame.
class Watch extends RefCounted:
	var frames := 0
	var first := Vector3.ZERO
	var last := Vector3.ZERO
	var drift := 0.0
	var highest := -INF
	var facing := 0.0
	var facing_off := 0.0
	var secs := 0.0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _process(delta: float) -> bool:
	_clock += delta
	_frame_secs = delta
	if _seen != null:
		_seen.secs += delta
	return false


func _on_request(what: String, vehicle: int, seat: int) -> void:
	_requests.append([what, vehicle, seat])


# Where the body is on the deck, as both are drawn.
func _on_deck(body: Node3D) -> Vector3:
	var flat := VehicleDefinitions.to_local(_ship.global_position, _ship.rotation.y,
		body.global_position.x, body.global_position.z)
	return Vector3(flat.x, body.global_position.y - _ship.global_position.y, flat.y)


# One rendered frame, the server up to it.
func _frame() -> void:
	await process_frame
	if _server != null:
		_server.run_to(_clock)
	if _seen == null or _ship == null:
		return
	var at := _on_deck(_player)
	var facing := wrapf(_player.rotation.y - _ship.rotation.y, -PI, PI)
	if _seen.frames == 0:
		_seen.first = at
		_seen.facing = facing
	_seen.frames += 1
	_seen.last = at
	_seen.drift = maxf(_seen.drift, at.distance_to(_seen.first))
	_seen.highest = maxf(_seen.highest, at.y)
	_seen.facing_off = maxf(_seen.facing_off, absf(wrapf(facing - _seen.facing, -PI, PI)))


func _pass(secs: float) -> void:
	var until := _clock + secs
	while _clock < until:
		await _frame()


# `secs` with `action` held (none: ""), watched.
func _hold(action: String, secs: float) -> Watch:
	await _frame()
	_seen = Watch.new()
	if action != "":
		Input.action_press(action)
	await _pass(secs)
	if action != "":
		Input.action_release(action)
	var out := _seen
	_seen = null
	return out


func _boxes(under: Node) -> Array[VehicleClickBox]:
	var out: Array[VehicleClickBox] = []
	for c in under.get_children():
		if c is VehicleClickBox:
			out.append(c)
	return out


# A right-click on a point, through the game's own picking.
func _right_click(at: Vector3) -> void:
	_requests.clear()
	for i in 2:
		await physics_frame
	var cam: Camera3D = _player.get_viewport().get_camera_3d()
	root.get_node("/root/Targeting").interact_at(cam.unproject_position(at))


func _place(on_deck: Vector3) -> Vector3:
	return VehicleDefinitions.place_world(on_deck, _ship.global_position, _ship.rotation.y)


# A right-click on a point of the ship, where she is drawn when the click
# lands: under way she has moved on by then, and a point taken before the
# wait is a point she has left.
func _right_click_aboard(on_deck: Vector3) -> void:
	_requests.clear()
	for i in 2:
		await physics_frame
	var cam: Camera3D = _player.get_viewport().get_camera_3d()
	root.get_node("/root/Targeting").interact_at(cam.unproject_position(_place(on_deck)))


func _sit_key() -> void:
	var key := InputEventKey.new()
	for ev in InputMap.action_get_events("toggle_sit"):
		if ev is InputEventKey:
			key = ev.duplicate()
	key.pressed = true
	_player._unhandled_input(key)


func _run() -> void:
	# Two frames in, the frame's length is known. It must be the fixed one:
	# at the machine's own pace the checks that count frames and corrections
	# pass on a quiet machine and fail on a busy one.
	await process_frame
	await process_frame
	if absf(_frame_secs - FRAME_SECS) > 0.0001:
		print("probe_decks: frames take %.4f s here, not %.4f: run it with --fixed-fps 60 (see the top of the file)" % [
				_frame_secs, FRAME_SECS])
		quit(2)
		return
	_net = root.get_node("/root/Net")
	_vehicles = root.get_node("/root/RemoteVehicleManager")
	_vehicles.clock_source = func() -> float: return _clock
	var players := root.get_node("/root/RemotePlayerManager")
	var combat := root.get_node("/root/Combat")
	var log_node := root.get_node("/root/CombatLog")
	root.get_node("/root/PlayerStats").race = "Gnome"   # (his feet are read, too)
	_net._player_id = ME
	_net._move_sequence = 0
	_net._state = _net.State.CONNECTED_APP
	_net.set_is_gm(false)
	_net.vehicle_request_sent.connect(_on_request)
	log_node.line_added.connect(func(text: String, _type: int = 0) -> void: _lines.append(text))

	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var plane := CollisionShape3D.new()
	plane.shape = WorldBoundaryShape3D.new()
	ground.add_child(plane)
	world.add_child(ground)
	_player = load(PLAYER_SCENE).instantiate()
	world.add_child(_player)
	_player._obstacles = null
	_player._on_world_position(ME, Vector3(20.0, 0.0, 0.0), Vector3.ZERO, 0.0, 0)
	# (By path: a tool's script cannot name a class that uses autoloads.)
	var click_layer: int = load("res://scripts/remote_vehicle.gd").CLICK_LAYER
	var commands: Node = load("res://scripts/hud_chat_commands.gd").new()
	world.add_child(commands)
	commands.set_player(_player)
	await process_frame

	# ── She comes into view ─────────────────────────────────────────────────
	var kind := VehicleDefinitions.kind("airship")
	_server = Server.new()
	_server.net = _net
	_server.id = VehicleDefinitions.ID_BASE + 1
	_server.deck = DeckWalk.of(kind)
	_server.next_tick = _clock
	_net.move_sent.connect(_server.hear)
	_net.world_vehicle_spawn.emit(_server.id, "airship", OWNER, Vector3.ZERO, 0.0)
	await _frame()
	_ship = _vehicles.get_vehicle(_server.id)
	var boxes := _boxes(_ship)
	var walls: Array[Node] = []
	for c in _ship.get_children():
		if c is CollisionObject3D and not c is VehicleClickBox:
			walls.append(c)
	_check(boxes.size() == 1 + 9 + 2, "a click box over her hull, at each of nine seats and at two gangways (%d)" % boxes.size())
	_check(boxes.all(func(b: VehicleClickBox) -> bool:
			return b.collision_layer == click_layer and b.collision_mask == 0 and not b.monitoring),
		"each on the click layer, reading nothing")
	_check(walls.size() == 1 and walls[0].collision_layer == ZoneCameraBlockers.LAYER and walls[0].collision_mask == 0,
		"and walls that only the camera reads")

	# ── From the ground ─────────────────────────────────────────────────────
	_net._on_teleport(Vector3(6.0, 0.0, 3.0))
	_player.rotation.y = PI / 2.0   # looking at her
	await _pass(0.1)
	await _right_click(Vector3(2.0, 0.8, 0.5))
	_check(_requests == [["board", _server.id, VehicleDefinitions.ANY_SEAT]],
		"from the ground a right-click on her hull asks for a place aboard (%s)" % [_requests])
	await _right_click(Vector3(2.3, 2.2, 3.0))
	_check(_requests == [["board", _server.id, VehicleDefinitions.ANY_SEAT]], "and so does one on her gangway (%s)" % [_requests])
	_requests.clear()
	# A vehicle parked over something to use does not take the click meant
	# for it: the player's own corpse under her hull is what a right-click on
	# it is for, and she is boarded only where nothing of the sort lies.
	var corpse: Area3D = load("res://scripts/corpse.gd").new()
	corpse.corpse_id = 7_000_000_001
	corpse.owner_id = ME
	corpse.owner_name = "Me"
	world.add_child(corpse)
	corpse.global_position = Vector3(1.0, 0.0, 2.0)
	await _right_click(Vector3(1.0, 0.3, 2.0))
	_check(_requests.is_empty() and combat.current_target == corpse,
		"her hull over the player's own corpse, a right-click on it is for the corpse (%s)" % [_requests])
	for window in root.get_node("/root/Loot")._ui_layer.get_children():
		window.queue_free()
	corpse.owner_id = PEER
	combat.set_target(null)
	await _right_click(Vector3(1.0, 0.3, 2.0))
	_check(_requests == [["board", _server.id, VehicleDefinitions.ANY_SEAT]] and combat.current_target == null,
		"over a stranger's she is boarded, as anywhere else on her hull (%s)" % [_requests])
	corpse.queue_free()
	combat.set_target(null)
	# Her bow is narrow, and somebody standing beside it stands in the open:
	# a click on them is for them, and puts nobody aboard.
	var asked: Array = []
	var ask := func(who) -> void: asked.append(who.char_id)
	root.get_node("/root/Targeting").inspect_requested.connect(ask)
	_net.world_entity_spawn.emit(PEER + 1, "Ann", "Human", "Warrior", 5, Vector3(1.7, 0.0, -7.0), 0.0)
	_net._on_teleport(Vector3(5.0, 0.0, -7.0))
	await _pass(0.1)
	await _right_click(Vector3(1.7, 1.0, -7.0))
	_check(_requests.is_empty() and asked == [PEER + 1],
		"beside her bow a right-click on somebody is for them (%s, %s)" % [_requests, asked])
	root.get_node("/root/Targeting").inspect_requested.disconnect(ask)
	_net.world_entity_despawn.emit(PEER + 1)
	combat.set_target(null)
	# And what lies beyond her is behind her: the click is on her hull.
	var bag: Area3D = load("res://scripts/loot_bag.gd").new()
	bag.bag_id = 2_000_000_001
	world.add_child(bag)
	bag.global_position = Vector3(-2.9, 0.0, 0.5)
	_net._on_teleport(Vector3(2.9, 0.0, 0.5))
	await _pass(0.1)
	await _right_click(Vector3(-2.9, 0.4, 0.5))
	_check(_requests == [["board", _server.id, VehicleDefinitions.ANY_SEAT]],
		"a bag on her far side does not take a right-click on her hull (%s)" % [_requests])
	bag.global_position = Vector3(1.0, 0.0, 0.5)
	await _right_click(Vector3(1.0, 0.4, 0.5))
	_check(_requests.is_empty(), "one under her hull does (%s)" % [_requests])
	for window in root.get_node("/root/Loot")._ui_layer.get_children():
		window.queue_free()
	bag.queue_free()
	_net._on_teleport(Vector3(6.0, 0.0, 3.0))
	_requests.clear()
	await _pass(0.05)
	log_node.chat_submitted.emit("/board deck")
	_check(_requests == [["board", _server.id, DECK]], "/board deck asks for the deck (%s)" % [_requests])
	_requests.clear()
	_lines.clear()
	log_node.chat_submitted.emit("/board 255")
	_check(_requests.is_empty() and "There is no such seat." in _lines, "/board 255 is no seat, and no word of the wire's (%s)" % [_requests])

	# ── Put on her deck ─────────────────────────────────────────────────────
	_server.put(DECK, STARBOARD, 0.0)
	await _pass(0.1)
	_check(_player.is_on_deck() and _player.is_aboard() and not _player.is_in_seat() and not _player.is_at_helm(),
		"the server's word puts the body on the deck")
	_check(_on_deck(_player).distance_to(STARBOARD) < 0.001, "where the server has it (%s)" % _on_deck(_player))
	_check(_player.own_pose() == "standing", "on its feet")
	_lines.clear()
	_check(combat.refuse_if_untouchable() and _lines == ["You cannot do that while aboard."], "and it fights nobody from there")
	_check(not combat.is_player_seated_for_camp(), "nor camps on its feet")

	# ── Walking her, lying still ────────────────────────────────────────────
	_player.rotation.y = 0.0
	_server.moves.clear()
	var w := await _hold("move_forward", 0.6)
	var went := w.first.z - w.last.z
	_check(absf(went - 5.0 * 0.6) < 0.45 and absf(w.last.x - w.first.x) < 0.001,
		"the run key runs it forward along the deck (%.2f m in %.2f s)" % [went, w.secs])
	var m: Dictionary = _server.moves[_server.moves.size() / 2]
	_check(m["frame"] == 2 and (m["dir"] as Vector3).is_equal_approx(Vector3.FORWARD) and absf(m["yaw"]) < 0.001,
		"its Moves are made for the deck, in the deck's frame (%s)" % m)
	await _pass(0.3)
	_check(_player._walker.corrections == 0 and _on_deck(_player).distance_to(_server.body.pos) < 0.001,
		"and the server has it there too, with nothing to correct (%d)" % _player._walker.corrections)
	# Snared (the server's snapshot names the spell; the amount is the
	# spell's own), the body predicts the pace the server walks it at. A
	# walker that left the snare out surged ahead on a deck and was pulled
	# back again and again. (The pace itself is read: a walk here would add
	# starts and stops, which this probe's server only models at a frame a
	# tick.)
	var buffs := root.get_node("/root/BuffManager")
	buffs.reconcile_with_server_snapshot(PackedStringArray(["Snare"]), PackedFloat32Array([30.0]))
	_check(absf(buffs.get_snare_mult() - 0.5) < 0.001 and absf(_player._run_speed() - 2.5) < 0.001,
		"a Snare on the body halves the pace it predicts (x%.2f, %.2f m/s)" % [buffs.get_snare_mult(), _player._run_speed()])
	buffs.reconcile_with_server_snapshot(PackedStringArray(), PackedFloat32Array())
	_check(absf(buffs.get_snare_mult() - 1.0) < 0.001 and absf(_player._run_speed() - 5.0) < 0.001,
		"the snare gone, a run again (%.2f m/s)" % _player._run_speed())

	# ── Under way, turning and climbing ─────────────────────────────────────
	_server.way = Vector3(9.0, 1.2, -6.0)
	_server.turn = 0.6
	await _pass(0.3)
	var from: Vector3 = _player.global_position
	w = await _hold("", 1.0)
	_check(w.drift < 0.001 and w.frames > 20, "standing on her under way, it stays on the same plank (%.5f m at most, %d frames)" % [w.drift, w.frames])
	_check(_player.global_position.distance_to(from) > 6.0, "going where she goes (%.1f m)" % _player.global_position.distance_to(from))
	_check(w.facing_off < 0.002, "and turns with her, its camera on it (%.4f rad off)" % w.facing_off)
	_check(_player._race_anim._speed < 0.05 and not _player._race_anim._player.current_animation.begins_with("run"),
		"on still feet: her way is no step of its (%s at %.2f m/s)" % [_player._race_anim._player.current_animation, _player._race_anim._speed])
	# Aft again, turned about, a little way at a time.
	_player.rotation.y = wrapf(_ship.rotation.y + PI, -PI, PI)
	_server.moves.clear()
	w = await _hold("move_forward", 0.5)
	var run_speed: float = _player._race_anim._speed
	var run_clip: String = _player._race_anim._player.current_animation
	went = w.last.z - w.first.z
	_check(absf(went - 5.0 * 0.5) < 0.45 and absf(w.last.x - w.first.x) < 0.05,
		"it runs aft along her deck as if she lay still (%.2f m in %.2f s, %.3f m aside)" % [went, w.secs, w.last.x - w.first.x])
	_check(run_speed > 3.5 and run_speed < 6.0 and run_clip.begins_with("run"),
		"its feet by its run and not by hers (%s at %.1f m/s, she makes %.0f)" % [run_clip, run_speed, _server.way.length()])
	m = _server.moves[_server.moves.size() / 2]
	_check(absf(absf(m["yaw"]) - PI) < 0.01 and (m["dir"] as Vector3).distance_to(Vector3.BACK) < 0.02,
		"its Moves still in the deck's frame (%s, facing %.2f)" % [m["dir"], m["yaw"]])
	await _pass(0.3)
	_check(_player._walker.corrections == 0 and _on_deck(_player).distance_to(_server.body.pos) < 0.001,
		"and nothing to correct (%d)" % _player._walker.corrections)

	# ── A jump ──────────────────────────────────────────────────────────────
	_server.moves.clear()
	_seen = Watch.new()
	Input.action_press("jump")
	var in_air := false
	var leapt := false
	var until := _clock + 1.6
	var let_go := _clock + 0.3
	while _clock < until:
		await _frame()
		if _clock >= let_go:
			Input.action_release("jump")
		in_air = in_air or _player._walker.airborne()
		leapt = leapt or _player._race_anim._airborne
	w = _seen
	_seen = null
	var jumps := _server.moves.filter(func(d: Dictionary) -> bool: return d["jump"]).size()
	_check(in_air and w.highest - 1.6 > 1.0 and w.highest - 1.6 < 1.3 and absf(w.last.y - 1.6) < 0.001,
		"a jump rises %.2f m over her deck and lands on it, she climbing all the while" % (w.highest - 1.6))
	_check(jumps == 1, "one jump, told once (%d)" % jumps)
	_check(leapt and not _player._race_anim._airborne, "its body jumps and lands with it")
	_check(_player._walker.corrections == 0, "and the server has the same jump (%d corrections)" % _player._walker.corrections)

	# ── Crouched, seated ────────────────────────────────────────────────────
	_player.rotation.y = _ship.rotation.y
	_player._enter_state(_player.PlayerState.CROUCHING)
	_server.moves.clear()
	w = await _hold("move_forward", 0.5)
	went = w.first.z - w.last.z
	_check(absf(went - 2.5 * 0.5) < 0.25 and _server.moves[-1]["crouch"], "crouched it goes at half a run, and says so (%.2f m in %.2f s)" % [went, w.secs])
	_player._enter_state(_player.PlayerState.STANDING)
	_player.sit()
	await _pass(0.2)
	_check(_player.own_pose() == "sitting" and combat.is_player_seated(), "it sits down on her deck")
	# (Two seconds of it, by its place on her: she carries it many metres on.)
	var memorize: Node = root.get_node("/root/Memorize")
	var broken_off: Array[String] = []
	var memorized: Array[int] = []
	var on_broken := func(why: String) -> void: broken_off.append(why)
	var on_done := func(_spell: SpellData, slot: int) -> void: memorized.append(slot)
	memorize.memorize_cancelled.connect(on_broken)
	memorize.memorize_completed.connect(on_done)
	var smite := SpellData.new()
	smite.spell_name = "Smite"
	memorize.set_candidate(smite)
	from = _player.global_position
	_check(memorize.commit(0), "it begins to memorize a spell there")
	await _pass(memorize.MEMORIZE_CAST_TIME + 0.2)
	_check(memorized == [0] and broken_off.is_empty(),
		"and has it %.1f m further on (memorized %s, broken off %s)" % [_player.global_position.distance_to(from), memorized, broken_off])
	_check(_player.global_position.distance_to(from) > 4.0, "she under way all the while")
	memorize.memorize_cancelled.disconnect(on_broken)
	memorize.memorize_completed.disconnect(on_done)
	w = await _hold("move_backward", 0.2)
	_check(_player.own_pose() == "standing" and w.drift > 0.3, "and a walking key gets it up and going (%.2f m)" % w.drift)
	await _pass(0.3)
	_check(_player._walker.corrections == 0, "the server still in step (%d corrections)" % _player._walker.corrections)

	# ── A seat ──────────────────────────────────────────────────────────────
	_server.put(DECK, Vector3(1.3, 1.6, -1.2), 0.0)   # (the same place aboard: not news)
	_net.world_player_aboard.emit(ME, 0, 0, Vector3.ZERO, 0.0)
	_server.put(DECK, Vector3(1.75, 1.6, -0.6), 0.0)
	_player.rotation.y = _ship.rotation.y
	await _pass(0.15)
	Input.action_press("move_forward")
	await _right_click_aboard(Vector3(1.8, 2.0, -2.45))
	_check(_requests == [["board", _server.id, 2]], "a right-click on a seat asks for that one (%s)" % [_requests])
	_player._autorun = true   # (latched while walking to it)
	_server.put(2)
	_check(not _player._autorun, "a run latched on her deck ends in the seat")
	var run_key := InputEventKey.new()
	for ev in InputMap.action_get_events("toggle_autorun"):
		if ev is InputEventKey:
			run_key = ev.duplicate()
	run_key.pressed = true
	_player._unhandled_input(run_key)
	_check(run_key.is_action("toggle_autorun") and not _player._autorun, "and the autorun key latches nothing from a seat")
	_requests.clear()
	await _pass(0.3)
	var seat_at := VehicleDefinitions.seat_local(kind, 2)
	_check(_player.is_in_seat() and not _player.is_on_deck() and _on_deck(_player).distance_to(seat_at) < 0.001,
		"the server's word sits it there (%s)" % _on_deck(_player))
	_check(_player.own_pose() == "sitting", "sitting")
	_check(_requests.is_empty(), "the key still held from walking to it does not get it up again (%s)" % [_requests])
	_check(_server.moves[-1]["frame"] == 1 and _server.moves[-1]["dir"] == Vector3.ZERO, "its Moves ask for nothing in a seat")
	Input.action_release("move_forward")
	var facing := wrapf(_player.rotation.y - _ship.rotation.y, -PI, PI)
	await _pass(0.5)
	_check(absf(wrapf(_player.rotation.y - _ship.rotation.y - facing, -PI, PI)) < 0.002, "a passenger's view turns with her")
	_check(absf(wrapf(_player.rotation.y + _player.visual.rotation.y - _ship.rotation.y, -PI, PI)) < 0.001, "and it is drawn facing the bow")
	_check(combat.is_player_seated_for_camp(), "a seat is a seat to /camp")
	var seat_boxes: Array = _ship._seat_boxes
	_check(seat_boxes[2].collision_layer == 0 and seat_boxes[1].collision_layer == click_layer,
		"a taken seat is not clicked, a free one is")
	_player._up_asked_at = -INF
	_sit_key()
	_check(_requests == [["board", _server.id, DECK]], "the sit key gets up onto the deck (%s)" % [_requests])
	_requests.clear()
	_player._up_asked_at = -INF
	Input.action_press("move_left")
	await _pass(0.2)
	Input.action_release("move_left")
	_check(_requests == [["board", _server.id, DECK]], "and so does a walking key pressed since, asked once (%s)" % [_requests])
	_server.put(DECK, Vector3(1.8, 1.6, -1.6), 0.0)
	await _pass(0.15)
	_check(_player.is_on_deck() and _on_deck(_player).distance_to(_server.body.pos) < 0.001 and seat_boxes[2].collision_layer == click_layer,
		"up again, the seat free")
	_requests.clear()
	log_node.chat_submitted.emit("/seat")
	_check(_requests == [["board", _server.id, VehicleDefinitions.ANY_SEAT]], "/seat on the deck asks for the nearest (%s)" % [_requests])

	# ── The wheel ───────────────────────────────────────────────────────────
	_requests.clear()
	log_node.chat_submitted.emit("/seat helm")
	_check(_requests == [["board", _server.id, 0]], "/seat helm asks for the wheel (%s)" % [_requests])
	_server.way = Vector3.ZERO
	_server.turn = 0.0
	await _pass(0.3)
	_server.driven = true
	_server.put(0)
	await _pass(0.1)
	_check(_player.is_at_helm() and _ship.driven and _player.own_pose() == "standing", "at the wheel it stands, and drives her")
	_player.rotation.y = _ship.rotation.y
	from = _ship.global_position
	await _hold("move_forward", 0.6)
	_check(_ship.global_position.distance_to(from) > 3.0 and _on_deck(_player).distance_to(VehicleDefinitions.seat_local(kind, 0)) < 0.001,
		"its keys fly her (%.1f m), it at the wheel" % _ship.global_position.distance_to(from))
	_check(absf(_player.global_position.y - _ship.global_position.y - 2.5) < 0.001, "standing on the raised deck")
	_requests.clear()
	_player._up_asked_at = -INF
	_sit_key()
	_check(_requests == [["board", _server.id, DECK]], "and the sit key leaves the wheel for the deck (%s)" % [_requests])
	_server.pos = _player._driver.pos
	_server.yaw = _player._driver.yaw
	_server.driven = false
	_server.put(DECK, Vector3(0.0, 2.5, 6.3), 0.0)
	await _pass(0.3)
	_check(_player.is_on_deck() and not _ship.driven and _player._driver == null, "she is the server's to draw again")

	# ── The cabin, and the camera ───────────────────────────────────────────
	_net.world_player_aboard.emit(ME, 0, 0, Vector3.ZERO, 0.0)
	_server.put(DECK, Vector3(0.0, 1.6, 0.4), 0.0)
	_server.way = Vector3(6.0, 0.5, 6.0)
	await _pass(0.2)
	_player.rotation.y = wrapf(_ship.rotation.y + PI / 2.0, -PI, PI)
	var longest := 0.0
	for i in 40:
		await _frame()
		await physics_frame
		if i > 5:
			longest = maxf(longest, _player.spring_arm.get_hit_length())
	_check(longest < 1.4, "in her cabin, she under way, the camera stays in the cabin (%.2f m behind at most)" % longest)
	_server.way = Vector3.ZERO

	# ── Off by the gangway ──────────────────────────────────────────────────
	_net.world_player_aboard.emit(ME, 0, 0, Vector3.ZERO, 0.0)
	_server.put(DECK, Vector3(0.9, 1.6, 3.0), 0.0)
	await _pass(0.2)
	_player.rotation.y = wrapf(_ship.rotation.y - PI / 2.0, -PI, PI)
	await _pass(0.1)
	_player._disembark_asked_at = -INF
	await _right_click_aboard(Vector3(2.3, 2.2, 3.0))
	_check(_requests == [["disembark", 0, 0]], "from the deck a right-click on the gangway steps ashore (%s)" % [_requests])

	# ── Other people ────────────────────────────────────────────────────────
	await _others(players)

	# ── Set down ────────────────────────────────────────────────────────────
	_server.seat = -1
	_player._autorun = true   # (latched on her deck)
	_net._on_teleport(Vector3(40.0, 0.0, 0.0))
	_check(not _player.is_aboard() and _player._walker == null and _player.global_position.is_equal_approx(Vector3(40.0, 0.0, 0.0)),
		"the server's Teleport sets it down at once")
	_check(not _player._autorun, "standing: a run latched aboard is not carried ashore")
	_net.world_player_aboard.emit(ME, 0, 0, Vector3.ZERO, 0.0)
	await _pass(0.2)
	from = _player.global_position
	await _hold("move_forward", 0.3)
	_check(_player.global_position.distance_to(from) > 0.1 and _server.moves[-1]["frame"] == 0,
		"and it walks the ground again, its Moves made for the ground (%.2f m)" % _player.global_position.distance_to(from))
	_server.put(DECK, STARBOARD, 0.0)
	await _pass(0.1)
	_server.seat = -1
	_server.others.clear()
	_net.world_entity_despawn.emit(_server.id)
	_server = null
	await process_frame
	await process_frame
	_check(not _player.is_aboard() and _player._walker == null and _vehicles.walkers_of(VehicleDefinitions.ID_BASE + 1).is_empty(),
		"and when she leaves view nobody is left on her")

	_net._state = _net.State.DISCONNECTED
	_net._player_id = -1
	print("")
	print("probe_decks: %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	quit(1 if _fails > 0 else 0)


# Two others aboard while she turns and climbs: one who runs up and down the
# starboard side, one who sits.
func _others(players: Node) -> void:
	_server.way = Vector3(-8.0, 1.0, 5.0)
	_server.turn = -0.5
	_net.world_entity_spawn.emit(PEER, "Bob", "Gnome", "Warrior", 5, Vector3.ZERO, 0.0)
	_net.world_entity_spawn.emit(OTHER, "Ann", "Human", "Cleric", 5, Vector3.ZERO, 0.0)
	_net.world_player_aboard.emit(PEER, _server.id, DECK, Vector3(1.8, 1.6, 3.0), 0.0)
	_net.world_player_aboard.emit(OTHER, _server.id, 1, Vector3.ZERO, 0.0)
	# The server's own record of where he was, to look back into.
	var trail: Array = []
	var t0 := _clock
	var walk := func(o: Array) -> void:
		var t := _clock - t0
		var back := fmod(t, 1.6) >= 0.8
		var z: float = (o[1] as Vector3).z + (5.0 if back else -5.0) * TICK
		o[1] = Vector3(1.8, 1.6, clampf(z, -1.4, 3.0))
		o[2] = PI if back else 0.0
		o[3] = int(o[3]) + 1
		trail.append([_clock, o[1]])
	_server.others = [[PEER, Vector3(1.8, 1.6, 3.0), 0.0, 0, walk]]
	await _pass(0.4)
	var bob = players.get_by_id(PEER)
	var ann = players.get_by_id(OTHER)
	var worst := 0.0
	var lurch := 0.0
	var looks := 0
	var last := _on_deck(bob)
	var ship_last: Vector3 = _ship.global_position
	var ship_lurch := 0.0
	var until := _clock + 2.4
	var ran := false
	while _clock < until:
		var was := _clock
		await _frame()
		var at := _on_deck(bob)
		var delta := _clock - was
		# (How much further than a run takes him in the time.)
		lurch = maxf(lurch, Vector2(at.x - last.x, at.z - last.z).length() - 5.0 * delta)
		last = at
		# (And she, than her way takes her.)
		ship_lurch = maxf(ship_lurch, _ship.global_position.distance_to(ship_last) - _server.way.length() * delta)
		ship_last = _ship.global_position
		ran = ran or (bob._race_anim._player.current_animation.begins_with("run") and bob._race_anim._speed < 6.5)
		# Where the server had him a tenth of a second ago.
		var then := _clock - DeckTrack.LAG
		for i in range(trail.size() - 1, 0, -1):
			if trail[i - 1][0] <= then:
				var share := clampf((then - trail[i - 1][0]) / maxf(trail[i][0] - trail[i - 1][0], 0.001), 0.0, 1.0)
				worst = maxf(worst, at.distance_to((trail[i - 1][1] as Vector3).lerp(trail[i][1], share)))
				looks += 1
				break
	_check(looks > 50 and worst < 0.35, "somebody running about her deck is drawn where the server had them on it a moment ago (%.2f m off at most, %d looks)" % [worst, looks])
	_check(lurch < 0.12, "with no lurch (%.2f m further than a run in any frame)" % lurch)
	_check(ran, "his feet by his steps")
	_check(ship_lurch < 0.01, "and she is drawn going evenly under them (%.3f m further than her way in any frame)" % ship_lurch)
	# Held to one moment of the clock she is given, nothing she draws moves:
	# she and whoever walks her go by that clock and no other. (A read of the
	# wall clock anywhere on the way moves them, and this probe then passes on
	# a quiet machine and fails on a busy one.)
	var held := _clock
	_vehicles.clock_source = func() -> float: return held
	await process_frame
	var ship_at: Vector3 = _ship.global_position
	var ship_yaw: float = _ship.rotation.y
	var bob_at: Vector3 = bob.global_position
	for i in 6:
		await process_frame
	_check(_ship.global_position.is_equal_approx(ship_at) and is_equal_approx(_ship.rotation.y, ship_yaw)
			and bob.global_position.is_equal_approx(bob_at),
		"held to one moment of the clock she is given, she and whoever walks her hold still (%.3f m, %.3f m)" % [
			_ship.global_position.distance_to(ship_at), bob.global_position.distance_to(bob_at)])
	_clock = held
	_vehicles.clock_source = func() -> float: return _clock
	_check(_on_deck(ann).distance_to(VehicleDefinitions.seat_local(VehicleDefinitions.kind("airship"), 1)) < 0.001
			and absf(wrapf(ann.rotation.y - _ship.rotation.y, -PI, PI)) < 0.001 and ann._pose_to_draw() == "sitting",
		"somebody seated sits in their seat, facing the bow")
	# A position of his own, from before he came aboard, moves him nowhere.
	_net.world_position.emit(PEER, Vector3(-90.0, 0.0, 0.0), Vector3.ZERO, 0.0, 900)
	await _frame()
	await _frame()
	_check(absf(_on_deck(bob).x - 1.8) < 0.01, "a stray Position moves nobody off her")
	# He stands, jumps, and she climbs under him.
	var hop := [0.0]
	var jump := func(o: Array) -> void:
		hop[0] = minf(float(hop[0]) + TICK, 0.7)
		var t: float = hop[0]
		o[1] = Vector3(1.8, 1.6 + maxf(7.0 * t - 10.0 * t * t, 0.0), 1.0)
		o[2] = 0.0
		o[3] = int(o[3]) + 1
	_server.others[0][4] = func(o: Array) -> void:
		o[1] = Vector3(1.8, 1.6, 1.0)
		o[3] = int(o[3]) + 1
	await _pass(0.5)
	_check(not bob._race_anim._airborne, "standing on her while she climbs, he is on his feet")
	_net.world_player_jumped.emit(PEER)
	_server.others[0][4] = jump
	var highest := 0.0
	var leapt := false
	until = _clock + 1.2
	while _clock < until:
		await _frame()
		highest = maxf(highest, _on_deck(bob).y - 1.6)
		leapt = leapt or bob._race_anim._airborne
	_check(highest > 1.0 and highest < 1.3 and leapt and not bob._race_anim._airborne,
		"his jump is a jump over the deck, and ends on it (%.2f m)" % highest)
	_server.way = Vector3.ZERO
	_server.turn = 0.0
	_net.world_player_aboard.emit(OTHER, _server.id, 0, Vector3.ZERO, 0.0)
	await _pass(0.1)
	_check(ann._pose_to_draw() == "standing", "whoever has the wheel stands at it")
	_net.world_entity_despawn.emit(PEER)
	_net.world_entity_despawn.emit(OTHER)
	_server.others.clear()
	await _pass(0.1)
	_check(_vehicles.walkers_of(_server.id) == [ME] and _vehicles.riders_of(_server.id).is_empty(), "out of view, they are aboard nothing")
