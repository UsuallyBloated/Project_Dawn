@tool
class_name ValleyPlaces
extends Node3D

# The zone's ready-made assets, each a PlacedAsset child of this node
# (scenes/zone/valley.tscn, the world scene's "Assets"). Opened on its own in
# the editor it shows the zone's ground under them, read from
# scenes/world.tscn, so an asset can be set down where it belongs without
# opening the world scene itself; the ground is never saved with it.

const WORLD_SCENE := "res://scenes/world.tscn"
const PAINT := "res://assets/textures/environment/zone_paint.png"


func _enter_tree() -> void:
	if not Engine.is_editor_hint() or get_tree().edited_scene_root != self or has_node("TerrainMesh"):
		return
	var scene: Dictionary = load("res://tools/export_terrain.gd").read_scene(WORLD_SCENE)
	var ground := TerrainMesh.new()
	ground.name = "TerrainMesh"
	ground.grid_size = int(scene["grid_size"])
	ground.cell_size = float(scene["cell_size"])
	ground.heights = scene["heights"]
	ground.paint = load(PAINT)
	add_child(ground)
	move_child(ground, 0)
