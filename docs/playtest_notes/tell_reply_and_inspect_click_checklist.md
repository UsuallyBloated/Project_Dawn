# Tell Reply, TAB Cycling and Right-Click Inspect Playtest Checklist — 2026-10-02

> **Triage 2026-12-12 (the door plan).** 4 open rows retired below, each with its reason. Every row still open is in `door_master_checklist.md` under the tag TR.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

Three small chat and mouse additions, all client-only: `/r` answers the last person who sent
you a tell, TAB in the chat line walks everyone who has sent you one this session, and a
right-click on another player opens the inspect window. **Needs a fresh client export; the
server needs nothing** (the R720's current build already carries the inspect range gate).

> **Updated 2026-10-26 for the sticky chat channel** (`chat_channel_checklist.md`): a tell's
> name now lives in the line's channel label (`[Tell: B]`) instead of in the text, so the
> rows below expect `[Tell: B]` where they used to expect `/tell B ` on the line.

| Thing | Effect | Notes |
|---|---|---|
| `/r <message>` (or `/reply`) | Sends a tell to the most recent tell sender | "No one has sent you a tell yet." when nobody has. The recipient is whoever is newest when you press Enter (EQ's classic mis-tell); use bare `/r` or TAB to see the name first |
| `/r` alone | Switches the chat line to `[Tell: <name>]` | Open the line again, type the message, press Enter |
| TAB in the chat line | Empty line: `[Tell: <newest sender>]`. On a tell: next older sender, message kept | Leaves a Say line, plain text, and a message to someone outside the list alone; never drops focus out of the line |
| Right-click a player | Targets them and opens inspect | 20 m client range, 30 m server backstop |

Tip: this needs two accounts in the world (two-boxing works). Client state shows in the in-game
console (backtick). Tells that never arrive: grep `server.log` for `ChatMessage` and the
target name.

## Setup
- [-] Re-export Project_Dawn (confirm `[BuildStamp] stamped <sha>` in the export log) notes: triage 2026-12-12: RETIRED, a setup row for a build long since live; the door master sheet's setup names the build.
- [-] Two characters in the world, A and B, standing near each other. A third (C) helps §2 but is optional. notes: triage 2026-12-12: RETIRED, a setup row for a build long since live; the door master sheet's setup names the build.

## 1 — `/r` reply
- [ ] **On A, before anyone has sent a tell, type `/r hello`** → "No one has sent you a tell yet." and nothing is sent. notes:
- [ ] **B sends `/tell A hi`; on A type `/r hello back`** → A sees "You -> B: hello back"; B sees "A tells you, 'hello back'". notes:
- [ ] **On A type `/r` alone and press Enter** → nothing is sent and the line is now on `[Tell: B]`; press Enter, type a message, press Enter: B receives it. notes:
- [ ] **`/reply` works the same as `/r`** → same result as the two rows above. notes:

## 2 — TAB cycles the senders
- [ ] **With one sender (B), press Enter then TAB on the empty line** → the line becomes `[Tell: B]`, empty. notes:
- [ ] **With two senders (B, then C most recently), press Enter then TAB, TAB, TAB** → `[Tell: C]`, then `[Tell: B]`, then back to `[Tell: C]`. (Skip if no third character.) notes:
- [ ] **Type `/tell B where are you` and press TAB** → typing `/tell B ` already moved the line to `[Tell: B]`; TAB changes the name to the next sender and "where are you" stays. (With one sender the line simply stays as it is.) notes:
- [ ] **Type `/tell <someone who has never sent you a tell> hello` and press TAB** → nothing changes: a message written to someone else is never re-addressed. notes:
- [ ] **Type `/say hello` and press TAB** → typing `/say ` moved the line to `[Say]`; TAB changes nothing, and the chat line stays open and focused. notes:
- [ ] **With the chat line closed, press TAB** → still cycles enemy targets as before. notes:

## 3 — Right-click inspect
- [ ] **Right-click (tap) B from a few metres away** → B becomes the target and the inspect window opens showing B's worn gear. notes:
- [ ] **Right-click B from beyond 20 m** → B is targeted, no window, "You are too far away to inspect B." notes:
- [ ] **Hold right-click and drag starting on B** → the camera turns; no inspect window. notes:
- [ ] **With the cursor on B, press and hold right, then left (the both-buttons run), then release both without moving the mouse** → you run forward; no inspect window on release. (Same for an NPC or a corpse under the cursor: no dialogue, no loot window.) notes:
- [ ] **`/inspect` with B targeted** → still works exactly as before. notes:
- [ ] **Left-click B** → targets only, no window. notes:

## 4 — Chat tab memory
- [ ] **With two chat windows docked as tabs, click the second tab, then close the game with the window X (not /camp) and relaunch** → the second tab is the one showing. notes:

## 4b — The slash key (added 2026-11-18; needs the next export)
- [ ] **With the chat line closed, press `/`** → the chat line opens holding one `/`, the caret after it; type `loc` and Enter and `/loc` answers. notes:
- [ ] **With the chat line open, type `/`** → it is typed like any character; the line does not reset. notes:
- [ ] **Press Enter with the line closed** → it still opens empty. notes:
- [ ] **Options > Keybinds: try to bind any action to `/`** → refused, as Enter and Escape are. notes:
- [ ] **Click into another text field (the bank's coin amount) and type `/`** → it goes into that field; the chat line does not open. notes:

## 5 — Regression: nearby behavior unchanged
- [ ] **`/tell B hi` and `/t B hi`** → both still send; `/tell B` with no message puts the line on `[Tell: B]` and sends nothing (the sticky channel); a bare `/tell` prints the usage line. notes:
- [-] **Right-click an NPC, a corpse and a loot bag** → talk / loot exactly as before. notes: triage 2026-12-12: COVERED, pre_door_check_checklist.md rows 100 and 114 (2026-11-03): right-click talks and loots.
- [-] **Log out and in on the same client as a different character, then press Enter, TAB** → the line stays empty: the previous character's tell partners are gone. (Only reachable once a return-to-lobby flow exists; today a relaunch clears it anyway. Mark `[-]` if not testable.) notes: triage 2026-12-12: RETIRED for now: needs a return-to-lobby flow, which does not exist; the To-Do's camp and kick entry keeps it.

## Notes / observations
-
