extends SceneTree
# Headless probe for a target that leaves the world, with the real Combat and
# Targeting and no server. A despawn only frees the target's node; nothing
# said the target was gone, so the target frame kept its name and bars. It
# checks:
#   - a target whose node leaves the world is no longer the target, and
#     everyone who listens for the target changing is told;
#   - a target that was freed is cleared by "no target", not taken for
#     "no target already";
#   - a charm re-keys a creature (its old id despawns, a new one spawns): the
#     replacement takes the target when it is named in the same frame as the
#     despawn, and when it arrives a frame after the target was cleared;
#   - but not once the player has targeted something else, not after a
#     second has passed, and not for a target the player put down themselves.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_target_leaves.gd

const WATCHDOG_SECS := 60.0
const FAKE_ENEMY := """
extends Node3D
var enemy_id := 0
var mob_name := "Plague Rat"
"""
const FAKE_PET := """
extends Node3D
var pet_id := 0
var pet_name := "Plague Rat"
"""

var _fails := 0
var _told: Array = []

func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["OK     " if ok else "FAILED ", what])
	if not ok:
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SECS).timeout.connect(func() -> void:
		print("FAILED  the probe did not finish within %d s" % WATCHDOG_SECS)
		quit(1))

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _made(source: String, key: String, id: int) -> Node3D:
	var script := GDScript.new()
	script.source_code = source
	script.reload()
	var node := Node3D.new()
	node.set_script(script)
	node.set(key, id)
	root.add_child(node)
	return node

func _run() -> void:
	var combat = root.get_node("/root/Combat")
	var targeting = root.get_node("/root/Targeting")
	var net = root.get_node("/root/Net")
	var pets = root.get_node("/root/RemotePetManager")
	combat.target_changed.connect(func(node) -> void: _told.append(node))

	# ── A target that leaves the world ───────────────────────────────────────
	var rat := _made(FAKE_ENEMY, "enemy_id", 1001)
	combat.set_target(rat)
	_check(combat.current_target == rat and targeting.get("_target_entity_id") == 1001, "a creature is targeted, and known by its id")
	_told.clear()
	rat.queue_free()
	await _frames(3)
	_check(combat.current_target == null and _told.size() == 1 and _told[0] == null,
		"when it leaves the world it is no longer the target, and the listeners are told once (%d told)" % _told.size())

	# A freed target, cleared by hand.
	var gone := _made(FAKE_ENEMY, "enemy_id", 1002)
	combat.set_target(gone)
	gone.tree_exiting.disconnect(combat._on_target_leaving)
	gone.free()
	_told.clear()
	combat.set_target(null)
	_check(_told.size() == 1 and typeof(combat.current_target) == TYPE_NIL,
		"a target that was freed is cleared by \"no target\", not taken for no target already (%d told)" % _told.size())

	# ── A charm's replacement, named in the same frame as the despawn ────────
	var charmed := _made(FAKE_ENEMY, "enemy_id", 1003)
	combat.set_target(charmed)
	var as_pet := _made(FAKE_PET, "pet_id", 2003)
	pets._by_id[2003] = as_pet
	net.world_entity_despawn.emit(1003)
	charmed.queue_free()
	net.world_entity_replaced.emit(1003, 2003)
	_check(combat.current_target == as_pet, "a replacement named with the despawn takes the target")
	await _frames(3)
	_check(combat.current_target == as_pet, "and keeps it when the old body is freed")

	# ── And one that arrives after the target was cleared ────────────────────
	var late := _made(FAKE_ENEMY, "enemy_id", 1004)
	combat.set_target(late)
	net.world_entity_despawn.emit(1004)
	late.queue_free()
	await _frames(3)
	_check(combat.current_target == null, "the despawn clears the target")
	var late_pet := _made(FAKE_PET, "pet_id", 2004)
	pets._by_id[2004] = late_pet
	net.world_entity_replaced.emit(1004, 2004)
	_check(combat.current_target == late_pet, "a replacement that arrives a frame later still takes the target")

	# Not once the player has targeted something else.
	var first := _made(FAKE_ENEMY, "enemy_id", 1005)
	combat.set_target(first)
	net.world_entity_despawn.emit(1005)
	first.queue_free()
	await _frames(3)
	var chosen := _made(FAKE_ENEMY, "enemy_id", 1006)
	combat.set_target(chosen)
	var unwanted := _made(FAKE_PET, "pet_id", 2005)
	pets._by_id[2005] = unwanted
	net.world_entity_replaced.emit(1005, 2005)
	_check(combat.current_target == chosen, "but never takes it from something the player has targeted since")

	# Not after a second.
	var slow := _made(FAKE_ENEMY, "enemy_id", 1007)
	combat.set_target(slow)
	net.world_entity_despawn.emit(1007)
	slow.queue_free()
	await _frames(3)
	await create_timer(1.2).timeout
	var too_late := _made(FAKE_PET, "pet_id", 2007)
	pets._by_id[2007] = too_late
	net.world_entity_replaced.emit(1007, 2007)
	_check(combat.current_target == null, "nor after a second has passed")

	# Not for a target the player put down.
	var dropped := _made(FAKE_ENEMY, "enemy_id", 1008)
	combat.set_target(dropped)
	combat.set_target(null)
	var unasked := _made(FAKE_PET, "pet_id", 2008)
	pets._by_id[2008] = unasked
	net.world_entity_replaced.emit(1008, 2008)
	_check(combat.current_target == null, "nor for a target the player put down themselves")

	pets._by_id.clear()
	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
