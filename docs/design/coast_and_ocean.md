# A coastline and an ocean

**Status: designed 2026-12-15; all nine decisions DECIDED the same day (user: "yes to all
nine, go with your recommendations"), each as recommended; the Opus build started that night.**
The user, 2026-12-15: "We need a coastline! and an ocean!", then "yes, write the design doc".
The starting zone is the sample zone and gets one of every mechanic the game will have; the sea
is the one body of water it does not have yet.

## 1. What other games did (researched 2026-12-15, sources named)

**World of Warcraft: fatigue, not a wall.** Swimming out into the very deep open water around the
continents brings up a Fatigue bar that drains on the surface, under it, water walking or flying
over it. When it is empty the character takes damage until it swims back toward shallower water,
which fills the bar again; the wiki puts the damage at 20% of maximum health every 2 seconds.
Mana regeneration stops in fatigue water, and damage absorption has not protected against it
since patch 1.7.0. It is the game's way of keeping players from going off the map without an
invisible wall. Under the sea, a depth barrier kills outright (except in Vashj'ir). Sources:
[warcraft.wiki.gg, Fatigue](https://warcraft.wiki.gg/wiki/Fatigue),
[Allakhazam, Fatigue (WoW)](https://camelot.allakhazam.com/wiki/Fatigue_(WoW)),
[warcraft.wiki.gg, Swimming](https://warcraft.wiki.gg/wiki/Swimming).

**EverQuest: invisible walls and boats.** The Ocean of Tears and Erud's Crossing could not be
entered or left by swimming in the original game; the boats crossed the zone line, and a swimmer
following one met an invisible wall where the boat turned and zoned. Players reported swimming
under a boat as it crossed, and one report describes a swimmer stuck fast to the barrier (called
a bug). The P99 wiki notes there is "no handy zone edge to cross in order to escape when fighting
in the ocean". All of this is player report (forum posts and a 1990s mailing list), not official
documentation. Sources:
[P99 forums, swimming into the boat](https://www.project1999.com/forums/archive/index.php/t-281876.html),
[P99 wiki, Ocean of Tears](https://wiki.project1999.com/Ocean_of_Tears),
[EQ bards mailing list archive](https://raw.githubusercontent.com/dbsanfte/eq-archives/master/mailing-lists/eqbards/html/4526.html).

**What I take from them:** a sea needs an end, and the two classic answers are a wall (EQ) and
a cost that rises until you turn back (WoW). WoW's cost is a share of max HP; ours should be an
amount, by the user's rule for environmental damage (falls, drowning).

## 2. What we have to build on

Read in both repos on 2026-12-15.

- **Water is data both sides hold.** `data/waters.toml` (server, compiled in) and
  `ZoneLayout.WATERS` / `RIVERS` (client), held equal by `tools/check_water_lockstep.gd`. A lake
  is a level within `WATER_REACH` (1.9) radii of a centre; a point is wet where the ground is
  below the level. A river is a sloping water along a line with a current, ending in a lake at
  that lake's level.
- **Swimming, air, drowning, the Swimming skill, Enduring Breath, the fall cushion** all work
  from `level_over` / `float_height` (`world/water.rs`), whatever the water's shape. A sea that
  answers those two questions gets all of it for free.
- **Land creatures stop at the shore.** A mob's step into swimming depth is refused like a step
  up a face, so the stuck clock and the evade rule hold there (C5, A7); the roam map leaves
  swimming depth out; a charmed mob released in deep water is set down ashore.
- **The edge of the plate is held** (`Terrain::hold_to_plate`, rule A5): a body that stands on
  the plate stays on it, walking, falling, flying or swimming.
- **The ground never goes below 0.** The terrain author clamps every height at 0
  (`author_terrain.gd`, `maxf(h, 0.0)`), the server's ground is `max(h, floor_y)` with
  `floor_y = 0.0` in `terrain.toml`, and the client's `Floor` is a `WorldBoundaryShape3D` at
  y = 0. **A sea needs a bed below its level, so this is the first thing that must change.**
- **The zone is closed by mountains on every side.** Everything outside `ZoneLayout.BASINS`
  is raised into mountains whose foot is a face all round; `nobody_walks_out_of_the_zone`
  (`terrain_content.rs`) proves it by walking from the town (water counts as a road) and
  requiring that no walk reaches the plate's three outer rows. **A sea that reaches the plate's
  edge breaks that proof by design**, so the proof must learn where the sea's edge is held.
- **The water surface is drawn per grid cell** (`ZoneWater`) over cells with a corner below the
  level, so a surface ends at the plate's edge. The camera sees 7 km (`player.tscn` far = 7000),
  so from the shore the sea would visibly stop 2 km out.
- **Every water's edge is held closed by a test**
  (`every_compiled_water_is_deep_somewhere_and_closed_at_its_edge`, `water.rs`, and its river
  twin): ground at or over the level at the end of its reach. A sea is open at the plate's edge on purpose.

## 3. Where the sea goes

The south-west corner. Today it is a block of mountains about 1.5 km by 1.2 km: south of the
basin's edge from (-520, -1020) to (-1780, -610) (map coordinates, north up), west of the war
camp's vale, reaching the plate's west and south edges. No camp, road, NPC or roam region is in
it. The nearest camps are the Boar Thicket (-422, -334), 450 m north of the coast, and the
Ossuary (-1731, 123) up in the barrow hills.

- **The coast** runs where the mountains' foot is now, from the war camp's vale round to the
  barrow hills: a sandy bay in the middle, rocky headlands at both ends where the mountains come
  down to the water. The headland on the east keeps the vale closed (the gnolls' vale stays a
  vale, the south road unchanged).
- **The Coldrun reaches the sea.** It ends today in the Town Mere (-110, -275). A new river, the
  Mere Outflow (working name), leaves the mere on its south-west side and runs about 850 m down
  to the bay, past the Boar Thicket's south-east edge (about 180 m from its middle) and west of
  the south road all the way (it never crosses a road). It falls the mere's 4 m to sea level.
- **The sea** fills the corner to the plate's edges and is drawn on past them to the horizon.

The alternative sites are worse: the far west is 100 m of mountain between the barrow hills and
the plate's edge; the south-east would cut the east arm off from its door; the north is the
Greywood and its door.

## 4. Proposed design

### 4.1 The sea as water

- **A new kind of water, `[[sea]]`**, beside `[[water]]` and `[[river]]`: a name, a level, and
  an outline (a polygon in map coordinates, closed past the plate's edge). A point is in the sea
  where it lies inside the outline and the ground is below the level. `level_over` asks rivers
  first, then lakes, then the sea, so a river's mouth hands over to the sea with no step, as it
  does into a lake.
- **Sea level 0.** The ground's floor moves down: `floor_y` to -60 on the server, the client's
  `Floor` plane with it, and the author's clamp to the same number. Land keeps every height it
  has now (nothing on land is below 0, so nothing on land moves); only the sea's bed goes below.
- **The bed:** a beach from the waterline down to about 1.3 m (wading), shelving to swimming
  depth within 30 to 60 m of the shore, then down to a floor of about 15 m across the bay, and
  past a drop-off line deeper toward the plate's edge (25 to 40 m). The bay's floor is where
  divers go; the deep water is where the edge is.
- **Lockstep:** the outline and level in both data files, `check_water_lockstep.gd` extended;
  the server refuses to start on a sea whose outline is open inside the plate.

### 4.2 The far edge: the open sea

**Recommended: WoW's answer as an amount, with the plate's hold behind it.**
- A second line in the sea's data, the **open sea line**, about 250 m inside the plate's edge.
- Past it, a swimmer is **in the open sea**. The breath bar becomes the **fatigue** bar (the
  same bar, its own label): it drains as air does even with the head out, refills ten times as
  fast back inside the line, and when empty the drowning rule takes over (10 and doubling every
  2 s, an amount, rule A8's ledger). One bar, one damage rule, no new message on the wire.
  Enduring Breath does **not** cover fatigue (it covers air).
- The **plate's hold** stays as the backstop: nobody passes the edge whatever their hit points.
- Fatigue is the server's. The client shows what the server sends, as with the breath bar.

The cheaper alternative is the plate's hold alone (EQ's invisible wall): a swimmer stops dead
2 km out. It costs nothing to build but reads as a bug, and EQ's reports show players found it so.

### 4.3 How it looks

- **The horizon:** one large flat surface at sea level from the plate's edge out past the
  camera's far plane, drawn with the same shader as the rest of the sea, deep-coloured (there is
  no ground under it). From the beach the sea runs to the sky.
- **A swell:** the surface moves in the shader only, a few centimetres near the shore and at most
  about 0.3 m in deep water, so a swimmer's head stays out and nobody hides in a trough. The
  server's level stays flat.
- **Surf:** foam where the water is shallow, breaking along the beach, using the river foam's
  per-pixel weight on depth instead of on a river's line.
- **Ground paint and scenery:** sand on the beach, wet sand at the waterline, rock on the
  headlands; driftwood, shells, beached boats and rocks (scenery, standable where solid, rule
  A11). No trees below the dune line. Underwater: rocks, weed and a wreck on the bay's floor,
  solids like any other.

### 4.4 Corpses and the deep

A corpse sinks to the bed (it does today). With no skill, 30 s of air reaches a bed about 25 m
down and back; past that, a corpse could be out of reach. **Recommended:** keep the sea inside
the open sea line no deeper than 20 m, so every corpse a swimmer can die over is reachable with
no skill; the deep water past the line is fatigue water, and a corpse there sinks to a bed a
diver can reach only with Enduring Breath or skill. The other answer (corpses wash ashore) is
easier on players and less EverQuest; it is a decision.

### 4.5 Not in this design

Tides (they would move the server's level and every swimmer with it), boats and ships (the
vehicles design, `handoff_vehicles_slice1.md`, is the home for them), sea creatures that swim
(a new kind of mob AI in three dimensions: its own design), fishing, weather on the waves
(`weather.md`). Each is a later addition the sea leaves room for.

## 5. Slices

**The plans (2026-12-15):** slices 1, 3 and 4 are Opus's, `plan_coast_and_ocean_opus.md`;
slice 2 is Fable's, `handoff_coast_look_fable.md`, after Fable finishes the flying system.

1. **The floor and the sea.** `floor_y` and the author's clamp to -60; the `[[sea]]` kind on both
   sides with its lockstep; the south-west corner reshaped (the coast, the bay, the drop-off);
   the Mere Outflow; the walk-out proof taught that the sea's edge is held by the plate (section
   6, row 1); the closed-water test taught that a sea is open only at the plate. Server: no wire
   change. The surface drawn, with a plain flat horizon plane so the sea can ship before its
   look is finished. Renders for the user's eye before going further, as the terrain sample was.
2. **The horizon, the swell and the surf.** Client only. Fable's, after the flying system.
3. **The open sea's fatigue.** Server and client; the breath bar's label. Wire: the label can
   ride the existing `BreathUpdate` if it gains a trailing flag (an append), so a protocol bump.
4. **Dressing.** The beach's scenery, the headlands' rocks, the wreck; the obstacle export.

Slices 1, 3 and 4 ship together in one zip and one redeploy with the minimum client raised
(rule L4: an old zip would draw mountains where the server has sea). Slice 2, the look, is a
later client-only zip.

## 6. Exploit lens

| # | Hole | Answer |
|---|---|---|
| 1 | Swim off the map | The plate's hold (A5) stops every body at the edge; fatigue turns swimmers back before it. The walk-out proof is changed to allow the walk to reach the plate's edge **only** through sea cells, and a new test walks swimmers into the plate's edge from every sea cell beside it and requires the hold to keep them on the plate. A gap in the mountains still fails the proof. |
| 2 | Escape a fight into the sea | Unchanged from lakes: land mobs stop at the shore and evade after a second (C5), so a swimmer can leave a fight and cannot win one from the water. |
| 3 | A corpse nobody can reach | The 20 m cap inside the open sea line (4.4), or washing ashore (decision 6). |
| 4 | Fatigue dodged | The server keeps it; a flier over the open sea drains too (WoW's rule), which matters once player flight ships; a relog keeps the bar, as the air ledger does (A8). |
| 5 | The floor moved | Nothing on land changes height, but every place that reads `floor_y` or assumes ground at or above 0 is re-read in the build (falls past the plate's edge, corpses at load, the Floor plane, the author's paint). |
| 6 | The swell as cover | Visual only and small (0.3 m at most); the server's sight checks use the flat level, so a swimmer in a trough is seen and targetable as on a lake. |
| 7 | Wildlife in the sea | The roam map leaves swimming depth out; beach roamers (if any) are land creatures and stop at the waterline. |
| 8 | A modified client's own sea | The server's ground and water are compiled in and hashed; a client that draws land where the server has sea swims where the server says. |

## 7. Cost

About two to three days for slices 1, 2 and 4 together (the floor change and the proofs are most
of it), half a day for slice 3. No migration. One zip and one redeploy, minimum client raised.

## 8. Decisions for the user

**All nine DECIDED 2026-12-15 (user): "yes to all nine, go with your recommendations."** Each
is the recommended answer below. **Decisions 3 and 4 REVERSED 2026-12-17 (user): "Swimmers
don't exhaust in open water. See EQ swimming and monster and memories swimming."** The open sea
tires nobody; the plate's hold is the edge, EverQuest's invisible wall. Section 10 has the
research and the build.

1. **The site:** the south-west corner, as in section 3 (recommended), or somewhere else.
2. **The Coldrun to the sea:** a new river from the Town Mere to the bay (recommended), or the
   sea with no river.
3. **The far edge:** fatigue past an open sea line with the plate's hold behind it (recommended),
   or the hold alone (an invisible wall).
4. **Fatigue's numbers:** drain like air and damage like drowning (10, doubling every 2 s), the
   same bar relabelled (recommended), or a gentler rule.
5. **Depth:** 15 m across the bay, at most 20 m inside the open sea line, deeper past it
   (recommended).
6. **Corpses in the sea:** they sink to the bed, kept reachable by the depth cap (recommended,
   EverQuest's way), or they wash ashore.
7. **The shore:** mostly sand with rocky headlands (recommended), or rocky cliffs with small coves.
8. **The look:** a horizon to the far plane, a small swell, surf on the beach (recommended), or a
   flat sea to start.
9. **Content now:** none beyond scenery, with crabs or gulls as wildlife later (recommended), or
   beach wildlife in slice 1.

## 9. As built: slices 1, 3 and 4 (2026-12-15, on `feat/coast` in both repos, local)

Built the night the decisions were taken, every one as recommended. Slice 2, the look of the
horizon, the swell and the surf, is Fable's (`handoff_coast_look_fable.md`). Nothing is pushed,
merged, exported or deployed.

**The ground.** `data/terrain_features.toml` gains a `[[sea]]`: a `bay` polygon (map
coordinates) the author shapes as sea (a shelving profile from the dunes at 1.2 m to 15 m, a bed
noise, then a drop of 20 m over 300 m into the open sea; the deepest point short of the open sea
line is 16.5 m, the deepest anywhere 36 m), and the land within 250 m of the bay eased down to
the dune height (a scarp's or a butte's relief keeps its whole height, so the Anvil and the
Barrow Scar stand as they did). The bay's north edge lies 40 m inside the basin's edge, so the
beach is walkable ground. The headlands are the mountains coming down to the water. The
ground's floor moves from 0 to -60 (the author's clamp, `world.tscn`'s Floor plane,
`TerrainMesh.FLOOR_Y`, the server's `floor_y`, the terrain lockstep check holding them equal);
land keeps its height: 23,295 heights moved, all but four of them in the bay, on the coast or in
the new river's valley, and those four are mountain flank. With no zone entry the body now
spawns at the town's height (it spawned at the origin, inside the town's rise, and fell to the
floor once the floor was not at 0).

**The water.** A sea is a level over an outline with an open sea polygon inside it, on both
sides (`data/waters.toml` `[[sea]]`, the server's `Sea`; `ZoneLayout.SEAS`; the water lockstep
check compares the outline, the level and the open sea). The water outline is the bay grown
45 m outward, so the ground just outside it is always at or over the level and the water never
ends in mid-air; `every_compiled_sea_is_deep_and_closed_inside_the_plate` holds it. The lookup
order is rivers, lakes, then seas. The open sea line runs at map z -1550 (west of x -1020) and
-1750 (east of it), at least 364 m from the beach. **The Mere Outflow**, a river from the Town
Mere (level 4) down a shallow valley to the bay's level at its mouth, 0.5 to 0.6 m/s, routed
round the Old Men spires; a river may end in a sea at the sea's level. `ZoneWater` draws the
bay's surface and a plain horizon: flat strips at sea level from the plate's edges where the sea
meets them out to 10 km (Fable dresses them).

**The proofs.** `nobody_walks_out_of_the_zone` allows the plate's outer rows only in the open
sea at swimming depth (165 cells; none on land); `a_way_round_the_western_headland_is_a_way_out`
plants a 2 m shelf round the western headland and requires the proof to see it;
`a_gap_in_the_mountains_is_a_way_out` carries the compiled waters; `nobody_swims_off_the_plate`
swims more than 500 swimmers into the plate's edges through the real movement step (it fails
with the swimming branch's plate hold removed). End to end on the compiled sea
(`tests/world/sea.rs`): a walker wades in, floats, dives to the floor with its air running down,
and dies afloat with the corpse on the floor no deeper than 20 m; a mob chasing a swimmer stops
at the swimming depth line, evades and gives up. Both fail on a server with the sea switched
off.

**Fatigue (slice 3).** `tick/breath.rs`: a swimmer in a sea's open sea at swimming depth is
fatigued, and its bar drains whether its head is under or not (once when both), refills only
back inside the line, and runs into the same drowning; Enduring Breath covers air and not
fatigue; GM flight is exempt; the air ledger (rule A8) is unchanged, so a relog keeps it.
`BreathUpdate` gains a trailing `fatigue` flag, sent at once when it flips (`PD_W0034`; the
vehicles branch took the same number, so whichever of the two merges second takes `PD_W0035`).
The breath bar shows while fatigued even when full, labelled `Fatigue` in its own colour. Four
unit tests (three planted faults each caught) and one end to end (a level 30 Warrior swims past
the line, is told, drowns 10 then 20 with its head out, turns back and fills; fails with the
drain removed). **Not done here, for the vehicles session:** a player's flight or a boat over
the open sea is not fatigued by this code (only a swimmer is); WoW's rule says a flier is, and
`vehicles.md` lives on the flying branch, so the note is here.

**The dressing (slice 4).** The author paints the sand: every pixel inside the outline turns to
sand over 20 m in from its edge, darker where the water wets it, none above 5 m (the mountains'
rock paint is laid after it, so the headlands stay rock). Nothing is planted on the shore
(`ZoneLayout.on_shore`: inside a sea's outline; the scatter and the grass both skip it). On the
sand (`ZoneLayout.BEACH_WRECK`, `BEACH_BOATS`, `DRIFTWOOD`, built in `zone_landmarks.gd`): a
hull on its side half sunk with its ribs standing and its mast broken beside it, three boats
turned over with an oar each, and fourteen bleached logs along the line the tide leaves. Every
piece on dry sand (a top in the water would be stood on by a swimmer, rule A11), every one a
solid stood on; the standables, z-fighting and scenery checks pass. Obstacles 44,308 prisms,
hash `d873ae0a3e32`. No wreck on the bay floor (the plan's idea): `check_standables` keeps every
top dry, so the wreck is beached.

**Renders:** `F:/Projects/terrain_sample_renders/coast_v2` (the beach, the wreck, the driftwood,
the river mouth, the view from the barrow hills, the open sea, under the bay, the overview).
`tools/shoot_zone.gd` measures a shot's height from a water's surface where there is one (a
negative height is under it).

**Flagged:** from high up (a GM's flight) the horizon is a flat plane with visible edges; slice
2's horizon replaces it. The wreck is placeholder geometry like the rest of the dressing. The
walk soak's grounds have lakes and rivers but no sea, so fatigue is held by its unit and end to
end tests, not the soak. Before the ship: an hour of the `walk` and `mob_chase` fuzz targets,
the minimum client raised to 0.7.0 with its test, the SQL look at saved positions inside the
sea's outline, and the boot line's new hashes in the records.

**Shipped 2026-12-16:** the fuzz hour clean (5.48 million walks, 3.09 million chases); the
minimum client 0.7.0; both deploy branches pushed (server `30c4783`, client `25ada02`); the zip
`25ada02`. The SQL look proved unnecessary: a login over water holds the saved height between
the bed and the surface, so a character saved where the bay now is comes back afloat, and the
open sea was mountains only a GM could stand on. The redeploy is the user's.

## 10. The open sea's fatigue reversed (2026-12-17)

The user, on the shipped coast: "Swimmers don't exhaust in open water. See EQ swimming and
monster and memories swimming." Read again for this:

- **EverQuest.** The Allakhazam and EverQuest Legends wiki pages on swimming give a speed
  ("greatly reduced", raised by the skill) and a limited time under water before drowning, and
  nothing that tires a body at the surface. EQ's oceans ended at zone walls (section 1). The
  one counterpoint is player recollection, on a 2017 Pantheon forum thread, of stamina lost
  while swimming at EQ's 1999 launch, removed later and disputed in the same thread.
  [Allakhazam, Swimming](https://everquest.allakhazam.com/wiki/eq:Swimming),
  [EQ Legends wiki, Skill Swimming](https://eqlwiki.com/Skill_Swimming),
  [Pantheon forums](https://seforums.pantheonmmo.com/content/forums/topic/1920/melee-character-resource-stamina).
- **Monsters and Memories.** The wiki's Swimming page: speed, and possibly a little longer
  under water, with the skill. The official patch notes (2 to 82, read 2026-12-17) change swim
  speed, breath, currents and swimming NPCs, and add no fatigue; they also "Allow sitting while
  swimming (and medding in Sunken Resort)" (35) and "Raise minimum swimming speed to 40% of run
  speed" (4).
  [M&M wiki, Skill Swimming](https://monstersandmemories.miraheze.org/wiki/Skill_Swimming),
  [patch notes](https://account.monstersandmemories.com/community/patch_notes/4).

So the fatigue was World of Warcraft's rule alone. **As built (`feat/swim-rules`, both repos):**
the breath step drains only with the head under (`tick/breath.rs`), the open sea's outline
stays as the far water's mark (the corpse depth cap is measured short of it, and the walk-out
proof still allows the plate's outer rows only there), the plate's hold is the edge
(`nobody_swims_off_the_plate`), and `BreathUpdate.fatigue` is always false until the next
protocol bump drops it. The breath bar has no Fatigue label. With the same word the user also
let a swimmer sit (M&M's rule, for meditating under water with Enduring Breath) and set the
slowest swim to 40% of a run (`water_and_swimming.md`, section 9). For the vehicles: a boat
crosses the open sea like a swimmer, and the plate's hold stops it at the edge.
