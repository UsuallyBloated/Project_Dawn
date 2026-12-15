# Player Flight

*Built 2026-12-12 on `feat/player-flight` in both repos (user, 2026-12-12: "a flying system for
the game. Something that allows a character to hop in a small airplane or a creature and zip
around under their own control", then "Take your time and build it. dont worry too much. its
for fun."). Nothing merged, exported or deployed. Playtest sheet:
`docs/playtest_notes/player_flight_checklist.md`. Rule A12 in `docs/reference/invariants.md`.
**Superseded in shape by `docs/design/vehicles.md` (2026-12-13):** the two mounts become that
design's first vehicles, and this branch's wire bump should ship once, with its slice 1.
**Replaced 2026-12-15 by vehicles slice 1a, before it ever shipped:** the mount code this file
describes is gone (`tick/mounts.rs`, `Flight::mount`, `Dismount`, `PlayerMount`,
`MountModel`, `probe_player_mount.gd`, `player_flight_checklist.md`); the griffon and the
ornithopter are one-seat vehicles, and the flight map and the review's rules below live on in
`world/vehicles.rs` and `tick/vehicles.rs`. Kept as the record of the first build; what
exists now is `vehicles.md`, "As built: slice 1a".*

## What it is

A flying mount is an item. Right-click it and, if the server agrees, you climb onto it and fly
under your own control: WASD where the camera faces, Space up, Shift down, as a GM flies. Two
to start:

| Mount | Item | Sold by | Speed |
|---|---|---|---|
| Clockwork Ornithopter (a gnomish flying machine) | Clockwork Ornithopter Key, 1500 c | Hadrik | 20 m/s |
| Griffon | Griffon Feather, 1200 c | Elara | 16 m/s |

For scale: a run is 5 m/s and a GM flies at 25 by default. The item is not used up; it stays
in the bags while you ride.

## How it works

It is GM flight (`docs/design/handoff_gm_flight.md`) with rules round it. The server's
`Flight` gained an optional `Mount`; a GM's flight has none. Everything a flier already was is
kept: mobs do not see one, a flier cannot swing, cast or use a skill, a takeoff wipes the
flier from every mob's hate and stands their pet down, a port, a summon or a death ends it.

**Getting on** is a `UseConsumable` of the mount item (no new intent). The consumable step
sees an item with a `mount_kind` and hands it to the mount step (`tick/mounts.rs`), which
refuses:
- in a fight: a blow dealt or taken, or a hostile spell cast (on a mob or a player), in the
  last 10 s (`MOUNT_COMBAT_LOCKOUT`), or any mob that has the player as its target or on its
  threat map;
- while falling, swimming, rooted, stunned or mezzed, or dead;
- within 2 s of the last getting on or off (`MOUNT_CHANGE_COOLDOWN`), so forged toggles
  cannot flood the players in view;
- where no foot reaches (see the flight map).

**Flying** (`movement::mount_step`, one tick): at the mount's speed, no boost; held to the
flight map's flyable cells an axis at a time (it slides along the edge); ground that rises
more than a tick's reach under the step is a wall (a cliff is climbed by climbing); every
solid stops the rider as it stops a body in the air, so a rider flies over a house and never
through it, and settles on a roof; up and down it stays on or above its floor (the ground, a
top under its feet, or a lake's surface: a mount skims water) and at most `MOUNT_MAX_HEIGHT`
(120 m) over it, and under anything hanging over it. Ground or a top that would lift its
head into an underside (a deck, a lintel, an arch) is no step: it holds its place. Flown off a
high plateau, the ceiling over the new floor comes down at most a tick's reach a tick, so
leaving a plateau is a descent, never a drop of tens of metres at once.

**Getting off** is `Dismount` (appended to `ClientWorldMsg`), `/dismount`, the mount item used
again, or holding Shift down onto the ground. The server lets a rider down only within
`MOUNT_LAND_HEIGHT` (3 m) of its floor and over a landing spot
(`movement::landing_spot`): ground a foot reaches, dry, bare (no top of a solid over the spot:
a crag, a roof or a tor's tier may be one no foot reaches, and the proof that nobody climbs out
of the zone covers only tops reached from the ground), with room for a body. The rider is set
on the ground there, the last metres for nothing: no drop a body could steer onto a top.

**Telling** (`PlayerMount { id, kind, speed }`, appended to `ServerWorldMsg`): when a rider's
mount changes the server tells the rider (whose body then flies itself at that speed) and the
players who can see them; a newcomer is told after the `EntitySpawn`, as the pose relay does.
A relay compares the mount held with the mount last told, so however a flight ended (a port,
a death, a GM's `/fly`), the change is told.

**The item has to stay held.** Every tick the relay checks the rider still holds the mount's
item anywhere (bags, cursor, worn). Sold, traded, dropped or banked in the air, the mount is
gone and the rider is set down at their last landing spot (`Mount::landing`), and pays what a
fall from their height over the floor under them costs (nothing over water deep enough to catch
a fall). Not a fall from where they are: a falling body steers, and could come down on a perch
no foot reaches or on the mountains past the zone's edge.

**Saving**: a rider is saved at their last landing spot (`Mount::landing`, as above), so a logout over the ridge's crest or the mountains never puts anyone on a
perch. Flight is never persisted; every login starts on foot.

**PvP**: `combat::can_attack` refuses any attack to or from a flier, GM or rider. A rider's
pet stays on the ground and is fair game (`combat::can_attack_pet_of` leaves the owner's flight
out); a rider's own pet attacks nobody's.

## The flight map (`world/flight_map.rs`)

Built once from the server's own ground, the first time a rider asks (`Terrain::flight_map`).

- **Landable**: the floor triangles a body walks or swims to from the town, without crossing a
  face (the roam map's flood, with water counted as a road).
- **Flyable**: 10 m cells within `FLY_MARGIN_CELLS` (12, so 120 m) of a landable cell, plus
  every hole the zone encloses, and never the plate's outer ring of cells.

The margin is 120 m because the Greywood ridge's crest is about 200 m of ground no foot
reaches, and it runs from mountain to mountain, so it is not an enclosed hole: at 40 m and
80 m a rider could cross the ridge only through the pass. At 120 m it is crossed anywhere,
and a rider can fly up to 120 m past the mountains' foot (where they cannot land). The test
`no_rider_reaches_the_rim_of_the_compiled_zone` holds that nothing flyable reaches the plate's
rim, and every camp is flown to and landed on. `print_the_flight_map` (ignored) draws it.

## The client

`player.gd` flies a rider with the GM flight machinery (the glide, the reconciler) on the
server's word only: `Net.world_player_mount` for this character starts it at the mount's
speed, "" ends it. `_mount_move` predicts the server's `mount_step` (the cliff rule, the
solids, the floor and the ceiling) but not the flight map, which only the server holds: at
the zone's edge the server holds the rider and the reconciler brings the body back. A rider
asks to land (`request_dismount`, at most every 0.5 s) and keeps flying until the server
answers. `scripts/mount_model.gd` draws the mounts in code from Godot's primitive meshes,
with no collider; a mounted body is drawn seated. `MountManager.summon` sends a flying mount's
use to the server; a ground mount (the Brown Steed Whistle) still refuses.

## Exploit ledger

| # | Attempt | Answer |
|---|---|---|
| 1 | Fly out of a fight | Refused for 10 s after any blow or hostile spell, and while any mob hunts the player. |
| 2 | Fly out of the zone | The flight map's rim is never flyable; held by a test on the real ground. |
| 3 | Land on a perch no foot reaches, to hit mobs that cannot answer | Landing only on bare ground a foot reaches, set on it with no drop to steer; and a mob that cannot reach evades (C5). |
| 4 | Fight from the air | Mobs do not see a flier; a flier cannot swing, cast or use a skill; no PvP to or from the air. |
| 5 | Fly through walls into a closed place | Every solid stops a rider. |
| 6 | Forge a mount without the item, or a faster one | The server reads the item from the player's own slot and the speed from its own table. |
| 7 | Sell or trade the mount in the air and keep flying, or drop it over the mountains or a crag to come down there | The tick the item is gone the rider is set down at their last landing spot and pays for the height. |
| 8 | Log out in the air, onto a perch | Saved at the last landable ground flown over. |
| 9 | Flood the players in view with mount toggles | 2 s between changes. |
| 10 | Use flight to skip fall damage | Getting off is let only within 3 m of the floor; the item lost in the air costs the height. |
| 11 | Put the head into a deck or an arch and climb through it | Ground or a top that would lift the head into an underside is no step. |
| 12 | Strike a player with a spell and fly off before the answer | A hostile spell starts the lockout as a blow does. |

## Calls made in the build (the user's to overrule)

- Speeds 20 and 16 m/s; prices 1500 and 1200 copper; sold by Hadrik and Elara; anyone may buy
  and ride (no race, class or level gate).
- The ceiling 120 m over the floor; the landing height 3 m; the combat lockout 10 s; the
  change cooldown 2 s; the margin 120 m.
- A rider gets no XP share while in the air (GM flight's rule, kept), and fights nothing.
- No fuel, upkeep or cooldown on the mount itself.
- The mount item can be traded and sold (it is not NO DROP).
- A mount skims water rather than diving into it.

## Flagged, not built

- The client does not know the flight map: at the zone's edge the server holds the rider and
  the body is pulled back by the reconciler (a short rubber band).
- Passengers; a mount that others can board.
- Fighting from the air, or mobs that fly.
- Real models: both are placeholder shapes built in code; a rider is the seated capsule.
- The mount on the character sheet or a mount window; a keybind for the mount.
- The ground mount (Brown Steed Whistle) is still refused online.
- No fuzz target drives `mount_step` (the walk soak never mounts).
- `feat/public-hosting`'s `intent_class` must place `Dismount` when the branches meet.
- Ground rising under a rider lifts it on top of its own step, so up a 45 degree slope a
  rider covers up to 1.4 times its speed (not a way out of anything; the cap is the mount's
  speed in each axis). Not worth a stall against every rise.
- No letting down under a bridge or any other top over open ground (the conservative side of
  the bare-ground rule).

The review pass of 2026-12-12 (session note) found and fixed the lockout's spell gap, the
dismount and saving onto unreached tops, the lost mount over the mountains, the head in an
underside, the flight map built inside a tick (now at boot, the `flight map` boot line), a
takeoff from under water, the drop off a plateau and a rider's pet immune in PvP.

## Shipping

Both sides move together: wire `PD_W0034` (`Dismount`, `PlayerMount`), the DLL rebuilt, the
minimum client raised (rule L4), the zip and the redeploy in the same hour. No migration and
no SQL. The other open branches (`feat/swimming-air`'s Enduring Breath, the Gnome's clips) do
not touch the wire, so they meet this one without renumbering anything.
