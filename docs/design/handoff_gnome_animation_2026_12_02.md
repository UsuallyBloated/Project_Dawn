# Handoff: the Gnome's animation (for the session that carries it on)

Written 2026-12-02 by the session that built it, on the user's word: "this will be passed to
an opus session." Everything below was run or read that day. Re-read before editing; line
numbers are not given because they drift.

## 1. Where it stands

**Built and verified, not yet judged by the user in a live session:**

- The Gnome is rigged and animated in game on `feat/gnome-animation` (client worktree
  `F:\Projects\Project_Dawn-anim`). Three commits on top of the deploy tip, all local, nothing
  pushed, nothing merged, nothing exported: `255fcb5` (idle and the first run), `53855ce`
  (the two gaits) and `840265e` (the run's head turn cut from 5 to 2 degrees each way, on the
  user's note; they liked the run: "I'm liking it", then "Looking great"). Then `e201ea0`:
  backing up (the gait reversed), one-shot clips (`jump`, `fall`, `land`) and a `walk`,
  first versions with their videos sent and no notes yet (session note section 7). Client
  only: no server change, nothing on the wire.
- Three clips: `idle` (first version, **no notes from the user yet**), `jog` (the cycle the
  user tuned over ten passes; **do not change it unless they ask**), `run` (the long-stride
  gait, first version, made from their notes the same afternoon; **they have seen its video
  but have not answered yet**).
- All 22 project checks pass on the branch, the animation probe passes 30 of 30, and the
  build's own checks pass for all three clips.

**The user's last notes, which the `run` gait answers:** "i think we could double the stride
length, maybe adding a slide while both feet are off of the ground. Also the hand movement is
excessive at full speed." Their verdict on the result is the next thing to get.

**Records:** To-Do entry "Character animation: the Gnome's clips, and a pose relay so everyone
sees them" (CLAUDE.md, under UI polish), `docs/session_notes/session_2026_12_02_gnome_animation.md`,
the checklist `docs/playtest_notes/gnome_animation_checklist.md` (on the branch, 21 rows,
unrun). Records live on the deploy branch in the main checkout; code lives on the side branch.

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
| `scripts/race_animator.gd` | In game: picks `idle` or a gait from the body's speed and paces it to the ground. |
| `scripts/race_model.gd` | Mounts the model and attaches the animator. |
| `tools/probe_race_animator.gd` | Headless probe of the game side, 30 checks. |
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

`gnome_clips.py` has a comment on every number. The shape:

- **What both gaits share:** where the foot lands and leaves (`REACH_FRONT`, `REACH_BACK`),
  the heel landing (`HEEL_LAND` 24 degrees, `HEEL_ROLL`), the push off the toes (`HEEL_OFF`,
  `TOE_BEND` 58, `TIP_UP`), the track width, the head nod and chest give on each footfall,
  the hip turn, the lean, how the arms hang.
- **`JOG`** (`Gait`): 16 frames, a foot on the ground 0.34 of the cycle, the swing as a
  Hermite curve plus a kick (`reach_out`, `kick_lift`), a cosine bob, the full arm swing
  (30 back, 35 forward). 1.27 m a cycle. This is the ten-pass cycle, number for number; the
  build's checks give it the same results as before the gaits were split.
- **`RUN`** (`Gait`): 32 frames, a foot on the ground 0.17 of the cycle, so twice the
  distance a cycle (2.53 m) and one part ground to two parts air. The swing goes through
  `RUN_PATH` (six points: trailing, heel up, under the hips, knee driven, kicked out, held)
  with a spline; the body rises through each flight as a thrown thing does and dips on the
  ground (`run_height`: `base`, `rise`); the arms swing about two thirds as far (20 back, 24
  forward) and the hands trail less. At the kick the thigh is 60 and the shin 30 degrees
  ahead of straight down, which is the pose the user drew, held through the glide.
- **Both gaits cover 2.371 m/s at their own rate** (the foot's time on the ground is the same
  number of frames in each). The game plays either at the body's speed over that, so at
  5 m/s the run plays 2.11 times its keyed rate: a cycle every 0.51 s, about four steps a
  second. The jog at 5 m/s would be eight, which is what the user saw and disliked.
- **Which gait when:** `from_speed` in `CLIPS` (jog 0.0, run 3.7 m/s). The animator keeps the
  playing gait until the speed is clearly another's (0.3 m/s of slack) and carries the step
  over, so the same foot stays forward.
- **`idle`:** 96 frames, one breath, the weight drifting foot to foot, the head wandering.

Likely next notes on the run, and where each lives: more or less time in the air (`stance`,
with `RUN_PATH`'s shares in mind: 0.40 to 0.60 of the swing is the other foot's time on the
ground); a higher or flatter glide (`rise`); the split wider or narrower (the forward values
in `RUN_PATH`, checking straightness); the arms (`arm_back`, `arm_front`, `elbow_*`,
`wrist_max`); when the run takes over (`from_speed`).

## 6. The game side

- The build writes `gnome_anim.tres`, a plain `Resource` whose `clips` metadata gives each
  clip's length and loop flag and, for a gait, `ground_speed` and `from_speed`; `feet_y` is
  there too. Nothing is copied into GDScript by hand. A new gait is a row in `CLIPS`.
- `RaceAnimator` finds the nearest `CharacterBody3D` above the model and measures its speed
  over the ground each physics tick. It reads movement only, so `player.gd` and
  `remote_player.gd` are untouched and the branch does not conflict with the swimming
  branches (`feat/terrain-sample`, `feat/swimming-air`), which do change `player.gd`.
- Cosmetic: it feeds nothing back, sends nothing, trusts nothing. Keep it that way; if a
  later clip needs a state the client only knows locally, see section 7.

## 7. What is next, in order

1. **The user's verdict on the long-stride run and its arms.** Videos are in
   `F:\Projects\gnome_animation_test\` (`run_long_stride_preview_v2.mp4`, approved).
2. **Notes on the idle**, when they give them.
3. **Slice 2: jump, sit, death, cast, a melee swing**, each tuned as the run was. What the
   client already has to drive them: `remote_player.gd` has `play_jump()`, `apply_death()`
   (it tips the whole body 90 degrees; a death clip would replace that), `cast_started` and
   `cast_ended` signals, and `is_dead`; the local player's death is `PlayerDeath.is_dead`.
   Peers receive `PlayerJumped`, `CastStart` / `CastComplete` / `CastFail`, `Hit` / `Miss` /
   `Evade` with the attacker's id, and `EntityDied` (`F:\Projects\server\crates\protocol\src\world.rs`).
   These clips are not loops and not gaits, so the animator needs a way to play a one-shot
   and return; design that before the second clip, not after the fifth. Today a dead Gnome
   keeps breathing and a seated one stands.
4. **The pose relay** (the user's rule). Sitting is the first case: the server holds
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
