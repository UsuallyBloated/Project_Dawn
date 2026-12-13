# Session 2026-12-12: The road to the door, January 15

The user, after another session's page showed the plan had run out on November 22: "Right now our
schedule has completely fallen off... We need to build the schedule for moving forward." Then:
"New door date Jan 15. I can run the checklists. I was waiting for some of the work to get done
because i knew it was going to require retesting... Please go through the checklists and retire
the rows already covered before laying out the weeks. Also please compare the checklists and
remove redundant work and combine like tasks." And: "While building the plan make sure the
research you did about Fable or Opus is included! Critical."

Docs and tooling only. No game code, no server change.

## 1. What was found

- The planner (`docs/schedule_detail.toml`) ended at the week of November 16; the door was paused
  on November 19 and nothing was planned after. About thirty sessions and six deploys since then
  ran without a plan.
- 63 checklists held 1,086 open rows, more than a hundred hours at six minutes a row.

## 2. The triage

Every open row was read against what has passed since and what later builds changed. A script in
the session's scratchpad applied the decisions; each retired row is marked `- [-]` in its own
sheet with `triage 2026-12-12: <reason>` after its `notes:`, and each sheet's top note says what
happened to it.

- **Retired** (about 210 rows): setup rows; rows only an old client could reach (every zip older
  than the current one is refused at login); rows whose characters were erased; rows a later
  build replaced (all of `remote_jump_checklist.md`, since the server simulates the jump from
  12-09; the obstacle and zone sheets' rows for the town before the rebuild; walking into crags,
  stood on since 12-11); rows already passed elsewhere (each reason cites the sheet and row:
  `bump_build_master_checklist.md`, `pre_door_check_checklist.md`, `equip_gates_and_fizzle_checklist.md`
  and others); rows the 2026-11-01 triage had retired in words but never marked; rows moved to
  `town_rebuild_checklist.md`, which covers them.
- **Combined:** what is left (381 rows) is compiled into `docs/playtest_notes/door_master_checklist.md`
  in sitting order, parts 0 and A to G. Rows that tested the same thing in two or three sheets are
  one row carrying every tag (`CODE.line`). The user fills only the master; Claude copies each mark
  back into the source rows, which stay the record the To-Do cites (the November master sheet's
  convention).
- **Left out of the master:** `town_rebuild_checklist.md` (the user is running it; part 0 is
  "finish it") and `public_hosting_checklist.md` (waits on the cutover, decision d3).

## 3. The plan

`docs/schedule_detail.toml` starts again on December 14. The October to November plan is kept as
`docs/schedule_detail_oct_nov_2026.toml` with its last generated pages beside it.

| Week | What |
|---|---|
| Dec 14 to 20 | Two answers (the freeze; hours a week). The redeploy of server `31b9238` and the zip `495dd42` (shipped by the terrain session the same day), after which nothing new lands before the door. The town sheet, parts A to C. |
| Dec 21 to 27 | Part D, part E's first half. Fable writes the tradeskills plan (no retesting cost). |
| Dec 28 to Jan 3 | Part E's second half, part G. Public hosting decided by the 28th. Fable writes the fetch-quest and NPC-give plan. |
| Jan 4 to 10 | The final zip (Jan 5) with the friends' network access and a login each; part F, two seats, on it. The Gnome animation in the zip only if the user says so by Jan 2. |
| Jan 11 to 17 | A fresh character's forty-five minutes on the friends' build (Jan 12); the door Thursday Jan 15. |

After the door, the build order with the model for each: loot tables (Opus), fetch quests and NPC
give (Fable plans, Opus builds), tradeskills (the same), the small server builds one at a time
(Opus), factions slice 2 (Fable), return to character select (Fable), the native inventory crash
(Fable, once reproduced), small items between (Opus). One build reaches the deploy branches at a
time and its sheet runs before the next lands.

## 4. Which Claude builds what

On the page as its own section and on every build row (`model`). From the claude-api reference's
price table (cached 2026-11-03): Fable 5.2 $8 in and $40 out per million tokens, Opus 5.5 $4 and
$20. Opus by default; Fable where a wrong first design costs a rebuild or opens an exploit; for the
largest jobs Fable writes the plan and Opus builds from it.

## 5. The generator

`tools/schedule_detail.py`:
- a row can name `sections` of its checklist (heading prefixes), so one master sheet spreads over
  several sittings, each with its own count;
- a checklist whose 12-12 triage note sends its open rows to a master sheet counts as scheduled
  when the master is;
- a row's `model` shows beside who does it, and the plan's `[[model]]` entries render as "Which
  Claude builds what";
- a two-seat heading covers the subsections under it;
- the verification debt counts every scheduled row once (it counted week 1 only), and the prose
  that named the spell batch and November 8 reads from the plan file.

Also: `docs/schedule.md` and `docs/schedule.html` carry the January 15 door; CLAUDE.md's plan
pointer names it and the master sheet.

## 6. Open, the user's

- d1, the freeze from the redeploy (recommended yes), and d2, hours a week (the plan assumes
  twelve to fifteen), both by Monday.
- d3, public hosting before the door (a friend runs Nord Meshnet), by December 28.
- d4, the Gnome animation in the door zip, by January 2.

## 7. The user's answers, the same evening

"2. ok 3. yes 4. yes, before door", and asked why the freeze (answered in chat; still open).
- Twelve to fifteen hours a week stands.
- **Public hosting before the door.** Added: the router checks (p0, week 2), an IPv6 decision
  (d5, by Dec 28; recommended IPv4-only), the host made ready (o2, Jan 2), the hosting branch
  merged forward and rehearsed with the backup folder shut and the minimum client raised (b7,
  Opus), and cutover day as the final build (o3, Jan 5: backup, migrations 0018 and 0019, the
  public .env with the rate limiter back on, the outside test before anyone is told). The
  friends get invite codes instead of Tailscale (p1); the public hosting sheet runs that week
  (v10).
- **The Gnome animation in the door zip** (b8): merged forward and checked by Jan 2, so part F's
  "seeing each other" rows play with it.
