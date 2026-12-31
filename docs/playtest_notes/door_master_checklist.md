# Door Master Checklist — the road to January 15
> **Not the sheet to play before the door (2026-12-28).** The user cut testing to `door_must_play_checklist.md`, 62 rows. This one waits until after the door, and its line numbers must not move: the short sheet names its rows by line.
Every checklist row still worth playing before the friends' evening, compiled into one sheet in
sitting order. Written 2026-12-12 from the triage of 63 sheets and 1,086 open rows: the rows a
build had already passed, a later build had made obsolete, or that only set up a build long since
live are marked `[-]` in their own sheets with the reason (each sheet's top note says how many).
What is left is here, and rows that tested the same thing in two or three sheets are one row with
every tag.

**Fill this sheet only.** Each row's tag names the row it stands for, as `CODE.line` (the table
below says which sheet each code is). When this sheet comes back, Claude copies every mark into
the source sheets, which stay the record the To-Do cites. Mark `[x]` pass, `[-]` blocked or
skipped, and write what happened after `notes:`. A row with several checks passes only if all of
them do; say which one failed.

**Not in this sheet:** `town_rebuild_checklist.md` (you are running it now: finish it as part 0),
and `public_hosting_checklist.md` (it waits on the cutover, which is not on the road to the door).

**The zone changed under this sheet (2026-12-17 and 2026-12-22).** The town moved to Coldrun on the
coast, and then everything round it became the valley (`docs/design/valley.md`). So these cannot be
run as written, and `coldrun_town_checklist.md`, `valley_checklist.md`, `camps_checklist.md` and
`harbour_pieces_checklist.md` stand in for them: part 0, E3, E8 and E10. Rows elsewhere in part E
that name an old place (Scar Tarn, the Greywood, a lookout tor, the ridge) want any place of the same
kind: a tarn, the pinewoods, a great rock, a hillside. Windows are the new ones
(`ui_rime_checklist.md`). The build to play on is the newest deploy line in the To-Do, not the one
below.

**The build:** the R720 on server `30c4783` (the coast, live since December 16 18:52 UTC) and
the zip `13d83f0` (the coast and the new water ripples; `25ada02` still logs in but draws the old
ripples). The build was frozen on December 12, and two zone changes landed since on purpose: the
river through the town (December 15) and the coast and open sea (December 16), so every part
from A on is played on the coast build and part 0 is runnable now. From here nothing new lands
but fixes these rows find, so no row is played twice. Two pieces land on purpose with the final
zip on January 5, before part F (the user, 2026-12-12): public hosting (login over TLS with
invite codes, no Tailscale) and the Gnome animation, so part F's "seeing each other" rows are
played with it. The Gnome animation was merged early, on December 16 (the user: "merge it into
the deploy branch"; client only), so any zip exported from then on carries it.

| Code | Sheet | Code | Sheet |
|---|---|---|---|
| AS | `active_skills_checklist.md` | IR | `inspect_range_gm_audit_ban_checklist.md` |
| BG | `bagspace_groupbars_checklist.md` | IC | `interrupt_charge_checklist.md` |
| BK | `banker_slice1_checklist.md` | NP | `nameplates_through_walls_checklist.md` |
| BD | `bard_songs_checklist.md` | OB | `obstacle_collision_checklist.md` |
| BI | `bind_and_gate_checklist.md` | PR | `pose_relay_checklist.md` |
| CH | `cast_hardening_checklist.md` | PD | `pre_door_check_checklist.md` |
| CR | `charm_retarget_checklist.md` | RG | `regen_model_checklist.md` |
| CN | `charm_return_checklist.md` | RC | `relogin_countdown_checklist.md` |
| CW | `chat_wrap_and_pet_buttons_checklist.md` | RS | `res_sickness_checklist.md` |
| CA | `client_authority_fixes_checklist.md` | SM | `scenery_models_checklist.md` |
| CC | `command_confirm_checklist.md` | SC | `seated_combat_checklist.md` |
| DT | `damage_over_time_checklist.md` | SR | `small_rules_checklist.md` |
| DA | `despawn_all_enemies_checklist.md` | SD | `spell_drift_life_drain_dark_shroud_checklist.md` |
| DP | `dev_panel_modernization_checklist.md` | ST | `standing_on_scenery_checklist.md` |
| EQ | `eq_parity_checklist.md` | SF | `summon_food_checklist.md` |
| FA | `factions_checklist.md` | SA | `swimming_air_checklist.md` |
| FD | `fall_damage_by_height_checklist.md` | TR | `tell_reply_and_inspect_click_checklist.md` |
| FW | `food_and_water_checklist.md` | TS | `terrain_and_swimming_checklist.md` |
| GC | `global_cooldown_checklist.md` | T6 | `track_6_post_fix_checklist.md` |
| GF | `gm_flight_checklist.md` | VG | `vault_grammar_checklist.md` |
| GL | `group_levels_checklist.md` | WW | `wandering_wildlife_checklist.md` |
| GO | `group_loot_coin_checklist.md` | WC | `window_click_blocking_checklist.md` |
| HL | `haste_limiter_and_cast_relay_checklist.md` | XP | `xp_eligibility_and_pet_levels_checklist.md` |
| HW | `hunger_window_checklist.md` | Z4 | `zone_4km_checklist.md` |
| CG | `coldrun_and_great_tor_checklist.md` | CO | `coast_and_ocean_checklist.md` |

## The sittings

| Part | Seats | What | Rows | About |
|---|---|---|---|---|
| 0 | one, then two | Finish `town_rebuild_checklist.md` | 12 | 1.5 h |
| A | one | Setup | 5 | 0.25 h |
| B | one, GM | Town: windows, chat, the bank and vault, food and water | 52 | 5 h |
| C | one, GM | Casters: the numbers, the cast rules, DoTs, Bind and Gate, Summon Food, pets and charm, factions | 74 | 8 h |
| D | one, GM | Melee, skills, songs, bows and items | 45 | 4.5 h |
| E | one, GM | The world: falls, flight, cliffs, water, Enduring Breath, standing on things, scenery, wildlife, the zone, the Coldrun, the bridges, the Great Tor, the coast and the open sea | 184 | 17.5 h |
| F | two (three for one row) | Groups, tells, PvP, combat together, seeing each other | 80 | 8 h |
| G | operator | The tools, restarts, the record and the journals | 22 | 2 h |

Six minutes a row is the plan's standing estimate; these rows are denser than most, so the hours
above allow a little more. A part can stop and resume; parts B to D can run in any order. The river and the coast are both live,
so part 0 and part E wait on nothing.

## What to bring

| Need | For |
|---|---|
| A GM account (Test Panel: Level Up, Fling, Spawn, Trigger Death, Full Heal, `/give`, the faction sliders) | parts B to E, and one seat of F |
| A plain (never GM) second account | part F's plain-account rows |
| Characters made fresh and levelled with the Test Panel: Human Warrior, Human Wizard, Cleric (1, 8, 20), Magician (1, 8, 16), Enchanter (1, 16), Druid (6, 12, 16), Shaman (4, 20), Necromancer (10, 20), Bard (1, 10, 14, 50), Rogue, Paladin (20), Shadow Knight (20), Monk, Beast Master, Ranger, Blood Mage (6), a Halfling, a Kel`varath | the rows that name them; mark `[-]` for any you skip |
| Bread and water, a few stacks of loaves (one near 20), a sword, two Small Pouches, Flamebrand, a Hunter's Shortbow and twenty arrows, the Hunter's Medal | parts B and D (`/give` on the GM) |
| SSH to the R720, and someone to set a character's hunger and thirst counters in `world.db` | part B's food rows, part G |

---

## Part 0 — Finish the town sheet

- [ ] **The rows still open in `town_rebuild_checklist.md`**, in that sheet → marked there.
  The river through the town is live (December 15); the sheet was revised for it on 2026-12-14. Several rows below that tested the same thing were
  moved to it (each says so in its own sheet). notes:

## Part A — Setup

- [ ] **The R720's boot line** (`journalctl -u projectdawn -n 40`) → `build="30c4783"` or later,
  `min_client=0.7.0`, `dev_cmds=false`, `roamers=on`, `terrain=400x400 cells of 10 m, floor -60,
  hash df745666aac0`, `obstacles=44308 prisms (31040 walk, 32248 sight), hash d873ae0a3e32`, then
  the `water` line ending `rivers=6 (..., the Mere Outflow) seas=1 (the Sundered Bay)` and the
  `wandering wildlife` line; no migration error; `ledger check mismatches=0`. CO.28 notes:
- [ ] **Every seat on the newest zip, `13d83f0`** (`/version` matches the login screen, no
  `-debug`) → the town and everything you knew are where they were. CO.32 notes:
- [ ] **Launch the previous zip (`6d5fabb`) and log in** → refused on the login screen with the
  out-of-date line (0.6.0 against 0.7.0). CO.33 notes:
- [ ] **Note the start time** of each sitting for the journal rows in part G. notes:
- [ ] **Open the console (backtick) at the start of each sitting** → a `ZoneFlora` line with
  about 16,500 things; no red line. Keep it in mind for the part's last row. SM.38 notes:

## Part B — One seat in town

These rows are about windows, the bank and food, not the town's layout, so they run before the
river. If a row sends you somewhere the river later moves, the row still holds; only the walk changes.

### B1. Windows and chat

- [ ] **Fight until long combat lines arrive; drag the chat window narrower, then wider; change
  the chat font size** → every line wraps inside the window, re-wraps both ways, stays at the
  bottom, and re-flows at the new size. CW.15 CW.16 CW.17 notes:
- [ ] **With the chat line closed, press `/`** → it opens holding one `/` with the caret after it;
  type `loc`, Enter, and `/loc` answers. TR.55 notes:
- [ ] **With the line open, type `/`; with it closed, press Enter** → the `/` is typed like any
  character; Enter opens an empty line. TR.56 TR.57 notes:
- [ ] **Options > Keybinds: bind an action to `/`; then click the bank's coin field and type
  `/`** → the bind is refused, as Enter and Escape are; the `/` goes into the coin field and the
  chat line does not open. TR.58 TR.59 notes:
- [ ] **Two chat windows docked as tabs, click the second, close the game with the window X,
  relaunch** → the second tab is the one showing. TR.52 notes:
- [ ] **Two chat windows overlapping; click each** → the clicked one comes to the front. WC.60
  notes:
- [ ] **Open the quest journal, then right-click Thalia; click the bank's Items tab, cells and
  bare background where the journal is underneath** → the bank opens on top and only it reacts;
  the journal never changes, scrolls or closes. WC.36 WC.37 notes:
- [ ] **Click a part of the journal still showing, then a quest line or button inside it** →
  the journal comes to the front either way. WC.38 WC.39 notes:
- [ ] **The spell book and the bank overlapping; click back and forth** → the one clicked last is
  on top and takes the clicks. WC.40 notes:
- [ ] **Open a bag, then the bank over it; click the bank where a bag cell is underneath, then the
  bag's visible edge** → the bag ignores the first; the second brings it to the front. WC.43
  WC.44 notes:
- [ ] **With the bank open, destroy an item from a bag (the Trash cell); then close the inventory**
  → the confirm appears centred, Yes and No work, the bank under it does not react; the bags
  close with the inventory. WC.45 WC.46 notes:
- [ ] **With the bank open, click the ground beside it; then hold an item and click the bank's
  background** → the ground click targets or does nothing as before; the held item gives no
  ground-drop prompt. WC.49 WC.50 notes:
- [ ] **Click the player bar, the target frame and a hotbar with a window overlapping them** →
  they work; the window comes to the front when clicked and goes behind when the bar is clicked.
  WC.51 notes:
- [ ] **Open the console with the bank open; click its panel, beside it, open ground; then the
  bank, then the console** → the console stays on top and keeps its clicks, the bank gets its
  own, the ground still reaches the world; each comes to the front when clicked. WC.54 WC.55
  notes:
- [ ] **Open the journal and the bank, click the journal, press ESC twice** → the journal closes
  first (the window clicked last), then the bank. WC.59 notes:
- [ ] **Esc, Options, Graphics: UI Scale 125%, Apply, quit, relaunch, log in** → the HUD is at
  125% from the first frame in the world; the login screen looks as before. PD.159 notes:
- [ ] **Walk up to Brom, Thalia Mourne and Aldric** → each stands on the ground, its feet at
  yours, its name above its head. PD.69 notes:

### B2. The bank and the vault

- [ ] **A GM character beside Thalia Mourne with two stacks of loaves (one small, one near 20), a
  sword, two Small Pouches (one holding a potion and a few loaves) and the starting kit's NO DROP
  shirt** → ready. VG.35 notes:

- [ ] **Bank a stack of loaves (right-click it in the bags), left-click it in the vault with an
  empty hand, click an empty vault slot in the middle, then lift it again into the bags** → the
  loaves ride the cursor, land in exactly that slot, then go to the bags. VG.41 VG.42 VG.43
  notes:
- [ ] **Left-click an empty vault slot with an empty hand; double-click a vault item** → nothing
  and no chat line; the double click lifts once with no refusal line. VG.44 VG.45 notes:
- [ ] **Right-click a vault stack, with the hand empty and while holding something; right-click a
  stack in the bags with the bank open** → each withdraws to the bags (what you hold stays in
  hand); the bag stack deposits. VG.46 VG.85 VG.47 notes:
- [ ] **Hold the small loaves, click the vault slot with the larger stack** → it fills to 20 and
  the rest stays in hand. VG.50 notes:
- [ ] **Hold the sword, click a vault slot of loaves; swap back; the same on a shared-vault slot**
  → they swap each time; nothing lost, nothing doubled. VG.51 VG.52 VG.53 notes:
- [ ] **Lift the pouch that holds things, click an empty vault slot; right-click the banked
  pouch** → it is in the vault and your weight drops by it and its contents; a "Small Pouch
  (vault)" window opens beside the bank with the potion and loaves, the slot gets a brass border.
  VG.56 VG.57 notes:
- [ ] **Inside it: lift the potion and place it in another inner slot; right-click the loaves**
  → the potion moves; the loaves come back to the bags. VG.58 VG.59 notes:
- [ ] **Fill the vault's ten slots, then right-click one more bag stack; then with the pouch full
  too** → it goes inside the banked pouch; then "Your bank vault is full." VG.60 notes:
- [ ] **Hold the second pouch: click a slot inside the banked pouch; then (with something in it)
  click the banked pouch's vault slot** → "A bag cannot go inside a bag." and it stays in hand;
  then the two pouches swap, each keeping its contents. VG.61 VG.62 notes:
- [ ] **Right-click a banked pouch's slot with its window open, then again; close the bank** →
  the window closes, opens, and closes with the bank. VG.63 notes:
- [ ] **Right-click a pouch in your bags with the bank open** → it opens (not deposited). VG.64
  notes:
- [ ] **Left-click the banked pouch with an empty hand, place it in the bags, open it** → it rides
  the cursor, its window closes, the slot empties, your weight goes back up; everything is still
  inside. VG.65 notes:
- [ ] **Bank a pouch with things in it, `/camp` out and log back in** → the pouch and its contents
  are still in the vault. VG.66 notes:
- [ ] **Hold the NO DROP shirt and click a shared-vault slot; then put it in a pouch and click a
  shared slot with the pouch** → "That item is NO DROP: it cannot leave you." both times, nothing
  sent, the pouch stays in hand. VG.69 VG.70 notes:
- [ ] **That pouch onto a personal-vault slot** → it goes in. VG.71 notes:
- [ ] **A pouch holding only loaves onto a shared-vault slot, then log in another character on the
  same account** → the pouch and loaves are in its shared vault and come out. VG.72 notes:
- [ ] **Walk out of the banker's reach with the window open, click a vault item; Test Panel
  Trigger Death beside her, click one** → "There is no banker near you."; "You cannot do that
  while dead." once; nothing moves. VG.75 VG.76 notes:
- [ ] **Lift a pouch with things in it out of the vault and die holding it** → the pouch and its
  contents are on your corpse; loot them back; the vault no longer has them. VG.77 notes:
- [ ] **Hold an item and click the background of a banked bag's window** → nothing drops and
  nothing reaches the window underneath. VG.78 notes:
- [ ] **The Coins tab: deposit, withdraw, exchange; then exchange 150 copper to silver; then
  From and To set to the same coin** → as before; 1 silver with 50 copper kept; nothing happens on
  the same coin. VG.86 BK.56 BK.59 notes:
- [ ] **Sell from the hand at Brom; lift, place and swap in the inventory and a carried pouch;
  drop one on the ground; destroy one in the trash slot** → as before. VG.87 VG.88 notes:

### B3. Food and water (the GM's character; someone at the R720 sets its counters in `world.db` where a row says so)

- [ ] **Test Panel, Give Food & Drink; relog** → bread and water land in the bags and are still
  there. DP.35 notes:
- [ ] **Enter the world** → a small panel sits right below the HP/MP/stamina window, as wide as it,
  with Food and Water bars, full and green; hover each: "Fed, about N h N min". HW.25 HW.26
  notes:
- [ ] **Watch a bar for a minute; drag the panel; stay full** → it creeps down smoothly (no jump at
  the minute update); it moves like the other panels; it never hides when full. HW.27 HW.28
  HW.29 notes:
- [ ] **Counters set to 0, bread in base slot 3 and more in a pouch; log in** → within a second
  "You eat a Bread Loaf.", the base stack loses one, the pouch untouched; the same for water; the
  journal has one `auto-eat` line naming `base` slot 3. FW.28 FW.29 notes:
- [ ] **Move the only bread into the pouch, counter emptied again** → the pouch's loaf is eaten
  (slot order reaches into bags). FW.30 notes:
- [ ] **Hunger set to 2000 s; play on** → one "You are hungry." near 1728 s left, and the Food
  bar turns amber at that moment; nothing more for minutes. FW.33 HW.51 notes:
- [ ] **Let it reach 0 carrying no bread** → one "You are out of food."; the bar red and empty,
  hover "Out of food"; then silence. FW.34 HW.37 notes:
- [ ] **Buy bread and put it in a bag; later let a bar run out with food carried** → it is eaten
  at once; with food carried you eat when the bar empties and are never told you are out. FW.35
  HW.36 notes:
- [ ] **Out of food, hurt, still and out of combat a minute; then out of water; then either** →
  HP does not rise but mana does; then mana does not but HP does; stamina does not rise out of
  either. FW.38 FW.39 FW.40 notes:
- [ ] **Eat (auto or by hand)** → regen resumes on the next tick; a heal spell and a potion worked
  throughout. FW.41 notes:
- [ ] **Right-click a Bread Loaf when full, then a Water Flask when full** → "You could not
  possibly eat any more, you would explode!" and the drink line; the item stays; only the matching
  bar flashes twice. FW.44 FW.46 HW.33 HW.34 notes:
- [ ] **Right-click a loaf when merely not full** → it is taken, "You eat a Bread Loaf.", the bar
  jumps by half the loaf (+1440 s, not +2880, in the column). FW.45 HW.35 notes:
- [ ] **Log out with the counters part-way, log back in** → they continue from where they were.
  FW.49 notes:
- [ ] **Die with the counters low, lie dead two minutes, respawn** → the bars stop while dead
  (hover "Fed", no time) and move again after the respawn. FW.50 HW.49 HW.50 notes:
- [ ] **A Halfling and a Human side by side ten minutes** → the Halfling's counters fall twice as
  fast, and its hover time is half the Human's. FW.51 notes:
- [ ] **A heal potion and a mana potion; the buff bar** → instant as before; no food or drink
  entry on the bar. FW.54 FW.55 notes:

## Part C — One seat, casters (Test Panel Level Up as needed)

### C1. The numbers (EverQuest parity)

- [ ] **Create a Human Warrior and a Human Wizard; read the creation preview, then the HUD** → the
  Warrior 28 HP, 20 MP, 120 stamina; the Wizard 17 HP, 17 mana; the same in both places. EQ.44
  EQ.45 EQ.46 notes:
- [ ] **Level Up the Warrior four times; relog** → 125 max HP at level 5 (CON 28 on the sheet), no
  bounce on the bar; still 125 after the relog. EQ.47 EQ.48 notes:
- [ ] **Die at 5 or above and take the de-level** → max HP drops to the lower level's number, HP
  clamped under it. EQ.49 notes:
- [ ] **A fresh Cleric's mana; Cleric 1 Smite at a Decrepit Skeleton; hurt, Healing Light on
  itself** → about 16 mana, one Smite (12) nearly dries it; "for 7" (a crit 10 to 14), never more
  for INT; +10 exactly. EQ.59 EQ.53 CA.37 EQ.54 notes:
- [ ] **Wizard 1 Ice Spear; Magician 8 Fireball Rk. II; Magician 16 Fireball Rk. III** → 7; 45;
  95. EQ.55 EQ.56 notes:
- [ ] **A fresh Enchanter casts Rune; a fresh Wizard Bind Affinity** → both castable at level 1
  (10 mana each). EQ.60 notes:
- [ ] **The spell book and the gem tooltips** → the new numbers (7, 10, 45) and costs (Smite 12,
  Healing Light 10, Ice Spear 10). EQ.58 notes:
- [ ] **Train a casting skill by casting; watch your fizzles** → damage does not climb with the
  skill, only the fizzle rate falls; a fizzle never trains the skill. EQ.57 EQ.69 notes:
- [ ] **A timed spell fizzles (Healing Light, Fireball)** → the line at the START, no cast bar
  runs (the bar is centred below the middle now), no cast time lost. EQ.66 notes:
- [ ] **Magician 16, Fireball Rk. III with evocation low, a dozen casts** → noticeably more
  fizzles than the level 1 nuke (about one in four). EQ.70 notes:
- [ ] **An Enchanter's book at 4, 16 and 29** → no Breeze at 4; at 16 it costs 35 and ticks about 2
  mana a 6 s for 27 minutes (the timer in minutes); Clarity at 29, 75 mana, 4 a tick, 27 minutes.
  EQ.74 EQ.75 notes:
- [ ] **Enchanter 16 casts Haste** → 11 minutes on the timer; the buff reads 30%; swings come 30%
  faster. EQ.76 EQ.82 notes:
- [ ] **A Druid's book at 1; a Necromancer 20 casts Lich Form; a Shaman 4 casts Healing Wave** →
  no Regrowth (it is at 34, Rk. II at 44); mana climbs about 4 a tick; a 20 heal, no HoT icon.
  EQ.77 EQ.78 EQ.79 notes:
- [ ] **A Blood Mage 6 casts Life Drain; (optional) a Shadow Knight casts Dark Shroud** → 12
  damage and a heal of up to 12; Dark Shroud 20. SD.33 SD.38 notes:

### C2. The cast rules

- [ ] **Cast a spell inside its own cooldown (Smite 3 s; Gate 300 s)** → "Cast failed: Spell is on
  cooldown." in your chat; the mana bar snaps back to what you have; you do not move. CH.21
  BI.35 GC.49 notes:
- [ ] **Burn your mana down and cast something you cannot afford** → "Cast failed: Not enough
  mana."; the bar stays. CH.23 notes:
- [ ] **Cast an instant (Smite), then a timed spell** → every gem on the hotbar and spell bar greys
  about two seconds with a countdown; for the timed spell they grey when it LANDS; Smite's gem
  keeps its own 3 s while the others clear at 2.25 s. GC.29 GC.30 GC.31 notes:
- [ ] **Hold the spell key down / mash it** → the next cast starts the moment the gems clear, and
  lands. GC.36 notes:
- [ ] **A refused cast (out of range, no target), then a cast you cancel by moving, each followed
  by another spell at once** → each second cast goes through: neither starts a global cooldown;
  the refused spell is not left on its own cooldown either. GC.37 GC.38 IR.75 notes:
- [ ] **Sit, then cast a spell with a bar; sit, then an instant; watch the HP/MP tick** → you are
  standing by the bar's end (no "cannot cast while sitting" line); the regen drops to the standing
  rate at once. CH.27 CH.28 CW.33 CW.34 SC.50 notes:
- [ ] **Start a long cast and let a mob kill you before the bar ends** → it does not land; the
  usual corpse, nothing healed. CH.31 notes:
- [ ] **A long cast (Bind Affinity 3 s, Gate 5 s) with a mob beating on you, until an interrupt**
  → "Cast failed: interrupted (hit during cast)" then "Your concentration breaks: N mana lost.";
  N equals the journal's `mana_charged` and is about the fraction of the bar that had run.
  IC.27 IC.28 IC.29 notes:
- [ ] **Interrupted with less mana than the charge** → the bar goes to zero, not below. IC.30
  notes:
- [ ] **Start a cast and move; start one and press ESC; a cast the server refuses** → "You stop
  casting." and full mana; free; costs nothing; no "concentration breaks" line in any. IC.33
  IC.34 IC.35 notes:
- [ ] **Rune up, a hit fully absorbed while casting** → if interrupted at all, no mana charged.
  IC.36 notes:
- [ ] **An interrupted cast, then another spell at once** → no global cooldown from the interrupt.
  GC.50 notes:
- [ ] **Hover a heal or buff; a self-only buff, a port, Bind Affinity or a summon; Reclaim Soul**
  → `Range: 30 m to others`; no Range at all; `Range: 30 m`. CW.28 notes:
- [ ] **Cast a zone port (Teleport: Greyveil, a Circle of ...)** → "<spell> isn't available online
  yet." before any bar; no mana. BI.61 notes:
- [ ] **Charm a mob from beyond 30 m; a resurrection with a non-corpse targeted, and from too
  far** → each refused with its reason, mana unchanged. IR.77 IR.80 notes:

### C3. Damage over time and the target frame (a Druid 6+, a Necromancer 10+, a Shaman 20)

- [ ] **Entangle a mob** → the direct hit at once, then a number every three seconds, "Entangle for
  3" in chat each tick, every number the listed one; no `unknown spell` line. DT.38 CA.39
  notes:
- [ ] **The target frame while it runs; re-cast it (or Dark Decay) before it ends** → an
  "Entangle" icon with a countdown that leaves when the DoT ends; a re-cast refreshes it to a full
  duration, one icon, one tick in three seconds. DT.39 DT.40 notes:
- [ ] **Entangle an idle mob and stand still** → it turns on you from the tick alone. DT.41 notes:
- [ ] **Let the ticks finish a Decrepit Skeleton** → XP, loot, a quest kill if one is up;
  `enemy killed by a damage-over-time tick` in the journal. DT.44 notes:
- [ ] **Entangle, then run until the mob turns home; again, then Gate; again, then die to it** →
  the ticks stop the moment it turns home (it heals on the way), none land after the Gate, and they
  stop with your death. DT.48 DT.49 DT.50 notes:
- [ ] **Cast a mez, root, snare and slow on mobs** → "Mesmerized", "Rooted", "Snared", "Slowed" on
  the target frame with countdowns that leave on expiry. DT.54 notes:
- [ ] **A DoT tick on a mesmerized mob** → the mez breaks. DT.55 notes:
- [ ] **A Druid with Thorns up lets a nearly dead mob swing until the reflect kills it** → XP and
  loot land. DT.58 notes:
- [ ] **Regrowth on yourself** → unaffected. DT.66 notes:
- [ ] **Shaman: Torpor on a mob, then Slow on it; Slow on a fresh mob, then Torpor; Slow twice** →
  Torpor lands for 20 mana with a 1.5 s bar, no heal on you, the mob slower for a minute; Slow on
  it then refused ("A stronger slow already holds that target.", mana kept); Slow lands (10 mana,
  1.0 s) and Torpor takes over; the second Slow refreshes. SR.39 SR.40 SR.41 SR.42 notes:

### C4. Bind Affinity, Gate and Succor

- [ ] **In the field, `/loc`, cast Bind Affinity with nothing targeted, then with a mob targeted;
  log out and in; Gate** → "Your soul is bound to this place." both times (you, not the mob); the
  journal's `BIND applied` x/z match `/loc`; the Gate lands at that bind. BI.32 BI.33 BI.36
  notes:
- [ ] **Die and respawn** → you wake at the Bind Affinity bind. BI.37 notes:
- [ ] **Gate with the pet out; with it fighting a mob; with it parked by `/pet guard` 20 m off** →
  each time the pet is beside you at the bind in Follow and stays (watch ten seconds: it must not
  run back to the fight). BI.41 BI.42 BI.43 notes:
- [ ] **Charm a mob, then Gate** → the charmed mob does not come; it is released where it stood and
  walks home hostile; your pet panel clears. BI.44 notes:
- [ ] **A Druid or Wizard 12 casts Succor in the field** → you land in the town square. BI.53
  notes:

### C5. Summon Food and Summon Drink

- [ ] **A Magician 1 casts Summon Food, then Summon Drink** → a four-second bar each, one Conjured
  Bread and one Conjured Water, "You conjure Conjured Bread x1.", 10 mana each. SF.36 SF.37
  notes:
- [ ] **Level the Magician to 2, 5 and 10 and cast; keep casting** → 2, 5, then 10 per cast at 10
  and every level after; they join the stack, a new stack past 20. SF.38 SF.39 notes:
- [ ] **Right-click a Conjured Bread while hungry; run out of food carrying only Conjured Bread**
  → eaten by the same rules as a loaf; the server eats it on its own. SF.42 SF.43 notes:
- [ ] **Log out and straight back in** → still in the bags (NO RENT removes it only after 30
  minutes logged out). SF.45 notes:
- [ ] **A Cleric's book at 8 and 9; a Druid's at 9, 10 and 14** → Cleric: Summon Drink at 8, both
  at 9; Druid: neither at 9, Drink at 10, both at 14. SF.48 SF.49 notes:
- [ ] **Fill every bag slot and cast** → "Your bags are full." before the bar; no mana. SF.50
  notes:

### C6. Pets and charm

- [ ] **Summon or charm a pet; target a mob and press the panel's Attack; Guard, walk away,
  Follow; Back; Sit** → the panel shows name, level, HP and five buttons; each does what its
  `/pet` command does. CW.20 CW.21 CW.22 notes:
- [ ] **Target a mob and charm it; then charm again while you have that pet** → the target frame
  stays on it as it becomes your pet; the panel is not cleared by the cast, only when the new pet
  arrives. CR.25 CR.34 notes:
- [ ] **Keep the pet targeted until the charm runs out; next time, target yourself (F1) first** →
  the returned mob is targeted with no click (auto-attack swings at it); with F1 you stay on
  yourself. CR.39 CR.41 notes:
- [ ] **A warder or Summon Skeleton cast while targeting a mob** → the target is unchanged.
  CR.66 notes:
- [ ] **A Necromancer summons a skeleton, then summons again** → the old one falls; never two.
  WW.87 notes:
- [ ] **A charmer lets something kill the pet in the charm's last five seconds** → nothing comes
  back and no bag drops; no `charm expired — mob returned hostile` or `stray kill` line; the camp
  respawns it on its timer. PD.147 notes:
- [ ] **Send the pet at a mob you never touch and let the mob kill the pet** → the mob turns on you;
  a mob that fought beside you still prefers whoever hit it hardest. PD.155 notes:

### C7. Factions and alignment (`/factions` in the console; the GM's sliders)

- [ ] **A fresh Cleric, then a fresh Necromancer, `/factions`** → `Alignment: server score
  400.0000 (Good)` and "You have moved no faction's standing yet."; the Necromancer -1600 (Evil).
  FA.37 FA.38 notes:
- [ ] **Target Thalia, then Hadrik, `/con` each** → "Thalia Mourne regards you indifferently." and
  "Hadrik regards you indifferently." FA.44 notes:
- [ ] **A level 1 cons a Plague Rat, a Grey Wolf, a Gnoll Raider; Level Up to 4 and to 10 and con
  the rat** → "...Looks like an even fight.", "...quite a gamble.", "...What would you like your
  tombstone to say?"; "...you would have the upper hand.", "...a reasonably safe opponent."
  FA.45 FA.46 FA.47 FA.48 FA.49 notes:
- [ ] **Kill a Plague Rat; kill a Gnoll Raider; con a Gnoll Raider after** → Wildlife worse (-5,
  Apprehensive); gnolls worse, the town and the Watch better (-9, 4 and 4), alignment moved;
  "Gnoll Raider looks your way apprehensively. ..." FA.53 FA.54 FA.56 notes:
- [ ] **Spawn Named Greth Bonecrusher and kill him; a Cleric kills a Decrepit Skeleton** → gnolls
  -42, the town and the Watch +21 each; the restless dead worse, the town and Watch better,
  alignment up by 20 times the momentum factor. FA.57 FA.58 notes:
- [ ] **wolf_threat from Aldric, five Grey Wolves, turn in** → "...The Greyveil Watch has gotten
  better." and the town line; the Watch +25 and the town +10 more. FA.61 notes:
- [ ] **GM sliders: the town at -50, ask Brom for rat_infestation, then buy from him** → refused
  ("Brom has nothing to say to you.", the quest leaves the journal); the sale goes through.
  FA.66 FA.67 notes:
- [ ] **The town at -200: buy from Brom, sell to Elara, deposit with Thalia; bind at Sister
  Maelis** → each refused, naming the first refusing merchant in range, then "Thalia Mourne will
  not deal with you."; the bind works. FA.68 FA.69 notes:
- [ ] **The town at 600, `/con` Brom, relog, then back to 0** → "Brom kindly considers you."; 600
  after the relog; at 0 Brom trades and offers quests again. FA.70 FA.71 FA.72 notes:
- [ ] **A Paladin 20 set to -1600, relog; cast Death's Embrace; try a Paladin spell** → Evil, the
  Fallen kit in the book (not Righteous Fire); Death's Embrace lands for 80; "You cannot memorize
  that spell." / "Your class cannot cast that." FA.78 FA.79 FA.80 notes:
- [ ] **A Paladin at 0, relog: Crusader's Mend on itself, Righteous Fire on a mob; a Shadow Knight
  at 1600, relog** → heals 7 (not 10), hits 4 (not 7) without a crit; Exalted, the book showing
  Sacrificial Mend, Radiant Bolt, Holy Mantle. FA.81 FA.82 notes:
- [ ] **After an evening as a caster** → say whether the level 1 to 10 numbers feel right at
  EverQuest's figures (`docs/design/eq_parity_audit.md` §9). CA.40 notes:

## Part D — One seat, melee, skills, songs and items

### D1. Low-level fights

- [ ] **A level 1 Warrior fights a Decrepit Skeleton, then two Grey Wolves** → the skeleton dies in
  3 to 5 swings (16 HP) for a close fight (it bites for 3); the two wolves likely kill you.
  EQ.83 EQ.84 notes:
- [ ] **A level 6 kills a Plagued Zombie; meet Rotfang and Sable; a level 10 to 12 mob** → 80 HP,
  quicker than before; still named, scaled 3.5x from 64 and 48; Gnoll Brute and Barrow Zombie
  unchanged at 215 and 265. EQ.85 EQ.86 EQ.87 notes:
- [ ] **(Optional) A Warrior, Rogue or Monk sits with any MP** → the Skills tab shows no Meditate
  climbing. RG.64 notes:

### D2. Active skills (Rogue, Warrior, Paladin, Monk, Beast Master; a GM to spawn mobs)

- [ ] **Rogue: Backstab a mob beside you; again at once; with no target; at 10 m** → one hit about
  three times a swing (or a MISS), stamina -20 at once; "You cannot use that yet.", nothing spent,
  the cooldown counting from the first; "You have no target."; "That target is too far away.",
  then in reach it works. AS.32 AS.33 AS.34 AS.35 notes:
- [ ] **Drain stamina below 20, use Backstab** → "You are too tired."; no cooldown drawn. AS.36
  notes:
- [ ] **Auto-attack and fire Slash mid-cycle** → Slash lands as its own hit; no `swing-rate limit`
  line for it. AS.37 notes:
- [ ] **Warrior: Shield Bash a mob hitting you; hit it again** → "Stunned" on its frame, it neither
  moves nor swings about 3 s; damage does not wake it. AS.43 AS.44 notes:
- [ ] **Rogue: Evade while hit** → 5 s of MISS over you, the HP bar still; then hits land. AS.47
  notes:
- [ ] **Paladin: Holy Shield while hit; again after its 15 s cooldown with the icon up** → hits
  land for 0 until 60 absorbed, then the icon goes; "Your shield still holds.", nothing spent.
  AS.48 AS.49 notes:
- [ ] **Rogue: Hide still while the GM spawns an aggressive mob beside you; swing at it** → it does
  not turn on you (Hidden icon); the swing ends the hide and it turns. AS.52 AS.53 notes:
- [ ] **Hide again, spawn another mob, press a movement key; Hide while hidden; Hide, then nuke a
  mob** → the step ends it and the mob turns; "You are already hidden."; the cast ends it. AS.54
  AS.55 AS.56 notes:
- [ ] **Monk: two mobs on you, Feign Death; on success press a movement key; on a failure** →
  success: they drop you and you lie unnoticed (stamina -20 either way); moving, they notice you
  again; failure: they keep hitting, the 60 s cooldown runs. AS.57 AS.58 AS.59 notes:
- [ ] **Beast Master: `/pet guard`, then Warder's Fury on a mob** → your hit lands and the warder
  goes for it. AS.62 notes:
- [ ] **Any skill while sitting; a Cleric using Backstab from a hotkey** → "You cannot use skills
  while sitting." before anything is sent; "You cannot use that skill." AS.63 AS.64 notes:

### D3. Sitting under attack (a character with some armour, a low mob)

- [ ] **Stand and let a low mob hit you three or four times; sit as it swings; sit again between
  swings several times** → standing hits are the swing less armour; a seated hit is the full
  swing and stands you; every seated hit the larger number, every standing one the smaller.
  SC.30 SC.31 SC.32 notes:
- [ ] **Take off all armour, repeat** → seated and standing numbers the same. SC.33 notes:
- [ ] **Sit, `/camp`, let a mob hit you; sit, get hit once, `/camp` without sitting again** → the
  camp cancels and the seated regen stops; `/camp` refused (the server stood you); sit, and
  `/camp` starts. SC.36 SC.37 notes:
- [ ] **Sit, get hit by a mob; sit with the spellbook open, get hit; sit, a hit fully absorbed by
  a rune** → you stand without a key and the HUD follows; the book closes; you stay seated (no
  damage). SC.43 SC.44 SC.45 notes:

### D4. Bard songs (a Bard at 10, 1 and 50)

- [ ] **Stand still, sing Selos' Melody once from cold, then send `debug.log`** → a 3 s bar, "You
  begin singing Selos' Melody.", the speed icon with about 12 s, no mana; the log's `cast start`,
  `cast release` and `speed buff` lines say whether the speed came before the release (the open
  bug) or after (the song). BD.33 PD.206 notes:
- [ ] **Watch the icon 20 s; run while singing a new song** → it refreshes to 12 s every 6 s; the
  sing is not cancelled by moving. BD.34 BD.35 notes:
- [ ] **Click Selos' while it is sung** → "You stop singing Selos' Melody." at once; the icon runs
  its last 12 s down. BD.36 notes:
- [ ] **Sing Selos', Wanderer's Chord, Poet's Mending, Anthem (3 s each), cycling; drop one** →
  all four icons stay up; the dropped one runs out 12 s after its last pulse. BD.40 notes:
- [ ] **Cast songs as fast as they go, fifty in all; a song then Chorus of Misery at once, then a
  second nuke** → never a fizzle; the song gems never grey but Chorus's does; the nuke lands, the
  second is refused (global cooldown). EQ.68 GC.32 GC.42 notes:
- [ ] **Cast Dissonance while singing; die while singing** → "You stop singing X." and the nuke
  lands; the song ends and the icons run out. BD.41 BD.42 notes:
- [ ] **A level 1 Bard sings Selos'; a level 50** → about +20% (slower than Spirit of Wolf's +40%);
  +65%. BD.45 BD.46 notes:
- [ ] **Mana Weave at 10, mana half empty; Poet's Mending hurt** → about 2 to 3 mana a pulse; HP
  climbs steadily as a heal-over-time, no bounce. BD.47 BD.48 notes:
- [ ] **Aria of Dismay on a mob; walk out of reach; kill it** → "Slowed" on its frame at 8% (not
  35%), refreshed each pulse; the pulses skip out of reach; the song stops at the kill. BD.49
  SR.43 notes:

### D5. Weapons, bows and items

- [ ] **Keep swinging while a Haste or Wanderer's Chord runs out mid-fight; let a Haste end
  between fights and start the next at once; swap weapons with nothing targeted, then fight** →
  no `swing-rate limit (too fast)` line for you in any of them; the first swing after the swap
  waits the new weapon's delay. HL.36 PD.144 notes:
- [ ] **Wear Flamebrand through a few kills** → the journal's `weapon proc` lines match the chat's
  "Flaming Strike for N". PD.152 notes:
- [ ] **Buy a Hunter's Shortbow from Hadrik and twenty Arrow Bundle from Elara** → 80 copper and
  1 copper an arrow; the tooltip "Ammunition: worn in the ammo slot, one per shot"; 2.0 at
  twenty. PD.179 notes:
- [ ] **Right-click the arrows in a bag, then in the Ammo cell; drag the arrows onto Wpn and a
  sword onto Ammo** → they go to the Ammo cell reading "Arrow Bundle (20)" and back; each lands in
  its right cell anyway; nothing lost, no refusal. PD.182 PD.185 notes:
- [ ] **Wear the bow, auto-attack a wolf at about 15 m until the quiver is empty; put arrows back**
  → one arrow a shot, hit or miss, no `Attack rejected`; on the last the cell empties and the next
  swing prints "You have no ammunition." with nothing sent; arrows back resume the shooting.
  PD.188 PD.191 notes:
- [ ] **Swap to the sword with arrows worn and fight; a Ranger's Aimed Shot with an empty quiver,
  then with arrows** → the count never moves; "You have no ammunition." and no stamina; with
  arrows it fires and takes one. PD.195 PD.196 notes:
- [ ] **Die with arrows worn, Loot All** → the arrows come back into the Ammo cell with their count.
  PD.198 notes:
- [ ] **A real weapon bought or dropped: equip it, then destroy the Trainee's weapon from the
  bags** → it is gone. PD.98 notes:
- [ ] **Equip the Hunter's Medal (a NECK item), then unequip it** → STR +2 and CON +2 on the
  character window, then gone. IR.87 notes:
- [ ] **Fill your base slots, carry a pouch with room: buy from Brom, loot a kill, withdraw from
  the bank, turn in a quest** → each lands in the pouch, the quest reward accepted. BG.15 BG.17
  BG.18 BG.23 notes:
- [ ] **5 bread in a pouch, base full, buy more bread; then buy a BAG** → the pouch stack fills
  first; the bag refused ("Your bags are full"). BG.19 BG.21 notes:

## Part E — One seat, the world (GM)

### E1. Falls and the fling

- [ ] **Step off a bank about 2 m high; Fling 5 m; Fling 20 m at full health on a level 1** → no
  line; "You hit the ground hard for 1 damage."; 49 damage, the level 1 dies, the corpse where it
  landed. FD.28 FD.29 FD.30 notes:
- [ ] **Respawn, heal, walk off a drop of about 10 m** → about 10 damage, alive (the journal's
  `drop_m` says how high). FD.31 notes:
- [ ] **Level 20, heal, Fling 20 m; again without healing, and again** → 49 each time; death only
  when you have fewer than 49 left. FD.35 FD.36 notes:
- [ ] **The Wraith Gate's west cliff (about 60 m) at level 20, then at 50** → about 505 damage both
  times; a caster at 20 dies, a Warrior 50 lives. FD.37 FD.38 notes:
- [ ] **Step off the Long Scar's lip onto dry ground; walk to the Barrow Scar and step off its lip**
  → "You hit the ground hard for N", N by the height (about 49 for 20 m, 79 for 25 m, 118 for 30
  m). TS.48 TS.94 notes:
- [ ] **`/fly`, climb, `/fly off` at 30 m; Fling 20 m while flying** → the drop costs nothing (no
  line, HP unchanged); the fling ends flight and its landing costs 49. FD.42 GF.46 GF.51
  notes:
- [ ] **Jump on flat ground; run down a steep hill** → no fall line. FD.43 notes:
- [ ] **Walk off a drop and close the window in mid-air; log back in after a minute** → the
  character took the landing (hurt, or dead with its corpse at the foot). FD.44 notes:
- [ ] **Fling 20 m beside the mountains; log out standing against the cliff and back in** → you
  land where you stood and log in there; nothing puts you on the mountains. Z4.190 notes:

### E2. GM flight

- [ ] **`/fly`; hold Space; WASD and the mouse; Ctrl; Shift** → "You take to the air (25 m/s).
  /fly off to land.", "Flying 25 m/s" on the screen, the body hangs; climbs smoothly about 25 m a
  second; flies where the camera points, level; about twice the speed with Ctrl; Shift descends.
  GF.31 GF.32 GF.33 GF.34 GF.35 notes:
- [ ] **`/fly 100` in flight; `/fly 0`, `/fly 500`, `/fly abc`** → "You fly at 100 m/s.", the HUD
  reads 100, the plate crosses in about 40 s boosted; each refused, nothing changes. GF.36
  GF.37 notes:
- [ ] **Fly into a hillside holding W; straight up a minute at 100 boosted; at the plate's edge**
  → the body slides along the ground, never under it; it stops at 1,000 m; it stops at the edge.
  GF.40 GF.41 GF.42 notes:
- [ ] **Hold Shift to the ground; double-tap Space on foot and in flight; the Test Panel's Fly 10 /
  25 / 50 / 100 and Land** → "You stop flying.", walking at once; take off and land (harmlessly);
  each as its command. GF.45 GF.47 GF.48 notes:
- [ ] **Accept a resurrection or respawn with flight ended elsewhere; Trigger Death while flying**
  → every server move lands you on foot; the body dies on the ground below, `/fly` while dead is
  refused, the respawn on foot. GF.52 GF.53 notes:
- [ ] **Log out 40 m up (Quit), log back in** → on the ground under where you were, unhurt, on
  foot. GF.54 notes:
- [ ] **Let a mob attack, then `/fly` and hover beside it; fly low over idle mobs; land beside the
  camp** → it drops you at takeoff and never swings in the air; none notice you; they notice you
  on landing. GF.57 GF.58 GF.60 notes:
- [ ] **Q, a spell gem, a skill while flying** → each "You cannot do that while flying.", nothing
  spent, no `Attack rejected` or `cast rejected` line. GF.59 notes:
- [ ] **Run, jump, crouch, sit, autorun on foot; walk off a ledge** → as before; the ordinary fall.
  GF.67 GF.68 notes:
- [ ] **From a hover press W; release every key at 25 and at 100 m/s; turn hard with A or D and
  reverse with S; press and release Ctrl at speed** → gathers speed over a quarter second; glides to
  rest (about 2 m, 7 m, 13 m boosted) with no slide back; curves through, no snap; the boost comes
  and goes smoothly. GF.72 GF.73 GF.74 GF.75 notes:
- [ ] **Fly low and fast past trees and a hillside; a minute of mixed flying, then the journal and
  `debug.log`** → no judder (above 60 Hz too); no rubber-banding, nothing new in either. GF.76
  GF.77 notes:
- [ ] **Test Panel Fly 100, W to full, then Fly 10 without letting go** → slows in about a quarter
  second, never pulled backwards. GF.80 notes:
- [ ] **At 100 m/s into the mountains' foot, let go once ridden up the face, `/loc`** → the feet
  follow the ground up; where it stops, `/loc` is on the ground, not floating. GF.81 notes:
- [ ] **In flight, open the chat line, type `wasd` and a space, close it** → the letters go to chat,
  the body glides to rest and does not climb; flight keys work again after. GF.82 notes:
- [ ] **Come down on a mountain top at the map's edge, `/fly off`, run straight at the edge, then at
  an angle, `/loc` against it** → you stop and stay on the mountain; you slide along the edge; one
  number reads 2000.0 or -2000.0, never more. GF.88 GF.89 GF.90 notes:
- [ ] **`/fly off` high above the edge, hold W outward all the way down; the journal** → you come
  down at the edge on the mountain, unhurt; no `fall damage` line or death; `/fly` lifts you away
  again. GF.91 GF.92 notes:
- [ ] **Fly forward at 50 m/s ten seconds; at 100; at 100 with Ctrl** → the camera keeps its
  distance, no jitter, the model does not flicker. GF.97 GF.98 notes:

### E3. Cliffs, buttes and the zone's ground

- [ ] **Walk from the town to Scar Tarn** → the Scar seen from well off as a rock face, the tarn
  under it. TS.42 notes:
- [ ] **Walk into the Scar's face in three places; round either end and up onto its top** → it
  cannot be climbed; the ends are banks walked up; the top slopes gently north. TS.43 TS.44
  notes:
- [ ] **Watch Rock: up its north-east ramp; the Anvil: round it and up its south-west ramp; the
  Crow's Stack: up its north ramp** → only the ramps are climbed; each top is level. TS.45
  TS.93 TS.96 notes:
- [ ] **The Giant's Steps from the barrow track; the Barrow Scar from the plain; the Sour Shelf from
  the Festering Mound; the Greywood Stair west of the crypt** → two cliffs one behind the other;
  neither face climbed, each end a bank; the Barrow Scar faces east; the Sour Shelf a cliff across
  the south; the Stair a cliff among the trees. TS.91 TS.92 TS.95 notes:
- [ ] **Walk the south road to the war camp's vale; a ring 150 to 450 m round the town; each road
  to its end and the north road through the pass** → standing stones either side of the vale's
  mouth, none on the road; rocks and no cliff near town; rocks at cliff feet, beside the pass's
  mouths and the three doors, none on a road, the pass's floor clear. TS.97 TS.98 TS.99
  notes:
- [ ] **Ten large rocks in the Greywood and along the ridge's north foot** → no tree, bush or grass
  grows through one. TS.100 notes:
- [ ] **The mountains' foot in the east arm, the war camp's vale and under the barrow hills; up a
  scree apron; at the three doors; crags on scree from the side** → the cliff rises and falls with
  crags in clusters; the apron is walkable, the cliff above is not; no scree or crags within about
  90 m of a door; no crag hangs in the air downhill. TS.110 TS.111 TS.113 TS.114 notes:
- [ ] **The Wraith Gate cliff's foot north to south, and from the east road; walk between those
  crags and the cliff** → clusters of tall crags along the 60 m wall; room to pass behind most;
  nowhere to get in and not out. TS.115 TS.116 notes:
- [ ] **Try to climb out over a crag, a buttress, any chain of rocks or door pieces at the
  mountains' foot and the three doors** → never; every way stops at the cliff. TS.112 ST.111
  notes:
- [ ] **Run the west road to the Sunken Barrow; fight a Barrow Zombie in the pit** → you climb and
  descend on the ground; it stands on the pit's floor, reaches you, follows you up the wall.
  Z4.78 Z4.81 notes:
- [ ] **Walk at the Greywood ridge's face (`/loc` 790); take the pass north** → you stop at its
  foot, no climbing by zigzag or jump; the pass is a road between two walls with no bank at either
  mouth, its walls unclimbable from inside. Z4.83 Z4.85 notes:
- [ ] **Climb the Wraith Gate plateau by its north ramp** → a steady climb; the arch at the lip
  with its light. Z4.88 notes:

### E4. Water, swimming, air and the river

- [ ] **Walk into the tarn from the south shore; stand still afloat ten seconds** → the first
  metres waded, then afloat head out at about a third of running speed; no sinking or drifting.
  TS.53 TS.54 notes:
- [ ] **Look down and swim forward; hold Space; look level and swim** → you dive, the screen
  washed blue-green, stopped at the bed; you rise to the surface and no higher; you stay at your
  depth. TS.55 TS.56 TS.57 notes:
- [ ] **Swim to the Scar's foot; to the south shore and on** → the cliff not climbed from the water;
  you walk out and run at full speed. TS.58 TS.59 notes:
- [ ] **Afloat: sit, `/camp`; cast on yourself, swing, open the inventory** → you sit and hold
  still afloat, `/camp` counts down (a movement key stands you and ends it); the rest works as
  on land (sitting in water allowed since 2026-12-17). TS.60 TS.61 notes:
- [ ] **Walk off the Scar's lip over the deep tarn; Fling 20 m afloat in the middle; Fling 20 m in
  the shallows** → no damage, afloat with a full breath; back into the water unhurt; the landing
  costs 49 (shallow water catches nothing). TS.65 SA.105 TS.66 TS.67 notes:
- [ ] **Swim on the surface a minute; look down and swim under; come up after ten seconds; drag the
  bar and dive again; wade waist deep** → no bar; "Air 30 s" under the cast bar running down a
  second a second; it refills in about a second and hides; it shows where you left it; no bar.
  SA.30 SA.31 SA.32 SA.33 SA.34 notes:
- [ ] **(GM, plenty of HP) Stay under past the air; come up after the 40; dive and stay again** →
  "Drowning!", then 10, 20, 40 two seconds apart; the damage stops and the bar fills; the first hit
  is 10 again. SA.38 SA.39 SA.40 notes:
- [ ] **A level 1 stays under; respawn and dive to where it drowned; (GM) Trigger Death afloat** →
  dead at the second hit; the corpse on the bed, looted from within reach; that corpse on the bed
  too. SA.41 SA.42 SA.43 notes:
- [ ] **Sit on the shore after a near drowning** → sitting, regen and `/camp` as before. SA.44
  notes:
- [ ] **Dive to about 20 s, Quit Game, log straight back in; come up, fill, Quit, log in** → under
  water where you were with about 20 s; a full breath, no bar. SA.48 SA.50 notes:
- [ ] **(GM) Dive to about 25 s, close with the X, log in after a minute; close while afloat and log
  in after a minute** → the body stayed its 30 s and went on using air (`drowning` lines); in the
  tarn where it was (perhaps on the bed, swimming up). SA.49 TS.85 notes:
- [ ] **The character window's Other Skills at level 1; a Troll; a level 1 Kel`varath** → Swimming
  0 / 10; 5 / 10; 25 / 25 and its breath bar at 38 s. SA.54 SA.55 notes:
- [ ] **Swim the Kel`varath three minutes at level 1, then Level Up to 5** → no increase; the cap
  reads 30 and swimming raises it again. SA.56 notes:
- [ ] **Swim three minutes; float still two minutes; relog; Level Up to 20, then 40** → now and then
  "Your Swimming skill has increased to N (cap: 10)."; no increase floating; kept; caps 105 then
  200. SA.57 SA.58 SA.59 SA.60 notes:
- [ ] **With some skill, dive and cross the tarn** → the bar starts above 30 s (33 at 10), the
  crossing a little faster. SA.61 notes:
- [ ] **A charmer: charm a mob by the tarn, tread water in the middle until the charm ends; hit it;
  next time stand on the shore before it ends** → it is at the water's edge at once; after about a
  second it evades, after eight more it walks home and heals; on the shore it turns on you where
  it stands. SA.68 SA.69 SA.70 notes:
- [ ] **A mob chasing you, swim out 10 m; hit it after a second or two; stay ten seconds more; swim
  back beside a mob** → it stops where the water deepens; it evades and takes nothing; it walks
  home; one on the shore attacks once it can reach you. TS.71 TS.72 TS.73 TS.74 SA.106
  notes:
- [ ] **A pet class swims across with the pet following; watch the tarn five minutes from the Scar's
  top** → the pet swims at the surface, never the bed; no animal walks through the water. TS.75
  TS.76 notes:
- [ ] **Float at rest, then forward; let go at full speed; swing the camera round sharply; run down
  the bank into deep water** → gathers way over half a second; drifts on half a metre (a metre with
  full skill); comes round in an arc; no stall at the waterline. SA.79 SA.80 SA.81 SA.82
  notes:
- [ ] **Camera level, hold Shift; Space; both together; chat line open with a capital letter** →
  dives straight down and drifts to a stop; rises; nothing; no dive while typing. SA.83 SA.84
  SA.85 notes:
- [ ] **Start a cast afloat and press Shift; on land press Shift mid-cast; Options > Keybinds** →
  "You stop casting."; on land the cast goes on; "Swim / Fly Down" (Shift), and a rebind dives.
  SA.86 SA.87 notes:
- [ ] **Swim into the cliff under the Long Scar, then press back** → it pulls away at once. SA.88
  notes:
- [ ] **Dive a few metres and look up, by day and at night** → a bright window of sky overhead,
  dark water round it, the rim moving with the ripples; dim at night. SA.90 SA.91 notes:
- [ ] **Wade in, float, dive, rise, try to sit; the character window, inventory and spell book** →
  as above; the weapon, armour and casting skills read as before. SA.104 SA.107 notes:
- [ ] **The Coldrun from its bank; swim into the middle and let go** → the water runs from the
  cliff's foot to the mere, ripples downstream, no surface past a bank; you are carried downstream.
  TS.125 TS.126 notes:
- [ ] **A new character swims upstream; swim straight across; downstream flat out** → slow headway
  everywhere; you land a little downstream; never faster than running on the bank. TS.127
  TS.128 TS.129 notes:
- [ ] **Walk across at the ford; drift down the chute; swim back up it** → wading, no push; down
  into the mere's deep water at no cost, the push stops there; slow, but up and out above it.
  TS.130 TS.131 TS.132 notes:
- [ ] **Drift a minute with no keys, then swim a minute; log out drifting and back in** → no
  skill-up from drifting, the usual ones from swimming; you return where the river carried you.
  TS.133 TS.135 notes:
- [ ] **The chute's pool by day; where the Coldrun meets the mere, then Scar Tarn and the mere's
  far side; the chute at night** (the foam: the `495dd42` zip) → white water in broken streaks
  at the pool's head drifting down, no hard square edge; lighter, sparser foam at the mouth and
  none on either lake or the calm river; dim and pale at night, never glowing. TS.136 TS.137
  TS.138 notes:

### E4b. Enduring Breath (shipped 2026-12-14; a Druid 6+, a group-mate; Scar Tarn)

- [ ] **A Druid of level 6 or more casts Enduring Breath on themselves (4 s bar)** → "You feel no
  need to breathe."; the buff bar shows it with 18m at level 6, 27m from level 9. SA.95 notes:
- [ ] **Dive to the bottom of Scar Tarn and stay there for a minute or more** → no air bar counting
  down, no drowning; swimming works as before. SA.96 notes:
- [ ] **Cast it on a group-mate beside you (Shaman or Enchanter 12, Ranger 20, Beast Master 25 also
  have it)** → they get the line and the buff for the CASTER's level, and stay under without
  drowning. SA.97 notes:
- [ ] **A character below the level tries to cast it (a Druid of 5, a Ranger of 19)** → refused, no
  mana spent. SA.98 notes:
- [ ] **Let it run out under water (or die and respawn)** → "You resume breathing."; the air bar
  shows and counts down from full; the drowning comes as before when it is empty. SA.99 notes:
- [ ] **Relog while it is on** → it is gone after the relog (buffs are not kept), and the air is
  what you left with. SA.100 notes:

### E5. Standing on things and the server's jump

- [ ] **Jump on flat ground; hold Space; jump running** → one hop about 1.2 m, the same arc, landing
  where you took off; one jump per landing; it carries you forward, the run neither slowed nor
  sped. ST.39 ST.40 ST.41 notes:
- [ ] **Jump while sitting, swimming and dead; straight up beside a crag or trunk** → no jump
  (stand first); Space rises; nothing; you come back down and never climb it. ST.42 ST.43
  notes:
- [ ] **The Coldrun bridge: on from the south bank, the length of the deck, into a rail, off the
  north end** → the end step taken without a jump (`/loc` about 29 on the deck); smooth over the
  piers; a rail stops you; down two steps, no fall. ST.46 ST.47 ST.48 ST.50 notes:
- [ ] **Swim or wade under the deck; jump under its edge on the bank; jump off the deck into the
  river** → under it between the piers, a pier stops you, never put on the deck from below; your
  head stops at the underside; a short drop, a point or two at most. ST.51 ST.52 ST.53 notes:
- [ ] **A lookout tor: walk into the lowest tier, jump onto it, climb to the top** → it stops you;
  you land on it (about 0.8 m up); every tier reached with no more than one honest jump. ST.60
  ST.61 ST.62 notes:
- [ ] **On the top; off its steepest side** → about 7.3 m above the ground at the foot; you land on
  a lower tier or the ground, about 4 damage from the top, never a death. ST.63 ST.64 notes:
- [ ] **Walk into a spire on a tier; climb past every spire** → it stops you and is too tall to
  jump onto; always room round it. ST.65 ST.66 notes:
- [ ] **A tor from 100 m and from its foot; the other tor** → a rock, not a stack of cakes; the
  slabs and boulders solid, the scree not; the same. ST.67 ST.68 notes:
- [ ] **The Wraith Gate's steps; the Broken Crypt's slabs; onto the Ossuary's dais from several
  sides** → walked, no jump; the same; a walk where it meets low ground, a jump where the hill falls
  away; on it you walk among the spires and arches. ST.71 ST.72 ST.73 notes:
- [ ] **Walk into a spire, an arch's pier and a fallen stone on the dais** → each stops you; you
  walk under an arch's span. ST.74 ST.75 notes:
- [ ] **Trees, crags, house and town walls; Scar Tarn and the Coldrun; `/fly off` over the deck;
  the town and its gates** → they stop you, nothing taller than about 1.2 m is jumped onto; the
  water as before; you land on the deck; no new stops. ST.78 ST.79 ST.80 ST.81 notes:
- [ ] **Mash Space beside a tor's top tier and a crag; jump and walk at the mountains' foot, the
  cliffs and the edge** → no extra height; the top only by the honest jump, the crag never; no new
  way out or up a cliff. ST.89 ST.90 notes:
- [ ] **Jump onto a barrel and a crate in town; onto a low wall; onto a boulder and a low crag** →
  you land and stand on top, walking off drops you; you walk along the wall; you stand level with
  its highest point even where its sides slope. ST.99 ST.100 ST.101 notes:
- [ ] **Climb something tall by stages; stand on a table, bench and cart** → each top within a jump
  of the last is reached, nothing more than 1.2 m over your feet; you stand on each. ST.102
  ST.103 notes:
- [ ] **Walk under a tree from the ground and from a rock; under lanterns, lintels and awnings;
  talk to everyone behind a counter** → the crown never stops you; nothing new at head height;
  every NPC as before. ST.104 ST.105 ST.106 notes:
- [ ] **In a camp, jump onto a crate with a mob on you; stand on a tall crate or roof over a mob that
  cannot reach you and keep hitting it; stand on the Coldrun bridge over a mob on the bank** →
  beside the crate it still hits you; out of its reach it evades (your hits do nothing), walks round
  or comes as close as it can, gives up in about 8 to 12 s and walks home at full health; it never
  circles or waits below you for good (server `31b9238`). ST.107 ST.108
  ST.109 notes:
- [ ] **Log out on the bridge deck, a tor's top, a barrel, a wall and a boulder; log back in each**
  → you come back standing on it, not inside it or dropped through. ST.91 ST.112 notes:

### E6. Obstacles, scenery, sight and the camera

- [ ] **Walk into a field through its gateway, and at the fence elsewhere** → the gateway lets you
  in; the fence stops you everywhere else. OB.43 notes:
- [ ] **The Greywood: run a minute; walk into pine trunks; under a dark tree's canopy in the Spider
  Copse; into a dead tree and a broadleaf on the plain** → trunks stop you and you slide round;
  you walk under every crown; a twisted trunk stops you and you slide round its bends. OB.46
  SM.43 SM.44 SM.45 notes:
- [ ] **Hold forward into a trunk's flat face** → you stop until you steer; a little steer slides
  you round. Say whether it feels acceptable. OB.48 notes:
- [ ] **Walk into bushes, scrub on the Gnoll Flats, large and small boulders, bones** → each stops
  you at its own outline (berries visible on some bushes, the scrub dry twigs over a mound);
  anything under shin height is stepped over. OB.47 SM.49 SM.50 SM.51 notes:
- [ ] **The camps' tents, palisades, standing stones, the crypt's walls, the spires, the wagon
  wreck; between palisade stakes** → each stops you at its own shape; a body fits between stakes a
  body's width apart, not closer ones. OB.49 OB.50 notes:
- [ ] **The Bonepile's ring; over a small skeleton; into a big ribcage; through a beast pile** →
  skeletons of every size in their own poses, beast piles among them, the middle bare; stepped
  over; the ribs stop you, the low pieces are stepped over; the ribs and skull stop you. SM.54
  SM.55 SM.56 SM.57 notes:
- [ ] **The horned and antlered beast skulls; a road a while; the Barrow, the Ossuary, the Broken
  Crypt** → horns curl, antlers branch; now and then a skeleton off the verge, never on it; each a
  ring of the dead with its middle clear. SM.58 SM.59 SM.60 notes:
- [ ] **The Greywood's stands; a colossal tree; from the town's north wall** → pines of several
  shapes, tall ones among them, thin grass; about one in 40 well above the rest; past about 450 m
  simple cones with no jump in size. SM.41 SM.42 SM.46 notes:
- [ ] **An open meadow; turn quickly and run; the Greywood, the steppe and the hills; a road, the
  town, a field and a camp's middle; walk through grass** → thick grass fading by about 60 m; no
  gaps ahead; thin under trees, straw on the steppe, sparser up the hills; no grass on any of them;
  nothing stops you or hides. SM.64 SM.65 SM.66 SM.67 SM.68 notes:
- [ ] **Run five minutes anywhere watching for a snap or a pull** → none; a pull at one spot means
  the client and server disagree: note `/loc` and what stands there. OB.52 notes:
- [ ] **Cast at a mob with a house or the town wall between you; step clear and cast again** →
  "You cannot see your target." before the bar, no mana; then it lands. OB.60 OB.61 notes:
- [ ] **A single trunk exactly between you; a tall bush or big boulder; a crag; over a gravestone,
  fence or small rock; across a skeleton or through grass** → refused, a step aside and it lands;
  refused; refused, clear it and it lands; lands; lands. OB.62 OB.63 TS.47 SM.72 SM.73
  notes:
- [ ] **On flat ground in the wood, a mob 20 m off under the trees; from high ground down at a mob
  under a crown; right beside a small tree on a slope, uphill of its trunk** → lands; refused when
  the crown is in the line (too strict?); it casts. OB.64 OB.65 OB.66 notes:
- [ ] **Under a face, cast at a mob on top out of sight (the plateau's lip from its foot)** → "You
  cannot see your target.", no mana. Z4.94 notes:
- [ ] **A bow at a mob behind a wall; stand behind a house from an idle mob inside its aggro
  range** → the arrow misses (and is spent); it does not notice you until it can see you. OB.67
  OB.68 notes:
- [ ] **Pull a mob and run behind a single tree; round a tor** → it slides round and keeps coming;
  your hits land (no "evades"). OB.71 TS.102 SM.61 notes:
- [ ] **Pull a mob and stand behind a house; behind the middle of a long fence; run from one
  through the wood half a minute** → it walks the wall and comes round (attacks may read "evades"
  while it goes round); the shorter way, no dithering; it keeps chasing past the trees. OB.72
  OB.73 OB.74 notes:
- [ ] **Pull a mob to the town wall from outside and stand inside away from a gate** → it cannot
  reach you: evading after about a second, home after about eight, healing; never killed through
  the wall. OB.75 notes:
- [ ] **Fight a camp's mobs among their tents and walls; watch the camps and the wood's wanderers a
  few minutes** → fights work, no mob hangs on scenery long; no mob stands inside a tent, rock,
  wall or trunk; animals walk round trunks. OB.76 OB.77 OB.78 notes:
- [ ] **Stand on a cliff's top with a mob at its foot and hit it** → after a second it evades,
  after eight it walks home. TS.101 notes:
- [ ] **Summon a pet against a wall; run round a house with it following; `/pet attack` a mob with a
  wall between them** → it appears on your side; it follows round (warps to you after eight
  seconds lost); it goes round or gives up, never through. OB.79 OB.80 OB.81 notes:
- [ ] **Log out against a wall and in; bind, die, respawn; Gate; be resurrected at a corpse beside a
  wall or tree** → you stand outside the wall; on free ground each time; beside the corpse, not
  inside. OB.84 OB.85 OB.86 OB.87 notes:
- [ ] **GM: Fling 20 m beside a house; spawn a mob facing a wall at arm's length** → you come down
  beside it, or on it now that every solid is stood on; the mob on free ground. OB.88 OB.89
  notes:
- [ ] **Back to a house, the town wall, a tent, a large crag; trunks behind you in the wood; zoom
  out and orbit beside a building; land by a building and back up to its wall** → the camera comes
  in front, never through; it does not jump at trunks; it slides along; it comes in at the wall.
  OB.92 OB.93 OB.94 TS.49 GF.99 notes:
- [ ] **Left-click a mob beyond a building's corner, visible past it** → targeted as before.
  OB.95 notes:
- [ ] **Melee, casting, looting, trading, banking in the square** → as before. OB.103 notes:
- [ ] **Frame rate in the town, the thickest Greywood, the Bonepile's ring, looking across the flats
  from the plateau; pop-in while running** → note the numbers and the machine; nothing crawls;
  trees switch at about 450 m (say if distracting). SM.76 Z4.134 Z4.136 notes:
- [ ] **Night; from the east road at dusk** → the fires, the barrow's door and the Wraith Gate's
  light, the town's windows glow; the Ossuary's spires on the skyline over the town. Z4.138
  Z4.140 notes:

### E7. Wildlife (24 game hours spread over the sitting)

- [ ] **A lap of the meadows 200 to 400 m out; watch one from 20 m a minute** → Field Rats and Grass
  Snakes away from any camp; it stands 5 to 25 s, ambles 20 to 80 m facing its way, stands again.
  WW.43 WW.44 notes:
- [ ] **Ten minutes at a town gate (or a slow circle at 150 m)** → no animal comes inside 150 m on
  its own (the town sheet's wildlife row is the same check; mark both). WW.45 notes:
- [ ] **Each band in the table; their walks on the hills** → the listed animals at about the listed
  levels (`/con`); none on or down a cliff face. WW.46 WW.47 notes:
- [ ] **Walk past a Prairie Wolf pair or a Brown Bear at 10 m; stand by a Grass Snake and a Black
  Bear; hit the bear; nuke a snake from 30 m; hit one mid-walk** → it turns on you; nothing; it
  fights back; it comes for you; the hit lands (not "evading"). WW.50 WW.51 WW.52 WW.53
  WW.54 notes:
- [ ] **Field Rats near a starter camp** → they join a fight only within about 6 m. Say if they make
  the first camps too hard. WW.55 notes:
- [ ] **Outrun a wanderer past its 35 m leash; pull one toward the town and let it go** → "evades"
  as it turns back, it walks to about where the fight began and heals; it walks back out. WW.58
  WW.59 notes:
- [ ] **Kill a wandering wolf, bear, adder or viper, rat** → wolf, bear, snake, rat loot; no coin.
  WW.62 notes:
- [ ] **Wolf quest active, a wandering wolf; rat quest active, a Field Rat then a Plague Rat at the
  Warrens; the rat quest's objective text** → a tick; none, then a tick; "Kill plague rats at the
  Rat Warrens". WW.63 WW.64 WW.65 notes:
- [ ] **A wolf pair or three; hit one from range** → one leads, the rest trail and stop when it
  stops; every packmate within about 30 m comes. WW.68 WW.69 notes:
- [ ] **Kill one of a pack, back off 80 m, wait three minutes; kill a whole pack and wait; kill a
  lone wanderer and stand on the spot five minutes** → a replacement beside the survivors (not
  while you are within 60 m); a fresh pack elsewhere in the band, never beside you; no
  reappearance beside you. WW.70 WW.71 WW.74 notes:
- [ ] **At 21:00 in the near basin, the outer basin and the barrow hills; kill a Bat and a Shade;
  stay by a night animal through 05:00, then walk out and back; fight one across dawn; by day** →
  Bats; Wandering Shades; Barrow Shades; bat loot and no coin, coin and no animal loot with an
  undead kill's faction and alignment; it stays while seen, gone when you return; it does not
  vanish mid-fight; no Bats (but the Cave Bat camp) and no Shades. WW.77 WW.78 WW.79 WW.80
  WW.81 notes:
- [ ] **An Enchanter charms a wolf from a pack and waits past its respawn time** → the pack does not
  refill while the charm holds; when it ends the wolf comes for you. WW.88 notes:
- [ ] **Charm a wanderer (or a camp mob), walk it to the town gate (or away from its camp), let the
  charm end, then quit with the window X and log back in** → the animal walks back out to where
  it was charmed; the returned mob is back at or walking to its spawn, not where the pet stood.
  WW.89 CN.37 notes:
- [ ] **A pet parked with `/pet guard` in the wilds** → passing wanderers find and fight it. WW.91
  notes:
- [ ] **A camp pull, a camp respawn, a charm on a camp mob and its return, a Beast Master's warder**
  → all as before. WW.94 notes:

### E8. The zone, the camps and the compass

- [ ] **Bonepile, Wolf Run, Rat Warrens; Shallow Graves, Gnoll Raider Camp; Boar Thicket, Bat Hollow
  and Sable** → skeletons among the bone heaps, wolves at the rocks, rats at the burrows; skeletons
  among the graves, raiders by the tents and fire, the wagon wreck by the east road; boars in the
  scrub, bats in the hollow, Sable at the crag. Z4.99 Z4.101 Z4.103 notes:
- [ ] **Bandit Outpost; Rotfang's Den; Festering Mound, Spider Copse and the Crawler** → scouts on
  the knoll by the lookout and stake wall; dire wolves among the stones, Rotfang at the lair;
  zombies on the sick ground, spiders under the webbed trees, the Crawler at its pit. Z4.105
  Z4.106 Z4.107 notes:
- [ ] **The Broken Crypt; the Gnoll War Camp and Greth; the Undying, the Ossuary, the Wraith Gate**
  → champions in the ruin in the wood's bowl; brutes in the stake ring (gate north), Greth at the
  big tent; each at its place. Z4.109 Z4.110 Z4.112 notes:
- [ ] **A quest per giver (wolf_threat, rat_infestation, gnoll_raiders, rotfang_hunt)** → the
  targets where the dialogue says, the kills count, the turn-in pays. Z4.114 notes:
- [ ] **Die at the war camp (1.5 km) and respawn** → at your bind; the corpse where you died; the run
  back is the walk it looks like. Z4.119 notes:
- [ ] **Drop an item in the Greywood, walk 400 m away and back; `/camp` at the Ossuary and log
  back in** → still there to pick up; at the Ossuary, on the ground. Z4.129 Z4.131 notes:
- [ ] **In the square face the Greywood ridge, `/sense`; face the east gate, `/sense`; watch a
  sunset from the east gate** → "North", the Gnoll Raider Camp's road on your right; "East", the
  sun rising behind that gate; it sets over the western hills. Z4.211 Z4.214 Z4.74 notes:
- [ ] **`/loc` in the square, walk north and `/loc`, then east; `/loc raw`** → the first number
  grows north, the second falls east, the third is height; "Your world position is x, y, z", z
  falling north. Z4.216 Z4.219 notes:
- [ ] **The comp map beside the game; walk the town's walls from outside** → every camp where the
  map has it, on the same side; battlements outward, the NPCs facing the square, each signpost
  pointing out along its road. Z4.220 Z4.224 notes:

### E9. Despawn All (GM)

- [ ] **Stand where two despawned mobs were and Tab; press it beside a camp; with nothing around**
  → nothing to target, nothing hits you for half a minute; the camp empties and refills on its
  usual timer; "Despawned 0 enemies." DA.30 DA.31 DA.32 notes:

### E10. The Coldrun, the town on its rise, the bridges and the Great Tor (shipped 2026-12-14)

The old Coldrun is now **the Eastrun**, and Scar Tarn sits at 19 m (it was 29): read the E4 rows
that name the Coldrun's chute, ford and bridge as the Eastrun's, and expect a higher drop from the
Long Scar to the tarn. Places and `/loc`s are in the source sheet's table.

*The town on its rise:*

- [ ] **Log in a new character** → the square, with `/loc`'s height about 10; the six people stand
  on the ground, not sunk or floating. CG.31 notes:
- [ ] **Walk out of each gate and on down to the land** → the road slopes down off the rise; you
  walk it without a step you cannot take and without falling. CG.32 notes:
- [ ] **Run straight down the rise's side away from any road** → a slope you can run down, no fall
  damage; walking back up it works. CG.33 notes:
- [ ] **Pull a mob from the nearest camp up the rise to a gate** → it follows up the slope and
  through the gate; one that cannot reach you evades and goes home. CG.34 notes:

*The Coldrun and its gorge:*

- [ ] **Walk the north road from the town: over the Tarn Bridge, then into the pass** → the road
  keeps to the pass's east side; the gorge opens on your left (the west), deep, with the river at
  its bottom. CG.37 notes:
- [ ] **Stand at the gorge's lip and look down; walk along it** → rock walls, the river below;
  nothing stops you at the edge (no rail). CG.38 notes:
- [ ] **A GM with full HP steps off the lip at its deepest** → you land on the dry bank, not the
  water, and the damage is what the drop's height costs (`fall` in the journal); a low-level
  character can die of it. CG.39 notes:
- [ ] **From the gorge's floor, get out** → you can swim or wade out downstream (towards the town)
  or up into the Greywood; you cannot climb its walls, and nothing leads past the ridge. CG.40
  notes:
- [ ] **Swim down the rapids to the Meeting Pool** → the current carries you; foam where each run of
  rapids ends. CG.41 notes:
- [ ] **Follow the Lower Coldrun past the west wall to the Town Mere; swim in the mere** → it swims
  like any lake; the air bar and drowning as elsewhere. CG.42 notes:
- [ ] **Up at the north door, find the spring** → the Coldrun starts there and runs south through
  the Greywood's west side. CG.43 notes:

*The east waters:*

- [ ] **Find the Eastrun (the river once called the Coldrun) and swim in it** → as before: a current
  that carries you, headway upstream. CG.46 notes:
- [ ] **Follow the Merebeck from Coldrun Mere into Scar Tarn** → a stream you can swim; Scar Tarn's
  surface sits lower than it did (19 m, was 29), and the Long Scar's drop to it is higher. CG.47
  notes:
- [ ] **Follow the Tarnrun out of the tarn, round the Meadow Tor, to the Meeting Pool** → a stream
  all the way; no rock stands in its channel. CG.48 notes:

*The bridges:*

- [ ] **Tarn Bridge: walk over it, step into a refuge, walk into a parapet** → the deck's steps
  carry you up and down without a jump; the refuges are floors you can stand in; the parapets stop
  you. CG.51 notes:
- [ ] **Tarn Bridge: swim under each arch** → you pass under; the piers stop you; no gap in the
  stone anywhere you look. CG.52 notes:
- [ ] **Eastrun Bridge: walk over the hump, then swim under its arch** → the steps carry you over;
  underneath you pass below the arch; the deck meets both banks with no gap. CG.53 notes:
- [ ] **Barrow Bridge: walk through it, then swim under it** → the roof keeps the camera inside with
  you; underneath, the stone piers stop you and the gaps between them are open. CG.54 notes:
- [ ] **Stand on each bridge over a mob on the bank** → the mob comes up the approach and onto the
  deck, or evades after a second if it cannot reach you; it never stands under you unhurt for good.
  CG.55 notes:

*The Great Tor:*

- [ ] **Climb the Great Tor to the summit** → every ledge can be reached from the one below by a
  step or a jump; nothing stops you halfway with no way on. CG.58 notes:
- [ ] **At the summit, look round** → the zone laid out below; nothing draws through the rock. CG.59
  notes:
- [ ] **Step off a high ledge (a GM with full HP)** → the fall costs what its height costs, as
  anywhere. CG.60 notes:
- [ ] **Climb out of reach of a mob that followed you** → it evades after a second and goes home
  after eight; it never stands below you unhurt. CG.61 notes:

*Regression:*

- [ ] **Server journal after the sitting** → no `ERROR`, no panic; `slope_refusals` only where
  someone pushed at a cliff or a rock. CG.64 notes:

### E11. The coast and the open sea (shipped 2026-12-16; the ripples 2026-12-16)

The Sundered Bay in the zone's south-west corner: a sand beach between rocky headlands, a wreck,
upturned boats and driftwood, the Mere Outflow from the Town Mere to the bay, and past the open
sea line (north -1550, or -1750 west of 1020) a swimmer tires. Places and `/loc`s are in the
source sheet's table; the journal anchor is `drowning`.

*Getting there:*

- [ ] **Walk south-west from the town toward the coast** → the land eases down to low dunes and a
  sand beach; no cliff or wall on the way. CO.37 notes:
- [ ] **Follow the Mere Outflow from the Town Mere** → a river runs down a shallow valley to the
  bay; it can be waded and swum like the other rivers, and its mouth meets the sea. CO.39 notes:
- [ ] **Look along the coast** → sand, darker at the water's edge; the headlands either side are
  rock cliffs down to the water; no trees or grass on the sand. CO.41 notes:

*The water:*

- [ ] **Walk into the sea** → you wade, then float and swim, as in the lakes. CO.45 notes:
- [ ] **Dive in the bay** → you reach the sea bed (sand, at most about 16 m down before the open
  sea), your air runs down, and the screen washes under water. CO.46 notes:
- [ ] **Look up from under water** → the surface from below, a bright window overhead, as in the
  lakes. CO.48 CO.112 notes:
- [ ] **Swim along the headland cliffs** → the cliffs stop you; you cannot climb them out of the
  water. CO.49 notes:
- [ ] **Swim back and walk out up the beach** → you stand and walk on the sand. CO.51 notes:
- [ ] **Falls into the bay** (GM fling over deep water) → a fall into 2 m or more of water costs
  nothing. CO.94 notes:

*The open sea (nothing tires a swimmer since 2026-12-17):*

- [ ] **Swim south past the open sea line (`/loc` north -1550) with your head out of the water**
  → no bar appears and nothing hurts you, however long you stay. CO.54 notes:
- [ ] **Sit afloat out there for a minute** → you stay seated where you are, treading water;
  no bar, no damage. CO.56 notes:
- [ ] **Dive in the open sea** → the Air bar runs down as anywhere; come up and it fills.
  CO.58 notes:
- [ ] **(A Druid 6+) Enduring Breath in the open sea, under water** → you breathe there as
  anywhere. CO.60 notes:
- [ ] **Keep swimming out to the edge of the map** → you stop at the plate's edge; nobody swims
  off the map. CO.62 notes:

*Death at sea:*

- [ ] **Drown (or die) in the bay** → your corpse lies on the sea bed under you, within a dive of
  the surface, and can be reached and looted. CO.67 notes:
- [ ] **Die in the open sea** → the corpse is on the bed there; note how deep it is, and whether
  you can reach it before you tire. CO.69 notes:

*The beach and a creature at the waterline:*

- [ ] **The wreck** (`/loc` about -729, 1302) → a hull on its side with ribs and a broken mast
  beside it; you can climb on it and step off. CO.73 notes:
- [ ] **The upturned boats and driftwood** → you can stand on them and walk round them; nothing
  floats or sinks into the sand oddly. CO.75 notes:
- [ ] **Look for flickering faces** on the wreck, boats or logs → none. CO.77 notes:
- [ ] **Pull a creature to the beach and swim out** → it follows to the water's edge, stops where
  it would have to swim, and gives up; while it stands there it cannot be hurt. CO.86 notes:

*The horizon and the ripples (the ripples are the `13d83f0` zip's):*

- [ ] **Stand on the beach and look out to sea** → the water runs to a clean horizon; no edge or
  gap where the sea ends. CO.80 notes:
- [ ] **(GM) Fly high over the bay and look out** → note how the far sea looks from height (the
  horizon is a plain plane for now; a later pass dresses it). CO.82 notes:
- [ ] **From the high ground behind the beach (or GM flight about 30 m up), look out over the
  bay** → no grid of crossing lines and no stripes toward the horizon; the far water is smooth
  with a soft shine. CO.104 notes:
- [ ] **Stand at the water's edge for a minute** → the ripples run mostly one way, calmer and
  rougher patches drift slowly across, and nothing repeats; no straight lines or seams across the
  water. CO.107 notes:
- [ ] **The lakes and the rivers** → the same ripples; the rivers' foam (the Eastrun's drop, the
  river mouths) as before. CO.110 notes:
- [ ] **Your frame rate looking out over the open sea** → no drop you can feel against the
  previous zip (the new ripples do more work per pixel and have not been timed). CO.114 notes:

## Part F — Two seats (A and B; two-boxing works; B on the plain account where a row says so)

### F1. Groups

- [ ] **A: `/invite` B in lower case; `/invite Nobodyhere`; `/invite` yourself; target B and the
  panel's Invite** → "You invite <B as spelled> to join your group." once and B's invitation;
  "Nobodyhere isn't online." and no invite line; "You cannot invite yourself."; the same invite line
  once. CC.39 CC.42 CC.43 CC.44 CC.45 notes:
- [ ] **B: `/accept`, then `/accept` again** → "You have joined the group." once, both panels show
  it; "No pending group invite." CC.46 CC.47 notes:
- [ ] **The group forms** → each sees the other's row with level and class ("3 CLR") and its own
  the same way, no "Lv 0"; all bars fill at once. GL.30 GL.32 notes:
- [ ] **One seat levels up; a character of 6 or more dies and de-levels** → the partner's row shows
  the new level within a second, the leveller's own too, no bar blinks to empty; after the death the
  level the death left. GL.36 GL.38 GL.39 GL.40 notes:
- [ ] **A third character beside the pair while one levels** → nothing on the outsider's screen.
  GL.44 notes:
- [ ] **A: `/loot ffa`, `/loot rr`; B: `/loot ffa`** → "Loot mode set to Free-for-all." then "...
  Round Robin.", `/loot` reports it on both; "Only the group leader can set the loot mode." CC.50
  CC.51 notes:
- [ ] **B: `/autosplit off`, again, then `on`; B ungrouped toggles it** → B "Auto-split loot: off"
  and A "<B> set auto-split off."; B the line again and A nothing; B "on" and A the notice; only
  B's own line, no notice anywhere. CC.52 CC.53 CC.54 CC.65 GO.174 GO.175 GO.176
  GO.177 notes:
- [ ] **A: `/kick Nobodyhere`; `/kick` B in lower case; B `/leave` while ungrouped** → "Nobodyhere
  isn't in your group." and no removed line; "<B> has been removed from the group." once, B's panel
  clears; "You aren't in a group." CC.57 CC.58 CC.59 notes:
- [ ] **Regroup, B `/leave`; A, alone after, `/leave`** → "You have left the group." once, A's panel
  loses B; one line or the other, never both, never silence. CC.60 CC.61 notes:
- [ ] **Leave, a kick, pass leadership, change the loot mode, log one seat out while grouped** →
  each roster change shows on both panels (the survivors' rows refill; the gold border moves; [RR]
  and [FFA] switch); the logged-out row drops. GL.49 GL.52 BG.34 notes:
- [ ] **(Three seats, optional) A, B and C grouped: C `/leave`; regroup, A `/kick C`** → A and B keep
  a two-person roster both times; C's window clears. T6.50 T6.52 notes:
- [ ] **B 150 m from the camp while A kills; at 250 m; coin with `/autosplit` at both; A and B 150 m
  apart in the 4 km zone** → B gets the XP and the journal tick, `members=2`; nothing, `members=1`;
  `recipients=2` then `1`. Note which camps a group-mate in town would share from inside 200 m.
  SR.28 SR.29 SR.30 SR.31 Z4.124 notes:
- [ ] **A and B grouped, kill a Gnoll Raider: B only heals (or casts one nuke); watch A turn in a
  quest** → both get the three faction lines, only the killer's alignment moves; B gets no line
  for A's turn-in. FA.55 FA.62 notes:
- [ ] **A group-mate's DoT finishes a mob A tagged first** → the usual kill credit and split.
  DT.45 notes:
- [ ] **A is interrupted with B watching A's mana in the group panel; A uses a skill** → B's copy
  drops by the same N; B sees A's stamina drop at the moment of use. IC.39 AS.40 notes:
- [ ] **A heals B at the instant B dies** → refused with its reason, mana kept. XP.53 notes:

### F2. Tells, the chat line and inspect

- [ ] **On A before any tell, `/r hello`; B `/tell A hi`, A `/r hello back`; A `/r` alone and
  Enter; `/reply`** → "No one has sent you a tell yet.", nothing sent; A "You -> B: hello back", B
  "A tells you, 'hello back'"; the line on `[Tell: B]` and a message reaches B; the same. TR.30
  TR.31 TR.32 TR.33 notes:
- [ ] **TAB on an empty line with one sender; with two (C most recent); `/tell B where are you` then
  TAB; to a never-sender then TAB; `/say hello` then TAB; TAB with the line closed** → `[Tell:
  B]`; C, B, C; the name changes and the words stay; nothing changes; nothing, the line stays open;
  enemy targets cycle. TR.36 TR.37 TR.38 TR.39 TR.40 TR.41 notes:
- [ ] **`/tell B hi`, `/t B hi`, `/tell B` alone, `/tell` bare** → both send; the line on `[Tell:
  B]`, nothing sent; the usage line. TR.62 notes:
- [ ] **Beside B, target and `/inspect`; at more than 30 m; back in range** → the window with B's
  name and gear; a "too far" line, no gear; it works again. IR.41 IR.42 IR.43 notes:
- [ ] **Right-click B from a few metres; from beyond 20 m; right-drag from B; the both-button run
  over B; `/inspect`; left-click B** → B targeted and the window opens; targeted, "You are too far
  away to inspect B."; the camera turns; you run, no window; as before; targets only. TR.44
  TR.45 TR.46 TR.47 TR.48 TR.49 notes:
- [ ] **A `/con`s B; then with no target `/con`** → "You cannot consider that."; "You must target
  something to consider it." FA.50 notes:
- [ ] **B sees A's song icons on A's frame** → the right timers. BD.52 notes:
- [ ] **B beside A: A drinks, A auto-eats; B's own bars meanwhile** → B sees the `Glug, glug,
  glug...` and the bite emote; B's bars never move. HW.42 HW.43 HW.45 notes:

### F3. PvP and binding others (both `/pvp on`)

- [ ] **B swings at A, in reach, until one misses** → A's log shows "B misses you." GO.169
  notes:
- [ ] **B (Druid or Ranger) snares A, A runs** → slow on A's screen without snapping back (note a
  snap). CA.31 notes:
- [ ] **More than 30 m apart, A nukes B; step in and again** → refused, no damage; then it lands.
  IR.78 notes:
- [ ] **B sits, A swings bare fists; B sits, A casts a direct-damage spell; a DoT on a seated B** →
  B's first seated hit is exactly A's fist max (4 + STR/5) and B stands; B stands from the spell;
  the first tick stands B. SC.38 SC.39 SC.40 notes:
- [ ] **Entangle B; kill B's warder (or a charmed mob)** → B's bar drops 3 every three seconds, A
  sees "Entangle for 3", it ends on time; no XP, no bag, no coin. DT.62 DT.59 notes:
- [ ] **Not grouped, A casts Bind Affinity on B; grouped, on B dead in the square** → "Cast failed:
  You can only bind yourself or a group member.", mana kept; "That target is no longer here." BI.47
  BI.50 notes:
- [ ] **A Druid 16 grouped with B within 30 m casts Evacuate; with B 40 m off; with an ungrouped
  player beside** → both land in the square (`moved=2`); only the caster moves; the stranger stays.
  BI.54 BI.55 BI.56 notes:
- [ ] **(Optional) A offers a NO DROP Trainee's weapon in a trade** → the same NO DROP line; B sees
  nothing offered. PD.96 notes:

### F4. Combat together

- [ ] **B watches A's cast refused inside its cooldown** → B sees nothing. CH.22 notes:
- [ ] **A Entangles a mob and camps out; B watches** → the ticks stop when A's body reaps. DT.51
  notes:
- [ ] **B targets the mob A charms; B targets a different mob; B auto-attacking it** → B's target
  stays on it as A's pet; B's does not move; B moves to the pet and auto-attack turns off ("Auto
  attack is now OFF."), no "Unable to attack" spam. CR.27 CR.29 CR.31 notes:
- [ ] **A camps or quits while B targets A's pet** → B's target moves to the mob walking home.
  CR.43 notes:
- [ ] **B targets A, A targets a mob; A presses Esc** → B's target-of-target shows the mob and
  follows a retarget; then empties. CR.52 CR.54 notes:
- [ ] **A beats a mob to a sliver, B (Enchanter) charms it, lets it end, and finishes it** → the
  kill credit goes by damage, A included. WW.90 notes:
- [ ] **A presses Despawn All with B beside; B's warder and a charmed mob in view; A's unlooted
  corpse; B 300 m off fighting** → B loses the same mobs at once; the pets stay and work; the corpse
  stays lootable; B's fight carries on. DA.35 DA.36 DA.37 DA.38 DA.39 notes:
- [ ] **A dies; B (a Cleric 20) casts Resurrection (Minor), A accepts** → summoned to the corpse,
  the XP refund, "You are exhausted.", HP to a quarter, mana zero. RS.34 notes:
- [ ] **Accept while already below a quarter; a second res inside five minutes; decline one** → HP
  stays, mana zero; the sickness restarts at five minutes (one entry), a quarter again; nothing.
  RS.35 RS.37 RS.38 notes:
- [ ] **The sheet and buff bar right after accepting; with a stat buff or gear on** → STR, AGI,
  INT, WIS and CON lower by the level's fraction (DEX and CHA unchanged), "Resurrection Sickness"
  with five minutes; the same cut with buffs or gear. RS.41 RS.42 RS.43 notes:
- [ ] **A heal and another stat buff while sick; five minutes later; relog while sick** → both land
  and add up; "You feel your strength return.", the sheet exact again, the entry gone, regen normal
  throughout; the sickness gone after a relog. RS.49 RS.50 RS.36 RS.44 RS.45 notes:
- [ ] **Respawn at bind without a res** → full HP and mana, no sickness. RS.48 notes:

### F5. Seeing each other (after the Gnome animation's merge, if it is before the door)

- [ ] **A logs in while B watches** → A appears facing where A logged out and never turns on its
  own, on both screens. PD.141 notes:
- [ ] **A and B within 10 m away from any camp; A sits; stands; sits and steps; sits and B hits A** →
  each sees the other; B sees A seated within half a second (A too, in third person); standing;
  standing as A moves; A stands on both screens. PR.29 PR.32 PR.33 PR.34 PR.35 notes:
- [ ] **A taps sit and stand fast, ending seated** → no flicker storm on B; within a second A shows
  seated. PR.36 notes:
- [ ] **A crouches still, walks crouched, stands** → crouched and leaning, lower than standing and
  taller than seated; moving crouched; upright. PR.39 PR.40 PR.41 notes:
- [ ] **A seated: B camps and logs back in beside A; B walks out of view and back** → A is already
  seated the first time B sees A, and on return. PR.44 PR.45 notes:
- [ ] **A swims into Scar Tarn (`/loc` 478, -890), dives and comes up, climbs out, with B on the
  bank; both swim and A heals B** → B sees A face down just under the surface, going down and up
  with no jitter and no bed-walking, then standing; the heal lands. PR.48 PR.49 PR.50 TS.80
  TS.81 notes:
- [ ] **A swims, starts, stops and dives; A drifts down the Coldrun** → B sees the same gathering of
  way and drift, no rubber-banding on A; carried smoothly. SA.89 TS.134 notes:
- [ ] **The GM takes off, flies past and lands** → upright in the air and on the way down, standing
  after; no sliding on the ground. PR.53 PR.54 GF.63 notes:
- [ ] **The Monk feigns death until it lands, then moves; A sits then dies, respawns and walks
  back** → lying flat, then standing; falls over whole, then standing. PR.57 PR.58 PR.61
  PR.62 notes:
- [ ] **A jumps; A sits, stands and jumps at once; A presses jump twice fast (the second in the
  air) and while swimming in deep water** → B sees A rise and fall once at the height A sees, no
  second hop; stand and hop, landing standing; a hop only for jumps A really makes (the terrain
  session's next deploy). PR.65 PR.66 ST.84 ST.110 notes:
- [ ] **A on the bridge deck, a tor's top, a barrel and a wall; under the deck** → B sees A standing
  on each, not sunk or floating; under it, not on it. ST.85 ST.86 ST.113 notes:
- [ ] **B runs at a wall and round a tree; both run through the wood a minute grouped** → they stop
  and slide as on their own screen, no body inside anything; positions agree. OB.98 OB.99 notes:
- [ ] **Both on one meadow (optional)** → the same tufts in the same places. SM.69 notes:
- [ ] **B walks out of sight and back; stands still at a door while A watches from 50 m; both group
  and kill at the Bonepile** → they vanish and reappear cleanly, a chasing mob with them (say how
  the 120 to 240 m view feels); on the ground at the cliff's foot; each where they are, nobody
  floating. Z4.126 Z4.188 Z4.227 notes:
- [ ] **B behind a building; back into view; targeted by A, then behind it; grouped, behind a wall;
  in the open at 30 to 40 m** → the plate hides with B; it is back at once, readable; the plate
  hides, A's target frame still shows B; hidden too; clear, not clipped by B's head. NP.22 NP.23
  NP.24 NP.25 NP.26 notes:
- [ ] **A mob, an NPC and a corpse behind walls; damage numbers in a fight** → hidden; hidden; the
  corpse label hidden; numbers still float over everything. NP.29 NP.30 NP.31 NP.32 notes:
- [ ] **A swims out past the coast's open sea line and sits there while B watches from the
  beach** → B sees A swimming, then treading water; nobody has a bar. CO.88 notes:

### F6. The plain account (B never GM)

- [ ] **B `/fly`; B moves a faction slider and presses Set; B `/damage 5`; B clicks Full Heal or
  `/heal 50`** → "Flight is not available." and no journal or `gm_actions` row; nothing changes,
  nothing printed, no `GM set own faction standing` line; the request line and nothing happens to
  the HP; nothing server-side, no `admin_report` row. GF.64 FA.73 CC.67 IR.52 notes:
- [ ] **A (GM) `/damage 5`, then `/heal 5`** → "Requested 5 damage to yourself from the server." and
  HP -5; "Requested a heal of 5 from the server." and it returns. CC.66 notes:
- [ ] **`/pvp on`, `/pvp off`, ten seconds, `/pvp`; pull the network cable and type `/pvp on`** →
  "PvP override: on", "off in 10 seconds", "off", "on", each once; no line while disconnected, the
  disconnect notice as usual. CC.64 CC.70 notes:
- [ ] **Across F1 to F6, no command printed two lines for one success; then `/sit`, `/loc`, `/con`,
  a `/tell` and `/r`** → true; all as before. CC.71 CC.72 notes:

### F7. The final zip in every friend's hands

- [ ] **Every friend in the group logs in once on the final zip, with the R720 on its matching
  server** → each reaches the world; each login screen's stamp (bottom right) is the final zip's
  sha, with no `-debug` and no `UNSTAMPED BUILD`. notes:

## Part G — The operator, the record and the journals

- [ ] **`admin_account` with no arguments; from the source tree on the R720** → every account with
  flags, characters and live sessions; an error opening the database, and no new `world.db`
  there. IR.57 IR.66 notes:
- [ ] **Ban a throwaway (logged out) with a reason, log in as it; `admin_account` again; unban, log
  in** → refused with "testing the ban tool"; `[BANNED]` with the reason; it works. IR.58 IR.59
  IR.60 notes:
- [ ] **Ban it while its character is in the world, with the other seat watching; log it back in**
  → kicked within about ten seconds (`banned account kicked from the world`), the notice shows the
  reason, no countdown; the body stands about 30 s, then vanishes; refused with the reason. Unban
  after. IR.61 RC.31 IR.64 IR.65 notes:
- [ ] **Restart the server with a character in the world** → within about 15 s the screen dims and
  the centred Disconnected panel shows a plain reason, the relogin hint and Quit; nothing behind
  it can be clicked; the "Disconnected: ..." line in chat too. IR.62 WC.56 notes:
- [ ] **`/camp` to completion** → the game closes; no notice flashes on the way out. IR.63 notes:
- [ ] **Close with the window X, relaunch and log in after about 12 s; watch it; log in at "now"; a
  second client while the first plays** → "You can log in again in N s." counting down, no old
  "about Ns" sentence, then "You can log in again now."; the login works; refused with "You
  already have a character in this world." and no countdown. RC.24 RC.25 RC.26 RC.27
  RC.30 notes:
- [ ] **Note `/factions`, bank a pouch with things in it, log out, `sudo systemctl restart
  projectdawn`, log in** → the same standings and alignment; the pouch and its contents there.
  FA.85 VG.81 notes:
- [ ] **(Optional) `PD_NO_ROAMERS=1` in `.env`, restart; remove it, restart** → `roamers=off`, the
  camps there, nothing wanders; then back. WW.84 notes:
- [ ] **Click a dev button rapidly for a few seconds** → no "rate limited" line. IR.84 notes:
- [ ] **`admin_report` after parts B to F** → the GM actions newest first with your account and
  character, `give` / `heal_self` / `dev_spawn_mob` / `give_coins` / `dev_despawn_enemies` (with
  your position) / one `fly` per toggle, every row `via=gm`, none `dev`, none for the plain account;
  the crafting-materials give one `give` row per item with no `audit_overflow`; `bank_in` and
  `bank_out` rows (a banked pouch a row for it and each stack inside); one `shoot` row per arrow;
  the check card balanced. IR.49 IR.50 IR.51 DA.42 GF.69 VG.82 PD.200 notes:
- [ ] **The journal for every sitting** → no `ERROR`, no panic; no `bank deposit placed less than
  it sized`; no `inside the global cooldown` lines from honest play; `drowning` lines only where a
  body was under with no air; a `faction standing changed` line for every faction chat line and
  `alignment tier changed` where a tier flipped; `slope_refusals` only in minutes spent at
  cliffs. OB.105 TS.87 SA.108 FD.45 ST.94 ST.114 VG.89 WW.96 FA.86 GC.45 SM.77
  Z4.146 notes:
- [ ] **The `world health` lines with everyone online** → `over_budget=0`, the median tick in low
  single milliseconds with 124 to 138 mobs, the worst no worse than 13 ms. TS.103 WW.95 notes:
- [ ] **`debug.log` and the console after each sitting** → no script errors, no `Nonexistent
  signal`, no red line. WC.61 CR.68 notes:
