# Creatures Make Room Playtest Checklist — 2026-12-28

Creatures that fight one target used to come to rest on one spot and fight from inside one
another. Now each one that stands on a creature that was there before it walks a few paces
round its target to a free place and fights on from there (server `c7bed94`, on the deploy
branch since 2026-12-28; `entity/spread.rs`; rule C7 in `docs/reference/invariants.md`). This
sheet checks that it looks right and that it cannot be used: nobody is walked off a ledge,
into a doorway, into water or behind a wall, and nothing a player does moves creatures about.

**Server only.** No new zip: any client that logs in today shows it. It needs the R720
redeployed at server `c7bed94` or later (the boot line's `build=`). Not one of the must-play
rows: this sheet waits until after the door, like every sheet but the short one.

| Thing | What it is |
|---|---|
| Spacing | About 1 m between two creatures on one target |
| How many fit | About ten round one target; the rest stay where they came to rest |
| Pace | Half the creature's own speed, never over 2.5 m a second |
| Who moves | The one that came later; the first one there keeps its place |
| Who never moves | A creature that is rooted, stunned or mezzed, a pet, one lined up on a doorway |

Good places: **The Riddle** (four Plague Rats, 7 to 14 m apart, so one pull brings several),
**Fern Fold** (Grey Wolves), any wolf pack out in the valley, or a GM's Test Panel spawns
dropped on yourself. Nothing is logged for it; the journal should only stay clean.

## Setup
- [ ] Server running the branch build, `dev_cmds=false` on the boot line. notes:
- [ ] One character of level 5 or more (so the rats do not kill it), a GM account for the spawn rows. notes:

## 1 — They stand round you
- [ ] **Pull three or four creatures onto yourself and stand still** → within a few seconds they stand round you about a metre apart, not on one spot. notes:
- [ ] **Watch one of them make room** → it walks, slower than it ran, round you and not through you. notes:
- [ ] **Watch your health while they sort themselves** → the blows keep coming at the usual rate; none stops swinging to walk. notes:
- [ ] **Note which one reached you first** → it never moves; only the later ones do. notes:
- [ ] **Stand still for a minute once they are sorted** → nobody shuffles, steps or twitches. notes:
- [ ] **GM: drop twelve or more on yourself** → about ten stand round you, the rest stay in a heap behind them, and nothing jitters. notes:
- [ ] **GM: drop forty or more on yourself** → the same picture, and the game stays smooth (the journal's `world health` line shows no tick over budget). notes:

## 2 — You move
- [ ] **Step one pace aside** → the ones still in reach stay where they are; the ones out of reach come after you and settle again. notes:
- [ ] **Walk ten metres away and stop** → they chase at their usual speed and sort themselves again where you stop. notes:
- [ ] **Jump on the spot, again and again, while they are still sorting** → they finish their walks as if you stood still. notes:
- [ ] **Jump on the spot once they are sorted** → nobody moves: none runs in at you and walks out again. notes:
- [ ] **Stand on something low (a kerb, a step, a flat stone a hand high) with five or six on you, let them sort, then jump and jump** → the same: nobody moves. (They stand a little closer in than on level ground.) notes:
- [ ] **Step one pace away from one side of the ring, then jump** → the ones on the far side may take a step in after you (they were at the very edge of their reach, which is the old rule for any creature there); they settle again, and it does not go on while you stand still. notes:
- [ ] **Walk into the middle of them** → nobody is pushed; the crowded ones find places again, further out if they must. notes:

## 3 — The ground
- [ ] **Fight with your back to a wall or a rock** → they stand on the open side; none goes round behind the wall's end. notes:
- [ ] **Fight beside a ledge, a bank or a crate's edge** → none walks off it or down it to make room. notes:
- [ ] **Fight at the water's edge (the Coldrun, a tarn, the bay)** → none walks into deep water. notes:
- [ ] **Fight on a hillside** → they still spread, a little closer in, and the ones that move go uphill of you rather than downhill. notes:
- [ ] **On the hillside, jump again and again while they are still sorting** → none that is walking breaks off and runs in at you; one whose way round would lead below you stays where it is or takes a place closer in. notes:
- [ ] **Stand a metre up a bank or on a low wall they can reach you from** → they strike from where they came to rest and do not sort themselves (from below, a jump would take you out of their reach). notes:
- [ ] **Fight standing just inside a doorway, the creatures coming through it** → those in the doorway stay as they came; none stops in the door's leaf, and none steps into the doorway to make room. notes:
- [ ] **Stand on a crate or a rock they cannot climb** → as before: they gather below, evade after a second and go home after eight; none ends up on the crate. notes:

## 4 — Held creatures
- [ ] **Root one that stands in another (Druid, Enchanter)** → it stays put while rooted, and makes room when the root ends. notes:
- [ ] **Snare one before the others arrive** → it makes room at a crawl, or not at all if it barely moves. notes:
- [ ] **Mez or stun one in a heap** → it stays put; the others sort themselves round it. notes:

## 5 — Two seats
- [ ] **Two players a few metres apart, each with creatures on them** → two rings; the creatures on one player ignore those on the other. notes:
- [ ] **Take a creature off your partner (out-damage them, or heal them hard)** → it leaves its place, comes to you and takes a free place there as the newcomer. notes:
- [ ] **Watch your partner's creatures from the second seat** → they stand and walk where your partner sees them; no sliding or snapping. notes:
- [ ] **A pet on the same creature as its owner** → the pet is never moved; creatures that fight a pet spread round the pet. notes:

## 6 — Regression: nearby behaviour unchanged
- [ ] **One creature alone** → it fights as always and never steps about. notes:
- [ ] **A wolf pack** → the pack still joins its packmate's fight, and now stands round you. notes:
- [ ] **Run from a fight past the leash** → they walk home and heal as before. notes:
- [ ] **The journal after the sitting** → no error, no panic; the `world health` line's tick times as before. notes:

## Notes / observations
-
