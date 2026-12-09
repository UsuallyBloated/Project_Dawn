extends SceneTree
# Ground survey: prints the ground the terrain author would compose from
# data/terrain_features.toml over a map rectangle, as a grid of heights (north
# at the top, x east), without writing anything. For choosing where a cliff, a
# lake or a rock goes and at what level, before running the author.
#
#   godot --headless --path . -s tools/survey_ground.gd -- <x0> <x1> <z0> <z1> <step> [--final]
#
# Map coordinates (x east, z north), metres. Without --final the features'
# ground is shown before the mountains and their scree are laid (they come from
# the walkable edge, later), and a point outside the edge prints as #. With
# --final the ground is read from scenes/world.tscn as the author last wrote it
# (mountains, scree, lakes and rivers included): the ground a body walks on.
const Author := preload("res://tools/author_terrain.gd")
const Exporter := preload("res://tools/export_terrain.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var x0 := float(a[0]); var x1 := float(a[1]); var z0 := float(a[2]); var z1 := float(a[3]); var step := float(a[4])
	var final := a.has("--final")
	var features: Dictionary = Author.parse_features("res://data/terrain_features.toml")
	var noises: Dictionary = Author.make_noises(features)
	var terrain: Dictionary = Exporter.read_scene("res://scenes/world.tscn") if final else {}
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
			var p := Vector2(x, z)
			if final:
				var w := ZoneLayout.to_world_xz(p)
				row += "%5.0f" % Exporter.ground_at(terrain, w.x, w.y)
			elif ZoneLayout.inside(p):
				row += "%5.0f" % Author.height_at(features, noises, p, 2000.0)
			else:
				row += "    #"
			x += step
		print(row)
		z -= step
	quit(0)
