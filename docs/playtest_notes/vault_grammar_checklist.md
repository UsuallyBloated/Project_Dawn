# The Vault in the Cursor Grammar — 2026-11-28

> **Triage 2026-12-12 (the door plan).** 3 open rows retired below, each with its reason. Every row still open is in `door_master_checklist.md` under the tag VG.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

The three asks from the held-item sheet (11-06), decided 11-09: **lift an item out of the vault
by hand**, **swap onto an occupied vault slot**, and **bags in the bank with what they hold**
(a banked bag's slots are the vault's extra room). A vault slot now behaves like a bag slot:
left-click lifts into an empty hand or places what you hold; right-click withdraws a stack or
opens a banked bag.

**Build prerequisite: both sides together.** The server from the merged `feat/vault-grammar`
(wire `PD_W0032`, migration `0020`) AND the export with the rebuilt `gdext_net.dll`. An older
client is refused at login ("this copy of the game is out of date": the server compiles in
a minimum client version of 0.3.0 since this bump), and this client cannot get into the
world on an older server (three never-used wire messages were removed in the same bump,
2026-11-29, so the two no longer agree about any message after the first few). Both halves are merged with the command
confirmations on `bump/dec` in both repos, so the one redeploy and the one export carry this
sheet and `command_confirm_checklist.md` together. One seat, plus a second character on the same account
for section 4.

**The pair (the December bump, 2026-11-30):** the R720 on `build="429f373"` and the zip
`ProjectDawn-alpha-05ccfdd.zip` (`/version` reads `05ccfdd`).

| Thing | Where to look | Notes |
|---|---|---|
| A click on a vault slot | journal: `bank move item ... to_cursor=true/false banked=N taken=N` | `banked` and `taken` count the stacks that crossed, a bag's contents included |
| A refused click | journal: `BankMoveItem refused ... error=` | the chat line is the refusal the player sees |
| Quick deposit and withdraw | journal: `bank store item`, `bank withdraw item` | unchanged lines |
| The ledger | `admin_report` | `bank_in` / `bank_out` rows, one per stack that crossed; the check card must read balanced |

## Setup
- [-] **(Operator) Redeploy from the merged branch**: `systemctl stop`, back up `world.db`, `cp`, `systemctl start`. Boot line reads the new `build=`, `dev_cmds=false` and `min_client=0.3.0`; the journal shows no migration error and `ledger check mismatches=0`. (A warning that `PROJECTDAWN_MIN_CLIENT_VERSION is below the minimum this build compiles in` means the host's `.env` still names an older version: harmless, and the line can come out.) notes: triage 2026-12-12: DONE, deployed 2026-11-30 14:09 UTC (the boot line is in the To-Do's vault entry).
- [-] **Launch the previous zip (`ade04e1`) and log in** → refused on the login screen: `Error (version_mismatch): this copy of the game is out of date (version 0.2.0; the server needs 0.3.0 or newer). Please get the newest build.` No character list. notes: triage 2026-12-12: RETIRED, an old-client row: an old launcher was refused with the line on 2026-11-30 (the To-Do), and the minimum is 0.5.1 now.
- [-] **(Operator) What was in a vault before the redeploy is still there** (migration 0020 rebuilds both vault tables): open the bank on a character that had banked items. notes: triage 2026-12-12: RETIRED, the boot after migration 0020 read ledger check mismatches=0 (the To-Do), the rehearsal kept the 24 vault rows, and the user (2026-12-12): these characters will all be erased.
- [ ] The new export (`/version`), a GM character beside Thalia Mourne with: two stacks of loaves (one small, one near 20), a sword, **two Small Pouches** (one holding a potion and a few loaves), and the starting kit's NO DROP shirt. notes:

> **Known gotcha:** a click on a vault slot while holding now puts the item in THAT slot. The old
> build put it wherever the server chose.

## 1 — Lift and place
- [ ] **Bank a stack of loaves (right-click it in your bags), then left-click it in the vault with an empty hand** → the loaves ride the cursor and the vault slot empties. notes:
- [ ] **Click an empty vault slot (pick one in the middle)** → the loaves land in exactly that slot; the hand is empty. notes:
- [ ] **Lift them again and click a slot in your bags** → they go to the bags, as from any slot. notes:
- [ ] **Left-click an empty vault slot with an empty hand** → nothing happens, no chat line. notes:
- [ ] **Double-click a vault item (two quick clicks)** → it lifts once; no refusal line appears. notes:
- [ ] **Right-click a vault stack** → it withdraws to the bags as before. notes:
- [ ] **Right-click a stack in your bags with the bank open** → it deposits as before. notes:

## 2 — Merge and swap
- [ ] **Hold the small stack of loaves, click the vault slot holding the larger stack** → the vault stack fills to 20 and the rest stays in your hand. notes:
- [ ] **Hold the sword, click a vault slot holding loaves** → they swap: the loaves are in your hand, the sword in that slot. notes:
- [ ] **Swap them back** → as before; nothing lost, nothing doubled. notes:
- [ ] **The same swap on a shared-vault slot** → the same. notes:

## 3 — Bags in the bank
- [ ] **Lift the pouch that holds things and click an empty vault slot** → the pouch is in the vault; your carried weight drops by the pouch and everything in it. notes:
- [ ] **Right-click the banked pouch** → a window "Small Pouch (vault)" opens beside the bank, showing the potion and the loaves; the pouch's slot gets a brass border. notes:
- [ ] **Left-click the potion inside it, then click another slot inside it** → it lifts, then lands in that inner slot. notes:
- [ ] **Right-click the loaves inside it** → they come back to your bags. notes:
- [ ] **Fill the vault's own ten slots, then right-click one more stack in your bags** → it goes INSIDE the banked pouch (its slots are the vault's room). With the pouch full too: "Your bank vault is full." notes:
- [ ] **Hold the second pouch and click a slot inside the banked pouch** → "A bag cannot go inside a bag."; the pouch stays in your hand. notes:
- [ ] **Hold the second pouch (put something in it first) and click the banked pouch's vault slot** → the two pouches swap, each keeping its own contents. notes:
- [ ] **Right-click a banked pouch's slot while its window is open** → the window closes; right-click again → it opens. Close the bank → its bag windows close with it. notes:
- [ ] **Right-click a pouch in your BAGS with the bank open** → it opens (it is not deposited). notes:
- [ ] **Left-click the banked pouch with an empty hand** → the pouch rides the cursor, its window closes, the vault slot is empty; your weight goes back up. Place it in your bags and open it → everything is still inside. notes:
- [ ] **Bank a pouch with things in it, `/camp` out and log back in** → the pouch and what it holds are still in the vault. notes:

## 4 — The shared vault and NO DROP
- [ ] **Hold the NO DROP shirt and click a shared-vault slot** → "That item is NO DROP: it cannot leave you." and nothing is sent (no journal line). notes:
- [ ] **Put the shirt in a pouch, lift the pouch, click a shared-vault slot** → the same line; the pouch stays in your hand. notes:
- [ ] **The same pouch onto a personal-vault slot** → it goes in. notes:
- [ ] **A pouch holding only loaves onto a shared-vault slot, then log in another character on the same account** → the pouch and its loaves are in that character's shared vault, and come out. notes:

## 5 — Gates
- [ ] **Walk out of the banker's reach with the window open and click a vault item** → "There is no banker near you."; nothing moves. notes:
- [ ] **Test Panel, Trigger Death beside the banker, then click a vault item** → "You cannot do that while dead." (once); nothing moves. notes:
- [ ] **Lift a pouch with things in it out of the vault and die holding it** → the pouch and its contents are on your corpse (loot them back); the vault no longer has them. notes:
- [ ] **Hold an item and click the background of a banked bag's window** → nothing drops on the ground and nothing reaches the window underneath. notes:

## 6 — Durability
- [ ] **Bank a pouch with things in it, log out, then (operator) `sudo systemctl restart projectdawn`** → after the relog it is all there. notes:
- [ ] **`admin_report` after the sitting** → `bank_in` and `bank_out` rows for the clicks (a banked pouch shows a row for the pouch and one for each stack inside it), the check card balanced. notes:

## 7 — Regression
- [ ] **Right-click a vault stack while holding something** → it still withdraws to your bags; what you hold stays in your hand. notes:
- [ ] **The Coins tab: deposit, withdraw, exchange** → as before. notes:
- [ ] **Sell from the hand at Brom; trade a stack with a partner** → as before. notes:
- [ ] **Lift, place and swap in the inventory and a carried pouch; drop on the ground; destroy in the trash slot** → as before. notes:
- [ ] **The journal after the sitting** → no `error` line, no `bank deposit placed less than it sized`. notes:

## Notes / observations
-
