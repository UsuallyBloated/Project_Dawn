extends SceneTree
# Every item, spell and skill has a picture, and every picture has an owner.
# The icon list (data/icons.json, written by tools/install_icons.py) is the
# only thing that names an icon, so a new item, spell or skill added without a
# picture would show as a bare name in its slot; this fails on it. It fails
# too on a listed picture whose file is missing or will not load, and on a
# listed name nothing in the game has (a renamed item leaves one behind).
#
#   godot --headless --path . -s tools/check_icons.gd

const ITEMS_DIR := "res://data/loot/items"

var _fails := 0

func _fail(what: String) -> void:
	print("FAIL  " + what)
	_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _item_names() -> PackedStringArray:
	var names := PackedStringArray()
	for file in DirAccess.get_files_at(ITEMS_DIR):
		if not file.ends_with(".tres"):
			continue
		var item := load(ITEMS_DIR.path_join(file)) as ItemData
		if item != null and item.item_name != "":
			names.append(item.item_name)
	return names

func _defined(rows: Array) -> PackedStringArray:
	var names := PackedStringArray()
	for row in rows:
		names.append(String(row["name"]))
	return names

func _check_kind(kind: String, names: PackedStringArray) -> void:
	var listed: Dictionary = Icons.listed(kind)
	var seen := 0
	for entry in names:
		if not listed.has(entry):
			_fail("%s: \"%s\" has no icon in data/icons.json" % [kind, entry])
			continue
		var path := String(listed[entry])
		if not ResourceLoader.exists(path) or not (load(path) is Texture2D):
			_fail("%s: \"%s\" names %s, which is not a picture the game can load" % [kind, entry, path])
			continue
		seen += 1
	for entry in listed:
		if not names.has(String(entry)):
			_fail("%s: the icon list names \"%s\", which the game does not have" % [kind, entry])
	print("%s  %s: %d of %d have a picture, %d listed" % [
		"ok   " if seen == names.size() and listed.size() == names.size() else "     ",
		kind, seen, names.size(), listed.size()])

func _run() -> void:
	_check_kind(Icons.ITEMS, _item_names())
	_check_kind(Icons.SPELLS, _defined(SpellDefinitions.ALL))
	_check_kind(Icons.SKILLS, _defined(SkillDefinitions.ALL))
	# The three places that hand a picture on.
	var registry: Node = root.get_node_or_null("/root/ItemRegistry")
	var spells: Node = root.get_node_or_null("/root/Spells")
	var skills: Node = root.get_node_or_null("/root/Skills")
	var found: Array = registry.call("find_matches", "Bread Loaf", 1) if registry != null else []
	var bread: ItemData = found[0] if not found.is_empty() else null
	if bread == null or bread.icon == null:
		_fail("the item registry hands out Bread Loaf with no icon")
	var smite: SpellData = spells.call("get_spell_by_name", "Smite") if spells != null else null
	if smite == null or smite.icon == null:
		_fail("Spells hands out Smite with no icon")
	var backstab: SkillData = skills.call("get_skill_by_name", "Backstab") if skills != null and skills.has_method("get_skill_by_name") else null
	if backstab == null or backstab.icon == null:
		_fail("Skills hands out Backstab with no icon")
	print("\n%s" % ("ALL OK" if _fails == 0 else "%d FAILURE(S)" % _fails))
	quit(1 if _fails > 0 else 0)
