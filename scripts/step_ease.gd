class_name StepEase
extends RefCounted

# How a body is drawn, and looked from, on stairs. The feet go up and down a
# flight a tread at a time, twenty and more of them a second at a run, and
# they must: a tread is what the server stands the body on. Drawn that way the
# camera and the model shudder. So the picture follows the feet as if the
# stairs were a ramp: each step moves the feet at once and leaves the picture
# where it was, and the picture comes after at the pace a stair of its slope is
# climbed at the speed the body has, so it arrives as the next step is taken.
#
# player.gd keeps one number, the picture's height over the feet; the feet
# themselves, and everything the game measures, are never touched by it.

# How steep the ramp is: a little steeper than the town's stairs (0.81), so the
# picture never falls behind on a long flight.
const SLOPE := 0.95
# The slowest it follows (metres a second), for a body that stopped on a step.
const SLOWEST := 1.4
# The share of what is left it makes up in a second, for a step higher than a
# stair's (a crate, a bank).
const CATCH_UP := 7.0
# The highest step that is eased. A longer way up or down is a leap or a
# server's word, and is drawn as it is.
const HIGHEST := 0.9


## How far over the feet the picture is after a frame in which the feet rose by
## `rise` (down: less than nothing) on a step, the body going at `speed`.
static func after(lag: float, rise: float, speed: float, delta: float) -> float:
	if absf(rise) <= HIGHEST:
		lag = clampf(lag - rise, -HIGHEST, HIGHEST)
	else:
		lag = 0.0
	var pace := maxf(maxf(speed * SLOPE, SLOWEST), absf(lag) * CATCH_UP)
	return move_toward(lag, 0.0, pace * delta)
