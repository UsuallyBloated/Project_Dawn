class_name VehicleClickBox
extends Area3D

# The box a click on a vehicle lands on (scripts/remote_vehicle.gd builds one
# over the lower part of its hull). A right-click on it asks for a seat
# (autoloads/targeting.gd); a left-click does nothing, since a vehicle is no
# target. It stops nothing and reads nothing: an Area3D on a layer of its own.

# The vehicle this box belongs to.
var vehicle: Node3D = null
