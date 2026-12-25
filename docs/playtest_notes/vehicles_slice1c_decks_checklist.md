# Vehicles, Slice 1c (Walking on Decks, the Airship) Playtest Checklist — 2026-12-22

An airship is a vehicle with a deck (docs/design/vehicles.md, "As built: slice 1c"): up to twelve
people aboard, nine seats, and everyone out of a seat walks about on her while she flies. The deck
is walked in the ship's own frame on both sides, so nothing she does should move anyone on her.
**Shipped 2026-12-25: runs on the R720 once it is redeployed at server `d6296e2` (boot line `min_client=0.12.0`, `vehicle table kinds=5`) with the `4aa36ce` zip** (wire `PD_W0036`; a dev box needs the server from `F:\Projects\server` and the client from `F:\Projects\Project_Dawn`). Two seats: A owns the ship, B is the other
player. Run `vehicles_slice1a_checklist.md` first if it has not been run: this sheet assumes seats
work.

| Vehicle | Deed | Sold by | Speed | Aboard | Waits empty |
|---|---|---|---|---|---|
| Airship | Airship Bell (12,000 c, 1 g 20 s) | Hadrik | 12 m/s, turns 0.6 rad/s | 12, nine of them seated | 5 minutes |

**The ship:** the wheel is on the raised deck at the stern, a bench behind it at the stern rail; the
cabin is amidships with its door facing the stern, a chart table and a bench inside; a bench at each
rail forward of it, the mast between them; crates and barrels at the bow. A gangway on each side,
just forward of the step up to the stern.

**Where to call her:** she is 22 m long and wants open, fairly level ground.
Good places (`/loc` reads north, west):

| Place | `/loc` |
|---|---|
| Beside the Lantern Road, 85 m out of the Water Gate | -820, 650 |
| On the road itself, further out | -780, 590 |
| Inside the walls, the open west end of the market's level | -740, 880 |

She rests on the highest ground under her hull, so on a slope she stands a little off the ground at
your feet.

Keys at the wheel: W A S D fly where your character faces (hold right-click and drag to turn),
Space up, Shift down. On the deck the keys are the ground's: run, crouch, sit, jump. The sit key or
any walking key gets a passenger up out of a seat. Right-click the ship from the ground to come
aboard; aboard her, right-click a seat to take it, a gangway to step ashore. `/seat`, `/seat 3`,
`/seat helm`, `/seat deck`, `/board`, `/disembark` do the same.

Server log anchors: `vehicle summoned`, `vehicle boarded` (`to=Deck(...)` for the deck, `to=Seat(0)`
for the wheel), `vehicle left`,
`vehicle ended`. An error line `aboard a vehicle that does not hold them; set down` should never
appear. Lines the player is told come on the System channel.

## Setup
- [ ] The R720 redeployed at server `d6296e2`; the boot line shows `build="d6296e2" min_client=0.12.0 dev_cmds=false` and `vehicle table kinds=5` → expected: no error. notes:
- [ ] Two clients from the `4aa36ce` zip, both in the world outside the town's walls → expected: each sees the other. notes:
- [ ] A has an Airship Bell (Hadrik, or GM `/give`); if you can, one of the two is a Gnome (the only race with a body that walks) → expected: in the bag. notes:

## 1 — Calling her
- [ ] **Inside a building (the inn, the counting house) or in a lane between houses, A right-clicks the bell** → expected: "There is no room for your Airship here."; no ship; the bell stays in the bag. notes:
- [ ] **There, right-click the bell again at once** → expected: "You must wait a moment." (after a refusal for want of room a deed waits half a second before another place is looked for). notes:
- [ ] **On open ground, A right-clicks the bell** → expected: "You take the helm of your Airship." and the rest of that line; the ship stands on the ground, A at the wheel on the stern, **on their feet**, not sitting; the HUD reads "At the helm of the Airship". notes:
- [ ] **Look the ship over from the wheel (hold left-drag to look round)** → expected: nothing flickers; the gas bag is overhead and the camera never ends up inside it. notes:
- [ ] **Hold Space for 5 s, then W** → expected: she rises and gathers way at once; the screws at the stern turn faster under way; turning the camera brings her head round slowly (0.6 rad/s). notes:

## 2 — Walking about (A alone, or B on the deck while A flies)
- [ ] **B right-clicks the ship from the ground** → expected: "You come aboard the Airship."; B stands on the deck at the head of the nearest gangway, not in a seat; the HUD reads "On the deck of the Airship". notes:
- [ ] **B walks about while she stands on the ground** → expected: exactly the ground's walk: same speed, no jerks, stops dead when the keys are let go. notes:
- [ ] **A takes her up and round in a circle while B stands still on the deck** → expected: B does not slide at all, on either screen; B's view turns with the ship. notes:
- [ ] **B runs from the bow to the stern and back while A turns and climbs** → expected: no pulling back, no jitter, no drifting to one side; the legs run at the speed of the feet over the deck. notes:
- [ ] **B walks into the rail everywhere round the ship, and along it at a slant** → expected: slides along it; never over it, never outside the ship. notes:
- [ ] **B jumps at the rail, at full run, and from the stern bench at the rail** → expected: comes down on the deck every time. Nobody can fall off her. notes:
- [ ] **B jumps on the spot while she is climbing fast, then sinking** → expected: the same jump as on the ground, landing where it began. notes:
- [ ] **B walks up the step to the stern, then off its edge beside the step** → expected: up without a jump; down with a short drop and no damage. notes:
- [ ] **B walks into the cabin, up to the chart table, and out** → expected: the door is wide enough; the camera stays inside the cabin; the walls stop B. notes:
- [ ] **B jumps onto a barrel, onto the crate, onto the two stacked crates** → expected: the low ones are stood on; the stacked pair is a climb by way of the single crate. notes:
- [ ] **B jumps under the cabin's roof** → expected: the head stops at the roof; no passing through it. notes:
- [ ] **B sits down on the deck (sit key), then a walking key** → expected: sits as on the ground and gets up. notes:
- [ ] **B, hurt and low on mana, sits on the deck (and then in a seat) for a minute and watches the bars** → expected: they fill at the standing rate, not the seated one: nobody rests aboard, since nothing can reach anyone there. notes:
- [ ] **B (a caster) sits on the deck while A flies at full speed, picks a spell in the book (B) and clicks a gem; then the same from a bench** → expected: on the deck the two seconds run out and the spell is in the gem, however far she went meanwhile; on the bench "You must be sitting to memorize spells.": a seat is no sitting down. notes:
- [ ] **B jumps off the cabin bench along the side of the chart table, runs off the edge of the raised stern, and runs off a barrel** → expected: B always ends standing on something (the deck, the bench, a top), never hanging in the air beside a thing; where B came down against the side of something, B is put just clear of it. notes:
- [ ] **B latches autorun on the deck and lets it run B into the rail; then right-clicks a bench with it latched; then latches it again and steps ashore; then presses the autorun key in a seat** → expected: the run slides along the rail like any walk; it ends in the seat and it ends ashore (B stands still in both); the key does nothing from a seat. notes:
- [ ] **(PvP on for both; needs a snare of 30 s: Snare, a Druid or a Ranger of level 4.) On the ground A snares B; B waits 10 s, comes aboard and walks the deck** → expected: B walks slowly and smoothly until the snare runs out, with no surging ahead and being pulled back. (Nobody can be rooted, stunned or mezzed aboard: nothing is cast at anyone there, and a held body is not let aboard. The server's test covers a hold at the wheel and on a deck.) notes:
- [ ] **B crouches and walks** → expected: half speed, as on the ground. notes:

## 3 — Seats
- [ ] **B right-clicks a bench at the rail from beside it** → expected: B sits there, facing ahead. notes:
- [ ] **With A at the wheel, B types `/seat helm`** → expected: "That seat is taken." (A right-click on the wheel's place lands on A instead, targeting A and opening inspect: a taken seat is not clicked.) notes:
- [ ] **B comes aboard, stays at the head of the gangway (more than 2 m from every seat) and types `/seat`** → expected: "There is no free seat beside you." notes:
- [ ] **B, seated, types `/seat` with the number of the seat B is in; B on the deck types `/seat deck`** → expected: "You are already aboard." each time. notes:
- [ ] **B right-clicks a bench at the far end of the ship** → expected: "That seat is too far away." notes:
- [ ] **B stands outside the cabin's wall and asks for the bench inside (`/seat 6`)** → expected: refused the same way: no taking a seat through a wall. notes:
- [ ] **B on the ground beside her types `/seat 3`** → expected: "Come aboard first." notes:
- [ ] **Seated on a bench, B presses the sit key; seated again, B holds a walking key** → expected: the first time B is on their feet where the seat is, on the bench, a step over the deck, facing the way B looked; the second B gets up and walks off its edge. notes:
- [ ] **B sits and gets up again quickly, several times** → expected: at most one change each half second ("You must wait a moment."), nothing stuck. notes:
- [ ] **A leaves the wheel in the air (`/seat deck`, or the sit key)** → expected: the ship stops and hangs where she is; A is on the deck. B may take the wheel and fly her. On B's screen she stops where she was let go at once: she does not hang back and then jump there. notes:
- [ ] **A leaves the wheel with her less than 3 m over open ground, three ways: `/seat deck`, a right-click on a bench, and a right-click on the gangway** → expected: each time she comes to rest on the ground at once, whichever way A left the wheel; higher than that she hangs. notes:

## 4 — Coming aboard and leaving
- [ ] **B asks to step ashore 20 m up (`/disembark`, or right-click a gangway)** → expected: "You are too high to get off. Fly lower first."; B stays aboard. notes:
- [ ] **A holds her with her bow low over a cliff's top that can be walked to, the rest of her out over the drop; B asks to step ashore; then A (at the wheel, B aboard again) right-clicks the bell** → expected: B is set down on the cliff's top, by the bow, unhurt; put away, she sets both down there. Nobody ends at the foot of the drop. Over a top no path leads to: "You cannot get off here." both times, and she stays out. notes:
- [ ] **A lands her on a hillside with her bow uphill; B asks to step ashore. Then she lies across the slope, one side uphill, and B asks from the gangway on the low side** → expected: B is on the ground beside her or under her bow, wherever on the hill she lies; across the slope B comes off on the uphill side or under her when the ground at the low side's gangway is more than 3 m under the hull: no gangway is a way down a hill. notes:
- [ ] **A brings her down onto open ground; B walks to the port gangway and right-clicks it** → expected: "You step down."; B stands on the ground at the foot of that gangway, unhurt. (Whichever gangway is clicked, B goes down the one B stands nearest.) notes:
- [ ] **B comes back aboard from the other side** → expected: at the head of the starboard gangway. notes:
- [ ] **A steps ashore too and comes back aboard (right-click her hull), first with nobody at the wheel, then with B at it** → expected: "You take the helm of the Airship.": her owner goes straight to a free wheel; with B at it, "You come aboard the Airship." and A is on the deck like anyone. notes:
- [ ] **B walks under her while she stands** → expected: she is not solid to anyone outside her (as every vehicle). notes:
- [ ] **B dies on open ground and respawns; A parks her over B's corpse; B right-clicks the corpse through her hull** → expected: the loot window opens: B's own corpse within reach takes the click. (A stranger's corpse there does not: the click comes aboard.) notes:
- [ ] **On the ground, B stands close beside her bow, where she is narrow; A, also on the ground, right-clicks B. Then drop an item on her far side and right-click her hull with the item behind it** → expected: A targets and inspects B and does not go aboard; the click on her hull comes aboard, whatever lies behind her. notes:
- [ ] **B starts a spell with a long cast bar on the ground and right-clicks her before it finishes** → expected: B comes aboard and the cast ends there: nothing goes off on the deck or on stepping ashore, and no mana is taken. notes:
- [ ] **B falls far enough to be hurt and right-clicks her at once; B half drowns beside her, right-clicks her while swimming, and again once wading; then a mob hits B and B right-clicks her** → expected: after the fall B comes aboard (what the world does to a body is no fight); swimming, "You cannot board from the water.", and on their feet B comes aboard; after the blow "You cannot board in the middle of a fight." for 10 s. notes:
- [ ] **A holds her low over the ground beside a wall or a rock, B asks to leave on that side** → expected: B is put where there is room (the other gangway's foot, or under her), never inside the wall. notes:
- [ ] **With A still aboard, A right-clicks the bell in the air** → expected: "You are too high to get off. Fly lower first."; she stays out. notes:
- [ ] **On the ground, B aboard, A right-clicks the bell** → expected: "You put your Airship away."; B is told and stands on the ground, unhurt. notes:

## 5 — What the others see
- [ ] **A watches B run, jump, crouch and sit on the deck while A flies** → expected: B is where B says they are, smooth, turning with the ship; the jump is seen. notes:
- [ ] **B on the ground watches A fly past with a third person walking (or A at the wheel)** → expected: nobody lags behind her or stands in the air beside her. notes:
- [ ] **B walks out of view and back while she is under way; and A flies her toward B from out of view while B walks toward her** → expected: the ship and everyone on her are drawn again together, each in their place, whichever of the two crossed the line of view; nobody is left standing in the air where she was. notes:
- [ ] **B logs in near her with A aboard** → expected: the ship, then A at the wheel or on the deck, never standing in the air. notes:

## 6 — Nothing is gained from a deck
- [ ] **From the deck, over a mob: attack it, cast at it, use a skill, shoot a bow, send a pet** → expected: all refused. The line "You cannot do that while aboard." is said once a ride for the five together: the first of them says it, the rest are refused without a line until B has stepped ashore and come aboard again. notes:
- [ ] **B leaves a pet on guard on the ground and comes aboard; a mob (or A, PvP on) hits the pet** → expected: the pet takes the blows and does nothing: it takes no target and lands no blow while its owner is aboard, and earns B nothing. notes:
- [ ] **A mob under her** → expected: it does not notice anyone aboard. notes:
- [ ] **PvP on for both, B on the ground attacks A on the deck** → expected: refused; nothing lands. notes:
- [ ] **A holds her low beside a loot bag (or B's own corpse), so that it lies clear of her hull and within 6 m of B; from the deck B right-clicks it over the rail and takes something; B drops an item; B casts Bind Affinity** → expected: the loot window opens, and taking anything from it is refused ("You cannot do that while aboard."); the drop is refused with the same line; the cast is refused as every cast is. notes:
- [ ] **A and B trade on the deck while she flies (hold an item, click the other)** → expected: works as on the ground. notes:
- [ ] **Hover against the mountains at the zone's edge and try to leave onto them** → expected: refused, however low: nobody gets out of the zone by ship. notes:
- [ ] **Thirteen people (or as many as you have)** → expected: the thirteenth is told "It is full." (Two seats cannot run this; the server's test does.) notes:

## 7 — Ending
- [ ] **A closes the game window with B on the deck in the air** → expected: the ship hangs for about 40 s (10 s for the server to notice the dropped link, then the 30 s every unclean exit lingers; a login by A before then is refused), then goes; B is told "The Airship's owner has left, and you are set down." and stands on open ground she last flew over, unhurt. notes:
- [ ] **B closes the game window on the deck and logs back in** → expected: B's body stays on the deck for about 40 s, taking a place aboard, and a login before then is refused; after it B is on open ground she last flew over, not in the air and not aboard. notes:
- [ ] **B sits on the deck and types `/camp`** → expected: it runs its 30 s and B leaves; walking ends it. notes:
- [ ] **A (with more than 49 hit points, or lower: 10 m costs 10) alone aboard, about 20 m over open ground: A destroys the bell (drag it to the trash). (A GM can `/give` another.)** → expected: "Your Airship is gone, and you fall!"; A is on the ground below and has lost what a fall of that height costs (20 m costs 49 HP). notes:
- [ ] **The same with her bow low over the top of a cliff that can be walked to, and the rest of her out over the drop** → expected: "Your Airship is gone."; A stands on the cliff's top, by the bow, unhurt: she was low, so she had landed there. Nobody ends at the foot of the drop, free or not. notes:
- [ ] **She lies the same way, bow low over the cliff's top and the rest of her out over the drop, with B aboard: B closes the game window and logs back in when the body has gone; then B aboard there again dies (a GM's `/damage 99999`)** → expected: both times on the cliff's top by the bow, B and then B's corpse: whoever is left aboard a ship that is low is where they could have stepped off her, not where her middle is. notes:
- [ ] **Everyone leaves her; wait 5 minutes** → expected: she goes by herself; A's bell is still in the bag. notes:

## 8 — Regression
- [ ] **Fly the griffon and ride the gyrocopter's passenger seat** → expected: as before; a passenger's view now turns with the vehicle. notes:
- [ ] **Row the boat with a passenger** → expected: as before. notes:
- [ ] **Right-click an NPC, a corpse, a sign, a chest while standing right in front of it, and with your own body between it and the camera** → expected: it answers; your own body no longer gets in the way of a right-click. notes:
- [ ] **Left-click a player standing behind or on a vehicle** → expected: they are targeted; the vehicle never swallows the click. notes:
- [ ] **On a local server (Windows): run about for a minute** → expected: steadier than before (a Windows server used to tick 16 times a second and pulled everyone back a little, all the time). notes:
- [ ] **Journal (server log) after the sitting** → expected: no `error` line; `vehicle ended` with the `why` that fits. notes:

## 9 — Doors (added 2026-12-24, with the open doors build merged in)
Most doorways are too narrow for a vehicle to stand in (the walls either side stop the hull), so the second row needs the widest doorway you can find; if none will take a hull, mark it `[-]`: the server's tests hold the rule (`a_door_does_not_shut_on_a_vehicle_and_is_not_worked_from_one`, `a_door_that_may_shut_is_never_in_a_hull`).
- [ ] **In a seat, or standing on the airship's deck, with a door within reach: right-click the door** → expected: the door does not move; "You cannot do that while aboard." on every such click. On foot again the same click opens it. notes:
- [ ] **Open a doorway wide enough for a griffon or a gyrocopter, summon or land it standing in the doorway, and wait 20 s; B right-clicks the open door** → expected: the door stays open for as long as the vehicle is in it; B is told "Something is in the doorway."; put the vehicle away and the door shuts by itself within about 10 s. notes:
- [ ] **Land beside a doorway with the door open, so that a seat is over the doorway, and step off; then again with the door shut** → expected: both times you are set down beside the doorway, never in it, and at the same spot whether the door is open or shut. notes:
- [ ] **A holds the airship low over a doorway, so that her hull is over the door; B, on the ground within reach of the door, right-clicks the door through her** → expected: the door opens (or shuts); the ship does not take the click, and B does not go aboard. notes:
- [ ] **Fly a griffon or a gyrocopter low over the roofs of Coldrun (the waterfront houses first), hold still over a roof and press the key to get off; try over the ridge of a roof, over its eaves, and over the gap between two houses** → expected: over a roof you are refused or set down in the street beside the house, never inside it; with every door of that house shut you are never in a room you could not have walked into. notes:
- [ ] **Land a gyrocopter on a flat roof, get off, walk into the house below and stand under where it rests; try to board it from inside** → expected: "That seat is too far away." from inside the house; from the roof beside it you board as usual. notes:
- [ ] **On the airship's waist, jump toward the step up to the raised deck at the stern, from beside it and from in front of it** → expected: one smooth jump that carries you onto the step and on up; no hitch or snap as you pass the step, on your own screen or a partner's. notes:

## Notes / observations
-
