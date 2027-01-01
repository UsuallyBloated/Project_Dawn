extends SceneTree
# Headless probe for what lies over the world without being a window: the
# notices above the hotbar, the clock, the death view, the banner for a new
# level, the questions (a resurrection offer, the drop and destroy confirms),
# the disconnect notice, and the item or skill that rides the mouse. With the
# real HUD on a level 14 Human Cleric and no server it checks:
#   - no notice shows until its state is true; each says its line under its
#     own mark and goes when the state ends; they stack in one order; none
#     takes a click;
#   - the clock reads the game's time, wears the sun by day and the moon by
#     night, and takes no clicks;
#   - the death view comes up when the hit points reach zero, on a layer
#     under the HUD, counts down to the return, takes no clicks, and goes
#     once the player is back;
#   - the banner shows for a level gained and not for a level lost or merely
#     applied (the old one cheered "LEVEL UP!" after a death took a level);
#   - a resurrection offer names the caster and the share, is an ordinary
#     window that Escape does not answer, and goes if its corpse does;
#   - the drop question dims the whole screen, so a click anywhere lands on
#     it and not on the world; a second ask while it is up changes nothing;
#     Escape answers no; the keyboard opens nothing behind it; a world tap
#     straight after it closes is ignored; the connection ending takes it
#     down; the trash asks its own question the same way;
#   - the disconnect notice says why under the window's own title rail, with
#     no line under 14 px;
#   - an item in hand and a carried skill each ride the mouse as a slot that
#     takes no clicks, and are gone with an empty hand.
# What they look like is tools/shot_windows.gd --overlays.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_overlays.gd

const HUD_SCENE := "res://scenes/hud.tscn"
const SCREEN := Vector2i(1920, 1080)
const WATCHDOG_SECS := 60.0
const BREAD := "res://data/loot/items/bread_loaf.tres"
const SWORD := "res://data/loot/items/iron_short_sword.tres"
# The layers the question must lie between: over the GM's Test Panel, under
# what the mouse carries.
const TEST_PANEL_LAYER := 10
const HELD_LAYER := 100
# A body's bag as the loot window reads it (RemoteLootBag's fields).
const FAKE_BAG := """
extends Node
signal items_changed
var items: Array = []
var coin_platinum := 0
var coin_gold := 0
var coin_silver := 0
var coin_copper := 0
var bag_id := 9001
var creature_name := "Gnoll Raider"
func has_coins() -> bool:
	return false
"""
const SMALLEST_TEXT := 14
# Open ground: a point no HUD piece covers.
const CLEAR := Vector2(1500.0, 700.0)

var _fails := 0

func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["OK     " if ok else "FAILED ", what])
	if not ok:
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SECS).timeout.connect(func() -> void:
		print("FAILED  the probe did not finish within %d s" % WATCHDOG_SECS)
		quit(1))

func _piece(hud: Node, file: String) -> Node:
	for child in _hud_pieces(hud):
		var s := child.get_script() as Script
		if s != null and s.resource_path.get_file() == file:
			return child
	return null

# The HUD's pieces: its children, and the children of a bare layer it holds
# (the disconnect notice and the modal question each have one).
static func _hud_pieces(hud: Node) -> Array:
	var found: Array = []
	for child in hud.get_children():
		if child is CanvasLayer and child.get_script() == null:
			found.append_array(child.get_children())
		else:
			found.append(child)
	return found

func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressed
		root.push_input(ev)

# What the mouse is over at `p`, in canvas coordinates (the headless window
# is 64 px square, so a window-space event would land outside every panel).
func _hover(p: Vector2) -> Control:
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	root.push_input(mv, true)
	return root.gui_get_hovered_control()

# A left click at `p`: the mouse moved there, pressed and let go.
func _click(p: Vector2) -> void:
	_hover(p)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = p
		ev.global_position = p
		root.push_input(ev, true)

# Every Control under `node` that would take a click.
func _click_takers(node: Node, found: Array) -> void:
	if node is Control and (node as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
		found.append(node)
	for child in node.get_children():
		_click_takers(child, found)

func _small_text(node: Node, found: Array) -> void:
	if node is Label and (node as Label).text != "" and (node as Label).get_theme_font_size("font_size") < SMALLEST_TEXT:
		found.append("%s at %d px" % [node.name, (node as Label).get_theme_font_size("font_size")])
	for child in node.get_children():
		_small_text(child, found)

func _run() -> void:
	await process_frame
	root.size = SCREEN
	var stats: Node = root.get_node("/root/PlayerStats")
	var net: Node = root.get_node("/root/Net")
	var inv: Node = root.get_node("/root/Inventory")
	var death_book: Node = root.get_node("/root/PlayerDeath")
	var clock_book: Node = root.get_node("/root/TimeOfDay")
	stats.player_name = "Sigrid"
	stats.call("apply_character", "Human", "Cleric", 14)
	var hud: CanvasLayer = (load(HUD_SCENE) as PackedScene).instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame
	# The HUD's own per-frame work would cancel a camp count for want of a
	# seated body; every handler here is called by hand.
	hud.set_process(false)

	# ── The notices ──────────────────────────────────────────────────────────
	var notices: Node = _piece(hud, "hud_notices.gd")
	_check(notices != null, "the HUD holds the notices")
	if notices != null:
		_check(notices.call("showing").is_empty(), "nothing is true, so no notice shows (%s)" % [notices.call("showing")])
		hud.call("_on_encumbrance_changed", 71.5, 62.0)
		_check(notices.call("shown", &"weight") == "Encumbered  71.5 / 62.0" and notices.call("shown_mark", &"weight") == "encumbered",
			"over capacity reads Encumbered under its mark (\"%s\", %s)" % [notices.call("shown", &"weight"), notices.call("shown_mark", &"weight")])
		hud.call("_on_encumbrance_changed", 130.0, 62.0)
		_check(String(notices.call("shown", &"weight")).begins_with("Overloaded") and notices.call("shown_mark", &"weight") == "overloaded",
			"twice capacity reads Overloaded under its mark (\"%s\")" % notices.call("shown", &"weight"))
		hud.call("_on_encumbrance_changed", 40.0, 62.0)
		_check(notices.call("shown", &"weight") == "", "under capacity the weight notice is gone")

		hud.call("_on_flight_changed", true, 25.0)
		_check(notices.call("shown", &"flight") == "Flying 25 m/s", "a flight says its speed (\"%s\")" % notices.call("shown", &"flight"))
		var states: Dictionary = load("res://scripts/player.gd").get_script_constant_map()["PlayerState"]
		hud.call("_on_player_state_changed", states["SITTING"])
		_check(notices.call("shown", &"posture") == "Resting", "a seated body reads Resting (\"%s\")" % notices.call("shown", &"posture"))
		hud.call("_on_world_camp_update", 27, true)
		_check(notices.call("shown", &"camp") == "Making camp: 27", "a camp counts down (\"%s\")" % notices.call("shown", &"camp"))
		hud.call("_on_encumbrance_changed", 71.5, 62.0)
		await process_frame
		await process_frame
		_check(notices.call("showing") == notices.get("ORDER"), "all four show in the one order (%s)" % [notices.call("showing")])
		var last_y := -1.0
		var in_order := true
		for plate in notices.get_children():
			if (plate as Control).visible:
				in_order = in_order and (plate as Control).global_position.y > last_y
				last_y = (plate as Control).global_position.y
		_check(in_order, "the plates stand one under another in that order")
		var takers: Array = []
		_click_takers(notices, takers)
		_check(takers.is_empty(), "no notice takes a click (%d controls would)" % takers.size())
		_check(_hover(notices.get_global_rect().get_center()) == null, "the world under the notices is still the world's to click")

		hud.call("_on_camp_disconnected", "a test")
		_check(notices.call("shown", &"camp") == "", "a dead connection ends the camp notice")
		hud.call("_on_world_camp_update", 12, true)
		hud.call("_on_world_camp_update", 0, false)
		_check(notices.call("shown", &"camp") == "", "the server calling the camp off ends its notice")
		hud.call("_on_flight_changed", false, 0.0)
		hud.call("_on_player_state_changed", states["NORMAL"] if states.has("NORMAL") else -1)
		hud.call("_on_encumbrance_changed", 0.0, 62.0)
		_check(notices.call("showing").is_empty(), "every state over, no notice is left (%s)" % [notices.call("showing")])

	# ── The clock ────────────────────────────────────────────────────────────
	var clock: Node = _piece(hud, "hud_clock.gd")
	_check(clock != null, "the HUD holds the clock")
	if clock != null:
		clock_book.set("time_of_day", 12.5 / 24.0)
		clock.call("_refresh")
		_check(clock.call("shown_time") == clock_book.call("get_time_string") and not clock.call("shows_moon"),
			"at midday the clock reads the game's time under the sun (%s)" % clock.call("shown_time"))
		clock_book.set("time_of_day", 23.0 / 24.0)
		clock.call("_refresh")
		_check(clock.call("shown_time") == "23:00" and clock.call("shows_moon"), "at 23:00 it wears the moon (%s)" % clock.call("shown_time"))
		var takers: Array = []
		_click_takers(clock, takers)
		_check(takers.is_empty(), "the clock takes no clicks")
		clock_book.set("time_of_day", 8.0 / 24.0)

	# ── A new level ──────────────────────────────────────────────────────────
	var banner: CanvasLayer = load("res://scripts/levelup_popup.gd").new()
	root.add_child(banner)
	await process_frame
	stats.level_changed.emit(14)
	_check(banner.call("shown_title") == "", "the level merely applied again shows no banner")
	stats.level_changed.emit(15)
	_check(banner.call("shown_title") == "Level 15", "a level gained shows it (\"%s\")" % banner.call("shown_title"))
	banner.call("_process", 4.0)
	_check(banner.call("shown_title") == "", "the banner goes after its time")
	stats.level_changed.emit(14)
	_check(banner.call("shown_title") == "", "a level lost to a death shows no banner")
	stats.level_changed.emit(15)
	_check(banner.call("shown_title") == "Level 15", "the level won back shows it again")
	var takers: Array = []
	_click_takers(banner, takers)
	_check(takers.is_empty(), "the banner takes no clicks")
	banner.queue_free()

	# ── A resurrection offer ─────────────────────────────────────────────────
	var offer: Control = hud.get("_res_prompt")
	_check(offer != null and not offer.visible, "no offer shows until one is made")
	hud.call("_on_world_resurrect_offer", 555, "Orm", 75)
	await process_frame
	await process_frame
	_check(offer.visible and offer.call("shown_title") == "Resurrection" and offer.call("shown_text") == "Orm offers to resurrect you.",
		"an offer names its caster (\"%s\")" % offer.call("shown_text"))
	_check("75%" in String(offer.call("shown_note")) and offer.call("shown_answers") == ["Accept", "Decline"],
		"and the share that comes back, with Accept and Decline (\"%s\", %s)" % [offer.call("shown_note"), offer.call("shown_answers")])
	var screen := Rect2(Vector2.ZERO, Vector2(SCREEN))
	_check(screen.encloses(offer.get_global_rect()), "the offer opens on the screen (%s)" % offer.get_global_rect())
	_check(_hover(CLEAR) == null, "an offer is no modal question: the world beside it is still the world's")
	_key(KEY_ESCAPE)
	await process_frame
	_check(offer.visible, "Escape does not answer an offer")
	var options: Control = _piece(hud, "options_screen.gd")
	if options != null:
		options.visible = false
	net.world_entity_despawn.emit(555)
	_check(offer.visible and hud.get("_res_corpse_id") == 555, "the offer stands when its corpse goes out of sight")
	hud.call("_on_world_resurrect_offer", 556, "Orm", 50)
	_check(offer.visible and hud.get("_res_corpse_id") == 556 and "50%" in String(offer.call("shown_note")), "a later offer takes its place")
	offer.call("answer", false)
	_check(not offer.visible and hud.get("_res_corpse_id") == -1, "an answer closes the offer and forgets the corpse")

	# ── The question that must be answered first ─────────────────────────────
	var modal: Control = _piece(hud, "modal_prompt.gd")
	var bread := load(BREAD) as ItemData
	_check(modal != null and get_first_node_in_group("modal_prompt") == modal, "the HUD holds the modal prompt, findable by its group")
	if modal != null:
		var question: Control = modal.call("question")
		inv.cursor_slot = {"item": bread, "count": 3}
		inv.call("request_ground_drop")
		await process_frame
		await process_frame
		_check(modal.call("is_asking") and question.call("shown_text") == "Drop 3 x Bread Loaf on the ground?",
			"a world click while holding asks the drop question (\"%s\")" % question.call("shown_text"))
		_check(question.call("shown_answers") == ["Drop", "Keep"] and question.call("shown_note") != "",
			"with Drop and Keep and what a drop means (%s, \"%s\")" % [question.call("shown_answers"), question.call("shown_note")])
		_check(modal.get_global_rect() == screen, "the dim fills the screen (%s)" % modal.get_global_rect())
		var hovered := _hover(CLEAR)
		_check(hovered == modal, "a click on open ground lands on the dim, not the world (%s)" % hovered)
		var middle := (question.get_global_rect().get_center() - Vector2(SCREEN) * 0.5).length()
		_check(middle < 2.0, "the question is in the middle of the screen (%.1f px off)" % middle)
		inv.cursor_slot = {"item": bread, "count": 9}
		inv.call("request_ground_drop")
		_check(question.call("shown_text") == "Drop 3 x Bread Loaf on the ground?", "a second ask while it is up changes nothing")
		inv.cursor_slot = {"item": bread, "count": 3}

		# The keyboard opens nothing behind it; Escape answers no.
		# The inventory is a column of the Character window.
		var bag_window: Control = hud.get("character_window")
		var carried: Node = bag_window.call("inventory")
		var open_key: InputEvent = InputMap.action_get_events("toggle_inventory")[0] if InputMap.has_action("toggle_inventory") and not InputMap.action_get_events("toggle_inventory").is_empty() else null
		if open_key is InputEventKey:
			var code: Key = (open_key as InputEventKey).physical_keycode if (open_key as InputEventKey).keycode == KEY_NONE else (open_key as InputEventKey).keycode
			_key(code)
			await process_frame
			_check(not bag_window.visible, "with a question up, the inventory key opens nothing")
		_key(KEY_ESCAPE)
		await process_frame
		_check(not modal.call("is_asking") and inv.cursor_slot != null and inv.cursor_slot["count"] == 3,
			"Escape answers no: the question goes and the item stays in hand")
		_check(options == null or not options.visible, "that Escape was the question's alone (the options window stayed shut)")
		inv.call("request_ground_drop")
		_check(not modal.call("is_asking"), "a world tap straight after the question closes is ignored")
		await create_timer(0.5).timeout
		inv.call("request_ground_drop")
		_check(modal.call("is_asking"), "half a second later the question can be asked again")

		# A window opened while it is up stays beneath it.
		var bank: Control = _piece(hud, "bank_window.gd")
		if bank != null:
			bank.visible = true
			await process_frame
			await process_frame
			var over_bank := _hover(bank.get_global_rect().get_center())
			_check(over_bank == modal or (over_bank != null and modal.is_ancestor_of(over_bank)),
				"a window opened under the question stays beneath it (the click went to %s)" % over_bank)
			bank.visible = false

		# The connection ending takes the question down.
		net.app_disconnected.emit("a test")
		await process_frame
		_check(not modal.call("is_asking"), "the connection ending takes the question down")
		var notice: Control = _piece(hud, "hud_disconnect_notice.gd")
		_check(notice != null and notice.visible and notice.call("shown_title") == "Disconnected" and notice.call("shown_reason") == "a test",
			"and the disconnect notice says why under its title (\"%s\")" % (notice.call("shown_reason") if notice != null else ""))
		if notice != null:
			var small: Array = []
			_small_text(notice, small)
			_check(small.is_empty(), "no line of the notice is under %d px (%s)" % [SMALLEST_TEXT, ", ".join(small)])
			notice.visible = false

		# The trash asks its own question the same way.
		await create_timer(0.5).timeout
		carried.call("_show_delete_confirm")
		await process_frame
		_check(modal.call("is_asking") and question.call("shown_text") == "Destroy 3 x Bread Loaf?" and question.call("shown_answers") == ["Destroy", "Keep"],
			"the trash asks Destroy or Keep (\"%s\")" % question.call("shown_text"))
		_check(String(question.call("shown_note")) != "", "and says it cannot be undone (\"%s\")" % question.call("shown_note"))
		modal.call("withdraw")
		_check(not modal.call("is_asking") and _hover(CLEAR) == null, "withdrawn, the world is the world's again")

		# A question about the held item is for the stack it named, and no
		# other: the hand can change while the question is up.
		var sword := load(SWORD) as ItemData
		var acted := [0]
		var count_it := func() -> void: acted[0] += 1
		inv.cursor_slot = {"item": bread, "count": 3}
		inv.call("ask_about_held", "Destroy Item", "Destroy 3 x Bread Loaf?", "Destroy", "Keep", "", count_it)
		inv.cursor_slot = {"item": sword, "count": 1}
		question.call("answer", true)
		_check(acted[0] == 0, "a Yes that comes after the hand changed does nothing: the sword now held is not the loaf asked about")
		inv.cursor_slot = {"item": bread, "count": 3}
		inv.call("ask_about_held", "Destroy Item", "Destroy 3 x Bread Loaf?", "Destroy", "Keep", "", count_it)
		inv.cursor_slot = {"item": sword, "count": 1}
		inv.emit_signal("cursor_changed")
		_check(not modal.call("is_asking"), "the question comes down when the hand no longer holds what it named")
		inv.cursor_slot = {"item": bread, "count": 3}
		inv.call("ask_about_held", "Destroy Item", "Destroy 3 x Bread Loaf?", "Destroy", "Keep", "", count_it)
		inv.emit_signal("cursor_changed")
		_check(modal.call("is_asking"), "the same stack stated again leaves the question up")
		question.call("answer", true)
		_check(acted[0] == 1 and not modal.call("is_asking"), "and Yes acts while the hand still holds it (acted %d time)" % acted[0])

		# The trash cell is pressed like any cell: a window lying over it
		# takes the click (it used to be found by its rectangle alone).
		bag_window.visible = true
		await process_frame
		await process_frame
		var trash: Control = carried.get("_trash_cell")
		var at := trash.get_global_rect().get_center()
		_click(at)
		await process_frame
		_check(modal.call("is_asking") and question.call("shown_text") == "Destroy 3 x Bread Loaf?",
			"a press on the trash cell while holding asks the question (\"%s\")" % question.call("shown_text"))
		modal.call("withdraw")
		if bank != null:
			bank.visible = true
			await process_frame
			bank.position = at - bank.size * 0.5
			await process_frame
			await process_frame
			_click(at)
			await process_frame
			_check(not modal.call("is_asking"), "a press on a window lying over the trash cell is that window's: nothing is asked")
			modal.call("withdraw")
			bank.visible = false
		bag_window.visible = false

		# The question lies over every layer of the UI: a loot window, which
		# has a layer of its own above the HUD's, is under it too.
		var modal_layer := modal.get_parent() as CanvasLayer
		_check(modal_layer != null and modal_layer.layer > TEST_PANEL_LAYER and modal_layer.layer < HELD_LAYER,
			"the question has a layer over the Test Panel's and under the held item's (%s)" % (str(modal_layer.layer) if modal_layer != null else "none"))
		var notice_layer := notice.get_parent() as CanvasLayer if notice != null else null
		_check(notice_layer != null and modal_layer != null and notice_layer.layer > modal_layer.layer and notice_layer.layer < HELD_LAYER,
			"and the disconnect notice one over the question's")
		var fake := GDScript.new()
		fake.source_code = FAKE_BAG
		fake.reload()
		var body := Node.new()
		body.set_script(fake)
		body.set("items", [{"item": bread, "count": 2}])
		root.add_child(body)
		var loot_book: Node = root.get_node("/root/Loot")
		loot_book.call("show_window", body)
		for i in 4:
			await process_frame
		var loot_window: Control = null
		for child in (loot_book.get("_ui_layer") as Node).get_children():
			loot_window = child as Control
		await create_timer(0.5).timeout
		inv.call("request_ground_drop")
		await process_frame
		var over_loot: Control = _hover(loot_window.get_global_rect().get_center()) if loot_window != null else null
		_check(modal.call("is_asking") and over_loot != null and (over_loot == modal or modal.is_ancestor_of(over_loot)),
			"a loot window open on its own layer is under the question (the click went to %s)" % over_loot)
		modal.call("withdraw")
		body.queue_free()
		await process_frame

	# ── The death view ───────────────────────────────────────────────────────
	var death: CanvasLayer = _piece(hud, "hud_death_screen.gd") as CanvasLayer
	_check(death != null and not death.call("is_shown"), "the death view is down while the player lives")
	if death != null:
		_check(death.layer < hud.layer, "it is on a layer under the HUD (%d under %d)" % [death.layer, hud.layer])
		stats.call("set_hp", 0.0)
		await process_frame
		_check(death.call("is_shown") and death.call("shown_title") == "You have died", "at no hit points it comes up (\"%s\")" % death.call("shown_title"))
		var delay: float = death_book.get("RESPAWN_DELAY")
		_check(death.call("shown_note") == "You return to your bind point in %d" % int(ceil(delay)),
			"and counts from the respawn delay (\"%s\")" % death.call("shown_note"))
		death.call("_process", 1.2)
		_check(death.call("shown_note") == "You return to your bind point in %d" % int(ceil(delay - 1.2)),
			"the count comes down (\"%s\")" % death.call("shown_note"))
		death.call("_process", delay)
		_check(death.call("shown_note") == "Returning to your bind point", "at nought it says so (\"%s\")" % death.call("shown_note"))
		var death_takers: Array = []
		_click_takers(death, death_takers)
		_check(death_takers.is_empty() and _hover(CLEAR) == null, "the death view takes no clicks")
		death_book.set("is_dead", false)
		death_book.player_respawned.emit()
		await create_timer(0.7).timeout
		_check(not death.call("is_shown"), "back among the living, the view goes")

	# ── What rides the mouse ─────────────────────────────────────────────────
	inv.cursor_slot = {"item": bread, "count": 3}
	inv.call("_update_cursor_ghost")
	var held: Control = inv.call("held_slot")
	_check(held != null and held.call("shown_count") == "3" and (held.call("has_picture") or held.call("shown_name") == "Bread Loaf"),
		"an item in hand rides the mouse as a slot with its count")
	_check(held != null and held.mouse_filter == Control.MOUSE_FILTER_IGNORE, "that slot takes no clicks")
	inv.cursor_slot = null
	inv.call("_update_cursor_ghost")
	_check(inv.call("held_slot") == null, "an empty hand shows no slot")
	var hotkeys: Node = root.get_node("/root/SocialHotkeys")
	var skill: Resource = load("res://scripts/skill_data.gd").new()
	skill.set("skill_name", "Backstab")
	hotkeys.call("begin_skill_carry", skill)
	var carried: Control = hotkeys.call("carried_slot")
	_check(carried != null and (carried.call("has_picture") or carried.call("shown_name") == "Backstab") and carried.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"a carried skill rides the mouse as a slot that takes no clicks")
	hotkeys.call("clear_skill_carry")
	_check(hotkeys.call("carried_slot") == null, "the carry ended, the slot is gone")

	print("")
	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
