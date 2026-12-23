class_name VehicleClickBox
extends Area3D

# A box a click on a vehicle lands on (scripts/remote_vehicle.gd builds one
# over the lower part of its hull, and for a kind with a deck one at each seat
# and each gangway). A right-click on it is RemoteVehicleManager.interact's; a
# left-click goes through it, since a vehicle is no target and whoever is on it
# or behind it is. It stops nothing and reads nothing: an Area3D on a layer of
# its own.

# The vehicle this box belongs to.
var vehicle: Node3D = null
# The seat it stands for; any seat, for the hull's.
var seat := VehicleDefinitions.ANY_SEAT
# Whether it stands for a gangway: from the deck, the way ashore.
var ashore := false
# The ground it is over, in the vehicle's frame (x and z).
var footprint := PackedVector2Array()


# Whether something at this place of the world lies under the box, or under the
# hull it is on: what a click on it from the ground may be meant for.
func is_over(at: Vector3) -> bool:
	var here: Vector3 = vehicle.to_local(at)
	var spot := Vector2(here.x, here.z)
	return Geometry2D.is_point_in_polygon(spot, footprint) \
			or Geometry2D.is_point_in_polygon(spot, vehicle.hull_footprint)
