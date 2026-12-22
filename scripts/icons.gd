class_name Icons
# The picture for an item, a spell or a skill, by its name. The list is
# data/icons.json, written by tools/install_icons.py from the art folder's
# set; nothing else names an icon, so items, spells and skills carry none in
# their own data and a new set is one run of the installer. A name with no
# picture gets null and the slot shows its name, as before there were icons.

const LIST_PATH := "res://data/icons.json"
const ITEMS := "items"
const SPELLS := "spells"
const SKILLS := "skills"

static var _list: Dictionary = {}
static var _loaded: Dictionary = {}

static func item(item_name: String) -> Texture2D:
	return _icon(ITEMS, item_name)

static func spell(spell_name: String) -> Texture2D:
	return _icon(SPELLS, spell_name)

static func skill(skill_name: String) -> Texture2D:
	return _icon(SKILLS, skill_name)

# A buff's picture: a buff is named for the spell or the skill that gave it.
static func buff(buff_name: String) -> Texture2D:
	var from_spell := _icon(SPELLS, buff_name)
	return from_spell if from_spell != null else _icon(SKILLS, buff_name)

# Every name of a kind and its picture's path (the check reads this).
static func listed(kind: String) -> Dictionary:
	return _names(kind)

static func _names(kind: String) -> Dictionary:
	if _list.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIST_PATH))
		if parsed is Dictionary:
			_list = parsed
	return _list.get(kind, {})

static func _icon(kind: String, entry: String) -> Texture2D:
	var path: String = _names(kind).get(entry, "")
	if path == "":
		return null
	if not _loaded.has(path):
		_loaded[path] = load(path) as Texture2D
	return _loaded[path]
