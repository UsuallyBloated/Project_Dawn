class_name VehicleDefinitions

# The vehicle kinds (docs/design/vehicles.md), mirrored from the
# server's data/vehicles.toml and held to it number for number by
# tools/check_vehicle_lockstep.gd. A vehicle is the server's: these numbers
# let the client draw one, place the bodies aboard it and predict the step
# its driver's Moves will get, and nothing more.
#
# Everything is in the vehicle's own frame: +x to its right, -z ahead, y up
# from the base of its hull (the part that rests on the ground).
#
#   medium          "air" (it flies) or "water" (a boat: it floats)
#   speed           m/s
#   turn_rate       rad/s its heading follows the driver's facing at
#   top             its tallest point over the hull's base, m
#   draft           a boat's alone: how far under the water's surface its
#                   base rides, m (it floats only where the water is this deep)
#   boarding_reach  how near a body must stand to take a seat, m
#   park_secs       how long it waits empty before it goes back into its deed
#   hull            circles [x, z, radius]: the only thing that meets the world
#   seats           [x, y, z] of each seat (where a seated body's feet are);
#                   the first is the helm, whose occupant drives
#   deck            only a kind people walk about on has one (scripts/deck_walk.gd):
#     floor         the deck's height over the hull's base, m
#     capacity      how many may be aboard at once, seated and standing
#     outline       corners [x, z] of the deck, counter-clockwise with x to
#                   the right and z up the page; nobody goes over it
#     gangways      [deck x, deck z, ground x, ground z]: where someone coming
#                   aboard stands, and where someone leaving is put
#     boxes         [x0, z0, x1, z1, base, top] of what stands on the deck
#     posts         [x, z, radius, base, top], the same but round
const ALL := [
	{
		"id": "griffon",
		"name": "Griffon",
		"medium": "air",
		"speed": 16.0,
		"turn_rate": 12.0,
		"top": 3.4,
		"boarding_reach": 4.0,
		"park_secs": 0,
		"hull": [[0.0, 0.0, 0.4]],
		"seats": [[0.0, 1.35, 0.0]],
	},
	{
		"id": "ornithopter",
		"name": "Clockwork Ornithopter",
		"medium": "air",
		"speed": 20.0,
		"turn_rate": 12.0,
		"top": 3.1,
		"boarding_reach": 4.0,
		"park_secs": 0,
		"hull": [[0.0, 0.0, 0.4]],
		"seats": [[0.0, 1.1, 0.0]],
	},
	{
		"id": "gyrocopter",
		"name": "Gnomish Gyrocopter",
		"medium": "air",
		"speed": 18.0,
		"turn_rate": 3.0,
		"top": 2.6,
		"boarding_reach": 4.0,
		"park_secs": 300,
		"hull": [[0.0, -0.6, 0.8], [0.0, 0.6, 0.8]],
		"seats": [[0.0, 0.4, -0.6], [0.0, 0.4, 0.6]],
	},
	{
		"id": "rowboat",
		"name": "Rowboat",
		"medium": "water",
		"speed": 6.0,
		"turn_rate": 2.0,
		"top": 2.4,
		"draft": 0.3,
		"boarding_reach": 4.0,
		"park_secs": 300,
		"hull": [[0.0, -1.8, 1.0], [0.0, -0.6, 1.0], [0.0, 0.6, 1.0], [0.0, 1.8, 1.0]],
		"seats": [[0.0, 0.35, 1.9], [-0.45, 0.35, 0.6], [0.45, 0.35, 0.6], [-0.45, 0.35, -0.6], [0.45, 0.35, -0.6], [0.0, 0.35, -1.9]],
	},
	{
		"id": "airship",
		"name": "Airship",
		"medium": "air",
		"speed": 12.0,
		"turn_rate": 0.6,
		"top": 12.6,
		"boarding_reach": 5.0,
		"park_secs": 300,
		"hull": [[0.0, -7.7, 3.3], [0.0, -5.5, 3.3], [0.0, -3.3, 3.3], [0.0, -1.1, 3.3], [0.0, 1.1, 3.3], [0.0, 3.3, 3.3], [0.0, 5.5, 3.3], [0.0, 7.7, 3.3]],
		"seats": [[0.0, 2.5, 5.9], [-1.8, 2.05, -2.45], [1.8, 2.05, -2.45], [-1.8, 2.05, -3.2], [1.8, 2.05, -3.2], [-0.5, 2.05, -0.84], [0.5, 2.05, -0.84], [-0.6, 2.95, 7.05], [0.6, 2.95, 7.05]],
		"deck": {
			"floor": 1.6,
			"capacity": 12,
			"outline": [[1.9, 7.5], [-1.9, 7.5], [-2.3, 5.5], [-2.3, -3.0], [-1.6, -5.8], [-0.6, -7.5], [0.6, -7.5], [1.6, -5.8], [2.3, -3.0], [2.3, 5.5]],
			"gangways": [[1.8, 3.0, 4.3, 3.0], [-1.8, 3.0, -4.3, 3.0]],
			"boxes": [
				[-2.3, 4.3, 2.3, 7.5, 1.6, 2.5],        # the raised deck at the stern
				[-0.9, 3.7, 0.9, 4.3, 1.6, 2.05],       # the step up to it
				[-0.35, 4.95, 0.35, 5.15, 2.5, 3.7],    # the wheel
				[-1.4, 6.85, 1.4, 7.5, 2.5, 2.95],      # the bench at the stern rail
				[-1.2, -1.4, 1.2, -1.25, 1.6, 4.15],    # the cabin: its forward wall
				[-1.2, -1.25, -1.05, 1.85, 1.6, 4.15],  # its port wall
				[1.05, -1.25, 1.2, 1.85, 1.6, 4.15],    # its starboard wall
				[-1.2, 1.85, -0.6, 2.0, 1.6, 4.15],     # beside its door
				[0.6, 1.85, 1.2, 2.0, 1.6, 4.15],       # beside its door
				[-0.6, 1.85, 0.6, 2.0, 3.75, 4.15],     # over its door
				[-1.35, -1.55, 1.35, 2.15, 4.15, 4.3],  # its roof
				[-1.05, -1.25, 1.05, -0.62, 1.6, 2.05], # the bench in it
				[0.45, 0.2, 1.05, 1.2, 1.6, 2.4],       # the chart table
				[-2.1, -3.7, -1.5, -2.1, 1.6, 2.05],    # the bench at the port rail
				[1.5, -3.7, 2.1, -2.1, 1.6, 2.05],      # the bench at the starboard rail
				[0.1, -5.0, 1.0, -4.1, 1.6, 2.5],       # a crate
				[1.0, -5.0, 1.75, -4.1, 1.6, 3.3],      # two more, one on the other
			],
			"posts": [
				[0.0, -3.0, 0.14, 1.6, 7.2],            # the mast
				[-1.45, -4.4, 0.35, 1.6, 2.6],          # a barrel
				[-1.4, -5.15, 0.3, 1.6, 2.45],          # a keg
			],
		},
	},
]

# Vehicle ids begin here (the protocol crate's VEHICLE_ID_BASE): the entity
# id ranges are players, mobs (1e9), loot bags (2e9), pets (3e9), vehicles.
const ID_BASE := 4_000_000_000
# The seat whose occupant drives.
const HELM := 0
# Asked for in a `Board`: the server picks the seat (the helm for the owner,
# a passenger seat for anyone else; on a deck, the nearest free one). The
# protocol crate's ANY_SEAT.
const ANY_SEAT := 255
# Where a seat's number goes: on the deck, on their feet. In a `Board` it asks
# to be up out of one's seat. The protocol crate's ON_DECK.
const ON_DECK := 254
# How near a seat somebody on a deck must stand to take it, m (the server's
# rule; world/decks.rs).
const SEAT_REACH := 2.0


# The kind with this id; an empty dictionary for one this build does not know
# (a newer server's vehicle).
static func kind(id: String) -> Dictionary:
	for k in ALL:
		if k["id"] == id:
			return k
	return {}


# Whether a kind is a boat: it floats on water and goes nowhere else. One
# this build does not know is taken for a flier.
static func is_boat(k: Dictionary) -> bool:
	return String(k.get("medium", "air")) == "water"


# A kind's display name, or the id itself for one this build does not know.
static func display_name(id: String) -> String:
	var k := kind(id)
	return String(k["name"]) if not k.is_empty() else id


# How many seats a kind has (0 for one this build does not know).
static func seat_count(k: Dictionary) -> int:
	return (k["seats"] as Array).size() if k.has("seats") else 0


# A kind's deck, or an empty dictionary for one nobody walks about on.
static func deck_of(k: Dictionary) -> Dictionary:
	return k.get("deck", {})


static func has_deck(k: Dictionary) -> bool:
	return k.has("deck")


# Where seat `n` is in the vehicle's frame; the vehicle's middle for a seat
# the kind does not have.
static func seat_local(k: Dictionary, n: int) -> Vector3:
	if not k.has("seats") or n < 0 or n >= (k["seats"] as Array).size():
		return Vector3.ZERO
	var s: Array = k["seats"][n]
	return Vector3(s[0], s[1], s[2])


# A point of a vehicle's frame on the world's ground plane, for a vehicle at
# `pos` heading `yaw`: the server's `Pose::to_world`. The frame is a body's:
# -z ahead, turned about the vertical exactly as `rotation.y` turns a node.
static func to_world(pos: Vector3, yaw: float, lx: float, lz: float) -> Vector2:
	var s := sin(yaw)
	var c := cos(yaw)
	return Vector2(pos.x + lx * c + lz * s, pos.z - lx * s + lz * c)


# A point of the world on the vehicle's own plane: `to_world` undone (the
# server's `Pose::to_local`).
static func to_local(pos: Vector3, yaw: float, wx: float, wz: float) -> Vector2:
	var s := sin(yaw)
	var c := cos(yaw)
	var dx := wx - pos.x
	var dz := wz - pos.z
	return Vector2(dx * c - dz * s, dx * s + dz * c)


# Where a place aboard (a point of the vehicle's frame, its height over the
# hull's base) is in the world: the server's `Pose::place`.
static func place_world(place: Vector3, pos: Vector3, yaw: float) -> Vector3:
	var flat := to_world(pos, yaw, place.x, place.z)
	return Vector3(flat.x, pos.y + place.y, flat.y)


# Where a body in seat `n` of a vehicle at `pos` heading `yaw` is: the
# server's `Pose::seat`.
static func seat_world(k: Dictionary, n: int, pos: Vector3, yaw: float) -> Vector3:
	return place_world(seat_local(k, n), pos, yaw)
