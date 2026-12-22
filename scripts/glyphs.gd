class_name Glyphs
# The marks that keep their own colours whatever colour the UI is turned: one
# emblem per class and one mark per status (a pet command, a posture, food and
# water, a quest's state). The list is data/glyphs.json, written by
# tools/install_glyphs.py from the art folder's set. The marks that turn with
# the UI (an empty equipment slot's, the pointers, the spin arrows) are kit
# pieces instead and come from the theme (RimeTheme, the SlotMark icons).

const LIST_PATH := "res://data/glyphs.json"
const CLASSES := "classes"
const STATUS := "status"

static var _list: Dictionary = {}
static var _loaded: Dictionary = {}

# A class's emblem, by the class's name as the game writes it ("Shadow
# Knight"). A prestige class ("Paladin_Fallen") wears its base class's.
static func class_emblem(character_class: String) -> Texture2D:
	return _glyph(CLASSES, glyph_id(character_class.get_slice("_", 0)))

static func status(mark: String) -> Texture2D:
	return _glyph(STATUS, mark)

# A name as the set spells its ids: lower case, words joined by underscores.
static func glyph_id(display_name: String) -> String:
	return display_name.strip_edges().to_lower().replace(" ", "_")

# Every id of a kind and its picture's path (the check reads this).
static func listed(kind: String) -> Dictionary:
	if _list.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIST_PATH))
		if parsed is Dictionary:
			_list = parsed
	return _list.get(kind, {})

static func _glyph(kind: String, id: String) -> Texture2D:
	var path: String = listed(kind).get(id, "")
	if path == "":
		return null
	if not _loaded.has(path):
		_loaded[path] = load(path) as Texture2D
	return _loaded[path]
