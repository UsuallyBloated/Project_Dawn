# Session 2026-12-17: swimming as EverQuest and Monsters and Memories have it

Opus 5.5. Built on `feat/swim-rules` in both repos (worktrees `F:\Projects\server-swim` and
`F:\Projects\Project_Dawn-swim`), committed locally, not pushed, merged, exported or deployed.

## What the user asked

On the vehicles report's open-sea question: "Swimmers don't exhaust in open water. See EQ
swimming and monster and memories swimming." Then, on the plan: "Allow sitting while swimming.
This will allow players to use enduring breath for dungeons. SItting allows casters to regen
mana. Follow the slowest swim speed also."

## Research

- **EverQuest:** the Allakhazam and EverQuest Legends wiki pages on swimming give a speed
  ("greatly reduced", raised by the skill), a skill cap of `5 x level + 5`, and a limited time
  under water before drowning; nothing tires a body at the surface. The P99 wiki and forums
  refuse automated reads (HTTP 403); a search summary of a P99 thread quotes a player stranded
  on the Ocean of Tears saying you will not run out of stamina swimming. A 2017 Pantheon forum
  thread remembers EQ's 1999 launch draining stamina while swimming, later removed, and is
  disputed in the same thread.
- **Monsters and Memories:** the wiki's Swimming page (speed, and maybe a little longer under
  water, with skill). The official patch notes 2 to 82 (79 were saved in
  `F:\Projects\mnm_tools\tradeskill_guide\patch_notes`; 80 to 82 read this session): no fatigue
  anywhere; "Raise minimum swimming speed to 40% of run speed" (4), "Allow sitting while
  swimming (and medding in Sunken Resort)" (35), currents and swimming NPCs (79).

So the coast's open-sea fatigue (2026-12-15, decisions 3 and 4 of `coast_and_ocean.md`) was
World of Warcraft's rule.

## Built

**Server** (`0e352fa`): the breath step drains only with the head under; the open sea's outline
stays as the far water's mark and the plate's hold is the edge; `BreathUpdate.fatigue` always
false (it goes at the next protocol bump, so no wire change and the `13d83f0` zip keeps
working); a Sit in the water is no longer refused (the seated body holds its depth, a current
carries it, drowning stands it, `/camp` and the seated regen work); `SWIM_SPEED_SHARE` 0.40.
Tests: `the_open_sea_tires_nobody_with_its_head_out`,
`a_swimmer_sits_afloat_in_the_open_sea_and_never_tires` (35 s seated far out on the compiled
sea), the lake test sitting on the bed and camping, the swim speed pinned at 40, 55 and 70% of
a run; the five fatigue tests removed. Three planted faults (fatigue back, the sit refused, 35%)
each caught. fmt, clippy and the whole workspace green.

**Client:** the body sits afloat or under and stays in the swim step (holds still, drifts with a
current; any movement key, Space or Shift stands it); the breath bar has no Fatigue label and
ignores the old flag; the swim share 0.40 (a lockstep pair). `probe_swimming.gd` sits afloat
and holds still; `probe_breath_bar.gd` checks the flag changes nothing.

**Records:** the To-Do's water and coast entries; `coast_and_ocean.md` (decisions 3 and 4
reversed, section 10); `water_and_swimming.md` (decision 7's sitting reversed, section 9);
rules A8 and A10's numbers; the coast, terrain and swimming sheets and the master sheet's
CO.54 to CO.62, CO.88 and TS.60 rows rewritten (CO.64, the relog while fatigued, removed); the
testers' README and row 28i; `commands.md`.

## Calls made, the user's to overrule

- A seated swimmer is drawn swimming (treading water) to others, not sitting: a sit pose afloat
  would put the head under the surface. A floating seat is the animation work's if wanted.
- The fatigue flag stays on the wire, always false, until the next bump (the vehicles merge
  bumps anyway), so this ships as an ordinary server redeploy with any zip.

## Left

The ship (the user's word): server and client side branches merged into the deploy branches,
the redeploy and the next zip. The vehicles branch's open-sea question is closed: boats cross
the open sea like swimmers, the plate's hold their edge.
