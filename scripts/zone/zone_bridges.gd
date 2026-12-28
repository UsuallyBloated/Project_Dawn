class_name ZoneBridges
extends RefCounted
# The zone's bridges (data/zone_layout.gd BRIDGES), built for the landmarks
# (zone_landmarks.gd) out of closed solids that meet each other and the ground
# with no gap: every block of the deck runs down into an arch, a pier or the
# bank under it, so nothing hangs in the air and nothing is seen through.
#
# A bridge is laid out along its axis as a run of slices, each a block from
# the deck's top down to what carries it there: the curve of an arch's
# underside (sloped from one end of the slice to the other, so the arch is a
# smooth curve), or below the ground under a pier or an approach. The deck is
# level over the crown and comes down to the banks in even steps, none higher
# than STEP_RISE, so a body walks over it and a mob follows. Parapets run along
# both edges; a stone bridge's piers carry refuges (bays off the deck with a
# cutwater under each); a covered bridge's middle is a timber span on stone
# piers, walled with trusses and roofed. The arch rings and the string course
# are drawn only (solid = false); every other block is a solid the obstacle
# bake reads. The deck, the refuges and the piers are floors (`standable`), so
# a body must be able to reach them (tools/check_standables.gd holds them); the
# parapets, newels and trusses are ordinary solids, stood on by the bake's own
# rule as a wall is. A swimmer passes under an arch where its underside clears
# a head.

# Along the axis, a slice is at most this long (metres): the arch's curve is
# drawn in steps this short.
const SLICE := 0.5
# The highest step down the deck takes (the server's step up is 0.5).
const STEP_RISE := 0.3
# A deck end within this of the ground needs no step down at all.
const MIN_DROP := 0.12
# How far the deck's last step stands over the ground at its end.
const END_OVER := 0.15
# The masonry over an arch's crown, deck top to the arch's underside.
const RING := 0.7
# An arch springs this far over the river's surface.
const SPRING_OVER := 0.3
# An arch whose crown would rise less than this over its springing is built
# solid instead.
const MIN_RISE := 0.6
# How far a footing runs into the ground or the riverbed under a pier or an
# approach.
const FOOT_SINK := 0.5
# The thinnest a slice may be.
const MIN_BLOCK := 0.4
# A parapet: its height over the deck, its thickness, and how far its outer
# face stands proud of the deck's side (a coping's overhang).
const PARAPET_HEIGHT := 0.9
const PARAPET_THICK := 0.35
const PARAPET_PROUD := 0.06
# The newel posts at a stone bridge's ends and a refuge's corners.
const NEWEL := 0.6
const NEWEL_OVER := 0.3
# A refuge's depth off the deck's side, at its point.
const REFUGE_OUT := 1.8
# How far a parapet, a newel and a refuge's second parapet are sunk into the
# masonry under them (all different, so no two of their undersides share a
# plane), and how far the end newels and parapets stand in from the bridge's
# ends (so their faces never lie in the deck's end face).
const PARAPET_SINK := 0.05
const PARAPET_SINK_2 := 0.065
const NEWEL_SINK := 0.08
const NEWEL_IN := 0.04
const PARAPET_IN := 0.1
# The drawn arch ring: each stone's depth from the underside, and how far the
# ring stands off the side face.
const VOUSSOIR_DEPTH := 0.55
const VOUSSOIR_STONE := 0.7
const RING_PROUD := 0.03
# The drawn string course under the parapets.
const COURSE_DROP := 0.28
const COURSE_DEPTH := 0.14
const COURSE_PROUD := 0.1
# A covered bridge: the timber deck's depth (planks and stringers), its piers'
# overhang beyond the deck and their cutwaters' reach, its posts' spacing and
# size, the height of its walls to the eaves, its top chord (standing proud of
# the posts), the handrail's height, and the
# roof's rise and overhang.
const TIMBER_DEPTH := 0.7
const PIER_PROUD := 0.3
const CUTWATER_OUT := 1.6
const POST_GAP := 2.5
const POST := 0.25
const POST_INSET := 0.04
const WALL_HEIGHT := 2.7
const CHORD := 0.25
const CHORD_THICK := 0.32
const BRACE := 0.14
const BRACE_DEPTH := 0.3
const HANDRAIL_AT := 1.0
const HANDRAIL := 0.12
const ROOF_RISE := 1.6
const ROOF_OVER := 0.5
const ROOF_END_OVER := 0.6

const STONE := Color(0.66, 0.63, 0.57, LowPoly.PAINT_MASONRY)
const RING_STONE := Color(0.50, 0.47, 0.42, LowPoly.PAINT_SLAB)
const COURSE_STONE := Color(0.58, 0.55, 0.50, LowPoly.PAINT_MASONRY)
const ROOF := Color(0.33, 0.24, 0.19, LowPoly.PAINT_TILE)

# The dressing node the bridges are built for (its ground and its pieces).
var _host: ZoneDressing
# The bridge being built: where it is, its axis and its side (map units).
var _at := Vector2.ZERO
var _u := Vector2.ZERO
var _v := Vector2.ZERO
var _width := 0.0


func _init(host: ZoneDressing) -> void:
	_host = host


# Builds every bridge in ZoneLayout.BRIDGES as pieces of the host.
func build_all() -> void:
	for bridge in ZoneLayout.BRIDGES:
		_begin(bridge)
		if bridge["kind"] == "covered":
			_build_covered(bridge)
		else:
			_build_stone(bridge)


func _begin(bridge: Dictionary) -> void:
	_at = bridge["at"]
	_u = (bridge["toward"] as Vector2).normalized()
	_v = _u.orthogonal()
	_width = bridge["width"]


# --- Where things are -------------------------------------------------------

# The map point `d` along the axis and `s` to its side.
func _p(d: float, s: float) -> Vector2:
	return _at + _u * d + _v * s


func _w(d: float, s: float, y: float) -> Vector3:
	return ZoneLayout.to_world(_p(d, s), y)


# The river's surface at the bridge's point.
func _level() -> float:
	return ZoneLayout.water_level_over(_at, _host.ground(_at))


# The lowest and the highest ground under a footprint from d0 to d1 along the
# axis, `half` either side of it (sampled every metre and at its corners).
func _ground_range(d0: float, d1: float, half: float) -> Vector2:
	var lo := INF
	var hi := -INF
	var n := maxi(1, ceili((d1 - d0) / 1.0))
	for i in n + 1:
		var d := lerpf(d0, d1, float(i) / n)
		for s in [-half, 0.0, half]:
			var g := _host.ground(_p(d, s))
			lo = minf(lo, g)
			hi = maxf(hi, g)
	return Vector2(lo, hi)


# --- The deck's profile -----------------------------------------------------

# The deck's top along the axis: [[d_from, d_to, top], ...] in order, level
# over the crown and stepping down to each end. The steps on a side are even:
# the drop to just over the ground at that end, in as few steps of at most
# STEP_RISE as it takes.
func _deck_runs(bridge: Dictionary) -> Array:
	var crown: float = _level() + float(bridge["crown_over"])
	var c: float = bridge["crown_half"]
	var ends: Array = bridge["ends"]
	var runs: Array = []
	var sides := [[float(ends[0]), -1.0], [float(ends[1]), 1.0]]
	var side_runs: Array = [[], []]
	for k in 2:
		var end: float = sides[k][0]
		var sign: float = sides[k][1]
		var reach := absf(end)
		if reach <= c:
			continue
		var g_end := _ground_range(end - sign * 1.0, end, _width * 0.5).y
		var drop := crown - (g_end + END_OVER)
		var n := 0 if drop < MIN_DROP else ceili(drop / STEP_RISE)
		var tread := (reach - c) / maxi(n, 1)
		for i in maxi(n, 1):
			var a := c + i * tread
			var b := c + (i + 1) * tread
			var top := crown - (drop / n) * (i + 1) if n > 0 else crown
			side_runs[k].append([a * sign, b * sign, top])
	for r in side_runs[0]:
		runs.push_front([r[1], r[0], r[2]])
	runs.append([-minf(c, absf(float(ends[0]))), minf(c, float(ends[1])), crown])
	for r in side_runs[1]:
		runs.append(r)
	return runs


func _top_at(runs: Array, d: float) -> float:
	for r in runs:
		if d >= r[0] - 0.001 and d <= r[1] + 0.001:
			return r[2]
	return runs[0][2] if d < runs[0][0] else runs[-1][2]


# Each arch's shape: [from, to, spring, crown] where its underside runs from
# `spring` at its ends to `crown` over its middle, or nothing for an arch too
# flat to build (it is solid masonry instead).
func _arches(bridge: Dictionary, runs: Array) -> Array:
	var out: Array = []
	var level := _level()
	for span in bridge.get("arches", []):
		var a: float = span[0]
		var b: float = span[1]
		var top_min := INF
		var d := a
		while d <= b:
			top_min = minf(top_min, _top_at(runs, d))
			d += SLICE
		var ends_ground := minf(_host.ground(_p(a, 0.0)), _host.ground(_p(b, 0.0)))
		var spring := maxf(level + SPRING_OVER, ends_ground - 0.2)
		var crown := top_min - RING
		if crown - spring >= MIN_RISE:
			out.append([a, b, spring, crown])
		else:
			# Said aloud, since the bridge still builds (solid where the arch
			# was meant to be) and only a render would show it.
			push_warning("%s: the arch from %.1f to %.1f rises %.2f m, under MIN_RISE (%.1f); built solid. Raise crown_over or narrow the arch." \
				% [bridge["name"], a, b, crown - spring, MIN_RISE])
	return out


# The arch's underside at d (an ellipse from its springing to its crown), or
# NAN where d is under no arch.
func _intrados(arches: Array, d: float) -> float:
	for arch in arches:
		if d >= arch[0] and d <= arch[1]:
			var half: float = (arch[1] - arch[0]) * 0.5
			var t: float = (d - (arch[0] + half)) / half
			return arch[2] + (arch[3] - arch[2]) * sqrt(maxf(0.0, 1.0 - t * t))
	return NAN


# The places along the axis a slice must end: every SLICE under an arch, and
# every edge of a step, an arch, a span or a pier.
func _cuts(runs: Array, arches: Array, extra: Array) -> PackedFloat32Array:
	var cuts: Array = []
	for r in runs:
		cuts.append(r[0])
		cuts.append(r[1])
	for arch in arches:
		var d: float = arch[0]
		while d < arch[1]:
			cuts.append(d)
			d += SLICE
		cuts.append(arch[1])
	cuts.append_array(extra)
	cuts.sort()
	var out := PackedFloat32Array()
	for d in cuts:
		if out.is_empty() or d - out[-1] > 0.05:
			out.append(d)
	return out


# --- Solids -------------------------------------------------------------------

# A solid with upright sides over a convex plan (map points, in order round
# it), each corner with its own bottom and top (world heights): a slice of the
# deck with its underside sloped along the arch, a refuge, a pier with its
# cutwaters, a slanting brace.
func _prism(b: LowPoly, plan: Array, bottoms: Array, tops: Array, color: Color) -> void:
	var n := plan.size()
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	var inside := Vector3.ZERO
	for i in n:
		lo.append(ZoneLayout.to_world(plan[i], bottoms[i]))
		hi.append(ZoneLayout.to_world(plan[i], tops[i]))
		inside += lo[i] + hi[i]
	inside /= 2.0 * n
	var c := b._shade(color)
	b.solid_begin()
	for i in n:
		var j := (i + 1) % n
		b.outward_quad(lo[i], lo[j], hi[j], hi[i], inside, c.darkened(0.05 * (i % 2)))
	for i in range(1, n - 1):
		b.outward_tri(hi[0], hi[i], hi[i + 1], inside, c.lightened(0.06))
		b.outward_tri(lo[0], lo[i], lo[i + 1], inside, c.darkened(0.2))
	b.solid_end()


# A block across the deck from d0 to d1, `half` either side of the axis, its
# top level and its underside at `bottom0` under d0 and `bottom1` under d1.
func _slice(b: LowPoly, d0: float, d1: float, half: float, top: float, bottom0: float, bottom1: float, color: Color) -> void:
	_prism(b, [_p(d0, -half), _p(d1, -half), _p(d1, half), _p(d0, half)],
		[bottom0, bottom1, bottom1, bottom0], [top, top, top, top], color)


# A straight block from map point a to map point c, `thick` across, from
# `bottom` to `top`.
func _bar(b: LowPoly, a: Vector2, c: Vector2, thick: float, bottom: float, top: float, color: Color) -> void:
	var along := (c - a).normalized()
	var side := along.orthogonal() * thick * 0.5
	_prism(b, [a - side, c - side, c + side, a + side], [bottom, bottom, bottom, bottom], [top, top, top, top], color)


# --- A stone bridge -----------------------------------------------------------

func _build_stone(bridge: Dictionary) -> void:
	var runs := _deck_runs(bridge)
	var arches := _arches(bridge, runs)
	var half := _width * 0.5
	var piers := _piers(bridge, arches)
	var pier_edges: Array = []
	for pier in piers:
		pier_edges.append(pier[0])
		pier_edges.append(pier[1])
	var cuts := _cuts(runs, arches, pier_edges)
	var b := LowPoly.new(hash(bridge["name"]))
	b.standable = true
	# The deck, slice by slice, each down to its arch or its footing.
	var i := 0
	while i < cuts.size() - 1:
		var d0 := cuts[i]
		var d1 := cuts[i + 1]
		var top := _top_at(runs, (d0 + d1) * 0.5)
		var mid_arch := _intrados(arches, (d0 + d1) * 0.5)
		if is_nan(mid_arch):
			# Solid masonry: run on while the top stays and no arch begins.
			var j := i + 1
			while j < cuts.size() - 1 and is_equal_approx(_top_at(runs, (cuts[j] + cuts[j + 1]) * 0.5), top) \
					and is_nan(_intrados(arches, (cuts[j] + cuts[j + 1]) * 0.5)):
				j += 1
			d1 = cuts[j]
			var foot := _ground_range(d0, d1, half).x - FOOT_SINK
			_slice(b, d0, d1, half, top, foot, foot, STONE)
			i = j
			continue
		var b0 := minf(_intrados(arches, d0 + 0.001), top - MIN_BLOCK)
		var b1 := minf(_intrados(arches, d1 - 0.001), top - MIN_BLOCK)
		_slice(b, d0, d1, half, top, b0, b1, STONE)
		i += 1
	# A refuge either side of every pier, the parapets round it and along the
	# deck, and the newels at the ends.
	var breaks: Array = []
	for pier in piers:
		var top := _top_at(runs, (pier[0] + pier[1]) * 0.5)
		var foot := _ground_range(pier[0], pier[1], half + REFUGE_OUT).x - FOOT_SINK
		for s in [-1.0, 1.0]:
			_refuge(b, pier[0], pier[1], s, top, foot)
		breaks.append([pier[0], pier[1]])
	# The parapets and newels are ordinary solids from here, stood on by the
	# bake's own rule as a wall is; only the deck and the refuges are floors
	# a body must be able to reach (a newel stands 1.2 m over the deck).
	b.standable = false
	for s in [-1.0, 1.0]:
		_parapets(b, runs, breaks, s, bridge["ends"])
	var ends: Array = bridge["ends"]
	for d in [float(ends[0]) + NEWEL * 0.5 + NEWEL_IN, float(ends[1]) - NEWEL * 0.5 - NEWEL_IN]:
		var top := _top_at(runs, d)
		for s in [-1.0, 1.0]:
			_newel(b, _p(d, s * (half + PARAPET_PROUD - NEWEL * 0.5 + 0.05)), top)
	# Drawn only: the arch rings on both faces and the string course.
	b.solid = false
	for arch in arches:
		for s in [-1.0, 1.0]:
			_arch_ring(b, arch, s, runs)
	for s in [-1.0, 1.0]:
		_string_course(b, runs, breaks, s)
	b.solid = true
	_host.add_piece(b, bridge["name"].capitalize().replace(" ", ""), 1200.0)


# The piers: the masonry between two arches, [from, to] along the axis.
func _piers(bridge: Dictionary, arches: Array) -> Array:
	var out: Array = []
	for k in arches.size() - 1:
		out.append([arches[k][1], arches[k + 1][0]])
	return out


# A refuge off the deck's side `s` (-1 or 1) over the pier from d0 to d1: a
# triangular bay level with the deck, its point a cutwater down to the bed.
func _refuge(b: LowPoly, d0: float, d1: float, s: float, top: float, foot: float) -> void:
	var half := _width * 0.5
	var a := _p(d0, s * half)
	var c := _p(d1, s * half)
	var point := _p((d0 + d1) * 0.5, s * (half + REFUGE_OUT))
	_prism(b, [a, c, point], [foot, foot, foot], [top, top, top], STONE)


# The parapets along side `s`, one for each level run of the deck, broken
# where a refuge opens off it (its own parapet runs round the refuge's point,
# with a newel at each corner and one at the point).
func _parapets(b: LowPoly, runs: Array, breaks: Array, s: float, ends: Array) -> void:
	var half := _width * 0.5
	var line := s * (half + PARAPET_PROUD - PARAPET_THICK * 0.5)
	for r in runs:
		var pieces: Array = [[maxf(r[0], float(ends[0]) + PARAPET_IN), minf(r[1], float(ends[1]) - PARAPET_IN)]]
		for br in breaks:
			var next: Array = []
			for piece in pieces:
				if br[1] <= piece[0] or br[0] >= piece[1]:
					next.append(piece)
					continue
				if br[0] > piece[0]:
					next.append([piece[0], br[0]])
				if br[1] < piece[1]:
					next.append([br[1], piece[1]])
			pieces = next
		for piece in pieces:
			if piece[1] - piece[0] < 0.05:
				continue
			_bar(b, _p(piece[0], line), _p(piece[1], line), PARAPET_THICK, r[2] - PARAPET_SINK, r[2] + PARAPET_HEIGHT, STONE)
	for br in breaks:
		var top := _top_at(runs, (br[0] + br[1]) * 0.5)
		var a := _p(br[0], s * half)
		var c := _p(br[1], s * half)
		var point := _p((br[0] + br[1]) * 0.5, s * (half + REFUGE_OUT))
		var sink := PARAPET_SINK
		for edge in [[a, point], [point, c]]:
			var along: Vector2 = (edge[1] - edge[0]).normalized()
			var inward := along.orthogonal()
			if inward.dot(_at + _u * (br[0] + br[1]) * 0.5 - edge[0]) < 0.0:
				inward = -inward
			var shift: Vector2 = inward * (PARAPET_THICK * 0.5 - PARAPET_PROUD)
			_bar(b, edge[0] + shift, edge[1] + shift, PARAPET_THICK, top - sink, top + PARAPET_HEIGHT, STONE)
			sink = PARAPET_SINK_2
		for corner in [_p(br[0], line), _p(br[1], line), point + (_at + _u * (br[0] + br[1]) * 0.5 - point).normalized() * 0.2]:
			_newel(b, corner, top)


# A square newel post standing on the deck at map point p, with a pyramid cap.
func _newel(b: LowPoly, p: Vector2, deck: float) -> void:
	var h := NEWEL * 0.5
	var corners := [p + (-_u - _v) * h, p + (_u - _v) * h, p + (_u + _v) * h, p + (-_u + _v) * h]
	var top := deck + PARAPET_HEIGHT + NEWEL_OVER
	var foot := deck - NEWEL_SINK
	_prism(b, corners, [foot, foot, foot, foot], [top, top, top, top], STONE)
	var cap_y := top
	var apex := ZoneLayout.to_world(p, cap_y + NEWEL * 0.6)
	var inside := ZoneLayout.to_world(p, cap_y + 0.1)
	var c := b._shade(COURSE_STONE)
	b.solid_begin()
	for i in 4:
		var j := (i + 1) % 4
		b.outward_tri(ZoneLayout.to_world(corners[i], cap_y), ZoneLayout.to_world(corners[j], cap_y), apex, inside, c.darkened(0.05 * (i % 2)))
	b.outward_quad(ZoneLayout.to_world(corners[0], cap_y), ZoneLayout.to_world(corners[1], cap_y),
		ZoneLayout.to_world(corners[2], cap_y), ZoneLayout.to_world(corners[3], cap_y), inside, c.darkened(0.2))
	b.solid_end()


# The arch's ring of stones drawn on side `s`'s face: wedges from the
# underside outward, square to the curve, in alternating tones.
func _arch_ring(b: LowPoly, arch: Array, s: float, runs: Array) -> void:
	var a: float = arch[0]
	var c: float = arch[1]
	var half_span := (c - a) * 0.5
	var mid := a + half_span
	var rise: float = arch[3] - arch[2]
	var face := s * (_width * 0.5 + RING_PROUD)
	var steps := maxi(6, ceili(PI * half_span / VOUSSOIR_STONE))
	var pts_in: Array = []
	var pts_out: Array = []
	for k in steps + 1:
		var ang := PI * float(k) / steps
		var x := -cos(ang) * half_span
		var y := sin(ang) * rise
		var normal := Vector2(x / (half_span * half_span), y / (rise * rise)).normalized()
		var d := mid + x
		var inner := Vector2(d, arch[2] + y)
		var outer := inner + normal * VOUSSOIR_DEPTH
		outer.y = minf(outer.y, _top_at(runs, d) - COURSE_DROP - 0.05)
		pts_in.append(inner)
		pts_out.append(outer)
	for k in steps:
		var tone := RING_STONE if k % 2 == 0 else RING_STONE.lightened(0.08)
		b.sheet(_w(pts_in[k].x, face, pts_in[k].y), _w(pts_in[k + 1].x, face, pts_in[k + 1].y),
			_w(pts_out[k + 1].x, face, pts_out[k + 1].y), _w(pts_out[k].x, face, pts_out[k].y), tone)


# The string course along side `s`: a moulding just under the deck's edge,
# stepping with the deck and broken where a refuge stands.
func _string_course(b: LowPoly, runs: Array, breaks: Array, s: float) -> void:
	var half := _width * 0.5
	var line := s * (half + COURSE_PROUD * 0.5)
	for r in runs:
		var pieces: Array = [[r[0], r[1]]]
		for br in breaks:
			var next: Array = []
			for piece in pieces:
				if br[1] <= piece[0] or br[0] >= piece[1]:
					next.append(piece)
					continue
				if br[0] > piece[0]:
					next.append([piece[0], br[0]])
				if br[1] < piece[1]:
					next.append([br[1], piece[1]])
			pieces = next
		for piece in pieces:
			if piece[1] - piece[0] < 0.05:
				continue
			_bar(b, _p(piece[0], line), _p(piece[1], line), COURSE_PROUD,
				r[2] - COURSE_DROP - COURSE_DEPTH, r[2] - COURSE_DROP, COURSE_STONE)


# --- A covered bridge ---------------------------------------------------------

func _build_covered(bridge: Dictionary) -> void:
	var runs := _deck_runs(bridge)
	var half := _width * 0.5
	var span: Array = bridge["span"]
	var piers: Array = bridge["piers"]
	var ends: Array = bridge["ends"]
	var cuts := _cuts(runs, [], [span[0], span[1]])
	var b := LowPoly.new(hash(bridge["name"]))
	b.standable = true
	# The stone approaches, down to their footings, and the timber span.
	var i := 0
	while i < cuts.size() - 1:
		var d0 := cuts[i]
		var d1 := cuts[i + 1]
		var top := _top_at(runs, (d0 + d1) * 0.5)
		if d0 >= span[0] - 0.001 and d1 <= span[1] + 0.001:
			_slice(b, d0, d1, half, top, top - TIMBER_DEPTH, top - TIMBER_DEPTH, ZoneProps.TIMBER)
		else:
			var foot := _ground_range(d0, d1, half).x - FOOT_SINK
			_slice(b, d0, d1, half, top, foot, foot, STONE)
		i += 1
	# The piers under the span, each pointed up and down the stream.
	for d in piers:
		var top := _top_at(runs, d) - TIMBER_DEPTH
		var wide := half + PIER_PROUD
		var reach := half + CUTWATER_OUT
		var plan := [_p(d - 0.7, -wide), _p(d, -reach), _p(d + 0.7, -wide), _p(d + 0.7, wide), _p(d, reach), _p(d - 0.7, wide)]
		var foot := _ground_range(d - 0.7, d + 0.7, reach).x - FOOT_SINK
		_prism(b, plan, [foot, foot, foot, foot, foot, foot], [top, top, top, top, top, top], STONE)
	# Parapets along the stone approaches (ordinary solids, as on a stone bridge).
	b.standable = false
	for s in [-1.0, 1.0]:
		var line: float = s * (half + PARAPET_PROUD - PARAPET_THICK * 0.5)
		for r in runs:
			var lo := maxf(r[0], float(ends[0]) + NEWEL_IN)
			var hi := minf(r[1], float(ends[1]) - NEWEL_IN)
			for piece in [[lo, minf(hi, span[0])], [maxf(lo, span[1]), hi]]:
				if piece[1] - piece[0] > 0.05:
					_bar(b, _p(piece[0], line), _p(piece[1], line), PARAPET_THICK, r[2] - PARAPET_SINK, r[2] + PARAPET_HEIGHT, STONE)
	# The walls: posts, a top chord, a handrail and a brace in every panel,
	# leaning one way and then the other.
	var deck := _top_at(runs, (span[0] + span[1]) * 0.5)
	var wall := half - POST_INSET - POST * 0.5
	var posts: Array = []
	var n := ceili((span[1] - span[0]) / POST_GAP)
	for k in n + 1:
		posts.append(lerpf(span[0] + POST * 0.5, span[1] - POST * 0.5, float(k) / n))
	for s in [-1.0, 1.0]:
		for d in posts:
			_bar(b, _p(d - POST * 0.5, s * wall), _p(d + POST * 0.5, s * wall), POST, deck - 0.05, deck + WALL_HEIGHT, ZoneProps.TIMBER)
		_bar(b, _p(span[0] + NEWEL_IN, s * wall), _p(span[1] - NEWEL_IN, s * wall), CHORD_THICK, deck + WALL_HEIGHT - CHORD, deck + WALL_HEIGHT + 0.02, ZoneProps.TIMBER_PALE)
		for k in n:
			var a: float = posts[k] + POST * 0.5
			var c: float = posts[k + 1] - POST * 0.5
			_bar(b, _p(a, s * wall), _p(c, s * wall), HANDRAIL, deck + HANDRAIL_AT - HANDRAIL, deck + HANDRAIL_AT, ZoneProps.TIMBER_PALE)
			var low := a if k % 2 == 0 else c
			var high := c if k % 2 == 0 else a
			var side: Vector2 = _v * s * wall
			var across := _v * BRACE * 0.5
			var plan := [_at + _u * low + side - across, _at + _u * high + side - across, _at + _u * high + side + across, _at + _u * low + side + across]
			var rise := WALL_HEIGHT - CHORD - BRACE_DEPTH
			_prism(b, plan, [deck, deck + rise, deck + rise, deck],
				[deck + BRACE_DEPTH, deck + rise + BRACE_DEPTH, deck + rise + BRACE_DEPTH, deck + BRACE_DEPTH], ZoneProps.TIMBER)
	_host.add_piece(b, bridge["name"].capitalize().replace(" ", ""), 1200.0)
	# The roof, on the chords: it stops the chase camera, so the camera stays
	# under it with a body on the deck.
	var roof := LowPoly.new(hash(bridge["name"]) + 1)
	roof.blocks_camera = true
	var mid: float = (span[0] + span[1]) * 0.5
	var origin := _w(mid, 0.0, deck + WALL_HEIGHT + 0.02)
	var along := (_w(mid + 1.0, 0.0, 0.0) - _w(mid, 0.0, 0.0)).normalized()
	var across_w := Vector3(along.z, 0.0, -along.x)
	var xf := Transform3D(Basis(across_w, Vector3.UP, along), origin)
	roof.gable(xf, Vector3(_width + 2.0 * ROOF_OVER, ROOF_RISE, span[1] - span[0] + 2.0 * ROOF_END_OVER), ROOF, ZoneProps.TIMBER_PALE)
	_host.add_piece(roof, bridge["name"].capitalize().replace(" ", "") + "Roof", 1200.0)
