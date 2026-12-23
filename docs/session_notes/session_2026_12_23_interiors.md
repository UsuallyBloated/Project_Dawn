# Session 2026-12-22 and 12-23: every building entered, every door opened

The user, on the deployed Coldrun (2026-12-18): "Every building needs an interior and the doors need
to open and close." The plan (`docs/design/interiors_and_doors.md`) had eight decisions; on 12-22 they
were all answered with "Start cranking on this plan", and the build began that evening on
`feat/interiors` in both repos (worktrees `Project_Dawn-interiors` and `server-interiors`).

Wire `PD_W0035`, minimum client 0.11.0, no migration. The server and the zip go together.

## 1. What a player gets

- **75 buildings with 619 rooms, landings and lookouts**, each reached on foot: townhouses, shops, the
  counting house, inn, smithy, chapel, Watch house, fish hall, sawmill, shed, the cottages on stilts,
  nine towers, four gatehouses, the harbour light and the keep to its roof. Stairs of ten kinds, 76
  pieces of furniture, lamps and hearths, windows seen through from both sides.
- **275 doors.** A right-click opens or shuts one; it shuts by itself after ten seconds, never on
  anyone. Humanoids and the undead open doors in their way, animals are held at them.
- **Brom and Thalia are indoors**, behind their counters.
- **The town wall is walked** from the harbour round to the harbour, through every tower.

## 2. How it is built

Everything comes from generators in `tools/blender/` (the design's section 9 lists the kits), so a new
layout of the town, which the user means to have made with the keep's mountain, reuses all of it, and a
piece made by the art agent takes a piece's place by its name. The build refuses to export a building
whose rooms a body cannot walk to, or with two faces in one plane.

The doors are the server's (`world/doors.rs`, `tick/doors.rs`): a shut leaf is one more solid of the
obstacle file, and every question the file answers skips a door that stands open.

## 3. What the checks found

Each of these was found by a check and not by eye, and is mended:

- **Nine buildings that could not be walked**: hearths beside doorways, plots too narrow for a stair,
  tables that sealed off a kitchen (`check_rooms.sh`).
- **Things of the outside seen from inside**: a water wheel half inside the mill, string courses
  through top rooms, crow steps in a loft, dormers running on into rooms, a line of sun down every
  corner (`poke_check.py`, new).
- **The keep hanging in the air** since the valley took its hill away (`check_held_up.gd`, new). It
  stands on the ground here.
- **Four townsfolk's names garbled** in the scene since the sky merge, so that `/con` on Thalia and
  Hadrik was refused in the zip `cfb46e4`. Put right, and held by `check_terrain_lockstep.gd`.
- **A hole in the movement rule itself, live until this build.** The proof that nobody leaves a room
  with its doors shut found a body that jumped on a stair set down in the street, through the wall of
  the house: it had come down between two treads with no room, and the search that puts a buried body
  somewhere free looks for ground to walk away over, wherever that is. Mended at the root: a player's
  floor counts its width (rule A14 in `docs/reference/invariants.md`).
- **The fuzz targets had not built** since the town moved to the coast (the bank soak asks for the
  banker's place from a function only tests had).

A review by five readers and three sceptics then read the whole branch and found eleven things that
held up (one did not). Nine are mended here, each with a test or a probe that fails without the fix:

- **A login on a deck over deep water ended the world, and does on the R720 today.** The login held the
  saved height between the ground under the body and the height a swimmer floats at. On a pier, or on
  the ship at the quay, the first is over the second, and Rust's `clamp` stops the program for that.
  Anyone who logs out there takes the server down at every login, for everyone. In the code since
  2026-12-01 (`09c5efa`). Test `a_character_left_aboard_the_ship_comes_back_aboard`.
- **A login on a stair set the body down in the next room, or in the street.** The search for somewhere
  to put a body asked for level ground to walk away over. A player now goes back where they stood if
  they can walk or jump away from there (`Obstacles::place_player`): of 245,615 places a body can stand
  in the town, 18,265 were moved before, up to 15.8 m, and two are now, by half a metre.
- **A bandit at a wide door met it at a slant, slid past, came back and slid past again.** It opens a
  door its way leads through, however it meets it.
- **A pet a storey below its owner thought it had arrived.** It walks to the stair, or warps up.
- **A door saw a hasted runner no further off than a walking one**, so it could shut on one.
- **A click was swallowed by a door behind a wall**: nothing was targeted, and nothing dropped. Doors
  have a physics layer of their own that only a right-click looks at.
- **Sitting down in a room, or dying there, sank the player's own body through the floor** by the 16 cm
  the floors lie over the ground. The engine's step set it on the ground it could see.
- **The forge and the fish hall emptied themselves in plain sight at 46 m.** The town's build now finds
  what lies open to the air (`tools/blender/open_air.py`) and the game draws that from 220 m. It found
  the crates and benches on the tower heads, too.
- **The doors' probe did not hold what a click asks for.** Its clicks are real ones now.

The other two are older than this branch, are live, and are mended on `feat/player-flight` already: two
players nobody can reach can kill a creature at no risk, and a client that holds back its first message
walks the zone unseen.

## 4. The body's floor, for whoever changes movement next

A body used to stand on what was under its middle point. Now it comes down to the lowest floor it can
reach with room all the way for its whole width (`Terrain::body_floor`; the client's copy is
`scripts/body_floor.gd`). Three earlier versions were thrown away: one that let the body catch the edge
of a top it fell past carried it up to a metre in a tick; one that asked for room only at a top's own
height missed what a push brings it against; and one that stopped looking four metres down answered
differently from above a top and from on it. The walk soak found the last two and now holds the claim
itself: a body has room wherever a tick brings it. A failing walk prints a line that plays it again and
tells every tick (`docs/reference/commands.md`).

It changes how the open world feels too: a run goes level across a gap narrower than the body, between
crates or boulders, and a jump from there works.

## 5. What it costs to draw

`tools/bench_zone.gd` on this machine's second graphics chip (the integrated one, about a tenth of the
card a player would have), the live build against this one, milliseconds a frame:

| Place | Live | With the rooms | Draw calls |
|---|---|---|---|
| Coldrun market | 29 | 41 | 1,542 to 2,446 |
| Coldrun quay | 40 | 44 | 1,245 to 2,002 |
| Coldrun upper street | 37 | 52 | 1,317 to 2,322 |
| where the inn's common room is | 39 | 55 | 1,726 to 2,458 |
| the keep's roof | 39 | 37 | 1,084 to 1,506 |
| the deep wood | 50 | 51 | 1,898 to 1,906 |

So the town now costs what the deep wood always has. The processor's share in the market went from 2.2 to
3.4 ms. The zone loads in 5.7 s against 5.3 (the rooms themselves take a quarter of a second). Not
measured on a player's own card. If it is ever too much, the first thing to cut is how far off the windows
stay clear (`town_pane.gdshader` `painted_from`, 36 m, and with it `ZoneInsides.PIECE_RANGE`).

## 6. Looked over once more, in the engine

Sixty-odd rooms, every street and the walls, photographed from eye level (`tools/shoot_zone.gd`, which
gained `doors=` and `level=1`; `tools/run_hidden.ps1` gained `-Gpu`). Pictures:
`F:/Projects/terrain_sample_renders/interiors_2026_12_23`. Four flaws of finish came out of it, all trim
(the obstacle file is the same bytes):

- **White stripes** where a passage opens into a stairwell: the panelling stopped nine centimetres short,
  as at a doorway with a case. It runs to the corner now, and both sides end in a post.
- **A pale line** along the stairwells: two centimetres of ceiling left between the stairs' hole and the
  wall. Painted as the wall.
- **A bright hairline** at the foot of a flight: the first riser stood 4 mm behind the floor's edge.
- **The stone foot of a plastered wall** stopped 30 to 50 cm short of one side of each corner, on every
  such house in the live town too. It goes round the corner.

## 7. Seen and left alone

- The sawmill and its wheel stand on dry grass, and the slip in 2 m of water, since the valley moved the
  river. For the new layout of the town.
- `feat/player-flight` also edits the movement step and `player.gd`, and moves to `PD_W0036`;
  `feat/portal-pit` also changes the obstacle file. Whichever merges second re-exports it.
- `feat/public-hosting` places `UseDoor` in `intent_class`, and its minimum client goes above 0.11.0, at
  its next merge.
