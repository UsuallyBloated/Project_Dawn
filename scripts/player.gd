extends CharacterBody3D
class_name PlayerCharacter

const SPEED = 5.0
const CROUCH_SPEED = 2.5
const GRAVITY = -20.0
const JUMP_VELOCITY = 7.0
# The floor the body keeps (its snap down to it) and the steepest slope it
# walks. The server's fall model carries the same numbers with GRAVITY
# (crates/projectdawn-server/src/world/fall.rs), held in lockstep by
# tools/check_constant_lockstep.gd: it decides where a body leaves the ground
# and what the landing costs; the body here only draws the fall.
const FLOOR_MAX_ANGLE_DEG = 55.0
const FLOOR_SNAP_LENGTH = 0.5
# GM flight (docs/design/handoff_gm_flight.md): Minecraft's Creative-mode
# movement for geometry tests. The server flies the body (its `fly <m/s>`
# command on the GM line, the vertical on the Move's direction); these five
# are its numbers, held in lockstep by tools/check_constant_lockstep.gd, so the
# body here predicts what the server will do and no more.
const DEFAULT_FLY_SPEED = 25.0
const MIN_FLY_SPEED = 1.0
const MAX_FLY_SPEED = 100.0
const FLY_BOOST = 2.0
const FLY_CEILING = 1000.0
# Two jump presses this close together toggle flight (Minecraft's gesture).
const FLY_DOUBLE_TAP_SECS = 0.3
# Vehicles (docs/design/vehicles.md): how often a body aboard one asks to get
# off while the key is held. The server's answer, not the key, sets it down.
const DISEMBARK_ASK_SECS = 0.5
# The body's frame step (_process, which flies it) runs ahead of every node at
# the default priority 0. Net is one of those: an autoload, so otherwise first
# in the frame, and its frame step is what puts queued messages on the wire. A
# flight Move queued after it would wait a whole rendered frame to leave.
const FRAME_STEP_PRIORITY = -1
const MOUSE_SENSITIVITY = 0.003
# Pixels the cursor must travel with the left button held before a click turns
# into a camera-orbit drag. Below this, a left press is a target-select click.
const CAMERA_DRAG_THRESHOLD = 6.0
# How fast (per second) the camera swings back behind the body after a left-drag
# look-around, once you steer or move. exp-based so it's framerate-stable.
const CAM_YAW_RECENTER_RATE = 12.0
const THIRD_PERSON_DISTANCE = 3.0
const ZOOM_STEP = 0.5
const ZOOM_MIN = 0.0   # 0 lets the wheel scroll all the way into first person
const ZOOM_MAX = 10.0
# F9 view cycle: first-person → close → far. Below FIRST_PERSON_HIDE_DIST the
# own capsule is hidden so the camera (parked at head height) isn't inside it.
const VIEW_PRESETS := [0.0, THIRD_PERSON_DISTANCE, 7.0]
# The camera's arm feels its way with a small ball of this radius. Godot's
# default (a cast of the camera's own near-plane shape) slips through a thin
# wall at about one angle in 1,300 and shows the outside of the room; the ball
# slipped none of the 86,400 tools/probe_town.gd swings it through. It also
# holds the lens this far off a wall, so a wall's edge is never looked through.
const CAMERA_ARM_RADIUS := 0.3
const FIRST_PERSON_HIDE_DIST = 0.6
const STAND_HEIGHT = 2.0
const CROUCH_HEIGHT = 1.0
const STAND_CAMERA_Y = 1.6
const CROUCH_CAMERA_Y = 0.7

# Track 2 — server-authoritative movement reconciliation.
# When a Position broadcast arrives:
#   - Filter to own player ID; ignore others (Track 3 handles those).
#   - Drop out-of-order packets (channel 1 is Unreliable).
#   - First broadcast: snap unconditionally — server's DB-loaded spawn may
#     differ from world.tscn's local spawn point.
#   - Else: snap if horizontal divergence > SERVER_SNAP_THRESHOLD, otherwise
#     update _server_pos_target and lerp toward it each physics tick.
# The server runs its own fall off its own ground (fall.rs) and judges the
# landing; the body here keeps its own gravity to draw itself, so Y is never
# reconciled: X/Z only, the two agreeing by sharing the floor numbers above.
const SERVER_SNAP_THRESHOLD := 1.0  # metres
# Time-based smoothing rate. Per-frame factor is computed as
# `1.0 - exp(-RATE * delta)` so closure speed is consistent across framerates.
# 17.3 /sec ≈ 95% convergence in ~167ms (matches the original 0.25-per-frame
# feel at 60 fps, but stays stable when frame rate dips).
const SERVER_LERP_RATE := 17.3
# Which floor of a house the body is on. The check above is of the ground plan,
# and the rooms of a house lie one over another: a body that lost its footing
# on a stair the server kept it on would go on through the room below. Both
# heights still (LEVEL_STILL) and this far apart (LEVEL_APART) for this many
# Positions running (LEVEL_WORDS, a quarter of a second), the server's holds.
const LEVEL_APART := 0.6
const LEVEL_STILL := 0.05
const LEVEL_WORDS := 5
# How fast (metres a second) a body set down on the ground from a step feels for
# it, until its collider has found the floor.
const SETTLE_SPEED := 1.0

# Online the server decides how fast you move: its RUN_SPEED (the same 5 m/s
# as SPEED) times the speed buffs, snare and encumbrance it applies itself
# (crates/projectdawn-server/src/world/mod.rs, RUN_SPEED). A Move's direction
# says only which way and how much of a run: full length to run, half to
# crouch. The local prediction below applies the same buffs and encumbrance so
# the two agree; it never tells the server a speed.

# Throttle Move sends to the server's 20 Hz tick rate. The server applies a
# fixed TICK_DT (50ms) of integration per accepted Move, so sending faster
# than server-tick scales effective server speed by (client_send_rate /
# server_tick_rate). At 60 fps unthrottled that runs the server 3× ahead of
# the client and looks like rubber-banding. 50ms == one server tick.
const MOVE_SEND_INTERVAL := 0.05

# A jump begun since the last Move went out. Latched here because Moves are
# throttled to the server tick: the jump rides the NEXT Move's `jumping`
# flag, once, however many frames pass before it is sent. The server relays
# it to the players who can see us as a one-shot and moves nobody for it.
var _jump_pending := false

# GM flight. `is_flying` is the client's copy of the server's flight state: set
# by this body's own request (`start_flight` / `stop_flight` send the GM line),
# and cleared by anything the server does to the body (a Teleport, a death),
# which is what keeps the two in step without a confirmation message.
var is_flying := false
var fly_speed: float = DEFAULT_FLY_SPEED
var _fly_recon := FlyReconciler.new()
# The body's flight velocity (m/s), eased toward what the keys ask for
# (scripts/fly_glide.gd).
var _fly_vel := Vector3.ZERO
var _last_jump_tap_at: float = -1.0
signal flight_changed(flying: bool, speed: float)
# Vehicles (docs/design/vehicles.md): the vehicle this body is aboard (0 on
# foot) and its seat (-1 on foot, ON_DECK on a ship's deck), as the server says
# (RemoteVehicleManager relays its `player_aboard`). Aboard, the body is where
# its seat is, or where it has walked to on the deck: the vehicle's node puts
# it there each frame. At the helm (seat 0) this body's keys fly the vehicle,
# predicted by `_driver` over `_vehicle_world`. On a deck they walk it about,
# predicted by `_walker` in the deck's own frame.
var aboard_vehicle := 0
var aboard_seat := -1
var _driver: VehicleDriver = null
var _vehicle_world: VehicleStep.World = null
var _walker: DeckWalker = null
# The way the vehicle was drawn heading when it last carried this body (NAN
# before it has).
var _carried_heading := NAN
# A walking key gets a passenger up out of a seat on a deck: one pressed since
# the seat was taken, not the one still held from walking to it.
var _keys_let_go := false
var _up_asked_at := -INF
var _disembark_asked_at := -INF
# A one-seat vehicle held down onto the floor asked to land already: it asks
# once for each time it is held down there, not for as long as the key is held.
var _landing_asked := false
signal aboard_changed(aboard: bool)

# Swimming (docs/design/water_and_swimming.md, slice 1). The server carries a
# body in swimming-depth water between the bed and the floating height
# (world/water.rs); this body predicts the same and is pulled to the server's
# word, depth included. FLOAT_DRAFT is how far under the surface a floating
# body's feet ride (its head is out; shallower water is waded), held to the
# server's by tools/check_constant_lockstep.gd. A swimmer's speed is a share
# of its run speed that rises with its Swimming skill (UtilitySkills, as the
# server holds it: 35% with none, 70% with all of it).
const FLOAT_DRAFT := ZoneLayout.FLOAT_DRAFT
# How far over the floating height a body may be and still be taken for one in
# the water (the server's SWIM_ENTER_SLACK).
const SWIM_ENTER_SLACK := 0.05
# Ground rising in front of a swimmer steeper than this is a wall in the water
# as it is out of it (the server's SLOPE_LIMIT_DEG, terrain.rs).
const SWIM_BANK_LIMIT_DEG := 60.0
# Whether this body is in swimming-depth water this frame (afloat or under).
var is_swimming := false
signal swimming_changed(swimming: bool)
# The swimmer's velocity (m/s), eased toward what the keys ask for
# (scripts/swim_glide.gd): a body in the water gathers way and drifts to a
# stop. The server knows none of it; each Move carries where the ease goes.
var _swim_vel := Vector3.ZERO

enum PlayerState { STANDING, CROUCHING, SITTING }

var state := PlayerState.STANDING
var is_crouching: bool:
	get: return state == PlayerState.CROUCHING

var is_camera_active := false
# Left-drag camera orbit (EQ left-mouse look-around): swing the camera around
# the body without turning the body. Engaged only after the cursor drags past
# CAMERA_DRAG_THRESHOLD, so a plain left-click still selects a target.
var is_look_active := false
# Sticky mouselook (EQ F12): a latched equivalent of holding the right button,
# so you can steer with the mouse hands-free. Suspended while a text field is
# focused so the cursor frees up for typing; re-engages when you close it.
var _mouselook_toggled := false
var _lmb_was_down := false
var _lmb_tracking := false          # left press began over the 3D world (eligible to click/drag)
var _lmb_dragged := false           # this hold crossed the drag threshold
var _lmb_press_screen: Vector2i = Vector2i.ZERO
# Right-button tap detection, mirroring the left-button set above. A right TAP
# (released under the drag threshold) is the world-interact verb — mine, loot,
# talk, bank — while a right DRAG stays the camera. Motion is accumulated from
# relative mouse events because the cursor is parked while captured, so screen
# positions can't measure a drag the way the left button's do.
var _rmb_was_down := false
var _rmb_tap_candidate := false     # press began over the 3D world, single-button
var _rmb_motion := 0.0              # relative motion accumulated during the hold
var _rmb_press_vp: Vector2 = Vector2.ZERO   # viewport pos at press, for the interact ray
# Camera pitch (both drag modes) and yaw offset behind the body (left-drag
# only). Held as explicit Euler components so re-centering can't accumulate roll.
var _cam_pitch: float = 0.0
var _cam_yaw: float = 0.0
# Autorun (EQ `\`): latched run-forward, cancelled by tapping back or re-pressing.
var _autorun := false
# F9 view-cycle index into VIEW_PRESETS; starts at close third-person (3.0).
var _view_index := 1
# Cursor position when camera mode last engaged, in screen coordinates.
# MOUSE_MODE_CAPTURED parks the cursor at the window centre and Godot's
# Input.warp_mouse + Viewport.get_mouse_position pair applies different
# transforms (canvas vs window), causing a small constant offset on
# round-trip. DisplayServer's get/warp pair is in raw screen coords —
# no transforms — so the restore lands exactly where the capture happened.
var _cursor_before_camera: Vector2i = Vector2i.ZERO
var _heading_train_accum: float = 0.0

# Track 2 — server-authoritative movement state.
var _server_pos_target: Vector3 = Vector3.ZERO
# What stands on the ground (trees, rocks, walls): the zone's obstacle data
# and the server's own rule for it, run on this body so it stops where the
# server will stop it. Null when the data did not load.
var _obstacles: ZoneObstacles
# Whether the body stands on the top of a standable piece of scenery (a step,
# a deck, a bridge: docs/design/standing_on_scenery.md). No scenery is a
# physics body (invariant L2), so the collider never stands it there: the
# frame's deck step below does, by the server's rule (`stand_top`).
var _on_deck := false
# Whether it was set down on the ground off a step this frame, and its collider
# has yet to meet it there (`_deck_step`).
var _settling := false
# How far over its feet the body is drawn and looked from: its way up a stair
# made a ramp (scripts/step_ease.gd).
var _step_lag := 0.0
var _camera_base_y := STAND_CAMERA_Y
var _visual_pose_y := 1.0
# The server's height and the body's at the last Position, and for how many of
# them running the two have stood still on different floors (`_watch_level`).
var _level_server := INF
var _level_own := INF
var _level_words := 0
var _last_server_seq: int = -1
var _received_first_pos: bool = false
var _move_send_accum: float = 0.0
# How many server ticks went by up to the last Move that was due: more than one
# when a frame took longer than a tick.
var _ticks_due := 1
# The direction the body last worked out for its Move: on foot each physics
# step's (sent or not: one goes out per server tick), aboard a vehicle the one
# that went out. Kept so the probes can read the body's own Moves
# (tools/probe_swimming.gd swims a model server on them; tools/probe_vehicles.gd
# holds a passenger's to nothing).
var _move_dir := Vector3.ZERO
# Whether a text field has the keyboard, as the last physics step found it.
# The answer walks the whole scene tree (about a millisecond in the zone), so
# the frame step in flight reads this instead of asking again every frame.
var _text_focused: bool = false

signal state_changed(new_state: int)

# EQ death view (2026-09-23): no menu, no prompt — the camera pulls back
# and tilts down so you watch your own body while the respawn timer runs.
# Look-around stays live (the existing death lock keeps movement dead).
const DEATH_CAM_DISTANCE := 9.0
const DEATH_CAM_PITCH := -1.05
const DEATH_CAM_TWEEN_SECS := 1.6
var _pre_death_zoom: float = 0.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visual: MeshInstance3D = $Visual
# The race model's animator (scripts/race_animator.gd), told when the body
# jumps and lands; null for a race that keeps the capsule.
var _race_anim: RaceAnimator
# Seconds before a standing jump leaves the ground: a model with a wind-up
# bends its knees first (RaceAnimator.wind_up). Under 0 when none is running.
var _jump_windup := -1.0
# The pose drawn on the visual (`_draw_own_pose`) and the visual's standing
# height, the capsule's centre above the feet.
var _own_pose_drawn := "standing"
var _visual_base_y := 1.0

func _ready() -> void:
	# Swap the capsule for the local player's race model (no-op for races
	# without a custom model). Remote peers do the same from their own race.
	_race_anim = RaceModel.apply(visual, PlayerStats.race)
	_visual_base_y = visual.position.y
	_visual_pose_y = _visual_base_y
	process_priority = FRAME_STEP_PRIORITY
	_obstacles = ZoneObstacles.shared()
	# The camera stops at walls and buildings (zone_camera_blockers.gd): shapes
	# on a layer of their own that the spring arm reads and this body does not.
	ZoneCameraBlockers.ensure(get_tree().current_scene)
	spring_arm.collision_mask |= ZoneCameraBlockers.LAYER
	var feeler := SphereShape3D.new()
	feeler.radius = CAMERA_ARM_RADIUS
	spring_arm.shape = feeler
	# The arm never reads this body. Flight moves the body every rendered frame
	# and the physics space learns its new place only at its next step, so the
	# capsule left a step behind stood in the cast's way: from about 42 m/s up
	# the camera was pulled in to the head on a third of the frames or more
	# (tools/probe_flight_camera_arm.gd).
	spring_arm.add_excluded_object(get_rid())

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	spring_arm.spring_length = THIRD_PERSON_DISTANCE
	# Seed pitch/yaw from whatever the scene authored so the first drag doesn't snap.
	_cam_pitch = camera_pivot.rotation.x
	_cam_yaw = camera_pivot.rotation.y
	add_to_group("player")
	floor_snap_length = FLOOR_SNAP_LENGTH
	floor_max_angle = deg_to_rad(FLOOR_MAX_ANGLE_DEG)
	ChatWindowManager.visible = true
	PlayerDeath.player_died.connect(_on_death_camera)
	PlayerDeath.player_respawned.connect(_on_respawn_camera)
	Targeting.register_camera(camera)
	Targeting.register_player(self)
	Combat.register_player(self)
	Regen.register_player(self)
	Net.world_position.connect(_on_world_position)
	# Everything the server does to this body ends a flight (a respawn, a port,
	# a resurrection summon, a fling all arrive as a Teleport; a death as HP 0).
	Net.world_teleport.connect(_on_world_teleport)
	PlayerDeath.player_died.connect(_on_died_in_flight)
	PlayerDeath.player_died.connect(_on_died_model)
	PlayerDeath.player_respawned.connect(_on_respawned_model)
	Combat.player_swung.connect(_on_swung_model)
	Combat.player_shot.connect(_on_shot_model)
	Combat.auto_attack_toggled.connect(_on_auto_attack_model)
	Skills.skill_used.connect(_on_skill_used_model)
	Spells.casting_started.connect(_on_cast_begun_model)
	Spells.casting_cancelled.connect(_on_cast_broken_model)
	Spells.spell_cast.connect(_on_cast_released_model)
	RemoteVehicleManager.aboard_changed.connect(_on_aboard_changed)
	RemoteVehicleManager.vehicle_moved.connect(_on_vehicle_moved)
	RemoteVehicleManager.walked.connect(_on_walked)
	# A body made while its character is already aboard takes its seat at once.
	var me := Net.get_player_id()
	if RemoteVehicleManager.is_aboard(me):
		_on_aboard_changed(me, RemoteVehicleManager.vehicle_of(me), RemoteVehicleManager.seat_of(me))

func _exit_tree() -> void:
	Combat.unregister_player()
	Regen.unregister_player()
	Targeting.unregister_player()

# The body leaves the ground in a jump (a wind-up, if there was one, is done).
func _leave_ground(delta: float) -> void:
	_jump_windup = -1.0
	# Half a frame of gravity off the jump's speed, so every frame from here
	# moves the body at its average speed over that frame and the arc is the
	# exact parabola the server's jump takes (1.225 m at the top). At full
	# speed on this frame and the frame's end speed after, the body rose an
	# extra half frame of gravity every frame: 1.283 m at 60 Hz, a top in
	# between landed on here and refused there.
	velocity.y = JUMP_VELOCITY + GRAVITY * delta * 0.5
	# The server is told now, not at the press: it jumps the body on the Move
	# that carries the flag, so the two rise together after the wind-up.
	_jump_pending = true
	_on_deck = false
	_settling = false
	if _race_anim:
		_race_anim.jumped()


# A jump still winding up is called off (death, sitting down, the ground gone).
func _cancel_jump_windup() -> void:
	if _jump_windup < 0.0:
		return
	_jump_windup = -1.0
	if _race_anim:
		_race_anim.stop_actions()


func _enter_state(new_state: PlayerState) -> void:
	state = new_state
	if _race_anim:
		_race_anim.set_crouched(state == PlayerState.CROUCHING)
		_race_anim.set_seated(state == PlayerState.SITTING)
	var shape := collision_shape.shape as CapsuleShape3D
	match state:
		PlayerState.CROUCHING:
			shape.height = CROUCH_HEIGHT
			collision_shape.position.y = CROUCH_HEIGHT / 2.0
			_camera_base_y = CROUCH_CAMERA_Y
		_:
			shape.height = STAND_HEIGHT
			collision_shape.position.y = STAND_HEIGHT / 2.0
			_camera_base_y = STAND_CAMERA_Y
	camera_pivot.position.y = _camera_base_y + _step_lag
	state_changed.emit(state)

# A swimmer sits too, afloat or at any depth (Monsters and Memories allows
# it; the user, 2026-12-17): a caster meditates in the water, and with
# Enduring Breath under it. The seated body holds its depth, a current still
# carries it, and other players see it treading water (the Swimming pose).
func sit() -> void:
	if _refuse_sit_aboard():
		return
	if state != PlayerState.SITTING:
		_enter_state(PlayerState.SITTING)

# Nobody sits down in a vehicle's seat: it is a seat already (the server
# refuses it with the same line). On a deck a body sits as it does on the
# ground.
func _refuse_sit_aboard() -> bool:
	if not is_in_seat():
		return false
	CombatLog.add_line(Combat.ABOARD_LINE, CombatLog.MsgType.INFO)
	return true

func stand() -> void:
	if state != PlayerState.STANDING:
		_enter_state(PlayerState.STANDING)

func _input(event: InputEvent) -> void:
	# Mouse motion stays in `_input` so click-drag keeps working even when the
	# cursor crosses over UI panels. Right-drag turns the body; left-drag swings
	# the camera around a stationary body. Pitch is shared by both.
	if event is InputEventMouseMotion and (is_camera_active or is_look_active):
		var rel: Vector2 = event.relative
		if is_camera_active:
			_rmb_motion += rel.length()
		_cam_pitch = clamp(_cam_pitch - rel.y * MOUSE_SENSITIVITY, -PI / 2.0, PI / 2.0)
		if is_camera_active:
			rotate_y(-rel.x * MOUSE_SENSITIVITY)   # steer: camera follows, locked behind
		else:
			_cam_yaw -= rel.x * MOUSE_SENSITIVITY   # orbit: camera only, body unchanged
		_apply_camera_pivot()
		get_viewport().set_input_as_handled()

func _apply_camera_pivot() -> void:
	camera_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)

# Drives the three-state mouse rig (EQ-style): right-drag steers the body,
# left-drag orbits the camera, both buttons run forward. The F12 mouselook
# toggle latches the right-drag steer on hands-free. Polls hardware button
# state (not events) so it keeps working even when a UI panel eats the event.
# All gated so a drag that starts over UI never grabs the camera, and a plain
# left-click still falls through to target selection.
func _update_mouse_camera(chat_focused: bool) -> void:
	var rmb := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var lmb := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	# Latched mouselook acts like a held right button, but stands down while
	# typing so the mouse is free for the chat/UI underneath.
	var toggle_cam := _mouselook_toggled and not chat_focused

	# Right button (or the toggle) → body mouselook. Gate only fresh RMB presses
	# on UI; the toggle is an explicit command, so it engages regardless. While
	# held, let the cursor cross UI without dropping camera.
	var want_cam := rmb or toggle_cam
	if rmb and not toggle_cam and not is_camera_active:
		if get_viewport().gui_get_hovered_control() != null:
			want_cam = false
	is_camera_active = want_cam
	if is_camera_active:
		# RMB takes over from any in-progress left orbit.
		is_look_active = false
		_lmb_tracking = false

	# Right button edges: a TAP (no drag) is the world-interact verb; a drag is
	# the camera and is already handled above. The press position is recorded
	# before the capture block below parks the cursor, so the interact ray fires
	# from where the player actually clicked.
	if rmb and not _rmb_was_down:
		_rmb_press_vp = get_viewport().get_mouse_position()
		_rmb_motion = 0.0
		# Eligible only when: single-button (not the both-buttons run), not in
		# latched mouselook (no meaningful cursor), and not starting over UI.
		_rmb_tap_candidate = (
			not _mouselook_toggled and not lmb
			and get_viewport().gui_get_hovered_control() == null
		)
	elif not rmb and _rmb_was_down:
		if _rmb_tap_candidate and _rmb_motion <= CAMERA_DRAG_THRESHOLD:
			Targeting.interact_at(_rmb_press_vp)
		_rmb_tap_candidate = false
	elif rmb and lmb:
		# The left button joined mid-hold: that is the both-buttons run, not a
		# tap, even if the mouse never moved. Without this, a run started
		# right-button-first over an NPC, a corpse or a player interacted with
		# it on release.
		_rmb_tap_candidate = false
	_rmb_was_down = rmb

	# Left button edges: a click selects a target, a drag orbits the camera.
	if lmb and not _lmb_was_down:
		_lmb_press_screen = DisplayServer.mouse_get_position()
		var over_ui := get_viewport().gui_get_hovered_control() != null
		_lmb_tracking = not over_ui and not is_camera_active
		_lmb_dragged = false
	elif not lmb and _lmb_was_down:
		if is_look_active:
			is_look_active = false
		elif _lmb_tracking and not _lmb_dragged and not is_camera_active:
			Targeting.click_target(get_viewport().get_mouse_position())
		_lmb_tracking = false
		_lmb_dragged = false
	_lmb_was_down = lmb

	# Promote a held left press to an orbit once it drags past the threshold.
	if _lmb_tracking and not _lmb_dragged and not is_camera_active:
		var moved := Vector2(DisplayServer.mouse_get_position() - _lmb_press_screen).length()
		if moved > CAMERA_DRAG_THRESHOLD:
			_lmb_dragged = true
			is_look_active = true

	# Single owner of mouse_mode: capture while either drag is live, restore the
	# cursor (to where the drag began) when both end.
	var want_capture := is_camera_active or is_look_active
	if want_capture and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_cursor_before_camera = DisplayServer.mouse_get_position()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif not want_capture and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		DisplayServer.warp_mouse(_cursor_before_camera - get_window().position)

func _unhandled_input(event: InputEvent) -> void:
	# Wheel zoom: skip when the cursor is over any UI Control. Godot's
	# ScrollContainer scrolls on wheel but doesn't mark the event handled,
	# so without this gate the camera would zoom while the chat / test
	# panel / character window scrolled. `gui_get_hovered_control` returns
	# non-null whenever the cursor is over an interactive Control (windows
	# and HUD widgets), null when over the 3D world.
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if get_viewport().gui_get_hovered_control() != null:
				return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			spring_arm.spring_length = maxf(spring_arm.spring_length - ZOOM_STEP, ZOOM_MIN)
			_update_view_visibility()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			spring_arm.spring_length = minf(spring_arm.spring_length + ZOOM_STEP, ZOOM_MAX)
			_update_view_visibility()
			get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		# Two jump presses inside FLY_DOUBLE_TAP_SECS toggle a GM's flight; a
		# single press is the jump (or the climb, in flight) as before.
		if event.is_action("jump") and Net.is_gm():
			var now := Time.get_ticks_msec() / 1000.0
			if _last_jump_tap_at >= 0.0 and now - _last_jump_tap_at <= FLY_DOUBLE_TAP_SECS:
				_last_jump_tap_at = -1.0
				toggle_flight()
			else:
				_last_jump_tap_at = now
		if event.is_action("toggle_crouch"):
			if is_in_seat():
				pass  # a seat is a seat
			elif state == PlayerState.STANDING:
				_enter_state(PlayerState.CROUCHING)
			elif state == PlayerState.CROUCHING:
				_enter_state(PlayerState.STANDING)
		elif event.is_action("toggle_sit"):
			if is_in_seat():
				# Standing up out of a seat is getting off, or up onto the deck.
				rise_from_seat()
			elif state == PlayerState.STANDING:
				_enter_state(PlayerState.SITTING)
			elif state == PlayerState.SITTING:
				_enter_state(PlayerState.STANDING)
		elif event.is_action("toggle_mouselook"):
			_mouselook_toggled = not _mouselook_toggled
		elif event.is_action("toggle_autorun"):
			# (Not from a seat: nothing shows it latched there, and the body
			# ran off by itself the moment it got up or was set down.)
			if not is_in_seat():
				_autorun = not _autorun
		elif event.is_action("cycle_view"):
			_view_index = (_view_index + 1) % VIEW_PRESETS.size()
			spring_arm.spring_length = VIEW_PRESETS[_view_index]
			_update_view_visibility()

# Hide the own capsule once the camera is close enough to sit inside it
# (first person / heavy zoom-in). Shared by the F9 cycle and the wheel zoom so
# both keep the mesh state consistent.
func _update_view_visibility() -> void:
	visual.visible = spring_arm.spring_length >= FIRST_PERSON_HIDE_DIST

func _is_text_input_focused() -> bool:
	# Main-viewport focus (chat input, vendor qty field, etc.).
	var f := get_viewport().gui_get_focus_owner()
	if f != null and (f is LineEdit or f is TextEdit):
		return true
	# Sub-windows (Window nodes like the hotbar's Social / Macro editor)
	# have their own viewports and their own focus owner. Without
	# recursing, typing in those windows leaks to the player's movement
	# inputs (spacebar → jump while editing a macro line).
	return _viewport_has_text_focus(get_tree().root)

func _viewport_has_text_focus(vp: Viewport) -> bool:
	var f := vp.gui_get_focus_owner()
	if f != null and (f is LineEdit or f is TextEdit):
		return true
	return _scan_for_text_window(vp)

# Track 16.0 bug 5 — the previous walk only iterated direct children of
# the root viewport, so a Window parented deep (CanvasLayer → Hotbar →
# Window) was never reached and spacebar still jumped the character
# while typing a macro. Recurse through the entire subtree, checking
# each Window's own focus owner.
func _scan_for_text_window(node: Node) -> bool:
	for child in node.get_children():
		if child is Window:
			var inner := (child as Window).gui_get_focus_owner()
			if inner != null and (inner is LineEdit or inner is TextEdit):
				return true
		if _scan_for_text_window(child):
			return true
	return false

func _physics_process(delta: float) -> void:
	_text_focused = _is_text_input_focused()
	var chat_focused := _text_focused
	_update_mouse_camera(chat_focused)
	# Death lock, client half. The server already refuses Move while you are dead,
	# but local prediction still ran here: the body lurched on each keypress and
	# was then yanked back by the server's authoritative position, which read as a
	# twitching corpse (playtest 2026-08-12). Stop predicting and stop sending;
	# the camera stays live so you can look around while awaiting respawn.
	if PlayerDeath.is_dead:
		_swim_vel = Vector3.ZERO
		_keep_still(delta)
		return
	# Flight moves the body every rendered frame, in _process; aboard a
	# vehicle the body is where its seat is, and the vehicle's node puts it
	# there every rendered frame.
	if is_flying or is_aboard():
		_draw_lag(0.0)
		return
	# Both buttons held → run forward, steered by the right-button mouselook.
	var mouse_run := is_camera_active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

	# EQ rule: moving cancels your cast, client-side and immediately. Until now
	# NO deliberate cancel existed at all — the server's movement-during-cast
	# gate (>5 m) was the only thing that stopped a walking caster, and it
	# refuses the cast AFTER the mana was optimistically spent. Cancelling here
	# refunds instantly (Spells.cancel_cast) and matches what the corrected
	# server comment says the ideal client does.
	if Spells.is_casting() and not Spells.casting_is_song() and not chat_focused and (mouse_run or _autorun or
			Input.is_action_pressed("move_forward") or
			Input.is_action_pressed("move_left") or
			Input.is_action_pressed("move_backward") or
			Input.is_action_pressed("move_right") or
			Input.is_action_pressed("jump") or
			(is_swimming and Input.is_action_pressed("fly_down"))):
		Spells.cancel_cast()
		CombatLog.add_line("You stop casting.", CombatLog.MsgType.INFO)

	if state == PlayerState.SITTING:
		var moving := mouse_run or _autorun or (not chat_focused and (
			Input.is_action_pressed("move_forward") or
			Input.is_action_pressed("move_left") or
			Input.is_action_pressed("move_backward") or
			Input.is_action_pressed("move_right") or
			Input.is_action_pressed("jump") or
			(is_swimming and Input.is_action_pressed("fly_down"))
		))
		if moving:
			_enter_state(PlayerState.STANDING)
		elif is_swimming:
			# Seated in the water: the swim branch below holds it at its depth
			# with no keys held, and carries it on a current as the server does.
			_cancel_jump_windup()
		else:
			_keep_still(delta)
			return

	# In swimming-depth water the body is carried, not dropped: no gravity, no
	# jump, and the keys steer it in three dimensions (below).
	var terrain := _zone_terrain()
	var float_here := _float_height_at(terrain, global_position.x, global_position.z)
	var swimming := float_here > -INF and global_position.y <= float_here + SWIM_ENTER_SLACK
	if swimming != is_swimming:
		is_swimming = swimming
		swimming_changed.emit(swimming)
		if _race_anim:
			_race_anim.set_swimming(swimming)
		if swimming:
			# Walking down a bank or dropping in from above, the body comes to
			# rest at the floating height, or as near it as its head has room
			# for, as the server puts it there. The way it had along the ground
			# carries on into the water (the swim branch below cuts it to a
			# swimmer's speed); its fall does not.
			global_position.y = BodyFloor.rise_to(_obstacles,
				Vector2(global_position.x, global_position.z), global_position.y, float_here)
			_swim_vel = Vector3(velocity.x, 0.0, velocity.z)
			if state == PlayerState.CROUCHING:
				_enter_state(PlayerState.STANDING)
		else:
			# Out of the water (up a bank, or over an edge into a fall): the
			# glide ends with it, and the fall, if it is one, starts from rest.
			_swim_vel = Vector3.ZERO
			velocity.y = 0.0

	# Falls are the server's to judge (docs/design/server_fall_damage.md); the
	# client computes no fall damage. A swimmer is carried, not dropped: its
	# whole velocity is the glide's, set in the swim branch below.
	# The jump is the server's (it takes one only from a body standing on its
	# footing, the ground or a top); this body jumps with it, from the ground
	# or a deck, so the picture rises when the server's body does. Standing, a
	# model with a wind-up bends its knees first, and the jump, with the word of
	# it to the server, leaves as that ends (`_leave_ground`).
	var grounded := is_on_floor() or _on_deck or _settling
	var was_on_deck := _on_deck
	if swimming:
		_on_deck = false
		_settling = false
	elif grounded:
		if _jump_windup < 0.0 and not chat_focused and Input.is_action_pressed("jump") \
				and state != PlayerState.SITTING:
			_jump_windup = _race_anim.wind_up() if _race_anim else 0.0
			if _jump_windup <= 0.0:
				_leave_ground(delta)
		elif _on_deck:
			velocity.y = 0.0
		elif _settling and not is_on_floor():
			velocity.y = -SETTLE_SPEED
		else:
			velocity.y = maxf(velocity.y, 0.0)
	else:
		_cancel_jump_windup()   # off an edge while winding up: a fall, not a jump
		velocity.y += GRAVITY * delta

	var direction := Vector3.ZERO
	if not chat_focused:
		if Input.is_action_pressed("move_forward"):
			direction -= transform.basis.z
		if Input.is_action_pressed("move_backward"):
			direction += transform.basis.z
			_autorun = false   # tapping back cancels autorun (EQ behaviour)
		if Input.is_action_pressed("move_left"):
			direction -= transform.basis.x
		if Input.is_action_pressed("move_right"):
			direction += transform.basis.x
	# Mouse-run and autorun both work regardless of chat focus — they're latched
	# states / explicit gestures, not keys that could leak from typing.
	if mouse_run or _autorun:
		direction -= transform.basis.z

	# A wind-up runs out its time on the spot; stepping off during it jumps at once
	# (a body that slips into the water meanwhile does not: the server takes no
	# jump from a swimmer).
	if _jump_windup >= 0.0:
		_jump_windup -= delta
		if swimming:
			_cancel_jump_windup()
		elif _jump_windup <= 0.0 or direction != Vector3.ZERO:
			_leave_ground(delta)

	var base_speed := CROUCH_SPEED if state == PlayerState.CROUCHING else SPEED
	# The local prediction of the server's speed (`_run_speed`).
	var current_speed := _run_speed(base_speed)
	# What goes to the server as this body's direction: on foot, the horizontal
	# heading scaled by how much of a run it is (a crouch is half); swimming,
	# the whole three-dimensional heading.
	var server_dir := Vector3.ZERO
	# How far the glide carries a swimmer this frame (the swim branch sets it).
	var swim_move := Vector3.ZERO
	if swimming:
		# Swim where you look (EverQuest's and WoW's way): forward follows the
		# camera's pitch, so looking down and pressing forward dives; strafing
		# stays level; the jump key rises and the down key dives, whatever the
		# camera is doing (held together they cancel). A swimmer moves at a
		# share of its run speed, snare and load included, as the server has it.
		var along := direction.dot(-transform.basis.z)
		var across := direction.dot(transform.basis.x)
		var swim_dir := -transform.basis.z * along * cos(_cam_pitch) \
				+ Vector3.UP * along * sin(_cam_pitch) \
				+ transform.basis.x * across
		if not chat_focused:
			if Input.is_action_pressed("jump"):
				swim_dir += Vector3.UP
			if Input.is_action_pressed("fly_down"):
				swim_dir += Vector3.DOWN
		if swim_dir.length() > 1.0:
			swim_dir = swim_dir.normalized()
		var swim_speed := _run_speed() * UtilitySkills.swim_speed_share()
		var swim_target := swim_dir * swim_speed
		# The body gathers way and drifts to a stop (scripts/swim_glide.gd):
		# its velocity eases toward what the keys ask for. The Move carries
		# where that ease takes it over the next server tick, a direction the
		# server takes as it is (never longer than 1), so the server swims the
		# same track a tick behind and still decides every step itself. A
		# velocity past the swim speed (a run carried into the water, a snare
		# landing mid-stroke) is cut to it first: no Move could carry more.
		_swim_vel = SwimGlide.carry_over(_swim_vel, swim_speed)
		server_dir = SwimGlide.plan(_swim_vel, swim_target, swim_speed, MOVE_SEND_INTERVAL)
		var glided := SwimGlide.advance(_swim_vel, swim_target, delta)
		swim_move = glided[0] + _current_drift(terrain, delta)
		_swim_vel = glided[1]
		velocity = _swim_vel
		_heading_train_accum = 0.0
	elif direction != Vector3.ZERO:
		direction = direction.normalized()
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
		server_dir = direction * (base_speed / SPEED)
		_heading_train_accum += delta
		if _heading_train_accum >= 2.0:
			_heading_train_accum = 0.0
			SenseHeading.try_advance()
	else:
		velocity.x = move_toward(velocity.x, 0.0, current_speed)
		velocity.z = move_toward(velocity.z, 0.0, current_speed)
		_heading_train_accum = 0.0

	# Re-center the camera behind the body while steering or moving, then hold
	# wherever you leave it when you stop — so a left-drag glance-around relaxes
	# back to the chase view as soon as you run. An in-progress orbit is exempt.
	if not is_look_active and (is_camera_active or direction != Vector3.ZERO):
		var recenter := 1.0 - exp(-CAM_YAW_RECENTER_RATE * delta)
		_cam_yaw = lerp_angle(_cam_yaw, 0.0, recenter)
		_apply_camera_pivot()

	_move_dir = server_dir
	# No Move before the first server Position: a Move carries this body's yaw,
	# and until that Position has seeded it the yaw is the scene's default,
	# which would overwrite the facing the server saved at the last logout
	# (seen as a small turn right after a relogin, 2026-11-09).
	if Net.is_app_ready() and _received_first_pos:
		if _move_due(delta):
			# Which way, and how much of a run (a crouch is half); the speed
			# is the server's. The jump flag goes once per jump. The body's
			# yaw rides along so other players see this one turn, and the
			# crouch so they see it crouch (the pose relay).
			Net.send_movement(server_dir, _jump_pending, rotation.y, is_crouching)
			_jump_pending = false

	# Where the body stood when this frame began (after any snap the server
	# sent between frames): the start of the step the obstacles judge below.
	var frame_start := Vector2(global_position.x, global_position.z)
	var feet_before := global_position.y
	# What of the scenery's tops it may step over: on foot a step, in the air
	# what is left of one over the floor under it, in the water nothing.
	var step_up := 0.0
	if grounded and not swimming:
		step_up = ZoneObstacles.STEP_UP
	elif not swimming and _obstacles != null:
		step_up = ZoneObstacles.over_floor(feet_before,
			BodyFloor.under(terrain, _obstacles, frame_start, feet_before, BodyFloor.DECK_EPS)).y
	if swimming:
		_swim_step(swim_move, terrain, float_here)
	else:
		move_and_slide()

	# Track 2 — blend horizontal position toward server truth. Local prediction
	# (move_and_slide above) and the lerp below run concurrently every frame; the
	# two equally-valid futures (predicted and authoritative) blend smoothly.
	# Skipped until the first server position arrives. Y is left untouched:
	# the server has no Y physics.
	if Net.is_app_ready() and _received_first_pos:
		var blend := 1.0 - exp(-SERVER_LERP_RATE * delta)
		var blend_x := lerpf(global_position.x, _server_pos_target.x, blend)
		var blend_z := lerpf(global_position.z, _server_pos_target.z, blend)
		# On foot the height is this body's own (its collider on the ground the
		# server also stands it on). In the water the depth is the server's
		# too, so it is blended like the rest.
		var blend_y := lerpf(global_position.y, _server_pos_target.y, blend) if swimming else global_position.y
		global_position = Vector3(blend_x, blend_y, blend_z)

	# A swimmer is held as the server holds it: never above the floating height
	# of the water it is over, never under the bed.
	if swimming:
		var float_there := _float_height_at(terrain, global_position.x, global_position.z)
		if float_there > -INF:
			global_position.y = clampf(global_position.y,
				_ground_of(terrain, global_position.x, global_position.z), float_there)

	# The plate's edge. The server holds a body that stands on the plate to it
	# (world/terrain.rs `hold_to_plate`): no step, fall or turn round a tree
	# carries it past the mesh, where the ground is the floor far below. The
	# body here is held the same way on the frame's whole movement, or it would
	# walk on off the mesh, begin to fall, and be pulled back each time the
	# server said where it really was.
	global_position = _hold_to_plate(frame_start, global_position, terrain)

	# What stands on the ground. The frame's whole movement (the step above and
	# the blend, which pulls in a straight line that can cut through a trunk)
	# is judged by the server's own rule: turned aside or stopped at a tree, a
	# rock or a wall, the body sliding along it. The server does the same to
	# the step it takes for this player, so the two agree; this is only the
	# picture. No scenery is a physics body (invariant L2).
	if _obstacles != null:
		# What is in the way is what meets the body's own span: a top it can
		# step over is no wall, and a deck whose underside clears the head is
		# walked under (docs/design/standing_on_scenery.md).
		var held := _obstacles.resolve_at(frame_start, Vector2(global_position.x, global_position.z),
			ZoneObstacles.BODY_RADIUS, Vector2(feet_before, step_up))
		if _obstacles.last_deflected:
			global_position = _hold_to_plate(frame_start,
				Vector3(held.x, global_position.y, held.y), terrain)
		if not swimming:
			_take_footing(terrain, frame_start, feet_before, step_up, grounded)
	# On steps the picture rides up and down a ramp; anywhere else it is where
	# the feet are.
	var stepped := grounded and not swimming and (was_on_deck or _on_deck)
	_draw_lag(StepEase.after(_step_lag, global_position.y - feet_before if stepped else 0.0,
		Vector2(velocity.x, velocity.z).length(), delta))
	# Down again after a jump (the animator ignores this on any other frame).
	if _race_anim and (is_on_floor() or _on_deck):
		_race_anim.landed()

# A frame of a body that is not to move: a seated one, a dead one. On a deck the
# engine takes no step for it. A deck is no physics body, so all the engine sees
# is the ground under it, and it would set the body down on that, through the
# floor of the room.
func _keep_still(delta: float) -> void:
	_cancel_jump_windup()
	velocity = Vector3.ZERO
	if not _on_deck:
		move_and_slide()
	_draw_lag(StepEase.after(_step_lag, 0.0, 0.0, delta))

# What the frame's step comes to where the scenery has let it go: the floor there
# (`_deck_step`). Where the body's head has no room for that floor the step is not
# taken, and it rises or falls where the frame began, or with none there either,
# down past it (the server's tick/movement.rs `come_to`).
func _take_footing(terrain: TerrainMesh, frame_start: Vector2, feet_before: float, up: float, grounded: bool) -> void:
	var carried_to := global_position.y
	var fall := velocity.y
	if _deck_step(terrain, feet_before, up, grounded):
		_hold_head_under(frame_start, feet_before, grounded)
		return
	var here := Vector3(frame_start.x,
		maxf(carried_to, _ground_of(terrain, frame_start.x, frame_start.y)), frame_start.y)
	for up_here: float in [up, 0.0]:
		global_position = here
		velocity.y = fall
		if _deck_step(terrain, feet_before, up_here, grounded):
			return

# The scenery under the body after its frame's step, which is a floor it would rest
# on (`BodyFloor.landing`, the server's `landing_floor`, by a step as in the air): on
# foot it steps onto a top no more than STEP_UP over its feet, and down onto the next
# floor as far as the server follows one down (`_reach_down`), so it goes down a stair
# on its treads and does not sail over them; in the air it lands on one it comes down
# onto, or could step up onto from the floor it was over (`up`). A top it would be let
# down from in the next frame is neither a footing nor a landing: the body goes on
# past it, or has left the ground. Off a top it is set down on the ground within that
# reach, where the collider takes it over, or falls. Going up, a step higher than it
# has risen lifts it, and its head stops under the underside of anything over it.
# False where its head has no room for the step up.
func _deck_step(terrain: TerrainMesh, feet_before: float, up: float, grounded: bool) -> bool:
	var was_on_deck := _on_deck or _settling
	_settling = false
	_on_deck = false
	var at := Vector2(global_position.x, global_position.z)
	var ground := _ground_of(terrain, at.x, at.y)
	var top := BodyFloor.landing(terrain, _obstacles, at, feet_before, up)
	var on_scenery := top > ground
	if (velocity.y > 0.0 or not grounded) and on_scenery \
			and BodyFloor.head_meets(_obstacles, feet_before, at, top):
		return false
	if velocity.y > 0.0:
		if on_scenery:
			global_position.y = maxf(global_position.y, top)
		var rises_to := BodyFloor.rise_to(_obstacles, at, feet_before, global_position.y)
		if rises_to < global_position.y:
			global_position.y = rises_to
			velocity.y = 0.0
		return true
	var down := _reach_down() if grounded and was_on_deck else BodyFloor.DECK_EPS
	if on_scenery:
		if global_position.y <= top + down:
			global_position.y = top
			velocity.y = 0.0
			_on_deck = true
	elif grounded and was_on_deck and not is_on_floor() and global_position.y <= ground + down \
			and _is_floor(terrain, at.x, at.y):
		global_position.y = ground
		velocity.y = 0.0
		_settling = true
	return true

# How far down a body on foot follows its floor instead of falling: the server's
# `fall::max_drop` for the step it takes in a tick.
func _reach_down() -> float:
	return FLOOR_SNAP_LENGTH + tan(deg_to_rad(FLOOR_MAX_ANGLE_DEG)) \
			* Vector2(velocity.x, velocity.z).length() * MOVE_SEND_INTERVAL

# Whether the ground there is a floor and not a face (the server's `is_floor`).
func _is_floor(terrain: TerrainMesh, x: float, z: float) -> bool:
	if terrain == null:
		return true
	return terrain.slope_at(x - terrain.global_position.x, z - terrain.global_position.z) \
			<= tan(deg_to_rad(FLOOR_MAX_ANGLE_DEG))

# Draws the body, and hangs the camera, `lag` over its feet.
func _draw_lag(lag: float) -> void:
	if lag == _step_lag:
		return
	_step_lag = lag
	visual.position.y = _visual_pose_y + lag
	camera_pivot.position.y = _camera_base_y + lag
	if _race_anim:
		_race_anim.set_lift(lag)

# A step up a slope or onto a top under a deck is not taken where it would put
# the head into the deck's underside: the body stays where its frame began.
# The server's rule (terrain.rs `head_meets_underside`): the obstacle step
# judges the body by its feet before the step, so the deck that cleared the
# head there would otherwise let the head into it. A body that began inside a
# solid is left to the obstacle step, which puts it out.
func _hold_head_under(frame_start: Vector2, feet_before: float, grounded: bool) -> void:
	if _obstacles == null or not grounded or velocity.y > 0.0 or global_position.y <= feet_before:
		return
	if not _obstacles.is_free_at(frame_start, ZoneObstacles.BODY_RADIUS, Vector2(feet_before, ZoneObstacles.STEP_UP)):
		return
	if BodyFloor.head_meets(_obstacles, feet_before, Vector2(global_position.x, global_position.z),
			global_position.y):
		global_position = Vector3(frame_start.x, feet_before, frame_start.y)

# Whether a Move is due: one per server tick (20 Hz), whatever the frame rate.
# What is left over after a send is carried, so the average rate stays exact
# across uneven frames, but never a whole interval of it: below 20 frames a
# second (or after one long frame) the time owed would otherwise pile up and be
# paid back later as a Move on every frame.
func _move_due(delta: float) -> bool:
	_move_send_accum += delta
	if _move_send_accum < MOVE_SEND_INTERVAL:
		return false
	_ticks_due = int(_move_send_accum / MOVE_SEND_INTERVAL)
	_move_send_accum = fmod(_move_send_accum, MOVE_SEND_INTERVAL)
	return true

# ── GM flight ─────────────────────────────────────────────────────────────────

# Flight moves the body once per rendered frame, not per physics step: it uses
# no move_and_slide (scenery is never a body, L2), and a 60 Hz step is 0.4 m of
# travel at 25 m/s and 3.3 m at 200, which the camera riding the body shows as
# judder on any display faster than the physics rate.
func _process(delta: float) -> void:
	if not PlayerDeath.is_dead:
		if is_on_deck():
			_deck_tick(delta, _text_focused)
		elif is_aboard():
			_aboard_tick(delta, _text_focused)
		elif is_flying:
			_fly_tick(delta, _text_focused)
	_draw_own_pose()

# What this body is doing, drawn on its own capsule as other players are told
# it (the pose relay, PoseCapsule): from the states this client knows. A feign
# death is the server's alone, so others see this body lie and it does not.
func own_pose() -> String:
	if PlayerDeath.is_dead:
		return "standing"
	if is_in_seat():
		# A seat is a seat on every screen (the pose relay says the same), but
		# for the ones one stands at or sits astride. On a deck a body stands,
		# crouches and sits as it does on the ground, below.
		var seat_pose := RemoteVehicleManager.seat_pose_of(Net.get_player_id())
		if seat_pose == "riding" and not (_race_anim and _race_anim.draws_pose("riding")):
			return "sitting"
		return seat_pose if seat_pose != "" else "sitting"
	if is_flying:
		return "flying"
	if is_swimming:
		return "swimming"
	match state:
		PlayerState.SITTING:
			return "sitting"
		PlayerState.CROUCHING:
			return "crouching"
	return "standing"

func _draw_own_pose() -> void:
	var now_pose := own_pose()
	if now_pose == _own_pose_drawn:
		return
	_own_pose_drawn = now_pose
	# A pose the race model has clips for is its animator's, and the visual
	# stays as it stands. On foot the animator was told of the seat and the
	# crouch as they were taken (`_enter_state`); a vehicle's seats are told here.
	var clipped: bool = _race_anim != null and _race_anim.draws_pose(now_pose)
	if _race_anim:
		_race_anim.set_riding(clipped and now_pose == "riding")
		_race_anim.set_seated(clipped and now_pose == "sitting")
	PoseCapsule.apply(visual, "standing" if clipped else now_pose, _visual_base_y)
	_visual_pose_y = visual.position.y
	visual.position.y += _step_lag

# Whether this body may take to the air: a GM account (display gating; the
# server's gate is the rule), alive, in the world and past the first Position.
func can_fly() -> bool:
	return Net.is_gm() and not PlayerDeath.is_dead and Net.is_app_ready() and _received_first_pos

func toggle_flight() -> void:
	if is_aboard():
		# At a helm the jump key climbs, so two quick presses are two nudges
		# up and no takeoff. (`/fly` from a seat says why not: start_flight.)
		return
	if is_flying:
		stop_flight()
	else:
		start_flight(fly_speed)

# ── Vehicles (docs/design/vehicles.md) ───────────────────────────────────────

func is_aboard() -> bool:
	return aboard_vehicle != 0

func is_at_helm() -> bool:
	return aboard_vehicle != 0 and aboard_seat == VehicleDefinitions.HELM

# On its feet on a ship's deck, or in one of its seats (the helm among them).
func is_on_deck() -> bool:
	return aboard_vehicle != 0 and aboard_seat == VehicleDefinitions.ON_DECK

func is_in_seat() -> bool:
	return aboard_vehicle != 0 and aboard_seat != VehicleDefinitions.ON_DECK

# The server's word on who is where aboard: this body came aboard, took
# another place, or is on foot again. Another player's place is their own
# body's business and the vehicle's.
func _on_aboard_changed(id: int, vehicle_id: int, seat: int) -> void:
	if id != Net.get_player_id():
		return
	if vehicle_id == 0:
		_leave_seat()
		return
	var boarding := not is_aboard()
	if seat != VehicleDefinitions.HELM or vehicle_id != aboard_vehicle:
		_release_helm()
	if vehicle_id != aboard_vehicle:
		_carried_heading = NAN
	aboard_vehicle = vehicle_id
	aboard_seat = seat
	if boarding:
		_settle_into_seat()
	_take_place()
	aboard_changed.emit(true)

# The body's place aboard: a seat, or its own feet on the deck from where the
# server has it stand.
func _take_place() -> void:
	_walker = null
	_keys_let_go = false
	_jump_pending = false
	_cancel_jump_windup()
	if not is_on_deck():
		# A seat taken ends a run, from the deck as from the ground.
		_autorun = false
	if is_on_deck():
		var deck := DeckWalk.of(VehicleDefinitions.kind(RemoteVehicleManager.kind_id_of(aboard_vehicle)))
		var track := RemoteVehicleManager.track_of(Net.get_player_id())
		if deck != null and track != null:
			_walker = DeckWalker.new(deck, track.newest())
	elif state != PlayerState.STANDING:
		_enter_state(PlayerState.STANDING)
	if _race_anim:
		_race_anim.set_carrier(RemoteVehicleManager.get_vehicle(aboard_vehicle), not is_on_deck())

# The body comes aboard: whatever it was doing on foot stops. The server has
# done the same on its side (every mob forgot it, its song stopped, its pet
# stood down).
func _settle_into_seat() -> void:
	velocity = Vector3.ZERO
	_swim_vel = Vector3.ZERO
	_jump_pending = false
	_autorun = false
	_on_deck = false
	if is_swimming:
		is_swimming = false
		swimming_changed.emit(false)
	if state != PlayerState.STANDING:
		_enter_state(PlayerState.STANDING)
	if Spells.is_casting():
		Spells.cancel_cast()
	BardSongs.stop_singing()
	Combat.on_untouchable_started()

# On foot again, where the server put the body (its Teleport came first).
func _leave_seat() -> void:
	if not is_aboard():
		return
	_release_helm()
	aboard_vehicle = 0
	aboard_seat = -1
	_walker = null
	_carried_heading = NAN
	_landing_asked = false
	_jump_pending = false
	# (Set down, the body stands: a run latched aboard is not carried ashore.)
	_autorun = false
	_cancel_jump_windup()
	if _race_anim:
		_race_anim.set_carrier(null)
	velocity = Vector3.ZERO
	visual.rotation.y = 0.0
	_server_pos_target = global_position
	aboard_changed.emit(false)

# The helm let go (a move to another seat, a set-down, the vehicle gone): the
# vehicle is drawn from the server's positions again.
func _release_helm() -> void:
	if _driver == null:
		return
	_driver = null
	_vehicle_world = null
	var vehicle := RemoteVehicleManager.get_vehicle(aboard_vehicle)
	if vehicle != null:
		vehicle.set_driven(false)

# Called by the vehicle this body is aboard, each frame, with the way it is
# drawn heading. A passenger, and anyone on the deck, is turned with it, and
# the camera that rides the body too: a ship that comes about does not leave
# its people looking over the side. At the helm the body keeps its own facing,
# which is what the vehicle turns toward. What is drawn of a body in a seat
# faces the way the vehicle heads, as every other player sees it.
func carry(heading: float) -> void:
	if not is_nan(_carried_heading) and not is_at_helm():
		rotation.y = wrapf(rotation.y + wrapf(heading - _carried_heading, -PI, PI), -PI, PI)
	_carried_heading = heading
	visual.rotation.y = 0.0 if is_on_deck() else wrapf(heading - rotation.y, -PI, PI)

# Where on the deck this body is drawn now, in the deck's frame (the vehicle's
# node asks, each frame, and puts it there).
func deck_place() -> Vector3:
	if _walker != null:
		return _walker.drawn(_move_send_accum / MOVE_SEND_INTERVAL)
	var track := RemoteVehicleManager.track_of(Net.get_player_id())
	return track.newest() if track != null else Vector3.ZERO

# Where the server has this body on the deck, once it had taken a Move of its.
func _on_walked(deck_pos: Vector3, sequence: int) -> void:
	if _walker != null:
		_walker.observe(sequence, deck_pos)

# Ask the server to let this body off its vehicle (it sets a body down only
# from a vehicle low over ground a foot reaches). A held key asks at most
# every DISEMBARK_ASK_SECS; the server's answer, not this, ends the ride.
# True when the request went out.
func request_disembark() -> bool:
	if not is_aboard():
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - _disembark_asked_at < DISEMBARK_ASK_SECS:
		return false
	_disembark_asked_at = now
	Net.disembark()
	return true

# Up out of a seat: onto the deck of a vehicle that has one, wherever it is;
# off any other. A held key asks at most every DISEMBARK_ASK_SECS.
func rise_from_seat() -> void:
	var vehicle := RemoteVehicleManager.get_vehicle(aboard_vehicle)
	if vehicle == null or not VehicleDefinitions.has_deck(vehicle.kind):
		request_disembark()
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _up_asked_at < DISEMBARK_ASK_SECS:
		return
	_up_asked_at = now
	RemoteVehicleManager.request_board(vehicle, VehicleDefinitions.ON_DECK)

# Whether a key that would walk this body is held.
func _walking_key_held() -> bool:
	for action in ["move_forward", "move_backward", "move_left", "move_right", "jump"]:
		if Input.is_action_pressed(action):
			return true
	return false

# The driven vehicle's newest position from the server: the helm's prediction
# is held to it (scripts/vehicle_driver.gd).
func _on_vehicle_moved(vehicle_id: int, pos: Vector3, yaw: float, driver_ack: int) -> void:
	if _driver != null and vehicle_id == aboard_vehicle:
		_driver.observe(driver_ack, pos, yaw)

# One rendered frame in a seat. The vehicle's node puts this body in it
# (RemoteVehicle.place_riders); in a passenger seat that is all, but that on a
# vehicle with a deck a walking key gets the body up onto it. At the helm this
# body's keys fly the vehicle: WASD in the body's facing, jump up,
# fly_down down, at the kind's speed with no boost, the heading following the
# facing at the kind's turn rate. A boat has no up or down: WASD rows it. The
# server moves it; this predicts the server's own step and is brought to its
# word (scripts/vehicle_driver.gd).
# A Move goes out each server tick either way: the helm's carries where the
# ease takes the vehicle over the next tick, a passenger's only its facing.
func _aboard_tick(delta: float, chat_focused: bool) -> void:
	var vehicle := RemoteVehicleManager.get_vehicle(aboard_vehicle)
	var wish := Vector3.ZERO
	var descending := false
	if is_at_helm() and vehicle != null and not vehicle.kind.is_empty():
		if _driver == null:
			_driver = VehicleDriver.new(vehicle.kind, vehicle.server_pos, vehicle.server_yaw)
			_vehicle_world = VehicleStep.zone_world(_zone_terrain(), _obstacles)
			vehicle.set_driven(true)
		if not chat_focused:
			if Input.is_action_pressed("move_forward"):
				wish -= transform.basis.z
			if Input.is_action_pressed("move_backward"):
				wish += transform.basis.z
			if Input.is_action_pressed("move_left"):
				wish -= transform.basis.x
			if Input.is_action_pressed("move_right"):
				wish += transform.basis.x
			if not _driver.is_boat():
				if Input.is_action_pressed("jump"):
					wish += Vector3.UP
				if Input.is_action_pressed("fly_down"):
					wish -= Vector3.UP
					descending = true
		if is_camera_active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			wish -= transform.basis.z
		if wish != Vector3.ZERO:
			wish = wish.normalized()
		_driver.advance(_vehicle_world, wish, rotation.y, delta)
		vehicle.set_driven_pose(_driver.pos, _driver.yaw)
		if not is_look_active and (is_camera_active or wish != Vector3.ZERO):
			var recenter := 1.0 - exp(-CAM_YAW_RECENTER_RATE * delta)
			_cam_yaw = lerp_angle(_cam_yaw, 0.0, recenter)
			_apply_camera_pivot()
	else:
		_release_helm()
		if vehicle != null and not chat_focused and not is_at_helm() and VehicleDefinitions.has_deck(vehicle.kind):
			if not _walking_key_held():
				_keys_let_go = true
			elif _keys_let_go:
				rise_from_seat()

	if Net.is_app_ready() and _move_due(delta):
		# A passenger's Move carries its facing and no direction.
		_move_dir = _driver.plan(wish) if _driver != null else Vector3.ZERO
		var seq := Net.send_movement(_move_dir, false, rotation.y, false, Net.FRAME_SEAT)
		if _driver != null and seq >= 0:
			_driver.record(_vehicle_world, seq, _move_dir, rotation.y)

	# A vehicle with one seat is a mount: held down onto the floor, its rider
	# asks to get off, as a GM's flight lands. One with more stays where it is
	# put down (the sit key or /disembark gets off). It asks once each time
	# it is held down there: on a floor nobody may be set down on (a roof, a
	# lake) the server's refusal is said once, not twice a second for as long
	# as the key is held.
	var held_down: bool = descending and _driver != null \
			and VehicleDefinitions.seat_count(vehicle.kind) == 1 \
			and VehicleStep.height_over_floor(_vehicle_world, vehicle.kind, _driver.pos, _driver.yaw) <= 0.01
	if not held_down:
		_landing_asked = false
	elif not _landing_asked:
		_landing_asked = request_disembark()

# One rendered frame on a ship's deck: on foot as on the ground (the run, the
# crouch, sitting down, the jump with its wind-up), but across the deck and in
# its frame, so nothing the ship does moves this body over it. The server walks
# the body (`world/decks.rs`), one step for each Move; `_walker` takes the same
# step as each goes out and is brought to the server's word. The ship's node
# puts the body where `deck_place` says on the ship as she is drawn.
func _deck_tick(delta: float, chat_focused: bool) -> void:
	var ship := RemoteVehicleManager.get_vehicle(aboard_vehicle)
	if ship == null or _walker == null:
		return
	# The way the keys ask for, in the body's own frame.
	var wish := Vector3.ZERO
	if not chat_focused:
		if Input.is_action_pressed("move_forward"):
			wish.z -= 1.0
		if Input.is_action_pressed("move_backward"):
			wish.z += 1.0
			_autorun = false
		if Input.is_action_pressed("move_left"):
			wish.x -= 1.0
		if Input.is_action_pressed("move_right"):
			wish.x += 1.0
	if _autorun or (is_camera_active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		wish.z -= 1.0
	wish = wish.normalized()
	var jumping := not chat_focused and Input.is_action_pressed("jump")
	if state == PlayerState.SITTING and (wish != Vector3.ZERO or jumping):
		_enter_state(PlayerState.STANDING)

	# The jump, as on the ground: a standing one bends the knees first, and the
	# word of it leaves with the Move that begins it.
	if _walker.airborne():
		_cancel_jump_windup()
	elif _jump_windup < 0.0 and jumping and not _jump_pending:
		_jump_windup = _race_anim.wind_up() if _race_anim else 0.0
		if _jump_windup <= 0.0:
			_leave_ground(delta)
	if _jump_windup >= 0.0:
		_jump_windup -= delta
		if _jump_windup <= 0.0 or wish != Vector3.ZERO:
			_leave_ground(delta)

	if not is_look_active and (is_camera_active or wish != Vector3.ZERO):
		var recenter := 1.0 - exp(-CAM_YAW_RECENTER_RATE * delta)
		_cam_yaw = lerp_angle(_cam_yaw, 0.0, recenter)
		_apply_camera_pivot()

	if Net.is_app_ready() and _move_due(delta):
		# Which way across the deck, and how much of a run; and the facing,
		# on the deck too.
		var facing := wrapf(rotation.y - ship.rotation.y, -PI, PI)
		_move_dir = wish.rotated(Vector3.UP, facing) * (CROUCH_SPEED / SPEED if is_crouching else 1.0)
		var seq := Net.send_movement(_move_dir, _jump_pending, facing, is_crouching, Net.FRAME_DECK)
		if seq >= 0:
			_walker.take(seq, _move_dir, _run_speed(), _jump_pending, _ticks_due - 1)
		_jump_pending = false
	_walker.settle(delta)
	# Down again after a jump (the animator ignores this on any other frame).
	if _race_anim and not _walker.airborne() and not _jump_pending:
		_race_anim.landed()

# The pace the server moves this body at (its `run_speed`): `base` times the
# speed buff, the snare and the load it applies itself, predicted here so the
# two agree on the ground, in the water and on a deck. Never told to the
# server. (The snare was left out: on a deck, where the body is put right in
# steps, a snared walker surged ahead and was pulled back again and again.)
func _run_speed(base: float = SPEED) -> float:
	return base * BuffManager.get_speed_mult() * BuffManager.get_snare_mult() \
			* Encumbrance.get_speed_mult()

# Take to the air at `speed` m/s (or change speed in flight). The server is
# told first (`fly <m/s>`, dev-gated and audited there); the body then flies
# itself and predicts what the server does.
func start_flight(speed: float) -> void:
	if not can_fly():
		return
	if is_aboard():
		# Nobody takes to the air out of a seat (the server refuses it).
		CombatLog.add_line(Combat.ABOARD_LINE, CombatLog.MsgType.INFO)
		return
	if not (is_finite(speed) and speed >= MIN_FLY_SPEED and speed <= MAX_FLY_SPEED):
		CombatLog.add_line(
			"Flight speed must be between %d and %d m/s." % [int(MIN_FLY_SPEED), int(MAX_FLY_SPEED)],
			CombatLog.MsgType.INFO)
		return
	# The speed the server flies is the one sent, to a tenth; the prediction
	# and the HUD use the same number.
	fly_speed = snappedf(speed, 0.1)
	Net.broadcast_gm_command("fly %.1f" % fly_speed)
	if is_flying:
		# A lower speed in flight: the velocity still carried from the old one
		# is cut to what the new one can fly (scripts/fly_glide.gd).
		_fly_vel = FlyGlide.carry_over(_fly_vel, fly_speed, FLY_BOOST)
		flight_changed.emit(true, fly_speed)
		return
	_take_off()

# The body leaves the ground (a GM's `fly`).
func _take_off() -> void:
	is_flying = true
	velocity = Vector3.ZERO
	_fly_vel = Vector3.ZERO
	_swim_vel = Vector3.ZERO
	_jump_pending = false
	_jump_windup = -1.0
	if _race_anim:
		_race_anim.stop_actions()   # a jump taken to the air ends here
	_autorun = false
	if state != PlayerState.STANDING:
		_enter_state(PlayerState.STANDING)
	# A cast or a song begun on the ground ends at takeoff, as a step would
	# end it (the server refuses the release and stops the song itself).
	if Spells.is_casting():
		Spells.cancel_cast()
	BardSongs.stop_singing()
	_fly_recon.reset()
	Combat.on_untouchable_started()
	flight_changed.emit(true, fly_speed)

# Land: the server is told (`fly off`) unless the server itself ended the
# flight (a Teleport, a death), and the body falls on its own gravity from
# where it is, as the server's harmless fall does.
func stop_flight(tell_server: bool = true) -> void:
	if not is_flying:
		return
	is_flying = false
	velocity = Vector3.ZERO
	_fly_vel = Vector3.ZERO
	_fly_recon.reset()
	if tell_server:
		Net.broadcast_gm_command("fly off")
	flight_changed.emit(false, fly_speed)

func _on_world_teleport(pos: Vector3) -> void:
	# Net._on_teleport has already put the body at `pos`; the walking
	# reconciler must aim there too, or it would pull the body back toward
	# the track it was on before the teleport.
	stop_flight(false)
	# Every server move of a body takes it off its vehicle first: it is on
	# foot from here, whenever the `player_aboard` that says so arrives.
	if is_aboard():
		RemoteVehicleManager.local_left()
	_server_pos_target = pos
	_fly_recon.reset()
	# A swimmer moved by the server (a port, a summon) arrives at rest.
	_swim_vel = Vector3.ZERO

func _on_died_in_flight() -> void:
	if not is_flying:
		return
	# The server's death sweep put the body on the ground under it; the dead
	# branch of _physics_process applies no gravity, so the body is put there
	# here or it would hang in the air over its own corpse.
	stop_flight(false)
	global_position.y = _fly_ground_at(global_position.x, global_position.z)
	_server_pos_target = global_position

# One rendered frame of flight: WASD in the body's facing, jump up, fly_down
# down, fly_boost for twice the speed; the body's velocity eases toward that
# (scripts/fly_glide.gd) and the body moves itself (no gravity, no
# move_and_slide: scenery is never a body, L2), held above the ground, on the
# plate and under the ceiling, the server's own clamps. Descending into the
# ground lands (Minecraft Java). Then the Move, carrying where the ease takes
# the body over the next tick (the vertical and the boost included), and the
# flight reconciler's correction.
func _fly_tick(delta: float, chat_focused: bool) -> void:
	var mouse_run := is_camera_active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var direction := Vector3.ZERO
	var descending := false
	if not chat_focused:
		if Input.is_action_pressed("move_forward"):
			direction -= transform.basis.z
		if Input.is_action_pressed("move_backward"):
			direction += transform.basis.z
		if Input.is_action_pressed("move_left"):
			direction -= transform.basis.x
		if Input.is_action_pressed("move_right"):
			direction += transform.basis.x
		if Input.is_action_pressed("jump"):
			direction += Vector3.UP
		if Input.is_action_pressed("fly_down"):
			direction -= Vector3.UP
			descending = true
	if mouse_run:
		direction -= transform.basis.z
	var boost := FLY_BOOST if (not chat_focused and Input.is_action_pressed("fly_boost")) else 1.0
	if direction != Vector3.ZERO:
		direction = direction.normalized()
	var target := direction * fly_speed * boost

	var flown := FlyGlide.advance(_fly_vel, target, delta)
	_fly_vel = flown[1]
	var terrain := _zone_terrain()
	var wanted: Vector3 = global_position + flown[0]
	var p := _fly_clamp(wanted, terrain)
	# Held at the plate's edge, the ground or the ceiling, the velocity into it
	# is spent, so letting go of the key does not leave the body pressing on.
	if p.x != wanted.x:
		_fly_vel.x = 0.0
	if p.z != wanted.z:
		_fly_vel.z = 0.0
	var ground := _ground_of(terrain, p.x, p.z)
	if p.y <= ground and _fly_vel.y < 0.0:
		_fly_vel.y = 0.0
	elif p.y >= maxf(FLY_CEILING, ground) and _fly_vel.y > 0.0:
		_fly_vel.y = 0.0
	global_position = p

	if not is_look_active and (is_camera_active or direction != Vector3.ZERO):
		var recenter := 1.0 - exp(-CAM_YAW_RECENTER_RATE * delta)
		_cam_yaw = lerp_angle(_cam_yaw, 0.0, recenter)
		_apply_camera_pivot()

	if Net.is_app_ready() and _received_first_pos:
		if _move_due(delta):
			var dir_sent := FlyGlide.plan(_fly_vel, target, fly_speed, MOVE_SEND_INTERVAL, FLY_BOOST)
			var seq := Net.send_movement(dir_sent, false, rotation.y)
			if seq >= 0:
				# The Position echoing this sequence is fanned after the tick
				# that integrated it, so the prediction is this body one server
				# tick further along the direction it just sent, held as the
				# server holds what it flies (unclamped, a body skimming up a
				# steep face predicted itself inside the hill the server had
				# lifted it over, and the correction left it floating metres
				# above where the server had it). The bands are sized by the
				# speed it is flying at (a body at rest has no tick jitter, so
				# its band is a hair).
				var moving := maxf(_fly_vel.length(), target.length())
				_fly_recon.record(seq,
					_fly_clamp(global_position + dir_sent * fly_speed * MOVE_SEND_INTERVAL, terrain),
					moving)
		global_position += _fly_recon.step(delta)

	# Held down into the ground: the landing. The client decides it and tells
	# the server; the server never lands a flier on its own.
	if descending and p.y <= ground + 0.01:
		stop_flight()

# The zone's ground, found by its group; null in a scene that has none.
func _zone_terrain() -> TerrainMesh:
	return get_tree().get_first_node_in_group(TerrainMesh.GROUP) as TerrainMesh

func _on_plate(terrain: TerrainMesh, x: float, z: float) -> bool:
	return BodyFloor.on_plate(terrain, x, z)

# The nearest point on the plate, the height kept (`Terrain::clamp_to_plate`).
func _clamp_to_plate(p: Vector3, terrain: TerrainMesh) -> Vector3:
	if terrain != null:
		var half: float = terrain.grid_size * terrain.cell_size * 0.5
		p.x = clampf(p.x, terrain.global_position.x - half, terrain.global_position.x + half)
		p.z = clampf(p.z, terrain.global_position.z - half, terrain.global_position.z + half)
	return p

# Where a body that stood at `from` (its XZ) may be when its frame asks for
# `p`: at the plate's edge if the frame would carry it off the plate, what is
# left of the movement running along the edge (`Terrain::hold_to_plate`). The
# edge holds from the inside only: a body already off the plate is left alone.
func _hold_to_plate(from: Vector2, p: Vector3, terrain: TerrainMesh) -> Vector3:
	if not _on_plate(terrain, from.x, from.y) or _on_plate(terrain, p.x, p.z):
		return p
	return _clamp_to_plate(p, terrain)

# Where a flier may be: on the plate, above the ground under that spot and
# below the ceiling, the server's own clamps in the server's order.
func _fly_clamp(p: Vector3, terrain: TerrainMesh) -> Vector3:
	p = _clamp_to_plate(p, terrain)
	var ground := _ground_of(terrain, p.x, p.z)
	p.y = clampf(p.y, ground, maxf(FLY_CEILING, ground))
	return p

# The ground under a world point: the zone's TerrainMesh where there is one
# (its `height_at` is local to the node), the floor at 0 otherwise.
func _fly_ground_at(x: float, z: float) -> float:
	return _ground_of(_zone_terrain(), x, z)

# One frame of swimming, taken as the server takes a swimmer's tick
# (tick/movement.rs): the body is carried by `move` (the glide's step for the
# frame) with no collider in the way; ground standing above it there is
# climbed if it is ground a body walks up and is a wall if it is a face; over
# swimming depth the body stays between the bed and the floating height; out
# of it, it stands on the ground. Way the body had into a face, the bed or the
# surface is spent there, so it does not go on pressing once the key is let go.
func _swim_step(move: Vector3, terrain: TerrainMesh, float_here: float) -> void:
	var from := global_position
	from.y = minf(from.y, float_here)
	var to := from + move
	var ground := _ground_of(terrain, to.x, to.z)
	if ground > from.y + 0.02 and terrain != null:
		var steep := terrain.slope_at(to.x - terrain.global_position.x, to.z - terrain.global_position.z)
		if steep > tan(deg_to_rad(SWIM_BANK_LIMIT_DEG)) \
				or (_obstacles != null
					and BodyFloor.head_meets(_obstacles, from.y, Vector2(to.x, to.z), ground)):
			# Held where it is; it still rises and dives.
			to.x = from.x
			to.z = from.z
			_swim_vel.x = 0.0
			_swim_vel.z = 0.0
			ground = _ground_of(terrain, to.x, to.z)
	var float_there := _float_height_at(terrain, to.x, to.z)
	var wanted_y := to.y
	# Under a deck or a bridge the head stops at its underside.
	to.y = BodyFloor.rise_to(_obstacles, Vector2(to.x, to.z), from.y, to.y)
	if float_there > -INF:
		to.y = clampf(to.y, ground, float_there)
	else:
		to.y = maxf(to.y, ground)
	if (to.y > wanted_y and _swim_vel.y < 0.0) or (to.y < wanted_y and _swim_vel.y > 0.0):
		_swim_vel.y = 0.0
	global_position = to

# How far a river's current carries a swimmer this frame (the server adds the
# same each tick, tick/movement.rs; docs/design/rivers_and_currents.md): the
# current where the body is, a function of where it is alone, so the body
# drifts as the server has it and nothing is corrected. It is kept out of the
# glide, so the Move carries the body's own stroke and nothing more.
func _current_drift(terrain: TerrainMesh, delta: float) -> Vector3:
	if terrain == null:
		return Vector3.ZERO
	var at := global_position
	var flow := ZoneLayout.current_over(ZoneLayout.to_map_xz(Vector2(at.x, at.z)), _ground_of(terrain, at.x, at.z))
	return Vector3(flow.x, 0.0, -flow.y) * delta

# The height a floating body's feet ride at over a world point (the server's
# `Waters::float_height`): the water's level less FLOAT_DRAFT where the water
# is deeper than that, -INF where it is waded or dry.
func _float_height_at(terrain: TerrainMesh, x: float, z: float) -> float:
	if terrain == null:
		return -INF
	return ZoneLayout.float_height_over(ZoneLayout.to_map_xz(Vector2(x, z)), _ground_of(terrain, x, z))

func _ground_of(terrain: TerrainMesh, x: float, z: float) -> float:
	return BodyFloor.ground_of(terrain, x, z)

func _on_world_position(id: int, pos: Vector3, _vel: Vector3, yaw: float, sequence: int) -> void:
	# Track 2 — own-player reconciliation only. Other-player replication is Track 3.
	if id != Net.get_player_id():
		return
	# Channel 1 is Unreliable; drop reorders and duplicate-sequence broadcasts.
	# Server uses last_move_seq for the Position broadcast field, so equal
	# sequences carry no new positional information.
	if sequence <= _last_server_seq and _received_first_pos:
		return
	_last_server_seq = sequence

	# Aboard a vehicle the server sends this body no Position (it is where its
	# seat is); one already on its way when the seat was taken is not followed.
	if is_aboard():
		return

	if is_flying and _received_first_pos:
		# In flight the error is measured against the prediction for this very
		# sequence, in all three axes (scripts/fly_reconciler.gd); the walking
		# lerp below would snap the body back on every Position at speed.
		global_position += _fly_recon.observe(sequence, pos)
		_server_pos_target = global_position
		return

	if not _received_first_pos:
		# First broadcast wins: server's DB-loaded spawn may differ from
		# world.tscn's local spawn. Snap unconditionally so scene-in is clean.
		# The facing too: the server saved it at the last logout and every
		# watcher already draws it, so the body logs in facing that way and
		# not the scene's default. Only this once: from here the body's own
		# facing is the truth, carried on every Move.
		_received_first_pos = true
		global_position = Vector3(pos.x, _height_from_server(pos, global_position.y), pos.z)
		_server_pos_target = global_position
		rotation.y = yaw
		return

	var dx := pos.x - global_position.x
	var dz := pos.z - global_position.z
	var horiz := sqrt(dx * dx + dz * dz)
	if horiz > SERVER_SNAP_THRESHOLD:
		global_position = Vector3(pos.x, _height_from_server(pos, global_position.y), pos.z)
		_server_pos_target = global_position
	else:
		_server_pos_target = Vector3(pos.x, global_position.y, pos.z)
		_watch_level(pos)

# Puts the body on the floor the server has it on when the two have stood on
# different ones for a while (LEVEL_WORDS). A jump, a fall and a slope move both
# heights and are left alone; a swimmer's depth is blended every frame.
func _watch_level(pos: Vector3) -> void:
	var own := global_position.y
	var still := absf(pos.y - _level_server) < LEVEL_STILL and absf(own - _level_own) < LEVEL_STILL
	_level_server = pos.y
	_level_own = own
	if is_swimming or not still or absf(pos.y - own) < LEVEL_APART:
		_level_words = 0
		return
	_level_words += 1
	if _level_words >= LEVEL_WORDS:
		_level_words = 0
		global_position.y = _height_from_server(pos, pos.y)
		velocity.y = 0.0
		_server_pos_target.y = global_position.y

# The height to put the body at when the server's position replaces it whole
# (the first one, a snap): on foot the height is otherwise this body's own (its
# collider on the ground), but the collider does not know the scenery, so a
# body the server has standing on a deck or a bridge is put there, on the top.
func _height_from_server(pos: Vector3, own_y: float) -> float:
	if _obstacles == null:
		return own_y
	var top := _obstacles.stand_top(Vector2(pos.x, pos.z), pos.y + 0.05)
	if not is_nan(top) and absf(top - pos.y) <= 0.05:
		_on_deck = true
		velocity.y = 0.0
		return top
	return own_y

# The soul drifts up: ease the spring arm out and the pitch down over the
# body. The player can still orbit (EQ let you look around while dead).
func _on_death_camera() -> void:
	_pre_death_zoom = spring_arm.spring_length
	_cam_pitch = DEATH_CAM_PITCH
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(spring_arm, "spring_length", DEATH_CAM_DISTANCE, DEATH_CAM_TWEEN_SECS)
	tw.parallel().tween_property(camera_pivot, "rotation:x", DEATH_CAM_PITCH, DEATH_CAM_TWEEN_SECS)


# The race model falls and lies where it died, and is on its feet again at the
# respawn. A model with no death of its own stays as it stood.
func _on_died_model() -> void:
	if _race_anim:
		_race_anim.died()


func _on_respawned_model() -> void:
	if _race_anim:
		_race_anim.revived()


# The race model swings with the hand the swing went out for. A skill that
# strikes (Backstab, Kick) is a swing of the main hand; with a bow it is a shot.
# Auto-attack on: the model takes its combat stance when it stands.
func _on_auto_attack_model(on: bool) -> void:
	if _race_anim:
		_race_anim.set_combat(on)


# The race model draws and looses a bow shot as it goes out; the arrow is drawn
# flying from the moment it lets go (Combat asks `shot_release`).
func _on_shot_model() -> void:
	if _race_anim:
		_race_anim.shoot()


func shot_release() -> float:
	return _race_anim.shot_release() if _race_anim else 0.0


# The race model flinches at a hit the server says landed on us
# (RemotePlayerManager), hard for a big bite of our hit points.
func show_hit(amount: int) -> void:
	if _race_anim and amount > 0:
		_race_anim.hit_taken(RaceAnimator.is_hard_hit(amount, PlayerStats.max_hp))


func _on_swung_model(is_offhand: bool) -> void:
	if _race_anim:
		_race_anim.swing(is_offhand)


func _on_skill_used_model(skill: SkillData) -> void:
	if _race_anim and skill.target_type == SkillData.TargetType.ENEMY and skill.damage_multiplier > 0.0:
		if Combat.wields_ranged_weapon():
			_race_anim.shoot()
		else:
			_race_anim.swing()


# The race model's hands work while a spell's bar runs, push out as it goes off
# (an instant spell is that push alone) and fall when the cast is stopped.
func _on_cast_begun_model(_spell: SpellData) -> void:
	if _race_anim:
		_race_anim.cast_begun()


func _on_cast_broken_model() -> void:
	if _race_anim:
		_race_anim.cast_broken()


func _on_cast_released_model(_spell: SpellData) -> void:
	if _race_anim:
		_race_anim.cast_released()


func _on_respawn_camera() -> void:
	var back := _pre_death_zoom if _pre_death_zoom > 0.0 else THIRD_PERSON_DISTANCE
	_cam_pitch = 0.0
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(spring_arm, "spring_length", back, 0.6)
	tw.parallel().tween_property(camera_pivot, "rotation:x", 0.0, 0.6)
