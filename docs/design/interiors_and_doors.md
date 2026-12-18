# Interiors and doors

Planned 2026-12-18. The user, on the deployed Coldrun: "Every building needs an interior and the
doors need to open and close." Nothing is built yet. Section 8 lists the decisions, each with a
recommendation.

## 1. What exists today

- **The buildings are hollow shells that nobody can enter.** The kits (`tools/blender/town_kit.py`,
  `harbour_kit.py`) build each storey as four wall slabs round an empty middle, with real holes cut
  for the windows. A door is either shut, meaning a fixed timber leaf fills the doorway and the
  painted door is a decal in front of it, or standing open (`Opening(..., closed=False)`). Only the
  fish hall's door stands open. The smithy and the counting house have open arcades. There is no
  floor between storeys, no stair and nothing inside. The keep and the light tower are solid blocks
  with a painted door, and the round towers are solid cylinders.
- **What has to change:**
  - In Coldrun: 49 townhouses (about 165 storeys), 4 fisher cottages, and the smithy, counting
    house, fish hall, inn, chapel, watch house, keep, light tower, sawmill and shipyard shed. About
    8 round towers and 4 gatehouses on the wall.
  - Outside it, built in GDScript (`zone_town.gd`, `ZoneProps`): the Old Watch's tower and
    waystation, the farm's barn and the windmill. The sheds are open posts and a roof, so they
    already count as interiors. The Broken Crypt is a roofless ruin, and the Sunken Barrow's door
    belongs to the dungeon epic.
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
  room below and a floor to the room above. They also make windows impassable: no window hole is
  2 m tall.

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

A door is declared by whatever builds it: Blender for Coldrun (into `coldrun.json`), or GDScript
for the Old Watch, the farm and the mill. For each door the declaration gives:
- the hinge point and the closed leaf's outline, base and top;
- the way it swings;
- its middle, which is what reach is measured to.

`export_obstacles.gd` collects every door into a new section of the obstacle file (version 3),
so a door's id is its index there. Both sides read the same bytes, and the hash covers the
doors, so `check_obstacle_lockstep.gd` holds them with everything else.

### Server

- **One switch per door.** Each door's closed leaf is a prism carrying a door flag. The world
  keeps one open-or-shut switch per door, and every question the obstacle data answers (walking,
  standing, ceilings, placement, sight) skips a door prism whose door is open.
- **The open leaf is never solid.** It is drawn swung back against the wall, and is not a solid,
  so an opening door can never push or trap anyone.
- **Using a door.** A new intent `UseDoor { door }` (appended to `ClientWorldMsg`) toggles the
  door when all of these hold:
  - the player is alive;
  - the player is within reach, `DOOR_REACH` (3.5 m from the body to the door's middle, measured
    on the server's own position);
  - the door is unlocked (none are locked in this build);
  - the player is inside a small per-player rate limit.

  A refusal says why (too far, or someone in the way) and costs nothing.
- **A door never closes on a body.** Closing is refused while any living body (a player, a mob or
  a pet) stands where the leaf would be, measured as the leaf grown by the body's radius. This is
  Ultima Online's rule, and it is also what stops a closing door being used to push a body through
  to the other side.
- **Doors close by themselves** (decision 3). After `DOOR_CLOSE_SECS` an open door closes, or
  waits and tries again while the doorway is occupied.
- **What the server sends:**
  - `DoorState { door, open }` (appended to `ServerWorldMsg`) to every player in the world when a
    door changes. There are at most a few hundred doors, so no view filtering is needed.
  - On entering the world, `DoorStates { open }`: the list of doors standing open.
  - Doors are not saved: a restart closes every door.
- **Mobs and doors** (decision 4). A mob that can open doors, and whose step is held by a closed
  door, opens it as a player would. Every other mob held at a closed door is held there like at
  any wall: it evades after a second and gives up after 8 s (rule C5).
- **Placement treats every door as open.** The pocket test (`can_leave`) and `place` always do, so
  a body is never moved out of a room merely because its door is shut. A body inside a shut room
  can open the door itself.

### Client

- **Door leaves are separate.** Each leaf is its own node, with the leaf meshes exported beside
  the parts. A door's state comes from the server, and the leaf swings to it over about half a
  second.
- **Clicking.** A right-click within reach sends `UseDoor`, through the interact verb as with
  signs (`Targeting.interact_at`). A left-click does nothing, because a door is no target. The
  client asks only when within reach and alive; the server decides.
- **Prediction.** The client's own movement rule (`zone_obstacles.gd`) skips open doors exactly as
  the server does, so the body stops at a shut door instead of being pulled back by the server.
- **Camera.** A closed door stops the chase camera, as walls do.

## 4. Interiors

Every building gets an inside, built by the kits from a few room plans (decision 1 decides how
many storeys):

| Building | Inside |
|---|---|
| Townhouse (49) | Ground floor: a shop room (counter, shelves, crates) or a hall (hearth, table, benches, a dresser), with a back room. A straight stair along a side wall to each floor above. Upper floors: bedrooms (beds, chests, a washstand). The top floor under the roof: an attic (rafters, sacks, a broken chair). |
| Inn | Common room (bar with casks, tables, benches, hearth). Kitchen behind. Guest rooms upstairs. |
| Counting house | Hall behind the arcade (clerks' desks, ledgers, a counter). A strongroom with chests. The Compact's office upstairs. |
| Chapel | Nave with pews, Vethis's altar with candles, a vestry. |
| Watch house | Guardroom (table, weapon racks, cots), a cell with a barred door. |
| Keep | Hollowed. A great hall, a stair in the thickness of the wall to an upper hall and to the roof's battlements. |
| Towers and gatehouses | Hollowed. A stair to the wall-walk (decision 2). |
| Light tower | Spiral stair to the lamp. |
| Fisher cottages | One room: nets, a stove, a cot. |
| Fish hall, smithy, sawmill, shipyard shed | Already open. They get their tools and benches. |
| Old Watch tower | A stair up to its top, a lookout. |
| Waystation | Common room and bunks. |
| Barn | Stalls and hay. |
| Windmill | Millstones and a ladder-stair. |

**How each part works:**
- **Floors and stairs** follow the rules in section 1:
  - Each storey's floor is a slab whose underside is at least 2.4 m above the floor below.
  - A stair is treads 0.2 m high and 1.1 m wide, each one a floor.
  - The slab above a stair has a stairwell cut wide enough that no tread has the slab within 2 m
    of it. The bake's existing checks (`check_standables`, `check_tor_climb`'s kind of walk)
    prove every floor can be reached and left.
- **Doorways** inside are 1.1 m wide or more: the body is 0.8 m across, and the resolve needs
  room to slide.
- **Windows** stay the holes they are. From inside you see out (the pane is drawn on the outside
  face only); from outside the panes stay as now (decision 7). No window hole is 2 m tall, so no
  body passes through one. A new build check holds that.
- **Furniture** is one kit of convex pieces: tables, benches, chairs, beds, chests, shelves, a
  counter, casks, a hearth, pews, an altar, racks, cots, sacks. The pieces are placed by a seeded
  layout per room, and each is a solid that can be stood on, as everything is. The z-fight and
  stacked-object gate from 2026-12-17 already covers them.
- **Light.** Each lived-in room has a hearth or a lamp that is lit at night, plus a dim day glow
  through the windows. Interior lights fade out with distance (Godot's light distance fade), so
  only the few nearest are drawn. The scenery check's light budget counts lights within any 60 m,
  not the whole town.
- **Performance.** Interiors go in their own parts, one per district, drawn only within about
  60 m. Estimated: about 200 rooms, about 120,000 triangles (the town is 219,244 now), and about
  6,000 more obstacle prisms (48,389 now).

## 5. Exploit ledger (each line becomes a test)

1. **A door is the server's.** A client that draws a door open still walks into the server's
   closed door. Test: a walk at a shut door stops at it; opened, it passes.
2. **Reach and liveness are checked from the server's position.** Test: a `UseDoor` from 10 m,
   from a dead body, or naming a door id that doesn't exist does nothing.
3. **A closing door never moves a body.** Test: closing with a player, a mob or a pet in the
   doorway is refused, the auto-close waits, and nothing is placed through the door.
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
9. **Windows are not doors.** The build refuses a window hole 2 m tall or more.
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
- A DLL rebuild, the minimum client raised (0.10.0), and the zip and the redeploy together.
- No migration and no SQL.
- `feat/public-hosting` places `UseDoor` in `intent_class` when it next merges the deploy branch.

## 8. Decisions

1. **How much inside.** Every storey, reached by stairs (recommended), or ground floors only (the
   storeys above shut off by a ceiling).
2. **Towers, gatehouses and the keep.** Stairs up to their tops and the wall-walk (recommended:
   the town's walls become walkable, and a fall from them costs what its height costs), or shut.
3. **Doors close by themselves.** After 20 s, never on anyone in the doorway (Ultima Online's
   rule; recommended); or 5 s (EQEmu's default for code-made doors); or doors stay as left.
4. **Mobs and doors.** Humanoids and the undead open an unlocked door in their way, and animals
   don't (EQEmu's default; recommended). Or no mob opens doors, so a building becomes a refuge: the
   mob gives up and heals.
5. **Locks.** None in this build, so every door opens for everyone (recommended). Locks, keys and
   lockpicking come with "Doors & locks".
6. **Service NPCs indoors.** Brom behind a counter inside his shop and Thalia inside the counting
   house, EverQuest's merchants (recommended); the other four stay where they are. Or everyone
   stays where they are.
7. **Windows.** You see out from inside, and nobody sees in from outside (recommended). Or glass
   that can be seen through both ways (costs more, and shows every room's contents from the
   street).
8. **The order.** Doors and interiors together in one ship (recommended), or doors first.
