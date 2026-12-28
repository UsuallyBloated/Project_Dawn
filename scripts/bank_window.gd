extends DraggablePanel

# The banker's window: two pages. Coins moves coin between the carried purse
# and the weightless bank and exchanges it between tiers; Items is the
# 10-slot vault of this character and the 2 slots every character of the
# account shares.
#
# Server-authoritative: every action sends an intent and waits for the server's
# CoinsUpdate (purse) and BankSnapshot (bank) to refresh what is shown; nothing
# is changed here first. Since PD_W0032 a vault slot follows the cursor grammar
# of every inventory slot: a left click lifts what it holds into an empty hand,
# or places what is held into it (an empty slot takes it, the same item merges,
# a different one swaps), and a bag rests in the vault with its contents; a
# right click on a banked bag opens a window on it (VaultBagWindow).
# See docs/concepts/world/currency.md.
#
# The frame is scenes/bank_window.tscn; this script fills the amount fields,
# the exchange lists and the vault slots, and wires the buttons.

# The server's BankExchange tiers, 0 = copper to 3 = platinum.
const TIER_NAMES := ["Copper", "Silver", "Gold", "Platinum"]
const AMOUNT_FIELD_WIDTH := 104.0
const DEPOSIT_TARGETS := ["This character", "Shared"]
const HINT_OPEN_BAG := "Left-click to pick up. Right-click to open."
const HINT_WITHDRAW := "Left-click to pick up. Right-click to withdraw."

@onready var _frame: VBoxContainer = $Frame
@onready var _header: WindowHeader = $Frame/Header
@onready var _keeper: Label = $Frame/Body/VBox/Keeper
@onready var _pages: TabPages = $Frame/Body/VBox/Pages
@onready var _carried: CoinRow = $Frame/Body/VBox/Pages/Coins/Purses/Carried
@onready var _banked: CoinRow = $Frame/Body/VBox/Pages/Coins/Purses/Banked
@onready var _amounts: GridContainer = $Frame/Body/VBox/Pages/Coins/MoveRow/Amounts
@onready var _deposit_btn: Button = $Frame/Body/VBox/Pages/Coins/MoveRow/Buttons/DepositBtn
@onready var _withdraw_btn: Button = $Frame/Body/VBox/Pages/Coins/MoveRow/Buttons/WithdrawBtn
@onready var _qty_spin: SpinBox = $Frame/Body/VBox/Pages/Coins/ExRow/QtySpin
@onready var _from_opt: OptionButton = $Frame/Body/VBox/Pages/Coins/ExRow/FromOpt
@onready var _to_opt: OptionButton = $Frame/Body/VBox/Pages/Coins/ExRow/ToOpt
@onready var _exchange_btn: Button = $Frame/Body/VBox/Pages/Coins/ExFoot/ExchangeBtn
@onready var _target: TabRow = $Frame/Body/VBox/Pages/Items/Target
@onready var _personal_grid: GridContainer = $Frame/Body/VBox/Pages/Items/PersonalGrid
@onready var _shared_grid: GridContainer = $Frame/Body/VBox/Pages/Items/SharedGrid

# One field per coin, in CoinRow.TIERS order (platinum to copper, the order
# the wire carries an amount in).
var _amount_spins: Array[SpinBox] = []

# Armed by a deposit or withdraw send; the confirming BankSnapshot clears the
# amount fields. A refusal disarms it so the amounts stay for a retry.
var _pending_clear := false

# The vault slots, drawn from BankerManager's mirror of the vault.
var _personal_cells: Array[UISlot] = []
var _shared_cells: Array[UISlot] = []
# Open windows on banked bags, keyed by [shared, vault slot]. A window never
# outlives its bag's place in the vault (_close_orphaned_bag_windows) or the
# bank window being open.
var _bag_windows: Dictionary = {}
var _tooltip: PanelContainer = null
var _tooltip_label: Label = null

func _ready() -> void:
	_build_ui()
	PlayerStats.coins_changed.connect(func(_p, _g, _s, _c): _refresh_wallet())
	BankerManager.bank_balance_changed.connect(_on_bank_balance_changed)
	BankerManager.banker_closed.connect(func(): visible = false)
	BankerManager.vault_changed.connect(_refresh_vault)
	Net.world_bank_rejected.connect(_on_bank_rejected)
	visibility_changed.connect(_on_visibility_changed)

func open_for(banker_name: String) -> void:
	_keeper.text = "%s  /  Banker" % banker_name
	_refresh_wallet()
	_refresh_bank()
	_refresh_vault(false)
	_refresh_vault(true)
	visible = true

# ── Building ──────────────────────────────────────────────────────────────────

func _build_ui() -> void:
	_header.close_pressed.connect(func(): visible = false)

	# The purses. A right click on a coin moves that whole stack: carried
	# coin into the bank, banked coin out of it. Exact amounts use the fields.
	_carried.set_action_hint("right-click to deposit all of it")
	_carried.coin_pressed.connect(_on_coin_pressed.bind(false))
	_banked.set_action_hint("right-click to withdraw all of it")
	_banked.coin_pressed.connect(_on_coin_pressed.bind(true))

	# One amount field per coin, each beside its coin.
	for tier: String in CoinRow.TIERS:
		_amounts.add_child(CoinRow.coin_picture(tier))
		var spin := SpinBox.new()
		spin.min_value = 0
		spin.max_value = 1_000_000_000
		spin.step = 1
		spin.custom_minimum_size = Vector2(AMOUNT_FIELD_WIDTH, 0.0)
		spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spin.tooltip_text = "%s to move" % tier.capitalize()
		_amounts.add_child(spin)
		_amount_spins.append(spin)
	_deposit_btn.pressed.connect(_do_deposit)
	_withdraw_btn.pressed.connect(_do_withdraw)

	for i in TIER_NAMES.size():
		_from_opt.add_item(TIER_NAMES[i], i)
		_to_opt.add_item(TIER_NAMES[i], i)
	_from_opt.select(0)  # Copper
	_to_opt.select(1)  # Silver
	_exchange_btn.pressed.connect(_do_exchange)

	# Items: which vault a right-click in the bags deposits to, then the two
	# vaults.
	_target.set_tabs(PackedStringArray(DEPOSIT_TARGETS))
	_target.current = 1 if BankerManager.deposit_to_shared else 0
	_target.tab_chosen.connect(func(index: int): BankerManager.deposit_to_shared = index == 1)
	_personal_cells = _fill_vault_grid(_personal_grid, false, BankerManager.BANK_VAULT_SLOTS)
	_shared_cells = _fill_vault_grid(_shared_grid, true, BankerManager.ACCOUNT_VAULT_SLOTS)

	var tip := make_tooltip()
	_tooltip = tip[0]
	_tooltip_label = tip[1]
	# Coins is the page the window opens on, so a deposit's cleared fields
	# are in view.
	_pages.current = 0
	fit_content(_frame)
	centre_when_first_shown()

func _fill_vault_grid(grid: GridContainer, shared: bool, count: int) -> Array[UISlot]:
	var cells: Array[UISlot] = []
	for i in count:
		var cell := UISlot.new()
		cell.mouse_entered.connect(_on_vault_cell_hover.bind(shared, i))
		cell.mouse_exited.connect(func(): _tooltip.visible = false)
		cell.gui_input.connect(_on_vault_cell_input.bind(shared, i))
		grid.add_child(cell)
		cells.append(cell)
	return cells

# ── The vault ─────────────────────────────────────────────────────────────────

# What a vault slot's tooltip says: the item as every window describes it,
# then what the two clicks do here. "" for an empty slot.
func vault_tooltip_text(shared: bool, slot: int) -> String:
	var entry = BankerManager.vault_cell(shared, slot)
	if entry == null:
		return ""
	var item: ItemData = entry["item"]
	return item_tooltip_text(item, HINT_OPEN_BAG if item.type == ItemData.Type.BAG else HINT_WITHDRAW)

func _on_vault_cell_hover(shared: bool, slot: int) -> void:
	var text := vault_tooltip_text(shared, slot)
	if text == "":
		_tooltip.visible = false
		return
	_tooltip_label.text = text
	show_tooltip_beside(_tooltip, (_shared_cells if shared else _personal_cells)[slot])

# The same mouse grammar as a bag slot: a left click lifts into an empty hand
# or places what is held (BankerManager.click_cell sends it, the server
# decides between a move, a merge and a swap), a right click opens a banked
# bag or quick-withdraws anything else (holding something or not: the
# withdrawal goes to the bags, never the hand).
func _on_vault_cell_input(event: InputEvent, shared: bool, slot: int) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		BankerManager.click_cell(shared, slot)
		_tooltip.visible = false
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		var entry = BankerManager.vault_cell(shared, slot)
		if entry != null and entry["item"].type == ItemData.Type.BAG:
			_toggle_bag(shared, slot, entry["item"])
		else:
			BankerManager.quick_withdraw(shared, slot)
		get_viewport().set_input_as_handled()

func _refresh_vault(shared: bool) -> void:
	_close_orphaned_bag_windows()
	var cells: Array[UISlot] = _shared_cells if shared else _personal_cells
	var arr: Array = BankerManager.get_vault(shared)
	for i in cells.size():
		var entry = arr[i] if i < arr.size() else null
		cells[i].show_stack(entry)
		# A bag shows no number, and an open one is lit, as in the inventory.
		var is_bag: bool = entry != null and entry["item"].type == ItemData.Type.BAG
		if is_bag:
			cells[i].set_count(0)
		cells[i].set_selected(is_bag and _bag_is_open(shared, i))

# ── Banked bags ───────────────────────────────────────────────────────────────

func _toggle_bag(shared: bool, slot: int, bag_item: ItemData) -> void:
	var key := [shared, slot]
	var win: VaultBagWindow = _bag_windows.get(key)
	if win != null:
		win.visible = not win.visible
	else:
		# Beside this window under the HUD, as a carried bag's window is beside
		# the Character window, so it can come to the front over the bank.
		win = VaultBagWindow.new()
		get_parent().add_child(win)
		tree_exiting.connect(win.queue_free)
		win.init_vault_bag(shared, slot, bag_item)
		win.position = global_position + Vector2(size.x + 8, slot * 12)
		win.visibility_changed.connect(_refresh_vault.bind(shared))
		_bag_windows[key] = win
	_refresh_vault(shared)

# A window is keyed by the vault slot, not by the bag: close any whose slot no
# longer holds a bag (the bag was lifted out or swapped for something else).
func _close_orphaned_bag_windows() -> void:
	for key in _bag_windows.keys():
		var entry = BankerManager.vault_cell(key[0], key[1])
		if entry == null or entry["item"].type != ItemData.Type.BAG:
			_bag_windows[key].queue_free()
			_bag_windows.erase(key)

func _bag_is_open(shared: bool, slot: int) -> bool:
	var win: VaultBagWindow = _bag_windows.get([shared, slot])
	return win != null and win.visible

func _on_visibility_changed() -> void:
	# Keep BankerManager.bank_is_open in step, so a right-click in the bags
	# deposits only while this window is open.
	BankerManager.bank_is_open = visible
	if not visible:
		_tooltip.visible = false
		for win in _bag_windows.values():
			win.visible = false

# ── Coins shown ───────────────────────────────────────────────────────────────

func _refresh_wallet() -> void:
	_carried.show_coins(PlayerStats.platinum, PlayerStats.gold, PlayerStats.silver, PlayerStats.copper)

func _refresh_bank() -> void:
	_banked.show_coins(BankerManager.bank_platinum, BankerManager.bank_gold, BankerManager.bank_silver, BankerManager.bank_copper)

# A right click on a coin moves that whole stack: a carried coin into the
# bank, a banked coin out of it. Exact amounts use the fields below.
func _on_coin_pressed(tier: String, button: MouseButton, from_bank: bool) -> void:
	if button != MOUSE_BUTTON_RIGHT:
		return
	var amount: int = (_banked if from_bank else _carried).shown(tier)
	if amount <= 0:
		return
	# The wire's order is CoinRow's: platinum, gold, silver, copper.
	var coins := [0, 0, 0, 0]
	coins[CoinRow.TIERS.find(tier)] = amount
	if from_bank:
		Net.broadcast_bank_withdraw(coins[0], coins[1], coins[2], coins[3])
	else:
		Net.broadcast_bank_deposit(coins[0], coins[1], coins[2], coins[3])

# A deposit or withdrawal that landed arrives as a fresh BankSnapshot: that is
# the cue to clear the amount fields (never on the send, since the server can
# refuse). Snapshots from a login or another action clear nothing, since the
# flag is only armed by _do_deposit and _do_withdraw.
func _on_bank_balance_changed(_platinum: int, _gold: int, _silver: int, _copper: int) -> void:
	_refresh_bank()
	if _pending_clear:
		_pending_clear = false
		_clear_amounts()

# ── Actions (the server decides; nothing is changed here first) ───────────────

# The fields' values as [platinum, gold, silver, copper], the wire's order.
func _amounts_entered() -> Array:
	var out: Array = []
	for spin in _amount_spins:
		out.append(int(spin.value))
	return out

func _clear_amounts() -> void:
	for spin in _amount_spins:
		spin.value = 0

func _do_deposit() -> void:
	var a := _amounts_entered()
	if a[0] == 0 and a[1] == 0 and a[2] == 0 and a[3] == 0:
		return
	Net.broadcast_bank_deposit(a[0], a[1], a[2], a[3])
	_pending_clear = true

func _do_withdraw() -> void:
	var a := _amounts_entered()
	if a[0] == 0 and a[1] == 0 and a[2] == 0 and a[3] == 0:
		return
	Net.broadcast_bank_withdraw(a[0], a[1], a[2], a[3])
	_pending_clear = true

func _do_exchange() -> void:
	var from_tier := _from_opt.get_selected_id()
	var to_tier := _to_opt.get_selected_id()
	var qty := int(_qty_spin.value)
	if from_tier == to_tier or qty <= 0:
		return
	Net.broadcast_bank_exchange(from_tier, to_tier, qty)

func _on_bank_rejected(reason: String) -> void:
	# The amounts entered stay, so the player can fix them and try again (the
	# server left the purse untouched); only a confirming snapshot clears them.
	_pending_clear = false
	CombatLog.add_line(reason, CombatLog.MsgType.INFO)
