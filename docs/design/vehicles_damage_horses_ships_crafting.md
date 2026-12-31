# Vehicles, the next slices: damage, horses, big ships and crafted vehicles

*Planned 2026-12-30, nothing built. The vehicles that exist (a griffon, an ornithopter, a
gyrocopter, a rowboat and an airship) are `docs/design/vehicles.md`; this plan takes over its
section 3.10 and the later slices of its section 7. Section 13 has the order, section 16 the
calls that are the user's. Checked against server `17cc839` and client `c9fdba9`.*

## 1. What the user decided (2026-12-30)

| Asked | Answer, in their words | What it means here |
|---|---|---|
| The airship's model | "Stick witht he current plan" | Art keeps its order: the pit, the Gnome's skin, the mountain with the keep and town, then the airship |
| Prices | "We havent figured out the cost of anything yet. right now it should be free so people can test it." | All five deeds cost nothing until prices are set (section 13, slice 0) |
| Who may board | "Eventually it might be nice for people to kick off other people they dont want." | Section 12 |
| Merchants, quests and the bank from a seat | "interesting. a midevil drive through." | It stays, on purpose |
| Carts and horses | "Riders can be attacked and dismounted." | Section 9 |
| Large ships, and sea caves any boat may enter | "Yes" | Section 10 |
| Fighting aboard and vehicle damage | "This is important. I think damage can make for some great gameplay opportunities" | Sections 4 to 8; it comes first |
| Vehicles players build | "Love this. similar to speeders in SWG." | Section 11 |

## 2. The idea

Today a vehicle cannot be touched and cannot be lost. That keeps it honest and makes it a taxi.
This plan gives it stakes: something in the bay goes for your boat, the boat takes the blows, it
gets slower, it can go down, and it stays hurt until somebody mends it.

What that buys in play:

- **A crew has jobs.** One steers, one fights, one patches the leak.
- **A bad landing is an adventure.** A flier that is beaten out of the sky comes down slowly and
  you choose where.
- **The road matters.** A rider who gets hit is on foot, in the middle of whatever hit them.
- **Trades matter.** Somebody built it, and somebody has to mend it.
- **The sea has something in it.** No creature lives in the water today.

One thing the plan has to fix on the way: **a griffon is better than every horse there could
be.** It does 16 m/s against a horse's 8, and nothing can touch it. Prices will help once they
are set; a creature that hunts the sky is the rest of the answer (section 7).

## 3. What other games did

| Game | What it does | What we take |
|---|---|---|
| **Star Wars Galaxies, speeders** | A Master Artisan makes one from two metals (a swoop: 1,600 units of non-ferrous for the body, 6,400 of ferrous for the frame) and hands over a deed. Better metal and experimenting raise one number, its hit points (1,000 to 2,500; the X-34 1,500 to 3,000). Using the deed puts the vehicle in your datapad. Blows damage it, and every ten minutes out costs it 15 to 50 points. A garage within 64 m mends it for 4 credits a point; at zero it is disabled and cannot be mended. Nobody can attack from the saddle, "preventing 'kiting'". It is called only outdoors and out of a fight, with a 15 s wait in the wilds, and cannot be stored in one. | A vehicle you own rather than an item you hold (section 5); condition and a yard (6); no fighting from the saddle (9); crafted by quality (11) |
| **Star Wars Galaxies, crewed ships** | Players walk about inside and jump in and out of turrets. A chassis can carry only so much mass, and every part has a mass, armour and hit points. Shields take damage first, then armour, then the chassis and the parts; a part at zero stops working. Kits mend parts; "some space stations only repair to 75%". | Parts with weight (11); troubles by part, and mending at sea that stops at three quarters (8) |
| **Ultima Online, ships** | Damage goes from slight to severe, then the ship is "scuppered": it cannot move until it is mended, and nobody can be kept from boarding it. Quick repairs at sea, lasting ones ashore, with wood and cloth. An owner sets who may come aboard: the public, the party, the guild or a named person. | Mending at sea and ashore (6, 8); the owner's list (12) |
| **Ultima Online, riders** | A special blow from someone on foot throws a rider: 15 to 25 damage, and 8 to 10 s before they may ride again. | The wait before riding again (we have 10 s already) |
| **World of Warcraft, riders** | A creature's blow **from behind** has a chance to daze (20% at even level, never over 40%), which slows you for 4 s and often throws you. | The gentler choice in call 2 |
| **Sea of Thieves** | Holes flood the ship until somebody patches them with planks and bails. Mast, wheel and capstan each take damage of their own: a fallen mast slows her, a broken wheel turns her badly. A flooded ship sinks. | Troubles, each with its own effect and place (8) |
| **ArcheAge** | A ship is raised in a dock on the water, from loads of timber, iron and cloth that anybody can carry there, inside three days. | Big ships built by several people (11) |
| **Monsters and Memories** | Horses and donkeys from a stablemaster (1g 68s and 7g 50s). A mount has levels and hit points. A saddle, made by players, is needed to ride; a donkey takes pack rigging. No riding in towns; a mount stays behind when you Gate. | A stablemaster, pack animals, saddles by trade (9, 11) |
| **EverQuest** | Horses in five speeds, from "just barely faster than unmodified Running" upward, called with a 3 s cast. | A 3 s call; a horse's speed is its own |

Not found in any source I could open, so not leaned on: whether EverQuest's riders could be
thrown; what a sunk Galaxies ship cost its owner; how many vehicles a Galaxies character could keep.

## 4. The rule everything hangs on: who can strike whom

The rule today is one question, `PerConnection::untouchable()`: anyone aboard anything can touch
nothing and be touched by nothing. Every immunity in the game asks it (combat, spells, creatures'
target lists, pay for kills, looting, doors: about fifteen places). It cannot simply be switched
off, or a boat becomes the safest place to kill from. It becomes a question about **two** things:

| Where you are | What can strike you | What takes the blow | What you can strike |
|---|---|---|---|
| On a horse | Any creature in reach, as if you stood there | You, and the first one that hurts throws you | Nothing. Get down first |
| On a cart | Any land creature in reach | The cart | Nothing. Get down first |
| In a boat | Sea creatures **at least as fast as the boat** | The boat, and by turns whoever aboard has struck it | Those same creatures, except from the helm |
| On a flier or an airship | Sky creatures at least as fast as it | The vehicle, and by turns whoever aboard has struck it | Those same creatures, except from the helm |
| Anything else | Nothing, as today | | Nothing, as today |

**Why "at least as fast".** Galaxies banned fighting from vehicles because of kiting: shoot, drive
off, shoot again. If the creature is as fast as your vehicle, it can always answer, so the fight is
fair whatever the helm does. A slow creature neither hunts the vehicle nor can be shot from it.
One question answers both directions (`matched(creature, kind)`), so there is no way to be on the
good side of it only.

**Why "by turns".** If only the boat took the blows, six people on the benches would be fighting
behind a shield that costs nothing to mend. So whoever strikes a creature can be struck by it when
they are in its reach: a passenger who only rides is never the one it bites.

**What stays as it is:** nobody goes aboard to get out of a fight; nothing is earned from a place
that cannot be struck; a mob that cannot reach you evades (rule C5). Players strike neither a
vehicle nor anybody aboard one until the game's PvP rules are written (their own To-Do entry).

## 5. A vehicle you own, not an item you hold

Today the deed in your bag **is** the vehicle: put it away and call it again and it is new. Damage
cannot work like that, since every wound would be mended by two clicks. So, as in Galaxies:

- **Using a deed once makes the vehicle yours.** The deed is spent and the vehicle goes into your
  **stable**: a page of the Character window with its name, its condition and its colours.
- **It is called from there**, with a 3 s call that a blow or a step breaks; one out at a time, as
  now. Five in a stable to begin with (a knob).
- **It keeps its damage** through putting away, logging out, a crash and your death, and it is not
  on your corpse, because it is not an item.
- **It has a name you give it**, and the name of whoever made it (section 11).
- **A deed can be sold and handed on; a vehicle out of its deed cannot.** (While deeds are free they
  are NO DROP: slice 0.)

In the server: a `vehicles` table (owner, kind, name, condition, state, colours, maker), a new
migration after `0020` (forward only, so it needs the user's yes first). The deed leaves the bags
and the row appears in one transaction, with its ledger row (rules I1 and I2). The rule "a vehicle
ends when its deed leaves its owner's holdings" goes, and with it the owner who falls because they
sold it in the air.

## 6. Condition, wrecks and mending

**Condition** is one number, shown as a bar to everyone aboard. To start with (all knobs):

| Kind | Condition | Kind | Condition |
|---|---|---|---|
| Ornithopter | 200 | Rowboat | 400 |
| Griffon | 250 | Cart | 500 |
| Gyrocopter | 350 | Airship | 2,000 |
| | | Big ship | 4,000 |

Our creatures hit for about twice their level every 2.5 s, so one level 6 creature sinks a rowboat
in a little under a minute and a half: time to fight it, or to row for the shore.

- **What hurts a vehicle:** the blows of what hunts it. **Not** steering: no damage from rocks,
  banks or hard landings, because anyone may take your helm and a stranger must not be able to
  break your ship with it.
- **Under half**, its speed and its turning fall, down to 60% just before the end.
- **At nothing it is a wreck**, and nobody dies of it:
  - a **boat** founders: 20 s in which it answers no helm, then everyone aboard is in the water;
  - a **flier or an airship** goes down at 6 m/s, still steered at half speed, until it meets
    ground or water. You pick where. Everyone steps off unhurt by the rules that exist;
  - a **cart** stops where it is and lies there for five minutes with its load.
- **A wreck is never lost for good.** It is in your stable, marked wrecked, and cannot be called
  until it is mended. (In Galaxies it was gone. Call 5.)
- **Mending ashore**, by whoever sold it, to full, out of a fight. It costs nothing while prices
  are unset; the shape for later is Galaxies' price per point.
- **Wear** (losing a little for every ten minutes out) waits for prices too.

**Leaving is no way to save it** (rule S3). A vehicle struck in the last ten seconds cannot be put
away, and if its owner quits it stays in the world until ten seconds pass without a blow (two
minutes at most). Whatever is left is what the stable has.

## 7. Creatures of the sea and the sky

Every creature walks today: the sea and the sky are empty. A creature gets a medium, as a vehicle
has one.

- **Sea:** lives in water at least 2.5 m deep, in a home region, between the bed and the surface;
  hunts swimmers and the boats it matches; never leaves the water. In the shallows, or with a pier
  between, it is held and evades by the rule every mob has.
- **Sky:** flies over its home region and hunts the vehicles it matches. It leaves people on the
  ground alone to begin with.

**The first two can use models that exist** (the snake, made large, swimming; the great bat). The
art order stays as it is; their own bodies go to the end of the list.

**Kept clear:** nothing hunts within 250 m of Coldrun's quay and beach, where new players swim. The
first sky hunter flies by night over the deep wood and is as fast as the airship only; one fast
enough for a griffon belongs over the mountains, for higher levels.

## 8. Fighting from a deck, and a crew's work

**Fighting:** anyone on a deck or a bench, but not whoever steers, may swing, shoot, cast and heal
as on the ground, at what the table in section 4 allows. A cast is broken by a step on the deck, not
by the ship moving under you. The ship's own cabin and mast block a line of sight, which nothing
asks today.

**Troubles:** when condition passes three quarters, a half and a quarter, something breaks at a
place on the deck:

| Trouble | What it does until it is mended |
|---|---|
| A leak (boats) or a tear in the bag (airship) | Condition runs out slowly; an airship cannot climb |
| A jammed wheel | She turns at half her rate |
| A torn sail or a stuck screw | She loses a third of her speed |
| A fire | Hurts whoever stands in it, and her slowly |

Somebody walks to it and works for 4 s; a blow or a step breaks it off. It mends the trouble and
gives back 5% of her condition, never past three quarters: the rest needs a yard. Each of the three
comes once between visits to a yard, so a crew cannot mend for ever. In a rowboat it is done from
the bench. No materials at first; planks, pitch and canvas come with the trades.

The places are data in the kind's table, checked at load like its gangways: each one a body can
walk to.

## 9. Horses and carts

**A horse** carries one, at 8 m/s (1.6 times a run, the number the Brown Steed Whistle has had
since May).

- **It goes where you could walk**, and less: up a step, over a bridge, through a ford up to 1.2 m,
  up slopes to 45 degrees. It will not go off a drop of more than a metre, into deep water, or under
  a door frame too low for a rider. It cannot jump to begin with.
- **Creatures see you as if you stood there.** The first blow that does damage throws you: you land
  on your feet where the horse was, the horse bolts home, and it cannot be called until ten seconds
  have passed without a blow and nothing hunts you. This is the rule the user locked on 2026-05-24
  ("Any incoming damage", session note of that day), and the whistle's own text says it. (Call 2.)
- **Nothing is fought from the saddle.** From it you may open doors and gates, talk, and trade.
- A pet stands down while you ride, as aboard anything. Gate, Succor and Evacuate leave the horse
  behind, and it is back in the stable.

**A cart** carries a driver, three on the bed, and a **hold**: slots for goods, opened by its owner,
kept in the vehicle's row and saved with the owner's other stores. It does about a run and a bit,
the cart takes the blows, and people get down to fight. It earns its keep once
ore is mined again.

**In the code:** a third medium, `ground`, whose step for a one-circle hull is the body's own step
(`Terrain::foot_step`) at the horse's width and the rider's height, plus the drop, ford and slope
limits. So a horse can reach nothing a walker cannot, and the proofs that nobody leaves the zone
hold for it. The client's copy is held by fixtures, as the other two steps are.

**Later, by trade:** a warhorse that does not shy at the first blow (Animal Husbandry 120 in
`docs/concepts/tradeskills/service.md`), saddles, and taming.

## 10. The big ship and the sea cave

**The first big ship can be The Abstention's twin.** The merchant ship at the middle pier is
finished, liked and already solid: 32 m long and 8.8 m wide, her main deck 2.7 m over the water, a
raised bow and a high stern, masts to 27 m. What our decks cannot do yet, measured against her:

| She needs | Today's limit |
|---|---|
| 231 pieces that stop a body (fewer with simpler stairs) | 64 |
| A stern deck 2.4 m over the main deck | 2 m, so that no fall aboard hurts. A fall from hers would cost one hit point |
| A slow helm, about 0.2 rad/s | 0.5 rad/s at least |
| More than twelve aboard | 12. Fifty aboard were measured at 0.29 ms of a 50 ms tick |

- **Berths.** Her deck is far over the water, and nobody leaves a boat onto a pier today. A berth is
  a marked place at a quay: a ship lying slow within 2 m of it is moored, her gangway is down, and
  people walk on and off onto a spot that a test has walked to from the town. From the water you
  climb aboard as now.
- **The mark.** A piece of rock or an arch can be marked "boats pass". Every hull then goes under
  it whatever its height (the user, 2026-12-16); people still meet it as rock. The mark is in the
  server's obstacle file, never the client's word. A load check asks that a swimmer has room under
  every marked piece, so the mark opens no water a body could not already swim to. A tall ship
  lowers her masts under one, in the drawing, so nothing sticks through the roof.
- **The cave:** a channel about 14 m wide and 4 m deep into one of the bay's rocky headlands,
  opening on a pool with a landing, a camp and something worth the trip. Roofed with the rocks we
  already place by moving nodes. It is new ground, so it needs a zip and a redeploy together.

**Worth asking (call 8):** should The Abstention herself sail? EverQuest's boats left on a timetable
and anyone could ride. One ship going round the bay to the cave and back is a vehicle with nobody
at the helm, which pirates will need as well.

## 11. Made by players, the way of Galaxies' speeders

"Similar to speeders in SWG" settles the shape: **crafted vehicles, not block-by-block building.**
The Space Engineers idea in section 3.10 of the first design is set aside. (Call 1.)

- **A frame and its parts.** The frame says what it is: its shape, its seats, how much weight it
  can carry. Parts go in its slots, each with a weight and one or two numbers:

| Slot | Decides | Made by |
|---|---|---|
| Hull, plating or barding | Condition | Woodworking, Blacksmithing |
| Sail, rotor, screw or wheels | Speed | Tailoring, Tinkering, Woodworking |
| Rudder, vanes or harness | Turning | Woodworking, Leatherworking |
| Fittings | Hold, lanterns, a figurehead | Any of them |
| Paint | Colours | Whoever ends up making dyes (Tideweaving names one) |

- **Quality** comes from the materials and the maker's skill, in the two steps the crafting
  direction already has. Better metal, a tougher hull: Galaxies did exactly that and only that for
  its speeders.
- **The server holds every number inside the kind's tested range.** Speed is not free: the step
  that keeps a hull out of walls was proved up to a speed, so a masterwork reaches the top of the
  range and nothing goes past it.
- **Big ships are raised at the shipyard** from loads that anyone can carry there, over days, and
  the hull grows as they arrive. Coldrun's yard has a ship on the stocks already.
- **Who makes what:** Gnomes and Kobolds the machines (Clockwork Engineering), Woodworking the boats
  and carts, Rope Making the rigging. Horses and griffons are raised, not built: Animal Husbandry
  already lists faster horses, coats and the warhorse, and it goes with taming.
- **The Sailing trade** (`docs/concepts/tradeskills/service.md`) has its tasks written down and no
  game under them yet: which boats you may take out, and mending at sea at skill 150. Its numbers
  settle who is any good at section 8.

**This needs tradeskills that work online**, which are planned next week (planner row b3). That plan
should leave room for one thing: the result of a craft can be a vehicle in a stable, not only an
item in a bag.

## 12. The owner's word

- **Who may come aboard:** everyone, my group, or only me. Everyone, until the user says otherwise.
  The same list decides who may take the helm. ("Friends" needs a friends list, which does not
  exist.)
- **Put ashore:** the owner names someone aboard and they are set down exactly as when the vehicle
  is put away: on the ground under her when she is low, else the last good ground she passed, and
  off a boat into the water. Unhurt, and creatures do not notice them until they move or act, 20 s
  at most, so it is no way to feed somebody to a camp. They cannot come back aboard for ten minutes.

## 13. The order

Each slice is something to go and do, not a layer of plumbing. Each is built on side branches, with
its sheet, and ships on its own yes. Nothing here lands before the door on January 15 except slice 0.

| Slice | In play | What is under it | Size, against what we have built |
|---|---|---|---|
| **0. Free, and four gaps** | The five deeds cost nothing | Prices on both sides, one each, NO DROP; `/pet attack`, `/con` and the two relog gaps closed | A small build. Rides the January 5 zip |
| **2. A boat can be lost** | Row out, meet something, fight it from the bench, lose the boat, swim ashore, get it mended | The stable (a migration), condition, wrecks, the strike rule, the first sea creature, the owner's word | The largest: 1b and 1c together |
| **3. On horseback** | Ride out of Coldrun, get too close to a camp, be thrown | The ground step; then the cart and its hold | Like 1b |
| **4. All hands** | Keep an airship in the air at night | Troubles, mending aboard, the first sky creature, fighting on a deck | Like 1c |
| **5. The big ship and the cave** | Sail a real ship into the rock | Berths, taller decks, a slow helm, the mark, new ground | Like 1b, and zone work |
| **6. Made by hand** | Build your own and put your name on it | Frames and parts, on online tradeskills | After them |
| **7. Ship against ship** | Ballistae, grapples, pirates | Weapon seats, creatures that walk a deck; players only once the PvP rules exist | Large |

(The numbers carry on from slices 1a to 1c of the first design: 1b was boats, 1c the walked deck.
Each of those took one or two days to build and review, and another to merge and ship.)

**Slice 2 goes first** because it is the one the user called important, and because the stable has
to come before anything that is hurt, painted, crafted or loaded. It is built in two halves (the
stable with condition, wrecks and mending; then the sea creature and the fight) and shipped as one.
**Slice 3 does not need it** and can go first if horses are wanted sooner (call 7).

## 14. Exploits, and the answer to each

| # | Attempt | Answer |
|---|---|---|
| 1 | Kill from a deck, a bench or a saddle what cannot answer | One question for both directions, and whoever strikes can be struck (section 4). A test over every creature and every kind: if you may strike it, it may strike you and what carries you |
| 2 | Shoot, sail off, shoot again | Only creatures as fast as the kind's top speed can be fought from it |
| 3 | A horse or a cart as a safe road through every camp | Nothing that walks today does more than 4.5 m/s, so a rider who does not stop passes most camps, as a runner with Spirit of Wolf (7 m/s) does now. What stands in the way strikes, the first blow throws the rider, and neither can be called in a fight |
| 4 | Ride through five camps and drag them onto somebody | A creature drops whoever runs past its leash (35 m), and a horse gets there quickly. To be watched in play |
| 5 | Mend by putting away, relogging, dying or handing it over | Its condition is in its own row and comes back as it was |
| 6 | Quit, or put it away, to save it from the last blow | Refused for ten seconds after a blow; an owner who quits leaves it in the world until the fight is over |
| 7 | Take a stranger's helm and wreck their ship | Nothing steering does hurts it |
| 8 | Put someone ashore into a camp, or use it as free travel | Set down unhurt and unnoticed, only on ground already behind the ship that feet reach |
| 9 | Climb aboard to get out of a fight | Refused, unless everything hunting you can hunt the boat too; then it hunts the boat, and still you |
| 10 | Wait on a pier or in the shallows and shoot the sea creature | It evades after a second and goes home after eight, as on land (C5) |
| 11 | A crew that mends faster than anything can hurt it | Three troubles between visits to a yard, 5% each, never past three quarters |
| 12 | Double a vehicle, its load or its parts | One row a vehicle; deed to row, parts to vehicle and scrap to parts each in one transaction with ledger rows; the hold saved with its owner's stores (S1) |
| 13 | Free deeds as litter or as coin | NO DROP, one of each to a character, and worth nothing to a merchant |
| 14 | A crafted part that makes a hull faster than walls were tested for | The server holds every number inside the kind's range |
| 15 | "Boats pass" as a way into rock or into closed water | Only hulls read it; a swimmer must have room under it or the file does not load |
| 16 | A name nobody should read on a ship everyone sees | The rule for character names, and its length |

## 15. How it is tested

- **The strike rule** as a property: every creature against every kind, both ways.
- **The vehicle soak** learns blows, wrecks, crash landings, an owner who quits in a fight, people
  put ashore, and horses; every tick, everyone is somewhere the rules allow. **The cheat's soak**
  (`keep_away`) gets a boat, a pier and a sea creature.
- **A horse goes nowhere a walker cannot:** every step of every ride in the soak is one the body's
  own rule takes.
- **Real clients:** a boat lost with two aboard; a relog with a half-broken boat; a rider thrown in a
  camp; a helm stolen; a guest put ashore.
- **The client's copies** of the ground step and the taller decks replay the server's answers.
- Faults planted one at a time, a review by other eyes before each ship, and the fuzz hour.

## 16. The calls

My recommendation comes first in each. The ones marked with a star change the most if answered
late; the rest I take as recommended unless told otherwise.

1. ★ **Crafted like Galaxies' speeders** (frames, parts and quality), and the block-by-block builder
   set aside. Or keep the blocks as a goal.
2. ★ **What throws a rider:** the first blow that does damage (your rule of May). Or a chance, one
   in five and only from behind, as in WoW.
3. ★ **A vehicle lives in your stable, not in your bag.** It keeps its damage and its name and is
   not lost with your corpse. Or it stays an item, and then it cannot stay hurt.
4. ★ **Something hunts the sky,** at night and over the mountains first, so flying is not always the
   safe way. Or the sky stays empty, and price is all that separates a griffon from a horse.
5. **A wreck is mended, never lost for good.** Or it is gone, as in Galaxies, and you buy another.
6. **A wrecked cart or ship keeps its load for its owner.** Or it spills for whoever finds it, which
   makes the road worth robbing.
7. **Slice 2 first,** the boat that can be lost. Or horses first.
8. **The first big ship is The Abstention's twin.** And should she herself sail the bay on a
   timetable that anyone can ride?
9. **Someone put ashore stays off for ten minutes.**

## 17. Sources

Read on 2026-12-30.

- Star Wars Galaxies: [the original manual, Player Vehicles](https://www.swgemu.com/archive/scrapbookv51/data/20070128130746/manual_detail_090.html);
  the SWGEmu server's source: [damage and repair](https://raw.githubusercontent.com/swgemu/Core3/unstable/MMOCoreORB/src/server/zone/objects/creature/VehicleObjectImplementation.cpp),
  [calling and storing](https://raw.githubusercontent.com/swgemu/Core3/unstable/MMOCoreORB/src/server/zone/objects/intangible/VehicleControlDeviceImplementation.cpp),
  [wear](https://raw.githubusercontent.com/swgemu/Core3/unstable/MMOCoreORB/src/server/zone/objects/creature/events/VehicleDecayTask.h),
  [the swoop's schematic](https://raw.githubusercontent.com/swgemu/Core3/unstable/MMOCoreORB/bin/scripts/object/draft_schematic/vehicle/civilian/speeder_bike_swoop.lua)
  and [its deed](https://raw.githubusercontent.com/swgemu/Core3/unstable/MMOCoreORB/bin/scripts/object/tangible/deed/vehicle_deed/speederbike_swoop_deed.lua)
- Galaxies' crewed ships: [the 2005 developer guide](https://www.swgemu.com/archive/scrapbookv51/data/20070130172839),
  [ship components (SWG Restoration, a fan server)](https://swgr.org/wiki/shipcomponents/),
  [Jump to Lightspeed (Wikipedia)](https://en.wikipedia.org/wiki/Star_Wars_Galaxies:_Jump_to_Lightspeed)
- Ultima Online: [ships](https://uo.com/wiki/ultima-online-wiki/gameplay/ships-guide/),
  [the Dismount blow (ServUO source)](https://raw.githubusercontent.com/ServUO/ServUO/master/Scripts/Abilities/Dismount.cs)
- World of Warcraft: [Daze](https://warcraft.wiki.gg/wiki/Daze)
- Sea of Thieves: [ship components](https://seaofthieves.wiki.gg/wiki/Ship_Components)
- ArcheAge: [building and repairing ships (Ten Ton Hammer)](https://www.tentonhammer.com/guides/archeage-ship-building-and-repair-guide),
  [building the ship (Magic Game World)](https://www.magicgameworld.com/archeage-unchained-building-the-ship/)
- Monsters and Memories: [Mounts (community wiki)](https://monstersandmemories.miraheze.org/wiki/Mounts)
- EverQuest: [mounts (Allakhazam)](https://everquest.allakhazam.com/wiki/eq:Items_Mounts),
  [a bridle](https://everquest.allakhazam.com/db/item.html?item=11756)
