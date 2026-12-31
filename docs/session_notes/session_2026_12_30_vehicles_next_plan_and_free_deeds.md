# Session 2026-12-30: the next vehicle slices planned, the deeds made free, four small holes closed

The user's answers to the vehicle status report, and what came of each. **The plan and the build are
merged into both deploy branches and pushed 2026-12-31, just after midnight** (user: "yes to all four, go ahead and merge and
push"; server `fba7d9e`, client `ef12eec`). **Nothing is exported or deployed:** the January 5 zip and
redeploy carry it, by way of the hosting branch.

| Asked | The user's answer | What came of it |
|---|---|---|
| The airship's model | "Stick witht he current plan" | Nothing changes: the pit, the Gnome's skin, the mountain with the keep and town, then the airship |
| The price of the airship | "We havent figured out the cost of anything yet. right now it should be free so people can test it." | All five deeds are free (section 2) |
| Who may board | "Eventually it might be nice for people to kick off other people they dont want." | In the plan (its section 12) |
| Merchants, quests and the bank from a seat | "interesting. a midevil drive through." | It stays, on purpose |
| Carts and horses | "Riders can be attacked and dismounted." | In the plan (section 9) |
| Large ships, sea caves | "Yes" | In the plan (section 10) |
| Fighting aboard, damage | "This is important. I think damage can make for some great gameplay opportunities" | In the plan, and first in its order |
| Vehicles players build | "Love this. similar to speeders in SWG." | In the plan (section 11); block building set aside |

"Go ahead and begin planning the way you want to" was read as the go for the plan, and for the small
server fix the report had offered to build on a side branch and show first.

## 1. The plan

[docs/design/vehicles_damage_horses_ships_crafting.md](../design/vehicles_damage_horses_ships_crafting.md),
which takes over section 3.10 and the later slices of `docs/design/vehicles.md` (whose status lines
were brought up to date: it still said "local and unshipped"). Researched in Star Wars Galaxies (its
manual and the SWGEmu server's source), Ultima Online, World of Warcraft, Sea of Thieves, ArcheAge,
Monsters and Memories and EverQuest; sources in its section 17. In a few lines:

- **One rule for who can strike whom** in place of "anyone aboard is untouchable": a creature hunts
  only the vehicles it is as fast as, only those creatures can be fought from one, and whoever strikes
  can be struck. It keeps a boat from being the safest place to kill from.
- **A vehicle you own, not an item you hold** (Galaxies' datapad): it keeps its damage, its name and
  its maker, and is not lost with a corpse. Needs a migration.
- **Wrecks are mended, not lost.** A boat founders, a flier comes down slowly where you steer it.
- **A rider is thrown by the first blow that hurts**, the rule the user locked for mounts on
  2026-05-24.
- **Something in the sea and the sky**, which are empty today.
- **The first big ship is The Abstention's twin**; what the deck code lacks for her was measured.
- **Crafted vehicles**: a frame, parts and quality, after online tradeskills.

Nine calls were the user's (its section 16). The four that change the most were answered the same
evening, each as recommended ("yes to all four"): crafted from a frame and parts, not built block by
block; the first blow that hurts throws a rider, and not a chance of it; a stable in place of the deed
in the bag; something that hunts the sky. The five smaller ones stand as recommended.

## 2. Free deeds

`vendor_price = 0` on both sides for the Griffon Feather, the Clockwork Ornithopter Key, the
Gyrocopter Key, the Rowboat Oar and the Airship Bell. `items::Item::is_free_deed` (a deed with no
price) is the one thing without a price a merchant may hand over (`tick/vendors.rs`). Two rules come
with it, both mine and the user's to overrule:

- **One of each to a character** ("You already have one of those."), however many are asked for.
- **NO DROP while free.** Coin is the only thing that bounds how much a modified client can throw on
  the ground (four drops a tick, bags lie two minutes), so a free thing must not be droppable. A test
  holds the pair both ways: whoever gives a deed its price back takes the flag off in the same edit.

The merchant's window says "Free". The testers' guide and checklist and the three vehicle sheets say
so too, with no line added or removed (the door sheet names rows by line). None of the 62 must-play
rows changes: their deeds come by `/give`.

**Both sides change, so both repos were merged together, for the January 5 zip and redeploy.** The
server may go first (an older zip shows the old price and is charged nothing); the client may not (it
would say Free where the old server charges). Until then a GM's `/give` is the way to a deed.

## 3. The four holes

All found by the readers of the vehicles merge on December 24 and live on the R720 until this ships.
Server only.

- **`/pet attack` named players from anywhere.** Asked by id, it answered "Unable to attack <name>."
  for a player (or for a player's pet) across the zone: an id-to-name map that also said who is
  online, the kind closed for spells in October. It also set the pet off after any mob by id. It
  goes only at what its owner can see now, and everything else gets one line. (`tick/pet_commands.rs`.)
- **`/con` answered for any creature in the zone.** Only for one the player can see, or their own pet.
  (`tick/quest_steps.rs`.)
- **A relog was a way out of a fight and into a seat.** The clocks of a fight (struck, hurt, swung,
  cast) are kept by the cooldown ledger, so the ten seconds end when they would have. The six seconds
  in which sitting rests no faster come with them. (`tick/cooldown_ledger.rs`.)
- **A relog brought a whole warder back at once.** Reading it showed the hole was wider than noted:
  nothing but a spell heals a pet, so a relog was also a free full heal for one that was only hurt. A
  warder comes back as hurt as it was left, whole after five minutes away (my number), and a dead one
  when it would have come, at three tenths.

Rules A4, I4, I5 and S6 in `docs/reference/invariants.md` are amended with the tests' names.

## 4. Tests

- Unit: `a_deed_is_no_drop_exactly_while_it_is_free`, `leaving_is_no_way_out_of_a_fight`,
  `a_relog_heals_no_warder`.
- With real clients: `a_deed_costs_nothing_and_a_character_holds_one`,
  `a_pet_and_a_consider_reach_no_further_than_their_owner_sees`,
  `a_relog_is_no_way_out_of_a_fight_and_into_a_seat`, `a_relog_brings_no_whole_warder_back`.
- `probe_no_drop.gd` gained the deeds and the merchant's list.
- Twelve faults planted one at a time (each rule switched off, ten in the server and two in the
  client), each caught by its own test; then forty-five more for the fixes of section 5, all caught
  (the tests' names are in the rules A4, S6 and X3).
- On the deploy checkouts, before the push: rustfmt and clippy clean, with and without the fuzzing feature; the whole server suite (1,008 unit tests and 21 soaks, 275 with real clients, the small suites; none failed); all 36 client checks and all 65 probes; and the release server booted on a copy of the dev database (`build="fba7d9e" min_client=0.12.0 dev_cmds=false`, the terrain, obstacle and route hashes as on the R720, `ledger check mismatches=0`). No wire change, no migration, the wire layer
  unchanged.

## 5. The review before the push

Read-only readers went over the build before it was merged, and over each round of fixes after it:
nine on the build (33 findings, 30 of them right), four on the fixes (14, all right, some of them the
same one twice, and one a hole that a fix of mine had opened), three on the next round (seven small points, all right, none a hole) and four on the last (nothing wrong in the code; two pages and a rule that said a little too much, and a test of the heap by a real login, which was missing). Everything the build or a fix
of it had made wrong is mended, each fault of the code with a test that fails without the fix.

**Closed, and live on the R720 until the January 5 redeploy:**

- **A heap of bodies or bags could keep everybody from arriving in town.** Whoever came in sight of
  one was sent all of it at once, and past 64 KB the connection ends: some fourteen hundred bodies
  in the square, an evening's work for one client, since a body lies for a week and a death can cost
  nothing. The free feather made it easy (thrown away in the air it is a death every three seconds).
  Now an account's characters leave **ten bodies besides the newest** (my number), and one more
  takes away the one worth the least: a deleted character's first, then by the price of what is on
  it, its coin and the experience it would still give back. The newest never goes, since a Cleric
  may be standing over it; a character's dearest, if anything on it is worth something, goes only
  when nothing else is left; and the owner is told whose body went and what was on it. And bodies
  and bags fill at most half of a player's channel: one's own bodies first, then other people's,
  then the bags, the nearest first. A test has a real client log in, die and walk among two thousand
  of them. (`world/corpses.rs`, `tick/fanout.rs`, rule X3.)
- **A relog was a fresh swing.** A login, a swing and a quit in one message, over and over, struck as
  fast as the logins went. The cooldown ledger keeps each hand's last swing (rule S6). A login was a
  meditation roll of its own as well.
- **A swing at an id told who and what it was, from anywhere:** a pet's name and its owner's, whether
  a player was online with `/pvp` on, and with an empty quiver which creatures were alive. Reach is
  asked before anything is said now, and whatever is out of reach is a miss that only the swinger
  hears of (rule A4); one that falls less than two metres short of a creature, or of somebody the two
  `/pvp` flags let them fight, is seen by everybody as before. The first version told everybody of
  every one, so anyone could have written "misses you." on any player's screen; the second look caught
  it.

**Closed in the client:** Hadrik's **Hunter's Shortbow, the only bow in the game, could never be
bought**. The list looked an item up by its name with the apostrophe in it, found nothing, and drew
no row. And the Sell list offered things a merchant pays nothing for (rows 19 and 19b on the testers'
sheet).

**Faults of this build's own, mended before anything was merged:** a warder that left under Valor came
back hurt; a dead one came back beside a body whose link had dropped; three tests that could not fail,
or could fail on a slow machine.

**Older, found and not touched:** the To-Do has them under Security, "Older holes the review of the
free deeds found". Two of them can shut everybody out of the server and belong in the build before the
January 5 cutover.

## 6. Left

- **The user's:** the go for the older holes (section 5, the To-Do entry "Older holes the review of the
  free deeds found"); the five smaller calls of the plan, whenever they like.
- **Monday January 4** (planner row b20): the hosting branch takes the deploy branches in again. Tried
  in memory on both repos: no conflict.
- **Not built, noted before:** three nooks on Coldrun's quay that a body set down there must jump out
  of; a character in the lobby regenerating at the standing rate.
