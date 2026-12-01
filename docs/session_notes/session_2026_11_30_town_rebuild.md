# Session 2026-11-30: the town rebuilt smaller, walk-in buildings, things to read, night lamps, thinner grass, and a z-fighting check

**Built on `feat/town-rebuild` in both repos** (worktrees `F:\Projects\Project_Dawn-town` and
`F:\Projects\server-town`; the build is client `34adf2b` and server `51a30ae`). Committed
locally, not pushed, nothing exported or deployed. The deploy branches moved while it was
built (the plate-edge fix: client `b1b7ba7`, server `e3d0407`, live on the R720 since 22:23
UTC) and are merged INTO this branch, so shipping it is a fast-forward of both deploy
branches. Both sides ship together: a server redeploy and a new zip. No wire change, no
migration, no SQL.

After the merge the R720's boot line must read
`obstacles=45524 prisms (30529 walk, 32898 sight), hash 403bdbc67c4c`
(it was 45,620 prisms, hash `c4df3370b3ca`). The terrain is untouched: `hash f569ade0c331`.

Checklist: `docs/playtest_notes/town_rebuild_checklist.md` (56 rows, one seat with a GM for
most, two seats for section 8).

## 1. What was asked

The user, after a research pass on the map, the town and the world layout:

> "I would like the size of the town reduced. If you think of something to make the town
> interesting to interact with or navigate, tell me about it. I would the amount of those
> grass assets greatly reduced also."

I proposed a size and five ideas; the answers:

- Town size: "Your rec 100m sounds good" (wall to wall; it was 180 m).
- NPCs each at their own place round the square: "NPCs around town would be awesome."
- A lopsided layout with a landmark at each gate: "this sounds good".
- Walk-in buildings: "yes, walk in buildings would be cool. rooms and floors? cant wait to
  see wha tyou come up with."
- A notice board and readable signposts: "this might be cool. show it to me".
- Lamps and windows lit from dusk to dawn: "this sounds cool. lets see it".
- And: "There is a term in 3D modeling 'Z fighting' when two faces occupy the same space
  (please confirm). Can we make note of this and keep it in mind when building?"

Two readings I told the user before building, neither objected to in that message (they
were stated as I started, so they are mine until the user confirms):

- **NPCs stay within 15 m of the arrival point.** The server serves a player within
  `NPC_SERVICE_RANGE` (15 m) of an NPC, a server test holds every town NPC within that of
  the starter spawn, and the integration tests trade from spawn. So everyone keeps a place
  ON the square; spreading them further is a server rule change and a batch of tests.
- **Rooms, no upstairs.** The server knows one ground height per spot (the reason nothing
  can be stood on), so a walkable second storey is a server feature of its own.

## 2. The town

`ZoneLayout.TOWN_HALF` 90 to 50. The wall, its four mid-side gates, the corner towers and the
watchtower (east wall, by the gate) are the same props at the new size. Inside, nothing is
mirrored from quarter to quarter any more.

**The square** (about 19 m across, the arrival point at its middle, kept open) and round it:

| Side | Place | Who | Notes |
|---|---|---|---|
| East | The bank, 12.4 x 12 m, walk-in | Thalia `(11.9, 6.8)` | open front under two pillars, the counter across it, the way in round its south end; a strongroom behind an inside wall, a round vault door on its east wall |
| North (east of the street) | The shrine garden, low walls, open to the square | Sister Maelis `(6.6, 11.4)` | the shrine stone under a slate canopy, a candle |
| North (west of the street) | The smithy, 11.9 x 8.8 m, walk-in | Hadrik `(-6.6, 11.6)` | open front, forge and chimney on the back wall, a store room |
| West | The market: a stall under a striped awning | Elara `(-12.2, 6.0)` | her cart, crates, barrels |
| South (east of the street) | The shop, 11.9 x 10 m, walk-in | Brom `(6.9, -11.9)` | counter across the open front, a store room with the cellar's hatch, a back door |
| East (south of the street) | The guard post: a lean-to, a brazier, the Watch's banner | Aldric `(10.9, -5.9)` | on the street to the tower gate |
| South (west of the street) | The inn, 15.9 x 14 m, walk-in | nobody yet | common room with hearth and bar, three bedrooms, kitchen, back passage; three outside doors |

Positions are map points (x east, z north). The six stand 12.4 to 13.8 m from the arrival
point. `ZoneTown.SERVICE_SPOTS` holds them; the NPC nodes in `scenes/world.tscn` and the
server's `npcs.toml` carry the same places in world coordinates (z negated), and
`check_terrain_lockstep.gd` holds those two together.

Beyond the square: eighteen closed houses (`ZoneTown.HOUSES`, hand-placed: twelve on the four
streets, six on the lanes behind), a different yard in each quarter (the Watch's drill yard
under the tower, kitchen gardens, the stable and its fenced paddock, the inn's yard and a
washing line), a lane inside the wall, and lamp posts.

**Roads** start at the square's edge and run out through their gates, so a street and its
road are one painted line (`SQUARE_EDGE`, and `GATE_RUNOUT` keeps a road on its gate's line
for 14 m before its first bend, so corner-cutting does not pull the paint across a pier).
The milestones (every 250 m from a road's start) moved with that.

Ground paint: "the town" patch radius 132 to 76, "the square" 24 to 14. `TOWN_CLEARING`
(nothing planted, no grass) 150 to 110, so trees come 40 m closer and the smaller town does
not sit in a bare disc. The terrain's flat radius stays 150 m, so no height changed.

## 3. Walk-in buildings

New: `scripts/zone/zone_building.gd` (`ZoneBuilding`). A building is written on the map,
axis-aligned: a footprint, then `walls([...openings])`, `roof()`, `floor_slab()`,
`partition()`, and furniture (`counter`, `table`, `bench`, `bed`, `shelves`, `chest`, `rug`,
`hearth`, `pane`, `post`, `tie_beams`). Walls are separate boxes that meet end to face, so
the obstacle bake (every solid's own outline) leaves each doorway open. Nothing in the bake
or the obstacle rule changed:

- A wall, a counter, a table top, a bed and a hearth's cheeks are walk prisms.
- A lintel, a roof and a tie beam start more than 1 m up (`WALK_REACH`), so a body passes
  under them; they are sight prisms above head height and block no sight line on flat ground.
- A floor, a rug, table legs and a chimney breast are drawn only (`solid = false`).
- A counter is 1 m high: it stops a body and blocks no line of sight (the line is at 1.2 m).

Doorways are 1.3 to 2.0 m (a body is 0.8 m across); each counter leaves a 1.6 m way round one
end; the inn's back passage is kept clear of clutter because four doors open onto it.

**The camera.** `ZoneCameraBlockers` took only walk prisms at least 4 square metres from
above and 2.5 m tall, so a 0.4 m wall and every roof were missing: indoors the camera would
have left the room. `LowPoly.blocks_camera` (set by `ZoneBuilding` round walls, inside walls
and roofs) records those solids, `ZoneDressing.camera_volumes()` carries them, and the
blockers add one convex shape each (82 of them). Client-only, on the camera's own layer.

**Light.** A roof shades its room, so each walk-in building has a light of its own (the
forge, the inn's hearth, a hung lamp in the bank and the shop, one light for the three
bedrooms' candles: a light without shadows passes the inside walls). The scenery check's
light budget went from 24 to 28; the zone has 25.

## 4. Things to read

`ZoneLayout.READABLES`: the notice board (north-west corner of the square) and the signpost
outside each gate. `zone_town.gd` draws them; `scripts/zone/zone_readables.gd` (a `Readables`
node in `world.tscn`, apart from the dressing nodes because a click box is a collision shape
and invariant L2 allows none under Town or Landmarks) stands a `ReadableSign` at each
(`scripts/readable_sign.gd`, `scenes/readable_sign.tscn`: an Area3D, a box, a floating name).
`Targeting.interact_at` opens a sign's text in the dialogue window on a right-click within
6 m and never targets it; a left-click does nothing.

The texts are dialogue trees in `data/dialogue_definitions.gd` under the signs' names. The
board has four bills: the Watch's bounties (Aldric's five quests and where each is), Brom's
bill (his four), warnings (the three named mobs nobody pays for, the Ossuary, the Wraith
Gate, the shut doors) and a plan of the town. Each signpost says what lies down its road.
Every direction and distance was read off `zone_layout.gd` (a mile is 1,600 m). The board
gives nothing: work is still taken from Aldric and Brom, and the server is told nothing.

Also corrected: Sister Maelis said the unbound "return to the town gate"; they return to the
town square.

## 5. Night

`ZoneDressing.add_night_glow` and `add_night_light`: a lamp's glass, a window's pane and a
lamp post's light follow `TimeOfDay.night_factor()` (the server's hour: dusk 19:00 to 21:00,
night to 05:00, dawn to 07:00). By day lanterns are dull and windows read as dark glass; at
night twelve lamp posts glow (eight carry a light: four round the square, one inside each
gate) and every window is lit. Fires burn all day. The clock is looked up by path, since the
dressing scripts are also built by tools with no autoloads; with no clock it is day, and in
the editor the lamps are shown lit.

## 6. Grass

`GRASS_PER_M2` 0.6 to 0.1. A square's throws are in a fixed order, so the tufts left are a
sixth of those there before, in the same places. Client-only. I read "those grass assets" as
the tufts; bushes and scrub are untouched.

## 7. Z-fighting

Confirmed to the user: two visible faces in one plane, overlapping, flicker because the depth
buffer cannot order them. Saved as a standing feedback memory; the rule is in `low_poly.gd`'s
header and `zone_building.gd`'s (walls meet end to face, beams and panes stand `PROUD`, the
floor is `FLOOR_LIFT` above the ground and starts under it).

**New check: `tools/check_zone_zfight.gd`** (in `check_all.ps1`, about a second). With
`LowPoly.record_faces` on, every primitive keeps its triangles; the check reports two faces
of different solids that look the same way, lie within 8 mm of one plane and overlap by 40
square centimetres or more where no solid covers the place, and any face that looks up and
lies in the terrain. Faces that meet back to back (a box on a box) are hidden by the bodies
and are not reported; nor is an underside within 1.5 m of the ground.

Its first run found 6,336 places, nearly all older than this session:

| Where | What | Fix |
|---|---|---|
| Farm fences (5,746) | each 3 m stretch built a post at both ends, so every joint and corner had two posts in one place | `ZoneProps.fence(first_post)`, `_fence_run(joined)` |
| Tower tops, the watchtower | the shaft's top and its belt's top in one plane | the shaft stops 5 cm under |
| Gate lintels | flush with the piers they reach into | the lintel is 12 cm thinner |
| Lookout rails and roof posts (both gnoll camps, the bandits) | rails crossing at corners; posts starting on the platform's underside | two rails stand between the other two; posts start inside the platform |
| Arches (Wraith Gate, Ossuary) | overlapping stones all one depth, and the piers' | neighbours alternate 0.95 and 0.9 of the pier's depth |
| Wraith Gate steps | three boxes all starting on the ground | each stands on the one below |
| Wagon wreck | the pole along the bed's underside | it leaves the bed part way up |
| Mine, this session | a tie beam's end in an open front's plate; hay bales overlapping at one height | the beam sits 3 cm lower; the bales are apart |

It now reports zero. Two things I got wrong on the way and fixed in the check: a plane's
offset from the world's origin is not exact two kilometres out in 32-bit floats (a false hit
at the east door, and misses), so the gap is measured from one face's corner to the other's;
and one sample point is not enough (a rug hid the middle of a floor that showed all round
it), so an overlap's corners are tried too.

Not covered: the planted flora's models (the Blender generators) and anything against a
sloping terrain triangle.

## 8. Server (`feat/town-rebuild`, `F:\Projects\server-town`)

- `data/npcs.toml`: the six positions.
- `data/obstacles.bin`: re-exported.
- `data/safe_areas.toml`: the town's radius 60 to 45, so it stays inside the walls. (A
  group-mate can be bound only inside it; Succor and Evacuate arrive at its middle.)
- `src/world/obstacles_content.rs`: the gate test's wall line is `TOWN_WALL_HALF` (50), held
  to the client's `ZoneLayout.TOWN_HALF` by a new pair in `check_constant_lockstep.gd`.
- `src/world/npcs.rs`: two unit tests read Brom's and Thalia's positions from the table
  instead of the old row's coordinates.

No rule changed. Nothing reads `terrain.toml` differently; it is byte for byte what it was.

## 9. Tests and checks

- Server: 502 unit, 208 world, every other target green; `fmt` and `clippy -D warnings`
  clean. One failure on the first run (`a_priced_item_nobody_stocks_is_sold_nowhere`, which
  stood a buyer at Brom's old spot), fixed as above. With the deploy branch merged in: 506
  unit and 210 world, `fmt` and `clippy` clean.
- Client: all 22 checks green against the server worktree
  (`.\tools\check_all.ps1 -ServerRoot F:\Projects\server-town`), the new z-fighting check
  among them; green again on the merged pair, with `probe_town.gd` and the plate-edge probe,
  and the obstacle export gives the same bytes (`hash 403bdbc67c4c`).
- **New `tools/probe_town.gd`** (68 checks): a flood walk with the shipped obstacle file
  reaches every room of the four buildings, the paddock, the spot beside each of the six
  and the road outside each gate; each of the six has a node at its spot, on free ground,
  inside the service range; the camera's blockers include the inn's roof and its 0.4 m front
  wall; five signs are there with their texts and are not targets; the lamps are lit by
  night and out by day.
- **New `tools/draw_town_plan.gd`**: a north-up plan of the town drawn from the bake (what
  stops a body, what is only overhead, where everyone stands, the 15 m range).
- Planted faults, each caught and then removed: a floor laid on the ground (8 places, every
  floor); `PROUD` at zero and a rug at the floor's height (362 places); a bedroom door 0.7 m
  wide (the probe: `a body walks from the square to the inn's second bedroom`).
- Existing probes rerun green: `probe_zone_world_loads`, `probe_obstacle_walk`,
  `probe_terrain_stand`, `probe_npc_capsule_stand`, `probe_cast_sight`.
- Looked at: twenty-odd renders from `shoot_zone.gd` (day, night, from above, inside every
  walk-in building).

## 10. Exploit lens

- The layout is the server's own compiled data; a modified client walks the server's walls.
- The service range is unchanged, and nobody moved out of it. The safe area shrank.
- No pocket: the server's pocket test passes on the new obstacles, and the probe walks into
  every room. A character saved where a house now stands is stood clear at login (the
  existing placement rule), so no SQL.
- A wall blocks every spell, heals too; a counter and a roof block none. A mob that cannot
  reach a player indoors evades and goes home, as at any wall. The nearest camp is 180 m off
  and wildlife keeps 150 m from the middle.
- Reading a sign is client-only. A sign is not a target, cannot be traded with and is not
  an NPC to the server.
- The camera's blockers and the lamps are drawn-side only.

## 11. Not built, and flagged

- **No upstairs** (section 1).
- **The eighteen houses are still closed boxes.** `ZoneBuilding` would open any of them.
- **Windows are panes, not holes**: nothing is seen or cast through one.
- **Mobs have no pathfinder**, so one led into the inn would lose a player among the rooms
  and evade. Nobody has walked a mob into town yet.
- **The dialogue window with a 550-character text** (the Watch's bill): seen in the real
  window the same night (section 14); it fits with 14 px to spare.
- **An unshadowed indoor light shines through its walls**, so a lit room glows a little on
  the ground outside at night.
- **Wildlife's clearance is still 150 m** (`ROAM_TOWN_CLEARANCE`), now 100 m from the walls
  where it was 60. The flat ground is still 150 m too. Either can come in; the second
  changes the terrain file.
- **House count** (eighteen) and **grass share** (a sixth) are my numbers.
- **The old screenshot viewpoints** in `shoot_zone.gd` for the town still point at the old
  layout's landmarks; they frame the new town loosely. Custom shots work.

## 12. How it ships

1. Fast-forward both deploy branches to `feat/town-rebuild` (it holds the deploy tips of
   2026-12-01, the plate-edge fix and the walk soak among them; section 17). If a deploy
   branch has moved again, merge it into this branch first.
2. `.\tools\check_all.ps1` on the merged pair; `cargo test`.
3. Export the zip; redeploy the R720 (the usual stop, copy, start). Boot line as at the top,
   and `min_client=0.4.0` (section 17): the previous zip is refused from that start.
4. Send the zip in the same hour. Run `town_rebuild_checklist.md`.
5. At the merge: the planner's detail (`tools/schedule_detail.py`) and the Trello board, kept
   off this branch because the other session writes them too.

## 13. Files

Client, new: `scripts/zone/zone_building.gd`, `scripts/zone/zone_readables.gd`,
`scripts/readable_sign.gd`, `scenes/readable_sign.tscn`, `tools/check_zone_zfight.gd`,
`tools/probe_town.gd`, `tools/draw_town_plan.gd`, this note, the checklist.

Client, changed: `data/zone_layout.gd`, `scripts/zone/zone_town.gd` (rewritten above the
farms), `scripts/zone/zone_props.gd`, `scripts/zone/zone_dressing.gd`,
`scripts/zone/low_poly.gd`, `scripts/zone/zone_camera_blockers.gd`,
`scripts/zone/zone_landmarks.gd` (two z-fighting fixes), `autoloads/targeting.gd`,
`data/dialogue_definitions.gd`, `scenes/world.tscn` (six NPC transforms, the Readables node),
`data/zone_obstacles.bin`, `assets/textures/environment/zone_paint.png`,
`tools/check_zone_scenery.gd`, `tools/check_constant_lockstep.gd`,
`tools/check_nameplates.gd`, `README_FOR_TESTERS.md`, `docs/reference/commands.md`,
`docs/reference/invariants.md`, `docs/design/obstacle_collision.md`, `CLAUDE.md`.

Server, changed: `data/npcs.toml`, `data/obstacles.bin`, `data/safe_areas.toml`,
`src/world/obstacles_content.rs`, `src/world/npcs.rs`.

## 14. The review pass and the two unseen things (the same night, unattended)

The user, going to rest: "got something to knock out?" All of it is on the branch, local
only: client `16452bb` (and two uid-file commits), server `8181b1e`.

### The review (`/code-review`, six findings, all real, all fixed)

1. **Elara's and Brom's shop did not open from across the stall or the counter.** The
   dialogue opens from 6 m; "Show me what you have." opened whichever vendor the body was
   within 2.5 m of (`VendorManager.open_nearby`), and a counter keeps a customer further off
   than that (a band 0.45 m deep in front of Elara's stall, 1.2 m at Brom's). Older than the
   town, which made it the usual case. `DialogueManager.current_npc` now holds who the
   dialogue was opened on, and `open_vendor` opens that speaker's own shop. Display only: the
   server gates every sale at its 15 m.
2. **A signpost's click box did not reach the ends of its boards** (1.6 m wide; the boards
   reach 1.2 m from the post and each post is turned along its road), and the notice
   board's did not cover its little roof. `SIGNPOST_BOX` is 2.6 m square; the board's box is
   2.7 x 2.65 x 0.8.
3. **The shrine garden's metre-high walls were camera blockers** (every `ZoneBuilding` wall
   was). Walls under `ZoneCameraBlockers.MIN_HEIGHT` (2.5 m) no longer are: 78 building
   shapes, where there were 82.
4. **`check_zone_zfight.gd` could miss a pair.** It sorted normals into two offset gratings,
   and a normal on an edge of both could be split from its twin in both. One grating now, set
   half a cell off zero (a normal along an axis sits mid-cell), and a normal within
   `NORMAL_SLACK` of an edge goes into the cells on both sides. Still zero; a planted fault
   (`PROUD` 0) reports 369 places.
5. **Brom gave the gnoll raiders' camp as "about a mile east".** It is 560 m out and the new
   signs say a third of a mile; Brom's line now agrees. The other NPC directions name
   landmarks, not distances, and were not checked against the comp.
6. **Four palette constants** (`IRON`, `WATER`, `EARTH`, `LEAF`) sat mid-file; they are with
   the rest, and the chest uses `ZoneProps.IRON`.

### The bill in the real window

New `tools/shot_dialogue.gd` (a windowed run): opens each page of a text in the HUD's own
dialogue window, says how much room it has and saves a picture. All nine sign pages fit; the
Watch's bill (553 characters on 8 lines) has 14 px to spare of the window's 340. Pictures:
`F:\Projects\town_rebuild_renders\dialogue`.

**A headless run cannot measure text.** With no real font its lines are 39 px tall against
the game's 19, so every text reads as too long: my first attempt, inside `probe_town.gd`,
failed five signs that fit.

Seen on the way, older than the town and left alone: Brom's opening page, for a character
with no quests (seven responses), needs 345 px of the 340; the last button sits 5 px into
the bottom margin, still inside the frame.

### The camera indoors

`probe_town.gd` now swings the player's camera arm round every room: 12 rooms, every 3
degrees, every tilt from -85 to 10, at the arm's three lengths (3, 7 and 10 m), 86,400
rests. Each rest is held against the walls and roofs DRAWN there (the shell pieces' own
faces), not against the blockers that stopped it.

- **The blockers were right**: a ray and a small sphere stop at every wall.
- **Godot's own cast was not.** A SpringArm3D with a camera on it casts the camera's
  near-plane shape, and that cast slipped a thin wall at about one angle in 1,300 (63 of
  86,400): the camera came to rest outside the room.
- **The arm now feels with a 0.3 m ball** (`player.gd` `CAMERA_ARM_RADIUS`): 0 of 86,400.
  (A 0.2 m ball: 3. A 0.1 m ball: 7.)
- The probe reads the arm's lengths and its ball off `player.gd`, allows one rest in 10,000,
  and fails with the ball removed (63) or with an inside wall left without a blocker
  (15,936).
- Left out of the ground truth on purpose: the bank's two front pillars (passed as a tree's
  trunk is) and the garden's low walls.

**What changes in play, everywhere, and is the user's to overrule:**

- The camera stops 0.3 m short of a wall, a house or a big rock instead of touching it.
- A creature standing close behind the player pulls the camera in a little more readily
  than before. The arm has always read the bodies' layer; a ball is wider than the lens.
- One line undoes it (`CAMERA_ARM_RADIUS := 0.0`). One line would make the arm ignore
  creatures (its mask to the blockers alone). Neither is done.

### The probe

79 checks (68 before; this note first said 65, a miscount): the sweep; a click anywhere on each sign lands on its box (the drawn
corners against the box, five checks); TRADE, five checks (each seller's shop opens with
nobody in the proximity bubble, and with the body beside the OTHER seller). Each new check
fails on the old code.

### Server (`8181b1e`, test code only)

- `the_towns_wall_is_shut_everywhere_but_at_its_gates`: all the free ground inside the wall
  is walked on a 0.1 m grid from the square with a plug in each gate, and nobody gets as far
  as the wall's own line anywhere round it (48.4 m reached of 50). The gate test tries one
  spot a side.
- `the_seal_search_finds_a_slit_in_a_wall_and_passes_one_too_narrow` holds the search: a 1 m
  slit is a way out, a 0.7 m one is not.
- 508 unit tests, `fmt` and `clippy` clean.

**This stands in for the fuzz hour I had named, which I did not run.** The three fuzz
targets stop at the message handler and never run the movement step, so an hour of them
would have said nothing about the plate's edge or the town. A movement-step target (the
bank soak's shape) is the real answer. Not built.

### A scratch export

Stamped `1da1df2`, in the session's temp folder, not for sending. It boots headless with no
script error; `probe_town.gd` (79), `check_zone_zfight.gd` and `check_wire_layer.gd` pass
from inside the pack, so the obstacle file, the new scenes and the DLL (`48848375`,
unchanged: no wire change) are in it.

### Green after it

All 22 client checks, all 33 probes, 508 server unit tests. The server's world tests were
not rerun: the server change is two tests in a test-only module.

### Also

- `tools/probe_plate_edge.gd.uid` is committed: the other session's probe never had its uid
  file, and Godot re-creates it on every import and export.
- New files: `tools/shot_dialogue.gd`. Changed: `autoloads/dialogue_manager.gd`,
  `scripts/dialogue_window.gd`, `scripts/player.gd`, and the files named above.

## 15. The night pictures were wrong, and the zone camera is fixed (2026-12-01)

The user asked for an aerial picture and then a night one. Taking the same night view four
times in one run gave one bright picture and three near-black ones, so I read why before
sending anything. Two faults in `tools/shoot_zone.gd`, both older than the town:

- **A run's first shot was lit by the wrong sky.** The light the sky casts on the ground is
  re-made over several frames, and a new one starts only when the one under way (the scene's
  own daytime sky, begun at load) has finished. The first shot was taken 12 frames after the
  clock was set, before that. By day the two skies are close and nothing shows; at night the
  first shot was far too bright. The tool now waits `SKY_SETTLE_FRAMES` (48) once after the
  clock is set; three shots of one view now come out the same to within a few hundred bytes.
- **No night shot had moonlight.** The clock hangs its moon on the tree's current scene, and
  the tool added the world without making it current, so a settled night was lit by lamps and
  windows alone. The tool now sets `current_scene`.

Also new: `race=<name>` shows the night with that race's night vision (the brightness and tint
`VisionSystem` adds); without it the picture is a Human's.

**What this means for the pictures of 2026-11-30:** `06_town_at_night_from_above.png` was a
first shot (too bright, and moonless) and `07_square_at_night_looking_north.png` was moonless.
Both are replaced in `F:\Projects\town_rebuild_renders` with pictures from the fixed tool, and
the new aerial set is in its `aerial` folder (day: straight down and from the south-west;
night at 23:00: from the south-west and low over the roofs for a Human, and the south-west
view again for a Gnome and a Troll). The lamps, the windows and the checks about them
(`probe_town.gd` NIGHT) were never affected: only the pictures were.

Not checked against a logged-in client: the pictures are the scene, the game's clock, its moon
and its vision system run by the tool, not a screenshot of the game.

## 16. Is the old town really gone? (2026-12-01; the user asked)

"Can we confirm that the old town has been deleted and it isnt an invisible artifact waiting
to cause an issue in the future?" Checked directly, with a scratch script (not kept) over the
built scene and both obstacle files (the old one taken from `6c74557`):

- **The scene stores no town.** `Town` is a node whose script builds everything at load;
  `zone_town.gd`'s old builders were replaced and every `_build_*` it has is called.
- **Drawn.** Every primitive the dressings draw, by distance from the middle (measured as a
  square, like the wall): the wall reaches 56.4 m, houses 43.0 m, yards 45.1 m; the next town
  thing is the farms at 167.9 m. Between 58 and 150 m the only town primitives are the four
  road signposts (66 m). The old wall stood at 90 m.
- **Solid.** Walk-blocking prisms 58 to 110 m out: 114 in the old file, 4 in the new (the
  signposts). Sight-only there: 347 in the old file (the old battlements), 0 in the new. Of the
  old file's 709 prisms within 150 m, 87 are in the new file unchanged, all 139 m out or more:
  by position, the Rat Warrens' rocks and a roadside skeleton, never part of the town. The
  shipped file is a fresh bake of the scenery (`check_obstacle_lockstep.gd`).
- **Collidable.** The only physics objects in the tree: the terrain and the floor, six NPC
  click areas with their proximity sensors, five sign click boxes. The camera's blockers are
  made from the obstacle file at load.
- **Planted.** Nothing within 110 m.
- **Saved state on the host.** A login, a respawn at a bind, a port, a resurrection summon and
  every corpse loaded at boot go through `Obstacles::place` (`tick/session.rs`, `intake.rs`,
  `tick/mod.rs`), so a character, bind or corpse saved where a building now stands is stood
  clear. No SQL at the redeploy.

**What is left of the old town:** the R720 and the zip in testers' hands, until this ships;
two numbers sized for the old surroundings, on purpose (wildlife keep 150 m from the middle,
the ground is flat to 150 m); the systems overview, updated at the playtest tick; and the
zone camera's two town viewpoints, re-aimed the same day (`cff83b9`).

**The one that mattered: an old zip on the new server.** Nothing on the wire compares a
client's ground or scenery with the server's, and the client version was still 0.3.0, so the
`05ccfdd` zip would have logged in, drawn the old 180 m town and been stopped by the server at
the new walls, which it cannot see.

## 17. The minimum client is 0.4.0, and the deploy branches are merged in (2026-12-01)

The user: "yes to 0.4.0, go ahead and merge".

- **0.4.0 on both sides.** The server's `config::MIN_CLIENT_VERSION` and the client's
  `NetProtocol.CLIENT_VERSION`, with the reason beside each: raise both for a wire change that
  is not a pure append, and for a change to the zone an older build would draw wrongly. New
  unit test `the_compiled_minimum_is_above_the_last_build_with_the_old_town`; the login test
  (`the_compiled_minimum_turns_the_previous_build_away_at_login`) now sends 0.3.0 as the
  previous build. A planted mismatch (client 0.3.0) fails `check_constant_lockstep.gd` with
  `DRIFT config.rs MIN_CLIENT_VERSION / protocol.gd CLIENT_VERSION`. Rule L4 in
  `invariants.md` covers the zone; the two runbooks and the sheet name `min_client=0.4.0`.
- **Both deploy branches had moved** (the other session's walk soak: server `9c83522`, client
  `4194f0e`, whose note says the redeploy waits for the town so one carries both). Merged
  into `feat/town-rebuild`: the server cleanly, the client with one conflict (two rows added
  at the top of the session index, both kept).
- **Green on the merged pair:** `cargo fmt --check` and `clippy -D warnings` clean; 512
  unit and 210 world tests, 769 in all, none failed; all 22 client checks against
  `F:\Projects\server-town`; all 33 probes; the obstacle file unchanged
  (`hash 403bdbc67c4c`).

**To ship (waits on the user's word):** fast-forward both deploy branches to
`feat/town-rebuild`, push both by name, export the zip, redeploy. The boot line must read the
new `build=`, `min_client=0.4.0`, `dev_cmds=false`, `obstacles=45524 prisms (30529 walk, 32898
sight), hash 403bdbc67c4c` and the terrain hash `f569ade0c331`. From that start the `05ccfdd`
zip is refused at login, so the new zip goes out in the same hour.

## 18. Shipped to the deploy branches and exported (2026-12-01; the user: "Ship it")

- **Fast-forwarded and pushed by name:** `fix/xp-leveling-overflow` in both repos, to server
  `5847ba2` and client `fb88546`. Both main checkouts were clean and level with GitHub
  before the fast-forward.
- **In the main checkouts:** a headless import for the class cache, then `check_all.ps1` with
  its default server root (all 22 pass) and `probe_town.gd` (79 checks).
- **The tester checklist in the zip described the old town** (`CHECKLIST_FOR_TESTERS.md`: "the
  row of NPCs a few steps north", "the banker, east end of the row"). The README had been
  rewritten on 11-30 and this file missed. Rows 3, 5, 17 and 19 now describe the square. Found
  only because I listed the zip's contents before building it; the old-town audit of section
  16 looked at the game and not at what ships beside it.
- **The export:** from the main checkout clean at `fb88546`: `[BuildStamp] stamped fb88546
  (2026-12-01T17:04:45)`, `--export-release`, no dirty or debug mark. `builds/ProjectDawn-alpha-fb88546.zip` holds the exe, the console
  exe, the DLL and the two tester files in a `ProjectDawn-alpha/` folder, as before. (A first
  export, taken before the push, carried `+12 unpushed` in its `debug.log` header; it was
  replaced by this one, taken after the push. Push first, then export.)
- **The zip, unpacked to a scratch folder and run from there:** a headless boot of 300 frames
  exits 0 with no script error; the `debug.log` header reads `Build fb88546 | branch fix/xp-leveling-overflow | exported 2026-12-01T17:04:45 UTC | gdext 48848375 (4544512 bytes)`; `probe_town.gd`,
  `check_zone_zfight.gd` and `check_wire_layer.gd` pass from inside the export.

**Left, the user's:** the R720 redeploy with everyone logged out (stop, copy, start; no
migration, no SQL), the boot line reading `build="5847ba2"`, `min_client=0.4.0`,
`dev_cmds=false`, `roamers=on`, the terrain hash `f569ade0c331` and `obstacles=45524 prisms
(30529 walk, 32898 sight), hash 403bdbc67c4c`; the zip to every tester in the same hour (the
`05ccfdd` zip is refused at login from that start); then `town_rebuild_checklist.md`.

**The worktrees and branches are gone (2026-12-01; the user: "remove them").** Both
`feat/town-rebuild` branches were fully inside the deploy branches and never pushed, and both
worktrees were clean (only build output beside the committed files), so nothing was lost; the
worktree paths in this note are history.

**Five older worktrees went the same way (2026-12-01; the user: "remove those five too"):**
`server-soak` (`test/movement-soak`), `server-scenery` and `Project_Dawn-scenery`
(`feat/scenery-generators`), `Project_Dawn-theme` (`feat/ui-theme`) and `Project_Dawn-zone`
(`feat/gm-flight`), with their local branches. Each was checked first: fully inside the deploy
branch, nothing uncommitted, only build output beside the committed files (the GM-flight
worktree also held a loose export from November 30 in its `builds` folder, no zip; it went
with the folder). The copies of `feat/scenery-generators` (both repos) and `feat/gm-flight`
(client) on GitHub were left alone. What remains: the two main checkouts and the two
`feat/public-hosting` worktrees. Any worktree path for those five in an older note is history.

## 19. Deployed (2026-12-01 20:57 UTC; the user's redeploy)

The journal the user pasted, read line by line:

- **The stop (20:57:03):** `connections=0 pending_saves=0`, then `world closed saved=0
  unsaved=0`. Nobody was online. The old process (`e3d0407`) had run 22 h 33 min.
- **The start (20:57:47):** `starting projectdawn-server build="5847ba2" ... min_client=0.4.0
  dev_cmds=false rate_limit=false roamers=on terrain=400x400 cells of 10 m, floor 0, hash
  f569ade0c331 obstacles=45524 prisms (30529 walk, 32898 sight), hash 403bdbc67c4c`. Every
  value is the one the sheet and the To-Do name.
- **Two warnings, both expected:** the host's `.env` asks for a minimum client of 0.1.0 and
  the compiled 0.4.0 stands (`asked=0.1.0 in_force=0.4.0`; the line can come out of `.env`),
  and the login rate limit is off (the standing tailnet setting).
- **The world:** `wandering wildlife roamers=on slots=66 animals=84 roam_map_share=51.1%`,
  `loaded persisted corpses count=15`, `ledger swept ... carried=85 deleted=85`, `ledger check
  mismatches=0`. No migration ran (none was due) and no error line.

The same start carries the walk soak's two fixes (server `9c83522`, inside `5847ba2`).

**From this start** the `05ccfdd` zip is refused at login; the zip to send is
`builds/ProjectDawn-alpha-fb88546.zip`. `town_rebuild_checklist.md` (60 rows) is runnable.
Nothing is ticked: the To-Do entry waits for the sheet.
