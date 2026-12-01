# Session 2026-12-01: the flight camera at speed, falls, and the terrain sample

## 1. The flight camera at 50 m/s and above

The user, flying on the `fb88546` zip: "The flying is smooth at 25 m/s but gets jittery and
the character model flickers at 50 m/s, 100 m/s, and when i hold ctrl while on 100 m/s." Then:
"go on the flight fix".

**What it was.** The camera's spring arm was hitting the flier's own body. Measured with a
headless probe, level flight 200 m over an empty floor with nothing else in the physics
space, the camera's distance from its pivot read on every rendered frame at 144 frames a
second:

| Arm | 25 m/s | 50 m/s | 100 m/s | 100 m/s + boost |
|---|---|---|---|---|
| The 0.3 m ball (shipped 11-30), camera level | 0% pulled in | 33%, to 0.33 m | 100%, to 0.68 m | 67%, to 2.07 m |
| The same, camera 20 degrees up | 0% | 33% | 67% | 0% |
| The camera's own shape (before 11-30), camera level | 33%, to 0.12 m | 100% | 100% | 67% |
| The ball, the body excluded from the arm | 0% | 0% | 0% | 0% |

So the fault is older than the ball of the town build; the ball moved where it shows (it
cleared 25 m/s and kept 50 and up).

**Why, as I read Godot's physics (the two measured facts above are what the fix rests on; the
reason is not checked in Godot's source):** flight moves the body every rendered frame by
setting its position; the physics space takes a kinematic body's new place only at its next
step; so the capsule the arm's cast meets trails the body by a physics step of travel (0.42 m
at 25 m/s, 0.83 m at 50, 1.67 m at 100). A cast that starts inside a shape ignores it. With a
0.4 m capsule and a 0.3 m ball the cast starts clear of the trailing capsule once the body is
0.7 m ahead of it, about 42 m/s, and then sweeps back into it.

**The fix.** One line in `scripts/player.gd` `_ready`: `spring_arm.add_excluded_object(get_rid())`.
The arm should never have read the body it rides.

**Held by** `tools/probe_flight_camera_arm.gd` (9 checks): eight flights (four speeds, two
pitches) with the camera at full length on every frame, and a wall 1.5 m behind a standing
body still pulling the camera in to 0.95 m. Green at the game's own pacing, at a fixed 60 and
at a fixed 144 frames a second; with the line removed five of the eight flight checks fail.
Also green: `probe_town.gd` (79 checks, the camera swung round every room),
`probe_flight_toggle.gd`, `probe_fly_reconciler.gd`, `probe_plate_edge.gd`, all 22 checks.

**Not shown:** whether any jitter is left at 100 m/s and above once the camera holds. The
reconciler's probe says no; the live link is the test (`gm_flight_checklist.md` section 11).

Client only; the next zip. Files: `scripts/player.gd`, `tools/probe_flight_camera_arm.gd`,
`docs/playtest_notes/gm_flight_checklist.md`, `docs/reference/commands.md`.
