# Session 2026-12-17: Coldrun, the town moved to the coast

Opus 5.5. Built on `feat/coldrun-town` in both repos (worktrees `F:\Projects\Project_Dawn-harbour`
and `F:\Projects\server-harbour`), committed locally, not pushed, merged, exported or deployed.

## What the user asked

"The buildings in our world are nondescript boxes. Can you build some sample buildings that are
more interesting than our current town items? Walls included." Then: "Please use Blender Give
it some style ... Think of what the story of this town is, read the lore, build something that
is fitting for the area. Perhaps the whole town needs to be moved closer to the ocean and have
docks. Plan first. Try to impress me!" The plan went out as `docs/design/harbour_town_plan.md`
(73e5098), and phase 1, the look (painted textures, the Blender kit, sample renders), as
4ccada7. On the plan's nine decisions the user answered: the coast under the Anvil; the old
crossroads as the Old Watch; the name **Coldrun**; the story ties, the newbie camps, the NPCs
spread and Sister Maelis serving Vethis all as recommended; "3d models with textures on them?
Im not sure what youre asking"; and "Build directly into the game. Go nuts."

Decision 7, answered plainly: yes. The town is textured 3D models. Each surface kind (ashlar,
plaster, timber, slate, cobble and so on, 24 of them) is one painted, tiling picture shared by
every building, rather than one baked atlas per building; the models carry the surface's name
and the game puts the picture on.

## What was built

The plan's section 10 is the full as-built account. In short:

- **The ground:** terraces in the terrain author (the quay 2.5 m, the market 8 m, the upper town
  15 m, the harbour basin -4 m, the shipyard's hard 0.8 m), the bay's outline widened over the
  basin. The author's NPC rule accepts any terrace level.
- **The town:** `tools/blender/build_coldrun.py` on two kits, eleven parts in
  `assets/models/town/` (220,124 triangles, 4,873 solids, 24 lights), drawn by
  `scripts/zone/zone_town.gd`, which also builds the Old Watch. The town's trees are planted
  from the scenery models (`ZoneFlora._stand_town_trees`).
- **People and words:** the six NPCs moved (world.tscn and `npcs.toml`); dialogue, quests, the
  medal's text, the notice board and signposts rewritten for Coldrun and the Old Watch.
- **The server:** the starter spawn and `ARRIVAL_LEVEL`, two safe areas, the camps, wildlife clear
  of both settlements (`roam::SETTLEMENTS`), the tests (the walk to every NPC and back, the gates
  and walls), a character with no saved position loads at the spawn, minimum client 0.9.0.
- **Checks:** `tools/check_town_lockstep.gd` (new, in `check_all.ps1`), `probe_town.gd` rewritten,
  `probe_zone_world_loads.gd` arriving in the market, `shoot_zone.gd` gained eight `coldrun_*`
  and `old_watch*` viewpoints.

## Found on the way

- **Every Coldrun surface was grey in the game.** Blender's glTF export with
  `export_materials="PLACEHOLDER"` writes no materials at all, names included, so
  `ZoneTown._material_for` got an empty name and fell back to a flat colour; the renders from
  Blender looked right because Blender has its own materials. Now exported by name with no
  images; `probe_town.gd`'s PAINT row fails on a bare surface.
- **The chapel's closed door was a floor nobody could stand on**: the leaf behind the painted
  door stood to the arch's crown, inside the stones over it. It now stops at the arch's
  springing and fills a thick wall's depth, so the stone over the door rests on it.
- **The shipyard stood in the sea** (the beach there is under water): a terrace raises its hard.
- **Two cottages on the Stilts could not be reached**: planks from the walk to their decks.
- **The Old Watch palisade's tops were flush** (z-fighting): alternate stakes 8 cm taller.

## Calls made, the user's to overrule

- The stair steps are not obstacles: each pokes about 0.2 m above the 35 degree bank under it,
  so the bake leaves them out and a body walks the bank.
- The scenery check's budgets: 40 lights (28) and 320,000 set-piece triangles (200,000).
- Characters made before this build keep their saved spot and their bind at the Old Watch.

## Verification

- Client: all 27 checks in `check_all.ps1 -ServerRoot F:\Projects\server-harbour`, every probe.
- Server: fmt, clippy, 586 unit and 226 world tests on the final obstacle file.
- Renders: `F:\Projects\harbour_town_renders\coldrun_v2\` (noon, late afternoon, night).

## Shipped (2026-12-17, evening)

The user: "Go ahead! Give me the redeploy command (as you always do) when you're all done and
ready."

- **Merged and pushed:** neither deploy branch had moved, so both fast-forwarded to
  `feat/coldrun-town` and were pushed by name: server `9a5023a`, client `ff5145b`. Then the
  testers' sheet was rewritten for Coldrun (rows 3 to 6, 17, 19, 20, 24, 28g; new 4b, 28k and
  28l): client `00daaf6`, pushed.
- **Verified on the deploy checkouts:** fmt and clippy clean; 586 unit and 226 world tests; all
  27 client checks (after a `--import`, which the fast-forward's new models needed).
- **The export** from the main checkout (clean and pushed), `--export-release`, `[BuildStamp]
  stamped 00daaf6 (2026-12-17T22:21:56)`, no error. The DLL is unchanged (no wire change).
- **The zip** `builds/ProjectDawn-alpha-00daaf6.zip` (51,893,059 bytes: the exe, the console exe,
  the DLL, the README and the checklist). Unpacked, a 300-frame headless boot exits clean, and
  `check_wire_layer`, `probe_town`, `probe_zone_world_loads` and `check_zone_scenery` pass from
  inside it.
- **Rehearsed** on a copy of the dev database: `build="9a5023a" min_client=0.9.0 dev_cmds=false
  roamers=on terrain=400x400 cells of 10 m, floor -60, hash 842fd9fb6caf`, `obstacles=48423
  prisms (33683 walk, 36026 sight), hash e0ef54aed177`, `wandering wildlife roamers=on slots=78
  animals=96`, `ledger check mismatches=0`.

## Deployed

2026-12-17 22:52 UTC, by the user. R720 boot line `build="9a5023a" min_client=0.9.0
dev_cmds=false roamers=on`, terrain hash `842fd9fb6caf`, obstacles 48,423 prisms, hash
`e0ef54aed177`, `wandering wildlife roamers=on slots=78 animals=96`, 4 corpses loaded, the stop
clean (`saved=0 unsaved=0`), `ledger check mismatches=0`. The zip to send is `00daaf6`.

## Left

The zip to every tester. Then `coldrun_town_checklist.md`. The planner regenerated
and republished. `feat/public-hosting` takes the deploy branch in again and moves its own
minimum above 0.9.0.

## After the first look: flush faces, stacked cargo, the streets

The user, on the deployed build, with two screenshots (crates and barrels sunk into each other;
flicker at the corner of a half-timbered house): "look for instances of stacked polygons and
geometry ... the ground tiling is extremely repetitive. If you are designing this yourself, can
you just design a code that designs a pattern that doesnt repeat as often? There is also
Z-fighting at the corners of the houses". Built on `feat/coldrun-town`, local, not shipped.

- **A check in the build** (`tools/blender/zfight.py`, called by `build_coldrun.py` before it
  exports, the rules of `check_zone_zfight.gd`): FLUSH (two faces of different pieces in one
  plane, overlapping where they are seen), GROUND (a face lying in the ground), STACKED (a loose
  object, marked by the kit's `Builder.loose()`, more than 3 cm inside another solid, by
  separating axes over both pieces' faces). Any hit and nothing is exported. Its first run found
  **5,172 flush faces**; it reads 0, and 0 stacked. With the cargo spacing removed it finds 139
  stacked, so it catches the screenshot's case.
- **What the flush faces were:** the half-timber frame's end studs, plates and rail flush with
  the wall's ends, top and each other (the corner flicker); the gable starting 1 cm inside the
  storey wall; window and door surrounds, plinths, string courses and voussoirs sunk into the
  wall where they shared its planes; jetty beams and joists; the counting house's ceiling and
  pilasters; quay and keep steps built as one stack; the crane's treads; pier piles; ship ribs;
  the Stilts' plank walk. Each piece now stands proud of the wall it sits on, or ends short.
- **Found on the way:** the shop and inn signs and the wall lanterns were built inside their
  buildings (the kit took a side frame's outward axis as -y; it is +y).
- **Cargo:** `cargo()` placed crates and barrels at random with no test; it now places them by
  footprint with a 4 cm gap, and stacks a smaller crate on a crate about a third of the time. A
  barrel by the smithy sat in a coil of rope; moved.
- **The streets** (`assets/materials/town_cobble.gdshader`, put on the "cobble" surfaces by
  `ZoneTown._material_for`): the stones are laid in world space, a jittered Voronoi grid of
  0.21 m stones with rounded corners, each stone's colour, shade and grain from a hash of its
  cell, over broad noise for damp, dirt and wear and a slow warp that bends the rows, so no
  stretch of street matches another. The joints are filtered by `fwidth` of the joint distance
  (no shimmer or rings), the stones fade into their average only where one is smaller than a
  pixel, and the normal comes from the stone's shape (no screen derivatives). The painted
  cobble texture stays on a slab's edges. Three faults found by looking: colours written as
  linear (the street came out white); a blur by the pixel's size (rings round the viewer); and
  a stone size that varied with position (the whole kilometre-sized coordinate scaled with it,
  so the pattern spiralled round the world's origin).
  `probe_town.gd`'s PAINT row now also holds the streets to the shader.
- **Not changed:** the quay's "dressed" flagstone apron and the terrain's own paint keep their
  tiling textures.

Rebuilt (byte-identical across two runs; 219,244 triangles, 4,837 solids), imported, obstacles
re-exported to both worktrees: **48,389 prisms (33,649 walk, 36,008 sight), hash
`3b903a5d6776`** (was `e0ef54aed177`), so this needs a server redeploy with the zip; no wire
change, no migration. **The minimum client is 0.9.1 on both sides** (rule L4: a 0.9.0 build
draws the crates where the server no longer stands them), test
`the_compiled_minimum_is_above_the_first_coldrun_build`, the login test turning 0.9.0 away. All 27 client checks against
`server-harbour`, `probe_town` and `probe_zone_world_loads`; server 586 unit and 226 world tests
on the new obstacle file. Renders: `F:\Projects\terrain_sample_renders\coldrun_fixes_v7\`.
Checklist section 5b (7 rows).

### Shipped (2026-12-18)

The user: "go ahead". The minimum client went to 0.9.1 first (rule L4). Both deploy branches
fast-forwarded and pushed: server `d8456b8`, client `59cc762`, then the testers' row 28m
(`7f5e7d3`). All 27 checks on the main checkout after a `--import`; the export stamped `7f5e7d3`,
release; the zip `builds/ProjectDawn-alpha-7f5e7d3.zip` (52,069,602 bytes, forward-slash paths),
unpacked: a clean headless boot, `check_wire_layer`, `probe_town` and `check_zone_scenery` pass.
Rehearsal on a copy of the dev database: `build="d8456b8" min_client=0.9.1 dev_cmds=false`,
`wandering wildlife roamers=on slots=78 animals=96`, `ledger check mismatches=0`. Left: the
redeploy and the zip to every tester in the same hour (from the first start `00daaf6` is refused).
