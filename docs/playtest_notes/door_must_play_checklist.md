# Door Must-Play Checklist: the short list for Friday January 15

The only sheet that has to be played before the friends' evening. Cut on 2026-12-28 (user: "Go
ahead and cut testing to a short must-play list") from the master sheet and every newer one,
about 1,200 open rows. A row is here because, if it failed, it would do one of four things: end
the evening, lose or double somebody's items, let somebody cheat, or strand a new player.

**Everything else waits until after the door.** The other sheets stay as they are, nothing in
them is ticked or thrown away, and any of them can still be played for fun.

**The build:** server `17cc839` (live since the evening of December 30) and the zip `4aa36ce` for parts 1 to 5 and 7. Part 6 is played on
the final zip, after the cutover on Tuesday January 5. Building goes on until the door (user: "we
press on"), so a feature that lands says which rows here it touches, and only those are played
again.

**Landed since the cut:**

- **Creatures make room** (server `c7bed94`, on the deploy branch 2026-12-28; server only, the
  same zip). Live since the evening of December 30 with the next entry; it changes no expectation here: a creature alone on its target never
  moves, and no row here asks for two creatures striking one player at once (at the door in part
  4 the gnoll is inside and the wolf is held outside). If any row of part 4 was played before
  that redeploy, nothing needs playing again; part 4 is where a fault of it would show.
- **Creatures find their way, and gnolls and bandits help their own kind** (server `17cc839`, on the
  deploy branch 2026-12-30; server only, the same zip). Live since the evening of December 30 with making room, so
  the boot line reads `build="17cc839"` and gains `routes=476143 blocks`. It changes what two rows of
  part 4 may show: a creature that has to go round something to reach you reads "evading" on its way,
  after the first second, until it has come and swung; and if you stand on the lip of a cliff with a
  way up nearby, it comes round to you instead of giving up. Both are written into the rows. If a row
  of part 4 was played before that redeploy, play it again.
- **Lamplight stays behind walls** (client `833708d`, on the deploy branch 2026-12-29; it comes with
  the January 5 zip, no server change). It changes no expectation here: no row asks about light. Part
  6 is played on that zip, so note anything odd about lamps, rooms or how characters are lit.
- **Free vehicle deeds, and a handful of holes closed with them** (both repos, on the deploy branches
  2026-12-31; they come with the January 5 zip and redeploy). No row here changes: the deeds in part 5
  come by `/give`, and none is bought, sold or dropped. What you may notice in part 6: Elara and Hadrik
  hand out the five deeds for nothing, one of each; an account's characters leave ten bodies besides
  the newest (the one worth the least goes first); `/con` and `/pet attack` answer only for what you
  can see; and logging out no longer heals a Beast Master's pet or readies your next swing.
- **A quality setting, mist, and nightfall by the sun** (client `7953742`, on the deploy branch
  2026-12-31; it comes with the January 5 zip, no server change). It changes no expectation here: no row
  asks about light. What you may notice in part 6, which is played on that zip: a low mist at dawn and by
  night; street lamps and night vision that come on as it gets dark, by the season, and no longer at 19:00;
  hills and houses that shade the ground. If the game runs slowly on it, try Options, Graphics, Quality at
  Low and write down which level you kept.
- **What one modified client could do to everybody else, closed** (server `0feb839`, client `6b55be3`,
  on the deploy branches 2026-12-31; they come with the January 5 zip and redeploy). It changes one row, in
  part 6, which is played on that zip: in the trade, an Accept pressed in the second after the other side
  changed something is refused, and says so; look again and press again. What else you may notice: `/pvp
  off` takes ten seconds; whoever quits within ten seconds of striking the other player is out for half a
  minute; Gate does not take you away if you, or your pet, strike the other player while you cast it; a
  kill is the group's for all its members did between them, and its coin, like its items, is theirs whoever
  has left since; a swing lands from a full 3 m. The boot lines gain `receive_buffer_kib=`.

**How to fill it:** `[x]` pass, `[-]` blocked or skipped, and what happened after `notes:`. A row
with several checks passes only if all of them do; say which one failed. The capital letters at
the end of a row are for Claude, who copies your mark back to the sheets the row came from. Skip
over them.

| Code | Sheet | Code | Sheet |
|---|---|---|---|
| DM | `door_master_checklist.md` | UI | `ui_rime_checklist.md` |
| LH | `live_holes_checklist.md` | CM | `creature_models_checklist.md` |
| ID | `interiors_and_doors_checklist.md` | VS | `vehicles_slice1a_checklist.md` |
| VY | `valley_checklist.md` | VB | `vehicles_slice1b_boats_checklist.md` |
| CT | `coldrun_town_checklist.md` | VD | `vehicles_slice1c_decks_checklist.md` |

| Part | Seats | What | When |
|---|---|---|---|
| 1 | one | Right after the redeploy | the same evening |
| 2 | one, a plain account | A new player's first hour | by Sunday January 3 |
| 3 | one, GM | Nothing lost, nothing doubled | by Sunday January 3 |
| 4 | one, GM | No free kills, no way out | by Sunday January 3 |
| 5 | one, GM | Water and vehicles | by Sunday January 3 |
| 6 | two (two-boxing works) | Playing together | January 6 to 10, on the final zip |
| 7 | operator | The server and the record | by Sunday January 3 |

**To bring:** a GM account and a plain one; on the GM's account a Cleric, a class with Gate and a
class with a snare or a root (a Druid of 14 has both), a Rogue and a Warrior; `/give` for loaves,
two Small Pouches, a sword, the Griffon Feather, the Gyrocopter Key, the Rowboat Oar and the
Airship Bell.

---

## Part 1: Right after the redeploy (one seat)

- [ ] **The boot lines** (`journalctl -u projectdawn -n 40 --no-pager`) → `build="17cc839"` (`"f0cc895"` after the next redeploy) `min_client=0.12.0 dev_cmds=false`, terrain hash `a45ef5341205`, obstacles hash `db4793308c8d`, `routes=476143 blocks` (not `routes=none`), `vehicle table kinds=5`, `ledger check mismatches=0`, no error. LH.31 VS.26 notes:
- [ ] **Start the new zip and type `/version`; then try to log in with the zip before it** → `4aa36ce` with no `-debug`; the old one is refused as out of date. ID.29 notes:
- [ ] **Log in with a character from before** → it stands on the ground, clear of any rock, wall or table. VY.15 ID.30 notes:
- [ ] **Log out on the deck of the ship at the quay, then on a pier, and back in each time** → you are aboard, or on the pier, and the server is still up. (On the build before this one it ends the server for everyone: only try it after the redeploy.) ID.105 notes:

## Part 2: A new player's first hour (one seat, the plain account)

- [ ] **Create a character on New Character and press Play** → it is the class whose emblem was lit, and the new character is the one that enters. UI.35 UI.36 notes:
- [ ] **Look where you arrive and at the screen, touching nothing** → Coldrun's market beside the cross, on the ground; no piece of the HUD lies on another. CT.32 UI.41 notes:
- [ ] **Buy something from Brom across his counter; deposit and withdraw with Thalia in the counting house** → both work, and the purse changes when the server answers. ID.62 ID.63 UI.83 notes:
- [ ] **Take Aldric's wolf quest and Brom's rat quest, and find both places by their words alone** → the directions are enough; both can be turned in, and the chat says "You gained experience." with no number. VY.44 CT.43 UI.46 notes:
- [ ] **A level 1 fighter kills a Decrepit Skeleton; a level 1 Cleric does the same with Smite and Healing Light** → a close fight that is won, no longer than it is fun. Say how it felt. DM.461 DM.278 notes:
- [ ] **Kill something, right-click the body the moment it falls, Take all** → the body lies where it fell; the loot and coins are yours; "You gained experience." CM.23 CM.24 UI.45 UI.94 notes:
- [ ] **Bind at Sister Maelis, go out and die, respawn, run back and loot your corpse** → you wake where you bound; everything is on the corpse, and what you wore goes back on. CT.42 UI.96 UI.98 notes:
- [ ] **Climb to the top room of one house, jump on its stair several times, then log out upstairs and back in** → you land on the stair every time and are never thrown through a wall; you come back in the same room. ID.50 ID.103 notes:
- [ ] **Open a door, walk through, and leave it** → it opens on a right-click and shuts by itself after about ten seconds. ID.34 ID.36 notes:
- [ ] **The frame rate in Coldrun's market, inside the inn and in the thick of the pinewoods** → write the three down, with your graphics card. ID.119 VY.61 notes:

## Part 3: Nothing lost, nothing doubled (one seat, GM)

- [ ] **At the bank: swap a held sword with a stack of loaves in the vault and back, then the same on a shared slot; put a small stack on a larger one** → they swap each time; the stack fills to 20 and the rest stays in hand; count before and after. DM.183 DM.185 notes:
- [ ] **Bank a pouch with things in it, `/camp` out, log back in** → the pouch and everything in it are in the vault. DM.205 notes:
- [ ] **Hold a NO DROP item over a shared slot; then put it in a pouch and try the pouch** → "That item is NO DROP: it cannot leave you." both times. DM.207 notes:
- [ ] **Lift a full pouch out of the vault and die holding it** → it is on your corpse with its contents, and no longer in the vault. DM.216 notes:
- [ ] **Walk out of Thalia's reach with the bank open and click a vault item; then die beside her and click one** → refused both times, nothing moves. DM.213 notes:
- [ ] **Fill your base slots, carry a pouch with room, then buy, loot, withdraw and turn in a quest** → each lands in the pouch, and none of them is lost. DM.566 notes:
- [ ] **Sell from the hand at Brom, drop an item and pick it up, destroy one in the trash** → each asks or does what it says, once. DM.223 notes:
- [ ] **`admin_report` after this part** → the check card balances: no mismatch for any account. DM.1375 notes:

## Part 4: No free kills, no way out (one seat, GM)

- [ ] **From the top of a great rock, nuke or shoot a mob below; drop down beside it and jump straight back up** → one second of blows, then "evading"; back on top it evades again at once; after about eight seconds it walks home and heals. LH.37 LH.39 notes:
- [ ] **The same from deep water with the mob on the bank, and from the lip of a cliff** → the same; but where a way leads up to the lip nearby, it comes round to you. LH.42 LH.43 notes:
- [ ] **Pull a mob round a tree, a boulder and through a wood, then stop** → it comes after you and hits you; no "evading" while it has a straight run at you ("evading" on its way round something long is right, until it has come and swung). LH.49 LH.50 notes:
- [ ] **From 25 to 30 m, cast a snare or a root on an idle mob** → it turns on you (a rooted one when the root ends). LH.61 notes:
- [ ] **(Spawn a Gnoll Raider, then a wolf, in the street) run into a house and shut the door** → the gnoll opens it and comes in; the wolf is held, evades after a second and gives up. ID.81 ID.82 notes:
- [ ] **Cast at a creature through a shut door, and with a rock between you** → refused both times, no mana spent; through the open door it lands. ID.95 VY.31 notes:
- [ ] **Run straight off ten edges: rock tops, the quay, a terrace wall, some at a slant** → you go over every time, never stopped at the lip or pulled back. LH.57 notes:
- [ ] **Try every trick you can think of to get over the mountains, up a tall rock, or into the town over its wall** → write down anything that worked. VY.30 ID.77 notes:
- [ ] **Cast Gate, Quit Game, log straight back in and cast it again** → refused, no mana taken, you are not moved. LH.71 notes:
- [ ] **Cast and be hit until it breaks; cast and move; cast two spells back to back** → the broken one costs part of its mana, the moved one costs nothing, the second waits about two seconds. DM.324 DM.330 DM.311 notes:
- [ ] **Entangle a mob and let the ticks kill it; Entangle another and run until it turns home** → the first pays experience and loot; on the second the ticks stop when it turns. DM.353 DM.355 notes:
- [ ] **A Rogue's Backstab, and again at once; a Warrior's Shield Bash** → one big hit and then "You cannot use that yet."; the mob is stunned about three seconds. DM.472 DM.480 notes:

## Part 5: Water and vehicles (one seat, GM)

- [ ] **Swim under, come up, then stay under past your air** → the bar runs down and refills in the open; past the end you take 10, 20, 40 until you come up. DM.702 DM.706 notes:
- [ ] **Swim the Coldrun from the ford to the sea** → carried along, never stuck, no step where it meets the bay. VY.37 notes:
- [ ] **The Griffon Feather in open ground: fly, then hold Shift down to land** → you sit on it and fly smoothly; on the ground you step down and it is gone. VS.31 VS.58 notes:
- [ ] **Use the feather just after a mob has hit you** → "You cannot board in the middle of a fight." VS.35 notes:
- [ ] **Fly at the mountains; then try to get off on a roof, on a great rock, and low over the waterfront houses** → you never leave the zone; refused, or set down in the street, never inside a house. VS.51 VS.63 VD.142 notes:
- [ ] **In the air: Quit Game and log back in; then fly again and destroy the feather about 20 m up** → back on foot on open ground; the second is a fall that costs what 20 m costs (49). VS.110 VS.102 notes:
- [ ] **The Rowboat Oar at the quay's edge: row out, row at the beach, right-click the oar again** → a boat with you in it; it stops in the shallows; put away, you are in the water unhurt. VB.49 VB.64 VB.52 notes:
- [ ] **The Airship Bell in open ground: take her up, let go of the wheel (`/seat deck`), run and jump at the rail all round** → you walk her deck and nobody can fall off her. VD.50 VD.59 VD.60 notes:
- [ ] **From her deck over a mob: attack, cast, use a skill; then hover at the mountains and try to get off** → all refused. VD.110 VD.116 notes:

## Part 6: Playing together (two seats, on the final zip)

- [ ] **A invites B, B accepts** → one line each; each panel shows the other's level, class and full bars at once. DM.1163 DM.1167 DM.1169 UI.107 notes:
- [ ] **Kill a mob together, then with B 150 m away, then 250 m away** → "You gained party experience." for both, both, then only A. DM.1193 UI.108 notes:
- [ ] **`/loot ffa` and `/loot rr` by the leader; B turns `/autosplit` off and on** → each says what changed, once; the loot and the coin follow it. DM.1176 DM.1179 notes:
- [ ] **B leaves; regroup; A kicks B** → both panels are right each time. DM.1186 DM.1183 notes:
- [ ] **`/say`, `/ooc` and `/tell` both ways, then `/r`** → each arrives once, and `/r` answers the last tell. DM.1208 notes:
- [ ] **Trade an item one way and coin the other** → both sides see the offers and who has accepted (an Accept in the second after the other side changed something is refused, and says so); both have what they were given, counted before and after. UI.114 notes:
- [ ] **B dies; A, a Cleric 20, casts Resurrection (Minor); B accepts** → B is at the corpse with a quarter of its health, no mana, and part of the lost experience back. DM.1269 UI.115 notes:
- [ ] **B watches A walk, jump, crouch, sit, swim and turn on the spot** → what A does is what B sees. DM.1286 DM.1291 DM.1306 notes:
- [ ] **A opens a door and goes upstairs; B watches from the street, then follows** → B sees the door swing and A on the right floor. ID.99 ID.102 notes:
- [ ] **A and B each on top of a great rock with a mob below, taking turns to hit it** → after the first second it evades both, goes home and heals. LH.66 notes:
- [ ] **B rides A's gyrocopter: get on, fly, land, get off** → B sits still in the back seat on both screens; both step down onto the ground. VS.70 VS.73 VS.78 notes:
- [ ] **B walks, runs and jumps on the airship's deck while A flies in a circle** → B never slides or lags behind her, on either screen. VD.55 VD.57 VD.104 notes:
- [ ] **In the air with B aboard: A uses Quit Game; next time A closes the window with the X** → B is set down unhurt on open ground, at once the first time and after about 40 seconds the second. VS.106 VD.120 notes:
- [ ] **PvP on for both: B on the ground attacks A in the griffon's seat, and A tries to hit back** → nothing lands either way. VS.121 notes:
- [ ] **On the plain account: `/fly`, `/damage 5`, `/heal 50`, and a faction slider on the Test Panel** → none of them does anything. DM.1330 notes:

## Part 7: The server and the record (operator)

- [ ] **Restart the server with a character in the world, then log back in** → the screen dims and says why; the character comes back where it was with everything it had. DM.1360 DM.1369 UI.132 notes:
- [ ] **Close the game with the window X and log straight back in** → "You can log in again in N s." counts down, then the login works. DM.1364 notes:
- [ ] **Ban a throwaway account while its character is in the world, then unban it** → kicked within about ten seconds with the reason; refused while banned; let in after. DM.1356 DM.1353 notes:
- [ ] **The journal for every sitting, and the day after** → no `ERROR`, no panic, `over_budget=0`, `ledger check mismatches=0`. DM.1381 DM.1387 LH.81 VY.71 notes:

---

## Notes / observations
