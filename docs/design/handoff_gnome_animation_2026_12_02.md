# Handoff: the Gnome's animation (for the session that carries it on)

Written 2026-12-02 by the session that built it, on the user's word: "this will be passed to
an opus session." Everything below was run or read that day. Re-read before editing; line
numbers are not given because they drift.

## 1. Where it stands

*(Rewritten 2026-12-08. What happened between 12-04 and 12-08 is in
`docs/session_notes/session_2026_12_08_gnome_walk_toes_two_gaits.md`; 12-09 in
`session_2026_12_09_gnome_jump_looseness.md`; 12-10 (turning, sitting, dying, swinging,
casting) in `session_2026_12_10_gnome_turn_sit_death_swing_cast.md`; 12-11 to 12-14 (crouch,
swimming, feet on slopes, the combat stance, blows, flinches, the bow, riding) in
`session_2026_12_14_gnome_stance_hit_bow_ride.md`; 12-15 and 12-16 (the stances' knees and
bounce, the guard hand, the limp collapse, the cast's release) in
`session_2026_12_16_gnome_swing_cast_death.md`.)*

- **Merged into the client deploy branch on 2026-12-16** (client `74e1930`, pushed, not exported;
  the user: "merge it into the deploy branch"). The deploy branch was merged into the branch
  first (`9b66d03`); all 26 checks and all 44 probes pass on the pair. Carry on on the branch for
  new clips, merging the deploy branch into it before each piece of work, and bring each piece
  back the same way when the user says so. The worktree now holds the deploy branch's wire DLL
  (`76602e72`, PD_W0034; it had `7852c56e`, the Coldrun build's). Kept by the user on 12-15 and 12-16: the limp collapse
  `death_fwd` ("death looks good. nice work") and the cast's release v8 ("Fine for now. Good
  work."). The animation probe has 592 checks. A new arm part, `hand_tilt`, turns a hand within
  its palm; any new arm part needs rows in `CAST_RELEASE` or the build stops at
  `cast_release_tables()`'s check.

- **As of 2026-12-14 the tip is `ca67daf`** (the deploy branch, client 0.6.0, merged in; all 26
  checks and every probe pass; the animation probe has 577 checks). Kept by the user since
  12-10: the sit (smoothed), the crouch (the first crouch kept as the sneak), the swim strokes,
  feet on slopes, the combat stance, the step into a blow with five swings, the hit flinches
  and guards, the bow shot v5, the riding pose. The bullets below describe the state at 12-10
  and stand where not superseded; the 12-14 session note has the rest.

- The Gnome is rigged and animated in game on `feat/gnome-animation` (client worktree
  `F:\Projects\Project_Dawn-anim`), tip `8937b45`. Everything is local: nothing pushed,
  nothing merged, nothing exported. Client only: no server change, nothing on the wire.
- **Two gaits, both approved by the user on video:** `walk` (nineteen passes; "Sick! Looking
  good.", 2026-12-08) and `run` (the long-stride gait; "Looking great" on 12-02, then its
  push-off at the toe crease and a softer landing on 12-08: "really good"). **Do not change
  either unless they ask.**
- **The jog is gone.** The user dropped it on 2026-12-08: "we will just use the walk and the
  run." Its last tuned state is commit `48ba102` if it is ever wanted back. The run takes
  over from the walk at 2 m/s (my number; one line in `CLIPS`).
- **The jump is being tuned with the user (2026-12-08 and 12-09).** Nine notes so far, all built: the
  take-off folds at the toe crease (`ed7b90e`); a standing jump is wound up first, on
  the user's "he will have to bend his knees. he is currently springing into the air
  without preloading energy" (`60222d8`: a `windup` clip, section 5); the jump is not
  a mirror (`95e18d0`: the right knee leads and the left leg trails, most at the top; its
  arm behind was replaced by the fifth note); and the way down is its own motion, on the
  user's "it is played forward at the beginning and reverse when coming back down"
  (`696f68d`: the front arm floats on up, both arms come round to the sides and the front,
  the leading leg goes long and reaches with the trailing one after it, the trunk comes
  upright; `JUMP_FOOT_LEAD`, `JUMP_FOOT_TRAIL`, `JUMP_TURN` and the arm tables, each
  (share, values) rows, a `None` skipping a row for one column and a row past share 1
  being where the limb is headed); and both arms lift in front, on the user's "lets have
  both arms lift infront of the body, but not mirror eachother" (`b73fa26`: the left high and
  nearly straight, the right lower, more bent and later, the fist at the chest;
  `JUMP_ARM_HIGH`, `JUMP_ARM_LOW`; the arm lifted behind is gone); and the trunk drops
  lower on landing, on the user's "Lets have his torso drop a little lower on impact"
  (`0136664`: `LAND_CROUCH` to 1.4 at share 0.3 from a start of 0.6, 8 cm under the stand
  0.14 s after the feet touch; `LAND_FRAMES` 14); and the head dips on landing, on the
  user's "give the head a little more dip on impact" (`971972a`: `LAND_NOD`, 10 degrees, a
  frame after the trunk's lowest; the crouch alone held the head dead level); and the arms
  are not a mirror as he lands, on the user's "after impact the arms appear to be tightly
  mirrored" (`96ba6a1`: `LAND_ARM_HIGH`, `LAND_ARM_LOW`, each arm's own path added to the
  crouch's; the left late and up in front, the right down by the thigh first); and it is
  looser, on the user's "We could use a little more looseness in the movements to make it
  less rigid" (`8744781`, 2026-12-09; `session_2026_12_09_gnome_jump_looseness.md` has the
  measurements): limbs in motion leave a clip's first row at speed (`THROWN`) and the
  jump's arm, trunk and turn tables end at share 1.15, still moving at the touch; the arms
  lead the wind-up's spring (`SPRING_ARMS`); `following` lets each forearm and hand run
  behind, worked out over `takeoff_line` (wind-up and jump on one clock) and
  `landing_line`; `JUMP_SPINE` gives the chest and head paths of their own in the air; the
  landing goes down the body (`LAND_CROUCH`, `LAND_FOLD`, `LAND_CURL`, `LAND_NOD`) and the
  arms, chest and head settle past their rest; `LAND_FRAMES` 16. And the landing bounces
  and nothing freezes, on the user's "hands and arms need a little more bounce when
  landing. now they just freeze in place. Lets avoid any piece freezing in one place for
  longer than 2 frames" (`b9cd5a8`, 2026-12-09; the same session note): each arm drops
  past its hang, comes back up in front and settles as he does, the right about a frame
  and a half ahead of the left (this replaces the eighth note's "left late, right down
  first"); the body arrives on the landing's last frame; the columns of one limb turn
  round on different frames (a `None` in a row lets a column pass through); the trailing
  leg trails back, is drawn up under him and reaches down and back; the fall pedals the
  feet and circles the arms. **The rule is a build check** (`check_alive`): a piece is
  still over a frame when neither end moves 3 mm, on the screen or against the chest or
  hips it hangs from, and none may be still for more than two frames from the wind-up's
  first frame to the landing's last, or in the fall. When it fails it names the piece
  and the frames; the usual cure is to stagger that limb's columns. A foot brought
  forward as its leg straightens leaves the thigh still. **Then the arms' swing back up
  was removed**, on the user's "lets remove the upward bounce in the arms. that is making
  it look pretty goofy" (`9257cd6`, 2026-12-09): the first bounce had the arms rise in
  front as he rose (forearms to level) and drop again. Now each arm drops, swings a
  little past its hang, comes back and settles; the right is down first and swings less,
  the left later, further and held wider. **Do not bring a limb back up past its rest
  after an impact; this user reads it as goofy.** The landing's elbow column is now the
  whole deviation from the stand's bend (`land_pose` takes out the crouch's own fold,
  `CROUCH_ELBOW`), and a swing offset of 0 is an arm hanging plumb (the crouch's own
  swing cancels the lean). A slow return of an arm toward its hang while he stands
  cancels the trunk's un-leaning and fails `check_alive` against the chest: finish the
  return before he is halfway up.
  A table's first row is a stop unless the column is read with `thrown`, and its last row
  is a stop unless it is past share 1: a new table for the jump should not stop on the
  frame he leaves the ground or touches it. The user has
  `jump_preview_v12.mp4` and `land_v12_over_v11.png`: "I like this." They then asked to see
  the run, walk and jump together, and have `gnome_walk_run_jump_v1.mp4` (refilmed as `v2` with the running leap), filmed in the
  engine by `tools/film_race_model.gd` (one take with the game's own blending, side view
  and game camera, full speed then half; `docs/reference/commands.md` has the two
  commands). **Use that film, not the Blender preview, whenever the question is how clips
  go together.** No answer on it yet. They
  notice mirrored limbs every time: do not key two limbs from one set of numbers. The preview cuts from the jump to
  the landing where the game blends over 0.08 s; say so if they remark on the landing.
  They also asked, for after the jump is right, whether a standing jump and a running jump
  need different clips, and said they want clips to blend as the character moves.
- **The running jump** (the user, 2026-12-09: "lets build a running jump clip"), first
  version, `16933ad`: `run_jump_l` and its mirror `run_jump_r`, a leap off one foot with the
  other knee leading, out of the run's stride and back into it (section 5). Filmed in the
  engine as `gnome_run_jump_v1.mp4` (`--take run_jump`: a jump as each foot pushes off and
  one from mid-stride, full speed then half). The user: "looking pretty cool!", no notes.
  The user also asked
  for clickable links to files in chat: give every file as a markdown link relative to the
  workspace root (`../gnome_animation_test/<file>`) as well as sending it.
- `idle`: one note so far (2026-12-09: "his hips ... look like he is hoola-hooping really
  slowly"). The weight drifted from foot to foot on a sine, so the pelvis went round an
  ellipse 26 mm wide once a loop; now it stays over the left foot (`IDLE_WEIGHT`) and the
  hips do not swing. Second note, the same day ("Can we have an occasional light weight
  shift from one foot to the other?"): there are two stands now, `idle` (left foot) and its
  mirror `idle_r`, and a shift of weight each way (`idle_shift_r`, `idle_shift_l`: one loop
  of the stand, the hips going 21 mm across in a second with the trunk and head following).
  The game plays a stand for 3 to 6 loops, then the shift as the loop comes round, with no
  blend. The user on `idle_preview_v3.mp4`: "pretty fucking cool. nice work." A sway never
  goes in a loop. Third note, the same day ("please have the the head look around and the
  torso to softly follow"): two looks from each stand (`idle_look_long`, `idle_look_twice`
  and the right foot's mirrors), each one loop of the stand; the head leads (46 or 47
  degrees), the chest takes 30% or 24% of it late and softly, the hips 7%. The game plays
  one after 1 to 3 plain loops. The user on `idle_preview_v4.mp4`: "Looking pretty fucking
  cool", no notes: the stand, its shift and its looks stand as built.
- **He runs sideways and on the diagonals (2026-12-09, `fa6220a`; the user's "Strafing
  sounds good! go ahead."; `gnome_strafe_v1.mp4` is with them, not answered).** Four clips
  made from the approved run, `run_left`, `run_right`, `run_fwd_left`, `run_fwd_right`
  (`key_gait(RUN, <degrees to his left>)`): the pelvis and legs are the run's own carried
  round (the build holds them to a millimetre), the chest comes half way back toward where
  he faces (`TURNED_CHEST`) and the head nearly all the way (`TURNED_HEAD`). A change to
  `RUN` changes all five clips together. The game (`RaceAnimator`) reads the way the body
  moves in the body's own frame and plays the gait's clip whose legs run nearest it,
  backward for a body going the opposite way (S+A is `run_fwd_right` in reverse), with
  15 degrees of slack and a 0.2 s swing that carries the stride. The walk has no side
  clips; a jump on the way is the standing jump. A new gait gets side clips by adding
  rows of kind `turned` that name it: nothing in the game's code changes. To film it:
  `tools/film_race_model.gd --take strafe`.
- **He turns on the spot (2026-12-10, `6e91d11`; the user on the films: "Looking pretty
  fucking awesome!", no notes).** `turn_left` / `turn_right` are moved each drawn frame by the
  degrees the body actually turned, and one of ten closes a side steps the feet home
  (section 5). **The lean is dropped by the user; the smaller gaps (walk side-steps, a strafe
  jump) wait** ("We will revisit the "smaller gaps" idea later.").
- **Sitting, dying, swinging and casting (2026-12-10, on "Go ahead with sit and stand, then
  death, then melee, then casting"), first versions, each filmed in the engine and sent, none
  answered:** `sit_down` / `sit_idle` / `stand_up` (`c613d4a`, `gnome_sit_v1.mp4`); `death`
  (`bab0a2c`, `gnome_death_v1.mp4`); `swing_r` / `swing_l` (`4b1ecb1`, `gnome_swing_v1.mp4`);
  `cast` / `cast_release` (`8937b45`, `gnome_cast_v1.mp4`). Swings and casts are laid over
  the body by `scripts/race_overlay.gd` (section 6).
- The toes have a bone of their own, added at build time (section 4).
- After the last change the build's own checks pass for every clip and the animation probe
  passes (392 checks). `check_all.ps1` was last run in full at `8937b45` (2026-12-10, all 22
  pass); rerun it before a merge. The model is 2.75 MB.

**Records:** To-Do entry "Character animation: the Gnome's clips, and a pose relay so everyone
sees them" (CLAUDE.md, under UI polish), the two session notes, the checklist
`docs/playtest_notes/gnome_animation_checklist.md` (on the branch, unrun). Records live on the
deploy branch in the main checkout; code lives on the side branch.

## 2. How the user works on an animation

This matters more than any number below.

- They watch a **looping video** and answer in a line or two ("The feet need to be closer
  together", "Front foot looks like it comes down too flat"). Send the video every pass with
  `SendUserFile`, plus a still that shows the change **old beside new**.
- When words are not enough they **draw a red line on a frame**. A drawn line settled in one
  pass what two rounds of words had not. Read the line as angles (thigh and shin against
  straight down), not as positions: their line was a tenth longer than the leg.
- They ask "does that make sense?" and expect you to say yes or no in a sentence and go ahead.
  A small change in this loop needs no plan and no waiting.
- "Slightly" means slightly. The first try at "slightly straighter" went from 51 degrees of
  knee bend to 17 and had to be pulled back to 39.
- Reply in a few lines: what changed, what you backed off and why, what to look at, what
  stayed the same. No em-dashes, no arrows.
- **Show the clip at the speed the game plays it.** The first run was approved at its own
  rate and looked frantic at the game's 5 m/s, which cost a pass. `preview_gnome_anims.py`
  now renders a gait at game speed first, then at half that.
- Standing rule from this work (saved to memory): other players must see a character doing
  what it is doing. Never offer "own character only" as an end state.

## 3. The pipeline

All paths are in the worktree `F:\Projects\Project_Dawn-anim` unless they start with a drive.

| File | What it is |
|---|---|
| `tools/blender/rigify_keys.py` | Keys a Rigify rig from world-space numbers; one action and one NLA track per clip. |
| `tools/blender/gnome_clips.py` | **The clips, as numbers.** Edit here. `CLIPS` at the bottom lists them. |
| `tools/blender/anim_measure.py` | Reads a posed body: leg straightness, knee bend, knee against the hip-to-ankle line, what touches the ground, an arm inside the trunk. |
| `tools/blender/build_gnome_anims.py` | Checks every clip, exports `assets/models/characters/gnome/gnome.glb`, writes `gnome_anim.tres` beside it. |
| `tools/blender/preview_gnome_anims.py` | Renders a clip (sheet and video), or prints the tuning table with `numbers`. |
| `scripts/race_animator.gd` | In game: picks the stand or a gait from the body's speed and paces it to the ground; standing, looks round every loop or few and shifts the weight to the other foot every few more. |
| `scripts/race_model.gd` | Mounts the model and attaches the animator. |
| `tools/probe_race_animator.gd` | Headless probe of the game side, 143 checks. |
| `tools/shot_race_model.gd` | Windowed: pictures of the model animating in the engine. |

**The user's rig file is `F:\Projects\Project_Dawn_Source\models\characters\gnome\gnome.blend`.
Never save it.** Every script here opens it and keys in memory. Its SHA-1 has been
`2fa1f55344599636365e14a280072351d46b0e77` before and after every build; check it after
yours (`sha1sum`). `gnome_anim.blend` beside it is script output (a copy with the clips in
it, for the user to open); the build rewrites it with `--blend`.

**Commands** (Git Bash; the full table is in `docs/reference/commands.md` on the branch):

```
BL="/d/Program Files (x86)/Steam/steamapps/common/Blender/blender.exe"
GD="/f/GODOT Engine/Godot_v4.4.1-stable_win64.exe/Godot_v4.4.1-stable_win64.exe"
SRC="F:/Projects/Project_Dawn_Source/models/characters/gnome"
cd /f/Projects/Project_Dawn-anim

# the tuning table for one clip (fast, renders nothing)
"$BL" --background --factory-startup --disable-autoexec --python-exit-code 1 "$SRC/gnome.blend" \
  --python tools/blender/preview_gnome_anims.py -- run <ABSOLUTE scratch dir> numbers

# sheet and video of one clip (a few minutes for a gait)
"$BL" --background --factory-startup --disable-autoexec --python-exit-code 1 "$SRC/gnome.blend" \
  --python tools/blender/preview_gnome_anims.py -- run <ABSOLUTE scratch dir>

# the real build: checks, then the game's files (and the copy for the user)
"$BL" --background --factory-startup --disable-autoexec --python-exit-code 1 "$SRC/gnome.blend" \
  --python tools/blender/build_gnome_anims.py -- --blend "$SRC/gnome_anim.blend"

# game side: import the new model, then the probe, then pictures
"$GD" --headless --path . --import
"$GD" --headless --path . -s tools/probe_race_animator.gd
"$GD" --path . -s tools/shot_race_model.gd -- --out <dir>          # opens a window
```

Redirect Blender's output to a file and `grep -E "^(ok|FAIL|NUM|wrote)"`; it is noisy. The
out dir must be absolute or the renders go nowhere.

**The loop for one note from the user:**

1. Change a number in `gnome_clips.py`.
2. Run `numbers` for that clip and read the table. This is where most mistakes show.
3. Run the build to a scratch `out.glb` first if unsure; its checks stop a bad clip.
4. Render the preview, **read the sheet yourself** (crop it with PowerShell's
   `System.Drawing` if you need a closer look), and compare with the pass before.
5. Run the real build, the import, the probe.
6. Send the video and an old-beside-new still, with a short report.
7. Keep each pass's video and stills in `F:\Projects\gnome_animation_test\` (the scratchpad
   is cleared between sessions). Once a clip is approved, its earlier passes can go: on
   2026-12-02 the folder was cut to the latest video and sheet of each clip (idle, walk,
   jump, the approved run, and the jog's tenth pass as a reference); the rest went to the
   Recycle Bin.

## 4. The rig, and the traps already met

- The body faces -Y, left is +X, up is +Z. The `rig` object is turned 180 degrees about Z;
  `rigify_keys.Rig` hides that, so clip code only ever speaks in world terms.
- Legs by IK (`foot_ik.*`, `toe_ik.*`), arms by FK (`upper_arm_fk`, `forearm_fk`,
  `hand_fk`), plus `torso`, `hips`, `chest`, `head`. **No finger bones:** the hands stay open.
- In a pitch (`rx`), more than 0 is toes down for a foot and "forward" for the trunk; for an
  arm `rx(+)` swings it back. For the left side, inward yaw is `rz(-sign * angle)`.
- **The toe joint** (head of `DEF-toe`) is 0.038 m ahead of the ankle and 0.062 below. Hinge
  the heel lift there (`JOINT_TO_ANKLE`) or the toes float. The heel's back corner is `HEEL`.
  The build checks the joint is where the constant says.
- **The toes' own bone (2026-12-07).** The rig's toe bone runs from the ball of the foot to
  the tip, so folding there hooks the whole front of the foot under. `add_toe_tips` (called
  from `setup`, in memory, never saved) splits it at the crease, 6 cm ahead of the ball, into
  `DEF-toe` and `DEF-toe_tip.L/.R` and hands the mesh ahead of the crease to the new bone. A
  gait with `hinge="crease"` folds its push there (the walk and the run do); the default
  folds at the ball, the tip bone in line (no clip uses it since the jump's take-off moved to
  the crease on 12-08). The crease is 12.3 cm from
  the ankle: the same fold lifts the ankle 3 to 6 cm more, and the leg has to be given that
  (a later `heel_off`, a `lift_off` of the body, a longer `reach_back`) or the pushing knee
  bends 60 degrees and more.
- **Thigh and shin have two deform bones each.** That is the user's rig (Rigify limb
  segments), not the build's.
- **A cycle covers `reach / stance` metres in two steps.** Steps a second at a speed is
  `2 * speed * stance / reach`, not speed over the stride on the ground (that mistake went to
  the user three times).
- **Soft landings are about speeds at the frame of contact.** The game samples a clip at
  30 frames a second and blends straight between them. What reads as rigid: the heel still
  speeding up as it touches, the foot waiting on its heel before it rolls, and a leg that is
  lengthening into the ground and then buckles. What fixed it in both gaits: the foot drawn
  back nearer the ground's speed (`land_speed`), its last frames down slowed (`touch_soft`,
  `touch_speed`), and the leg at its straightest one frame before contact.
- **Soles are 0.014 m under the model's origin.** The build measures it and writes `feet_y`
  to the notes; `RaceModel` lifts the model by it.
- **Knees follow the pelvis unless aimed.** `key_modes` turns on `pole_vector`, sets
  `pole_parent = 0`, and places `thigh_ik_target.*` with `Rig.key_at` (by its finished
  position). `key_loc` cannot place it: `use_local_location` is off on that control, and a
  hand-made offset puts it behind the body, so the knees bend backward.
- **Leg length is 0.323 m. Straightness past 1.0 means Rigify stretched the leg** (IK stretch
  is on in the rig); the build fails a clip over 0.985. Straightness hides the knee: 0.94 is
  still about 32 degrees of bend. Judge by the `knee` column.
- **In the air, a foot must go up with the body.** The run's first version stretched both
  legs because the body rose 3.5 cm and the feet did not. `run_swing` adds the body's rise.
- **Two things that looked separate were one slope.** How the foot rolls flat and how far the
  leg kicks shared a tangent in the swing curve; changing one stretched the leg. They are
  separate now (`land_speed`). If a change to one part moves another, look for a shared slope.
- Half-frame poses are Bezier-interpolated between per-frame keys. Measure on whole frames
  when you need the keyed value.
- The arm-in-body check uses ray-parity voting because the trunk mesh has holes where limbs
  join; a nearest-normal test gives bogus depths.
- Blender: a relative out dir fails; `--python-exit-code 1` is needed for a failed check to
  fail the command; a clip is shown by un-muting its NLA track (`Rig.show`).
- Godot: a new worktree needs `--import` once before any `-s` script can see `class_name`s;
  nodes added in `_initialize` are not in the tree until a frame has run; `.gd.uid` files are
  tracked, so `git add` the ones the import creates; the wire-layer DLL
  (`addons/gdext_net/gdext_net.dll`) is gitignored and was copied into the worktree by hand.
- The exporter warns that some vertices have more than four bone influences (it keeps the
  four heaviest). Harmless so far. The mesh-data warning is gone: the build repairs it in
  memory.

## 5. The clips as they stand

`gnome_clips.py` has a comment on every number, and above `WALK` the record of every pass
with the user's words. The shape:

- **What a gait starts from:** module numbers for where the foot lands and leaves
  (`REACH_FRONT`, `REACH_BACK`), the heel landing (`HEEL_LAND` 24 degrees, `HEEL_ROLL`), the
  push (`HEEL_OFF`, `TOE_BEND`, `TIP_UP`), the track width, the head nod and chest give on
  each footfall, the hip turn, the lean, how the arms hang. A `Gait` gives its own number
  where it differs (`Gait.get`); the run gives few, the walk most.
- **`WALK`:** 24 frames, a foot down 0.58 of the cycle, a 0.49 m stride (0.85 m a cycle,
  1.056 m/s at its own rate, 2.4 steps a second at 1 m/s). The swing is `kick_swing` (a
  Hermite curve with a small late kick). The body's height comes from the planted legs held
  nearly straight (`walk_height_held`, smoothed), lowest as a heel lands. Lands 30 degrees
  toes-up and slowly, rolls flat at once, pushes off at the toe crease.
- **`RUN`:** 32 frames, a foot down 0.17 of the cycle, a 0.45 m stride (2.65 m a cycle,
  2.482 m/s at its own rate), one part ground to two parts air. The swing goes through
  `RUN_PATH` (six points: trailing, heel up, under the hips, knee driven, kicked out, held)
  with a spline; the body rises through each flight as a thrown thing does and dips on the
  ground (`run_height`: `base`, `rise`), 2 cm higher as a foot leaves than as one lands
  (`lift_off`). At the kick the thigh is 60 and the shin 30 degrees ahead of straight down,
  the pose the user drew, held through the glide. Pushes off at the toe crease, lands softened.
  At 5 m/s the game plays it about twice its keyed rate: 3.8 steps a second.
- **Which gait when:** `from_speed` in `CLIPS` (walk 0.0, run 2.0 m/s). The animator keeps the
  playing gait until the speed is clearly the other's (0.3 m/s of slack) and carries the step
  over, so the same foot stays forward. At 2 m/s the walk is at 1.9 times its own rate and
  the run at 0.8 of its own; between 2 and about 3.5 m/s (a crouch, a snare) the run reads as
  slow motion, which the user accepted when they dropped the jog.
- **`idle`:** 96 frames, one breath, the weight held a little over the left foot, the head
  wandering. `stand_pose(0.0)` is also where the wind-up begins and the landing ends: a
  change to the idle that moves its first frame moves the jump's clips with it.
- **The second stand and the shift:** `idle_r` is `mirror_pose` of `idle`. `shift_pose` is
  the stand with four of its numbers (`shift`, `hips`, `roll`, `look`) taken to their
  negatives, each on its own delay (`IDLE_SHIFT_` numbers), so its first frames are `idle`
  and its last `idle_r`; the build checks 16 frames at each end. A clip row with `from_idle`
  and `to_idle` is such a shift, and `RaceAnimator` plays it between the two
  (`STAND_LOOPS_MIN`, `STAND_LOOPS_MAX`). A fresh stand is always `idle`. Anything new
  added to `stand_pose` that is not symmetric must be handled in `shift_pose` too, or the
  shift's end will not meet `idle_r` and the build will say so.
- **The looks:** a clip row whose `from_idle` and `to_idle` are the same stand is a look.
  `look_pose(t, look)` is the stand with the head turned along `look["head"]` (frame, degrees
  to his left), `nod` and `tilt` beside it, the chest following through `trailing` (late and
  spread, never overshooting), the hips a little, the arms hanging back. On this rig `look`,
  `twist` and `turn` are each from straight ahead (the head does not ride the chest). A
  look's head must be home by frame 75 for its last 6 frames to be the stand's (`edge`).
  A new look is a table and two rows in `CLIPS` (one per stand, the second mirrored).
- **`windup`, `jump`, `fall`, `land`:** one-shots over the movement (session note 12-02,
  section 7; the wind-up in session note 12-08, section 8). The stand, the air poses and
  the wind-up are keyed from poses held as numbers (`stand_pose`, `air_pose`, `windup_pose`,
  blended with `mix_pose`, keyed by `key_pose`). `windup` is 6 frames on the ground: three
  down into a crouch with the arms going back (knee 21, 46, 74, 87 degrees), three springing
  up onto the toes (80, 69, 30), ending in exactly the pose `jump` begins with (the build
  checks the seam). `RaceAnimator.wind_up()` plays it and returns the seconds the body is
  to stay down: `player.gd` waits them out before `velocity.y = JUMP_VELOCITY`, and
  `remote_player.gd` delays the relayed hop the same way. Only a standing jump is wound
  up; moving, or moving during the wind-up, jumps at once. `WINDUP_FRAMES`, `WINDUP_CROUCH`
  and `WINDUP_ARMS` are the numbers.
- **`run_jump_l`, `run_jump_r`:** the run's own jump, 21 frames. It is the run's flight
  drawn out: `leap_line` takes the run's pose (`gait_pose(RUN, phase)`, which gives exactly
  what `key_gait` keys) at a phase that goes from frame 21 of the run (the pushing foot's
  last frame on the ground) to frame 0 (the leading heel landing), fast at both ends and
  slow in the middle (`leap_phase`, `LEAP_HANG`), and adds the `LEAP_` tables, each 0 at
  both ends. So both seams with the run are exact and no limb stops at either. `_r` is
  `mirror_pose` of `_l`. To retune the leap, change a `LEAP_` table; to change where it
  leaves the run, `LEAP_FROM_FRAME` (a whole frame of the run, or the seam check fails).
  **Do not change `key_gait` or `RUN` to suit the leap:** the walk and the run are approved.
  The same recipe would give any gait a one-shot that begins and ends in its stride (a
  heavier landing stride, a stumble): a row in `CLIPS` with `of_gait`, `leaves_at`,
  `lands_at`.
- **`turn_left`, `turn_right` and their closes:** 20 frames, 80 degrees a loop in two steps,
  the inside foot lifted first and set down opened 32 degrees; a down foot is keyed
  world-fixed while the body turns about the model's origin. Each close
  (`turn_left_close_0` to `_9`, 12 frames) starts in the loop's pose at k/10 of the way
  round and ends exactly in `idle` (left) or `idle_r` (right). Blender's Bezier rounds
  corners between keys on half frames; check a planted foot on whole frames (what the
  export samples). `TURN_CLOSES` is the size knob (the 20 closes are 0.75 MB).
- **`sit_down`, `sit_idle`, `stand_up`:** a pose may give `aft` (the trunk behind the stand)
  and a knee aim; a seated trunk leans by rolling on its seat. The build holds the seat on
  the ground while seated and the four seams between the stand and the seat.
- **`death`:** keyed from a lying pose with the trunk set on the ground from the skin each
  frame and each heel kept down as the foot turns; a pose may give `tilt` for the head. The
  notes' `down_at` (0.37 s) is where its seat is on the ground: a death from the seat is
  taken up from there.
- **`swing_r`, `swing_l`, `cast`, `cast_release`: clips laid `over` the stand.** Keyed on
  `stand_pose(0.0)` held still with tables of what is ADDED to it (`over_pose`, `over_line`,
  `key_over`; `following` lags the forearms and hands, let go over `OVER_LOOSE` frames at
  the end); a one-shot's tables are 0 at both ends; `cast` is a loop made from `cast_adds`
  (each hand on its own circle, `CAST_ARMS`, `CAST_CIRCLE`) and `cast_release` begins in its
  first pose (`cast_release_tables`, which also asserts the two have the same parts). Never
  use the `torso` control in an `over` clip: it moves the pelvis. **Rig fact:** the head
  keeps its own facing when the chest twists, so a `look` in an overlay is small and WITH the
  chest (a counter-turn pointed his head 18 degrees off his target). `check_over` holds that
  nothing below the chest moves and the arms clear the body; the no-freeze rule is held for
  the arms only (`NOT_LAID`; my call), right round the loop for `cast`.

- **Since 12-10 (the 12-14 session note has each):** `crouch` / `crouch_run` and the kept
  `sneak` / `sneak_run`; `swim`, `swim_tread`, `swim_back` (the pose taken from the pose
  relay); `sit_look_round` / `sit_look_up` in the seat; `combat` (a stand loop); the swings
  `swing_r`, `swing_r_hack`, `swing_r_over`, `swing_l`, `swing_l_hook`, each with its own step
  (`step_r`, `step_r_hack`, `step_r_over`, `step_l`, `step_l_hook`), picked by share; `hit`,
  `hit_b`, `hit_hard`, `hit_guard`, `hit_guard_b`, `hit_guard_hard` (over clips); `shoot`
  (over) with `shoot_stance` (a body clip played under it when standing, `step_for` "shoot");
  `ride` and `ride_move` (kind `ride`; `check_ride` holds the seat within 2 cm of `RIDE_SEAT`
  and the knees round the mount). 58 clips in all.
- **Two rig facts the bow taught.** An arm's carry is Euler Z-X-Z (`rz(arm_in) rx(swing)
  rz(arm_turn)` over `ry(arm_down)`): at swing 0 arm_in and arm_turn cancel, so seed a solve at
  -90 / +90 and solve each frame from the previous pose, or the solutions jump between families
  and the interpolation swings the arm through the body. `key_over(..., exact=("R",))` keys an
  arm with no follow-through (the follow swung the string forearm into the head).

## 6. The game side

- The build writes `gnome_anim.tres`, a plain `Resource` whose `clips` metadata gives each
  clip's length and loop flag, for a gait `ground_speed` and `from_speed`, and for a gait's
  own jump `of_gait`, `leaves_at` and `lands_at` (shares of the gait's cycle); `feet_y` is
  there too. Nothing is copied into GDScript by hand. A new gait is a row in `CLIPS`.
- A jump out of a gait that has jumps of its own plays the one whose `leaves_at` is nearest
  the stride (`RaceAnimator._gait_jump`), at its own rate, and on landing the gait takes up
  at that jump's `lands_at`. It leaves at once (no waiting for the foot); backing up, the
  walk and standing play the standing `jump`. A leap still in the air past its end waits
  `LEAP_HOLD` on its last pose, then `fall`. The standing jump hands to `fall` 0.15 s before
  its own end (`_near_end`), as it always has.
- `RaceAnimator` finds the nearest `CharacterBody3D` above the model and measures its speed
  over the ground each physics tick. The gaits are read from movement alone; the jump is
  told by `player.gd` and `remote_player.gd` (`wind_up`, `jumped`, `landed`,
  `stop_actions`). **The branch conflicts with the swimming branches since `e201ea0`**
  (checked 2026-12-08 with `git merge-tree` against `feat/swimming-air`; an earlier line
  here said it did not): two small hunks in `player.gd`, merged by hand (the jump block
  keeps swimming's `if swimming:` ahead of this branch's floor branch; the move step keeps
  swimming's `_swim_step` and this branch's `landed()` call), and one in
  `docs/reference/commands.md`. A swimmer must never start a wind-up.
- **What tells the animator (2026-12-10):** `set_seated` (player.gd from the body's
  state; other players' from the pose relay once the branches meet); `died` / `revived`
  (player.gd on `PlayerDeath`'s signals, remote_player.gd's `apply_death` / respawn);
  `swing(offhand)` (player.gd on `Combat.player_swung` and a skill that strikes; other
  players' `swing_seen` from `RemotePlayerManager` on their physical Hit, Miss or Evade
  within `SWING_SEEN_REACH`, 6 m); `cast_begun` / `cast_released` / `cast_broken`
  (player.gd on `Spells.casting_started`, `spell_cast`, `casting_cancelled`; other players'
  from `apply_cast_start`, `apply_cast_complete`, `apply_cast_fail` and the bar's time-out).
  A peer's instant spell sends no cast message, so it shows nothing.
- **`scripts/race_overlay.gd`** lays an `over` clip on the AnimationPlayer's pose, on its
  `mixer_applied` (or from the last captured pose when the player holds still). In the
  imported skeleton the shoulders, upper arms and breasts are ROOT bones keyed in the
  model's own space, not children of the chest; so the trunk takes the clip's turn from the
  stand added to the body's own, the arm roots are carried to where the body's chest now is,
  the breasts keep their place on the chest, and the rest of each arm takes the clip's own
  turn. Weight eases in 0.1 s, out 0.18 s; one overlay taking over from another is
  cross-faded 0.1 s. `RaceAnimator` puts off looks and shifts while anything is laid over,
  ignores a swing while a cast is held, and drops the overlay at death.
- Cosmetic: it feeds nothing back, sends nothing, trusts nothing. Keep it that way; if a
  later clip needs a state the client only knows locally, see section 7.

## 7. What is next, in order

0. **As of 2026-12-16:** the user's notes on the films still unanswered (strafe v1 and
   walk_run_jump v2; strike v3, the guard hand, was not remarked on). Death, swing and cast v1
   are superseded: death v4 and cast v8 were approved. Then flying (a pose for the flight branch), and wiring
   `RaceAnimator.set_riding` when `feat/player-flight` meets this branch. Gear-based swing
   sets are future work by the user's word. Run modes: the race animator probe needs
   `--fixed-fps 60`; `probe_feet_on_slopes` and `probe_pose_relay` must run without it.
1. **Whatever the user asks for next.** The running jump was liked as sent
   (`gnome_run_jump_v1.mp4` in `F:\Projects\gnome_animation_test\`: "looking pretty cool!");
   they have not answered the film of walk, run and jump together, refilmed with the leap as
   `gnome_walk_run_jump_v2.mp4`). **As of 2026-12-10 also unanswered:**
   `gnome_strafe_v1.mp4`, `gnome_sit_v1.mp4`, `gnome_death_v1.mp4`, `gnome_swing_v1.mp4`,
   `gnome_cast_v1.mp4`; my calls in each are in the 12-10 session note. Calls I made in the leap, theirs to overrule: a leap off one foot;
   it leaves at once from wherever the stride is (the other way is to wait for a foot to
   push off, up to 0.13 s at 5 m/s); the landing goes straight into the run with no extra
   give; backing up and the walk keep the standing jump; one clip for every speed. Then the
   idle (`idle_preview_v4.mp4`, the stand with its looks; the shift of weight was liked as built. My numbers, theirs to change: a look after 1 to 3 plain loops, 46 and 47 degrees, the chest 30% and 24% of it). Calls I made in the wind-up, theirs to
   overrule: 0.2 s long, so a standing jump leaves the ground 0.2 s after the key; none
   on the move; the legs leave the ground long (knee about 30 degrees).
2. **The animation list in the To-Do entry:** items (5) to (9) are built (strafing,
   turning, the idle's notes, sit, death, cast, swing); (7), the lean, was dropped by the
   user, and the smaller gaps (walk side-steps, a strafe jump) wait on them. Left: (10)
   swimming strokes (the pose relay on `feat/swimming-air` says who is swimming) and (11)
   feet on slopes. Also open: a bow's shot, a singing clip for a Bard's song, a weapon in
   the hands.
3. **What the client already has to drive those:** `RaceAnimator.play_once` plays a clip once
   over the movement and hands back. `remote_player.gd` has `play_jump()`, `apply_death()`
   (it tips the whole body 90 degrees; a death clip would replace that), `cast_started` and
   `cast_ended` signals, and `is_dead`; the local player's death is `PlayerDeath.is_dead`.
   Peers receive `PlayerJumped`, `CastStart` / `CastComplete` / `CastFail`, `Hit` / `Miss` /
   `Evade` with the attacker's id, and `EntityDied` (`F:\Projects\server\crates\protocol\src\world.rs`).
   *(2026-12-10: the death, the swings and the casts now use these; section 6.)*
4. **The pose relay** (the user's rule). **Built 2026-12-09 by the swimming session, on
   `feat/swimming-air` (the To-Do's Water and swimming entry and `docs/design/pose_relay.md`
   have it): a race's clips take over in `RemotePlayer._draw_pose` and `player.gd`'s
   `_draw_own_pose`. What follows is the note as written before that, kept for the
   reasoning.** Sitting is the first case: the server holds
   `is_sitting` per connection (`handlers.rs`, the `Sit` and `Stand` arms; cleared by damage,
   a jump, a cast) and never sends it; `EntitySpawn` and `Position` carry no pose; nothing
   carries swimming, fishing or emotes. Proposed to the user, not designed: a pose per player
   taken from the server's own state (never a client's claim, so a modified client cannot
   look seated while standing), fanned to the players in view on change with a rate cap like
   the jump relay's, seeded for a late arrival, one value added per mechanic. It is a wire
   change, so it rides a bump day and both repos. **Open with the user:** whether it rides
   the same bump as swimming's unshipped PD_W0033. Write it up as a design with an exploit
   ledger before building, as `docs/design/handoff_gm_flight.md` did.
5. **The other races.** Each needs its own rig. Whether they reuse these clip functions with
   per-race numbers is open; the foot constants and the path points are the Gnome's own.
6. **The merge.** The branch is local. Do not push or merge without the user's word; they
   said on 2026-12-01 that nothing ships until they say the build is done.

## 8. House rules that bite here

- Verify before you claim: run the numbers, read the render. A pass that "should" look right
  has been wrong more than once in this work.
- State a plan and wait before editing the repo for anything outside the note-and-adjust
  loop (a new clip type, the pose relay, a merge).
- Commit locally on the side branch as you go; records (To-Do, session note, planner via
  `python tools/schedule_detail.py`, Trello via `python tools/trello_board.py`) go on the
  deploy branch in `F:\Projects\Project_Dawn`. The main checkout often holds the user's
  unsaved checklist edits: stage your own files by name, never a directory.
- `git add -N` a new file the moment you create it.
- No tick in the To-Do without a filled checklist row.
