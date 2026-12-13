# Vehicles: ships, boats, mounts and machines that carry people

*Designed 2026-12-13, nothing built. Asked for by the user on 2026-12-12 and 12-13: "a solid
design for vehicles would be very wise", then "multiple characters should be able to ride on
the same vehicle and move around on the same vehicle without killing the server", with Space
Engineers and Star Citizen as references, then "Go ahead with the design doc". **Fourteen
decisions wait on the user (section 9).** This design takes over from player flight
(`docs/design/player_flight.md`, built on `feat/player-flight`, unshipped): its two mounts
become this design's first vehicles, and its wire bump should ship once, with slice 1 here.*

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
exist on its own: a new entity kind with its own id range (`IdKind::Vehicle`, a
`VEHICLE_ID_BASE` above the pets'), its own position and heading, an owner, a kind from a data
table, and a list of who is aboard. It lives in the AOI grid like a mob. **A vehicle with no
driver does not tick** (it is parked; it sends a keepalive and nothing else), so parked boats
cost what parked bags cost: nothing.

### 3.2 Kinds are data

`data/vehicles.toml` on the server and `data/vehicle_definitions.gd` on the client, held
together by a lockstep check like the items'. A kind names:

- how it moves: `air`, `water` or `ground`, its speed, acceleration and turn rate;
- its **hull**: a few circles along its length in its own frame, the only thing that meets the
  world;
- its **deck**: an outline, a floor height, and a handful of solids in its own frame (rails,
  mast, cabin walls, crates), the same `Prism` shapes the zone's obstacles use;
- its **seats**: a helm (the driver's), passenger seats, and how many may be aboard
  (capacity);
- where people board, and how far.

The griffon is a kind with one seat and a saddle for a deck; a rowboat one with six; an
airship a long deck with rails all round, a cabin and a helm.

### 3.3 Passengers live in the vehicle's frame

A character aboard is stored as **a position and heading on the deck**, not in the world. Each
tick:

1. The vehicle moves once (3.4), as a rider moves today.
2. Each passenger who is walking takes the ordinary walking step **in the deck's frame,
   against the deck's own solids**: the deck floor is its ground, the rails and the mast its
   obstacles, the same `Obstacles` rules (`resolve_at`, `stand_top`, `ceiling`) on a set of a
   dozen prisms instead of the zone's 45,000. A rail stops them; a crate can be stood on.
3. Every passenger's world position is worked out from the vehicle's: turn by the heading, add
   the position. A passenger standing still costs one multiply.

The vehicle turns only left and right (its heading). Any tilt, bob or roll is drawn by the
client and never simulated, so "rotate the deck" is one angle. One level only: no vehicle on a
vehicle (a griffon cannot land on an airship's deck) until a later slice asks for it.

**Leaving the deck** is a transfer from the deck's frame to the world's, decided by the server
(3.7). It is never "walking off the edge and seeing what happens".

### 3.4 How a vehicle moves

The driver's Move steers the vehicle (W and S throttle, A and D turn; an air vehicle's Space
and Shift climb and descend) instead of walking them. Each tick the server takes the vehicle's
step with the rules already built for bodies:

- **air**: today's `mount_step` (the flight map, the 120 m ceiling over the floor, cliffs
  climbed, the head-room rule, the eased descent), applied to each hull circle;
- **water**: on the surface only (`Terrain::water_level`), every hull circle over water at
  least the kind's draft deep, carried by a river's current (`world/water.rs`), stopped at the
  shore;
- **ground**: on landable ground only (the roam map), under the kind's own slope limit, the
  hull following the ground.

A turn or a step that would put any hull circle into a solid, a face or out of its medium is
not taken (the hull holds, as a body holds). No momentum, no collisions between vehicles, no
physics engine: kinematic, with the ease the GM flight's glide already uses.

Vehicles **do not collide with bodies**, ours or others' (bodies already pass through each
other in this game), and a parked vehicle is **not a solid to anyone outside it** (decision 6):
no wall, no perch, nothing to grief a doorway with. You board by the interact verb, not by
climbing onto it.

### 3.5 What goes over the wire

Today every in-world player's Position goes to everyone who can see them **every tick**,
standing still or not (`tick/position_fan.rs`, step 6; only mobs and pets are gated on
movement). A ship with 20 aboard therefore costs 20 Positions per watcher per tick before it
moves at all; that part is not new. What changes:

- **One `VehiclePosition { id, pos, yaw, sequence }` per vehicle per tick** to whoever can see
  it, while it moves; a keepalive while parked.
- **A passenger's Position carries their deck position instead of their world position**: a
  trailing `vehicle: Option<EntityId>` on `Position` (WoW's `TransportInfo` shape), the
  position then relative to the deck. Each client works out the world position from the
  vehicle it is already drawing, so **a passenger stays on the deck on every screen** (sent as
  world positions, each body would be interpolated on its own and wobble against the ship: the
  EverQuest boats' "soft spot").
- **A passenger's Position is gated like a mob's**: sent when they move on the deck, plus a
  keepalive. A passenger standing still costs a keepalive, not 20 a second.

So the traffic for one ship, per watcher, is about `20 x (1 + walkers) + keepalive x
standers` messages a second, where today's players would cost `20 x everyone`. The same gate
could later cover every player standing still anywhere; that is its own change, not this one.

Boarding and leaving are intents (`Board { vehicle }`, `Disembark`), answered by the
`VehicleSpawn` / aboard state the client draws. A newcomer is told the vehicle before its
passengers, as the pose and mount relays already order their messages.

### 3.6 The client

A `RemoteVehicle` node (interpolated like `RemoteEnemy`) with its passengers **parented under
it**, each interpolating its deck position; the player's own body, aboard, is parented under it
too and predicts its deck walk with the same rule the server uses (a mirror like
`_mount_move`), sending its direction in the deck's frame. The driver's client predicts the
vehicle (the flight reconciler, keyed by sequence) and everyone else interpolates it. The
camera follows the vehicle's turns while you are aboard (decision 11). Models: placeholders in
code at first, like the griffon.

### 3.7 Getting on and off

**Boarding**: the interact verb on the vehicle within its boarding reach, refused in a fight
(the mount's combat lockout: a blow dealt or taken, or a hostile spell, in the last 10 s, or a
mob hunting you), while falling, swimming (except onto a boat from the water), held, or with
the vehicle full. Who may board is decision 3. You appear at a boarding point on the deck.

**Leaving** depends on where the vehicle is:
- a **boat**: step over the rail into the water and swim (water is a road; the boat is only
  ever on water a foot or a swimmer reaches), or `Disembark` at a shore;
- a **ground vehicle**: `Disembark`, set beside it by the placement rule (`place`);
- an **air vehicle**: only by the landing rule player flight already has (within 3 m of the
  floor, on a landing spot: bare, dry ground a foot reaches). **No jumping off an airship**: a
  fall from the air can be steered onto a perch or past the zone's edge (the review finding of
  2026-12-12), so an air vehicle's deck is railed all round and its rails are walls.

**Anything that ends a vehicle while people are aboard** (the owner logs out, disconnects past
the linger, dies, the vehicle is dismissed or its deed is lost) sets everyone aboard down: a
boat at its last shore, an air vehicle at its last landing spot (each passenger placed by
`place`, so nobody lands inside anyone or anything). A logout aboard saves the passenger at
that same spot. Nobody is ever left in the air or on the water with nothing under them.

### 3.8 Fighting

Version one: **nobody fights aboard, and nobody fights anyone aboard** (decision 4), as for a
rider today: mobs do not target passengers, passengers cannot swing, cast or use skills, no PvP
to or from a deck. Boarding mid-fight is refused, so a ship is no way out of one. Fighting from
decks (pirates, siege engines) is a later slice with its own design: which seats may fight, the
evade rule for mobs that cannot reach a deck, damage to the vehicle.

### 3.9 Getting a vehicle

Version one: **a deed item summons it** (SWG's deed, today's Griffon Feather): use the deed and
your vehicle appears beside you, placed clear of solids and over its medium (a boat only on
water you are standing in or beside); one vehicle out per player. It goes back into the deed
when dismissed, or when it has stood empty and driverless for 5 minutes (decision 8). It is not
saved in the world, so slice 1 needs **no migration**. Vehicles in the world, garages, damage
and repair come with player building (slice 4).

### 3.10 Building your own (slice 4, an epic of its own)

Space Engineers' idea without its physics. Players assemble a vehicle from parts (hull pieces,
deck, rails, mast, sails or rotors or wheels, seats, a helm) on a 0.5 m grid at a shipyard;
the server checks every part placed (it is held, the build is connected, within the budget)
and **compiles** the finished vehicle once into a kind exactly like a hand-made one: hull
circles, deck outline and solids, seats, and stats derived from its parts (speed from engines
against mass, the medium from what it moves on). The server never simulates a part.

- **A budget from day one** (Space Engineers' PCU): a cost per part, a cap per vehicle and per
  player, so the worst a build can cost the tick is known before it exists.
- **Persistence**: a `vehicles` table and its parts (a migration); the deed becomes a unique
  item pointing at its vehicle row, which needs the item-identity decision already open
  (server_design's open question 1: unique runtime items).
- **The ledger**: parts consumed into a vehicle, returned by scrapping, written in the item
  ledger's books, so a scrapped or lost ship can never duplicate its parts.
- **Garages and damage** (SWG): repair at a garage, a disabled vehicle, upkeep.
- **The craft**: parts made by a tradeskill; the Gnome's Clockwork Engineering prestige is the
  obvious home for airships and ornithopters, Beast Master taming for creature mounts.

## 4. Cost: the numbers we hold ourselves to

The tick is 50 ms; the `world health` line reports tick work at the median, the 99th
percentile and the worst once a minute (11-30: a median of 0.4 ms and a worst of 13.1 ms with
one GM flying the zone).

- **Per vehicle per tick**: one step of a few hull circles, each the cost of one body's step.
- **Per walking passenger per tick**: one walking step against about a dozen deck prisms
  (cheaper than a step in the zone, which searches a grid of 45,000).
- **Per standing passenger**: one transform.
- **Wire**: section 3.5.

**The load test** (slice 2): 50 test clients aboard one airship, 20 of them walking the deck
at random, the ship flying a loop, for a minute: the 99th-percentile tick work must stay under
10 ms and nothing may be dropped. An ignored test in `tests/world/`, run on demand like the
long soaks, with its numbers in the session note. Capacity per kind (decision 12) is set below
what the test shows.

## 5. Exploits, and the answer to each

| # | Attempt | Answer |
|---|---|---|
| 1 | A faster vehicle, or a forged deck position | The server reads the kind's speed from its own table; a Move carries a direction only; the deck position is the server's. |
| 2 | Board to escape a fight | Boarding takes the mount's combat lockout (blows, hostile spells, a hunting mob). |
| 3 | A passenger used as a free taxi out of danger | The lockout is per passenger, not per driver. |
| 4 | Board from far away (a teleport) | Boarding reach from the deck; refused past it, whatever the vehicle's speed. |
| 5 | Carry people out of the zone | The vehicle is held to its medium's map (the flight map, water, landable ground) by every hull circle; passengers cannot leave an air vehicle except by the landing rule. |
| 6 | Jump off an airship onto a perch or past the edge | No leaving an air vehicle in the air; its rails are walls. |
| 7 | A deck as a perch to hit mobs that cannot answer | No fighting aboard (v1); later, the evade rule (C5) for a mob that cannot reach. |
| 8 | Drive the hull through a wall | Every hull circle is resolved against the zone's solids; a turn that would put one inside is not taken. |
| 9 | Park a vehicle as a wall, on a spawn or a doorway | Not solid to anyone outside it; empty and driverless for 5 minutes, it goes back into its deed. |
| 10 | Log out aboard, or lose the driver, in the air | Everyone aboard is set down at the vehicle's last landing spot or shore; nobody is left in the air. |
| 11 | Stand on the mast or the cabin roof to get higher | Deck solids are only climbable within the deck's own head room; no fighting from them anyway. |
| 12 | Flood a crowd with boardings, summons or vehicles | One vehicle out per player, capacity per kind, a cooldown on boarding and on summoning. |
| 13 | Summon a vehicle inside a wall or onto someone | Summoned only where every hull circle is clear and over its medium (`place`). |
| 14 | Duplicate a built vehicle or its parts (slice 4) | One vehicle row per deed; parts in and out through the item ledger. |
| 15 | A pet left on the shore as a free guard, or carried aboard to fight | Pets do not board in v1 (decision 13). |

## 6. Testing

- **Unit**: each movement kind (held to its medium, the hull through a doorway refused, a turn
  into a wall refused, the river's current on a boat), the deck walk (rails stop, a crate
  stood on, the world position of a passenger at any heading), boarding and leaving rules.
- **Integration**: two clients, one driving and one walking the deck, each told the other's
  deck position; a newcomer told the vehicle before its passengers; the driver logging out
  sets the passenger down.
- **The `vehicle` soak and fuzz target** (slice 2; it takes over the `ride` soak proposed on
  2026-12-12): random grounds with water, cliffs, solids and the plate's edge; random
  vehicles of every movement kind; random drivers, passengers walking, boarding, leaving,
  disconnecting, summoning and dismissing. Every tick held to: every hull circle in its
  medium and out of every solid, never past the rim; every passenger on the deck or set down
  on a landing spot, a shore or the water, never in the air with nothing under them; world
  positions equal to the deck transform of deck positions; nobody aboard after their vehicle
  ends. Planted faults, then an hour in WSL.
- **The load test** (section 4).

## 7. Slices

0. **Hold player flight.** `PD_W0034` stays unshipped; the griffon and the ornithopter move
   into this design and ship with slice 1, so the wire is bumped once.
1. **The vehicle core.** The entity, the kinds table and its lockstep check, boarding and
   leaving, the driver, deck walking, the wire (3.5), the client's vehicle node and parented
   passengers, deeds; the griffon and ornithopter as one-seat air kinds and **a rowboat** (six
   aboard, walking its deck) as the first multi-passenger vehicle. Tests as in section 6, less
   the soak.
2. **Proof.** The load test and the `vehicle` soak and fuzz target.
3. **More kinds.** An airship with a long deck and a cabin; a ground vehicle (a cart, a horse);
   the ground mount (the Brown Steed Whistle) through it.
4. **Building your own.** Section 3.10.
5. **Later.** Fighting aboard and vehicle damage; creature mounts from Beast Master taming; a
   vehicle on a vehicle.

## 8. What is reused

`mount_step` and the flight map (air), the water levels, rivers and currents (water), the roam
map and the slope rule (ground), `Obstacles` and `Prism` (hulls and decks), `place` (summons
and setting down), the landing-spot rule, the mount's combat lockout and refusal order, the
flight reconciler and glide (prediction), the mob and pet position gate (passenger keepalive),
the pose relay's newcomer ordering, the item ledger (slice 4), the walk soak's grounds (the
fuzz target).

## 9. Decisions for the user

Each with my recommendation first.

1. **First kinds**: the griffon, the ornithopter and a rowboat in slice 1, an airship and a
   ground vehicle in slice 3 (recommended); or an airship in slice 1.
2. **Walking on decks**: yes, as asked (settled).
3. **Who may board**: the owner's group (recommended); anyone the owner invites; anyone.
4. **Fighting aboard**: none in v1, either way (recommended); passengers may fight while the
   vehicle is stopped.
5. **Attacking someone aboard**: nobody in v1 (recommended, it follows 4).
6. **A parked vehicle solid to others**: no (recommended); yes, as a deck to walk onto.
7. **Getting a vehicle in v1**: a deed summons it (recommended); bought from a dock or a
   stable as a fixed object.
8. **An empty, driverless vehicle**: back into its deed after 5 minutes (recommended, the
   number is a knob); it stays until its owner logs out.
9. **Speed buffs on a vehicle**: none, the kind's speed is its own (recommended; EverQuest's
   horses did not stack with Spirit of Wolf); buffs on the driver carry over.
10. **Leaving an air vehicle**: only by the landing rule (recommended); jumping off over
    landable ground as a real fall (reopens the steered-fall perch).
11. **The camera aboard**: turns with the vehicle (recommended); stays fixed to the world.
12. **Capacity**: set per kind below what the load test shows, a rowboat 6 and an airship 12
    to start (recommended); bigger once the test says so.
13. **Pets aboard**: not in v1, a pet waits on its guard where you boarded (recommended); pets
    board as passengers.
14. **Who drives**: the owner only, at the helm (recommended); the owner can hand the helm to
    a group member.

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
