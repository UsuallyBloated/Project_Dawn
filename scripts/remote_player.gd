extends "res://scripts/remote_entity.gd"
class_name RemotePlayer

# Visual stand-in for another player whose state lives on the server. No
# input handling, no physics integration — RemoteEntity's position-interpolation
# buffer fed by Net.world_position broadcasts via RemotePlayerManager,
# plus a cache of the peer's latest resources / cast / buffs (delivered
# the same way) that the HUD reads when the local player targets this peer.

signal mp_changed(current: float, maximum: float)
signal stamina_changed(current: float, maximum: float)
# Track 4 sub-task 2 cast bar. cast_started fires when a fresh CastStart
# arrives (or a late-joiner seed mid-cast). cast_ended fires on Complete /
# Fail and on the defensive duration-elapsed timeout in _process.
signal cast_started(spell_name: String, duration: float)
signal cast_ended

# Track 22.H — fires when the server's EntityTarget broadcast for
# this peer lands. ToT HUD subscribes so it can resolve what tracked
# remote players are attacking. Mirror of RemoteEnemy.target_changed.
signal target_changed(target_id: int)

# Network identity — set by RemotePlayerManager *before* add_child fires
# _ready, so _ready can read them.
var char_id: int = -1
var player_name: String = ""
var race: String = ""
var player_class: String = ""
var level: int = 1

# Track 22.H — server-fanned current target id (0 = no target).
var target_id: int = 0

# Replicated resource cache. Starts at "not yet known" — the HUD treats
# zero max as "no data" and the bars stay hidden until a ResourceUpdate
# fan-out fills them in (Track 4 sub-task 1).
var hp: float = 0.0
var max_hp: float = 0.0
var mp: float = 0.0
var max_mp: float = 0.0
var stamina: float = 0.0
var max_stamina: float = 0.0

# Targeting compatibility: HUD / combat code expects `mob_name` on whatever
# the local target points at. RemotePlayer exposes player_name through the
# same field name so the existing target-frame code reads cleanly. Set in
# _ready since both fields are populated by RemotePlayerManager pre-add.
var mob_name: String = ""

# Cast state cache. cast_spell_name is "" when not casting; cast_start_time
# is in seconds (Time.get_unix_time_from_system clock). HUD reads these
# directly to render the cast bar and subscribes to cast_started /
# cast_ended for show/hide.
var cast_spell_name: String = ""
var cast_duration: float = 0.0
var cast_start_time: float = 0.0

# The visual's resting height (the pose capsule is drawn from it). A jump
# needs no hop of its own: the server simulates it, so its arc arrives in this
# body's Positions (docs/design/standing_on_scenery.md). The race model is told
# when the body is seen to rise after the jump cue, and when it is down again
# (`_follow_jump`).
var _visual_base_y := 0.0
# The race model's animator; null for a race that keeps the capsule.
var _race_anim: RaceAnimator
# Seconds after the jump cue in which a rise is taken for that jump (the arc
# comes a moment after the cue, by the interpolation's delay); under 0 when
# no jump is cued.
var _jump_cued := -1.0
# Seconds since the model's jump began; under 0 when it is not jumping. And
# whether the body has been seen coming down since it rose.
var _jump_t := -1.0
var _jump_fell := false
var _last_y := 0.0
var _have_last_y := false
const JUMP_CUE_WINDOW := 0.6
# Metres a second up (or down) that is a jump's rise (or fall), well under the
# jump's own 7 m/s and well over a walk up a slope.
const JUMP_RISE_SPEED := 1.5
# A jump that has neither come down nor stopped after this long is over (one
# that landed on a top above where it began has nothing to fall from).
const JUMP_GIVE_UP := 1.5
# Under this many milliseconds after the body was made, a seat it is told of is
# one it already sat in: drawn seated at once, not sitting down.
const SEAT_AT_ONCE_MS := 500
var _born_msec := 0

# What this player is doing, as the server tells it (the pose relay,
# docs/design/pose_relay.md): "standing", "crouching", "sitting", "lying",
# "swimming" or "flying". A pose the race model has clips for (the seat, the
# crouch, and lying, which a feign death is) is its animator's; any other is drawn on the
# capsule (PoseCapsule).
var pose := "standing"
# Whether the model has been laid down for a feign death (lying while alive).
var _feigning := false

@onready var name_label: Label3D = $NameLabel

func _ready() -> void:
	if name_label:
		name_label.text = player_name
	mob_name = player_name
	# Show this peer with their race model so a gnome reads as a gnome to
	# everyone, not just to themselves. race is set pre-add by the manager.
	_race_anim = RaceModel.apply($Visual, race)
	_visual_base_y = $Visual.position.y
	_born_msec = Time.get_ticks_msec()
	# Same group enemies use for "the local target can be set to this" —
	# Targeting.click_target / Combat.set_target branch on the group.
	add_to_group("remote_players")

func set_targeted(_active: bool) -> void:
	# Visual hook — enemies tint their material here. Track 4 leaves remote
	# players un-tinted; the existing target-frame UI is feedback enough.
	# Method exists so combat.set_target's `has_method("set_targeted")` call
	# doesn't no-op confusingly when targeting a peer.
	pass

# Track 6 sub-task 3b: stubs so Combat.deal_spell_damage doesn't crash
# when the target is a peer (the spell path calls these on
# current_target). Server is authoritative on spell damage — no resist
# math on the client. flash_spell_hit's color tint is a visual nice-to-
# have that can land later; for now spell hits show via the floating
# damage number from RemotePlayerManager._on_hit.
func get_spell_resist(_damage_type: int) -> float:
	return 0.0

func flash_spell_hit(_color: Color) -> void:
	pass

func apply_health_update(new_hp: float, new_max_hp: float) -> void:
	# Track 4 sub-task 5: if we're currently in the death state and HP
	# just came back above zero, that's the respawn trigger. Stand the
	# body back up. The dying client's _respawn() sets HP first, then
	# the position snaps via the next Position broadcast.
	var was_dead := is_dead
	hp = new_hp
	max_hp = new_max_hp
	if was_dead and new_hp > 0.0:
		_apply_respawn()
	hp_changed.emit(hp, max_hp)

func apply_mana_update(new_mp: float, new_max_mp: float) -> void:
	mp = new_mp
	max_mp = new_max_mp
	mp_changed.emit(mp, max_mp)

func apply_stamina_update(new_stamina: float, new_max_stamina: float) -> void:
	stamina = new_stamina
	max_stamina = new_max_stamina
	stamina_changed.emit(stamina, max_stamina)

func apply_cast_start(spell_name: String, duration: float) -> void:
	cast_spell_name = spell_name
	cast_duration = maxf(duration, 0.0)
	cast_start_time = Time.get_unix_time_from_system()
	cast_started.emit(spell_name, duration)
	if _race_anim and not is_dead:
		_race_anim.cast_begun()

func apply_cast_complete(_spell_name: String) -> void:
	if cast_spell_name == "":
		return
	cast_spell_name = ""
	cast_duration = 0.0
	cast_ended.emit()
	if _race_anim and not is_dead:
		_race_anim.cast_released()

func apply_cast_fail(_reason: String) -> void:
	if cast_spell_name == "":
		return
	cast_spell_name = ""
	cast_duration = 0.0
	cast_ended.emit()
	if _race_anim:
		_race_anim.cast_broken()

# Track 22.H — server-fanned EntityTarget for this peer. ToT HUD
# subscribes via target_changed; refreshes on any transition
# (including transitions to 0 = no target).
func apply_target_change(new_target_id: int) -> void:
	if new_target_id == target_id:
		return
	target_id = new_target_id
	target_changed.emit(new_target_id)

func is_casting() -> bool:
	return cast_spell_name != ""

func cast_progress_ratio() -> float:
	# 0.0 → just started, 1.0 → full duration elapsed. Used by the HUD to
	# fill the cast bar between server messages.
	if cast_duration <= 0.0:
		return 0.0
	var elapsed := Time.get_unix_time_from_system() - cast_start_time
	return clampf(float(elapsed) / cast_duration, 0.0, 1.0)

func apply_buff_snapshot(names: PackedStringArray, durations: PackedFloat32Array) -> void:
	buff_names = names.duplicate()
	buff_durations = durations.duplicate()
	buffs_changed.emit()

# Track 4 sub-task 5: fall-over animation in place. We freeze the snapshot
# interpolation so the corpse doesn't keep walking, tween the body onto
# its side, and grey out the nameplate so it reads as dead at a glance.
# Stand-up is the inverse — kicked off when apply_health_update sees HP
# return above zero (i.e. the dying client's respawn() landed).
func apply_death() -> void:
	if is_dead:
		return
	is_dead = true
	died.emit(self)
	_jump_cued = -1.0
	_jump_t = -1.0
	_feigning = false
	if _race_anim:
		_race_anim.stop_actions()
	# A model with a death of its own falls and lies by itself; any other body
	# falls as a standing body falls, whatever the pose was.
	PoseCapsule.apply($Visual, "standing", _visual_base_y)
	var model_falls: bool = _race_anim != null and _race_anim.has_death()
	if model_falls:
		_race_anim.died()
	if not model_falls or name_label:
		var tw := create_tween().set_parallel(true)
		if not model_falls:
			tw.tween_property(self, "rotation:x", PI * 0.5, 0.5)
		if name_label:
			tw.tween_property(name_label, "modulate", Color(0.6, 0.6, 0.6, 1.0), 0.5)

func _apply_respawn() -> void:
	is_dead = false
	# Drop the snapshot buffer — once the dying client teleports to bind
	# point, the position would lerp from the death spot to the new spot,
	# which looks like a slide-of-doom. Clearing forces the next Position
	# to snap (cold-start branch in _physics_process).
	_snapshots.clear()
	_last_seq = -1
	if _race_anim:
		_race_anim.revived()
	_draw_pose()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "rotation:x", 0.0, 0.3)
	if name_label:
		tw.tween_property(name_label, "modulate", Color.WHITE, 0.3)

## This player was seen to swing at something in reach (RemotePlayerManager, from
## the hit, miss or evade the server sent): the model swings. A corpse does not.
func show_swing() -> void:
	if _race_anim and not is_dead:
		_race_anim.swing_seen()

## This player was seen to shoot at something out of melee reach (RemotePlayerManager):
## the model draws and looses a bow. A corpse does not.
func show_shot() -> void:
	if _race_anim and not is_dead:
		_race_anim.shot_seen()

## This player took a hit of `amount` (RemotePlayerManager, from the server's
## hit): the model flinches, hard for a big bite of its hit points. A corpse does not.
func show_hit(amount: int) -> void:
	if _race_anim and not is_dead and amount > 0:
		_race_anim.hit_taken(RaceAnimator.is_hard_hit(amount, max_hp))

## The jump relay's cue. The arc is in the Positions, a moment behind the cue
## (the interpolation's delay), so the race model's jump starts when the body
## is seen to rise (`_follow_jump`). A corpse does not jump.
func play_jump() -> void:
	if is_dead:
		return
	_jump_cued = JUMP_CUE_WINDOW

## The pose relay's cue: the server's word on what this player is doing. Kept
## while dead (the corpse lies as it fell) and drawn again on the respawn.
func set_pose(new_pose: String) -> void:
	pose = new_pose if new_pose in PoseCapsule.POSES else "standing"
	if not is_dead:
		_draw_pose()

# The pose as the server told it; in a seat aboard a vehicle, that seat's (one
# stands at a ship's wheel, and sits astride a griffon where the model can).
func _pose_to_draw() -> String:
	var seat_pose := RemoteVehicleManager.seat_pose_of(char_id)
	if seat_pose == "":
		return pose
	if seat_pose == "riding" and (_race_anim == null or not _race_anim.draws_pose("riding")):
		return "sitting"
	return seat_pose

func _draw_pose() -> void:
	var now_pose := _pose_to_draw()
	var clipped: bool = _race_anim != null and _race_anim.draws_pose(now_pose)
	PoseCapsule.apply($Visual, "standing" if clipped else now_pose, _visual_base_y)
	if _race_anim == null:
		return
	var lying: bool = clipped and now_pose == "lying"
	if lying != _feigning:
		_feigning = lying
		if lying:
			_race_anim.died()
		else:
			_race_anim.revived()
	_race_anim.set_swimming(clipped and now_pose == "swimming")
	_race_anim.set_crouched(clipped and now_pose == "crouching")
	_race_anim.set_riding(clipped and now_pose == "riding")
	_race_anim.set_seated(clipped and now_pose == "sitting",
			Time.get_ticks_msec() - _born_msec < SEAT_AT_ONCE_MS)

# One physics step: aboard a vehicle the vehicle's node places the body, so
# there is nothing to interpolate (`_sync_aboard`). On its deck a jump is
# followed by how the body rises over the deck, whatever the ship does; in a
# seat there is none.
func _physics_process(delta: float) -> void:
	if _sync_aboard():
		if RemoteVehicleManager.is_on_deck(char_id):
			_follow_jump(delta, deck_height)
		return
	super(delta)
	_follow_jump(delta, global_position.y)

# The race model's jump, from how the body moves: begun when the body rises
# after a cue, ended when it has come down and stopped (or after JUMP_GIVE_UP).
func _follow_jump(delta: float, y: float) -> void:
	var up := (y - _last_y) / delta if _have_last_y and delta > 0.0 else 0.0
	_last_y = y
	_have_last_y = true
	if _race_anim == null or is_dead:
		return
	if _jump_cued >= 0.0:
		_jump_cued -= delta
		if up > JUMP_RISE_SPEED:
			_jump_cued = -1.0
			_jump_t = 0.0
			_jump_fell = false
			_race_anim.jumped()
		return
	if _jump_t < 0.0:
		return
	_jump_t += delta
	if up < -JUMP_RISE_SPEED:
		_jump_fell = true
	elif (_jump_fell and up > -0.05) or _jump_t > JUMP_GIVE_UP:
		_jump_t = -1.0
		_race_anim.landed()

# Vehicles (docs/design/vehicles.md): aboard one, this player has no position
# of their own. They are where their seat is, or where they stand on its deck,
# and the vehicle's node puts the body there each frame
# (RemoteVehicle.place_riders); the server sends no Position for them. So the
# interpolation stands down while RemoteVehicleManager has them aboard, and
# starts over when they are on foot again: the Positions resume from wherever
# the server set the body down, and the first of them is taken whole.
var _was_aboard := 0
# Just off a vehicle, and not placed by the server's word yet
# (`on_position_update`).
var _set_down_due := false
var _was_seat := -1
# How high on the deck the body is drawn (set with its place).
var deck_height := 0.0

# Whether this player is aboard a vehicle now. On a change of place the
# interpolation starts over, before anything else is done with it, and the
# model is told what carries it, so its feet go by its steps on a deck and not
# by the ship's way over the ground.
func _sync_aboard() -> bool:
	var vehicle := RemoteVehicleManager.vehicle_of(char_id)
	var seat := RemoteVehicleManager.seat_of(char_id)
	if vehicle != _was_aboard or seat != _was_seat:
		# Off a vehicle, the body was last drawn where the vehicle had it.
		_set_down_due = _was_aboard != 0 and vehicle == 0
		_was_aboard = vehicle
		_was_seat = seat
		_snapshots.clear()
		_last_seq = -1
		_have_last_y = false
		if _race_anim:
			_race_anim.set_carrier(RemoteVehicleManager.get_vehicle(vehicle),
					vehicle != 0 and seat != VehicleDefinitions.ON_DECK)
		if not is_dead:
			_draw_pose()
	return vehicle != 0

func on_position_update(pos: Vector3, yaw: float, sequence: int) -> void:
	if _sync_aboard():
		return
	if _set_down_due:
		# The first place the server tells after a vehicle is where it set
		# the body down, alive or dead. A dead body takes no positions, so
		# one killed by the fall as its vehicle ended in the air was drawn
		# dead at its seat's height until it respawned, its corpse on the
		# ground below.
		_set_down_due = false
		if is_dead:
			global_position = pos
			rotation.y = yaw
	super(pos, yaw, sequence)

func _process(delta: float) -> void:
	super(delta)
	# Defensive cast-bar auto-end: if the casting peer crashed before
	# sending CastComplete / CastFail, the cast bar would linger
	# indefinitely without this. 0.5 s grace so a slightly-late server
	# CastComplete doesn't get pre-empted.
	if cast_spell_name == "" or cast_duration <= 0.0:
		return
	var elapsed := Time.get_unix_time_from_system() - cast_start_time
	if elapsed >= cast_duration + 0.5:
		cast_spell_name = ""
		cast_duration = 0.0
		cast_ended.emit()
		if _race_anim:
			_race_anim.cast_broken()

