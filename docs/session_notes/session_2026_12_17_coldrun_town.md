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

## Left

The ship, on the user's word: merge both branches, the zip and the redeploy in the same hour
(boot line `min_client=0.9.0`, terrain hash `842fd9fb6caf`, obstacles 48,423 prisms, hash
`e0ef54aed177`, no migration); the planner regenerated and republished; then
`coldrun_town_checklist.md`. `feat/public-hosting` takes the deploy branch in again and moves its
own minimum above 0.9.0.
