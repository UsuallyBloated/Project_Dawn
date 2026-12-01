class_name ReadableSign
extends FriendlyNPC

# Something in the world to read: the town's notice board, a signpost at a
# gate. A right-click within reach opens its text in the dialogue window (a
# tree in data/dialogue_definitions.gd under `npc_name`); a left-click does
# nothing, since a sign is no target. The sign's shape is drawn by the zone's
# scenery (zone_town.gd); this node is only the box a click lands on and the
# name that floats over it. zone_readables.gd places one per entry of
# ZoneLayout.READABLES.
#
# Client-only: reading costs nothing and tells the server nothing.

@export var npc_name: String = ""


# Sizes the click box (wide, tall, deep; it stands on the node's origin) and
# sets how high the name floats. Called before the node enters the tree.
func setup(size: Vector3, label_height: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var holder := $CollisionShape3D as CollisionShape3D
	holder.shape = shape
	holder.position = Vector3(0, size.y * 0.5, 0)
	($NameLabel as Label3D).position = Vector3(0, label_height, 0)


func _register() -> void:
	add_to_group("readables")


func _display_name() -> String:
	return npc_name
