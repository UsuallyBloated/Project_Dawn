# How other games get a creature to its target (research, 2026-12-24)

Asked by the user on 2026-12-24, after the scoping of "creatures follow the path a player took"
(session note `session_2026_12_23_interiors.md`, section 11): "Since EQ wasnt the most cutting edge
npc intelligence, would you look into other games like WoW. Im not sure if there is any difference,
but i would like if our mobs werent complete dipshits."

Research only. Nothing is built and nothing here is decided. Section 9 has the calls.

How each source was read is marked: **source** means the project's own code, downloaded and read on
2026-12-24; **wiki** means the page's own text, read the same day; **summary** means only a search
engine's summary of the page was read (the page refused the fetch), so its wording is unconfirmed.

---

## 1. The short answer

There is a difference, and it is the one that matters here.

- **EverQuest in 1999** ran a creature straight at its target and leaned on hand-placed path points
  for its patrols. Where that failed it cheated: the creature went through the wall, or pulled the
  player to itself (summon).
- **World of Warcraft** found real routes from the start, and its rule for a target that cannot be
  reached (the creature "evades": takes no damage, heals, goes home) is the rule we already have.
- **Today both families do the same thing.** The servers that reproduce WoW (TrinityCore,
  AzerothCore) and the one that reproduces EverQuest (EQEmu) all use one open-source library,
  Recast and Detour. It turns the world's own geometry into a map of where a body can walk, by
  itself, and each creature asks that map for a route. The same library is inside Unity, Unreal and
  Godot. Blizzard's own server code is not public; what is known of it comes from how the game
  behaves and from these reconstructions.

So the industry answer to "the mob cannot find its way" is not a trail and not hand-made route
points. It is **a map of the walkable world made automatically from the world, and a route search
over it.** Section 6 says what that means for the two ways scoped earlier.

---

## 2. What each game does

### World of Warcraft (TrinityCore, branch 3.3.5; AzerothCore master) [source]

- **The map.** `src/tools/mmaps_generator/MapBuilder.cpp` runs Recast over the client's own terrain
  and models: cells of 0.2666 yards, a walkable slope of 55 degrees by default, a body two cells
  wide and six tall, a climb of six cells. Ground is marked as ground, steep ground, water, or
  magma (`MapDefines.h`). Links that the geometry cannot show (a jump, a lift) are read from a
  hand-kept file of "off-mesh connections".
- **The search.** `PathGenerator.cpp` asks Detour for the nearest polygon to each end, a corridor of
  polygons between them, and a straightened line of points through it. The answer has a kind
  (`PathGenerator.h`): a normal path; an **incomplete** path that gets as near as it can; **no
  path**; or "not using a path" for a flier or swimmer, which goes straight.
- **Who may walk where.** The search filter is built from the creature: ground if it walks, water if
  it may enter water. Steep ground is allowed only while it is in combat or evading.
- **The chase.** `ChaseMovementGenerator.cpp` plans again whenever the target has moved. A target in
  water that the creature may not enter is unreachable at once. With no path the creature stops and
  is marked "cannot reach target". An incomplete path is followed, so it comes as near as it can.
  The creature is then moved along the path's points as a curve; the emulator does not test each
  step against the world.
- **A target it cannot reach.** `Creature.cpp`: while marked, the creature regenerates health as if
  out of combat, and after `CREATURE_NOPATH_EVADE_TIME` (5 seconds, `CreatureData.h`) it enters
  evade mode and goes home. Raids are excepted.
- **Leash.** `Creature::CanCreatureAttack`: no distance rule in a dungeon; in the open the target
  must stay within a distance of the creature's home position, and that test is skipped while the
  creature was recently damaged. The config file documents `ThreatRadius = 60` as the "distance for
  creatures to evade after being pulled away from the combat starting point".
- **Friends.** `Creature::CallAssistance`: a creature that is attacked calls creatures within 10
  yards after 1.5 seconds (`CreatureFamilyAssistanceRadius`, `...Delay`).
  `Creature::DoFleeToGetAssistance`: a fleeing creature runs to the nearest friend within 30 yards
  and brings it back; with nobody near it flees for 7 seconds.
- **Not standing inside each other.** AzerothCore's `CreatureAI::MoveCircleChecks`: a creature in
  melee reach that is not the one its target is fighting moves round the target to a free side. A
  second check steps a creature back by half its reach.
- **The way home and followers** use the same route search (`HomeMovementGenerator.cpp` moves to the
  home position with path-finding on; `FollowMovementGenerator.cpp` plans as the chase does). One
  exception, in the code's own words: "pets are allowed to 'cheat' on pathfinding when following
  their master", and go straight when there is no path.
- **Doors.** Nothing in the path code reads a door (searched). Recast itself has the tool for it: its
  demo marks door polygons and gives each walker an "ability to move through doors" flag
  (`RecastDemo/Include/Sample.h`).

### World of Warcraft, as players see it (warcraft.wiki.gg) [wiki]

- Evade "is triggered when an attacking mob is unable to reach its target (due to terrain
  limitations for example), or when the mob is leashing ... Its purpose is to discourage
  exploitation of terrain versus an enemy." An evading mob "becomes immune to any and all attacks
  and spells from every player, and will regenerate health".
- Spots a mob cannot path to are "accessed by jumping onto objects or different elevations that
  cannot be reached by walking". The mobs "give chase as far as they are able, then stand and stare
  at you for a while, probably wondering why it is nobody ever taught them to jump". Mobs do not
  jump.
- **Snapping:** "When unable to reach a character, certain mobs will snap to the player, instantly
  teleporting to the player and re-engaging combat".
- In Classic, "hitting a mob resets its leash range".

### EverQuest (EQEmu master; Project 1999 wiki)

- **EQEmu today** [source]: `zone/pathfinder_nav_mesh.cpp` includes Detour and searches a mesh per
  zone. Kinds of ground carry costs (water three times ground, lava five, a "prefer" area a tenth),
  and off-mesh links carry teleports and jumps. The answer says whether the path is partial and
  whether the creature is stuck.
- **When it is stuck** [source]: `MobMovementManager::HandleStuckBehavior` has four settings per
  creature: run straight at the target (the default), warp to the target, do nothing, or evade.
- **Fliers and swimmers** [source] go straight when they can see the target; ground creatures route.
- **The original game's answer to a player it cannot reach was Summon** [summary, the P99 wiki's
  Summon page]: the creature takes the player at the top of its hate list and moves them to its own
  position. Which creatures have it was not confirmed here.
- Corrected on 2026-12-24 in our own records: nothing found says an EverQuest creature retraces the
  player's steps.

### Lineage II (L2J, `L2Character.java`) [source]

- The world is a grid of cells with heights ("geodata"). A move is first tested straight; when the
  straight line is cut short, a path is searched.
- **No path found, and the creature is attacking:** if the height difference is small it goes after
  the target anyway, "disregarding geodata", which is to say through whatever is in the way. The
  code's own comment: "geonodes aren't perfect".
- A door between two points of a path stops the creature where it stands.

### Ragnarok Online (rAthena, `path.cpp`, `mob.cpp`) [source]

- A flat grid of cells and an A-star search of at most 32 cells. No floors above floors.
- A target that cannot be reached is dropped (`mob_unlocktarget`). A creature may follow through a
  map's warp point ("warp chase").

### The trail ("breadcrumbs") [summary]

The technique scoped here as way A exists in games: a chaser follows marks the player leaves,
newest first. Everything found describes it for simple chasers and for party members who follow a
leader (a Unity forum thread, a Godot forum thread, a Unity asset). No online game was found that
uses it as how its creatures find their way.

---

## 3. The pattern

Every one of them has the same four parts:

1. **A map** of where a body may be (polygons from the world's geometry, or a grid of cells).
2. **A search** over it, whose answer is a way, the nearest point it can get to, or nothing.
3. **A follower** that walks the answer and plans again when the target moves.
4. **A rule for "cannot get there"**, because without one every perch is a free kill.

The fourth is where the games differ. Four answers exist:

| Answer | Who | What the player sees |
|---|---|---|
| **Evade**: take no damage, heal, go home | WoW; EQEmu as a setting; **ours** | "Evades". Nothing is gained from the perch. |
| **Bring the two together**: summon the player, or snap the creature to them | EverQuest (summon); WoW for some dungeon creatures (snapping); EQEmu as a setting | The perch does not exist. |
| **Go through the wall** | old EverQuest; L2J; EQEmu's default | The creature clips through scenery. |
| **Drop the target** | Ragnarok | The creature loses interest. |

We chose evade in November (rule C5) and nothing here argues against it. The second answer is the
only other honest one, and it is a design call for named creatures and dungeons, later.

---

## 4. Where our creatures stand today

Ours as read in `F:\Projects\server` at `e8512e1` (`world/entity.rs`, `world/tick/enemy_ai.rs`).

| | WoW (as rebuilt by TrinityCore and AzerothCore) | Ours |
|---|---|---|
| Finding the way | A route from the map | A straight run at where the target stands; turned aside along a wall; one doorway looked for when held |
| A target it cannot get to | Stops, heals, evades after 5 s | Held: one second of blows, then takes no damage; gives up after 8 s, goes home, heals |
| Upper floors, stairs, bridges | Part of the map | Climbs a stair only when it lies on its straight run |
| Doors | Not in the path code read; Recast has door flags | Opens a door only where its own walk leads through it; one door, not two in a row |
| Water | Swims if its kind may enter water, else the target is unreachable | Land creatures stop at swimming depth and evade (the user's decision, 2026-12-01) |
| Several on one target | Circle to free sides | All run to the same spot; bodies overlap |
| Friends | Call for help at 10 yards; flee to fetch help at 30 | Wolf packs only (`join_pack_fight`); a camp's creatures do not help each other |
| Running away | Yes | None (the comment at `tick_ai`) |
| Leash | From where the fight began; being hit keeps it going | By distance to the target (35 m at least): it follows a kiter anywhere |
| Jumping | Never | Never (steps up 0.5 m, steps down a ledge) |
| Spells and ranged attacks | Yes | None: all nine kinds are melee |
| The way home | A route | Straight; warps home if stuck 8 s |
| Pets | A route; straight to their master when there is none | Straight; warp to the owner if stuck 8 s |
| Each step tested against the world | No (moved along a curve) | **Yes**: every step is the creature's own, by the rule a player's step obeys |

The last row is ours to keep. It is why a map can be wrong here without anything being gained from
it (section 7).

We also already have one small map of this kind: the roam map, the floors reachable from the town,
which the server works out at boot so wildlife never wanders somewhere it could not leave.

---

## 5. What the library is, and what exists in Rust

**Recast and Detour** [source: the project's README and demo]. Recast "can generate a navmesh from
any level geometry you throw at it": it fills the level with small boxes, removes the ones a body
of a given width, height, climb and slope could not stand in, and joins what is left into polygons.
Floors above floors come out of that by themselves. Detour searches the result. It "powers AI
navigation features in Unity, Unreal, Godot, O3DE". Large worlds are built in tiles.

It is C++. Our server is Rust and forbids unsafe code in its own crates. What crates.io lists
(read 2026-12-24; none evaluated, none tried):

| Crate | Newest | What it says it is |
|---|---|---|
| `rerecast` | 1.0.0, 2026-11-15 | "Rust port of recastnavigation": the map generator, in Rust, usable without a game engine |
| `landmass` | 0.9.4, 2026-12-12 | Path finding, path straightening, steering and avoidance over such a map; a core crate apart from its Bevy plugin |
| `polyanya` | 0.18.0, 2026-10-27 | Route search over a mesh, with layers for floors and bridges, one-way layers, and layers that can be switched on and off |
| `recastnavigation-sys` | 1.0.3, 2024-01-11 | Raw bindings to the C++ library (needs a C++ build on every machine that builds the server) |

None states a minimum Rust version on crates.io; ours is pinned to 1.95.0, so that is the first
thing a trial checks.

---

## 6. What this means for the two ways scoped earlier

- **A, the target's trail.** A real technique, and a cheap one, but nobody uses it as the answer.
  It finds only somebody who walked there lately, and it does nothing for the way home, for pets,
  for wildlife, or for a creature that should go round a river by its bridge.
- **B, as I described it (route points written by our building generators)** is the 1999 way: it is
  what EverQuest had, and what EQEmu calls deprecated. It has to be kept up by hand in spirit even
  when a tool writes it, and it knows nothing outside buildings.
- **C, a route map made from the world itself** is what WoW's and EverQuest's servers do now. We
  hold everything it needs already: the ground, every solid, every top a body may stand on, every
  door, the water. It would be made again with each obstacle export, so the new Coldrun, the pit
  and any dungeon get it with no extra work.

With the bar set at "not dipshits", C is the one to build. A is not needed once C exists: a place a
player walked to is on the map, and a place only a jump reaches is a perch, which is meant to be
one.

---

## 7. What C would take

**The pieces.**

1. **The map-maker.** From the server's own terrain, solids, standable tops, doors and water: where
   a creature's body can be, joined by links, with upper floors and stairs in it, door links marked
   with their door, and swimming depth marked as water. Made by a tool beside the obstacle export
   and checked by a hash, as the terrain and obstacle files are. Server only: the client never needs
   it, so no zip and no minimum client change.
2. **The search.** A-star over the map, straightened into a few points. Three answers: a way, the
   nearest point it can reach, or none. A door link is usable only by a creature that opens doors.
3. **The follower**, in the chase, the walk home and a pet's follow: walk the points with the
   creature's own step; plan again when the target has moved, a door has moved, or it is held.
4. **Rule C5 on a route.** Unchanged in what it promises. A creature the map says cannot arrive goes
   to the nearest point and is held there (one second of blows, then no damage, then home). The
   soaks that play the cheat, the search of the zone's own ground for farms, and the measured chases
   in Coldrun all run again on routes.
5. **What retires:** the one-doorway search and the wall-following, which the map replaces.

**Two ways to make the map**, to be settled by a short trial on Coldrun, not by argument:

- *With `rerecast`:* hand it our ground and solids as triangles and take its polygons. Least work.
  Its idea of where a body fits is made of boxes about a hand wide, so it will differ from our step
  rule by a few centimetres in places.
- *With our own step rule:* flood the world with the rule a body really moves by, so the map and
  the rule cannot disagree. More work, exact.

**Exploit lens.**

- The map says where to aim, never where a creature may step. A map that is wrong in the generous
  direction (a way that is not there) leaves the creature held, and a held creature evades. A map
  that is wrong the other way (no way where there is one) makes a creature evade that could have
  arrived: an "evade bug", annoying, and nothing gained from it.
- Nothing a client sends reaches the map or the search.
- The search is the costly part. A player stepping back and forth across a doorway must not be able
  to make a hundred creatures plan again every tick: a budget per creature, routes kept while they
  still hold, and the world health line read before and after.
- Places that were safe only because creatures were stupid stop being safe. That is the point, and
  it will change how some camps play.

**Size.** A few weeks: the estimate for B was two weeks or more, most of it proving again that
nothing can be farmed, and C adds the map-maker. A two-day trial (make Coldrun's map both ways, hold
it against the proofs that already walk every room) would firm that up before anything is promised.

---

## 8. Behaviours beyond finding the way

Each is separate from the map, and each is a call.

| Behaviour | Who has it | Size here | Note |
|---|---|---|---|
| **Spread round the target** | WoW | Small | Three creatures stop standing inside each other. Server only. |
| **Camp-mates join a fight** | WoW (10 yards), EverQuest | Small | Camps get harder to pull one at a time. A difficulty change. |
| **Run for help when nearly dead** | WoW; EverQuest creatures flee | Small to medium | Wants the map to run somewhere sensible. |
| **Leash from where the fight began** | WoW | Small | Ours follows a kiter anywhere, as EverQuest's did. Changing it ends long kites and trains. |
| **Swim after the player** | WoW | Medium | Ours stop at the shore by the decision of 2026-12-01. |
| **Snap to, or summon, a player it cannot reach** | WoW dungeons; EverQuest | Small | The other honest answer to a perch. For named creatures and dungeons, if wanted. |
| **Casters, archers, healers** | Both | Its own design | On the Monsters and Memories list already. |

---

## 9. Calls for the user

1. Build the route map (C) in place of the trail (A)? Recommended: yes, starting with the two-day
   trial and a design note with its decisions.
2. Any of the small behaviours of section 8 meanwhile? Recommended first: spreading round the
   target, since it changes how fights look and nothing about how hard they are.
3. Camp-mates joining a fight, and running for help: wanted? Both make camps harder, as they are in
   EverQuest and WoW.
4. Leave as they are unless you say otherwise: the leash (follows a kiter anywhere), the shore (land
   creatures do not swim), and evade as the only answer to a perch.

The five calls of the trail's scoping (session note, section 11) fall away if the answer to 1 is
yes, except one that carries over: on a route to somebody it cannot yet hit, a creature evades
after its one second. Recommended: yes, for the reason given there.

---

## 10. Sources

Read as source on 2026-12-24:

- TrinityCore, branch 3.3.5: <https://github.com/TrinityCore/TrinityCore/tree/3.3.5>
  (`src/server/game/Movement/PathGenerator.cpp` and `.h`,
  `Movement/MovementGenerators/ChaseMovementGenerator.cpp`, `HomeMovementGenerator.cpp`,
  `FollowMovementGenerator.cpp`, `Entities/Creature/Creature.cpp`, `CreatureData.h`,
  `Entities/Unit/Unit.cpp`, `src/tools/mmaps_generator/MapBuilder.cpp` and `.h`,
  `src/common/Collision/Maps/MapDefines.h`, `src/server/worldserver/worldserver.conf.dist`)
- AzerothCore, master: <https://github.com/azerothcore/azerothcore-wotlk>
  (`src/server/game/AI/CreatureAI.cpp`)
- EQEmu, master: <https://github.com/EQEmu/Server> (`zone/pathfinder_nav_mesh.cpp`,
  `zone/mob_movement_manager.cpp`)
- L2J: <https://bitbucket.org/l2jserver/l2j-server-game>
  (`src/main/java/com/l2jserver/gameserver/model/actor/L2Character.java`)
- rAthena, master: <https://github.com/rathena/rathena> (`src/map/path.cpp`, `path.hpp`, `mob.cpp`)
- Recast Navigation: <https://github.com/recastnavigation/recastnavigation> (`README.md`,
  `RecastDemo/Include/Sample.h`)
- crates.io entries and READMEs: <https://crates.io/crates/rerecast>,
  <https://crates.io/crates/landmass>, <https://crates.io/crates/polyanya>,
  <https://crates.io/crates/recastnavigation-sys>

Read as the page's own text:

- <https://warcraft.wiki.gg/wiki/Evade>, <https://warcraft.wiki.gg/wiki/Leash>

Read only as a search summary (the page refused the fetch):

- <https://wiki.project1999.com/Summon>
- The breadcrumb technique: <https://discussions.unity.com/t/problems-with-breadcrumb-ai-system/648850>,
  <https://forum.godotengine.org/t/rpg-breadcrumb-style-party-following/141551>,
  <https://assetstore.unity.com/packages/slug/18364>

From the earlier scoping the same day: <https://docs.eqemu.io/server/maps/editing-maps/>,
<https://github.com/EQEmu/maps>.

---

## 11. Three rules of ours beside the other games (2026-12-30)

Asked by the user on the three calls left open by chasing by route: "How are other games handling
these three things?" The code was downloaded and read that day (TrinityCore 3.3.5, AzerothCore and
EQEmu, all fan rebuilds: neither Blizzard's nor Daybreak's own code is public). The user's
answer the same evening: "keep the first two and fix the wolves" (server only; section 6 of
`mob_navigation.md`).

| | A creature with **no way** to its target | A creature with **a long way round** | A helper that joins a fight |
|---|---|---|---|
| **WoW** (TrinityCore) [source] | Every blow from anybody does nothing (`Creature::IsEvadingAttacks`, `Unit::DealDamageMods`); it heals a third of its health every 2 s; after 5 s it goes home. Raids excepted | Nothing special: open to everybody, no healing | On its threat list at **0** (`AssistDelayEvent`, `Unit::EngageWithTarget`) |
| **EverQuest** (EQEmu) [source] | No immunity and no healing found. Runs straight at the target by default (`HandleStuckBehavior`); some creatures summon the player once hurt to 97% (`Mob::HateSummon`) | Nothing special | **25** hate (`NPC::AIYellForHelp`), and everybody on the hate list when it dies has their standing moved (`HateList::DoFactionHits`), however little they are hated |
| **Pax Dei** (its own patch notes) [page] | "will disengage and walk home, with a longer cooldown" | Not said | "Assist aggro", weaker than direct aggro, until the player hurts it or it notices them |
| **Guild Wars 2** [summary] | Some foes turn invulnerable and reset | Not said | Not looked for |
| **Old School RuneScape** (its wiki) [page] | Nothing: shooting from a safe spot is an accepted way to fight; most creatures do not go round obstacles, a few do and cannot be safe-spotted | Goes for those few | Not looked for |
| **Ours** | One second of blows, then nothing from anybody; goes home after 8 s and is whole again | The same second, then nothing from anybody until it has come and swung; whole again after 8 s of walking round | Gnolls and bandits 0; wolves 1 until 2026-12-30, 0 since |

**What it says.**

- Immunity for everybody, not only for whoever it cannot reach, is WoW's rule and an ordinary one.
  What is ours alone, as far as was found, is using it, and the healing, while a way still exists.
- **What WoW pays for leaving that open is known.** Players make a creature take a long way to a
  ledge, jump down before it arrives, and shoot it all the while. Threads on Blizzard's forum report
  it from 2019 to 2025, for solo kills of dungeon bosses, gold farming and paid levelling (threads
  97455, 591555, 960546 and 2141156). A thread of May 2021 speaks of a fix in one dungeon and shows a
  way round it; no Blizzard statement of its own was found.
- **A wolf's token is EverQuest's way in small, a gnoll's nothing is WoW's.** In ours the token does
  what the 25 does in EverQuest: whoever a pack merely came for answers in standing when that wolf
  dies, and counts as hunted, so may not board a vehicle. (Corrected the same evening: a wolf's
  death moves standing with Wildlife alone, which nothing in the game reads, so the vehicle was the
  part a player could notice.)

Not confirmed: Guild Wars 2's page refused the fetch (a search engine's summary was read). Final
Fantasy XIV is left out of the table: players there describe a creature led too far turning
invulnerable, going home and healing whole, which is a leash and not this.

Pages: <https://warcraft.wiki.gg/wiki/Evade>, <https://oldschool.runescape.wiki/w/Safespot>,
<https://playpaxdei.com/news/game-updates/npc-aggro-fixes-and-changes>,
<https://wiki.guildwars2.com/wiki/Invulnerable> (summary only),
<https://eu.forums.blizzard.com/en/wow/t/exploit-or-not/97455>,
<https://us.forums.blizzard.com/en/wow/t/pathing-exploits-discovered-in-dungeons/591555>,
<https://us.forums.blizzard.com/en/wow/t/devs-your-slave-pens-fix-wasnt-enough-please-add-fix-v2/960546>,
<https://us.forums.blizzard.com/en/wow/t/pathing-exploits/2141156>,
<https://forum.square-enix.com/ffxiv/threads/523479-Anti-kiting-behavior>.
