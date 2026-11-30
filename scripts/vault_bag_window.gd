extends BagWindow
class_name VaultBagWindow

# The window on a bag resting in a bank vault (PD_W0032; user, 2026-11-09: a
# banked bag's slots are the vault's extra room, and the bank opens the bag,
# as EQ's did). The same grid as a carried bag's, read from BankerManager's
# mirror of the vault. A left click is the cursor grammar on that inner slot
# (lift with an empty hand, place while holding: BankerManager.click_cell); a
# right click is the quick withdraw to the bags, holding something or not.
# Nothing here holds state: the server's vault snapshot repaints it.

var shared: bool = false
var vault_slot: int = -1

func init_vault_bag(p_shared: bool, p_vault_slot: int, bag_item: ItemData) -> void:
	shared = p_shared
	vault_slot = p_vault_slot
	var where := "shared vault" if shared else "vault"
	_build_ui("%s (%s)" % [bag_item.item_name, where], bag_item.bag_num_slots)
	BankerManager.vault_changed.connect(_on_vault_changed)
	_refresh()

func _contents() -> Array:
	return BankerManager.get_vault_bag(shared, vault_slot)

func _on_vault_changed(changed_shared: bool) -> void:
	if changed_shared == shared:
		_refresh()

func _on_slot_input(event: InputEvent, index: int) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		BankerManager.click_cell(shared, vault_slot, index)
		_tooltip.visible = false
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		BankerManager.quick_withdraw(shared, vault_slot, index)
		get_viewport().set_input_as_handled()
