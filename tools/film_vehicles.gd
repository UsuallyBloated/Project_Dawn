extends SceneTree
# A film of the vehicles over the zone (docs/design/vehicles.md), for somebody
# who cannot sit down at two or three seats at once to see it. The airship lies
# outside Coldrun's Water Gate, somebody runs up and comes aboard, she lifts,
# crosses the town and its harbour and stands out into the bay, while people run
# laps of her deck, climb the crates, sit down and get up; the film goes aboard
# with one of them, through the player's own camera; and out in the bay six in a
# rowboat pass under her.
#
# Everything on the screen is the game's own: the zone, the vehicle and the
# bodies are drawn by the client's managers from the messages a server sends,
# the ship takes the client's copy of the server's step (VehicleStep) over the
# real ground and solids, and each body on her deck the deck walk's (DeckWalk),
# twenty times a second. What is made up is who asks for what: the helms'
# courses and what each of them wants to do next are written below. (And the
# Gnomes, who have no skins or clothes yet, are each given a colour, and the
# names over their heads are left out.)
#
# It opens a window (hidden, by the runner), and the frame rate must be fixed,
# or the time a frame takes to save would count as game time:
#   .\tools\run_hidden.ps1 tools/film_vehicles.gd -FixedFps 60 -TimeoutSec 1200 --out F:\Projects\flight_renders\film
#   ... --out <dir> --from 20 --to 26        only that part of it, seconds
#   ... --out <dir> --stills                 one picture every two seconds
# It writes <dir>/f_00001.jpg and so on, 1280 x 720; tools/blender/frames_to_mp4.py
# joins them into an MP4.
#
# For looking, not a check: tools/probe_decks.gd holds the rules.

const WORLD_SCENE := "res://scenes/world.tscn"
const PLAYER_SCENE := "res://scenes/player.tscn"
const SKIP_NODES := ["HUD", "Hotbar", "LevelUpPopup", "Players"]
const SIZE := Vector2i(1280, 720)
const JPG_QUALITY := 0.93
const HOUR := 15.6
# Frames for the sky, the shadows and the grass to settle before the first.
const SETTLE := 90
const TICK := VehicleStep.TICK_SECS
const DECK := VehicleDefinitions.ON_DECK
const ASHORE := -1
const RUN := 5.0
const ME := 7
const SECS := 51.5

# Where she lies, which way she heads, and the helm's course: [from this many
# seconds, toward (world x, z), at this height over the sea].
const BERTH := Vector2(-650.0, 820.0)
const BERTH_YAW := 0.9
const LIFTS_AT := 7.0
const COURSE := [
	[7.0, Vector2(-700.0, 800.0), 42.0],
	[13.0, Vector2(-760.0, 838.0), 40.0],
	[19.0, Vector2(-850.0, 850.0), 30.0],
	[27.0, Vector2(-930.0, 900.0), 24.0],
	[33.0, Vector2(-930.0, 1200.0), 30.0],
]

# Who is aboard: [id, name, where they begin (a seat, or a place on the deck),
# what they do, over and over]. A thing to do is one of:
#   ["to", x, z]      run there (on the deck, in her frame)
#   ["leap", x, z]    run there and jump on the way
#   ["wait", secs]    stand
#   ["face", degrees] turn to it (0 is ahead, 90 to port)
#   ["sit", secs]     sit down on the deck
#   ["seat", n, secs] take seat n, and get up out of it at the next thing
const CREW := [
	[21, "Tamsin", 0, []],
	[22, "Wren", Vector3(-1.5, 1.6, 2.6), [
		["to", -1.75, -1.6], ["to", -1.2, -3.95], ["to", -0.55, -5.9], ["to", 0.45, -5.95], ["to", 1.3, -3.9],
		["to", 1.3, -1.8], ["to", 1.7, 0.0], ["to", 1.6, 3.0], ["to", 0.0, 3.3], ["to", -1.5, 3.0]]],
	[23, "Tobble", Vector3(0.55, 1.6, -3.7), [
		["face", 170.0], ["wait", 1.2], ["leap", 0.55, -4.55], ["face", 0.0], ["wait", 1.4], ["leap", 1.35, -4.55], ["wait", 2.4],
		["face", 120.0], ["wait", 1.0], ["to", 0.5, -4.4], ["to", 0.5, -3.7], ["wait", 0.8]]],
	[24, "Mirrim", 3, [
		["wait", 5.0], ["to", -1.0, -1.9], ["face", 90.0], ["to", -1.85, -0.6], ["face", 90.0], ["wait", 5.0],
		["to", -1.0, -1.95], ["seat", 1, 7.0]]],
	[25, "Fenwick", Vector3(0.0, 1.6, 1.2), [
		["face", 10.0], ["wait", 2.5], ["to", 0.0, 2.7], ["to", 1.7, 2.6], ["face", -90.0], ["wait", 6.0], ["to", 0.0, 2.7], ["to", 0.0, 1.2]]],
	[26, "Odalys", Vector3(1.75, 1.6, 1.2), [
		["face", -90.0], ["wait", 7.0], ["sit", 6.0], ["face", -60.0], ["wait", 4.0]]],
]
# Who runs up and comes aboard, from where (from her middle, in her frame).
const LATE := [27, "Bramwell", Vector2(16.0, 9.0), Vector3(1.8, 1.6, 3.0), [
	["wait", 0.5], ["to", 0.9, 3.35], ["to", 0.0, 4.0], ["to", 0.6, 4.6], ["to", 1.3, 5.6], ["face", -80.0], ["wait", 60.0]]]
const LATE_SETS_OFF := 1.0
# The local player: what they do from when the film goes aboard with them.
const MINE_AT := Vector3(1.6, 2.5, 5.0)
const MINE_FROM := 21.0
const MINE_TO := 36.5
const MINE := [
	["to", 1.6, 4.6], ["to", 1.65, 3.0], ["to", 1.7, -1.3], ["to", 1.2, -3.8], ["to", 0.4, -5.7], ["to", 0.0, -6.7], ["wait", 2.6],
	["to", -0.7, -5.6], ["to", -1.15, -3.95], ["to", -1.75, -1.4], ["leap", -1.75, 1.2], ["to", -1.6, 3.2], ["to", -0.2, 3.35], ["to", 0.0, 2.5], ["to", 0.0, 0.6], ["wait", 1.5]]

# The rowboat: where it lies out in the bay, where it is rowed to and from when,
# and who is in it, the first at the helm.
const BOAT_AT := Vector2(-872.0, 1040.0)
const BOAT_TO := Vector2(-960.0, 1010.0)
const BOAT_SETS_OFF := 33.0
const ROWERS := [[31, "Pell"], [32, "Dorrin"], [33, "Hesk"], [34, "Ansa"], [35, "Corrow"], [36, "Lilt"]]

# Somebody's colour, in the order they are met.
const COLOURS := [
	Color(0.34, 0.22, 0.17), Color(0.20, 0.31, 0.24), Color(0.42, 0.30, 0.13), Color(0.20, 0.25, 0.38),
	Color(0.38, 0.17, 0.16), Color(0.28, 0.25, 0.22), Color(0.16, 0.32, 0.34), Color(0.36, 0.33, 0.20)]

# The camera's places from outside: [at, eye, look-at, what they are measured
# from: "deck" (her own frame), "ship" or "boat" (from its middle, the world's
# way round)], eased from each to the next; a "cut" begins afresh.
const SHOTS := [
	[0.0, Vector3(10.5, 1.9, 9.5), Vector3(1.0, 2.6, 0.5), "deck"],
	[6.6, Vector3(9.0, 2.2, 7.0), Vector3(0.0, 3.6, 0.0), "deck"],
	[12.5, Vector3(26.0, -4.0, 20.0), Vector3(0.0, 4.5, 0.0), "ship"],
	["cut"],
	[12.5, Vector3(10.0, 6.6, 1.0), Vector3(0.0, 2.2, -0.6), "deck"],
	[17.0, Vector3(7.4, 5.4, -6.4), Vector3(0.0, 2.2, -1.6), "deck"],
	[21.0, Vector3(7.0, 5.2, -9.5), Vector3(0.0, 2.2, -1.0), "deck"],
	["cut"],
	[36.5, Vector3(4.6, 3.1, 4.9), Vector3(-0.6, 1.7, 0.0), "boat"],
	[43.0, Vector3(1.6, 1.9, 8.2), Vector3(-0.5, 3.2, 0.0), "boat"],
	["cut"],
	[43.0, Vector3(24.0, 9.0, 26.0), Vector3(0.0, 3.4, 0.0), "ship"],
	[51.5, Vector3(34.0, 12.0, 62.0), Vector3(0.0, 3.0, 0.0), "ship"],
]
const SAYS := [
	[0.8, 6.2, "The airship lies outside Coldrun's Water Gate. A latecomer runs up and comes aboard."],
	[7.5, 12.0, "Tamsin has the wheel."],
	[13.0, 20.5, "Everyone aboard walks her deck in her own frame: she climbs and turns, and nobody is dragged."],
	[21.5, 27.0, "Aboard, through your own camera."],
	[29.0, 36.0, "The view turns with the ship. Run, jump, climb the cargo, go into the cabin."],
	[37.0, 42.6, "Out in the bay, six to a rowboat."],
	[44.0, 50.5, "Nine seats, twelve aboard."],
]


# Somebody aboard, as a server would have them.
class Hand extends RefCounted:
	var id := 0
	var seat := ASHORE
	var body := DeckWalk.Body.new()
	var facing := 0.0
	var to_do: Array = []
	var at_do := 0
	var since := 0.0
	var leapt := false
	var pose := "standing"
	var seq := 0
	var told := Vector3.INF
	var told_facing := INF
	# Ashore: where in the world, and where to.
	var on_ground := Vector3.ZERO


var _out := "user://film"
var _from := 0.0
var _to := SECS
var _stills := false
var _clock := 0.0
var _t0 := 0.0
var _net: Node
var _vehicles: Node
var _player: CharacterBody3D
var _world: VehicleStep.World
var _kind: Dictionary
var _deck: DeckWalk
var _ship := VehicleDefinitions.ID_BASE + 1
var _pos := Vector3.ZERO
var _yaw := BERTH_YAW
var _seq := 0
var _boat := VehicleDefinitions.ID_BASE + 2
var _boat_kind: Dictionary
var _boat_pos := Vector3.ZERO
var _boat_yaw := 0.0
var _next_tick := 0.0
var _hands: Array[Hand] = []
var _late: Hand
var _mine := Hand.new()
# The Move the local player last sent, as the server holds it.
var _dir := Vector3.ZERO
var _jump := false
var _was_jump := false
var _taken := 0
var _camera: Camera3D
var _says: Label


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		var next := args[i + 1] if i + 1 < args.size() else ""
		match args[i]:
			"--out": _out = next
			"--from": _from = float(next)
			"--to": _to = float(next)
			"--stills": _stills = true
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _process(delta: float) -> bool:
	_clock += delta
	return false


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	DisplayServer.window_set_size(SIZE)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var scene := (load(WORLD_SCENE) as PackedScene).instantiate()
	scene.set_script(null)
	for skip in SKIP_NODES:
		var node := scene.get_node_or_null(skip)
		if node != null:
			scene.remove_child(node)
			node.free()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	_set_the_hour()

	_kind = VehicleDefinitions.kind("airship")
	_deck = DeckWalk.of(_kind)
	_world = VehicleStep.zone_world(scene.get_node("TerrainMesh"), ZoneObstacles.load_file())
	_net = root.get_node("/root/Net")
	_vehicles = root.get_node("/root/RemoteVehicleManager")
	# The vehicles are drawn by the film's own count of frames: a picture
	# takes far longer to save than a frame is worth, and by the wall clock
	# the ship would go as far in each as the saving took.
	_vehicles.clock_source = func() -> float: return _clock
	root.get_node("/root/PlayerStats").race = "Gnome"
	_net._player_id = ME
	_net._move_sequence = 0
	_net._state = _net.State.CONNECTED_APP
	_net.set_is_gm(false)
	_net.move_sent.connect(_hear)
	_player = load(PLAYER_SCENE).instantiate()
	scene.add_child(_player)

	_camera = Camera3D.new()
	_camera.far = 9000.0
	_camera.fov = 55.0
	root.add_child(_camera)
	_camera.make_current()
	_says = _caption()

	_pos = Vector3(BERTH.x, 0.0, BERTH.y)
	_pos.y = VehicleStep.hull_floor(_world, _kind, Vector3(BERTH.x, 200.0, BERTH.y), _yaw)
	_player._on_world_position(ME, _pos + Vector3(20.0, 0.0, 0.0), Vector3.ZERO, 0.0, 0)
	await process_frame
	_net.world_vehicle_spawn.emit(_ship, "airship", 21, _pos, _yaw)
	for c in CREW:
		_hands.append(_come_aboard(c))
	_late = Hand.new()
	_late.id = LATE[0]
	_late.to_do = LATE[4]
	var begins := VehicleDefinitions.to_world(_pos, _yaw, LATE[2].x, LATE[2].y)
	_late.on_ground = Vector3(begins.x, _world.support(begins.x, begins.y, 200.0), begins.y)
	_net.world_entity_spawn.emit(_late.id, LATE[1], "Gnome", "Bard", 5, _late.on_ground, 0.0)
	_hands.append(_late)
	_launch_the_boat()
	_dress_everyone()
	_mine.id = ME
	_mine.seat = DECK
	_mine.body.pos = MINE_AT
	_mine.to_do = MINE
	_net.world_player_aboard.emit(ME, _ship, DECK, MINE_AT, 0.0)

	# Everything settles with the clock of the film standing at 0.
	_t0 = INF
	_next_tick = _clock
	for i in SETTLE:
		await process_frame
		_tick_to(_clock)
		_shoot_from(0.0)
	_t0 = _clock
	var n := 0
	var last_still := -INF
	while _clock - _t0 < _to:
		await process_frame
		_tick_to(_clock)
		var t := _clock - _t0
		_play_mine(t)
		_shoot_from(t)
		_say(t)
		if t < _from or (_stills and t - last_still < 2.0):
			continue
		last_still = t
		await RenderingServer.frame_post_draw
		n += 1
		root.get_texture().get_image().save_jpg(_out.path_join("f_%05d.jpg" % n), JPG_QUALITY)
	print("%d pictures in %s; she ended at %s" % [n, _out, _pos])
	quit(0)


func _set_the_hour() -> void:
	var clock := root.get_node("/root/TimeOfDay")
	clock.paused = true
	clock.time_of_day = HOUR / 24.0
	clock._find_world_nodes()
	clock._apply()


func _caption() -> Label:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.offset_bottom = -26.0
	label.add_theme_font_size_override("font_size", 23)
	label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.92))
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.09, 0.9))
	label.add_theme_constant_override("outline_size", 7)
	layer.add_child(label)
	return label


func _say(t: float) -> void:
	_says.text = ""
	for s in SAYS:
		if t >= s[0] and t < s[1]:
			_says.text = s[2]
			_says.modulate.a = clampf(minf(t - s[0], s[1] - t) * 2.5, 0.0, 1.0)


# â”€â”€ The server's side â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

func _come_aboard(c: Array) -> Hand:
	var h := Hand.new()
	h.id = c[0]
	h.to_do = c[3]
	_net.world_entity_spawn.emit(h.id, c[1], "Gnome", "Bard", 5, _pos, 0.0)
	if c[2] is Vector3:
		h.seat = DECK
		h.body.pos = c[2]
		_net.world_player_aboard.emit(h.id, _ship, DECK, h.body.pos, 0.0)
	else:
		h.seat = c[2]
		_net.world_player_aboard.emit(h.id, _ship, h.seat, Vector3.ZERO, 0.0)
	return h


func _hear(sequence: int, direction: Vector3, jumping: bool, yaw: float, _crouching: bool, frame: int) -> void:
	_taken = sequence
	if frame != 2:
		_dir = Vector3.ZERO
		return
	_dir = direction
	_mine.facing = yaw
	if jumping and not _was_jump:
		_jump = true
	_was_jump = jumping


func _tick_to(now: float) -> void:
	while _next_tick <= now:
		_next_tick += TICK
		var t := maxf(_next_tick - _t0, 0.0) if is_finite(_t0) else 0.0
		_helm(t)
		_row(t)
		for h in _hands:
			_step(h, t)
		_deck.step(_mine.body, _dir.x * RUN * TICK, _dir.z * RUN * TICK, _jump, TICK)
		_jump = false
		_net.world_passenger_position.emit(ME, _ship, _mine.body.pos, _mine.facing, _taken)


# The helm: toward the course's next mark, the way her bow points.
func _helm(t: float) -> void:
	if t >= LIFTS_AT:
		var leg: Array = COURSE[0]
		for l in COURSE:
			if t >= l[0]:
				leg = l
		var to := (leg[1] as Vector2) - Vector2(_pos.x, _pos.z)
		var want := atan2(-to.x, -to.y)
		var off := absf(wrapf(want - _yaw, -PI, PI))
		var ahead := clampf(1.25 - off, 0.25, 1.0) * clampf((t - LIFTS_AT) / 3.0, 0.0, 1.0)
		var up := clampf((float(leg[2]) - _pos.y) / 12.0, -0.35, 0.5) * clampf((t - LIFTS_AT) / 1.5, 0.0, 1.0)
		var dir := Vector3(-sin(_yaw) * ahead, up, -cos(_yaw) * ahead)
		var got := VehicleStep.step_air(_world, _kind, _pos, _yaw, dir, want, TICK)
		_pos = got[0]
		_yaw = got[1]
	_seq += 1
	_net.world_vehicle_position.emit(_ship, _pos, _yaw, _seq, 0)


# The rowboat, afloat where it lies with everyone in it.
func _launch_the_boat() -> void:
	_boat_kind = VehicleDefinitions.kind("rowboat")
	var way := BOAT_TO - BOAT_AT
	_boat_yaw = atan2(-way.x, -way.y)
	var afloat := VehicleStep.afloat_at(_world, _boat_kind, Vector3(BOAT_AT.x, 0.0, BOAT_AT.y), _boat_yaw)
	if afloat.is_empty():
		push_error("film_vehicles: no water for the rowboat at %s" % BOAT_AT)
		quit(1)
		return
	_boat_pos = afloat[0]
	_net.world_vehicle_spawn.emit(_boat, "rowboat", ROWERS[0][0], _boat_pos, _boat_yaw)
	for n in ROWERS.size():
		_net.world_entity_spawn.emit(ROWERS[n][0], ROWERS[n][1], "Gnome", "Bard", 5, _boat_pos, 0.0)
		_net.world_player_aboard.emit(ROWERS[n][0], _boat, n, Vector3.ZERO, 0.0)


func _row(t: float) -> void:
	if t >= BOAT_SETS_OFF:
		var way := (BOAT_TO - BOAT_AT).normalized() * clampf((t - BOAT_SETS_OFF) / 1.5, 0.0, 1.0)
		var got := VehicleStep.step_water(_world, _boat_kind, _boat_pos, _boat_yaw, Vector3(way.x, 0.0, way.y), _boat_yaw, TICK)
		_boat_pos = got[0]
		_boat_yaw = got[1]
	_net.world_vehicle_position.emit(_boat, _boat_pos, _boat_yaw, _seq, 0)


# A colour for everybody, and no names over their heads.
func _dress_everyone() -> void:
	var bodies: Array = CREW.map(func(c: Array) -> Node: return _body(c[0]))
	bodies.append(_body(_late.id))
	bodies.append(_player)
	bodies.append_array(ROWERS.map(func(r: Array) -> Node: return _body(r[0])))
	for i in bodies.size():
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = COLOURS[i % COLOURS.size()]
		cloth.roughness = 0.9
		for mi: MeshInstance3D in bodies[i].find_children("*", "MeshInstance3D", true, false):
			mi.material_override = cloth
		for label: Label3D in bodies[i].find_children("*", "Label3D", true, false):
			label.visible = false


func _body(id: int) -> Node:
	return root.get_node("/root/RemotePlayerManager").get_by_id(id)


# One tick of somebody aboard, or running up to come aboard.
func _step(h: Hand, t: float) -> void:
	if h.seat == ASHORE:
		_run_up(h, t)
		return
	if h.to_do.is_empty():
		return
	var what: Array = h.to_do[h.at_do]
	h.since += TICK
	var dir := Vector2.ZERO
	var jump := false
	var pose := "standing"
	var done := false
	if h.seat != DECK and what[0] != "seat" and what[0] != "wait":
		# Up out of the seat, onto the deck before it.
		var s := VehicleDefinitions.seat_local(_kind, h.seat)
		h.seat = DECK
		h.body = DeckWalk.Body.new()
		h.body.pos = Vector3(s.x * 0.55, _deck.floor_y, s.z + 0.05)
		h.facing = PI * 0.5 if s.x > 0.0 else -PI * 0.5
		_net.world_player_aboard.emit(h.id, _ship, DECK, h.body.pos, h.facing)
	match what[0]:
		"to", "leap":
			var to := Vector2(what[1] - h.body.pos.x, what[2] - h.body.pos.z)
			dir = to.limit_length(RUN * TICK)
			if what[0] == "leap" and not h.leapt:
				jump = true
				h.leapt = true
			if to.length() > 0.02:
				_turn(h, atan2(-to.x, -to.y))
			done = to.length() < 0.06 and not h.body.airborne
			# (A thing in the way is run along, not at for ever.)
			done = done or h.since > 2.5
		"wait":
			done = h.since >= float(what[1])
		"face":
			_turn(h, deg_to_rad(what[1]))
			done = absf(wrapf(deg_to_rad(what[1]) - h.facing, -PI, PI)) < 0.02
		"sit":
			pose = "sitting"
			done = h.since >= float(what[1])
		"seat":
			if h.seat == DECK:
				h.seat = what[1]
				_net.world_player_aboard.emit(h.id, _ship, h.seat, Vector3.ZERO, 0.0)
			done = h.since >= float(what[2])
	if h.seat == DECK:
		if _deck.step(h.body, dir.x, dir.y, jump, TICK):
			_net.world_player_jumped.emit(h.id)
		_tell(h)
		if pose != h.pose:
			h.pose = pose
			_net.world_player_pose.emit(h.id, pose)
	if done:
		h.at_do = (h.at_do + 1) % h.to_do.size()
		h.since = 0.0
		h.leapt = false


func _tell(h: Hand) -> void:
	h.seq += 1
	if h.body.pos.is_equal_approx(h.told) and is_equal_approx(h.facing, h.told_facing) and h.seq % 10 != 0:
		return
	h.told = h.body.pos
	h.told_facing = h.facing
	_net.world_passenger_position.emit(h.id, _ship, h.body.pos, h.facing, h.seq)


func _turn(h: Hand, to: float) -> void:
	h.facing = wrapf(h.facing + clampf(wrapf(to - h.facing, -PI, PI), -0.5, 0.5), -PI, PI)


# Somebody on the ground, running to the foot of her gangway.
func _run_up(h: Hand, t: float) -> void:
	h.seq += 1
	var g: Array = VehicleDefinitions.deck_of(_kind)["gangways"][0]
	var foot := VehicleDefinitions.to_world(_pos, _yaw, g[2] + 0.4, g[3])
	var to := foot - Vector2(h.on_ground.x, h.on_ground.z)
	var vel := Vector3.ZERO
	if t >= LATE_SETS_OFF:
		if to.length() < 0.1:
			h.seat = DECK
			h.body.pos = LATE[3]
			h.facing = PI * 0.5
			_net.world_player_aboard.emit(h.id, _ship, DECK, h.body.pos, h.facing)
			return
		var step := to.limit_length(RUN * TICK)
		h.on_ground.x += step.x
		h.on_ground.z += step.y
		h.on_ground.y = _world.support(h.on_ground.x, h.on_ground.z, h.on_ground.y + 0.5)
		vel = Vector3(step.x, 0.0, step.y) / TICK
	h.facing = atan2(-to.x, -to.y)
	_net.world_position.emit(h.id, h.on_ground, vel, h.facing, h.seq)


# â”€â”€ The local player â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

# Holds the keys that take the local body through what it has to do: its own
# script walks it, from Input, as for anybody at the keyboard.
func _play_mine(t: float) -> void:
	if t < MINE_FROM - 0.4 or t > MINE_TO:
		_let_go()
		return
	var ship: Node3D = _vehicles.get_vehicle(_ship)
	var flat := VehicleDefinitions.to_local(ship.global_position, ship.rotation.y, _player.global_position.x, _player.global_position.z)
	var delta := get_root().get_process_delta_time()
	_mine.since += delta
	if _mine.at_do >= _mine.to_do.size():
		_let_go()
		return
	var what: Array = _mine.to_do[_mine.at_do]
	var done := false
	if what[0] == "wait":
		_let_go()
		done = _mine.since >= float(what[1])
	else:
		var to := Vector2(what[1], what[2]) - flat
		var want := wrapf(ship.rotation.y + atan2(-to.x, -to.y), -PI, PI)
		var off := wrapf(want - _player.rotation.y, -PI, PI)
		# The mouse comes round as a hand moves it, and the run waits for it.
		_player.rotation.y = wrapf(_player.rotation.y + off * (1.0 - exp(-7.0 * delta)), -PI, PI)
		if absf(off) < 0.6:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		if what[0] == "leap" and _mine.since < 0.2 and not _mine.leapt:
			Input.action_press("jump")
			_mine.leapt = true
		elif Input.is_action_pressed("jump") and _mine.since > 0.25:
			Input.action_release("jump")
		done = to.length() < 0.3 or _mine.since > 3.0
	if done:
		_mine.at_do += 1
		_mine.since = 0.0
		_mine.leapt = false


func _let_go() -> void:
	for a in ["move_forward", "jump"]:
		if Input.is_action_pressed(a):
			Input.action_release(a)


# â”€â”€ The camera â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

func _shoot_from(t: float) -> void:
	if t >= MINE_FROM and t < MINE_TO:
		if not _player.camera.current:
			_player.camera.make_current()
		return
	if not _camera.current:
		_camera.make_current()
	if _vehicles.get_vehicle(_ship) == null or _vehicles.get_vehicle(_boat) == null:
		return
	# The last place the film has come to, and the next one, short of a cut.
	var k := 0
	for i in SHOTS.size():
		if SHOTS[i].size() > 1 and float(SHOTS[i][0]) <= t:
			k = i
	var a: Array = SHOTS[k]
	var b: Array = SHOTS[k + 1] if k + 1 < SHOTS.size() and SHOTS[k + 1].size() > 1 else []
	var eye := _seen_from(a, 1)
	var at := _seen_from(a, 2)
	if not b.is_empty():
		var f := smoothstep(0.0, 1.0, clampf((t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.01), 0.0, 1.0))
		eye = eye.lerp(_seen_from(b, 1), f)
		at = at.lerp(_seen_from(b, 2), f)
	eye.y = maxf(eye.y, _world.support(eye.x, eye.z, 200.0) + 1.2)
	_camera.global_position = eye
	_camera.look_at(at)


func _seen_from(shot: Array, which: int) -> Vector3:
	var p: Vector3 = shot[which]
	var from: Node3D = _vehicles.get_vehicle(_boat if shot[3] == "boat" else _ship)
	if shot[3] == "deck":
		return VehicleDefinitions.place_world(p, from.global_position, from.rotation.y)
	return from.global_position + p
