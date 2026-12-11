class_name PoseCapsule
extends RefCounted

# How a pose is drawn on a body that has no clips for it yet (the pose relay,
# docs/design/pose_relay.md, decision 5): the body's "Visual" node (the 2 m
# capsule, or a race model riding inside it) squashed, tipped and set down so
# the pose reads from across a camp. Used by other players' bodies, told their
# pose by the server, and by the player's own, which knows its own. A race's
# clips take over from this when they exist.
#
# The visual's origin is the capsule's centre, `base_y` above the feet, so a
# squash keeps the feet on the ground by scaling the height the same way.

# A seated body: lower than a crouch, so the two read apart.
const SIT_SCALE := 0.4
# A crouched body: player.gd's CROUCH_HEIGHT over STAND_HEIGHT, leaning in.
const CROUCH_SCALE := 0.5
const CROUCH_LEAN := 0.25
# Lying flat (a feign death): on its back, resting on the capsule's radius.
const LIE_Y := 0.4
# Swimming: face down with the back just under the surface, which is
# FLOAT_DRAFT (1.3 m) above a floating body's feet.
const SWIM_Y := 1.1

const POSES := ["standing", "crouching", "sitting", "lying", "swimming", "flying"]

## Draw `pose` on `visual`. `lift` is a hop's height on top (a relayed jump).
## An unknown pose draws as standing.
static func apply(visual: Node3D, pose: String, base_y: float, lift: float = 0.0) -> void:
	if visual == null:
		return
	var height := 1.0
	var tilt := 0.0
	var y := base_y
	match pose:
		"crouching":
			height = CROUCH_SCALE
			tilt = -CROUCH_LEAN
			y = base_y * CROUCH_SCALE
		"sitting":
			height = SIT_SCALE
			y = base_y * SIT_SCALE
		"lying":
			tilt = PI * 0.5
			y = LIE_Y
		"swimming":
			tilt = -PI * 0.5
			y = SWIM_Y
	visual.scale = Vector3(1.0, height, 1.0)
	visual.rotation.x = tilt
	visual.position.y = y + lift
