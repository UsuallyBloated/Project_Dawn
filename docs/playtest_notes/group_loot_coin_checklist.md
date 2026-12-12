# Group Loot Rights & Coin Drops Playtest Checklist — 2026-06-15

> **Triage 2026-10-12** (the planner's week-5 chore, done early): the Drop-cell rows superseded (the Drop cell was removed outright, cursor_slice15_checklist.md 14 of 14); the miss-message and /autosplit rows worth a two-seat re-run (CLAUDE.md "Loot rights odds and ends (b)").
> Rows flipped to `[-]` below carry the verdict and the reason after their `notes:`; the
> rows still open are the re-run: 161, 162, 163, 166, 167, 168, 169 (line numbers as of the triage).

> **Triage 2026-11-01: re-run, two seats.** Still open: row 165 (a PvP miss reads "B misses you.") and rows 170 to 173 (the `/autosplit` notices; To-Do "Loot rights odds and ends" (b)); planner row v51. Row 166 is stale: mobs never miss on the server (`entity.rs` `AiEvents` carries only a hit; the mob path fans Hit or Evade). Row 167 is covered by `client_authority_fixes_checklist.md` row 41.

> **Triage 2026-12-12 (the door plan).** 2 open rows retired below, each with its reason. Every row still open is in `door_master_checklist.md` under the tag GO.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

Coins now drop from mobs and corpses have loot rights: a kill belongs to the killer's
group, coin auto-distributes (or not) by mode, and Round Robin rotates item turns.
This verifies the whole feature two-client. **Design:** `docs/design/group_loot_and_coin.md`.

> **BUILD PREREQUISITE — this is a PD_W0014 wire break.** Both the **server** and the
> **client** must be rebuilt from the loot-rights commits, *and* the GDExtension DLL
> must be regenerated: `addons/gdext_net/build.ps1`. A mismatched client/server pair is
> rejected at connect with a clean version error (not corruption) — if you can't
> connect, you're running a stale half. Server run: `$env:PD_DEV_CMDS=1; cargo run -p
> projectdawn-server` (dev cmds only needed for the Test Panel money/spawn buttons; coin
> now drops on its own).

| Thing | Value / how | Notes |
|---|---|---|
| Coin by mob tier | wildlife **0** · low humanoid 5–50c · mid 50–300c (+occasional silver) · named 1–20s (+occ. gold) · boss 1–10g (+rare plat) | tier ≈ mob level; beasts (wolf/rat/bear/spider/snake/bat/boar) drop **none** |
| Coin split range | **30 m** from the corpse | members further out (e.g. back in town) get nothing |
| `/autosplit on\|off` | per-player; off = coin you loot stays with you | default **on** |
| `/loot rr\|ffa` | leader-only; bare `/loot` reports the mode | default **Round Robin**; shown in group panel header `[RR]`/`[FFA]` |
| Corpse coin | gold "Coins: …" row at the top of the loot window | informational; looting any item / Take All auto-credits it |

Diagnostics: in-game console (backtick or `/console`); `server.log` anchors to grep —
`"coin looted"`, `"loot rejected"`, `"group loot mode set"`, `"kill credit granted"`.
Wallet readout: inventory window line + character-window Weight row.

## Setup
- [x] Rebuild server (release) from the loot-rights commits; run with `PD_DEV_CMDS=1`.
- [x] Rebuild the gdext DLL (`addons/gdext_net/build.ps1`) and re-export/reload the client.
- [x] **Two** clients (A, B) logged in via launcher to the same shard/zone.
- [x] Pick a **humanoid** camp for coin (gnolls / bandits / skeletons). Wildlife is a
      coin-free control case.

> **Known gotcha:** wolves/rats/bears/etc. drop **0 coin by design** — don't read that
> as a bug. Kill humanoids/undead to see coin. And if A can't connect at all, the DLL
> wasn't rebuilt (stale PD_W0013).

## 1 — Solo coin drop + corpse display
- [x] **A (ungrouped) kills a humanoid** → a loot bag spawns. notes:
- [x] **A opens the corpse** → a gold "Coins: …" row sits above any item rows. notes:
- [x] **A clicks Take All (or any item)** → wallet rises by the shown coin; combat log /
      inventory wallet line updates. notes:
- [x] **A kills a wolf (wildlife)** → no coin row (items only, or an empty/quick bag). notes: Tested on "a plague rat", appears to work as intended.
- [x] **A re-opens a looted corpse** → coin row is gone (coin already taken). notes: Not sure how to accomplish this.  "Take All" must be clicked to remove the coin from the corpse, thus leaving the body with no items remaining.

## 2 — Ownership: strangers locked out (the security core)
- [x] **A kills a humanoid; B is NOT grouped with A.** B walks onto the corpse and tries
      to loot → B is refused with **"That isn't your loot."** in B's combat log; B gets
      no items, no coin. notes:
- [x] **A loots normally** → A gets it (ownership didn't block the owner). notes:
- [-] **A drops an item on the ground** (DropItem) → B *can* pick it up (dropped items
      are public, unchanged). notes: We haven't built the ability for a player to drop an item on the ground yet.

## 3 — Group coin auto-split by proximity (Round Robin default)
- [x] **A invites B; B accepts.** Group panel header shows `[RR]`. notes:
- [x] **Both within ~30 m, A kills a humanoid and loots** → the coin splits **evenly**
      between A and B (each wallet rises ~half; odd copper to the looter A). notes:
- [x] **B walks back to town / >30 m away, A kills + loots** → **only A** gets coin; B's
      wallet unchanged (B was out of range). notes:
- [x] **(If a 3rd+ member is available)** all-present kill splits N ways evenly. notes:
- [x] `server.log` shows `coin looted` with `recipients=` matching who was in range. notes:

## 4 — Per-player /autosplit
- [x] **A types `/autosplit off`** → log echoes "Auto-split loot: off". notes: When a group member changes the loot-status all group members should see the "Auto-split loot: off" message.
- [x] **A (autosplit off) loots a humanoid in the group, B nearby** → **A keeps all the
      coin**; B gets none. notes:
- [x] **A types `/autosplit on`, loots again** → coin splits with B again. notes:
- [x] **(Monk angle)** with the *looter's* autosplit off, a member who wants no coin
      simply isn't the looter and receives nothing — confirm coin concentrates on the
      looter. notes:

## 5 — Round Robin item turns (per corpse)
- [x] **RR mode, A & B grouped & nearby. A kills two humanoids.** First corpse: only the
      rotation's member may take items; the other gets **"Not your turn to loot."** notes:
- [x] **Second corpse goes to the other member** (the turn advanced). notes:
- [x] **The off-turn member's click pays out nothing** — no items AND no coin (the turn
      gate is checked before coin). notes:
- [x] **Coin still splits** to both nearby members when the rightful looter loots,
      regardless of whose item-turn it is. notes:

## 6 — Free-for-all (master looter)
- [x] **Leader sets `/loot ffa`** → log "Loot mode set to Free-for-all"; panel header
      flips to `[FFA]`; B sees the header change too. notes:
- [x] **In FFA, either member can loot any corpse's items** (no turn refusal). notes:
- [x] **In FFA, coin goes entirely to the looter** (the master looter pools it), not
      split. notes: Free for all should still follow the /autosplit settings, but group members can loot as frequently as they want.  This is helpful in areas where a groups members have no interest in the loot that is being dropped.
- [x] **Non-leader B types `/loot ffa`** → refused: "Only the group leader can set the
      loot mode." notes:

## 7 — Loot-mode visibility & control
- [x] **Bare `/loot`** → reports the current mode in the combat log. notes:
- [x] **Switching mode re-renders the group panel header for ALL members** (server
      re-fans the roster). notes:
- [x] **A new member who joins mid-session** sees the correct current mode in their
      panel immediately (roster carries it). notes:

## 8 — Regression: nothing nearby broke
- [x] **Group invite / accept / leave / kick / leadership pass** all still work; rosters
      update (now with the `[RR]`/`[FFA]` tag). notes: Leadership pass is not working.  When A right clicks on B in the group window, then selects "Pass Leadership", A no longer sees "GROUP (Leader)[RR]" and sees "GROUP [RR]" instead.  After Player A uses the "Pass Leadership" button on Player B, Player B does not see "GROUP (Leader)[RR]" and never recieves leadership.  If Player C leaves the group after Player A has passed the group to Player B, Player A becomes leader again upon Player C leaving the group.

- [x] **Solo (ungrouped) play**: kills are yours, coin all yours, items all yours. notes:
- [x] **Currency/encumbrance UI** unchanged: inventory wallet line, character Weight row,
      `/pvp` still works. notes: In regards to /pvp, this is not regression,  I noticed that when Player B attacks Player A, Player A does not see when Player B misses Player A.  Player A should see incoming misses, as it helps the player be more aware.
- [x] **Item loot itself** (picking up gear into bags) works as before. notes:
- [x] **Save → quit → reload** → coin balance persisted (server checkpoint). notes:

## Notes / observations
- Awesome work, we are making great progress.  Stay frosty.

---

## Round 2 — triage of the first pass (2026-06-15)

Whole feature passed two-client; coin drops, ownership lockout, 30 m split (incl. the
in-town exclusion), `/autosplit`, RR turns, FFA, mode visibility, reject messages, and
save/reload all verified. Findings:

**Fixed:**
- **FFA coin now follows `/autosplit`** (6.3) — loot *mode* governs only item turns; coin
  distribution is determined solely by the looter's `/autosplit` (split if on, looter
  keeps if off) in both RR and FFA. Master-looter = FFA + autosplit off. Server
  `a96d033`, design doc `397d93d`.
- **Pass Leadership** (8.1) — was local-only in launcher mode (no server handler); the
  next roster fan snapped leadership back. Now a server-authoritative `PassLeadership`
  handoff (validates current-leader → member, re-fans the roster). Server `381acc0`,
  client `10a0674`. *(Pre-existing bug, now load-bearing since leadership gates `/loot`.)*

**Deferred (logged) — all three shipped 2026-06-16 (see "Round 2 — Deferred" below):**
- **`/autosplit` group visibility** (4.1) — ✅ server→group `GroupNotice` fan; group-mates
  now see "X set auto-split on/off". (PD_W0014 wire add + DLL rebuild.)
- **Incoming-miss visibility in PvP** (8.3) — ✅ defender now logs "X misses you"
  (client-only; the server already fanned the Miss).
- **Drop item to ground** (2.3) — ✅ Drop cell + drag-out-to-world gesture; server
  `DropItem` extended to bag slots. (Client UI + server-only; no wire change.)

**Non-issues (working as intended):**
- **Re-open looted corpse** (1.5) — Take All empties the bag, which then despawns, so
  there's nothing to re-open. (Take a single item instead and the coin still auto-credits
  on that first loot; the awkward wording was mine.)
- **Plague rat = no coin** (1.4) — correct; rats are wildlife (0 coin by design).

---

## Round 2 — Deferred follow-ups (2026-06-16)

The three Round-2 deferrals, now built. **Build prerequisite:** Task 3 is a PD_W0014 wire
add — rebuild the gdext DLL (`addons/gdext_net/build.ps1`) **and** the server, or you'll be
rejected at connect (clean version error). Two clients (A, B), launcher mode, same zone.
server.log anchors: `"DropItem spawned loot bag"`, `"DropItem rejected"`, `"autosplit toggled"`.

### 1. Drop item to ground (Task 1 — playtest 2.3)
- [-] **A drags a stack from a base slot onto the Drop (⬇) cell, confirms** → a loot bag appears at A's feet; the source slot empties (server `InventoryDelta`). notes: triage 2026-10-12: SUPERSEDED, the inventory Drop cell no longer exists; cursor_slice15_checklist.md passed 14 of 14.
- [-] **A drags a base item out of the inventory window onto the 3D world, confirms** → same result (bag at feet, slot empties). notes: triage 2026-10-12: SUPERSEDED, the inventory Drop cell no longer exists; cursor_slice15_checklist.md passed 14 of 14.
- [-] **A drags an item from *inside a bag* onto the Drop cell (or out to world), confirms** → bag spawns, the bag's inner slot empties (server now honors `bag_<i>` drops). notes: triage 2026-10-12: SUPERSEDED, the inventory Drop cell no longer exists; cursor_slice15_checklist.md passed 14 of 14.
- [-] **B walks over the dropped bag and loots it** → B picks it up freely (public bag, no owner). notes: triage 2026-10-12: SUPERSEDED, the inventory Drop cell no longer exists; cursor_slice15_checklist.md passed 14 of 14.
- [-] **A cancels the drop-confirm dialog** → item snaps back to its source slot; nothing dropped. notes: triage 2026-10-12: SUPERSEDED, the inventory Drop cell no longer exists; cursor_slice15_checklist.md passed 14 of 14.
- [-] **A releases a drag over the window's own chrome (header / wallet line), or over another panel (vendor / loot / character window / hotbar)** → snaps back, no drop prompt. notes: triage 2026-10-12: SUPERSEDED, the inventory Drop cell no longer exists; cursor_slice15_checklist.md passed 14 of 14.
- [-] **A tries to drop a bag that still has items inside** → rejected (must empty the bag first); the bag stays in the slot. notes: triage 2026-10-12: SUPERSEDED, the inventory Drop cell no longer exists; cursor_slice15_checklist.md passed 14 of 14.

### 2. Defender sees incoming misses (Task 2 — playtest 8.3)
- [ ] **B attacks A (both `/pvp` on) and the swing misses (e.g. B steps out of range)** → A's combat log shows "B misses you." notes:
- [-] **An enemy mob misses A** → A's log shows "<Mob> misses you." (incoming PvE miss reads the same). notes: triage 2026-12-12: RETIRED by the 2026-11-01 triage: mobs never miss on the server (entity.rs fans a Hit or an Evade).
- [-] **A attacks a target and misses** → A's own outgoing miss feedback is unchanged (no regression). notes: triage 2026-12-12: COVERED, client_authority_fixes_checklist.md row 41 (the 2026-11-01 triage).

### 3. /autosplit toggle notifies the group (Task 3 — playtest 4.1)
- [ ] **A and B grouped; A types `/autosplit off`** → B sees "A set auto-split off."; A sees only their local "Auto-split loot: off" echo (no double-log for A). notes:
- [ ] **A types `/autosplit on`** → B sees "A set auto-split on." notes:
- [ ] **A re-sends the value it's already set to (no change)** → no group notice fans to B (A still gets the local echo). notes:
- [ ] **A, ungrouped, toggles `/autosplit`** → only A's local echo; no notice fans anywhere. notes:
