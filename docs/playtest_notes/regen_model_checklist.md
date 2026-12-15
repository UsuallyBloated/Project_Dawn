# Regen Model (EQ-authentic) Playtest Checklist — 2026-07-20

> **Triage 2026-10-12** (the planner's week-5 chore, done early): three rows retired (skill stamina is client-local so there is nothing to observe; row 52 needs a forged client and belongs in a server test), three worth a re-run (the log grep, the Warrior without Meditate, combat suppressing seated regen).
> Rows flipped to `[-]` below carry the verdict and the reason after their `notes:`; the
> rows still open are the re-run: 46, 56, 69 (line numbers as of the triage).

> **Triage 2026-11-01: re-run, optional, one seat.** Row 60 is still open (its Skills-tab half: a Warrior's Meditate stays 0; the MP half cannot be seen, since the pure melee hold a token 20 mana nothing spends); planner row v55. Row 50 is stale: the server logs no line for a meditate gain, and rows 44 and 54 showed the server owns it. Row 73 was redesigned: since 2026-10-14 a hit stands you; its successors are `seated_combat_checklist.md` rows 34 and 41, which the planner schedules.

> **Triage 2026-12-12 (the door plan).** 2 open rows retired below, each with its reason. Every row still open is in `door_master_checklist.md` under the tag RG.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

Verifies the classic-EQ regen rewrite (`docs/design/regen_model.md`): flat per-6s-tick rates by
level bracket + posture, the Troll HP bonus, and the new **Meditate** casting skill (server-trained
while sitting, scales sitting MP). Commit (a) flat rates was already playtested and felt good; this
round confirms (b) — Meditate training + sync + the Troll column — end to end.

**Build prereq: re-export Project_Dawn AND restart the server (release build).** Meditate is trained
server-side, so most of this must be run in **launcher mode** (connected to the server), not the
Test Room. Client `regen.gd` mirrors the tables for the Test Room only.

| Rate | Standing | Sitting | Source |
|---|---|---|---|
| HP (non-Troll, lvl 1-19) | 1 | 2 | flat table |
| HP (Troll, lvl 1-19) | 2 | 4 | Troll column |
| MP (mana class) | 1 | `2 + floor(meditate/12)` | Meditate skill |
| Stamina | 10 | 10 | flat, posture-independent |

Meditate cap = `250 × level / 60` for mana classes, 0 for Warrior / Rogue / Monk.
Diagnostics: character window (Skills tab) for the live Meditate score; `server.log` grep
`SkillProgress` / `meditate` for the server-side gains.

## Setup
- [x] Re-export Project_Dawn
- [x] Restart server (release build)
- [x] Log in a **mana class** (e.g. Cleric / Wizard) in launcher mode, out of combat
- [x] (Troll row) also have, or roll, a **Troll** of any class to compare HP regen

> **Known gotcha:** in combat, seated regen is suppressed to the *standing* rate for 6 s after
> dealing OR taking damage (`sitting_bonus_applies`). If seated regen "isn't kicking in", confirm
> you're actually out of combat — the lockout is the attack-while-seated fix, working as intended.

## 1 — Standing vs sitting MP (mana class)
- [x] **Stand out of combat, spend some MP, wait a tick** → MP climbs 1 per ~6s. notes:
- [x] **Sit and wait a tick** → MP climbs at least 2 per ~6s (more as Meditate grows). notes:
- [x] **Stand back up** → MP regen drops back to 1 per tick. notes:

## 2 — Meditate trains while medding
The skill only advances while **sitting, out of combat, with MP below max** (actually meditating).
- [x] **Sit with MP not full and watch the character window Skills tab** → Meditate score climbs
  over successive ticks. notes:
- [x] **Stand up (or top MP to full)** → Meditate stops advancing (no training while not medding).
  notes:
- [x] **As Meditate climbs, seated MP/tick increases** (crosses 3/tick at meditate 12, 4 at 24, …).
  notes:
- [-] **`server.log` shows the server-side gains** (grep `meditate`) — training is server-owned, notes: triage 2026-12-12: RETIRED by the 2026-11-01 triage: the server logs no line for a meditate gain.
  not client-claimed. notes:

## 3 — Meditate persists + syncs
- [x] **Med for a while, then log out and back in** → Meditate score is retained (rides
  `character_skills`). notes:
- [-] **Second client can't inflate its own Meditate** (server-authoritative; a client value never triage 2026-10-12: RETIRED, needs a forged client; a server test, not a sitting.
  overrides the server). notes: I'm not sure how to test this.

## 4 — Pure-melee classes have no Meditate
- [ ] **Log a Warrior / Rogue / Monk, sit with (any) MP** → Meditate stays 0 / absent; seated MP
  regen does not benefit. notes:

## 5 — Troll HP bonus
- [x] **Troll vs non-Troll, same level, both standing, damaged** → Troll HP climbs faster (2 vs 1
  at low level). notes:
- [x] **Both sitting** → Troll HP climbs on the fast column (4 vs 2 at low level). notes:

## 6 — Stamina flat
- [-] **Spend stamina, wait ticks, standing** → stamina regens ~10/tick. notes:I'm not sure what costs Stamina at the moment. triage 2026-10-12: RETIRED, skill stamina is client-local; nothing to observe.
- [-] **Sit** → stamina still ~10/tick (posture makes no difference). notes: I'm not sure what costs Stamina at the moment. triage 2026-10-12: RETIRED, skill stamina is client-local; nothing to observe.

## 7 — Combat gate (regression: attack-while-seated fix intact)
- [-] **Sit, then take or deal damage** → for the next ~6s seated HP/MP regen is suppressed to the notes: triage 2026-12-12: SUPERSEDED, a hit stands you since 2026-10-14 (the 2026-11-01 triage); seated_combat_checklist.md rows 34 and 41 are its successors.
  standing rate. notes:
- [x] **6s after the last hit, still seated** → seated (fast) regen resumes. notes: Can't tell if this works.  6s tick seems to persist at normal pace regardless of incoming damage.

## Notes / observations
-
