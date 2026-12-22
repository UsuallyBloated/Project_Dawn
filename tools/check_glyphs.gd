extends SceneTree
# Every class has an emblem, every equipment slot a mark, and every mark the
# code asks for by name exists. The glyph lists (data/glyphs.json and the
# kit's pieces, both written by tools/install_glyphs.py) are the only things
# that name a glyph, so a new class or slot added without one would show a
# blank; this fails on it. It fails too on a listed picture that is missing
# or will not load, on a picture in the glyph folders nothing lists, and on
# an emblem for a class the game does not have.
#
#   godot --headless --path . -s tools/check_glyphs.gd

const GLYPH_DIR := "res://assets/ui/glyphs"
# Kit pieces the theme and the settings ask for by name.
const KIT_GLYPHS := ["row_hover", "spin_up", "spin_up_hover", "spin_down", "spin_down_hover",
	"resize_grip", "cursor_arrow", "cursor_hand"]
const SCRIPT_DIRS := ["res://scripts", "res://autoloads"]

var _fails := 0

func _fail(what: String) -> void:
	print("FAIL  " + what)
	_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	# The lists and their files.
	for kind in [Glyphs.CLASSES, Glyphs.STATUS]:
		var listed: Dictionary = Glyphs.listed(kind)
		if listed.is_empty():
			_fail("data/glyphs.json lists no %s" % kind)
		var files := {}
		for id: String in listed:
			var path: String = listed[id]
			files[path.get_file()] = true
			if not ResourceLoader.exists(path) or load(path) == null:
				_fail("%s glyph %s: %s does not load" % [kind, id, path])
		for file in DirAccess.get_files_at(GLYPH_DIR.path_join(kind)):
			if file.ends_with(".png") and not files.has(file):
				_fail("%s/%s is in the folder and not in the list" % [kind, file])

	# Classes: one emblem each, and none for a class there is not.
	var classes: Dictionary = CharacterData.CLASS_ABBREV
	for cls: String in classes:
		if Glyphs.class_emblem(cls) == null:
			_fail("class %s has no emblem" % cls)
	var ids := {}
	for cls: String in classes:
		ids[Glyphs.glyph_id(cls)] = true
	for id: String in Glyphs.listed(Glyphs.CLASSES):
		if not ids.has(id):
			_fail("emblem %s is for no class in the game" % id)
	if Glyphs.class_emblem("Paladin_Fallen") != Glyphs.class_emblem("Paladin"):
		_fail("a prestige class does not wear its base class's emblem")

	# Slots: the theme carries one mark per equipment slot.
	var kit := RimeTheme.load_kit()
	var theme := RimeTheme.build(kit)
	var equipment: Node = root.get_node("Equipment")
	for slot: String in equipment.SLOTS:
		if not theme.has_icon(slot, "SlotMark"):
			_fail("equipment slot %s has no mark in the theme" % slot)
	for piece in KIT_GLYPHS:
		if not kit["pieces"].has(piece):
			_fail("the kit has no piece %s" % piece)
		elif RimeTheme.texture(kit, piece) == null:
			_fail("kit piece %s does not load" % piece)
	for way in ["up", "down"]:
		if not theme.has_icon(way, "SpinBox") or not theme.has_icon(way + "_hover", "SpinBox"):
			_fail("the theme has no spin arrow %s" % way)

	# Every status mark the code names exists.
	var named := RegEx.create_from_string("Glyphs\\.status\\(\\s*\"([a-z_]+)\"")
	var seen := 0
	for dir: String in SCRIPT_DIRS:
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"):
				continue
			for m in named.search_all(FileAccess.get_file_as_string(dir.path_join(file))):
				seen += 1
				if Glyphs.status(m.get_string(1)) == null:
					_fail("%s asks for status mark %s, which the set does not have" % [file, m.get_string(1)])

	print("%d classes, %d slots, %d status marks listed, %d status marks named in code" % [
		classes.size(), equipment.SLOTS.size(), Glyphs.listed(Glyphs.STATUS).size(), seen])
	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
