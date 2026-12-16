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

## Left (the user's word first)

- The ship: the minimum client to 0.7.0 on both sides with its test, both branches merged, the
  zip and the redeploy together (no migration; the boot line's new terrain and obstacle hashes,
  `floor -60` and the `water` line with the sea); a look at saved positions inside the sea's
  outline before the stop. The door plan of 2026-12-12 freezes the build at `31b9238`; the
  Coldrun already shipped past it on the user's word, and the coast would too.
- Slice 2 (Fable): the horizon's look (from high up the plain horizon shows its edges), the swell,
  the surf.
- For the vehicles session: a boat or a flier over the open sea is not fatigued by this code (WoW
  says a flier is).
