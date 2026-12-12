# Pose Relay Playtest Checklist — 2026-12-09

> **Triage 2026-12-12 (the door plan).** 2 open rows retired below, each with its reason. Every row still open is in `door_master_checklist.md` under the tag PR.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

The pose relay (`docs/design/pose_relay.md`): other players see a character standing,
crouching, sitting, lying (feign death), swimming or flying. The server works the pose out
from its own state and tells the players who can see the character; the crouch is the one
stance the client reports. Until a race has clips, a pose is drawn on the placeholder capsule
(a Gnome's model is squashed or tipped the same way), on your own body as on others.

**Build prerequisite: both sides together, and it is a protocol change.** A zip built from
`feat/swimming-air` after its merge (it carries a rebuilt wire layer, PD_W0033) and the R720
redeployed from the same branch; the previous zip is refused at login. Two seats, A and B,
standing a few metres apart. A GM account for one seat (flight). A Monk for the feign row.

| Pose | How it is drawn on the capsule |
|---|---|
| Standing, flying | upright, full height |
| Crouching | half height, leaning forward |
| Sitting | lower than a crouch (40% height), upright |
| Lying (feign death) | flat on its back |
| Swimming | face down, the back just under the surface |

Tip: nothing is logged per pose on either side. If a row fails, `/console` on the watching
seat shows `Net: gdext_net.dll predates the pose relay` when the DLL is stale.

## Setup
- [-] **Both seats on the new zip, the server redeployed** → both log in; the login screen shows the new build. notes: triage 2026-12-12: RETIRED, a setup row for a build long since live; the door master sheet's setup names the build.
- [ ] **A and B stand within 10 m of each other, away from any camp** → each sees the other. notes:

## 1 — Sitting and standing
- [ ] **A sits (the sit key or `/sit`)** → on B's screen A drops to a seat within half a second; on A's own screen (third person) A is seated too. notes:
- [ ] **A stands** → B sees A stand. notes:
- [ ] **A sits, then takes one step** → B sees A stand as A moves. notes:
- [ ] **A sits; B hits A (PvP on both, or a mob)** → A stands on both screens. notes:
- [ ] **A taps sit and stand as fast as possible for a few seconds, ending seated** → B never sees a flicker storm; within a second of A stopping, B shows A seated. notes:

## 2 — Crouching
- [ ] **A crouches (the crouch key) and stands still** → B sees A crouched, leaning forward, lower than standing but taller than seated. notes:
- [ ] **A walks crouched** → B sees a crouched body moving. notes:
- [ ] **A stands up from the crouch** → B sees A upright. notes:

## 3 — Arriving late
- [ ] **A sits; B camps or quits, then logs back in beside A** → the first time B sees A, A is already seated. notes:
- [ ] **A sits; B walks away until A disappears (somewhere between 120 and 240 m), then walks back** → A reappears seated. notes:

## 4 — Swimming
- [ ] **A walks into Scar Tarn (`/loc` 478, -890) until swimming; B watches from the bank** → B sees A face down, riding just under the surface. notes:
- [ ] **A dives and comes back up** → B sees the same face-down body go down and come up. notes:
- [ ] **A climbs out on the bank** → B sees A stand. notes:

## 5 — Flying (GM seat)
- [ ] **The GM seat takes off (`/fly`)** → the other seat sees it upright in the air. notes:
- [ ] **The GM seat lands (`/fly off`)** → the other seat sees it upright the whole way down, standing after landing. notes:

## 6 — Feign death (a Monk seat)
- [ ] **The Monk feigns death until it lands (it fails one time in five)** → the other seat sees the Monk lying flat on its back. notes:
- [ ] **The Monk moves** → the other seat sees it stand. notes:

## 7 — Death and the respawn
- [ ] **A sits, then dies** → B sees A fall over whole (not a squashed body tipping). notes:
- [ ] **A respawns and walks back** → B sees A standing. notes:

## 8 — Regression
- [ ] **A jumps while B watches** → B still sees the hop. notes:
- [ ] **A sits, stands and jumps at once** → B sees A stand and hop, and A lands standing. notes:
- [-] **A runs, turns, strafes and backs up** → B sees A turn and move as before. notes: triage 2026-12-12: COVERED, bump_build_master_checklist.md R1.2 to R1.4 (2026-11-09): turning, strafing and backing up seen as before.
