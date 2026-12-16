# Session 2026-12-15: the coast and ocean (slices 1, 3 and 4)

The user: "We need a coastline! and an ocean!", then, on the design's nine decisions, "yes to
all nine, go with your recommendations. Begin with the Opus work, please." Built that night,
unattended, on `feat/coast` in both repos (client `F:\Projects\Project_Dawn-terrain`, server
`F:\Projects\server-terrain`), every commit local: nothing pushed, merged, exported or
deployed. The design is `docs/design/coast_and_ocean.md` (its section 9 is the as-built
account), the plan `docs/design/plan_coast_and_ocean_opus.md`; slice 2, the horizon's look, the
swell and the surf, is Fable's (`handoff_coast_look_fable.md`).

Earlier the same day: the Coldrun build merged, pushed and exported (deploy branches server
`0115779`, client `6d5fabb`, zip `ProjectDawn-alpha-6d5fabb.zip`, minimum client 0.6.0), the
redeploy waiting on the user; recorded in `session_2026_12_11_stand_on_everything.md` §16.

## Commits

| Repo | Commit | What |
|---|---|---|
| server | `a439e3a` | The sea on the server (a level over an outline, an open sea inside it), the Mere Outflow ending in it, the floor at -60, the zone proofs taught the sea |
| server | `10874b1` | The sea's closure test; two end-to-end tests on the real coast |
| server | `1e47fb6` | Slice 3: fatigue in the open sea (PD_W0034) |
| server | `f69a48b` | Slice 4: the obstacle file with the beach's pieces |
| client | `4edc881` | Slice 1: the Sundered Bay, the floor at -60, the Mere Outflow, the sea drawn, probe_sea, rules A5 and A7 |
| client | `8127388` | Slice 3: the breath bar reads Fatigue in the open sea; rule A8 |
| client | `73d09da` | Slice 4: the sand, the wreck, the boats, the driftwood; the design's as-built; `coast_and_ocean_checklist.md` |

## What exists (detail in the design's section 9)

- **The ground:** the bay shaped by the terrain author from a `[[sea]]` in
  `data/terrain_features.toml` (a beach shelving to 15 m, 16.5 m at most short of the open sea,
  36 m at the deepest), land within 250 m eased to dunes (scarp and butte relief kept), the
  floor at -60 on both sides (the author, the Floor plane, `TerrainMesh.FLOOR_Y`, the server's
  `floor_y`); no land height moved. Terrain hash `df745666aac0` on the branch.
- **The water:** a sea on both sides (`[[sea]]` in `waters.toml`, `ZoneLayout.SEAS`), the water
  outline the bay grown 45 m so the water never ends in mid-air; the Mere Outflow from the Town
  Mere to the bay; the bay's surface and a plain horizon drawn.
- **Fatigue:** a swimmer past the open sea line drains its bar with its head out, refills inside
  the line, drowns by the usual numbers; Enduring Breath does not cover it; `BreathUpdate` gains
  a trailing `fatigue` flag (PD_W0034: the vehicles branch took the same number, so whichever
  merges second takes PD_W0035); the bar reads `Fatigue`.
- **The beach:** sand painted inside the outline, nothing planted on it, a beached wreck, three
  upturned boats, fourteen driftwood logs. Obstacles 44,308 prisms, hash `d873ae0a3e32`.

## Tests and checks

- Server: 586 unit and 226 world tests, fmt and clippy clean. New: four `Sea` unit tests, the
  sea's closure test (a planted pulled-in outline vertex fails it), `nobody_swims_off_the_plate`
  (fails with the swimming branch's plate hold removed), the western-headland way-out plant,
  four fatigue unit tests (three planted faults caught), and `tests/world/sea.rs` (a walker into
  the bay to the corpse on the floor; a mob held at the waterline; a swimmer fatigued in the open
  sea, all failing on a server with the sea or the drain switched off).
- Client: all 26 checks against `server-terrain`; probes `probe_sea` (new), the world-loads,
  swimming, river, river-foam, plate-edge, obstacle-walk, town and breath-bar probes. The terrain
  author's report is clean (165 outer cells reached, all in the open sea; none on land).
- Renders: `F:/Projects/terrain_sample_renders/coast_v1` and `coast_v2`.
- An hour of the `walk` and `mob_chase` fuzz targets in WSL on `f69a48b`, eleven forks each:
  5.48 million walks and 3.09 million chases, no crash, timeout or out-of-memory, no artifact.

## Found on the way

- **The client's ground lookup clamped at 0**, the old floor: `TerrainMesh.height_at` read the
  bay as dry ground at 0, so the scenery, the camera's underwater test and the probes saw no sea.
  It reads `FLOOR_Y` now, held equal to the Floor plane by the terrain lockstep check.
- **The body spawned at the origin** with no zone entry, inside the town's rise; with the floor
  at 0 it stood on the Floor plane, with the floor at -60 it fell. It spawns at the town's height.
- **`shoot_zone.gd` measured heights from the ground only**, so a shot "1 m up" over the sea was
  25 m under it; heights are measured from a water's surface where there is one.
- **The paint needs an import:** the game draws the imported copy of `zone_paint.png`, so after
  the author repaints, run `godot --headless --path . --import` before rendering (and delete the
  two `docs/schedule_visualizer/*.png.import` files it makes).
- **The WSL fuzz binaries now abort at start-up** on an AddressSanitizer one-definition-rule
  report about SQLite's C code (`aiOff` in `sqlite3.c`, linked twice); run them with
  `ASAN_OPTIONS=detect_odr_violation=0`, the hint ASan gives. Not a find in our code.

## Shipped (2026-12-16)

The user, in the morning: "Push then ship."

- **The records pushed first** (client `287a97d`).
- **The minimum client to 0.7.0** on both sides (server `30c4783`, client `95737ca`):
  `config::MIN_CLIENT_VERSION` with its paragraph and the test
  `the_compiled_minimum_is_above_the_last_build_without_the_sea`; the login test turns 0.6.0
  away; `NetProtocol.CLIENT_VERSION`. The testers' README gains the coast (where the beach is,
  what the open sea does, the previous build refused) and their checklist rows 28g to 28i.
- **The deploy branch's records merged into `feat/coast`** (client), then both deploy branches
  fast-forwarded to it and pushed by name: server `30c4783`, client `25ada02`.
- **Found by the checks on the deploy checkout: `check_water_lockstep.gd` could not read a CRLF
  server file.** The main server checkout holds `waters.toml` with CRLF line ends (git's
  autocrlf), and the sea parser looked for `]` and a bare newline after an outline, so it read
  the Sundered Bay as having no outline and failed. The feature worktree had passed because its
  copy was written with LF. The file is normalised at read (client `25ada02`); a CRLF and an LF
  copy both pass.
- **Verified on the deploy checkouts:** fmt and clippy clean; the whole server workspace (587
  unit, 226 world, 5 auth, 5 persistence, 3 ledger, the migration and protocol suites); all 26
  client checks against `F:\Projects\server`.
- **The DLL rebuilt** from the deploy server for PD_W0034: `76602e72` (was `7852c56e`).
- **The export** from the main checkout (clean, pushed and imported), `--export-release`,
  `[BuildStamp] stamped 25ada02`, no error. The `debug.log` header reads `Build 25ada02 | branch
  fix/xp-leveling-overflow | exported 2026-12-16T18:00:00 UTC | gdext 76602e72 (4557312 bytes)`.
- **The zip** `builds/ProjectDawn-alpha-25ada02.zip` (43,158,188 bytes: the exe, the console
  exe, the DLL, the README and the checklist), built with Python's zipfile. Unpacked, a 300-frame
  headless boot exits 0 with no error, and `check_wire_layer`, `probe_sea` and
  `check_water_lockstep` pass from inside it (`probe_breath_bar` passed from the export, 27
  checks).
- **Rehearsed** on a copy of the dev database: `build="30c4783" ... min_client=0.7.0
  dev_cmds=false rate_limit=true roamers=on terrain=400x400 cells of 10 m, floor -60, hash
  df745666aac0 obstacles=44308 prisms (31040 walk, 32248 sight), hash d873ae0a3e32`; `water
  waters=4 (Scar Tarn, Coldrun Mere, the Meeting Pool, the Town Mere) rivers=6 (the Eastrun, the
  Coldrun, the Merebeck, the Tarnrun, the Lower Coldrun, the Mere Outflow) seas=1 (the Sundered
  Bay)`; `wandering wildlife ... roam_map_share=50.5%`; `ledger check mismatches=0`.
- **Saved positions inside the sea:** nothing to do. A login stands a body on the ground as it
  is now and, over water, at its saved height held between the bed and the surface
  (`tick/session.rs`), so a character saved where the bay now is comes back afloat and swims
  ashore; the open sea was mountains nobody could walk to, so only a GM could be saved there.
- **The wire id:** the coast ships with PD_W0034. The vehicles branch (`feat/player-flight`)
  took the same number, so it moves to PD_W0035 at its merge.

## Deployed (2026-12-16)

- **On the R720 at 18:52 UTC**, the user's redeploy, nobody online at the stop (`saved=0
  unsaved=0`). Boot line: `build="30c4783" min_client=0.7.0 dev_cmds=false rate_limit=false
  roamers=on terrain=400x400 cells of 10 m, floor -60, hash df745666aac0 obstacles=44308 prisms
  (31040 walk, 32248 sight), hash d873ae0a3e32`; then `water waters=4 (Scar Tarn, Coldrun Mere,
  the Meeting Pool, the Town Mere) rivers=6 (the Eastrun, the Coldrun, the Merebeck, the Tarnrun,
  the Lower Coldrun, the Mere Outflow) seas=1 (the Sundered Bay)`, `wandering wildlife ...
  roam_map_share=50.5%`, `loaded persisted corpses count=4`, `ledger swept carried=234
  deleted=234`, `ledger check mismatches=0`. The two warnings as before: the host's `.env` asks
  for minimum client 0.1.0 (overruled) and `PD_NO_RATE_LIMIT=1`.
- **Before it, the coast zip was played on the old server for 23 minutes** (18:16 to 18:39 UTC).
  The R720 still ran `0115779`, whose minimum client, 0.6.0, let the 0.7.0 zip in. Reported as
  "drowned while swimming; the corpse floats far above the water; flying, I cannot go lower, and
  Shift only bounces". The journal, read over SSH from the dev box, told it differently: that
  server knew no sea and still had the old mountains where the zip draws the bay, so it walked
  the character over them while the zip drew it swimming. Three deaths, all falls: 22 m at the
  Great Tor (59 damage; that corpse holds the starter kit), 18 m near the town (40), and 18 m on
  those mountains in the south-west (38), the one taken for a drowning. Its corpse lay on the
  mountains about 380 m up, and the server held the flier above them: Shift bounced because the
  zip let the body dive toward its sea and the server put it back. The restart re-placed all four
  corpses on the ground as it is now (`tick/mod.rs`, "Re-placed at load").
- **The gap it shows:** nothing refuses a new zip on an old server. The minimum client turns away
  only zips older than the server; a newer zip on an older server plays on ground that does not
  match. A fix would have the server send its ground's hash at login and the client refuse a
  mismatch (a wire change). Not built, and not on the To-Do (offered to the user).
- **The first check when play looks wrong after an export:** the boot line's obstacles hash
  against the `ZoneObstacles: N prisms, hash ...` line of the client's `debug.log`. The journal can
  be read from the dev box without a prompt: `ssh -o BatchMode=yes wrightt@100.93.108.112
  "journalctl -u projectdawn ..."`.
- **The records:** the deploy line under the coast's To-Do entry; the planner regenerated and both
  of its pages updated (the week-by-week page, which `tools/schedule_detail.py` now gives the
  artifact host's `claude:search` description, and the visualizer's `schedule.json`, whose live
  copy was a day behind); the Trello board read and found in step (0 writes).

## Left

- The zip `25ada02` to every tester (`6d5fabb` is refused at login since the restart), then
  `coast_and_ocean_checklist.md`.
- Slice 2 (Fable): the horizon's look (from high up the plain horizon shows its edges), the swell,
  the surf, after the flying system. Since 2026-12-16 also the user's note from play, "The water
  pattern is repetitive and looks tiled. please make this look better from a distance." (item 6
  of the handoff: the ripples are five fixed sine trains at one strength everywhere, never faded
  with distance, so they repeat across the sea and alias into bands toward the horizon).
- For the vehicles session: PD_W0035, and a boat or a flier over the open sea is not fatigued by
  this code (WoW says a flier is).
- `feat/public-hosting` merges the deploy branch in again (its convention).
