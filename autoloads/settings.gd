extends Node

const SAVE_PATH := "user://settings.cfg"
# Where a run started with a script of its own saves (godot -s tools/...,
# every check and probe). Such a run reads the player's settings as the game
# does and must never write them: a test that binds a key or moves a chat
# window would otherwise leave that in the player's own file.
const TOOL_SAVE_PATH := "user://settings_tool_run.cfg"  # ToolRun.path(SAVE_PATH)

# Reserved keys cannot be rebound: they're hardcoded for chat (Enter, and
# "/", which opens the chat line with the slash typed) and menu navigation
# (Escape). Enforced at both rebind-commit and load time.
const RESERVED_KEYS: Array[int] = [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_SLASH]

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160),
]

const REBINDABLE_ACTIONS: Array[Dictionary] = [
	{id = "toggle_character",  label = "Character Window",  category = "Windows",  default_key = KEY_C},
	{id = "toggle_inventory",  label = "Inventory",          category = "Windows",  default_key = KEY_I},
	{id = "toggle_crafting",   label = "Tradeskill Window", category = "Windows",  default_key = KEY_K},
	{id = "toggle_spell_book",    label = "Spellbook",         category = "Windows",  default_key = KEY_B},
	{id = "toggle_quest_journal", label = "Quest Journal",     category = "Windows",  default_key = KEY_J},
	{id = "interact",          label = "Interact / Talk",   category = "World",    default_key = KEY_F},
	{id = "target_cycle",      label = "Cycle Target",      category = "Combat",   default_key = KEY_TAB},
	{id = "target_self",       label = "Target Self",       category = "Combat",   default_key = KEY_F1},
	{id = "target_group_1",    label = "Target Group 1",    category = "Combat",   default_key = KEY_F2},
	{id = "target_group_2",    label = "Target Group 2",    category = "Combat",   default_key = KEY_F3},
	{id = "target_group_3",    label = "Target Group 3",    category = "Combat",   default_key = KEY_F4},
	{id = "target_group_4",    label = "Target Group 4",    category = "Combat",   default_key = KEY_F5},
	{id = "target_group_5",    label = "Target Group 5",    category = "Combat",   default_key = KEY_F6},
	{id = "toggle_auto_attack",label = "Toggle Auto Attack",category = "Combat",   default_key = KEY_Q},
	{id = "toggle_mouselook",  label = "Toggle Mouselook",  category = "Camera",   default_key = KEY_F12},
	{id = "cycle_view",        label = "Cycle Camera View", category = "Camera",   default_key = KEY_F9},
	{id = "move_forward",      label = "Move Forward",      category = "Movement", default_key = KEY_W},
	{id = "move_backward",     label = "Move Back",         category = "Movement", default_key = KEY_S},
	{id = "move_left",         label = "Strafe Left",       category = "Movement", default_key = KEY_A},
	{id = "move_right",        label = "Strafe Right",      category = "Movement", default_key = KEY_D},
	{id = "jump",              label = "Jump",              category = "Movement", default_key = KEY_SPACE},
	{id = "toggle_autorun",    label = "Autorun",           category = "Movement", default_key = KEY_BACKSLASH},
	{id = "toggle_crouch",     label = "Crouch",            category = "Movement", default_key = KEY_X},
	{id = "toggle_sit",        label = "Sit / Rest",        category = "Movement", default_key = KEY_Z},
	# The down key and the boost key: Minecraft's sneak and sprint. Held, not
	# toggled, so neither can share Crouch's X. Down dives a swimmer (everyone;
	# the jump key rises) and lowers a GM in flight
	# (docs/design/handoff_gm_flight.md); the boost is read by a GM's body only.
	{id = "fly_down",          label = "Swim / Fly Down",   category = "Movement", default_key = KEY_SHIFT},
	{id = "fly_boost",         label = "Fly Boost (GM)",    category = "Movement", default_key = KEY_CTRL},
]

# Audio (0.0 – 1.0 linear)
var master_volume: float = 1.0
var music_volume: float = 0.8
var sfx_volume: float = 1.0
var ui_volume: float = 1.0

# Graphics
var window_mode: int = 0       # 0=windowed, 1=fullscreen, 2=borderless
var vsync_mode: int = 1        # 0=disabled, 1=enabled, 2=adaptive
var resolution_index: int = 2  # index into RESOLUTIONS; -1 = don't touch
var ui_scale: float = 1.0      # the options slider, a multiplier on the canvas_items stretch (0.75 to 1.5)
# One of GraphicsQuality's levels. The zone listens (scripts/zone/zone_light.gd).
var graphics_quality: int = GraphicsQuality.MEDIUM
signal graphics_quality_changed(level: int)

# The in-game UI scale is the slider times this dial. Deliberately separate
# from login.gd's LOGIN_UI_SCALE (user call, 2026-09-23): the launcher scales
# the window for itself, and the HUD applies this one the moment the world is
# on screen. Turn this dial for the HUD only; the slider is the player's.
# (From 2026-09-23 to 2026-11-11 the HUD reset the window to the dial alone,
# so the saved slider value was thrown away at every login and held only
# after an Apply in the same session.)
const GAME_UI_SCALE := 1.0

# Floating combat text
var floating_text_enabled: bool = true
var floating_text_damage:  bool = true
var floating_text_heals:   bool = true
var floating_text_misses:  bool = true
var floating_text_xp:      bool = false
# The UI colour (Options, Interface): "" for Rime Iron as painted, else an html
# colour the kit is recoloured to (RimeTheme.tinted).
var ui_color: String = ""

# Keybinds: action_id -> Key enum value
var keybinds: Dictionary = {}

# Chat windows: array of dicts {id, name, x, y, w, h}. Empty on first
# run; ChatWindowManager seeds a single default window if so.
var chat_windows: Array = []

func _ready() -> void:
	load_settings()
	apply_all()

func apply_all() -> void:
	apply_audio()
	apply_graphics()
	apply_keybinds()
	apply_ui_color()

# ── UI colour ────────────────────────────────────────────────────────────────

# The project theme (gui/theme/custom, Rime Iron as painted) is what every
# Control falls back to: the HUD sits under CanvasLayers, which break theme
# inheritance from the root window. So a colour is applied by building the
# theme again from the recoloured kit and pouring it into that resource in
# place; its change signal repaints every Control at once. As painted and never
# changed, nothing needs doing.
var _ui_color_applied := ""
# The mouse pointers are the kit's too, and are set once even when the colour
# is the painted one.
var _pointers_applied := false

func apply_ui_color() -> void:
	if ui_color == _ui_color_applied:
		if not _pointers_applied:
			RimeTheme.apply_pointers(RimeTheme.load_kit())
			_pointers_applied = true
		return
	var kit := RimeTheme.load_kit()
	var target := RimeTheme.base_color(kit) if ui_color == "" else Color.from_string(ui_color, RimeTheme.base_color(kit))
	kit = RimeTheme.tinted(kit, target)
	var theme := RimeTheme.build(kit)
	var project := ThemeDB.get_project_theme()
	if theme != null and project != null:
		project.clear()
		project.merge_with(theme)
	UITheme.apply_kit(kit)
	RimeTheme.apply_pointers(kit)
	_pointers_applied = true
	_ui_color_applied = ui_color

# ── Audio ─────────────────────────────────────────────────────────────────────

func apply_audio() -> void:
	_set_bus_volume("Master", master_volume)
	_set_bus_volume("Music",  music_volume)
	_set_bus_volume("SFX",    sfx_volume)
	_set_bus_volume("UI",     ui_volume)

func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear))

# ── Graphics ──────────────────────────────────────────────────────────────────

func apply_graphics() -> void:
	const MODES := [
		DisplayServer.WINDOW_MODE_WINDOWED,
		DisplayServer.WINDOW_MODE_FULLSCREEN,
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,
	]
	const VSYNC_MODES := [
		DisplayServer.VSYNC_DISABLED,
		DisplayServer.VSYNC_ENABLED,
		DisplayServer.VSYNC_ADAPTIVE,
	]

	var target_mode: DisplayServer.WindowMode = MODES[window_mode]
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)

	var target_vsync: DisplayServer.VSyncMode = VSYNC_MODES[vsync_mode]
	if DisplayServer.window_get_vsync_mode() != target_vsync:
		DisplayServer.window_set_vsync_mode(target_vsync)

	if resolution_index >= 0 and resolution_index < RESOLUTIONS.size():
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_size(RESOLUTIONS[resolution_index])

	apply_ui_scale()
	graphics_quality_changed.emit(graphics_quality)

func game_ui_scale() -> float:
	return GAME_UI_SCALE * clampf(ui_scale, 0.5, 2.0)

# One home for the window's scale in game: the options screen's Apply (through
# apply_graphics) and the HUD's _ready both land here.
func apply_ui_scale() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.content_scale_factor = game_ui_scale()

# ── Keybinds ──────────────────────────────────────────────────────────────────

func apply_keybinds() -> void:
	for action: Dictionary in REBINDABLE_ACTIONS:
		var id: String = action.id
		if not keybinds.has(id):
			keybinds[id] = action.default_key
		if not InputMap.has_action(id):
			InputMap.add_action(id)
		InputMap.action_erase_events(id)
		var key: int = keybinds[id]
		if key != KEY_NONE:
			var ev := InputEventKey.new()
			ev.keycode = key as Key
			InputMap.action_add_event(id, ev)

# ── Persist ───────────────────────────────────────────────────────────────────

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master",              master_volume)
	cfg.set_value("audio", "music",               music_volume)
	cfg.set_value("audio", "sfx",                 sfx_volume)
	cfg.set_value("audio", "ui",                  ui_volume)
	cfg.set_value("graphics", "window_mode",      window_mode)
	cfg.set_value("graphics", "vsync_mode",       vsync_mode)
	cfg.set_value("graphics", "resolution_index", resolution_index)
	cfg.set_value("graphics", "ui_scale",         ui_scale)
	# What suits the card is not kept as a choice: it goes on suiting the card.
	if graphics_quality != GraphicsQuality.first_choice():
		cfg.set_value("graphics", "quality",      graphics_quality)
	cfg.set_value("interface", "floating_text_enabled", floating_text_enabled)
	cfg.set_value("interface", "floating_text_damage",  floating_text_damage)
	cfg.set_value("interface", "floating_text_heals",   floating_text_heals)
	cfg.set_value("interface", "floating_text_misses",  floating_text_misses)
	cfg.set_value("interface", "floating_text_xp",      floating_text_xp)
	cfg.set_value("interface", "ui_color",              ui_color)
	for action: Dictionary in REBINDABLE_ACTIONS:
		cfg.set_value("keybinds", action.id, keybinds.get(action.id, action.default_key))
	cfg.set_value("chat", "windows", chat_windows)
	cfg.save(save_path())

# The graphics quality a settings file asks for: the one saved, or what suits the
# card. A tool's pictures and timings are of one level on every machine, whoever
# plays on it: Medium, until the tool asks for another.
func quality_in(cfg: ConfigFile, for_a_tool: bool = ToolRun.is_one()) -> int:
	if for_a_tool:
		return GraphicsQuality.MEDIUM
	return GraphicsQuality.from_saved(cfg.get_value("graphics", "quality", -1))

# The file a save goes to: the player's, or the scratch file in a tool run
# (ToolRun has the rule; everything that writes a player file keeps it).
func save_path() -> String:
	return ToolRun.path(SAVE_PATH)

func is_reserved_key(keycode: int) -> bool:
	return keycode in RESERVED_KEYS

func load_settings() -> void:
	var cfg := ConfigFile.new()
	var found := cfg.load(SAVE_PATH) == OK
	graphics_quality = quality_in(cfg)
	if not found:
		return
	master_volume    = cfg.get_value("audio",    "master",           1.0)
	music_volume     = cfg.get_value("audio",    "music",            0.8)
	sfx_volume       = cfg.get_value("audio",    "sfx",              1.0)
	ui_volume        = cfg.get_value("audio",    "ui",               1.0)
	window_mode      = cfg.get_value("graphics", "window_mode",      0)
	vsync_mode       = cfg.get_value("graphics", "vsync_mode",       1)
	resolution_index = cfg.get_value("graphics", "resolution_index", 2)
	ui_scale         = clampf(cfg.get_value("graphics", "ui_scale",  1.0), 0.5, 2.0)
	floating_text_enabled = cfg.get_value("interface", "floating_text_enabled", true)
	floating_text_damage  = cfg.get_value("interface", "floating_text_damage",  true)
	floating_text_heals   = cfg.get_value("interface", "floating_text_heals",   true)
	floating_text_misses  = cfg.get_value("interface", "floating_text_misses",  true)
	floating_text_xp      = cfg.get_value("interface", "floating_text_xp",      false)
	ui_color              = str(cfg.get_value("interface", "ui_color", ""))
	var sanitized := false
	for action: Dictionary in REBINDABLE_ACTIONS:
		var saved: int = cfg.get_value("keybinds", action.id, action.default_key)
		# Reserved keys (Enter/Escape) are hardcoded for chat/menus and cannot be
		# rebound. If a saved binding hit one, reset it to the default.
		if saved in RESERVED_KEYS:
			saved = action.default_key
			sanitized = true
		keybinds[action.id] = saved
	chat_windows = cfg.get_value("chat", "windows", [])
	if sanitized:
		save_settings()
