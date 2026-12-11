# Session 2026-12-10: the Gnome turns on the spot, sits, dies, swings and casts

On `feat/gnome-animation` (client worktree `F:\Projects\Project_Dawn-anim`), five commits
on `fa6220a`: `6e91d11` (turning), `c613d4a` (sitting), `bab0a2c` (dying), `4b1ecb1`
(swinging), `8937b45` (casting). Client only, nothing on the wire, nothing pushed, merged or
exported. The user's `gnome.blend` was never saved (SHA-1 `2fa1f553...` before and after
every build). Records written afterwards in the main checkout, on the user's go.

## The user's calls

- On turning on the spot: "go ahead with turning on the spot. Good work." On the films:
  "Looking pretty fucking awesome!", no notes. The turn stands as built.
- The lean (the To-Do list's item 7) is dropped by the user.
- The smaller gaps (side-steps for the walk, a jump on a strafe) wait: "We will revisit the
  "smaller gaps" idea later."
- The order for the rest: "Go ahead with sit and stand, then death, then melee, then
  casting." Each was built, filmed in the engine and sent as it was ready.
- The user switched the session to Opus 5.5 after the cast, then asked for these records.

## Turning on the spot (`6e91d11`)

A body turning where it stands used to be carried round like a figure on a turntable.

- **Clips:** `turn_left` and its mirror `turn_right`, 20 frames, two steps to every
  80 degrees: the inside foot lifts first and is set down opened 32 degrees, the outside
  foot follows. A foot that is down is keyed where the ground has it while the body turns
  about the model's origin, so it stays put. Ten closes a side (`turn_left_close_0` to `_9`,
  12 frames): from the loop's pose at a tenth of the way round, each foot steps home, ending
  exactly in `idle` after a left turn and `idle_r` after a right.
- **The game:** `RaceAnimator._process` moves the turn clip each drawn frame by the degrees
  the body actually turned (backward when it turns back; at most four times the clip's
  rate, 480 degrees a second), so the feet stop on the frame the body does. It starts above
  40 degrees a second of settled turning and gives up under 25; a snap of the facing (past
  2400 degrees a second) and a tipped body are not read as turning. When the turning ends,
  the close for where the loop stopped plays, then its stand. The animator is child 0 of the
  model so it runs before the AnimationPlayer.
- **Why the first design was thrown out:** a clip paced by a smoothed turn speed kept
  stepping after the body stopped, and the blend back to the stand slid the feet 7 cm.
  Feet that must stay planted against a body the player drives are geared to the body's
  actual motion per drawn frame, and a stop goes through a clip that starts where the loop
  stopped, never a blend.
- **Checks:** the build holds a planted foot to half a millimetre on whole frames, each
  foot's step clear of the ground, and the seams from the loop into each close and from each
  close into its stand. Probe 296 checks (ten planted faults caught); measured in the engine,
  a down foot moves 2 to 4 mm where a turntable carries it 9 cm. Film take `--take turn`.
- **Films:** `gnome_turn_v1_full_speed.mp4` and `gnome_turn_v1_half_speed.mp4` (the joined
  `gnome_turn_v1.mp4` is 33.7 MiB, over the 30 MiB send limit; a long film is split before
  sending).
- **Calls, the user's to overrule (none remarked on):** 80 degrees to two steps; no stepping
  under about 40 degrees a second; feet slide above 480 degrees a second; which stand a turn
  ends on. The model went from 1.60 to 2.43 MB (the 20 closes are 0.75 MB; `TURN_CLOSES` is
  the knob).

## Sitting down, sitting and getting up (`c613d4a`)

A seated Gnome used to stand there breathing.

- **Clips:** `sit_down` (0.87 s: the hips reach back and down with the arms out in front,
  the seat on the ground at frame 15, the trunk rocks back on it and comes forward, each arm
  settles onto its knee); `sit_idle` (the seat's loop: knees up, the left forearm across the
  left knee, the right hand on the right knee, a little onto the right hip); `stand_up`
  (1.0 s: he leans in over his knees, the hips come up over the feet into a squat, the legs
  push; not the way down run backward). The feet stay where they stood throughout.
- **Rig work:** a pose can say how far behind the stand the trunk is (`aft`) and where each
  knee aims; a seated trunk leans by rolling on its seat, which stays on the ground.
- **The game:** `RaceAnimator.set_seated`: sits down, plays the seat until told otherwise,
  gets up; a body already moving off, or one that had barely begun to sit, is blended
  straight onto its feet. `player.gd` tells it from the body's state.
- **Other players** are told who sits by the pose relay, which is on `feat/swimming-air`.
  Where the branches meet, `RemotePlayer._draw_pose` calls `set_seated`. Until then other
  players do not see a Gnome sit.
- **Checks:** both feet on the ground, nothing under it, the seat on it while seated, the
  four seams between the stand and the seat, and the no-piece-still rule down and up (the
  hips and legs between a seat and two planted feet are left out, as planted feet are).
  Probe 320 checks, four planted faults caught. Film `gnome_sit_v1.mp4` (`--take sit`).

## Dying (`bab0a2c`)

A dead Gnome used to stand there breathing; another player's was tipped over stiff.

- **Clip:** `death`, 1.2 s: the knees give, he drops onto his seat and falls onto his back,
  the legs slide out, one arm falls wide and the other across his chest, the head rolls to
  one side. He lies on the last pose until revived. Keyed from a lying pose with the trunk
  set on the ground from the skin itself each frame and each heel kept on the ground as the
  foot turns.
- **The game:** `died()`, `revived()`, `has_death()`, `is_dead()`. Dead, nothing else plays
  (no sit, jump, turn or fidget). Killed where he sits he falls back from the seat: the
  death is taken up from the note `down_at` (0.37 s, the moment its own seat is on the
  ground) with a 0.2 s blend, so he does not pop up to a stand first (seen in the first film
  and fixed). `player.gd` follows `PlayerDeath`'s signals; `remote_player.gd` plays the
  model's death in place of the stiff tip-over when the model has one.
- **Checks:** `check_death` (legs within their length, nothing under the ground, the trunk
  on the ground and the head down once the back is, arms clear of the body); the
  no-freeze rule holds while he falls, not while he lies. Probe 336 checks, five planted
  faults caught (one, a corpse told to jump, was not caught at first; the probe now checks a
  revived body owes no landing). Film `gnome_death_v1.mp4` (`--take death`).

## Swinging (`4b1ecb1`)

- **Clips:** `swing_r` (main hand, 0.7 s: a chop, the hand up beside the head as the chest
  winds back 20 degrees, down in front of him at frame 9 of 21 as the chest comes round 25)
  and `swing_l` (off hand, 0.6 s: a thrust, the left hand drawn back beside the ribs and
  driven straight out, with the right arm brought up as a guard; not the chop's mirror).
- **Laid over, not played:** a swing has to happen standing, running, running sideways, in
  the air and getting up, so the game lays its chest, head and arms over whatever clip the
  body plays. New `scripts/race_overlay.gd`. **Why it is not a plain blend:** in the
  imported skeleton the shoulders, upper arms and breasts are root bones keyed in the
  model's own space, not children of the chest, so an arm clip played over a running body
  tears the arm off the chest (32.8 mm, measured with a planted absolute overlay). The
  overlay adds the clip's trunk turn to the body's trunk, carries the arm roots to where
  the body's chest now is (within 0.9 mm on the run), gives the rest of each arm the clip's
  own turn, eases in over 0.1 s and out over 0.18 s, and cross-fades 0.1 s when one overlay
  takes over from another.
- **Authoring:** `over_pose` / `over_line` / `key_over` in `gnome_clips.py`: tables of what
  is added to the stand held still, 0 at both ends; the `torso` control is never used (it
  moves the pelvis). The build's `check_over` holds that nothing below the chest moves and
  the arms clear the body; the notes carry `over_bones` and each swing's `over` and
  `strike_at`.
- **The game:** `Combat` emits `player_swung(is_offhand)` as a melee swing goes out, and
  `player.gd` swings the model on it and on a skill that strikes (not with a bow).
  `RemotePlayerManager` swings another player's model on their physical Hit, Miss or Evade
  within 6 m of the target (the wire names the attacker alone, so `swing_seen` guesses the
  hand: a second swing while the main hand's is in play is the off hand's). A swinging body
  gives up a look round; a dead one drops its swing.
- **Found by the probe:** the first swings turned his head 18 degrees off his target. On
  this rig the head keeps its own facing when the chest twists, so my counter-turn of the
  head pointed it away; `look` in an overlay is now small and with the chest (4 degrees
  measured). Also: the first chop struck through his own head (64 mm), and the first
  off-hand backhand folded into his chest; both redone.
- **Checks:** probe 364 checks, eight planted faults caught. Film `gnome_swing_v1.mp4`
  (`--take swing`).

## Casting (`8937b45`)

- **Clips, both laid over like the swings:** `cast`, a 1.2 s loop held for as long as the
  spell's bar runs: both hands held 14 to 20 cm in front of the chest, each going round its
  own circle about 16 cm across, opposite ways, the left about 1 cm higher; the chest curled
  5 degrees and the head down 7. `cast_release`, 0.5 s as the spell goes off and the whole
  of an instant spell: the hands drawn up by the shoulders, pushed straight out at shoulder
  height, the right leading and higher, then home. It begins in the loop's first pose, and
  the overlay's cross-fade carries it from wherever the loop had got to.
- **The game:** `RaceAnimator.cast_begun`, `cast_released`, `cast_broken`. The player's own
  body follows `Spells.casting_started`, `casting_cancelled` and `spell_cast`. Other players'
  bodies follow the cast messages they already receive: `apply_cast_start`,
  `apply_cast_complete`, `apply_cast_fail` and the cast bar's own time-out. Hands that are
  casting do not swing; no look round starts while anything is laid over the body; a
  dead body casts nothing. `RaceOverlay.held()` is new (a clip held, not being let go).
- **Build:** looping `over` clips are held to the no-piece-still rule right round the loop
  (the arms only: the chest and head turn on their own axes, which the bone-end measure does
  not see; my call). The loop's first pass covered his face, then put the hands under his
  chin, then left the upper arms moving under 3 mm a frame, then put the forearms 9 mm into
  the breasts; each was redone until the build passed.
- **Checks:** probe 392 checks (28 new): the hands held up and ahead, each on its own path,
  not a mirror, feet still and arms on their shoulders; the release pushing the arms out
  straight with no jump from the loop; an instant spell as the release alone; a broken cast
  letting the hands fall; no swing during a cast; on the run; no look while casting; dropped
  at death. Five planted faults each caught. Film `gnome_cast_v1.mp4` (`--take cast`).
- **Gaps:** another player's instant spell shows nothing (no message is sent for one;
  closing it needs a cue from the server); a Bard's song uses the cast's hands (no singing
  clip); an instant spell's push has already shown before a fizzle is known.

## Verified

- `tools/check_all.ps1` on the branch at `8937b45`: all 22 checks pass.
- The animation probe: 392 checks pass at `8937b45`.
- The model is 2.75 MB with every clip.
- Not done: nothing has been run logged in to the game, or on two seats. The films are the
  engine with the model's own `RaceAnimator`, driven by a script.

## Calls I made, the user's to overrule

- A swing or cast moves the chest, head and arms only; the legs and hips take no part,
  standing too.
- A swing due during a cast's bar does not play.
- A body that swings or casts does not look round (a due look is put off).
- A Bard's song uses the cast's hands until it has a clip of its own.
- A bow's shot plays nothing, and no weapon is drawn in the hands.
- Another player's swing is read from their physical hit, miss or evade within 6 m, and the
  hand is guessed.
- The chest and head are left out of the no-freeze rule for overlays.
- Turning: 80 degrees to two steps, nothing under about 40 degrees a second.
- The death is held to the no-freeze rule only while he falls; he lies behind where he stood.

## Films with the user, not answered

`gnome_strafe_v1.mp4`, `gnome_walk_run_jump_v2.mp4`, `gnome_sit_v1.mp4`,
`gnome_death_v1.mp4`, `gnome_swing_v1.mp4`, `gnome_cast_v1.mp4` (all in
`F:\Projects\gnome_animation_test\`). `gnome_walk_run_jump_v2.mp4` is the refilm of v1 with
the running leap in it; the records of 12-09 named v1.

## Checklist

`docs/playtest_notes/gnome_animation_checklist.md` (on the branch): sections 2d (turning),
2e (sitting), 2f (dying), 2g (swinging), 2h (casting), 103 rows in all, unrun.
