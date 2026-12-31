class_name RoomShade
extends Object

# Takes the sky's light off what stands indoors. The engine lights every surface
# by the sky alike, in a cellar as on a hill, so anything in a room has to wear a
# material that says how much of it gets in: the same material with a plain shade
# painted all over it (its ambient occlusion, which dims the sky's light and
# leaves a lamp's alone). The rooms and what stands in them wear theirs from the
# start (ZoneInsides); a body puts its on step by step as it comes in by the door
# and takes it off again as it leaves (LampWalls).
#
# Code that gives a body another material while it lives does it by put(), or it
# would stand there in the light of the street. A material that code goes on
# changing (a flash, a glow) is own()ed: it is one body's alone, and is shaded as
# it is instead of being copied.
#
# At High (graphics_quality.gd) the walls themselves keep the sky out, and nothing
# wears less than all of it (let_in).
#
# The shade is another shader to the graphics card, and making one takes half a
# second the first time on a machine: a body would stop the game as it stepped
# through its first door. So what a body wears is made ready() for it from the
# start, with a shade that takes nothing away.

# How much of the sky's light reaches a room.
const SKY_SHARE := 0.32
# How many steps there are between the street (0) and a room (STEPS).
const STEPS := 8

# The marks: on a material that is one body's alone, and on a mesh the step it
# is at.
const OWN := "one_bodys_own"
const STEP := "room_shade"

# material -> its copies by step; and a copy -> the material it is a copy of.
static var _copies: Dictionary = {}
static var _copy_of: Dictionary = {}
static var _shades: Array[ImageTexture] = []
# How much of the sky's light a room lets in now.
static var _let_in := SKY_SHARE
# What a mesh with no material of its own is drawn in.
static var _plain: StandardMaterial3D = null


# A material as it is at a step. What makes its own light and nothing else is
# left alone, and so is a shader of ours.
static func shaded(material: Material, step: int) -> Material:
	var standard := material as BaseMaterial3D
	if standard == null or standard.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return material
	if standard.has_meta(OWN):
		_paint(standard, step)
		return standard
	standard = _copy_of.get(standard, standard)
	if step <= 0:
		return standard
	if not _copies.has(standard):
		_copies[standard] = {}
	var by_step: Dictionary = _copies[standard]
	if not by_step.has(step):
		var copy := standard.duplicate() as BaseMaterial3D
		copy.resource_name = standard.resource_name
		_paint(copy, step)
		by_step[step] = copy
		_copy_of[copy] = standard
	return by_step[step]


# Marks a material as one body's alone, for the code that goes on changing it.
static func own(material: Material) -> void:
	material.set_meta(OWN, true)
	ready(material)


# Has a body's material drawn in the street by the shader it will need indoors.
static func ready(material: Material) -> void:
	var standard := material as BaseMaterial3D
	if standard != null and standard.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and not standard.ao_enabled:
		_paint(standard, 0)


# Has the shader made that what wears no material needs, before anybody does.
static func warm() -> void:
	shaded(_unpainted(), STEPS)


# Gives a body's mesh a material, shaded as the mesh is.
static func put(mesh: MeshInstance3D, surface: int, material: Material) -> void:
	mesh.set_surface_override_material(surface, shaded(material, mesh.get_meta(STEP, 0)))


# Brings everything drawn under a node to a step. Again and again does no harm:
# whatever it has put on since is brought to it too.
static func bring(node: Node, step: int) -> void:
	var mesh := node as MeshInstance3D
	if mesh != null and mesh.mesh != null:
		mesh.set_meta(STEP, step)
		for s in mesh.mesh.get_surface_count():
			var worn := mesh.get_surface_override_material(s)
			var its_own := mesh.mesh.surface_get_material(s)
			var wanted := shaded(worn if worn != null else its_own if its_own != null else _unpainted(), step)
			# Back in the street it wears what the mesh was made with, or nothing.
			if step <= 0 and (wanted == its_own or wanted == _plain):
				wanted = null
			if wanted != worn:
				mesh.set_surface_override_material(s, wanted)
	for child in node.get_children():
		bring(child, step)


# Has every room let in this much of the sky's light, whatever is in it already.
static func let_in(share: float) -> void:
	_let_in = share
	for i in _shades.size():
		_shades[i].update(_dim(i))


static func _paint(material: BaseMaterial3D, step: int) -> void:
	material.ao_enabled = true
	material.ao_texture = _shade(step)


static func _shade(step: int) -> ImageTexture:
	if _shades.is_empty():
		for i in STEPS + 1:
			_shades.append(ImageTexture.create_from_image(_dim(i)))
	return _shades[mini(step, STEPS)]


static func _dim(step: int) -> Image:
	var share := lerpf(1.0, _let_in, float(step) / STEPS)
	var dim := Image.create_empty(1, 1, false, Image.FORMAT_L8)
	dim.set_pixel(0, 0, Color(share, share, share))
	return dim


static func _unpainted() -> StandardMaterial3D:
	if _plain == null:
		_plain = StandardMaterial3D.new()
	return _plain
