# 2026-12-18: Astra as the art agent, and a split that emptied a bag

User: "I want you to use the ChatGPT astra tool to work on our project", then "I would like
Astra to work on visuals ... I want art, assets, models, animations handled by Astra."

## What Astra is

GPT-6.3-Astra is the model; Codex (the ChatGPT extension in VS Code, CLI 0.179.0-alpha.5.1) is
the program that runs it. Claude can run the same program from a shell with `codex exec`. The
user is on ChatGPT Plus; OpenAI's pricing page gives about 18 to 150 Astra messages per five
hours there, and a turn that makes a picture uses 3 to 5 times a plain one.

## Tests, on copies in a temp folder

- **Review:** given `inventory.rs` and `corpses.rs` from just before the death-dupe fix of
  2026-08-28 and no hint, it named that dupe first with the same one-line fix. The excerpt of the
  death step it was also given was empty (a path mistake of Claude's). Of its other four
  findings one was live (below), one was fixed on 2026-09-27, and two need an item with no entry
  in `items.toml`.
- **Port:** the fizzle and interrupt rules from Rust to GDScript, the same to the bit on 80,000
  random cases.
- **Sandbox:** Codex's default reads every file on the machine, and `meshy_spend_gate.py` guards
  Claude only. The `elevated` sandbox refuses a profile that denies the whole disk; MXC takes it.

## The sandbox (`C:\Users\tyler\.codex\config.toml`; the old file is kept beside it)

A profile named `art`: the whole disk denied, read access to this repo (not `.claude`, `.git` or
`docs/deployment`), to the art folders of `Project_Dawn_Source`, to `ref_art`, and to Blender's and
Godot's own folders; write access to `F:\Projects\Project_Dawn_Source\astra\` alone; no network;
apps, browser, computer use and plugins off; commands get the basic Windows variables only; a
blocked command fails and is not offered for approval. Twelve checks on the real folders passed,
and Blender, Godot (its version only) and `measure_glb.py` run inside it.

**The gap:** the panel's permission menu can still pick wider access. `Custom (config.toml)` is
the `art` profile; the other choices are not. Passing `--sandbox`, or a `sandbox_mode` line in the
config, also turns the profile off. A machine-wide `requirements.toml` can forbid the other
choices: the user's call, not written.

## AGENTS.md

The rules Codex reads, for an art worker: safety, the look (from the approved style bible), model
and animation rules, the tools, where work goes, and a hand-off note per approved piece. Claude
puts approved pieces in the game. Codex reads 32 KB of instructions at most, and `CLAUDE.md` is
634 KB, so it is not pointed at it. Astra was asked how to make its own setup safer (a general
description, no project files); its one-writable-folder idea, its Blender flags and its git rule
are in.

## Server: splitting a bag destroyed its contents

`PlayerInventory::split_base` let a bag (a stack of one) be split whole into an empty slot, and
the contents were dropped. Nothing in the client sends a `SplitStack`, so only a modified client
could do it, to its own items: a loss that breaks the ledger's books, never a dupe. A bag with
something in it is refused now, as a destroy is; `splitting_a_bag_never_loses_what_it_holds`
fails without the check. Rule I7. Server only, no wire change, no migration.

## Codex Live (`tools/codex_live/`)

User: "I want a live visualizer of when you're using Codex ... Make it sexy and cool, but
informative at a glance." Claude wrote the recorder and the local server (`codex_live.py`); Astra
designed and wrote the page (`index.html`) in one run of 3 min 10 s, about 2% of the five-hour
allowance: a brass astrolabe whose motion follows the kind of step. Used as it came. Checked in
six demo states and from 360 to 2560 px wide: no errors, no sideways scroll, no text under 13 px, all
data written as text; about 0.5% of a processor while working, 0.03% idle (headless Edge). The
server answers only to this computer's own address and serves pictures by id, never by path.
The four tests before it had used about a third of the five-hour allowance.

## Open

- The user checks the ChatGPT training setting before project files go to Astra.
- Whether to write the machine-wide rule that locks the panel's menu.
- The first piece.

## The world's art, piece by piece, and The Abstention

The user: "Build a design dock that includes all the art currently in the world. Have astra work
on this, one item at a time, checking them off as it goes." The list is
`docs/design/world_art_list.md` (67 pieces, three boxes each: Made, Liked, In game).

- **1, The Abstention**, a 32 m merchant ship of the Dockmasters' Compact, named by Claude from the
  lore (the two empty seats whose votes count as abstentions). Version 1's gangplank could not
  be walked up: the game takes a solid as a flat-topped column at its highest corner, so a sloped plank
  was a 0.53 m step. Astra's own check missed it; `AGENTS.md` now has the rule. Version 2 liked.
- **2, the wolf**, first version: the motion is kept, the look goes round again. The run used the last
  of the five-hour allowance.
- **The ship in the game** (`feat/abstention` in both repos, worktrees `Project_Dawn-ship` and
  `server-ship`): `place_abstention.py` writes her as one more part of Coldrun; one rowboat moved
  out of her berth; minimum client 0.9.2 on both sides; the server test
  `the_abstention_is_boarded_from_the_quay_and_left_again` walks a body aboard, to both raised decks
  and off again, and passes a diver under her keel. The walk search used to end over any deep water;
  it now ends only in it, so a pier is walked. No wire change, no migration.
  Obstacles 48,614 prisms, hash `46988ea7fbea`.
- **Numbers 2 to 9, the same afternoon** (the list's log has each piece's counts, checks and files):
  the wolf, the skeletons, the rats, the harbour props, the lamps and banners, the small boats, the
  signs and the notice board, the loot bags and the fallen traveller. All measured by Claude and seen in the
  engine; all made in `Project_Dawn_Source/astra/`, none in the game yet, none but the ship marked
  Liked. Two emblems wait for the owner's word: the Compact's anchor in a ring of seven marks (two
  of them outlines on the banners, for its two empty seats) and the Watch's tower.
- **What a piece costs** at medium effort, of the five-hour allowance: an animated creature about 10%
  and 4 to 6% for a second version; a set of props 4 to 7% and 1 to 5% for fixes. Thrifty briefs
  (no frame sequences, few renders) cut the wolf's 31% to this.
- Next: 10, the boar, once the allowance is back.

## The evening: pieces 10 to 14

Made and ticked: the boar (10), the bat (11), the gnolls (12) and the giant spider (13). Each was measured here from its
export (triangles, bones, planted feet, the lowest point and the seam of every clip, and how far any skin stretches) and
looked at in Godot. What went back once: the boar's legs (painted like a leopard), the bat's shoulders (ending beside the
body), the gnolls' death (folded into a ball, neck wrung). The spider passed as first made.

**The zombies (14) are not ticked.** Version 2 of the barrow warrior is right. The plagued one needs his skin repainted
(white as china) and both need their hands redone; the brief is written and runs when the allowance window resets. The
first version's faces were masks; building both heads on the skeleton's skull fixed that, so later people and undead
start from a skull too.

Allowance at 21:40: 78% of the five-hour window, 49% of the week (it resets on the 24th). Some of the week is kept for
the zone rework the user wants next week.

## The night of 2026-12-19: pieces 14 to 19

Made and ticked: the zombies (14, third version), the snakes (15, first version), the bears (16, second), the shades and
the wraith (17, second) and the Bone Colossus (18, first version, the best piece so far). **Rotfang (19) is not
ticked**: shape, limp and death are right; the collar, feet, scars, fang, eyes and mane go back once (the brief is
written). Sable (20) has her brief written too.

What went back, as a lesson for later briefs: saying "muted" is not enough for cloth and undead, the first shades came
out as purple and green comic villains; name the colours. Say how things hang, join and end (shoulders, collars, dead
legs), since those are what a first version gets wrong most often.

Allowance at 02:45: 80% of the window (resets 06:52), 62% of the week. The night stops at 65% of the week, to keep the
rest for the zone rework.

**The morning, 07:10:** Rotfang (19, second version) and Sable the Dark (20, first version) made and ticked: 20 of 67.
Astra is at 65% of the week and stops here until the user has said what the zone rework should be, or the week resets
on the 24th at 16:41. Next on the list: Greth (21, on the gnoll's rig), the Ancient Crawler (22, on the spider's) and the
Undying (23, on the zombie's). After those come the townspeople (24 on), which are started with the user.
