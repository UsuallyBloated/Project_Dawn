# Interiors and doors

Planned 2026-12-18. The user, on the deployed Coldrun: "Every building needs an interior and the
doors need to open and close." **All eight decisions answered 2026-12-22 (section 8), and the build
started the same day on `feat/interiors` in both repos.**

## 1. What exists today

- **The buildings are hollow shells that nobody can enter.** The kits (`tools/blender/town_kit.py`,
  `harbour_kit.py`) build each storey as four wall slabs round an empty middle, with real holes cut
  for the windows. A door is either shut, meaning a fixed timber leaf fills the doorway and the
  painted door is a decal in front of it, or standing open (`Opening(..., closed=False)`). Only the
  inn's stands open, and only the inn has a room behind it (a common room; its two upper floors have
  no stair to them). The smithy's ground floor is walked into through two arches, the counting house
  has an arcade, the fish hall is a roof on piers. There is no floor between storeys anywhere else,
  no stair and nothing inside. The keep and the light tower are solid blocks with a painted door, and
  the round towers are solid cylinders.
- **What has to change:**
  - In Coldrun: 49 townhouses (about 165 storeys), 4 fisher cottages, and the smithy, counting
    house, fish hall, inn, chapel, watch house, keep, light tower, sawmill and shipyard shed. About
    8 round towers and 4 gatehouses on the wall.
  - Outside it: nothing any more. The Old Watch, the farm and the windmill went with the old
    ground when the valley replaced it (2026-12-22). What stands out there now is camps, dens
    already walked into and roofless ruins, and the Sunken Barrow's door belongs to the dungeon
    epic. "Every building" is Coldrun's.
- **The server knows the solids, but only as fixed data.** `world/obstacles.rs` holds every solid
  as a prism (an outline, a base, a top, and walk, stand and sight flags). The data is baked by
  `tools/export_obstacles.gd`, compiled in and hashed. Movement, standing, ceilings, placement and
  line of sight all read it. Nothing in it can change while the server runs, so a door cannot
  open there today.
- **The rules a body lives by (all in force):**
  - The body is 0.4 m wide and treated as 2 m tall.
  - It steps up 0.5 m and jumps 1.225 m.
  - A solid whose underside is 2 m or more above the feet is walked under. Any other solid is a
    wall.
  - Every solid's flat top can be stood on.

  These rules already make floors and stairs possible: a floor slab 2.6 m up is a ceiling to the
  room below and a floor to the room above. They nearly make windows impassable: a hole under 2 m
  tall lets no body through. The chapel's are taller (its side windows 2.8 m, the one behind the
  altar 2.6 m), so every pane becomes a thin solid that stops a body and blocks no sight.

## 2. How other games do doors (read in their server code, 2026-12-18)

**EverQuest, from EQEmu's source (`zone/doors.cpp`, `entity.cpp`, `mob_ai.cpp`):**
- Clicking a door toggles it. A locked door needs a key in the bags, or the lockpicking skill at
  least equal to the door's lock value. A GM always opens.
- An open door shuts itself on a per-door timer. Doors made in code use 5 s; the rest come from
  the database.
- NPCs open unlocked doors while they walk (`OpenDoorsNear`, `HandleDoorOpen`). Animals don't
  unless a server rule allows it.
- Door states are sent to everyone entering the zone (`OP_SpawnDoor`), and every change to the
  players nearby (`OP_MoveDoor`).
- **The server itself does not treat a closed door as a wall.** Collision is the client's
  business, so a modified client could walk through doors. We must not copy that: our server
  moves every body.
- There is no general rate limit on clicking doors.

**Ultima Online, from RunUO and ServUO's `BaseDoor.cs`:**
- An open door shuts after 20 s and re-checks every 10 s.
- It never shuts on anyone standing in the doorway: it waits until the doorway is clear.
- A player must be within 2 tiles to use a door.
- A locked door opens for a key in the backpack, and is "usable from the inside".

## 3. Doors

### Where doors are declared

A door is declared by whatever builds it: Blender, for Coldrun, into `coldrun.json`. For each door
the declaration gives its leaves (one, or a pair), where each hangs, which way it swings and which
model it wears. Its shut leaf is one more solid of the building it belongs to, marked as a door.

`export_obstacles.gd` writes that solid as a prism with a door flag (obstacle file version 3). A
door's id is its place among the file's door prisms, so both sides count the same doors from the
same bytes, and the hash covers them. The client finds each declared door's id by where its leaf
stands, and a check holds the two lists to each other.

### Server

- **One switch per door.** Each door's closed leaf is a prism carrying a door flag. The world
  keeps one open-or-shut switch per door, and every question the obstacle data answers (walking,
  standing, ceilings, placement, sight) skips a door prism whose door is open.
- **The open leaf is never solid.** It is drawn swung back against the wall, and is not a solid,
  so an opening door can never push or trap anyone.
- **Using a door.** A new intent `UseDoor { door, open }` (appended to `ClientWorldMsg`) names a door
  and how it is to stand, so two people clicking the same door at once both get what they asked for.
  It is done when all of these hold:
  - the player is alive, on their feet and not flying;
  - the player is within reach, `DOOR_REACH` (3.5 m from the body to the door's middle, measured
    on the server's own position, height included, so nobody works a door through a floor);
  - no wall stands between the body and the doorway;
  - the player is inside a small per-player rate limit.

  No door is locked in this build. A refusal says why (too far, or someone in the way) and costs
  nothing.
- **A door never closes on a body.** Closing is refused while any living body (a player, a mob or
  a pet) stands where the leaf would be, measured as the leaf grown by the body's radius. This is
  Ultima Online's rule, and it is also what stops a closing door being used to push a body through
  to the other side.
- **Doors close by themselves** (decision 3). After `DOOR_CLOSE_SECS` (10 s) an open door closes,
  or waits while anyone is in the doorway or about to be.
- **What the server sends:**
  - `DoorState { door, open }` (appended to `ServerWorldMsg`) to every player in the world when a
    door changes. There are at most a few hundred doors, so no view filtering is needed.
  - On entering the world, `DoorStates { open }`: the list of doors standing open.
  - Doors are not saved: a restart closes every door.
- **Mobs and doors** (decision 4). A mob that can open doors (everything but an animal) counts a
  shut door as a way through when it looks for one, and opens it when it gets there. Every other mob
  held at a shut door is held there like at any wall: it evades after a second and gives up after
  8 s (rule C5). A pet opens doors by the same rule: a skeleton does, a wolf waits.
- **Placement treats every door as open.** The pocket test (`can_leave`) and `place` always do, so
  a body is never moved out of a room merely because its door is shut. A body inside a shut room
  can open the door itself.

### Client

- **Door leaves are separate.** Each leaf is its own node, with the leaf meshes exported beside
  the parts. A door's state comes from the server, and the leaf swings to it over about half a
  second.
- **Clicking.** A right-click on the leaf, shut or swung open, sends `UseDoor`, through the
  interact verb as with signs (`Targeting.interact_at`). A left-click does nothing, because a door is
  no target. The client asks only when within reach and alive; the server decides.
- **Prediction.** The client's own movement rule (`zone_obstacles.gd`) skips open doors exactly as
  the server does, so the body stops at a shut door instead of being pulled back by the server.
- **Camera.** A closed door stops the chase camera, as walls do.

## 4. Interiors

Every building gets an inside, built by the kits from a few room plans (decision 1 decides how
many storeys):

| Building | Inside |
|---|---|
| Townhouse (49) | Ground floor: a shop room (counter, shelves, crates) or a hall (hearth, table, benches, a dresser), with a back room. A stair to each floor above. Upper floors: bedrooms, a weaver's room, a clerk's, stores. The top floor stands open to the rafters. |
| Inn | Common room (bar with casks, tables, benches, hearth). Kitchen behind. Guest rooms upstairs. |
| Counting house | Hall behind the arcade (clerks' desks, ledgers, a counter). A strongroom with chests. The Compact's office upstairs. |
| Chapel | Nave with pews, Vethis's altar with candles, a vestry. |
| Watch house | Guardroom (table, weapon racks, cots), a cell with a barred door. |
| Keep | Hollowed. A great hall, a stair in the thickness of the wall to an upper hall and to the roof's battlements. |
| Towers and gatehouses | Hollowed. A stair to the wall-walk (decision 2). |
| Light tower | Spiral stair to the lamp. |
| Fisher cottages | One room: nets, a stove, a cot. |
| Smithy | Its forge floor is open already: it gets its tools, and a stair to Hadrik's rooms over it. |
| Fish hall | A roof on piers: benches, scales, barrels, a gutting table. |
| Sawmill, shipyard shed | Shut shells today. They get wide doors and their work inside. |

**How each part works:**
- **Floors and stairs** follow the rules in section 1:
  - Each storey's floor is a slab whose underside is at least 2.4 m above the floor below.
  - A stair is treads about 0.2 m high and 1 m wide or more, each one a floor.
  - The slab above a stair has a stairwell cut wide enough that no tread has the slab within 2 m
    of it. A walk with the game's own step, up every stair of every building and down again, proves
    every floor can be reached and left.
- **Stairs are joinery and masonry, never a pile of blocks** (decision 1, the user: "Design the
  stairs well. dont just make them a stack of blocks, please"). One generator, several designs, each
  with its real parts and used where it belongs:
  - a closed-string timber flight: strings, nosed treads, risers, a newel at each end, turned
    balusters, a moulded handrail, a cupboard under it;
  - the same with a turn: winders round a newel, or a half landing and a second flight;
  - a stone spiral round a newel post, for the towers and the light tower;
  - a stone flight in the thickness of the keep's wall;
  - a steep ship's ladder with rails, for a loft.
- **Doorways** inside are 1.1 m wide or more: the body is 0.8 m across, and the resolve needs
  room to slide.
- **Windows** are glass seen through both ways (decision 7, the user: "Would love if we could see
  in/out"): a lead lattice with nearly clear panes near by, turning to today's painted glass with
  distance, where nobody can tell a room from a picture of one and the rooms need not be drawn. A
  pane stops a body. It never stopped a sight line on the server, and doesn't now.
- **Furniture** is one kit of convex pieces: tables, benches, chairs, beds, chests, shelves, a
  counter, casks, a hearth, pews, an altar, racks, cots, sacks. The pieces are placed by a seeded
  layout per room, and each is a solid that can be stood on, as everything is. The z-fight and
  stacked-object gate from 2026-12-17 already covers them.
- **Light.** Each lived-in room has a hearth or a lamp that is lit at night, plus a dim day glow
  through the windows. Interior lights fade out with distance (Godot's light distance fade), so
  only the few nearest are drawn. The scenery check's light budget counts lights within any 60 m,
  not the whole town.
- **Performance.** Each building's inside is its own mesh, drawn only from near by. Estimated:
  about 200 rooms, and about 6,000 more obstacle prisms.

## 5. Exploit ledger (each line becomes a test)

1. **A door is the server's.** A client that draws a door open still walks into the server's
   closed door. Test: a walk at a shut door stops at it; opened, it passes.
2. **Reach and liveness are checked from the server's position.** Test: a `UseDoor` from 10 m,
   from a dead body, or naming a door id that doesn't exist does nothing.
3. **A closing door never moves a body.** Test: closing with a player, a lingering body, a mob or a
   pet in the doorway is refused, the auto-close waits, and nothing is placed through the door.
4. **Sight.** A shut door blocks spells, arrows and a mob's notice; an open one doesn't. Test: a
   Smite through a shut door is refused, and through the open door lands.
5. **The door dance gains nothing.** Opening the door, hitting the mob and shutting it again: the
   held mob evades after a second, and the stuck clock's mark sends it home after 8 s in all.
   Test: a mob held at a shut door gives up and heals.
6. **No way out of the zone.** The walk-out and climb-out proofs run with every door open (the
   most permissive case), the new floors, stairs, furniture and wall-walk included.
7. **Doors and placement.** A login or a respawn inside a room with a shut door stays inside.
   Test.
8. **Spam.** The per-player limit on `UseDoor`, and the hosting branch's intent budget (one more
   arm in `intent_class`).
9. **Windows are not doors.** Every pane is a solid. Test: a body walked and jumped at the windows
   of every building stays on its side of the glass.
10. **Old clients.** The minimum client goes up, because an old build draws no doors and no
    interiors where the server stands walls and floors.

## 6. Slices

1. **Doors** (server, wire, client), on the doors that exist now: every shut door becomes a real
   door, and buildings with no door get one (the keep, the light tower, the towers).
2. **Interiors**: ground floors, upper floors, stairs, furniture, lights, everywhere in section 4.
3. **Later, not in this plan:**
   - Locks, keys and lockpicking (the To-Do's "Doors & locks").
   - NPCs living inside (decision 6 moves only the two service NPCs).

Slices 1 and 2 ship together, in one zip and one redeploy, because an interior with shut doors
and a door with nothing behind it are each half a feature.

## 7. Cost to ship

- A protocol bump to `PD_W0035`. The vehicles branch, which also meant to take it, moves to
  `PD_W0036` at its merge.
- A DLL rebuild, the minimum client raised (0.11.0; the valley took 0.10.0), and the zip and the
  redeploy together.
- No migration and no SQL.
- `feat/public-hosting` places `UseDoor` in `intent_class` when it next merges the deploy branch.

## 8. Decisions (all answered 2026-12-22, the user's words quoted)

1. **How much inside:** every storey, reached by stairs. "Design the stairs well. dont just make them
   a stack of blocks, please".
2. **Towers, gatehouses and the keep:** "yes": stairs up to their tops and the wall-walk. A fall from
   them costs what its height costs.
3. **Doors close by themselves:** "Doors close by themselves after 10 seconds. can also be closed by
   player if they click on an open door."
4. **Mobs and doors:** "yes, sounds great.": humanoids and the undead open an unlocked door in their
   way, animals don't.
5. **Locks:** "none for now okay, but we need it eventually. Make note in to-do". The note is on the
   To-Do's "Doors & locks" line.
6. **Service NPCs indoors:** "Sounds good.": Brom behind a counter inside his shop, Thalia inside the
   counting house. The other four stay where they are.
7. **Windows:** "Would love if we could see in/out": glass seen through both ways. (The
   recommendation had been out only.)
8. **The order:** "Yes, please.": doors and interiors together, in one zip and one redeploy.

## 9. As built (2026-12-22 and 12-23, on `feat/interiors` in both repos)

**Doors.** As planned in section 3, with these numbers: reach 3.5 m to the doorway and 1.5 m of height
(`world/doors.rs`), a door shuts itself after 10 s, a hand works one at most every quarter of a second,
and a door about to be walked into (0.4 s ahead at a run) counts as having someone in it. A leaf stands
in a door prism of the obstacle file, whose flags are the wall's and one more; `ZoneDoors` hangs the
drawn leaves on them. A creature held at a shut door it can open opens it (`Entity::held_at_door`).
275 doors.

**Interiors.** 75 buildings with 619 rooms, landings and lookouts, in the kits of `tools/blender/`:

| Kit | What it makes |
|---|---|
| `stair_kit.py` | ten stairs: straight, dog-leg, quarter turn (each boxed in or open), newel spirals in wood and stone, a tower's stone steps out of its wall, a loft's, the keep's stone flight |
| `furniture_kit.py` | 76 pieces, each one model with its own solid |
| `interior_kit.py` | a room's linings, floors, casings, beams; stands things in it and never blocks a way |
| `room_kit.py` | what stands in each kind of room (a shop of five trades, a hall, a kitchen, a bank, a bar, a barracks, a nave...) |
| `house_kit.py` | a townhouse, outside and inside from one set of numbers; the fisher's cottage |
| `hall_kit.py` | the counting house, smithy, inn, chapel, Watch house, fish hall, sawmill, shipyard shed |
| `wall_kit.py` | towers, gatehouses, the harbour light, the keep, and the walk along the wall |

The pieces are named, and the game draws them by name (`indoors.glb`), so one made by the art agent can
take a piece's place without anything else changing. A new layout of the town reuses all of it.

**Windows.** Panes are solids 2 cm thick; the glass is seen through both ways near by and painted over
with distance, where the rooms are not drawn (`ZoneInsides`). What lies open to the air (the forge, the
fish hall, the towers' heads) has no glass before it: the build marks it (`open_air.py`), and it is drawn
as far off as the doors are.

**What holds it.** `check_rooms.sh` (in Blender: a body walks to every room and back, no flush faces,
nothing pokes through), `check_interiors.gd`, `check_held_up.gd` (nothing built hangs in the air; it
finds the keep of the 0.10.0 build), and in the server, by the real movement step on the compiled data:
every room walked to from the arrival point and left again, every door worked from both sides, the walk
along the wall, and nobody out of a room with the doors shut.

**What the last of those found.** Two in the movement rule itself, both live until this build:
- A jump on a stair could end between two treads. The search that puts a buried body somewhere free
  then set it down metres away, through the wall of the house. A player's floor now counts its width
  (`Terrain::body_floor`): the body comes down to the lowest floor it can reach with room all the way.
  So it also runs level over a gap it does not fit in, between crates or boulders, and jumps from there.
- Treads beside a jumping body became walls as its feet passed them. What it could step onto from the
  floor under it is no wall to it in the air.

And one in where a body is put. A login, a respawn, a port or a resurrection looked for level ground to
walk away over, and from a stair or a narrow landing found it through a wall. A player goes back where
they stood if a walk, a stair or a jump leads away from there (`Obstacles::place_player`).

**Beyond the plan.** An NPC's height is the floor laid over the ground at its place, so Brom and Thalia
stand on their buildings' floors. The town wall can be walked from the harbour round to the harbour,
through every tower and gatehouse.

**Not built:** locks (decision 5), anyone living indoors but the two shopkeepers, and a sound for a
door (the game is silent).
