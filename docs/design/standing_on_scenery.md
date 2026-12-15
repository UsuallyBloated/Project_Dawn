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

**All seven DECIDED 2026-12-09 (user: "yes to all seven, go ahead and build it"), each as
recommended.**

## 9. As built (2026-12-09)

Slices 1 and 2 together, on `feat/swimming-air` in both repos (server `ec8f09c`, `fa5af01`
and `915063f`; client `a2465f9`, the sheet `6748cce`, rule A11 `1864c44`; local, not pushed).
No wire change, no migration. Where it differs from section 3, or adds to it:

- **The span rule (3.3), as written in code.** A body's span is its feet and how far up it
  may step (`Span::on_foot`: 0.5 m; `Span::in_air`: 0). A prism whose base is at least a body
  height (2 m) above the feet never meets the body (walked or swum under). Otherwise a solid
  that is not standable meets it from the ground up, whatever its base (a column: a tree's
  crown over a crouching body is still a tree), and a standable one meets it only if its top
  is above feet plus the span's step. So "a solid entirely under the body is walked over"
  holds for standable tops only; nobody walks over a rock.
- **The ceiling** is asked over the body's whole radius, not at its middle (a body under a
  deck's edge is under the deck), and stops a rising jump and a rising swimmer.
- **The fall integrator is the exact parabola** (`vy - g dt`, `y + vy dt - g dt² / 2`): the
  old per-tick step lost 0.17 m off a jump's top at 20 Hz. The server's jump peaks at 1.225 m;
  the client's body, integrated per frame by Godot, at about 1.28 m. Content keeps out of that
  gap (below).
- **Content rules**, held by `tools/check_standables.gd` in `check_all.ps1` (24 checks now):
  every standable top can be reached from walkable ground or another top by a step or a jump
  (REACH, a jump's reach taken as 1.0 m), can be left the same way (LEAVE), is not under
  water (DRY), has no rise in the band 1.1 to 1.4 m that the client reaches and the server
  might not (JUMP), and hides no column whose top is under the floor (HIDDEN: a spire's foot
  stone sunk in the dais would be a wall nobody can see). 21 tops, no failure.
- **The walk-out proof jumps.** `nobody_jumps_out_of_the_zone` runs the real body step from
  every free walkable triangle with the jump held, over the compiled obstacles; no jumper
  stands on unreached ground that runs to the plate's edge or spreads past eight triangles,
  and single-triangle ledges a jump reaches are perches the evade rule covers.
- **The remote hop is retired.** A peer's jump arrives as its Positions; the `PlayerJumped`
  cue is still sent and `RemotePlayer.play_jump` kept as the hook for a jump clip.
- **The content.** The Coldrun bridge (map 1260, 693: a deck at 29.0 m, 0.3 m thick, 4 m
  wide, 30 m long, rails, three piers, steps at both ends); two lookout tors (map 226, 292 and
  -414, 228: three tiers 0.95, 1.4 and 2.3 m above the high side's ground); the Ossuary's
  dais (a standable column 29.6 m round sunk 5 m into the hill, so it has no underside to walk
  under; the spires, arches and stones on it stand on its top); the Wraith Gate's steps and
  the crypt's two slabs at 0.45 m each. Renders: `F:\Projects\terrain_sample_renders\standing_pass_1`.
- **Mobs and pets** step and walk under by the same span and never jump (`Span::on_foot` in
  their step, `footing` for their height); there is no integration test of a mob held below a
  tor, the rule being the stuck clock's, which is tested below cliffs.
- **The walk soak** stands columns, standable blocks (some lifted, some sunk) and bridges on
  its random grounds and jumps; its tick rules hold a body never inside a solid it meets,
  never on a top it did not step or jump onto, and never under a top it was not under.
- **Flagged, not built:** `place` does not know the zone's edge, so a body moved out of a crag
  at the mountains' foot could be set past the face (only if new rocks ever cover a saved
  position); the dais's outer 0.4 m band is a floor at the dais's height; a refused jump still
  sends the `PlayerJumped` cue (cosmetic; fixed 2026-12-12, section 11); upstairs (slice 3).

## 10. Every object stood on (2026-12-11)

The user, after the water build's first play: "characters dont appear to be able to jump on
top of some objects still, like walls and barrels", then "If it is an object of any size, the
player can stand on it", "we arent trying to achieve realism", and on keeping tree crowns
walk-through: "that is something a player should pass through". Decision 1 of section 8 is
reversed: every solid that stands in a body's way is a floor.

- **The rule, in the bake only** (`ZoneObstacleBake._emit`). A solid that stands in a body's
  way (`stands_in_way`, unchanged) is written with `FLAG_WALK | FLAG_STAND`: crates, barrels,
  walls, fences, boulders, crags, trunks, tents, carts, houses and their roofs. Its top is flat
  at its highest corner whatever its shape, so a body on a boulder or a roof stands level with
  its peak. A solid a body walks under (a tree's crown, a lintel, a lantern, a sill) stands in
  nobody's way and is still no floor. The server and the client read the flag from the file,
  so neither changed: no code on the server's movement, no wire change.
- **Solids resting on solids.** A solid is judged from the floor it rests on, and that floor
  can now be another solid's top: a merlon on a wall, a crate on a crate, a roof on the thin
  walls round its room, an arch's stone sunk into its pier. `standable_floors` finds them
  lowest first, again and again until no more are (a grid, `Floors`, keeps it quick).
  `floor_under` takes the highest floor that lies at least `WALK_MIN_HEIGHT` under the solid's
  top and meets it from above (the floor holds the solid's middle or a corner, or the solid
  holds one of the floor's); before, a floor had to be within `WALK_REACH` over the solid's
  underside and hold its middle or a corner. The 31 new walls whose underside is within 2 m
  of the ground are all pieces on their own support (stake points, lamp caps, a spit over a
  fire, the Ossuary's spires), so no open ground became blocked.
- **The checks.** `check_standables.gd` holds the pieces built standable to REACH and JUMP as
  before, and every top to LEAVE, DRY, HIDDEN and ON; ON now asks what a body on a top meets
  as it would on the ground (an underside within `WALK_REACH`), so a winch or a lantern over a
  top is walked under there too, and tree crowns are exempt. `check_tor_climb.gd` holds each
  tor's tiers, not the spires and boulders on them. New on the server:
  `nobody_climbs_out_of_the_zone` reads every chain of jumps over the tops, generously (a jump
  lifts the feet its full 1.225 m and carries as far as a Selo's-hasted run over its airtime,
  further when it drops), from walked floor onto tops, top to top and down onto floor, with
  ledges carried on from; no chain reaches ground that leads to the plate's edge or spreads
  wide. It reaches 19,068 of the 31,380 tops. `a_stair_up_a_cliff_is_a_way_out` plants a stair
  of crates up a 30 m cliff in a walled basin and requires the proof to find it (and a stair
  stopped at 15 m not to).
- **What changes in play.** A jump lands on anything up to about 1.2 m over the feet, and a
  body climbs taller things one onto the next. A mob still never jumps: its reach is measured
  in 3D (1.8 m), so it still hits a body on a crate beside it, and one it cannot reach evades
  after a second and gives up after eight (C5), so a top is a way out of a fight and never a
  way to kill from. The wanderers' spawn spots keep clear of the new floors in the air too
  (`spot_ok` asks with a column).
- **Shipping.** The obstacle file is new on both sides (44,892 prisms, 31,380 in a body's way
  and stood on, hash `46f73ed1402d`), and the minimum client is 0.5.1 so a 0.5.0 build, which
  stops at every barrel the server stands a body on, is refused at login.

## 11. Two fixes after the ship (2026-12-12)

- **Only a jump the server took is shown.** The cue (`PlayerJumped`) used to go out on the
  `jumping` flag's rising edge, before the movement step decided anything, so a press the
  server turned down (in the air, afloat, flying, rooted, stunned, mezzed) still showed the
  other players a hop. Now the Move handler only asks for a jump (`note_move_jump`), the
  movement step marks one it takes (`jump_taken`), and the relay runs at the end of the
  movement step (5c, after the cell changes), still at most one a half second
  (`take_jump_relay`) to the players who can see the jumper, never the jumper. The walk soak
  holds the mark to the jump its own rule says the body takes.
- **A mob below a top really gives up.** Section 10's "gives up after eight (C5)" was not
  true for a small top. An integration test (`a_mob_below_a_crate_gives_up_on_a_player_on_its_top`:
  a Cleric on a 2.6 m crate Smites a dummy) found the dummy circling the crate for good: at
  each corner it swung out wide, found the next 3 m toward its target open, ran back in
  straight for a second, and that clear second ended its stuck clock, so the 8 s never ran
  out. It evaded most of the time but not all (a Smite landed 18 s in), so a player on the
  crate could chip it down at no risk. The stuck clock now counts a step toward its clear
  second only when the whole way to the goal is open for a body, and never a glance
  (`Stride`: clear, glance, held); a target on a top the mob cannot climb is never on an
  open line, so it gives up after 8 s, walks home and heals, whatever it lost meanwhile.
  The check is asked only while a mob's clock runs. Rule C5 says so.
- **The mob soak** (server `8b80bad`; `world/fuzzing/mobs.rs`, fuzz target `mob_chase`). The
  crate fight was found by a test written by hand; nothing held the mobs the way the walk soak
  holds a player. The soak plays random chases through a mob's real AI step on the walk soak's
  grounds plus one or two tall perches (2 to 5 m): a wounded mob set on a player who stands on
  the ground or the highest top at a random spot and moves now and then (half the stands a
  minute long). Every tick the mob is out of every solid at its own height, out of swimming
  depth, on a floor, never climbed more than a step, swinging only within reach (1.2 times its
  melee range, in 3D); a chase of a player who stands still ends within the stuck clock's bound
  (the straight line's time three times over, plus 21 s); a walk home ends at home, healed. A
  chase that leaves the plate is ended and counted (the soak's grounds drop to the floor at
  their edge with no face; the zone's edge is mountains nobody reaches). 1,000 chases in every
  `cargo test`, 20,000 on request; a failure prints the chase's bytes to replay. Eight planted
  faults each fail it. Its two finds, each with its own fix and test:
  - **A mob under a bridge** its target stood on stood there for good: its step was aimed
    straight up (`step_toward` is 3D) and counted clear, so no stuck clock ever started; it
    neither evaded nor gave up, open to a second player beside it. A step with less than 5% of
    its length over the ground is held now (`a_mob_under_a_bridge_gives_up_on_a_player_on_its_deck`).
  - **A mob stepping off a top more than a step high** ended overlapping that top's side (its
    middle had left the top, not all of it); its next step began inside a solid, was spent by
    the placement search (`clear_of_at`, which looks round in rings) and shoved it 1.5 m in a
    tick, round the far side of the deck. It slides clear by the overlap now
    (`Obstacles::pushed_clear_at`, the push a step's pieces use) or the step is held. Players
    never end inside a solid (the walk soak), so they never meet that search mid-walk.
  - **A mob beside a crate whose top is exactly a step over its spot**, the ground falling away
    toward the crate (the coverage-guided fuzzer's find, an hour of `mob_chase` in WSL, server
    `feddee0`): a stride on, the top is a fraction past a step and a wall, so the slide just
    above pushed the mob back where it began (or, from another side, three steps forward and
    a fourth slid back past the start, a loop), and every step was judged clear. No stuck clock
    started; it stood there for good, neither giving up nor evading. The slide must now leave
    the body at least a real step's worth along its aim, or the step is not taken and is held.
    Both of the fuzzer's inputs are kept as `the_chases_the_fuzzer_found_keep_the_rules`,
    played in every `cargo test`.
  - **A mob held along a wall that looped** (the fuzzer's third find, server `5789687`): it
    worked a metre closer than where its stuck clock began, which cleared the clock, drifted
    back out and was held again, a lap of about five seconds, so the clock never reached eight.
    A clock cleared by progress now leaves a mark (the goal, the distance, the time), and a
    clock that starts again on the same goal within `MOB_STUCK_SECS` counts progress from the
    nearer of the mark and where it is held. A moving target carries the mark for 8 s only; a
    state change drops it. Its input is the third in the same test.

