@tool
class_name PlacedAsset
extends Node3D

# One ready-made asset standing in the zone (scripts/zone/zone_assets.gd): a
# camp, a den, a ruin. Drag its scene from assets/placeable/ into
# scenes/zone/valley.tscn, move it and turn it with the editor's own handles;
# it stands itself on the ground, whatever height it is dropped at, and is
# rebuilt where it is left. Then run tools/export_obstacles.gd, so the server
# learns what stops a body there (docs/reference/placing_assets.md).
#
# Only where it stands (x and z), its turn about the vertical and its scale
# count.

# How long the editor waits after the last move before it builds again.
const REBUILD_WAIT := 0.25

@export var asset := "":
	set(value):
		asset = value
		_rebuild_soon()
# Two of the same camp with another number are laid out differently.
@export var variant := 0:
	set(value):
		variant = value
		_rebuild_soon()
# Metres it is set down into the ground (a rock on a slope).
@export var sink := 0.0:
	set(value):
		sink = value
		_rebuild_soon()

var built: ZoneAssets = null
var _waiting := false


func _validate_property(property: Dictionary) -> void:
	if property.name == "asset":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(ZoneAssets.names())


func _ready() -> void:
	set_notify_transform(Engine.is_editor_hint())
	_rebuild()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_rebuild_soon()


# Where it stands on the map, and its turn there (counterclockwise).
func map_point() -> Vector2:
	return ZoneLayout.to_map(global_position)


func map_turn() -> float:
	return global_rotation.y


func _rebuild_soon() -> void:
	if not Engine.is_editor_hint() or _waiting or not is_inside_tree():
		return
	_waiting = true
	await get_tree().create_timer(REBUILD_WAIT).timeout
	_waiting = false
	_rebuild()


func _rebuild() -> void:
	if built != null:
		built.queue_free()
		built = null
	var terrain := _ground()
	if terrain == null or asset == "":
		return
	built = ZoneAssets.of(asset, map_point(), map_turn(), terrain, global_basis.get_scale().x, variant)
	built.set_meta("quiet", true)
	built.drop = sink
	add_child(built)


# The zone's ground: the TerrainMesh beside one of the nodes above.
func _ground() -> TerrainMesh:
	var node := get_parent()
	while node != null:
		var found := node.get_node_or_null("TerrainMesh") as TerrainMesh
		if found != null:
			return found
		node = node.get_parent()
	return null
