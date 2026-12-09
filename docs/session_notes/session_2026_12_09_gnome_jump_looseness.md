# Session 2026-12-09: the Gnome's jump loosened

On `feat/gnome-animation` (worktree `F:\Projects\Project_Dawn-anim`), client only, local:
nothing pushed, merged or exported. One commit, `8744781`. The eight notes before this one
are in `session_2026_12_08_gnome_walk_toes_two_gaits.md`.

## The jump's ninth note: looseness

The user on `jump_preview_v9.mp4`: "looking better! We could use a little more looseness in
the movements to make it less rigid."

### What was rigid, measured before anything changed

Per frame of the wind-up, the jump and the landing (`loose_measure.py` in the session's
scratch folder: where each arm's upper arm, forearm and hand point, and the pitch of the
pelvis, the chest and the head):

- **Everything stopped on the frame he left the ground and on the frame he touched it.**
  Every table has a row at share 0 and most had one at share 1, and a row is a stop. The
  left upper arm swung 40 degrees in the wind-up's last frame and 1.4 in the jump's first.
- **The hands were fixed to the forearms**: within 6 degrees of them on every frame of all
  three clips. The gaits have had a forearm and a hand that run behind since the run was
  tuned (`ELBOW_LAG`, `WRIST_LAG`); the jump had neither.
- **The trunk was one piece.** The chest held one angle to the pelvis through the whole
  jump, and the head's pitch moved 2 degrees from the wind-up's crouch to the touch (it
  countered the trunk's lean on the same frame).
- **The landing took everything down on one curve** (the drop, the trunk's lean, the
  chest) and eased it up to a stop on the clip's last frame.

### What was built (`tools/blender/gnome_clips.py`)

1. **Nothing stops at the take-off or the touch.**
   - `interp(points, t, index, thrown)`: with `thrown`, a column leaves its first row at
     speed and slows all the way into the second (a cubic leaving at `THROWN` = 2.4 times
     its mean speed; 3 would slow evenly, 0 is from rest). Used for the jump's arms from
     the take-off, and for the body's drop and the arms in the landing.
   - `SPRING_ARMS` (0.35): in the wind-up's spring the arms have a curve of their own,
     fastest in the middle and already slowing as he leaves the ground. On the body's curve
     they were fastest on the last frame. The left upper arm now goes 20, 39, 29 degrees a
     frame through the spring and 12, 11, 9 after it.
   - The jump's arms, the trunk's lean and its turn end on a row at share 1.15 in place
     of 1, with values set so the pose at the touch is the one it was (the high arm down
     11, swing -42, elbow 30; the low arm 9, -22, 30) and still moving.
2. **What is carried runs behind what carries it.**
   - `following(line, first, s, share)`: the elbow gives by `FOREARM_GIVE` (0.6) of how far
     the upper arm's swing is ahead of where it was `FOREARM_LAG` (1.5) frames ago, never
     straighter than `ELBOW_LEAST` (6), and the hand points where the forearm pointed
     `HAND_LAG` (2) frames ago, up to `HAND_MOST` (28). Both follow as a thing towed does
     (a share of the gap closed each quarter frame), so nothing snaps when the arm's speed
     changes on one frame; my first version, a plain two-frame delay as the gaits use,
     made the forearm go fast, slow, fast after the take-off.
   - `takeoff_line(s)` and `landing_line(s)` put the wind-up and the jump on one clock,
     and the jump's end and the landing on another, so the lag reaches back across a clip's
     start: the hands trail hardest (28 degrees) on the frame he leaves the ground.
   - `JUMP_SPINE`, (share, chest curl, head nod): the back is open and the chin down as he
     leaves the ground (measured: the chest 5 degrees further back than it was and the head
     7 further down), the head comes up after it (3 degrees back of where the stand holds
     it, at frame 7), the chest curls over the knee at share 0.6 (4.5 degrees further
     forward than it was at the top), and he looks down for the landing (4.5 degrees below
     the stand's at frame 18).
   - The landing goes down the body: `LAND_CROUCH` (knees, lowest at frame 4.2), then
     `LAND_FOLD` (the trunk's lean, frame 5), `LAND_CURL` (the chest, frame 5.8, rounding
     further than the crouch alone had it), then `LAND_NOD` (the head, frame 6.4).
     `stand_pose` takes `fold` and `curl` for that; left out they are the crouch, so the
     idle and the wind-up's crouch are what they were.
3. **He settles.** Once he is up the high arm swings behind where it hangs and comes back
   (6 degrees in the table, 5 measured at the upper arm), the low arm 5 in front, the chest
   opens a little past and the head comes up about 2 degrees past level. `LAND_FRAMES` is 16 (14 before): he is standing at frame 14,
   as he was at the end of 14, and the settle has the last two. The following is let go
   over the last `LAND_REST` (4) frames, so the clip still ends in the idle's first pose.

The head's dip on landing is the depth the user asked for on 12-08 (10 degrees below the
stand, measured); it is lowest at frame 7 where it was 5, being last down the body now.
`air_pose` no longer takes the fall's paddle and flutter; `key_fall` adds them. The fall
holds the jump's last pose, so the hands stay bent up in it, as in a wind.

### Verified

- The build: 43 checks, none failed (every clip's legs, feet and arms clear of the body;
  windup into jump, jump into fall, land into idle each to 0.0000 m).
- `tools/probe_race_animator.gd`: all passed (71). The landing's new length reaches the
  game through `gnome_anim.tres`.
- `gnome.blend` unchanged (same SHA-1).
- Looked at: the jump's, the landing's and the wind-up's sheets, and close-ups of the side
  view at the take-off and the touch (the hand 28 degrees behind the forearm reads as a
  limp hand, not a broken one).
- Not done: `check_all.ps1` not rerun; not tried in the running game.

Sent `jump_preview_v10.mp4` and `jump_v10_over_v9.png` (new over old). No answer yet.

### Calls I made, the user's to overrule

- How far each thing goes (the numbers above). "A little" was the word, so the head moves
  about 11 degrees over the jump and the chest about 7.
- The landing is two frames longer (0.53 s).
- The arms hang at their tops for about 0.2 s now (they rise fast out of the spring and
  slow into the top, as the body does), where they eased in and out before.

### Still parked by the user

Whether a standing jump and a running jump need different clips, and clips blending as the
character moves; then the idle's first notes.
