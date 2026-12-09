extends RefCounted
class_name SwimGlide

# The ease a swimmer moves with (docs/design/water_and_swimming.md, "As built:
# the glide"; the user's note of 2026-12-02 on how water should feel: "like
# navigating in space"). A body in the water gathers way and drifts to a stop
# instead of starting and stopping dead: its velocity closes on the one the
# keys ask for exponentially, in all three dimensions, so a turn swings wide
# and letting go of the keys leaves it gliding.
#
# The math is the GM flight's (scripts/fly_glide.gd), at slower rates, and the
# server stays exact the same way: it carries a swimmer along each Move's
# direction for one tick at the swimmer's speed (a direction shorter than 1 is
# proportionally slower; it takes none longer than 1), so each Move carries
# where the ease will take the body over the next tick (`plan`). The direction
# sent is a mean of velocities no faster than the swim speed, so it is never
# longer than 1 and asks the server for nothing a plain swimmer could not.
# Pure (no nodes) so tools/probe_swimming.gd can replay it.

# How fast the velocity closes on a moving target, per second (95% in 0.5 s).
const ACCEL_RATE := 6.0
# How fast it closes on rest when no key is held (95% in 0.86 s). A stop
# drifts speed / STOP_RATE metres: 1.0 m at the fastest a swimmer goes
# unbuffed (70% of a 5 m/s run), 0.5 m with no Swimming skill.
const STOP_RATE := 3.5


# Swim `dt` seconds from velocity `vel` toward `target`: [displacement, the
# velocity at the end].
static func advance(vel: Vector3, target: Vector3, dt: float) -> Array:
	return FlyGlide.advance(vel, target, dt, ACCEL_RATE, STOP_RATE)


# The direction to send so the server's tick carries the body where the ease
# will over the next `tick` seconds; never longer than 1.
static func plan(vel: Vector3, target: Vector3, speed: float, tick: float) -> Vector3:
	return FlyGlide.plan(vel, target, speed, tick, 1.0, ACCEL_RATE, STOP_RATE)


# The swim speed fell to `speed` (a snare, a heavier pack, a buff run out), or
# the body came into the water at a run: the velocity it keeps. More than the
# swim speed is more than any Move can carry, so it is cut to that.
static func carry_over(vel: Vector3, speed: float) -> Vector3:
	return FlyGlide.carry_over(vel, speed, 1.0)
