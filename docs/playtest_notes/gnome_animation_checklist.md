# Gnome Animation Playtest Checklist: idle and run (2026-12-02)

The Gnome model is now rigged and animated in game: it stands and breathes (`idle`) and runs
(`run`), on your own character and on every other Gnome you can see. The run is the one tuned
over ten passes on 2026-12-01 and 12-02; the idle is a first version nobody has given notes on
yet. Client only: no server change, no redeploy, nothing on the wire.

**This is on a side branch, not in any zip.** To see it:

1. Open the folder `F:\Projects\Project_Dawn-anim` in Godot 4.4.1 (Project Manager, Import).
   The first open imports the project, which takes a few minutes.
2. Press F5 and log in to the R720 as usual, on a **Gnome** character.

| Thing | What it is | Where the number lives |
|---|---|---|
| `idle` | 3.2 s loop: one breath, the weight drifting from foot to foot, the head wandering | `tools/blender/gnome_clips.py`, the `IDLE_` numbers |
| `run` | 0.53 s loop at its own rate, covering 2.37 m/s | same file, the run's numbers |
| Run speed in game | the clip plays 2.11 times faster at the game's 5 m/s, so the feet keep pace with the ground | `scripts/race_animator.gd` |

Tip: the debug console (backtick) should stay free of red lines throughout. If the model is
missing or frozen, look there first.

## Setup
- [ ] Godot opened on `F:\Projects\Project_Dawn-anim`, the import finished. notes:
- [ ] Logged in to the R720 on a Gnome, third-person camera. notes:

> **Known for now, not bugs** (each is a later clip or a later build): a seated or camping
> Gnome still stands; a dead Gnome lies down but keeps breathing; casting, swinging and
> jumping play no clip of their own (the idle or run carries on through them); strafing and
> backing up play the forward run; every other race is still a capsule.

## 1 — Standing
- [ ] **Stand still and watch for ten seconds** → he breathes, his weight drifts from one foot to the other, his head wanders a little; nothing snaps or hitches where the loop repeats. notes:
- [ ] **Look at his feet** → both flat on the ground, not sunk into it and not floating. notes:
- [ ] **Look at the pose itself** → a relaxed stand you are happy with (arms, hands, knees, how wide he stands). Say what you would change, as with the run. notes:

## 2 — Running
- [ ] **Run forward on flat ground** → the run from the previews, facing the way he runs. notes:
- [ ] **Watch the feet against the ground** → they keep pace with it; no skating. notes:
- [ ] **Judge the leg speed** → at the game's run speed his legs go about twice as fast as in the preview videos. Does it read as a quick little run, or as frantic? notes:
- [ ] **Stop** → he settles back into the stand within a moment, no snap. notes:
- [ ] **Turn on the spot (right-drag)** → he turns standing; no run starts. notes:
- [ ] **Run up and down a hill** → the run plays the same; feet near the slope. notes:
- [ ] **Run with a speed buff (Spirit of Wolf or Selos' Melody), or heavily loaded** → the run speeds up or slows with him. Past about 5.2 m/s, or under about 1.4 m/s, the feet start to slide a little: say if it bothers you. notes:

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
