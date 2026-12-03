# Gnome Animation Playtest Checklist: idle, jog and run (2026-12-02)

The Gnome model is now rigged and animated in game: it stands and breathes (`idle`) and moves
with one of two gaits, on your own character and on every other Gnome you can see. The `jog`
is the cycle tuned over ten passes on 2026-12-01 and 12-02; the game uses it for slow
movement. The `run` is new the same day, from your notes on seeing the jog at full speed
("double the stride length, maybe adding a slide while both feet are off of the ground",
"the hand movement is excessive at full speed"): the same footfall and push, a glide between
steps, calmer arms. The idle is a first version nobody has given notes on yet. Client only:
no server change, no redeploy, nothing on the wire.

**This is on a side branch, not in any zip.** To see it:

1. Open the folder `F:\Projects\Project_Dawn-anim` in Godot 4.4.1 (Project Manager, Import).
   The first open imports the project, which takes a few minutes.
2. Press F5 and log in to the R720 as usual, on a **Gnome** character.

| Thing | What it is | Where the number lives |
|---|---|---|
| `idle` | 3.2 s loop: one breath, the weight drifting from foot to foot, the head wandering | `tools/blender/gnome_clips.py`, the `IDLE_` numbers |
| `jog` | the tuned cycle: a foot on the ground a third of the time, 1.27 m a cycle | same file, `JOG` |
| `run` | a foot on the ground a sixth of the time, 2.53 m a cycle, a glide between steps | same file, `RUN` and `RUN_PATH` |
| Which gait | the run from 3.7 m/s up (given up again under 3.4), the jog below; each sped up or slowed to the body's speed, so the feet keep pace with the ground | `from_speed` in `gnome_clips.py`; `scripts/race_animator.gd` |
| At the game's 5 m/s | the run, about four steps a second | |

Tip: the debug console (backtick) should stay free of red lines throughout. If the model is
missing or frozen, look there first.

## Setup
- [ ] Godot opened on `F:\Projects\Project_Dawn-anim`, the import finished. notes:
- [ ] Logged in to the R720 on a Gnome, third-person camera. notes:

> **Known for now, not bugs** (each is a later clip or a later build): a seated or camping
> Gnome still stands; a dead Gnome lies down but keeps breathing; casting and swinging play
> no clip of their own (the idle or a gait carries on through them); strafing plays the
> forward gait; every other race is still a capsule.

## 1 — Standing
- [ ] **Stand still and watch for ten seconds** → he breathes, his weight drifts from one foot to the other, his head wanders a little; nothing snaps or hitches where the loop repeats. notes:
- [ ] **Look at his feet** → both flat on the ground, not sunk into it and not floating. notes:
- [ ] **Look at the pose itself** → a relaxed stand you are happy with (arms, hands, knees, how wide he stands). Say what you would change, as with the run. notes:

## 2 — Running
- [ ] **Run forward on flat ground** → the long-striding run: both feet off the ground between steps, front leg out and back leg trailing, about four steps a second, facing the way he runs. notes:
- [ ] **Watch the feet against the ground** → the planted foot keeps pace with it; no skating. notes:
- [ ] **Judge the glide** → is the time in the air right, too floaty, or still too busy? notes:
- [ ] **Judge the arms** → calmer than before at full speed. Enough, or still too much? notes:
- [ ] **Stop** → he settles back into the stand within a moment, no snap. notes:
- [ ] **Turn on the spot (right-drag)** → he turns standing; no run starts. notes:
- [ ] **Run up and down a hill** → the run plays the same; feet near the slope. notes:
- [ ] **Run with a speed buff (Spirit of Wolf or Selos' Melody)** → the run speeds up with him, feet still pacing the ground. notes:
- [ ] **Move slowly: heavily loaded or snared, under about 3.5 m/s** → he drops into the jog (the cycle from the ten passes), and back into the run when he speeds up, without a hitch or a swapped foot where one takes over. notes:

## 2b — Backing up, the walk and the jump (added 2026-12-02)
- [ ] **Back up (S) at full speed** → the run plays in reverse: the feet step backward and keep pace with the ground. notes:
- [ ] **Strafe left and right** → still the forward gait for now (side steps are a later clip); no reversing. notes:
- [ ] **Back up diagonally (S+A)** → reversed, like straight back. notes:
- [ ] **Move slowly (snared or heavily loaded, under about 1.2 m/s)** → he walks: a foot always on the ground, heel then toe, upright, arms swinging a little. Speeding up, the jog takes over without a hitch. notes:
- [ ] **Judge the walk** → the pace, the bob, the arms: what would you change? notes:
- [ ] **Jump standing still** → the push off the toes, the knees drawn up at the top, the legs reaching down, then the knees taking the weight as he lands and rising into the stand. notes:
- [ ] **Jump while running** → the same jump in the air; on landing he runs straight on with no crouch. notes:
- [ ] **Jump off a ledge or down a slope** → if he is still falling when the jump ends, the legs keep reaching down (a small paddle) until he lands. notes:
- [ ] **Watch a partner jump** → the same jump on their Gnome, in step with the hop. notes:
- [ ] **Judge the jump** → height of the tuck, the arms, the landing's crouch: what would you change? notes:

## 3 — Other players (two seats, both on this branch)
Run two copies from the editor (Debug, Customize Run Instances, two instances) and log a
second account in. A seat on the `fb88546` zip sees the old still model; that is expected.
- [ ] **Run past your partner** → on their screen your Gnome runs while you move and stands when you stop. notes:
- [ ] **Watch your partner's Gnome** → the same on your screen, and their feet keep pace with the ground. notes:
- [ ] **Walk out of view and back** → the Gnome is animated again when it reappears. notes:

## 4 — Regression: nearby behaviour unchanged
- [ ] **Zoom to first person** → your own model is hidden, as before. notes:
- [ ] **Target a Gnome, read its nameplate** → targeting and the nameplate are where they were. notes:
- [ ] **Look at a non-Gnome player** → still a capsule. notes:
- [ ] **Debug console after all of the above** → no red lines. notes:

## Notes / observations
-
