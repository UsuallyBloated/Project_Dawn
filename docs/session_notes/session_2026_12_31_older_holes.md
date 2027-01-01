# Session 2026-12-31: the older holes closed

The holes that the review of the free deeds had found and left (the To-Do's "Older holes the review
of the free deeds found"), closed before strangers can reach the server on January 5; and more of the
same kind, found while closing them. The user, asked whether to build the fixes on a side branch,
beginning with the two that can shut everybody out: "merge and push once the checks pass."

**Merged into both deploy branches and pushed 2026-12-31** (server `0feb839`, client `6b55be3`).
**Nothing is exported or deployed:** the January 5 zip and redeploy carry it, by way of the hosting
branch. No wire change, no migration, the minimum client as it was. **Everything below is live on the
R720 until that redeploy** (server `17cc839`). It is reached over the tailnet alone, so only by people
the user knows; it has to be closed before the port is opened to anybody else.

## 1. What one modified client could do

Each tried with real clients on the code as it stood (`fba7d9e`) before it was mended, but where it
says otherwise.

| What | Now |
|---|---|
| **End the world for everybody with one datagram.** Three kinds of malformed input reach past the end of a buffer inside the network libraries (renetcode and renet 2.0.0, and their source as it stands today), and a panic there is a panic of the world loop. Two of the three need no account, only the address of somebody who is playing to write on the envelope | The server reads its own socket and looks at every datagram and packet before a library does (rule N1) |
| **Hold all 64 places with one character**, until it cared to leave (and, behind the first mend, with two accounts and an honest login in front) | A character has one place, an account three (N2) |
| **Keep its place after a refused login**, and give orders to its own body left behind | Put out a second after it is told why, and nothing it says counts (N2) |
| **Cut everybody off**, six ways: cast after cast begun and broken off, long lines shouted, the loot mode set over and over, a trade offer changed, two things worn by turns, a bag clicked that nothing is taken from. The library disconnects whoever has 64 KB on the way to them | A client's messages are carried out at so many a tick, what costs others has a budget of its own, and what others do never takes more than half of a player's channel (N3, N4) |
| **Close a trade on something just taken back**: an accept on its way crossed the change, or landed in a second trade opened in the place of the first | An accept counts once the trade, and what the other side offers, has stood for a second (I3) |
| **Take a group's kill**: a killer who left the group had the body to themself, whoever left it first had all the coin, and a leader could put out whoever was next in turn, or somebody listed before them (read in the code) | A kill is the group's as it stood when it was made: items, turns and coin (I8) |
| **Take a kill from whoever did the work**: one big spell at a creature with a few hit points left counted for all it rolled; and it was credited to the one who had done the most, so whoever that was had only to leave their group just before the last blow (read in the code) | A blow counts for what it took off, and a kill goes to the group or the lone player that did the most, a group for all its members did between them: EverQuest's rule (I8) |
| **Undo what somebody else had done to a creature**: charm it and quit, or Gate away. It walked home, where nobody can strike it on the way, and was whole when it got there (read in the code) | It goes on with whoever it had been fighting (C3). Led far enough from them first it still walks home: section 8 |
| **Kill any creature at no risk**: charm it, tell it to sit, and have a friend with /pvp on strike the pet down to its last hit point. It strikes nobody for it, and when the charm ends one blow is the whole kill (read in the code) | What players take off a charmed creature it has back when the charm ends (C3) |
| **Make the weakest creature of a camp as tough as anybody liked**: a buff cast on it while it was charmed stayed on it, fifty hit points more with every charm (read in the code) | It ends with the charm (C3) |
| **Strike and not be struck back**: /pvp on for the tick the blow lands in, off in the next. A chat macro would do. Or a login, a blow and a quit in one message; or a pet's bite, and into a seat where nothing can touch anybody; or a Gate that ends in the tick of the blow, or a resurrection accepted in it (these two read in the code) | /pvp goes off ten seconds after it is asked to and after the last blow, by hand, spell, song, pet or DoT; whoever quits in those ten seconds stays out for half a minute; no seat is given in them and no resurrection goes through (it is offered again); and a port takes nobody who has struck a player since it began to be cast, or whose pet has (A21, A12) |
| **Have a pet go on at somebody after either side turned /pvp off**, until they died, and again when they logged in | The pet asks every tick (C3) |
| **Slow anybody's pet with a song**, or a creature it could not see, and learn from the song's going on or stopping which ids are alive | The song's target is held to what a spell's is (A4) |
| **Learn from a refused resurrection or pickup** what lies where, by id, from anywhere | One answer for "not there" and "too far" (A4) |
| **Write lines into the server's journal** that read as the server's own, with a line break in a name or a message (read in the code, then tried) | One event, one line (N5) |
| **Go on as a GM with a login recorded before the right was taken away** (read in the code) | The database is asked again when a login comes in (D1) |
| **Use up the login port**: every file handle the process has (the database needs one for each save), the threads the world runs on (by logging in again and again with its own right password), the database's one writer, the disk, the memory (a message of 64 MiB was read whole) (read in the code) | So many of each (N6) |
| **Write the journal full**, a gigabyte a day, so that what a cheat is looked for in is thrown away (read in the code) | So many lines a minute for each account (N5) |

And faults that hurt honest players and nobody had to bring about:

- **A swing at a creature from between 2.7 and 3 m always missed.** The client lets one start at 3 m.
  It reaches there now, but past the old 2.7 m only at what the swinger can see, since a floor or a
  wall can stand between.
- **A Round Robin turn stayed with somebody whose link had dropped or who had left the group**, and
  what lay there was nobody's until it was gone, the coin with it. The turn passes on.
- **A creature whose best fighter had quit died for nobody**: those who finished it had no experience
  and a body that was not theirs. Whoever leaves the world leaves their claim to what is still alive.
- **A resurrection accepted while still lying dead was used up.** The offer comes up over the death
  view; whoever pressed Accept before the five seconds were over woke at the bind point all the same,
  with the body where it was and not to be raised again. It is offered again now. And **an offer went
  from the screen as soon as the body was out of sight**, which it is for whoever wakes at a bind point
  far from it: nothing was left to accept, and the Cleric had to cast once more (five minutes and 300
  mana). It stays until it is answered.
- **Two players who had invited one another could join nobody** until they logged out; and an
  invitation outlived its sender's place in the group.
- **The reason a login was refused never reached the player**: the disconnect that followed threw it
  away. It is sent and given a second to arrive.
- **The effects on a creature were told whole, once a second for each of them.** Ten pets with
  everything on them sent everybody in the square fifteen kilobytes a second for ten minutes. They
  are told when they change; the clients count down by themselves.

## 2. What players will notice

Little. An Accept pressed in the second after the other side changed something is refused ("What they
offer has just changed. Look at it again before you accept."), as is one in the first second of a
trade, or in the second after one's own coin field asked for more than one has. `/pvp off` answers
"PvP override: off in 10 seconds". Whoever quits in the middle of a fight with another player leaves at
once, as ever, and is told at the door how long they have to wait. Gate, Succor and Evacuate are still
a way out of such a fight, for whoever strikes nobody while they are being cast ("You or your pet struck
another player while you were casting it."). Two who join for a creature are credited with what they
did together. Somebody who talks without end reads "You are talking too fast. Some of what you said
was not heard." A tell to somebody whose link stands still comes back: "Dip did not hear that. Try
again in a moment." A loot window whose bag is gone or too far says so. A password is at most 128
characters long, and an account asks its way into the world twenty times a minute at the most.

On the client's side: a coin field dragged in the trade window sent one offer a drawn frame, which is
more than the server now lets anybody send of their own. It sends five a second and the last one always,
an Accept takes the amount just typed along with it, and on a slow connection a late answer no longer
puts the field back. The login screen says it is waiting for an answer and sends nothing more for
twenty seconds or until it has come (a second press used up another try); it greets and remembers the
name that logged in, whatever the field reads by then. What is on a creature or a pet (a root, a snare)
shows when it comes into view. An older zip works as before: what it sends too much of waits its turn.

## 3. How it is built

- **`world/transport.rs`** takes the place of the library's own socket reader (`renet_netcode`'s
  server half; the netcode and message layers are the libraries' own as before). It lets through what
  an honest client could have sent and nothing else, reads for fifteen milliseconds of a tick at the
  most and 256 packets of any one session, hands the sessions real time and not ticks, and holds a
  character to one place and an account to three in the very datagram that asks. A library that
  panics all the same costs its sender the session. The boot line has `receive_buffer_kib=`.
- **`world/budgets.rs`**: sixteen messages of one client a tick, forty a second after 160 at once;
  classes on top (their own bags 16 a second, what is written down 4, what others are shown 20, talk
  2, each with a burst); what is written in the database goes two a tick, and what was sent behind it
  waits with it, in its order. A new message does not compile until it is placed in a class.
- **`handlers::show`** asks what room a player's channel has before it is sent anything about
  somebody else: half for what is seen, three quarters for talk. **`fanout::show_again`** tells them
  what was left out, as it stands by then, a second after they have caught up and every five seconds
  at the most.
- **`tick/session.rs`**, **`tick/pvp.rs`**, **`world/trade.rs`** (in ticks, not by the clock),
  **`tick/looting.rs::whose_turn`**, **`tick/enemy_ai.rs::may_strike`**.
- **`Entity::hurt_by`** is the one place where a creature loses hit points to somebody, and where that
  is written down; **`tick/kills.rs::credited`** says whose kill it is, for a swing, a spell, a pet, a
  DoT and a shield alike.
- **`tick/account_ledger.rs`** keeps, by account and in memory, what is left of a player's budgets and
  whether they quit out of a fight, so that a relog is neither a fresh budget nor a way out.
- **`auth/limits.rs`, `auth/account_budget.rs`, `db/passwords.rs`**, and **`src/journal.rs`**.

The numbers are mine and the user's to change; each stands with its reason beside it in the code.

## 4. The reviews

Read-only readers, each time over what the time before had changed: seven over the first version (46
findings), four over the mends made for them (48), five over those (17), three over the next (11), two
over those (10) and two over the last (7). Every finding was read in the source before anything was
changed. **Each of them found a fault in the mend of a fault**: the third a way for two accounts to hold
every place again, the fourth an accept that went through at the old amount because the new one had been
refused, the fifth a creature that went past the pet it had been fighting at the pet's owner, the sixth
a fight in town undone by the rule that keeps creatures from being set on people there. Most of what the
last three found was older than any of this (the rows above about kills, charms and ports, and the
resurrection); what they found sound is the places, the sessions, the journal, the passwords, the coin in
a trade, the seats, whose a kill is, and what a creature has lost and gained when a charm ends.

What the tests themselves found on the way: **shown everything again as soon as there was room, a
player beside a heap of bodies with one packet lost held two showings behind it and cut themselves
off** (a client holds as much as the channel does); a second has to go by first. And a test's walker,
steering by an old word of where it was, took twice as long on some runs as on others and lost its
race with a gnoll on a busy machine; it walks in step with the server's ticks now.

## 5. Tests

On the final code (server `0feb839`, client `6b55be3`): format and lints clean with and without the
fuzzing feature; 1,074 unit tests, 29 soaks, 308 tests with real clients, 11 of the login port and the small
suites, none failed. What reads the network runs on Linux too (the host's system), with a new fuzz target,
`wire` (bytes as they come off the network, through the server's reader and the libraries behind it):
25 minutes of it beside the two message targets, 4.5, 7.2 and 10.8 million inputs, no crash and no hang (on
`7ba9365`, the commit before the last, which changed nothing the fuzzers reach).

**224 rules of the server and 32 of the client were broken one at a time in a copy, and a test noticed each.**
Three were missed on the way: two tests of the password turns shared the real turns with each other and hid
one another's fault, and one of an invitation no longer reached the line it was written for.

On the client all 36 checks and all 70 probes, five of them new or nearly so (`probe_trade_coins`,
`probe_effects_on_a_body`, `probe_pvp_flag`, and the launcher's and the overlays'). The boot was rehearsed
with the release build on a copy of the dev database: `build="0feb839" min_client=0.12.0 dev_cmds=false
rate_limit=true roamers=on`, the terrain, obstacle and route hashes as they were, `receive_buffer_kib=8192` (twice that on
the host once its limit is raised, section 7), `ledger check mismatches=0`.

## 6. For the merge into the hosting branch (Monday January 4, planner row b20)

A dry run (nothing kept) stopped on seven server files: `src/auth/mod.rs`, `src/db/mod.rs`,
`src/main.rs`, `src/world/connection.rs`, `src/world/handlers.rs`, `src/world/tick/mod.rs`,
`tests/auth_smoke.rs`; on the client `scripts/login.gd`, `tools/probe_launcher.gd` and the probe's line in
`docs/reference/commands.md` have changed on both sides.

- Take the deploy branch's `world/connection.rs` and `world/handlers.rs`: hosting's two budgets are
  replaced by `world/budgets.rs` and its four classes (`UseDoor`, `Board`, `Disembark` are placed).
- `tick/mod.rs`, `tick/session.rs`: hosting's `Stop` in place of the bool, this branch's
  `WorldTransport` in place of `NetcodeServerTransport`; `transport.update(server)` takes no time.
  `account_is_banned` is `account_standing` now; `reap_connection` takes `loot_bags` and
  `account_ledger` too; `serve_bound` has a third parameter.
- `auth/mod.rs`: `mod account_budget; mod limits;`; the account budget into its limiter and the `take`
  calls (`Session` **before** the attempt is given back, `Character`, `WorldToken`); its
  `RefusalLogBudget` goes (`limits::LineBudget`); the accept loop takes a place from `limits::Open`
  beside its own cap for each address and holds it in the task; `pace.wait(...)` before a frame is
  looked at; a right password gives back its own attempt and no other; its own 64 KiB limit stays.
- `db/mod.rs`: `create_account_with_invite` hashes through `passwords::hash` and asks `validate_email`;
  `begin_session` and `revoke_session` use hosting's `session_key(...)`; `touch_session` keeps
  `session_key(token)` and writes nothing. Hosting's ban after the password stays: it closes
  what is left open here, that a banned account is told so without one.
- `main.rs`: the login port's own pool (`db::open_for_logins`), and the journal's writer.
- Its test `a_flood_of_cosmetic_intents_is_capped_per_connection` counts thirty says; talk is twenty at
  once now.
- `scripts/login.gd`: `_send_or_queue` keeps the name of a login or a register (`_asked_as`), and gives a
  press a socket of its own while one is unanswered. Play, Create and Delete come through it too on the
  hosting branch: they carry no name, and go by the socket there is.

The creatures' branch (`feat/mob-navigation`, which waits for the user's word) conflicts with this in one
file, `tick/melee.rs`, in six places. Its `in_sight` asks for sight at every blow, through a thin wall too, so
`has_to_see` goes; the reach of a swing stays as it is here (3 m and a little), and so do `hurt_by` and
`credited`. The night animals' branch merges without one.

## 7. On the host, at the sitting

- `sudo sysctl -w net.core.rmem_max=8388608`, and the same line in `/etc/sysctl.d/`
  (`docs/deployment_linux.md`, section 6): without it the world's socket holds 416 KiB between two
  ticks where it asks for 8 MiB, and a few megabits of anybody's rubbish push honest packets out. The
  boot line then reads `receive_buffer_kib=16384`.
- The new unit file (`scripts/projectdawn.service`, `LimitNOFILE=65536`) to `/etc/systemd/system/`, and
  `sudo systemctl daemon-reload`.

## 8. Left

- **The libraries' three faults** are still in their source. Telling their authors is the user's word
  to give.
- **Not built, by choice:**
  - Somebody invited by two groups has the newest invitation only, and the plate does not say whose it is.
    Proposed: the inviter's name on the plate and a line in the chat.
  - Of two who fight together, the one who did more can still leave just before the last blow and have the
    kill, and a leader can put somebody out just before it. EverQuest's rule is the same.
  - A group has no limit to its size (EverQuest's was six): the user's call.
  - **Anybody may charm a creature that others are fighting.** Led more than its leash away from them (35 m
    or so, ten to twenty seconds' walk) and let go there, it walks home and is whole; sent at something that
    kills it, it pays nobody. EverQuest seems to have allowed it: EQEmu's code asks of a charm's target whether
    it is immune, too high, a player, a corpse or somebody's pet, and nothing about who is fighting it
    (`zone/spells.cpp`, `zone/spell_effects.cpp`, read 2026-12-31). Proposed: a charm is refused on a creature that is
    somebody else's kill as it stands, which whoever joins their group, or does more to it, may charm all
    the same. The user's call.
  - Trade messages are carried out after the moves of the same tick, so a thing moved and offered in one tick
    can offer what took its place; the other side sees it, and an accept waits a second. An accept that named
    what it was pressed on would need a wire change.
  - 64 accounts between them can hold every place. Invite codes and the cap of eight characters come with the
    hosting branch, as do the login port's handshake and idle limits, its cap for each address, and a ban that
    is told only to whoever has the password.
  - A login from a forged address gets the world's stream sent to it, and a client that never says it has
    received anything has up to 64 KiB sent again every 150 ms.
  - An airship flown to and fro over the edge of a cell costs those beside it 20 to 100 KB a second.
  - The checkpoint writes everybody in one tick. Bank coin rows are held to four a second a client.
  - A GM whose right is taken away keeps it until they leave the world.
  - A row clicked in a loot window before the new list has arrived takes the next thing.
  - Two who stand nearer than 2.7 m with a thin wall between them strike through it, as they always have.
  - Whoever loots with auto-split off keeps the coin. That is what it is for.
  - A session or a world token taken just before a password is reset is good for up to half a minute.
  - **(g)**, that everybody's health and every creature's targets, hits and casts are told to everyone in the
    world, stays a build of its own after the door.
