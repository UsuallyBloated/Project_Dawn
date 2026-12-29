# 2026-12-29: is anything slipping through the cracks?

User: "Please keep the list posted as work that needs to get done. We have gotten more work done and i would
like you to make sure nothing is slipping through the cracks. I would like to ensure the work is being
documented, and the work is being applied." Read: every branch and worktree in both repos, the session notes
since December 17, the plan, the must-play sheet, the design notes and the sheets. No game code changed.

## Where the work is

| Where | What |
|---|---|
| Live on the R720 | server `d6296e2`, zip `4aa36ce` |
| Merged and pushed, waiting on a redeploy | creatures make room (server `c7bed94`) |
| Merged and pushed, waiting on the January 5 zip | lamplight behind walls (client `833708d`) |
| Finished on a side branch, waiting on the user | indoor characters no longer blue (`feat/room-shade`, client `e2c27ce`) |
| Being built | creatures that help their own kind (committed) and the route map (not committed yet), `feat/mob-navigation` |
| Waiting on purpose | public hosting (January 5); the portal pit and the town without its floating keep (Astra's stone) |

Every other feature branch is wholly in the deploy branches. `feat/sky` and `feat/facing` show commits of
their own, but merging them would change nothing (tried): the sky's window fix reached the game another way.
Both hosting branches still merge with no conflict (tried the same day). Four branches exist on this PC
only: `feat/room-shade`, `feat/mob-navigation`, `feat/portal-pit` and `feat/sky`.

## What had slipped, and where it went

1. **The plan for server-side tradeskills was never written.** The schedule had it in the week of December
   21, and the after-the-door list spoke of it as done. Planned again for the week of January 4 (b3).
2. **Six gaps found by the vehicles merge readers** sat inside the vehicles entry. They have an entry of
   their own under Security / exploits.
3. **The lighting research was not in git**, though two committed files pointed at it, and its five answered
   calls had no To-Do entry. Both done.
4. **Lamplight behind walls was not in the plan or on the must-play sheet.** Both done (b19).
5. **Public hosting has to take the deploy branch in again before January 5.** It had no row; it has one (b20).
6. **The systems overview had nothing on December's systems**, since a system is written up when its sheet
   passes and the sheets wait. A table at its top now says where each is described.
7. Small: ten tools were missing from the command reference; the autoload table was two short; the To-Do
   still said the riding pose waits (it has been wired since the vehicles shipped).

## Left

- `coldrun_and_great_tor_checklist.md` names places the valley replaced; its 24 open rows cannot be played.
- The Trello board is not synced: its token has expired and needs the user.
- `CLAUDE.md` is about 750 KB, nearly all of it the To-Do's history, and every session reads it whole. Moving
  finished history out to its own files would make every session cheaper. Not done: the user's call.
