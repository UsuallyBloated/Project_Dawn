class_name VehicleDefinitions

# The vehicle kinds (docs/design/vehicles.md, slices 1a and 1b), mirrored from the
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
]

# Vehicle ids begin here (the protocol crate's VEHICLE_ID_BASE): the entity
# id ranges are players, mobs (1e9), loot bags (2e9), pets (3e9), vehicles.
const ID_BASE := 4_000_000_000
# The seat whose occupant drives.
const HELM := 0
# Asked for in a `Board`: the server picks the seat (the helm for the owner,
# a passenger seat for anyone else). The protocol crate's ANY_SEAT.
const ANY_SEAT := 255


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


# Where a body in seat `n` of a vehicle at `pos` heading `yaw` is: the
# server's `Pose::seat`.
static func seat_world(k: Dictionary, n: int, pos: Vector3, yaw: float) -> Vector3:
	var local := seat_local(k, n)
	var flat := to_world(pos, yaw, local.x, local.z)
	return Vector3(flat.x, pos.y + local.y, flat.y)
