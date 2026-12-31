extends SceneTree
# Headless probe for what is on a creature, a pet or another player (the spells
# that hold it, its buffs) as the server says it, with the real managers and no
# server. The word follows the spawn at once, and used to be lost on whoever was
# still loading the world: a rooted creature looked free until something else
# happened to it (2026-12-31). It checks, for each of the three kinds:
#   - said while there is no body yet, it is on the body once there is one,
#     less the time gone since, and what lasts for good still does;
#   - said of a body that is there, it is on it at once, and "nothing" clears it;
#   - a new spawn under the same id has nothing on it until it is said again.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_effects_on_a_body.gd

const FOR_GOOD := 999999.0
const WATCHDOG_SECS := 60.0

var _fails := 0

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

# What is on a body: each effect's name and how long it has left.
func _on_it(body) -> Dictionary:
	var out := {}
	for i in body.buff_names.size():
		out[body.buff_names[i]] = body.buff_durations[i]
	return out

func _run() -> void:
	var net = root.get_node("/root/Net")
	var enemies = root.get_node("/root/RemoteEnemyManager")
	var pets = root.get_node("/root/RemotePetManager")
	var players = root.get_node("/root/RemotePlayerManager")
	var at := Vector3(3, 0, 3)
	var kinds := [
		["a creature", enemies, 1_000_000_007, func(id: int) -> void:
			net.world_enemy_spawn.emit(id, "Plague Rat", 1, 20.0, 20.0, at, 0.0)],
		["a pet", pets, 3_000_000_007, func(id: int) -> void:
			net.world_pet_spawn.emit(id, 99, "Wolf", 1, 20.0, 20.0, at, 0.0)],
		["a player", players, 77, func(id: int) -> void:
			net.world_entity_spawn.emit(id, "Orm", "Human", "Warrior", 1, at, 0.0)],
	]
	var say := func(id: int, effects: Dictionary) -> void:
		net.world_buff_snapshot.emit(id, PackedStringArray(effects.keys()), PackedFloat32Array(effects.values()))

	# The world is still loading: a scene, and nobody of ours in it.
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	await _frames(2)
	for kind in kinds:
		(kind[3] as Callable).call(kind[2])
		say.call(kind[2], {"Root": 20.0, "Lich Form": FOR_GOOD})
		_check(kind[1].get_by_id(kind[2]) == null, "%s has no body while the world loads" % kind[0])
		# The world takes five seconds to load.
		kind[1]._spawn_data[kind[2]]["effects"]["told_at"] -= 5000
	var player := Node3D.new()
	player.add_to_group("player")
	scene.add_child(player)
	await _frames(3)

	for kind in kinds:
		var what: String = kind[0]
		var id: int = kind[2]
		var body = kind[1].get_by_id(id)
		_check(body != null, "%s has one once it has" % what)
		if body == null:
			continue
		var on_it := _on_it(body)
		var left: float = on_it.get("Root", -1.0)
		_check(left > 14.0 and left <= 15.0, "%s is rooted, for as long as is left of it (%.1f s)" % [what, left])
		_check(on_it.get("Lich Form", 0.0) == FOR_GOOD, "%s: what lasts for good does" % what)

		say.call(id, {"Snare": 8.0})
		on_it = _on_it(body)
		_check(on_it.size() == 1 and absf(on_it.get("Snare", 0.0) - 8.0) < 0.1, "%s, told while it stands there: %s" % [what, on_it])
		say.call(id, {})
		_check(_on_it(body).is_empty(), "%s, told that nothing is on it any more" % what)

		say.call(id, {"Snare": 8.0})
		net.world_entity_despawn.emit(id)
		(kind[3] as Callable).call(id)
		await _frames(2)
		var again = kind[1].get_by_id(id)
		_check(again != null and _on_it(again).is_empty(), "%s that comes into view again has nothing on it till it is said" % what)

	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
