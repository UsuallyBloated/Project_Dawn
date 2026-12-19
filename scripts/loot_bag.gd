class_name LootBag
extends Area3D

# `items` is the user-facing entry list:
#   [{item: ItemData, count: int}, ...]
# RemoteLootBagManager writes the entries from each LootBagSpawn broadcast
# (path → load() → ItemData).
var items: Array = []

# PD_W0014 — coin sitting on this corpse, shown in the loot window.
# Server-authoritative; written by RemoteLootBagManager from each
# LootBagSpawn snapshot. Looting any item (or Take All) credits it
# server-side and a re-snapshot zeroes these.
var coin_platinum: int = 0
var coin_gold: int = 0
var coin_silver: int = 0
var coin_copper: int = 0

func has_coins() -> bool:
	return coin_platinum > 0 or coin_gold > 0 or coin_silver > 0 or coin_copper > 0

# Track 5 sub-task 4 — the server's id for this bag, which the loot window's
# Take buttons send. Its lifecycle is driven by LootBagSpawn / EntityDespawn
# broadcasts (the server despawns it after LOOT_BAG_LINGER_SECS).
var bag_id: int = -1

# PD_W0021 — the dead creature's name, set by RemoteLootBagManager before
# add_child. Non-empty means this drop came from a kill: render a body with a
# "<creature>'s corpse" nameplate. Empty means a player-dropped public bag (no
# creature died): keep the legacy golden sack.
var creature_name: String = ""

# The slain creature's own model, or null (a capsule, or a sack).
var _body: CreatureModel = null
const FALL_WAIT := 0.25
const FALLEN_WITHIN := 2.0

# Emitted whenever `items` is reassigned from outside (server re-snap-
# shot after a LootItem / LootAll). LootWindow subscribes to refresh
# its row list.
signal items_changed

func _ready() -> void:
	input_ray_pickable = true
	collision_layer = 4
	collision_mask = 0
	add_to_group("loot_bags")

	if creature_name.is_empty():
		_build_sack()
	else:
		_build_body()


# A slain creature's body — the same gray capsule + white "<creature>'s corpse"
# nameplate a player corpse uses (scripts/corpse_body.gd), with a body-sized
# click collider and no bob (a body rests on the ground, it doesn't float).
func _build_body() -> void:
	_body = CreatureModel.make(creature_name)
	if _body == null:
		CorpseBody.build(self, creature_name)
	else:
		add_child(_body)
		_body.lie_dead()
		_body.visible = false
		CorpseBody.plate(self, creature_name)
		# The bag and the mob's death come in either order.
		get_tree().create_timer(FALL_WAIT).timeout.connect(_lie_where_it_fell)
	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.7
	col.shape = shape
	col.position.y = 0.3
	add_child(col)

# The mob itself stays a few seconds, falling, before the server takes it away:
# this body lies hidden, turned the same way, and shows as that one goes. One
# that finds no such mob (its player has just come into view) shows at once.
func _lie_where_it_fell() -> void:
	if not is_instance_valid(_body):
		return
	for mob in get_tree().get_nodes_in_group("remote_enemies"):
		if mob.is_dead and mob.mob_name == creature_name \
				and mob.global_position.distance_to(global_position) < FALLEN_WITHIN:
			_body.rotation.y = mob.rotation.y
			mob.tree_exited.connect(_body.show)
			return
	# The same way for everyone who comes by.
	_body.rotation.y = fposmod(bag_id * 2.399, TAU)
	_body.show()

# A player-dropped public bag — the legacy bobbing golden sphere.
func _build_sack() -> void:
	var mesh_inst := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.25
	sphere.height = 0.5
	mesh_inst.mesh = sphere

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.7, 0.55, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(0.8, 0.5, 0.0)
	mat.emission_energy_multiplier = 0.6
	mesh_inst.set_surface_override_material(0, mat)
	add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.45
	col.shape = shape
	add_child(col)

	var tween := create_tween().set_loops()
	tween.tween_property(mesh_inst, "position:y", 0.2, 0.9).set_trans(Tween.TRANS_SINE)
	tween.tween_property(mesh_inst, "position:y", -0.05, 0.9).set_trans(Tween.TRANS_SINE)

const LOOT_RANGE := 6.0

# Looting is right-click, with the rest of the world-interact grammar: the tap
# resolves centrally in Targeting.interact_at, which range-gates and opens the
# window. (LOOT_RANGE above is kept as the reference the old F/left-click paths
# shared; interact_at mirrors it as INTERACT_RANGE_LOOT.)
