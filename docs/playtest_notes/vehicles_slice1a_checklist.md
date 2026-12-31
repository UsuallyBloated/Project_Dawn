# Vehicles, Slice 1a (Seats) Playtest Checklist — 2026-12-15

Vehicles with seats (docs/design/vehicles.md, slice 1a). A vehicle is a server entity summoned
by a deed its owner holds; whoever sits at the helm steers it, everyone else rides. The two
flying mounts of 2026-12-12 are now one-seat vehicles, and the Gnomish Gyrocopter carries a
passenger. This sheet replaces `player_flight_checklist.md` (the mount build it tested is gone).
**Shipped 2026-12-25: runs on the R720 once it is redeployed at server `d6296e2` (boot line `min_client=0.12.0`, `vehicle table kinds=5`) with the `4aa36ce` zip** (wire `PD_W0036`; a dev box needs the server from `F:\Projects\server` and the client from `F:\Projects\Project_Dawn`). Two
seats (A owns the vehicle, B is the other player) from section 4 on. *(Places rewritten
2026-12-22 for the valley.)*

| Vehicle | Deed | Sold by | Speed | Seats | Waits empty |
|---|---|---|---|---|---|
| Griffon | Griffon Feather (free for now) | Elara | 16 m/s | 1 | goes at once |
| Clockwork Ornithopter | Clockwork Ornithopter Key (free for now) | Hadrik | 20 m/s | 1 | goes at once |
| Gnomish Gyrocopter | Gyrocopter Key (free for now) | Hadrik | 18 m/s, turns slowly | 2 (the front one is the helm) | 5 minutes |

Keys at the helm: W A S D fly where your character faces (hold right-click and drag to turn),
Space climbs, Shift (Swim / Fly Down) descends, Ctrl does nothing. The sit key and
`/disembark` ask to get off. Right-click a vehicle, or `/board`, to take a seat.

Server log anchors: `vehicle summoned`, `vehicle boarded`, `vehicle left`, `vehicle ended`
(with `why`: PutAway, DeedLost, OwnerGone, Idle). An error line `aboard a vehicle that does not
hold them; set down` should never appear. Lines the player is told come on the System channel.

## Setup
- [ ] The R720 redeployed at server `d6296e2`; the boot line shows `build="d6296e2" min_client=0.12.0 dev_cmds=false` and `vehicle table kinds=5` → expected: no error. notes:
- [ ] Two clients from the `4aa36ce` zip, both in the world near the town → expected: each sees the other. notes:
- [ ] The deeds, free from Elara and Hadrik: one of each for A, a Griffon Feather for B (each takes their own: a free deed cannot be handed on) → expected: in the bags. notes:

## 1 — One seat: getting on
- [ ] **A right-clicks the Griffon Feather in the bags** → expected: "You take the helm of your Griffon. Fly low and use the Griffon Feather again (or /disembark) to land."; a griffon under you, you sit on it; the HUD reads "At the helm of the Griffon"; the feather stays in the bag. notes:
- [ ] **Hover the feather (tooltip)** → expected: it says right-click to call a griffon, not in a fight, fly low and right-click again (or /disembark) to land. notes:
- [ ] **Put the griffon away (low, right-click the feather), wait 2 s, use the Ornithopter Key** → expected: "You put your Griffon away.", then the ornithopter under you, propeller spinning, resting on its wheels. notes:
- [ ] **On the ornithopter, right-click the feather** → expected: "You already have a vehicle out. Put it away first." notes:
- [ ] **Get hit by a mob, then use a deed within 10 s** → expected: "You cannot board in the middle of a fight." notes:
- [ ] **With a mob chasing you, use a deed** → expected: the same refusal. notes:
- [ ] **Swing at a mob (or cast a nuke at it), then use a deed at once** → expected: the same refusal. notes:
- [ ] **Jump and use the feather in the air** → expected: "You cannot board while falling." notes:
- [ ] **Swimming in the harbour, use the feather** → expected: "You cannot board from the water." notes:
- [ ] **Stand in a doorway or tight against a wall and use the Gyrocopter Key** → expected: "There is no room for your Gnomish Gyrocopter here." (step into the open and it works). notes:

## 2 — At the helm: flying
- [ ] **W A S D, Space, Shift** → expected: the vehicle flies where your character faces, climbs and descends, smoothly, at its own speed; Ctrl makes it no faster. notes:
- [ ] **Turn your character (right-drag) on the griffon, then on the gyrocopter** → expected: the griffon turns with you at once; the gyrocopter swings round slowly behind your facing (about 170 degrees a second). notes:
- [ ] **Hold Space for a long time** → expected: you stop about 120 m over the ground under you. notes:
- [ ] **Fly straight at a cliff low down** → expected: you stop at it; climbing takes you up and over. notes:
- [ ] **Fly low at a house or a tree trunk** → expected: you stop at it or slide along it; higher up you fly over it, and you can settle on a roof. notes:
- [ ] **Fly the gyrocopter under the slate bridge on the Walk of Names (about 990, -1100), then at a low doorway or under a pier** → expected: it passes where its 2.6 m fit and stops where they do not; climbing under something, it stops a hair below and never pokes up through it. notes:
- [ ] **Fly low over the bay or a tarn** → expected: you skim the surface, never go under. notes:
- [ ] **High over the House of Names (about 1140, -1100), fly off the high ground's edge** → expected: you come down steadily toward your new height, never in one jump. notes:
- [ ] **Fly at the mountains round the zone** → expected: held somewhere over the mountain's foot; you never leave the zone; at worst a short pull back. notes:
- [ ] **Fly over a camp** → expected: the mobs ignore you. notes:
- [ ] **Try to cast, swing, use a skill, or send the pet to attack** → expected: "You cannot do that while aboard." (said once per ride for a repeated key). notes:
- [ ] **Stop pressing anything in the air** → expected: the vehicle hangs where it is. notes:

## 3 — One seat: getting off
- [ ] **High up, right-click the feather (or /disembark, or the sit key)** → expected: "You are too high to get off. Fly lower first." and still flying. notes:
- [ ] **Hold Shift down onto the ground** → expected: as the griffon comes to rest you step down ("You step down."), the griffon is gone, you stand. notes:
- [ ] **Right after stepping down, right-click the feather** → expected: "You must wait a moment." (2 s). notes:
- [ ] **Indoors or in a lane too narrow for it, right-click the Gyrocopter Key twice quickly** → expected: "There is no room for your Gnomish Gyrocopter here.", then "You must wait a moment." (half a second between tries after a refusal for want of room). notes:
- [ ] **Hover low over a mountain's foot at the zone's edge and /disembark** → expected: "You cannot get off here." notes:
- [ ] **Low over the bay or a tarn, /disembark** → expected: "You cannot get off here." (land on the shore). notes:
- [ ] **Settle on a roof, then on top of a great rock, and /disembark; and hover under the slate bridge and /disembark** → expected: "You cannot get off here." each time. notes:
- [ ] **Hold Shift down onto a roof (or the bay) and keep it held** → expected: one "You cannot get off here.", not a line every half second; let go and press again: one more. notes:
- [ ] **Low over open ground, /disembark** → expected: "You step down.", standing on the ground at once (no drop). notes:
- [ ] **/disembark (or /dismount) on foot** → expected: "You are not aboard anything." notes:

## 4 — Two seats: a passenger (A owns the gyrocopter, B rides)
- [ ] **A uses the Gyrocopter Key; B watches** → expected: B sees the gyrocopter appear with A seated in front. notes:
- [ ] **B right-clicks the gyrocopter from beside it** → expected: "You board the Gnomish Gyrocopter."; B sits in the back seat; B's HUD reads "Aboard the Gnomish Gyrocopter"; A sees B seated. notes:
- [ ] **B from across the market: /board** → expected: "There is nothing in reach to board."; from a few metres too far, right-click it → "You are too far away to board." notes:
- [ ] **B stands behind a wall with the gyrocopter just the other side and right-clicks it (or /board)** → expected: "There is nothing in reach to board." (no hand through a wall; the server answers a vehicle out of reach and one that is not there alike). notes:
- [ ] **A flies with B aboard** → expected: B rides in the seat, smoothly, the world moving past; B's W A S D do nothing; B can turn the camera. notes:
- [ ] **B presses the sit key (or /disembark) in the air** → expected: "You are too high to get off. Fly lower first." notes:
- [ ] **B tries to cast, swing, use a skill, drop an item on the ground, and types /sit** → expected: all refused. A cast, a swing, a skill and `/pet attack` share one line a ride: the first of them says "You cannot do that while aboard." and the rest are refused without a line until B has got off and boarded again. Dropping an item and /sit say it every time. notes:
- [ ] **B starts a spell with a long cast bar on the ground and right-clicks the gyrocopter before it finishes** → expected: B boards and the cast ends there: nothing goes off in the seat or on stepping down, and no mana is taken. notes:
- [ ] **A lands (Shift onto the ground) and holds Shift** → expected: the gyrocopter rests on the ground; nobody is put off (a craft with a passenger seat waits to be told). notes:
- [ ] **B /disembark, then A /disembark** → expected: each "You step down." and stands on the ground under the craft's middle; the gyrocopter stays where it is, empty. notes:
- [ ] **Both walk away and wait five minutes** → expected: the gyrocopter goes; A is told "Your Gnomish Gyrocopter has gone back where it came from." notes:
- [ ] **A flies low and close past B at full speed; B right-clicks it (or types /board) as it passes** → expected: "It is moving too fast to board." (a vehicle is boarded stopped or drifting, slower than a run). notes:
- [ ] **(Needs a third character; skip with two.) With both seats taken, a third asks to board** → expected: "It is full." notes:
- [ ] **B gets hit by a mob and at once right-clicks the gyrocopter** → expected: "You cannot board in the middle of a fight." notes:
- [ ] **B walks off a ledge high enough to be hurt and at once right-clicks the gyrocopter** → expected: B boards: a fall is no fight (a blow taken, a swing or a hostile cast within 10 s is). notes:
- [ ] **B jumps and right-clicks the gyrocopter in mid-air; a GM in `/fly` flight right-clicks it** → expected: "You cannot board while falling."; "You cannot do that while flying." notes:
- [ ] **(PvP on for both; needs a root of 20 s: Ensnare, a Druid of level 14.) A roots B; B right-clicks the gyrocopter at once, and again when 10 s have gone by** → expected: first "You cannot board in the middle of a fight.", then "You cannot move." until the root ends. (Nobody can be held at a helm: nothing is cast at anyone aboard. The server's test covers it.) notes:

## 5 — Seats: the helm is a seat like any other
- [ ] **A summons the gyrocopter and steps down (/disembark); B right-clicks it** → expected: B takes the back seat (the helm is left for the owner). notes:
- [ ] **A right-clicks their own gyrocopter with the helm free** → expected: A takes the helm, whoever sits in the back. notes:
- [ ] **B in the back seat types `/seat 2`** → expected: "You are already aboard." notes:
- [ ] **B, aboard in the back: /seat** → expected: "You are aboard the Gnomish Gyrocopter, in seat 2." notes:
- [ ] **B: /seat 1 (or /seat helm)** → expected: B moves to the front seat (no chat line; inside 2 s of boarding, "You must wait a moment."), the HUD reads "At the helm of the Gnomish Gyrocopter", and B can fly it. notes:
- [ ] **A right-clicks the gyrocopter while B is at the helm** → expected: A boards the back seat of their own craft. notes:
- [ ] **A (in the back): /seat 1** → expected: "That seat is taken." notes:
- [ ] **Either: /seat 3** → expected: "There is no such seat."; **/seat 300** → the same; **/seat x** → "Usage: /seat [seat number | helm | deck]". notes:
- [ ] **B flies off with A aboard; A right-clicks the Gyrocopter Key (A is not at the helm)** → expected: "You put your Gnomish Gyrocopter away."; B is told "The Gnomish Gyrocopter is put away, and you are set down."; both stand on the ground under where it last flew over open ground, unhurt, whatever the height. notes:
- [ ] **A on the ground, B alone at the helm in the air; A right-clicks the key** → expected: the same: the craft is put away and B is set down unhurt. notes:
- [ ] **A at the helm, high: right-click the key** → expected: "You are too high to get off. Fly lower first." (the pilot lands it first). notes:
- [ ] **A alone, high: /seat 2, wait two seconds, right-click the key** → expected: the same refusal (with nobody else at the helm the owner lands it first, from either seat); the gyrocopter hangs where it was left; /seat 1, fly down, and the key puts it away. notes:

## 6 — The deed, leaving and saving
- [ ] **A (with more than 49 hit points, or lower: 10 m costs 10) alone on the griffon about 20 m up: destroy the feather (drag it to the trash)** → expected: "Your Griffon is gone, and you fall!"; A is on the ground where the griffon last flew over open ground and loses what a fall from that height costs (20 m costs 49 HP). notes:
- [ ] **A (as above) at the gyrocopter's helm with B aboard, about 20 m up: A destroys the key** → expected: A as above; B is told "The Gnomish Gyrocopter is gone, and you are set down." and loses nothing. notes:
- [ ] **A stands on the ground beside the gyrocopter with B in the back seat, and destroys the key** → expected: A is told "Your Gnomish Gyrocopter is gone."; B "The Gnomish Gyrocopter is gone, and you are set down."; nobody is hurt (only an owner riding in the air pays the fall). notes:
- [ ] **Over a crag, a roof, or the mountains past the zone's edge, destroy the deed** → expected: put on open ground inside the zone where the vehicle last flew over some, never left on the crag or the mountains. notes:
- [ ] **A at the helm in the air with B aboard: A uses Quit Game** → expected: B is told "The Gnomish Gyrocopter's owner has left, and you are set down." and stands on the ground, unhurt; A logs back in on the ground too. notes:
- [ ] **B (a passenger) closes the window (X) in the air; A flies on** → expected: B's body stays in the back seat for about 40 s (10 s for the server to notice the dropped link, then the 30 s every unclean exit lingers), the seat taken all that time, and a login by B before then is refused; after it B comes back on foot on open ground the craft last flew over, never in the air, and the back seat is free. notes:
- [ ] **B aboard in the air: /camp** → expected: the 30 s countdown runs from the seat (no need to sit); B leaves; B logs back in on the ground. notes:
- [ ] **A at the helm, hovering with no key held: /camp, then press W** → expected: the countdown starts, and vanishes the moment the craft is flown (a helm that flies is not sitting still). **Hold W and type /camp** → the craft stops while you type; the countdown shows for a moment at most and goes as W flies her on. notes:
- [ ] **A on the griffon in the air: Quit Game, log back in** → expected: on foot on the ground where the griffon last flew over open walkable ground (not a roof or a crag). notes:
- [ ] **A group-mate on the ground casts Evacuate (Druid 16) with A aboard nearby (within 30 m)** → expected: A arrives in the town on foot; A's one-seat vehicle is gone. notes:
- [ ] **A GM aboard: `/damage 99999`** → expected: the death screen; the corpse lies on open ground under where the vehicle last flew over some, never on a roof or in the air. On B's screen too the body lies there, not hanging where the seat was. notes:
- [ ] **A GM aboard: /fly, and the Test Panel's Fling** → expected: "You cannot do that while aboard." for /fly; the fling does nothing. notes:

## 7 — Nothing is earned or fought from a seat
- [ ] **A and B grouped; B kills a mob on the ground right under A's hovering griffon** → expected: B gets the whole XP; A gets no share and no journal credit. notes:
- [ ] **A has a pet out, following, and summons the griffon; `/pet attack` from the seat** → expected: the pet stands where it is; "You cannot do that while aboard." notes:
- [ ] **A sends the pet at a mob and summons the griffon while they fight** → expected: "You cannot board in the middle of a fight.", for as long as the mob lives: it holds the pet's blows against A too. notes:
- [ ] **A leaves the pet on guard (`/pet guard`) and hovers over it; a mob (or B, PvP on) hits the pet** → expected: the pet takes the blows and does nothing: it takes no target and lands no blow while its owner is aboard, and a mob that dies beside it pays A nothing. notes:
- [ ] **A bard singing takes a seat** → expected: the song stops. notes:
- [ ] **Both /pvp on; B attacks A on the griffon, and A (aboard) tries to attack B** → expected: neither lands; "You cannot do that while aboard." for A. notes:
- [ ] **Both /pvp on; A has a pet on the ground and takes a seat; B attacks the pet** → expected: the pet can be hit as if A were on foot. notes:
- [ ] **A mob is chasing A; A reaches a parked gyrocopter and right-clicks it** → expected: refused ("You cannot board in the middle of a fight."); the mob still has A. notes:

## 8 — What other players see
- [ ] **B watches A summon, fly about and step down** → expected: the vehicle appears, A sits on it (not standing, not walking), it moves smoothly, and at the end the vehicle goes and A stands. notes:
- [ ] **A flies the gyrocopter with a passenger past a third viewer (or B watches from the ground as A flies alone)** → expected: every rider sits in their own seat and turns with the craft. notes:
- [ ] **A is aboard; B logs in nearby** → expected: B sees the vehicle and A seated on it at once. notes:
- [ ] **A flies out of B's sight and back; and A flies toward B from out of sight while B walks toward A** → expected: the vehicle and its riders leave and return together, whichever of the two crossed the line of view; nobody is left hanging in the air or standing on the ground where the craft was. notes:
- [ ] **A lets go of the gyrocopter's helm in mid-flight (`/seat 2`); B watches** → expected: on B's screen the craft stops where it was let go at once; it does not hang back and then jump there. Let go less than 3 m over open ground, it comes to rest on the ground. notes:
- [ ] **A parked, empty gyrocopter** → expected: it stays drawn where it was left for both seats; walking into it does not stop a body (a parked vehicle is not solid). notes:

## 9 — Regression
- [ ] **A GM's /fly on foot** (25 m/s, Ctrl boosts, land by descending) → expected: as before. notes:
- [ ] **The Brown Steed Whistle** → expected: still "Mounts are not available online yet." notes:
- [ ] **Walking, jumping, swimming, sitting and /camp on the ground** → expected: unchanged (the sit key sits when you are not aboard). notes:
- [ ] **Server journal for the sitting** → expected: `vehicle summoned / boarded / left / ended` lines for what was done; no `aboard a vehicle that does not hold them` error, no panic. notes:

## Notes / observations
-
