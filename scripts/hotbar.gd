extends CanvasLayer

const SLOT_COUNT := 10
# The two bars are windows in the kit's frame; a slot is a UISlot. The gap
# between slots, the room the frame's rail takes round them, and how far the
# bars sit from the screen's edge.
const SLOT_GAP    := 4
const FRAME_INSET := Vector2(22.0, 16.0)
const EDGE_GAP    := 10.0
# The page row above the hotbar's slots (two small buttons and the page).
const PAGE_ROW_H  := 32.0

const KEY_LABELS       := ["1","2","3","4","5","6","7","8","9","0"]
const KEY_LABELS_SPELL := ["A+1","A+2","A+3","A+4","A+5","A+6","A+7","A+8","A+9","A+0"]

var _hotkey_slots: Array          = []
var _hotkey_panel: DraggablePanel = null
var _bank_label: Label            = null

var _spell_slots: Array           = []
var _spell_panel: DraggablePanel  = null

var _tooltip_panel: PanelContainer = null
var _tooltip_label: Label         = null

var _ctx_menu: PopupMenu          = null
var _spell_menu: PopupMenu        = null
var _ctx_slot: int                = -1

var _social_win: Window           = null
var _social_label_edit: LineEdit  = null
var _social_line_edits: Array[LineEdit] = []
var _social_list: ItemList        = null
var _social_editing_id: String    = ""
var _social_pick_mode: bool       = false
var _social_status: Label         = null
var _social_save_btn: Button      = null
var _social_delete_btn: Button    = null

var _hotkey_by_skill: Dictionary  = {}
var _hotkey_by_spell: Dictionary  = {}
var _spell_bar_idx:   Dictionary  = {}

func _ready() -> void:
	_hotkey_panel = _build_hotkey_bar()
	_spell_panel  = _build_spell_bar()

	var tip := _hotkey_panel.make_tooltip()
	_tooltip_panel = tip[0]
	_tooltip_label = tip[1]

	_build_context_menu()
	_build_social_editor()

	Skills.skill_cooldown_updated.connect(_on_skill_cooldown)
	Skills.skills_changed.connect(_refresh_hotkey_slots)
	Spells.spell_cooldown_updated.connect(_on_spell_cooldown)
	Spells.global_cooldown_updated.connect(_on_global_cooldown)
	Spells.spells_changed.connect(_refresh_spell_slots)
	SocialHotkeys.bank_changed.connect(_on_bank_changed)
	SocialHotkeys.slot_changed.connect(_on_slot_changed)
	# Track 16.1 — spell bar is now a memorize bar driven by SpellBar.
	SpellBar.slot_changed.connect(func(_s): _refresh_spell_slots())
	# Track 17.1 — re-render on level-up to drop newly unlocked
	# slots' lock badges, and on memorize lifecycle to drive the
	# in-slot progress overlay.
	SpellBar.cap_changed.connect(func(_c): _refresh_spell_slots())
	Memorize.candidate_changed.connect(_on_memorize_candidate_changed)
	Memorize.memorize_started.connect(_on_memorize_started)
	Memorize.memorize_progress.connect(_on_memorize_progress)
	Memorize.memorize_cancelled.connect(_on_memorize_cancelled)
	Memorize.memorize_completed.connect(_on_memorize_completed)
	PlayerStats.level_changed.connect(func(_l): _refresh_spell_slots())

	await get_tree().process_frame
	_refresh_hotkey_slots()
	_refresh_spell_slots()

# The length of a row of all the slots, and the box a bar's contents sit in.
func _slots_length() -> float:
	return SLOT_COUNT * UISlot.SIZE + (SLOT_COUNT - 1) * SLOT_GAP

func _bar_contents(panel: DraggablePanel, vertical: bool) -> BoxContainer:
	var box: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = FRAME_INSET.x
	box.offset_top = FRAME_INSET.y
	box.offset_right = -FRAME_INSET.x
	box.offset_bottom = -FRAME_INSET.y
	box.add_theme_constant_override("separation", SLOT_GAP)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	return box

# The hotbar: a page row (ten pages of ten slots) over the row of slots, at
# the foot of the screen.
func _build_hotkey_bar() -> DraggablePanel:
	var bar_w: float = _slots_length() + FRAME_INSET.x * 2.0
	var bar_h: float = PAGE_ROW_H + SLOT_GAP + UISlot.SIZE + FRAME_INSET.y * 2.0

	var panel := DraggablePanel.new()
	panel.anchor_left   = 0.5
	panel.anchor_right  = 0.5
	panel.anchor_top    = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left   = -bar_w / 2.0
	panel.offset_right  =  bar_w / 2.0
	panel.offset_top    = -bar_h - EDGE_GAP
	panel.offset_bottom = -EDGE_GAP
	panel.theme_type_variation = &"WindowPanel"
	add_child(panel)

	var vbox := _bar_contents(panel, true)

	var page_row := HBoxContainer.new()
	page_row.custom_minimum_size.y = PAGE_ROW_H
	page_row.alignment = BoxContainer.ALIGNMENT_CENTER
	page_row.add_theme_constant_override("separation", 10)
	vbox.add_child(page_row)

	var btn_prev := Button.new()
	btn_prev.text = "<"
	btn_prev.theme_type_variation = &"SmallButton"
	btn_prev.tooltip_text = "Previous hotbar page"
	btn_prev.focus_mode = Control.FOCUS_NONE
	btn_prev.pressed.connect(func(): SocialHotkeys.switch_bank(SocialHotkeys.current_bank - 1))
	page_row.add_child(btn_prev)

	_bank_label = Label.new()
	_bank_label.theme_type_variation = &"DimLabel"
	_bank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bank_label.custom_minimum_size.x = 110
	page_row.add_child(_bank_label)

	var btn_next := Button.new()
	btn_next.text = ">"
	btn_next.theme_type_variation = &"SmallButton"
	btn_next.tooltip_text = "Next hotbar page"
	btn_next.focus_mode = Control.FOCUS_NONE
	btn_next.pressed.connect(func(): SocialHotkeys.switch_bank(SocialHotkeys.current_bank + 1))
	page_row.add_child(btn_next)

	var slot_row := HBoxContainer.new()
	slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_row.add_theme_constant_override("separation", SLOT_GAP)
	vbox.add_child(slot_row)

	for i in SLOT_COUNT:
		var slot := UISlot.new()
		slot.set_key(KEY_LABELS[i])
		slot_row.add_child(slot)
		slot.mouse_entered.connect(_on_hotkey_hover.bind(i))
		slot.mouse_exited.connect(_hide_tooltip)
		slot.gui_input.connect(_on_hotkey_input.bind(i))
		_hotkey_slots.append(slot)

	return panel

# The spell bar: the ten memorized spells in a column at the right edge.
func _build_spell_bar() -> DraggablePanel:
	var bar_w: float = UISlot.SIZE + FRAME_INSET.x * 2.0
	var bar_h: float = _slots_length() + FRAME_INSET.y * 2.0

	var panel := DraggablePanel.new()
	panel.anchor_left   = 1.0
	panel.anchor_right  = 1.0
	panel.anchor_top    = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left   = -bar_w - EDGE_GAP
	panel.offset_right  = -EDGE_GAP
	panel.offset_top    = -bar_h / 2.0
	panel.offset_bottom =  bar_h / 2.0
	panel.theme_type_variation = &"WindowPanel"
	add_child(panel)

	var box := _bar_contents(panel, true)

	for i in SLOT_COUNT:
		var slot := UISlot.new()
		slot.set_key(KEY_LABELS_SPELL[i])
		box.add_child(slot)
		slot.mouse_entered.connect(_on_spell_hover.bind(i))
		slot.mouse_exited.connect(_hide_tooltip)
		slot.gui_input.connect(_on_spell_clicked.bind(i))
		_spell_slots.append(slot)

	return panel

func _hide_tooltip() -> void:
	if _tooltip_panel:
		_tooltip_panel.visible = false

func _build_context_menu() -> void:
	_ctx_menu = PopupMenu.new()
	_ctx_menu.add_item("Assign Spell...",  0)
	# "Assign Skill..." is gone (2026-08-26): it did not work from the
	# tester's seat, and skills now assign by pickup-and-place from the
	# book's Skills tab — click the skill, click an empty slot.
	# Track 16.2 — Assign Social opens the library in pick mode (the
	# clicked slot becomes the target). Manage Socials opens the same
	# library in edit mode for create / edit / delete.
	_ctx_menu.add_item("Assign Social...", 2)
	_ctx_menu.add_item("Manage Socials...", 4)
	_ctx_menu.add_separator()
	_ctx_menu.add_item("Clear",            3)
	_ctx_menu.id_pressed.connect(_on_ctx_menu_id)
	add_child(_ctx_menu)

	_spell_menu = PopupMenu.new()
	_spell_menu.id_pressed.connect(_on_spell_assign)
	add_child(_spell_menu)


func _on_hotkey_input(event: InputEvent, slot: int) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT:
		# A carried skill (picked up from the book's Skills tab) places on an
		# empty slot and does nothing on an occupied one — and never executes
		# the slot mid-carry, or placing would fire abilities by accident.
		if SocialHotkeys.carried_skill != null:
			var sd_carry: Dictionary = SocialHotkeys.get_slot(slot)
			if sd_carry.get("type", SocialHotkeys.TYPE_EMPTY) == SocialHotkeys.TYPE_EMPTY:
				SocialHotkeys.set_slot_skill(slot, SocialHotkeys.carried_skill)
				SocialHotkeys.clear_skill_carry()
			return
		# Track 17.1 — memorize gestures only resolve through the spell
		# bar (where the cost + cast bar are enforced). Clicking the
		# hotkey bar with a candidate held just executes the slot — the
		# candidate stays staged so the player can still complete the
		# memorize on the spell bar. Assign-spell-to-hotkey is the
		# context-menu route ("Assign Spell..."), unchanged.
		SocialHotkeys.execute_slot(slot)
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		# Spell/skill slots clear on right-click directly — matches
		# the classic-MMO muscle memory. Empty and social slots open
		# the context menu so the player can assign / edit.
		var sd: Dictionary = SocialHotkeys.get_slot(slot)
		var t: String = sd.get("type", SocialHotkeys.TYPE_EMPTY)
		if t == SocialHotkeys.TYPE_SPELL or t == SocialHotkeys.TYPE_SKILL:
			SocialHotkeys.clear_slot(slot)
			return
		_ctx_slot = slot
		_ctx_menu.popup(Rect2i(int(mb.global_position.x), int(mb.global_position.y), 0, 0))

func _on_ctx_menu_id(id: int) -> void:
	match id:
		0: _open_spell_assign_menu()
		2: _open_social_library(true)
		3: SocialHotkeys.clear_slot(_ctx_slot)
		4: _open_social_library(false)

func _open_spell_assign_menu() -> void:
	var names: Array = []
	for sp in Spells.available: names.append(sp.spell_name)
	_open_assign_menu(_spell_menu, names, 0)

func _open_assign_menu(menu: PopupMenu, names: Array, ctx_item_idx: int) -> void:
	menu.clear()
	for i in names.size():
		menu.add_item(names[i], i)
	if menu.item_count == 0:
		menu.add_item("(none available)", -1)
	var r: Rect2 = _ctx_menu.get_item_rect(ctx_item_idx)
	menu.popup(Rect2i(int(_ctx_menu.position.x) + r.size.x, int(_ctx_menu.position.y), 0, 0))

func _on_spell_assign(id: int) -> void:
	if id < 0 or id >= Spells.available.size():
		return
	SocialHotkeys.set_slot_spell(_ctx_slot, Spells.available[id])

# Track 16.2 — Social/Macro library browser. One window, two panes:
#   left  — list of library entries + "New" / "Delete" + status text
#   right — label + 5 command lines + "Save"
# Two modes:
#   browse — manage entries (default; "Save" updates the entry,
#            "Delete" removes it, "New" creates a fresh draft)
#   pick   — clicking an entry assigns it to _ctx_slot and closes
#            (used by the "Assign Social..." context menu item)
func _build_social_editor() -> void:
	_social_win = Window.new()
	_social_win.title = "Social / Macro"
	_social_win.size = Vector2i(560, 340)
	_social_win.unresizable = true
	_social_win.visible = false
	_social_win.close_requested.connect(func(): _social_win.hide())
	add_child(_social_win)

	var root := HBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 12; root.offset_top = 12
	root.offset_right = -12; root.offset_bottom = -12
	root.add_theme_constant_override("separation", 10)
	_social_win.add_child(root)

	# ── Left rail: library list + actions ────────────────────────
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	root.add_child(left)

	var left_hdr := Label.new()
	left_hdr.text = "Library"
	left_hdr.add_theme_font_size_override("font_size", 12)
	left_hdr.theme_type_variation = &"TitleLabel"
	left.add_child(left_hdr)

	_social_list = ItemList.new()
	_social_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_social_list.item_selected.connect(_on_social_list_selected)
	_social_list.item_activated.connect(_on_social_list_activated)
	left.add_child(_social_list)

	var left_btns := HBoxContainer.new()
	left_btns.add_theme_constant_override("separation", 6)
	left.add_child(left_btns)

	var new_btn := Button.new()
	new_btn.text = "New social"
	new_btn.pressed.connect(_on_social_new)
	left_btns.add_child(new_btn)

	_social_delete_btn = Button.new()
	_social_delete_btn.text = "Delete"
	_social_delete_btn.add_theme_color_override("font_color", Color(0.9, 0.3, 0.3))
	_social_delete_btn.disabled = true
	_social_delete_btn.pressed.connect(_on_social_delete)
	left_btns.add_child(_social_delete_btn)

	# ── Right pane: editor ───────────────────────────────────────
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	root.add_child(right)

	_social_status = Label.new()
	_social_status.add_theme_font_size_override("font_size", 11)
	_social_status.theme_type_variation = &"TitleLabel"
	right.add_child(_social_status)

	var lbl_row := HBoxContainer.new()
	right.add_child(lbl_row)
	var lbl_hdr := Label.new()
	lbl_hdr.text = "Button Label (6 chars):"
	lbl_hdr.add_theme_font_size_override("font_size", 11)
	lbl_row.add_child(lbl_hdr)

	_social_label_edit = LineEdit.new()
	_social_label_edit.max_length = 6
	_social_label_edit.custom_minimum_size.x = 80
	lbl_row.add_child(_social_label_edit)

	var help := Label.new()
	help.text = "Commands: /say /yell /shout /group /tell name msg\n/sit  /stand  /attack\nVars: %t = target name,  %n = your name"
	help.add_theme_font_size_override("font_size", 10)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD
	right.add_child(help)

	_social_line_edits.clear()
	for i in 5:
		var row := HBoxContainer.new()
		right.add_child(row)

		var lnum := Label.new()
		lnum.text = "Line %d:" % (i + 1)
		lnum.custom_minimum_size.x = 50
		lnum.add_theme_font_size_override("font_size", 11)
		row.add_child(lnum)

		var le := LineEdit.new()
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.placeholder_text = "/say Hello!" if i == 0 else ""
		row.add_child(le)
		_social_line_edits.append(le)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 8)
	right.add_child(btn_row)

	var btn_close := Button.new()
	btn_close.text = "Close"
	btn_close.pressed.connect(func(): _social_win.hide())
	btn_row.add_child(btn_close)

	_social_save_btn = Button.new()
	_social_save_btn.text = "Save"
	_social_save_btn.pressed.connect(_on_social_save)
	btn_row.add_child(_social_save_btn)

	SocialHotkeys.library_changed.connect(_refresh_social_list)

func _open_social_library(pick_mode: bool) -> void:
	_social_pick_mode = pick_mode
	_social_editing_id = ""
	_refresh_social_list()
	_clear_social_editor()
	_update_social_status()
	_social_win.popup_centered()

func _refresh_social_list() -> void:
	if _social_list == null:
		return
	_social_list.clear()
	for entry: Dictionary in SocialHotkeys.library_list():
		_social_list.add_item(entry["label"] if entry["label"] != "" else "(unnamed)")
	if _social_list.item_count == 0:
		_social_list.add_item("(no socials yet — click 'New social')")
		_social_list.set_item_disabled(0, true)
	# Reselect the entry we were editing, if it survived a rebuild.
	if _social_editing_id != "":
		var entries: Array = SocialHotkeys.library_list()
		for i in entries.size():
			if (entries[i] as Dictionary).get("id") == _social_editing_id:
				_social_list.select(i)
				break

func _on_social_list_selected(idx: int) -> void:
	var entries: Array = SocialHotkeys.library_list()
	if idx < 0 or idx >= entries.size():
		return
	var entry: Dictionary = entries[idx]
	_social_editing_id = entry["id"]
	_social_label_edit.text = entry["label"]
	var lines: Array = entry["lines"]
	for i in 5:
		_social_line_edits[i].text = lines[i] if i < lines.size() else ""
	_social_delete_btn.disabled = false
	_update_social_status()

func _on_social_list_activated(idx: int) -> void:
	# Double-click. In pick mode, this assigns and closes. In browse
	# mode it just keeps the selection.
	if not _social_pick_mode:
		return
	var entries: Array = SocialHotkeys.library_list()
	if idx < 0 or idx >= entries.size():
		return
	var entry: Dictionary = entries[idx]
	SocialHotkeys.set_slot_social_ref(_ctx_slot, entry["id"])
	_social_win.hide()

func _on_social_new() -> void:
	_social_editing_id = ""
	_clear_social_editor()
	_social_delete_btn.disabled = true
	_social_list.deselect_all()
	_social_label_edit.grab_focus()
	_update_social_status()

func _on_social_save() -> void:
	var lbl: String = _social_label_edit.text.strip_edges()
	if lbl == "":
		lbl = "Macro"
	var lines: Array = []
	for le: LineEdit in _social_line_edits:
		lines.append(le.text)
	if _social_editing_id == "":
		# New entry. In pick mode, also assign it to the ctx slot
		# (matches the muscle memory of the old single-shot editor:
		# "create + use it now").
		_social_editing_id = SocialHotkeys.library_add(lbl, lines)
		if _social_pick_mode:
			SocialHotkeys.set_slot_social_ref(_ctx_slot, _social_editing_id)
			_social_win.hide()
			return
	else:
		SocialHotkeys.library_edit(_social_editing_id, lbl, lines)
	_update_social_status()

func _on_social_delete() -> void:
	if _social_editing_id == "":
		return
	SocialHotkeys.library_delete(_social_editing_id)
	_social_editing_id = ""
	_clear_social_editor()
	_social_delete_btn.disabled = true
	_update_social_status()

func _clear_social_editor() -> void:
	_social_label_edit.text = ""
	for le in _social_line_edits:
		le.text = ""

func _update_social_status() -> void:
	if _social_pick_mode:
		_social_status.text = "Pick a social to assign to slot %d (or create a new one)." % (_ctx_slot + 1)
	elif _social_editing_id == "":
		_social_status.text = "New social — fill in the label and lines, then Save."
	else:
		_social_status.text = "Editing — changes Save to every slot using this social."

func _refresh_hotkey_slots() -> void:
	_bank_label.text = "Page %d of %d" % [SocialHotkeys.current_bank + 1, SocialHotkeys.BANK_COUNT]
	for i in SLOT_COUNT:
		_update_hotkey_slot(i)
	_rebuild_hotkey_maps()

# A slot shows its spell's or skill's picture; a social macro, which has
# none, shows its label.
func _update_hotkey_slot(i: int) -> void:
	var sd: Dictionary = SocialHotkeys.get_slot(i)
	var slot: UISlot = _hotkey_slots[i]
	match sd["type"]:
		SocialHotkeys.TYPE_SPELL:
			var sp := _find_spell(sd["identifier"])
			slot.show_entry(sp.icon if sp else null, sd["label"])
		SocialHotkeys.TYPE_SKILL:
			var sk := _find_skill(sd["identifier"])
			slot.show_entry(sk.icon if sk else null, sd["label"])
		SocialHotkeys.TYPE_SOCIAL:
			slot.show_entry(null, sd["label"])
		_:
			slot.show_entry(null)

func _refresh_spell_slots() -> void:
	# Track 16.1 — spell bar is now a player-configurable memorize bar.
	# Each slot reads its memorized spell name from SpellBar; the auto-
	# population from Spells.available is gone (clicking a spell in the
	# book is what populates these slots now).
	_spell_bar_idx.clear()
	for i in SLOT_COUNT:
		var slot: UISlot = _spell_slots[i]
		var sp := SpellBar.get_spell(i)
		if sp != null:
			slot.show_entry(sp.icon, sp.spell_name)
			_spell_bar_idx[sp.spell_name] = i
		else:
			slot.show_entry(null)
		slot.set_picture_alpha(1.0)
		# A slot above the level cap is dimmed and says when it opens.
		var locked: bool = sp == null and not SpellBar.is_slot_unlocked(i)
		slot.set_locked("Lv %d" % SpellBar.unlock_level_for_slot(i) if locked else "")
		_style_spell_slot(i)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).keycode
	var slot_idx := -1
	match key:
		KEY_1: slot_idx = 0
		KEY_2: slot_idx = 1
		KEY_3: slot_idx = 2
		KEY_4: slot_idx = 3
		KEY_5: slot_idx = 4
		KEY_6: slot_idx = 5
		KEY_7: slot_idx = 6
		KEY_8: slot_idx = 7
		KEY_9: slot_idx = 8
		KEY_0: slot_idx = 9
	if slot_idx < 0:
		return
	if event.alt_pressed:
		# Track 16.1 — Alt+digit now casts the memorized spell in the
		# matching spell-bar slot, not the i-th spell from the
		# (defunct) auto-populated list.
		SpellBar.cast_slot(slot_idx)
	else:
		SocialHotkeys.execute_slot(slot_idx)

func _on_spell_clicked(event: InputEvent, index: int) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index == MOUSE_BUTTON_LEFT:
		# Track 17.1 — with a memorize candidate held, left-click on
		# a spell-bar slot starts a memorize cast (2 s, no mana);
		# Memorize.commit handles the sit / move checks and
		# writes the slot only on completion. Without a candidate,
		# left-click casts the already-memorized spell.
		if Memorize.candidate != null:
			Memorize.commit(index)
			return
		SpellBar.cast_slot(index)
	elif mb.button_index == MOUSE_BUTTON_RIGHT:
		# Right-click clears the memorize. Closes the user's
		# 2026-05-22 ask: "Right-click a spell on the hotbar, spell is
		# not removed."
		if SpellBar.get_slot(index) != "":
			SpellBar.clear_slot(index)

func _on_memorize_candidate_changed(_spell) -> void:
	# 17.1 — only the spell bar highlights empty slots while a
	# candidate is held; hotkey bar isn't a memorize target anymore.
	for i in SLOT_COUNT:
		_style_spell_slot(i)

func _on_memorize_started(spell: SpellData, _duration: float) -> void:
	# Paint the target slot with the candidate's picture half shown so the
	# player sees which slot is receiving the spell. The fill grows from
	# the bottom as the cast progresses.
	var index: int = Memorize.get_commit_slot()
	if index < 0 or index >= _spell_slots.size():
		return
	var slot: UISlot = _spell_slots[index]
	slot.show_entry(spell.icon, spell.spell_name)
	slot.set_picture_alpha(0.55)
	slot.set_progress(0.0)

func _on_memorize_progress(elapsed: float, total: float) -> void:
	var index: int = Memorize.get_commit_slot()
	if index < 0 or index >= _spell_slots.size():
		return
	(_spell_slots[index] as UISlot).set_progress(elapsed / total)

func _on_memorize_cancelled(_reason: String) -> void:
	# The slot was painted optimistically; restore from SpellBar.
	_clear_memorize_fill()
	_refresh_spell_slots()

func _on_memorize_completed(_spell: SpellData, _slot: int) -> void:
	# SpellBar.set_slot already fired slot_changed → _refresh_spell_slots,
	# so the picture now reflects the saved spell. Just hide the fill.
	_clear_memorize_fill()

func _clear_memorize_fill() -> void:
	for slot: UISlot in _spell_slots:
		slot.set_progress(-1.0)

# Empty spell-bar slots light up while a memorize candidate is held, so the
# player sees where to click next. Filled slots keep their normal look:
# overwriting an assigned slot is allowed but not advertised.
func _style_spell_slot(index: int) -> void:
	(_spell_slots[index] as UISlot).set_selected(
		Memorize.candidate != null and SpellBar.get_slot(index) == "")

func _on_skill_cooldown(skill_name: String, remaining: float, total: float) -> void:
	var idx: int = _hotkey_by_skill.get(skill_name, -1)
	if idx >= 0:
		_apply_cooldown(_hotkey_slots[idx], remaining, total)

func _on_spell_cooldown(spell_name: String, remaining: float, total: float) -> void:
	var shown := _overlay_for(spell_name, remaining, total)
	var hidx: int = _hotkey_by_spell.get(spell_name, -1)
	if hidx >= 0:
		_apply_cooldown(_hotkey_slots[hidx], shown[0], shown[1])
	var sidx: int = _spell_bar_idx.get(spell_name, -1)
	if sidx >= 0:
		_apply_cooldown(_spell_slots[sidx], shown[0], shown[1])

# The global cooldown greys every spell gem that is not a Bard song and not
# already under a longer cooldown of its own; the per-spell update above
# takes the longer of the two the same way, so neither can shorten the
# other's countdown. A gem under its own longer cooldown keeps that one.
func _on_global_cooldown(remaining: float, total: float) -> void:
	for spell_name in _hotkey_by_spell:
		if _gem_follows_global(String(spell_name), remaining):
			_apply_cooldown(_hotkey_slots[_hotkey_by_spell[spell_name]], remaining, total)
	for spell_name in _spell_bar_idx:
		if _gem_follows_global(String(spell_name), remaining):
			_apply_cooldown(_spell_slots[_spell_bar_idx[spell_name]], remaining, total)

func _gem_follows_global(spell_name: String, gcd_remaining: float) -> bool:
	var sp: SpellData = Spells.get_spell_by_name(spell_name)
	if sp != null and sp.is_song:
		return false
	return Spells.get_cooldown_remaining(spell_name) <= gcd_remaining

# [remaining, total] to draw for a spell's own cooldown update: its own pair,
# or the global cooldown's when that runs longer (never for a song).
func _overlay_for(spell_name: String, own_remaining: float, own_total: float) -> Array:
	var sp: SpellData = Spells.get_spell_by_name(spell_name)
	var gcd := Spells.get_global_cooldown_remaining()
	if sp != null and not sp.is_song and gcd > own_remaining:
		return [gcd, Spells.GLOBAL_COOLDOWN_SECS]
	return [own_remaining, own_total]

func _apply_cooldown(slot: UISlot, remaining: float, total: float) -> void:
	slot.set_cooldown(remaining, total)

func _on_bank_changed(_bank_idx: int) -> void:
	_refresh_hotkey_slots()

func _on_slot_changed(bank_idx: int, slot_idx: int) -> void:
	if bank_idx == SocialHotkeys.current_bank:
		_update_hotkey_slot(slot_idx)
		_rebuild_hotkey_maps()

func _rebuild_hotkey_maps() -> void:
	_hotkey_by_skill.clear()
	_hotkey_by_spell.clear()
	for i in SLOT_COUNT:
		var sd := SocialHotkeys.get_slot(i)
		match sd["type"]:
			SocialHotkeys.TYPE_SKILL:
				_hotkey_by_skill[sd["identifier"]] = i
			SocialHotkeys.TYPE_SPELL:
				_hotkey_by_spell[sd["identifier"]] = i

func _on_hotkey_hover(slot: int) -> void:
	var sd: Dictionary = SocialHotkeys.get_slot(slot)
	var text := ""
	match sd["type"]:
		SocialHotkeys.TYPE_SPELL:
			var sp := _find_spell(sd["identifier"])
			if sp:
				text = "%s\n%s\nMP: %.0f  CD: %.1fs%s" % [
					sp.spell_name, sp.description, sp.mana_cost, sp.cooldown, _range_suffix(sp)]
		SocialHotkeys.TYPE_SKILL:
			var sk := _find_skill(sd["identifier"])
			if sk:
				text = "%s\n%s\nST: %.0f  CD: %.1fs" % [sk.skill_name, sk.description, sk.stamina_cost, sk.cooldown]
		SocialHotkeys.TYPE_SOCIAL:
			var lines := sd.get("lines", []) as Array
			var preview := "\n".join(lines.filter(func(l): return l.strip_edges() != ""))
			text = "[Social] %s\n%s" % [sd["label"], preview]
	if text == "":
		_tooltip_panel.visible = false
		return
	_tooltip_label.text = text
	_show_tooltip(_hotkey_slots[slot])

# "  Range: 24 m" for a spell with a reach, "" otherwise (playtest ask
# 2026-10-07: tooltips should show the max range).
func _range_suffix(sp: SpellData) -> String:
	var rng := Spells.spell_range_text(sp)
	return ("  Range: " + rng) if rng != "" else ""

func _on_spell_hover(index: int) -> void:
	var text := ""
	var sp := SpellBar.get_spell(index)
	if sp != null:
		text = "%s\n%s\nMP: %.0f  CD: %.1fs%s" % [
			sp.spell_name, sp.description, sp.mana_cost, sp.cooldown, _range_suffix(sp)]
	elif Memorize.candidate != null:
		text = "Click to memorize %s here." % Memorize.candidate.spell_name
	if text == "":
		_tooltip_panel.visible = false
		return
	_tooltip_label.text = text
	_show_tooltip(_spell_slots[index])

# The tooltip sits clear of the slot it describes and inside the screen:
# above a hotbar slot, to the left of a spell-bar slot.
func _show_tooltip(slot: UISlot) -> void:
	_tooltip_panel.visible = true
	_tooltip_panel.reset_size()
	var tip: Vector2 = _tooltip_panel.size
	var at: Vector2 = slot.global_position
	var screen: Vector2 = slot.get_viewport_rect().size
	var pos := Vector2(at.x, at.y - tip.y - 8.0)
	if slot.get_parent() is VBoxContainer and slot in _spell_slots:
		pos = Vector2(at.x - tip.x - 8.0, at.y)
	pos.x = clampf(pos.x, 4.0, maxf(screen.x - tip.x - 4.0, 4.0))
	pos.y = clampf(pos.y, 4.0, maxf(screen.y - tip.y - 4.0, 4.0))
	_tooltip_panel.global_position = pos

func _find_spell(spell_name: String) -> SpellData:
	for sp in Spells.available:
		if sp.spell_name == spell_name:
			return sp
	return null

func _find_skill(skill_name: String) -> SkillData:
	for sk in Skills.available:
		if sk.skill_name == skill_name:
			return sk
	return null
