class_name ZoneReadables
extends Node3D

# The things in the zone a player can read: one ReadableSign per entry of
# ZoneLayout.READABLES (Coldrun's notice board, a signpost at each parting of
# the roads), stood where zone_town.gd draws its shape. Kept apart from the
# dressing nodes on purpose: a sign's click box is a collision shape, and
# nothing under Town or Landmarks may be one (invariant L2).

const SIGN_SCENE := preload("res://scenes/readable_sign.tscn")

@export var terrain_path := NodePath("../TerrainMesh")


func _ready() -> void:
	var terrain := get_node_or_null(terrain_path) as TerrainMesh
	for entry in ZoneLayout.READABLES:
		var at: Vector2 = entry["at"]
		var q := ZoneLayout.to_world_xz(at)
		var ground := terrain.height_at(q.x, q.y) if terrain != null else 0.0
		var readable := SIGN_SCENE.instantiate() as ReadableSign
		readable.name = (entry["name"] as String).replace(" ", "")
		readable.npc_name = entry["name"]
		readable.setup(entry["size"], entry["label"])
		readable.transform = LowPoly.at(ZoneLayout.to_world(at, ground), ZoneLayout.yaw_to_world(entry["yaw"]))
		add_child(readable)
