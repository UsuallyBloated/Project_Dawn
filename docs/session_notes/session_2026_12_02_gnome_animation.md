# Session 2026-12-02: the Gnome is animated (idle and run)

The user asked on 2026-12-01: "Want to try your hand at animating the gnome model?" Two days,
two halves: a scratch test that tuned a run cycle with the user, then the real build that
puts it in the game.

Code is on `feat/gnome-animation` (client worktree `F:\Projects\Project_Dawn-anim`, commit
`255fcb5`, local, not pushed, nothing merged or exported). Client only: no server change,
nothing on the wire. The To-Do entry is "Character animation: the Gnome's clips, and a pose
relay so everyone sees them"; the checklist is `gnome_animation_checklist.md` (19 rows, on the
branch).

## 1. The scratch test (2026-12-01 and 12-02)

A run cycle keyed by a Blender Python script on a **copy** of the user's Rigify rig, rendered
to a looping video and a contact sheet each pass, the user answering with notes. Nothing in
either repo; the user's `gnome.blend` was never written (its timestamp was checked after
every pass). The passes are kept in `F:\Projects\gnome_animation_test\` (`poc_run.py` to
`poc_run_v10.py`, each pass's sheet and video).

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
