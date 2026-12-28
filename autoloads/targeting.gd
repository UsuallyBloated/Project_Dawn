extends Node

# World targeting and the right-click interact router: tab cycling, group-slot
# keys, left-click = target, right-click (tap) = interact.

# A right-click landed on another player. The HUD owns the inspect window, so
# it does the range check and the request.
signal inspect_requested(player: RemotePlayer)
# A click on a door was sent to the server: which way it was asked to stand.
signal door_requested(door: int, open: bool)

# What a click's ray meets: everything but the camera's blockers (a click
# reaches what it reached before the camera learned to stop at walls) and the
# doors, which only `_door_under` looks for.
const CLICK_MASK := 0xFFFFFFFF & ~(ZoneCameraBlockers.LAYER | DoorLeaf.LAYER)

var _tab_index := 0
var _camera: Camera3D = null
var _player: Node3D = null
# Server entity id of the current target, kept by id because a despawn frees
# the node without clearing Combat's target. 0 = none, or no server id.
var _target_entity_id := 0
# The target that despawned a moment ago, and when. A despawn clears the
# target (Combat, when the node leaves); a charm re-keys a creature by a
# despawn of its old id and a spawn of its new one, and if the two arrive on
# different frames the replacement finds no target to move. It may still take
# it for this long, while nothing else has been targeted.
const REPLACED_GRACE_MS := 1000
var _gone_target_id := 0
var _gone_at_ms := 0

func _ready() -> void:
	Combat.target_changed.connect(_on_target_changed)
	Net.world_entity_replaced.connect(_on_entity_replaced)
	Net.world_entity_despawn.connect(_on_entity_despawn)

func _on_target_changed(node) -> void:
	_target_entity_id = Combat.target_server_id(node)

func _on_entity_despawn(id: int) -> void:
	if id != 0 and id == _target_entity_id:
		_gone_target_id = id
		_gone_at_ms = Time.get_ticks_msec()

# A charm landing or ending re-keys the creature under a new id (the server's
# enemy and pet ids live in separate ranges). EQ keeps one entity throughout,
# so if it was our target, the new id becomes our target. A target that is now
# a pet is no longer a fight: auto-attack stops, as EQ refuses attacks on a
# group-mate's pet (the charmer's own pet was never attackable).
func _on_entity_replaced(old_id: int, new_id: int) -> void:
	if old_id == 0:
		return
	var just_gone: bool = old_id == _gone_target_id and Combat.current_target == null \
		and Time.get_ticks_msec() - _gone_at_ms <= REPLACED_GRACE_MS
	if old_id != _target_entity_id and not just_gone:
		return
	_gone_target_id = 0
	var node: Node = RemoteEnemyManager.get_by_id(new_id)
	if node == null:
		node = RemotePetManager.get_by_id(new_id)
	if node == null or not is_instance_valid(node):
		return
	Combat.set_target(node)
	if node is RemotePet and Combat.is_auto_attacking:
		Combat.toggle_auto_attack()

func register_camera(cam: Camera3D) -> void:
	_camera = cam

func register_player(node: Node3D) -> void:
	_player = node

func unregister_player() -> void:
	_player = null

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.is_action("target_cycle"):
		_cycle_target()
		return
	# F2–F6 → group members 1–5 (F1/self is handled in the HUD).
	for slot in range(1, 6):
		if event.is_action("target_group_%d" % slot):
			_target_group_slot(slot)
			return

# Target the Nth (1-based) other member of the group, in roster order. Our
# combat targeting is node-based, so a member who isn't loaded in-zone (no
# RemotePlayer node) can't be targeted — we say so rather than silently fail.
func _target_group_slot(slot: int) -> void:
	if not GroupManager.in_group:
		return
	var self_id := Net.get_player_id()
	var others: Array = []
	for m in GroupManager.members:
		var pid: int = int(m.get("peer_id", 0))
		if pid != 0 and pid != self_id:
			others.append(pid)
	if slot < 1 or slot > others.size():
		return
	var node := RemotePlayerManager.get_by_id(others[slot - 1])
	if node == null or not is_instance_valid(node):
		CombatLog.add_line("That group member is not nearby.", CombatLog.MsgType.INFO)
		return
	Combat.set_target(node)

# Select whatever is under `mouse_pos` (viewport coords). Called by the local
# player on a clean left-click — a left *drag* orbits the camera instead, so the
# player script owns the click-vs-drag split and forwards only true clicks here.
func click_target(mouse_pos: Vector2) -> void:
	var camera := _camera
	if camera == null:
		return
	var space := camera.get_world_3d().direct_space_state
	var origin := camera.project_ray_origin(mouse_pos)
	var end := origin + camera.project_ray_normal(mouse_pos) * 100.0
	# Not a vehicle's boxes either: a vehicle is no target, and somebody on its
	# deck or behind it is.
	var params := PhysicsRayQueryParameters3D.create(origin, end, CLICK_MASK & ~RemoteVehicle.CLICK_LAYER)
	params.collide_with_areas = true
	var result := space.intersect_ray(params)
	if result.is_empty():
		# PD_W0027 slice 1.5 — clicking the sky while holding puts the item down.
		if Inventory.cursor_slot != null:
			Inventory.request_ground_drop()
			return
		Combat.set_target(null)
		return
	var body = RemoteEntity.clicked(result["collider"])
	if body.is_in_group("enemies") and not body.is_dead:
		Combat.set_target(body)
	elif body.is_in_group("remote_players") and not body.is_dead:
		Combat.set_target(body)
		# PD_W0028 — a click that lands on a player while HOLDING an item
		# targets (above) AND asks to trade. Empty-handed clicks target only.
		# The server does every real check (range, liveness, one session);
		# a refusal comes back as a chat line.
		if Inventory.cursor_slot != null and "char_id" in body and body.char_id >= 0:
			Net.broadcast_trade_request(body.char_id)
	elif body.is_in_group("remote_pets"):
		# Targeting own/remote pets is allowed — useful for inspecting
		# pet HP on the target frame and as a base for buff/heal target
		# resolution. Combat.can_attack still gates whether a pet is a
		# legal hostile target (it isn't, by default).
		Combat.set_target(body)
	elif body.is_in_group("vendor_npcs") or body.is_in_group("dialogue_npcs") or body.is_in_group("banker_npcs"):
		Combat.set_target(body)
	elif body is LootBag:
		# PD_W0027 — a lone dropped sack is grabbed by LEFT-click and rides the
		# cursor; a creature's corpse or a fuller bag is a TARGET (slice 1.5).
		_on_loot_bag_clicked(body)
	elif body is Area3D:
		pass  # other interactables — let their own input_event handle it
	else:
		# PD_W0027 slice 1.5 — clicking terrain while holding puts the item
		# down; entity clicks above still target (a trade window on entity
		# click is its own future system).
		if Inventory.cursor_slot != null:
			Inventory.request_ground_drop()
			return
		Combat.set_target(null)

func _cycle_target() -> void:
	var enemies: Array = get_tree().get_nodes_in_group("enemies")
	enemies = enemies.filter(func(e): return is_instance_valid(e) and not e.is_dead)
	if enemies.is_empty():
		Combat.set_target(null)
		return
	enemies.sort_custom(func(a, b):
		if not is_instance_valid(_player):
			return false
		return _player.global_position.distance_to(a.global_position) < _player.global_position.distance_to(b.global_position)
	)
	if Combat.current_target == null or not enemies.has(Combat.current_target):
		_tab_index = 0
	else:
		_tab_index = (enemies.find(Combat.current_target) + 1) % enemies.size()
	Combat.set_target(enemies[_tab_index])


# ── Right-click world interact ────────────────────────────────────────────────
# Interaction ranges. Mirror the old F-key values from hud.gd exactly, so
# moving the verb to the mouse changed no distances.
const INTERACT_RANGE_NPC := 6.0
const INTERACT_RANGE_LOOT := 6.0
const INTERACT_RANGE_GATHER := 3.0

# PD_W0027 — left-click on a loot bag. A lone dropped sack (one stack, no
# coin, no creature) is the pickup; a creature's corpse, a coined bag, or a
# fuller bag is a TARGET, and so is any bag clicked while already holding —
# left-click = target, everywhere (slice 1.5). The client pre-gates only
# what it can see honestly; the server re-checks everything on a pickup —
# rights, the round-robin turn, coin, the real cursor state.
func _on_loot_bag_clicked(bag: LootBag) -> void:
	var is_lone_sack: bool = bag.items.size() == 1 and not bag.has_coins() and bag.creature_name == ""
	if not is_lone_sack or Inventory.cursor_slot != null or bag.bag_id < 0:
		Combat.set_target(bag)
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if bag.global_position.distance_to(player.global_position) > INTERACT_RANGE_LOOT:
		CombatLog.add_line("You are too far away.", CombatLog.MsgType.INFO)
		return
	Net.broadcast_loot_to_cursor(bag.bag_id)

# Whether `thing` is something a right-click uses where it lies (the player's
# own corpse, a loot bag, a sign, somebody who serves, a vein) and is within
# its own reach of `from`: what a click on the box of a vehicle parked over it
# is for. Never a target: a left-click reaches those through a vehicle.
func _used_from(thing: Object, from: Vector3) -> bool:
	var node := thing as Node3D
	if node == null:
		return false
	var dist: float = node.global_position.distance_to(from)
	if node is Corpse:
		return node.owner_id == Net.get_player_id() and dist <= INTERACT_RANGE_LOOT
	if node is LootBag:
		return dist <= INTERACT_RANGE_LOOT
	if node is ReadableSign:
		return dist <= INTERACT_RANGE_NPC
	if node is MiningNode:
		return dist <= INTERACT_RANGE_GATHER
	return dist <= INTERACT_RANGE_NPC and (node.is_in_group("dialogue_npcs")
			or node.is_in_group("vendor_npcs") or node.is_in_group("banker_npcs"))

# The door leaf a click's ray is on, or null: the first one it meets, with
# nothing else the click could be on nearer (`met`, what the ray met of
# everything else). Clicks pass through the town's walls (scenery is no physics
# body), so a door is taken only where the camera sees it: one behind a wall, a
# floor or a roof is not there for the click at all.
func _door_under(space: PhysicsDirectSpaceState3D, origin: Vector3, end: Vector3, met: Dictionary) -> DoorLeaf:
	var ray := PhysicsRayQueryParameters3D.create(origin, end, DoorLeaf.LAYER)
	ray.collide_with_areas = true
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return null
	var at: Vector3 = hit["position"]
	if not met.is_empty() and origin.distance_to(met["position"]) < origin.distance_to(at):
		return null
	var leaf: DoorLeaf = hit["collider"]
	var before := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, at, ZoneCameraBlockers.LAYER))
	if not before.is_empty() and not leaf.is_ancestor_of(before["collider"]):
		return null
	return leaf

# A right-click on a door's leaf: a shut door is asked open, an open one shut.
func _use_door(leaf: DoorLeaf, feet: Vector3) -> void:
	# Nobody works a door from a seat or a deck: the server refuses with the
	# same words (`handlers.rs::ABOARD_REFUSAL`).
	if RemoteVehicleManager.is_aboard(Net.get_player_id()):
		CombatLog.add_line(Combat.ABOARD_LINE, CombatLog.MsgType.INFO)
		return
	if not ZoneDoors.within_reach(leaf, feet):
		CombatLog.add_line("That door is too far away.", CombatLog.MsgType.INFO)
		return
	Net.use_door(leaf.door_id, not leaf.is_open)
	door_requested.emit(leaf.door_id, not leaf.is_open)

## Resolve a right-click TAP into a world interaction. This is the world half
## of the game's one mouse grammar — right-click = use/interact, left-click =
## target — matching what the inventory has always done. Deliberately requires
## the cursor to be ON the object: the old F-key path interacted with anything
## nearby with no cursor work at all, which made it trivially bottable.
##
## Only a tap lands here; a right-DRAG is the camera and is filtered out by the
## caller (player.gd) before this is reached. Returns true when the click hit
## something interactable, even if the interaction was refused (too far, not
## yours) — a refusal is an answer, not a miss.
func interact_at(mouse_pos: Vector2) -> bool:
	# Dead players interact with nothing (2026-09-23: a corpse could loot
	# itself during the respawn window; the server now refuses, this stops
	# the honest client from asking at all).
	if PlayerDeath.is_dead:
		return false
	var camera := _camera
	if camera == null:
		return false
	var space := camera.get_world_3d().direct_space_state
	var origin := camera.project_ray_origin(mouse_pos)
	var end := origin + camera.project_ray_normal(mouse_pos) * 100.0
	var params := PhysicsRayQueryParameters3D.create(origin, end, CLICK_MASK)
	params.collide_with_areas = true
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return false
	# Nor one's own body: the camera rides behind it, so what one stands facing
	# (a bench on a deck, somebody to talk to, a door one is about to go
	# through) is behind it on the screen, and its capsule is taller than a
	# small race is drawn.
	if player is CollisionObject3D:
		params.exclude = [(player as CollisionObject3D).get_rid()]
	var result := space.intersect_ray(params)
	var door := _door_under(space, origin, end, result)
	if door != null:
		_use_door(door, player.global_position)
		return true
	if result.is_empty():
		return false
	var obj = RemoteEntity.clicked(result["collider"])
	if obj is VehicleClickBox and not RemoteVehicleManager.is_aboard(Net.get_player_id()):
		# From the ground a vehicle's boxes are large (an airship's hull box
		# is her whole deck's outline, up to its floor), and one parked over
		# something to use took every click meant for it: a player's own
		# corpse under a hull could not be opened until the ship left. What
		# lies under it, within its own reach, is what the click is for; what
		# lies beyond it is behind it, and the click is on the vehicle.
		# (Aboard, the boxes are the places.)
		params.collision_mask &= ~RemoteVehicle.CLICK_LAYER
		var behind := space.intersect_ray(params)
		var door_under := _door_under(space, origin, end, behind)
		if door_under != null and ZoneDoors.within_reach(door_under, player.global_position) \
				and obj.is_over(door_under.global_position):
			_use_door(door_under, player.global_position)
			return true
		if not behind.is_empty():
			var thing = RemoteEntity.clicked(behind["collider"])
			if _used_from(thing, player.global_position) and obj.is_over(thing.global_position):
				obj = thing
	if obj is VehicleClickBox:
		# A vehicle: aboard it, or to another place on it. The server picks
		# the seat and decides whether.
		RemoteVehicleManager.interact(obj)
		return true
	var dist: float = obj.global_position.distance_to(player.global_position)

	if obj is MiningNode:
		if dist > INTERACT_RANGE_GATHER:
			CombatLog.add_line("You are too far away.", CombatLog.MsgType.INFO)
			return true
		CombatLog.add_line(obj.try_mine(), CombatLog.MsgType.INFO)
		return true

	if obj is Corpse:
		# Right-click targets AND loots, so a res caster or the owner can do
		# everything with one button. (Left-click still targets without
		# looting — a Cleric needs the corpse as a cast target.)
		Combat.set_target(obj)
		if obj.owner_id != Net.get_player_id():
			return true  # targeting a stranger's corpse is fine; looting isn't
		if dist > INTERACT_RANGE_LOOT:
			CombatLog.add_line("You are too far away.", CombatLog.MsgType.INFO)
			return true
		Loot.show_window(obj)
		return true

	if obj is LootBag:
		if dist > INTERACT_RANGE_LOOT:
			CombatLog.add_line("You are too far away.", CombatLog.MsgType.INFO)
			return true
		Loot.show_window(obj)
		return true

	if obj is ReadableSign:
		# A notice board or a signpost: read it, never target it.
		if dist > INTERACT_RANGE_NPC:
			CombatLog.add_line("You are too far away to read that.", CombatLog.MsgType.INFO)
			return true
		DialogueManager.open_for(obj)
		return true

	if obj.is_in_group("dialogue_npcs") or obj.is_in_group("vendor_npcs") or obj.is_in_group("banker_npcs"):
		Combat.set_target(obj)
		if dist > INTERACT_RANGE_NPC:
			CombatLog.add_line("You are too far away.", CombatLog.MsgType.INFO)
			return true
		if obj.is_in_group("dialogue_npcs"):
			DialogueManager.open_for(obj)
		elif obj.is_in_group("banker_npcs"):
			BankerManager.open_for(obj)
		else:
			VendorManager.open_for(obj)
		return true

	if obj is RemotePlayer and not obj.is_dead:
		# Right-click a player = target and inspect (EQ). The HUD refuses past
		# its own range and the server gates it again.
		Combat.set_target(obj)
		inspect_requested.emit(obj)
		return true

	if obj.is_in_group("crafting_stations"):
		# The crafting window filters recipes by StationManager's proximity
		# state, so gate on that rather than a second distance constant —
		# identical semantics to the old F path.
		if StationManager.nearby_station == "":
			CombatLog.add_line("You are too far away.", CombatLog.MsgType.INFO)
			return true
		StationManager.request_open()
		return true

	return false
