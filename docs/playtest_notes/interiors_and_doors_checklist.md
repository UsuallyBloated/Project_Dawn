# Interiors and Doors Playtest Checklist: 2026-12-23

Every building in Coldrun can be entered: 75 of them, with 619 rooms and landings, stairs to every
storey, furniture, lamps, windows seen through both ways, and 275 doors that open and shut.
Design: `docs/design/interiors_and_doors.md`. Session note:
`docs/session_notes/session_2026_12_23_interiors.md`.

Needs the zip and the server of the same build (minimum client 0.11.0). One seat, except sections 5
and 6, which want a second. `/loc` reads north, then west, then height.

| Place | `/loc` (north, west) | What is in it |
|---|---|---|
| Brom's shop | -716, 835 | Brom behind his counter |
| The counting house | -766, 849 | Thalia, the strongroom, the Compact's office upstairs |
| The inn | -718, 892 | common room, bar, kitchen, guest rooms on two floors |
| The smithy | -766, 890 | the forge, Hadrik's rooms over it |
| The chapel | -682, 822 | nave, altar |
| The Watch house | -686, 755 | guardroom, two cells, barracks |
| The keep | -520, 830 | great hall, rooms, the roof |
| The harbour light | -889, 851 | a stair round the tower to its gallery |
| The gates | Shore -782, 903; Water -782, 737; Charter -676, 737; Keep postern -652, 884 | guardrooms, stairs to the wall's walk |

Diagnostics: the boot line now counts the doors after the obstacles. The in-game console (backtick)
for client errors. A place you get stuck in: `/loc` and a screenshot.

## 0. Setup

- [ ] **Boot line** → `min_client=0.12.0` with `build="d6296e2"` (the vehicles shipped on top on 2026-12-25; the zip is then `4aa36ce`), or `min_client=0.11.0` with `build="e8512e1"` and the `b39dd2a` zip if the redeploy was made before that; `dev_cmds=false`, the terrain hash unchanged (`a45ef5341205`), `obstacles=57941 prisms (46512 walk, 48330 sight, 275 doors), hash db4793308c8d`, `ledger check mismatches=0`. notes:
- [ ] **Log in with the previous zip (0.10.0)** → refused: the copy of the game is out of date. notes:
- [ ] **Log in with a character left anywhere in Coldrun** → it stands clear of every wall and table. notes:

## 1. Doors

- [ ] **Right-click a shut door from close by** → it swings open and you can walk through. notes:
- [ ] **Right-click the open door's leaf** → it swings shut. notes:
- [ ] **Open a door and leave it** → it shuts by itself after about ten seconds. notes:
- [ ] **Open a door and stand in the doorway for half a minute** → it stays open, and shuts soon after you step out. notes:
- [ ] **Run straight at a door you have just opened** → it never catches you or shoves you. notes:
- [ ] **Right-click a door from across the street** → a line that says it is too far; nothing opens. notes:
- [ ] **Right-click a door through a wall, or one on the floor above you** → nothing opens. notes:
- [ ] **Left-click a door with a creature targeted** → the target is let go, as by a click on a wall. notes:
- [ ] **Hold an item and left-click a door, then a wall with a door somewhere behind it** → each asks whether to drop it. notes:
- [ ] **A wide pair (the counting house, the keep, the chapel)** → both leaves swing, apart. notes:
- [ ] **Click a door again and again as fast as you can** → it opens and shuts at a hand's pace; nothing breaks. notes:

## 2. The houses

- [ ] **Walk into five houses in different streets and climb each to its top room** → a shop or a hall below, bedrooms and workrooms above; no two quite alike. notes:
- [ ] **Run up a stair and down again** → smooth both ways: no bumping up a tread at a time, no short falls, the camera steady. notes:
- [ ] **Jump on a stair, near its foot, half way and at its top, facing both ways** → you come down on the stair. You are never thrown to another place, above all not through a wall. notes:
- [ ] **Walk off the open edge at the top of a stair, where there is no rail** → an ordinary fall to the floor below. notes:
- [ ] **Walk into tables, beds, shelves and hearths; jump onto a table and a chest** → each stops you, and you can stand on it. notes:
- [ ] **Sit down in a room, and on a stair** → you sit on the floor, not in it. notes:
- [ ] **Look closely at the corners, the ceilings and the beams for flicker or for anything coming through a wall** → none. notes:
- [ ] **Turn the camera right round in a small room and on a stair** → it stays in the room; no wall is seen through. notes:
- [ ] **Look out of a window by day, and in through the same window from the street** → you see through it both ways; the room is there behind the glass. notes:
- [ ] **Look at a row of houses from down the street** → the windows turn to painted glass with distance, with nothing popping in your face. notes:
- [ ] **Be indoors at night** → hearths and lamps light the rooms; it is dim but you can see. notes:

## 3. The public buildings

- [ ] **Brom, behind his counter** → talk to him and trade across it. notes:
- [ ] **Thalia, in the counting house** → the bank opens; a deposit and a withdrawal work. notes:
- [ ] **`/con` on Brom, Thalia, Elara and Hadrik** → each answers. (In the last zip Thalia and Hadrik did not.) Their nameplates read properly. notes:
- [ ] **The inn: common room, bar, kitchen, and every guest room upstairs** → all reached. notes:
- [ ] **The smithy, the chapel, the Watch house and its two cells** → all reached; the cells' barred doors open. notes:
- [ ] **The keep: the great hall, up through its rooms, out on the roof** → reached on foot. The keep stands on the ground again (it hung in the air in the last zip). notes:
- [ ] **The harbour light: up the stair to the gallery and round it** → reached, and back down. notes:
- [ ] **Walk away from the forge and the fish hall, looking back at them** → what stands in them stays in sight well past 100 m. notes:
- [ ] **The sawmill, the shipyard shed, the fish hall and the four cottages on stilts** → their wide doors open; their work is inside. notes:

## 4. The walls

- [ ] **Up any tower or gatehouse from the street to its top** → stairs all the way, doors out to the wall. notes:
- [ ] **Walk the wall from the Shore Gate right round to the Water Gate** → one unbroken way, through the towers. notes:
- [ ] **Step off the wall outward** → a fall that costs what its height costs, and you are outside. notes:
- [ ] **Try to get into the town from outside with the gates in front of you left alone: over the wall, through a tower, by any trick** → write down any way in. notes:

## 5. Creatures and doors (GM: Test Panel, World)

- [ ] **Spawn a Gnoll Raider in the street, run into a house and shut the door behind you** → it comes to the door, opens it and comes in after you. notes:
- [ ] **The same with a wolf** → it is held at the shut door, stops taking damage after a second, and gives up after about eight. notes:
- [ ] **With the wolf at the door, open it** → in it comes. notes:
- [ ] **Go into the shipyard's shed by its wide door, shut it, and have a gnoll come at you from far along the wall** → it opens the door as it reaches it, without running past. notes:
- [ ] **In a one-room house with the door shut, stand in each corner in turn while a gnoll comes from the street the door is on** → it comes in after you every time, wherever in the room you stand. notes:
- [ ] **Stand in the street with a house between you and a gnoll (its door on the gnoll's side)** → it goes round the house to you. It does not go in and stand at the far wall. notes:
- [ ] **Get a gnoll to follow you into a house, then leave by the door and stand outside to one side of it** → it comes out by the door after you. notes:
- [ ] **With a gnoll that has followed you into a house: walk out by the door, let it follow you out, then step back in through the same door while it stands in the doorway or just outside** → it turns and follows you in again. It is never thrown sideways out of the doorway, and it does not stand outside a door that is open. notes:
- [ ] **Stand in a house while a gnoll comes from behind it, the side with no door** → write down what it does: it comes round to the door and in, or it gives up after about eight seconds and walks home (either is the rule today; say which, and how far round it had to go). notes:
- [ ] **From a window, cast at a gnoll while it comes round the house to the door** → after its first second the casts are refused ("Your target is evading.") until it is through the door; then it fights you, and can be struck. notes:
- [ ] **Stand in a back room with two shut doors between you and a gnoll, then upstairs with a gnoll below** → it is likely held (it evades after a second, takes no damage, and gives up after about eight). Nothing is killed from there. Write down what you see. notes:
- [ ] **Fight a gnoll on a stair and round a table** → it follows you; neither of you is thrown about. notes:
- [ ] **A pet: walk through a house, up a stair and down** → it keeps up, or comes to you. notes:
- [ ] **Go up a storey and leave the pet below** → within about ten seconds it is beside you. notes:
- [ ] **Cast at a creature through a shut door, then through an open one; then through a window** → the shut door refuses the cast; the open door and the window let it land. notes:

## 6. Two seats

- [ ] **One opens a door, the other watches** → both see it swing, and both walk through. notes:
- [ ] **One stands in a doorway while the other tries to shut the door** → it will not shut: someone is in the way. notes:
- [ ] **The second player logs in while a door stands open** → they see it open. notes:
- [ ] **One stands upstairs, the other outside looks up** → the one upstairs is drawn on the right floor, not in the street or on the roof. notes:
- [ ] **Log out in an upstairs room and back in** → the same room, on its floor. notes:
- [ ] **Log out half way up a stair, and back in** → the same step of it. notes:
- [ ] **Log out on the deck of the ship at the quay, and on a pier, and back in each time** → you are aboard, or on the pier. (On the last build this ends the server for everyone: do not try it there.) notes:
- [ ] **Die in a room and run back to the corpse** → it lies on that floor and can be looted. notes:

## 7. Anywhere in the zone (the body's footing changed with this build)

- [ ] **Run across gaps narrower than yourself: between crates, between two boulders, along the harbour's stacked cargo** → you run across level; you do not drop in. notes:
- [ ] **Stand over such a gap and jump** → you jump and land there again. notes:
- [ ] **Jump down between two rocks that you do fit between** → you go down, and can jump or walk out. notes:
- [ ] **Jump off the side of a staircase where a wall stands close to it (the inn's stairs, a townhouse's), from a few steps up, several times; then walk off the side the same way** → you land once, on the floor below or on a step, and stay where you land. You never touch down on a step's edge and then drop again. notes:
- [ ] **Swim under the piers and come up under them** → your head stops at the planks. notes:
- [ ] **Run about the valley and the camps for ten minutes** → no sudden shifts of more than a step, nowhere you are held fast. notes:

## 8. Afterwards

- [ ] **Frames a second in the market, in the inn, and on the keep's roof looking over the town** → write the three down. notes:
- [ ] **Journal** → no error or panic lines; `slope_refusals` as usual; `over_budget=0`. notes:

## Notes / observations
-
