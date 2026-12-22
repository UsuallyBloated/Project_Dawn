# Project Dawn: the first evening checklist

A route through your first hour or two, with a box per step. Everything on it is something
we built this autumn and have only tested with two people. Four of you at once is new.

**How to use it.** Open this file in Notepad (or anything). Put an `x` in a box when the step
went the way the row says (`[x]`), a `-` if you could not try it (`[-]`), and when it did NOT
go that way write what happened after its `notes:`. At the end of the night paste the whole
file, or attach it, in our Discord. Rows are numbered, so "row 12 broke" works too.

```
Your character: ____________   Race and class: ____________   Level you reached: ____
Build (type /version in chat and copy the first word): ____________
```

**Controls you will need.** Right-click (a tap) talks, loots and opens things. Left-click only
targets. Hold right-click to turn the camera. WASD move, Space jump, Z sit, Q auto-attack, Tab
cycles targets, Enter opens chat. C or I the Character window (your inventory is the column at
its right), B spell book, J quest journal, Esc menu. The hotbar is 1 to 0; the spell gems are Alt+1 to Alt+0. The full list is in
`README_FOR_TESTERS.md`.

---

## 1. Getting in

- [ ] **1. Tailscale is connected and `ping 100.93.108.112` answers** → replies, not timeouts. notes:
- [ ] **2. Set the server to `100.93.108.112:8765` and Register** → you are logged straight in, no error. notes:
- [ ] **3. Create a character, Play, then Enter World** → you stand in the market of **Coldrun**, the harbour town on the bay, beside its stone cross, wearing a ragged shirt, ragged pants and a trainee's weapon, every bar full. The town is built on three levels joined by stairs: the market in the middle, the quay and the harbour below it to the south, the upper town and its chapel above it to the north. Everyone you need lives there, and the notice board in the market (right-click it) says who is where. Four gates: the Charter Gate (north-east, the harbour road), the Water Gate (east, onto the shore), the Shore Gate (west, to the shipyard and the dunes) and a postern behind the keep. (The walls, houses, trees and rocks are solid: you stop at them and slide along them, and they block spells. Report anything you get stuck on or pulled through, with a `/loc`.) Mountains ring the whole zone and are the edge of the world for now; the roads north, east and south end where the way through them is blocked. notes:
- [ ] **4. Type `/version` in chat** → it prints the build; copy the first word to the top of this sheet. notes:
- [ ] **4b. Look round Coldrun at day and, if you are on late, at night** → the buildings are painted (timber frames, plaster, slate and red tile roofs, cobbles, not plain grey); lamps and windows light at dusk. Walk the stairs from the market down to the quay and up to the upper town → you climb them like stairs, nothing catches you. notes:

## 2. The first fight

- [ ] **5. Right-click Aldric the Guard (in the upper town, up the stairs north of the market, standing by the Charter Gate)** → a dialogue window; take The Wolf Threat; J shows it at 0/5. Brom, at his shop on the north side of the market, has Rat Infestation too. `/con` on either → "regards you indifferently." notes:
- [ ] **6. Go to the wolves: leave by the Charter Gate and climb the slopes north of the harbour road to where `/loc` reads about -424, 706; about a minute's run (`/loc` prints north, west, height, as EverQuest did: the first number grows going north and the second going west, measured from the Old Watch in the middle of the zone, so Coldrun's market is about -739, 822 and the wolves are some 300 m north and 100 m east of it). Left-click a Grey Wolf and type `/con`** → a line on how the fight reads, such as "Looks like an even fight." notes:
- [ ] **7. Fight it: press Q for auto-attack. Casters: sit (Z), open the book (B), click a spell, click a gem on the spell bar, stand, then Alt+1 casts it** → the wolf dies and the chat says "You gained experience." (never how much: the XP bar shows it). notes:
- [ ] **8. Right-click the wolf's corpse and press Take all** → the drops land in your bags (I) and any coin in your purse. notes:
- [ ] **9. Kill five, then right-click Aldric again and turn it in** → XP, and a Tarnished Silver Ring. Right-click the ring in your bags → it goes on, and AGI on your character sheet (C) rises by 1. notes:
- [ ] **10. Buy a Bread Loaf (4 copper) and a Water Flask (3) from Brom: right-click him, Buy tab, pick the item, press Buy** → the coin leaves, the items arrive, and the hunger and thirst bars sit under your character bar. Keep some in your bags all night; the game eats and drinks from them on its own. notes:

## 3. Together

- [ ] **11. `/invite Name` (or target them and press Invite on the group panel)** → you are told "You invite Name to join your group." and their group panel reads "Group: invited"; they press Follow or type `/accept` → both of you see each other's health, mana and stamina bars, and each other's level and class beside the name (like "12 WAR"). notes:
- [ ] **12. Kill something as a group** → each of you reads "You gained party experience." With `/autosplit on`, looted coin splits across the group. notes:
- [ ] **13. `/g hello`, then `/tell Name hi`** → the group line reaches the group, the tell reaches only them, and their `/r` answers you. notes:
- [ ] **14. Jump where a friend can see you, up close and from far off** → they see the hop, as far away as they can see your body at all. notes:
- [ ] **15. Trade: left-click an item in your bags to pick it up, then left-click your friend** → a trade window on both screens; each of you adds items or coin, both press Accept → the goods swap, nothing lost and nothing doubled. notes:
- [ ] **16. Heal or buff a group-mate standing next to you, then from 40 m away** → it lands up close and is refused at range (30 m is the reach). notes:

## 4. The bank and the merchants

- [ ] **17. Right-click Thalia Mourne (the banker, on the quay in front of the stone counting house: down the stairs south of the market). With the bank open, right-click an item in your bags** → it moves to the vault; right-click it in the vault → it comes back. notes:
- [ ] **17b. Left-click an item in the vault, then left-click a different vault slot. Then pick up a pouch with something in it and left-click a vault slot; right-click the banked pouch** → the item rides your cursor and lands in the slot you clicked; the pouch goes in with what it holds, and the right-click opens it. notes:
- [ ] **18. Leave something in the vault, Quit Game (Esc), log back in** → it is still in the vault, and you are standing where you quit. notes:
- [ ] **19. Sell a drop to Elara (her stall, under the red awning on the west side of the market; Sell tab)** → the coin you get is the number the window showed. Try to sell the ragged shirt → refused: it is NO DROP. notes:

## 5. Die on purpose (once you have a few things in your bags)

- [ ] **20. Pick a fight you cannot win (the whole wolf pack at once, or the bandits at the Bandit Outpost, `/loc` about 618, 598, a long run north)** → "You have died"; about five seconds later you stand in Coldrun's market wearing nothing, with a little less XP (or where Sister Maelis bound you, if you asked her; she is at the chapel in the upper town). notes:
- [ ] **21. Run back to where you died (the world is big now, so it is a real run)** → your corpse lies there with your name on it. notes:
- [ ] **22. Right-click it and press Take all** → your gear is back ON you (not just in the bags) and your coin is exact to the copper. notes:
- [ ] **23. If a Cleric or Paladin is on: die again and let them resurrect you** → an Accept prompt; you land at your corpse with a quarter of your health, no mana and "You are exhausted."; five minutes later "You feel your strength return." notes:

## 6. The hills and the water

- [ ] **24. Take the harbour road from the Charter Gate to the Old Watch, the tower at the crossroads in the middle of the zone (`/loc` 0, 0; about a kilometre), then follow the north road about 500 m; Bat Hollow is a short way west of it (`/loc` about 540, 130): a ring of raised ground, 9 m high, with a dip inside. Three Cave Bats live in it (level 4), so look from the rim unless you are grouped** → you walk the slope cleanly, nothing jitters, and a friend standing on it looks like they stand ON it, not in it. notes:
- [ ] **25. With a bat down in the hollow and the rim between you, try to cast or shoot at it** → refused (no line of sight); step up onto the rim and it lands. notes:

- [ ] **26. Climb the east lookout tor (`/loc` 292, -226): jump onto the first tier, then a jump or a step at a time to the top** → every tier can be reached; the stone spires on it stop you but always leave a way round; from the top you see over the meadows. notes:
- [ ] **27. Swim in Scar Tarn (`/loc` about 478, -890): walk in, dive with Shift, stay down** → you float, swim where you look, an air bar counts down under water, and you start to drown when it is empty; come up and it fills again. A friend on the bank sees you swimming, not standing. notes:
- [ ] **28. Find the Eastrun's humpback bridge (`/loc` 693, -1260): walk over it, then swim under its arch, then swim upstream** → the steps carry you over without a jump; underneath you pass below the arch; against the current you still make headway, slowly. notes:
- [ ] **28b. From the bridge, follow the Eastrun downstream about 50 m to where it drops into a pool (`/loc` about 704, -1213), then on to where it runs into the lake** → white, broken foam where the drop lands, drifting down the current, and a lighter scatter where the river meets the lake; none on the lake itself. At night it is dim, not glowing. notes:
- [ ] **28c. Walk the north road out of town: over the Tarn Bridge (`/loc` 340, -85), then on into the pass and look down into the Coldrun's gorge on your left** → the bridge's steps carry you up and down; the gorge is deep, with the river at its bottom (do not step off unless you mean it). notes:
- [ ] **28d. Find the covered Barrow Bridge on the west track (`/loc` -21, 125): walk through it, then swim under it** → the roof keeps the camera inside with you; underneath, the stone piers stop you and the gaps between them are open. notes:
- [ ] **28e. Climb the Great Tor (`/loc` -580, -1000) as high as you dare** → every ledge can be reached from the one below by a step or a jump; nothing stops you halfway with no way on. notes:
- [ ] **28f. If you play a Druid (6), Shaman or Enchanter (12), Ranger (20) or Beast Master (25): cast Enduring Breath, dive and stay down** → "You feel no need to breathe."; the air bar does not run out while it lasts; when it ends, "You resume breathing." notes:
- [ ] **28g. Leave Coldrun by the Shore Gate, past the shipyard, and walk west along the beach to the wreck (`/loc` about -729, 1302)** → the land eases down to dunes and sand with no cliff in the way; rock headlands at either end; no trees or grass on the sand; the wreck, the upturned boats and the driftwood stop you like any rock. notes:
- [ ] **28h. Follow the Mere Outflow from the Town Mere (`/loc` -275, 110) down to the bay** → a river you can wade and swim, meeting the sea at its mouth (`/loc` about -915, 760). notes:
- [ ] **28i. Swim straight out to sea, south, past `/loc` north -1550, and sit there for a minute with your head above water** → no bar appears and nothing hurts you; you stay seated where you are, treading water. Swim on and the edge of the map stops you. notes:
- [ ] **28j. Look out over the bay from the high ground behind the beach, then watch a lake from its shore for a minute** → the ripples never line up into a grid or stripes, even far out; distant water is smooth with a soft shine; calmer and rougher patches drift slowly across. notes:
- [ ] **28k. In Coldrun, walk out along the quay, onto a pier, then over the plank walk to the fisher cottages on stilts at the harbour's east end; step off into the harbour and swim to shore** → every deck can be walked onto; the water under the piers is swimmable; you climb out at the shore. notes:
- [ ] **28l. Walk round the outside of Coldrun's wall and go in and out of each of its four gates** → the wall stops you everywhere but at the gates; all four are open. notes:
- [ ] **28m. In Coldrun, look along the cobbled streets near and far, walk close past the corners of the houses, and look at the heaps of crates and barrels** → the cobbles do not repeat and do not shimmer; no flickering stripes at the house corners; no crate or barrel sunk inside another. notes:
- [ ] **28n. In Coldrun's harbour, find the big ship with the blue and gold trim at the middle pier; walk up her gangplank, climb to the front and back decks, then jump off the side and swim down under her** → you board without jumping, reach both raised decks by the stairs, can walk off again, and pass under her keel along the bottom. At night her windows and the two lanterns at her back are lit; by day they are dark. notes:
- [ ] **28o. Walk from Coldrun into the open country, then north through the pass into the dark forest, and look around as you go** → the ground, trees, rocks and grass look painted, and the leaves and grass sway. Trees change smoothly as you come near, with no sudden popping; nothing floats above the ground. notes:
- [ ] **28p. Go and look closely at one ruin, one camp with tents and one bridge** → stone, wood, hide and roofs each look like what they are; no flickering stripes. Walls and trees stop you where you see them. notes:
- [ ] **28q. While you are in the thick of the forest, turn slowly all the way round** → the game stays smooth. If it stutters, write down your graphics card. notes:
- [ ] **28r. Look at the animals and monsters you meet** → each is itself now, not a red capsule, and walks, runs and stands like one. Only the Bandit Scouts are still red. notes:
- [ ] **28s. Fight one, then loot it** → it bites or swings as it hits you, flinches when hurt, falls, and lies there to be looted. Clicking any part of it targets it. notes:
- [ ] **28t. Walk along the quay in Coldrun, then come back after dark** → real crates, barrels, lamps, nets and boats; at night the windows and lanterns glow warm yellow. notes:
- [ ] **28u. Drop an item on the ground** → a small tied bundle lies there, glowing faintly; a left-click picks it up. notes:
- [ ] **28v. Walk round the Bonepile and the Shallow Graves** → heaps of real bones with ribs and spikes; a graveyard with carved stones, a broken wall and a roofed gate. notes:
- [ ] **28w. Look at any skeleton lying in the grass, best on a hillside** → it lies on the ground along the slope; no part of it hangs in the air. notes:
- [ ] **28x. Visit the gnoll camp and the bandits' outpost** → tents, fires with real flames, a palisade and a tall lookout. The palisade stops you except at its gaps. notes:
- [ ] **28y. Find the wolves' lair or the bat cave and walk in** → you can go inside, to the back and out again, and are never stuck. notes:
- [ ] **28z. Find the Festering Mound and the Spider Copse** → a split, sick hill on dead ground; webs and wrapped things among the trees. notes:
- [ ] **29. In town, jump onto a barrel, a crate and a low wall, then climb something taller one thing at a time; outside, jump onto a rock** → you land on top of each and can walk along a wall; you stand level with a rock's top; tree tops never stop you. notes:
- [ ] **29b. Outside town, with a creature chasing you, jump up onto a rock or a stack it cannot climb and stay there** → it stops below; within about 8 seconds it gives up and walks home, and while it is stuck below you your hits and spells on it are "evaded". notes:

Long drops hurt by their height (about 10 health from 10 m, 50 from 20 m, 120 from 30 m), so
a new character dies from about 16 m where a tough one walks away. Cliffs of 18 to 30 m stand
in the meadows now, the nearest some 450 m from the Old Watch; the ridge a kilometre north (the road
goes through it by a pass) and the Wraith Gate plateau far east (60 m) are the big ones.
Deep water breaks a fall. Look before you jump.

## 6b. The new look (this build)

Every window, bar and button has been redrawn in dark iron and frost blue, and the launcher
has a painting behind it. The keys are the same, except that P no longer opens anything (what
you wear is in the Character window, C) and I opens that same window (your inventory is the
column at its right).

- [ ] **29c. Open each window with its key: C (I opens the same one), B, J, K, then Esc for Options** → every word fits its button, nothing is cut off, and no window opens on top of another's title. notes:
- [ ] **29d. Open two or three windows, drag them by their title bars, then press Esc a few times** → each moves with the mouse; Esc closes them from the top one down, and with none left it opens Options. notes:
- [ ] **29e. Esc, Options, Interface, UI Colour: pick a green, then press Reset beside it** → every window, plate, button and tab turns green at once (the health, mana, stamina and XP bars and the coins keep their own colours); Reset brings the blue back. notes:
- [ ] **29f. Hold the mouse over a spell gem or a hotbar slot whose spell has a long description** → the tooltip is a block of several short lines beside the slot, not one line across the screen, and never over the slot itself. notes:
- [ ] **29g. At a merchant buy one loaf with the Buy button, then press Space** → you jump; nothing more is bought. notes:
- [ ] **29h. Left-click an item you can spare to pick it up, then click the trash can at the foot of the inventory column (C or I)** → a question names the item and how many, with Destroy and Keep; Keep keeps it in your hand. notes:
- [ ] **29i. Press C, then right-click a bag in the inventory column** → the bag opens as a small window beside the Character window and its slot is lit; drag the Character window to the right edge of the screen and open the bag again: it opens on the left, never off the screen. Close the Character window and the bag closes with it. notes:
- [ ] **29j. Log out to the character list, press New Character and click a few class emblems** → the one clicked lights up, its name shows beside "Class" and its description under the grid; the character you create is that class. notes:
- [ ] **29k. Drag the three strokes at the right end of the chat line** → the chat window grows and shrinks from that corner. notes:

## 7. Leaving

- [ ] **30. Sit (Z) and type `/camp`** → a 30-second countdown, then the game closes. Log back in → you are where you camped, with everything. notes:
- [ ] **31. Once, on purpose: close the window with the X, then log straight back in** → refused for up to about 45 seconds (that is the linkdead guard, not a bug), then it works and nothing is lost. notes:

## 8. Anything odd

- **Esc, then Report a Bug** opens our Discord. Say what you were doing, what you expected,
  roughly when, and paste your `/loc`. If the game did something strange, attach
  `%APPDATA%\Godot\app_userdata\Project_Dawn\debug.log` (paste that into the Explorer address bar).
- **The gold ones:** anything that **vanishes**, **doubles**, or **hands you something you should
  not have**. Those first, every time, with as much detail as you can remember.

## Three lines before you log off

- Best moment:
- Worst moment:
- Would you log in again tomorrow? Why, or why not:

Thanks. Break it.
