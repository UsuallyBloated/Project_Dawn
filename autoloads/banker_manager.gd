extends Node

# Town Banker NPC manager (Banker slice 1: coins). Mirrors VendorManager's
# proximity + open pattern. The Banker offers zero-weight coin storage
# (deposit / withdraw) and tier exchange — the relief valve for the four-tier
# coin-weight system. See docs/concepts/world/currency.md.
#
# The player's *bank* balance is server-authoritative and display-only on the
# client: this autoload caches it from the server's BankSnapshot (seeded on
# login, refreshed after every deposit/withdraw) so the BankWindow can render
# immediately on open. The carried wallet stays on PlayerStats as before.

signal banker_opened(banker_name: String)
signal banker_closed
signal bank_balance_changed(platinum: int, gold: int, silver: int, copper: int)
# PD_W0016 — Banker slice 2. One item vault changed (shared selects which); the
# BankWindow repaints that grid.
signal vault_changed(shared: bool)
# A click on a vault cell was sent to the server (PD_W0032): a lift or a place
# (to_cursor), or a quick withdraw. Nothing here holds state about it; the
# server's deltas and its vault snapshot repaint. inner_slot is -1 for a vault
# slot itself.
signal vault_move_requested(shared: bool, vault_slot: int, inner_slot: int, to_cursor: bool)
signal vault_withdraw_requested(shared: bool, vault_slot: int, inner_slot: int)

# Item-vault sizes, mirroring the server (world/inventory.rs).
const BANK_VAULT_SLOTS := 10
const ACCOUNT_VAULT_SLOTS := 2

# nearby_banker is set by proximity (BankerNPC body_entered/exited); open_for()
# is preferred when the caller has an explicit reference.
var nearby_banker: Node = null

# Cached bank balance (last BankSnapshot from the server). Four independent
# tier stacks, same convention as the wallet.
var bank_platinum: int = 0
var bank_gold: int = 0
var bank_silver: int = 0
var bank_copper: int = 0

# PD_W0016 — Banker slice 2. Cached item-vault contents (display-only mirror of
# the server). Each entry is null or {item: ItemData, count: int}.
var vault_personal: Array = []   # BANK_VAULT_SLOTS entries
var vault_shared: Array = []     # ACCOUNT_VAULT_SLOTS entries (shared across the account)
# PD_W0032 — what the bags resting in each vault hold: vault slot of the bag
# to an Array of its inner slots (null or {item, count}), as long as the bag
# has slots. A key exists exactly when that vault slot holds a bag.
var vault_bags_personal: Dictionary = {}
var vault_bags_shared: Dictionary = {}

# The server's refusal lines for a vault click, said here first so an honest
# click costs no round trip (the server refuses again whatever is sent).
const BAG_IN_BAG_REFUSAL := "A bag cannot go inside a bag."
# True while the BankWindow is open. The inventory/bag right-click quick-transfer
# deposits to the bank only while this is set; the BankWindow keeps it in sync.
var bank_is_open: bool = false
# Which vault a quick-transfer deposit targets (set by the BankWindow's toggle).
var deposit_to_shared: bool = false

func _ready() -> void:
	vault_personal.resize(BANK_VAULT_SLOTS)
	vault_shared.resize(ACCOUNT_VAULT_SLOTS)
	Net.world_bank_snapshot.connect(_on_bank_snapshot)
	Net.world_bank_item_snapshot.connect(_on_bank_item_snapshot)

func register_nearby(npc: Node) -> void:
	nearby_banker = npc

func unregister_nearby(npc: Node) -> void:
	if nearby_banker == npc:
		nearby_banker = null

func open_for(banker: Node) -> void:
	if banker == null or not is_instance_valid(banker):
		return
	banker_opened.emit(banker.banker_name)

func open_nearby() -> void:
	open_for(nearby_banker)

func close() -> void:
	banker_closed.emit()

func _on_bank_snapshot(platinum: int, gold: int, silver: int, copper: int) -> void:
	bank_platinum = platinum
	bank_gold = gold
	bank_silver = silver
	bank_copper = copper
	bank_balance_changed.emit(platinum, gold, silver, copper)

# PD_W0016 — full contents of one item vault. Rebuild the cached array (resolve
# each item_path to its ItemData) and notify the BankWindow. PD_W0032: the
# bag_* arrays fill the contents of each bag the vault holds, after the vault's
# own slots have said where the bags are and how many slots each has.
func _on_bank_item_snapshot(shared: bool, slots: PackedInt32Array, item_paths: PackedStringArray, counts: PackedInt32Array,
		bag_slots: PackedInt32Array, bag_inner_slots: PackedInt32Array, bag_item_paths: PackedStringArray, bag_counts: PackedInt32Array) -> void:
	var arr: Array = vault_shared if shared else vault_personal
	var bags: Dictionary = vault_bags_shared if shared else vault_bags_personal
	for i in arr.size():
		arr[i] = null
	bags.clear()
	for i in slots.size():
		var s: int = slots[i]
		if s < 0 or s >= arr.size():
			continue
		var item: ItemData = load(item_paths[i]) as ItemData
		if item == null:
			push_warning("BankerManager: bank vault item failed to load: %s" % item_paths[i])
			continue
		arr[s] = {"item": item, "count": int(counts[i])}
		if item.type == ItemData.Type.BAG:
			var inner: Array = []
			inner.resize(item.bag_num_slots)
			bags[s] = inner
	for i in bag_slots.size():
		var inner: Variant = bags.get(bag_slots[i])
		var at: int = bag_inner_slots[i]
		if inner == null or at < 0 or at >= inner.size():
			push_warning("BankerManager: a banked bag row outside any bag (vault slot %d, inner %d); dropped" % [bag_slots[i], at])
			continue
		var item: ItemData = load(bag_item_paths[i]) as ItemData
		if item == null:
			push_warning("BankerManager: banked bag item failed to load: %s" % bag_item_paths[i])
			continue
		inner[at] = {"item": item, "count": int(bag_counts[i])}
	vault_changed.emit(shared)

func get_vault(shared: bool) -> Array:
	return vault_shared if shared else vault_personal

## The inner slots of the bag banked in `vault_slot` (null or {item, count}
## each), or an empty Array when that slot holds no bag.
func get_vault_bag(shared: bool, vault_slot: int) -> Array:
	var bags: Dictionary = vault_bags_shared if shared else vault_bags_personal
	return bags.get(vault_slot, [])

## What a vault cell holds: null or {item, count}. inner_slot is -1 for the
## vault slot itself, else an inner slot of the bag banked in it.
func vault_cell(shared: bool, vault_slot: int, inner_slot: int = -1) -> Variant:
	var cells: Array = get_vault(shared) if inner_slot < 0 else get_vault_bag(shared, vault_slot)
	var at: int = vault_slot if inner_slot < 0 else inner_slot
	return cells[at] if at >= 0 and at < cells.size() else null

## A left click on a vault cell, in the cursor grammar (PD_W0032): with an
## empty hand it lifts what the cell holds; holding something, it places it
## (the server moves it into an empty cell, merges it into the same item up to
## the stack size, or swaps it with a different one). Returns whether a
## request went out.
func click_cell(shared: bool, vault_slot: int, inner_slot: int = -1) -> bool:
	var held: Variant = Inventory.cursor_slot
	if held == null:
		if vault_cell(shared, vault_slot, inner_slot) == null:
			return false
		Net.broadcast_bank_move_item(shared, vault_slot, inner_slot, true)
		vault_move_requested.emit(shared, vault_slot, inner_slot, true)
		return true
	var refusal := entering_refusal(shared, inner_slot >= 0)
	if refusal != "":
		CombatLog.add_line(refusal, CombatLog.MsgType.INFO)
		return false
	Net.broadcast_bank_move_item(shared, vault_slot, inner_slot, false)
	vault_move_requested.emit(shared, vault_slot, inner_slot, false)
	return true

## A right click on a vault cell that is not a bag: the quick withdraw, the
## whole stack to the bags. Returns whether a request went out.
func quick_withdraw(shared: bool, vault_slot: int, inner_slot: int = -1) -> bool:
	var entry: Variant = vault_cell(shared, vault_slot, inner_slot)
	if entry == null or entry["item"].type == ItemData.Type.BAG:
		return false
	Net.broadcast_bank_withdraw_item(shared, vault_slot, inner_slot)
	vault_withdraw_requested.emit(shared, vault_slot, inner_slot)
	return true

## Why what the hand holds may not enter this vault, or "" when it may: a bag
## never goes into a banked bag, and the shared vault (how items pass between
## an account's characters) takes no NO DROP item, loose or inside a held bag.
## The server's rules (ItemVault::cursor_move), asked here first.
func entering_refusal(shared: bool, into_bag: bool) -> String:
	var held: Variant = Inventory.cursor_slot
	if held == null:
		return ""
	var item: ItemData = held["item"]
	if into_bag and item.type == ItemData.Type.BAG:
		return BAG_IN_BAG_REFUSAL
	if shared:
		if item.no_drop:
			return Inventory.NO_DROP_REFUSAL
		for inner in Inventory.cursor_bag_contents:
			if inner != null and inner["item"].no_drop:
				return Inventory.NO_DROP_REFUSAL
	return ""
