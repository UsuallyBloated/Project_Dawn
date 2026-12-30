class_name DoorLeaf
extends Area3D

# One leaf of a door (a pair of doors has two), hung on its hinge: the node's
# origin is the foot of the hinge and the leaf runs from it along its own +X.
# ZoneDoors makes one for every leaf the town's builder declared and swings it
# to however the server says the door stands.
#
# The area is the box a right-click lands on (Targeting.interact_at), so an open
# leaf is clicked where it hangs. It has a physics layer of its own, so nothing
# else a click does meets a door, least of all one behind a wall. While the door
# is shut the leaf also stops the camera, with a shape on the camera's own layer.
# No body meets either: what a door does to a body is the obstacle rule's
# business (zone_obstacles.gd).

# Physics layer 6 ("doors" in project.godot), as a bit.
const LAYER := 32

# What the click box adds round the leaf, metres: a leaf seen edge on is a few
# centimetres wide.
const CLICK_DEPTH := 0.3
# How far past the leaf's edges the lamplight is stopped, metres.
const CRACK := 0.03

var door_id := -1
# Whether the door stands open, and how far this leaf turns to do it (radians
# about its hinge, against the clock from above when positive).
var is_open := false
var open_angle := 0.0

var _shut_yaw := 0.0
var _turned := 0.0
var _swing: Tween = null
var _blocker_shape: CollisionShape3D


# Sizes the leaf's boxes and stands it shut. Called before it enters the tree.
# `model` may be null (a door whose model did not load still opens and shuts).
func setup(id: int, size: Vector3, yaw: float, turn: float, model: Mesh, materials: Array) -> void:
	door_id = id
	open_angle = turn
	_shut_yaw = yaw
	rotation.y = yaw
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false
	add_to_group("doors")
	var middle := Vector3(size.x * 0.5, size.y * 0.5, 0.0)
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y, maxf(size.z, CLICK_DEPTH))
	var click := CollisionShape3D.new()
	click.shape = box
	click.position = middle
	add_child(click)

	var body := StaticBody3D.new()
	body.name = "CameraBlocker"
	body.collision_layer = ZoneCameraBlockers.LAYER
	body.collision_mask = 0
	var slab := BoxShape3D.new()
	slab.size = Vector3(size.x, size.y, maxf(size.z, 0.12))
	_blocker_shape = CollisionShape3D.new()
	_blocker_shape.shape = slab
	_blocker_shape.position = middle
	body.add_child(_blocker_shape)
	add_child(body)

	if model != null:
		var drawn := MeshInstance3D.new()
		drawn.name = "Leaf"
		drawn.mesh = model
		for s in materials.size():
			drawn.set_surface_override_material(s, materials[s])
		drawn.visibility_range_end = ZoneDoors.DRAW_RANGE
		add_child(drawn)

	# A shut door keeps the lamplight in (lamp_walls.gd): a box nobody sees,
	# thinner than the leaf and a little larger, or a line of light would fall
	# into the room through the crack about it.
	var stop := MeshInstance3D.new()
	stop.name = "LightStop"
	var board := BoxMesh.new()
	board.size = Vector3(size.x + CRACK * 2.0, size.y + CRACK * 2.0, size.z * 0.4)
	stop.mesh = board
	stop.position = middle
	stop.layers = LampWalls.CASTER
	stop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	stop.visibility_range_end = ZoneDoors.DRAW_RANGE
	add_child(stop)


# Swings the leaf to stand open or shut, or stands it there at once.
func stand(open: bool, at_once: bool = false) -> void:
	is_open = open
	# The camera is held by a shut door from the moment it is shut, and let
	# through from the moment it is not.
	_blocker_shape.set_deferred("disabled", open)
	if _swing != null:
		_swing.kill()
		_swing = null
	var target := open_angle if open else 0.0
	if at_once or not is_inside_tree():
		_turn_to(target)
		return
	_swing = create_tween()
	_swing.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_swing.tween_method(_turn_to, _turned, target, ZoneDoors.SWING_SECS)


func _turn_to(angle: float) -> void:
	_turned = angle
	rotation.y = _shut_yaw + angle


# How far the leaf stands open just now, 0 (shut) to 1.
func openness() -> float:
	return absf(_turned / open_angle) if open_angle != 0.0 else 0.0
