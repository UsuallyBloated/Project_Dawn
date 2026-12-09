# Standing on scenery: bridges, flat tops, steps and the jump

**Status: DESIGNED 2026-12-09, seven decisions waiting on the user (section 8). Nothing built.**
The user, on the terrain list: "go ahead with 1 then 3", item 3 being "standing on scenery".

## 1. What exists today

- **The server knows one ground height per spot.** `Terrain::ground(x, z)` is the composed
  mesh (or the floor past it). Every body (player, mob, pet, corpse, bag) stands on it.
- **Scenery is a column.** `world/obstacles.rs`: each solid is a prism (a convex outline from
  above, a base and a top, a walk flag and a sight flag). For walking it is "a column of any
  height": a body is pushed out of it, never onto it, and never under it. Sight is already
  three-dimensional (a line is blocked only between a prism's base and its top).
- **Floors are drawn only.** Pieces a body should walk on (the Ossuary's dais, 0.9 m high and
  28 to 30 m across; the Wraith Gate's steps; the crypt's two steps) are built `solid = false`,
  so they are neither walls nor floors: a body walks through them at ground level. The walk-in
  buildings have rooms and no upstairs for the same reason.
- **The jump is cosmetic.** The client jumps its own body (7 m/s up, 20 m/s² down: about
  1.2 m and 0.7 s) and sends the rising edge on its next `Move`; the server relays it to
  watchers and never lets it move anything (the jump relay's own exploit note: "Don't let the
  flag become an input to position").
- **The client's body** is a `CharacterBody3D` that `move_and_slide`s over the terrain's
  collider, with the obstacle rule applied in GDScript after it (scenery is never a physics
  body, invariant L2). Godot's `CharacterBody3D` has no step-up of its own.

## 2. What other servers do

TrinityCore (a WoW server emulator) asks for the height under a body with the body's own
height in the question: `Map::GetHeight(phaseShift, x, y, z, vmap, maxSearchDist)` returns the
higher of the terrain-and-buildings height and the floor of the game objects under the point
(`Map.h`, master: `std::max(GetStaticHeight(...), GetGameObjectFloor(...))`). That is the shape
proposed here: "the ground" becomes "the highest floor under this point that the body could be
standing on, given where it is". How TrinityCore searches below z was not read and is not
claimed.

## 3. The design

### 3.1 What can be stood on

A new flag on a prism, `FLAG_STAND`: its top is a flat floor. Only pieces built as standable
get it (a `standable = true` on the client's `LowPoly` builder, recorded into the obstacle
bake). A pointed crag stays a column: standing on a flat plate at its highest point would look
like floating. A flat-topped rock, a bridge deck, a dais, a step or a crate is standable. The
obstacle file's version goes to 2 (the flag changes what a prism means).

### 3.2 The floor under a body

`Terrain::support(x, z, from_y)`: the highest of the ground and the top of every standable
prism whose outline holds the point, among those at or below `from_y + STEP_UP`. It replaces
`ground` wherever a body's footing is asked: the walking step, the fall, landing, placement,
corpses and bags, the floor snap. `STEP_UP` is the most a walker climbs onto without a jump
(proposed 0.5 m: a stair or a low step; stairs are stacked decks, since decks are flat).

### 3.3 A solid is a wall only where it meets the body

A prism stops a body only where its span (base to top) overlaps the body's (from its footing
plus `STEP_UP` to its head, `BODY_HEIGHT` 2.0 m, the client's capsule). So the deck a body
stands on is no wall to it, a step within `STEP_UP` is walked onto, a solid entirely under the
body is walked over, and **a solid whose underside is above the head is walked under** (a
bridge, an arch, an overhang). For every column standing on the ground today nothing changes.
`Obstacles::resolve` gains the body's height; mobs and pets use the same rule.

### 3.4 The jump

The server simulates it (decision 2). On the rising edge of a `Move`'s `jumping` flag, a
grounded body (on foot, not swimming, not flying, not dead, not rooted or stunned) is given an
upward speed of 7 m/s and falls by the fall model's 20 m/s², the client's numbers, held in
lockstep. In the air it lands on any floor it comes down onto, a standable top included; it is
pushed aside by any solid it meets, as a falling body is now. A fall's cost is measured from
the height the body left the ground, which for a jump is the apex, so a jump off a low deck is
free and a jump off a high one costs what its height costs. The flag only ever does what the
space bar does, and only when the server says the body is on the ground.

### 3.5 Water under a deck

A body over swimming depth is swimming only while it is at or below the floating height. A body
on a bridge over the Coldrun walks; one that steps off the deck falls into the river and is
caught by it if the water there is deep enough (the fall cushion). A swimmer passes under a deck
whose underside is above its head.

### 3.6 Mobs, pets, the wanderers

Mobs and pets step up onto what a walker steps onto, by the same `STEP_UP`, and never jump. A
target a mob cannot reach (on a top that takes a jump) holds the mob below it: its stuck clock
runs and after `EVADE_GRACE_SECS` it evades, after `MOB_STUCK_SECS` it gives up, exactly as
below a cliff. So a top reached by a jump is no place to kill from. Wanderers roam the ground
only (the roam map is built from the terrain).

### 3.7 What the client does

The body follows the same rule in GDScript after its `move_and_slide` (as the obstacle rule
already does): the floor under it is the higher of the terrain under its collider and the
standable top within `STEP_UP`, a solid is a wall only where it meets the body's span, and the
jump lands on a top. `check_obstacle_rule.gd` replays the server's answers through the GDScript
rule, so the two cannot drift. Decks stay out of the physics world (L2 unchanged): the body is
put on them by the rule, not by a collider. The camera's blockers and the click targets are
unchanged.

### 3.8 Content for the first slice

- **A bridge over the Coldrun**, a plank or stone deck on piers where a path wants to cross.
- **The floors that are drawn only today** become real: the Ossuary's dais (0.9 m, which then
  takes a step cut into it or a jump), the Wraith Gate's and the crypt's steps.
- **Two or three flat-topped crags or tors** reached by a jump, as lookouts.
- The terrain author's report gains: every standable top can be left (walked or dropped off,
  never a pocket), no top sits within a jump of ground the zone's walk does not reach (the
  mountains' faces stay unclimbable), and the walk-out proof walks decks and jumps too.

## 4. What changes on the wire

Nothing. The `Move` already carries `jumping`; the server starts reading it into the body's
vertical state. The `Position` fan already carries y, so watchers see the jump's real arc; the
cosmetic hop (`RemotePlayer.play_jump`) is then drawn on top of a real one and is retired or
kept for older behaviour (a call in the build).

## 5. Exploit ledger

1. **A forged jump.** The flag does only what the space bar does: one jump, from the ground,
   on the server's own clock; held in the air, spammed or sent while swimming, flying, rooted
   or dead it does nothing.
2. **A perch.** A top reached by a jump is above every mob (mobs do not jump): the evade rule
   holds there as below a cliff, so nothing is killed from it.
3. **Out of the zone.** A jump adds 1.2 m to what a body reaches. A face at 10 m cells rises at
   least 17 m in a cell, so a jump never tops one; the walk-out proof is extended to decks and
   jumps, and the author's report fails on a top within a jump of unreached ground.
4. **A pocket.** Every standable top must be leavable (the report); a body put somewhere is put
   on a floor it can leave (`place`, `can_leave`, both learning the span).
5. **Under the world.** A body is never put under a deck it cannot leave from under; a deck's
   underside is either on the ground (a dais) or a full body height above it (a bridge).
6. **A free fall.** The fall's cost is measured from the apex; a jump cannot reset it.
7. **Sight.** Unchanged: a body on a top sees over what it stands on, and a solid between two
   bodies blocks their line between its base and its top.
8. **The water.** A body on a bridge does not swim; a swimmer under one does not stand on it.
9. **A modified client.** It sends a direction and a jump flag; the server takes every step,
   jump and landing itself, so its own idea of the decks moves nothing.

## 6. Slices

1. **The rule:** `FLAG_STAND`, `support`, span-aware `resolve`, footing everywhere, the
   client's mirror and replay check, the first content (the floors, the bridge). Steps only.
2. **The jump** on the server, and the jump-reached tops.
3. **Upstairs** (later): stairs and an upper floor in the inn, the first ground at two heights
   indoors; with it, the start of caves.

## 7. Not in this design

Climbing; ladders; moving platforms; boats; player-placed objects; standing on other bodies.

## 8. Decisions (user)

1. **What can be stood on.** Only pieces built standable (flat tops: decks, steps, daises,
   flat-topped rocks); pointed rocks stay columns. *Recommended.* Alternative: every solid's
   top.
2. **The jump.** The server simulates it (7 m/s, 20 m/s², about 1.2 m), so a body can jump
   onto a crate or a flat rock; the `jumping` flag becomes an input, but only to start a jump
   from the ground. *Recommended*, as slice 2. Alternative: steps only, no jump.
3. **Under things.** A body walks or swims under a solid whose underside is above its head
   (bridges, arches). *Recommended.*
4. **Step height.** `STEP_UP` 0.5 m. *Recommended.* (A higher step climbs more without a
   jump; a lower one needs finer stairs.)
5. **Mobs.** Step up like players, never jump; a mob that cannot reach evades, as below a
   cliff. *Recommended.*
6. **First content.** A bridge over the Coldrun; the dais and the steps made
   real; two or three flat-topped lookouts reached by a jump. *Recommended.*
7. **Order.** Slice 1, then slice 2, both on `feat/swimming-air` with the rest of the terrain
   work, shipping with it; upstairs later. *Recommended.*
