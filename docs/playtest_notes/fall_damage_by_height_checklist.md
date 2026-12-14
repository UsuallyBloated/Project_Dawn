# Fall Damage by Height Playtest Checklist — 2026-12-01

> **Triage 2026-12-12 (the door plan).** Nothing retired. Every open row is in `door_master_checklist.md` under the tag FD.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

A fall now costs an amount set by its height alone, so hit points decide who survives it and
no height kills by rule. It used to take a share of maximum HP (all of it at 42 m).

**Build prerequisite:** the R720 redeployed at server `ba95f09` or later (the boot line's
`build=`). Server only: any current zip works. One seat; a GM account for the Test Panel's
Fling buttons and Level Up.

| Fall | Damage |
|---|---|
| up to 2 m | none |
| 5 m | 1 |
| 10 m | 10 |
| 12 m | 15 |
| 20 m | 49 |
| 30 m | 118 |
| 60 m (the Wraith Gate's cliff) | 505 |

Tip: the chat line is "You hit the ground hard for N damage." The server's journal has a
`fall damage` line for every landing that hurt, with `drop_m` and `damage`:
`journalctl -u projectdawn --since "1 hour ago" --no-pager | grep "fall damage"`.

## 1 — A new character (level 1)

- [ ] **Step off something about 2 m high (a low bank)** → no line, no damage. notes:
- [ ] **Test Panel: Fling 5 m** → "You hit the ground hard for 1 damage." notes:
- [ ] **Fling 20 m at full health** → 49 damage: a level 1 dies of it (a Warrior has 28 hit points). The corpse lies where the body landed. notes:
- [ ] **Respawn, heal to full, and walk off a drop of about 10 m** (the journal's `drop_m` says how high it was) → about 10 damage, and the character lives. notes:

## 2 — The same falls on a tougher character

- [ ] **Level Up to 20 (Test Panel), heal to full, Fling 20 m** → 49 damage again, the same number as at level 1, and the character lives easily. notes:
- [ ] **Fling 20 m again without healing, and again** → 49 each time; the character dies only when it has fewer than 49 hit points left. notes:
- [ ] **Walk off the Wraith Gate's cliff at level 20** (the plateau's west edge, about 60 m) → about 505 damage; the character lives only if it had more hit points than that (a caster at 20 does not; a Warrior at 20 has about 530 and just does). notes:
- [ ] **Level Up to 50, heal, and walk off the same cliff** → about 505 damage and the character lives (a Warrior 50 has about 1,890 hit points; a Wizard 50 about 730). notes:

## 3 — What did not change

- [ ] **`/fly`, climb high, `/fly off`** → the drop from ending a flight still costs nothing. notes:
- [ ] **Jump on flat ground, and run down a steep hill** → no fall line. notes:
- [ ] **Walk off a drop and close the game window in mid-air; log back in after a minute** → the character took the landing (hurt, or dead with its corpse at the foot). notes:
- [ ] **The journal for the sitting** → every `fall damage` line's `damage` matches the table for its `drop_m`; no error. notes:

## Notes / observations
-
