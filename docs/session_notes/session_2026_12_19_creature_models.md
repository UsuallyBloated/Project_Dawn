# Session 2026-12-19: the creatures in the game

User, after the landscape: "Whats the next thing you'll work on?" (the creatures), then "proceed when
you are ready." Built on `feat/creature-models` (client only, worktree
`F:\Projects\Project_Dawn-creatures`), local: not merged, pushed or exported.
Sheet: `creature_models_checklist.md` (19 rows, on the branch).
Pictures: `F:\Projects\terrain_sample_renders\creatures\` (`zone\` is them in place).

## What exists

- **Every mob, named mob and pet the server sends wears Astra's model** in place of the capsule,
  except the Bandit Scout (one of the people, not made yet). 26 models, 31 pictures, 41 names:
  `data/creature_models.gd` says which model, picture, size and tint each name wears.
- **`scripts/creature_model.gd`** plays the clips. Standing, walking and running come from how fast
  the body moves over the ground; a blow given, a blow taken and a death come from the server's own
  hit, miss, evade and death messages. Nothing new is sent and nothing here moves a body.
- **The body to loot is the creature as it fell** (`loot_bag.gd`): hidden while the fallen mob is
  still there, turned the same way, shown as it goes.
- **A click anywhere on a creature picks it** (a box round the model beside the old capsule).
- **The target ring shows.** It had always lain 0.9 m under the ground; now a thin ring on it.
- **Shadows are whole.** The sun's shadow softness was so wide that anything thin cast a scatter of
  dots; the sun's width for shadows went from 0.5 to 0.05 degrees and the drawn sun is the same size.
- **Tools**: `install_creature_models.py`, `shot_creatures.gd`, `probe_creature_models.gd` (35 checks;
  it fails when the server gains a mob with no model).

## The last three creatures

Astra, two rounds each, about 7% of the week's allowance in all (72 to about 79%):
- **Greth Bonecrusher** (`astra/greth/export_v2`): 2.45 m, an old scarred chief with his two-handed war axe.
- **The Ancient Crawler** (`astra/crawler/export_v2`): 3.8 m across, a cracked shell like bark, one leg a
  healed stump, onto its back in death.
- **The Undying** (`astra/undying/export_v2`): the barrow "was dug to HOLD something" (Aldric), so a huge
  thing healed wrong, with the iron collar, ward spikes and broken chain still on it, and the Cursed Femur.

## Cost and checks

Forty creatures in view add about 1 ms a frame on the dev machine (1.1 to 2.1 ms, RX 7800 XT); a
creature's first appearance loads in 7 ms at most. All 27 client checks and all 45 probes passed
before the last two edits (the sun's width, the message test); the six that touch those passed again
after. Not tried against a running server, and not on a weaker card. The zip will grow by up to 55 MB.

## Merged and exported the same day

User: "Nice work! merge away! Then build a list for the next group of work." Merged and pushed (client
`4bc952e`); the zip `ProjectDawn-alpha-4bc952e.zip` (102 MB) replaces `cadd28a`, with the same redeploy of
server `405c2bc`. The next group of art work is at the top of `docs/design/world_art_list.md`.
`check_tor_climb.gd` needs about 40 s a tor with another game running beside it, so a 100 s limit
read as a failure once; it passes with time.

## Open

The playtest. Some stiffness to expect: no creature turns its feet on the
spot, and the gait follows speed alone, so a mob pushed sideways walks forward.
