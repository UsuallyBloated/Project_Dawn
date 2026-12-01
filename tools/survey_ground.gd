extends SceneTree
# Ground survey: prints the ground the terrain author would compose from
# data/terrain_features.toml over a map rectangle, as a grid of heights (north
# at the top, x east), without writing anything. For choosing where a cliff, a
# lake or a rock goes and at what level, before running the author.
#
#   godot --headless --path . -s tools/survey_ground.gd -- <x0> <x1> <z0> <z1> <step>
#
# Map coordinates (x east, z north), metres.
const Author := preload("res://tools/author_terrain.gd")
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var x0 := float(a[0]); var x1 := float(a[1]); var z0 := float(a[2]); var z1 := float(a[3]); var step := float(a[4])
	var features: Dictionary = Author.parse_features("res://data/terrain_features.toml")
	var noises: Dictionary = Author.make_noises(features)
	var header := "  z/x  "
	var x := x0
	while x <= x1:
		header += "%5d" % int(x)
		x += step
	print(header)
	var z := z1
	while z >= z0:
		var row := "%6d " % int(z)
		x = x0
		while x <= x1:
			row += "%5.0f" % Author.height_at(features, noises, Vector2(x, z), 2000.0)
			x += step
		print(row)
		z -= step
	quit(0)
