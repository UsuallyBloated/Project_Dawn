# Creatures Find Their Way Playtest Checklist — 2026-12-29

Until now a creature ran straight at whoever it was after, followed a wall round for a few metres,
or found the one door in front of it. Anybody behind a long hedge, up a stair or two rooms deep in a
house was out of its reach: it stood there evading, gave up after eight seconds and went home. Now
it asks a map of the zone for a way and walks it: round, in by the door, up the stair (server
branch `feat/mob-navigation`; `entity/route.rs`; rule C10 in `docs/reference/invariants.md`). This
sheet checks that it comes, that it looks right doing it, and that the walk is no place to kill it
from.

**Server only.** No new zip: any client that logs in shows it. It needs a server built from the
side branch, which is not on the R720 until the user says so. Not one of the must-play rows: this
sheet waits until after the door, like every sheet but the short one.

| Thing | What it is |
|---|---|
| When it asks | When a step of its is held and its own way round does not get it to you. Over open ground and round a tree or a rock it runs as it always has |
| How far it will go round | Never further from you than about nine tenths of its leash (31 m for most) |
| On its way | It can be struck for what is left of one second, then "evading" until it has come and swung, or has a straight run at you |
| If you keep it walking | After 8 s of walking round it is at full health again |
| Doors | Bandits, gnolls and the undead open them; animals go by an open door only |
| What it never does | Swim, climb a cliff, jump, or come up onto a rock |

A GM can set the scene: `/fly` over a place, drop a creature from the Test Panel, fly off, land.

## Setup
- [ ] Server built from the side branch; its boot line reads `routes=476143 blocks, ...` (not `routes=none`), `dev_cmds=false`. notes:
- [ ] A caster or an archer; a GM; a second seat for the rows that say so. notes:

## 1 — Round things
- [ ] **Stand on the far side of a farm fence or a long wall from a creature that has seen you, some metres from its end** → it stops at the fence, then turns and comes round by the end or the gate, without wandering. notes:
- [ ] **Watch its walk** → it goes at its own speed, faces where it goes, cuts no corner through a wall, and does not jitter. notes:
- [ ] **The same with a wolf, a skeleton, a bandit and a gnoll** → all four come round. notes:
- [ ] **Stand in the open beyond a few trees and rocks** → it runs straight at you as before. notes:

## 2 — Indoors, in Coldrun (GM: drop a Gnoll Raider in the street)
- [ ] **Go into a house and to its back room, doors shut behind you** → the gnoll opens the doors on its way and comes in to you. notes:
- [ ] **Go upstairs** → it comes up the stair. notes:
- [ ] **Go up one of the towers or the keep, to the top** → it comes up after you if you are not too far from it (31 m), and swings when it is there. notes:
- [ ] **The same with a Grey Wolf, the doors shut** → it stays outside, evades, gives up after about 8 seconds and goes home. notes:
- [ ] **The same with the wolf, a door left open** → it comes in by that door. notes:
- [ ] **Shut the door in the wolf's face while it is on its way** → it stops at the door, or goes round by another that is open. notes:
- [ ] **Two or three gnolls after you in one house** → all come, by the same door, and stand round you. notes:

## 3 — No free kill
- [ ] **From behind the fence, strike it as it comes round** → blows land for about a second, then "evades your attack" until it has reached you. notes:
- [ ] **When it has reached you and swung, strike it** → blows land as in any fight. notes:
- [ ] **Hop the fence as it arrives, wait for it to come round, hop back, and so on for a minute, striking whenever it can be hit** → at most a second of blows each time it has swung at you; and after 8 seconds of its walking it is back at full health. notes:
- [ ] **Root or stun it halfway round** → it evades all through it. notes:
- [ ] **Two players: one behind the fence, one in the open beside its way** → it evades the second player's blows too while it is on its way to the first. notes:
- [ ] **From the top of a rock it cannot get up** → as before: a second of blows, evading, gone after 8 seconds. notes:
- [ ] **From across the river or a pond** → as before, unless a bridge or a ford is close by. notes:

## 4 — Found on the way (these were wrong on the live server too)
- [ ] **Two players: get a creature up on a bridge or a pier after one of you, who then goes underneath and walks up and down; the other strikes it** → it evades after a second, and comes down after them or gives up. notes:
- [ ] **An animal outside a house you are in: open the door for a moment and shut it, again and again, while a friend strikes it** → blows land only while the door is open. notes:
- [ ] **Hold a creature off with a wall, step into the open, root it at once, wait, and step back behind the wall** → no fresh second of blows for the root. notes:

## 5 — The server
- [ ] **The `world health` line with several creatures coming round things at once in Coldrun** → the tick's median and worst are about what they were; `over_budget=0`. notes:
- [ ] **The journal through the sitting** → no error or warning about routes. notes:
