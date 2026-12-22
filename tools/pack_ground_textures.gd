extends SceneTree

# Packs the ground's painted textures (one <name>_color.png, <name>_normal.png
# and <name>_height.png each, in the art source folder) into the two sheets the
# terrain shader reads as texture arrays: assets/textures/ground/
# ground_color.png (the height in alpha) and ground_normal.png, four tiles
# across and two down, in LAYERS' order (the layer numbers of
# assets/materials/terrain.gdshader). Follow with `--headless --import`.
#
#   godot --headless --path . -s tools/pack_ground_textures.gd -- <folder of the pngs>

const LAYERS := ["meadow_grass", "dry_grass", "forest_floor", "dirt_road", "stony_ground", "beach_sand", "cliff_rock", "snow"]
const TILE := 1024
const ACROSS := 4
const OUT := "res://assets/textures/ground"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Usage: pack_ground_textures.gd -- <folder of the pngs>")
		quit(2)
		return
	var down := int(ceil(float(LAYERS.size()) / ACROSS))
	var colour := Image.create_empty(TILE * ACROSS, TILE * down, false, Image.FORMAT_RGBA8)
	var normal := Image.create_empty(TILE * ACROSS, TILE * down, false, Image.FORMAT_RGB8)
	for i in LAYERS.size():
		var c := _read(args[0], LAYERS[i], "color", Image.FORMAT_RGBA8)
		var n := _read(args[0], LAYERS[i], "normal", Image.FORMAT_RGB8)
		var h := _read(args[0], LAYERS[i], "height", Image.FORMAT_L8)
		if c == null or n == null or h == null:
			quit(1)
			return
		var data := c.get_data()
		var heights := h.get_data()
		for p in heights.size():
			data[p * 4 + 3] = heights[p]
		c = Image.create_from_data(TILE, TILE, false, Image.FORMAT_RGBA8, data)
		var at := Vector2i(i % ACROSS, i / ACROSS) * TILE
		colour.blit_rect(c, Rect2i(0, 0, TILE, TILE), at)
		normal.blit_rect(n, Rect2i(0, 0, TILE, TILE), at)
	colour.save_png(ProjectSettings.globalize_path(OUT + "/ground_color.png"))
	normal.save_png(ProjectSettings.globalize_path(OUT + "/ground_normal.png"))
	print("Packed %d layers into %s." % [LAYERS.size(), OUT])
	quit(0)


func _read(folder: String, layer: String, what: String, format: Image.Format) -> Image:
	var path := folder.path_join("%s_%s.png" % [layer, what])
	var image := Image.load_from_file(path)
	if image == null:
		printerr("Cannot read %s." % path)
		return null
	image.convert(format)
	if image.get_size() != Vector2i(TILE, TILE):
		printerr("%s is %s, not %d a side." % [path, image.get_size(), TILE])
		return null
	return image
