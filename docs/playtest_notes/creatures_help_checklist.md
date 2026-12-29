# Creatures Help Their Own Kind Playtest Checklist — 2026-12-28

Until now a creature fought only whoever it noticed or was struck by, so a camp could be fought
one at a time whatever stood beside the fight (a wolf pack excepted). Now some creatures come to
the help of their own kind, case by case (the user, 2026-12-28: "humanoids and intelligent
creatures assist eachother", undead and animals do not, and "this all happens within a
particular range"). One that stands idle within its range of a fight of its own faction's, and
sees it, comes for whoever that fight is with (server branch `feat/mob-navigation`;
`entity/assist.rs`; rule C8 in `docs/reference/invariants.md`). This sheet checks that the right
creatures help and the others do not, and that it cannot be used: nothing can be killed at the
foot of a perch through it, nobody hidden is found through it, and nobody answers for a fight
they had no part in.

**Server only.** No new zip: any client that logs in shows it. It needs a server built from the
side branch, which is not on the R720 until the user says so. Not one of the must-play rows:
this sheet waits until after the door, like every sheet but the short one.

| Thing | What it is |
|---|---|
| Who helps | Gnoll Raider, Gnoll Brute, Greth Bonecrusher, Bandit Scout: each its own faction only |
| Who does not | Everything undead and every animal (a wolf pack keeps its own rule: its pack, from 30 m) |
| From how far | 15 m from the creature that is fighting |
| What it must see | The creature that is fighting, or whoever it is fighting |
| Whom it comes for | Somebody within about 31 m of where it stands (nine tenths of its 35 m leash) |
| What it never does | Help while walking home, asleep or stunned; come for somebody hidden; join a creature that is itself evading (stuck below a perch, or on its way round a wall) |

**Why most rows are GM rows.** In the camps these creatures see about as far as they help from
(a Raider sees 14 m and helps from 15 m, a Brute sees 16 m), and their posts are 19 m and more
apart. So in a camp you can seldom tell "it came to help" from "it saw me". A GM can: **take off
first** (`/fly`: nothing notices a flier), drop creatures from the Test Panel where the row
says, fly off, land (`/fly off`) and strike from there. A spawned Raider sees 9 m, a Scout 8 m,
a skeleton 7 m, a wolf 10 m, Greth 10 m, so from 20 m away none of them notices you by itself.
Strike with a spell (30 m) or, from 20 m, a bow (25 m). Nothing is logged for a creature that
helps; the journal should only stay clean.

## Setup
- [ ] Server built from the side branch, `dev_cmds=false` on the boot line. notes:
- [ ] A GM caster with a spell of full reach (30 m); a character of level 8 or more for the camp rows; a Rogue (Hide) for section 5; a pet class for the pet row; a second seat for the rows that say so. notes:

## 1 — Who helps (GM, from the air)
- [ ] **Drop two Gnoll Raiders 5 to 10 m apart, fly 20 m off, land, strike one** → the one struck comes, and the other comes with it though you never touched it and it could not see you from there by itself. notes:
- [ ] **Watch the one that helped** → it runs at you at its usual speed, strikes, and the two stand round you (the making-room sheet). notes:
- [ ] **Kill both** → experience, loot and quest credit as for any kill; nothing odd about the one that came to help. notes:
- [ ] **Drop two Bandit Scouts 5 to 10 m apart and strike one from 20 m** → both come. notes:
- [ ] **Drop a Gnoll Raider and Greth Bonecrusher on one spot and strike the Raider from 20 m** → Greth comes too. notes:
- [ ] **Drop a Gnoll Raider and a Bandit Scout on one spot; strike the gnoll, then the bandit** → each turns on you only when you strike it; neither helps the other. notes:
- [ ] **Drop two Gnoll Raiders and two Grey Wolves on one spot; strike one gnoll** → the other gnoll comes as well; neither wolf does. notes:
- [ ] **Then strike one of the wolves** → it turns on you; the other wolf does not. notes:
- [ ] **Drop two Decrepit Skeletons on one spot and strike one from 20 m** → the other stands where it is. notes:
- [ ] **Drop two Gnoll Raiders 5 m apart, land 20 m off and do nothing for a minute** → nobody comes: nobody is fighting. notes:

## 2 — In the camps
- [ ] **Hide Rack: stand 30 m from one gnoll, on a side where no other gnoll is within about 31 m of you, and strike it with a spell** → it alone comes. notes:
- [ ] **Fight it where it reached you, well away from the camp** → nobody joins. notes:
- [ ] **Walk into the camp and fight among them** → you soon have two or three on you: each joins as the fight, or you, comes near it. notes:
- [ ] **Tithe Bend: strike one Bandit Scout at its post from range** → it alone comes (the posts are 34 m and more apart). notes:
- [ ] **Dog Parliament: strike one Gnoll Brute from range** → it alone comes (42 m and more apart). notes:
- [ ] **A wolf pack out in the valley** → as before: strike one and its whole pack comes, and nothing else joins them. notes:
- [ ] **Penny Graves, Fern Fold, The Riddle: strike one skeleton, wolf or rat from range** → the others stay unless you come within their own sight. notes:

## 3 — What it must see (GM, from the air)
- [ ] **Drop one Gnoll Raider in the open and a second within 15 m of it but round the corner of a house or behind a big rock; land 20 m off where you see only the first, and strike it** → the first comes; the second, which sees neither of you, stays. notes:
- [ ] **Fight the first to where the second can see it, or see you** → the second comes. notes:
- [ ] **Drop two Gnoll Raiders either side of a low fence they see over, and strike one from 20 m** → both come, the far one walking round if it must. notes:
- [ ] **In Coldrun: drop a Gnoll Raider in the street 10 m from a house's door. Land at the door, go in, shut it, and drop a second Gnoll Raider beside you, which sets upon you** → the one in the street stays where it is: the door is shut and it sees neither of you. notes:
- [ ] **Open the door** → the one in the street comes in after you. notes:

## 4 — How far they come (GM, from the air, with a 30 m spell)
- [ ] **Drop a Gnoll Raider, fly 12 m on in a straight line and drop a second, fly 28 m further the same way, land, and strike the nearer one** → it alone comes: the one behind it is 40 m from you, past the 31 m a helper sets out for. notes:
- [ ] **Drop two Gnoll Raiders side by side, land 28 m off, and strike one** → both come. notes:

## 5 — Nobody hidden is found through a fight (two seats)
- [ ] **A Rogue lets one gnoll set upon it and then Hides (the gnoll stays on it: it had found the Rogue already). A GM in flight then drops a second Gnoll Raider 10 to 13 m from the Rogue** → the second stands where it is while the Rogue stays hidden and still, though one of its kind is fighting beside it. notes:
- [ ] **The Rogue takes a step, which ends the Hide** → the second gnoll comes at once. notes:
- [ ] **One seat fights a GM-dropped Gnoll Raider among others of its kind while a GM hovers in flight beside them** → the gnolls help against the one fighting; nobody comes for the flier. notes:
- [ ] **GM drops two Gnoll Raiders 5 m apart; a pet class standing 20 m off sends its pet at one** → both gnolls go for the pet. notes:

## 6 — It cannot be used
- [ ] **Stand on a rock or a crate no gnoll can climb, with two GM-dropped Gnoll Raiders 20 m off in plain sight, and strike one with a weak attack** → both come to the foot. Each can be hurt while it runs in and for about one second once it is held at the foot; after that your blows and spells are evaded ("Your target is evading."). About eight seconds later each walks home, and is whole again when it gets there. notes:
- [ ] **Keep at it for two minutes** → gnolls come and go below you; none that reached the foot alive dies there. (One you kill, you killed on its run in, as you always could.) notes:
- [ ] **Strike a gnoll that is walking home** → it takes nothing, and no other gnoll comes for you because of it. notes:
- [ ] **Two seats: A fights one of two GM-dropped Gnoll Raiders; B walks past in plain sight, 20 m or more from both, and touches nothing** → nobody comes for B. notes:
- [ ] **Two seats: B (the GM) drops two Gnoll Raiders 8 m apart and lands 25 m off. A walks to within 9 m of the nearer one, on the side away from the other, and strikes nothing** → the nearer one comes for A, and the other comes to help. notes:
- [ ] **B then strikes both until both turn on B. A walks away, waits ten seconds, and takes a griffon or boards a boat** → A is let aboard: nothing is after A any more. notes:
- [ ] **B kills both gnolls; compare A's `/factions` before and after** → A's standing with the gnolls has not moved: A did nothing to either. notes:
- [ ] **Run through Hide Rack and out the far side with gnolls behind you** → those that lose you (35 m) walk home; none follows across the valley, as before. notes:

## 7 — Regression
- [ ] **Ordinary single pulls everywhere else (rats, boars, spiders, skeletons, zombies)** → unchanged. notes:
- [ ] **A camp of gnolls fought by a group** → kill credit, experience shares and loot as before. notes:
- [ ] **Doors (Coldrun, GM spawns)** → a gnoll that comes to help opens a door only where its own walk leads through it, as before. notes:
- [ ] **Journal after the sitting** → no errors or warnings, and the `world health` lines show no tick over budget. notes:
