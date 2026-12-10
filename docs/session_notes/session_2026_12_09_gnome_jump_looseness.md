# Session 2026-12-09: the Gnome's jump loosened, nothing in it freezes, and its arms settle on landing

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

## The jump's tenth note: a bounce on landing, and nothing freezes

The user's answer on v10: "hands and arms need a little more bounce when landing. now they
just freeze in place. Lets avoid any piece freezing in one place for longer than 2 frames".
Two things: a bounce, and a standing rule. Branch commit `b9cd5a8`, client only, local.

### What was frozen, measured on v10

- On the screen the landing's arms were not still, but against the chest they nearly were:
  the right upper arm moved 2.3 mm a frame or less for six frames once it was down, the left
  for three. They rode the body, which is what read as frozen.
- In the air the trailing (left) thigh held one angle to the hips from frame 4 of the jump
  to the touch, while the shin folded and unfolded under it. The right upper arm held for
  three to four frames at its top.
- The cause in the tables: a row stops every column it has a value in, so a limb whose
  columns shared their rows stopped whole at each one.

### What "still" means (my definition, the user's to change)

A piece is still over a frame when neither of its ends moves 3 mm. The pieces: head, chest,
hips, and on each side the upper arm, forearm, hand, thigh, shin and foot. A limb's piece is
measured twice and the lesser counts: on the screen, and against the chest (arms) or the
hips (legs), so an arm that rides the chest rigidly counts as held. The head, chest and hips
are measured on the screen with the game's own rise and fall added in the air. A foot on the
ground is left out. No piece may be still for more than two frames in a row.

### What was built

- **The landing's bounce** (`LAND_ARM_HIGH`, `LAND_ARM_LOW`): each arm drops past where it
  hangs with the elbow opening, comes back up in front as he rises with the elbow folding,
  drops behind again less far, and comes to rest as he does. The right arm is about a frame
  and a half ahead of the left all the way. Measured (upper arm, degrees below level): the
  left 64 at the touch, 115 at frame 5, 88 at frame 10, 108 at frame 14, 103 at rest; the
  right 82, 110 at frame 4, 90 at frame 8, 107 at frame 13, 103. The hands flick the other
  way at each turn (`following`): against the forearm the left goes -15, +20, -14 degrees
  and the right -8, +22, -17 before they settle.
- **The body arrives on the last frame.** The knees, the lean, the chest and the head all
  reach the stand at frame 16; the knees had been up at frame 14 and stood there for two.
- **In the air the columns of one limb turn round on different frames** (a `None` in a row
  lets a column pass through): the high arm straightens as it reaches up and is folding and
  moving out as its swing tops; the low arm's elbow flares out as it lifts and its forearm
  is folded before its swing tops.
- **The trailing leg** trails back first (the thigh about 5 degrees behind straight down at
  frame 8), is drawn up under him after the top (about 20 ahead at frame 15) and reaches
  down and back (nearly straight down at the touch). At the touch its foot is 4.8 cm behind
  and 3.2 cm above where it will stand; the leading foot is 3.5 cm ahead and 1.6 cm up. Its
  thigh now moves against the hips on every frame but one (0.8 mm at its turn). A first try
  brought the foot forward on the way down and the thigh held again: a foot coming forward
  as its leg straightens leaves the thigh where it is.
- **The fall** pedals the feet and circles the arms, one side against the other (1.5 cm and
  5 degree circles, twice a loop), where it paddled back and forth and stopped at each end.
  The fall is not in the preview video.
- **The build check** (`check_alive` in `build_gnome_anims.py`): the wind-up, the jump and
  the landing are measured as one line, as a standing jump plays them, and the fall as a
  loop; any piece still for more than two frames fails the build and names the piece, the
  frames and the movement. `jump_height` moved into `gnome_clips.py` so the preview and the
  check use one arc.

### Verified

- The build: 45 checks, none failed; both "no piece still for more than 2 frames" lines
  read "none".
- Two planted holds each fail it and export nothing: a four-frame freeze in the landing
  (every piece named), and a fall with no pedal or circle. A third plant, holding only the
  right arm's own offsets for five frames, did not fail, and should not: the crouch's own
  arm moves under the offsets, so the arm was not still.
- `tools/probe_race_animator.gd`: all passed (71).
- `gnome.blend` unchanged (same SHA-1).
- Looked at: the jump's and the landing's sheets.
- Not done: `check_all.ps1` not rerun; not tried in the running game.

Sent `jump_preview_v11.mp4` and `land_v11_over_v10.png` (new over old). Answered by the
eleventh note, below.

### Calls I made, the user's to overrule

- The definition of still (3 mm, on the screen and against the trunk).
- How big the bounce is: the upper arm swings back up about 25 degrees and down again about
  20. "A little more" was the word; this may be more than a little.
- He takes two frames longer to stand (the body arrives at frame 16, not 14).
- The trailing foot lands about 5 cm behind the leading one, so the preview's cut from the
  jump to the landing moves that foot 5 cm in a frame (the game blends over 0.08 s).
- The arms' tops moved a little from the staggering (the high arm's elbow 22 where it was
  24; the low arm's 48 where it was 52, and its elbow flares out as it lifts).
- The stand after the landing is the idle, which is nearly still by nature; the rule is not
  applied to it.

## The jump's eleventh note: no swing back up in the arms

The user's answer on v11: "lets remove the upward bounce in the arms. that is making it
look pretty goofy". Branch commit `9257cd6`, client only, local.

### What was goofy, measured on v11

After the drop each arm came back up in front of him as he rose and dropped again. From the
side, in degrees below level (90 is straight down; the stand has the upper arm at 103 and
the forearm at 54): the left upper arm went 115 at frame 5, 88 at frame 10, 108 at frame 14;
its forearm went 59, then 11 (about level, out in front, at frame 9), then 61. The right did
the same a frame and a half earlier (forearm 8 at frame 8). The forearms at level were the
goofy part.

### What was built

- **One drop and one settle** (`LAND_ARM_HIGH`, `LAND_ARM_LOW`): each arm drops with the
  impact, swings past where it hangs with the elbow opening, comes back to its hang and
  settles there. After the drop no row takes a column away from 0 again.
  - The right arm, lower at the touch (82), is down first and swings less far: 110 at frame
    4, back at its hang by frame 7, its forearm at 66.
  - The left, up in front at the touch (64, forearm level), swings further and later: 116 at
    frame 6, back by frame 10, its forearm at 72. It is held about 10 degrees wider from
    the body through the impact and comes in as he rises.
  - Neither comes forward of its rest by more than 2 degrees on the way back (left 101.8,
    right 100.9, against 103.1; the forearms 53.3 and 53.2 against 54).
  - The hands: bent back as the arms drop (left 17 degrees, right 11), flopping down as they
    stop, one way only.
- **The landing's elbows are given whole**, from the stand's bend. The crouch pose folds the
  elbows 25 degrees per unit of crouch, forearms out in front, and the old tables fought it
  with offsets; now `land_pose` takes that fold out (`CROUCH_ELBOW`, a named constant where
  `stand_pose` had a bare 25) and the elbow column is the deviation from the stand.
- Why the arm table's swing column reads as "away from the hang": the crouch's own arm
  swings forward 18 degrees per unit of crouch, which about cancels the trunk's lean, so a
  swing offset of 0 is an arm hanging plumb all through the landing.

### The two-frame rule, and a thing learned about it

It still holds: 45 build checks, both "no piece still" lines read none. Getting there took
three builds, and the cause is worth keeping: **a slow return of the arm toward its hang
while he stands up cancels the trunk's own un-leaning**, so against the chest the arm does
not move (the first long settle failed: left upper arm 2.7, 1.6, 0.5 mm a frame over the
last three frames). The cure was to finish most of the return before he is halfway up and
leave only a small drift for the end, so that through the rise the arm hangs while the
trunk turns under it.

### Verified

- The build: 45 checks, none failed.
- `tools/probe_race_animator.gd`: all passed (71).
- `gnome.blend` unchanged (same SHA-1).
- Looked at: the landing's sheet (no frame has a forearm raised in front after the touch;
  from the front the left arm is visibly wider than the right through the impact).
- Not done: `check_all.ps1` not rerun; not tried in the running game.

Sent `jump_preview_v12.mp4` and `land_v12_over_v11.png` (new over old). The user: "I like
this."

### Calls I made, the user's to overrule

- I kept the swing past the hang (down and back, 13 degrees on the left, 7 on the right) and
  removed only the swing back up in front. If "bounce" should go altogether, the arms would
  drop to their hang and stop there.
- The two arms end the landing nearly alike (both are settling into the same stand from
  frame 11 on). They differ through the impact: their furthest points are two frames and 7
  degrees apart (at frame 6 the arms are 11 degrees apart), and the left is held wider.
- The air, the fall and the rest of the landing are as they were in v11.

## Walk, run and jump together, filmed in the engine

The user, after v12: "I like this. Now I would like to see the run, walk, and jump together.
can you show me an MP4 of that?" Branch commit `d981378`, client only, local.

The Blender previews show one clip at a time and cut between them. The game blends from one
clip to the next, so the honest picture of the clips together is the engine's own, and until
now nothing in this work had been looked at in the engine at all.

- **`tools/film_race_model.gd`** (a windowed Godot run): a bare body is driven through one
  take, standing, walking at 1 m/s, running at 5, a jump on the run, slowing to a walk and
  a stop, and a standing jump. The model's own `RaceAnimator` chooses and blends the clips
  from how the body moves, and the jumps are told to it as `scripts/player.gd` tells them
  (`wind_up`, wait, `jumped`, `landed`). It writes numbered 1280 x 720 pictures: the side
  view on the left, the game camera's view on the right, with what the body is doing and
  which clip is playing (and how fast) written on them. It needs `--fixed-fps` equal to its
  ticks and refuses to run otherwise, since the time a picture takes to save would count as
  game time. A second folder filmed at 120 ticks plays at half speed.
- **`tools/blender/frames_to_mp4.py`** joins folders of pictures into one MP4.
- Sent `gnome_walk_run_jump_v1.mp4` (`F:\Projects\gnome_animation_test\`): the take at
  full speed (14 s, 60 frames a second), then at half speed.

What the film shows that the previews could not: the walk played at 0.95 of its own rate at
1 m/s and the run at 2.0 times its own at 5 m/s; the hand-over from walk to run and back
(0.15 s blends, the step carried over); a jump on the run, which has no wind-up, blends into
the standing jump's clip in 0.06 s and lands straight back into the run; and a standing jump
with its wind-up and landing. The model is white in it because the game's model has no
texture yet.

A trap met: the project stretches its 2D to the window and fonts everywhere are drawn at
that scale, so with a small window the captions inside the sub-viewports came out blurred
(a quarter of their resolution) until the window's content scale was turned off.

Not done: `check_all.ps1` not rerun.

## The running jump: a leap out of the run's stride

The user, on the film: "lets build a running jump clip. Also, please share the links to the
files here so i can click on them." (The links: every file is now given in chat as a
clickable link as well as sent.) This also answers the question they had parked, whether a
standing jump and a running jump need different clips.

Until now a jump on the move played the standing jump over the run: both feet under him and
both arms up in front, blended out of a stride in 0.06 s and back into one.

### The shape (mine, on the user's one line)

A leap: up off one foot with the other knee leading, down on the leading foot with the run
already under him. It is built from the run itself, so that it joins the run exactly:

- The clip is the run's own flight (one foot leaving, the other landing) drawn out over the
  game's jump: 21 frames, 0.7 s, where the run's flight takes about 0.18 s at 5 m/s.
- It begins in the run's pose at frame 21 of 32 (the right foot's last frame on the ground,
  up on its toes, the left knee coming through) and ends in the run's pose at frame 0 (the
  left heel landing in front), which is where the game takes the run up after a landing.
  The build compares both ends with the run: joints differ by 0.0000 m.
- Between them the run's phase goes on (`leap_phase`): at 2.5 times its mean rate as he
  leaves and as he lands (the pace the run has at about 3.3 m/s) and a quarter of it in the
  middle. So no limb stops on the frame he leaves the ground or the frame he touches it,
  which was the ninth note's complaint about the standing jump.
- On top go the leap's own tables (`LEAP_*`), each 0 at both ends: what a leap does that a
  stride does not.
- `run_jump_l` is that clip (the left leg leads and lands); `run_jump_r` is its mirror, half
  a stride on. The game plays whichever leaves from nearer where the stride is.

### Measured

The drawn-out stride alone is a held split: with the leap's tables zeroed, the leading thigh
is still for 13 frames in a row, both shins for 10, both upper arms for 9. As built:

- The leading leg: the run kicks it out straight as soon as the other foot leaves and holds
  it. In the leap the knee stays bent (82 to 93 degrees through frame 12) with the foot
  under it, the folded leg lifting (thigh 70 to 85 degrees ahead of straight down at frame
  12), then it unfolds late into the run's reach (knee 48 at frame 17, 29 at frame 20) and
  lands as the run lands (knee 45).
- The trailing leg: long behind through frame 6 (knee about 20, the thigh to 43 degrees
  behind straight down, the leg at 0.97 of its length), then the heel is drawn up (knee 80
  by frame 16) as the thigh comes forward to where the run has it.
- The arms, not a mirror: the arm opposite the leading knee reaches forward and up (upper
  arm 42 degrees ahead of straight down at frame 9, forearm 16 above level), the other goes
  back and out (51 degrees behind at frame 14).
- The trunk comes 7 degrees upright at the top and is 3 degrees further forward than the run
  as he comes down; the chest opens, the head comes up and then looks down for the landing.
- Straightest leg 0.984 of its length (the limit is 0.985). No piece still for more than
  two frames in either clip.

Three passes of numbers to get there. Each fault was measured, not seen: the trailing leg
stretched past its length (a lower ankle lengthens a leg that is already long from the push;
the ankle goes back instead); the leading shin swung out and back before tucking (its
forward column now leaves the first row at speed, to match the run's own kick); the leading
thigh read as held for five frames because the trunk's lean turned round with it and the
two cancelled on the screen (the lean now turns later).

### What was built (`16933ad` on `feat/gnome-animation`, client only, local)

- `tools/blender/gnome_clips.py`: `gait_pose` (a gait's pose in `key_pose`'s numbers, so a
  one-shot can begin and end in a stride and add to it between; `key_gait` is untouched, so
  the walk and the run are byte for byte what they were), `mirror_pose`, `leap_phase`,
  `leap_line`, `key_run_jump`, the `LEAP_` tables, and two rows in `CLIPS` with `of_gait`,
  `leaves_at` and `lands_at`. `key_pose` reads an optional `arm_turn`.
- `tools/blender/build_gnome_anims.py`: each running jump is held to begin and end in the
  run's pose, to leave from the ground and end with a foot on it, and to the two-frame rule;
  the notes file says which gait a jump belongs to and where in its stride it leaves and
  lands. 63 checks (45).
- `scripts/race_animator.gd`: `jumped()` out of a gait with jumps of its own plays the one
  that leaves from nearest the stride (`_gait_jump`); on landing the gait takes up where
  the leap set the stride down; a leap still in the air past its end waits 0.1 s on its
  last pose, the foot reaching, before the fall (`LEAP_HOLD`). Backing up, the walk and
  standing keep the standing jump. Nothing else changed: the player scripts call the same
  three functions, so other players see the leap as the jumper does.
- `tools/probe_race_animator.gd`: 95 checks (71). `tools/film_race_model.gd`:
  `--take run_jump`, and the camera behind now rides the jump as the game's does (the
  jumper's head left the top of that view before).

### Verified

- The build: 63 checks pass; the model is byte-identical from run to run
  (`gnome.glb`, 652,920 bytes; 564,708 before the two clips).
- `gnome.blend` unchanged (SHA-1 `2fa1f553...`).
- The probe: 95 checks, all passed.
- In the engine (`gnome_run_jump_v1.mp4`, `F:\Projects\gnome_animation_test\`): the run, a
  jump as each foot pushes off, and a jump from mid-stride, a quarter of a stride from both;
  full speed, then half. Looked at frame by frame: the two timed jumps leave and land with
  no visible seam; the mid-stride one scissors the legs over the 0.06 s blend and reads as a
  quick step, not a snap.
- Not rerun: `check_all.ps1`. Not refilmed: the whole walk, run and jump take (its jump on
  the run is the leap now).

The user on `gnome_run_jump_v1.mp4`: "looking pretty cool!" No notes.

### Calls I made, the user's to overrule

- A leap off one foot, not a two-footed jump taken at a run.
- It leaves at once, from wherever the stride is. The other way is to wait for a foot to
  push off: up to 0.13 s at 5 m/s, a delay on the jump key.
- The landing goes straight into the run with no extra give: the run's ordinary dip takes a
  jump 1.2 m high. A heavier first stride would be one more clip.
- Backing up and the walk keep the standing jump. A strafe plays the leap, as it plays the
  forward run.
- One clip for every speed from 2 m/s up.
- The numbers: how high the knee, how far back the trailing leg, how far the arms reach,
  how upright he gets.

### Found, not changed

The standing jump hands over to the fall 0.15 s before its own end (`_near_end`), so on flat
ground its last four frames are blended into the fall's first pose, which is the jump's last:
the landing reach arrives a little early. It has been so since the fall was built and is in
the films the user has seen. The running jump is played to its last frame instead.

## The idle's first note: no hula hoop

The user, on `idle_preview_v1.mp4` (sent 12-02, no notes until now): "In the Idle animation
the way his hips move back and forth look like he is hoola-hooping really slowly".

Measured on v1, over the 3.2 s loop: the pelvis swung 26 mm from side to side and tilted 5.4
degrees, one hip then the other riding 6 mm higher; it rose and fell 6 mm with the breath, a
quarter of a loop behind the swing; the chest moved 7 mm sideways and the head 8 mm the other
way. So the hips went round an ellipse once a loop under a head that stayed put. The cause
was one line: the weight drifted to the other foot and back on a sine.

Built (`623320a` on `feat/gnome-animation`): the weight stays where the loop's first frame has it
(`IDLE_WEIGHT`, a little over the left foot: pelvis 10 mm to that side, tilted 2.2 degrees,
that hip 5 mm higher) and the hips do not swing. Measured after: pelvis sideways 0.0 mm,
tilt 0.0 degrees; the rise and fall with the breath is the 6 mm it was; the chest still opens
1.6 degrees each way, the head still wanders, the arms still stir. The wind-up begins in the
first frame's pose and the landing ends in it, so the jump's clips are as they were.

Verified: the build's 63 checks and the probe's 95 pass; `gnome.blend` unchanged. Sent
`idle_preview_v2.mp4`.

Calls I made, the user's to overrule: the swing is gone entirely, not made smaller (a small
one still goes round); he stands with his weight a little to the left for good; a shift of
weight should come back as something he does once in a while (a fidget, item 8 of the list),
not as part of the loop. He may now read as too still below the chest: that is the question
for the next look.

## The idle's second note: an occasional light shift of weight

The user, on `idle_preview_v2.mp4`: "Can we have an occasional light weight shift from one
foot to the other?"

### The shape

The first note's lesson stands: a sway that is part of the loop goes round. So the shift is
not in the loop. There are two stands and a way between them:

- `idle` (the weight over the left foot, as before) and `idle_r`, its mirror.
- `idle_shift_r`: one loop of the stand, the same breath, in which the weight goes over from
  the left foot to the right; `idle_shift_l`, its mirror, brings it back.
- The game (`scripts/race_animator.gd`) plays a stand for 3 to 6 loops (`STAND_LOOPS_MIN`,
  `STAND_LOOPS_MAX`: 10 to 19 seconds at the 3.2 s loop), picked afresh each time, then the
  shift as the loop comes round, then the other stand, and so on while he stands.

A shift is as long as the loop and is the loop exactly for its first 26 frames, and the other
stand exactly from frame 63, so each clip takes over from the last with no blend at all. The
build holds that (16 frames at each end, compared joint by joint).

The shift itself, measured: the hips go over 21.0 mm between frames 26 and 56 (a second, on
the out-breath), the pelvis tilting from 2.2 degrees one way to 2.2 the other; the trunk's
lean follows 4 frames behind and the head 7 (the head goes 1.4 mm the wrong way first, then
across); he sinks 2 mm as the weight passes between the feet; the arms are left 1.5 degrees
behind and catch up. It goes once and stops.

### What was built (`7b8fca8` on `feat/gnome-animation`, client only, local)

- `tools/blender/gnome_clips.py`: `mirror_pose` moved up beside the stand; `key_idle_r`,
  `shift_pose`, `key_idle_shift`; the `IDLE_SHIFT_` numbers; three rows in `CLIPS`
  (`idle_r`; `idle_shift_r` and `idle_shift_l` with `from_idle` and `to_idle`).
- `tools/blender/build_gnome_anims.py`: the stand's checks run by name for both stands; a
  shift is held to the ground and arm checks (`kind: "stand"`) and to `check_shift` (it
  begins as the stand it leaves and ends as the stand it goes to, `SHIFT_EDGE` 16 frames at
  each end); the notes file carries `from_idle` and `to_idle`.
- `scripts/race_animator.gd`: `_stand_afresh` (standing, from anything else: always `idle`,
  the stand the landing ends in and the wind-up begins from), `_tend_stand` (counts the
  loop coming round, hands to the shift at the same moment of the loop with no blend, hands
  to the other stand when the shift ends), `shift_weight_soon()` for probes.
- `tools/blender/preview_gnome_anims.py`: a shift's video is the stand as the game plays it
  (a loop, the shift, a loop on the other foot, the shift back, a loop).
- `tools/probe_race_animator.gd`: 118 checks (95).
- The model: 12 clips; `gnome.glb` is 958,648 bytes (637,676), three more 3.2 s clips.

### Verified

- The build's checks pass, the two shifts' seams at 0.0000 m; `gnome.blend` unchanged
  (SHA-1 as before).
- The probe passes, and each of five faults planted in the animator, one at a time, fails
  it: the shift ending back in the stand it left (a 21 mm jump of the pelvis in one tick);
  the weight going over the first time the loop comes round; the stand never tended; the
  shift started with a blend from its own beginning (10.8 mm in a tick); a fresh stand
  keeping the foot he was on.
- Through the whole sequence in the engine the pelvis moves 0.13 mm in the worst tick
  across the hand-overs.
- Looked at: the sheet and `idle_preview_v3.mp4` (five loops, 16 s: left, over, right,
  back, left).

### Calls I made, the user's to overrule

- How often: every 3 to 6 loops (10 to 19 s). How light: 21 mm across in a second.
- After moving or jumping he always starts with the weight on the left foot (the landing
  ends there and the wind-up begins there). A standing jump from the right-footed stand
  crosses to the wind-up's pose inside its 0.06 s blend, hidden in the crouch.
- When he shifts is each client's own dice: two players do not see a standing Gnome shift
  on the same second. It is a fidget, not a state; nothing is sent.

### Flagged

- A dead Gnome, who already lies down and keeps breathing, now shifts his weight too (the
  death clip is what is missing).
- The model grew by half (three 96-frame clips, sampled every frame by the exporter).

## The idle's third note: he looks round, the torso softly following

The user, on `idle_preview_v3.mp4`: "pretty fucking cool. nice work. please have the the
head look around and the torso to softly follow". (So the weight shift stands as built.)

### The shape

A look is made the way the shift is: one loop of a stand, the same breath, in which he looks
round and comes back; the stand exactly at both ends (6 frames); played by the game between
loops. Not part of the loop (a look every 3.2 s would be a metronome) and not code turning
bones in the game (the clip script stays the one source, and the build checks a look like
any clip).

Measured on the rig first: the head, the chest and the hips are each turned from straight
ahead (the head does not ride the chest's twist; the neck's two bones share each), and more
than 0 is to his left for all three.

- **Two looks from each stand, not one mirrored.** The long look (`LOOK_LONG`): the head goes
  40 degrees to his left between frames 8 and 22 (half a second), chin 2.5 degrees up, on to
  46 by frame 40, holds, and is back by frame 75 after passing 1.5 degrees the other way.
  The double take (`LOOK_TWICE`): a quick glance 27 degrees to his right by frame 15, chin 3
  degrees down, then on to 47 by frame 36 with the chin at 6, and back by frame 75. Each has
  a small tilt of the head. The right-footed stand's two are these mirrored, so across both
  feet he has each look to each side.
- **The torso follows softly** (`trailing`): the chest takes 30% of the head's turn in the
  long look (14 degrees) and 24% in the double take (11), starting 4 frames after the head
  with each of the head's moves spread over 8 frames more, so it is still arriving when the
  head has stopped and still going home when the head is back. The hips take 7% (3 degrees),
  5 frames late. The arms hang back from the shoulders by 0.8 of how far the chest has moved
  in the last 3 frames.
- **In game** (`scripts/race_animator.gd`): a look after 1 to 3 plain loops since the last
  (`LOOK_LOOPS_MIN`, `LOOK_LOOPS_MAX`: one starts every 6 to 13 seconds), one of the
  stand's two at random, the same one drawn again only if it comes up twice; a shift of
  weight due on the same loop goes first; a look counts as a loop toward the next shift, so
  the shift keeps its 10 to 19 seconds.

### What was built (`81fa883` on `feat/gnome-animation`, client only, local)

- `tools/blender/gnome_clips.py`: `LOOK_LONG`, `LOOK_TWICE` and the `LOOK_` numbers;
  `trailing`, `look_pose`, `key_idle_look`; an optional head `tilt` in `key_pose` and
  `mirror_pose`; four rows in `CLIPS` (`idle_look_long`, `idle_look_twice`,
  `idle_r_look_long`, `idle_r_look_twice`); each stand one-shot now carries its `edge`.
- `tools/blender/build_gnome_anims.py`: `check_shift` reads the clip's own `edge`.
- `scripts/race_animator.gd`: `_looks` beside `_shifts`; `_fidget` (the look or shift in
  play) and the stand it ends in; `_next_look`; `look_after(loops)` for probes.
- `tools/blender/preview_gnome_anims.py`: a look's video is its stand as the game plays it
  (a loop, a look, a loop, the other look, a loop); a shift's is both stands that way.
- `tools/probe_race_animator.gd`: 143 checks (118).
- The model: 16 clips; `gnome.glb` is 1,380,884 bytes (958,648).

### Verified

- The build's checks pass; each look's seams with its stand at 0.0000 m (the first cut left
  0.2 mm at frame 90 from the arms' lag; the heads now come home by frame 75 and the arms
  lag 3 frames, not 5). `gnome.blend` unchanged.
- The probe passes: in the middle of a look the head is turned 42 degrees and the chest 11.
  Five faults planted in the look logic, one at a time, each fail it: a look ending in the
  other stand; no look ever; a look from the first stand whatever foot he is on; a look
  going before a shift due on the same loop; a look every loop whatever its count.
- Looked at: front, quarter and back strips of both looks, the sheet, and
  `idle_preview_v4.mp4` (16 s: a loop, the long look, a loop, the double take, a loop).

### Calls I made, the user's to overrule

- Two looks a stand, of different character; how far (46 and 47 degrees), how fast, how
  long held; the chest's share and softness; how often.
- He looks at nothing in particular: not at his target, not at who spoke.
- When he looks is each client's own dice, as with the shift.

### Flagged

- The model is 1.38 MB, up from 0.64 MB before the stand's seven new clips (the exporter
  samples every frame of every joint; each 3.2 s clip is about 105 KB).
- A dead Gnome now looks round too (the death clip is what is missing).
- Not filmed in the engine: the hand-overs are exact and the probe holds them, so the
  Blender preview is the game's picture.

### The user's answer

On `idle_preview_v4.mp4`: "Looking pretty fucking cool". No notes; the looks stand as built.

## Strafing: the run to each side and on the diagonals

The user, offered strafing next (item (5) of the animation list): "Strafing sounds good!
go ahead." Until now a body moving sideways played the forward run, so the feet slid.

What I told them before building: the strafe is built from the run they approved. The legs
run exactly as they do now but pointed along the way he travels, the chest and head turn
back toward where he faces, and the two diagonals are made the same way so W+A stops
sliding too.

### The clips (branch `fa6220a`)

- `run_left`, `run_right` (the legs 90 degrees round), `run_fwd_left`, `run_fwd_right`
  (45): `key_gait(RUN, turned)` in `tools/blender/gnome_clips.py`. A clip of kind `turned`
  names its gait (`turned_of`) and how far round, in degrees to his left.
- The pelvis and legs are the run's own, carried round about the trunk's pivot. Measured
  on the way: the rig's hips control turns the pelvis about a point of its own, a few
  centimetres off the trunk's (and a little different at each angle), so the build measures
  it per angle (`pelvis_pivot`) and takes the slip out. The legs come out within 0.4 mm of
  the run's at 90 degrees and 0.2 mm at 45; the build holds them to a millimetre.
- The trunk comes back toward where he faces: at 90 degrees the pelvis is 90 round, the
  chest 46, the neck 46 and 29, the head 12; on a diagonal 45, 23 and 6. `TURNED_CHEST`
  0.5, `TURNED_HEAD` 0.13. The trunk control is turned to the chest's way and the hips
  take the rest, so the spine does not kink.
- The 16 clips that existed are byte for byte what they were (compared in the exported
  file). The model is 1.60 MB with its 20 clips (1.38 before).

### The game (`scripts/race_animator.gd`)

- The way the body moves is read in the body's own frame (a second settled velocity,
  `_drift`: x to its left, y ahead), in degrees to the left of where it faces.
- A gait's notes row lists its clips run to a side; the one whose legs run nearest the
  body's way is played, backward for a body going the opposite way:

| keys | clip | played |
|---|---|---|
| W | `run` | forward |
| W+A, W+D | `run_fwd_left`, `run_fwd_right` | forward |
| A, D | `run_left`, `run_right` | forward |
| S+A | `run_fwd_right` | backward |
| S+D | `run_fwd_left` | backward |
| S | `run` | backward |

- Forward play wins a tie (`BACKWARD_SHY`, 2 degrees), the clip in play is kept until
  another is nearer by `WAY_SLACK` (15 degrees), and one way blends into the next in
  `WAY_BLEND` (0.2 s) with the stride carried on.
- The walk has no side clips: under 2 m/s a sideways body plays the walk forward, as before.
- A jump while running to a side plays the standing jump, as backing up does.
- Nothing is sent. Another player's body is read the same way, from how it moves against
  how it faces, so they see it too (not looked at on two seats).

### Found on the way

- The probe's first run read straight left as "the run to the right, backward": the two
  are exactly as near, and rounding decided. Hence `BACKWARD_SHY`.
- Read against the world, the settled movement of a body turning as it runs trails the
  turn (29 degrees at one turn a second, just under the 30 that swaps clips; 45 at two),
  so a flick of the mouse would have swung the legs out. Hence the body's own frame.
- A to D at once (and W to S, since backing up was built): the settled speed passes
  through zero, so for about a tenth of a second the walk plays (and the stand, for a
  tick). In the film it reads as a check and a push off the other way, and the hips come
  round by the front.

### Verified

- The build's checks pass, the new one included (`check_turned`: the legs are the gait's
  own carried round, the head turned less than the chest and the chest less than the
  pelvis, the arms clear, the loop closed). `gnome.blend` unchanged.
- The probe passes: 197 checks (143 before). New: each of the eight ways plays the right
  clip, forward or backward, at the run's rate, with its planted foot holding its ground
  (the ankle travels about 0.3 of what the body does; legs still running ahead read 1,
  the wrong way 2); the pelvis, chest and head turns in each clip, measured in the engine
  against the run at the same point of the stride; the stride carried from one way to the
  next (0.02 of a cycle apart); a body wavering between two ways keeps its clip; the way
  read against a turned body's facing; a body spun two turns a second keeps the run; the
  walk unchanged; a jump on the way.
- Seven faults planted in the animator, one at a time, each fail it: no slack between
  ways; left and right swapped; a side run taking the run's leap; no stride carried
  between ways; the heading read against the world; the side clips never offered;
  forward and backward play mixed up.
- Filmed in the engine with a new take (`tools/film_race_model.gd --take strafe`: round
  the eight ways, then left straight to right, then a jump on the way; the left picture
  from in front of him) and looked at: frames in every way, the A to D change, the jump.
  `gnome_strafe_v1.mp4` (50 s: full speed, then half) is with the user.
- `check_all.ps1` in full on the branch at `fa6220a`: all 22 checks pass (run after the
  user came back, the same day).
- Not done: two seats.

### Calls I made, the user's to overrule

- A twisted run, not a side shuffle: at 5 m/s a shuffle would be a scuttle, and the run is
  the clip they approved.
- The chest half way round and the head an eighth; the diagonals built the same way.
- Behind the sides, the opposite diagonal backward (no clips of their own).
- A jump on the way is the standing jump, facing ahead.
- 15 degrees of slack between ways and 0.2 s to swing from one to the next.

### Flagged

- Slowed under 2 m/s, a sideways body still slides (the walk has no side clips).
- The check between A and D is the settled speed's doing, not a clip; it could be made a
  direct swing if the user prefers.
- The model grows about 54 KB a clip of the run.
