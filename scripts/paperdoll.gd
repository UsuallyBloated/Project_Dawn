class_name Paperdoll
extends RefCounted
# How the ten equipment slots are laid out and named wherever worn gear is
# shown: the Character window (your own) and the Inspect window (another
# player's). One home, so the two never disagree on the order or on what a
# slot is called. The slot ids are Equipment.SLOTS' (the wire's), and each is
# also the name of the mark an empty UISlot wears.

# Top to bottom, down the left side and down the right.
const LEFT := ["head", "chest", "hands", "legs", "feet"]
const RIGHT := ["neck", "ring", "weapon", "offhand", "ammo"]
const TITLES := {
	"head": "Head", "neck": "Neck", "chest": "Chest", "hands": "Hands", "ring": "Ring",
	"legs": "Legs", "feet": "Feet", "weapon": "Main hand", "offhand": "Off hand", "ammo": "Ammunition",
}
# The item kinds that are worn (every kind with a slot of its own).
const WORN_TYPES := [
	ItemData.Type.WEAPON, ItemData.Type.OFFHAND, ItemData.Type.HEAD, ItemData.Type.CHEST,
	ItemData.Type.LEGS, ItemData.Type.FEET, ItemData.Type.HANDS, ItemData.Type.RING,
	ItemData.Type.NECK, ItemData.Type.AMMO,
]

# What a slot is called ("Main hand"); its id where it has no title.
static func title(slot: String) -> String:
	return String(TITLES.get(slot, slot))
