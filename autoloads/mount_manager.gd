extends Node

# Mounts and vehicle deeds. Two kinds of item carry `is_mount`:
#
#   - A vehicle's deed (docs/design/vehicles.md): an item with a
#     `vehicle_kind` ("ornithopter", "griffon", "gyrocopter", "rowboat", "airship"),
#     right-clicked in the inventory. It is used, not eaten: the server
#     summons the vehicle where its owner stands and seats them at the helm
#     (never in a fight, while falling or held; a flier never while
#     swimming, and a boat only on water beside its owner, who may be
#     swimming in it), or says why not; used again with the vehicle out, it
#     puts the vehicle away. Everything about the vehicle is the server's
#     (RemoteVehicleManager draws what it says).
#   - A ground mount (the Brown Steed Whistle): the server decides movement
#     speed and has no ground mount model yet, so a whistle refuses honestly,
#     as the tradeskills do, until the server rides it.
#
# The ground mount design (locked 2026-05-24) the port should follow:
#   - Source:    item-based whistles (ItemData.is_mount), right-clicked in
#                the inventory. Whistles are NOT consumed on summon.
#   - Zones:     summon refuses in a no-mount zone; entering one dismounts.
#   - Dismount:  any incoming damage, death, /dismount, or a no-mount zone.
#   - Speed:     the mount's multiplier overrides every other speed source;
#                encumbrance still applies on top.

# Use the mount item at (`location`, `slot`): a vehicle's deed goes to the
# server (which answers with the vehicle or a line saying why not); a ground
# mount refuses.
func summon(item: ItemData, location: String = "", slot: int = -1) -> bool:
	if item == null or not item.is_mount:
		CombatLog.add_line("You can't ride that.", CombatLog.MsgType.INFO)
		return false
	if item.vehicle_kind != "" and slot >= 0:
		Net.broadcast_use_consumable(location, slot)
		return true
	CombatLog.add_line("Mounts are not available online yet.", CombatLog.MsgType.INFO)
	return false
