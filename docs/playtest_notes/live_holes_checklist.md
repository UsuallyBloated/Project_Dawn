# The Live Holes Playtest Checklist — 2026-12-23

Server fixes for holes that were live on the R720, found by the reviews of the vehicles work and
shipped ahead of it (server `1f83186`, 23 commits on `b4c4df5`). **Needs the R720 on `1f83186` or
later.** Since 2026-12-24 the login-on-a-deck fix (`aafd980`) and the open doors build sit on top
of these on the deploy branch (server `e8512e1`), so the redeploy that carries them is that one:
boot line `build="e8512e1" min_client=0.11.0 dev_cmds=false`, and it needs the `b39dd2a` zip
(older zips are refused at login). **Since 2026-12-25 the vehicles sit on top again (server
`d6296e2`, minimum client 0.12.0): a redeploy made from then on reads `build="d6296e2"
min_client=0.12.0` and needs the `4aa36ce` zip.** Sections 1 to 4 and 6 are one seat with a GM account; section 5
is two seats.

What changed, in one table:

| Hole | Before | Now |
|---|---|---|
| Out of a mob's reach (a rock, a roof, a bridge, water, a cliff's lip) | Killed at no risk: it never evaded for long, never went home | Worth one second of blows; then it evades, and after eight seconds goes home and heals |
| Two players in two such places | The mob turned to and fro, open as long as they liked | The same one second, for the whole fight |
| A run off a cliff | One run in 37 stopped at the edge | Always goes over |
| A snare, root or slow from far off | The mob stood there, angry at nobody | It comes for the caster |
| A relog | Every spell and skill cooldown cleared | Cooldowns are kept until they run out |

Lines to look for in chat: `Your target is evading.` (a spell at an evading mob, no mana taken) and
`<mob> evades your attack.` (a swing or an arrow). In the journal (`journalctl -u projectdawn`):
the once-a-minute `world health` line.

Getting on top of a rock as a GM: `/fly 10`, fly up, land on the top, `/fly off`. A mob does not
notice a flier, so pull it after landing (a nuke or an arrow).

## Setup
- [ ] R720 redeployed; boot line reads `build="d6296e2" min_client=0.12.0 dev_cmds=false` (or `build="e8512e1" min_client=0.11.0` if the redeploy was made before the vehicles shipped on 12-25), terrain hash `a45ef5341205`, `obstacles=57941 prisms (46512 walk, 48330 sight, 275 doors), hash db4793308c8d`, `ledger check mismatches=0`; the client is the `4aa36ce` zip (`b39dd2a` on `e8512e1`). notes:
- [ ] A GM account with a caster or an archer of level 10 or more (Level Up on the Test Panel); for section 6 a class with Gate at level 8 (the nine pure casters, or a Bard) and a Monk. notes:

## 1 — A mob that cannot reach you is worth one second
The mob must be one that cannot climb to you: stand on a rock or a roof taller than about 2 m.

- [ ] **From the top of a great rock, nuke or shoot a mob standing below** → the first blow lands; within about a second the next ones read `Your target is evading.` or `evades your attack.`; about eight seconds after it was first held at the rock it walks home, and at home its health is full. notes:
- [ ] **Do it again and, while it evades, try a root or a snare on it; then do it a third time and root it as soon as it stands held at the rock's foot** → an evading mob is touched by nothing (`Your target is evading.`); one rooted while held evades when its second is used up, root or no root. notes:
- [ ] **While it stands below, drop down beside it and jump straight back up (or step to a lower ledge it can reach and back)** → it swings at you while you are down there; back on top it is evading again at once, with no fresh second. notes:
- [ ] **Walk about on the top of the rock while it is below** → it follows along the foot and stays evading; it never becomes open because it moved. notes:
- [ ] **Stand on a bridge deck or a pier with open ground or water under it, the mob underneath** → the same: one second, then evading, then home. (Before, a mob under a bridge was open for good.) notes:
- [ ] **Swim out past wading depth with a mob on the bank and nuke it from the water** → the same. notes:
- [ ] **Stand at the lip of a cliff or a tall bank, the mob at its foot** → the same. notes:
- [ ] **Read the `world health` lines for the minutes of this section** → `over_budget=0`; the median and the worst tick about what they were before the redeploy (median under 1 ms, worst under 20 ms). notes:

## 2 — A mob that can reach you still does
The other half of the rule: nothing is evaded that has a way to you.

- [ ] **Pull a mob and run round a single tree, then round a boulder, with the mob close behind** → it comes round after you and hits you; no `evading` line while it has a way. notes:
- [ ] **Run through a stretch of wood with a mob after you for twenty seconds, then stop** → it reaches you and fights; it may lose you only if you truly outrun its leash. notes:
- [ ] **Stand on a low crate or step (under about a metre) with the mob beside it** → it hits you from the ground, and you can hit it: no evading. notes:
- [ ] **Stand on a rock with a walkable way up (a tor's tiers, a ramp); pull a mob from the top** → it walks up the way and fights you on top. notes:
- [ ] **Pull a mob across the ford and across a bridge** → it follows by the ford and by the deck. notes:
- [ ] **Fight a mob normally, then let it kill a pet or walk away past its leash** → it turns on the next attacker, or walks home and heals, as before. notes:

## 3 — Off a cliff, every time
- [ ] **Hold W and run straight off twenty edges (rock tops, a river bank, the quay, a terrace wall), some of them at a slant** → every run goes over and falls; you are never stopped at the lip with the key held, and never pulled back from mid-air. notes:
- [ ] **Take one fall of 10 m or more** → the damage line reads as before (`You hit the ground hard for N damage.`). notes:

## 4 — What lands on a mob, it resents
- [ ] **From 25 to 30 m, outside its sight, cast a spell that does no damage on an idle mob (Snare, a root, Slow, a mez)** → it turns on you: a snared or slowed one comes at once, a rooted or mezzed one when the hold ends. (Before, it stood where it was.) notes:
- [ ] **(An Enchanter or a Bard) Charm a mob, have it fight until it is hurt, walk 60 m away and let the charm run out** → the mob comes for you if it can find you; left alone it walks home and is at full health there. notes:
- [ ] **Sing Aria of Dismay with an evading mob targeted (section 1's setup)** → the song does nothing to it and draws no anger while it evades. notes:

## 5 — Two players, two rocks (two seats)
- [ ] **A on top of one great rock, B on top of another (or behind a rock the mob cannot get round), a mob below; take turns nuking it so it turns from one to the other** → after the first second it evades whoever strikes; both see the evade lines; it goes home and heals. It is never open again by turning. notes:
- [ ] **A on the rock, B on the ground beside the mob, fighting it properly** → B's blows land all through (the mob can reach B), and so do A's for as long as the mob stays on B; if A draws it, it evades after a second until B has it again. This is fair play: a tank on the ground and a caster above. notes:
- [ ] **(PvP on for both) A roots B while B runs** → B stops where the root lands, on both screens. notes:

## 6 — A relog keeps a cooldown
- [ ] **Cast Gate (level 8, 5 minutes), then Quit Game from the Options menu, log straight back in and cast Gate again** → the bar runs and the cast fails with the cooldown line; no mana is taken and you are not moved. (The gem looks ready after a login: the client is not told. The server's refusal is the rule.) notes:
- [ ] **Wait until five minutes after the first Gate and cast again** → it works. notes:
- [ ] **(A Monk) Use Feign Death (60 s), stand up, Quit Game, log straight back in and use it again inside the minute** → `You cannot use that yet.` until the minute is up. notes:
- [ ] **Use Feign Death again, Quit Game, stay out for more than a minute, log in and use it** → it works at once: a cooldown runs on while you are away. notes:

## 7 — Regression
- [ ] **Sit and rest, and meditate, in the world** → health and mana come back at the seated rate as before. notes:
- [ ] **Log in, enter the world, `/camp`, and close the window with the X once** → the same as before: `/camp` exits after its count, the X leaves the body for thirty seconds. notes:
- [ ] **A summoned pet fights a mob; send it at a mob it cannot reach (on a rock)** → it fights normally; at the rock it gives up and comes back. notes:
- [ ] **A hit on you while you cast, a few times** → interrupted casts cost mana in proportion to how far the bar had run, as before. notes:
- [ ] **The journal for the whole sitting** → no `ERROR`, no panic line, `over_budget=0` on every `world health` line. notes:

## Notes / observations
-
