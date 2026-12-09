# Session 2026-12-04 to 12-08: the Gnome's walk tuned, a toe bone, a softer run, and the jog dropped

Carries on `session_2026_12_02_gnome_animation.md`. All code is on `feat/gnome-animation`
(client worktree `F:\Projects\Project_Dawn-anim`), 21 commits from `a0eb44d` to `0fa8a52` on
top of `e201ea0`, local, not pushed, nothing merged or exported. Client only: no server
change, nothing on the wire. The user's `gnome.blend` was never saved (SHA-1 `2fa1f553...`
after every build). Videos and stills for each pass are in `F:\Projects\gnome_animation_test\`.

## 1. The walk, nineteen passes (`a0eb44d` to `32ef90b`)

Tuned with the user a note at a time, as the run was. The pass-by-pass record, with the
user's words and the numbers before and after, is the comment block above `WALK` in
`tools/blender/gnome_clips.py`; it is not repeated here. Where it ended:

- 24 frames, a foot down 0.58 of the cycle, a 0.49 m stride, 0.85 m a cycle: 1.056 m/s at
  its own rate, 2.4 steps a second at 1 m/s.
- The body's height is worked out from the planted legs held nearly straight
  (`walk_height_held`), so it is lowest as a heel lands and rises as the foot rolls through;
  it rises 3.2 cm a step.
- The heel lands with the toes 30 degrees up, slowly (12.6 mm a frame, 24 before pass
  nineteen), the leg at its straightest a frame before contact and already giving as it
  touches; the foot rolls flat at once and settles.
- The push folds at the toe crease (section 2): the rear foot stands 36 degrees up as the
  front heel lands and 52 as it leaves, toes flat.
- Approved 2026-12-08: "Sick! Looking good."

## 2. A bone for the toes (`a65f48e`)

The user, on a picture of the foot's bones: the toes are only the front of the rig's toe
bone, and "we need to add bones for the toes". They chose the build-time route, so their rig
file stays as it is: `gnome_clips.add_toe_tips` splits `DEF-toe` in memory at the crease
(6 cm ahead of the ball) into `DEF-toe` and a new `DEF-toe_tip.L/.R`, and hands the mesh
ahead of the crease to the new bone with a 16 mm blend. The exported model has 37 joints
(35). The build checks the crease is where `CREASE_TO_BALL` says.

A gait chooses its hinge. `hinge="crease"` folds the push at the toes, so the front of the
foot rises with the heel and only the toes lie flat; the default folds at the ball as before
(the jump's take-off still does). The crease's lever to the ankle is longer (12.3 cm), so the
same fold lifts the ankle more: a gait that takes it needs a later heel lift, a higher body
at the push, or a longer reach back to keep the pushing leg long.

Also answered: the two bones in each thigh and shin are the user's own rig (Rigify's limb
segments, 2 by default), not something the build added.

## 3. The run again (`8330a2e`, `48ba102`)

- **Push-off at the toe crease.** The foot leaves 58 degrees up (78, hooked under at the
  ball). To keep the leg long the body is 2 cm higher as a foot leaves than as one lands
  (`lift_off`, in `push_rise`) and the foot leaves 2 cm further back (a 0.45 m stride).
- **A softer landing** ("soften the run's landing"). The heel came down speeding up and met
  the ground at 56 mm a frame, the leg reaching into the ground and then buckling. Now the
  foot is drawn back at 0.85 of the ground's speed and its last four frames down are slowed
  (`touch_soft`, `touch_speed`, shared with the walk through `touch_time`): 35 mm a frame,
  the leg straightest a frame before contact (knee 28) and giving as it lands (45), on its
  way to 60. The 15 degrees the knee bends in the first frame on the ground is forced (the
  body falls out of the glide while the hip passes over a foot planted 9 cm ahead) and was
  left.
- The user: "the run and the jog both look really good."

## 4. The jog dropped (`48ba102`, `1997d03`)

The jog first took the toe joint too (`48ba102`, its last tuned state). Then the user asked
whether the jog could be the unbuffed speed with the run for buffed speeds. Shown the jog at
the unbuffed 5 m/s (7.5 steps a second; the video they had approved played it at 3 m/s), they
chose the opposite: "I like the run. lets just use the run and drop the jog", and, told that
slowed characters (a crouch at 2.5 m/s, a snare, a heavy load) were the only place the jog
showed: "we will just use the walk and the run."

- `JOG`, `jog_height` and the `jog` clip are gone from `gnome_clips.py` and the exported
  model; `jog_swing`, which the walk uses, is `kick_swing`.
- **The run takes over from the walk at 2 m/s** (`from_speed`; given up under 1.7), my number:
  there the walk plays at 1.9 times its own rate (4.7 steps a second) and the run at 0.8 of
  its own (1.5 steps a second, long and floating). A crouch's 2.5 m/s plays the run at its
  own rate. One number if the user wants it elsewhere.
- The probe holds the walk and the run as the only gaits, the run at 2.5 m/s, and the
  hand-over each way with the same foot forward (60 checks). The checklist and
  `docs/reference/commands.md` on the branch say the same.

## 5. Verified

After the last change: the build's checks for every clip (no leg past 0.985 of its length,
planted feet on the ground, knees on the hip-to-ankle line, arms clear, loops meeting; the run
0.980 at its straightest), the exported file holding `idle`, `walk`, `run`, `jump`, `fall`,
`land` and no others, and `tools/probe_race_animator.gd` all passed. `check_all.ps1` was not
rerun on the branch after these commits (the last full run was at `e201ea0`).

## 6. Flagged

- Three step rates I gave the user were wrong, each computed as speed over the stride on the
  ground instead of over half a cycle's travel: the walk at 1 m/s is 2.4 steps a second (I
  said 2.0), and the walk at 2.5 m/s would have been 5.9 (I said "about five"). The comments
  and the checklist are corrected (`0fa8a52`); no clip changed.
- A slowed character between 2 and about 3.5 m/s runs in slow motion (the run's time in the
  air is right for 5 m/s). The user has seen it as the second half of every run video.
- The jump's take-off still folds at the ball; `jump_preview_v1.mp4` and `idle_preview_v1.mp4`
  have no notes yet.
- A stray `jog_preview_v11.mp4` (untracked, 2 MB) is in the main checkout's root; I did not
  put it there knowingly and left it.

## 7. Next

The animation list in the To-Do entry stands, from item (5), strafing; before it, the user's
notes on the jump and the idle when they give them.

## 8. Later the same day: the jump

The user asked to work on the jump next and took my first suggestion ("make the take-off
fold at the new toe joint is a great place to start. go ahead."), then gave one note on the
result: "In order to build the energy to jump he will have to bend his knees. he is
currently springing into the air without preloading energy."

- **`ed7b90e`, the take-off at the toe crease.** The first frame of `jump` folds at the toe
  crease like the gaits' push. The longer lever bent the take-off knee to 78 degrees until
  the body was raised to match.
- **`0d454c5`, no clip change (the exported model was byte-identical).** The stand and the
  air poses are built as dictionaries of numbers (`stand_pose`, `air_pose`) and keyed by one
  `key_pose`, so two poses can be blended (`mix_pose`). The wind-up needed that.
- **`60222d8`, the wind-up.** A new `windup` clip, 6 frames (0.2 s) on the ground: three
  frames down into a crouch with the arms going back, three springing up onto the toes. Left
  knee by frame: 21 (the stand), 46, 74, 87 (lowest, the head about 10 cm down), 80, 69, 30
  at the take-off, the body then about 5 cm above the stand. It ends in exactly the pose
  `jump` begins with; the build checks that seam. The first cut (four frames down, two up)
  put nearly all the leg's extension in one frame and pushed a foot 4 mm under the ground
  between frames; three and three with separate curves for the body and the heels fixed both.
- **The game side.** `RaceAnimator.wind_up()` plays the clip for a standing model and
  returns its length; it returns 0 for a model that is moving, in the air, or has no such
  clip. `player.gd` holds the body on the ground for that long before the jump's velocity;
  moving during it jumps at once; death, sitting down and losing the floor call it off.
  `remote_player.gd` delays the relayed hop the same way, so other players see the crouch.
  The jump flag is sent at the key press, as before; nothing new is on the wire, and the
  server still ignores the jump for position.
- **Verified:** the build's checks for every clip, `tools/probe_race_animator.gd` (71
  checks, eleven new for the wind-up), and four probes that load the real player or remote
  player (`probe_flight_toggle`, `probe_login_facing`, `probe_plate_edge`,
  `probe_remote_interpolation`). `check_all.ps1` was not rerun. The user's `gnome.blend` is
  unchanged (same SHA-1).
- **Sent:** `jump_preview_v3.mp4` and `jump_windup_v3.png`. No answer yet.
- **Calls I made, the user's to overrule:** the wind-up is 0.2 s, so a standing jump leaves
  the ground 0.2 s after the key (held, the jumps come every 0.9 s, not 0.7); a jump on the
  move has none; the take-off is long-legged (knee about 30 degrees).
- **Found:** the handoff said this branch does not conflict with the swimming branches. It
  has since `e201ea0` (12-02): `git merge-tree` against `feat/swimming-air` shows two small
  hunks in `player.gd` and one in `commands.md`. The handoff now says so and how each merges.

### The jump's third note: not a mirror (`95e18d0`)

The user on the wound-up jump: "good improvement. Right now the arms mirror eachother and the
legs mirror eachother which makes the jump look rigid. Lets have the model lift one arm
infront and one arm lifts behind. We will have a similar look with the legs moving in
slightly opposit directs giving the character a more animated pose at the zenith."

- The left arm drives through the push and lifts in front (swing 80 degrees forward, elbow
  42, the fist at about the chin); the right arm stays behind and lifts there (62 back). The
  right knee leads with its shin hanging (ankle 8 cm ahead of the shared path, 3 cm lower)
  and the left leg trails (8 cm behind, 5 cm lower, toes pointed back): the ankles are 16 cm
  apart fore and aft at the top, knees at 123 and 113 degrees. The hips turn 7 degrees with
  the leading leg and the chest 9 against them, the head turning most of that back.
- `JUMP_SPLIT` is how much of it shows through the jump: none on the ground, all at the top,
  three tenths at the landing. `JUMP_LEAD`, `JUMP_TRAIL`, `JUMP_TURN`, `JUMP_ARM_FRONT` and
  `JUMP_ARM_BACK` are the numbers. `key_pose` takes a hip `turn` and a chest `twist`.
- My first numbers lifted the leading ankle higher too: the knee folded to 146 degrees and
  stood 13 mm off the hip-to-ankle line, failing the build's check. A leading knee with the
  shin hanging under it is the better pose and passes (7 mm).
- Which side leads was my pick. The wind-up's crouch is unchanged (both arms back); its
  spring now throws the left arm forward while the right stays behind.
- Verified: the build's checks for every clip, the probe (71). Sent `jump_preview_v4.mp4` and
  `jump_v4_over_v3.png` (new over old). Answered the same day: the next subsection.
- **Next, raised by the user and parked by them until the animation is right:** "a character
  can be standing still then jumping or running and jumping. do we need variations in the
  animations? I would like the animations to blend together as the character moves." Today
  a running jump skips the wind-up, plays the same `jump` clip over the run, and lands back
  into the gait; nothing blends a clip by speed.

### The jump's fourth note: the way down is its own motion (`696f68d`)

The user on v4: "Looking better. Right now the animation looks like it is played forward at
the beginning and reverse when coming back down. Is that correct?" It was, in effect. Nothing
was played backwards, but every limb went out to its pose at the top and came back along the
same path: measured at matching moments either side of the top, the front arm's swing was
-57 degrees going up and -42 coming down, the back arm's 41 and 17, the left ankle 5.4 cm and
3.4 cm up. I said what I would build for the way down and the user said "sounds cool. go
ahead".

- **Arms.** The front arm's top moves from share 0.45 to 0.58 and higher (swing 95 forward,
  the fist past the brow), so it is still floating up as the body starts down; then it comes
  down in front and out to the side. The back arm lifts behind as before, then comes round
  wide and on to the front. He lands with both arms forward and wide (swing 42 and 20
  forward), not back where they began.
- **Legs.** The leading knee's top is at share 0.54. The leg then unfolds early: by share
  0.84 it is long (knee 35 degrees, where it was 123 at the top) with the toes pointed down,
  5.5 cm below where the sole stands, and the foot flattens as the ground comes, the toes
  touching at the end with the knee at 49. The trailing leg's top is at 0.62; it follows the
  other down and is still coming at the end (ankle 6 cm up, knee 74), so one foot lands
  ahead of the other.
- **Trunk.** Lean 10 at the take-off, 8 at the top, 3 as the legs reach down, 5 at the
  landing. The hips unwind from 7 degrees to 2 and the chest from 9 one way to 1 the other.
- **The tables.** Each ankle has its own path (`JUMP_FOOT_LEAD`, `JUMP_FOOT_TRAIL`) in place
  of a shared path with offsets and `JUMP_SPLIT`; `JUMP_TURN` is a table; a `None` in a table
  leaves that row out of its column (the column passes through without stopping there); a
  row past share 1 is where a limb is headed when the clip ends. The way up keeps its
  numbers at the rows it had; between rows it differs by millimetres, and the limbs' tops
  come a little after the body's.
- The fall's loop holds the jump's last pose, so a long fall is now held with one leg
  reaching and the arms out in front.
- A first render had the arms nearly level at the landing; they are brought in a little
  (down 11 and 9 from the A-pose, where the first try had 6 and 4).
- **Not changed, and worth knowing when judging the video:** the preview cuts from the
  jump's last frame to the landing's first, where the game blends the two over 0.08 s. The
  trailing foot's last 6 cm come down in that blend; in the video it is one frame.
- Verified: the build's checks for every clip (jump: straightest leg 0.947, knee line
  0.007 m, arms clear), the probe (71). `check_all.ps1` not rerun; not tried in the running
  game. Sent `jump_preview_v5.mp4` and `jump_v5_over_v4.png` (new over old). Answered the
  same day: the next subsection.

### The jump's fifth note: both arms in front, not a mirror (`b73fa26`)

The user on v5: "lets have both arms lift infront of the body, but not mirror eachother."
That replaces the third note's arm behind.

- Both arms swing through in the wind-up's spring and lift in front. The high arm (the left)
  is further through at the take-off (swing 40 forward), goes to 105 forward with the elbow
  at 24, the fist above the brow, its top at share 0.58. The low arm (the right) is at 14
  forward at the take-off, its top later (0.66) and lower: 46 forward, the elbow at 52, the
  fist in front of the chest, held closer to the body.
- A first try (the low arm 60 forward, elbow 56, a little out to the side) read as both hands
  up, nearly a mirror from the front and the back. A different height alone is not enough:
  the low arm also had to be a different shape (forearm level at the chest, not raised).
- The way down is unchanged: both arms out to the sides, landing forward and wide. The legs,
  the trunk and its turn are unchanged (the chest still turns the high arm's shoulder
  forward).
- `JUMP_ARM_FRONT` and `JUMP_ARM_BACK` are now `JUMP_ARM_HIGH` and `JUMP_ARM_LOW`.
- Verified: the build's checks for every clip (arms clear of the body), the probe (71).
  `check_all.ps1` not rerun; not tried in the running game. Sent `jump_preview_v6.mp4` and
  `jump_v6_over_v5.png` (new over old). Answered the same day: the next subsection.

### The jump's sixth note: the trunk drops lower on landing (`0136664`)

The user on v6: "looking better. Lets have his torso drop a little lower on impact."

- Measured first: the landing's crouch stopped 5.7 cm under the stand (at the base of the
  spine), and 4.3 cm of that was already there in the clip's first frame, so only 1.4 cm was
  seen to drop after the feet touched.
- `LAND_CROUCH` is now `[(0.0, 0.6), (0.3, 1.4), (1.0, 0.0)]` (it was 0.75, then 1.0 at share
  0.2): he meets the ground 3.5 cm down with the knees giving and the trunk goes on to
  7.9 cm, 0.14 s after the touch, the knee at 90 degrees (75 before). That is a little
  deeper than the wind-up's crouch (1.3). The trunk's lean, the arms coming forward and the
  head coming up all grow with the crouch, as they did.
- `LAND_FRAMES` 12 to 14 (0.467 s), so he stands up out of the deeper crouch no faster than
  before. My call: a deeper crouch in the same 0.4 s stood up a third faster.
- Nothing else changed: the jump, the fall and the wind-up are as they were.
- Verified: the build's checks for every clip (land: both feet on the ground, arms clear),
  the probe (71). `check_all.ps1` not rerun; not tried in the running game. Sent
  `jump_preview_v7.mp4` and `land_sheet_v7.png`. Answered the same day: the next subsection.

### The jump's seventh note: the head dips on landing (`971972a`)

The user on v7: "give the head a little more dip on impact."

- Measured first: through the whole landing the head pointed exactly where it does in the
  stand (0.0 degrees off, every frame). The crouch's own nod brings the head up as the trunk
  leans, to keep the eyes ahead, and it cancelled the lean and the chest to the degree, so
  the head rode the impact level.
- `LAND_NOD = [(0.0, 0.0), (0.38, 10.0), (1.0, 0.0)]` adds a nod on top of the crouch's: 10
  degrees down, lowest at share 0.38 (0.18 s after the feet touch), a frame after the trunk
  is lowest, back to level as he stands. `key_land` builds the stand's pose and adds it.
- Verified: the build's checks for every clip, the probe (71). `check_all.ps1` not rerun;
  not tried in the running game. Sent `jump_preview_v8.mp4` and `land_v8_over_v7.png` (new
  over old). Answered the same day: the next subsection.

### The jump's eighth note: the arms are not a mirror as he lands (`96ba6a1`)

The user on v8: "after impact the arms appear to be tightly mirrored. can we add variation
please." They were exactly mirrored: the landing keyed the stand's crouch, whose two arms
are one set of numbers.

- `LAND_ARM_HIGH` (the left, the arm that was high in the air) and `LAND_ARM_LOW` (the
  right) are (share, down, swing, elbow) rows added to the crouch's own arm. Both start
  higher and further forward than the crouch has them, nearer where the jump left them
  (which also makes the join from the air smaller).
- The left is late: at the bottom of the crouch it is still up in front of him (about 35
  degrees forward, elbow about 62) and a little out, and it is the last thing to settle.
- The right drops first: by share 0.28, before the trunk is lowest, it is at the side of
  the thigh and nearly straight (about 9 degrees forward, elbow 37).
- Both rows end at 0, so the clip still ends in the stand's pose.
- The legs and the trunk are still the same on both sides through the landing; the user
  spoke of the arms only.
- Verified: the build's checks for every clip (land: arms clear of the body), the probe
  (71). `check_all.ps1` not rerun; not tried in the running game. Sent `jump_preview_v9.mp4`
  and `land_v9_over_v8.png` (new over old). No answer yet.
