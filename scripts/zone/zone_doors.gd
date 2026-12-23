class_name ZoneDoors
extends Node3D

# The zone's doors (docs/design/interiors_and_doors.md). The town's builder
# declares each one in its manifest (ZoneTown.manifest()["doors"]): where its
# leaves hang, how they swing and which model they wear. Its shut leaf is one of
# the building's solids, marked as a door in the obstacle data, and a door's
# number is its place among those, the same on the server. This node hangs the
# leaves and stands every door as the server says:
#   * the leaf swings to it (door_leaf.gd);
#   * the obstacle rule's copy here is told (ZoneObstacles.set_open), so this
#     client's body stops at a shut door and walks through an open one just as
#     the server has it.
# Nothing here opens a door. A click asks the server (Targeting, Net.use_door),
# and the answer is a door's new state, sent to everyone, or a line of chat.
#
# A node of its own beside Town: a leaf has physics shapes for the click and the
# camera, and nothing under the dressing nodes may be one (invariant L2).

# How far from a door's middle a body may stand to work it, over the ground and
# up or down (lockstep with the server's DOOR_REACH and DOOR_REACH_UP).
const REACH := 3.5
const REACH_UP := 1.5
# How long a leaf takes to swing.
const SWING_SECS := 0.45
# How far off the leaves are drawn.
const DRAW_RANGE := 220.0
# How near a declared door's middle must be to an obstacle door's to be it.
const SAME_DOOR := 0.1
const MODELS_PATH := "res://assets/models/town/doors.glb"

# door number -> Array[DoorLeaf]
var _leaves: Dictionary = {}
var _obstacles: ZoneObstacles


func _ready() -> void:
	_obstacles = ZoneObstacles.shared()
	hang(ZoneTown.manifest().get("doors", []), _obstacles, load_models())
	Net.world_door_state.connect(_on_door_state)
	Net.world_door_states.connect(_on_door_states)
	_on_door_states()


# Hangs `doors` (the manifest's list), each on the obstacle door it stands in.
# Returns the ones that stand in none, said in the log: such a door would not
# move, and a check fails on it (tools/check_doors.gd).
func hang(doors: Array, obstacles: ZoneObstacles, models: Dictionary) -> Array:
	var lost: Array = []
	for d in doors:
		var id := number_of(d, obstacles)
		if id < 0:
			lost.append(d)
			continue
		var at := Vector3(d["at"][0], d["at"][1], d["at"][2])
		var hung: Array[DoorLeaf] = []
		for l in d["leaves"]:
			var leaf := DoorLeaf.new()
			leaf.name = "Door%d_%d" % [id, hung.size()]
			var model: Array = models.get(l["model"], [null, []])
			leaf.setup(id, Vector3(l["size"][0], l["size"][1], l["size"][2]), float(l["yaw"]), float(l["turn"]), model[0], model[1])
			leaf.position = Vector3(l["hinge"][0], l["hinge"][1], l["hinge"][2])
			leaf.set_meta("door_middle", at)
			add_child(leaf)
			hung.append(leaf)
		_leaves[id] = hung
	if not lost.is_empty():
		push_error("ZoneDoors: %d declared doors stand in no obstacle door; run tools/export_obstacles.gd" % lost.size())
	return lost


# The number of a declared door: the obstacle door whose shut leaf stands where
# it says its own does. -1 when there is none.
static func number_of(door: Dictionary, obstacles: ZoneObstacles) -> int:
	if obstacles == null:
		return -1
	var at := Vector3(door["at"][0], door["at"][1], door["at"][2])
	for id in obstacles.door_count():
		if obstacles.door_middle(id).distance_to(at) <= SAME_DOOR:
			return id
	return -1


# The leaf models by name: [mesh, its surfaces' materials], from the one file
# the town's builder writes them all to.
static func load_models(path: String = MODELS_PATH) -> Dictionary:
	var out := {}
	if not ResourceLoader.exists(path):
		return out
	var root := (load(path) as PackedScene).instantiate()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (n as MeshInstance3D).mesh
		var materials: Array = []
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s)
			materials.append(ZoneTown.material_for(mat.resource_name if mat != null else ""))
		out[String(n.name)] = [mesh, materials]
	root.free()
	return out


func leaves_of(id: int) -> Array:
	return _leaves.get(id, [])


# Whether a body standing at `feet` is near enough to work the door `leaf`
# belongs to. The server decides; this spares it a message it would refuse.
static func within_reach(leaf: DoorLeaf, feet: Vector3) -> bool:
	var at: Vector3 = leaf.get_meta("door_middle")
	return Vector2(at.x - feet.x, at.z - feet.z).length() <= REACH and absf(at.y - feet.y) <= REACH_UP


func _on_door_state(id: int, open: bool) -> void:
	_stand(id, open, false)


# The server's whole word on entering the world: the doors standing open, every
# other one shut.
func _on_door_states() -> void:
	if _obstacles == null:
		return
	for id in _obstacles.door_count():
		_stand(id, Net.open_doors.has(id), true)


func _stand(id: int, open: bool, at_once: bool) -> void:
	if _obstacles != null:
		_obstacles.set_open(id, open)
	for leaf: DoorLeaf in _leaves.get(id, []):
		leaf.stand(open, at_once)
