extends SceneTree
# Headless probe for the body's half of standing on scenery
# (docs/design/standing_on_scenery.md; scripts/player.gd `_deck_step`). The
# server stands a body on the flat top of a standable piece, lets it step onto
# one no more than half a metre up, walks it under one whose underside clears
# its head, and simulates its jump (world/terrain.rs `support`,
# world/obstacles.rs `Span`). The real player body must draw the same: onto a
# step and off it again, held at a block higher than a step, up onto that
# block by a jump and down off it, under a bridge, and with its head never
# into the bridge when it jumps under it; and over a gap between two crates that
# it does not fit in, held up by their edges; and down past the side of a stair
# with a wall at its corner, falling or stepping off it, onto the ground and never
# onto a tread it would not rest on. No scenery is a physics body
# (invariant L2): the floor is a plain plane at 0, and everything else is the
# obstacle data. Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_standing_on_scenery.gd

const PLAYER_SCENE := "res://scenes/player.tscn"
# Each piece runs from z -3 to 3: a step 0.4 m high at x 4 to 6, a block
# 1.0 m high at x 10 to 12, a block 1.6 m high at x 16 to 18 and a bridge
# 0.3 m thick with its underside 2.5 m up at x 22 to 26 (the server's
# movement tests use the same yard, tick/movement.rs).
const STAND := 7
# A wall: it stops a body and blocks sight, and nothing stands on it.
const WALL := 3
# A run under the quickest song (Selos' Melody at its full effect).
const QUICKENED := 1.65

var _fails: int = 0


func _check(ok: bool, what: String) -> void:
	if ok:
		print("ok    " + what)
	else:
		print("FAIL  " + what)
		_fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _box(x0: float, x1: float, base: float, top: float) -> PackedFloat32Array:
	return ZoneObstacles.encode_prism(STAND, base, top, 1.0, PackedVector2Array([
		Vector2(x0, -3.0), Vector2(x1, -3.0), Vector2(x1, 3.0), Vector2(x0, 3.0)]))


func _yard() -> ZoneObstacles:
	var floats := PackedFloat32Array()
	floats.append_array(_box(4.0, 6.0, -1.0, 0.4))
	floats.append_array(_box(10.0, 12.0, -1.0, 1.0))
	floats.append_array(_box(16.0, 18.0, -1.0, 1.6))
	floats.append_array(_box(22.0, 26.0, 2.5, 2.8))
	return ZoneObstacles.from_bytes(ZoneObstacles.encode_file(4, floats))


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


# A body standing at (x, 0), facing east, with the probe's yard.
func _body_at(x: float, yard: ZoneObstacles) -> CharacterBody3D:
	var player: CharacterBody3D = load(PLAYER_SCENE).instantiate()
	root.add_child(player)
	player.global_position = Vector3(x, 0.05, 0.0)
	player.rotation.y = -PI * 0.5
	player._obstacles = yard
	return player


# Runs east until x passes `until` or `frames` go by; the highest the feet were.
func _run_east(body: CharacterBody3D, until: float, frames: int) -> float:
	body._autorun = true
	var top := body.global_position.y
	for _i in frames:
		await physics_frame
		top = maxf(top, body.global_position.y)
		if body.global_position.x >= until:
			break
	body._autorun = false
	return top


# One press of the jump key, held for a frame.
func _jump() -> void:
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")


func _run() -> void:
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	var yard := _yard()
	await _wait_physics(5)

	# A standing jump on open ground peaks where the server's does: its arc is
	# the exact parabola of 7 m/s against 20 m/s², 1.225 m (world/fall.rs). It
	# peaked at 1.283 m before 2026-12-10, so a top between the two was landed
	# on here and refused by the server.
	var jumper := _body_at(-20.0, yard)
	await _wait_physics(20)
	var rest := jumper.global_position.y
	await _jump()
	var jump_top := rest
	for _i in 60:
		await physics_frame
		jump_top = maxf(jump_top, jumper.global_position.y)
	_check(absf(jump_top - rest - 1.225) < 0.005,
		"a standing jump peaks at the server's 1.225 m (%.4f)" % (jump_top - rest))
	_check(absf(jumper.global_position.y - rest) < 0.02,
		"and lands where it left (y %.3f)" % jumper.global_position.y)
	jumper.queue_free()
	await _wait_physics(2)

	# Onto the step and off it.
	var walker := _body_at(2.0, yard)
	await _wait_physics(10)
	await _run_east(walker, 5.0, 120)
	await _wait_physics(3)
	_check(absf(walker.global_position.y - 0.4) < 0.01 and walker._on_deck,
		"a body walks onto a step 0.4 m high and stands on it (y %.3f)" % walker.global_position.y)
	# The ground is within the engine's floor snap here, as it is under every
	# ground floor in the town.
	walker.sit()
	await _wait_physics(30)
	_check(walker.own_pose() == "sitting" and absf(walker.global_position.y - 0.4) < 0.001 and walker._on_deck,
		"sits down on it, and not through it to the ground (y %.3f)" % walker.global_position.y)
	walker.stand()
	var death: Node = root.get_node("PlayerDeath")
	death.is_dead = true
	await _wait_physics(30)
	_check(absf(walker.global_position.y - 0.4) < 0.001 and walker._on_deck,
		"and lies dead on it (y %.3f)" % walker.global_position.y)
	death.is_dead = false
	await _run_east(walker, 8.0, 120)
	await _wait_physics(40)
	_check(absf(walker.global_position.y) < 0.02 and not walker._on_deck,
		"and walks off it onto the ground (y %.3f)" % walker.global_position.y)

	# A block higher than a step is a wall. (Each body is freed before the
	# next: two capsules in one place would stand one on the other's head.)
	walker.queue_free()
	var blocked := _body_at(8.0, yard)
	await _wait_physics(10)
	await _run_east(blocked, 11.0, 90)
	_check(blocked.global_position.x <= 10.0 - ZoneObstacles.BODY_RADIUS + 0.01 and absf(blocked.global_position.y) < 0.02,
		"a block 1.0 m high stops a walker at its face (x %.3f)" % blocked.global_position.x)

	# A jump carries it up onto the block, and the block holds it.
	blocked._autorun = true
	await _jump()
	var top := 0.0
	for _i in 90:
		await physics_frame
		top = maxf(top, blocked.global_position.y)
		if blocked.global_position.x > 10.6:
			blocked._autorun = false
	blocked._autorun = false
	await _wait_physics(20)
	_check(absf(blocked.global_position.y - 1.0) < 0.01 and blocked._on_deck,
		"a jump carries the body up onto the block (y %.3f, the top of the jump %.2f)" % [blocked.global_position.y, top])
	_check(top > 1.1 and top < 1.3, "the jump peaks near 1.2 m, as the server's does (%.3f)" % top)
	# A jump from the top of the block lands back on it.
	await _jump()
	var rose := 0.0
	for _i in 60:
		await physics_frame
		rose = maxf(rose, blocked.global_position.y)
	_check(rose > 2.0 and absf(blocked.global_position.y - 1.0) < 0.01 and blocked._on_deck,
		"a jump from the block rises from it and lands back on it (top %.2f)" % rose)

	# No jump reaches the 1.6 m block.
	blocked.queue_free()
	var short := _body_at(15.0, yard)
	await _wait_physics(10)
	short._autorun = true
	for _n in 3:
		await _jump()
		await _wait_physics(50)
	short._autorun = false
	_check(short.global_position.x < 16.0 and absf(short.global_position.y) < 0.02,
		"no jump gets a body onto a block 1.6 m high (x %.3f, y %.3f)" % [short.global_position.x, short.global_position.y])

	# Under the bridge, walking and jumping.
	short.queue_free()
	var under := _body_at(20.0, yard)
	await _wait_physics(10)
	var highest := await _run_east(under, 24.0, 120)
	_check(under.global_position.x >= 24.0 and highest < 0.02,
		"a body walks under a bridge whose underside clears its head (x %.2f)" % under.global_position.x)
	await _jump()
	var peak := 0.0
	for _i in 60:
		await physics_frame
		peak = maxf(peak, under.global_position.y)
	_check(peak > 0.1 and peak + ZoneObstacles.BODY_HEIGHT <= 2.5 + 0.001 and absf(under.global_position.y) < 0.02,
		"a jump under the bridge stops with the head at its underside (top %.3f)" % peak)

	# Up a ramp under a deck: the body stops where its head would meet the
	# underside, as the server's body does (terrain.rs `head_meets_underside`).
	# The ramp rises 0.1 m a metre east of x 40; the deck's underside is 2.6 m
	# up, so the head meets it where the ramp is 0.6 m high, at x 46.
	under.queue_free()
	var ramp_body := StaticBody3D.new()
	var ramp_shape := CollisionShape3D.new()
	var ramp_plane := WorldBoundaryShape3D.new()
	var tilt := atan(0.1)
	ramp_plane.plane = Plane(Vector3(-sin(tilt), cos(tilt), 0.0), 0.0)
	ramp_shape.shape = ramp_plane
	ramp_body.add_child(ramp_shape)
	ramp_body.position = Vector3(40.0, 0.0, 0.0)
	root.add_child(ramp_body)
	var floats := PackedFloat32Array()
	floats.append_array(_box(40.0, 60.0, 2.6, 2.9))
	var ramp_deck := ZoneObstacles.from_bytes(ZoneObstacles.encode_file(1, floats))
	var climber := _body_at(41.0, ramp_deck)
	climber.global_position.y = 0.15
	await _wait_physics(10)
	await _run_east(climber, 50.0, 240)
	await _wait_physics(5)
	_check(climber.global_position.x > 45.0 and climber.global_position.y + ZoneObstacles.BODY_HEIGHT <= 2.6 + 0.0001,
		"a body walking up a ramp under a deck stops with its head under it (x %.3f, head %.4f)" % [
			climber.global_position.x, climber.global_position.y + ZoneObstacles.BODY_HEIGHT])

	# Two crates with half a metre between them: too narrow for a body, so their
	# edges hold it up, coming down over the gap or running across it
	# (terrain.rs `body_floor`). Let in, the body here was wedged between them and
	# shoved out sideways.
	climber.queue_free()
	ramp_body.queue_free()
	await _wait_physics(2)
	var crate_floats := PackedFloat32Array()
	crate_floats.append_array(_box(70.0, 71.2, -1.0, 0.9))
	crate_floats.append_array(_box(71.7, 72.9, -1.0, 0.9))
	var crates := ZoneObstacles.from_bytes(ZoneObstacles.encode_file(2, crate_floats))
	var dropped := _body_at(71.42, crates)
	dropped.global_position.y = 2.5
	await _wait_physics(60)
	_check(absf(dropped.global_position.y - 0.9) < 0.01 and dropped._on_deck and absf(dropped.global_position.x - 71.42) < 0.01,
		"a body that comes down over a gap it does not fit in is held up where it is (x %.3f, y %.3f)" % [
			dropped.global_position.x, dropped.global_position.y])
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	var top_of_it := 0.0
	for _i in 60:
		await physics_frame
		top_of_it = maxf(top_of_it, dropped.global_position.y)
	_check(top_of_it > 2.0 and absf(dropped.global_position.y - 0.9) < 0.01,
		"and jumps from there and comes down there (up to %.2f, then y %.3f)" % [top_of_it, dropped.global_position.y])
	dropped.queue_free()
	await _wait_physics(2)
	var crosser := _body_at(70.5, crates)
	crosser.global_position.y = 0.9
	crosser._on_deck = true
	await _wait_physics(10)
	crosser._autorun = true
	var lowest := crosser.global_position.y
	var furthest := 0.0
	for _i in 60:
		var from := crosser.global_position
		await physics_frame
		lowest = minf(lowest, crosser.global_position.y)
		furthest = maxf(furthest, from.distance_to(crosser.global_position))
		if crosser.global_position.x > 72.3:
			break
	crosser._autorun = false
	_check(crosser.global_position.x > 72.3 and lowest > 0.899 and furthest < 0.1,
		"one runs across it from crate to crate, level (x %.2f, never under %.3f, %.3f m in a frame at most)" % [
			crosser.global_position.x, lowest, furthest])
	crosser.queue_free()
	await _wait_physics(2)

	# A metre between them, and it fits: down to the ground it goes.
	crate_floats = _box(80.0, 81.0, -1.0, 0.9)
	crate_floats.append_array(_box(82.0, 83.0, -1.0, 0.9))
	var apart := _body_at(81.2, ZoneObstacles.from_bytes(ZoneObstacles.encode_file(2, crate_floats)))
	apart.global_position.y = 2.5
	await _wait_physics(60)
	_check(absf(apart.global_position.y) < 0.01 and absf(apart.global_position.x - 81.4) < 0.01,
		"and one comes down to the ground through a gap it fits in, pushed off the crate it was over (x %.3f, y %.3f)" % [
			apart.global_position.x, apart.global_position.y])

	# A stair with a wall at its corner (the server's fixtures' own scene,
	# world/obstacles.rs `fixture_prisms`). A body that comes down past the
	# stair's side, close by the wall, is stopped on its way to the ground by the
	# side of an upper tread, which pushes it into the wall, and so first comes
	# down to a lower tread; standing there it would be let down the next frame.
	# It lands on the ground and never stands on the tread on its way
	# (`BodyFloor.landing`, the server's terrain.rs `landing_floor`; the fuzzer's
	# find of 2026-12-24: one fall counted as two).
	apart.queue_free()
	await _wait_physics(2)
	var stair_floats := PackedFloat32Array()
	for k in 9:
		var x0 := 41.74 + 0.205 * k
		stair_floats.append_array(ZoneObstacles.encode_prism(STAND, 0.0, 0.166 * (k + 1), 1.0, PackedVector2Array([
			Vector2(x0, 62.1), Vector2(x0 + 0.205, 62.1), Vector2(x0 + 0.205, 63.0), Vector2(x0, 63.0)])))
	stair_floats.append_array(ZoneObstacles.encode_prism(WALL, 0.0, 3.0, 1.0, PackedVector2Array([
		Vector2(40.598, 60.2), Vector2(42.598, 60.2), Vector2(42.598, 62.05), Vector2(40.598, 62.05)])))
	var stair := ZoneObstacles.from_bytes(ZoneObstacles.encode_file(10, stair_floats))
	var over_side := Vector2(43.02, 61.92)
	_check(BodyFloor.under(null, stair, over_side, 1.36, 0.2) > 0.5
			and BodyFloor.landing(null, stair, over_side, 1.36, 0.2) == 0.0,
		"beside a stair with a wall at its corner a body first comes down to a tread (%.3f) and lands on the ground (%.3f)" % [
			BodyFloor.under(null, stair, over_side, 1.36, 0.2), BodyFloor.landing(null, stair, over_side, 1.36, 0.2)])
	# Falling fast, as from a cliff, since a frame's fall has to take the feet
	# from over the upper treads to the lower one in one go (a server tick is
	# three frames long, and does it from a two metre drop). From six heights, so
	# that whatever the frame the fall passes the treads in, one of them has its
	# feet where the tread is its first floor.
	var stood_on_a_tread := 0
	var came_down := 0
	for drop in 6:
		var faller := _body_at(over_side.x, stair)
		faller.global_position = Vector3(over_side.x, 3.0 + 0.094 * drop, over_side.y)
		faller.velocity = Vector3(0.0, -34.0, 0.0)
		for _i in 20:
			await physics_frame
			if faller._on_deck and faller.global_position.y > 0.3:
				stood_on_a_tread += 1
		if absf(faller.global_position.y) < 0.01 \
				and stair.is_free_at(Vector2(faller.global_position.x, faller.global_position.z),
					ZoneObstacles.BODY_RADIUS, Vector2(faller.global_position.y, ZoneObstacles.STEP_UP)):
			came_down += 1
		faller.queue_free()
		await _wait_physics(2)
	_check(came_down == 6 and stood_on_a_tread == 0,
		"and bodies that fall there come down to the ground beside the stair and stand on no tread on their way (%d of 6 down, %d frames on a tread)" % [
			came_down, stood_on_a_tread])

	# The same on foot (the server's `body_footing`; the fuzzer's second find of
	# that day): bodies on the seventh tread run off the stair's side, close by
	# the wall. Headed for the ground one has no room there, and a tread under its
	# rim would take it for a frame and let it down in the next. It takes no such
	# footing: wherever it is at rest on its way, it rests (a lower tread at the
	# stair's very edge holds it by its rim, as a ledge does), and it comes down
	# to the ground. At a run quickened by a song, since the tread it would not
	# rest on is its first floor only a hand's breadth clear of the stair, further
	# than a plain run goes in a frame (a server tick goes there at a walk). From
	# eight starts an eighth of a frame's step apart, so that whatever the frame
	# it leaves the stair in, one of them steps there.
	var buffs := root.get_node("BuffManager")
	buffs.add_speed_buff(QUICKENED, 600.0, "probe")
	var tread := 0.166 * 7.0
	var frame_step := 5.0 * QUICKENED / 60.0
	var rested_where_nothing_rests := 0
	var stepped_clear := 0
	var walked_down := 0
	for start in 8:
		var off_side := _body_at(43.02, stair)
		off_side.global_position = Vector3(43.02, tread, 62.3 + frame_step * start / 8.0)
		off_side.rotation.y = 0.0
		off_side._on_deck = true
		await _wait_physics(3)
		var began_on_its_tread: bool = off_side._on_deck and absf(off_side.global_position.y - tread) < 0.001
		var was := off_side.global_position
		off_side._autorun = true
		for _i in 90:
			await physics_frame
			var feet := off_side.global_position.y
			var here := Vector2(off_side.global_position.x, off_side.global_position.z)
			if off_side._on_deck and feet > 0.3 \
					and BodyFloor.under(null, stair, here, feet, BodyFloor.DECK_EPS) < feet - BodyFloor.DECK_EPS:
				rested_where_nothing_rests += 1
			# The step this case is for: off its own tread to where the first
			# floor under it is one it would not rest on.
			if absf(was.y - tread) < 0.001 and was.z >= 62.1 and here.y < 62.1 \
					and BodyFloor.landing(null, stair, here, tread, ZoneObstacles.STEP_UP) \
						< BodyFloor.under(null, stair, here, tread, ZoneObstacles.STEP_UP) - 0.001:
				stepped_clear += 1
			was = off_side.global_position
			if here.y < 61.4:
				break
		off_side._autorun = false
		await _wait_physics(30)
		if began_on_its_tread and absf(off_side.global_position.y) < 0.01 and off_side.global_position.z < 61.7:
			walked_down += 1
		off_side.queue_free()
		await _wait_physics(2)
	buffs._speed_buff = {}
	_check(walked_down == 8 and stepped_clear > 0 and rested_where_nothing_rests == 0,
		"and bodies that run off its side there come down to the ground and are at rest on their way only where they rest (%d of 8 down, %d stepped where a tread would take them for a frame, %d frames on a tread that would not hold them)" % [
			walked_down, stepped_clear, rested_where_nothing_rests])

	print("standing on scenery probe: %d failed" % _fails)
	quit(1 if _fails > 0 else 0)
