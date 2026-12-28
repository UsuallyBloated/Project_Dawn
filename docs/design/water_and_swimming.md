# Water and swimming

**Status: DESIGNED 2026-12-01; ALL NINE DECIDED the same day (user: "yes to all"), each as recommended. Slice 1 is built on `feat/terrain-sample` and slice 2 on `feat/swimming-air` (both repos, local, not shipped), and the pieces slice 2 left were built the same day on that branch: see "As built" at the end.**

The user, 2026-12-01: "lets give water a shot. This zone is our sample zone so it will need
one of every mechanic we will have in the game", and "You will also have to tackle swimming
at some point." The first water is already drawn: Scar Tarn, on the terrain sample's branch
(`feat/terrain-sample`). The server knows nothing of it, so a body walks the lake's bed under
the surface and wandering animals stroll through it. This design is what makes water real.

## 1. What other games do

What could be confirmed from sources on 2026-12-01, and what could not.

**EverQuest** (Allakhazam's EQ Swimming page; Project 1999's Swimming skill page, read through
a search summary because the wiki refuses automated readers):
- Every race swims from level 1, on and under the water. "Your movement speed will be
  greatly reduced."
- The Swimming skill rises by itself the more you swim. Higher skill means more speed in the
  water and coming to the surface faster. P99's cap: `5 x level + 5`, at most 200 (reached at
  level 39).
- "You also have a limited time you can remain under water before you must surface and
  breathe." "When you run out of air, you start to drown quickly and this can be a quick death
  at lower levels."
- Enduring Breath (a spell and a worn effect) removes the need for air for a time.
- **Not found:** how many seconds of air a character has, what drowning costs per tick,
  whether falling into water is safe, what a land mob does at the shore. Two searches and one
  page read gave no numbers, so every number in this design is ours.

**World of Warcraft** (warcraft.wiki.gg, Swimming and Breath):
- Swim speed is 67% of run speed, for everyone, with no skill.
- Breath was 60 seconds in the original game (raised to 3 minutes in 2008). Out of breath,
  "large chunks of health damage every second".
- A land mob that cannot swim stops at the shore: "the mob in question will evade but remain
  in combat with you. It should, in most cases, reset within a few seconds." Amphibious mobs
  follow; water mobs cannot leave the water.
- **Not stated on those pages:** whether deep water cancels fall damage (it is widely said to;
  I could not confirm it from a page I read).

**Star Wars Galaxies:** no source reached (the wiki page refused the reader, and a search found
nothing on it). Nothing here is taken from it.

## 2. What exists today

- **Drawn water** (the terrain sample branch): `ZoneLayout.WATERS` (a name, a centre, a level,
  a radius), a `[[lake]]` in `data/terrain_features.toml` that digs the bed and levels the
  shore, `ZoneWater` laying a surface over every grid cell with ground below the level.
- **The server:** one ground height per spot (`terrain.rs`), a body that is on the ground,
  falling, or (a GM) flying (`fall.rs`, `tick/movement.rs`). Nothing knows water.
- **Flight** is the nearest thing to swimming already built: the server carries a body in
  three dimensions from a direction the client sends (the Move message already has a
  vertical), clamped above the ground, and the client predicts its own body and corrects it
  by sequence number (`FlyReconciler`). Swimming reuses that shape.
- **Mobs** stop at ground they cannot climb, and a mob held there for a second is *evading*
  (it takes no damage), and after eight seconds gives up and walks home. That rule is what
  keeps a player on a cliff from killing a mob for free, and it is the rule the shore needs.
- **Written long ago:** a Swimming passive with a breath meter in
  `docs/concepts/passive_skills/utility_passive.md` ("how quickly the breath meter depletes
  underwater and how fast the character swims"; a Kel`varath bonus), and a +5 Swimming racial
  start in `docs/design/race_stats.md`.

## 3. The design

### 3.1 Where water is

Water is data both sides hold: a new `data/waters.toml` on the server (name, centre, level,
radius), compiled in like the ground, and `ZoneLayout.WATERS` on the client, held equal by a
new lockstep check. A point is *in water* when it is within a water's reach and the ground
there is below that water's level. Depth is the level minus the ground.

Rivers come later as a chain of level reaches (each a short lake); a current is its own
feature (section 7).

### 3.2 A body in water

One body size on the server, as everywhere else: a floating body rides with its feet
`FLOAT_DRAFT` (1.3 m) below the surface, so its head is out.

- **Wading.** Where the water is shallower than the draft, nothing changes: the body walks
  the bed at its ordinary speed. Mobs wade too.
- **Afloat.** Where it is deeper, the body floats at the surface and moves at swim speed. No
  gravity acts on it and nothing is climbed: it is carried, as a flier is.
- **Diving.** The client sends a direction with a vertical part (it already can), and the
  server moves the body in three dimensions between the bed and the floating height. Nothing
  a client sends puts a body above the surface or under the bed.
- **Leaving.** Where the bed rises to the floating height the body is standing again, and the
  ordinary rules (the slope rule, the obstacles) take over. A bank too steep to climb from
  the land is too steep to climb from the water.
- **Solids.** Rocks and trees are columns, so one standing in water blocks a swimmer as it
  blocks a walker.

### 3.3 Speed, and the Swimming skill

Swim speed is a share of the body's run speed (so a snare or a heavy pack slows a swimmer
too): **35% with no skill, rising in a straight line to 70% at skill 200** (WoW's flat figure
is 67%; EverQuest's "greatly reduced" with skill raising it is the shape followed). *(40% with
no skill since 2026-12-17, Monsters and Memories' minimum; section 9.)*

The skill is a passive like the others: trained by time spent moving while afloat or under,
capped at `5 x level + 5` and at 200 (P99's cap), kept on the server, with the racial starts
already written (`race_stats.md`).

### 3.4 Breath and drowning

A body whose head is under (more than 0.3 m below the floating height) uses air.

- **Air:** 30 seconds with no skill, rising to 90 at skill 200. It comes back quickly at the
  surface (ten times as fast as it goes).
- **Out of air:** the body takes damage every two seconds, **10 points the first time and
  double each time after** (10, 20, 40, 80, 160...), until it breathes or dies. A level 1
  drowns in two to four seconds; 1,900 hit points buy about fifteen. This follows the fall
  rule of the same day: the damage is an amount, so hit points matter, and nothing kills by
  rule.
- The server keeps the air and deals the damage. The client is told how much air is left (a
  new message to the owner alone) and draws a bar while it is not full.
- Drowning damage ignores armor and shields, as a fall does. It stands a seated swimmer like
  any hit (a swimmer may sit since 2026-12-17).

### 3.5 Falling into water

A fall that reaches water at least 2 m deep ends at the surface and costs nothing; the body
is afloat. Shallower water does not catch a fall: the body goes on to the bed and pays for
the whole height.

### 3.6 Mobs, pets and the shore

- **Land mobs do not swim.** A mob wades (water shallower than the draft) and stops where the
  water deepens, exactly as it stops below a cliff: after a second there it is evading and
  takes no damage, after eight it forgets the swimmer and walks home, turning on anyone else
  it hates first. So the water is an escape, never a place to kill from.
- **Wanderers** never choose a path through swimming-depth water (the roam map leaves it
  out), and nothing spawns in it.
- **Pets swim with their owner** (a pet is carried at its owner's depth), so a pet class is
  not stranded and the pet's warp-to-owner rule never fires at a shore.
- **Water creatures** (fish, things that live in the tarn) are a later slice; when they come
  they are the mirror image: held to the water.

### 3.7 Fighting, casting and resting

Allowed while swimming: melee, spells, bows, skills, looting. A spell still needs the caster
still, as on land. Not possible: sitting, so no meditating and no `/camp` in the water (you
swim to a bank first).

### 3.8 Death in water

A body that dies in water sinks: the corpse lies on the bed under where it died, and its
owner dives for it (the loot reach is 6 m, so a corpse under more than 6 m of water needs a
dive). A dropped bag sinks the same way.

### 3.9 What the player sees

The surface (drawn already); a tint and a short view distance when the camera is under it;
the breath bar; the body riding at the surface and following the keys under it. Steering is
decision 1.

## 4. What changes on the wire

- Moving: nothing. The Move message already carries a vertical (flight uses it); outside
  water and flight the server ignores it, as now.
- Air: one new message from the server to the owner (`BreathUpdate`: seconds left, seconds
  at full). An addition at the end of the list, so the protocol id moves and the DLL is
  rebuilt: a bump day.
- The Swimming skill rides the existing skill messages.

## 5. Exploit ledger

Each is a rule the build must hold with a test.

1. **A forged vertical.** Outside water and flight it is ignored; in water the body is
   clamped between the bed and the floating height, at swim speed, whatever is sent.
2. **Air is the server's.** A modified client cannot hold its breath longer; the bar is a
   picture of the server's number.
3. **No kills from the water.** A mob held at the shore is evading after a second; its
   damage-over-time ticks deal nothing and a spell at it is refused, as below a cliff.
4. **Water is a road.** A swimmer can land anywhere the bed rises gently to the surface, so
   a lake touching ground that walkers cannot reach would be a way onto it (a ledge at a
   cliff's foot, a gap in the mountains). The terrain author's walk report and the server's
   "nobody walks out of the zone" test learn to swim: every shore of a water is reachable
   from every other.
5. **The safe way down.** A fall into deep water costs nothing, so a cliff over a lake is a
   dive, by design. A cliff over water shallower than 2 m is not, and the two must not be
   confused at the boundary (one rule, one test at 1.9 m and 2.1 m).
6. **Leaving is no way out.** A body left under water by a closed window keeps using air and
   drowns like any other. A body left afloat is out of land mobs' reach for its 30 seconds,
   exactly as one left on a ledge is; nothing new is gained.
7. **Saving in water.** A body saved while swimming is saved where it is and comes back
   afloat; a body saved inside a rock is stood clear, as now.
8. **A dead body does not swim.** The death lock holds; the corpse is on the bed.
9. **Pets.** A pet carried into water fights there like anywhere; a charmed land mob is a
   pet and swims with its charmer, and when the charm ends in deep water it is handed back
   at the nearest shore, hostile, so no mob is ever left standing on a lake bed.
10. **Speed.** Swim speed is the server's product of run speed and the skill; the walk soak
    gains water (random lakes, dives, shores) and holds every tick to these rules.
11. **Drowning as a weapon.** Nothing roots or holds a player under today (PvP roots exist as
    spells): a rooted swimmer still uses air. Flagged for the PvP design, not solved here.

## 6. Slices

1. **Swimming without air** (no wire change): the water data on both sides and its lockstep
   check; the server's floating, diving and leaving; falls into water; mobs kept to the shore
   with the evade rule; pets carried; the roam map and the spawn rules; the author's report
   and the server's tests learning to swim; the client's own body predicting it (the flight
   reconciler's shape), the tint under the surface. Ships with the terrain, whose zip and
   redeploy are owed anyway.
2. **Air** (a wire addition, so a bump day): breath, drowning, the bar, the Swimming skill
   and its racial starts, corpses and bags sinking.
3. **Later, each its own entry:** Enduring Breath (a spell and an item effect), creatures that
   live in water, rivers with a current, fishing.

## 7. Not in this design

Currents, waterfalls, boats, fishing, lava and other hazards, weather on water, a swimming
pose for other players (they see a body riding low, with no animation), and a stamina cost
for swimming (none: EverQuest had none that I could confirm).

## 8. Decisions (user)

**All nine DECIDED 2026-12-01 (user: "yes to all"): each as recommended.** Kept as asked:

1. **Steering.** Swim where you look: forward follows the camera, so looking down and
   pressing forward dives, as in EverQuest and WoW; Space rises. *Recommended.* The
   alternative is flight's keys (Space up, Shift down).
2. **Speed:** 35% of run speed with no skill up to 70% at 200. *Recommended* (EverQuest's
   shape; WoW's is a flat 67%).
3. **Air:** 30 seconds up to 90 with skill. *Recommended* (our own Swimming concept says the
   skill governs breath). The alternative is a flat 60 seconds for everyone.
4. **Drowning:** an amount that doubles every two seconds (10, 20, 40...), so hit points buy
   time. *Recommended*, to match the fall rule. The alternative is a share of maximum HP, so
   everyone drowns in the same time.
5. **Falling into deep water costs nothing** (2 m or deeper). *Recommended.* It makes the
   Long Scar a dive spot into the tarn.
6. **Land mobs stop at the shore and evade; pets swim with their owner; water creatures
   later.** *Recommended.*
7. **Fighting and casting while swimming are allowed; no sitting, meditating or `/camp` in
   water.** *Recommended.* *(Sitting REVERSED 2026-12-17, section 9.)*
8. **A corpse sinks to the bed** and is dived for. *Recommended* ("difficult is what we are
   looking for"). The alternative is a corpse that floats to the nearest shore.
9. **Order:** slice 1 (swimming, no air) ships with the terrain; slice 2 (air and drowning)
   at the next bump day. *Recommended.* The alternative is both together, which holds the
   terrain back until the bump.

## Sources

- [Allakhazam: EQ Swimming](https://everquest.allakhazam.com/wiki/eq:Swimming)
- [Project 1999 wiki: Skill Swimming](https://wiki.project1999.com/Skill_Swimming) (through a
  search summary; the wiki refuses automated readers)
- [Project 1999 wiki: Everlasting Breath](https://wiki.project1999.com/Everlasting_Breath)
- [Warcraft Wiki: Swimming](https://warcraft.wiki.gg/wiki/Swimming)
- [Warcraft Wiki: Breath](https://warcraft.wiki.gg/wiki/Breath)

## As built: slice 1 (2026-12-01)

On `feat/terrain-sample` in both repos (server `50cad77`, client `6db0268`), local, pending
the merge with the terrain. Built as designed, with these notes:

- **Neutral in the water.** A swimmer holds its depth when nothing is asked of it; it does
  not drift up. A body that walks in or falls in comes to rest at the floating height.
- **Speed is the skill-less 35% for everyone** until slice 2 brings the skill.
- **The body is a point in the water** on both sides (the server always was): the client's
  swim step moves the body by position, as the server does, and asks the ground and the
  obstacle rule, not its collider.
- **A charm ending in deep water** leaves the mob where it is; it cannot step, so it evades
  and warps home when its stuck clock runs out. The design's "handed back at the nearest
  shore" is not built.
- **A login afloat** comes back on the bed and swims up. Harmless without air; slice 2 saves
  the depth.
- **Corpses and dropped bags already lie on the bed.** (This note first said they float
  until slice 2: wrong. The height model puts every corpse and every dropped bag on the
  ground under the body, and under water the ground is the bed. Slice 2 added the test that
  holds it.)
- **The author's report** holds a new rule the design did not name: a water must be closed
  at the edge of its reach (no ground below its level there), or its surface would stop in
  mid-air.

## As built: slice 2 (2026-12-01)

On `feat/swimming-air` in both repos (server `e12e433`, client `af5164d`), branched from
`feat/terrain-sample`, local, not shipped. Protocol PD_W0033; no migration. Built as designed,
with these notes:

- **The numbers** are the design's: 30 seconds of air to 90 by skill, back ten times as fast
  with the head out; drowning 10 and doubling every two seconds; the head is under when the
  feet ride more than 0.3 m below the floating height. **The first hit comes two seconds
  after the air runs out**, not at once (the design did not say; the user confirmed it on
  2026-12-02: "Sounds good"): a level 1 Warrior's 28 hit
  points last four seconds, 1,900 last sixteen.
- **Swimming is the first skill of a fourth kind**, "utility", beside weapon, armor and
  casting: its cap comes from the level alone (`5 x level + 5`, at most 200) for every class.
  It rides the existing skill messages as planned (`SkillProgressUpdate` with the new kind;
  the enter-world snapshot gains a list) and the existing `character_skills` table (kind
  `utility`), so there is no migration. On the client it is a fourth tracker, `UtilitySkills`,
  and an "Other Skills" group in the character window.
- **Training:** one roll per six seconds of swimming that moved the body (the meditate
  skill's cadence and its roll: one chance in five at no skill, falling to none at the cap).
  Treading water teaches nothing.
- **Racial starts are `race_stats.md`'s:** Trolls and Kel`varath are born with 5.
  `docs/concepts/passive_skills/utility_passive.md` says +50 for Kel`varath, which with a
  level 1 cap of 10 would be a real perk (44% of run speed and 45 seconds of air from birth);
  the two documents disagree and the smaller, the one this design names, was built. The
  user's call.
- **Leaving is no way to a fresh breath** (the ledger's row 6 was about a body left under
  water; this is its other half). A relog is a full breath unless the server remembers, so it
  remembers: a body that leaves short of air comes back with the air, the drowning step and
  the clock it left with. Kept in the server's memory by character, not in the database (no
  migration): a restart forgets it, with everyone out of the world.
- **A body saved in the water comes back at its depth** (row 7), not on the bed.
- **The breath message** is sent on entering the world, twice a second while the air moves,
  and at once when it fills or runs out.
- **Corpses and bags:** nothing to build; a test now holds that a body that dies afloat
  leaves its corpse on the bed.
- **Not built in slice 2 itself:** a charmed mob handed back at the nearest shore (row 9)
  and water in the walk soak's random grounds (row 10), both built the same day (the next
  section); Enduring Breath; a swimming pose for other players.

## As built: after slice 2 (2026-12-01, the same branch)

Server `28599b6`, client `6ff47f3` on `feat/swimming-air`; no wire change, no migration.

- **Kel`varath are born with 25 Swimming** (the user, asked to choose between the two
  documents' 5 and 50: "+25"); Trolls keep 5. The start stands above the cap of a
  Kel`varath's first four levels: nothing lowers a score, the character window shows the cap
  as no less than the start (25 / 25), and the server's roll adds to it only from level 5,
  where the level's cap (30) passes it.
- **The walk soak swims** (row 10). Half its grounds lie partly under one still water: a
  level over all the ground lower than it, with no edge but its own shores, as a real lake
  is closed by its banks. The soak holds every tick to this design's rules, written out
  again and not read from the server's constants: between the bed and the floating height,
  no further than the skill's share of a run in any direction, turned by solids and held by
  faces as on land, out only onto ground a walker could step onto, a stroke hurting nobody;
  a fall caught by water two metres deep or more, where it met the water and for nothing,
  and by nothing shallower; a vertical kept only from a body in the water; and the air and
  the drowning against a book of its own.
- **Its two finds, both fixed.** A body let go under the surface of deep water (a GM flung,
  or out of flight, down there) was carried up to the floating height in one tick; it is in
  the water where it is. A body that came down on the bed of water between 1.3 and 2 m deep
  was not counted as in the water until the next tick, so for that one tick its air came
  back instead of going; it is in the water from the tick it lands.
- **A land mob found in swimming depth is set down ashore** (row 9), on the first ground out
  of swimming depth on the straight line to its home, before it takes a step. The rule
  lives in the mob's own step, so it holds for a charm that ends by expiry, by the charmer
  leaving, porting or taking a new pet alike. From the shore it is an ordinary land mob: it
  comes for the swimmer as far as the water lets it, and evades there.
- **Quit Game** (found while reading the leave path: a clean quit leaves at once, in a fight
  too) is as the user wants it: "quit game works as intended right now." Nothing changed.
- **Still not built:** Enduring Breath (built 2026-12-13, below); a swimming pose for other
  players (the pose relay since); the surface drawn from below (since 2026-12-09).

## As built: Enduring Breath (2026-12-13)

The user: "Lets go into enduring breath next" (2026-12-12), then "Go ahead with Enduring
Breath" on the recommendations below. EverQuest's spell as Allakhazam's raw data for spell 86
and the EQ Legends wiki give it (the Project 1999 wiki refuses automated reads):

- **Who and when:** Druid 6, Shaman 12, Enchanter 12, Ranger 20, Beast Master 25 (the
  Beastlord's level). 35 mana, a 4 s cast, 1.5 s recast, cast on a friend (within the 30 m
  friendly reach) or yourself, Alteration.
- **How long:** 180 s a level of the CASTER, 1,620 s at most: EverQuest's 18 minutes at
  level 6 to 27 from level 9 (`Spell::water_breathing_secs`; the fields
  `water_breathing_per_level` and `water_breathing_duration` on both sides, compared by the
  spell lockstep check). The first spell whose length grows with the caster's level.
- **What it does:** a new buff kind (`BuffEffect::WaterBreathing`); the breath step
  (`tick/breath.rs::breathe`) treats its bearer as breathing under water: the air comes back
  and nothing drowns it. Like every buff it ends at death and is not kept across a relog,
  which only ever costs the bearer.
- **Shown:** the client takes the buff from the server's snapshot (it never puts it on by
  itself), shows it on the buff bar in minutes while a minute or more is left, and prints
  EverQuest's "You feel no need to breathe." and "You resume breathing." No wire change.
- **Not built:** EverQuest's Fish Scales reagent (no reagents exist), its line to bystanders
  ("X doesn't seem to be breathing anymore."), a worn item with the effect, and a pet's own
  breath (pets swim with their owner and hold none).
- **Tests:** server `enduring_breath_lasts_by_the_casters_level`,
  `water_breathing_needs_no_air_and_its_end_brings_the_need_back` and, end to end,
  `enduring_breath_lets_a_diver_stay_under` (both breath tests fail with the rule removed);
  client `tools/probe_enduring_breath.gd`. Found on the way: the spell lockstep check's small
  TOML reader kept the quotes on a quoted key (`"Beast Master" = 25`), the first class name
  with a space in a `class_min_levels`; it strips them now.

## 9. Sitting in the water and the slowest swim (2026-12-17)

The user: "Allow sitting while swimming. This will allow players to use enduring breath for
dungeons. SItting allows casters to regen mana. Follow the slowest swim speed also." Monsters
and Memories allows it ("Allow sitting while swimming (and medding in Sunken Resort)", patch
notes 35) and swims at no less than 40% of a run ("Raise minimum swimming speed to 40% of run
speed", patch notes 4). **As built (`feat/swim-rules`, both repos):** the server no longer
refuses a Sit in swimming-depth water; the seated body holds its depth (no keys, no stroke), a
river's current still carries it, drowning stands it like any hit (so a camp under water
without Enduring Breath ends at the first drowning hit), and the seated regen rate and `/camp`
work as on land. The client sits the body afloat or under and keeps it in the swim step, so it
holds still and drifts with a current; any movement key, Space or Shift stands it. Others see
a seated swimmer treading water (the Swimming pose: a sit pose afloat would draw the head under
the surface). `SWIM_SPEED_SHARE` is 0.40 on both sides; 0.70 at skill 200 stands.
