extends SceneTree
# Headless probe for the creatures' models (scripts/creature_model.gd,
# data/creature_models.gd, data/creature_clips.gd). It asks:
#   - every creature the server can send (its camps, its wanderers, its named
#     mobs and its pets) wears a model, the ones in CAPSULES aside;
#   - every model has its clips and stands on the ground, and lies on it dead;
#   - it looks the way its body faces, and stands, walks and runs by how fast
#     its body moves over the ground;
#   - a blow given, a blow taken and a death each play, none of them after it
#     is dead, and the body to loot lies hidden until the fallen one is gone;
#   - the server's word of a hit, a miss or a death reaches the creature;
#   - a click on its head finds the creature, and a name with no model keeps
#     the capsule.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_creature_models.gd [-- <server checkout>]

const SERVER := "F:/Projects/server"
const CAPSULES := ["Bandit Scout"]
const STEP := 1.0 / 60.0
# How far a model's lowest point may be from the ground (a share of its height).
const OFF_GROUND := 0.07

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	_check_names()
	_check_models()
	await _check_body()
	_check_messages()
	print("creature models: %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	quit(1 if _fails else 0)


func _server_root() -> String:
	var args := OS.get_cmdline_user_args()
	return ("%s/crates/projectdawn-server/" % (args[0].trim_suffix("/") if args.size() > 0 else SERVER))


func _names_in(path: String, pattern: String) -> Array[String]:
	var out: Array[String] = []
	var re := RegEx.create_from_string(pattern)
	for found in re.search_all(FileAccess.get_file_as_string(_server_root() + path)):
		if not out.has(found.get_string(1)):
			out.append(found.get_string(1))
	return out


func _check_names() -> void:
	for source in [
			["data/zone_camps.toml", 'mob = \\{ name = "([^"]+)"', 15],
			["data/zone_roam.toml", 'mob = \\{ name = "([^"]+)"', 15],
			["data/named_mobs.toml", 'display_name = "([^"]+)"', 5],
			["src/world/pet_templates.rs", '            name: "([^"]+)"\\.into', 2]]:
		var names := _names_in(source[0], source[1])
		var without := names.filter(func(n): return CreatureModels.entry(n).is_empty() and not CAPSULES.has(n))
		_check(names.size() >= source[2] and without.is_empty(),
				"all %d names in %s have a model%s" % [names.size(), source[0], "" if without.is_empty() else "; not " + ", ".join(without)])
	_check(CreatureModels.entry("Sable the Dark") == CreatureModels.ALL["Sable"], "a title after a name changes nothing")
	_check(CreatureModels.entry("Wolfsbane").is_empty(), "a name that only begins with the same letters is another creature")


func _check_models() -> void:
	var off: Array[String] = []
	var short: Array[String] = []
	var bare: Array[String] = []
	for named in CreatureModels.ALL:
		var model := CreatureModel.make(named)
		if model == null:
			short.append(named)
			continue
		root.add_child(model)
		model.set_process(false)
		for clip in ["idle", "walk", "run", "hit", "death", model._attack]:
			if not model._player.has_animation(clip) or not model._clips.has(clip):
				short.append("%s %s" % [named, clip])
		if model._material == null or model._surfaces.any(func(s): return s[2].albedo_texture == null):
			bare.append(named)
		var air: bool = CreatureModels.ALL[named]["model"] in ["bat", "sable", "wandering_shade", "barrow_shade", "ancient_wraith"]
		model._player.play("idle")
		model._player.seek(0.0, true)
		var low := _lowest(model)
		var loose := maxf(0.04, model.height * OFF_GROUND)
		if absf(low) > loose and not (air and low > 0.0):
			off.append("%s stands at %.2f" % [named, low])
		model.lie_dead()
		low = _lowest(model)
		if absf(low) > loose:
			off.append("%s lies at %.2f" % [named, low])
		model.free()
	_check(short.is_empty(), "every model loads with its clips%s" % ("" if short.is_empty() else "; not " + ", ".join(short)))
	_check(bare.is_empty(), "every model wears its picture%s" % ("" if bare.is_empty() else "; not " + ", ".join(bare)))
	_check(off.is_empty(), "every model stands on the ground and lies on it dead%s" % ("" if off.is_empty() else "; " + ", ".join(off)))


# The lowest point of the model as it is posed now, from its skin.
func _lowest(model: CreatureModel) -> float:
	var low := INF
	for mesh: MeshInstance3D in model._surfaces.map(func(s): return s[0]):
		var skeleton := mesh.get_node(mesh.skeleton) as Skeleton3D
		var poses: Array[Transform3D] = []
		for b in mesh.skin.get_bind_count():
			var bone := mesh.skin.get_bind_bone(b)
			if bone < 0:
				bone = skeleton.find_bone(mesh.skin.get_bind_name(b))
			poses.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(b))
		for s in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / verts.size()
			for v in range(0, verts.size(), 2):
				var y := 0.0
				for k in per:
					var w := weights[v * per + k]
					if w > 0.0:
						y += (poses[bones[v * per + k]] * verts[v]).y * w
				low = minf(low, y)
	return low


func _enemy(named: String) -> RemoteEnemy:
	var mob := load("res://scenes/remote_enemy.tscn").instantiate() as RemoteEnemy
	mob.mob_name = named
	mob.enemy_id = 1000000000
	root.add_child(mob)
	mob.set_physics_process(false)
	if mob.creature:
		mob.creature.set_process(false)
	return mob


func _go(mob: RemoteEnemy, speed: float, secs: float) -> void:
	for i in int(secs / STEP):
		mob.global_position += mob.global_basis.z * speed * STEP
		mob.creature._process(STEP)


func _check_body() -> void:
	var wolf := _enemy("Dire Wolf")
	var body := wolf.creature
	_check(body != null and not wolf._mesh.visible, "a wolf is drawn as a wolf and not as a capsule")
	# Its nose is where it faces: the furthest the box goes, ahead of its tail.
	var skeleton := body._surfaces[0][0].get_node(body._surfaces[0][0].skeleton) as Skeleton3D
	var head := -1
	for b in skeleton.get_bone_count():
		if skeleton.get_bone_name(b).to_lower().contains("head"):
			head = b
			break
	_check(head >= 0 and (skeleton.global_transform * skeleton.get_bone_global_pose(head).origin).z > 0.3, "its head is toward +Z, the way its body faces")
	_go(wolf, 0.0, 0.5)
	_check(body._gait == "idle", "standing still it stands")
	_go(wolf, 4.2 * 0.4, 1.0)
	_check(body._gait == "walk", "wandering (0.4 of its speed) it walks, not %s" % body._gait)
	_go(wolf, 4.2, 1.0)
	_check(body._gait == "run", "chasing it runs, not %s" % body._gait)
	wolf.show_swing()
	_check(body._shot == "", "on the run it does not stop to show a blow")
	_go(wolf, 0.0, 1.0)
	wolf.show_swing()
	_check(body._shot == "attack", "a blow given shows")
	wolf.show_hurt()
	_check(body._shot == "attack", "a blow taken does not cut a blow given short")
	_go(wolf, 0.0, 2.0)
	_check(body._shot == "" and body._gait == "idle", "and it stands again after it")
	wolf.show_hurt()
	_check(body._shot == "hit", "a blow taken shows")
	_go(wolf, 0.0, 1.0)
	body._flash = null
	wolf.flash_spell_hit(Color.RED)
	_check(body._surfaces[0][0].get_surface_override_material(0) != body._material, "a spell flashes one wolf, not the pack")

	# A click on its head, well outside the capsule.
	wolf.global_position = Vector3.ZERO
	await physics_frame
	await physics_frame
	var snout := body.bounds.end.z - 0.15
	var ask := PhysicsRayQueryParameters3D.create(Vector3(5, body.height * 0.8, snout), Vector3(-5, body.height * 0.8, snout))
	ask.collide_with_areas = true
	var met := root.world_3d.direct_space_state.intersect_ray(ask)
	_check(snout > 0.6 and not met.is_empty() and RemoteEntity.clicked(met["collider"]) == wolf, "a click on its head is a click on the wolf")

	wolf.rotation.y = 1.1
	wolf.apply_death()
	_check(body._shot == "death", "its death shows")
	wolf.show_swing()
	wolf.show_hurt()
	_go(wolf, 0.0, 3.0)
	_check(body._shot == "death" and wolf.rotation.z == 0.0, "and it stays down")
	var bag := LootBag.new()
	bag.creature_name = "Dire Wolf"
	root.add_child(bag)
	bag.global_position = wolf.global_position + Vector3(0.3, 0, 0)
	await create_timer(LootBag.FALL_WAIT + 0.1).timeout
	_check(bag._body != null and not bag._body.visible and is_equal_approx(bag._body.rotation.y, 1.1), "the body to loot waits, turned the same way, while the fallen one lies there")
	await process_frame
	_check(wolf.get_node_or_null("ClickBox") == null, "a click on the fallen one reaches the body to loot")
	wolf.free()
	_check(bag._body.visible, "and shows as it goes")
	bag.free()
	bag = LootBag.new()
	bag.creature_name = "Grey Wolf"
	root.add_child(bag)
	await create_timer(LootBag.FALL_WAIT + 0.1).timeout
	_check(bag._body.visible, "one with no fallen creature by it shows at once")
	bag.free()

	var scout := _enemy("Something New")
	_check(scout.creature == null and scout._mesh.visible and scout.get_node_or_null("ClickBox") == null, "a creature with no model keeps the capsule")
	scout.show_swing()
	scout.show_hurt()
	scout.apply_death()
	_check(scout.is_dead, "and dies as it did")
	scout.free()
	var pet = load("res://scenes/remote_pet.tscn").instantiate()
	pet.pet_name = "Skeletal Warrior"
	root.add_child(pet)
	_check(pet.creature != null and not pet._mesh.visible, "a pet wears its model")
	pet.free()


# The server's own messages, as the game hears them.
func _check_messages() -> void:
	var net := root.get_node("Net")
	var enemies := root.get_node("RemoteEnemyManager")
	var here: Node3D = _enemy("Gnoll Raider")
	var there: Node3D = _enemy("Gnoll Brute")
	var a := 1000000001
	var b := 1000000002
	enemies._by_id[a] = here
	enemies._by_id[b] = there
	net.world_hit.emit(a, 7, 5, false, 0)
	_check(here.creature._shot == "attack", "a hit shows on the one that struck")
	net.world_miss.emit(b, 7)
	_check(there.creature._shot == "attack", "so does a miss")
	for mob in [here, there]:
		_go(mob, 0.0, 2.0)
	net.world_hit.emit(8, a, 5, false, 0)
	_check(here.creature._shot == "hit" and there.creature._shot == "", "another player's hit shows on the one struck, and no other")
	net.world_hit.emit(8, b, 0, false, 0)
	_check(there.creature._shot == "", "a hit that does nothing shows nothing")
	net.world_entity_died.emit(b)
	_check(there.creature._shot == "death", "and a death")
	enemies._by_id.erase(a)
	enemies._by_id.erase(b)
	here.free()
	there.free()
