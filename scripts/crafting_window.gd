extends DraggablePanel

# The Tradeskills window: pick a tradeskill, read its recipes, see what one
# takes against what you carry, and combine. Opened by its key or by a
# crafting station. Crafting is not on the server yet, so Combine is an
# intent that Crafting.try_combine refuses with a line saying so; this window
# never makes or takes an item itself.
#
# The frame is scenes/crafting_window.tscn: the tradeskill picker with the
# skill's bar, the recipe list beside the chosen recipe's page, and the
# Combine button with the last answer beside it. This script fills them.

const VISIBLE_RECIPES := 8
# The recipe list's least width: the longest recipe name with its picture.
const LIST_WIDTH := 400.0
const DETAIL_WIDTH := 340.0
const NO_SKILLS := "No tradeskill is open to you."
const HINT := "Choose a recipe to see what it takes."
# A tool is carried, never used up: one is enough.
const TOOL_NOTE := "Tool, kept"

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _tradeskill_opt: OptionButton = $Frame/Body/VBox/SkillRow/Tradeskill
@onready var _skill_bar: ProgressBar = $Frame/Body/VBox/SkillRow/SkillBar
@onready var _skill_label: Label = $Frame/Body/VBox/SkillRow/Skill
@onready var _recipes: UIRowList = $Frame/Body/VBox/Split/Recipes
@onready var _detail: Control = $Frame/Body/VBox/Split/Detail
@onready var _empty: Label = $Frame/Body/VBox/Split/Detail/Pad/Empty
@onready var _page: Control = $Frame/Body/VBox/Split/Detail/Pad/VBox
@onready var _made: UISlot = $Frame/Body/VBox/Split/Detail/Pad/VBox/Head/Made
@onready var _recipe_name: Label = $Frame/Body/VBox/Split/Detail/Pad/VBox/Head/Names/RecipeName
@onready var _needs: Label = $Frame/Body/VBox/Split/Detail/Pad/VBox/Head/Names/Needs
@onready var _parts: VBoxContainer = $Frame/Body/VBox/Split/Detail/Pad/VBox/Parts/Rows
@onready var _where: Label = $Frame/Body/VBox/Split/Detail/Pad/VBox/Where
@onready var _combine_btn: Button = $Frame/Body/VBox/Footer/CombineBtn
@onready var _result_label: Label = $Frame/Body/VBox/Footer/Result

var _tradeskill_names: Array[String] = []
var _current_tradeskill: String = ""
var _filtered_recipes: Array = []
var _selected_recipe: Dictionary = {}
var _part_rows: Array[UIRow] = []
var _tooltip: PanelContainer
var _tooltip_label: Label

func _ready() -> void:
	_header.close_pressed.connect(func() -> void: visible = false)
	var tip := make_tooltip()
	_tooltip = tip[0]
	_tooltip_label = tip[1]
	_recipes.custom_minimum_size.x = LIST_WIDTH
	_recipes.set_visible_rows(VISIBLE_RECIPES)
	_recipes.row_chosen.connect(_on_recipe_chosen)
	_detail.custom_minimum_size.x = DETAIL_WIDTH
	UITheme.style_bar(_skill_bar, UITheme.C_BAR_XP, false)
	_made.mouse_entered.connect(_on_made_hover)
	_made.mouse_exited.connect(func() -> void: _tooltip.visible = false)
	_tradeskill_opt.item_selected.connect(_on_tradeskill_selected)
	_combine_btn.pressed.connect(_on_combine_pressed)
	_populate_tradeskills()
	Inventory.inventory_changed.connect(_refresh_detail)
	Crafting.skill_level_changed.connect(_on_skill_changed)
	Alignment.alignment_changed.connect(func(_tier, _score): _populate_tradeskills())
	visibility_changed.connect(_on_visibility_changed)
	fit_content(_frame)
	centre_when_first_shown()

# ── The tradeskill ───────────────────────────────────────────────────────────

func _populate_tradeskills() -> void:
	_tradeskill_names.clear()
	_tradeskill_opt.clear()
	for skill in Crafting.get_accessible_skills():
		var ts_name: String = skill.skill_name
		if RecipeDefinitions.ALL.has(ts_name):
			_tradeskill_names.append(ts_name)
			_tradeskill_opt.add_item(ts_name)
	if _tradeskill_names.is_empty():
		_current_tradeskill = ""
		_filtered_recipes = []
		_recipes.set_rows([])
		_choose_recipe({})
		_empty.text = NO_SKILLS
		_refresh_skill_label()
		return
	_empty.text = HINT
	# The tradeskill in hand stays in hand where the character still has it.
	var keep := maxi(_tradeskill_names.find(_current_tradeskill), 0)
	_tradeskill_opt.select(keep)
	_on_tradeskill_selected(keep)

func _on_tradeskill_selected(idx: int) -> void:
	if idx < 0 or idx >= _tradeskill_names.size():
		return
	_current_tradeskill = _tradeskill_names[idx]
	_result_label.text = ""
	_refresh_skill_label()
	_populate_recipes()

func _refresh_skill_label() -> void:
	var level := Crafting.get_skill_level(_current_tradeskill) if _current_tradeskill != "" else 0
	var cap := Crafting.get_skill_cap(_current_tradeskill) if _current_tradeskill != "" else 0
	_skill_label.text = "%d / %d" % [level, cap]
	_skill_bar.value = float(level) / float(cap) if cap > 0 else 0.0

# ── The recipes ──────────────────────────────────────────────────────────────

func _populate_recipes() -> void:
	_filtered_recipes = RecipeDefinitions.get_by_tradeskill(_current_tradeskill)
	_recipes.selected = -1
	_refresh_recipe_rows()
	_choose_recipe({})

# One row a recipe: what it makes, and under the name the skill it wants. A
# recipe the character has not the skill to try is drawn faint.
func _refresh_recipe_rows() -> void:
	var level := Crafting.get_skill_level(_current_tradeskill)
	var entries: Array = []
	for recipe: Dictionary in _filtered_recipes:
		var required: int = recipe.get("required_skill", 0)
		var trivial: int = recipe.get("trivial_at", 50)
		entries.append({
			"text": String(recipe.get("name", "")),
			"picture": _picture(String(recipe.get("output", ""))),
			"note": ("Skill %d, trivial at %d" % [required, trivial]) if required > 0 else ("Trivial at %d" % trivial),
			"dimmed": level < required,
		})
	_recipes.set_rows(entries)

func _on_recipe_chosen(index: int) -> void:
	if index < 0 or index >= _filtered_recipes.size():
		return
	_result_label.text = ""
	_choose_recipe(_filtered_recipes[index])

func _choose_recipe(recipe: Dictionary) -> void:
	_selected_recipe = recipe
	_combine_btn.disabled = recipe.is_empty()
	_refresh_detail()

# ── The chosen recipe's page ─────────────────────────────────────────────────

func _on_visibility_changed() -> void:
	if visible:
		_refresh_skill_label()
		_refresh_recipe_rows()
		_refresh_detail()
	else:
		_tooltip.visible = false

func _refresh_detail() -> void:
	var chosen := not _selected_recipe.is_empty()
	_empty.visible = not chosen
	_page.visible = chosen
	if not chosen:
		return
	var recipe := _selected_recipe
	var level := Crafting.get_skill_level(_current_tradeskill)
	var required: int = recipe.get("required_skill", 0)
	var trivial: int = recipe.get("trivial_at", 50)
	var output: String = recipe.get("output", "")
	var out_qty: int = recipe.get("output_qty", 1)

	_made.show_entry(_picture(output), output)
	_made.set_count(out_qty)
	_recipe_name.text = recipe.get("name", "")
	_needs.text = "Needs skill %d, trivial at %d" % [required, trivial]
	_needs.add_theme_color_override("font_color", UITheme.C_POSITIVE if level >= required else UITheme.C_NEGATIVE)

	# What it takes: each ingredient with how many are carried of how many
	# are needed, then the tool, which is carried and kept.
	var parts: Array = []
	for ing: Dictionary in recipe.get("ingredients", []):
		parts.append({"item": String(ing["item"]), "need": int(ing["qty"]), "note": ""})
	var tool: String = recipe.get("tool", "")
	if tool != "":
		parts.append({"item": tool, "need": 1, "note": TOOL_NOTE})
	while _part_rows.size() > parts.size():
		var gone: UIRow = _part_rows.pop_back()
		_parts.remove_child(gone)
		gone.queue_free()
	while _part_rows.size() < parts.size():
		var made := UIRow.new()
		# Read, not pressed: a drag on a row moves the window.
		made.mouse_filter = Control.MOUSE_FILTER_PASS
		_parts.add_child(made)
		_part_rows.append(made)
	for i in parts.size():
		var part: Dictionary = parts[i]
		var have := Crafting.count_item(part["item"])
		var need: int = part["need"]
		var row := _part_rows[i]
		row.show_row(_picture(part["item"]), part["item"], "%d / %d" % [mini(have, need), need], part["note"])
		row.set_striped(i % 2 == 1)
		row.set_right_color(UITheme.C_POSITIVE if have >= need else UITheme.C_NEGATIVE)

	var station: String = recipe.get("station", "")
	if station == "":
		_where.text = "Made anywhere."
		_where.add_theme_color_override("font_color", UITheme.C_NEUTRAL)
	else:
		var near := StationManager.nearby_station == station
		var station_name := station.replace("_", " ")
		_where.text = ("Made at the %s beside you." if near else "Made at a %s: none is near.") % station_name
		_where.add_theme_color_override("font_color", UITheme.C_POSITIVE if near else UITheme.C_NEGATIVE)

# An item's picture by its name: its own where the item file has one, else
# the icon set's, else none (the slot or row then shows the name alone).
func _picture(item_name: String) -> Texture2D:
	if item_name == "":
		return null
	var known := ItemRegistry.find_matches(item_name, 1)
	if not known.is_empty() and known[0].item_name == item_name and known[0].icon != null:
		return known[0].icon
	return Icons.item(item_name)

func _on_made_hover() -> void:
	if _selected_recipe.is_empty():
		return
	var output: String = _selected_recipe.get("output", "")
	var known := ItemRegistry.find_matches(output, 1)
	if not known.is_empty() and known[0].item_name == output:
		_tooltip_label.text = item_tooltip_text(known[0])
	else:
		_tooltip_label.text = output
	show_tooltip_beside(_tooltip, _made)

# ── Combining ────────────────────────────────────────────────────────────────

func _on_combine_pressed() -> void:
	if _selected_recipe.is_empty():
		return
	var msg := Crafting.try_combine(_selected_recipe, _current_tradeskill)
	var ok := msg.begins_with("You created")
	_result_label.text = msg
	_result_label.add_theme_color_override("font_color",
		UITheme.C_POSITIVE if ok else UITheme.C_NEGATIVE)
	CombatLog.add_line(msg, CombatLog.MsgType.INFO)
	_refresh_detail()
	_refresh_skill_label()

func _on_skill_changed(skill: String, _level: int) -> void:
	if visible and skill == _current_tradeskill:
		_refresh_skill_label()
		_refresh_recipe_rows()

# ── What the window says (the probes read these) ─────────────────────────────

func shown_tradeskills() -> PackedStringArray:
	return PackedStringArray(_tradeskill_names)

func shown_skill() -> String:
	return _skill_label.text

func recipe_count() -> int:
	return _recipes.row_count()

func recipe_text(index: int) -> String:
	var r := _recipes.row(index)
	return r.shown_text() if r != null else ""

func recipe_note(index: int) -> String:
	var r := _recipes.row(index)
	return r.shown_note() if r != null else ""

# Chooses a recipe as a left click on its row does.
func choose_recipe(index: int) -> void:
	_recipes.selected = index
	_on_recipe_chosen(index)

func shown_recipe() -> String:
	return _recipe_name.text if _page.visible else ""

func shown_needs() -> String:
	return _needs.text if _page.visible else ""

func shown_where() -> String:
	return _where.text if _page.visible else ""

# The page's rows as "name: have / need", top to bottom.
func shown_parts() -> PackedStringArray:
	var out := PackedStringArray()
	if _page.visible:
		for row in _part_rows:
			out.append("%s: %s" % [row.shown_text(), row.shown_right()])
	return out

func shown_result() -> String:
	return _result_label.text

func can_combine() -> bool:
	return not _combine_btn.disabled

func press_combine() -> void:
	_on_combine_pressed()
