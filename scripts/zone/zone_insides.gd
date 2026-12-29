class_name ZoneInsides
extends Node3D

# The rooms of the town's buildings (docs/design/interiors_and_doors.md): their
# walls, floors and stairs, what stands in them, and their lamps. Drawn only,
# like all scenery: what stops a body is the zone's obstacle data, the server's
# word (the builder hands the rooms' solids over with the rest of the town's).
#
# tools/blender/build_coldrun.py writes, beside the town itself:
#   insides.json          a building at a time: what stands where, its lamps
#   insides_<part>.glb    each building's rooms as one mesh, named after it, and
#                         "<name>__shade", its floors and partitions as plain
#                         boxes that throw the sun's shadow and the lamps'
#                         (lamp_walls.gd) and are never seen
#   indoors.glb           every piece of furniture and every stair, once each
#
# A room is seen only from near by: through a door, or through a window's glass,
# which is painted over by the distance at which the rooms stop being drawn
# (town_pane.gdshader). So sixty furnished buildings cost what the few about the
# player do. What lies open to the air has no glass before it (a forge behind its
# arches, a crate on a tower's head): the builder marks it, and it is drawn from
# as far off as the town's doors.
#
# The sky does not light a room: everything in here wears its texture in a
# material of its own that takes a share of the sky's light (SKY_SHARE), on a
# layer of its own that the street's lamps leave alone (LAYER).

const MANIFEST_PATH := "res://assets/models/town/insides.json"
const SHELLS_PATH := "res://assets/models/town/insides_%s.glb"
const MODELS_PATH := "res://assets/models/town/indoors.glb"
const SHADE := "__shade"
# How far off the rooms are drawn, and what stands in them.
const SHELL_RANGE := 58.0
const PIECE_RANGE := 46.0
# The same for what lies open to the air.
const OPEN_RANGE := 220.0
# The visual layer of everything indoors.
const LAYER := 1 << 10
# How much of the sky's light reaches a room.
const SKY_SHARE := 0.32
# The lamps by the builder's kinds: [colour, energy, reach, whether it flickers].
const LAMPS := {
	"lamp": [Color(1.0, 0.77, 0.52), 0.72, 6.5, false],
	"hall": [Color(1.0, 0.77, 0.52), 1.15, 9.0, false],
	"fire": [Color(1.0, 0.57, 0.27), 1.25, 6.5, true],
	"forge": [Color(1.0, 0.55, 0.22), 2.0, 10.0, true],
}
# How a lamp's light falls off: slower than a bare flame's, for the walls that
# throw it about.
const LAMP_FALL := 0.65
# A lamp is let go of over this stretch: its room is behind painted glass.
const LAMP_FADE_BEGIN := 30.0
const LAMP_FADE_LENGTH := 14.0

static var _materials: Dictionary = {}
static var _sky_share: ImageTexture = null

# [light, base energy, phase] for every fire.
var _flames: Array = []
var _clock := 0.0


func _ready() -> void:
	var started := Time.get_ticks_msec()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if not (data is Dictionary):
		push_error("ZoneInsides: cannot read %s" % MANIFEST_PATH)
		return
	# Every file is read before the first room is put into the world: a mesh made
	# once rooms are being drawn holds the engine up for a second and more.
	var models := meshes_of(MODELS_PATH)
	var shells := {}
	for inside: Dictionary in data["insides"]:
		if not shells.has(inside["part"]):
			shells[inside["part"]] = meshes_of(SHELLS_PATH % inside["part"])
	var houses: Array[Node3D] = []
	for inside: Dictionary in data["insides"]:
		houses.append(_build(inside, shells[inside["part"]], models))
	for house in houses:
		add_child(house)
	var debug_log := get_node_or_null("/root/DebugLog")
	if debug_log != null and not has_meta("quiet"):
		debug_log.info("%s: %d buildings, %d ms" % [name, get_child_count(), Time.get_ticks_msec() - started])


func _process(delta: float) -> void:
	_clock += delta
	for f in _flames:
		var phase: float = f[2]
		(f[0] as OmniLight3D).light_energy = float(f[1]) * (0.84 + 0.16 * sin(_clock * 8.0 + phase) * sin(_clock * 4.7 + phase * 2.1))


# One building's rooms: a node with their mesh, their furniture and their lamps.
func _build(inside: Dictionary, shells: Dictionary, models: Dictionary) -> Node3D:
	var house := Node3D.new()
	house.name = inside["name"]
	var far := OPEN_RANGE if inside["open"] else SHELL_RANGE
	if shells.has(inside["name"]):
		house.add_child(_drawn(shells[inside["name"]], Transform3D.IDENTITY, far, "Rooms"))
	if shells.has(inside["name"] + SHADE):
		var shade := _drawn(shells[inside["name"] + SHADE], Transform3D.IDENTITY, far, "Shade")
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shade.layers = LAYER | LampWalls.CASTER
		house.add_child(shade)
	for p: Array in inside["pieces"]:
		var piece: String = p[0]
		var mesh: Mesh = models[piece] if models.has(piece) else PieceModels.mesh(piece)
		if mesh != null:
			house.add_child(_drawn(mesh, _placed(p[1]), OPEN_RANGE if p.size() > 2 else PIECE_RANGE, "", not models.has(piece)))
	for l: Array in inside["lamps"]:
		var lamp := _lamp(LAMPS[l[0]], Vector3(l[1][0], l[1][1], l[1][2]))
		house.add_child(lamp)
		# An open hall's walls and floor are the town's own, out of doors.
		LampWalls.add(lamp, inside["lined"])
	LampWalls.add_rooms(inside.get("rooms", []))
	return house


static func _placed(t: Array) -> Transform3D:
	return Transform3D(Vector3(t[0], t[1], t[2]), Vector3(t[3], t[4], t[5]), Vector3(t[6], t[7], t[8]), Vector3(t[9], t[10], t[11]))


# A mesh on the rooms' layer. The art agent's pieces (`theirs`) stand out of
# doors too, so theirs are dressed for indoors here and not on the mesh.
static func _drawn(mesh: Mesh, at: Transform3D, far: float, named: String = "", theirs: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if named != "":
		mi.name = named
	mi.mesh = mesh
	mi.transform = at
	mi.layers = LAYER
	mi.visibility_range_end = far
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if theirs:
		for s in mesh.get_surface_count():
			mi.set_surface_override_material(s, indoors(mesh.surface_get_material(s)))
	return mi


func _lamp(kind: Array, at: Vector3) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = kind[0]
	light.light_energy = kind[1]
	light.omni_range = kind[2]
	light.omni_attenuation = LAMP_FALL
	light.light_specular = 0.3
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = LAMP_FADE_BEGIN
	light.distance_fade_length = LAMP_FADE_LENGTH
	if kind[3]:
		_flames.append([light, kind[1], at.x * 0.37 + at.z * 0.11])
	return light


# Every mesh of a file by its name, wearing the town's materials as they are
# indoors.
static func meshes_of(path: String) -> Dictionary:
	var out := {}
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("ZoneInsides: cannot load %s" % path)
		return out
	var root := packed.instantiate()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (n as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var worn := mesh.surface_get_material(s)
			mesh.surface_set_material(s, indoors(ZoneTown.material_for(worn.resource_name if worn != null else "")))
		out[String(n.name)] = mesh
	root.free()
	return out


# A material as it is indoors: the same, but with a share of the sky's light
# (its ambient light is taken down as if by a shade painted all over it). Fire
# is its own light, and is left alone.
static func indoors(material: Material) -> Material:
	var standard := material as StandardMaterial3D
	if standard == null or standard.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return material
	if not _materials.has(material):
		if _sky_share == null:
			var dim := Image.create_empty(1, 1, false, Image.FORMAT_L8)
			dim.set_pixel(0, 0, Color(SKY_SHARE, SKY_SHARE, SKY_SHARE))
			_sky_share = ImageTexture.create_from_image(dim)
		var inner := standard.duplicate() as StandardMaterial3D
		inner.resource_name = standard.resource_name
		inner.ao_enabled = true
		inner.ao_texture = _sky_share
		_materials[material] = inner
		_materials[inner] = inner
	return _materials[material]
