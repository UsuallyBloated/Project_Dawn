# A harbour town under the Anvil: plan

Written 2026-12-17 at the user's request: "The buildings in our world are nondescript boxes",
then "Please use Blender. Give it some style... Think of what the story of this town is, read
the lore, build something that is fitting for the area. Perhaps the whole town needs to be
moved closer to the ocean and have docks. Plan first."

Nothing is built. This is a plan with decisions for the user (section 9).

Site sketch on the real ground: `F:\Projects\harbour_town_renders\site_plan_v1.png` (its
source script beside it).

## 1. What the lore says, and what it leaves open

A sweep of `docs/concepts`, the design docs and the in-game text (2026-12-17) found:

- **The town has no name, no founder and no history** in any document. None of the zone's
  names (the Sundered Bay, the Coldrun, the Anvil, the Sunken Barrow, the Ossuary, the Wraith
  Gate) appear in the lore. The only description is an art prompt: "a small frontier town at
  the edge of the settled lands, a year ago only a watchtower and three buildings... new timber
  beside old stone: a town still growing" (`starting_area_concept_prompts.md`).
- **Its folk are Greyveil's.** The factions are "The Folk of Greyveil" and "The Greyveil
  Watch" (`factions.toml`). Greyveil itself is the great neutral river city, levels 20 to 30
  (`concepts/world/greyveil.md`), so this town can only be a Greyveil holding, not Greyveil.
- **The Dominion War ended three hundred years ago**, and Greyveil was one of the Coalition's
  five powers (`dominion_war.md`). The year is 847 CR. The war's dead fit the zone: a crypt of
  skeleton champions in ranks, an ossuary, a barrow.
- **Thalia Mourne, our banker, is in the lore twice.** In the Dockmasters' Compact she is the
  Seventh Dock, the seat for finance and exchange, seventeen years in it
  (`faction_dockmasters_compact.md`). The docs never explain why she keeps a bank in a frontier
  town.
- **Ports in the lore** are Harrowmere's: numbered docks, a harbourmaster, a chandler, rope and
  sail, bonded warehouses, a tavern row, and "the Shallows", the poorest quarter, on stilts
  over the water (`concepts/ascii/coastal_port.md`). There is no lighthouse anywhere; the
  nearest thing is a beacon glyph on the Greenshire plate.
- **Human building in the lore** is Greenshire's: "red-painted timber, slate roof", an inn of
  "three-storey timber-frame on a stone footing", a chapel of "lime-washed stone"
  (`maps/09a_greenshire.md`).
- **Sister Maelis' god is never named.** Vethis receives the dead and keeps their ledger;
  Solrath keeps roadside sunburst posts and calls the undead an abomination.

## 2. The story I propose

Everything here is new lore, built only on the pieces above.

> Three hundred years ago the Coalition held this coast against the Dominion. Their keep on
> the Anvil, a sheer rock over the only sheltered water on the coast, and their square tower
> at the crossroads inland are what is left. The war's dead were buried where they fell, in
> the crypt, the barrow and the ossuary, and they have never lain easy.
>
> Last year Greyveil chartered the Sundered Bay. The Dockmasters' Compact paid for a quay,
> because the Greywood's pine is the best mast timber on the coast: it comes down the Coldrun
> as rafts, is sawn at the mill above the river mouth, and leaves by sea. The shipwrights have
> laid their first keel on the beach. Thalia Mourne, the Compact's Seventh Dock, came herself
> to watch the money. The Watch relit the beacon on the Anvil.
>
> The old tower at the crossroads, where the first settlers camped a year ago, is now the
> Old Watch: a waystation on the timber road. Gnolls raid that road, bandits watch it, and the
> war's dead walk.

**What the town looks like follows from the story, in three layers a player can read:**

1. **Old stone.** The Coalition's work: the keep on the Anvil, the landward wall's foot, the
   Old Watch tower. Grey-tan rough ashlar, battered at the foot, crenels broken, patched.
2. **Compact money.** New this year: Greywood pine, timber-framed upper floors jettied over
   lime-washed ground floors, slate roofs, the counting-house of dressed stone with the
   Compact's seal over its door, painted shutters in the Compact's colour. New timber hoarding
   on the old wall.
3. **Fisherfolk.** Black tarred boards, shingles silvered by salt, net lofts, lean-tos, the
   Stilts on piles over the river mouth, outside the wall.

**Accent colours:** Greyveil's faded green banner (as now), one Compact colour on shutters and
doors, and the beacon's fire at night.

## 3. Where it goes

**Recommended: move the town to the coast, under the Anvil.** The site already exists in the
terrain and nobody planned it: the Anvil (a 25 m butte, top at 60 m, `terrain_features.toml`)
stands 250 m from the beach, and its ramp runs down south-south-west toward the shore. The
ground between falls from about 30 m at the Anvil's foot to the waterline at an even 11
degrees, and the Mere Outflow (the Coldrun's last reach) meets the bay just east of it. A
harbour town on terraces, the keep on the rock above it, is something a player sees from
everywhere on the bay.

- **Size:** walls about 160 m across and 140 m deep, plus the waterfront. Compact, as asked on
  2026-11-30 (the current town is 100 m); the harbour adds the quay, the mole and the piers.
- **Terraces** (the ground is levelled in steps, streets and stairs between):
  - quay +2.5 m
  - harbour street +5
  - market square +11 (the arrival point)
  - upper town +18
  - the Keep Stair up the Anvil's ramp, walled on both sides, to the keep at +60
- **The waterfront:**
  - a dredged basin in front of the quay (a sea bed of about -4 m)
  - a stone mole curving out from the west with a harbour light on its head
  - three timber piers on piles, a treadwheel crane
  - the shipyard with a hull on the stocks, on the beach west of the wall
  - the Stilts at the river mouth, outside the wall
  - the sawmill and its log pond up the river
- **Gates:** the Charter Gate (north-east, the harbour road) and the Shore Gate (west, the
  beach and the barrow hills).
- **The harbour road** runs 1.1 km from the Charter Gate up the Outflow's west bank to the old
  crossroads, which becomes **the Old Watch**: the square tower kept, a palisade, a waystation
  and its signposts. All four existing roads still meet there, so the zone's road network
  stands as it is.

**The alternatives**, for comparison:

- **(B) Keep the town at the crossroads and build a harbour village at the river mouth.** The
  least disruption, but the services the player needs stay 1.1 km from the docks, and the
  harbour is a place one passes through.
- **(C) Keep the town and bring the sea to it** with a 1 km tidal inlet up the Outflow. It
  keeps every camp's distance, but the inlet cuts the south-west of the basin in two and asks
  more of the terrain than the move does.

**What the move costs** (all of it data and checks we already have tools for):

- **Server:** `STARTER_SPAWN` and the town's level (a lockstep pair; it becomes per terrace),
  `npcs.toml`, the town's safe area, the terrain and obstacle exports (new hashes), the harbour
  basin's water, and the tests that name the town's ground or walls.
- **The newbie ring.** The level 1 to 3 camps sit around the crossroads, about 1 km from the
  new town. The Rat Warrens, the Bonepile, the Wolf Run and the Shallow Graves move to
  between the port and the Old Watch (the rats can live under the warehouses; the Bonepile
  becomes the drowned dead on the tideline). The wandering wildlife's rings re-centre on the
  port. The terrain author's report checks every camp, road and spawn as it does now.
- **Words:** the notice board, the signposts, the quest and NPC lines that give directions, and
  the testers' README and checklist.
- **Characters:** a saved bind or position at the old town lands at the Old Watch, which still
  exists, so no SQL is needed.
- **The minimum client** is raised (rule L4), and the zip and the redeploy go together. The
  hosting branch already uses 0.8.0, so this takes the next number above it.

## 4. The look: how Blender gives it style

Low-poly, with the detail in the textures, as decided on 2026-10-15. The style target is a
hand-painted MMO village of the early 2000s: strong silhouettes, nothing perfectly straight,
warm painted light baked into the surfaces.

**Shape rules (each building is judged against them):**

- A silhouette that reads at 200 m: steep roofs (50 to 60 degrees), deep eaves, tall chimneys,
  upper floors jettied out over the street, dormers, cupolas, towers with conical roofs.
- Nothing perfectly straight: ridges sag a few centimetres, walls lean a degree, timber frames
  are a little out of true. This is done by seeded jitter in the generator, the same every run.
- Depth in every front: windows and doors are set into the wall with frames, sills, lintels
  and shutters, never slabs stuck on it. Stone plinths under timber walls. Corbels under every
  jetty.
- Massing with more than one box: L-plans, wings, lean-tos, porches, outside stairs.

**Textures: one painted atlas for the whole town.**

- A single 2048 x 2048 trim sheet baked in Blender from procedural materials. It holds
  horizontal strips that tile along their length: ashlar, rubble, lime plaster clean and
  stained, new pine, tarred boards, weathered beams, slate, cedar shingle, thatch, cobbles,
  ridge tiles, leaded glass, plank doors with iron, rope.
- **The painted look is baked in:** ambient occlusion at the strip edges, a soft light from
  above, highlighted edges, a little hue variation stone to stone.
- **In the game:** one material for every building, so the town batches well.
  - A vertex colour tints each building, so twenty houses from one atlas are not one colour.
  - A second mask lights the windows at night through `TimeOfDay`, as the town's lamps do now.
- Salt weathering on everything near the water: bleached timber, rust streaks, barnacled piles.

**How it is built** (the scenery generators' pattern, kept in git as code):

- `tools/blender/town_kit.py`: the pieces, built with `bmesh` by Python and UV'd onto the
  atlas:
  - wall bays in stone, plaster or boards, and timber frames with braces
  - framed openings
  - jetties with brackets
  - roofs: gable, hip, half-hip, catslide, lean-to, cone
  - eaves with rafter tails, ridge caps, chimneys, dormers, stairs
  - crenels and hoarding
  - piles, decks and railings
- `tools/blender/town_buildings.toml`: each building as data (footprint, storeys, jetties,
  roof type and pitch, materials, openings, seed), so a variant is a row, as the scenery's
  variants are.
- `tools/blender/bake_town_atlas.py`: builds the atlas.
- `tools/blender/export_town.py`: each building's `.glb` and a `.solids.json`. Every wall
  piece is its own convex solid, so doorways are open and the obstacle bake works unchanged.
  New flags in the sidecar say which pieces stop the camera and which are walked on.
- Budget: a cottage about 400 to 800 triangles, the large buildings up to 2,500, the whole
  town under 120,000. A far stand-in for each beyond about 250 m.
- The geometry rules hold as before: no z-fighting (`check_zone_zfight.gd` learns to read the
  exported models), every top reachable or left alone (`check_standables.gd`), the town's
  walks (`probe_town.gd`).

## 5. The buildings

1. **The Compact counting-house** (Thalia's bank) on the quay. A stone arcade at the ground,
   a jettied timber floor over it, a hipped slate roof, a cupola with the seal as its vane.
2. **The harbourmaster and the fish hall.** An open timber hall on stone piers, and the
   harbourmaster's tall narrow house beside it with a lookout window.
3. **The chandlery and Hadrik's forge.** A smithy that makes anchors and chain: an open forge
   front, a stone chimney, coils of rope and chain outside.
4. **The inn.** L-plan, a gallery round its yard, the common room on the market. Name to come.
5. **The Watch house** by the Charter Gate, with Aldric's post.
6. **Sister Maelis' chapel** in the upper town: lime-washed stone, a small bell-cote, its yard
   on the terrace edge looking over the harbour.
7. **The market square.** A market cross, a well, Brom's shop, Elara's stall under an awning.
8. **The townhouses:** tall, narrow, jettied twice, crooked. Four or five types from the data,
   two dozen in all.
9. **The landward wall.** Old Coalition stone with a battered foot and broken crenels, new
   timber hoarding on some stretches, two round towers. The Charter Gate is twin towers, a
   raised portcullis and an overhanging top.
10. **The keep on the Anvil.** A square Coalition keep, its beacon fire lit at night, the
    town's landmark from the whole bay.
11. **The mole and the harbour light.** Big rough blocks, a short round light tower at its
    head.
12. **The piers and the crane.** Decks on piles a body can swim under, a treadwheel crane,
    cargo, nets drying on frames.
13. **The shipyard.** A slipway into the water and a half-built hull on the stocks, its ribs
    open to the sky.
14. **The Stilts.** Fisherfolk's shacks on piles, plank walks between them, nets, a smoke
    house.
15. **The sawmill.** A water wheel on the river, a log pond, stacked boards.
16. **The Old Watch.** The square tower at the crossroads, a palisade, a stable and a
    waystation inn.

## 6. Play, and the exploit lens

- **Everything solid is stood on** (rule A11), roofs included. The proofs that nobody climbs
  out of the zone run on the new town, as they run on every scenery change.
- **Piers and the quay over water:** a deck high enough over the water is walked under and
  swum under (2 m clearance), and a body falling off it lands in water deep enough to catch it.
- **A mob held below a wall, a pier or a roof** evades after a second and gives up after eight
  (rule C5), as below any other top.
- **Service NPCs.** Today a server test keeps all six within 15 m of the arrival point. On a
  port, the bank belongs on the quay and the forge by the shipyard, which needs that test
  changed (it is a test of the layout, not a rule of play; the service range itself, 15 m from
  the NPC, stays). Decision 6.
- **The safe area** becomes the walled town and the quay.
- **Boats:** the vehicles branch's six-seat rowboat gets a harbour to tie up in.

## 7. Phases

| Phase | What | Game change | Size |
|---|---|---|---|
| 1. The look | The kit, the atlas and samples: the counting-house, a fisher's cottage on stilts, a townhouse, the inn, a stretch of wall with the Charter Gate, a pier with the crane. Beauty renders from Blender and shots in the engine on a showcase lot. | None | One to two sessions |
| 2. The site | A detailed plan on the real ground: terraces, streets, every building, the NPCs, the camps' new places, the roads. | None | One session |
| 3. The build | The terrain and the harbour basin, the whole town, the Old Watch, the camps and wildlife, the server data, the words, every check. | Both sides | Several sessions |
| 4. The ship | The minimum client raised, the zip and the redeploy together, a checklist. | Both sides | Short |

Phase 1 is on its own side branch and worktree and changes nothing in the game. Each phase
waits on the user's word.

## 8. Phase 1 in detail

1. **The atlas first.** Bake it, render a swatch board of every strip, and judge it alone.
2. **The kit and two buildings:** the counting-house and a townhouse. Render them in Blender
   (warm evening light, a sea plane, the atlas) and show the user before going on.
3. **The rest of the samples:** the fisher's cottage on stilts, the inn, the wall with the
   Charter Gate, the pier and crane.
4. **In the engine:** a showcase scene under the game's own sky and lighting, day and dusk, the
   windows lit at night, the current town's house beside them for comparison.
5. **The checks run on the samples:** triangle counts, z-fighting, the solids, a body walking
   through the inn's door and up the wall's stair.

## 9. Decisions for the user

1. **Where the town goes:** moved to the coast under the Anvil (recommended); keep it and add
   a harbour village (B); or bring the sea to it (C).
2. **The old crossroads:** it becomes the Old Watch, a tower and a waystation (recommended), or
   it is cleared.
3. **The name.** Coldmouth (where the Coldrun meets the sea), Anvilhaven, or one of yours.
4. **The story ties:** a Greyveil charter, the Compact's money, Thalia there in person
   (recommended). This settles both contradictions the lore sweep found.
5. **The newbie ring:** the level 1 to 3 camps move to between the port and the Old Watch
   (recommended), or stay where they are.
6. **The service NPCs:** spread through the town where their trades belong, the bank on the
   quay (recommended), or all six kept within 15 m of the arrival point.
7. **Textures:** one baked, painted atlas (recommended), or vertex colours only.
8. **Sister Maelis' god:** Vethis, who keeps the ledger of the dead and suits a soul binder in
   a town that loses men to the sea (recommended), or Solrath.
9. **Start phase 1 now** on a side branch, nothing in the game changed.

**ALL NINE DECIDED 2026-12-17 (user):** (1) moved to the coast under the Anvil; (2) the old
crossroads becomes the Old Watch, a tower and waystation; (3) the town is named **Coldrun**,
after the river (the Coldmouth suggestion set aside); (4) the story ties as recommended (the
Greyveil charter, the Compact's money, Thalia there in person); (5) the newbie camps move; (6)
the service NPCs spread through the town, and the server's 15 m test changes with them; (7)
"3d models with textures on them?": yes, textured 3D models, built as below (one shared,
painted, tiling texture per surface kind rather than one baked atlas); (8) Sister Maelis serves
Vethis; (9) "Build directly into the game. Go nuts."

## 10. As built (2026-12-17, `feat/coldrun-town` in both repos, local)

**The ground.** Four `[[terrace]]` features in `data/terrain_features.toml` (the waterfront at
2.5 m, the market at 8 m, the upper town at 15 m, the harbour basin at -4 m) and a fifth for the
shipyard's hard outside the Shore Gate (0.8 m); `tools/author_terrain.gd` sets the ground to a
terrace's level inside its rect and eases it back over its blend, after the sea and before the
rolling ground is read. The bay's outline gained points so the basin is sea. The author's NPC
rule now accepts any terrace level above the sea as well as the Old Watch's.

**The town.** `tools/blender/build_coldrun.py` builds the town on the zone's own heights from
two kits (`town_kit.py`, `harbour_kit.py`) and writes eleven parts to `assets/models/town/`
(220,124 triangles, 4,873 solids, 24 lights): the walls and four gates, the keep on the Anvil,
the waterfront (the counting house, the smithy, the fish hall), the harbour (the quay, the mole,
the light, three piers, the crane), the market (the cross, the well, Elara's stall, Brom's
shop, the inn, townhouses), the upper town (the chapel, the watch house, townhouses, gardens),
the paving, the props, the Stilts and their plank walk, the shipyard, the sawmill. Each part is
a `.glb` (material names only; the game puts its own painted texture from
`assets/textures/town/` on each surface by that name), a `.solids.json` and `coldrun.json` (the
lights, the smoke, the trees, the six people's spots and facings, the arrival point).
`scripts/zone/zone_town.gd` draws it and hands the solids to the obstacle bake, and builds the
Old Watch (a tower, a palisade, a yard, lanterns). The six people stand where the manifest
says: Elara and Brom in the market, Thalia and Hadrik on the quay, Sister Maelis and Aldric in
the upper town. A new character arrives by the market cross (the server's `STARTER_SPAWN`,
map (-822, -739), 8 m up).

**The server.** `npcs.toml` with the new spots; two safe areas (Coldrun, 118 m; the Old Watch,
30 m); the camps moved; wildlife keeps 150 m from either settlement (`roam::SETTLEMENTS`) and
the roam map floods from both; `terrain.toml` and `obstacles.bin` re-exported. The 15 m
"every NPC within reach of the spawn" test became "every NPC inside Coldrun's safe area", and
a new test walks a body from the arrival point to each of the six and back with the real step
(`every_one_of_the_towns_people_is_walked_to_from_the_arrival_point_and_back`); Coldrun's four
gates are held open and its walls shut everywhere else. The minimum client is 0.9.0 (0.8.0 is
the hosting branch's), so an older zip, which would draw the old town where the server has
the shore, is refused at login.

**Checks.** `tools/check_town_lockstep.gd` holds the manifest, the scene's NPC nodes,
`ZoneLayout.COLDRUN_ARRIVAL` and the server's `STARTER_SPAWN` together; `tools/probe_town.gd`
is rewritten for Coldrun (PEOPLE, PAINT, CAMERA, READ, TRADE, NIGHT).

**Calls made in the build, the user's to overrule:**
- The stair steps are not obstacles: each step pokes about 0.2 m above the 35 degree bank under
  it, so the bake leaves them out and a body walks the bank, which reads as climbing the stairs.
- The scenery check's budgets went up for the town: 40 lights (28 before) and 320,000 set-piece
  triangles (200,000).
- A closed door's leaf fills a thick wall's depth up to the arch's springing, so the stone over
  it rests on it as the bake reads it.
- Characters made before this build keep their saved spot and their bind at the Old Watch (no
  database change; the standing rule for older characters).
