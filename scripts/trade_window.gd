extends DraggablePanel
class_name TradeWindow

# The trade window (docs/design/trade_window.md).
#
# A two-sided view driven ENTIRELY by the server. The client holds no trade
# state of its own: it draws the last `world_trade_offer_update` for each
# side, forwards clicks as intents, and closes on `world_trade_closed`. Escrow
# is server-side (offered items stay locked in the owner's real inventory
# until the atomic commit), so nothing here can dupe or strand an item.
#
# Click one of YOUR eight slots while holding an item to offer it from the
# hand; click a filled slot of yours to take it back. The partner's side is
# only shown. Coins are typed into one field per coin. Any edit clears both
# accepts, server-side, so what each side says of accepting is always true.
#
# The frame is scenes/trade_window.tscn (the two sides, the hint and the
# buttons); this script fills each side's slots and coins.

const TRADE_SLOTS := 8
const TIERS := ["platinum", "gold", "silver", "copper"]
const COIN_FIELD_WIDTH := 96.0
const MOST_COINS := 999999
# How often the coins are sent at the most. A field dragged by its arrows changes
# once a drawn frame, and until 2026-12-31 each change went out as an offer of
# its own: more than the server reads of one player, so that an Accept, a word or
# a blow sent after them waited seconds for its turn.
const COINS_EVERY_SECS := 0.2
const ACCEPTED := "Accepted"
const NOT_ACCEPTED := "Not accepted"

var _partner_id: int = -1
var _my_slots: Array[UISlot] = []
var _their_slots: Array[UISlot] = []
# What each slot holds, as the server last said: the item's resource path, or
# "" for an empty slot.
var _my_paths: PackedStringArray = []
var _their_paths: PackedStringArray = []
var _coin_fields: Dictionary = {}  # tier name -> SpinBox
# My coins as the server has them: what it last said, or what it was told since.
# Only another amount is sent, so re-committing an unchanged value cannot fire a
# no-op edit that clears both accepts.
var _my_coins: Array[int] = [0, 0, 0, 0]
# A field has changed and has not been sent yet; it goes when `_coins_wait` is up.
var _coins_waiting := false
var _coins_wait: Timer
# Sends an offer of coins (platinum, gold, silver, copper). A probe listens here.
var send_coins: Callable = Net.broadcast_trade_offer_coins
var _tooltip: PanelContainer
var _tooltip_label: Label

@onready var _frame: Control = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _with: Label = $Frame/Body/VBox/With
@onready var _my_grid: GridContainer = $Frame/Body/VBox/Sides/Mine/Slots
@onready var _their_grid: GridContainer = $Frame/Body/VBox/Sides/Theirs/Slots
@onready var _my_coin_grid: GridContainer = $Frame/Body/VBox/Sides/Mine/Coins
@onready var _their_coins: CoinRow = $Frame/Body/VBox/Sides/Theirs/Coins
@onready var _my_accept: Label = $Frame/Body/VBox/Sides/Mine/Head/Accepted
@onready var _their_accept: Label = $Frame/Body/VBox/Sides/Theirs/Head/Accepted
@onready var _accept_button: Button = $Frame/Body/VBox/Buttons/AcceptButton
@onready var _cancel_button: Button = $Frame/Body/VBox/Buttons/CancelButton

func _ready() -> void:
	var tip := make_tooltip()
	_tooltip = tip[0]
	_tooltip_label = tip[1]
	_build()
	fit_content(_frame)
	centre_when_first_shown()
	Net.world_trade_opened.connect(_on_trade_opened)
	Net.world_trade_offer_update.connect(_on_offer_update)
	Net.world_trade_accept_state.connect(_on_accept_state)
	Net.world_trade_closed.connect(_on_trade_closed)
	# Closing the window (its button, or the HUD's ESC) while a session is
	# live must CANCEL it server-side, or the offered items stay escrowed with
	# no window to reach Cancel from. `_on_trade_closed` clears `_partner_id`
	# before hiding, so a server-driven close does not double-cancel.
	_header.close_pressed.connect(func() -> void: visible = false)
	visibility_changed.connect(_on_visibility_changed)

func _on_visibility_changed() -> void:
	if not visible:
		_coins_waiting = false
	if not visible and _partner_id >= 0:
		_partner_id = -1
		Net.broadcast_trade_cancel()

func _build() -> void:
	_my_paths.resize(TRADE_SLOTS)
	_their_paths.resize(TRADE_SLOTS)
	for mine in [true, false]:
		var grid: GridContainer = _my_grid if mine else _their_grid
		for i in TRADE_SLOTS:
			var cell := UISlot.new()
			if mine:
				cell.gui_input.connect(_on_my_slot_input.bind(i))
			cell.mouse_entered.connect(_on_slot_hover.bind(mine, i))
			cell.mouse_exited.connect(func() -> void: _tooltip.visible = false)
			grid.add_child(cell)
			(_my_slots if mine else _their_slots).append(cell)
	_coins_wait = Timer.new()
	_coins_wait.one_shot = true
	_coins_wait.wait_time = COINS_EVERY_SECS
	_coins_wait.timeout.connect(_push_coins)
	add_child(_coins_wait)
	# One amount per coin, two to a line, each beside its coin.
	_my_coin_grid.columns = 4
	for tier: String in TIERS:
		_my_coin_grid.add_child(CoinRow.coin_picture(tier))
		var box := SpinBox.new()
		box.min_value = 0
		box.max_value = MOST_COINS
		box.custom_minimum_size.x = COIN_FIELD_WIDTH
		box.tooltip_text = tier.capitalize()
		box.value_changed.connect(func(_v: float) -> void: _coins_changed())
		_coin_fields[tier] = box
		_my_coin_grid.add_child(box)
	_their_coins.show_coins(0, 0, 0, 0)
	_accept_button.pressed.connect(_accept)
	_cancel_button.pressed.connect(func() -> void: Net.broadcast_trade_cancel())

# A filled slot of mine takes its item back; an empty one offers what the
# hand holds.
func _on_my_slot_input(event: InputEvent, window_slot: int) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	_tooltip.visible = false
	if _my_paths[window_slot] != "":
		Net.broadcast_trade_retrieve_item(window_slot)
		return
	if Inventory.cursor_slot == null:
		CombatLog.add_line("Pick up the item you want to trade first.", CombatLog.MsgType.INFO)
		return
	Net.broadcast_trade_offer_item(window_slot, NetProtocol.INV_LOCATION_CURSOR, 0)

# What an offered item is, on either side: the thing to read before accepting.
func _on_slot_hover(mine: bool, window_slot: int) -> void:
	var path: String = (_my_paths if mine else _their_paths)[window_slot]
	var item := load(path) as ItemData if path != "" else null
	if item == null:
		_tooltip.visible = false
		return
	_tooltip_label.text = item_tooltip_text(item, "Click to take it back" if mine else "")
	show_tooltip_beside(_tooltip, (_my_slots if mine else _their_slots)[window_slot])

# The first change goes at once, and those that follow it closely as one, when
# the wait is up: the last amount typed or dragged to is always sent.
func _coins_changed() -> void:
	_coins_waiting = true
	if _coins_wait.is_stopped():
		_push_coins()

func _push_coins() -> void:
	if not _coins_waiting:
		return
	_coins_waiting = false
	var wanted: Array[int] = []
	for tier: String in TIERS:
		wanted.append(int(_coin_fields[tier].value))
	# No-op edits never reach the server (an edit clears both accepts).
	if wanted == _my_coins:
		return
	_my_coins = wanted
	send_coins.call(wanted[0], wanted[1], wanted[2], wanted[3])
	_coins_wait.start()

# What is accepted is the offer as it stands on the screen, the coins just typed
# included: sent after the Accept, they would undo it.
func _accept() -> void:
	_push_coins()
	Net.broadcast_trade_accept()

func _on_trade_opened(partner_id: int, partner_name: String) -> void:
	_partner_id = partner_id
	_with.text = "With %s" % partner_name
	_reset_view()
	visible = true

func _reset_view() -> void:
	for i in TRADE_SLOTS:
		_my_paths[i] = ""
		_their_paths[i] = ""
		_my_slots[i].show_stack(null)
		_their_slots[i].show_stack(null)
	for tier: String in _coin_fields:
		_coin_fields[tier].set_value_no_signal(0)
	_my_coins = [0, 0, 0, 0]
	_coins_waiting = false
	_their_coins.show_coins(0, 0, 0, 0)
	_set_accepts(false, false)

func _on_offer_update(mine: bool, item_paths: PackedStringArray, counts: PackedInt32Array, platinum: int, gold: int, silver: int, copper: int) -> void:
	# Always applied, visible or not: the server is the only source of truth
	# and a dropped update would leave the next open showing stale offers.
	var slots := _my_slots if mine else _their_slots
	for i in TRADE_SLOTS:
		var path: String = item_paths[i] if i < item_paths.size() else ""
		var count: int = counts[i] if i < counts.size() else 0
		if mine:
			_my_paths[i] = path
		else:
			_their_paths[i] = path
		var item := load(path) as ItemData if path != "" else null
		if item == null:
			slots[i].show_stack(null)
		else:
			slots[i].show_stack({"item": item, "count": count})
	if mine:
		# The fields show what the server APPLIED, never what was typed: a
		# refused overdraft snaps back instead of lying about the offer. An
		# amount still waiting to be sent stands, and is answered in its turn.
		_my_coins = [platinum, gold, silver, copper]
		if not _coins_waiting:
			for t in TIERS.size():
				_coin_fields[TIERS[t]].set_value_no_signal(_my_coins[t])
	else:
		_their_coins.show_coins(platinum, gold, silver, copper)

# What a side shows, as text (the probes read these): each slot's item name
# ("" for an empty slot), and whether the side says it has accepted.
func shown_offer(mine: bool) -> PackedStringArray:
	var out := PackedStringArray()
	for path in (_my_paths if mine else _their_paths):
		var item := load(path) as ItemData if path != "" else null
		out.append(item.item_name if item != null else "")
	return out

func shown_accepted(mine: bool) -> bool:
	return (_my_accept if mine else _their_accept).text == ACCEPTED

func _on_accept_state(you: bool, them: bool) -> void:
	_set_accepts(you, them)

func _set_accepts(you: bool, them: bool) -> void:
	for pair in [[_my_accept, you], [_their_accept, them]]:
		var label: Label = pair[0]
		label.text = ACCEPTED if pair[1] else NOT_ACCEPTED
		if pair[1]:
			label.add_theme_color_override("font_color", UITheme.palette_colour("good"))
		else:
			label.remove_theme_color_override("font_color")

func _on_trade_closed(_committed: bool, reason: String) -> void:
	if reason != "":
		CombatLog.add_line(reason, CombatLog.MsgType.INFO)
	_partner_id = -1
	visible = false
