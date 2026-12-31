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
- [ ] **3. Create a character, Play, then Enter World** → you stand in the market of **Coldrun**, the harbour town on the bay, beside its stone cross, wearing a ragged shirt, ragged pants and a trainee's weapon, every bar full. The town is built on three levels joined by stairs: the market in the middle, the quay and the harbour below it to the south, the upper town and its chapel above it to the north. Everyone you need lives there, and the notice board in the market (right-click it) says who is where. Four gates: the Charter Gate (north-east, the harbour road), the Water Gate (east, onto the shore), the Shore Gate (west, to the shipyard and the dunes) and a postern behind the keep. (The walls, houses, trees and rocks are solid: you stop at them and slide along them, and they block spells. Report anything you get stuck on or pulled through, with a `/loc`.) Mountains ring the whole valley and are the edge of the world for now; the roads end under them. notes:
- [ ] **4. Type `/version` in chat** → it prints the build; copy the first word to the top of this sheet. notes:
- [ ] **4b. Look round Coldrun at day and, if you are on late, at night** → the buildings are painted (timber frames, plaster, slate and red tile roofs, cobbles, not plain grey); lamps and windows light at dusk. Walk the stairs from the market down to the quay and up to the upper town → you climb them like stairs, nothing catches you. notes:

## 2. The first fight

- [ ] **5. Right-click Aldric the Guard (in the upper town, up the stairs north of the market, standing by the Charter Gate)** → a dialogue window; take The Wolf Threat; J shows it at 0/5. Brom, behind the counter in his shop on the north side of the market (right-click the shop's door to open it), has Rat Infestation too. `/con` on either → "regards you indifferently." notes:
- [ ] **6. Go to the wolves: leave by the Charter Gate and follow the Charter Road north; Fern Fold is a short way off its west side, where `/loc` reads about -272, 624, about a minute and a half's run (`/loc` prints north, west, height, as EverQuest did: the first number grows going north and the second going west, measured from the middle of the zone, so Coldrun's market is about -739, 822). Left-click a Grey Wolf and type `/con`** → a line on how the fight reads, such as "Looks like an even fight." notes:
- [ ] **7. Fight it: press Q for auto-attack. Casters: sit (Z), open the book (B), click a spell, click a gem on the spell bar, stand, then Alt+1 casts it** → the wolf dies and the chat says "You gained experience." (never how much: the XP bar shows it). notes:
- [ ] **8. Right-click the wolf's corpse and press Take all** → the drops land in your bags (I) and any coin in your purse. notes:
- [ ] **9. Kill five, then right-click Aldric again and turn it in** → XP, and a Tarnished Silver Ring. Right-click the ring in your bags → it goes on, and AGI on your character sheet (C) rises by 1. notes:
- [ ] **10. Buy a Bread Loaf (4 copper) and a Water Flask (3) from Brom: right-click him, Buy tab, pick the item, press Buy** → the coin leaves, the items arrive, and the hunger and thirst bars sit under your character bar. Keep some in your bags all night; the game eats and drinks from them on its own. notes:

## 3. Together

- [ ] **11. `/invite Name` (or target them and press Invite on the group panel)** → you are told "You invite Name to join your group." and their group panel reads "Group: invited"; they press Follow or type `/accept` → both of you see each other's health, mana and stamina bars, and each other's level and class beside the name (like "12 WAR"). notes:
- [ ] **12. Kill something as a group** → each of you reads "You gained party experience." With `/autosplit on`, looted coin splits across the group. notes:
- [ ] **13. `/g hello`, then `/tell Name hi`** → the group line reaches the group, the tell reaches only them, and their `/r` answers you. notes:
- [ ] **14. Jump where a friend can see you, up close and from far off** → they see the hop, as far away as they can see your body at all. notes:
- [ ] **15. Trade: left-click an item in your bags to pick it up, then left-click your friend** → a trade window on both screens; each of you adds items or coin, both press Accept → the goods swap, nothing lost and nothing doubled. (An Accept in the second after your friend changed something is refused: look at it again, then press.) notes:
- [ ] **16. Heal or buff a group-mate standing next to you, then from 40 m away** → it lands up close and is refused at range (30 m is the reach). notes:

## 4. The bank and the merchants

- [ ] **17. Right-click Thalia Mourne (the banker, inside the stone counting house on the quay: down the stairs south of the market, through its arcade and doors). With the bank open, right-click an item in your bags** → it moves to the vault; right-click it in the vault → it comes back. notes:
- [ ] **17b. Left-click an item in the vault, then left-click a different vault slot. Then pick up a pouch with something in it and left-click a vault slot; right-click the banked pouch** → the item rides your cursor and lands in the slot you clicked; the pouch goes in with what it holds, and the right-click opens it. notes:
- [ ] **18. Leave something in the vault, Quit Game (Esc), log back in** → it is still in the vault, and you are standing where you quit. notes:
- [ ] **19. Sell a drop to Elara (her stall, under the red awning on the west side of the market; Sell tab)** → the coin you get is the number the window showed. Look for the ragged shirt in that list → it is not there: no merchant takes it. notes:
- [ ] **19b. Ask Hadrik (the smithy on the quay) for the Hunter's Shortbow in his Buy tab** → it has a picture and a price (80 copper) and Buy works; until this build nobody could buy it. Elara sells the arrows. notes:

## 5. Die on purpose (once you have a few things in your bags)

- [ ] **20. Pick a fight you cannot win (the whole wolf pack at once, or the bandits at Tithe Bend, `/loc` about -383, -465, a long run east on the Lantern Road)** → "You have died"; about five seconds later you stand in Coldrun's market wearing nothing, with a little less XP (or where Sister Maelis bound you, if you asked her; she is at the chapel in the upper town). notes:
- [ ] **21. Run back to where you died (the world is big now, so it is a real run)** → your corpse lies there with your name on it. notes:
- [ ] **22. Right-click it and press Take all** → your gear is back ON you (not just in the bags) and your coin is exact to the copper. notes:
- [ ] **23. If a Cleric or Paladin is on: die again and let them resurrect you** → an Accept prompt; you land at your corpse with a quarter of your health, no mana and "You are exhausted."; five minutes later "You feel your strength return." notes:

## 6. The hills and the water

- [ ] **24. Follow the Charter Road north from Coldrun to the Sounding, where it fords the river (`/loc` about 49, 270; most of a kilometre)** → the road climbs and falls with the hills, you walk the slopes cleanly, nothing jitters, and a friend on a slope looks like they stand ON it, not in it. notes:
- [ ] **25. With one of the great rocks between you and a creature, try to cast or shoot at it** → refused (no line of sight); step round the rock and it lands. notes:

- [ ] **26. Look out from the Three Sisters (`/loc` about 400, -139), three slate towers on the hill north-east of the ford** → rocks tens of metres high on every side and the snow peaks behind them; you can walk right up to a rock, it stops you, and you never see into it. notes:
- [ ] **27. Swim in Swallow Hole (`/loc` about 167, -585): walk in, dive with Shift, stay down** → you float, swim where you look, an air bar counts down under water, and you start to drown when it is empty; come up and it fills again. A friend on the bank sees you swimming, not standing. notes:
- [ ] **28. Swim the Coldrun: get in at the ford (`/loc` 49, 270), let it carry you down, then turn and swim upstream** → it carries you toward the sea; against it you still make headway, slowly; wading at the ford it does not move you. notes:
- [ ] **28b. Go up the river to its rapids (`/loc` about 836, 38 and again at 283, 266)** → white, broken foam where the fast water lands, drifting down the current. At night it is dim, not glowing. notes:
- [ ] **28c. Follow the Walk of Names from the Charter Road (its signpost is at `/loc` 732, -358) to the slate bridge (`/loc` about 990, -1100) and cross it** → the bridge is level with the road and carries you over the drop. (Creatures of level 16 live past it: look from the bridge, or bring friends.) notes:
- [ ] **28d. From the far side of the bridge look at the House of Names, by day and by night** → great halls, hooded stone figures and stairs climb to a tall gate with a curtain of blue light falling in it; no flickering stripes, no hole in a wall, and nothing you should be able to walk on lets you fall through. The gate does nothing yet. notes:
- [ ] **28e. Find any two of these and say what you thought: Cradle Rock (`/loc` -75, 1380), the Wool Exchange (-1390, 208), the Wind Harp (-1620, -367), Skater's Eye (955, 380), Moth Court (1180, 900), Last Ferry (-283, -1476), Widow's Turn (803, -687)** → each is something to look at, not an empty field. notes:
- [ ] **28f. If you play a Druid (6), Shaman or Enchanter (12), Ranger (20) or Beast Master (25): cast Enduring Breath, dive and stay down** → "You feel no need to breathe."; the air bar does not run out while it lasts; when it ends, "You resume breathing." notes:
- [ ] **28g. Leave Coldrun by the Shore Gate, past the shipyard, and walk west along the beach to the wreck (`/loc` about -729, 1302)** → the land eases down to dunes and sand; no trees or grass on the sand; the wreck and the driftwood stop you like any rock. notes:
- [ ] **28h. Follow the Coldrun down to the sea beside the town (its mouth is at `/loc` about -915, 760)** → a river you can wade and swim, running out into the harbour bay. notes:
- [ ] **28i. Swim straight out to sea, south, past `/loc` north -1550, and sit there for a minute with your head above water** → no bar appears and nothing hurts you; you stay seated where you are, treading water. Swim on and the edge of the map stops you. notes:
- [ ] **28j. Look out over the bay from the high ground behind the beach, then watch Swallow Hole from its shore for a minute** → the ripples never line up into a grid or stripes, even far out; distant water is smooth with a soft shine; calmer and rougher patches drift slowly across. notes:
- [ ] **28k. In Coldrun, walk out along the quay, onto a pier, then over the plank walk to the fisher cottages on stilts at the harbour's east end; step off into the harbour and swim to shore** → every deck can be walked onto; the water under the piers is swimmable; you climb out at the shore. notes:
- [ ] **28l. Walk round the outside of Coldrun's wall and go in and out of each of its four gates** → the wall stops you everywhere but at the gates; all four are open. notes:
- [ ] **28m. In Coldrun, look along the cobbled streets near and far, walk close past the corners of the houses, and look at the heaps of crates and barrels** → the cobbles do not repeat and do not shimmer; no flickering stripes at the house corners; no crate or barrel sunk inside another. notes:
- [ ] **28n. In Coldrun's harbour, find the big ship with the blue and gold trim at the middle pier; walk up her gangplank, climb to the front and back decks, then jump off the side and swim down under her** → you board without jumping, reach both raised decks by the stairs, can walk off again, and pass under her keel along the bottom. At night her windows and the two lanterns at her back are lit; by day they are dark. notes:
- [ ] **28o. Walk from Coldrun up the Charter Road into the open country and on into the pinewoods, and look around as you go** → the ground, trees, rocks and grass look painted, and the leaves and grass sway; turf, gravel and rock run into each other with no straight edges. Trees change smoothly as you come near, with no sudden popping; nothing floats above the ground. notes:
- [ ] **28p. Go and look closely at one ruin, one camp with tents and one bridge** → stone, wood, hide and roofs each look like what they are; no flickering stripes. Walls and trees stop you where you see them. notes:
- [ ] **28q. While you are in the thick of the forest, turn slowly all the way round** → the game stays smooth. If it stutters, write down your graphics card. notes:
- [ ] **28r. Look at the animals and monsters you meet** → each is itself now, not a red capsule, and walks, runs and stands like one. Only the Bandit Scouts are still red. notes:
- [ ] **28s. Fight one, then loot it** → it bites or swings as it hits you, flinches when hurt, falls, and lies there to be looted. Clicking any part of it targets it. notes:
- [ ] **28t. Walk along the quay in Coldrun, then come back after dark** → real crates, barrels, lamps, nets and boats; at night the windows and lanterns glow warm yellow. notes:
- [ ] **28ta. Go into five buildings in different parts of Coldrun: right-click the door, walk in, climb to the top room, look out of a window, come down and leave** → every room is furnished and different; the stairs are smooth to run up and down; you see the street through the glass, and the room from the street. notes:
- [ ] **28tb. Shut a door behind you with a right-click; open another and leave it** → the first shuts at once, the second by itself after about ten seconds. notes:
- [ ] **28tc. Jump about on a stair, on the furniture and in the corners of a small room** → you always come down where you jumped. Write down any place that throws you somewhere else or holds you fast, with its `/loc`. notes:
- [ ] **28td. Go into a tower or a gatehouse, climb to the top, and walk along the town wall as far as it goes** → doors lead out onto the wall and into the next tower; nothing on the way stops you. notes:
- [ ] **28te. With a friend: one of you opens and shuts a door while the other watches, then stands in the doorway** → both see it move; it will not shut on anyone. notes:
- [ ] **28u. Drop an item on the ground** → a small tied bundle lies there, glowing faintly; a left-click picks it up. notes:
- [ ] **28v. Walk round Penny Graves (`/loc` -357, 805) and the White Keel (322, -1640; level 14, look from a distance)** → a graveyard with carved stones, a broken wall and a roofed gate; heaps of real bones with ribs and spikes under a great spine. notes:
- [ ] **28w. Look at any skeleton lying in the grass, best on a hillside** → it lies on the ground along the slope; no part of it hangs in the air. notes:
- [ ] **28x. Visit the gnolls at Hide Rack (`/loc` 156, 643) and the bandits at Tithe Bend (-383, -465)** → tents, fires with real flames, a palisade and a tall lookout. The palisade stops you except at its gaps. notes:
- [ ] **28y. Find the wolves' lair at Fern Fold (`/loc` -272, 624) or the bat cave at Whistle Fissure (400, 1090) and walk in** → you can go inside, to the back and out again, and are never stuck. notes:
- [ ] **28z. Find the Bile Sump (`/loc` 703, 574) and the Spindle (38, -957)** → a split, sick hill on dead ground; webs and wrapped things among the trees. notes:
- [ ] **28za. Stand outside at night, away from the town's lamps, for a few minutes** → a painted sky: stars in shapes, a band of them right across, a moon whose lit side faces where the sun went down, drifting clouds. Near sunset and sunrise the colours change smoothly, with no jump. notes:
- [ ] **28zc. Be out of doors around sunrise (between half past four and half past seven by the game's clock, later in winter), and on Coldrun's quay as it gets dark** → a low mist lies in banks on the ground and the water and is gone as the sun climbs; the lamps and windows come up as the light goes, each street lamp with a soft glow round it. You can still see well enough to fight. notes:
- [ ] **28zd. Press Esc, Options, Graphics, and try Quality at Low, Medium and High, with Apply after each** → the light changes where you stand and nothing disappears. Keep the one your computer likes and write down which, with your graphics card (the third line of `debug.log`). notes:
- [ ] **28zb. Read the four signposts (outside the Charter Gate, at the Shepherd's Loop, where the Wool Road leaves the Lantern Road, and at the Walk of Names) and the market's notice board, and follow one of them** → the place is where the sign says. notes:
- [ ] **29. In town, jump onto a barrel, a crate and a low wall, then climb something taller one thing at a time; outside, jump onto a rock** → you land on top of each and can walk along a wall; you stand level with a rock's top; tree tops never stop you. notes:
- [ ] **29b. Outside town, with a creature chasing you, jump up onto a rock or a stack it cannot climb and stay there** → it stops below; within about 8 seconds it gives up and walks home, and while it is stuck below you your hits and spells on it are "evaded". notes:

Long drops hurt by their height (about 10 health from 10 m, 50 from 20 m, 120 from 30 m), so
a new character dies from about 16 m where a tough one walks away. The valley is full of
ledges and rock that high, and the slate bridge before the House of Names crosses a deep one.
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

## 6c. Things to ride (this build)

The deeds are free until the game has prices: just ask the merchant. You may hold one of each,
and a deed cannot be dropped, sold or traded while it is free.

- [ ] **29l. Take a Griffon Feather from Elara or a Clockwork Ornithopter Key from Hadrik (the list says Free), walk out of a gate, and right-click it in your bags** → asked for a second one, the merchant says "You already have one of those."; "You take the helm of your Griffon." and you are sitting on it; the screen reads "At the helm of the Griffon"; the feather is still in your bags. Inside a building or a narrow lane it says there is no room. notes:
- [ ] **29m. Fly: W A S D go where you face (hold right-click and drag to turn), Space climbs, Shift descends. Go over the town, a wood, a tall rock and the river** → you never pass through a wall, a roof, a rock or a tree; you cannot cross the mountains, and you stop climbing about 120 m over the ground. notes:
- [ ] **29n. High up, press Z; then come down low and press Z again; then right-click the feather once more** → high up: "You are too high to get off. Fly lower first."; low: you are standing on the ground, unhurt, and the griffon is gone (a one-seater waits for nobody); the feather calls it again. notes:
- [ ] **29o. Let something hit you, then right-click the feather at once** → "You cannot board in the middle of a fight." until about ten seconds after the last blow. notes:
- [ ] **29p. While riding: try to attack, cast a spell, loot a bag and right-click a door; fly low past a camp** → "You cannot do that while aboard." each time; the creatures ignore you until you get off. notes:
- [ ] **29q. With a friend, a Gyrocopter Key (Hadrik): you take the helm, they right-click the gyrocopter** → they sit behind you and ride where you fly; both of you see the same flight; they can press Z to get off when you are low. notes:
- [ ] **29r. A Rowboat Oar (Elara): stand at the edge of the quay in Coldrun's harbour and right-click it; row out of the harbour and back; press Z** → a boat on the water with you at the stern, up to six aboard; it goes only where the water floats it; Z puts you in the water beside it. notes:
- [ ] **29s. An Airship Bell (Hadrik) on open ground outside the Water Gate; friends right-click the ship to come aboard, then walk, run and jump about her deck while you fly and turn** → nobody slides, sinks or falls off; right-click a bench to sit, the sit key or a walking key to get up; when she is low, right-click a gangway to step ashore. notes:
- [ ] **29t. Fly low over the roofs of Coldrun and press Z over a house, over the gap between two houses, and over a street** → over a street you are set down in it; over a roof you are refused ("You cannot get off here.") or set down in the street beside the house, never inside a building. notes:
- [ ] **29u. As a passenger high in the air, sit tight and type `/camp`; log back in** → you are standing on the ground, unhurt, never in the air and never on a mountain. notes:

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
