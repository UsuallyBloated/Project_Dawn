# Weather

**Status: designed 2026-12-14, nothing built; ten decisions wait on the user (section 7).**
The user, 2026-12-12: "We will save weather for claude"; 2026-12-14: "If you're capable of
planning go ahead." The starting zone is the sample zone and gets one of every mechanic the game
will have, weather among them.

## 1. What other games did (researched 2026-12-14, sources named)

**EverQuest, read in EQEmu's source** (`zone/zone.cpp`, `common/ruletypes.h`,
`common/eq_packet_structs.h`, `zone/client_packet.cpp` on the EQEmu GitHub):
- **Per zone.** Each zone holds one weather (none, rain or snow) and an intensity from 1 to 10.
- **Zone data.** Each zone has four slots of rain chance, rain duration, snow chance and snow
  duration. A zone with every chance at 0 has no weather.
- **Changes.** A timer picks a random slot and rolls 0 to 100. Rain is tried when its chance is
  at least the snow chance, otherwise snow. A spell lasts the slot's duration counted in EQ hours
  ("1 EQ hour which is 3 earth minutes"). A break of the same kind of length follows. With
  nothing set, the next check waits 600 s.
- **Wire.** An 8-byte `OP_Weather` goes to the whole zone on a change, and to each client as it
  enters.
- **Chat line.** "It begins to rain." This is remembered by players; their pages refused the
  fetch, so it is unverified.
- **Gameplay effect:** none found in the code.

**World of Warcraft** (warcraft.wiki.gg "Weather"; the 1.12 message docs at gtker.com;
TrinityCore's `Weather.cpp`, `game_weather` table and `worldserver.conf.dist`):
- **Types.** Rain, snow and sandstorms, added in patch 1.10. The wiki says they "had no gameplay
  effect" until battle pets, years later. Weather is randomized so it cannot be predicted.
- **Wire.** `SMSG_WEATHER` carries a type (fine, rain, snow, storm), a grade from 0 to 1, a
  sound, and smooth or instant.
- **Data.** TrinityCore keeps one row per zone, with rain, snow and sandstorm chances for each of
  the four seasons. The season comes from the real date.
- **Changes.** Every 10 minutes the weather drifts: 30% no change, 30% better, 30% worse, 10% a
  jump. The grade maps to fine, light, medium or heavy.

**Star Wars Galaxies**, read in the SWGEmu emulator (`weather_manager.lua`,
`WeatherManagerImplementation.cpp` on GitHub; not confirmed for the live game):
- **Levels.** Weather runs 0 to 4 per planet, with a stability value and about an hour per spell.
- **Damaging storms.** At level 4 they blind for 60 s and damage health, action and mind. Being
  indoors or at a camp exempts you, and clothing reduces the damage.
- **Lines.** "The weather around you quickly becomes damaging, seek shelter immediately." and
  "The storm has subsided."

**Monsters and Memories** (its public Trello roadmap):
- Weather, seasonal changes and fog all have "initial implementation done". No mechanics are
  published.
- It defines indoor and outdoor areas for "spells, weather, etc."

**Final Fantasy XI** (bg-wiki "Weather"):
- **Spells.** Elemental weather at single or double strength gives a matching spell about a
  one-in-three chance of a 10% or 25% boost. An opposed spell is weakened the same way.
- **Spawns.** Elementals spawn in matching weather, and some named monsters only in certain
  weather.
- **Forecasts.** NPCs forecast two days ahead.

**Throne and Liberty** (mein-mmo.de):
- Rain chains lightning between targets and floods some routes.
- Wind lengthens or shortens arrow range and changes gliding.

**The lesson:** the classic games kept weather cosmetic for years. The ones where it matters
(FFXI, SWG's storms, T&L) made it matter through server-side rules: spell power, spawns,
shelter, wind. They never relied on hiding things behind rain.

## 2. What we have to build on

- **A server clock.** `world/clock.rs` gives a day of `DAY_LENGTH_SECS` (1200 s: a game day is
  20 real minutes), worked out from the wall clock and sent as `TimeOfDay` on entering the world
  and once a minute. `TimeOfDay` on the client follows it and drives the sky, the sun and the
  fog (`_environment.fog_light_color`, `night_factor()`). Weather follows the same pattern.
- **No date and no season anywhere.** The server knows the hour and nothing else.
  `docs/concepts/world/world_calendar.md` describes a 360-day year of 12 months with seasons,
  but its time scale ("one real-world minute equals one in-game hour") is stale against the
  code, where a game hour is 50 real seconds. At the code's pace, a 360-day year passes in 5
  real days.
- **One zone, 4 km, with distinct country:** the town basin and meadows, the Greywood, the
  barrow hills, the high ground and the mountains, the Coldrun's gorge.
- **Shelter the server can judge.** The obstacle file already answers "is there a solid over
  this head" (the ceiling rule of standing on scenery). The town's walk-in buildings, the
  covered bridge and every roof are in it.
- **Water.** Rain on a lake or a river is only a picture.

## 3. Proposed design

**Server-owned weather per region.**
- The zone is cut into a few weather regions (map polygons in `ZoneLayout`, mirrored on the
  server, held in lockstep).
- Each region keeps a kind and an intensity. A player's region is the server's own reading of
  where they stand.

**Kinds:**
- clear
- overcast
- fog
- rain (light to heavy, by intensity)
- storm (heavy rain, wind and lightning)
- snow, only where a region allows it (the high ground)

**How it changes.**
- Every `WEATHER_STEP` (10 real minutes, half a game day), each region takes a step from its
  current state on its own table: stay, ease, worsen, or now and then jump. This is
  TrinityCore's drift, so weather comes and goes instead of flickering.
- Each region's table is data: which kinds it can have and how wet it is. The Greywood could be
  foggier, the hills windier, the meadows drier.
- Rolled on the server's own RNG, not worked out from the clock. A modified client cannot
  predict it; the reason is in section 6.

**Wire.** One new message, appended:
- `Weather { region, kind, intensity, change }`, where change is smooth or instant.
- Sent to a player on entering the world and on crossing into another region, and to the
  region's players on a change.
- A protocol bump: a zip and a redeploy together.

**Client, in slice 1:**
- Rain or snow particles round the camera only.
- The sky darkened, the fog thickened, the sun dimmed by intensity, eased over about 30 s on a
  smooth change.
- Lightning flashes in a storm.
- Puddle-dark ground and ripples on water while it rains.
- No rain under a roof: a ray up from the camera against the camera blockers, so standing in a
  doorway the rain stops.
- EQ's chat lines to the region: "It begins to rain.", "The rain stops.", "It begins to snow.",
  "A thick fog rolls in.", "A storm breaks overhead."
- The friends build ships silent, so no sound until audio exists.

## 4. Effects (none in slice 1; a menu for later)

Each is a server rule, applied when the thing happens (the cast, the shot, the spawn), against
the server's weather for the region the server places the actor in.

1. **Spells (FFXI's shape).** Rain and storms favour lightning and water and dampen fire; snow
   favours cold. The size is small: a chance of a 10% boost or cut, as FFXI's.
2. **Wind on arrows (T&L).** A storm shortens a bow's reach by a little, at most a few metres.
3. **Weather spawns.** A storm wakes something on the hills, fog brings shades to the barrows:
   new roam slots that wait for their weather, as the night animals wait for dusk.
4. **Storms that hurt (SWG).** Lightning strikes in the open in a heavy storm. Shelter, judged
   by the server's ceiling rule (a roof, a bridge's cover, a cave), keeps you safe, and a
   warning line comes first. This is the only effect that can kill, so it is the one most
   carefully gated.
5. **Fishing, foraging, tradeskills:** later systems can read the weather as they arrive.
6. **NPC forecasts (FFXI):** a town NPC who says what the next hour may bring. Only possible if
   the weather is rolled ahead, which section 6 weighs.

## 5. Slices

1. **Cosmetic weather:**
   - the regions, the server state and its drift, the message
   - the client's look, the chat lines, dry under roofs
   - lockstep checks for the regions and kinds
   - a GM tool to set a region's weather (dev-gated and audited like every dev command), to
     test without waiting
   - a playtest sheet

   One bump, a zip and a redeploy.
2. **The first effects,** one or two from section 4, each with its own tests and checklist rows.
3. **Seasons and forecasts,** once the calendar is decided.

## 6. Exploit lens

- **The weather is the server's.** No client ever reports it. A modified client can set its
  own picture to clear, as it can delete its own fog today, so nothing may depend on a player
  not seeing through rain or fog. No hiding in the rain: concealment comes from the server's
  sight lines and stealth, never from weather on a screen.
- **Effects run on the server.** They are computed at the moment of use from the server's
  position and region; the client's prediction is a courtesy, as spell reach is today.
- **Shelter from storm damage** is judged by the server's obstacle ceiling, never by a client
  flag. Logging out in a storm is no escape: a linkdead body stands in it like any other (rule
  S3).
- **Unpredictable.** The roll uses server RNG, not the clock. Weather spawns or loot tied to
  weather would make prediction a farming edge, so a forecast NPC must speak from a schedule
  rolled ahead and kept server-side.
- **Bounded.** A region changes at most once per step; the message rate is tiny.
- **GM tool.** Gated and audited, as `DevSetFaction` is.

## 7. Decisions for the user

1. **Cosmetic first?** Slice 1 is look and chat lines only; effects come one at a time later.
   *Recommended: yes* (EQ and WoW ran years that way, and it lets the look be judged alone).
2. **Regions or one sky?** One weather for the whole zone, or a few regions? *Recommended:
   regions, about four* (the town basin and meadows, the Greywood, the barrow hills, the high
   ground), so you can watch rain on the hills from a dry meadow.
3. **Kinds.** Clear, overcast, fog, rain, storm, and snow on the high ground. *Recommended: all
   six.*
4. **Pace.** A step every 10 real minutes, rain or worse about a quarter of the time overall.
   *Recommended as written;* the tables are data, so it can be tuned in play.
5. **Seasons.** The server has no date. (a) none yet; (b) the real calendar's season, as WoW
   does: winter for the friends in real winter; (c) a game calendar from the server clock,
   which at 20-minute days turns a season every 30 real hours. *Recommended: (a) for slice 1,
   then (b).* The calendar doc's stale time scale is corrected either way.
6. **Chat lines.** EQ's "It begins to rain." and the others, to the region. *Recommended: yes.*
7. **Dry under roofs.** Rain stops under a roof, a bridge's cover or a doorway. *Recommended:
   yes.*
8. **Which effects first (slice 2)?** *Recommended: spells (4.1) and storms that hurt with
   shelter (4.4)*, the two that change how a player moves through the zone.
9. **Visibility in play.** Should fog or heavy rain shorten how far a mob notices you, a
   server rule both sides feel? *Recommended: not in slice 1;* decide with slice 2.
10. **A forecast NPC** (Aldric at the guard post?). *Recommended: later, with seasons.*
