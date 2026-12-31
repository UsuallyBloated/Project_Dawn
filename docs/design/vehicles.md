# Vehicles: ships, boats, mounts and machines that carry people

*Designed 2026-12-13. **Slices 1a (seats, 2026-12-15), 1b (boats, 12-16) and 1c (walking on
decks, 12-22) are BUILT, shipped on 2026-12-25 and live on the R720 since 2026-12-28** (server
`d6296e2`, zip `4aa36ce`, `PD_W0036`, minimum client 0.12.0); their three sheets are unrun. The
sections "As built" say what exists and where it differs from the sections above them. **The later
slices of section 7 and the building of section 3.10 have moved to
`docs/design/vehicles_damage_horses_ships_crafting.md` (2026-12-30)**, which has the user's answers
to them. **Every deed is free since 2026-12-30, until the game has prices**, one of each to a
character and NO DROP while it is free. Asked for by the user on 2026-12-12 and 12-13: "a solid
design for vehicles would be very wise", then "multiple characters should be able to ride on
the same vehicle and move around on the same vehicle without killing the server", with Space
Engineers and Star Citizen as references, then "Go ahead with the design doc". Reviewed
against the code the same night and revised ("i want this to be ironed out and ready when
Fable becomes available"; section "The review of 2026-12-13"). Of the fifteen decisions
(section 9) the user answered four on 2026-12-14; the rest are taken as recommended. The
build is handed off in `docs/design/handoff_vehicles_slice1.md`.
This design takes over from player flight (`docs/design/player_flight.md`, which never shipped by
itself): its two mounts are this design's first vehicles.*

## 1. What we want

- Several characters aboard one vehicle at once, **walking around on it while it moves**: a
  boat's deck, an airship's deck, a cart's bed, a griffon's saddle.
- Air, water and ground vehicles under one model.
- Later, vehicles players **build themselves** from parts (the Space Engineers idea).
- **The server stays cheap**: its cost grows with how many people are *walking*, not with how
  many are aboard, and a load test says how cheap, as a number.
- The project's standing rules: the server moves everything, a vehicle is no way out of a
  fight, out of the zone, through a wall or onto a perch, and nothing is duplicated.

## 2. What other games did

**Star Citizen: the ship as its own frame.** Each ship has its own local physics grid, nested
inside the planet's grid inside the system's; a player aboard moves relative to the ship, and
something that leaves the ship's grid rejoins the outer frame (community explanations; Cloud
Imperium has not published the internals). This is the idea we take. What we do not take is
the price: full rigid-body physics everywhere, nested to any depth. A developer, quoted on the
Frontier forums, called nested grids "a fuckton of work"; more than a decade in, players still
report server-FPS drops and positional desync of hundreds of metres, and in February 2026 the
CTO counted 51 of about 73 freight-elevator issues fixed, with transit still being made to work
with server meshing (Massively OP). They needed server meshing (many servers acting as one) to
carry the load.

**Space Engineers: ships built from blocks, and a budget.** Players build ships and stations
block by block, and each grid is simulated as a physics body. The world runs on one thread, and
when it is full the simulation slows down for everyone ("sim speed"); Keen's own advice names
rubber-banding as a symptom of an overloaded server, and grids are simulated even when nobody is
near them, so hosts run cleanup plugins. Keen's answer is the **PCU limit** (Performance Cost
Units): a cost per block, capped per player, per faction or globally, which Keen's staff say
exists so builds cannot tank the server. We take the building and the budget; not the physics.

**World of Warcraft: transports and seats.** Boats and zeppelins are server objects on fixed
routes (TrinityCore and AzerothCore keep them in a `transports` table). A unit riding one
carries a `MOVEMENTFLAG_ONTRANSPORT` flag, and its movement carries a `TransportInfo`: the
transport's id, the unit's **position relative to the transport**, a seat index and a time
(AzerothCore's `MovementInfo::TransportInfo`). That is the wire shape for passengers we take.
Wrath of the Lich King's vehicle system added seats: a Demolisher carries a driver and up to
three passengers, a Siege Engine a driver, a gunner and passengers, and the 1/3/5 keys move
between seats.

**EverQuest: boats as zone objects.** The classic boats (Freeport to Butcherblock across the
Ocean of Tears) were the only way across some water; players stood on them as they sailed.
They were known for losing people: a 1999 Bards mailing-list post tells of a player left on a
rock mid-crossing with the boat out of sight, and EQEmulator's forums note a boat with "a soft
spot" players fall through and boats stopped for trouble keeping them in sync. The lesson: a
deck the server and client disagree about loses passengers.

**Star Wars Galaxies: crafted vehicles, damage and garages.** Speeders were crafted by artisans
and handed over as a **deed**, used to generate the vehicle. Attacks damaged a vehicle; it was
repaired at a **vehicle garage** within 64 m, and one driven to zero was disabled (the sources
disagree on whether a restoration kit could save it). SWG is also the model already chosen for
Beast Master taming (`docs/design/pet_levels.md`, option C), the natural road to creature
mounts.

**Lineage II: mounts that fight in sieges.** Striders and wyverns were ridden: patch notes list
a strider-mounted siege attack on castle walls and a wyvern skill for a castle lord riding one,
and later updates turned flying off in some areas. Mounts as grown pets fit the taming
epic, not this design.

## 3. The model

### 3.1 A vehicle is a server entity

Today a mount is a flag on one player (`Flight::mount`). A vehicle that carries others has to
exist on its own: a new entity kind with its own id range, its own position and heading, an
owner, a kind from a data table, and a list of who is aboard. It lives in the AOI grid like a
mob. **A vehicle with no driver does not step** (it is parked: it sends a keepalive and nothing
else), so a parked boat costs what a loot bag costs.

**Ids.** `IdKind::of` (`protocol/src/world.rs`) answers `Pet` for every id at or above
`PET_ID_BASE`, with no upper bound, and the client's `remote_pet_manager.gd` claims the same
open range. So the pet range is **closed** first (pets below `VEHICLE_ID_BASE`, 4,000,000,000;
the pet counter refuses to cross it), on both sides, a lockstep pair, before any vehicle id
exists. Otherwise the client would make a pet of every vehicle.

### 3.2 Kinds are data

`data/vehicles.toml` on the server and `data/vehicle_definitions.gd` on the client, held
together by a lockstep check that compares every number, and the deck prisms byte for byte
(rule L2's standard for shapes both sides use). A kind names:

- how it moves: `air`, `water` or `ground`, its speed, turn rate and ease;
- its **hull**: a few circles along its length in its own frame, and its **top**: the height
  of its tallest point above the hull's base (the highest deck solid plus a body's height plus
  a jump). The hull and the top are the only things that meet the world;
- its **deck**: an outline (a polygon), a floor height, and a handful of solids in its own
  frame (rails, mast, cabin walls, crates), `Prism` shapes as the zone uses;
- its **seats**: a helm (the driver's), passenger seats, a capacity;
- its **boarding reach**.

**Checked at load, each a test:** speeds, turn rates and eases inside bounds; at least one hull
circle; **the deck outline inside the union of the hull circles** (so no part of the deck
reaches past what meets the world); every deck solid and seat inside the outline; **no deck
top more than `fall::SAFE_DROP` (2 m) over the deck floor**; the kind's top at least the
tallest deck solid plus `BODY_HEIGHT` plus the jump's 1.225 m; capacity at most
`MAX_VEHICLE_CAPACITY`; no hull circle's move in a tick longer than twice the smallest hull
radius at the kind's speed and turn rate (3.4, the sweep); unknown keys refused.

The griffon is a kind with one seat and a saddle for a deck; a rowboat one with six; an
airship a long deck with rails all round, a cabin and a helm.

### 3.3 Passengers live in the vehicle's frame

A character aboard carries `aboard: Some { vehicle, deck_pos, deck_yaw, seat }`.
**`conn.pos` stays their world position**, worked out from the vehicle's every tick, so the
hundred-odd places that read `conn.pos` (range checks, `can_see`, saves, the AOI) keep working.
Each tick, in the vehicle step:

1. The vehicle moves once (3.4).
2. Each passenger who is walking takes a walking step **in the deck's frame, against the
   deck's solids and the deck floor, held inside the deck's outline** (a polygon hold, as
   `hold_to_plate` holds a body to the square plate). Nothing a passenger does on the deck can
   put them outside the outline: not a step, not a jump, not a slide off a crate. A fall on a
   deck costs nothing (deck tops are 2 m at most; a fall's cost is a world rule).
3. Every passenger's `conn.pos` is set from the vehicle's position and heading.

**Leaving the deck is never a walk or a jump**: it is the `Disembark` intent, decided by the
server (3.7). The vehicle turns only left and right; tilt, bob and roll are the client's
drawing. One level only: no vehicle on a vehicle.

**AOI.** A passenger's AOI cell is the vehicle's cell, always: when a 30 m deck crosses a
120 m cell boundary, the vehicle and everyone aboard change cell together, so a watcher never
gets passengers without their vehicle or a vehicle without its passengers. Expect a burst of
spawn messages when a full vehicle crosses into someone's view; it is the same burst a group
of players walking in together makes today.

### 3.4 How a vehicle moves

The driver's Move steers it: `direction.z` the throttle, `direction.x` the turn,
`direction.y` (air only) climb or descend, in the vehicle's frame. Each tick the server works
out **one candidate pose** (the move and the turn together) and tests **every hull circle at
that pose, over its whole disc and up to the kind's top**:

- **air**: each circle's centre on the flight map's flyable cells; the ground under every
  circle no higher than the hull's base can climb in a tick; no solid meets the span from the
  hull's base to its top; under the kind's ceiling (120 m over the highest of the circles'
  floors, eased down a reach a tick as the mount does) and under any underside overhead minus
  the kind's top;
- **water**: every circle's centre over water at least the kind's draft deep, on cells the
  flight map counts as landable (water as floor: water a swimmer reaches from the town), and
  the water levels under all circles **within a tolerance of each other**, so no boat ever
  straddles the Coldrun's 3.2 m chute; the hull rides at the water level; the river's current
  carries it (rule A10 amended: the current carries boats as well as swimmers);
- **ground**: every circle on landable ground, under the kind's slope limit (55 degrees at
  most); **every solid is a wall** (a cart never climbs a crate or a roof).

**The pose is taken whole or not at all.** If it fails, the X-only and the Z-only poses are
tried, each whole, as `mount_step` tries axes; then the vehicle holds. No circle ever slides
on its own (circles stepped one by one with `resolve_at`'s wall slide end in different places
and the hull comes apart). A turn is tested along its sweep, not only where it ends: the load
check of 3.2 keeps every circle's move inside twice the smallest radius a tick, so testing the
end pose cannot step a circle across a thin wall. If the floor under the hull is above the
room under an overhang, the vehicle holds (the rider's head-room rule, at the hull's size).

Vehicles **do not collide with bodies** (bodies already pass through each other), and a
parked vehicle is **not a solid to anyone outside it** (decision 6): no wall, no perch,
nothing to block a doorway with. You board by the interact verb, not by climbing on.

### 3.5 What goes over the wire

Today every in-world player's Position goes to everyone who can see them **every tick**,
standing still or not (`tick/position_fan.rs`, step 6; only mobs and pets are gated). Fifty
players in one cell is 2,500 sends a tick before any vehicle exists; that is the baseline the
cost work measures from (section 4). What a vehicle adds and changes:

- **`VehiclePosition { id, pos, yaw, sequence, driver_ack }`** to whoever can see it, every
  tick while driven, a keepalive while parked. Two counters: `sequence` only ever goes up (for
  watchers' interpolation, whoever drives), `driver_ack` is the driver's last Move sequence
  (for the driver's reconciler). One field cannot do both once the helm can change hands.
- **`PassengerPosition { id, vehicle, deck_pos, deck_yaw, sequence }`**, a message of its own,
  in place of `Position` for a passenger. Not a trailing field on `Position`: the wire layer's
  `position` signal has five arguments, `Net` connects it by name, and changing what
  `Position` means would break every reader. Each client works out the world position from the
  vehicle it draws, so **a passenger stays on the deck on every screen** (sent as world
  positions, each body is interpolated on its own and wobbles against the deck: the EverQuest
  boats' "soft spot").
- **Passengers are gated like mobs** (`position_broadcast_due`: on a move on the deck, plus a
  keepalive), so a passenger standing still costs a keepalive. A passenger's **own** echo
  still goes every tick: the client's reconciler needs it.
- **`PlayerAboard { id, vehicle: Option<EntityId>, seat }`**, `VehicleSpawn { id, kind,
  owner, pos, yaw }`; a vehicle leaves with the existing `EntityDespawn`. Intents: `Board {
  vehicle }`, `Disembark`; the deed is used through `UseConsumable` as a mount item is today.
  Player flight's `PlayerMount` and `Dismount` (unshipped) are replaced by these, so the wire
  is bumped once.

**Ordering across channels.** Positions travel on the unreliable `CHANNEL_POSITION`, spawns on
the reliable `CHANNEL_SYSTEM`, so a `PassengerPosition` or a `VehiclePosition` can arrive
before the spawn it belongs to. The client holds (or drops) a deck position whose vehicle it
does not know yet, and the server still sends a vehicle's spawn before its passengers' on the
reliable channel.

### 3.6 The client

A `RemoteVehicle` (a `RemoteEntity`, the shared base) and a `RemoteVehicleManager` (a
`RemoteEntityManager`), interpolated like a mob; placeholder models in code (the
`MountModel` pattern), **never on the camera-blocker layer**, or the camera arm snaps in on
every deck you stand on. Remote passengers are drawn at the vehicle's interpolated transform
times their own interpolated deck position (worked out, not parented: their nodes keep the
manager they have).

**The player's own body aboard**: no `CharacterBody3D` is parented under a moving node. The
body's world transform is worked out each frame from the vehicle's and its own deck position.
Its deck walk is **kinematic**, like `_swim_step`: the same rule as the server (the outline
hold, the deck solids, the deck floor), predicting X, Z **and Y** in the deck's frame (the
walking reconciler corrects X and Z and leaves Y to the collider, and a deck has no collider).
It sends its direction in the deck's frame and reconciles against its own echo. The driver's
client predicts the vehicle with the flight reconciler, keyed by `driver_ack`. The camera
follows the vehicle's heading while aboard (decision 11).

### 3.7 Getting on and off

**Boarding**: the interact verb on the vehicle, within its boarding reach **along a clear
path** (`Obstacles::run_clear`, not distance alone, or a hand reaches through a wall), the
vehicle stopped or slower than a run, and refused: in a fight (the mount's lockout: a blow
dealt or taken, or a hostile spell, in the last 10 s, or a mob hunting you), while falling,
flying, held, dead, or with the vehicle full. Swimming players may board a boat. Who may board
is decision 3. You appear at a boarding point on the deck. **Boarding runs the takeoff's
settling** (`spawning::settle_takeoffs`: every mob forgets you, your DoTs on others end, your
pet stands down, a song stops).

**Never set anyone down from their own deck position.** `Obstacles::place` is not the tool for
this: it returns the asked point when a body fits there, steps up onto tops within a step
(from a raised deck that is a world top no foot reaches), searches up to 40 m for room (and
`walks_to` asks the terrain, not the solids, so that search can go through a wall), and knows
nothing about other bodies. Every way off goes to a point checked in advance:

- **air and ground vehicles**: the vehicle's **set-down spot**, the last `landing_spot` its
  hull's centre passed over (bare, dry ground a foot reaches, with room for a body), checked
  again at the moment it is used; everyone leaving goes there (bodies may stand together);
- **boats**: afloat at the centre of the nearest hull circle, at the floating height, swimming
  (water is a road; every hull circle is on water a swimmer reaches, 3.4).

`Disembark` from an air vehicle is let only within `MOUNT_LAND_HEIGHT` (3 m) of the floor over
a landing spot, and then sets the body down at that checked spot; a boat's `Disembark` puts you
in the water; a ground vehicle's, at its set-down spot. **No jumping off anything**: an air
vehicle's fall could be steered onto a perch or past the zone's edge.

**Anything that ends a vehicle while people are aboard** (the owner's deed leaves their
holdings, which is checked every tick whether or not the owner is aboard; the owner logs out
past the linger; the vehicle is dismissed or idles out) sets everyone aboard down by those
rules. An owner whose deed went while they rode in the air pays the height, as a rider does
today; passengers do not (they lost nothing and could have ridden down).

**Everything else that moves a body detaches it first.** `teleport_to` clears `aboard` (and
so do Gate, Succor, Evacuate gathering a passenger, the resurrection summon, a GM port, a
respawn): otherwise the next vehicle step puts the body back on the deck and undoes the port.
**A death aboard** sets the body down by the rules above before the corpse is made (today the
corpse goes to `terrain.support_vec(pos)`, the floor under the body: under an airship that can
be a crag top or the mountains). **Saving** writes the set-down spot (`saved_pos`), so the
60 s checkpoint never saves a deck position. **Refused aboard**: binding yourself or another
(a bind position on a deck), the GM's `fly` and `DevFling`, dropping an item and looting (a
dropped bag lands under the dropper).

### 3.8 Fighting, and one rule for "untouchable"

Version one: nobody fights aboard and nobody fights anyone aboard (decisions 4 and 5).
Today's immunities all hang on `is_flying()`, scattered: `combat::can_attack` and
`can_attack_pet_of` (`combat.rs` 54, 55, 64), the mobs' target lists (`tick/enemy_ai.rs` 50,
65), the XP share (`tick/kills.rs` 121), the flying gate (`handlers.rs` 701). A boat passenger
is not flying, so each of these would miss them. **One predicate, `conn.untouchable()`
(flying or aboard), replaces `is_flying()` at every one of those sites**, and the build lists
each site in its session note. Untouchable means: no target for mobs or players, no swing,
cast or skill, **no share of XP, coin or quest credit**, no `/pet attack`.

**Pets.** A pet does not board (decision 13). Boarding stands it down (the takeoff's settling);
while its owner is aboard, `/pet attack` is refused, a guarding pet takes no new targets, and
**a kill a pet makes pays its owner nothing** (or a pet left on a camp's edge farms for an
owner nobody can touch).

Fighting from decks (pirates, siege engines) is a later slice with its own design.

### 3.9 Getting a vehicle

Version one: **a deed item summons it** (SWG's deed, today's Griffon Feather): use the deed and
the vehicle appears beside you, every hull circle clear and in its medium (a boat only onto
water you stand in or beside); one vehicle out per player. It goes back into the deed when
dismissed, or after 5 minutes empty and driverless (decision 8). Not saved in the world, so
slices 1 to 3 need **no migration**. Garages, damage and repair come with building (slice 5).

### 3.10 Building your own (slice 5, an epic of its own)

*Dropped on 2026-12-30 on the user's yes: vehicles are crafted "similar to speeders in SWG", so a
frame and its parts take the place of this grid (section 11 of
`docs/design/vehicles_damage_horses_ships_crafting.md`). Kept for what it says about budgets, rows
and the ledger.*

Space Engineers' idea without its physics. Players assemble a vehicle from parts (hull pieces,
deck, rails, mast, sails or rotors or wheels, seats, a helm) on a 0.5 m grid at a shipyard;
the server checks every part placed (it is held, the build is connected, within the budget)
and **compiles** the finished vehicle once into a kind exactly like a hand-made one, passing
the same load checks (3.2); stats come from its parts (speed from engines against mass, the
medium from what it moves on). The server never simulates a part.

- **A budget from day one** (Space Engineers' PCU): a cost per part, a cap per vehicle and per
  player, so the worst a build can cost the tick is known before it exists.
- **Persistence**: a `vehicles` table and its parts (a migration); the deed becomes a unique
  item pointing at its vehicle row, which needs the item-identity decision already open
  (server_design's open question 1).
- **The ledger**: parts consumed into a vehicle and returned by scrapping go through the item
  ledger, so a scrapped or lost ship can never duplicate its parts.
- **Garages and damage** (SWG), upkeep.
- **The craft**: parts made by a tradeskill; the Gnome's Clockwork Engineering prestige for
  airships and ornithopters, Beast Master taming for creature mounts.

## 4. Cost: what we measure, and how

The tick is 50 ms; the `world health` line reports tick work once a minute (11-30: a median of
0.4 ms, a worst of 13.1 ms, one GM flying the zone). The server takes at most `MAX_CLIENTS`
(64) connections, so no vehicle holds more than that, and capacities sit well under it.

**Why the vehicle model is cheap**: a parked vehicle does not step; a vehicle's step is a few
circle tests (each the cost of a body's step through the zone's spatial grid); a walking
passenger's step runs against a dozen deck prisms; a standing passenger is one transform; and
the wire grows with walkers, not riders (3.5).

**How it is measured** (slice 1c), in three parts, because a 50-client integration test does
not work in this harness: registration is throttled to 5 a minute per address (the auth
limiter; `PD_NO_RATE_LIMIT=1` is read once per process), the in-process clients must each be
pumped by hand or their sockets drop packets, and tick time reaches only the once-a-minute log
line.

1. **A benchmark of the steps, no sockets**: a world with one airship and 50 passengers, 20
   walking, stepped for 1,200 ticks in a release build; the vehicle step's time per tick at the
   median and the 99th percentile. The target: under 2 ms at the 99th percentile.
2. **The wire, counted**: the fan's message counts per tick (as `enemy_pos_sent` counts the
   mob fan) for the same scene, against today's baseline of every player's Position every
   tick. The target: fewer sends than the same players standing on the ground.
3. **A release-mode run with a dozen real clients** (accounts seeded straight into the database,
   each client pumped on its own task), a minute long, checking the counts match the
   formula and that no position stream has a gap. A small `Config` hook hands the test the
   tick-health window so it reads tick time without parsing logs.

## 5. Exploits, and the answer to each

| # | Attempt | Answer |
|---|---|---|
| 1 | A faster vehicle, or a forged deck position | The kind's speed is the server's; a Move carries a direction only; the deck position is the server's. |
| 2 | Board to escape a fight, or ride a friend's vehicle out of one | The mount's lockout on every boarder; boarding settles the takeoff (mobs forget, DoTs end). |
| 3 | Board through a wall or from far away | Boarding reach along a clear path; the vehicle stopped or slow. |
| 4 | Step or jump off the deck into the air beside it | The deck walk is held inside the outline; leaving is only `Disembark`. |
| 5 | Be set down on a perch, or through a wall, by the set-down search | Nobody is set down from their deck position: only at the vehicle's checked set-down spot, or afloat at a hull circle. `place` is never used for it. |
| 6 | Carry a mast, a cabin or a passenger's head through a bridge or a lintel, or the bow over a cliff | Every hull circle is tested over its disc up to the kind's top; the deck lies inside the hull. |
| 7 | Pull the hull apart, or step a circle through a thin wall by turning | The pose is taken whole or not at all; a circle's move a tick is kept under twice the smallest radius. |
| 8 | Carry people out of the zone | Every hull circle held to its medium's map; nobody leaves except at a checked spot. |
| 9 | A boat across the Coldrun's chute, or onto water no one reaches | The water under every circle within a tolerance; every circle on landable water. |
| 10 | Earn XP, coin or quest credit while untouchable | One `untouchable()` at every immunity and share site. |
| 11 | A pet farming on the shore for an owner nobody can touch | Boarding stands it down; its kills pay nothing while the owner is aboard. |
| 12 | Port off a vehicle and be pulled back, or ride a port | Every server move detaches first. |
| 13 | A death, a logout or a checkpoint aboard leaving a corpse or a save on a perch | Set down first; `saved_pos` is the set-down spot. |
| 14 | Bind on a deck, drop a bag from an airship, `fly` or fling from a deck | Refused aboard. |
| 15 | Park a vehicle as a wall, or flood a crowd with vehicles and boardings | Not solid outside; one vehicle per player, capacity, cooldowns; idle vehicles return to their deed. |
| 16 | A vehicle id read as a pet | The pet range closed below `VEHICLE_ID_BASE`, both sides. |
| 17 | Duplicate a built vehicle or its parts (slice 5) | One vehicle row per deed; parts through the item ledger. |

## 6. Testing

- **Unit**: the kinds table's load checks (each rule, a planted bad kind refused); each
  medium's step (held to its map, the whole-pose rule, a turn into a wall refused, a bridge
  over a mast refused, a boat refused at the chute, a river carrying a boat); the deck walk (a
  rail stops, a crate is stood on, the outline holds against steps, jumps and slides, the world
  position at four headings); boarding and leaving refusals; ending a vehicle with people
  aboard; `untouchable()` at each site.
- **Integration** (`tests/world/vehicles.rs`): a driver and a passenger, the passenger walking
  while the boat moves, each told the other; a newcomer told the vehicle before its passenger;
  the driver logging out sets the passenger down at the checked spot; a passenger saved there;
  a Gate from a deck not undone; a passenger shares no XP from a kill made beside the boat.
- **Client probes**: the deck walk and the drawing of passengers, like `probe_player_mount.gd`.
- **The `vehicle` soak and fuzz target**, landing **with the first slice that carries anyone**
  (1a), extended by each slice after: random grounds (the walk soak's, with water, cliffs,
  solids and the plate's edge), random kinds, drivers, walkers, boardings, leavings,
  disconnects, summons and dismissals. Held every tick: every hull circle in its medium, out of
  every solid up to the top, off the rim; every deck position inside the outline; every world
  position the deck transform of the deck position; every set-down at a checked spot (bare
  landable ground, or afloat on reachable water); nobody aboard after their vehicle ends; no
  passenger in any XP, coin or credit share. Faults planted one at a time; an hour in WSL.
- **The cost** (section 4).

## 7. Slices

*Slices 1a to 1c are built and live. 4, 5 and 6 are planned again, in another order, in
`docs/design/vehicles_damage_horses_ships_crafting.md` (2026-12-30).*

0. **Player flight's fate** (decision 15): hold its unshipped wire bump to ship with slice 1a
   (recommended), or ship it now and bump again for vehicles.
1. **1a, seats only.** The entity, the id ranges, the kinds table and its checks, deeds,
   boarding into a seat and `Disembark`, the driver, the air step for whole hulls, the wire and
   the client's vehicle and seated passengers, `untouchable()`, every detach and set-down rule;
   the griffon and the ornithopter become one-seat air kinds and a two-seat kind proves
   passengers. `mounts.rs` and `Flight::mount` go away. The soak, for seated passengers.
2. **1b, boats.** The water step (draft, levels, currents), the boat's set-down afloat, a
   rowboat of six seats. The soak learns water.
3. **1c, walking on decks.** The deck walk on both sides, the outline hold, `PassengerPosition`
   gating, the client's kinematic deck body; the airship's long deck. The soak learns walking.
   The cost measurements of section 4.
4. **Ground vehicles** (a cart, a horse, the Brown Steed Whistle), once decision 5 is settled
   for vehicles that pass through camps (a cart nobody can touch makes every camp a road).
5. **Building your own** (3.10).
6. **Later**: fighting aboard and vehicle damage; creature mounts from Beast Master taming; a
   vehicle on a vehicle.

## 8. What is reused

`mount_step`'s rules and the flight map (air), the water levels, rivers and currents (water),
the roam map and the slope rule (ground), `Obstacles` and `Prism` (hulls and decks),
`landing_spot` (set-down spots), the mount's combat lockout and refusal order,
`settle_takeoffs`, the flight reconciler and glide (the driver's prediction), the mob position
gate (passenger keepalives), the pose relay's newcomer ordering, `run_clear` (boarding reach),
the walk soak's grounds (the soak), the item ledger (slice 5).

## 9. Decisions for the user

**DECIDED 2026-12-30 (user), after everything here was live:** every deed is free until prices are
set ("We havent figured out the cost of anything yet. right now it should be free so people can
test it."); merchants, quest givers and the bank go on serving somebody in a seat ("a midevil drive
through"); an owner putting people off is wanted "eventually"; riders of ground vehicles can be
attacked and thrown, and vehicles take damage. All of it is planned in
`docs/design/vehicles_damage_horses_ships_crafting.md`.

**DECIDED 2026-12-14 (user).** Four answered in their words; the other eleven were not
answered and are taken as recommended until the user says otherwise.

- **15, player flight:** "For now hold it and ship once with the vehicles."
- **3, who may board:** "For now anyone. Player should be able to choose who they allow.
  Perhaps a 'Group', 'all', 'friends', etc. options for filtering vehicles. but for now in
  testing its open by default." So: open to everyone now; an owner-set filter (all, group,
  friends) is a later piece of its own (no friends list exists yet).
- **13, pets:** as recommended (they do not board; boarding stands them down; their kills pay
  nothing while the owner is aboard).
- **14, who drives:** "all seats should be accessible by anyone who is allows, this is related
  to 2." So the helm is a seat like any other: whoever may board may sit in any free seat.

What those two answers bring with them, as built in slice 1a: an owner boards to the helm when
it is free and anyone else to the first free passenger seat, and anyone aboard may move to
any free seat (`/seat`). **The owner's tool against a stranger at the helm:** the deed used
while the owner is not aboard puts the vehicle away and sets everyone aboard down at the
checked set-down spot. **A passenger cannot leave an air vehicle in the air** (decision 10 as
recommended), so one carried off has `/camp` as the way out (they come back on the ground at
the set-down spot); a "bail out and pay for the height" option is flagged for the user after
play.

The list as it was put, each with my recommendation first:

1. **First kinds**: the griffon, the ornithopter and a two-seat kind in 1a, a rowboat in 1b,
   an airship in 1c (recommended); an airship sooner.
2. **Walking on decks**: yes, as asked (settled; slice 1c).
3. **Who may board**: the owner's group (recommended); anyone the owner invites; anyone.
4. **Fighting aboard**: none in v1 (recommended); passengers may fight while the vehicle is
   stopped.
5. **Attacking someone aboard**: nobody in v1 (recommended; it follows 4). For ground vehicles
   this needs its own answer before slice 4: untouchable riders make camps a road.
6. **A parked vehicle solid to others**: no (recommended); yes, as a deck to walk onto.
7. **Getting a vehicle in v1**: a deed summons it (recommended); bought at a dock or a stable as
   a fixed object.
8. **An empty, driverless vehicle**: back into its deed after 5 minutes (recommended, the
   number a knob); it stays until its owner logs out.
9. **Speed buffs on a vehicle**: none, the kind's speed is its own (recommended; EverQuest's
   horses did not stack with Spirit of Wolf).
10. **Leaving an air vehicle**: only by the landing rule (recommended); jumping off (reopens the
    steered-fall perch).
11. **The camera aboard**: turns with the vehicle (recommended); stays fixed to the world.
12. **Capacity**: a rowboat 6 and an airship 12 to start, raised only on the cost numbers, never
    near the server's 64 connections (recommended).
13. **Pets**: do not board; boarding stands them down and their kills pay nothing while the
    owner is aboard (recommended); pets board as passengers.
14. **Who drives**: the owner only, at the helm (recommended); the owner can hand the helm to a
    group member.
15. **Player flight**: hold it to ship with slice 1a, one wire bump (recommended); ship it now as
    it is and bump again for vehicles (it can be played sooner; one more zip and redeploy).

## As built: slice 1a (2026-12-15)

*(Written when it was built, before it shipped; live since 2026-12-28 with 1b and 1c.)*

Seats only, on `feat/player-flight` in both repos (worktrees `F:\Projects\server-flight` and
`F:\Projects\Project_Dawn-flight`), local: nothing pushed, merged, exported or deployed. Wire
`PD_W0034`, the id player flight took and never shipped (its `Dismount` and `PlayerMount` are
gone from it); no migration. Rules A12 and A13 in `docs/reference/invariants.md`; the sheet is
`docs/playtest_notes/vehicles_slice1a_checklist.md` (two seats).

What the sections above do not say, or said differently:

- **Three kinds** (`data/vehicles.toml`, mirrored in `data/vehicle_definitions.gd`): the Griffon
  (Griffon Feather, Elara, 16 m/s) and the Clockwork Ornithopter (its key, Hadrik, 20 m/s) with
  one seat each, gone the moment they are empty; the Gnomish Gyrocopter (Gyrocopter Key, Hadrik,
  18 m/s, turning 3 rad/s) with two seats in tandem, waiting five minutes empty. A
  seat's height is how far the rider sits over the base of the hull, and a kind's `top` is its
  rider's head: 3.4, 3.1 and 2.6 m. A griffon no longer fits through a doorway a body does.
- **The wire.** `Board { vehicle, seat }` (`ANY_SEAT`, 255, is the server's pick) and
  `Disembark` from the client; `VehicleSpawn { id, kind, owner, pos, yaw }`,
  `VehiclePosition { id, pos, yaw, sequence, driver_ack }` and
  `PlayerAboard { id, vehicle, seat }` from the server. A deed is used as any item is. Vehicle
  ids start at `VEHICLE_ID_BASE` (4,000,000,000); the pet range ends below it.
- **Steering is in the world's frame** (3.4 had the Move in the vehicle's frame, a throttle
  and a turn). The helm's Move carries what every Move carries: a direction in the world, no
  longer than 1, the vertical included, and the driver's facing. The vehicle flies that
  direction at its kind's speed and its heading follows the facing at its kind's turn rate, so
  a hull that turns slowly still answers the keys at once (the gyrocopter swings round behind
  its pilot's facing). A Move older than 500 ms, or a driver whose link is down, holds the
  vehicle; with nobody at the helm it does not step at all.
- **The step** (`step_air`) takes the whole pose or none of it: the move and the turn, then the
  move along x alone, along z alone, the turn in place, then (for a hull a turn sweeps) the
  same moves without the turn, then it holds. The way there is tested in pieces no longer than
  1.5 of the hull's smallest radius, four at most, and a load check holds every kind's fastest
  tick (its speed and its turn together) inside those four. The hull is tested from its base
  to the kind's top in body-height spans.
- **`CEILING_GAP`, 1 cm**: the soak's first find. A hull 2.6 m tall that climbed until a deck
  stopped it ended a hair inside the deck (its base plus its top rounded over the underside),
  so it counted as inside a solid and would not move, and the next tick's look overhead no
  longer saw the deck at all: a climb through it. A hull stops a centimetre under anything
  overhead, and anything within that centimetre of its top counts as over it.
- **A seated body gets no Position.** It is where its seat is (`Pose::seat`), put there by the
  vehicle step every tick, and the position fan skips it, for its own client too. Clients place
  riders from the vehicle's pose and `PlayerAboard`. (3.5's `PassengerPosition` waits for deck
  walking, slice 1c.)
- **Vehicles are not in the AOI grid.** Each holds its own cell and asks the grid who can see
  it; everyone aboard is filed under the vehicle's position, so a vehicle and its riders come
  into and leave a watcher's view together. A newcomer is sent the vehicle, then the body, then
  the seat. A vehicle's position goes out every tick while someone is at its helm, and twice a
  second while it is parked.
- **Who sits where.** Anyone may board (decision 3 as answered). With no seat named the owner
  gets the helm when it is free and anyone else the first free passenger seat (the helm only
  when nothing else is left); a seat named is taken if it is free. Anyone aboard may move to a
  free seat after the 2 s wait.
- **A `Board` tells nothing about what is out of reach.** A vehicle that is not there (a
  made-up id, or one that ended) and one out of reach get one line ("There is nothing in reach
  to board."), what the body's own state refuses (a fight, the wait) is said before the
  vehicle is looked up at all, and from a seat any id but the body's own vehicle gets the
  seat's line. Vehicle ids count up from a known base, so two answers would have let a
  modified client in town learn how many vehicles are out and when each comes and goes.
- **The owner's deed.** While the vehicle is the owner's to fly (aboard it, with the helm
  their own or empty) the deed lands it by the landing rule (low, over a landing spot); a
  step to another seat in the air is no way round that. With someone else at the helm, or
  from the ground, the deed puts the vehicle away from any height and everyone aboard is set
  down at the set-down spot, unhurt: the owner's tool against a stranger at the helm. One
  vehicle a player.
- **Leaving** is 3.7 as written. Two details: a port takes a body off its vehicle and starts no
  boarding wait, and only an owner whose deed left their holdings while they rode pays for the
  height (nothing over water deep enough to catch a fall).
- **Nothing is earned from a seat**: one predicate, `PerConnection::untouchable()`, for a GM in
  flight and anyone aboard. No swing, cast, skill or `/pet attack` from them and none at them;
  no mob sees them; a kill credited to them pays nothing at all (`kill_pays`: XP, quest credit,
  faction, alignment, loot), so a pet left at a camp farms nothing for an owner in a seat; no
  XP, journal or loot-turn share; nobody aboard is bound. Drop, loot, bind and sit are refused
  from a seat. `/camp` counts a seat as sitting, which is a passenger's way out in the air;
  a driver may camp only while the vehicle holds (steering ends a camp, as a step does on
  foot).
- **The soak** (`world/fuzzing/vehicles.rs`, fuzz target `vehicle_voyage`): random voyages
  through the real vehicle steps, the real handler and the real body step, every tick held to
  the rules of where a vehicle may be, who may be aboard and where anyone who leaves is put.
  400 voyages in every `cargo test` (`PD_SOAK_VOYAGES=<n>` for more, `PD_SOAK_VOYAGE_HEX` to
  replay one); 60,000 ran clean (54 million ticks). Of 48 faults planted one at a time, 47
  fail those 400 voyages and the 48th (the ceiling gap taken out) a run of 3,000; a unit test
  of its own holds that one in every run.
- **The step's fixtures.** The server keeps `data/vehicle_step_fixtures.txt`: a scenery of its
  own and what `step_air` answers for 800 ticks over it (and `hull_floor` under 150 hulls),
  made by scenario (at a cliff's foot, on a bank too steep to fly up from rest, a circle over
  a floor's corner, straight at a thin wall, head-high at a deck, under a deck). The client's
  `tools/check_vehicle_step.gd` replays the file through `scripts/vehicle_step.gd`. Twenty
  faults planted in the client's step and five in the server's each fail their side. The
  server's test compares what the file says to half a millimetre, not byte for byte: the
  hull's frame takes a sine and a cosine, whose last bit differs from one build to another.
- **The client.** `RemoteVehicleManager` (an autoload) holds the vehicles and who sits where;
  `RemoteVehicle` draws one (`VehicleModel`, placeholder shapes built in code), interpolates
  the server's positions 100 ms behind, and puts every rider in their seat each frame. At the
  helm `VehicleDriver` flies the server's own step every rendered frame (`VehicleStep`) with
  the flight's ease on top, and is held to the server's word by the flight's reconciler, keyed
  by `driver_ack`. Keys: W A S D in the body's facing, Space up, Shift down, no boost. The sit
  key and `/disembark` (or `/dismount`) ask to get off; a one-seat vehicle held down onto the
  floor asks by itself, as a GM's flight lands; one with more seats stays where it is put.
  Right-click a vehicle, or `/board [seat number | helm]`, to take a seat; `/seat <n>` moves
  to another. A vehicle's only collider is a click box on a physics layer of its own (7): no
  body walks into it and no camera stops at it. A one-seat vehicle held down onto a floor
  asks to land once for each time it is held down there. `tools/probe_vehicles.gd` (92
  checks; 31 faults planted in the client each fail it).
- **Reviewed** (`/code-review`, high, on both halves, 2026-12-15): nothing important, eight
  small findings, each checked in the code. Seven are fixed (the `Board` answers, the
  owner's deed from a passenger seat with the helm empty, steering through a camp, a seat
  number past 255 arriving as "any seat", the landing ask repeated twice a second on a roof,
  a parked vehicle keeping its last driver's `driver_ack`, the vehicle table read at boot
  and not at the first deed's use), each with a test that fails with the old behaviour put
  back. The eighth is flagged below (a vehicle taken on the run).

**Flagged, the user's to judge after play:**

- A passenger cannot leave an air vehicle in the air except by `/camp`. A "bail out and pay
  for the height" option is one answer.
- The boarding filter (all, group, friends) is not built; everyone may board, and anyone may
  take a free helm.
- Whether a passenger may meditate or memorize spells in a seat (today a seat is not sitting
  for regen or the spell book).
- The taller hulls: no griffon through a doorway, no gyrocopter under a 2.6 m lintel.
- The sit key means "get off" aboard; there is no key for the next seat (`/seat <n>`).
- A vehicle with a passenger seat does not put anyone off when it lands.
- A parked vehicle is not solid (decision 6 as recommended): bodies walk through it.
- The client holds no flight map: at the zone's edge the server holds a vehicle the client
  would let on, and the reconciler pulls it back.
- A long ride from a seat follows the vehicle's heading only in what is drawn; the camera
  stays the rider's own (decision 11 said it turns with the vehicle; at the helm the vehicle
  turns to the camera's body instead).
- A vehicle summoned or boarded on the run starts forward at once: the walking Moves still
  on their way when the server seats the body are read as steering, for about a round trip
  (a metre or two), and the driver's prediction is then blended onto the server's. Nothing
  is gained by it. "Stand still to board" (WoW's rule for mounting) would end it and is a
  rule the user would feel, so it is theirs to call.

**Not in 1a:** boats (1b), walking on decks (1c) and the cost measurements of section 4,
which wait for a vehicle big enough to measure.

## As built: slice 1b (2026-12-15)

*(Written when it was built, before it shipped; live since 2026-12-28.)*

Boats, on `feat/player-flight` in both repos, local: nothing pushed, merged, exported or
deployed. No wire change over slice 1a (`PD_W0034` as it stood; the DLL built for 1a still
fits) and no migration. Rule A14 is new and A10, A12 and A13 are amended in
`docs/reference/invariants.md`; the sheet is
`docs/playtest_notes/vehicles_slice1b_boats_checklist.md` (two seats). Reviewed on
2026-12-16 ("The review of slice 1b", below); what is left before it ships is in
`docs/design/handoff_vehicles_slice1b_finish.md`.

What section 3.4 and the handoff did not say, or said differently:

- **One kind**: the Rowboat (`medium = "water"`, 6 m/s, turning 2 rad/s, 2.4 m from its base
  to a seated rider's head, a draft of 0.3 m, six seats: the helm in the stern, two benches of
  two, one in the bow; it waits five minutes empty). Its deed is the Rowboat Oar, from
  Elara. A kind's `draft` is how far under the surface its base rides: a boat must have one
  (0.1 to 3 m), nothing else may, and no seat may be under the waterline (load checks).
- **Where a boat may lie** (`navigable`, `water_under`, `afloat_at`). The hull is read at its
  middle and, for each of its circles, the circle's middle and four points of its rim along
  the world's axes (21 points for the Rowboat). Under every one there must be water the
  flight map counts landable (water a swimmer reaches from the town, so no boat is on a pond
  past the zone's edge), at least the draft deep, whose surface falls no more steeply than
  `BOAT_MAX_GRADE` (0.05). The level under each must be within `WATER_LEVEL_TOLERANCE` (0.3 m)
  of the level under the middle, give or take what such water falls over the distance between
  them. The boat rides with its base the draft under the level at its middle, and no solid may
  be in the hull from there to its top.
- **A rapid is a wall, by its grade.** Section 3.4 held a boat off the chute by the level
  tolerance alone. That is not enough: a short hull lies on a steep reach with its ends well
  inside 0.3 m of each other and would be rowed up a chute a tick at a time. So the water's
  grade is asked as well (`Waters::grade_at`, a river's fall along its line): the zone's gentle
  reaches fall three in a hundred at most and are rowed; anything steeper stops a boat from
  above and from below, whichever way it is turned. The level rule stays for where two waters
  of different levels meet.
- **The step** (`step_water`). The driver's climb and dive are not read. The move is the pull
  (the direction at the kind's speed) plus the river's current under the boat's middle, read
  as a swimmer's is. The pose is taken whole or not at all in the air step's order (the move
  and the turn, the move along x alone, along z alone, the turn in place, then the same
  without the turn, then it holds), so a boat slides along a bank. The way is tested in
  pieces no longer than 1.5 of the hull's smallest radius, four at most, each one afloat.
- **Each piece is held to the piece before it** (found 2026-12-15 by reasoning over the
  soak's bound, before any play). The points a hull is read at are a cross along the world's
  axes. A hull of radius r rowed at 45 degrees at a wall of water reaches only 0.71 r toward
  it, and a piece is up to 1.5 r long, so a small fast hull could stand whole on one side at
  one piece and whole on the other at the next: it hopped the wall, whatever its height. Each
  piece must now ride within the tolerance (and the grade over the piece's length) of the
  piece before it, the first of where the hull began. The Rowboat was never fast enough to do
  it (0.3 m a tick against a radius of 1 m); a later small fast boat would have been.
- **Launching** (`boat_berth`). The oar is used at the water's edge or while swimming. The
  server looks at the owner's own spot, then 1.5, 3, 4.5 and 6 m out on eight bearings, ahead
  first, for the nearest place where the whole hull floats clear, a body could be put in the
  water under its middle, and the owner is within the kind's boarding reach of the hull along
  a clear run (so a boat is no way through a wall). It lies the way the owner faces, or across
  that where it does not fit so. Where there is none: "There is no water here to float your
  Rowboat. Stand at the water's edge."
- **From the water.** A swimmer may take a seat in a boat and in nothing else
  (`water_refusal`: "You cannot board from the water." for anything that flies). It is asked
  only of a vehicle already in reach, or of the swimmer's own deed, so the answer tells
  nothing about vehicles that are not there.
- **Leaving.** `/disembark` from a boat is always let, and puts the body in the water under
  the boat's middle (`water_spot`: water a swimmer reaches from the town with room for a body,
  afloat where it is deep enough to swim, standing on the bed where it is waded); where a
  body cannot be put there, at the boat's set-down spot. (The handoff said the nearest hull
  circle's middle; the boat's own middle is the spot the step already answers for.) A boat's
  set-down spot is water and follows the boat. Every other ending (put away, the deed gone,
  the owner gone, the park time run out) puts everyone aboard there, unhurt: nobody leaves a
  boat for the bank, a pier or a bridge, and a boat is no height over anything, so an owner
  whose deed goes pays nothing. A save from a seat writes that spot.
- **Putting it away.** A boat needs no landing: the owner's deed puts it away from the helm,
  from a bench or from the bank, wherever it lies.
- **Who moves it.** With someone at the helm a boat takes its step every tick, so on a river
  it drifts when no key is held; a helm whose Moves have stopped, or whose link is down,
  drifts the same way and no more. With nobody at the helm it does not step at all: an empty
  boat lies where it was left, on a river too. A helm may `/camp` while it drifts (a key that
  rows ends the camp).
- **The zone** (`tools/survey_boat_water.gd` walks every river's line with the client's copy
  of the rule and prints each stretch a Rowboat floats on and what stops it elsewhere). All
  four still waters float a boat. The Lower Coldrun is rowed from the Meeting Pool to the Town
  Mere (624 of its 636 m) but for the Barrow Bridge. Rapids stop a boat on the Coldrun (1,004
  of 1,663 m are rowed, in three stretches: the last 30 m above the Meeting Pool among them),
  the Eastrun (344 of 389 m), the Merebeck (343 of 371 m) and the Tarnrun (799 of 913 m).
  **That map went on 2026-12-22.** On the valley that took its place a Rowboat floats on all five
  tarns and in the whole harbour, from the quay's edge, the piers and the mole, and rows 2,269 of
  the Coldrun's 2,923 m in three stretches, held at the two rapids between them; the last runs
  1,400 m from the foot of the lower rapid (`/loc` 178, 178) to the sea, over the ford at the
  Sounding. No bridge stands over water a boat floats on.
- **No boat passed a bridge of the old map.** A Rowboat needs 2.10 m clear over the water (its top less its
  draft). The Barrow Bridge's timber is 1.50 m over the water, with a pier on the river's
  line; the Tarn Bridge's lowest stone is 1.89 to 2.07 m over it; the Eastrun Bridge's 1.32 to
  1.51 m. A boat is put away, carried past and launched again. Raising a bridge or lowering a
  kind's `top` is the user's call (`docs/design/bridges.md`, "Boats under a bridge").
- **The client.** `VehicleStep` has the water step and the afloat rule, reading the game's
  own water (`ZoneLayout.water_level_in`, `current_in`, `water_grade_in`). At the helm
  `VehicleDriver` rows the server's step every rendered frame with the current on top of the
  pull, kept out of the ease so the Move carries the pull alone; Space and Shift do nothing.
  The Rowboat is drawn sitting in the water with oars that sweep by how fast it is drawn going
  and rest when it stops or only drifts.
- **The helm's heading, for every vehicle.** Each Move's predicted heading now turns one tick
  on from the heading the last Move should have left (`_yaw_sent`), not from the heading
  drawn. The drawn heading turns every rendered frame and so runs up to a tick's turn ahead of
  the server's while it is on its way round, which was read as an error and corrected back: a
  small swing at the start of a turn. This changes the fliers' helm as well as the boat's.
- **A wall of water is climbed, not flown into** (an air-step fault old since slice 1a, found
  2026-12-15 by the 60,000-voyage soak at voyage 6,398 and by the fuzzer ten minutes into its
  hour). The air step asked the ground and the solids on a hull's way and never the water, so
  a hull skimming a low water was lifted onto a higher one beside it in one tick, however high
  the step between them (an ornithopter lifted 1.2 m where its speed allows 1.0). A piece of
  the way now refuses water standing more than a tick's climb over the hull, as it refuses
  ground (`open_floor`; the client's `_open_floor`). Nothing was reached by it that a vehicle
  could not fly to; it broke "no further in a tick than the kind allows".
- **The fixtures** hold the water step too: nine kinds (four of them boats), five still
  waters, a river, four thin walls standing in the water, and what the server answers for 400
  boat steps (100 for each boat kind) and 120 berths, beside the 800 air steps and 150 floors.
  Made by scenario: into the shallows, along a bank, at the head of a rapid, across a step
  between two waters, straight at a thin wall, slantwise at the wall of a pot of lower water.
  `tools/check_vehicle_step.gd` replays them through the client's copy: none differ. Since
  the review they hold an air hull at a wall of water too, and two shoals (below).
- **The soak** learned water: lake country with a tarn of lower water in it, river country,
  thin posts and walls standing in the water, a fourth soak kind (a skiff of radius 0.4 m at
  40 m/s, the fast thin hull the rules must hold), ports into the water, boats launched, rowed
  across steps and at piles, boarded from the water, left, put away and lost. Every tick each
  boat is held, by the soak's own reading of the water, to: afloat after every step, no
  stretch of its way longer than a piece off water it floats on, its middle across no wall of
  water, through nothing solid, no faster than its kind and the current, and everyone who
  leaves it in the water where it lay.
- **Tested.** Server: 616 unit tests and 231 world tests, fmt and clippy clean; eighteen
  faults planted one at a time in the boat rules each fail (seventeen the soak's 400 voyages,
  one the world test with real clients). Client: all 28 checks; twelve faults planted in its
  water step each fail `check_vehicle_step.gd`; `probe_vehicles.gd` 129 checks. The soak:
  6,000 voyages (5.4 million ticks) ran clean on `05a4647`; a run of 60,000 then stopped at voyage 6,398 on the wall of water (hole (b), the air step); that voyage replays clean on the fix, and the 60,000 were being run again on `3490a25` when this was written (the session note's last line has the result). An hour of fuzzing in WSL on `05a4647`: `walk` (2.7 million runs) and
  `mob_chase` (0.84 million) clean; `vehicle_voyage` stopped after 40,020 runs on the wall of
  water above and has not been run again on the fix.

**Flagged, the user's to judge after play:**

- No boat passed any of the old map's three bridges (above); the valley has none in its way.
- Rapids and chutes stop a boat; a swimmer rides them down.
- An empty boat does not drift; a boat with a helm that touches nothing does.
- Climbing out always goes into the water under the boat, even against the bank.
- Launching needs the water's edge (the berth is looked for up to 6 m out) or being in it.
- A boat under way faster than a run (5 m/s; the Rowboat rows at 6) cannot be boarded: it
  slows for a swimmer.
- The Rowboat is faster than a run, and the current adds to it (up to 7.3 m/s): a kind's
  speed is its own (decision 9).
- A river's level steps across the inside of a sharp bend on a steep reach (the nearest point
  of its line jumps there), so the level rule may hold a boat off the inner bank. It is no way
  past a rapid. (The flat patch outside a bend in a rapid, flagged here first, is gone since
  the review: a bend is as steep as its steeper stretch.) The survey reads the centre line
  only.

**Not in 1b:** walking on decks (1c) and the cost measurements of section 4.

### The review of slice 1b (2026-12-16)

`/code-review` at high on both repos (the server from `31d8ec6`, the client from `ee70d72`),
read with A12 to A14's exploit lens. Server commits `e5247c8` and `fb678f1`, client `b3a487d`
and the commit that carries this section.

- **A boat rode over a sunken floor a swimmer at the surface cannot pass** (a solid whose top
  lies between a swimmer's feet, `FLOAT_DRAFT` under the surface, and the hull's base): a
  road no swimmer has, and nobody aboard could climb out over the thing it crossed.
  `afloat_at` now also asks each hull circle clear for a swimmer at the surface
  (`clear_for_a_swimmer`): a boat goes nowhere a swimmer could not. The client's copy the
  same. Test `a_boat_is_held_by_a_sunken_wall_a_swimmer_cannot_pass`. Rule A14.
- **Older than 1b: a seat was reached through a floor or a roof.** The boarding reach read a
  run along the ground only, so a hull straight over or under a body was reached through
  whatever lay between: a gyrocopter over a room's roof boarded from inside the room, a boat
  summoned under a pier boarded from its deck. Now no floor or roof may stand between the body
  and the hull at the hull's point nearest the body (`nothing_between`). Test
  `a_hull_is_not_boarded_through_a_floor_or_a_roof`. Rule A13.
- **A climb out with no room under the boat** sent the body to the boat's last set-down spot,
  however far back; it is refused now ("There is no room to climb out here."). A guard: with
  the swimmer rule a boat afloat always has room under its middle. The set-down guard checks
  the vehicle's own medium where it is known.
- **The wedge outside a bend was flat.** A river's grade at a point of its line (where the
  nearest point of the line is a corner of it) was 0, so a boat could lie in the patch outside
  a bend in a rapid. It is the steeper of the stretches that meet there now, and past the
  source and the mouth that stretch's own. Test `a_bend_falls_as_steeply_as_its_steeper_stretch`;
  the client's `ZoneLayout.river_at` the same.
- **A diver was told to stand at the water's edge.** A swimmer down on the bed, too deep for
  a hull at the surface to be in reach, is told "Come up to the surface first." (the boat
  world test dives for it).
- **The helm's heading at low frame rates** (the client's important finding). Under 20 frames
  a second the body sends a Move a frame, and the server takes the last Move on every tick
  until the next arrives: it turned a Move on for two ticks where the helm counted one, and
  the heading was corrected back every few Moves (a swing of the bow). The helm now counts the
  ticks its last Move had (the frame time since it went, at most the server's
  `STALE_MOVE_THRESHOLD`, a new lockstep pair), and the heading's band is a tick's turn and a
  quarter of the kind (which of its ticks the server gives a Move is its clock's, not ours).
  `probe_vehicles.gd` turns and drifts in the fastest river a zone may have at 60, 15 and 10
  frames a second against a server on its own clock, its ticks on the frames' edges or half a
  tick off them: never corrected.
- **The water wall held everywhere it should be** (the handoff's step 2). The fixtures: two
  shoals sunk in the still waters, and 60 air cases flown level at a 0.6 m wall of water, of
  which the wall must hold at least 6 (it holds 14); 860 air steps in all. The soak: the slow
  barge's scene at a wall of water it cannot climb in a tick (summoned under its owner, flown
  over the lower water, set down on it and pushed at the wall) and an air helm's mission at the
  nearest such wall within 80 m; with the open floor read as the ground alone the 400 voyages
  now fail at voyage 135, the long soak's find, which the 400 had never met.
- Smaller: the survey's step test is the rule's own and it names a sunken solid; comments on
  what a boat does with a quiet helm and on a camp from a boat (allowed: a seat counts as
  sitting, and the camp saves the body in the water where the boat lies, as quitting there
  does).
- **Not changed, recorded:** an end seat may be drawn a hand under the water over a step
  (cosmetic). **For the merge, a user call:** the deploy branch's coast (since 2026-12-16)
  tires a swimmer past its open sea line; nothing here knows that line, so once merged a boat
  would cross it freely, the one way to go where a swimmer tires. *(Closed 2026-12-17: the
  open sea tires nobody now, so boats cross it like swimmers; the plate's hold is the edge.)*
- **Planted faults, one at a time, each caught:** server, the swimmer check, the boarding
  check, the bend's grade, the diver's line and the open floor (by its unit test, the fixtures
  and now the 400 voyages); client, six in the helm and the water (the ticks owed, the heading
  band, the current left out of the frame's step and of the speed the bands are measured by,
  the turn from the heading drawn, the bend's grade), each failing `probe_vehicles.gd` or
  `check_vehicle_step.gd`.

## As built: slice 1c (2026-12-22)

*(Written when it was built, before it shipped; live since 2026-12-28.)*

Walking on decks, on `feat/player-flight` in both repos, local: nothing pushed, merged into the
deploy branches, exported or deployed. Wire `PD_W0035` as built (`PD_W0036` since the merge of
2026-12-24, below); no migration. Rule A15 in
`docs/reference/invariants.md` is new; the sheet is
`docs/playtest_notes/vehicles_slice1c_decks_checklist.md` (two seats).

What section 3 and the handoff did not say, or said differently:

- **A deck is a table of the kind's row** (`[vehicle.deck]` in `data/vehicles.toml`, `deck` in
  the client's copy, compared number by number): a floor height, a capacity (everyone aboard,
  in seats and on the deck together), a convex outline, gangways, boxes and round posts. All of
  it is in the vehicle's own frame: x to the right, z aft, y up from the base of the hull. The
  load checks: the outline inside the hull's circles, nothing on the deck outside them or over
  the kind's top; a jump from the highest thing that can be stood on keeps the head under the
  top; every gangway has room for a body on the deck and ends 0.4 to 3 m from the hull;
  everyone can get up out of every seat. A thing on the deck is a floor when it is no more than
  2 m over the deck and a wall when it is taller, so no fall on a deck hurts.
- **The airship** (the Airship Bell, Hadrik): 12 m/s, turning 0.6 rad/s, 22 m long
  under a gas bag and 12.6 m tall. A deck of 15 m by 4.6 m, 1.6 m over the base: a raised stern
  with the wheel, a cabin walked into, a chart table, benches at both rails and the stern, a
  mast, barrels, crates to climb. Nine seats, twelve aboard, a gangway on each side. It waits
  five minutes empty.
- **A body aboard has one place**: a seat, or its feet on the deck (`Place::Seat`,
  `Place::Deck`). On the wire a deck is seat 254 (`ON_DECK`) of `PlayerAboard`, which now says
  where on the deck and facing which way; `Board` with 254 asks to be up out of a seat.
- **Every Move says what its sender stands on** (`Move.frame`: the ground, a seat, a deck). A
  Move made for another place than the server has the body in is heard and asks for nothing. The
  client learns of a change of place half a round trip after it happened, and its Moves of that
  long were made for where it was: a run along a quay would have been a pull on the helm, a
  facing in the world a facing on the deck. This also ends 1a's flagged drift of a vehicle
  boarded on the run.
- **The walk** (`world/decks.rs`, one step a tick for each body on a deck) is the ground's own:
  the solids rule, the half-metre step up, the jump and the fall, a run at the speed the body
  has on the ground (load, buffs and snares with it), a crouch at half. Three things are a
  deck's own. A wall stands round the outline at every height, so no step, jump or slide leaves
  the deck. A fall costs nothing. And a body stays up on a thing until no part of it is over
  that thing, then falls beside it: the ground's client lets a body roll off an edge by its
  physics, and there is no physics under a deck on either side.
- **Coming aboard** is up the nearest gangway onto the deck; the owner goes straight to the
  wheel when it is free. No seat is taken from the ground: a seat is walked to, and taken from
  within 2 m along a clear run (not through the cabin's wall). Getting up puts the body where
  the seat is. **Leaving** is down the gangway nearest on the deck whose foot is a place for a
  body, else under the ship's middle, by the landing rule as before. Between two places on one
  deck the wait is half a second; coming aboard and leaving keep their two seconds.
- **What is sent.** To a walker themself, their place every tick (`PassengerPosition`, under the
  sequence of the last Move taken into it), which their own client checks its walk against. To
  the players who can see the ship, a walker's place when it has changed (half a centimetre, or
  a thousandth of a radian) and otherwise twice a second. Nothing at all for anyone in a seat.
- **The client.** `DeckWalk` is the server's step, `DeckWalker` the local body's prediction (one
  step for each Move, the picture between the last two of them, brought to the server's word
  only when that is off the way it walked) and `DeckTrack` everyone else's place, a tenth of a
  second behind, as the ship is drawn. The ship's node puts each of them on her every frame, so
  nothing she does moves anybody on her. The body is no physics body on a deck. The model's feet
  go by its steps on the deck and not by the ship's way (`RaceAnimator.set_carrier`).
- **The camera turns with the vehicle** (decision 11) for a passenger and on a deck: the body
  is turned as the ship turns. At the helm the ship turns to the camera's body, as before.
- **Clicks.** Right-click the ship from the ground to come aboard; on her, a seat to take it, a
  gangway to step ashore, the hull for the nearest seat. The sit key, or a walking key pressed
  since sitting down, gets up. `/seat` takes the nearest, `/seat <n>`, `/seat helm`, `/seat
  deck` name a place. A left-click goes through a vehicle, to whoever is on it. A right-click
  now passes through one's own body, everywhere in the game: the camera rides behind it, so
  what one faces was behind it on the screen (and a Gnome's blocker is as tall as a Human's).
- **The Rowboat is the art agent's boat** (`scripts/rowboat_model.gd`), the blue one moored about
  Coldrun's harbour: the same length, waterline and floor as the kind's row, by chance to the
  centimetre. The pair of oars that lies in it there is left out (two riders sat in them), the
  bailer moved from under a third, and what a helm needs is cut from the boat's own planks: a
  bench, a rudder and tiller, a pole with a ship's lantern that lights at dusk with the town's.
  The oars on its locks square to the water on the pull and go back flat.
- **What stands on her deck is drawn from the deck's table** (`scripts/airship_model.gd`), so what
  is seen is what stops a body, and everything drawn lies inside the hull's circles and under
  the kind's top (a check). Inside the cabin the camera stays in it: walls on the camera's own
  layer, which nothing else reads. The airship is placeholder shapes in the zone's paints with
  the art agent's crates, barrels, rope and lanterns; a model of its own is the art agent's.

**What it costs** (section 4's three measurements):

1. **The step alone** (`tick/vehicles/cost.rs`: an airship under way over the shipped zone,
   fifty aboard, twenty of them walking, 1,200 ticks, a release build): the vehicle step takes
   0.13 ms a tick at the median and 0.17 ms at the 99th percentile, the relay 0.05 and 0.13 ms;
   the two together 0.29 ms at the 99th percentile, against a target of 2 ms and a tick of 50.
   With the airship's own twelve aboard and five walking, 0.08 ms.
2. **The wire, counted** in the same run: fifty aboard cost 968 messages and 24 KB a tick, where
   the same fifty standing together on the ground cost 2,500 messages; her own twelve cost 66
   messages and 1.7 KB, against 144.
3. **Twelve real clients** (`tests/world/deck_load.rs`, by hand, release, every client over its
   own socket on one machine, 10 s ashore and 40 s under way): ashore 144 messages a tick and
   a tick of 0.51 ms at the median, 0.74 ms at the 99th percentile; aboard, five walking, 84
   messages, 0.54 and 0.77 ms. The ship's place and each walker's own reached every client for
   every tick of the 800, the longest wait between two of them 125 ms. The one long tick of the
   run (88 ms) is the minute's save of twelve characters and not the ship.

So a ship full of people is cheaper to carry than the same people standing in a field, which is
what the model was for ("without killing the server").

**Found on the way: a server run on Windows ticked 16 times a second.** Its loop counted each
tick's fifty milliseconds from when the last one ran, and Windows wakes a sleeper up to 16 ms
late, so every tick pushed the next one back. Every client walks, flies and rides at twenty a
second, so on a local server each of them was pulled back a fifth of its way, all the time. The
clock is a fixed grid now (`world_clock` in `tick/mod.rs`, with a test). The R720 runs Linux,
whose timers are never that late: it ticked 1,200 times a minute before and does now.

**Tested, on the final tips** (server `04c9aad`; client `5ccfd35` and the records after it):

- **Server:** `cargo fmt --check` and clippy (`--all-targets`, `-D warnings`) clean; the library
  builds with the fuzzing feature on; the whole suite green: 721 unit tests and the sixteen
  soaks at their everyday sizes, 246 world tests (real clients over real sockets), 29 protocol
  tests, and the auth, persistence, ledger, migration and report tests: 1,030 in all. Three
  more are run by hand: two that print a map, and the twelve-client load run.
- **Long soaks** (a release build): a million keep-aways of the cheat's soak (700,000 of them on a
  second seed), 400,000 chases of the mob soak and 20,000 voyages of the vehicle soak (18 million
  ticks; 46,381 summons, 17,745 boardings, 427,449 ticks walked on a deck, 183,903 of them under
  way, 13,282 jumps on a deck), all on the final tip; 60,000 voyages and a million walks of the
  walk soak on the tips before, whose code the last commits leave alone. On the zone's own ground:
  40,000 grounds of ways, 4,000 pairs of zone chases, and two people out of a mob's reach round
  27,000 mobs in 123,764 fights, none of which has it for more than its second. All clean.
- **Fuzzing:** in WSL: an hour of all four targets on `87d212d` (`vehicle_voyage` 25,144 runs,
  `mob_chase` 472,454, `walk` 808,561, `mob_keep_away` 92,354), an hour of the two mob targets on
  `6dcca1b` (645,671 and 121,233) and half an hour of them on the final tip (386,984 and 74,109):
  no crash, no timeout, nothing out of memory.
- **Client:** all 33 checks (`check_all.ps1` against the vehicles server; `check_invariants.gd`: 42
  rules held by 445 named tests) and 62 of the 63 probes. The one that fails,
  `probe_window_geometry.gd`, fails on this machine only: it reads the player's saved chat
  layout, which was changed in play on 2026-12-22 (the chat window sits 5 px from the fixture).
  It is the UI's probe and was left as it is. `probe_decks.gd` steps by its own clock and exits
  2 at any frame rate but its own.
- **Planted faults:** 35 in the server's deck code, 84 in what the reviews left (the mob's rule,
  the lobby's door, a vehicle's ending) and 16 in the client's vehicle code, one at a time, each
  caught by a test. Every one that got past at first ended as a test that holds its rule now, or
  as a line taken out because nothing turned on it.
- **The costs again**, after the reviews (the vehicle code the final tip has), with the machine
  busy (the user's game and six fuzzers running): fifty aboard and twenty walking, the step 0.12 ms at the median and 0.29 ms at the
  99th percentile, the relay 0.06 and 0.22 ms, the two together 0.44 ms at the 99th percentile,
  968 messages and 24.3 KB a tick; her own twelve with five walking, the two together 0.14 ms,
  66 messages. Twelve real clients: ashore 144 messages a tick and ticks of 0.64 ms at the
  median, 1.63 ms at the 99th percentile; aboard 84 messages, 0.66 and 1.70 ms; the ship's place
  and each walker's own on 99.9% of the ticks at the least, the longest wait 142 ms; the one
  long tick (110 ms, a minute in) is the minute's save. The figures further up, taken on a quiet
  machine, are the ones to plan by.

**Flagged, the user's to judge after play:**

- Nobody rests aboard: sitting on a deck gives no seated regeneration, and a seat gives none
  (`regen::sitting_bonus_applies`: nothing can reach anyone aboard, so a deck over a camp would
  be a place to rest between pulls that no mob ever finds). Sitting on a deck does count for
  `/camp` and for memorizing a spell; a seat counts for `/camp` alone. (This note first said a
  deck's sitter regenerated as seated; the code never did.)
- A pet stands and takes it while its owner is aboard: it is stood down every tick, hit or not.
- A body that comes down against the side of something on a deck (off a bench along a crate) is
  put aside by up to its own radius.
- A fall on a deck costs nothing, whatever it is from.
- An airship hovering under three metres comes to rest on the ground when her driver gets up.
- A stranger's corpse under a hull does not take a right-click: the click comes aboard. (One's
  own does.)
- After a refusal for want of room a deed waits half a second.
- The airship's numbers: its speed and turn, twelve aboard.
- A walking key gets a passenger up out of a seat on a deck (not out of the wheel).
- Half a second between two places on one deck.
- A mast, a wheel or a rail does not stop anything outside the ship: nobody outside meets a
  vehicle at all (decision 6).
- On an edge a body stands with part of it over the side, and falls only when none of it is.

**Not in 1c:** fighting aboard, sleeping quarters, doors that shut, ladders, a second deck, cargo
that holds anything, an airship that is hired and not owned, vehicles on vehicles.

### The reviews of slice 1c (2026-12-22 and 12-23)

On the user's word ("Swarm that shit."), four rounds in one night, each a handful of read-only
agents on Opus with a lens apiece: the slice itself (eleven agents, the second half of them
trying to refute the first: 32 findings, and of the 22 checked that way 21 stood), then what had
been changed for the round before (nine agents, 32 findings; nine, 17; five, 11). Each finding
was read in the source before anything was changed, fixed by one pair of hands, and given a test
that fails without the fix. What the fourth round found in the perch rule was then taken up by
the soak, made strict, over several million fights.

**Older than vehicles, and live on the R720 until its next redeploy.** None of these needs a
client, a migration or a change on the wire, so they shipped ahead of the vehicles on 2026-12-23,
on the user's word: the deployed version with only these fixes on it, and a ledger that keeps a
relog's cooldowns, is the server's deploy branch at `1f83186` (664 unit and 230 world tests;
`handoff_vehicles_slice1b_finish.md` has the commits in order).

- **A mob that could not reach its attacker could still be killed at no risk** (rule C5). Held
  out, it is meant to be worth one second of blows, to evade, and after eight seconds to go home
  and heal. Nearly every way of being out of its reach had a gap in that, as old as the rule:
  somebody on a rock (it swung wide at each corner; every new stuck clock had a second of its
  own, and a change of target, a walk of a metre along a roof, a root, a stun, a charm or a hop
  into its reach and out again each began one), on a bridge or a roof with open ground under it
  (nothing was ever asked: open for 2,376 ticks of 2,400), across water or over a cliff's edge,
  behind a wall (all along a fence met at a shallow angle), and two people in two such places who
  turned it to and fro before it got to either. A held mob now takes the walk to its target in its
  head, by the very steps its feet would take, and is held for as long as that does not get
  there. (First it looked for a way in lanes beside the line. The last long run of the soak found
  the hole in that, a rock whose one side leads round and whose other the mob slides to, and a
  search of the zone's own ground found places like it everywhere.) The rule in
  `invariants.md` lists the ways out of its reach, what lets go of a held mob (a swing of its
  own, a second of running free, the end of the fight, and nothing else) and the two things left
  open. Server `22c612c`, `cc5d734`, `ff6e410`, `2d3fe3f`, `074b9d0`, `acc9efd`, `6dcca1b`, `04c9aad`.
- **One run in 37 off a cliff stopped at its edge**, for players and mobs alike, and stayed there
  while the key was held: a last step ending a hair past the edge, and still a little higher than
  it began, was refused as a climb onto the face. On a player's own screen they were over the
  edge and falling. A step over a crest climbs nothing, and the body has left the ground in the
  next tick, key or no key (`84fe89a`; rule A5).
- **A mob led along a raised floor by a wall would not step off that floor's end**, since the way
  to whoever it was after lay behind it by then: it went to and fro up there until it gave up
  (`acc9efd`).
- **A client that held back its EnterWorld was a ghost.** It walked the zone unseen by mobs and
  players and entered, or was saved, where it liked; it rested at the seated rate, and ran a cast
  bar nothing could break, to come in with the spell finished. From the lobby a character comes
  in or goes, and nothing else (`b079614`, `b6fcbfc`; rule A16).
- **A diver out of air had a fresh breath** for a login, a quit from the lobby and a login; and a
  window closed on the character screen left its character linkdead for thirty seconds in a world
  it was not in (`10df8cf`).
- **A root, a stun or a mez held a body only from its next Move**, so a client that kept its Moves
  back walked on under one for half a second (on the ground that is PvP only). One reading for
  the ground, a deck and a helm, `PerConnection::acting_direction` (in `256294c`; rule A17).
- **A hostile spell that did no damage angered nothing**: a snare, a root or a slow from beyond a
  mob's sight was a free opener. Whatever lands on a mob is resented, and only damage is credit
  for the kill (`074b9d0`, `0bd494f`; rule C6).

**In the deck's step** (server `2f9d4ff`, client `c4cf214`): a jump mounted what stood a jump and
a step up (1.7 m, not 1.2); a body whose side had got over such a thing came to stand in the air
beside it; a body run off a low top stood half a metre under it, in the air, until its next
step. A jump is a jump, a body on its feet stands on something, and one that comes down against
the side of a thing is put out of it by as far as it was into it, never further than its own
radius.

**In places aboard, endings and lines of view** (server `256294c`, `9439454`, `48aa015`,
`fc8b81d`, `3159749`):

- A body set down from a vehicle walked off on the direction, and jumped on the jump, it had
  asked for in the deck's frame.
- A pet left on guard took a target the moment it was hit and earned for an owner safe in a
  seat. It is stood down every tick its owner is aboard or in flight.
- A thousand deeds used in one tick had a thousand places looked for. One vehicle request a
  player a tick, and a deed refused for want of room waits half a second.
- **A long hull with its bow over a cliff's top counted as low while its middle was over the
  valley**: getting off, putting it away, or having it end set bodies down on the valley's floor
  at no cost, a free way down any height; and the low side's gangway of a ship at rest across a
  slope was one of eight metres. How low a vehicle is, is read where the body would be put
  (`rules::under_the_hull`), under the middle or the nearest part of the hull that will do; a
  gangway's foot is held to the same; however an air vehicle ends, one that is low has landed
  (nobody has fallen, her owner included); and whoever is saved or dies aboard one that has
  landed is where they could have stepped off it.
- A fall and drowning refused a seat for ten seconds, as a fight does, so a swimmer out of air
  could not climb into the boat beside them. Only a blow taken, a swing or a hostile cast is a
  fight (`last_struck_at`).
- An air vehicle let go low over the ground came to rest only when its driver stepped straight
  down from the helm; left by way of another seat or the deck it hung up to three metres up for
  as long as it stood empty. It comes to rest however its helm emptied (`rules::rest_pose`).
- A spell's bar ran on in a seat, where no blow could break it, and went off on stepping down. A
  cast ends where its caster goes aboard.
- A watcher and a vehicle that crossed a line of view in the same tick left the watcher's client
  with the riders standing where the vehicle had been. A vehicle shown at a crossing is shown
  with who is aboard (`handlers::send_riders`).
- Where a vehicle was let go was told only with its next keepalive, up to half a second on, so
  every client drew it where it had been and then jumped it. It is told in the tick its helm
  empties.

**On the client** (`b296404`, `717318e`, `5ccfd35`): a vehicle parked over the player's own
corpse, a bag, a sign or somebody who serves took every right-click meant for it (what lies under
it has the click now; what lies beyond it does not); the airship's click box was a rectangle with
a corner of open air each side of her bow; a dead rider was drawn at the seat's height until they
respawned, the corpse on the ground below; a run latched with the autorun key was carried into a
seat and ashore; a vehicle whose stream had been quiet hung and then jumped most of the way to its
next place, and one lost message was taken for such a quiet; the body's own pace left the snare
out, so a snared walker on a deck surged ahead and was pulled back; and memorizing a spell on the
deck broke off half a metre on, because the ship had moved.

**In the sheets:** fourteen rows said what the code does not do (among them that sitting on a deck
regenerates as seated, and that a pet's fight is no bar to a seat). Each was read against the
source and corrected, and the three sheets have rows for everything above (94, 62 and 76 rows).

**The deck probe went by the wall clock** and failed some runs on a busy machine (the user's
game was running): the vehicle was drawn by the wall clock while the probe stepped frames of a
sixtieth, so a frame the machine took long over moved the ship further than a frame's worth.
Everything a vehicle draws from the server's word now reads one clock
(`RemoteVehicleManager.deck_clock`): the wall clock, unless a tool sets `clock_source` to its own
count of frames, as the probe and the film do. The probe's check lines are the same on every
run, and two checks keep it so (a ship under way is drawn going evenly; held to one moment of
the clock she is given, she and whoever walks her hold still).

**What holds the perch rule now.** Nobody had tested it but from the top of one crate. The
keep-away soak (`world/fuzzing/keep_away.rs`, fuzz target `mob_keep_away`) plays the cheat: one or
two people whom a random mob can never reach, by a flood of its own steps, standing, running,
swimming, hopping, dancing, rooting and stunning, and striking whenever a blow would land; every
tick of every fight is held to one second, counted tick by tick in four ways (people on a top;
nothing but solids between; from the ground's first stop on; from the first turn on). Most of the
holes above were its own finds or were found by reading what it could not see yet, and the last
of them were faults of the new rule itself: a walk in 25 cm pieces that hopped over a narrow
face, a pool or a low stone, a leg pushed back and back that was taken for walked, a way round
promised where a mob's own step never looks for one, and at the last a way round one side of a
rock where the mob's feet slide to the other. So the walk is the mob's own, step for step
(`Entity::own_walk`), and what it says of a way is held beside what mobs do that are sent down
it (`a_way_found_is_a_way_taken`): over 40,000 random grounds, of 164,816 ways it calls open,
none ends at anything solid, and two end at a face that begins on the very line walked. The
zone's own ground is searched as well, for two places near a mob that it gets to neither of
(`two_people_out_of_reach_have_one_second_of_a_mob`): in 123,764 such fights beside the zone's
rocks and walls no mob is open past its second, where the lanes had 186 in 144,814 open for as
long as anyone liked. The other half is held too: mobs set down on the zone's own ground still
get to people as they did, and are open on the way (`world/fuzzing/zone_chases.rs`, 4,000
pairs):

| Whoever it is after | In the open: got there, evading | Among solids: got there, evading |
|---|---|---|
| stands | 98.9%, 0.00% of the way | 94.7%, 0.87% |
| runs for twenty seconds | 58.4%, 0.04% | 55.9%, 0.47% |
| two who draw it off each other | 100.0%, 0.02% | 99.8%, 0.98% |

And a mob set on each of the zone's 1,145 floors a body can walk (1,128 of them raised) is open to
whoever stands there with it.

**Left open, flagged:** the two things C5 names; a mob slowed by a snare may give up going round
a wide rock, since eight seconds are eight seconds for it too; a mob whose way leads in under the
edge of one of the valley's leaning rocks stands there until it gives up, one chase in sixty on
the zone's ground (its head would meet the rock, and it looks for no way round that; it evades
meanwhile, so nobody gains by it); and a body wedged between two solids on a deck has no rule of
its own (not met in any voyage of the soak).

## The open doors build merged in (2026-12-24)

The interiors and doors of Coldrun shipped first (wire `PD_W0035`, minimum client 0.11.0, with the
live holes and the login on a deck), so the vehicles are wire `PD_W0036` and minimum client
0.12.0 since this merge: server `a6bc287` (the merge) and `10500c4` (the rules below), client
`6fb7068` and `8041a4d`, local on `feat/player-flight`. On the wire the doors' messages keep the
places they shipped with and the vehicles' follow them. The world loop runs the doors, then the
vehicles, then the movement. A deck walks by the ground's own step, which the interiors changed
(a body's floor counts its width; a jump up a step is taken as a jump), so the deck's fixtures
were recorded again and the client's deck walk follows.

The two builds were made apart. Read together, three things were wrong, each fixed with a test
that fails without the fix:

1. **A rider's click on a door.** It was answered with the flier's words. Nobody works the world
   from a seat or a deck: refused with the rider's own line, and the client asks nothing.
2. **A door shutting on a vehicle.** A leaf is a solid once it is shut. A door that closed on a
   hull standing in its doorway left the vehicle inside a wall. A door waits for a hull as it
   waits for a body (`doors::doorway_held_by_hull`: every hull circle, at every height the hull
   fills); a hand that tries is told "Something is in the doorway."
3. **A doorway as a set-down spot.** A vehicle remembers the last spot that answered
   (`Vehicle::set_down`). Had that been a doorway whose door then shut, nobody aboard had
   anywhere to be put, and the guard behind it sends them to the town's arrival point: a free
   trip home from wherever a door stands. A doorway is never a spot, open or shut
   (`Obstacles::in_doorway`), so what a place answers does not change when a door moves.

With them, an open leaf is no floor (`top_under`, both sides).

What the interiors' notes asked of this merge, and the answer: "a deck that moves must count as
a door that moved" does not apply. That note is about the movement step's memory of a body it
found no way out for (`PerConnection::no_way_out`, keyed by the place and by `door_moves`).
Bodies on the ground do not collide with vehicles, and a deck's solids are the deck's own, in
the ship's frame (`Deck::solids`), so a vehicle moving changes nothing that memory was made
from.

**What the long runs found** (server `222f227`, tests only): the voyage soak's book of a jump on
a deck was written for the old step rule. Since the interiors a rising body that meets a floor
is carried onto it and keeps rising (`fall::vertical_step`), so on a deck a jump beside a step
peaks about 1.4 m over its footing, not 1.225 m. Nothing new is reached by it and the outline is
a wall at every height. The book now asks, tick by tick, that a body in the air goes up by its
own speed or onto a top no more than a step over where it left its footing; the old bug (the
step going up with the body) planted back is caught by it. And the walk soak counted a top
within 2 cm over a body's feet as its floor even where its head had no room up there (a GM flung
inside a rock, under a slab): a top is a floor to the soak only as far up as the head has room.
That walk fails the same way on the deploy branch; the server is right in it.

**What a second read found** (five read-only readers, one seam each, the same evening; each
finding checked in the source, fixed with a test that fails without the fix; the session note's
section 8 has the detail):

4. **The tick of boarding.** A `UseDoor` or a loot that arrives while the body is still on the
   ground is only stored; the door and loot steps run after the boarding step. Sent with a
   `Board` in one tick, both were done from the seat. Each step asks again when it acts
   (`handlers::untouchable_refusal`).
5. **Open sky over a point is not open sky over a body.** `landing_spot` asked whether a top
   stood over the point under a body's middle. A point fits through the crack between the two
   halves of a roof: on Coldrun, fourteen sampled spots inside one shut house answered as
   landing spots. The question is asked of the body's whole width (`Obstacles::bare_over`),
   and going aboard from below asks the same of the underside (`nothing_between`). A proof
   over the real town holds it: every landing spot in and about each of the 75 buildings is
   ground the real step walks to from the street with every door shut.
6. **A hung leaf.** `bare_over` counts a door's leaf open or shut, so the ground under a leaf
   hung over open ground answers the same whichever way it stands.
7. **The client's correction on a deck** stood a rising body on a step the server had carried
   it onto in a jump; it leaves a rising body in the air (`DeckWalker._put_right`).

**Flagged, not built:** the voyage soak's sceneries have no doors (the property test over every
kind of hull at a gate, and the test with real clients, hold rule 2; a soak with doors is the
next step if doors and vehicles are to be trusted together in the open); a hull at rest on a
shut gate's top hangs in the air when the gate opens, until it next moves; a parked vehicle
holds a door open for as long as it stands there, which will matter when doors have locks; a
hole in a roof wider than a body would still be a way down (the town proof finds none and fails
if scenery makes one); three nooks on the quay a set-down body has to jump out of
(`landing_spot` runs every tick for every vehicle, and the search that would rule them out is
too dear to run there). Two more were settled on 2026-12-30: merchants, quest turn-ins and the
bank answer a body in a seat within their range, and that stays (the user: "a midevil drive
through"); and a relog no longer clears the ten seconds "in a fight" that stop a boarding (rule
S6).

## The review of 2026-12-13

The first version of this design (commit `c48f40d`) was reviewed against the code the same
night by an independent reviewer. Its findings, each verified, are folded in above: setting
people down with `place` (a perch and a way through walls), walking or jumping off a deck, the
vehicle's size and height never meeting the world, circles stepped one by one tearing the hull
apart, passengers earning while untouchable, pets farming for an untouchable owner, ports
undone by the next vehicle step, corpses and saves on perches, boats with no shore and across
the chute, the pet id range swallowing vehicles, positions arriving before spawns, the
two jobs of one sequence, the client body under a moving node, a load test the harness cannot
run, and a first slice too big to build in one go.

## Sources

- [Space Engineers performance advice (Keen)](https://www.spaceengineersgame.com/performance-advice/)
- [Please remove global PCU limits (Keen support)](https://support.keenswh.com/spaceengineers/pc/topic/please-remove-global-pcu-limits)
- [Space Engineers server performance: sim speed, PCU, cleanup (LOW.MS)](https://low.ms/de/blog/space-engineers-server-performance-sim-speed-pcu-cleanup)
- [Frontier forums: Star Citizen physics grids](https://forums.frontier.co.uk/threads/star-citizen-discussion-thread-v12.548510/page-1370)
- [Massively OP: Star Citizen CTO on server meshing, February 2026](https://massivelyop.com/2026/02/06/star-citizen-cto-outlines-progress-on-server-meshing/)
- [RSI Spectrum: positional desync](https://robertsspaceindustries.com/spectrum/community/SC/forum/50259/thread/positional-desync-is-back-full-force-cig-are-you-a)
- [AzerothCore: MovementInfo::TransportInfo](https://www.azerothcore.org/doxygen/d2/d70/structMovementInfo_1_1TransportInfo.html)
- [AzerothCore: the transports table](https://www.azerothcore.org/wiki/transports)
- [Warcraft wiki: Vehicles (mechanic)](https://warcraft.wiki.gg/wiki/Vehicles_(mechanic))
- [Altered Gamer: Wrath siege vehicles](https://www.alteredgamer.com/wow-wrath-of-the-lich-king/5293-world-of-warcraft-wrath-of-the-lich-king-siege-vehicles-details-revealed/)
- [EQ Bards mailing list, 1999: stranded on the boat ride](https://raw.githubusercontent.com/dbsanfte/eq-archives/master/mailing-lists/eqbards/html/2456.html)
- [EQEmulator forums: boats](https://www.eqemulator.org/forums/showthread.php?p=130409)
- [SWG manual (archive): vehicles](https://www.swgemu.com/archive/scrapbookv51/data/20070128130746/manual_detail_090.html)
- [SWG Restoration wiki: vehicles](https://swgr.org/wiki/vehicles)
- [Lineage 2 wiki: Chronicle 4 patch notes](https://lineage2wiki.org/c4/patch-notes)
