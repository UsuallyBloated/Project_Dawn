extends Node

# Mounts. Two kinds of mount item:
#
#   - A flying mount (player flight, docs/design/player_flight.md): an item
#     with a `mount_kind` ("ornithopter", "griffon"), right-clicked in the
#     inventory. It is used, not eaten: the server decides whether the rider
#     may take to the air (never in a fight, while falling or held) and tells
#     the body (`player_mount`). Used again in the air, it asks to land.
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

# Use the mount item at (`location`, `slot`): a flying mount goes to the
# server (which answers with the mount or a line saying why not); a ground
# mount refuses.
func summon(item: ItemData, location: String = "", slot: int = -1) -> bool:
	if item == null or not item.is_mount:
		CombatLog.add_line("You can't ride that.", CombatLog.MsgType.INFO)
		return false
	if item.mount_kind != "" and slot >= 0:
		Net.broadcast_use_consumable(location, slot)
		return true
	CombatLog.add_line("Mounts are not available online yet.", CombatLog.MsgType.INFO)
	return false
