extends CanvasLayer

# The GM Test Panel: a dev overlay world.gd mounts for GM accounts. Every
# button invokes a system; the powers that change the world go to the server
# as dev commands, which it gates on the account's is_gm bit and audits.
# The window (its tabs and rows) is scenes/test_panel_window.tscn; this
# script says what is on each page and what each button does.

const WINDOW_SCENE := preload("res://scenes/test_panel_window.tscn")

# Named as the camps name them, so a dev spawn carries the camp mob's faction
# and alignment on the server (zones::faction_of_camp_mob) and a GM can test a
# kill's faction hits on it. The numbers are the panel's own.
const NORMAL_MOBS := [
	{"name":"Plague Rat",        "level":1, "max_hp":18.0,  "base_damage":3,  "move_speed":3.2, "aggro_range":6.0},
	{"name":"Bandit Scout",      "level":3, "max_hp":60.0,  "base_damage":8,  "move_speed":3.0, "aggro_range":8.0},
	# "Grey Wolf", not "Wolf": the Beast Master warder template is keyed on the
	# exact name "Wolf" (server pet_templates::is_warder_template), so a spawned
	# bare "Wolf" that got charmed would arm the free warder-respawn loop for any
	# class. "Grey Wolf" still ticks "kill Wolf" quests + the wolf loot table via
	# the bidirectional substring matchers.
	{"name":"Grey Wolf",         "level":2, "max_hp":45.0,  "base_damage":6,  "move_speed":4.0, "aggro_range":10.0},
	{"name":"Decrepit Skeleton", "level":4, "max_hp":55.0,  "base_damage":9,  "move_speed":2.8, "aggro_range":7.0},
	{"name":"Gnoll Raider",      "level":5, "max_hp":80.0,  "base_damage":12, "move_speed":3.2, "aggro_range":9.0},
]

# The Fling buttons' heights, in metres.
const FLING_HEIGHTS: Array[float] = [5.0, 20.0]
# The Fly buttons' speeds, m/s (docs/design/handoff_gm_flight.md).
const FLY_SPEEDS: Array[float] = [10.0, 25.0, 50.0, 100.0]
# The clock's quick settings: [the button's word, the hour].
const TIME_PRESETS := [["Dawn", 6.0], ["Noon", 12.0], ["Dusk", 18.0], ["Night", 23.0]]

# The pages, by the names on their tabs (the scene's).
const PAGE_SELF := "Self"
const PAGE_ITEMS := "Items"
const PAGE_WORLD := "World"
const PAGE_COMBAT := "Combat"
const PAGE_FACTIONS := "Factions"

# Where the window first stands: the right of the screen, clear of the spell
# bar along that edge and of the clock above it.
const RIGHT_ROOM := 112.0
const TOP_ROOM := 56.0
# How many rows of the item list show at once; the rest scroll.
const ITEM_ROWS_SHOWN := 4
const QUANTITY_WIDTH := 96.0
const TIME_WIDTH := 56.0
const FACTION_NAME_WIDTH := 172.0
const FACTION_NUMBER_WIDTH := 46.0
const FACTION_ROW_GAP := 8
const SAID_HIDDEN := "Test Panel: hidden. /testpanel shows it again."
const SAID_ASKED := "Asked the server for %dx %s."
const SAID_ASKED_MATERIALS := "Crafting materials: asked the server for %d stacks."
const SAID_NOT_LOADED := "%d of them failed to load."

var _window: TestPanelWindow

# The GM faction page: per faction id, the line with the server's standing,
# the slider, and the number the slider is at.
var _faction_labels: Dictionary = {}
var _faction_sliders: Dictionary = {}
var _faction_numbers: Dictionary = {}

# The Items page's picker.
var _item_filter: LineEdit
var _item_list: UIRowList
var _item_qty: SpinBox
var _filtered_items: Array[ItemData] = []

# The World page.
var _time_label: Label
var _time_slider: HSlider
var _normal_mob_opt: OptionButton
var _named_mob_opt: OptionButton

func _ready() -> void:
	layer = 10
	# Grouped so `/testpanel` can find and toggle it without a node-path lookup
	# (world.gd adds this as a bare child, and it has no class_name). Matches the
	# project's other group conventions: "player", "vendor_npcs", "banker_npcs".
	add_to_group("test_panel")
	_window = WINDOW_SCENE.instantiate()
	add_child(_window)
	_window.close_pressed.connect(_on_close_pressed)
	_build_self_page()
	_build_items_page()
	_build_world_page()
	_build_combat_page()
	_build_factions_page()
	_place_window()

func _process(_delta: float) -> void:
	if not visible or _time_label == null or not _time_label.is_visible_in_tree():
		return
	_time_label.text = TimeOfDay.get_time_string()

# The window's own close button hides the panel, as `/testpanel` does; the
# command brings it back.
func _on_close_pressed() -> void:
	visible = false
	CombatLog.add_line(SAID_HIDDEN, CombatLog.MsgType.INFO)

# Placed once its size is known (a frame after it is filled).
func _place_window() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(_window):
		return
	var screen := _window.get_viewport_rect().size
	_window.position = Vector2(maxf(screen.x - _window.size.x - RIGHT_ROOM, 0.0), TOP_ROOM)

# The window, for the probes.
func window() -> TestPanelWindow:
	return _window

# ── The pages ─────────────────────────────────────────────────────────

# A row of buttons on a page: each entry is [the button's words, what it
# calls] and, for one that takes something away, a third `true`.
func _buttons(page: String, caption: String, entries: Array) -> void:
	var row := _window.add_row(page, caption)
	for entry: Array in entries:
		_window.add_button(row, String(entry[0]), entry[1], entry.size() > 2 and bool(entry[2]))

func _build_self_page() -> void:
	_buttons(PAGE_SELF, "Health", [["Full Heal", _full_heal], ["Trigger Death", _trigger_death, true]])
	var flings: Array = []
	for height in FLING_HEIGHTS:
		flings.append(["Fling %d m" % int(height), _fling.bind(height)])
	_buttons(PAGE_SELF, "Fling", flings)
	var flights: Array = []
	for speed in FLY_SPEEDS:
		flights.append(["%d" % int(speed), _fly.bind(speed)])
	flights.append(["Land", _fly.bind(0.0)])
	_buttons(PAGE_SELF, "Fly m/s", flights)
	_buttons(PAGE_SELF, "View", [["Obstacle Outlines", _toggle_obstacle_outlines]])
	_buttons(PAGE_SELF, "Progress", [["Grant 250 XP", _grant_test_xp], ["Level Up", _level_up_test]])
	_buttons(PAGE_SELF, "Give coin", [["1,000 Copper", _give_copper_hoard], ["1p 5g 5s", _give_mixed_purse],
		["Clear Money", _clear_money, true]])
	_buttons(PAGE_SELF, "Quest", [["Add Test Quest", _add_test_quest], ["Complete Test Quest", _complete_test_quest]])

# Items: ask the server for items. The picker (search, quantity, Give) asks
# for ANY registry item, and a right click on a row asks for that one, as a
# right click takes an item from a corpse; the rows under it are quick loadout
# bundles. All route through _grant, which goes SERVER-SIDE (dev-gated
# GmCommand "give <name>") so items are server-recorded, not client-only
# ghosts.
func _build_items_page() -> void:
	_item_filter = LineEdit.new()
	_item_filter.placeholder_text = "Find an item"
	_item_filter.text_changed.connect(_on_item_filter_changed)
	_window.add_wide(PAGE_ITEMS, _item_filter)
	_item_list = UIRowList.new()
	_item_list.set_visible_rows(ITEM_ROWS_SHOWN)
	_item_list.row_pressed.connect(_on_item_row_pressed)
	_window.add_wide(PAGE_ITEMS, _item_list)
	var give_row := _window.add_row(PAGE_ITEMS, "Quantity")
	_item_qty = SpinBox.new()
	_item_qty.min_value = 1
	_item_qty.max_value = 999
	_item_qty.value = 1
	_item_qty.custom_minimum_size.x = QUANTITY_WIDTH
	give_row.add_child(_item_qty)
	_window.add_button(give_row, "Give Selected Item", _on_give_selected_item)
	_buttons(PAGE_ITEMS, "Give", [["Bow", _give_bow], ["Proc Weapon", _give_proc_weapon], ["Bags", _give_bags]])
	_buttons(PAGE_ITEMS, "", [["Food & Drink", _give_consumables], ["Crafting Materials", _give_crafting_materials]])
	_refresh_item_list("")

# World: the clock (a GM's own sky: the server's hour comes back when the
# cycle is not paused) and the spawns, which are the server's.
func _build_world_page() -> void:
	var time_row := _window.add_row(PAGE_WORLD, "Time")
	_time_label = Label.new()
	_time_label.text = TimeOfDay.get_time_string()
	_time_label.custom_minimum_size.x = TIME_WIDTH
	time_row.add_child(_time_label)
	_time_slider = HSlider.new()
	_time_slider.min_value = 0.0
	_time_slider.max_value = 23.75
	_time_slider.step = 0.25
	_time_slider.value = float(TimeOfDay.get_hour())
	_time_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_time_slider.focus_mode = Control.FOCUS_NONE
	_time_slider.value_changed.connect(_on_time_slider_changed)
	time_row.add_child(_time_slider)
	var presets: Array = []
	for entry: Array in TIME_PRESETS:
		presets.append([entry[0], _set_time.bind(entry[1])])
	_buttons(PAGE_WORLD, "Set to", presets)
	var pause := CheckBox.new()
	pause.text = "Pause Cycle"
	pause.focus_mode = Control.FOCUS_NONE
	pause.button_pressed = TimeOfDay.paused
	pause.toggled.connect(func(on: bool) -> void: TimeOfDay.paused = on)
	_window.add_row(PAGE_WORLD, "").add_child(pause)

	var mob_row := _window.add_row(PAGE_WORLD, "Mob")
	_normal_mob_opt = _spawn_choice(mob_row)
	for mob in NORMAL_MOBS:
		_normal_mob_opt.add_item(mob["name"])
	_window.add_button(mob_row, "Spawn Normal", _spawn_normal_enemy).size_flags_horizontal = Control.SIZE_FILL
	var named_row := _window.add_row(PAGE_WORLD, "Named")
	_named_mob_opt = _spawn_choice(named_row)
	for key in NamedMobDefinitions.ALL.keys():
		_named_mob_opt.add_item(String(NamedMobDefinitions.ALL[key].get("display_name", key)))
	_window.add_button(named_row, "Spawn Named", _spawn_named_enemy).size_flags_horizontal = Control.SIZE_FILL
	_buttons(PAGE_WORLD, "", [["Despawn All Enemies", _despawn_all_enemies, true]])

func _spawn_choice(row: HBoxContainer) -> OptionButton:
	var choice := OptionButton.new()
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice.focus_mode = Control.FOCUS_NONE
	row.add_child(choice)
	return choice

# Combat: take fixed damage on demand, and draw a hit, a miss or an evade on
# another player (dev commands on the server since 2026-10-19: a plain
# account's are ignored).
func _build_combat_page() -> void:
	_buttons(PAGE_COMBAT, "Yourself", [["Take 20 dmg", _take_test_damage, true]])
	_buttons(PAGE_COMBAT, "Target", [["Hit Target (20)", _on_test_hit_target], ["Miss Target", _on_test_miss_target],
		["Evade Target", _on_test_evade_target]])
	_window.add_note(PAGE_COMBAT, "Hit, Miss and Evade need another player targeted.")

# Goes through Combat.receive_player_damage so the whole damage path runs
# (evasion, absorbs, armor) before the server is asked for the damage.
func _take_test_damage() -> void:
	Combat.receive_player_damage(20, null, "Test Panel")

# The GM faction page (user, 2026-10-23): one slider per faction, setting
# the GM's OWN standing with it to an absolute value through DevSetFaction,
# which is GM-only and audited on the server (a plain account's request is
# ignored there). The line under each name follows the server's
# FactionUpdate, so the page shows the true standing after every kill and
# quest too; the number beside a slider is where the slider is.
func _build_factions_page() -> void:
	_window.add_note(PAGE_FACTIONS, "Your own standing with each. Set sends it to the server.")
	for f in FactionDefinitions.ALL:
		var id: String = f["id"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", FACTION_ROW_GAP)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var names := VBoxContainer.new()
		names.add_theme_constant_override("separation", 0)
		names.custom_minimum_size.x = FACTION_NAME_WIDTH
		names.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var name_label := Label.new()
		name_label.text = f["name"]
		names.add_child(name_label)
		var standing := _window.caption_label("0 (Indifferent)")
		names.add_child(standing)
		row.add_child(names)
		var slider := HSlider.new()
		slider.min_value = -2000
		slider.max_value = 2000
		slider.step = 10
		slider.value = 0
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.focus_mode = Control.FOCUS_NONE
		row.add_child(slider)
		var number := _window.caption_label("0", FACTION_NUMBER_WIDTH)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slider.value_changed.connect(func(value: float) -> void: number.text = "%d" % int(value))
		row.add_child(number)
		_window.add_button(row, "Set", _set_faction.bind(id, slider)).size_flags_horizontal = Control.SIZE_FILL
		_window.add_wide(PAGE_FACTIONS, row)
		_faction_labels[id] = standing
		_faction_sliders[id] = slider
		_faction_numbers[id] = number
	Alignment.faction_changed.connect(_on_faction_changed)

# ── What the buttons do ───────────────────────────────────────────────

# The list shows the items whose names hold `filter` (all of them for ""),
# the first one chosen, each with its picture and what kind of thing it is.
func _refresh_item_list(filter: String) -> void:
	_filtered_items.clear()
	var entries: Array = []
	var needle := filter.to_lower().strip_edges()
	for item: ItemData in ItemRegistry.all_items():
		if needle == "" or needle in item.item_name.to_lower():
			_filtered_items.append(item)
			entries.append({
				"text": item.item_name,
				"picture": item.icon if item.icon != null else Icons.item(item.item_name),
				"mid": String(ItemData.Type.keys()[item.type]).capitalize(),
			})
	_item_list.set_rows(entries)
	_item_list.selected = -1 if entries.is_empty() else 0
	_item_list.scroll_vertical = 0

func _on_item_filter_changed(text: String) -> void:
	_refresh_item_list(text)

func _on_item_row_pressed(index: int, button: MouseButton) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		_give_item_at(index)

func _on_give_selected_item() -> void:
	if _item_list.selected < 0:
		CombatLog.add_line("Select an item first.", CombatLog.MsgType.INFO)
		return
	_give_item_at(_item_list.selected)

func _give_item_at(index: int) -> void:
	if index < 0 or index >= _filtered_items.size():
		return
	_ask_for(_filtered_items[index], int(_item_qty.value))

# Asks the server for an item and says what was asked. Whether it is given is
# the server's to decide (a GM account, room in the bags), so the line never
# says it was; a refusal is the server's own line.
func _ask_for(item: ItemData, qty: int) -> void:
	if _grant(item, qty):
		CombatLog.add_line(SAID_ASKED % [qty, item.item_name], CombatLog.MsgType.INFO)

# Ask for an item SERVER-SIDE via the dev-gated GmCommand "give <name>" (the
# item is server-recorded, not a client-only ghost). It needs a registry item
# (a real item_name in items.toml); the shortcut buttons all use registry
# .tres. True when the request was sent.
func _grant(item: ItemData, qty: int = 1) -> bool:
	if item == null or qty <= 0:
		return false
	if not _require_connection():
		return false
	Net.broadcast_gm_command("give %s %d" % [item.item_name, qty])
	return true

# The server-routed buttons need the world connection; say so instead of
# sending into nothing.
func _require_connection() -> bool:
	if Net.is_app_ready():
		return true
	CombatLog.add_line("TestPanel: not connected to the world server.", CombatLog.MsgType.INFO)
	return false

func _on_time_slider_changed(value: float) -> void:
	TimeOfDay.time_of_day = value / 24.0
	_time_label.text = TimeOfDay.get_time_string()

func _set_time(hour: float) -> void:
	TimeOfDay.time_of_day = hour / 24.0
	_time_slider.value = hour
	_time_label.text = TimeOfDay.get_time_string()

func _spawn_normal_enemy() -> void:
	var data: Dictionary = NORMAL_MOBS[_normal_mob_opt.selected]
	# Ask the SERVER to spawn it (dev-gated) so the mob is a real world
	# creature: server combat, XP, loot, corpse, quest kill credit.
	if not _require_connection():
		return
	Net.send_dev_spawn_mob(data["name"], data["level"], data["max_hp"],
		data["base_damage"], data["move_speed"], data["aggro_range"])

func _spawn_named_enemy() -> void:
	var keys: Array = NamedMobDefinitions.ALL.keys()
	if keys.is_empty():
		return
	var key: String = keys[_named_mob_opt.selected]
	var def: Dictionary = NamedMobDefinitions.ALL[key]
	# Spawn a REAL server mob via DevSpawnMob so kills give XP + quest credit
	# and it drops a server corpse. The server recovers the named id from the
	# display name it is sent; the stats are the named multipliers on the base
	# enemy (max_hp 50 / base_damage 5).
	if not _require_connection():
		return
	var lvl: int = int(def.get("level", 5))
	var hp: float = 50.0 * float(def.get("hp_mult", 1.0))
	var dmg: int = int(round(5.0 * float(def.get("damage_mult", 1.0))))
	Net.send_dev_spawn_mob(String(def.get("display_name", key)), lvl, hp, dmg, 3.0, 9.0)

func _despawn_all_enemies() -> void:
	# The server owns the mobs, so ask it (dev-gated, audited) to remove every
	# unowned enemy in view; the despawns arrive as ordinary EntityDespawn and
	# the server says how many went. Called by name so a wire layer without the
	# send costs this button, not the panel's script.
	if not _require_connection():
		return
	if Net.has_method("send_dev_despawn_enemies"):
		Net.call("send_dev_despawn_enemies")
	else:
		CombatLog.add_line("TestPanel: this build's wire layer cannot despawn enemies online.",
			CombatLog.MsgType.INFO)

func _on_test_hit_target() -> void:
	var t = _resolve_peer_target()
	if t == null:
		return
	Net.broadcast_hit(t.char_id, 20, false, NetProtocol.DamageType.PHYSICAL)
	DamageNumbers.spawn_damage(t.global_position, 20, false)

func _on_test_miss_target() -> void:
	var t = _resolve_peer_target()
	if t == null:
		return
	Net.broadcast_miss(t.char_id)
	DamageNumbers.spawn_miss(t.global_position)

func _on_test_evade_target() -> void:
	var t = _resolve_peer_target()
	if t == null:
		return
	Net.broadcast_evade(t.char_id)
	DamageNumbers.spawn_miss(t.global_position)

# Group-check rather than `is RemotePlayer` to avoid any class_name lookup
# fragility, and tell the user why we no-op'd so a quiet failure doesn't
# look like a bug in the broadcast path.
func _resolve_peer_target():
	var t = Combat.current_target
	if t == null or not is_instance_valid(t):
		CombatLog.add_line("Test Panel: no target — left-click a remote player first.", CombatLog.MsgType.INFO)
		return null
	if not t.is_in_group("remote_players"):
		CombatLog.add_line("Test Panel: target is not a remote player.", CombatLog.MsgType.INFO)
		return null
	return t

func _set_faction(id: String, slider: HSlider) -> void:
	if not _require_connection():
		return
	if not Net.dev_set_faction(id, slider.value):
		CombatLog.add_line("TestPanel: this build's wire layer cannot set factions.",
			CombatLog.MsgType.INFO)

func _on_faction_changed(id: String, _faction_name: String, standing: float, level: int) -> void:
	if _faction_labels.has(id):
		_faction_labels[id].text = "%d (%s)" % [roundi(standing), Alignment.faction_level_name(level)]
	if _faction_sliders.has(id):
		_faction_sliders[id].set_value_no_signal(standing)
		_faction_numbers[id].text = "%d" % roundi(standing)

func _full_heal() -> void:
	# HP / MP / stamina are all server-authoritative. A client-only set is overwritten by the next update — and for MP it won't unblock
	# casting, since the server gates mana independently (this bit us in
	# playtest: bars looked full while the server still rejected for
	# "insufficient mana"). Route through HealSelf, which the server treats as
	# a full dev restore (HP + MP + stamina) and fans the authoritative values
	# back. Always send — even at full HP — so a drained-mana top-off reaches
	# the server. The local sets below are optimistic for an instant bar fill.
	if Net.is_app_ready():
		Net.broadcast_heal_self(maxi(int(PlayerStats.max_hp - PlayerStats.hp), 0))
	PlayerStats.set_hp(PlayerStats.max_hp)
	PlayerStats.set_mp(PlayerStats.max_mp)
	PlayerStats.set_stamina(PlayerStats.max_stamina)

# Shows or hides the wire outlines of the zone's obstacle data (what stops a
# body and blocks a cast), drawn over the scenery. A view only: client-side,
# nothing is sent.
func _toggle_obstacle_outlines() -> void:
	var showing := ZoneObstacleOutlines.toggle(get_tree().current_scene)
	CombatLog.add_line("Obstacle outlines %s (red stops a body, blue blocks sight only)." % ("on" if showing else "off"), CombatLog.MsgType.INFO)

# The fall tool: the server (dev-gated, audited) lifts the GM straight up and
# lets the ordinary fall rule land them, so a landing can be seen anywhere,
# the flat ground included (the cost is the fall's own: 0.15 times the square
# of the metres past the first two). Called by name so a wire layer without
# the send costs these buttons, not the panel.
func _fling(height: float) -> void:
	if not _require_connection():
		return
	if Net.has_method("send_dev_fling"):
		Net.call("send_dev_fling", height)
	else:
		CombatLog.add_line("TestPanel: this build's wire layer cannot fling.", CombatLog.MsgType.INFO)

# GM flight (docs/design/handoff_gm_flight.md): the body flies itself and tells
# the server on the GM line; 0 lands. The same path as /fly and the double tap.
func _fly(speed: float) -> void:
	if not _require_connection():
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if speed <= 0.0:
		player.stop_flight()
	else:
		player.start_flight(speed)

func _trigger_death() -> void:
	# The server owns HP and every death, so this asks it for a dev DamageSelf
	# of the whole bar (GM-gated and audited); its death sweep kills and the
	# HealthUpdate(0) drives PlayerDeath here.
	Net.broadcast_damage_self(int(ceil(PlayerStats.max_hp)) + 1)

# Slice 0 test aid — push xp through the server's leveling path via the raw
# GrantQuestXp message (DEV-ONLY server-side as of PD_W0023, like Full Heal —
# needs PD_DEV_CMDS=1 or it's silently ignored) so a tester can reach level 5+
# quickly to verify the death penalty / de-level without grinding.
func _grant_test_xp() -> void:
	Net.grant_quest_xp(250)

# Grant exactly the xp needed to reach the next level (one level per click), so a
# tester can climb to a spell's min_level without hundreds of +250s. Curve-agnostic
# (it reads the live xp_to_next), and routes through the same dev-gated
# GrantQuestXp path; the server's award_xp resolves the level-up and fans LevelUp back.
func _level_up_test() -> void:
	var needed: int = PlayerStats.xp_to_next - PlayerStats.xp
	if needed < 1:
		needed = 1
	Net.grant_quest_xp(needed)

# Dev coin grants. Coins are server-authoritative, so route through
# GiveCoins (PD_DEV_CMDS-gated) and do NOT fill locally — if the server
# silently ignores the grant, the wallet visibly not moving is the correct
# signal (the optimistic fill on Full Heal masked exactly this once).
# Raw copper on purpose: 1,000 coins = 20 weight, the encumbrance driver.
func _give_copper_hoard() -> void:
	_give_coins(0, 0, 0, 1000)

func _give_mixed_purse() -> void:
	_give_coins(1, 5, 5, 0)

# Negative grant; the server handler floors each stack at 0, so this
# empties the wallet regardless of holdings.
func _clear_money() -> void:
	const WIPE := -1_000_000_000
	_give_coins(WIPE, WIPE, WIPE, WIPE)

func _give_coins(p: int, g: int, s: int, c: int) -> void:
	if not _require_connection():
		return
	Net.broadcast_give_coins(p, g, s, c)

func _give_consumables() -> void:
	# Registry items (were runtime-built ghosts — the server never knew them, so
	# they'd desync online). bread_loaf / water_flask are real items.toml entries.
	var bread: ItemData = load("res://data/loot/items/bread_loaf.tres")
	var water: ItemData = load("res://data/loot/items/water_flask.tres")
	if bread == null or water == null:
		CombatLog.add_line("Failed to load bread/water.", CombatLog.MsgType.INFO)
		return
	if not _require_connection():
		return
	_ask_for(bread, 5)
	_ask_for(water, 5)

func _add_test_quest() -> void:
	# Definition lives in QuestDefinitions.ALL (PD_W0024) so the server
	# snapshot can rebuild it after a relog — the panel only invokes it.
	var ok := QuestManager.add_quest(QuestDefinitions.ALL["test_q1"])
	if ok:
		CombatLog.add_line("Quest added: Slay the Infected Wolves.", CombatLog.MsgType.INFO)
	else:
		CombatLog.add_line("Quest already in journal.", CombatLog.MsgType.INFO)

# test_q1's turn-in NPC doesn't exist, so this button IS the turn-in. As of
# PD_W0024 the server counts the five wolf kills itself and REJECTS the
# turn-in until they're done (a visible combat-log line says why) — kill five
# dev-spawned Wolves first. Pays once per character, ever.
func _complete_test_quest() -> void:
	QuestManager.complete_quest("test_q1")

func _give_crafting_materials() -> void:
	var mats: Array[Dictionary] = [
		# Smelting / Blacksmithing / Weaponsmithing
		{"p": "res://data/loot/items/copper_ore.tres",    "qty": 10},
		{"p": "res://data/loot/items/tin_ore.tres",       "qty": 10},
		{"p": "res://data/loot/items/iron_ore.tres",      "qty": 10},
		{"p": "res://data/loot/items/coal.tres",          "qty": 20},
		{"p": "res://data/loot/items/metal_bits.tres",    "qty": 10},
		{"p": "res://data/loot/items/smithing_hammer.tres", "qty": 1},
		{"p": "res://data/loot/items/pickaxe.tres",        "qty": 1},
		# Tanning / Leatherworking
		{"p": "res://data/loot/items/tattered_pelt.tres",       "qty": 4},
		{"p": "res://data/loot/items/damaged_wolf_pelt.tres",   "qty": 4},
		{"p": "res://data/loot/items/fresh_wolf_pelt.tres",     "qty": 4},
		{"p": "res://data/loot/items/sinew.tres",               "qty": 8},
		{"p": "res://data/loot/items/sewing_needle.tres",       "qty": 1},
		# Tailoring
		{"p": "res://data/loot/items/cloth_scraps.tres",  "qty": 10},
		{"p": "res://data/loot/items/flax.tres",          "qty": 10},
		{"p": "res://data/loot/items/linen_thread.tres",  "qty": 6},
		# Alchemy
		{"p": "res://data/loot/items/feverfew.tres",      "qty": 6},
		{"p": "res://data/loot/items/bloodmoss.tres",     "qty": 6},
		{"p": "res://data/loot/items/wormwood.tres",      "qty": 6},
		{"p": "res://data/loot/items/empty_vial.tres",    "qty": 10},
		# Baking
		{"p": "res://data/loot/items/flour.tres",         "qty": 6},
		{"p": "res://data/loot/items/water_flask.tres",   "qty": 6},
		{"p": "res://data/loot/items/wolf_meat.tres",     "qty": 4},
		{"p": "res://data/loot/items/raw_egg.tres",       "qty": 4},
		# Brewing
		{"p": "res://data/loot/items/barley.tres",        "qty": 4},
		{"p": "res://data/loot/items/hops.tres",          "qty": 4},
		{"p": "res://data/loot/items/yeast.tres",         "qty": 4},
		{"p": "res://data/loot/items/empty_bottle.tres",  "qty": 4},
		# Fletching
		{"p": "res://data/loot/items/hardwood_shaft.tres",  "qty": 10},
		{"p": "res://data/loot/items/flint.tres",           "qty": 10},
		{"p": "res://data/loot/items/feather.tres",         "qty": 10},
		# Jewelry Crafting
		{"p": "res://data/loot/items/silver_ore.tres",      "qty": 6},
		{"p": "res://data/loot/items/tarnished_silver_setting.tres", "qty": 3},
		{"p": "res://data/loot/items/rough_ruby.tres",      "qty": 2},
		# Pottery
		{"p": "res://data/loot/items/lump_of_clay.tres",    "qty": 6},
	]
	if not _require_connection():
		return
	var given := 0
	var load_failed := 0
	for entry: Dictionary in mats:
		var path: String = entry.get("p", "")
		var qty: int = int(entry.get("qty", 1))
		var item: ItemData = load(path) as ItemData
		if item == null:
			DebugLog.warn("[TestPanel] Failed to load %s" % path)
			load_failed += 1
			continue
		if _grant(item, qty):
			given += 1
	CombatLog.add_line(SAID_ASKED_MATERIALS % given, CombatLog.MsgType.INFO)
	if load_failed > 0:
		CombatLog.add_line(SAID_NOT_LOADED % load_failed, CombatLog.MsgType.INFO)

func _give_bow() -> void:
	# Registry .tres so the item resolves in items.toml (the server Attack
	# handler reads damage/is_ranged from the path; _grant sends it by name so
	# the server grants its own copy).
	var src: ItemData = load("res://data/loot/items/hunters_shortbow.tres")
	if src == null:
		CombatLog.add_line("Failed to load Hunter's Shortbow.", CombatLog.MsgType.INFO)
		return
	_ask_for(src, 1)

func _give_proc_weapon() -> void:
	var src: ItemData = load("res://data/loot/items/flamebrand.tres")
	if src == null:
		CombatLog.add_line("Failed to load Flamebrand.", CombatLog.MsgType.INFO)
		return
	_ask_for(src, 1)

func _give_bags() -> void:
	# Registry bag (was a runtime-built ghost). small_pouch is a real 6-slot bag
	# in items.toml; grant two so there's room to organise a loadout.
	var bag: ItemData = load("res://data/loot/items/small_pouch.tres")
	if bag == null:
		CombatLog.add_line("Failed to load a bag.", CombatLog.MsgType.INFO)
		return
	_ask_for(bag, 2)
