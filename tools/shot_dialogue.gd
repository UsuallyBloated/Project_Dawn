extends SceneTree
# What a text looks like in the real dialogue window, and whether it fits.
# The speech panel is as tall as its text up to a limit, and a page longer
# than that has to be scrolled, which a notice should not need. Each page of
# each named dialogue tree is opened in the HUD's
# own window (no server, no character: an NPC's page shows the responses a
# character with no quests sees), measured, and saved as a picture of the
# window. Written for the town's notice board and signposts (2026-11-30).
#
# Run from a desktop session (it opens a window):
#   godot --path . -s tools/shot_dialogue.gd -- --out <dir> [--name "<tree>"]...
# Without --name it takes every sign in ZoneLayout.READABLES. A tree's name is
# its key in data/dialogue_definitions.gd ("Notice Board", "Brom").
# Files: <dir>/dialogue_<tree>_<page>.png.
#
# This cannot be a headless probe: a headless run has no real font, and its
# lines come out about twice as tall as the game's (39 px against 19), so
# every text would read as too long.
#
# Exit code 1 when a page does not fit, 2 when the HUD or a tree is missing,
# 0 otherwise.

const HUD_SCENE := "res://scenes/hud.tscn"
const WINDOW_SCRIPT := "dialogue_window.gd"
const SCREEN := Vector2i(1920, 1080)
# Pixels of backdrop kept round the window in a picture.
const PAD := 12

var _out := ""
var _names: PackedStringArray = []
var _fails := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			_out = args[i + 1]
		elif args[i] == "--name" and i + 1 < args.size():
			_names.append(args[i + 1])
	if _out == "":
		_out = OS.get_user_data_dir()
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Run this without --headless: a headless run cannot measure text.")
		quit(2)
		return
	DisplayServer.window_set_size(SCREEN)
	root.size = SCREEN
	await process_frame
	var back := ColorRect.new()
	back.color = Color(0.22, 0.26, 0.24)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	var hud := (load(HUD_SCENE) as PackedScene).instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame
	var window: Control = null
	for child in hud.get_children():
		if child is DraggablePanel:
			(child as Control).visible = false
		var s: Script = child.get_script()
		if s != null and s.resource_path.get_file() == WINDOW_SCRIPT:
			window = child
	if window == null:
		printerr("The HUD has no dialogue window.")
		quit(2)
		return
	if _names.is_empty():
		for entry in ZoneLayout.READABLES:
			_names.append(entry["name"])
	DirAccess.make_dir_recursive_absolute(_out)

	var text := window.get_node("Frame/Body/VBox/Speech/Scroll/Text") as Label
	for tree_name in _names:
		var tree: Dictionary = DialogueDefinitions.ALL.get(tree_name, {})
		if tree.is_empty():
			printerr("No dialogue tree is named \"%s\"." % tree_name)
			quit(2)
			return
		for page in tree:
			if not (tree[page] is Dictionary) or not (tree[page] as Dictionary).has("text"):
				continue
			window.call("open_for", tree_name)
			window.call("_navigate_to", page)
			# A wrapped label knows its height a frame after it knows its width.
			for i in 4:
				await process_frame
			# The speech panel grows with its text up to a limit and scrolls
			# past it: a page fits when it needs no scrolling.
			var spare: float = window.call("text_spare")
			var fits: bool = window.call("text_fits")
			print("%s  %s / %s: %d characters on %d lines, %d px to spare (window %d px tall)" % [
				"ok  " if fits else "FAIL", tree_name, page, text.text.length(), text.get_line_count(), int(spare), int(window.size.y)])
			if not fits:
				_fails += 1
			await _shoot(window, "dialogue_%s_%s.png" % [tree_name.to_lower().replace(" ", "_"), page])
	print("%d page(s) do not fit" % _fails)
	quit(1 if _fails > 0 else 0)


# Saves the part of the screen the window is drawn on.
func _shoot(window: Control, file: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var to_px := window.get_viewport_transform() * window.get_global_transform_with_canvas()
	var a: Vector2 = to_px * Vector2.ZERO
	var b: Vector2 = to_px * window.size
	var rect := Rect2i(Vector2i(a) - Vector2i(PAD, PAD), Vector2i(b - a) + Vector2i(PAD, PAD) * 2)
	rect = rect.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if rect.size.x > 0 and rect.size.y > 0:
		img = img.get_region(rect)
	var path := _out.path_join(file)
	var err := img.save_png(path)
	print("      %s %s" % ["wrote" if err == OK else "FAILED to write", path])
