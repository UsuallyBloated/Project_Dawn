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
# creature died): a sack on the ground.
var creature_name: String = ""

# The slain creature's own model, or null (a capsule, or a sack).
var _body: CreatureModel = null
const FALL_WAIT := 0.25
const FALLEN_WITHIN := 2.0
# A dropped sack is drawn a little over life size and glows up to this much.
const SACK_SCALE := 1.25
const SACK_GLOW := 0.22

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

# What a player dropped: a pilgrim's sack, the fat one when there is coin in it,
# a tied bundle for a single thing. It breathes a little gold light, so it can be
# found in the grass and at night.
func _build_sack() -> void:
	var piece := "loot_bag"
	if has_coins():
		piece = "loot_bag_rich"
	elif items.size() == 1:
		piece = "loot_bundle"
	var sack := PieceModels.instance(piece)
	if sack != null:
		sack.rotation.y = fposmod(bag_id * 2.399, TAU)
		sack.scale = Vector3.ONE * SACK_SCALE
		add_child(sack)
		var worn := sack.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		worn.emission_enabled = true
		worn.emission = Color(1.0, 0.62, 0.15)
		worn.emission_energy_multiplier = 0.0
		RoomShade.own(worn)
		sack.set_surface_override_material(0, worn)
		var glow := create_tween().set_loops()
		glow.tween_property(worn, "emission_energy_multiplier", SACK_GLOW, 1.1).set_trans(Tween.TRANS_SINE)
		glow.tween_property(worn, "emission_energy_multiplier", 0.02, 1.1).set_trans(Tween.TRANS_SINE)

	var col := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.45
	col.shape = shape
	col.position.y = 0.25
	add_child(col)

const LOOT_RANGE := 6.0

# Looting is right-click, with the rest of the world-interact grammar: the tap
# resolves centrally in Targeting.interact_at, which range-gates and opens the
# window. (LOOT_RANGE above is kept as the reference the old F/left-click paths
# shared; interact_at mirrors it as INTERACT_RANGE_LOOT.)
