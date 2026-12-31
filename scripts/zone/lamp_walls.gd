class_name LampWalls
extends Node

# Keeps lamplight behind the walls it belongs behind. A light without a shadow
# goes straight through a wall, and Coldrun has some eight hundred lamps; the
# engine has room for the shadows of a few dozen. So:
#
#   * the lamps nearest the camera cast shadows, as many as the graphics quality
#     setting allows (`budget`). What stops them is only what is on the CASTER
#     layer: the plain boxes that stand in for a building's walls, floors and
#     roofs (ZoneInsides, "<name>__shade") and its doors, never the furniture or
#     the painted walls, which is what makes it cheap. Their light goes out by an
#     open door or a window and nowhere else;
#   * every other room's lamp lights only what is indoors (ZoneInsides.LAYER),
#     so it cannot reach the street through its wall;
#   * a body standing in a room is put on that same layer, so its room's lamps
#     light it and the street's, which leave that layer alone, do not; and it
#     takes no more of the sky's light than the room about it (room_shade.gd).
#
# The shadows cost a graphics card of its own next to nothing (0.1 to 0.3 ms a
# frame), and a graphics chip built into the processor some 12 ms in a furnished
# room, a quarter more than the frame takes without them (measured 2026-12-28).
# So at Low there are none: the rest saves some 3 to 6 ms in the street and keeps
# the rooms' light off it, but it still goes from room to room, and a street
# lamp's (and an open forge's) through a house.
#
# Drawn only: nothing here is asked by any rule of the game.

# The visual layer of what stops a lamp's light.
const CASTER := 1 << 11
# How many lamps cast shadows at once, at the most. The atlas is cut to fit:
# ATLAS_CUT cells to each of its four quarters, two to a lamp.
const BUDGET := 32
const ATLAS_CUT := Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16
# How many have their light thrown back by what it falls on, where any does (the
# High graphics quality, zone_light.gd). The engine takes 128 lights for that and
# no more, the first it was told of and not the nearest: so that is said here too.
# What is left of the 128 is for the sun, the moon and the fires of the open country
# (24 in all, 2026-12-30), and for what comes and goes: ships' lamps and spells.
const THROWN_BACK := 90
# And how much of it: not all, for a wall is thinner than the cells the engine
# works it out in, and some would come out on its other side.
const THROWN_SHARE := 0.6
# How often the nearest are chosen again, and how much nearer (a share of the
# distance) another lamp must be to take the place of one that was chosen.
const PICK_SECS := 0.2
const KEEP := 0.85
# How long a shadow takes to come in or go out, and a body coming in by a door
# to be in the room's shade.
const FADE_SECS := 0.35
# Whose bodies are looked for indoors (their groups).
const BODIES := ["player", "remote_players", "remote_enemies", "remote_pets", "dialogue_npcs", "vendor_npcs", "banker_npcs", "corpses", "loot_bags"]
const OUTDOORS := 1
const EVERYTHING := 0xFFFFFFFF
# A body is where its waist is; a room begins a little under its floor.
const WAIST := 0.9
const UNDER_FLOOR := 0.4
# How far either side of a door its rooms are looked for.
const DOOR_SIDE := 0.7

# The mark on a room's lamp.
const ROOM := "of_a_room"
# What a body's mesh keeps while it is indoors: how it throws its shadow outside.
const THREW := "threw_shadow"

# Every lamp with a wall near it.
static var _lamps: Array[OmniLight3D] = []
# A building at a time: [box about its rooms, its rooms as the builder wrote them].
static var _houses: Array = []

# How many lamps cast shadows now (scripts/zone/zone_light.gd sets it).
var budget := BUDGET
# How many have their light thrown back now (zone_light.gd too).
var bouncing := 0

var _wait := 0.0
# light -> how far in its shadow is, 0 to 1, for each that has one.
var _shadowed: Dictionary = {}
# The lamps that should have one.
var _wanted: Dictionary = {}
# The lamps whose light is thrown back.
var _thrown_back: Dictionary = {}
# body -> true, for the ones on the indoor layer.
var _inside: Dictionary = {}
# body -> how far into its room's shade it is, 0 to 1, for each not wholly out.
var _shade: Dictionary = {}


# A lamp is made known here by whoever hangs it.
static func add(light: OmniLight3D, of_a_room: bool) -> void:
	light.shadow_caster_mask = CASTER
	light.light_bake_mode = Light3D.BAKE_DISABLED
	light.light_indirect_energy = THROWN_SHARE
	if of_a_room:
		light.set_meta(ROOM, true)
		light.light_cull_mask = ZoneInsides.LAYER
		light.light_volumetric_fog_energy = 0.0
	_lamps.append(light)


func _ready() -> void:
	var view := get_viewport()
	for quarter in 4:
		view.set_positional_shadow_atlas_quadrant_subdiv(quarter, ATLAS_CUT)
	for leaf in get_tree().get_nodes_in_group("doors"):
		_hang_in_light(leaf)
	RoomShade.warm()


# The town goes with its scene, and this with it.
func _exit_tree() -> void:
	_lamps.clear()
	_houses.clear()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = PICK_SECS
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			_wanted = nearest(camera.global_position, _shadowed, budget)
			for light in _wanted:
				if not _shadowed.has(light):
					_shadowed[light] = 0.0
					(light as OmniLight3D).shadow_opacity = 0.0
					(light as OmniLight3D).shadow_enabled = true
			_pick_thrown_back(camera.global_position)
		_look_indoors()
		# The moon has no shadow either: it leaves the rooms alone.
		for moon in get_tree().get_nodes_in_group("moon"):
			(moon as Light3D).light_cull_mask = EVERYTHING & ~ZoneInsides.LAYER
	_fade(delta / FADE_SECS)
	_shade_bodies(delta / FADE_SECS)


# The `most` lamps nearest `eye`, as the keys of a dictionary. Those in
# `held` give up their place only to one well nearer.
static func nearest(eye: Vector3, held: Dictionary, most: int = BUDGET) -> Dictionary:
	var near: Array = []
	for light in _lamps:
		if not light.is_visible_in_tree():
			continue
		var away := light.global_position.distance_to(eye)
		if away < light.distance_fade_begin + light.distance_fade_length:
			near.append([away * KEEP if held.has(light) else away, light])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out := {}
	for l in near.slice(0, most):
		out[l[1]] = true
	return out


func _pick_thrown_back(eye: Vector3) -> void:
	if bouncing <= 0 and _thrown_back.is_empty():
		return
	var near := nearest(eye, _thrown_back, bouncing)
	for light: OmniLight3D in _thrown_back:
		if not near.has(light):
			light.light_bake_mode = Light3D.BAKE_DISABLED
	for light: OmniLight3D in near:
		if not _thrown_back.has(light):
			light.light_bake_mode = Light3D.BAKE_DYNAMIC
	_thrown_back = near


# Brings each shadow in or takes it out. A room's lamp is let out of its room, and
# lights the mist, only behind a whole shadow.
func _fade(step: float) -> void:
	for light: OmniLight3D in _shadowed.keys():
		var wanted := _wanted.has(light)
		var now := move_toward(_shadowed[light], 1.0 if wanted else 0.0, step)
		if now == _shadowed[light] and now > 0.0:
			continue
		_shadowed[light] = now
		light.shadow_opacity = now
		if _of_a_room(light):
			light.light_cull_mask = EVERYTHING if now >= 1.0 else ZoneInsides.LAYER
			light.light_volumetric_fog_energy = ZoneMist.ROOM_SHARE if now >= 1.0 else 0.0
		if now <= 0.0 and not wanted:
			light.shadow_enabled = false
			_shadowed.erase(light)


static func _of_a_room(light: OmniLight3D) -> bool:
	return light.has_meta(ROOM)


# --- Who is indoors -----------------------------------------------------------

# The rooms of a building (insides.json "rooms": the middle of the floor, half
# the width and half the depth as they lie on the ground, the height, and a 1
# for a round one).
static func add_rooms(rooms: Array) -> void:
	var about := AABB()
	for r: Array in rooms:
		var reach := Vector3(absf(r[1][0]) + absf(r[2][0]), 0.0, absf(r[1][1]) + absf(r[2][1]))
		var foot := Vector3(r[0][0], r[0][1] - UNDER_FLOOR, r[0][2]) - reach
		var box := AABB(foot, reach * 2.0 + Vector3.UP * (float(r[3]) + UNDER_FLOOR))
		about = box if about.size == Vector3.ZERO else about.merge(box)
	if not rooms.is_empty():
		_houses.append([about, rooms])


# Whether a point is in one of the town's rooms.
static func in_a_room(p: Vector3) -> bool:
	for house: Array in _houses:
		if not (house[0] as AABB).has_point(p):
			continue
		for r: Array in house[1]:
			if within(r, p):
				return true
	return false


# Whether a point is in one room (as `add_rooms` has them).
static func within(r: Array, p: Vector3) -> bool:
	if p.y < float(r[0][1]) - UNDER_FLOOR or p.y > float(r[0][1]) + float(r[3]):
		return false
	var wide := Vector2(r[1][0], r[1][1])
	var deep := Vector2(r[2][0], r[2][1])
	var off := Vector2(p.x - float(r[0][0]), p.z - float(r[0][2]))
	var at := Vector2(off.dot(wide) / wide.length_squared(), off.dot(deep) / deep.length_squared())
	return (at.length() if r.size() > 4 else maxf(absf(at.x), absf(at.y))) <= 1.0


# A door between two rooms is indoors; one to the street is lit on each side by
# what is on that side.
func _hang_in_light(leaf: Node3D) -> void:
	var at: Vector3 = leaf.get_meta("door_middle", leaf.global_position)
	at.y += WAIST
	var through := leaf.global_basis.z.normalized() * DOOR_SIDE
	var within := in_a_room(at + through) and in_a_room(at - through)
	var drawn := leaf.get_node_or_null("Leaf") as MeshInstance3D
	if drawn != null:
		drawn.layers = ZoneInsides.LAYER | (0 if within else OUTDOORS)
		if within:
			RoomShade.bring(drawn, RoomShade.STEPS)


func _look_indoors() -> void:
	var still := {}
	for group in BODIES:
		for node in get_tree().get_nodes_in_group(group):
			var body := node as Node3D
			if body == null:
				continue
			var inside := in_a_room(body.global_position + Vector3.UP * WAIST)
			if inside:
				still[body] = true
			# One indoors is dressed again each time: it may have put on a model.
			if inside or _inside.has(body):
				_dress(body, inside)
			if inside and _shade.has(body):
				RoomShade.bring(body, _step(_shade[body]))
			elif inside:
				_shade[body] = 0.0
	_inside = still


# Brings each body into its room's shade, or out into the light again.
func _shade_bodies(step: float) -> void:
	for body: Variant in _shade.keys():
		if not is_instance_valid(body):
			_shade.erase(body)
			continue
		var was: float = _shade[body]
		var now := move_toward(was, 1.0 if _inside.has(body) else 0.0, step)
		_shade[body] = now
		if _step(now) != _step(was):
			RoomShade.bring(body, _step(now))
		if now <= 0.0:
			_shade.erase(body)


static func _step(shade: float) -> int:
	return ceili(shade * RoomShade.STEPS)


# Puts a body's meshes on the indoor layer or back on the street's. Indoors it
# throws no shadow, as nothing else there does: the engine draws a lamp's shadow
# afresh whenever anything that throws one moves within its reach, whether or
# not that lamp heeds it, and somebody walking through a house would cost all of
# its lamps on every frame.
static func _dress(node: Node, inside: bool) -> void:
	var drawn := node as GeometryInstance3D
	if drawn != null:
		drawn.layers = ZoneInsides.LAYER if inside else OUTDOORS
		if inside and drawn.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			drawn.set_meta(THREW, drawn.cast_shadow)
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif not inside and drawn.has_meta(THREW):
			drawn.cast_shadow = drawn.get_meta(THREW)
			drawn.remove_meta(THREW)
	for child in node.get_children():
		_dress(child, inside)
