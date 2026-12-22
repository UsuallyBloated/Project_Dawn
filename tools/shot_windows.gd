extends SceneTree
# Screenshots of the game's windows for a look at the UI, taken by a real
# (not headless) Godot run on a plain backdrop, with no server and no
# character: the windows show their empty state. Two shots: the item windows
# (inventory, bank, character) and the reading windows (quest journal, spell
# book, options, vendor). Run from a desktop session (it opens a window):
#   godot --path . -s tools/shot_windows.gd -- --out <dir> [--all | --login | --target | --bars | --bags | --chat | --bank | --character | --vendor | --reading | --hud | --tools | --overlays | --menus | --gm] [--color <html>] [--backdrop <png>]
# Files: <dir>/ui_items.png and <dir>/ui_reading.png; with `--all`, one shot of
# seven windows together, <dir>/ui_all.png; with `--login`, the login screen
# alone, <dir>/ui_login.png; with `--target`, the target frame on three kinds
# of target (a creature, a merchant, a player casting with buffs on them), as
# <dir>/ui_target_<kind>.png; with `--bars`, the hotbar and the spell bar with
# a few spells, skills and a macro on them, <dir>/ui_bars.png; with `--bags`,
# the inventory with a few things in it and a pouch open beside it,
# <dir>/ui_bags.png; with `--chat`, a chat window of three tabs and one on its
# own with its line open, <dir>/ui_chat.png (made by the tool on a layer of
# its own; the dev box's chat windows are hidden and its saved layout is not
# touched); with `--bank`, the bank's two pages side by side with coin and
# items in them and a banked pouch open, <dir>/ui_bank.png. `--color` shows
# the UI in that UI colour (as the Options picker sets it); the dev box's own
# setting is put back after.

const HUD_SCENE := "res://scenes/hud.tscn"
const SCREEN := Vector2i(1920, 1080)

var _out := ""
var _all := false
var _color := ""
var _login := false
var _menus := false
var _gm := false
var _target := false
var _bars := false
var _bags := false
var _chat := false
var _bank := false
var _character := false
var _vendor := false
var _reading := false
var _hud := false
var _tools := false
var _overlays := false
var _backdrop := ""

# A stand-in target for `--target`: the fields and signals the HUD's target
# frame reads from a remote enemy, an NPC or a remote player.
const FAKE_TARGET := """
extends Node3D
signal hp_changed(current, maximum)
signal mp_changed(current, maximum)
signal stamina_changed(current, maximum)
signal cast_started(spell_name, duration)
signal cast_ended()
signal buffs_changed()
signal died(who)
signal target_changed(target_id)
var mob_name := ""
var level := 1
var hp := 100.0
var max_hp := 100.0
var mp := 100.0
var max_mp := 100.0
var stamina := 100.0
var max_stamina := 100.0
var vendor_name := ""
var vendor_type := ""
var target_id := 0
var cast_spell_name := ""
var buff_names := PackedStringArray()
var buff_durations := PackedFloat32Array()
func is_casting() -> bool:
	return cast_spell_name != ""
func cast_progress_ratio() -> float:
	return 0.62
func apply_buff_snapshot(_n, _d) -> void:
	pass
"""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			_out = args[i + 1]
		elif args[i] == "--all":
			_all = true
		elif args[i] == "--color" and i + 1 < args.size():
			_color = args[i + 1]
		elif args[i] == "--login":
			_login = true
		elif args[i] == "--target":
			_target = true
		elif args[i] == "--bars":
			_bars = true
		elif args[i] == "--bags":
			_bags = true
		elif args[i] == "--chat":
			_chat = true
		elif args[i] == "--bank":
			_bank = true
		elif args[i] == "--character":
			_character = true
		elif args[i] == "--vendor":
			_vendor = true
		elif args[i] == "--reading":
			_reading = true
		elif args[i] == "--hud":
			_hud = true
		elif args[i] == "--tools":
			_tools = true
		elif args[i] == "--overlays":
			_overlays = true
		elif args[i] == "--menus":
			_menus = true
		elif args[i] == "--gm":
			_gm = true
		elif args[i] == "--backdrop" and i + 1 < args.size():
			_backdrop = args[i + 1]
	if _out == "":
		_out = OS.get_user_data_dir()
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _window(hud: Node, script_file: String) -> Control:
	for child in hud.get_children():
		# A piece on a layer of its own (the disconnect notice, the question).
		var pieces: Array = child.get_children() if child is CanvasLayer and child.get_script() == null else [child]
		for piece in pieces:
			var s = piece.get_script()
			if s != null and s.resource_path.get_file() == script_file:
				return piece
	return null

func _place(hud: Node, script_file: String, at: Vector2) -> void:
	var w := _window(hud, script_file)
	if w == null:
		printerr("no window for " + script_file)
		return
	# A window that centres itself on its first showing is put where the
	# shot wants it instead.
	if "_centre_pending" in w:
		w.set("_centre_pending", false)
	w.visible = true
	w.position = at

func _hide_all(hud: Node) -> void:
	for child in hud.get_children():
		if child is DraggablePanel:
			child.visible = false

func _shoot(file: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var path := _out.path_join(file)
	var err := img.save_png(path)
	print("%s %s" % ["wrote" if err == OK else "FAILED to write", path])

# `--login`: the launcher's screens at the size and scale the launcher itself
# runs at (it sets both when it loads). There is no server here, so the
# character views are shown with made-up characters: ui_login.png,
# ui_login_connecting.png, ui_login_characters.png, ui_login_delete.png,
# ui_login_create.png (a class chosen on the grid), ui_login_create_races.png
# (the race list open),
# then the lobby: ui_lobby_connecting.png, ui_lobby.png, ui_lobby_refused.png.
# A windowed run has real text sizes (a headless one has not), so this is
# also where each panel is held to the launcher's own canvas: a line per
# picture says whether its panel fits.
func _shoot_launcher() -> void:
	var login: Control = (load("res://scenes/login.tscn") as PackedScene).instantiate()
	root.add_child(login)
	for i in 6:
		await process_frame
	# Not whatever this machine last logged in as.
	login._server_input.text = "127.0.0.1:8765"
	login._username_input.text = "tester"
	await _shoot_panel(login, "ui_login.png")
	login._set_status("Connecting to 127.0.0.1:8765...")
	await _shoot_panel(login, "ui_login_connecting.png")
	login._set_status("")
	login._username = "Tester"
	login._characters = [
		{"id": 11, "name": "Brannock", "race": "Dwarf", "class": "Warrior", "level": 14, "zone": "Coldrun"},
		{"id": 12, "name": "Mirelle", "race": "Elf", "class": "Enchanter", "level": 20},
		{"id": 13, "name": "Fennric", "race": "Wood Elf", "class": "Beast Master", "level": 7},
	]
	login._show_char_select()
	await _shoot_panel(login, "ui_login_characters.png")
	login._on_delete_pressed()
	await _shoot_panel(login, "ui_login_delete.png")
	login.delete_prompt().withdraw()
	login._show_char_create()
	login._name_input.text = "Sorrel"
	login._race_dropdown.selected = 15
	login.choose_class(13)
	login._set_status("Error (NameTaken): that name is already in use", true)
	await _shoot_panel(login, "ui_login_create.png")
	login._race_dropdown.show_popup()
	await _shoot_panel(login, "ui_login_create_races.png")
	login.queue_free()
	await process_frame
	# The lobby: waiting for the world, ready to enter, and refused with a
	# relogin time (Net is told what a server would have told it).
	var net: Node = root.get_node("/root/Net")
	var lobby: Control = (load("res://scenes/lobby.tscn") as PackedScene).instantiate()
	root.add_child(lobby)
	await _shoot_panel(lobby, "ui_lobby_connecting.png")
	net._own_name = "Brannock"
	net._own_race = "Dwarf"
	net._own_class = "Warrior"
	net._own_level = 14
	lobby._on_app_connected(1)
	await _shoot_panel(lobby, "ui_lobby.png")
	net._kick_retry_at_msec = Time.get_ticks_msec() + 27000
	lobby._on_app_disconnected("That character is still in the world. You can try again in about 27s.")
	await _shoot_panel(lobby, "ui_lobby_refused.png")
	net._kick_retry_at_msec = 0

# A launcher picture, with whether the screen's panel lies inside the canvas.
func _shoot_panel(screen: Control, file: String) -> void:
	await _shoot(file)
	var panel: Control = screen.panel()
	var canvas := screen.get_viewport_rect()
	var fits := canvas.encloses(panel.get_global_rect())
	print("%s  %s: the panel is %s on a canvas of %s" % ["FITS  " if fits else "DOES NOT FIT", file, panel.size, canvas.size])

func _run() -> void:
	DisplayServer.window_set_size(SCREEN)
	root.size = SCREEN
	await process_frame
	# A plain backdrop in the game's dusk tones, so a translucent field reads;
	# or, with `--backdrop <png>`, a picture of the game in the world's place
	# (on a layer under every other, as the world is, so the death view's wash
	# reads it).
	var back_layer := CanvasLayer.new()
	back_layer.layer = -10
	root.add_child(back_layer)
	var picture: Image = Image.load_from_file(_backdrop) if _backdrop != "" else null
	if picture != null:
		var shown := TextureRect.new()
		shown.texture = ImageTexture.create_from_image(picture)
		shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shown.stretch_mode = TextureRect.STRETCH_SCALE
		shown.set_anchors_preset(Control.PRESET_FULL_RECT)
		shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back_layer.add_child(shown)
	else:
		var back := ColorRect.new()
		back.color = Color(0.22, 0.26, 0.24)
		back.set_anchors_preset(Control.PRESET_FULL_RECT)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back_layer.add_child(back)
	if _color != "":
		var settings: Node = root.get_node("/root/GameSettings")
		var saved: String = settings.ui_color
		settings.ui_color = _color
		settings.apply_ui_color()
		settings.ui_color = saved
	# `--login`: the login screen alone (it reads UITheme for its whole look),
	# as ui_login_<id>.png; no server, so it shows the form before any connect.
	if _login:
		await _shoot_launcher()
		quit(0)
		return
	var hud: CanvasLayer = (load(HUD_SCENE) as PackedScene).instantiate()
	root.add_child(hud)
	await process_frame
	await process_frame
	_hide_all(hud)
	var panel: Control = hud.get_node_or_null("Panel")
	if panel != null:
		panel.visible = true

	if _target:
		await _shoot_targets(hud)
		quit(0)
		return
	if _bars:
		await _shoot_bars()
		quit(0)
		return
	if _bags:
		await _shoot_bags(hud)
		quit(0)
		return
	if _chat:
		await _shoot_chat()
		quit(0)
		return
	if _bank:
		await _shoot_bank(hud)
		quit(0)
		return

	if _character:
		await _shoot_character(hud)
		quit(0)
		return

	if _vendor:
		await _shoot_vendor(hud)
		quit(0)
		return

	if _reading:
		await _shoot_reading(hud)
		quit(0)
		return

	if _hud:
		await _shoot_hud(hud)
		quit(0)
		return

	if _tools:
		await _shoot_tools(hud)
		quit(0)
		return

	if _overlays:
		await _shoot_overlays(hud)
		quit(0)
		return

	if _menus:
		await _shoot_menus(hud)
		quit(0)
		return

	if _gm:
		if panel != null:
			panel.visible = false
		await _shoot_gm(hud)
		quit(0)
		return

	if _all:
		# The Character window holds the inventory and is the widest; the
		# others stand clear of it.
		_place(hud, "character_window.gd", Vector2(30, 200))
		_place(hud, "bank_window.gd", Vector2(660, 200))
		_place(hud, "vendor_window.gd", Vector2(1195, 200))
		_place(hud, "quest_journal.gd", Vector2(660, 740))
		_place(hud, "spell_book.gd", Vector2(1195, 740))
		await _shoot("ui_all.png")
		quit(0)
		return

	_place(hud, "character_window.gd", Vector2(40, 200))
	_place(hud, "bank_window.gd", Vector2(680, 200))
	await _shoot("ui_items.png")

	_hide_all(hud)
	if panel != null:
		panel.visible = true
	_place(hud, "quest_journal.gd", Vector2(60, 200))
	_place(hud, "spell_book.gd", Vector2(700, 200))
	_place(hud, "vendor_window.gd", Vector2(1180, 200))
	_place(hud, "options_screen.gd", Vector2(60, 640))
	await _shoot("ui_reading.png")
	quit(0)


func _fake_target(group: String, fields: Dictionary) -> Node3D:
	var script := GDScript.new()
	script.source_code = FAKE_TARGET
	script.reload()
	var t := Node3D.new()
	t.set_script(script)
	for k in fields:
		t.set(k, fields[k])
	t.add_to_group(group)
	root.add_child(t)
	return t

# The target frame on a creature, a merchant and a player (three bars, a cast
# and buffs), one shot each; the frame fits itself to what it shows.
func _shoot_targets(hud: CanvasLayer) -> void:
	var kinds := {
		"creature": _fake_target("enemies", {"mob_name": "Barrow Zombie", "level": 9, "hp": 96.0, "max_hp": 160.0}),
		"merchant": _fake_target("vendor_npcs", {"vendor_name": "Elara Fenn", "vendor_type": "Provisions"}),
		"player": _fake_target("remote_players", {
			"mob_name": "Sigrid", "hp": 364.0, "max_hp": 420.0, "mp": 142.0, "max_mp": 220.0,
			"stamina": 93.0, "max_stamina": 100.0, "cast_spell_name": "Healing Light",
			"buff_names": PackedStringArray(["Valor", "Spirit of Wolf", "Regrowth", "Haste"]),
			"buff_durations": PackedFloat32Array([540.0, 38.0, 12.0, 99999.0])}),
	}
	for kind in kinds:
		hud.call("_on_target_changed", kinds[kind])
		if kind == "creature":
			# What the creature is attacking: the row the server's
			# EntityTarget fills in play.
			hud.get_node("TargetFrame/Frame/Info/ToT/NameLabel").text = "Sigrid"
			(hud.get_node("TargetFrame/Frame/Info/ToT/HPBar") as ProgressBar).value = 87.0
			hud.get_node("TargetFrame/Frame/Info/ToT").visible = true
			hud.get_node("TargetFrame/Frame/Info/DistanceLabel").text = "12.4 m"
		await _shoot("ui_target_%s.png" % kind)

# The hotbar and the spell bar as a player would have them part-filled: the
# slots are set by hand (no character is logged in to own spells), with one
# cooldown running, one spell being memorized and the last gems locked.
func _shoot_bars() -> void:
	var hotbar: CanvasLayer = (load("res://scripts/hotbar.gd") as GDScript).new()
	root.add_child(hotbar)
	await process_frame
	await process_frame
	var keys: Array = hotbar.get("_hotkey_slots")
	var gems: Array = hotbar.get("_spell_slots")
	var spells := ["Healing Light", "Smite", "Entangle", "Summon Skeleton", "Ice Spear", "Valor"]
	for i in 8:
		(gems[i] as UISlot).set_locked("")
	for i in spells.size():
		(keys[i] as UISlot).show_entry(Icons.spell(spells[i]), spells[i])
		(gems[i] as UISlot).show_entry(Icons.spell(spells[i]), spells[i])
	(keys[6] as UISlot).show_entry(Icons.skill("Backstab"), "Backstab")
	(keys[7] as UISlot).show_entry(null, "/sit")
	(keys[1] as UISlot).set_cooldown(1.4, 2.25)
	(gems[1] as UISlot).set_cooldown(1.4, 2.25)
	(gems[6] as UISlot).show_entry(Icons.spell("Haste"), "Haste")
	(gems[6] as UISlot).set_picture_alpha(0.55)
	(gems[6] as UISlot).set_progress(0.6)
	(gems[7] as UISlot).set_selected(true)
	(gems[8] as UISlot).set_locked("Lv 25")
	(gems[9] as UISlot).set_locked("Lv 30")
	await _shoot("ui_bars.png")

func _item(item_name: String) -> ItemData:
	var found: Array = root.get_node("/root/ItemRegistry").call("find_matches", item_name, 1)
	return found[0] if not found.is_empty() else null

# The inventory with a few things in it (the client's own mirror, filled by
# hand: no server here) and its pouch open.
func _shoot_bags(hud: CanvasLayer) -> void:
	var inventory: Node = root.get_node("/root/Inventory")
	var stats: Node = root.get_node("/root/PlayerStats")
	var held := [["Small Pouch", 1], ["Healing Potion", 3], ["Water Flask", 5], ["Bread Loaf", 12],
		["Arrow Bundle", 20], ["Iron Short Sword", 1], ["Shadow Signet", 1]]
	for i in held.size():
		inventory.base_slots[i] = {"item": _item(held[i][0]), "count": held[i][1]}
	var pouch: Array = []
	pouch.resize(_item("Small Pouch").bag_num_slots)
	pouch[0] = {"item": _item("Bread Loaf"), "count": 4}
	pouch[1] = {"item": _item("Minor Healing Potion"), "count": 2}
	inventory.bag_contents[0] = pouch
	stats.platinum = 2; stats.gold = 34; stats.silver = 16; stats.copper = 82
	stats.coins_changed.emit(2, 34, 16, 82)
	inventory.inventory_changed.emit()
	_place(hud, "character_window.gd", Vector2(80, 200))
	var win := _window(hud, "character_window.gd")
	win.call("inventory").call("_toggle_bag", 0)
	await process_frame
	await _shoot("ui_bags.png")

# Two chat windows made for the shot, on a layer of the tool's own: one
# showing three tabs, and one on its own with its line open on a tell. They
# are built from the window's script and never pass through the chat manager,
# so nothing reaches this machine's saved layout; the manager's own windows
# are hidden for the shot.
func _shoot_chat() -> void:
	# Untyped on purpose: a script run with -s is compiled before the
	# autoloads exist, so it cannot name ChatWindow or CombatLog.
	root.get_node("/root/ChatWindowManager").visible = false
	var log_node: Node = root.get_node("/root/CombatLog")
	var kinds: Dictionary = (log_node.get_script() as GDScript).get_script_constant_map()["MsgType"]
	var window_script: GDScript = load("res://scripts/chat_window.gd")
	var layer := CanvasLayer.new()
	root.add_child(layer)

	var world = window_script.new()
	world.window_id = 1
	world.setup(Vector2(60, 220), Vector2(470, 250))
	world.set_window_name("World")
	layer.add_child(world)
	world.set_group_state([{"id": 1, "name": "World"}, {"id": 2, "name": "Group"}, {"id": 3, "name": "Combat"}], 1)

	# The second window hears tells alone.
	var tells = window_script.new()
	tells.window_id = 4
	var only_tells: Dictionary = window_script.default_filters()
	for key in only_tells:
		only_tells[key] = key in ["tell_in", "tell_out"]
	tells.filters = only_tells
	tells.setup(Vector2(60, 500), Vector2(470, 200))
	tells.set_window_name("Tells")
	layer.add_child(tells)
	tells.set_group_state([{"id": 4, "name": "Tells"}], 4)

	var lines := [
		["You have entered Coldrun.", "INFO"],
		["Elara Fenn says, 'Fresh bread for the road?'", "SAY"],
		["Orm tells the group, 'Meet at the east gate.'", "GROUP_CHAT"],
		["You slash a Plague Rat for 14 points of damage.", "DAMAGE_OUT"],
		["A Plague Rat bites you for 6 points of damage.", "DAMAGE_IN"],
		["Ylva tells you, 'I can see your torch from the ridge, wait there and I will come down to you.'", "TELL_IN"],
		["You have looted a Rat Meat.", "LOOT"],
		["Sigrid shouts, 'Selling pelts at the fish hall!'", "SHOUT"],
		["You tell Ylva, 'Which ridge?'", "TELL_OUT"],
		["Ylva tells you, 'The one over the crypt.'", "TELL_IN"],
	]
	for line in lines:
		log_node.call("add_line", line[0], kinds[line[1]])
	await process_frame
	await process_frame
	tells.call("show_input", "/tell Ylva on my way")
	await process_frame
	await _shoot("ui_chat.png")

# `--menus`: what a right click opens. A chat window's settings on both
# pages (ui_chat_settings.png), the socials window choosing for a hotbar
# slot (ui_socials.png), and the two right-click menus themselves
# (ui_menu_chat.png, ui_menu_hotbar.png). The socials are made up; a tool
# run saves them to a scratch file, never the player's.
# The GM's Test Panel: one panel per page, each showing its own page, three
# to a row (ui_test_panel.png).
const TEST_PANEL_PAGES := ["Self", "Items", "World", "Combat", "Factions"]
const TEST_PANEL_GAP := 24.0
# What the console is shown holding: [DebugLog's call, the line].
const CONSOLE_LINES := [
	["info", "Net: connected to the world (char 7)"],
	["info", "ZoneLoader: world.tscn ready in 412 ms"],
	["combat", "You hit a Plague Rat for 12 (Trainee's Sword)."],
	["combat", "A Plague Rat hits you for 3."],
	["warn", "RemoteLootBagManager: LootGranted with unknown path 'data/loot/items/old_boot.tres'"],
	["info", "Faction: The Greyveil Watch 120 (Amiable)"],
	["error", "AuthClient: the socket closed before a reply (code 1006)"],
	["combat", "You have slain a Plague Rat!"],
	["info", "Quest: Rat Problem 4 / 5"],
]

func _shoot_gm(hud: Node) -> void:
	var panels: Array = []
	for i in TEST_PANEL_PAGES.size():
		var panel: CanvasLayer = (load("res://scripts/test_panel.gd") as GDScript).new()
		root.add_child(panel)
		panels.append(panel)
	for i in 5:
		await process_frame
	# Two standings the server might have sent, so the Factions page shows a
	# line that has moved.
	var alignment: Node = root.get_node("/root/Alignment")
	alignment.faction_changed.emit("gnoll_raiders", "The Gnoll Raiders", -760.0, 0)
	alignment.faction_changed.emit("greyveil_watch", "The Greyveil Watch", 120.0, 5)
	var at := Vector2(40, 50)
	for i in panels.size():
		var window: Control = panels[i].call("window")
		window.call("show_page", TEST_PANEL_PAGES[i])
		if at.x + window.size.x > root.size.x:
			at = Vector2(40, at.y + window.size.y + TEST_PANEL_GAP)
		window.position = at
		at.x += window.size.x + TEST_PANEL_GAP
	for i in 3:
		await process_frame
	await _shoot("ui_test_panel.png")
	var first: Control = panels[0].call("window")
	print("the Test Panel's window is %s" % first.size)
	# The debug console, on a log with a line of every level.
	for panel: CanvasLayer in panels:
		panel.visible = false
	var debug_log: Node = root.get_node("/root/DebugLog")
	for line: Array in CONSOLE_LINES:
		debug_log.call(line[0], line[1])
	var console := _window(hud, "debug_console.gd")
	if console == null:
		printerr("no debug console in the HUD")
		return
	console.call("toggle")
	for i in 4:
		await process_frame
	await _shoot("ui_console.png")

func _shoot_menus(hud: Node) -> void:
	var manager: Node = root.get_node("/root/ChatWindowManager")
	var hotkeys: Node = root.get_node("/root/SocialHotkeys")
	manager.visible = true
	await process_frame
	var chat_window = manager.get_active_window()
	var shows: Control = _window(hud, "chat_settings_window.gd")
	shows.call("open_for", chat_window)
	shows.position = Vector2(60, 90)
	var look: Control = (load("res://scenes/chat_settings_window.tscn") as PackedScene).instantiate()
	hud.add_child(look)
	look.call("set_filter_groups", manager.FILTER_GROUPS)
	look.call("open_for", chat_window)
	look.call("show_page", 1)
	await process_frame
	await process_frame
	look.position = Vector2(shows.position.x + shows.size.x + 30, 90)
	await _shoot("ui_chat_settings.png")
	shows.visible = false
	look.visible = false

	hotkeys.library.clear()
	hotkeys.library_add("Pull", ["/say Incoming: %t", "/pet attack"])
	var rest: String = hotkeys.library_add("Rest", ["/sit", "/g Resting, hold here."])
	hotkeys.library_add("Thanks", ["/tell %t Thank you!"])
	var socials: Control = _window(hud, "social_window.gd")
	socials.call("open_for_slot", 2)
	await process_frame
	var list = socials.call("library_list")
	list.call("_on_row_pressed", MOUSE_BUTTON_LEFT, 1)
	await process_frame
	await process_frame
	socials.position = Vector2(60, 90)
	await _shoot("ui_socials.png")
	socials.visible = false
	hotkeys.library_delete(rest)

	manager.call("_on_window_context_menu_requested", chat_window.window_id, Vector2(chat_window.position.x + 120, chat_window.position.y - 150))
	await _shoot("ui_menu_chat.png")
	manager.get("_context_menu").hide()
	var hotbar: CanvasLayer = (load("res://scripts/hotbar.gd") as GDScript).new()
	root.add_child(hotbar)
	await process_frame
	await process_frame
	var bar: Control = hotbar.get("_hotkey_panel")
	(hotbar.get("_ctx_menu") as PopupMenu).popup(Rect2i(int(bar.position.x) + 140, int(bar.position.y) - 190, 0, 0))
	await _shoot("ui_menu_hotbar.png")

# The bank's two pages at once: the HUD's own bank window on Coins, and a
# second instance on Items with a few things banked and a pouch open. Filled
# through the banker's own snapshot handlers, as the server fills them.
func _shoot_bank(hud: CanvasLayer) -> void:
	var banker: Node = root.get_node("/root/BankerManager")
	var stats: Node = root.get_node("/root/PlayerStats")
	stats.platinum = 2; stats.gold = 34; stats.silver = 16; stats.copper = 82
	stats.coins_changed.emit(2, 34, 16, 82)
	banker.call("_on_bank_snapshot", 14, 120, 0, 4310)
	var bread := _item("Bread Loaf").resource_path
	var pouch := _item("Small Pouch").resource_path
	var potion := _item("Minor Healing Potion").resource_path
	var sword := _item("Iron Short Sword").resource_path
	var signet := _item("Shadow Signet").resource_path
	banker.call("_on_bank_item_snapshot", false,
		PackedInt32Array([0, 1, 2, 6]), PackedStringArray([bread, sword, pouch, signet]), PackedInt32Array([18, 1, 1, 1]),
		PackedInt32Array([2, 2]), PackedInt32Array([0, 1]), PackedStringArray([potion, bread]), PackedInt32Array([2, 4]))
	banker.call("_on_bank_item_snapshot", true,
		PackedInt32Array([0]), PackedStringArray([potion]), PackedInt32Array([5]),
		PackedInt32Array(), PackedInt32Array(), PackedStringArray(), PackedInt32Array())
	var coins := _window(hud, "bank_window.gd")
	coins.call("open_for", "Thalia Mourne")
	coins.position = Vector2(60, 200)
	var items: Control = (load("res://scenes/bank_window.tscn") as PackedScene).instantiate()
	hud.add_child(items)
	await process_frame
	items.call("open_for", "Thalia Mourne")
	items.get_node("Frame/Body/VBox/Pages").set("current", 1)
	items.position = Vector2(coins.position.x + coins.size.x + 40.0, 200)
	await process_frame
	items.call("_toggle_bag", false, 2, _item("Small Pouch"))
	await process_frame
	await _shoot("ui_bank.png")


# The Character window three times, one for each page, on a level 14 Cleric
# who wears most of a kit, has trained a little and is known to four factions:
# <dir>/ui_character.png.
func _shoot_character(hud: CanvasLayer) -> void:
	var stats: Node = root.get_node("/root/PlayerStats")
	stats.player_name = "Sigrid"
	stats.call("apply_character", "Human", "Cleric", 14)
	stats.hp = stats.max_hp * 0.87
	stats.mp = stats.max_mp * 0.64
	stats.xp = int(stats.xp_to_next * 0.46)
	stats.xp_changed.emit(stats.xp, stats.xp_to_next)
	stats.character_applied.emit()
	var equipment: Node = root.get_node("/root/Equipment")
	var slots: Array = equipment.SLOTS
	for worn in [["weapon", "Trainee's Club"], ["chest", "Ragged Shirt"], ["legs", "Ragged Pants"],
			["neck", "Hunter's Medal"], ["ring", "Tarnished Silver Ring"], ["ammo", "Arrow Bundle"]]:
		var item := _item(worn[1])
		if item != null:
			equipment.call("apply_remote_equip", slots.find(worn[0]), item, 17 if worn[0] == "ammo" else 1)
	root.get_node("/root/WeaponSkills").call("apply_remote_snapshot", {"1h_blunt": 38, "hand_to_hand": 9})
	root.get_node("/root/ArmorSkills").call("apply_remote_snapshot", {"defense": 31})
	root.get_node("/root/CastingSkills").call("apply_remote_snapshot", {"alteration": 62, "evocation": 23, "abjuration": 38, "meditate": 70})
	root.get_node("/root/UtilitySkills").call("apply_remote_snapshot", {"swimming": 31})
	var alignment: Node = root.get_node("/root/Alignment")
	alignment.call("_on_server_faction", "town", "Coldrun", 620.0, 6)
	alignment.call("_on_server_faction", "watch", "The Watch", 140.0, 5)
	alignment.call("_on_server_faction", "gnolls", "Gnoll Clans", -640.0, 1)
	alignment.call("_on_server_faction", "bandits", "Greywood Bandits", -210.0, 3)
	var first := _window(hud, "character_window.gd")
	first.visible = true
	await process_frame
	# Three of them side by side fill the screen's width now that each holds
	# the inventory, so they stand close.
	first.position = Vector2(24, 220)
	var x := first.position.x + first.size.x + 12.0
	for page in [1, 2]:
		var more: Control = (load("res://scenes/character_window.tscn") as PackedScene).instantiate()
		hud.add_child(more)
		await process_frame
		more.visible = true
		more.get_node("Frame/Body/Cols/VBox/Pages").set("current", page)
		await process_frame
		more.position = Vector2(x, 220)
		x += more.size.x + 12.0
	await process_frame
	await _shoot("ui_character.png")


# The merchant's window twice: buying, with a row chosen and three asked for,
# and selling, with something in the hand at the head of the list:
# <dir>/ui_vendor.png.
func _shoot_vendor(hud: CanvasLayer) -> void:
	var stats: Node = root.get_node("/root/PlayerStats")
	stats.platinum = 0; stats.gold = 1; stats.silver = 16; stats.copper = 82
	stats.coins_changed.emit(0, 1, 16, 82)
	var inv: Node = root.get_node("/root/Inventory")
	for i in inv.BASE_SLOT_COUNT:
		inv.base_slots[i] = null
		inv.bag_contents[i] = null
	inv.base_slots[0] = {"item": _item("Bread Loaf"), "count": 6}
	inv.base_slots[1] = {"item": _item("Iron Short Sword"), "count": 1}
	inv.base_slots[3] = {"item": _item("Minor Healing Potion"), "count": 2}
	inv.cursor_slot = {"item": _item("Water Flask"), "count": 3}
	var buy := _window(hud, "vendor_window.gd")
	buy.call("open_for", "Elara Venn", "General Merchant")
	await process_frame
	buy.position = Vector2(60, 200)
	buy.call("choose_row", 7)
	buy.get_node("Frame/Body/VBox/Deal/Qty").set("value", 3)
	var sell: Control = (load("res://scenes/vendor_window.tscn") as PackedScene).instantiate()
	hud.add_child(sell)
	await process_frame
	sell.call("open_for", "Elara Venn", "General Merchant")
	sell.call("_set_mode", 1)
	await process_frame
	sell.position = Vector2(buy.position.x + buy.size.x + 40.0, 200)
	sell.call("choose_row", 1)
	sell.call("_do_sell")
	await process_frame
	await _shoot("ui_vendor.png")


# What a body on the ground holds, for the loot window: the fields and the
# signal LootWindow reads off a LootBag or a Corpse.
const FAKE_BAG := """
extends Node
signal items_changed
var items: Array = []
var coin_platinum := 0
var coin_gold := 0
var coin_silver := 14
var coin_copper := 62
var bag_id := 9001
var creature_name := "Gnoll Raider"
func has_coins() -> bool:
	return true
"""


# Five windows that are read more than used, each with something in it: the
# spell book and the quest journal (<dir>/ui_reading_1.png), then a body's
# loot, a trade under way and a merchant talking (<dir>/ui_reading_2.png).
func _shoot_reading(hud: CanvasLayer) -> void:
	var stats: Node = root.get_node("/root/PlayerStats")
	stats.player_name = "Sigrid"
	stats.call("apply_character", "Human", "Cleric", 14)
	stats.character_applied.emit()
	await process_frame

	var book := _window(hud, "spell_book.gd")
	book.visible = true
	await process_frame
	book.position = Vector2(60, 210)
	book.call("press_row", 2)

	var quests: Node = root.get_node("/root/QuestManager")
	var shown := 0
	# Read off the script, not named: a class that uses autoloads cannot be
	# named in a tool run with -s.
	var defs: Dictionary = (load("res://data/quest_definitions.gd") as Script).get_script_constant_map()["ALL"]
	for id: String in defs:
		if shown >= 3:
			break
		quests.call("add_quest", defs[id], true)
		shown += 1
	var journal := _window(hud, "quest_journal.gd")
	journal.visible = true
	await process_frame
	journal.position = Vector2(book.position.x + book.size.x + 40.0, 210)
	journal.call("choose_row", 0)
	await process_frame
	await _shoot("ui_reading_1.png")
	book.visible = false
	journal.visible = false

	var script := GDScript.new()
	script.source_code = FAKE_BAG
	script.reload()
	var bag := Node.new()
	bag.set_script(script)
	bag.set("items", [
		{"item": _item("Gnoll Tooth"), "count": 2},
		{"item": _item("Iron Short Sword"), "count": 1},
		{"item": _item("Cloth Scraps"), "count": 4},
	])
	root.add_child(bag)
	var loot: Control = (load("res://scenes/loot_window.tscn") as PackedScene).instantiate()
	loot.set("bag", bag)
	hud.add_child(loot)
	for i in 3:
		await process_frame
	loot.position = Vector2(60, 210)

	var trade := _window(hud, "trade_window.gd")
	trade.call("_on_trade_opened", 7, "Orm")
	trade.call("_on_offer_update", true,
		PackedStringArray([_item("Bread Loaf").resource_path, _item("Minor Healing Potion").resource_path]),
		PackedInt32Array([6, 2]), 0, 1, 20, 0)
	trade.call("_on_offer_update", false,
		PackedStringArray([_item("Iron Short Sword").resource_path]), PackedInt32Array([1]), 0, 0, 0, 0)
	trade.call("_on_accept_state", false, true)
	await process_frame
	trade.position = Vector2(loot.position.x + loot.size.x + 40.0, 210)

	var talk := _window(hud, "dialogue_window.gd")
	talk.call("open_for", "Brom")
	await process_frame
	talk.position = Vector2(trade.position.x + trade.size.x + 40.0, 210)
	for i in 3:
		await process_frame
	await _shoot("ui_reading_2.png")


const FAKE_PET := """
extends Node
var pet_name := "Bonewalker"
var level := 21
var max_hp := 180.0
var hp := 122.0
"""

# The HUD's standing pieces, each with something in it, where the HUD puts
# them by itself: the player frame, the hunger plate, a group of three and a
# pet down the left; buffs and what holds the player back beside the player
# frame; a targeted player with buffs; a cast under way and the air bar
# (<dir>/ui_hud.png). Nothing is placed by the tool: the picture is also the
# look of the default layout.
func _shoot_hud(hud: CanvasLayer) -> void:
	var stats: Node = root.get_node("/root/PlayerStats")
	var net: Node = root.get_node("/root/Net")
	var buffs: Node = root.get_node("/root/BuffManager")
	var groups: Node = root.get_node("/root/GroupManager")
	stats.player_name = "Sigrid"
	stats.call("apply_character", "Human", "Cleric", 14)
	stats.character_applied.emit()
	net.set("_player_id", 7)
	await process_frame

	# The snapshot first: the buff book drops what the server does not list,
	# and the buffs here are put in by hand after it.
	net.world_buff_snapshot.emit(7, PackedStringArray(["Snare", "Slow"]), PackedFloat32Array([42.0, 18.0]))
	buffs.call("add_speed_buff", 1.3, 520.0, "Spirit of Wolf")
	buffs.call("add_hot", 4.0, 14.0, "Regrowth")
	buffs.call("add_absorb", 60.0, "Rune")
	buffs.call("add_haste_buff", 0.3, 300.0, "Haste")
	buffs.call("add_mp_regen_buff", 2.0, 1500.0, "Clarity")
	buffs.call("add_water_breathing", 1620.0, "Enduring Breath")
	net.world_hunger.emit(9000.0, 1200.0, 14400.0, 1.0)
	net.world_breath.emit(23.0, 30.0, false)

	net.world_group_roster.emit(1, 7, PackedInt64Array([7, 9, 11]), PackedStringArray(["Sigrid", "Orm", "Hale"]),
		0, PackedInt32Array([14, 12, 9]), PackedStringArray(["Cleric", "Warrior", "Necromancer"]))
	var bars := {7: [238.0, 238.0, 190.0, 275.0, 126.0, 126.0], 9: [212.0, 480.0, 20.0, 20.0, 60.0, 150.0], 11: [96.0, 120.0, 240.0, 260.0, 80.0, 90.0]}
	for member: Dictionary in groups.members:
		var b: Array = bars[int(member["peer_id"])]
		member["hp"] = b[0]; member["max_hp"] = b[1]
		member["mp"] = b[2]; member["max_mp"] = b[3]
		member["sta"] = b[4]; member["max_sta"] = b[5]
	groups.group_updated.emit(false)

	var pet_script := GDScript.new()
	pet_script.source_code = FAKE_PET
	pet_script.reload()
	var pet := Node.new()
	pet.set_script(pet_script)
	root.add_child(pet)
	root.get_node("/root/PetManager").pet_summoned.emit(pet)
	root.get_node("/root/PetManager").pet_hp_changed.emit(122.0, 180.0)

	var target := _fake_target("remote_players", {
		"mob_name": "Orm", "hp": 212.0, "max_hp": 480.0, "mp": 20.0, "max_mp": 20.0,
		"stamina": 60.0, "max_stamina": 150.0,
		"buff_names": PackedStringArray(["Valor", "Spirit of Wolf", "Regrowth", "Haste"]),
		"buff_durations": PackedFloat32Array([540.0, 38.0, 12.0, 99999.0])})
	hud.call("_on_target_changed", target)

	var cast: Control = _window(hud, "hud_cast_bar.gd")
	var spell: Resource = root.get_node("/root/Spells").get("available")[4]
	cast.call("_on_casting_started", spell)
	cast.call("_process", float(spell.get("cast_time")) * 0.6)
	cast.set_process(false)
	for piece in ["hud_hunger_panel.gd", "hud_group_panel.gd"]:
		_window(hud, piece).visible = true
	for i in 4:
		await process_frame
	await _shoot("ui_hud.png")

# A creature as the track window reads one (RemoteEnemy's fields).
const FAKE_CREATURE := """
extends Node3D
var mob_name := ""
var level := 1
var is_dead := false
"""

# `--tools`: the four windows a player opens now and then. One shot of the
# track window (creatures stood round a stand-in body) and the inspect window
# as the server answers it, <dir>/ui_tools.png; the tradeskill window on a
# recipe, <dir>/ui_tradeskills.png; then the options window on each of its
# pages, <dir>/ui_options_<page>.png. Nothing is applied or saved.
func _shoot_tools(hud: CanvasLayer) -> void:
	var stats: Node = root.get_node("/root/PlayerStats")
	stats.player_name = "Sigrid"
	stats.call("apply_character", "Human", "Cleric", 14)
	stats.character_applied.emit()
	await process_frame

	var me := Node3D.new()
	me.add_to_group("player")
	root.add_child(me)
	var creature := GDScript.new()
	creature.source_code = FAKE_CREATURE
	creature.reload()
	for row in [["Wild Boar", 3, 9.0], ["Plague Rat", 1, 14.2], ["Decrepit Skeleton", 2, 22.6],
			["Giant Spider", 7, 31.0], ["Plagued Zombie", 5, 44.4], ["Greth Bonecrusher", 12, 57.0], ["Cave Bat", 6, 75.0]]:
		var c := Node3D.new()
		c.set_script(creature)
		c.set("mob_name", row[0])
		c.set("level", row[1])
		c.add_to_group("enemies")
		root.add_child(c)
		c.global_position = Vector3(float(row[2]), 0.0, 0.0)
	var track := _window(hud, "track_window.gd")
	track.call("toggle")
	await process_frame
	track.position = Vector2(50, 150)

	var inspect := _window(hud, "inspect_window.gd")
	inspect.call("open_for", 7, "Bob")
	var items := "res://data/loot/items/"
	root.get_node("/root/Net").world_inspect_result.emit(7, "Bob",
		PackedInt32Array([0, 2, 3, 4, 5, 7, 9]),
		PackedStringArray([items + "bonecrushers_war_axe.tres", items + "iron_chain_coif.tres",
			items + "iron_chain_vest.tres", items + "leather_leggings.tres", items + "scouts_leather_boots.tres",
			items + "rough_sapphire_ring.tres", items + "arrow_bundle.tres"]))
	await process_frame
	inspect.position = Vector2(track.position.x + track.size.x + 30.0, 150)

	await _shoot("ui_tools.png")

	track.visible = false
	inspect.visible = false
	var craft := _window(hud, "crafting_window.gd")
	craft.visible = true
	await process_frame
	craft.position = Vector2(60, 150)
	craft.call("choose_recipe", 2)
	await process_frame
	await _shoot("ui_tradeskills.png")
	craft.visible = false
	var options := _window(hud, "options_screen.gd")
	options.visible = true
	await process_frame
	options.position = Vector2(60, 150)
	var pages: PackedStringArray = options.call("shown_pages")
	for i in pages.size():
		options.call("show_page", i)
		await process_frame
		await _shoot("ui_options_%s.png" % pages[i].to_lower())


# `--overlays`: what lies over the world without being a window. Five shots:
# the clock and every notice above the hotbar with an item in hand
# (<dir>/ui_notices.png); the drop question, modal, over that
# (<dir>/ui_drop_question.png); the death view with a resurrection offer
# (<dir>/ui_death.png); the banner for a new level (<dir>/ui_levelup.png);
# the disconnect notice (<dir>/ui_disconnect.png). Best over a picture of
# the game (`--backdrop`): the death view drains the world's colour, which a
# plain backdrop has none of.
func _shoot_overlays(hud: CanvasLayer) -> void:
	var stats: Node = root.get_node("/root/PlayerStats")
	var net: Node = root.get_node("/root/Net")
	var inv: Node = root.get_node("/root/Inventory")
	stats.player_name = "Sigrid"
	stats.call("apply_character", "Human", "Cleric", 14)
	stats.character_applied.emit()
	net.set("_player_id", 7)
	net.world_hunger.emit(9000.0, 1200.0, 14400.0, 1.0)
	var hotbar: CanvasLayer = load("res://scripts/hotbar.gd").new()
	root.add_child(hotbar)
	await process_frame
	_window(hud, "hud_hunger_panel.gd").visible = true

	# Every notice at once. The HUD's own handlers put them up; its _process
	# is stopped so the camp count is not cancelled for want of a seat.
	hud.set_process(false)
	var states: Dictionary = load("res://scripts/player.gd").get_script_constant_map()["PlayerState"]
	hud.call("_on_flight_changed", true, 25.0)
	hud.call("_on_encumbrance_changed", 71.5, 62.0)
	hud.call("_on_player_state_changed", states["SITTING"])
	hud.call("_on_world_camp_update", 27, true)
	# An item in hand, parked where a mouse might be.
	inv.set_process(false)
	inv.cursor_slot = {"item": _item("Bread Loaf"), "count": 3}
	inv.call("_update_cursor_ghost")
	(inv.call("held_slot") as Control).position = Vector2(1180.0, 520.0)
	await _shoot("ui_notices.png")

	inv.call("request_ground_drop")
	await _shoot("ui_drop_question.png")
	var modal: Node = hud.get_tree().get_first_node_in_group("modal_prompt")
	modal.call("withdraw")
	inv.cursor_slot = null
	inv.call("_update_cursor_ghost")
	for key in ["flight", "weight", "posture", "camp"]:
		hud.get("_notices").call("hide_notice", StringName(key))

	# Dead, with an offer to come back. The view fades in over its own time.
	stats.call("set_hp", 0.0)
	hud.call("_on_world_resurrect_offer", 555, "Orm", 75)
	await create_timer(1.6).timeout
	await _shoot("ui_death.png")
	hud.call("_answer_res_offer", false)
	hud.get("_res_prompt").call("withdraw")
	root.get_node("/root/PlayerDeath").player_respawned.emit()
	stats.call("set_hp", 200.0)
	await create_timer(0.6).timeout

	var levelup: CanvasLayer = load("res://scripts/levelup_popup.gd").new()
	root.add_child(levelup)
	await process_frame
	levelup.call("_show", 15)
	levelup.set_process(false)
	await _shoot("ui_levelup.png")
	levelup.queue_free()

	_window(hud, "hud_disconnect_notice.gd").call("_on_disconnected",
		"The world is being restarted. Your progress has been saved; please log in again in a minute.")
	await _shoot("ui_disconnect.png")
