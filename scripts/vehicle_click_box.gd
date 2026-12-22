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
