extends SceneTree
# The local body's walk on a ship's deck (scripts/deck_walker.gd) against a
# model of the server: a tick 20 times a second on a clock of its own, taking
# the last Move that has arrived (a jump on the flag's rising edge), answering
# each tick with where it has the body, everything late by a round trip that
# varies, some of it lost. Somebody walks, turns, jumps and stops at random
# about the airship's deck, at several frame rates.
#
# What must hold: the picture never lurches, it is where the server has the
# body soon after the body stops, a frame that comes late costs nothing, and
# whatever the server says is where the body ends up.
#   godot --headless --path . -s tools/probe_deck_walker.gd
# Exit 1 on any failure.

const RUN := 5.0
const TICK := DeckWalker.TICK_SECS

var _passed := 0
var _failed := 0


# The server's side of it.
class Server extends RefCounted:
	var deck: DeckWalk
	var body := DeckWalk.Body.new()
	var rng: RandomNumberGenerator
	var one_way := 0.05
	var jitter := 0.0
	var loss := 0.0
	var clock := 0.0
	var next_tick := 0.013
	var _to_server: Array = []   # [arrives, sequence, dir, jump]
	var _to_client: Array = []   # [arrives, sequence, pos]
	var _seq := 0
	var _dir := Vector3.ZERO
	var _was_jump := false
	var _jump_wanted := false
	var ticks := 0

	func hear(now: float, sequence: int, dir: Vector3, jump: bool) -> void:
		if rng.randf() >= loss:
			_to_server.append([now + one_way + rng.randf_range(0.0, jitter), sequence, dir, jump])

	# Runs the server up to `now`; what has reached the client by then.
	func run(now: float) -> Array:
		while next_tick <= now:
			_to_server.sort_custom(func(a, b): return a[0] < b[0])
			while not _to_server.is_empty() and _to_server[0][0] <= next_tick:
				var m: Array = _to_server.pop_front()
				if m[1] <= _seq:
					continue
				_seq = m[1]
				_dir = m[2]
				if m[3] and not _was_jump:
					_jump_wanted = true
				_was_jump = m[3]
			deck.step(body, _dir.x * RUN * TICK, _dir.z * RUN * TICK, _jump_wanted, TICK)
			_jump_wanted = false
			ticks += 1
			if rng.randf() >= loss and _seq > 0:
				# (A float32 on the wire.)
				var p := PackedVector3Array([body.pos])[0]
				_to_client.append([next_tick + one_way + rng.randf_range(0.0, jitter), _seq, p])
			next_tick += TICK
		var out := []
		_to_client.sort_custom(func(a, b): return a[0] < b[0])
		while not _to_client.is_empty() and _to_client[0][0] <= now:
			out.append(_to_client.pop_front())
		return out


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	_a_walk("60 frames a second, a clean link", 60.0, 0.03, 0.0, 0.0, 1)
	_a_walk("144 frames a second, 100 ms and jitter", 144.0, 0.05, 0.03, 0.02, 2)
	_a_walk("37 frames a second, 100 ms and jitter", 37.0, 0.05, 0.03, 0.02, 3)
	_a_walk("12 frames a second", 12.0, 0.05, 0.01, 0.0, 4)
	_a_walk("60 frames a second, 300 ms, one in ten lost", 60.0, 0.15, 0.04, 0.1, 5)
	_the_server_moves_the_body()
	_a_frame_that_comes_late()
	_the_servers_word_on_whether_it_stands()
	print("\nprobe_deck_walker: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("  %s  %s%s" % ["PASS" if ok else "FAIL", name, "" if detail == "" else "  (%s)" % detail])


func _deck() -> DeckWalk:
	return DeckWalk.of(VehicleDefinitions.kind("airship"))


func _server(one_way: float, jitter: float, loss: float, at: Vector3, rng: RandomNumberGenerator) -> Server:
	var s := Server.new()
	s.deck = _deck()
	s.body.pos = at
	s.one_way = one_way
	s.jitter = jitter
	s.loss = loss
	s.rng = rng
	return s


# Ninety seconds of somebody about the deck.
func _a_walk(name: String, fps: float, one_way: float, jitter: float, loss: float, seed_value: int) -> void:
	print(name)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var start := Vector3(1.8, 1.6, 3.0)
	var server := _server(one_way, jitter, loss, start, rng)
	var walker := DeckWalker.new(_deck(), start)
	var now := 0.0
	var owed := 0.0
	var seq := 0
	var dir := Vector3.ZERO
	var change_at := 0.0
	var still_since := 0.0
	var jump := false
	var shown := start
	var fastest := 0.0
	var lurches := 0
	var worst_rest := 0.0
	var rests := 0
	var frames := 0
	var walked := 0.0
	while now < 90.0:
		var delta := 1.0 / fps * rng.randf_range(0.8, 1.2)
		now += delta
		frames += 1
		if now >= change_at:
			change_at = now + rng.randf_range(0.15, 1.6)
			if rng.randf() < 0.3:
				change_at = now + 1.6
				dir = Vector3.ZERO
				still_since = now
			else:
				var a := rng.randf_range(-PI, PI)
				dir = Vector3(sin(a), 0.0, cos(a)) * (0.5 if rng.randf() < 0.2 else 1.0)
				still_since = INF
			jump = dir != Vector3.ZERO and rng.randf() < 0.35
		owed += delta
		if owed >= TICK:
			var due := int(owed / TICK)
			owed = fmod(owed, TICK)
			seq += 1
			var leaps := jump and not walker.airborne()
			if leaps:
				jump = false
			walker.take(seq, dir, RUN, leaps, due - 1)
			server.hear(now, seq, dir, leaps)
		walker.settle(delta)
		var place := walker.drawn(owed / TICK)
		var flat := Vector2(place.x - shown.x, place.z - shown.z).length()
		walked += flat
		fastest = maxf(fastest, flat / delta)
		if flat > RUN * 1.8 * maxf(delta, TICK) + 0.02:
			lurches += 1
		shown = place
		for m in server.run(now):
			walker.observe(m[1], m[2])
		# (Every Move and every answer of the walk has been and gone.)
		if now - still_since > 0.9 + 2.0 * (one_way + jitter) and loss == 0.0 or now - still_since > 1.5:
			rests += 1
			worst_rest = maxf(worst_rest, place.distance_to(server.body.pos))
	print("    %d frames, %.0f m walked, %d corrections, fastest %.1f m/s, worst at rest %.3f m of %d looks" % [
		frames, walked, walker.corrections, fastest, worst_rest, rests])
	_check("the body got about", walked > 60.0, "%.0f m" % walked)
	_check("the picture never lurches", lurches == 0, "%d of %d frames" % [lurches, frames])
	_check("at rest it is where the server has it", rests > 0 and worst_rest < 0.05, "%.3f m" % worst_rest)


# The server puts the body somewhere it did not walk to.
func _the_server_moves_the_body() -> void:
	print("the server has the body elsewhere")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var start := Vector3(1.8, 1.6, 3.0)
	for far in [Vector3(-0.8, 0.0, 0.0), Vector3(-3.5, 0.0, 0.4)]:
		var server := _server(0.05, 0.0, 0.0, start, rng)
		var walker := DeckWalker.new(_deck(), start)
		var now := 0.0
		var seq := 0
		var step_most := 0.0
		var shown := start
		for i in 60:
			now += TICK
			if i == 20:
				server.body.pos += far
			seq += 1
			walker.take(seq, Vector3.ZERO, RUN, false)
			server.hear(now, seq, Vector3.ZERO, false)
			for k in 3:
				walker.settle(TICK / 3.0)
				var place := walker.drawn((k + 1) / 3.0)
				step_most = maxf(step_most, place.distance_to(shown))
				shown = place
			for m in server.run(now):
				walker.observe(m[1], m[2])
		_check("it goes there (%.1f m)" % far.length(), shown.distance_to(server.body.pos) < 0.02, "%.3f m off" % shown.distance_to(server.body.pos))
		if far.length() < DeckWalker.SNAP:
			_check("gliding, not in one step", step_most < far.length() * 0.5, "%.2f m in a frame" % step_most)


# The server says where the body is and not whether it stands. On the edge of
# a top part of it is over, it stands (it was taken for a body in the air: its
# middle is over the floor below); in the air where this body thought it stood,
# it is in a jump from the floor under it.
func _the_servers_word_on_whether_it_stands() -> void:
	print("the server has the body on an edge, and in the air")
	var deck := _deck()
	var start := Vector3(0.55, 1.6, -3.2)
	# The crate at the bow is at z -5.0 to -4.1, its top at 2.5 (more than a
	# step over the floor: a body with its side over it is held up on it).
	var edge := Vector3(0.55, 2.5, -3.9)
	var walker := DeckWalker.new(deck, start)
	walker.take(1, Vector3.ZERO, RUN, false)
	walker.observe(1, edge)
	_check("on the edge of a crate it stands", walker.corrections == 1 and not walker.airborne() and walker.at().distance_to(edge) < 0.001,
			"airborne %s at %s" % [walker.airborne(), walker.at()])
	for i in 10:
		walker.take(2 + i, Vector3.ZERO, RUN, false)
	_check("and stays there", not walker.airborne() and walker.at().distance_to(edge) < 0.001, "%s" % walker.at())
	walker = DeckWalker.new(deck, start)
	walker.take(1, Vector3.ZERO, RUN, false)
	walker.observe(1, start + Vector3(0.0, 0.7, 0.0))
	_check("in the air where it thought it stood, it is in a jump from the floor under it",
			walker.airborne() and absf(walker._body.from_y - 1.6) < 0.001, "from %.2f" % walker._body.from_y)
	# A jump toward the step up to the stern (its top at 2.05, z 3.7 to 4.3):
	# this body rose free, short of the step; the server had it a little
	# further on, lifted onto the step and still going up. It is put there and
	# goes on with its jump: a jump up a step is taken as a jump.
	var before_step := Vector3(0.0, 1.6, 3.2)
	var on_step := Vector3(0.0, 2.05, 3.8)
	walker = DeckWalker.new(deck, before_step)
	walker.take(1, Vector3(0.0, 0.0, 1.0), RUN, true)
	var rising: bool = walker.airborne() and walker._body.vy > 0.0
	walker.observe(1, on_step)
	_check("lifted onto a step in a jump, it is still in the jump",
			rising and walker.corrections == 1 and walker.airborne() and walker._body.vy > 0.0
			and walker.at().distance_to(on_step) < 0.001,
			"rising %s, airborne %s, vy %.1f at %s" % [rising, walker.airborne(), walker._body.vy, walker.at()])
	for i in 3:
		walker.take(2 + i, Vector3.ZERO, RUN, false)
	_check("and goes on up from the step", walker.at().y > on_step.y + 0.4, "%.3f" % walker.at().y)


# A third of a second with no frame, walking: the server walked on.
func _a_frame_that_comes_late() -> void:
	print("a frame that comes late")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var start := Vector3(1.8, 1.6, 3.6)
	var server := _server(0.05, 0.0, 0.0, start, rng)
	var walker := DeckWalker.new(_deck(), start)
	var ahead := Vector3(0.0, 0.0, -1.0)
	var now := 0.0
	var seq := 0
	for i in 26:
		var due := 7 if i == 8 else 1
		now += TICK * due
		seq += 1
		walker.take(seq, ahead if i < 16 else Vector3.ZERO, RUN, false, due - 1)
		server.hear(now, seq, ahead if i < 16 else Vector3.ZERO, false)
		for m in server.run(now):
			walker.observe(m[1], m[2])
	_check("the server had it walk on, and so did the picture",
			walker.drawn(1.0).distance_to(server.body.pos) < 0.05 and server.body.pos.z < start.z - 4.0,
			"%.3f m apart, %.1f m along" % [walker.drawn(1.0).distance_to(server.body.pos), start.z - server.body.pos.z])
	_check("with next to nothing to put right", walker.corrections <= 1, "%d" % walker.corrections)
