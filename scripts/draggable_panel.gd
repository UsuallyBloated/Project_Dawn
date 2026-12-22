extends Panel
class_name DraggablePanel

# The base of every window: drag by the body, resize by the edges, and the
# stacking rule. Godot picks the control under the mouse by TREE ORDER and
# ignores z_index (checked on 4.4.1), so a window raised with z_index draws on
# top while its clicks go to whatever sits later in the tree: that was the bank
# window on 2026-10-26. So no window sets z_index; a window moves to the front
# of its siblings when it opens and when anything in it is pressed, and drawing
# and picking agree. A visible modal overlay (in MODAL_OVERLAY_GROUP) that
# shares the windows' parent stays above every window regardless; in the game
# the two there are, the disconnect notice and the question that must be
# answered first, have layers of their own over every layer of the UI
# (hud.gd, _add_above_everything), which a raise cannot reach.
# `tools/check_window_click_blocking.gd` holds the rule.

const MODAL_OVERLAY_GROUP := "modal_overlay"

# The fade (owner, 2026-12-21: "fade to a slightly darker or light blue... to
# give a little character"): a window's field runs from a lighter shade of the
# UI colour at the top to a deeper one at the bottom, drawn over the frame's
# field and under everything in the window, inset so the painted rails and
# corners stay clear. The shades are the palette's in force, so the fade
# follows the player's UI colour.
const FADE_INSET := 16.0
const FADE_TOP_ROLE := "header"
const FADE_BOTTOM_ROLE := "well"
const FADE_TOP_ALPHA := 0.55
const FADE_BOTTOM_ALPHA := 0.5

# A small HUD piece (a bar's plate, a strip of icons) is too small for the
# fade and turns it off in its scene.
@export var draws_fade := true
# A piece that is always exactly as big as what it holds (a strip of icons, a
# bar's plate) has no edges to drag: its scene turns resizing off.
@export var resizable := true

const RESIZE_MARGIN := 6
# How many frames a centred window's size is given to settle on its first
# showing: it is centred again if its fitted size changes in that time, and
# is not drawn until it is over.
const CENTRE_SETTLE_FRAMES := 3
const MIN_SIZE := Vector2(120.0, 60.0)

var _dragging := false
var _last_visible := true   # this window's own `visible`, as last seen
var _drag_offset := Vector2.ZERO
var _anchors_reset := false

var _resizing := false
# The box the window is fitted to (fit_content), and whether the player has
# since dragged an edge: their size is kept, down to what the contents need.
var _fitted: Control = null
var _fit_inset := 0.0
var _player_sized := false
var _player_moved := false
var _centre_pending := false
# The frame the window was centred on its first showing; -1 once it has
# settled or the player has moved it (see _refit).
var _centred_frame := -1
# Frames left before a window on its first showing is drawn.
var _settle_frames_left := 0
var _resize_dir := Vector2.ZERO
var _resize_start_mouse := Vector2.ZERO
var _resize_start_pos := Vector2.ZERO
var _resize_start_size := Vector2.ZERO

func _init() -> void:
	visibility_changed.connect(_on_draggable_visibility_changed)

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and not _resizing:
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
	elif what == NOTIFICATION_ENTER_TREE:
		_last_visible = visible
	elif what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _draw() -> void:
	if not draws_fade:
		return
	var r := Rect2(Vector2.ONE * FADE_INSET, size - Vector2.ONE * FADE_INSET * 2.0)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var top := Color(UITheme.palette_colour(FADE_TOP_ROLE), FADE_TOP_ALPHA)
	var bottom := Color(UITheme.palette_colour(FADE_BOTTOM_ROLE), FADE_BOTTOM_ALPHA)
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))

# A window that opens lands on top. The signal also fires when an ancestor
# shows or hides, which is not this window opening: only a change of its own
# `visible` counts. Deferred: the signal can fire while the parent is still
# adding its children, when a move is refused.
func _on_draggable_visibility_changed() -> void:
	if visible == _last_visible:
		return
	_last_visible = visible
	# Closed again before its size had settled (two presses of its key in one
	# slow frame): the place it was given came from the unsettled size, so
	# the next showing centres it afresh. A window the player has dragged has
	# no centring left to redo.
	if not visible and _settle_frames_left > 0 and _centred_frame >= 0:
		_centre_pending = true
	if visible and is_inside_tree():
		_refit()
		if _centre_pending:
			_centre_pending = false
			_centred_frame = Engine.get_process_frames()
			centre_on_screen()
			_stay_unseen_while_settling()
		raise_to_front.call_deferred()

# A window on its first showing is measured as it was while hidden, and a
# hidden window is never laid out: one with a line that wraps comes out far
# too tall for a frame (the tradeskill window twice its height, the socials
# window four times). It is not drawn until its size has settled, a few
# frames later, so nobody sees it that way.
func _stay_unseen_while_settling() -> void:
	modulate.a = 0.0
	if _settle_frames_left == 0:
		get_tree().process_frame.connect(_on_settle_frame)
	_settle_frames_left = CENTRE_SETTLE_FRAMES

func _on_settle_frame() -> void:
	_settle_frames_left -= 1
	if _settle_frames_left <= 0:
		get_tree().process_frame.disconnect(_on_settle_frame)
		modulate.a = 1.0

# To the front of the siblings, which is both the draw order and the order
# clicks are picked in; a visible modal overlay goes back above it.
func raise_to_front() -> void:
	if not is_inside_tree():
		return
	move_to_front()
	for overlay in get_tree().get_nodes_in_group(MODAL_OVERLAY_GROUP):
		if overlay is CanvasItem and overlay.visible and overlay.get_parent() == get_parent():
			overlay.move_to_front()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not _dragging and not _resizing:
		_update_cursor(_get_resize_dir(event.position))

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var dir := _get_resize_dir(event.position)
			if dir != Vector2.ZERO:
				_start_resize(dir)
			else:
				_start_drag()
		else:
			_stop_interaction()

func _input(event: InputEvent) -> void:
	# A press on this window or on anything in it (a button, a cell, the chat
	# line) brings it to the front. It lives here and not in _gui_input because
	# a child control takes the press before the window's own input sees it.
	if event is InputEventMouseButton and event.pressed:
		var hovered := get_viewport().gui_get_hovered_control()
		if hovered != null and (hovered == self or is_ancestor_of(hovered)):
			raise_to_front()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_stop_interaction()
		return
	if not _dragging and not _resizing:
		return
	if event is InputEventMouseMotion:
		if _dragging:
			_do_drag()
		elif _resizing:
			_do_resize()

func _stop_interaction() -> void:
	_dragging = false
	_resizing = false
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)

func _get_resize_dir(mouse_local: Vector2) -> Vector2:
	var dir := Vector2.ZERO
	if not resizable:
		return dir
	if mouse_local.x < RESIZE_MARGIN:
		dir.x = -1
	elif mouse_local.x > size.x - RESIZE_MARGIN:
		dir.x = 1
	if mouse_local.y < RESIZE_MARGIN:
		dir.y = -1
	elif mouse_local.y > size.y - RESIZE_MARGIN:
		dir.y = 1
	return dir

func _update_cursor(dir: Vector2) -> void:
	if dir.x != 0 and dir.y != 0:
		DisplayServer.cursor_set_shape(
			DisplayServer.CURSOR_FDIAGSIZE if dir.x == dir.y else DisplayServer.CURSOR_BDIAGSIZE
		)
	elif dir.x != 0:
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_HSIZE)
	elif dir.y != 0:
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_VSIZE)
	else:
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)

func _ensure_anchors_reset() -> void:
	if _anchors_reset:
		return
	_anchors_reset = true
	var abs_pos := global_position
	var abs_size := size
	anchor_left = 0.0; anchor_top = 0.0; anchor_right = 0.0; anchor_bottom = 0.0
	offset_left = abs_pos.x; offset_top = abs_pos.y
	offset_right = abs_pos.x + abs_size.x; offset_bottom = abs_pos.y + abs_size.y

func _start_drag() -> void:
	_ensure_anchors_reset()
	_centred_frame = -1
	_dragging = true
	_drag_offset = get_global_mouse_position() - global_position

func _start_resize(dir: Vector2) -> void:
	_ensure_anchors_reset()
	_resizing = true
	_resize_dir = dir
	_resize_start_mouse = get_global_mouse_position()
	_resize_start_pos = global_position
	_resize_start_size = size
	_update_cursor(dir)

# True once the player has dragged the window: whoever places it by rule
# (the pet's plate under the group's) leaves it where the player put it.
func moved_by_player() -> bool:
	return _player_moved

func _do_drag() -> void:
	_player_moved = true
	var new_pos := get_global_mouse_position() - _drag_offset
	var vp := get_viewport_rect().size
	new_pos.x = clampf(new_pos.x, 0.0, vp.x - size.x)
	new_pos.y = clampf(new_pos.y, 0.0, vp.y - size.y)
	position = new_pos

# Starts a resize by the bottom right corner (a ResizeGrip's press): the mouse
# then sizes the window until its button is let go, as from an edge.
func resize_from_corner() -> void:
	if resizable:
		_start_resize(Vector2.ONE)

func _do_resize() -> void:
	_player_sized = true
	var delta := get_global_mouse_position() - _resize_start_mouse
	var vp := get_viewport_rect().size
	var new_pos := _resize_start_pos
	var new_size := _resize_start_size
	# Never smaller than what the window holds. The engine holds a control to
	# that size anyway; worked out here too, a window sized from its left or
	# top edge stops with its far edge where it was (measured against
	# MIN_SIZE alone, the place went on moving after the size had stopped,
	# and the window slid across the screen).
	var least := MIN_SIZE.max(get_combined_minimum_size())

	if _resize_dir.x == -1:
		new_size.x = maxf(least.x, _resize_start_size.x - delta.x)
		new_pos.x = _resize_start_pos.x + (_resize_start_size.x - new_size.x)
	elif _resize_dir.x == 1:
		new_size.x = maxf(least.x, _resize_start_size.x + delta.x)

	if _resize_dir.y == -1:
		new_size.y = maxf(least.y, _resize_start_size.y - delta.y)
		new_pos.y = _resize_start_pos.y + (_resize_start_size.y - new_size.y)
	elif _resize_dir.y == 1:
		new_size.y = maxf(least.y, _resize_start_size.y + delta.y)

	new_pos.x = clampf(new_pos.x, 0.0, vp.x - MIN_SIZE.x)
	new_pos.y = clampf(new_pos.y, 0.0, vp.y - MIN_SIZE.y)
	new_size.x = minf(new_size.x, vp.x - new_pos.x)
	new_size.y = minf(new_size.y, vp.y - new_pos.y)

	position = new_pos
	size = new_size

# ── Unified window helpers ────────────────────────────────────────────────────

# The kit's frame: a window's title rail sits FRAME_INSET inside its edge, and
# its body a little further in, clear of the frame's own rail.
const FRAME_INSET := 15.0
const BODY_INSET := 9.0
# A small HUD plate (the HudPlate frame): what it holds sits this far inside
# its edge on every side, clear of the plate's rail.
const PLATE_INSET := 13.0
# The widest a tooltip's lines run before they wrap.
const TOOLTIP_WRAP_WIDTH := 320.0

# Sizes the window to what it holds, and keeps it so: `content` is the box
# that fills the window but for the frame's inset. Some controls only know
# their full size a frame after they are built (a drop-down list's widest
# entry), and a hidden window is told of no change at all, so the fit is
# taken again whenever the content's needs change and whenever the window is
# shown. The player can drag the window larger, never smaller than its
# contents; a window they have not resized is exactly as large as it needs.
# `inset` is the room kept round the content on every side: the kit frame's
# for a window, less for a small plate, none for a strip with no frame.
func fit_content(content: Control, inset: float = FRAME_INSET) -> void:
	_fit_inset = inset
	if _fitted == null:
		_fitted = content
		content.minimum_size_changed.connect(_refit)
	_refit()

func _refit() -> void:
	if _fitted == null:
		return
	var needs := _fitted.get_combined_minimum_size() + Vector2.ONE * _fit_inset * 2.0
	custom_minimum_size = needs
	size = size.max(needs) if _player_sized else needs
	# A window's true size can come a frame after it is first shown (a line
	# that wraps is measured at the width the layout gives it, which a hidden
	# window never had). Centred on the size it had at that moment, such a
	# window stood off the middle, or off the top of the screen. So the
	# centring is taken again while the size settles, and never after.
	if _centred_frame >= 0:
		if Engine.get_process_frames() - _centred_frame <= CENTRE_SETTLE_FRAMES:
			centre_on_screen()
		else:
			_centred_frame = -1

# Puts the window in the middle of the screen.
func centre_on_screen() -> void:
	position = ((get_viewport_rect().size - size) * 0.5).round()

# For a window that starts hidden: the first time it is shown, however that
# comes about, it opens in the middle of the screen at its fitted size. From
# then on it stays where the player leaves it.
func centre_when_first_shown() -> void:
	_centre_pending = true

# Shows the window's tooltip beside `anchor`: to its right, or to its left
# where the screen ends, and never off the screen.
func show_tooltip_beside(tip: Control, anchor: Control) -> void:
	wrap_tooltip(tip)
	tip.visible = true
	tip.reset_size()
	var screen: Vector2 = get_viewport_rect().size
	var at: Rect2 = anchor.get_global_rect()
	var pos := Vector2(at.end.x + 8.0, at.position.y)
	if pos.x + tip.size.x > screen.x - 4.0:
		pos.x = at.position.x - tip.size.x - 8.0
	pos.x = clampf(pos.x, 4.0, maxf(screen.x - tip.size.x - 4.0, 4.0))
	pos.y = clampf(pos.y, 4.0, maxf(screen.y - tip.size.y - 4.0, 4.0))
	tip.global_position = pos

# Breaks a tooltip's long lines (an item's or a spell's description) at
# TOOLTIP_WRAP_WIDTH, between words; a short tooltip stays as narrow as its
# words. Call it once the text is set and before the tooltip is sized. The
# breaks go into the text itself: a label that wraps its own text learns its
# height a frame after its width, and a tooltip is placed from its size the
# moment it is shown, so the first long tooltip after a short one stood four
# times too tall.
static func wrap_tooltip(tip: Control) -> void:
	var label := tip.get_child(0) as Label if tip.get_child_count() > 0 else null
	if label == null:
		return
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var lines := PackedStringArray()
	for line in label.text.split("\n"):
		lines.append_array(_wrapped_line(line, font, font_size))
	label.text = "\n".join(lines)

# One line of a tooltip as the lines it takes at TOOLTIP_WRAP_WIDTH. A single
# word wider than that keeps a line to itself.
static func _wrapped_line(line: String, font: Font, font_size: int) -> PackedStringArray:
	var out := PackedStringArray()
	if _line_width(line, font, font_size) <= TOOLTIP_WRAP_WIDTH:
		out.append(line)
		return out
	var current := ""
	for word in line.split(" "):
		var longer := word if current == "" else current + " " + word
		if current != "" and _line_width(longer, font, font_size) > TOOLTIP_WRAP_WIDTH:
			out.append(current)
			current = word
		else:
			current = longer
	out.append(current)
	return out

static func _line_width(text: String, font: Font, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x

func setup(pos: Vector2, sz: Vector2, min_sz: Vector2 = MIN_SIZE) -> void:
	anchor_left = 0.0; anchor_top = 0.0; anchor_right = 0.0; anchor_bottom = 0.0
	position = pos
	size = sz
	custom_minimum_size = min_sz

# The window's look. With no arguments it is the theme's WindowPanel (the
# brass band on walnut); a caller with colours of its own (the HUD's bars,
# the buff bars, a chat window's tint) keeps a style box built from them.
func apply_style(bg: Color = UITheme.C_WINDOW_BG,
				 border: Color = UITheme.C_GOLDEN_BORDER) -> void:
	if bg == UITheme.C_WINDOW_BG and border == UITheme.C_GOLDEN_BORDER:
		theme_type_variation = &"WindowPanel"
		return
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	add_theme_stylebox_override("panel", s)

# Public API: build a standard tooltip panel attached as a child. Returns [Panel, Label].
func make_tooltip() -> Array:
	var panel := PanelContainer.new()
	panel.visible = false
	# A tooltip is only looked at: it never takes the mouse, or one that lies
	# over the thing it describes would take the mouse from it (the thing
	# then hides the tooltip, and the two flicker).
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 20
	panel.theme_type_variation = &"Tooltip"
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 14)
	panel.add_child(label)
	add_child(panel)
	return [panel, label]

# What an item's tooltip says, the same in every window that shows items: its
# name, what it is, its description and its stats; `hint` is a last line
# saying what a click does where the item sits.
func item_tooltip_text(item: ItemData, hint: String = "") -> String:
	var lines: Array[String] = [item.item_name]
	if item.type == ItemData.Type.BAG:
		lines.append("%d slot bag" % item.bag_num_slots)
	if item.description != "":
		lines.append(item.description)
	_append_stat_lines(item, lines)
	if hint != "":
		lines.append(hint)
	return "\n".join(lines)

func _append_stat_lines(item: ItemData, lines: Array) -> void:
	# EverQuest showed the tag at the top of the item: it vanishes thirty
	# minutes after its owner logs out.
	if item.no_rent:
		lines.append("NO RENT")
	if item.no_drop:
		lines.append("NO DROP")
	if item.type == ItemData.Type.WEAPON:
		lines.append("Damage: %d–%d   Delay: %.1fs" % [
			item.weapon_damage_min, item.weapon_damage_max, item.weapon_delay])
		if item.weapon_skill != "":
			lines.append("Skill: %s" % item.weapon_skill.capitalize().replace("_", " "))
		if item.proc_chance > 0.0 and item.proc_damage > 0:
			lines.append("%s: %d%% chance / %d dmg" % [
				item.proc_name if item.proc_name != "" else "Proc",
				int(item.proc_chance * 100), item.proc_damage])
	if item.type == ItemData.Type.AMMO:
		lines.append("Ammunition: worn in the ammo slot, one per shot")
	if item.bonus_armor > 0:
		lines.append("Armor: +%d" % item.bonus_armor)
	var checks := [
		["bonus_strength", "STR"], ["bonus_dexterity", "DEX"], ["bonus_agility", "AGI"],
		["bonus_intelligence", "INT"], ["bonus_wisdom", "WIS"], ["bonus_charisma", "CHA"],
		["bonus_constitution", "CON"], ["bonus_max_hp", "Max HP"],
		["bonus_max_mp", "Max MP"], ["bonus_max_stamina", "Max ST"],
	]
	for pair in checks:
		var val = item.get(pair[0])
		if val != 0:
			lines.append(("%s +%s" if val > 0 else "%s %s") % [pair[1], val])
	if item.heal_on_use > 0.0:
		lines.append("Use: Restores %d HP" % int(item.heal_on_use))
	if item.mp_on_use > 0.0:
		lines.append("Use: Restores %d MP" % int(item.mp_on_use))
	# Food and water the EQ way (docs/design/food_and_water.md): an item's
	# `food_duration` is how long it feeds you for, not a buff. Named by EQ's
	# tiers, with the real minutes alongside.
	if item.is_food and item.food_duration > 0.0:
		lines.append("Food: %s (%d min)" % [_food_tier_name(item.food_duration, true), int(item.food_duration / 60.0)])
	if item.is_drink and item.food_duration > 0.0:
		lines.append("Drink: %s (%d min)" % [_food_tier_name(item.food_duration, false), int(item.food_duration / 60.0)])

# EQ's size names, by `food_duration` in seconds (one EQ unit is 144 s): a
# snack is up to 5 units, a meal 6 to 20, a hearty meal 21 to 30, a banquet 31
# to 40, a feast 41 to 50, an enduring meal 51 to 60, a miraculous meal beyond.
static func _food_tier_name(duration_secs: float, is_food: bool) -> String:
	var units := duration_secs / 144.0
	if units <= 5.0:
		return "a snack" if is_food else "a whistle wetter"
	if units <= 20.0:
		return "a meal" if is_food else "a drink"
	if units <= 30.0:
		return "a hearty meal" if is_food else "a refreshing drink"
	if units <= 40.0:
		return "a banquet" if is_food else "a lasting drink"
	if units <= 50.0:
		return "a feast" if is_food else "a flowing drink"
	if units <= 60.0:
		return "an enduring meal" if is_food else "an enduring drink"
	return "a miraculous meal" if is_food else "a miraculous drink"

func _find_meta_child(parent: Node, meta_key: String) -> Node:
	for child in parent.get_children():
		if child.has_meta(meta_key):
			return child
	return null
