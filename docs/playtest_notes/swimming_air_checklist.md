# Air, Drowning and the Swimming Skill Playtest Checklist — 2026-12-01

> **Triage 2026-12-12 (the door plan).** Nothing retired. Every open row is in `door_master_checklist.md` under the tag SA.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

Slice 2 of `docs/design/water_and_swimming.md`: a body under water has air, drowns when it is
gone, and learns to swim by swimming. The server keeps the air and deals the drowning; the
client draws a bar. Section 6 (added 2026-12-09) is the swimmer's glide, the down key and the
surface seen from below, which are the client's alone.

**Build prerequisite: both sides together, and it is a protocol change.** A zip built from
`feat/swimming-air` after its merge (it carries a rebuilt wire layer, PD_W0033) and the R720
redeployed from the same branch; the previous zip is refused at login. Run
`terrain_and_swimming_checklist.md` first: this sheet assumes its swimming rows pass. Scar Tarn
is at `/loc` 478, -890. A GM account helps (levels and hit points).

| Thing | Number |
|---|---|
| Air | 30 s with no Swimming skill, 90 s at 200 |
| Air coming back | ten times as fast as it goes, with the head out |
| Drowning | 10, then 20, 40, 80, 160... every 2 s, the first hit 2 s after the air runs out |
| Swimming skill cap | 5 x level + 5, at most 200 (level 39) |
| Born with | a Kel`varath 25, a Troll 5, everyone else 0 |
| Swim speed | 40% of run speed with no skill (35% before 2026-12-17), 70% at 200 |

Tip: the journal has a `drowning` line for every hit (`damage`, `step`, `hp`). The chat line is
"You are drowning! You take N damage."

## 1 — The breath bar

- [ ] **Swim on the surface for a minute** → no bar is shown. notes:
- [ ] **Look down and swim under** → a bar appears under the cast bar reading "Air 30 s" (more with any Swimming skill) and runs down a second a second. notes:
- [ ] **Come up after ten seconds** → the bar fills again in about a second and disappears. notes:
- [ ] **Drag the bar somewhere else, dive again** → it shows where it was left. notes:
- [ ] **Stand in the shallows with the water at your waist** → no bar: wading uses no air. notes:

## 2 — Drowning

- [ ] **(GM, plenty of hit points) Stay under until the air is gone** → the bar reads "Drowning!"; two seconds later "You are drowning! You take 10 damage.", then 20, then 40, each two seconds apart, and the health bar falls by those. notes:
- [ ] **Come up after the 40** → the damage stops at once and the bar fills. notes:
- [ ] **Dive again and stay under past the end of the air** → the first hit is 10 again, not 80. notes:
- [ ] **A level 1 character stays under** → it dies at the second hit, about four seconds after the air ran out; the death screen as for any death. notes:
- [ ] **Respawn, swim out and dive to where it drowned** → the corpse lies on the bed of the tarn, not at the surface; a right-click loots it from within reach. notes:
- [ ] **Die afloat at the surface (GM: Trigger Death)** → that corpse is on the bed too. notes:
- [ ] **Sit on the shore after a near drowning** → sitting, regeneration and `/camp` are as before. notes:

## 3 — Leaving is no way out

- [ ] **Dive until the bar reads about 20 s, then Quit Game from the menu; log straight back in** → the character is under water where it was (not on the bed, not at the surface) and the bar reads about 20 s, not 30. notes:
- [ ] **(GM, plenty of hit points) Dive until about 25 s, then close the window with the X; log back in after a minute** → the body stayed in the water for its 30 seconds and went on using air: the journal shows `drowning` lines while it was gone, and the character comes back hurt, out of air. notes:
- [ ] **Come up, let the bar fill, Quit Game, log back in** → a full breath; no bar. notes:

## 4 — The Swimming skill

- [ ] **Open the character window** → under "Other Skills": Swimming 0 / 10 at level 1 (a Troll 5 / 10). notes:
- [ ] **Make a level 1 Kel`varath and open the character window** → Swimming 25 / 25; its breath bar starts at 38 s, not 30. notes:
- [ ] **Swim that Kel`varath about for three minutes at level 1** → no increase (25 is above what a level 1 may learn). (GM) Level Up to 5 → the cap reads 30, and swimming raises the score again. notes:
- [ ] **Swim about for three minutes** → now and then "Your Swimming skill has increased to N (cap: 10)."; the window's number follows. notes:
- [ ] **Float without moving for two minutes** → no increase: only swimming that moves you counts. notes:
- [ ] **Log out and back in** → the Swimming score is kept. notes:
- [ ] **(GM) Level Up to 20, then to 40** → the cap reads 105, then 200. notes:
- [ ] **With some skill, dive** → the bar starts above 30 s (33 s at skill 10), and the same crossing of the tarn is a little faster than at skill 0. notes:

## 5 — A charm that ends in the water

A charmed mob swims with its charmer like any pet. When the charm ends out in the lake, the mob
it becomes is a land animal again and is set down at the shore on the side of its home.

- [ ] **(A charmer: an Enchanter, or a Bard 14 with Siren's Song) Charm a mob near the tarn, swim to the middle with it following, and tread water until the charm runs out** → the mob is at the water's edge within a moment, not standing in the lake; it comes for you as far as the water lets it. notes:
- [ ] **Stay afloat and hit it from the water** → after about a second "evades your attack" / "Your target is evading."; after about eight more it walks home and heals. notes:
- [ ] **The same charm, but swim back and stand on the shore before it runs out** → as any charm ending: the mob turns on you where it stands. notes:

## 6 — The glide, the down key and the surface from below

Added 2026-12-09, client only (no server change): a swimmer gathers way and drifts to a stop
instead of starting and stopping dead, Shift dives without looking down, and the surface is
drawn from underneath. The numbers are knobs (`scripts/swim_glide.gd`): full speed in about
half a second, a stop that drifts half a metre with no Swimming skill and a metre with all of it.

- [ ] **Float at rest, then hold forward** → the body gathers way over about half a second; it does not start at full speed. notes:
- [ ] **Swim at full speed, then let go of every key** → it drifts on about half a metre (about a metre with all of the Swimming skill) and comes to rest; it does not stop dead. notes:
- [ ] **Swim forward and swing the camera round sharply with the right button held** → the body comes round in an arc, sliding a little; no snap. notes:
- [ ] **Run down the bank into deep water without letting go of forward** → no stall at the waterline: the body goes straight on at a swimmer's speed. notes:
- [ ] **Float with the camera level and hold Shift** → the body dives straight down; let go and it drifts to a stop under water. Space rises the same way. notes:
- [ ] **Hold Space and Shift together** → nothing happens: they cancel. notes:
- [ ] **Open the chat line while afloat and type a capital letter (Shift held)** → the body does not dive while the chat line is open. notes:
- [ ] **Start a cast afloat, then press Shift** → "You stop casting.", as any movement key does. On land Shift does not stop a cast. notes:
- [ ] **Options, Keybinds** → the row reads "Swim / Fly Down" (Shift); rebind it and dive with the new key. notes:
- [ ] **Swim into the cliff face under the Long Scar, then press back** → the body pulls away at once; it does not hang on the face first. notes:
- [ ] **Two seats: one swims, starts, stops and dives; the other watches from the shore** → the watcher sees the same gathering of way and the same drift, and the swimmer's own screen has no rubber-banding. notes:
- [ ] **Dive a few metres and look up** → the surface is there from below: a bright window of sky overhead and dark water round it, the rim moving with the ripples. From above the water looks as before. notes:
- [ ] **The same at night** → the window is dim; it does not glow. notes:

## 6b — Enduring Breath (2026-12-13)

- [ ] **A Druid of level 6 or more casts Enduring Breath on themselves (4 s bar)** → "You feel no need to breathe."; the buff bar shows it with 18m at level 6, 27m from level 9. notes:
- [ ] **Dive to the bottom of Scar Tarn and stay there for a minute or more** → no air bar counting down, no drowning; swimming works as before. notes:
- [ ] **Cast it on a group-mate beside you (Shaman or Enchanter 12, Ranger 20, Beast Master 25 also have it)** → they get the line and the buff for the CASTER's level, and stay under without drowning. notes:
- [ ] **A character below the level tries to cast it (a Druid of 5, a Ranger of 19)** → refused, no mana spent. notes:
- [ ] **Let it run out under water (or die and respawn)** → "You resume breathing."; the air bar shows and counts down from full; the drowning comes as before when it is empty. notes:
- [ ] **Relog while it is on** → it is gone after the relog (buffs are not kept), and the air is what you left with. notes:

## 7 — Regression

- [ ] **Wade in, float, dive to the bed, rise, try to sit** → as on the swimming sheet. notes:
- [ ] **Walk off the Long Scar's lip over the deep part of the tarn** → no damage; afloat, with a full breath. notes:
- [ ] **Get a mob to the shore and swim out** → it stops where the water deepens and evades, as before. notes:
- [ ] **Open the character window's skills, the inventory and the spell book** → the weapon, armor and casting skills read as before the build. notes:
- [ ] **The journal for the sitting** → no error, no panic; `drowning` lines only where a body was under with no air. notes:

## Notes / observations
-
