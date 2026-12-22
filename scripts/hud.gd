extends CanvasLayer

const _OptionsScreenScene   := preload("res://scenes/options_screen.tscn")
const _CraftingWindowScene  := preload("res://scenes/crafting_window.tscn")
const _VendorWindowScene    := preload("res://scenes/vendor_window.tscn")
const _BankWindowScene      := preload("res://scenes/bank_window.tscn")
const _HudDeathScreenScene  := preload("res://scenes/hud_death_screen.tscn")
const _HudNoticesScene      := preload("res://scenes/hud_notices.tscn")
const _HudClockScene        := preload("res://scenes/hud_clock.tscn")
const _QuestionWindowScene  := preload("res://scenes/question_window.tscn")
const _ModalPromptScene     := preload("res://scenes/modal_prompt.tscn")
const _HudDisconnectNoticeScene := preload("res://scenes/hud_disconnect_notice.tscn")
const _HudCastBarScene      := preload("res://scenes/hud_cast_bar.tscn")
const _HudBreathBarScene    := preload("res://scenes/hud_breath_bar.tscn")
const _HudBuffBarScene      := preload("res://scenes/hud_buff_bar.tscn")
const _HudDebuffBarScene    := preload("res://scenes/hud_debuff_bar.tscn")
const _HudPetPanelScene     := preload("res://scenes/hud_pet_panel.tscn")
const _HudHungerPanelScene  := preload("res://scenes/hud_hunger_panel.tscn")
# The gap between the HUD's standing pieces at their default spots.
const HUD_PIECE_GAP := 6.0
# What the notices above the hotbar say (HudNotices), and the mark each wears.
const NOTICE_RESTING := "Resting"
const NOTICE_CAMP := "Making camp: %d"
const NOTICE_FLYING := "Flying %d m/s"
const NOTICE_HELM := "At the helm of the %s"
const NOTICE_ABOARD := "Aboard the %s"
const NOTICE_DECK := "On the deck of the %s"
const NOTICE_ENCUMBERED := "Encumbered  %.1f / %.1f"
const NOTICE_OVERLOADED := "Overloaded  %.1f / %.1f"
const MARK_RESTING := "sitting"
const MARK_CAMP := "camping"
const MARK_FLYING := "flying"
const MARK_AFLOAT := "swimming"
const MARK_ENCUMBERED := "encumbered"
const MARK_OVERLOADED := "overloaded"
# The resurrection offer's window.
const RES_TITLE := "Resurrection"
const RES_OFFER := "%s offers to resurrect you."
const RES_NOTE := "Accept to be brought to your corpse and given back %d%% of the experience that death cost."
const RES_YES := "Accept"
const RES_NO := "Decline"
const _HudGroupPanelScene   := preload("res://scenes/hud_group_panel.tscn")
const _HudChatCommands      := preload("res://scripts/hud_chat_commands.gd")
const _TrackWindowScene     := preload("res://scenes/track_window.tscn")
const _SpellBookScene       := preload("res://scenes/spell_book.tscn")
const _QuestJournalScene    := preload("res://scenes/quest_journal.tscn")
const _DialogueWindowScene  := preload("res://scenes/dialogue_window.tscn")
const _InspectWindowScene   := preload("res://scenes/inspect_window.tscn")
const _TradeWindowScene     := preload("res://scenes/trade_window.tscn")
const _ChatSettingsScene    := preload("res://scenes/chat_settings_window.tscn")
const _SocialWindowScene    := preload("res://scenes/social_window.tscn")
const _DebugConsoleScene    := preload("res://scenes/debug_console.tscn")

@onready var health_bar: ProgressBar = $Panel/Frame/Bars/HealthBar
@onready var stamina_bar: ProgressBar = $Panel/Frame/Bars/StaminaBar
@onready var mana_bar: ProgressBar = $Panel/Frame/Bars/ManaBar
@onready var character_window: Panel = $CharacterWindow
@onready var target_frame: Panel = $TargetFrame
@onready var target_name_label: Label = $TargetFrame/Frame/Header/NameLabel
@onready var target_level_label: Label = $TargetFrame/Frame/Header/LevelLabel
# Distance to the target, refreshed every frame while the frame is shown. Added
# 2026-10-06 as a testing aid (standing at an exact range from a mob); may stay.
@onready var target_distance_label: Label = $TargetFrame/Frame/Info/DistanceLabel
@onready var target_hp_bar: ProgressBar = $TargetFrame/Frame/Bars/HPBar
@onready var target_mp_bar: ProgressBar = $TargetFrame/Frame/Bars/MPBar
@onready var target_st_bar: ProgressBar = $TargetFrame/Frame/Bars/StaminaBar
@onready var target_cast_bar: ProgressBar = $TargetFrame/Frame/Cast/CastBar
@onready var target_cast_label: Label = $TargetFrame/Frame/Cast/CastLabel
@onready var _target_content: VBoxContainer = $TargetFrame/Frame
@onready var _target_cast_row: HBoxContainer = $TargetFrame/Frame/Cast
@onready var _target_foot_row: HBoxContainer = $TargetFrame/Frame/Info
@onready var _target_buff_icons: HFlowContainer = $TargetFrame/Frame/Buffs

# The lines that say what state the player is in (flying, over-laden,
# resting, making camp), stacked above the hotbar.
var _notices: HudNotices = null
# The resurrection offer (Accept / Decline), shown by
# Net.world_resurrect_offer; the corpse's id goes back with the answer.
var _res_prompt: QuestionWindow = null
var _res_corpse_id: int = -1
# The /camp countdown. Driven by Net.world_camp_update; ticks locally in
# _process while _camp_active. The server owns the real timer and the logout.
var _camp_active: bool = false
var _camp_seconds_left: float = 0.0
var _hp_label: Label = null
var _mp_label: Label = null
var _sta_label: Label = null
var _xp_bar: ProgressBar = null
@onready var _player_name_label: Label = $Panel/Frame/Header/PlayerNameLabel
@onready var _player_level_label: Label = $Panel/Frame/Header/LevelLabel

var _window_stack: Array = []
var _tracked_target = null
var _player: Node3D = null
var _options_screen: Panel = null
var _crafting_window: Panel = null
var _vendor_window: Panel = null
var _bank_window: Panel = null

var _group_panel = null
var _pet_panel = null
var _chat_commands = null
var _hunger_panel: Control = null
var _buff_bar: Control = null
var _debuff_bar: Control = null
var _track_window: TrackWindow = null
var _spell_book: Panel = null
var _quest_journal: Panel = null
var _dialogue_window: Panel = null
var _inspect_window: InspectWindow = null
var _trade_window: TradeWindow = null
var _debug_console: DebugConsole = null
var _target_hp_label: Label = null
var _target_mp_label: Label = null
var _target_st_label: Label = null

# The target's own target: a row at the foot of the target frame.
var _tot_frame: Control = null
var _tot_name_label: Label = null
var _tot_hp_bar: ProgressBar = null
var _tot_hp_label: Label = null
# Track 21B — node the ToT frame is currently rendering. Cached so
# we can disconnect its hp/death signals on retarget without a
# scene-tree walk; null when ToT is hidden or pointing at the local
# player (PlayerStats is the source there).
var _tot_entity: Node = null

var _self_targeted: bool = false

# How far away /inspect works, in metres. Tighter than the server's own
# INSPECT_RANGE (30 m) on purpose: the server gate is the backstop against a
# modified client, and this one is what an honest player actually meets.
const INSPECT_RANGE := 20.0
# What the "/" key opens the chat line holding.
const CHAT_COMMAND_PREFIX := "/"

func _ready() -> void:
	# The launcher scales the window for itself (login.gd's LOGIN_UI_SCALE);
	# the world takes the player's saved UI scale back the moment it is on
	# screen (GameSettings.GAME_UI_SCALE times the options slider).
	GameSettings.apply_ui_scale()
	get_viewport().gui_focus_changed.connect(_on_gui_focus_changed)
	# The player frame: the bars in the kit's look, each value in its own
	# column to the right of its bar.
	UITheme.style_bar(health_bar, UITheme.C_BAR_HP, false)
	UITheme.style_bar(stamina_bar, UITheme.C_BAR_STAMINA, false)
	UITheme.style_bar(mana_bar, UITheme.C_BAR_MANA, false)
	_hp_label = $Panel/Frame/Bars/HPValue
	_mp_label = $Panel/Frame/Bars/MPValue
	_sta_label = $Panel/Frame/Bars/STAValue

	# The target frame: the same rows as the player frame (caption, bar,
	# value), only the rows the target has; it grows and shrinks to fit.
	UITheme.style_bar(target_hp_bar, UITheme.C_BAR_HP, false)
	UITheme.style_bar(target_mp_bar, UITheme.C_BAR_MANA, false)
	UITheme.style_bar(target_st_bar, UITheme.C_BAR_STAMINA, false)
	_target_hp_label = $TargetFrame/Frame/Bars/HPValue
	_target_mp_label = $TargetFrame/Frame/Bars/MPValue
	_target_st_label = $TargetFrame/Frame/Bars/STAValue
	_target_content.minimum_size_changed.connect(_fit_target_frame)
	_fit_target_frame()
	# Cast bar uses XP color (warm gold). Distinct enough from the mana
	# blue and stamina yellow that the player can tell at a glance.
	UITheme.style_bar(target_cast_bar, UITheme.C_BAR_XP, false)
	_show_target_row(target_mp_bar, false)
	_show_target_row(target_st_bar, false)
	_target_cast_row.visible = false
	_target_buff_icons.visible = false

	PlayerStats.hp_changed.connect(_on_hp_changed)
	PlayerStats.mp_changed.connect(_on_mp_changed)
	PlayerStats.stamina_changed.connect(_on_stamina_changed)
	Combat.target_changed.connect(_on_target_changed)
	target_frame.visible = false
	$Panel.gui_input.connect(_on_stat_panel_input)

	health_bar.max_value = PlayerStats.max_hp
	health_bar.value = PlayerStats.hp
	stamina_bar.max_value = PlayerStats.max_stamina
	stamina_bar.value = PlayerStats.stamina
	mana_bar.max_value = PlayerStats.max_mp
	mana_bar.value = PlayerStats.mp
	_hp_label.text  = "%d / %d" % [int(PlayerStats.hp),      int(PlayerStats.max_hp)]
	_mp_label.text  = "%d / %d" % [int(PlayerStats.mp),      int(PlayerStats.max_mp)]
	_sta_label.text = "%d / %d" % [int(PlayerStats.stamina), int(PlayerStats.max_stamina)]

	_watch_window(character_window)

	_build_xp_bar()
	_refresh_player_name_label()
	PlayerStats.character_applied.connect(_refresh_player_name_label)
	# The rune follows the UI colour: retaken whenever the theme changes.
	var rune: TextureRect = $Panel/Frame/Header/Rune
	rune.texture = UITheme.kit_texture("rune")
	rune.theme_changed.connect(func() -> void: rune.texture = UITheme.kit_texture("rune"))
	PlayerStats.level_changed.connect(func(_level: int) -> void: _refresh_player_name_label())
	_build_portrait()
	_refresh_portrait()
	PlayerStats.character_applied.connect(_refresh_portrait)
	_build_notices()
	_build_options_screen()
	_build_crafting_window()
	_build_vendor_window()
	_build_bank_window()
	_build_components()
	_connect_player_state()

# The layers of the two pieces that cover the whole UI: over the HUD, hotbar
# and chat (1), the loot windows (Loot, 5) and the GM's Test Panel (10), and
# under what the mouse carries (the held item and a carried skill, 100),
# which a question about the held item must not hide.
const MODAL_LAYER := 50
const NOTICE_LAYER := 60

func _add_above_everything(piece: Control, layer_index: int) -> void:
	var holder := CanvasLayer.new()
	holder.layer = layer_index
	holder.name = "%sLayer" % piece.name
	add_child(holder)
	holder.add_child(piece)

func _build_components() -> void:
	# The death view is a layer of its own under every other 2D piece.
	add_child(_HudDeathScreenScene.instantiate())

	# The disconnect notice, and the one question that must be answered first
	# (drop, destroy; whoever asks finds it by its group). Each covers the
	# whole UI, so each has a layer of its own above every other one: a loot
	# window open on its own layer used to lie over the question.
	_add_above_everything(_HudDisconnectNoticeScene.instantiate(), NOTICE_LAYER)
	_add_above_everything(_ModalPromptScene.instantiate(), MODAL_LAYER)
	_build_res_prompt()

	var cast_bar := _HudCastBarScene.instantiate()
	add_child(cast_bar)

	# The air left under water, under the cast bar; hidden while full.
	add_child(_HudBreathBarScene.instantiate())

	_buff_bar = _HudBuffBarScene.instantiate()
	add_child(_buff_bar)

	_debuff_bar = _HudDebuffBarScene.instantiate()
	add_child(_debuff_bar)

	_group_panel = _HudGroupPanelScene.instantiate()
	add_child(_group_panel)

	_pet_panel = _HudPetPanelScene.instantiate()
	add_child(_pet_panel)

	# The hunger window (food design section 8), by default directly below
	# the player frame and as wide as it.
	_hunger_panel = _HudHungerPanelScene.instantiate()
	add_child(_hunger_panel)
	# Placed deferred, once the player frame's containers have their size.
	_place_hud_pieces.call_deferred()

	_track_window = _TrackWindowScene.instantiate()
	add_child(_track_window)

	_spell_book = _SpellBookScene.instantiate()
	add_child(_spell_book)
	_watch_window(_spell_book)

	_quest_journal = _QuestJournalScene.instantiate()
	add_child(_quest_journal)
	_watch_window(_quest_journal)

	_dialogue_window = _DialogueWindowScene.instantiate()
	add_child(_dialogue_window)

	_inspect_window = _InspectWindowScene.instantiate()
	add_child(_inspect_window)
	_watch_window(_inspect_window)
	Targeting.inspect_requested.connect(_inspect_player)

	# PD_W0028 — the trade window opens itself on `world_trade_opened` (a
	# holding-click on a player) and closes on `world_trade_closed`. Mounted
	# here so it survives with the HUD; it drives its own visibility.
	_trade_window = _TradeWindowScene.instantiate()
	add_child(_trade_window)
	_watch_window(_trade_window)

	# A chat window's settings (its right-click menu's "Settings..."). The
	# chat windows live in ChatWindowManager's own layer; their settings are
	# a HUD window like any other, and Apply goes back to the manager.
	var chat_settings: ChatSettingsWindow = _ChatSettingsScene.instantiate()
	add_child(chat_settings)
	_watch_window(chat_settings)
	chat_settings.set_filter_groups(ChatWindowManager.FILTER_GROUPS)
	chat_settings.applied.connect(ChatWindowManager.apply_settings)
	ChatWindowManager.settings_requested.connect(chat_settings.open_for)
	ChatWindowManager.window_deleted.connect(chat_settings.close_if_for)

	# The socials (macros); the hotbar finds the window by its group.
	var socials: SocialWindow = _SocialWindowScene.instantiate()
	add_child(socials)
	_watch_window(socials)

	# In-game DebugLog tail. Independent of the user-data debug.log
	# file (which gets corrupted when two clients share the same
	# Godot user dir), so this stays useful in multi-client testing.
	# The backtick key and /console show and hide it (see
	# _unhandled_input); Escape closes it as it closes any window.
	_debug_console = _DebugConsoleScene.instantiate()
	add_child(_debug_console)
	_watch_window(_debug_console)

	# The chat line's commands (hud_chat_commands.gd): it answers every
	# submitted line itself and is handed the HUD pieces a command needs.
	_chat_commands = _HudChatCommands.new()
	_chat_commands.setup(_toggle_debug_console, _track_window, _inspect_player)
	add_child(_chat_commands)

	_build_tot_frame()

	_group_panel.layout_changed.connect(_reposition_pet_panel)
	_reposition_pet_panel()

# The HUD's standing pieces at their default spots, where none lies on
# another: down the left edge the player frame, the hunger plate, the group
# and the pet; to the player frame's right the buffs, and under them what is
# holding the player back. Each is the player's to drag from there.
# tools/check_window_fit.gd holds the no-overlap rule.
func _place_hud_pieces() -> void:
	var info: Control = $Panel
	var left := info.position.x
	_hunger_panel.position = Vector2(left, info.position.y + info.size.y + HUD_PIECE_GAP)
	_hunger_panel.size.x = info.size.x
	_group_panel.position = Vector2(left, _hunger_panel.position.y + _hunger_panel.size.y + HUD_PIECE_GAP)
	_pet_panel.position.x = left
	_reposition_pet_panel()
	_buff_bar.position = Vector2(left + info.size.x + HUD_PIECE_GAP, info.position.y)
	_debuff_bar.position = _buff_bar.position + Vector2(0.0, BuffIcon.ROW_HEIGHT + HUD_PIECE_GAP)

# The pet's plate keeps under the group's as the group grows and shrinks,
# until the player drags it somewhere of their own: from then it stays where
# it was put (it used to jump back under the group at every change to it).
func _reposition_pet_panel() -> void:
	if _pet_panel == null or _group_panel == null or _pet_panel.moved_by_player():
		return
	_pet_panel.position.y = _group_panel.position.y + _group_panel.size.y + HUD_PIECE_GAP

func _build_tot_frame() -> void:
	_tot_frame = $TargetFrame/Frame/Info/ToT
	_tot_frame.visible = false
	_tot_name_label = $TargetFrame/Frame/Info/ToT/NameLabel
	_tot_hp_bar = $TargetFrame/Frame/Info/ToT/HPBar
	UITheme.style_bar(_tot_hp_bar, UITheme.C_BAR_HP, false)

# Shows or hides one bar of the target frame with its caption and its value
# (the grid's three cells of that row), so a row never shows in part.
func _show_target_row(bar: ProgressBar, shown: bool) -> void:
	var grid := bar.get_parent()
	for i in [bar.get_index() - 1, bar.get_index(), bar.get_index() + 1]:
		(grid.get_child(i) as Control).visible = shown

# The target frame is as tall as what it shows: one bar for a creature, three
# and a cast bar for a player, none for a merchant.
func _fit_target_frame() -> void:
	var wanted: float = _target_content.get_combined_minimum_size().y + _target_content.offset_top * 2.0
	if not is_equal_approx(target_frame.size.y, wanted):
		target_frame.size.y = wanted

# ── XP bar ────────────────────────────────────────────────────────────────────

# The bar alone: experience is never shown as a number (CombatLog has the rule).
func _build_xp_bar() -> void:
	_xp_bar = $Panel/Frame/XPRow/XPBar
	_xp_bar.min_value = 0
	_xp_bar.max_value = PlayerStats.xp_to_next
	_xp_bar.value = PlayerStats.xp
	UITheme.style_bar(_xp_bar, UITheme.C_BAR_XP, false)
	PlayerStats.xp_changed.connect(_on_xp_changed)

func _on_xp_changed(current_xp: int, xp_to_next: int) -> void:
	_xp_bar.max_value = xp_to_next
	_xp_bar.value = current_xp

# ── Player name label ─────────────────────────────────────────────────────────

func _refresh_player_name_label() -> void:
	if _player_name_label == null:
		return
	var nm := PlayerStats.player_name
	_player_name_label.text = nm if nm != "" else "Adventurer"
	_player_level_label.text = "Level %d" % PlayerStats.level

# ── Player portrait ───────────────────────────────────────────────────────────

# Track 22.I — race/class portrait slot. TextureRect floats to the
# right of the player stat panel; populates from
# assets/sprites/portraits/portrait_<race>_<class>.png matching the
# naming in docs/concepts/lore/portraits/prompts.md. Missing files
# hide the slot — saves can land incrementally as art is generated.
var _portrait_rect: TextureRect = null

func _build_portrait() -> void:
	_portrait_rect = TextureRect.new()
	_portrait_rect.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.custom_minimum_size = Vector2(96, 96)
	# Position: right of the player stat panel (which sits at
	# offset_left=32 → offset_right=342). 4 px gap, top-aligned.
	_portrait_rect.position = Vector2(346, 8)
	_portrait_rect.size = Vector2(96, 96)
	_portrait_rect.visible = false
	add_child(_portrait_rect)

func _refresh_portrait() -> void:
	if _portrait_rect == null:
		return
	var race: String = PlayerStats.race
	var cls: String = PlayerStats.player_class
	if race == "" or cls == "":
		_portrait_rect.visible = false
		return
	# Slugify: "Dark Elf" → "dark_elf", "Shadow Knight" → "shadow_knight".
	# Lowercased, spaces to underscores, backticks stripped (Kel`varath).
	var race_slug := race.to_lower().replace(" ", "_").replace("`", "")
	var cls_slug := cls.to_lower().replace(" ", "_").replace("`", "")
	var path := "res://assets/sprites/portraits/portrait_%s_%s.png" % [race_slug, cls_slug]
	if not ResourceLoader.exists(path):
		_portrait_rect.visible = false
		_portrait_rect.texture = null
		return
	var tex := load(path) as Texture2D
	if tex == null:
		_portrait_rect.visible = false
		_portrait_rect.texture = null
		return
	_portrait_rect.texture = tex
	_portrait_rect.visible = true

# ── Utility windows ───────────────────────────────────────────────────────────

func _build_options_screen() -> void:
	_options_screen = _OptionsScreenScene.instantiate()
	_options_screen.visible = false
	add_child(_options_screen)
	_watch_window(_options_screen)

func _build_crafting_window() -> void:
	_crafting_window = _CraftingWindowScene.instantiate()
	_crafting_window.visible = false
	add_child(_crafting_window)
	_watch_window(_crafting_window)
	# Right-clicking a crafting station requests the window through this signal
	# (Targeting.interact_at -> StationManager.request_open) — the station can't
	# reach the HUD's scene tree directly.
	StationManager.open_requested.connect(func() -> void:
		_crafting_window.visible = true)
	Crafting.skill_level_changed.connect(func(skill: String, lvl: int) -> void:
		CombatLog.add_line(
			"Your %s skill has increased to %d!" % [skill, lvl],
			CombatLog.MsgType.INFO))

func _build_vendor_window() -> void:
	_vendor_window = _VendorWindowScene.instantiate()
	_vendor_window.visible = false
	add_child(_vendor_window)
	_watch_window(_vendor_window)
	VendorManager.vendor_opened.connect(func(vname: String, vtype: String) -> void:
		(_vendor_window as Node).call("open_for", vname, vtype))

# Banker slice 1 — same lifecycle as the vendor window; opens on
# BankerManager.banker_opened (hud NPC-interact path / BankerNPC proximity).
func _build_bank_window() -> void:
	_bank_window = _BankWindowScene.instantiate()
	_bank_window.visible = false
	add_child(_bank_window)
	_watch_window(_bank_window)
	BankerManager.banker_opened.connect(func(bname: String) -> void:
		(_bank_window as Node).call("open_for", bname))

# ── Notices, the clock and the resurrection offer ─────────────────────────────

# The clock at the top right and the stack of notices above the hotbar. Both
# are plates that take no clicks; this script only tells the stack what is
# true.
func _build_notices() -> void:
	add_child(_HudClockScene.instantiate())
	_notices = _HudNoticesScene.instantiate()
	add_child(_notices)
	Encumbrance.encumbrance_changed.connect(_on_encumbrance_changed)
	_on_encumbrance_changed(Encumbrance.total_weight, Encumbrance.capacity)
	Net.world_camp_update.connect(_on_world_camp_update)
	# Any disconnect (camp completion, a kick, a transport drop / linkdead) must
	# clear the countdown so a stale "Making camp" can't linger on a dead
	# session: the server sends no CampUpdate(false) for those paths.
	Net.app_disconnected.connect(_on_camp_disconnected)

# The weight warning: shown only while over capacity, so the player knows why
# they are slow without opening the character window. Yellow is encumbered
# (slowed), red is overloaded (twice capacity or more: stamina regen stopped).
func _on_encumbrance_changed(weight: float, capacity: float) -> void:
	if weight <= capacity:
		_notices.hide_notice(HudNotices.WEIGHT)
		return
	var overloaded := weight >= capacity * Encumbrance.OVERLOADED_RATIO
	_notices.show_notice(HudNotices.WEIGHT,
		MARK_OVERLOADED if overloaded else MARK_ENCUMBERED,
		(NOTICE_OVERLOADED if overloaded else NOTICE_ENCUMBERED) % [weight, capacity],
		UITheme.C_OVERLOADED if overloaded else UITheme.C_ENCUMBERED)

# The /camp countdown. Server-driven: shown and hidden by
# Net.world_camp_update, ticked locally in _process.
func _on_world_camp_update(remaining_secs: int, active: bool) -> void:
	_camp_active = active
	if active:
		_camp_seconds_left = float(remaining_secs)
		_show_camp_notice()
	else:
		_notices.hide_notice(HudNotices.CAMP)

func _on_camp_disconnected(_reason: String) -> void:
	_camp_active = false
	_notices.hide_notice(HudNotices.CAMP)

func _show_camp_notice() -> void:
	_notices.show_notice(HudNotices.CAMP, MARK_CAMP, NOTICE_CAMP % int(ceil(_camp_seconds_left)))

# A Cleric or a Paladin cast a resurrection on your corpse: accept to be
# summoned to it with a share of the experience that death cost. An ordinary
# window, not a modal one: the offer waits while the player reads the chat or
# finishes what they were doing, and Escape does not answer it.
func _build_res_prompt() -> void:
	_res_prompt = _QuestionWindowScene.instantiate()
	add_child(_res_prompt)
	Net.world_resurrect_offer.connect(_on_world_resurrect_offer)
	# The offer goes if its corpse does (looted clean or decayed) before it
	# is answered, so a stale Accept can't click into a server-side no-op.
	Net.world_entity_despawn.connect(_on_res_corpse_despawn)

func _on_res_corpse_despawn(id: int) -> void:
	if id == _res_corpse_id:
		_res_corpse_id = -1
		_res_prompt.withdraw()

func _on_world_resurrect_offer(corpse_id: int, caster_name: String, xp_percent: int) -> void:
	_res_corpse_id = corpse_id
	_res_prompt.ask(RES_TITLE, RES_OFFER % caster_name, RES_YES, RES_NO,
		_answer_res_offer.bind(true), _answer_res_offer.bind(false), RES_NOTE % xp_percent)

func _answer_res_offer(accept: bool) -> void:
	if _res_corpse_id >= 0:
		Net.send_resurrect_accept(_res_corpse_id, accept)
	_res_corpse_id = -1

# Camp slice B — the countdown elapsed: log out cleanly, exactly like the Options
# "Quit Game" button (Net.leave_session -> quit; the server saves). The server's
# camp window has elapsed too, so this clean Disconnect reaps the body and frees
# the account to relog at once. Completion is client-driven because there is no
# in-game return-to-lobby flow yet; a finished camp exits to desktop, the same end
# state as Quit Game (the player relaunches to relog).
func _complete_camp() -> void:
	_camp_active = false
	_notices.hide_notice(HudNotices.CAMP)
	Net.leave_session()
	get_tree().quit()

func _connect_player_state() -> void:
	var players := get_tree().get_nodes_in_group("player")
	if players.is_empty():
		await get_tree().process_frame
		players = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	_player = players[0]
	_chat_commands.set_player(_player)
	if _player.has_signal("state_changed"):
		_player.state_changed.connect(_on_player_state_changed)
	if _player.has_signal("flight_changed"):
		_player.flight_changed.connect(_on_flight_changed)
	if _player.has_signal("aboard_changed"):
		_player.aboard_changed.connect(_on_aboard_changed)

# GM flight says so for as long as it lasts, so the state is never a guess.
func _on_flight_changed(flying: bool, speed: float) -> void:
	if flying:
		_notices.show_notice(HudNotices.FLIGHT, MARK_FLYING, NOTICE_FLYING % int(round(speed)))
	else:
		_notices.hide_notice(HudNotices.FLIGHT)

# Vehicles (docs/design/vehicles.md): which vehicle the body is aboard, and
# whether it holds the helm or walks the deck. The body's own state, which
# follows the server's.
# It takes the flight's plate: a GM in flight is never aboard anything.
func _on_aboard_changed(aboard: bool) -> void:
	if not aboard or not is_instance_valid(_player):
		_notices.hide_notice(HudNotices.FLIGHT)
		return
	var vehicle := RemoteVehicleManager.get_vehicle(_player.aboard_vehicle)
	var vehicle_name := vehicle.display_name() if vehicle != null else "vehicle"
	var afloat := vehicle != null and VehicleDefinitions.is_boat(vehicle.kind)
	var where := NOTICE_ABOARD
	if _player.is_at_helm():
		where = NOTICE_HELM
	elif _player.is_on_deck():
		where = NOTICE_DECK
	_notices.show_notice(HudNotices.FLIGHT, MARK_AFLOAT if afloat else MARK_FLYING, where % vehicle_name)

# ── Process ───────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	# Tick the cast bar for a casting peer target. Reads progress from the
	# RemotePlayer which tracks elapsed via Time.get_unix_time_from_system
	# — server messages provide start + duration, not per-frame progress.
	if _target_cast_row.visible and is_instance_valid(_tracked_target):
		if _tracked_target.has_method("cast_progress_ratio"):
			target_cast_bar.value = _tracked_target.cast_progress_ratio()
	_refresh_target_distance()
	# Camp slice B — tick the local /camp countdown. Standing/moving cancels it
	# immediately client-side for responsiveness (the server independently cancels
	# on stand/move/damage and fans camp_update(false), handled idempotently);
	# when the count reaches 0 still seated, the client drives the clean logout
	# itself (_complete_camp).
	if _camp_active:
		if not Combat.is_player_seated_for_camp():
			_camp_active = false
			_notices.hide_notice(HudNotices.CAMP)
		else:
			_camp_seconds_left = maxf(_camp_seconds_left - delta, 0.0)
			_show_camp_notice()
			if _camp_seconds_left <= 0.0:
				_complete_camp()

# ── Input ─────────────────────────────────────────────────────────────────────

# The left mouse button, as every press and release passes here before the
# UI sees it: the two keyboard rules below hang on it.
func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
		return
	_left_down = event.pressed
	if event.pressed:
		_take_typed_number()
		# A press on a number box itself, not on its field, is on its arrows.
		_arrow_box = get_viewport().gui_get_hovered_control() as SpinBox
		return
	if _focus_to_drop != null:
		var control := _focus_to_drop
		_focus_to_drop = null
		if is_instance_valid(control) and control.has_focus():
			# After the click has done its work (the button acts on release).
			control.release_focus.call_deferred()
	if _arrow_box != null:
		# The arrows hand the box's field the focus, as if it were being
		# typed in, and the body takes no movement keys while a text field
		# has it: after a press on an arrow the player stood rooted.
		var field := _arrow_box.get_line_edit() if is_instance_valid(_arrow_box) else null
		_arrow_box = null
		if field != null and field.has_focus():
			field.release_focus.call_deferred()

# A number typed into a box and not entered is taken when anything but the
# box is pressed. A box takes what was typed only on Enter or when its field
# is left, and a button that takes no focus leaves the field where it is: the
# bank's Exchange sent the 100 the box held while it read 5000.
func _take_typed_number() -> void:
	var field := get_viewport().gui_get_focus_owner() as LineEdit
	if field == null or not field.is_editing() or not (field.get_parent() is SpinBox):
		return
	var pressed := get_viewport().gui_get_hovered_control()
	if pressed == field:
		return
	# Taken here and now: left to itself the box takes it a frame after its
	# field is left, which is after a quick click's button has read it.
	(field.get_parent() as SpinBox).apply()
	# A press on the box's own arrows steps from the number typed (the box
	# would step from the one it held before); the field stays with the box.
	if pressed != field.get_parent():
		field.release_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			if not CombatLog.is_chat_input_focused():
				CombatLog.show_chat_input()
				get_viewport().set_input_as_handled()
				return
		# EQ's command key: "/" opens the chat line with the slash already
		# typed. The bare key only, so a chord on it stays free. With the
		# line open the key never gets here: the line types it.
		if event.keycode == KEY_SLASH and not CombatLog.is_chat_input_focused() \
				and not (event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
			CombatLog.show_chat_input(CHAT_COMMAND_PREFIX)
			get_viewport().set_input_as_handled()
			return
		if CombatLog.is_chat_input_focused():
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			# ESC unwinds the most recent gesture first: a carried skill, then
			# a live cast, then windows.
			if SocialHotkeys.carried_skill != null:
				SocialHotkeys.clear_skill_carry()
				get_viewport().set_input_as_handled()
			elif Spells.is_casting():
				Spells.cancel_cast()
				CombatLog.add_line("You stop casting.", CombatLog.MsgType.INFO)
				get_viewport().set_input_as_handled()
			elif _top_window() != null:
				_top_window().visible = false
				get_viewport().set_input_as_handled()
			elif _options_screen != null:
				_options_screen.visible = !_options_screen.visible
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_QUOTELEFT:
			# Dev-only: in-game tail of DebugLog. Hardcoded (not in
			# Settings.actions) since it's a diagnostic tool, not a
			# rebindable gameplay control. Backtick (`) toggles it; F2 is
			# now EQ's "target group member 1". `/console` is the fallback.
			if _debug_console != null:
				_toggle_debug_console()
				get_viewport().set_input_as_handled()
		elif event.is_action("target_self"):
			if _self_targeted:
				_clear_self_target()
			else:
				Combat.set_target(null)
				_show_self_target()
		# One window holds the character and the inventory; either key opens
		# and closes it.
		elif event.is_action("toggle_character") or event.is_action("toggle_inventory"):
			character_window.visible = !character_window.visible
		elif event.is_action("toggle_crafting"):
			_crafting_window.visible = !_crafting_window.visible
		elif event.is_action("toggle_spell_book"):
			if _spell_book != null:
				_spell_book.visible = !_spell_book.visible
		elif event.is_action("toggle_quest_journal"):
			if _quest_journal != null:
				_quest_journal.visible = !_quest_journal.visible
		elif event.is_action("toggle_auto_attack"):
			Combat.toggle_auto_attack()
		# NOTE: the old F/"interact" fallback chain (NPC, station, loot, mine,
		# skin) is retired. Right-click on the object is the interact verb now
		# (Targeting.interact_at) — one grammar with the inventory, and every
		# interaction needs the cursor on the object, which the proximity-F
		# path never did (walk near, mash F was trivially bottable).

# ESC closes the window on top. The windows ESC may close register here; the
# one on top is the highest in the tree, since DraggablePanel moves a window
# to the back of its siblings when it opens or is clicked. (They used to be
# stacked with z_index, which moved only the drawing; the clicks went to the
# window underneath.)
# In the world the keyboard is the player's. Two rules keep it so, for every
# control in the world's viewport, whichever layer or window it is in.
#
# Only what is typed in or read holds the keyboard: a text field, or a log
# whose lines are selected and copied. A button, a tick or a slider takes the
# focus when it is clicked, and kept it: Space, which is also Jump, then
# pressed the button again, so the merchant's Buy bought another, the
# journal's Abandon dropped whichever quest was chosen next, and a trade's
# Accept accepted an offer the partner had since changed. Such a control lets
# go as soon as the click that gave it the focus is over (sooner would undo
# the click: a button gives up a press when it loses the focus).
#
# And a text field that is done with lets go too. A field keeps the focus
# after Enter or Escape ends its editing, and the body takes no movement keys
# while any text field has it (player.gd), so after a name or a number was
# typed into a window the player stood rooted, with Enter going back into the
# field, until they clicked somewhere else. Every text field is watched from
# the first time it takes the focus; the chat line, which closes itself, is
# none the worse for it.
var _fields_watched := {}   # LineEdit instance id -> true
var _menus_watched := {}    # drop-down instance id -> true
var _left_down := false
var _focus_to_drop: Control = null
var _arrow_box: SpinBox = null   # the number box whose arrow is held down

func _on_gui_focus_changed(control: Control) -> void:
	if not (control is LineEdit or control is TextEdit or control is RichTextLabel):
		if control is OptionButton or control is MenuButton:
			_watch_menu(control)
		if _left_down or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_focus_to_drop = control
		else:
			control.release_focus.call_deferred()
		return
	var field := control as LineEdit
	if field == null or _fields_watched.has(field.get_instance_id()):
		return
	_fields_watched[field.get_instance_id()] = true
	field.editing_toggled.connect(_on_field_editing_toggled.bind(field))

# A drop-down opens its menu on the press, and the menu is a window of its
# own that takes the mouse's release: it never passes _input here. The button
# lets go when its menu closes instead. (A colour button opens its picker on
# the release, so it has let go by then like any button.)
func _watch_menu(button: Control) -> void:
	if _menus_watched.has(button.get_instance_id()):
		return
	_menus_watched[button.get_instance_id()] = true
	var menu: PopupMenu = button.call("get_popup")
	menu.popup_hide.connect(func() -> void:
		_left_down = false
		_focus_to_drop = null
		if is_instance_valid(button) and button.has_focus():
			button.release_focus.call_deferred())

func _on_field_editing_toggled(editing: bool, field: LineEdit) -> void:
	# Still holding the focus with its editing over: Enter or Escape. (A field
	# left by a click or by Tab has already lost it.)
	if not editing and is_instance_valid(field) and field.has_focus():
		field.release_focus.call_deferred()

func _watch_window(window: Panel) -> void:
	window.visibility_changed.connect(_on_window_visibility_changed.bind(window))

func _top_window() -> Panel:
	var top: Panel = null
	for w in _window_stack:
		if w.visible and (top == null or w.get_index() > top.get_index()):
			top = w
	return top

func _on_window_visibility_changed(window: Panel) -> void:
	if window.visible:
		_window_stack.erase(window)
		_window_stack.append(window)
	else:
		_window_stack.erase(window)

# ── Styling helpers ───────────────────────────────────────────────────────────

# ── Stat bar callbacks ────────────────────────────────────────────────────────

func _on_hp_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	if _hp_label:
		_hp_label.text = "%d / %d" % [int(current), int(maximum)]
	# Track 21B — ToT mirrors PlayerStats only when it's rendering
	# the local player (self-target case: tracked enemy is hitting
	# you). When ToT is bound to a remote entity, that entity's
	# hp_changed feeds the bar via _on_tot_entity_hp_changed.
	if _tot_frame != null and _tot_frame.visible and _tot_entity == null:
		_tot_hp_bar.max_value = maximum
		_tot_hp_bar.value = current
		if _tot_hp_label:
			_tot_hp_label.text = "%d / %d" % [int(current), int(maximum)]

func _on_mp_changed(current: float, maximum: float) -> void:
	mana_bar.max_value = maximum
	mana_bar.value = current
	if _mp_label:
		_mp_label.text = "%d / %d" % [int(current), int(maximum)]

func _on_stamina_changed(current: float, maximum: float) -> void:
	stamina_bar.max_value = maximum
	stamina_bar.value = current
	if _sta_label:
		_sta_label.text = "%d / %d" % [int(current), int(maximum)]

# ── Target frame ──────────────────────────────────────────────────────────────

func _on_stat_panel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _self_targeted:
			_clear_self_target()
		else:
			Combat.set_target(null)
			_show_self_target()

func _show_self_target() -> void:
	_self_targeted = true
	if is_instance_valid(_tracked_target):
		if _tracked_target.has_signal("hp_changed") and _tracked_target.is_connected("hp_changed", _on_target_hp_changed):
			_tracked_target.hp_changed.disconnect(_on_target_hp_changed)
		if _tracked_target.has_signal("died") and _tracked_target.is_connected("died", _on_target_enemy_died):
			_tracked_target.died.disconnect(_on_target_enemy_died)
	_tracked_target = null
	var pname := PlayerStats.player_name if PlayerStats.player_name != "" else "You"
	target_name_label.text = pname
	target_level_label.text = "Level %d" % PlayerStats.level
	target_distance_label.text = ""
	target_hp_bar.max_value = PlayerStats.max_hp
	target_hp_bar.value = PlayerStats.hp
	if _target_hp_label:
		_target_hp_label.text = "%d / %d" % [int(PlayerStats.hp), int(PlayerStats.max_hp)]
	target_frame.visible = true
	_show_target_row(target_hp_bar, true)
	if not PlayerStats.is_connected("hp_changed", _on_self_target_hp_changed):
		PlayerStats.hp_changed.connect(_on_self_target_hp_changed)
	if _tot_frame != null:
		_tot_frame.visible = false

# The same straight-line distance the cast range check uses (each spell's
# reach, compared between global positions), so the number on the frame is the number the gate
# judges. Blank for a self-target or when either end is missing.
func _refresh_target_distance() -> void:
	if not target_frame.visible:
		return
	var text := ""
	if not _self_targeted and is_instance_valid(_tracked_target) and _tracked_target is Node3D \
			and _player != null and is_instance_valid(_player):
		var d: float = _player.global_position.distance_to((_tracked_target as Node3D).global_position)
		text = "%.1f m" % d
	if target_distance_label.text != text:
		target_distance_label.text = text
	# The foot row holds the distance and the target's own target; with
	# neither to show (yourself, say) it takes no room.
	var foot_shown: bool = text != "" or _tot_frame.visible
	if _target_foot_row.visible != foot_shown:
		_target_foot_row.visible = foot_shown

func _clear_self_target() -> void:
	_self_targeted = false
	if PlayerStats.is_connected("hp_changed", _on_self_target_hp_changed):
		PlayerStats.hp_changed.disconnect(_on_self_target_hp_changed)
	target_frame.visible = false

func _on_self_target_hp_changed(current: float, maximum: float) -> void:
	target_hp_bar.max_value = maximum
	target_hp_bar.value = current
	if _target_hp_label:
		_target_hp_label.text = "%d / %d" % [int(current), int(maximum)]

func _on_target_changed(enemy) -> void:
	if _self_targeted:
		_clear_self_target()
	if is_instance_valid(_tracked_target):
		if _tracked_target.has_signal("hp_changed") and _tracked_target.is_connected("hp_changed", _on_target_hp_changed):
			_tracked_target.hp_changed.disconnect(_on_target_hp_changed)
		# mp_changed / stamina_changed exist on RemotePlayer but not on
		# RemoteEnemy or RemotePet, so these need the same has_signal guard the
		# lines below use. Without it, switching away from an enemy target logs
		# "Nonexistent signal" every time.
		if _tracked_target.has_signal("mp_changed") and _tracked_target.is_connected("mp_changed", _on_target_mp_changed):
			_tracked_target.mp_changed.disconnect(_on_target_mp_changed)
		if _tracked_target.has_signal("stamina_changed") and _tracked_target.is_connected("stamina_changed", _on_target_stamina_changed):
			_tracked_target.stamina_changed.disconnect(_on_target_stamina_changed)
		if _tracked_target.has_signal("cast_started") and _tracked_target.is_connected("cast_started", _on_target_cast_started):
			_tracked_target.cast_started.disconnect(_on_target_cast_started)
		if _tracked_target.has_signal("cast_ended") and _tracked_target.is_connected("cast_ended", _on_target_cast_ended):
			_tracked_target.cast_ended.disconnect(_on_target_cast_ended)
		if _tracked_target.has_signal("buffs_changed") and _tracked_target.is_connected("buffs_changed", _on_target_buffs_changed):
			_tracked_target.buffs_changed.disconnect(_on_target_buffs_changed)
		if _tracked_target.has_signal("died") and _tracked_target.is_connected("died", _on_target_enemy_died):
			_tracked_target.died.disconnect(_on_target_enemy_died)
		# Track 21B — drop the RemoteEnemy target_changed sub so the
		# old target's targeting doesn't bleed into ToT after retarget.
		if _tracked_target.has_signal("target_changed") and _tracked_target.is_connected("target_changed", _on_tracked_target_target_changed):
			_tracked_target.target_changed.disconnect(_on_tracked_target_target_changed)
	# Track 21B — also drop any binding to the previous target-of-
	# target entity. _refresh_tot will rebuild + rebind below.
	_clear_tot_entity_binding()
	_tracked_target = enemy
	# MP/Stamina/Cast/Buffs are peer-only; hide on every transition and
	# re-show in the remote-player branch below if applicable.
	_show_target_row(target_mp_bar, false)
	_show_target_row(target_st_bar, false)
	_target_cast_row.visible = false
	_target_buff_icons.visible = false
	if enemy == null or not is_instance_valid(enemy):
		target_frame.visible = false
		_show_target_row(target_hp_bar, true)
		if _tot_frame != null:
			_tot_frame.visible = false
		return
	target_frame.visible = true
	if enemy is Corpse:
		# Slice 3 — a corpse can be targeted (a Cleric/Paladin resurrects it).
		# No hp bar; just the "<owner>'s corpse" name (skip the friendly-NPC
		# branch below, which would throw on the missing npc_name field).
		target_name_label.text = "%s's corpse" % enemy.owner_name
		target_level_label.text = ""
		_show_target_row(target_hp_bar, false)
		if _tot_frame != null:
			_tot_frame.visible = false
		return
	if enemy is LootBag:
		# PD_W0027 slice 1.5 — a kill-loot corpse (or a multi-item bag) is a
		# TARGET on left-click, the same way a player corpse is: name only, no
		# hp bar. Left-click = target, everywhere.
		var bag_name: String = "%s's corpse" % enemy.creature_name if enemy.creature_name != "" else "Dropped items"
		target_name_label.text = bag_name
		target_level_label.text = ""
		_show_target_row(target_hp_bar, false)
		if _tot_frame != null:
			_tot_frame.visible = false
		return
	if enemy.is_in_group("remote_players"):
		_setup_peer_target(enemy)
		return
	if enemy.is_in_group("remote_pets"):
		# Pet target frame — render like enemies (HP bar + level)
		# but key off pet_name. Subscribe to hp_changed + died so
		# the bar tracks regen / damage / dismissal.
		var pname: String = enemy.pet_name if "pet_name" in enemy else "Pet"
		var plvl: int = enemy.level if "level" in enemy else 1
		target_name_label.text = pname
		target_level_label.text = "Level %d" % plvl
		_show_target_row(target_hp_bar, true)
		target_hp_bar.max_value = enemy.max_hp
		target_hp_bar.value = enemy.hp
		if _target_hp_label:
			_target_hp_label.text = "%d / %d" % [int(enemy.hp), int(enemy.max_hp)]
		if enemy.has_signal("hp_changed"):
			enemy.hp_changed.connect(_on_target_hp_changed)
		if enemy.has_signal("died"):
			enemy.died.connect(_on_target_enemy_died)
		# Track 13 — pets carry a buff snapshot now; render it in the
		# target frame like a peer's (RemotePet mirrors the buff surface).
		if enemy.has_signal("buffs_changed"):
			enemy.buffs_changed.connect(_on_target_buffs_changed)
		_refresh_target_buffs_label()
		# A pet names no target of its own: the row of the last target's
		# target goes (it stayed, and then showed the player's own health).
		_refresh_tot()
		return
	if not enemy.is_in_group("enemies"):
		# Friendly NPC target frame. Each NPC type exposes its own name/subtitle
		# fields (vendor_name/_type, banker_name, npc_name/_title) — resolve by
		# group rather than assuming one shape, or a wrong .field access throws
		# and the frame keeps the previous target's name.
		var nm := ""
		var subtitle := ""
		if enemy.is_in_group("vendor_npcs"):
			nm = enemy.vendor_name
			subtitle = enemy.vendor_type
		elif enemy.is_in_group("banker_npcs"):
			nm = enemy.banker_name
			subtitle = "Banker"
		else:
			nm = enemy.npc_name
			subtitle = enemy.npc_title
		target_name_label.text = nm
		target_level_label.text = subtitle
		_show_target_row(target_hp_bar, false)
		if _tot_frame != null:
			_tot_frame.visible = false
		return
	_show_target_row(target_hp_bar, true)
	target_name_label.text = enemy.mob_name
	target_level_label.text = "Level %d" % enemy.level
	target_hp_bar.max_value = enemy.max_hp
	target_hp_bar.value = enemy.hp
	if _target_hp_label:
		_target_hp_label.text = "%d / %d" % [int(enemy.hp), int(enemy.max_hp)]
	enemy.hp_changed.connect(_on_target_hp_changed)
	enemy.died.connect(_on_target_enemy_died)
	# Track 21B — RemoteEnemy fires target_changed when the server's
	# EntityTarget broadcast lands; subscribe so the ToT frame
	# follows the tracked enemy's target across the fight (e.g. an
	# enemy switching from the tank to the healer).
	if enemy.has_signal("target_changed"):
		enemy.target_changed.connect(_on_tracked_target_target_changed)
	_refresh_tot()
	# Spell batch step 5: the server fans a status snapshot for a mob (its
	# DoTs, mez, root, snare, slow) under the enemy id; RemoteEnemy mirrors
	# the pet's buff surface, so the same icon row shows what is on it.
	if enemy.has_signal("buffs_changed"):
		enemy.buffs_changed.connect(_on_target_buffs_changed)
	_refresh_target_buffs_label()

# Targeting a remote player. Resources are server-replicated via Track 4
# ResourceUpdate fan-out and cached on the RemotePlayer node; we read the
# current values now and subscribe to its hp/mp/stamina signals so the bars
# tick as fresh broadcasts arrive.
func _setup_peer_target(peer) -> void:
	target_name_label.text = peer.mob_name
	# Per design: peer level isn't surfaced in the target frame. Class /
	# race subtitle could land here later; left empty for now.
	target_level_label.text = ""
	_show_target_row(target_hp_bar, true)
	target_hp_bar.max_value = maxf(peer.max_hp, 1.0)
	target_hp_bar.value = peer.hp
	if _target_hp_label:
		_target_hp_label.text = "%d / %d" % [int(peer.hp), int(peer.max_hp)]
	_show_target_row(target_mp_bar, true)
	target_mp_bar.max_value = maxf(peer.max_mp, 1.0)
	target_mp_bar.value = peer.mp
	if _target_mp_label:
		_target_mp_label.text = "%d / %d" % [int(peer.mp), int(peer.max_mp)]
	_show_target_row(target_st_bar, true)
	target_st_bar.max_value = maxf(peer.max_stamina, 1.0)
	target_st_bar.value = peer.stamina
	if _target_st_label:
		_target_st_label.text = "%d / %d" % [int(peer.stamina), int(peer.max_stamina)]
	peer.hp_changed.connect(_on_target_hp_changed)
	peer.mp_changed.connect(_on_target_mp_changed)
	peer.stamina_changed.connect(_on_target_stamina_changed)
	peer.cast_started.connect(_on_target_cast_started)
	peer.cast_ended.connect(_on_target_cast_ended)
	peer.buffs_changed.connect(_on_target_buffs_changed)
	# Pick up an in-progress cast at target-time (peer may have been
	# casting before we targeted them; the bar should appear immediately).
	if peer.is_casting():
		_show_target_cast_bar(peer.cast_spell_name)
	_refresh_target_buffs_label()
	# Track 22.H — RemotePlayer now broadcasts target_changed when
	# the server's EntityTarget for them lands. Subscribe + refresh
	# so the ToT frame shows what tracked peers are attacking.
	if peer.has_signal("target_changed"):
		peer.target_changed.connect(_on_tracked_target_target_changed)
	_refresh_tot()

func _on_target_mp_changed(current: float, maximum: float) -> void:
	target_mp_bar.max_value = maxf(maximum, 1.0)
	target_mp_bar.value = current
	if _target_mp_label:
		_target_mp_label.text = "%d / %d" % [int(current), int(maximum)]

func _on_target_stamina_changed(current: float, maximum: float) -> void:
	target_st_bar.max_value = maxf(maximum, 1.0)
	target_st_bar.value = current
	if _target_st_label:
		_target_st_label.text = "%d / %d" % [int(current), int(maximum)]

func _on_target_cast_started(spell_name: String, _duration: float) -> void:
	_show_target_cast_bar(spell_name)

func _on_target_cast_ended() -> void:
	_target_cast_row.visible = false

func _show_target_cast_bar(spell_name: String) -> void:
	_target_cast_row.visible = true
	target_cast_bar.value = 0.0
	target_cast_label.text = spell_name

func _on_target_buffs_changed() -> void:
	_refresh_target_buffs_label()

# The target's buffs as a row of icons (BuffIcon, the same one the player's
# own strips use), for any target that carries the server's buff snapshot (a
# player or a pet).
#
# A target with a timed buff says its buffs changed on every frame (the time
# left counts down), so the icons are made again only when the buffs
# themselves change; otherwise each keeps its place and is given its time.
# Made again every frame, no icon lived long enough to show its tooltip, the
# only place a buff's whole name is.
func _refresh_target_buffs_label() -> void:
	var container := _target_buff_icons
	var names := PackedStringArray()
	var durations := PackedFloat32Array()
	if is_instance_valid(_tracked_target) and _tracked_target.has_method("apply_buff_snapshot"):
		names = _tracked_target.buff_names
		durations = _tracked_target.buff_durations
	var shown := container.get_children()
	var same := shown.size() == names.size()
	for i in names.size():
		same = same and (shown[i] as BuffIcon).buff_name == names[i]
	if not same:
		for child in shown:
			container.remove_child(child)
			child.queue_free()
		for buff in names:
			var icon := BuffIcon.new()
			icon.show_buff(buff)
			container.add_child(icon)
	for i in names.size():
		(container.get_child(i) as BuffIcon).set_time(durations[i] if i < durations.size() else 0.0)
	container.visible = not names.is_empty()

func _on_target_hp_changed(current: float, maximum: float) -> void:
	target_hp_bar.max_value = maximum
	target_hp_bar.value = current
	if _target_hp_label:
		_target_hp_label.text = "%d / %d" % [int(current), int(maximum)]

func _on_target_enemy_died(_enemy) -> void:
	_tracked_target = null
	target_frame.visible = false
	# Track 21B — also drop the ToT binding so the next target's
	# ToT doesn't carry a stale hp_changed subscription from the
	# previous one.
	_clear_tot_entity_binding()
	if _tot_frame != null:
		_tot_frame.visible = false

# Track 21B — resolves "what is my target currently targeting?" and
# renders it in the ToT frame.
#
# Source of truth varies by tracked-target kind:
#   - RemoteEnemy: server-sent `target_id` field (driven by EntityTarget
#     broadcasts). Resolved through the id partition to a RemotePlayer
#     / RemoteEnemy / RemotePet / local player.
#   - Other tracked kinds (peer player, vendor, pet target frame
#     usage, etc.): hidden — server doesn't broadcast peer→peer
#     targeting yet.
func _refresh_tot() -> void:
	if _tot_frame == null:
		_clear_tot_entity_binding()
		return
	if _tracked_target == null or not is_instance_valid(_tracked_target):
		_clear_tot_entity_binding()
		_tot_frame.visible = false
		return

	var tot_id: int = _resolve_tracked_target_target_id()
	if tot_id == 0:
		_clear_tot_entity_binding()
		_tot_frame.visible = false
		return

	# The tracked target is targeting the local player. PlayerStats is the
	# source; we keep _tot_entity = null and let the existing _on_hp_changed
	# handler tick the bar.
	if tot_id == Net.get_player_id():
		_clear_tot_entity_binding()
		var pname := PlayerStats.player_name if PlayerStats.player_name != "" else "You"
		_tot_name_label.text = pname
		_tot_hp_bar.max_value = maxf(PlayerStats.max_hp, 1.0)
		_tot_hp_bar.value = PlayerStats.hp
		if _tot_hp_label:
			_tot_hp_label.text = "%d / %d" % [int(PlayerStats.hp), int(PlayerStats.max_hp)]
		_tot_frame.visible = true
		return

	# Otherwise resolve to a remote entity by id partition. If the
	# entity isn't visible yet (AOI gap, despawn race), hide the
	# frame until the next refresh.
	var entity: Node = _resolve_remote_entity(tot_id)
	if entity == null or not is_instance_valid(entity):
		_clear_tot_entity_binding()
		_tot_frame.visible = false
		return

	_bind_tot_entity(entity)
	_render_tot_entity()

func _resolve_tracked_target_target_id() -> int:
	# RemoteEnemy / RemotePlayer both carry an authoritative
	# target_id from the server's EntityTarget broadcasts (Track 21B
	# for enemies, Track 22.H for peers). Same field name on both.
	if (_tracked_target.is_in_group("remote_enemies")
			or _tracked_target.is_in_group("remote_players")) \
			and "target_id" in _tracked_target:
		return int(_tracked_target.target_id)
	return 0

func _resolve_remote_entity(id: int) -> Node:
	if id <= 0:
		return null
	const _ENEMY_BASE: int = 1_000_000_000
	const _LOOT_BAG_BASE: int = 2_000_000_000
	const _PET_BASE: int = 3_000_000_000
	if id >= _PET_BASE:
		return RemotePetManager.get_by_id(id)
	if id >= _LOOT_BAG_BASE:
		return null  # bags aren't combat targets
	if id >= _ENEMY_BASE:
		return RemoteEnemyManager.get_by_id(id)
	# Player char_ids land below ENEMY_ID_BASE.
	return RemotePlayerManager.get_by_id(id)

func _bind_tot_entity(entity: Node) -> void:
	if _tot_entity == entity:
		return
	_clear_tot_entity_binding()
	_tot_entity = entity
	if entity.has_signal("hp_changed"):
		entity.hp_changed.connect(_on_tot_entity_hp_changed)
	if entity.has_signal("died"):
		entity.died.connect(_on_tot_entity_died)

func _clear_tot_entity_binding() -> void:
	if not is_instance_valid(_tot_entity):
		_tot_entity = null
		return
	if _tot_entity.has_signal("hp_changed") and _tot_entity.is_connected("hp_changed", _on_tot_entity_hp_changed):
		_tot_entity.hp_changed.disconnect(_on_tot_entity_hp_changed)
	if _tot_entity.has_signal("died") and _tot_entity.is_connected("died", _on_tot_entity_died):
		_tot_entity.died.disconnect(_on_tot_entity_died)
	_tot_entity = null

func _render_tot_entity() -> void:
	if not is_instance_valid(_tot_entity):
		return
	var nm := "Unknown"
	if "mob_name" in _tot_entity and _tot_entity.mob_name != "":
		nm = _tot_entity.mob_name
	elif "pet_name" in _tot_entity:
		nm = _tot_entity.pet_name
	var hp: float = _tot_entity.hp if "hp" in _tot_entity else 0.0
	var max_hp: float = _tot_entity.max_hp if "max_hp" in _tot_entity else 1.0
	_tot_name_label.text = nm
	_tot_hp_bar.max_value = maxf(max_hp, 1.0)
	_tot_hp_bar.value = hp
	if _tot_hp_label:
		_tot_hp_label.text = "%d / %d" % [int(hp), int(max_hp)]
	_tot_frame.visible = true

func _on_tot_entity_hp_changed(current: float, maximum: float) -> void:
	_tot_hp_bar.max_value = maxf(maximum, 1.0)
	_tot_hp_bar.value = current
	if _tot_hp_label:
		_tot_hp_label.text = "%d / %d" % [int(current), int(maximum)]

func _on_tot_entity_died(_who) -> void:
	_clear_tot_entity_binding()
	if _tot_frame != null:
		_tot_frame.visible = false

func _on_tracked_target_target_changed(_target_id: int) -> void:
	# RemoteEnemy fired its target_changed signal. Re-resolve.
	_refresh_tot()

# ── Player state ──────────────────────────────────────────────────────────────

func _on_player_state_changed(new_state: int) -> void:
	if new_state == PlayerCharacter.PlayerState.SITTING:
		_notices.show_notice(HudNotices.POSTURE, MARK_RESTING, NOTICE_RESTING)
	else:
		_notices.hide_notice(HudNotices.POSTURE)

# ── Shared with the chat commands ─────────────────────────────────────────────

# Show or hide the debug console and say which. Shared by the backtick key
# and `/console` (hud_chat_commands.gd).
func _toggle_debug_console() -> void:
	if _debug_console == null:
		return
	_debug_console.toggle()
	CombatLog.add_line(
		"Debug console: %s (%d lines buffered)" % [
			"ON" if _debug_console.visible else "OFF",
			DebugLog.recent_lines.size(),
		],
		CombatLog.MsgType.INFO,
	)

# Open the inspect window on another player. Shared by /inspect
# (hud_chat_commands.gd) and a right-click on the player
# (Targeting.inspect_requested).
func _inspect_player(rp: RemotePlayer) -> void:
	if rp.char_id < 0:
		CombatLog.add_line("Target has no character id.", CombatLog.MsgType.INFO)
		return
	# The server refuses an inspect beyond its own (looser) range; checking
	# here first gives a clean line instead of an empty window.
	if is_instance_valid(_player) \
			and _player.global_position.distance_to(rp.global_position) > INSPECT_RANGE:
		CombatLog.add_line(
			"You are too far away to inspect %s." % rp.player_name, CombatLog.MsgType.INFO)
		return
	if _inspect_window != null:
		_inspect_window.open_for(rp.char_id, rp.player_name)
	Net.broadcast_inspect_player(rp.char_id)
