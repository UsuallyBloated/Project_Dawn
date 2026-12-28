class_name RaceAnimator
extends Node

# Plays a race model's animation clips from what its body is doing.
#
# RaceModel adds one of these under a model that came with clips (see
# tools/blender/build_gnome_anims.py). It reads how fast, and which way, the
# body it rides is moving over the ground and plays "idle", or the gait that
# suits the speed (a "walk" for slowed movement, a long-striding "run" for
# the rest), sped up or slowed with the body so the feet keep pace with the
# ground. A body does not always move the way it faces: a gait may come with
# clips of itself run to one side (the legs pointing the way he goes, the trunk
# turned back toward the way he faces), and the one whose way is nearest the
# body's is played, backward for a body going the opposite way. A gait with
# none plays forward or, for a body backing up, in reverse.
#
# Standing is not one loop for ever. A model whose notes give it things to do
# while standing does them between loops of the stand: every loop or few it
# looks round (the head, with the chest following), and every few more it lets
# its weight go over to the other foot, where it has a second stand. Which,
# and when, is this client's own picture: nothing about it is sent, so two
# players need not see it on the same second.
#
# A standing body can still be turned (the player turns it with the mouse). A
# model whose notes give it a turn on the spot shuffles round with the body:
# the clip for that side, geared to the turning itself. Each frame the clip is
# moved on by as much of its loop as the body has turned, so a foot that is
# down stays where it was put on the ground however unevenly the body turns,
# and stops stepping the moment the body stops. When the turning is over the
# feet are wherever the shuffle had them: one of the turn's closes (a few steps
# that bring them home) plays from the nearest point of the loop, and then the
# stand it ends in.
#
# On top of that it plays one-shot clips: a clip played once over whatever the
# body is doing, which then hands back to it. The jump is one: the player
# scripts say when the body leaves the ground (`jumped`) and when it is down
# again (`landed`), since a remote player's hop is drawn on its visual and its
# body never leaves the ground at all. A standing jump is wound up first: the
# player scripts ask (`wind_up`) and hold the body on the ground for as long
# as the knees take to bend and spring. A jump out of a gait that has leaps of
# its own (the run) plays one of those instead: the stride carried off the
# ground and set down again, so the run goes on where the leap ends. Everything
# else is read from movement, so your own character and everyone else's animate
# the same way.
#
# Sitting is not read from movement either: a seated body is one that stands
# still. The body's script says when it sits and when it gets up (`set_seated`):
# the model sits down, plays the seat's loop until told otherwise, and gets up,
# or is blended straight onto its feet when the body is already moving off.
# Seated, the seat is the stand: now and then he looks round or looks up,
# each one loop of the seat that begins and ends as the seat does (its looks).
# Crouching is told the same way (`set_crouched`): a model with a crouched stand
# and gait (the notes mark them `crouched`) plays them while the body crouches,
# the crouched gait at whatever speed the body moves, with no looks, shifts of
# weight or turning steps; one without them plays as it stands.
# Clips the notes mark `sneak` (the first crouch, kept for the Sneak skill)
# are left alone: nothing plays them until that skill exists.
# Swimming is told the same way (`set_swimming`): a model with a stroke and a
# treading-water clip (the notes' `swim_speed` and `tread`) treads where the
# body stays and swims the stroke, paced by its speed in three dimensions, where
# it moves. The model is lifted so the surface is where the notes put it on him
# (`swim_water`) when the body floats, and turned to swim the way it goes: its
# head down as it dives, up as it rises, round to the side it swims to. Backing
# up, a model with a backstroke (`back_speed`) swims on its back, head first.
# Riding is told the same way (`set_riding`): a model with riding clips (the
# notes' `ride`) sits astride the saddle the mount is drawn with, its top
# `ride_seat` under his soles, still or leaning in while the mount carries him;
# nothing on foot plays meanwhile (no gait, seat, jump or turning steps).
# Carried is told the same way (`set_carrier`): aboard a ship the body's own
# movement is its movement over the deck, so everything read here is read in
# the ship's frame. Standing on the deck of one that flies he stands, and his
# feet go by the steps he takes. Held in a place (a seat, the wheel) he neither
# steps nor turns, wherever the ship or his player's view goes. Riding is the
# exception: it is the mount's way over the ground that he leans into.
# Dying is told the same way (`died`, `revived`): the model falls and lies on
# its death's last pose, and does nothing else until the body lives again.
# Killed where it sits it falls back from the seat: the death is taken up
# from the moment its own seat is on the ground (the note `down_at`).
#
# A swing is laid over all of that, not played in place of it: the body's
# script says when it swings (`swing`), and the swing's chest, head and arms go
# over whatever the legs are doing (RaceOverlay), so he swings standing, on the
# run, in the air. Clips the notes mark `over` are never played whole. Standing
# in the combat stance, the legs step into the blow as well: the clip the notes
# mark `step_for` that swing is played under it, the back foot coming forward as
# the blow lands and going back after; moving off cuts it short.
#
# A bow shot is laid over the same way (`shoot`), the string let go
# `shot_release` seconds in, when the game draws the arrow flying.
#
# A hit taken is laid over the same way (`hit_taken`): a flinch, light or hard,
# unless the hands are busy swinging or casting.
#
# A cast is laid over the same way, in two parts: while the spell's bar runs
# the hands work in front of the chest (`cast_begun`, a loop that goes on until
# it is told otherwise), and as the spell goes off they are pushed out and come
# home (`cast_released`, which an instant spell plays by itself). A cast that
# is stopped lets the hands fall (`cast_broken`). Hands that are casting do not
# swing.
#
# Fighting is told the same way (`set_combat`, the player's auto-attack): a model
# with a combat stance (the notes mark it `combat`) stands in it, knees bent and
# fists up, with no looks round or shifts of weight; moving, it runs as ever.
# Another player's body is not told: it takes the stance for a while after each
# swing it is seen to make (`swing_seen`).
#
# On a slope the clips' flat-ground feet are put on the ground under them
# (RaceFootIK, for a model whose notes name its legs): each foot raised or
# lowered to its own ground, the body sunk for the lower one, each foot laid
# along the slope. Only with the body on its feet: never seated, dead,
# swimming or in the air.
#
# Which clips are gaits, how fast each covers ground at its own rate, from what
# speed each is used, which one-shots are a gait's own jumps and which are a
# stand's looks and shifts of weight all come from the model's notes file, so a
# new gait or a new look is a line in the clip script and nothing here.
#
# Purely cosmetic: nothing here feeds position, speed or anything the server
# hears about.

const CLIP_IDLE: StringName = &"idle"
const CLIP_WINDUP: StringName = &"windup"
const CLIP_JUMP: StringName = &"jump"
const CLIP_FALL: StringName = &"fall"
const CLIP_LAND: StringName = &"land"
const CLIP_SIT_DOWN: StringName = &"sit_down"
const CLIP_SIT: StringName = &"sit_idle"
const CLIP_STAND_UP: StringName = &"stand_up"
const CLIP_DEATH: StringName = &"death"
# Laid over the body, not played whole: the main hand's swing and the off hand's
# (for a model whose notes do not say which hand each swing is).
const CLIP_SWING_MAIN: StringName = &"swing_r"
const CLIP_SWING_OFF: StringName = &"swing_l"
const HAND_MAIN: String = "main"
const HAND_OFF: String = "off"
# A hit that takes this share of the body's most hit points or more is a hard
# one: the hard flinch. A light flinch in play gives way to another only once
# HIT_RETAKE of it has run (a hard one at once), so a flurry of blows is not a
# jitter. A flinch comes in over HIT_BLEND_IN seconds: it is a jolt.
const HIT_HARD_SHARE: float = 0.1
const HIT_RETAKE: float = 0.6
const HIT_BLEND_IN: float = 0.04
# Laid over too: the hands at work while a spell's bar runs, and the spell let go.
const CLIP_CAST: StringName = &"cast"
# Laid over too: a bow drawn and loosed.
const CLIP_SHOOT: StringName = &"shoot"
const CLIP_CAST_RELEASE: StringName = &"cast_release"

# Metres a second. Faster than START is moving; slower than STOP is standing
# again. Two numbers, so a body moving at about one speed does not flicker
# between the clips.
const MOVE_START_SPEED: float = 0.5
const MOVE_STOP_SPEED: float = 0.25
# Metres a second a body must drop under a gait's own starting speed before the
# slower gait takes over again: the same guard, between two gaits.
const GAIT_SLACK: float = 0.3
# Degrees nearer the body's way another of a gait's clips must be before it
# takes over from the one playing, so a body moving between two of them does
# not flicker.
const WAY_SLACK: float = 15.0
# Seconds one of a gait's clips takes to blend into another of them: the legs
# swing round to the new way.
const WAY_BLEND: float = 0.2
# Degrees further off a clip played backward is counted than the same clip
# played forward. Straight to his left is the run to the left forward and,
# just as near, the run to the right backward: forward wins.
const BACKWARD_SHY: float = 2.0
# Metres a second under which the body's movement says nothing about its way.
const HEADING_MIN_SPEED: float = 0.05
# Seconds the measured movement takes to settle (a remote body arrives in
# steps), and seconds one clip takes to blend into the next.
const SPEED_SETTLE: float = 0.1
const BLEND: float = 0.15
# Blends around the jump: quick at the take-off and the touch-down, where the
# body's own motion is sudden.
const JUMP_BLEND: float = 0.06
const LAND_BLEND: float = 0.08
# Into the wind-up, and how long a finished wind-up waits for its jump before
# the movement takes the model back (a jump called off without a word).
const WINDUP_BLEND: float = 0.06
const WINDUP_GRACE: float = 0.25
# Sitting down and getting up blend in over SIT_BLEND from whatever the model
# was doing. A body told to get up before it is SIT_COMMITTED of the way through
# sitting down, or one that is already moving off, is blended back onto its feet
# in RISE_BLEND: getting up starts from the ground, and that body is not on it
# (or is not waiting).
const SIT_BLEND: float = 0.12
const SIT_COMMITTED: float = 0.5
const RISE_BLEND: float = 0.2
# Going down into a crouch and coming up out of it blend over CROUCH_BLEND.
const CROUCH_BLEND: float = 0.25
# Taking up the combat stance and dropping it blend over COMBAT_BLEND. Another
# player is not seen to switch auto-attack on (nothing on the wire says so), so
# their body keeps the stance for COMBAT_HOLD seconds after each swing seen.
const COMBAT_BLEND: float = 0.25
const COMBAT_HOLD: float = 6.0
# Casting, the stand is the casting stance (knees bent, a foot back) from the
# bar's start until CAST_HOLD seconds after the spell goes off or is broken; an
# instant spell holds it for its push and CAST_HOLD more. It blends as the
# combat stance does.
const CAST_HOLD: float = 0.5
# A cast's hands come up into place over CAST_RISE seconds, from wherever the
# arms were (hanging, swinging on the run, coming home from the last spell), and
# the spell's push takes over from the hands' circling over CAST_HANDOVER, the
# circle carried on into it: no snap from wherever the bar left them.
const CAST_RISE: float = 0.4
const CAST_HANDOVER: float = 0.3
# Dying blends in over DEATH_BLEND from whatever the model was doing, and a
# body that lives again is blended back onto its feet in REVIVE_BLEND (a
# respawn has moved it elsewhere by then; nobody watches it get up).
const DEATH_BLEND: float = 0.08
# Killed where he sits, the death is taken up from where his seat is already on
# the ground (he does not stand to fall); the blend into it.
const DOWN_BLEND: float = 0.2
const REVIVE_BLEND: float = 0.3
# A landing told sooner than this after the jump is the take-off frame's own
# floor contact, not a landing.
const MIN_AIR_TIME: float = 0.1
# Seconds a gait's own jump waits on its last pose, the leading foot reaching
# for the ground, before the fall takes over. On flat ground the foot lands on
# that pose, a tick or two after the clip ends.
const LEAP_HOLD: float = 0.1
# How many times round the stand's loop the weight stays on one foot before it
# goes over to the other: picked afresh each time, from MIN to MAX. With the
# Gnome's 3.2 s loop that is a shift every 10 to 19 seconds. A look counts as a
# loop: it is one, with the head turned.
const STAND_LOOPS_MIN: int = 3
const STAND_LOOPS_MAX: int = 6
# How many plain loops of the stand pass before he looks round again: picked
# afresh after each look. A look starts every 6 to 13 seconds.
const LOOK_LOOPS_MIN: int = 1
const LOOK_LOOPS_MAX: int = 3
# Degrees a second. A standing body whose facing turns faster than START
# shuffles round with it; slower than STOP it stands again (slower still, and
# each step would hang in the air).
const TURN_START_SPEED: float = 40.0
const TURN_STOP_SPEED: float = 25.0
# The fastest a turn on the spot plays, over its own rate. A flick of the mouse
# can turn the body faster than any feet could follow: past this they slide.
const TURN_RATE_MAX: float = 4.0
# How much turning the shuffle may still owe, as seconds at its fastest: a
# frame's worth. More than that is not made up later (the feet would go on
# stepping under a body that had stopped).
const TURN_OWED: float = 0.02
# Seconds the stand takes to blend into the shuffle, the shuffle into the
# close that ends it, and (for a model with no closes) into the stand.
const TURN_BLEND: float = 0.12
const CLOSE_BLEND: float = 0.06
const TURN_SETTLE: float = 0.25
# A facing that comes round faster than this (degrees a second) was set, not
# turned: a login, a respawn, a port.
const TURN_SNAP_SPEED: float = 2400.0
# The settled turn speed trails off for a while after the turning stops. A body
# that has turned slower than REST_SPEED for REST seconds has stopped, and the
# figure is dropped at once: the close does not wait for it.
const TURN_REST_SPEED: float = 5.0
const TURN_REST: float = 0.06
# How far the body's own up may lean before its facing says nothing (a body
# lying down has no way it faces).
const UPRIGHT: float = 0.9
# How far a gait is sped up or slowed to match the body's speed. Outside this
# the feet slide a little: under MIN the gait would crawl (the run takes over
# from the walk at about four fifths of its own rate), over MAX the legs would
# only blur.
const GAIT_RATE_MIN: float = 0.5
const GAIT_RATE_MAX: float = 4.0
# Swimming. Metres a second (in three dimensions) a swimmer must go past to
# stroke, and come under to tread water again.
const SWIM_START_SPEED: float = 0.35
const SWIM_STOP_SPEED: float = 0.2
# How far the stroke is sped up or slowed for the swimmer's speed. Nothing
# stands on the water, so nothing shows a stroke out of step with the speed:
# these keep it from crawling or blurring.
const SWIM_RATE_MIN: float = 0.6
const SWIM_RATE_MAX: float = 1.8
const SWIM_BLEND: float = 0.3
# Riding. Metres a second the mount must carry him past to lean in (`ride_move`),
# and come under to sit still again; seconds a change of riding clip blends.
const RIDE_START_SPEED: float = 0.5
const RIDE_STOP_SPEED: float = 0.3
const RIDE_BLEND: float = 0.35
# Degrees a swimmer turns head down (or up) at most, diving or rising.
const SWIM_PITCH_MAX: float = 70.0
# Swimming further round than this from the way it faces, it is backing up:
# the stroke plays backward, the model left facing ahead.
const SWIM_BACK: float = 110.0
# Seconds the model's turn and lift take to settle on what the swim asks.
const SWIM_SETTLE: float = 0.25
# Further than this in one physics tick is a teleport (a respawn, a port, a
# login), not a step, and says nothing about speed.
const TELEPORT_STEP: float = 4.0
# `_gait` while a one-shot has the model: nothing of the movement is playing,
# so the next choice starts its clip afresh with a blend.
const NOTHING: int = -2

var _player: AnimationPlayer
var _body: Node3D                 # whose movement is read
var _carrier: Node3D              # what carries it (a ship), or null on the ground
var _held_there: bool = false     # aboard, held in one place: no movement of its own
# The gaits, slowest first: { clip: StringName, ground_speed: float, from_speed: float,
# jumps: Array, ways: Array }. A gait's jumps are its own leaps, each { clip: StringName,
# leaves_at: float, lands_at: float }: the shares of the gait's cycle the leap
# begins in and ends in. Its ways are its clips, each { clip: StringName,
# turned: float }: how many degrees to the left of the way he faces its legs
# run (the gait's own clip: 0).
var _gaits: Array[Dictionary] = []
var _gait: int = -1               # which of them is playing; -1 standing, NOTHING under a one-shot
var _way: float = 0.0             # how far round the legs of the clip in play run (its `turned`)
var _heading: float = 0.0         # the way the body moves, degrees to the left of the way it faces
# The settled movement again, in the body's own frame (x to its left, y ahead):
# kept apart from `_vel` so a body turning as it runs is not read as sliding
# sideways while the world-frame figure catches up with the turn.
var _drift: Vector2 = Vector2.ZERO
var _last_pos: Vector3
var _vel: Vector2 = Vector2.ZERO  # settled movement over the ground, metres a second (x, z)
var _speed: float = 0.0
var _backing: bool = false
# The turns on the spot: each { clip: StringName, turns: float (the degrees to
# the left one loop brings the body round; less than 0, to the right), closes:
# Array }. A turn's closes are the clips that end it, each { clip: StringName,
# at: float (the share of the turn's loop it takes over from), stand:
# StringName (the stand it ends in) }. Empty for a model with none.
var _turns: Array[Dictionary] = []
var _turn: float = 0.0            # the `turns` of the turn in play, or 0 for none
var _spin: float = 0.0            # settled turn of the body's facing, degrees a second to its left
var _last_facing: float = 0.0     # the facing a physics tick ago
var _turn_rest: float = 0.0       # seconds the facing has been still
var _geared_facing: float = 0.0   # the facing a drawn frame ago
var _owed: float = 0.0            # degrees the body has turned that the turn in play has yet to step
# The one-shot playing over the movement, or &"" for none.
var _action: StringName = &""
var _airborne: bool = false
var _air_time: float = 0.0
# Seated: the model sits down and plays the seat, whatever the body's movement
# would choose, until it is told to get up.
var _seated: bool = false
# Crouched: the gaits in play are the crouched ones and the stand is the crouched
# stand. `_other_gaits` holds the set not in play; `_crouch_stand` is the crouched
# stand's clip, or &"" for a model with none (it does not crouch).
var _crouched: bool = false
var _other_gaits: Array[Dictionary] = []
var _crouch_stand: StringName = &""
# In combat (`set_combat`, or a swing seen in the last COMBAT_HOLD seconds) the
# stand is the combat stance, `_combat_stand` (&"" for a model with none).
var _combat_stand: StringName = &""
var _combat: bool = false
var _combat_hold: float = 0.0
# Casting (`cast_begun` until the spell goes off or breaks, then `_cast_hold`
# seconds more) the stand is the casting stance, `_cast_stand` (&"" for none).
var _cast_stand: StringName = &""
var _casting: bool = false
var _cast_hold: float = 0.0
# The step into a blow played under each swing (swing's clip to the step's) while
# the body stands in the combat stance: the back foot comes forward as it strikes.
var _steps: Dictionary = {}
# Each hand's swings ("main", "off"), [clip, share] pairs, the notes' first for a
# hand first. A swing picks one at random by its share, so blow after blow is
# not the same one; with `variety` off it is always the first (for probes).
var _swings: Dictionary = {HAND_MAIN: [], HAND_OFF: []}
var variety: bool = true
# Seconds into the bow shot that the string is let go (the notes' `strike_at`).
var _shoot_release: float = 0.0
# The flinches as the notes mark them: "light" and "hard" over the stand, and
# "guard_light" and "guard_hard" over the combat stance (the hands come up).
var _hits: Dictionary = {"light": [], "hard": [], "guard_light": [], "guard_hard": []}
# Swimming: the stroke and treading water (&"" for a model without them), the
# stroke's metres a second at its own rate, and the surface's height on the
# model above its soles. `_stroking` is whether the stroke is in play.
var _swimming: bool = false
var _swim_clip: StringName = &""
# Riding (`set_riding`): astride a mount, sitting still (`_ride_still`) or carried
# along (`_ride_moving`); &"" for a model with no such clip.
var _riding: bool = false
var _ride_still: StringName = &""
var _ride_moving: StringName = &""
var _ride_carried: bool = false
var _tread_clip: StringName = &""
var _swim_speed: float = 1.0
# The backstroke, if the model has one: played forward when the swimmer backs up
# (its head leads the way he goes); without one the stroke plays backward.
var _back_clip: StringName = &""
var _back_speed: float = 1.0
var _swim_water: float = 0.0
var _stroking: bool = false
var _rise: float = 0.0            # settled rise of the body, metres a second
# The model, its place as RaceModel set it, and how far it is turned and lifted
# for the swim now (each eased toward what the swim asks): `_swim_lift` 0 to 1.
var _model: Node3D
var _model_base: Transform3D
var _swim_lift: float = 0.0
var _swim_pitch: float = 0.0      # degrees, head up
var _swim_yaw: float = 0.0        # degrees, round to his left
# Dead: the model has fallen (`death`) and lies on that clip's last pose, and
# nothing else is played, until the body lives again.
var _dead: bool = false
# What is laid over the body's clip (a swing, a cast), or null for a model with
# nothing to lay over.
var _overlay: RaceOverlay
# What puts the feet on the ground on a slope (RaceFootIK), or null for a model
# whose notes name no legs.
var _feet: RaceFootIK
var _death_down_at: float = 0.0   # seconds into the death at which the seat is on the ground
# The deaths for a body that dies on its feet (the notes' `on_feet`): a limp collapse, one
# picked at random. Dying in the seat plays `death` (from the seat, back is the way down); a
# model with none of these plays `death` whatever it was doing.
var _feet_deaths: Array[StringName] = []
# Where in its cycle the gait takes up again after the jump in play: the share
# a gait's own jump ends in, or under 0 for wherever the gait starts.
var _stride_after: float = -1.0
var _held: float = 0.0            # seconds a gait's own jump has waited on its last pose
var _windup_left: float = 0.0     # seconds of the wind-up still to play; under 0, time since it ended
# The shifts of weight: the stand a shift leaves -> { clip: StringName (the
# shift), to: StringName (the stand it goes to) }. Empty for a model with one stand.
var _shifts: Dictionary = {}
# The looks: a stand -> the clips (Array of StringName) in which he looks round
# from it and comes back to it. Empty for a model with none.
var _looks: Dictionary = {}
var _stand: StringName = CLIP_IDLE   # the stand's loop in play, or the one the fidget in play began in
var _fidget: StringName = &""        # the look or shift of weight in play, or &"" for none
var _fidget_to: StringName = &""     # the stand it ends in
var _last_look: StringName = &""     # the look played last, so the same one seldom follows itself
var _look_asked: StringName = &""    # a look asked for by name (`look_after`), played next in place of a drawn one
var _stand_loops: int = 0            # times round the loop still to go before the weight goes over
var _look_loops: int = 0             # plain loops still to go before he looks round
var _stand_at: float = 0.0           # where the stand's loop was a tick ago, to see it come round


# Add an animator under `model` (a freshly instanced race model) if it came
# with an AnimationPlayer. `notes` is the model's `*_anim.tres`: a Resource
# whose `clips` metadata says which clips loop, for a gait how fast it covers
# ground and from what speed it is used, and for a gait's own jump which gait
# and where in its cycle, and for a look or a shift of weight which stand it
# leaves and which it goes to (a look: the same one). Returns the animator, or
# null for a model with no clips.
static func attach(model: Node3D, notes: Resource) -> RaceAnimator:
	var players: Array[Node] = model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty() or notes == null:
		return null
	var player: AnimationPlayer = players[0]
	var animator := RaceAnimator.new()
	animator.name = "RaceAnimator"
	animator._player = player
	var clips: Dictionary = notes.get_meta("clips", {})
	for clip: String in clips:
		if not player.has_animation(clip):
			continue
		var facts: Dictionary = clips[clip]
		if bool(facts.get("loop", false)):
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		if bool(facts.get("sneak", false)):
			continue  # set aside for the Sneak skill, which is not built: nothing plays it
		if facts.has("swim_speed"):
			animator._swim_clip = StringName(clip)
			animator._swim_speed = maxf(float(facts["swim_speed"]), 0.01)
			continue
		if facts.has("back_speed"):
			animator._back_clip = StringName(clip)
			animator._back_speed = maxf(float(facts["back_speed"]), 0.01)
			continue
		if bool(facts.get("tread", false)):
			animator._tread_clip = StringName(clip)
			continue
		if facts.has("ride"):
			if str(facts["ride"]) == "moving":
				animator._ride_moving = StringName(clip)
			else:
				animator._ride_still = StringName(clip)
			continue
		if StringName(clip) == CLIP_DEATH:
			animator._death_down_at = float(facts.get("down_at", 0.0))
		if bool(facts.get("on_feet", false)):
			animator._feet_deaths.append(StringName(clip))
			continue
		if not is_zero_approx(float(facts.get("turns", 0.0))):
			animator._turns.append({"clip": StringName(clip), "turns": float(facts["turns"]), "closes": []})
		if bool(facts.get("combat", false)):
			animator._combat_stand = StringName(clip)
			continue
		if bool(facts.get("casting", false)):
			animator._cast_stand = StringName(clip)
			continue
		if StringName(clip) == CLIP_SHOOT:
			animator._shoot_release = float(facts.get("strike_at", 0.0))
		if facts.has("step_for"):
			animator._steps[StringName(str(facts["step_for"]))] = StringName(clip)
			continue
		var crouched: bool = bool(facts.get("crouched", false))
		if crouched and float(facts.get("ground_speed", 0.0)) <= 0.0:
			animator._crouch_stand = StringName(clip)
		if float(facts.get("ground_speed", 0.0)) > 0.0:
			(animator._other_gaits if crouched else animator._gaits).append({
				"clip": StringName(clip),
				"ground_speed": float(facts["ground_speed"]),
				"from_speed": float(facts.get("from_speed", 0.0)),
				"jumps": [],
				"ways": [{"clip": StringName(clip), "turned": 0.0}],
			})
	animator._gaits.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["from_speed"] < b["from_speed"])
	for clip: String in clips:
		var facts: Dictionary = clips[clip]
		if not player.has_animation(clip):
			continue
		var leaves := StringName(str(facts.get("from_idle", "")))
		var goes_to := StringName(str(facts.get("to_idle", "")))
		if player.has_animation(leaves) and player.has_animation(goes_to):
			if leaves == goes_to:
				if not animator._looks.has(leaves):
					animator._looks[leaves] = []
				animator._looks[leaves].append(StringName(clip))
			else:
				animator._shifts[leaves] = {"clip": StringName(clip), "to": goes_to}
		for turn: Dictionary in animator._turns:
			if turn["clip"] == StringName(str(facts.get("closes", ""))) and player.has_animation(str(facts.get("stand", ""))):
				turn["closes"].append({
					"clip": StringName(clip),
					"at": float(facts.get("at", 0.0)),
					"stand": StringName(str(facts["stand"])),
				})
		for gait: Dictionary in animator._gaits:
			if gait["clip"] == StringName(str(facts.get("turned_of", ""))):
				gait["ways"].append({"clip": StringName(clip), "turned": float(facts.get("turned", 0.0))})
		if not facts.has("of_gait"):
			continue
		for gait: Dictionary in animator._gaits:
			if gait["clip"] == StringName(str(facts["of_gait"])):
				gait["jumps"].append({
					"clip": StringName(clip),
					"leaves_at": float(facts.get("leaves_at", 0.0)),
					"lands_at": float(facts.get("lands_at", 0.0)),
				})
	for clip: String in clips:
		var hit: String = str((clips[clip] as Dictionary).get("hit", ""))
		if player.has_animation(clip) and animator._hits.has(hit):
			animator._hits[hit].append(StringName(clip))
	for clip: String in clips:
		var hand: String = str((clips[clip] as Dictionary).get("hand", ""))
		if player.has_animation(clip) and animator._swings.has(hand):
			animator._swings[hand].append([StringName(clip), float(clips[clip].get("share", 1.0))])
	for hand: String in animator._swings:
		# the one named in the constants first: what a probe with no variety swings
		var first: StringName = CLIP_SWING_MAIN if hand == HAND_MAIN else CLIP_SWING_OFF
		animator._swings[hand].sort_custom(func(a: Array, b: Array) -> bool:
			return a[0] == first and b[0] != first)
	animator._overlay = RaceOverlay.make(player, notes)
	var skels: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		animator._feet = RaceFootIK.make(skels[0] as Skeleton3D, notes)
	if animator._overlay != null:
		for clip: String in clips:
			var over: String = str((clips[clip] as Dictionary).get("over", ""))
			if over != "":
				animator._overlay.add(StringName(clip), StringName(over))
	if animator._tread_clip == &"":
		animator._swim_clip = &""                   # a stroke with nowhere to stop is no swim
	animator._swim_water = float(notes.get_meta("swim_water", 0.0))
	animator._model = model
	animator._model_base = model.transform
	model.add_child(animator)
	# Ahead of the model's AnimationPlayer in the tree, so each frame this reads
	# the body's turn and sets the clip's rate before the player moves the clip on.
	model.move_child(animator, 0)
	return animator


func _ready() -> void:
	_body = _find_body()
	if _feet != null:
		_feet.body = _body
	_read_from_here()
	_stand_afresh(0.0)


## What carries the body: a ship whose deck it is on, or null for the ground.
## From here its movement is its movement in that frame; the change itself is no
## movement. `held` is a body kept in one place aboard (a seat, the wheel).
func set_carrier(carrier: Node3D, held: bool = false) -> void:
	if carrier == _carrier and held == _held_there:
		return
	_carrier = carrier
	_held_there = held
	if _body == null:
		return
	_read_from_here()
	_vel = Vector2.ZERO
	_drift = Vector2.ZERO
	_speed = 0.0
	_rise = 0.0


# Where the body is and how it is turned, as its movement is read: in the world,
# in the frame of what carries it, or nowhere at all for one held in its place.
func _seen() -> Transform3D:
	if _riding:
		return _body.global_transform
	if _held_there:
		return Transform3D.IDENTITY
	if not _carried():
		return _body.global_transform
	return _carrier.global_transform.affine_inverse() * _body.global_transform


func _carried() -> bool:
	return is_instance_valid(_carrier) and _carrier.is_inside_tree()


# The body's place and facing now are where its next movement is read from.
func _read_from_here() -> void:
	_last_pos = _seen().origin
	_last_facing = _facing()
	_geared_facing = _last_facing


# The gearing of a turn on the spot: the clip is moved on, this frame, by as
# much of its loop as the body has turned since the last one (backward, if the
# body has turned back), as far as its fastest rate allows.
func _process(delta: float) -> void:
	if _overlay != null:
		_overlay.advance(delta)
	_place_swimmer(delta)
	var facing: float = _facing()
	var turned: float = rad_to_deg(wrapf(facing - _geared_facing, -PI, PI))
	_geared_facing = facing
	if _turn == 0.0 or delta <= 0.0:
		return
	var length: float = _player.current_animation_length
	var most: float = TURN_RATE_MAX * absf(_turn) / length      # degrees a second
	_owed = clampf(_owed + turned, -most * TURN_OWED, most * TURN_OWED)
	var stepped: float = clampf(_owed, -most * delta, most * delta)
	_owed -= stepped
	_player.speed_scale = stepped / _turn * length / delta


# The body the model rides: the nearest CharacterBody3D above it (the player or
# a remote player), or failing that the model itself.
func _find_body() -> Node3D:
	var node: Node = get_parent()
	while node != null:
		if node is CharacterBody3D:
			return node
		node = node.get_parent()
	return get_parent() as Node3D


func _physics_process(delta: float) -> void:
	var seen: Transform3D = _seen()
	var here: Vector3 = seen.origin
	var step := Vector2(here.x - _last_pos.x, here.z - _last_pos.z)
	var risen: float = here.y - _last_pos.y
	_last_pos = here
	var facing: float = _facing()
	var turned: float = wrapf(facing - _last_facing, -PI, PI)
	_last_facing = facing
	if delta <= 0.0 or step.length() > TELEPORT_STEP:
		return
	_note_turn(rad_to_deg(turned), delta)
	var settle: float = 1.0 - exp(-delta / SPEED_SETTLE)
	_vel = _vel.lerp(step / delta, settle)
	_speed = _vel.length()
	_rise = lerpf(_rise, risen / delta, settle)
	# the body faces its -Z with its left at -X
	var ahead: Vector3 = -seen.basis.z
	var left: Vector3 = -seen.basis.x
	var own := Vector2(step.dot(Vector2(left.x, left.z)), step.dot(Vector2(ahead.x, ahead.z)))
	_drift = _drift.lerp(own / delta, settle)
	_heading = _heading_now()
	if _feet != null:
		# the feet go on the ground only with the body on them
		_feet.wanted = not (_dead or _swimming or _seated or _airborne or _riding or _held_there or _carried())
	if _combat_hold > 0.0:
		_combat_hold -= delta
		if _combat_hold <= 0.0:
			_combat_hold = 0.0
			_take_stand()
	if _cast_hold > 0.0:
		_cast_hold -= delta
		if _cast_hold <= 0.0:
			_cast_hold = 0.0
			_take_stand()
	if _dead:
		return
	if _swimming:
		_swim()
		return
	if _riding:
		_ride()
		return
	if _seated:
		# Sitting down runs to its last pose, which is the seat's first: the
		# seat's loop takes over with nothing to blend, and its looks come round
		# as the stand's do.
		if _action == CLIP_SIT_DOWN and not _player.is_playing():
			_action = &""
			_seat_afresh(0.0)
		elif _action == &"":
			_tend_stand()
		return
	if _airborne:
		_air_time += delta
		# The jump runs out while the body is still coming down (off a ledge,
		# or onto lower ground): the legs keep reaching for the ground.
		if _action != CLIP_FALL and _jump_over(delta) and _player.has_animation(CLIP_FALL):
			_action = CLIP_FALL
			_player.play(CLIP_FALL, BLEND)
		return
	if _action == CLIP_WINDUP:
		# Held on its last pose, up on the toes, until the body leaves the
		# ground (`jumped`); the other one-shots hand back as they near their end.
		_windup_left -= delta
		if _windup_left > -WINDUP_GRACE:
			return
		_action = &""
		_gait = NOTHING
	elif _action != &"":
		if (_action == CLIP_STAND_UP or _steps.values().has(_action)) and _speed > MOVE_START_SPEED:
			# moving off before he is up, or in the middle of a step into a blow: the gait
			# takes him from where he is
			_action = &""
			_gait = NOTHING
			_choose_clip(RISE_BLEND)
			return
		if not _near_end():
			return
		_action = &""
		_gait = NOTHING
	_choose_clip()


# ---- one-shots ---------------------------------------------------------------

## Play `clip` once over whatever the body is doing; the movement takes the
## model back as the clip ends. A clip the model lacks is ignored.
func play_once(clip: StringName, blend: float = BLEND) -> void:
	if _dead or not _player.has_animation(clip):
		return
	_action = clip
	_turn = 0.0
	_player.speed_scale = 1.0
	_player.play(clip, blend)


## The body swings: one of the main hand's swings, or with `offhand` one of the
## off hand's, picked at random by its share, is laid over whatever the model is
## doing, and standing in the combat stance the back foot steps forward into it.
## A model with no swing ignores it, and so does a dead body. `which` names the
## swing instead of the dice (films and probes).
func swing(offhand: bool = false, which: StringName = &"") -> void:
	if _dead or _overlay == null or (_overlay.clip() == CLIP_CAST and _overlay.held()):
		return
	# A blow is a fight: standing, he is in the combat stance. With auto-attack on
	# he is already; off (a strike skill, another player's swing seen) he takes it
	# up for COMBAT_HOLD seconds, not from the straight-legged idle.
	if not _combat:
		_combat_hold = COMBAT_HOLD
		_take_stand()
	_eyes_front()
	var clip: StringName = which if which != &"" and _overlay.has(which) \
			else _pick_swing(HAND_OFF if offhand else HAND_MAIN)
	_overlay.play(clip)
	# Standing in the combat stance, the back foot steps forward into the blow. On
	# the move the legs are the gait's; a step already in play runs on.
	if _steps.has(clip) and in_combat() and _wanted_stand() == _combat_stand and _action == &"" \
			and _gait < 0 and _turn == 0.0 and not (_seated or _swimming or _airborne or _riding):
		play_once(_steps[clip])


## The body was seen to swing, and nothing says with which hand (another
## player's hit or miss: the wire names the attacker alone). No hand swings
## twice while its own swing is still in play, so a swing seen during the main
## hand's is the off hand's; any other is the main hand's.
func swing_seen() -> void:
	var offhand: bool = _overlay != null and is_main_swing(_overlay.clip())
	swing(offhand)


## The body was struck: a flinch is laid over whatever the model is doing, the
## hard one for a hard hit (`is_hard_hit`), a light one picked at random
## otherwise. Fighting (`in_combat`), the hands come up to protect him (the
## guard flinches); otherwise they jerk. A swing or a cast in play keeps the
## arms (no flinch); dead or in the water there is none.
func hit_taken(hard: bool = false) -> void:
	if _dead or _swimming or _overlay == null:
		return
	var prefix: String = "guard_" if in_combat() and not _hits["guard_light"].is_empty() else ""
	var pool: Array = _hits[prefix + "hard"] if hard and not _hits[prefix + "hard"].is_empty() \
			else _hits[prefix + "light"]
	if pool.is_empty():
		return
	if _overlay.held():
		var current: StringName = _overlay.clip()
		if not _hits.values().any(func(clips: Array) -> bool: return clips.has(current)):
			return
		if not hard and _overlay.through() < HIT_RETAKE * _player.get_animation(current).length:
			return
	var clip: StringName = pool[0] if not variety or pool.size() == 1 else pool[randi() % pool.size()]
	_overlay.play(clip, HIT_BLEND_IN)


## The body shoots a bow: drawn and loosed, laid over whatever the model is
## doing. A shot is a fight: standing, he takes up the combat stance a while
## and his hips and feet turn sideways under the shot. A model with no bow shot
## ignores it, and so does a dead body; hands that are casting do not shoot.
func shoot() -> void:
	if _dead or _overlay == null or not _overlay.has(CLIP_SHOOT) or (_overlay.clip() == CLIP_CAST and _overlay.held()):
		return
	_combat_hold = COMBAT_HOLD
	_take_stand()
	_eyes_front()
	_overlay.play(CLIP_SHOOT)
	# On the move the legs are the gait's and only the upper body turns.
	if _steps.has(CLIP_SHOOT) and in_combat() and _wanted_stand() == _combat_stand and _action == &"" \
			and _gait < 0 and _turn == 0.0 and not (_seated or _swimming or _airborne or _riding):
		play_once(_steps[CLIP_SHOOT])


## Another player's body was seen to shoot (a blow from further off than a
## melee weapon reaches): it shoots, as the player's own does.
func shot_seen() -> void:
	shoot()


## Seconds into the bow shot that the string is let go (0 for a model with none).
func shot_release() -> float:
	return _shoot_release if _overlay != null and _overlay.has(CLIP_SHOOT) else 0.0


## Whether a hit of `amount` against a body of `max_hp` is a hard one.
static func is_hard_hit(amount: float, max_hp: float) -> bool:
	return max_hp > 0.0 and amount >= HIT_HARD_SHARE * max_hp


## Whether `clip` is one of the main hand's swings.
func is_main_swing(clip: StringName) -> bool:
	if _swings[HAND_MAIN].is_empty():
		return clip == CLIP_SWING_MAIN
	return _swings[HAND_MAIN].any(func(pair: Array) -> bool: return pair[0] == clip)


# One of a hand's swings by its share (with no variety, its first). A model
# whose notes name no off hand's swing swings the main hand's; one whose notes
# name no hands at all swings the clips the constants name.
func _pick_swing(hand: String) -> StringName:
	var pairs: Array = _swings[hand] if not _swings[hand].is_empty() else _swings[HAND_MAIN]
	if pairs.is_empty():
		return CLIP_SWING_OFF if hand == HAND_OFF and _overlay.has(CLIP_SWING_OFF) else CLIP_SWING_MAIN
	if not variety or pairs.size() == 1:
		return pairs[0][0]
	var total: float = 0.0
	for pair: Array in pairs:
		total += float(pair[1])
	var roll: float = randf() * total
	for pair: Array in pairs:
		roll -= float(pair[1])
		if roll < 0.0:
			return pair[0]
	return pairs[-1][0]


## The body begins a spell with a bar to run: its hands work in front of it,
## over whatever the model is doing, until the cast is released or broken. A
## model with no cast ignores it, and so does a dead body.
func cast_begun() -> void:
	if _dead or _overlay == null or not _overlay.has(CLIP_CAST):
		return
	_casting = true
	_take_stand()
	_eyes_front()
	_overlay.play(CLIP_CAST, CAST_RISE, CAST_RISE)


## The spell goes off: the hands are pushed out and come home. After
## `cast_begun` it takes over from the loop; with no cast begun (an instant
## spell) it is the whole of the cast.
func cast_released() -> void:
	if _dead or _overlay == null or not _overlay.has(CLIP_CAST_RELEASE):
		return
	_casting = false
	_cast_hold = _player.get_animation(CLIP_CAST_RELEASE).length + CAST_HOLD
	_take_stand()
	_eyes_front()
	_overlay.play(CLIP_CAST_RELEASE, CAST_RISE, CAST_HANDOVER)


## The cast was stopped before it went off (the caster moved, was hit, let it
## go): the hands fall. Nothing else that is laid over is touched.
func cast_broken() -> void:
	if _casting:
		_casting = false
		_cast_hold = CAST_HOLD
	if _overlay != null and _overlay.clip() == CLIP_CAST and _overlay.held():
		_overlay.stop()


## The clip laid over the body (a swing, a cast), or &"" for none: for probes.
func laid_over() -> StringName:
	return _overlay.clip() if _overlay != null else &""


## How much of it shows, 0 to 1: for probes.
func laid_over_weight() -> float:
	return _overlay.weight() if _overlay != null and _overlay.is_active() else 0.0


## The body sits down (true) or gets up. Seated, the model plays `sit_down` and
## then the seat's loop, whatever the body does, until it is told to get up:
## then `stand_up`, unless the body is already moving off or had barely begun to
## sit, when it is blended straight back onto its feet. `at_once` puts a body
## that is already seated (a player who comes into view sitting) in the seat
## with no sitting down. A model with no seat ignores it, and so does a swimmer.
func set_seated(seated: bool, at_once: bool = false) -> void:
	if _dead or _swimming or _riding or seated == _seated or not _player.has_animation(CLIP_SIT):
		return
	_seated = seated
	_airborne = false
	_stride_after = -1.0
	_turn = 0.0
	_fidget = &""
	_player.speed_scale = 1.0
	if seated:
		_gait = NOTHING
		if at_once or not _player.has_animation(CLIP_SIT_DOWN):
			_action = &""
			_seat_afresh(0.0 if at_once else BLEND)
		else:
			_action = CLIP_SIT_DOWN
			_player.play(CLIP_SIT_DOWN, SIT_BLEND)
		return
	var barely: bool = _action == CLIP_SIT_DOWN and _player.is_playing() \
			and _player.current_animation_position < SIT_COMMITTED * _player.current_animation_length
	_action = &""
	_gait = NOTHING
	if barely or _speed > MOVE_START_SPEED or not _player.has_animation(CLIP_STAND_UP):
		_choose_clip(RISE_BLEND)
	else:
		play_once(CLIP_STAND_UP, SIT_BLEND)


## Whether the model is seated (or sitting down): for probes.
func is_seated() -> bool:
	return _seated


## Whether this model has clips of its own for a pose of the pose relay
## (PoseCapsule.POSES): standing, the seat, the crouch, and lying (its death, which a feign
## death plays too). Any other pose is drawn on the capsule (PoseCapsule).
func draws_pose(pose: String) -> bool:
	match pose:
		"standing":
			return true
		"sitting":
			return _player.has_animation(CLIP_SIT)
		"crouching":
			return _crouch_stand != &""
		"lying":
			return has_death()
		"swimming":
			return _swim_clip != &""
		"riding":
			return _ride_still != &""
	return false


## How far over the body's soles the model is drawn (player.gd, on a stair): the
## feet reach for the treads by as much (RaceFootIK).
func set_lift(lift: float) -> void:
	if _feet != null:
		_feet.lift = lift


## The body crouches, or stands up out of a crouch. A model with a crouched stand
## plays it, and its crouched gait, until told otherwise; one without plays as it
## stands. A one-shot in play (a landing, getting up) runs on and hands over to the
## crouch or the stand as it ends; sitting, dead or in the air, the crouch is taken
## up when that ends.
func set_crouched(crouched: bool) -> void:
	if crouched == _crouched or _crouch_stand == &"":
		return
	_crouched = crouched
	var in_play: Array[Dictionary] = _gaits
	_gaits = _other_gaits
	_other_gaits = in_play
	_gait = NOTHING
	_turn = 0.0
	if _dead or _seated or _airborne or _action != &"":
		return
	_choose_clip(CROUCH_BLEND)


## Whether the model is crouched: for probes.
func is_crouched() -> bool:
	return _crouched


## The body fights (true: the player's auto-attack is on) or stops. A model with
## a combat stance stands in it while it fights: the knees bent, the fists up, no
## looks round or shifts of weight. Moving, it runs as ever; it is the stand that
## changes. A body standing when it is told takes it up at once.
func set_combat(on: bool) -> void:
	if on == _combat:
		return
	_combat = on
	_take_stand()


## Whether the model stands in its combat stance when it stands: for probes.
func in_combat() -> bool:
	return _combat_stand != &"" and (_combat or _combat_hold > 0.0)


## Whether the model stands in its casting stance when it stands: for probes.
func in_cast_stance() -> bool:
	return _cast_stand != &"" and (_casting or _cast_hold > 0.0)


## The stand the body takes when it stands still now: for probes.
func wanted_stand() -> StringName:
	return _wanted_stand()


# The stand the body should be in now: crouched, the crouch's; casting, the
# casting stance (ahead of the combat stance: the spell's hands and feet); in
# combat, the combat stance; otherwise the idle.
func _wanted_stand() -> StringName:
	if _crouched and _crouch_stand != &"":
		return _crouch_stand
	if in_cast_stance():
		return _cast_stand
	if in_combat():
		return _combat_stand
	return CLIP_IDLE


# Whether `clip` is one of the stands taken for a while (combat, casting), which
# the idle's own stands and fidgets give way to.
func _set_stand(clip: StringName) -> bool:
	return clip != &"" and (clip == _combat_stand or clip == _cast_stand)


# A body standing still takes up the stand it should be in (into or out of the
# combat stance) at once; anything else picks it up when it next stands.
func _take_stand() -> void:
	if _dead or _seated or _swimming or _airborne or _riding or _action != &"" or _gait >= 0 or _turn != 0.0:
		return
	var want: StringName = _wanted_stand()
	if _stand == want or (want == CLIP_IDLE and not _set_stand(_stand) and not _set_stand(_fidget_to)):
		return
	_stand_afresh(COMBAT_BLEND)


## The body is in swimming-depth water, or has come out of it. A model with a
## stroke and a treading-water clip treads or swims until told otherwise, and is
## lifted and turned for it (`_place_swimmer`); one without plays as it stands.
## Whatever was playing gives way to it: a jump, a landing, getting up, a seat.
func set_swimming(swimming: bool) -> void:
	if swimming == _swimming or _swim_clip == &"":
		return
	_swimming = swimming
	_stroking = false
	_airborne = false
	_action = &""
	_stride_after = -1.0
	_turn = 0.0
	_fidget = &""
	_gait = NOTHING
	_player.speed_scale = 1.0
	if _dead:
		return
	if swimming:
		_seated = false
		_riding = false
		_player.play(_tread_clip, SWIM_BLEND)
	else:
		_choose_clip(SWIM_BLEND)


## Whether the model is swimming: for probes.
func is_swimming() -> bool:
	return _swimming


## The body rides a mount, or has got off it. A model with a riding clip sits
## astride the saddle (its top `ride_seat` under the soles in the notes: the
## mount model is drawn there) until told otherwise, still or leaning in as the
## mount carries him; one without plays as it stands. Whatever was playing gives
## way to it: a seat, a jump, getting up, a step into a blow. Swings, casts and
## bow shots are laid over it as over anything else.
func set_riding(riding: bool) -> void:
	if riding == _riding or _ride_still == &"":
		return
	_riding = riding
	_seated = false
	_airborne = false
	_action = &""
	_stride_after = -1.0
	_turn = 0.0
	_fidget = &""
	_gait = NOTHING
	_player.speed_scale = 1.0
	if _dead:
		return
	if _body != null and (_held_there or _carried()):
		_read_from_here()   # astride he is read over the ground, and off it aboard
	if riding:
		_ride_carried = false
		_player.play(_ride_still, RIDE_BLEND)
	else:
		_choose_clip(RIDE_BLEND)


## Whether the model is riding: for probes.
func is_riding() -> bool:
	return _riding


# A tick astride: sitting still, or leaning in while the mount carries him.
func _ride() -> void:
	var carried: bool = _speed > (RIDE_STOP_SPEED if _ride_carried else RIDE_START_SPEED)
	var clip: StringName = _ride_moving if carried and _ride_moving != &"" else _ride_still
	_ride_carried = carried
	if _player.current_animation != clip:
		_player.play(clip, RIDE_BLEND)


## Degrees the model is turned head up (less than 0, head down) and round to the
## left for the swim now: for probes.
func swim_turn() -> Vector2:
	return Vector2(_swim_pitch, _swim_yaw)


# A tick in the water: the stroke while the body moves, treading water while it
# stays, the stroke paced by the speed. Backing up, the backstroke, or the stroke
# played backward for a model with none.
func _swim() -> void:
	var speed: float = Vector2(_speed, _rise).length()
	if not _stroking and speed > SWIM_START_SPEED:
		_stroking = true
	elif _stroking and speed < SWIM_STOP_SPEED:
		_stroking = false
	var backing: bool = _stroking and _swim_backing()
	var want: StringName = _tread_clip
	if _stroking:
		want = _back_clip if backing and _back_clip != &"" else _swim_clip
	if _player.current_animation != want:
		_player.play(want, SWIM_BLEND)
	if _stroking:
		var pace: float = _back_speed if want == _back_clip else _swim_speed
		var reverse: bool = backing and want != _back_clip
		_player.speed_scale = clampf(speed / pace, SWIM_RATE_MIN, SWIM_RATE_MAX) * (-1.0 if reverse else 1.0)
	else:
		_player.speed_scale = 1.0


# Whether the swimmer is backing up: moving, and more than SWIM_BACK degrees
# round from where he faces.
func _swim_backing() -> bool:
	return _speed > SWIM_STOP_SPEED and absf(_heading) > SWIM_BACK


# The model lifted and turned for the swim, eased in and out: lifted so the
# surface is at `_swim_water` on him while the body floats (the body floats
# ZoneLayout.FLOAT_DRAFT under the surface), turned head down or up with the way
# he swims, and round to the side he swims to. About the point on him at the
# surface, so a turn does not carry his head away from where it was.
func _place_swimmer(delta: float) -> void:
	if _model == null:
		return
	var lift_to: float = 1.0 if _swimming and not _dead else 0.0
	var pitch_to: float = 0.0
	var yaw_to: float = 0.0
	if lift_to > 0.0 and _stroking:
		var backing: bool = _swim_backing()
		var level: float = _speed * (-1.0 if backing else 1.0)
		pitch_to = clampf(rad_to_deg(atan2(_rise, maxf(absf(level), 0.01))) * (-1.0 if backing else 1.0),
				-SWIM_PITCH_MAX, SWIM_PITCH_MAX)
		if not backing and _speed > SWIM_STOP_SPEED:
			yaw_to = clampf(_heading, -SWIM_BACK, SWIM_BACK)
		elif backing and _back_clip != &"":
			# the backstroke's head leads: turned from straight behind to the way he goes
			yaw_to = _heading - signf(_heading) * 180.0
	if is_equal_approx(_swim_lift, lift_to) and is_zero_approx(_swim_pitch - pitch_to) \
			and is_zero_approx(_swim_yaw - yaw_to) and lift_to == 0.0:
		return
	var ease: float = 1.0 - exp(-delta / SWIM_SETTLE) if delta > 0.0 else 1.0
	_swim_lift = lerpf(_swim_lift, lift_to, ease)
	_swim_pitch = lerpf(_swim_pitch, pitch_to, ease)
	_swim_yaw = lerpf(_swim_yaw, yaw_to, ease)
	if lift_to == 0.0 and absf(_swim_lift) < 0.005 and absf(_swim_pitch) < 0.1 and absf(_swim_yaw) < 0.1:
		_swim_lift = 0.0
		_swim_pitch = 0.0
		_swim_yaw = 0.0
		_model.transform = _model_base
		return
	# The surface's point on him, in the parent's frame: his soles are at the
	# body's feet, which RaceModel put `_model_base.origin.y + feet_y` above the
	# parent's origin, so measure from the soles as the notes do.
	var mount_y: float = (_model.get_parent() as Node3D).position.y if _model.get_parent() is Node3D else 0.0
	var pivot := Vector3(0.0, _swim_water - mount_y, 0.0)
	var lift := Vector3(0.0, (ZoneLayout.FLOAT_DRAFT - _swim_water) * _swim_lift, 0.0)
	var turn := Basis(Vector3.UP, deg_to_rad(_swim_yaw)) * Basis(Vector3.RIGHT, deg_to_rad(_swim_pitch))
	_model.transform = Transform3D(Basis.IDENTITY, pivot + lift) * Transform3D(turn, Vector3.ZERO) \
			* Transform3D(Basis.IDENTITY, -pivot) * _model_base


## Whether the model has a death of its own. The body's script then leaves the
## falling and the lying to it, and does not tip the body over itself.
func has_death() -> bool:
	return _player.has_animation(CLIP_DEATH)


## The body has died: the model falls and lies where it fell, whatever it was
## doing, and plays nothing else until `revived`.
func died() -> void:
	if _dead or not has_death():
		return
	_combat_hold = 0.0
	_casting = false
	_cast_hold = 0.0
	# On the ground already: seated, or far enough into sitting down that getting
	# up again would play (`set_seated`'s own line).
	var down: bool = _seated and (_action != CLIP_SIT_DOWN or not _player.is_playing()
			or _player.current_animation_position >= SIT_COMMITTED * _player.current_animation_length)
	_dead = true
	_seated = false
	_riding = false          # a death ends a ride; the game says if he rides again
	_airborne = false
	_stride_after = -1.0
	_turn = 0.0
	_fidget = &""
	_gait = NOTHING
	_player.speed_scale = 1.0
	if _overlay != null:
		_overlay.drop()
	if down and _death_down_at > 0.0:
		_action = CLIP_DEATH
		_player.play(CLIP_DEATH, DOWN_BLEND)
		_player.seek(_death_down_at, true)
	else:
		_action = _feet_death() if not down else CLIP_DEATH
		_player.play(_action, DEATH_BLEND)


# The death for a body that dies on its feet: one of the collapses (with no variety, the
# first), or `death` for a model with none.
func _feet_death() -> StringName:
	if _feet_deaths.is_empty():
		return CLIP_DEATH
	if not variety or _feet_deaths.size() == 1:
		return _feet_deaths[0]
	return _feet_deaths[randi() % _feet_deaths.size()]


## The body lives again (a respawn, a resurrection): it is on its feet.
func revived() -> void:
	if not _dead:
		return
	_dead = false
	_action = &""
	_gait = NOTHING
	_choose_clip(REVIVE_BLEND)


## Whether the model lies dead: for probes.
func is_dead() -> bool:
	return _dead


## A jump is asked for. Standing, the model first bends its knees and springs
## (the `windup` clip) and the body should leave the ground only as that ends:
## this returns the seconds to wait before `jumped`. Moving, already in the
## air, or on a model with no wind-up, it plays nothing and returns 0: jump now.
func wind_up() -> float:
	if _seated or _dead or _riding:
		return 0.0
	if _action == CLIP_WINDUP:
		return maxf(_windup_left, 0.0)
	if _airborne or _speed > MOVE_START_SPEED or not _player.has_animation(CLIP_WINDUP):
		return 0.0
	play_once(CLIP_WINDUP, WINDUP_BLEND)
	_windup_left = _player.get_animation(CLIP_WINDUP).length
	return _windup_left


## The body has left the ground in a jump. Out of a gait with leaps of its own
## it plays the one that suits the stride; otherwise the standing jump.
func jumped() -> void:
	if _dead or _riding:
		return
	_seated = false          # a body in the air is not sitting, whatever it was last told
	var leap: Dictionary = _gait_jump()
	var clip: StringName = leap.get("clip", CLIP_JUMP)
	if not _player.has_animation(clip):
		return
	_airborne = true
	_air_time = 0.0
	_held = 0.0
	_stride_after = float(leap.get("lands_at", -1.0))
	play_once(clip, JUMP_BLEND)


## The body is on the ground. Safe to tell every frame: it means something
## only after a jump. Moving, the gait takes the landing in its stride;
## standing, the knees take it (`land`).
func landed() -> void:
	if not _airborne or _air_time < MIN_AIR_TIME:
		return
	_airborne = false
	_action = &""
	_gait = NOTHING
	var stride: float = _stride_after
	_stride_after = -1.0
	if _speed <= MOVE_START_SPEED and _player.has_animation(CLIP_LAND):
		play_once(CLIP_LAND, LAND_BLEND)
	else:
		_choose_clip(LAND_BLEND, stride)


## Drop any one-shot and hand the model back to the movement (flight, a
## teleport mid-jump: the body is no longer doing what the clip shows).
func stop_actions() -> void:
	_airborne = false
	_stride_after = -1.0
	if _action == &"" or _seated or _dead:
		return
	_action = &""
	_gait = NOTHING
	_choose_clip()


func _near_end() -> bool:
	var length: float = _player.current_animation_length
	return not _player.is_playing() or length <= 0.0 \
		or _player.current_animation_position >= length - BLEND


# The playing gait's own jump for where its stride is now: the leap that leaves
# from nearest this point of the cycle, so the legs have the least to make up
# (with a leap off either foot, never more than a quarter of a stride). Empty
# when standing, backing up, running to one side, under a one-shot, or in a
# gait with no leap of its own: the standing jump serves.
func _gait_jump() -> Dictionary:
	if _gait < 0 or _backing or _way != 0.0 or _action != &"":
		return {}
	var through: float = _through()
	var best: Dictionary = {}
	var nearest: float = INF
	for leap: Dictionary in _gaits[_gait]["jumps"]:
		var apart: float = absf(fposmod(through - float(leap["leaves_at"]) + 0.5, 1.0) - 0.5)
		if apart < nearest:
			nearest = apart
			best = leap
	return best


# Whether the jump in play has run out with the body still in the air. The
# standing jump hands over as it nears its end. A gait's own jump is played to
# its last pose, which is the one its foot lands on, and waits there a moment.
func _jump_over(delta: float) -> bool:
	if _action == CLIP_JUMP:
		return _near_end()
	if _player.is_playing():
		return false
	_held += delta
	return _held > LEAP_HOLD


# ---- movement ----------------------------------------------------------------

# The way the body is moving, in degrees to the left of the way it faces: 0
# ahead, 90 to its left, -90 to its right, 180 back. Standing still, the way it
# last moved.
func _heading_now() -> float:
	if _drift.length_squared() <= HEADING_MIN_SPEED * HEADING_MIN_SPEED:
		return _heading
	return rad_to_deg(atan2(_drift.x, _drift.y))


# Which of gait `index`'s clips suits the way the body is moving, and whether it
# is to play backward: [turned, backing]. The clip whose legs run nearest the
# body's way, or nearest the opposite way for a body backing up along it. A way
# the legs can run forward is taken before the same one backward (to his left
# is a run to the left, not a run to the right in reverse: BACKWARD_SHY), and
# the clip in play is kept until another is nearer by WAY_SLACK.
func _wanted_way(index: int) -> Array:
	var turned: float = 0.0
	var backing: bool = false
	var nearest: float = INF
	if index == _gait:
		turned = _way
		backing = _backing
		nearest = _off_way(_way, _backing) - WAY_SLACK
	for back: bool in [false, true]:
		for way: Dictionary in _gaits[index]["ways"]:
			var off: float = _off_way(float(way["turned"]), back) + (BACKWARD_SHY if back else 0.0)
			if off < nearest:
				nearest = off
				turned = float(way["turned"])
				backing = back
	return [turned, backing]


# Degrees between the way the body moves and the way a clip whose legs run
# `turned` round carries it, played forward or backward.
func _off_way(turned: float, backing: bool) -> float:
	return absf(wrapf(_heading - turned - (180.0 if backing else 0.0), -180.0, 180.0))


# Gait `index`'s clip whose legs run `turned` round.
func _way_clip(index: int, turned: float) -> StringName:
	for way: Dictionary in _gaits[index]["ways"]:
		if is_equal_approx(float(way["turned"]), turned):
			return way["clip"]
	return _gaits[index]["clip"]


# The way the body faces, in radians round its upright (more is to its left).
func _facing() -> float:
	var back: Vector3 = _seen().basis.z
	return atan2(back.x, back.z)


# The body's facing came `turned` degrees round to its left in a tick `delta`
# long: settle that into how fast it is turning.
func _note_turn(turned: float, delta: float) -> void:
	var rate: float = turned / delta
	if absf(rate) > TURN_SNAP_SPEED:
		return
	if _body.global_basis.y.y < UPRIGHT:
		rate = 0.0
	if absf(rate) < TURN_REST_SPEED:
		_turn_rest += delta
		if _turn_rest >= TURN_REST:
			_spin = 0.0
			return
	else:
		_turn_rest = 0.0
	_spin = lerpf(_spin, rate, 1.0 - exp(-delta / SPEED_SETTLE))


# The turn on the spot that suits how the standing body's facing is turning:
# its `turns`, or 0 for none (the model has none, or the body is not turning
# fast enough to step round). The turn in play is kept until the turning has
# clearly stopped or gone the other way.
func _wanted_turn() -> float:
	if _crouched:
		return 0.0      # no turning steps in a crouch: carried round where he crouches
	var fast: float = absf(_spin)
	var same: bool = _turn != 0.0 and signf(_turn) == signf(_spin)
	if fast < (TURN_STOP_SPEED if same else TURN_START_SPEED):
		return 0.0
	for turn: Dictionary in _turns:
		if signf(float(turn["turns"])) == signf(_spin):
			return float(turn["turns"])
	return 0.0


# The turn on the spot whose loop brings the body `turns` degrees round.
func _turn_of(turns: float) -> Dictionary:
	for turn: Dictionary in _turns:
		if is_equal_approx(float(turn["turns"]), turns):
			return turn
	return {}


# `stride` is where in its cycle a gait starting afresh takes up (after a
# gait's own jump: where the leap set it down); under 0, at its start.
func _choose_clip(blend: float = BLEND, stride: float = -1.0) -> void:
	var want: int = _wanted_gait()
	var way: Array = _wanted_way(want) if want >= 0 else [0.0, false]
	var turn: float = _wanted_turn() if want < 0 else 0.0
	if want != _gait or (want >= 0 and not is_equal_approx(float(way[0]), _way)) \
			or not is_equal_approx(turn, _turn):
		if want < 0 and turn != 0.0:
			# The shuffle from its start, where the inside foot lifts and the other
			# is where the stand has it. Held there: `_process` moves it on.
			_fidget = &""
			_owed = 0.0
			_player.speed_scale = 0.0
			_player.play(_turn_of(turn)["clip"], TURN_BLEND if _gait == -1 else blend)
		elif want < 0 and _turn != 0.0:
			_close_turn()
		elif want < 0:
			_stand_afresh(blend)
		else:
			# From one gait to another, and from one of a gait's clips to another,
			# the step carries over: every one starts as the left foot lands, so
			# the same share of the way through the new clip has the same foot forward.
			var through: float = _through() if _gait >= 0 else maxf(stride, 0.0)
			_player.play(_way_clip(want, float(way[0])), WAY_BLEND if want == _gait else blend)
			if through > 0.0:
				_player.seek(through * _player.current_animation_length, true)
		_gait = want
		_way = float(way[0])
		_turn = turn
	elif _gait < 0 and _turn == 0.0:
		_tend_stand()
	_backing = bool(way[1])
	if _gait >= 0:
		_player.speed_scale = gait_rate(_gait, _speed) * (-1.0 if _backing else 1.0)
	elif _turn == 0.0:
		_player.speed_scale = 1.0


# The turning has stopped with the feet wherever the shuffle had them. The
# turn's close for the nearest point of its loop steps them home and ends in a
# stand's first pose; `_tend_stand` then plays that stand on, as it does after a
# look. A model with no closes blends back into the stand.
func _close_turn() -> void:
	var through: float = _through()
	var best: Dictionary = {}
	var nearest: float = INF
	for close: Dictionary in _turn_of(_turn)["closes"]:
		var apart: float = absf(fposmod(through - float(close["at"]) + 0.5, 1.0) - 0.5)
		if apart < nearest:
			nearest = apart
			best = close
	if best.is_empty():
		_stand_afresh(TURN_SETTLE)
		return
	_stand = best["stand"]
	_fidget = best["clip"]
	_fidget_to = _stand
	_stand_loops = randi_range(STAND_LOOPS_MIN, STAND_LOOPS_MAX)
	_look_loops = randi_range(LOOK_LOOPS_MIN, LOOK_LOOPS_MAX)
	_stand_at = 0.0
	_player.speed_scale = 1.0
	_player.play(_fidget, CLOSE_BLEND)


# Standing, from anything else. Always the same stand: the landing ends in it
# and the wind-up starts from it. The first look and the first shift of weight
# come a few loops on.
func _stand_afresh(blend: float) -> void:
	_stand = _wanted_stand()
	_fidget = &""
	_stand_loops = randi_range(STAND_LOOPS_MIN, STAND_LOOPS_MAX)
	_look_loops = randi_range(LOOK_LOOPS_MIN, LOOK_LOOPS_MAX)
	_stand_at = 0.0
	if _player.has_animation(_stand):
		_player.play(_stand, blend)


# Seated, from sitting down (or coming into view seated): the seat is the stand
# whose looks are played, the first a few loops on.
func _seat_afresh(blend: float) -> void:
	_stand = CLIP_SIT
	_fidget = &""
	_look_loops = randi_range(LOOK_LOOPS_MIN, LOOK_LOOPS_MAX)
	_stand_loops = STAND_LOOPS_MAX
	_stand_at = 0.0
	_player.play(CLIP_SIT, blend)


# Standing on: every loop or few he looks round, and every few more the weight
# goes over to the other foot. Each of those is a clip as long as the stand's
# loop that is the loop exactly as it begins, so it takes over as the loop comes
# round with nothing to blend; it ends as the loop of the stand it goes to
# begins, and that takes over the same way.
func _tend_stand() -> void:
	if _fidget != &"":
		if _player.is_playing():
			return
		if (in_combat() or in_cast_stance()) and _fidget_to != _wanted_stand():
			# a turn's close ends in the idle's stand: fighting or casting it is a stance
			_stand_afresh(COMBAT_BLEND)
			return
		if _fidget_to != _stand:
			_stand_loops = randi_range(STAND_LOOPS_MIN, STAND_LOOPS_MAX)
		else:
			_stand_loops -= 1
			_look_loops = randi_range(LOOK_LOOPS_MIN, LOOK_LOOPS_MAX)
		_stand = _fidget_to
		_fidget = &""
		_stand_at = 0.0
		_player.play(_stand, 0.0)
		return
	if _shifts.is_empty() and _looks.is_empty():
		return
	var at: float = _player.current_animation_position
	if at < _stand_at:
		_stand_loops -= 1
		_look_loops -= 1
		if _stand_loops <= 0 and _shifts.has(_stand):
			_fidget = _shifts[_stand]["clip"]
			_fidget_to = _shifts[_stand]["to"]
		elif _look_loops <= 0 and _looks.has(_stand) and (_overlay == null or not _overlay.is_active()):
			_fidget = _look_asked if _looks[_stand].has(_look_asked) else _next_look(_looks[_stand])
			_look_asked = &""
			_fidget_to = _stand
		if _fidget != &"":
			_player.play(_fidget, 0.0)
			_player.seek(at, true)
			return
	_stand_at = at


# A body that swings or casts has its eyes on what it is doing: it does not
# look round between blows, or while its hands are at work. A look
# in play gives way to its stand (the look is that stand's loop with the look on
# top, so the stand takes over at the same point of the loop), and the next
# look and the next shift of weight are put off.
func _eyes_front() -> void:
	_look_loops = maxi(_look_loops, LOOK_LOOPS_MAX)
	_stand_loops = maxi(_stand_loops, STAND_LOOPS_MIN)
	if _fidget == &"" or _fidget_to != _stand or _player.current_animation != _fidget:
		return
	var at: float = _player.current_animation_position
	_fidget = &""
	_player.play(_stand, BLEND)
	_player.seek(at, true)
	_stand_at = at


# One of a stand's looks, at random. The one played last is drawn again only if
# it comes up twice running, so he seldom looks the same way twice.
func _next_look(looks: Array) -> StringName:
	var look: StringName = looks[randi() % looks.size()]
	if look == _last_look:
		look = looks[randi() % looks.size()]
	_last_look = look
	return look


## Have the weight go over to the other foot the next time the stand's loop
## comes round, without waiting out its count: for probes and previews.
func shift_weight_soon() -> void:
	_stand_loops = 1


## Have him look round after `loops` more plain loops of the stand (1: the next
## time it comes round; a large number: not at all), in place of the count
## picked for him, and with `look` that one of the stand's looks: for probes
## and previews.
func look_after(loops: int, look: StringName = &"") -> void:
	_look_loops = loops
	_look_asked = look


# Which gait suits the speed now: -1 for standing. The gait that is playing is
# kept until the speed is clearly another's.
func _wanted_gait() -> int:
	if _gaits.is_empty():
		return -1
	if _gait < 0:
		if _speed <= MOVE_START_SPEED:
			return -1
	elif _speed < MOVE_STOP_SPEED:
		return -1
	var want: int = 0
	for i in _gaits.size():
		var from_speed: float = _gaits[i]["from_speed"]
		# the gait in play, and those under it, are given up only with slack
		if _speed >= (from_speed - GAIT_SLACK if i <= _gait else from_speed):
			want = i
	return want


# How far through its clip the playing gait is, 0 to 1.
func _through() -> float:
	var length: float = _player.current_animation_length
	return fposmod(_player.current_animation_position, length) / length if length > 0.0 else 0.0


# How fast gait `index`'s clip plays for a body moving at `speed` metres a second.
func gait_rate(index: int, speed: float) -> float:
	return clampf(speed / float(_gaits[index]["ground_speed"]), GAIT_RATE_MIN, GAIT_RATE_MAX)


# What is playing now: for probes and the debug console.
func current_clip() -> StringName:
	# a one-shot that has played out and is held on its last pose is still the clip shown
	var now: String = _player.current_animation
	return StringName(now if now != "" else _player.assigned_animation)


# Whether the clip in play is played backward (the body is backing up along the
# way its legs run): for probes.
func is_backing() -> bool:
	return _backing


# How far round, in degrees to the left of the way he faces, the legs of the
# clip in play run: for probes.
func way() -> float:
	return _way


# How fast the body's facing is turning, settled, in degrees a second to its
# left: for probes.
func spin() -> float:
	return _spin
