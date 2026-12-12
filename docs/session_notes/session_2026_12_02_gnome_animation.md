# Session 2026-12-02: the Gnome is animated (idle and run)

The user asked on 2026-12-01: "Want to try your hand at animating the gnome model?" Two days,
two halves: a scratch test that tuned a run cycle with the user, then the real build that
puts it in the game.

Code is on `feat/gnome-animation` (client worktree `F:\Projects\Project_Dawn-anim`, commits
`255fcb5`, `53855ce` and `840265e`, local, not pushed, nothing merged or exported). Client only: no
server change, nothing on the wire. The To-Do entry is "Character animation: the Gnome's
clips, and a pose relay so everyone sees them"; the checklist is
`gnome_animation_checklist.md` (21 rows, on the branch). The work is handed to an Opus
session (the user: "this will be passed to an opus session"):
`docs/design/handoff_gnome_animation_2026_12_02.md`.

Sections 2 to 4 describe the first build (`255fcb5`: idle and one run). Section 5 is what
changed the same afternoon (`53855ce`: the run split into a jog and a long-stride run).

## 1. The scratch test (2026-12-01 and 12-02)

A run cycle keyed by a Blender Python script on a **copy** of the user's Rigify rig, rendered
to a looping video and a contact sheet each pass, the user answering with notes. Nothing in
either repo; the user's `gnome.blend` was never written (its timestamp was checked after
every pass). The passes were kept in `F:\Projects\gnome_animation_test\` (`poc_run.py` to
`poc_run_v10.py`, each pass's sheet and video); on 2026-12-02 the folder was cut to the
latest video and sheet of each clip, the scripts being replaced by `gnome_clips.py`.

| Pass | The user's note | What changed |
|---|---|---|
| 1 | (first try) | a 16-frame run, legs by IK, arms by FK |
| 2 | feet closer together; the head bobbing as a foot lands | ankles 5.5 cm off centre (the rest pose stands at 12.9); a nod a moment after each footfall |
| 3 | "go ahead with the arms" | a real swing: elbow behind the body on the back swing, the fist to the chest in front |
| 4 | a longer stride | 40 cm on the ground a step (26 before), more time in the air |
| 5 | bend the joint between the toes and the foot, to push off the toes | the foot folds at the real toe joint, toes flat on the ground through the push |
| 6 | the front leg slightly straighter | knee 39 degrees at landing (51 before) |
| 7 | a red line from hip to foot: the knee bows in | each knee aims at a point far ahead of its own leg |
| 8, 9 | the front leg kicks out further; a red line showing the leg thrown out on a diagonal | thigh 57 and shin 33 degrees ahead of straight down at the kick (the line: about 60 and 34) |
| 10 | lands too flat; more on the heel | toes 24 degrees up at the heel strike, up from the kick onward |

The user's verdict after pass 10: "Looking good", then "Excellent work dude! how can we
progress?"

**What the test taught about the rig** (so it is not rediscovered):

- The body faces -Y; the `rig` object is turned 180 degrees about Z; legs by IK (`foot_ik`,
  `toe_ik`), arms by FK; no finger bones, so the hands stay open.
- The toe joint (the head of `DEF-toe`) is 0.038 m ahead of the ankle and 0.062 below it. The
  first five passes hinged the heel lift 5 cm ahead of it, which lifted the toes 3 cm off the
  ground through the push.
- The soles are 0.014 m below the model's origin.
- A knee follows the pelvis as it turns unless it is aimed: `thigh_parent.*["pole_vector"]`
  on, `["pole_parent"] = 0`, and `thigh_ik_target.*` placed by assigning the pose bone's
  `matrix`. Its `use_local_location` is off, so a hand-made local offset put it behind the
  body and the knees bent backward.
- "Straightness" (hip to ankle over the leg's length) hides the knee: 0.94 is still 32 degrees
  of bend. Past 1.0 Rigify stretches the leg; the build's limit is 0.985.
- How the foot rolls flat and how far the leg kicks were tied together through one slope in
  the swing's curve; changing the first stretched the leg for two frames. They are separate
  numbers now (`LAND_SPEED`).
- Half-frame poses are Bezier-interpolated between per-frame keys, so a measurement taken on
  a half frame is not the keyed function's value.

## 2. The build (2026-12-02)

The user's calls: "Go on first slice", "Ok for the script to be the source. We can adjust and
tune as we go", a side branch on my recommendation, "Idle idea sounds good". And one rule,
saved as standing feedback: "Players should see each other's characters emoting correctly.
Sitting when sitting, running when running, fishing hole fishing etc."

**Found first:** the game's `assets/models/characters/gnome/gnome.glb` was a still mesh (one
node, no skin, no animation), exported 2026-10-15, the day before the rig was made; nothing in
the client played animations.

### Blender side (`tools/blender/`)

| File | What it is |
|---|---|
| `rigify_keys.py` | Keys a Rigify rig from numbers given in the world's own terms (a turn as the body sees it, an ankle so many centimetres ahead), and keeps each clip in its own action on its own NLA track, which is how the glTF exporter is told there are several clips. |
| `gnome_clips.py` | The clips as numbers: the run exactly as tuned, and a first `idle` (3.2 s: one breath, the weight drifting from foot to foot, the head wandering). `CLIPS` lists them. |
| `anim_measure.py` | Reads a posed body: leg straightness and knee bend, the knee against the hip-to-ankle line, what touches the ground, an arm inside the trunk (ray-parity voting, since the trunk's mesh has holes where the limbs join). |
| `build_gnome_anims.py` | The build: checks every clip, exports the `.glb` (NLA tracks, deform bones only), reads it back, writes `gnome_anim.tres`, and with `--blend` a copy of the rig file with the clips in it. |
| `preview_gnome_anims.py` | Renders one clip to a contact sheet and a looping video. |

The build's checks, each a fault met while tuning: no leg straighter than 0.985 of its
length; the planted foot within 4 mm of the ground and never under it; a running knee within
8 mm of the hip-to-ankle line; arms clear of the body; each loop's end meeting its start; the
toe joint where the clips hinge the foot; the exported file holding exactly the listed clips
at their lengths. A failed check exits 1 and the game's model is left as it was (the export
is staged in a temp folder and moved into place only once read back).

Measured on the final build: 345,764 bytes, 35 joints, 1,666 triangles; `idle` 3.2 s, `run`
0.5333 s (17 keys, so the loop closes on its own first frame); two runs of the build give the
same bytes. The body's mesh data needed repairs the exporter used to warn about; they are
made in memory for the export. The exporter still warns that some vertices have more than
four bone influences (it keeps the four heaviest).

`gnome_anim.blend` is written beside the user's `gnome.blend`, whose SHA-1 is the same before
and after.

### Game side

- `scripts/race_animator.gd` (new): added under a model that came with clips. It finds the
  body the model rides (the nearest `CharacterBody3D` above it), measures its speed over the
  ground each physics tick, and plays `idle` or `run` with a 0.15 s blend; the run's rate is
  the body's speed over the clip's own ground speed, clamped to 0.6 to 2.2. A step of more
  than 4 m in one tick is a teleport and is ignored. It reads movement only, so neither
  `player.gd` nor `remote_player.gd` changed, and your own character and everyone else's
  animate the same way.
- `scripts/race_model.gd`: a race's entry may name its notes file (`anim`); `feet_y` and the
  clips come from it. The Gnome's hand-set `feet_y` (0.0, which sank the feet 1.4 cm) and its
  list of scaffold nodes to hide (the new export has none) are gone.
- `assets/models/characters/gnome/gnome_anim.tres`: a plain `Resource` whose metadata the
  build writes (`clips`, `feet_y`). A `.tres` and not a `.json` so it ships in an export with
  no filter to remember.

### Verified

- `tools/probe_race_animator.gd`, 22 checks, all pass: the notes and the model agree on the
  clips, lengths and loops; soles at y 0.000; the toes point the way the body moves and the
  left foot is on its left; standing plays `idle`; 5 m/s plays `run` at 2.10 (wanted 2.11);
  a crawl runs at 0.60; stopping returns to `idle`; a 75 m jump in one tick starts nothing.
- `tools/shot_race_model.gd` (new, windowed): the Gnome standing and running in the engine
  over a floor of 1 m squares; looked at, the same motion as the Blender previews, the right
  way round.
- All 22 project checks pass on the branch.
- `/code-review` (low): two nits, both fixed (the staged export; `run_rate` with no ground
  speed).

## 3. Flagged

- **Leg speed at the game's run speed.** The clip covers 2.37 m/s at its own rate and the
  game runs at 5 m/s, so it plays 2.11 times faster: about eight steps a second. That is what
  a 0.32 m leg at a human's run speed costs. The user has only seen the clip at its own
  rate. If it reads as frantic: cap the rate (the feet then slide a little) or author a
  bounding sprint with more time in the air.
- Past 2.2 times or under 0.6 times the clip's rate the feet slide (speed buffs past about
  5.2 m/s; heavy loads under about 1.4 m/s, where a walk clip is what is missing).
- A dead Gnome lies down and keeps breathing; a seated one stands; casting, swinging and
  jumping play no clip; strafing and backing up play the forward run.
- The idle has had no notes from the user.
- The other races are capsules. Whether they reuse this script's clips with per-race numbers
  is open (noted in `meshy_asset_pipeline.md`).

## 4. Next

- **Slice 2:** jump, sit, death, cast, a melee swing, tuned with the user as the run was.
  Jump, cast, swing and death need no wire change: peers already receive `PlayerJumped`,
  `CastStart` / `CastComplete` / `CastFail`, `Hit` / `Miss` with the attacker's id, and
  `EntityDied` (read in `protocol/src/world.rs`).
- **The pose relay**, for the user's rule. The server holds `is_sitting` (`handlers.rs`, the
  `Sit` and `Stand` arms) and never sends it; `EntitySpawn` and `Position` carry no pose;
  nothing carries swimming, fishing or emotes. Proposed: a pose per player decided from the
  server's own state, fanned to the players in view on change with a rate cap like the jump
  relay's, seeded for a late arrival, one value added per mechanic. A wire change. Open with
  the user: whether it rides the same bump as swimming's unshipped PD_W0033.

## 5. The long-stride run (the same afternoon)

The user, after seeing the first build's run at the game's speed: "i think we could double
the stride length, maybe adding a slide while both feet are off of the ground. Also the hand
movement is excessive at full speed."

**Why it looked wrong.** The tuned cycle covers 1.27 m a cycle. At 5 m/s that is 3.95 cycles
a second, eight steps a second, on a 0.32 m leg. Every preview the user had approved showed
the clip at its own rate (2.37 m/s). The flag in section 3 was this; the answer is theirs.

**What was built.**

- `gnome_clips.py` now has two `Gait`s sharing the footfall and the push. **`JOG`** is the
  ten-pass cycle, number for number (the build's checks give it the same results as before
  the split: straightest 0.963, knees within 5 mm, planted foot within 3 mm). **`RUN`** has
  a foot on the ground 0.17 of the cycle (the jog: 0.34), so 2.53 m a cycle and one part
  ground to two parts air; it is keyed over 32 frames so the foot's time on the ground has
  the same number of keys as the jog's, and the game plays it 2.11 times its keyed rate at
  5 m/s: a cycle every 0.51 s, about four steps a second.
- The run's swing goes through `RUN_PATH` (six points) with a spline: the foot trails behind
  while the other leg leads the glide, comes through under the hips while the other foot is
  on the ground, kicks out and holds (thigh 60, shin 30 degrees ahead of straight down: the
  pose the user drew), then is drawn back and down onto its heel.
- The body rises through each flight as a thrown thing does (`rise` 3.5 cm) and dips on the
  ground, the dip sized so the two meet without a corner.
- The arms swing about two thirds as far (20 back, 24 forward; the jog: 30 and 35), the
  elbow's range is narrower, and the hands trail less (`wrist_max` 8, was 14).
- `gnome_anim.tres` gives each gait `ground_speed` and `from_speed`. `RaceAnimator` picks the
  gait whose `from_speed` the body has reached (the run from 3.7 m/s), keeps the playing gait
  until the speed is clearly another's (0.3 m/s of slack), and seeks the new clip to the
  same share of its cycle, so the same foot stays forward.
- `preview_gnome_anims.py` renders a gait at the game's speed first (the run at 5 m/s, the
  jog at 3), then at half that, and `numbers` prints the tuning table.

**What tuning it found.** The first version stretched both legs past their length in the air
(straightness 1.03 trailing, 1.07 kicked out): the body rose 3.5 cm and the feet stayed at
the heights the path gave them. A foot in the air is carried by the body, so `run_swing` adds
the body's rise to the path. After that and two small pulls on the path the build passes:
straightest 0.981, knees within 4 mm, planted foot within 2 mm, arms clear.

**Verified.** The build's checks for all three clips; the probe, 30 of 30 (the new ones: the
run kept just under its starting speed by a body already running, the jog kept just under it
by a body jogging, the jog taking over 0.04 of a cycle from where the run was, 3 m/s jogging
at 1.27); `shot_race_model.gd` at 5 m/s (playing `run` at 2.11, a cycle every 0.506 s; both
feet off the ground in six of eight moments); all 22 project checks.

**Not judged by the user yet.** They have the video
(`F:\Projects\gnome_animation_test\run_long_stride_preview_v1.mp4`) and the in-engine strip.

**My own call, theirs to overrule:** keeping the tuned cycle as a jog for slow movement
instead of replacing it. A long glide played slowly (a loaded or snared Gnome) would float.

## 6. The run's head held steadier (`840265e`)

The user on the run's video: "I'm liking it. Lets reduce the amount of left/right rotation
the head has." Measured: the head turned 4.9 degrees each way per step in both gaits. Each
`Gait` now carries `head_turn`; the run's is 2.0 (measured 2.0 each way after the build), the
jog's stays 5.0 as tuned. Build checks, the probe (30 of 30) and the `gnome.blend` hash
unchanged. Sent: `run_long_stride_preview_v2.mp4` and a front-view still, before above and
after below (`head_turn_front_v1_top_v2_bottom.png`), both in
`F:\Projects\gnome_animation_test\`. The user then: "Looking great."

## 7. Backing up, the walk and the jump (`e201ea0`)

The user asked whether there was room for improvement. I listed seven things; they asked for a
to-do list of the animations (the To-Do entry, eleven items, main `b0cd1be`) and the order I
recommended: backing up, then one-shot clips with the jump, then the walk.

- **Backing up.** `RaceAnimator` settles the movement as a vector, not a speed, and compares
  it with the body's facing (`-Z` of the CharacterBody3D, which both kinds of body turn).
  More than 0.4 of the speed against the facing is backing up (until under 0.2): the gait
  plays at a negative rate. A strafe (none against the facing) stays forward.
- **One-shots.** `play_once(clip)`: a clip played over the movement, handed back with a blend
  as it nears its end. The jump: `jumped()` / `landed()` (a landing inside 0.1 s of the jump
  is the take-off frame's floor contact and ignored; any other floor contact outside a jump is
  ignored); `stop_actions()` for flight and death. `RaceModel.apply` now returns the animator.
  `player.gd` calls `jumped()` with the jump velocity and `landed()` when on the floor after
  `move_and_slide`; `remote_player.gd` at the hop's start and end (its body never leaves the
  ground: the hop is drawn on its visual).
- **The jump's clips.** `jump` (21 frames, 0.7 s: 7 m/s up under 20 m/s2, so on flat ground it
  ends as the feet touch): the push ends on the toes' front edge, the knees come up at the top,
  the legs reach down, arms out wide at the top. `fall` loops on the jump's last pose (feet
  paddle, arms flutter). `land`: the idle's stand sunk 6 cm with the trunk forward and arms
  in, rising into the idle's first pose (`key_idle` gained a `crouch`; at 0 it is the idle
  exactly). Landing while moving goes straight into the gait. The game moves the body; the
  clips key only the limbs.
- **The walk.** A foot always down (stance 0.62), highest over the planted foot, stride 0.30 m
  centred under the hip, upright (3 degrees), small arm swing; 0.73 m/s at its own rate. The
  jog takes over at 1.2 m/s; `GAIT_RATE_MIN` 0.6 to 0.5 so the jog at 1.2 does not slide.
  The stride, foot roll, trunk and arm numbers became per gait (`Gait.get`, defaults the
  running ones): the jog and run measure exactly as before.
- **Checks.** The build's `check_air` (legs, knee line, the take-off on the ground, arms, the
  fall's loop), `check_land` (feet down throughout) and two seams (jump into fall, land into
  idle: 0.0000 m). The walk's first table had the toes scuffing after toe-off and the stride
  behind the hip; fixed before the render. The jump's first sheet had a small tuck and
  forearms held level ("a tray"); tucked higher and elbows loosened. The preview shows the
  jump's clips as one jump on the game's arc. Probe 61 of 61 (backing up, strafing, a turned
  body, the walk, standing and running jumps, the fall, a jump cut short); all 22 project
  checks; the rig's hash unchanged.
- **Sent:** `jump_preview_v1.mp4`, `walk_preview_v1.mp4` (and sheets) in
  `F:\Projects\gnome_animation_test\`. No notes yet. Checklist section 2b, ten rows.
