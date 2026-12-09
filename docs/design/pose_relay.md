# The pose relay: other players see what a character is doing

**Status: DESIGNED 2026-12-09; all five decisions taken the same day (user: "yes to all five, go ahead and build the pose relay"); BUILT on `feat/swimming-air` in both repos (server `804a6b8`, client `cb14868`), pending the ship and `pose_relay_checklist.md`. Section 9 is the as-built note.**

The user's rule, 2026-12-02: "Players should see each other's characters emoting correctly.
Sitting when sitting, running when running, fishing hole fishing etc." Today a seated player
is drawn standing on every other screen, and a swimmer is a body riding low in the water with
nothing to say it swims. This design is the server telling the players in view what each
character is doing. It is the mechanics half: the server's state, the wire and the body
knowing its pose. The clips that draw a pose are the animation work's
(`handoff_gnome_animation_2026_12_02.md`), which gets one call to hang them on.

## 1. What other games do

**EverQuest** (read in EQEmu's source, 2026-12-09). A change of stance is its own message,
`OP_SpawnAppearance`, "Changes client appearance for all other clients in zone": a type
(`AppearanceType::Animation`, 14) and a value (100 standing, 105 looting, 110 sitting, 111
crouching, 115 lying, which is feign death too). The server relays it to everyone else, and on
zone-in sends "appearances for all mobs not doing Animation::Standing aka sitting, looting,
playing dead", so a late arrival sees a seated player seated. One difference we do not copy:
EQEmu's handler takes the stance from the client's own packet. Ours comes from the server's
state.

The shape to keep: a held state per character, told on change, and told to a newcomer.

## 2. What exists today

- **What the server holds and tells nobody:** `is_sitting` (set by the Sit intent, cleared by a
  move, a hit, a swing, a cast, a jump), `swimming` (worked out by the movement step every
  tick), a feign death (the `Feigned` buff), GM flight.
- **What the players in view already get:** `EntitySpawn` (name, race, class, level, position,
  facing; no stance), `Position` (every tick for every player, moving or not), `PlayerJumped`,
  the cast relays, `Hit` and `Miss`, `EntityDied`.
- **The pattern to follow is the jump relay** (2026-10-14): a reliable message to the players
  who can see the jumper, never the jumper, at most one per 500 ms, cosmetic only.
- **Running and walking need nothing:** the body's animator picks the gait from how fast the
  body moves, on every screen.
- **Crouching is the client's alone.** The server sees only a shorter direction.
- **No body draws a pose yet**, the player's own included: a seated capsule looks like a
  standing one.

## 3. The design

**A pose per player, decided by the server from its own state.** One small value, in this
order (the first that holds):

| Pose | When |
|---|---|
| Flying | a GM in flight |
| Swimming | the movement step has the body in swimming-depth water |
| Lying | feigning death |
| Sitting | seated (resting, meditating, camping) |
| Crouching | see decision 2 |
| Standing | otherwise |

Death is not a pose: `EntityDied` and the corpse already say it. One value is added per
mechanic later (fishing, a craft at a station, mounted), each in its own build.

**Told on change, to the players in view.** A step late in the tick (after movement, which
sets swimming and stands a mover, and after the death sweep) compares each player's pose with
the one last told. If they differ, and the player's last pose message is at least 500 ms old,
one `PlayerPose { id, pose }` goes on the reliable channel to every in-world player who can
see them (the audience of their `Position`), never to the player. What was told and when is
kept on the connection. The comparison is of states, not of events, so two changes inside the
500 ms end with the true pose told when the 500 ms is up, and nobody is left looking at a
stale one.

**Told to a newcomer.** Wherever the server sends a player's `EntitySpawn` (entering the
world, and a body walking into view, four call sites that share one function), a `PlayerPose`
follows it when the pose is not Standing. Put inside that one function, so no site can forget.

**The client.** The wire layer gives a `player_pose(id, pose)` signal, wired by name as the
jump's is. `RemotePlayer.set_pose()` keeps it and hands it to the body's animator when the
race has one (the one call the animation work fills in). Until a race has clips, a pose is
drawn on the capsule (decision 5). A dead body ignores poses.

**Not an input to anything.** The server works the pose out and sends it. Nothing reads it
back: not movement, not combat, not regen. (The states it is made from already have their
rules; the pose adds none.)

## 4. What changes on the wire

`ServerWorldMsg::PlayerPose { id, pose }` appended last, and a `Pose` enum. With decision 2, a
trailing `crouching` flag on `Move`. No client intent is added. No database change. It rides
the unshipped PD_W0033 (decision 3), so the wire layer is rebuilt once for swimming's air and
this together.

The alternative considered: a pose byte on every `Position`. Players' positions already go out
twenty times a second whether they move or not, so it would need no newcomer rule and would
heal by itself. It costs a change to `Position` for every kind of entity and to every handler
of the position signal on the client, for a state that changes a few times a minute. Not
recommended. (Found while reading: a player's `Position` always carries `vel` as zero, twelve
bytes on every one. Wire hygiene for another day; not part of this.)

## 5. Exploit ledger

1. **A client cannot claim a pose.** Sitting comes from the Sit intent the server already
   checks (refused in water, stood by a hit), swimming from the server's own movement step,
   lying from the server's feign roll, flying from the GM gate. The one exception is the
   crouch flag of decision 2, which is cosmetic by construction: the server reads it for the
   pose and for nothing else.
2. **No flood.** At most one pose message per player per 500 ms to their viewers, however many
   Sit and Stand intents a forged client sends. No new client message exists to flood with.
3. **No new audience.** A pose goes to exactly the players who already receive that player's
   position. It tells them nothing about a player they cannot see, and names no id they were
   not already given.
4. **What a pose reveals.** That a player is seated (in PvP a seated target takes the hardest
   hits, and the body was always going to show it), and that a feign is a feign to other
   players, as in EverQuest. Mobs do not read poses. A hidden player's position already goes
   to other players; hiding fools mobs only.
5. **Leaving and arriving.** A newcomer gets the pose with the spawn. A player who logs in
   seated or afloat is told to viewers on their first tick.

## 6. Tests

One integration test per rule, each failing with the rule removed: a watcher is told Sitting
once when a player sits and Standing when they step; the sitter is told nothing; a player out
of view is told nothing; a forged burst of Sit and Stand inside 500 ms reaches the watcher as
at most two messages and ends on the true pose; a third player walking into view of a seated
one gets the pose after the spawn; a player walking into the test lake is told as Swimming and
out of it as Standing; a GM taking off is told as Flying. A unit test on the order of the
table. A client probe: the signal reaches `RemotePlayer`, a dead body ignores it, the capsule
is drawn for each pose. `check_wire_layer.gd` lists the signal.

## 7. Not in this design

Emotes (`/wave`, `/dance`): they are one-shot events like the jump, their own relay. The
player's own client being told its pose (it would retire the client's guess that a hit stood
it up; worth doing, separately). Poses for mobs and pets (a sleeping wolf). The clips
themselves.

## 8. Decisions (user)

1. **The shape:** its own message on change, plus the newcomer rule. *Recommended* (the jump
   relay's pattern, EverQuest's shape). The alternative is a byte on every position message.
2. **Crouching.** The server does not know a crouch, so showing one means the client says so:
   a flag on `Move`, as the jump flag is, read for the pose and nothing else. *Recommended: in*,
   since it is the one stance other players could never see otherwise. A forged flag can only
   make its sender look crouched.
3. **It rides PD_W0033** with swimming's air. *Recommended:* one bump, one rebuilt wire layer.
4. **Feign death shows as lying down to other players**, as in EverQuest. *Recommended.* The
   alternative is that a feigner looks dead only to mobs and stands on other screens.
5. **Until a race has clips, a pose is drawn on the capsule:** seated at half height, lying
   flat, crouched at the crouch height, for the player's own body and for others. *Recommended*,
   so the relay can be seen and playtested before the Gnome's sit clip exists.

## 9. As built (2026-12-09)

As designed, every decision as recommended. Where the build settled what the design left open:

- **The step** is `tick/pose_relay.rs`, after regen and before the position fan. The pose is
  `PerConnection::pose()`; what viewers were last told, and when, is `pose_told` /
  `pose_told_at`, recorded whether or not anyone is watching (a later newcomer is given it).
- **The newcomer rule** sends `pose_told`, not the live pose, so a newcomer always holds what
  every other viewer holds; the step then tells them all together.
- **A dead body is Standing** on the server, and the client keeps a pose told to a corpse and
  draws it on the respawn.
- **The capsule's numbers** (`scripts/pose_capsule.gd`): seated at 40% height (half would
  have read the same as the crouch, which is half), crouched at half height leaning 0.25 rad,
  lying flat on its back, swimming face down with its centre 1.1 m above the feet (the back
  just under the surface, which is 1.3 m up), flying upright. A race model rides inside the
  visual, so it is squashed and tipped with it.
- **The player's own body** draws the pose from what its client knows (flying, swimming,
  seated, crouched); a feign death is the server's, so others see the feigner lie and the
  feigner's own body stands.
- **The wire:** `send_move` takes the crouch as a fifth argument, so an older DLL fails at the
  call; `check_wire_layer.gd` reports it, as it reports a missing `player_pose`.

## Sources

- EQEmu Server, `common/eq_constants.h` (`AppearanceType::Animation`, `namespace Animation`),
  `common/eq_packet_structs.h` (`SpawnAppearance_Struct`), `zone/client_packet.cpp`
  (`Client::Handle_OP_SpawnAppearance`, `CompleteConnect`), read 2026-12-09.
