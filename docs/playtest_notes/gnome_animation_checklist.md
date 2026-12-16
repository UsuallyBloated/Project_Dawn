# Gnome Animation Playtest Checklist: idle, walk and run (2026-12-02; the jog dropped 2026-12-08)

The Gnome model is now rigged and animated in game: it stands and breathes (`idle`) and moves
with one of two gaits, on your own character and on every other Gnome you can see. The `run`
is the character's own way of moving, at the game's speed and with any speed buff: a glide
between steps, calm arms, a softened landing, the push off the toes. The `walk` is for slowed
movement, under 2 m/s. There was a third gait between them, a short-striding jog; you dropped
it on 2026-12-08 ("we will just use the walk and the run"). The feet have a toe joint since
2026-12-07, so a push folds at the toes and not at the ball of the foot. The idle has had three
notes (2026-12-09: the hips no longer swing from side to side; once in a while he shifts
his weight from one foot to the other; and he looks round, the chest softly following the
head). Since 2026-12-09 he also runs sideways and on the diagonals: his legs run the way he
goes while his chest and head turn back toward where he faces (section 2c). Since 2026-12-10
he steps round on the spot when you turn him standing still, and steps his feet home when
the turning stops (section 2d). Client only: no server change, no redeploy, nothing on the
wire.

**This is on a side branch, not in any zip.** To see it:

1. Open the folder `F:\Projects\Project_Dawn-anim` in Godot 4.4.1 (Project Manager, Import).
   The first open imports the project, which takes a few minutes.
2. Press F5 and log in to the R720 as usual, on a **Gnome** character.

| Thing | What it is | Where the number lives |
|---|---|---|
| `idle`, `idle_r` | 3.2 s loop: one breath, the head wandering, the weight a little over one foot and staying there; `idle` is on the left foot and `idle_r`, its mirror, on the right | `tools/blender/gnome_clips.py`, the `IDLE_` numbers |
| `idle_shift_r`, `idle_shift_l` | one loop of the stand in which the weight goes over to the other foot: the hips move 21 mm across in about a second, the trunk's lean follows four frames behind and the head seven, he sinks 2 mm on the way | same file, the `IDLE_SHIFT_` numbers |
| How often he shifts | after 3 to 6 loops on one foot (10 to 19 seconds), picked afresh each time; after moving or jumping he always starts on the left foot | `STAND_LOOPS_MIN` and `STAND_LOOPS_MAX` in `scripts/race_animator.gd` |
| `idle_look_long`, `idle_look_twice` (and `idle_r_look_long`, `idle_r_look_twice`, their mirrors on the right foot) | one loop of the stand in which he looks round and back. The long look: the head goes 40 degrees to one side in half a second, a little up, on to 46, holds, and comes back. The double take: a quick glance 27 degrees to the other side and down, then on to 47, and back. The chest takes 30% (long) or 24% (double take) of the head's turn, starting 4 frames after it and spread over 8 more; the hips 7%; the arms hang back from the shoulders | same file, `LOOK_LONG`, `LOOK_TWICE` and the `LOOK_` numbers |
| How often he looks | after 1 to 3 plain loops since the last look (a look starts every 6 to 13 seconds), one of the stand's two at random, the same one seldom twice running | `LOOK_LOOPS_MIN` and `LOOK_LOOPS_MAX` in `scripts/race_animator.gd` |
| `walk` | a foot always on the ground, heel then toe, 0.85 m a cycle; 2.4 steps a second at 1 m/s | same file, `WALK` |
| `run` | a foot on the ground a sixth of the time, 2.65 m a cycle, a glide between steps | same file, `RUN` and `RUN_PATH` |
| `run_left`, `run_right`, `run_fwd_left`, `run_fwd_right` | the run with its legs pointed the way he goes: the hips turned 90 degrees to that side (45 on the diagonals), the chest half as far, the head an eighth as far, so he goes on looking where he faces. The legs are the approved run's own, carried round; nothing about the stride differs | same file: `key_gait(RUN, <degrees>)`, `TURNED_CHEST` (0.5) and `TURNED_HEAD` (0.13) |
| Which way | the clip whose legs run nearest the way the body moves, measured against where it faces; behind the sides, the opposite diagonal played backward (S+A is the forward-right run in reverse); the clip in play is kept until another is nearer by 15 degrees; one way blends into the next in 0.2 s with the stride carried on. The walk has no side clips | `WAY_SLACK`, `WAY_BLEND` and `BACKWARD_SHY` in `scripts/race_animator.gd` |
| `turn_left`, `turn_right` | the shuffle round while a standing body is turned (the right-drag turns it): two steps to a loop, 80 degrees of turn to a loop. The inside foot lifts and is set down opened 32 degrees the way he turns, the body comes round over it, the outside foot follows and is set down beside it. Each foot is down three fifths of the time and lifts 2.5 cm; the head looks 9 degrees into the turn and the chest 4. `turn_right` is the mirror | same file, the `TURN_` numbers |
| How the turn is played | geared to the turn itself: each frame the clip is moved on by as much of its loop as the body turned, so a foot that is down stays where it was put however unevenly the mouse moves, and the feet stop the moment the body does. He starts stepping when the body turns faster than 40 degrees a second and stops under 25; a turn faster than 480 degrees a second is faster than the feet go, and they slide | `TURN_START_SPEED`, `TURN_STOP_SPEED`, `TURN_RATE_MAX` in `scripts/race_animator.gd` |
| `turn_left_close_0` to `_9`, `turn_right_close_0` to `_9` | the steps that end a turn (0.4 s): one for every second frame of the loop, each beginning in the loop's own pose there. The foot in the air (or the one further from home) steps home first, then the other, the body over whichever is down; it ends in the stand (a left turn's on the left foot, a right turn's on the right). The game plays the one nearest where the turning stopped, 0.06 s after it stops | same file, the `CLOSE_` numbers; `TURN_REST` in `scripts/race_animator.gd` |
| `sit_down` | sitting down (1.3 s; 0.87 s before 2026-12-11), from the stand: the hips reach back and sink as the knees open, the trunk leaning in over the feet, the left arm forward for balance and the right reaching back and out for the ground; the seat is on the ground at beat 15 of 26 (frame 23 of 39), the right hand is caught a few centimetres above its spot and lowered onto it (down at beat 17) as he rocks back onto it; then the left knee comes up with the left hand onto it, and the right leg slides out ahead | `tools/blender/gnome_clips.py`, `SIT_DOWN_GO` (how far each part has gone, beat by beat; a beat is a frame and a half), `SIT_DOWN_ADD` (what is put on top on the way), `SIT_DOWN_HAND` and `SIT_DOWN_LIFT` (the right hand taking the ground) |
| `sit_idle` | the seat (a 3.2 s loop): the left knee up with the left hand on it, the right leg out ahead, the knee soft and fallen out a little, the foot upright on the back of its heel, the sole square to the ground; he leans back and to his right onto his right hand, flat on the ground some 16 cm behind his hips (the user, 2026-12-10); he breathes and the head wanders. The right hand is held on the ground by the rig's arm IK, so it does not slide as the trunk breathes | same file, the `SEAT_` numbers (`SEAT_FEET` for the feet, `SEAT_AIMS` for the knees, `SEAT_ARMS` for the hands, `PLANTED` for the hand on the ground) |
| `sit_look_round`, `sit_look_up` | what he does now and then while seated, each one loop of the seat (3.2 s) that begins and ends as the seat does: a long look over his right shoulder (38 degrees) and a look up and to his left as at the sky. The game plays one after every 1 to 3 plain loops of the seat, drawn at random, as it does the stand's looks | same file, `SIT_LOOK_ROUND`, `SIT_LOOK_UP` |
| `stand_up` | getting up (1.2 s, unhurried: the user, 2026-12-11, "it doesnt need to be quick. i like the speed"; 0.6 s before, 1.0 s in the first version), from the seat: the right hand rises off the ground and pushes as he leans in over his knees, the feet come in under him, the hips come up over them into a squat, the legs push and the arms come down last, the right swinging forward a little past where it hangs. Not the way down run backward | same file, `STAND_UP_GO`, `STAND_UP_ADD`, `STAND_UP_HAND` and `STAND_UP_LIFT` (beat by beat; two frames a beat) |
| `crouch`, `crouch_run` | the crouch (added 2026-12-11; its second version the same day, the user: "bend more at the knees and get lower to the ground in order to pass under something small"): `crouch` (a 3.2 s loop) is the stand's breath with the hips 20 cm down (about half way to the ground; the head top 0.71 m against the stand's 0.99) and 7 cm back over deeply bent knees, the trunk leaned 30 degrees past the stand's and the head up to keep the eyes ahead, the feet wide, turned out and staggered (the left ahead), the forearms carried low by the knees, the left further. `crouch_run` is a low scuttle for moving crouched (2.5 m/s): the hips 19 cm down and barely rising, steps of about 0.57 m, a little over four a second, the feet skimming the ground, the knees aimed frame by frame so they track over the feet. No looks, shifts of weight or turning steps while crouched; a jump from the crouch lands back in it. (How low he looks is all it changes: the game does not yet let a crouched body under anything lower) | `tools/blender/gnome_clips.py`, the `CROUCH_` numbers and `CROUCH_RUN` |
| `sneak`, `sneak_run` | the first crouch, kept for the Rogue's Sneak skill (the user: "Keep this as the sneak and we can revisit it later"): hips 12 cm down, the trunk leaned 22 degrees, a quick scurry with short floats. Nothing plays them until the skill is built | the `SNEAK_` numbers and `SNEAK_RUN` |
| `swim`, `swim_back`, `swim_tread` | swimming (added 2026-12-11; the user: "Lets go with breastroke. that will look better on surface and underwater."). `swim` (1.2 s a stroke, 1.6 m of water a stroke at its own pace) is a breaststroke: he lies near flat, the arms glide out ahead, then pull like a wing (the user: "pull down to be parrallel with the thigh... Almost like a wing flapping"): each hand sweeps out wide on its own side and down to lie along its thigh, his head and chest staying down (no breath, the user: "Please take out the breathing"); the hands come back tucked under the belly to meet under the chin and shoot forward as the legs draw up, the feet turn out and kick round and back together; the right side a beat behind the left. `swim_back` (a 1.6 s cycle, 2.0 m of water a cycle at its own pace; the user: "Lets give him a backstroke animation also instead of the same for both") is a backstroke for backing up, the forward stroke turned over (the user, 2026-12-12: "lets use a similar stroke to the forward swim"): on his back, face up, head first the way he goes, the hands come up his sides to the armpits as the heels drop and the knees part, the arms reach out past his shoulders, then both sweep round wide under the surface down to the thighs as the legs whip out and together, and he glides; the right side a beat behind the left. `swim_tread` (a 1.6 s loop) is treading water upright: the legs eggbeater half a loop apart, the hands scull twice a loop, the head looking about. The model is lifted so his chin rides at the surface, tilted to the way he swims (head down diving, up rising, at most 70 degrees) and turned to it (swimming to his left he faces left; backing up past 110 degrees he swims the backstroke, his head leading the way he goes) | `tools/blender/gnome_clips.py`, the `SWIM_` and `TREAD_` numbers; the lift and tilt in `scripts/race_animator.gd` (`SWIM_`) |
| `death` | dying (1.2 s, then held on its last pose): his knees give and he drops onto his seat (frame 11 of 36), falls onto his back (down at frame 21) with the head following the trunk, and his legs slide out; the left arm falls wide, the right across his chest, the head rolls to his left. He lies behind where he stood. From the frame the seat lands the trunk's height is measured on the body's skin, so nothing is in the ground or over it | `tools/blender/gnome_clips.py`, `DEATH_GO`, `DEATH_ADD` and the `LIE` numbers |
| `death_fwd` | dying on his feet (added 2026-12-15; 1.2 s, then held): the knees buckle and he drops onto them (about frame 9 of 36), his chest and head flopping over first, and hits the ground on his chest at frame 17; the arms hang limp, swing under him and are folded by the ground, then lie flat on it (left out from his side, right along it) and flop once; one bounce, still from frame 28, face down with his head turned, the left knee a little up and out. `death` is now played only for a death in the seat | `tools/blender/gnome_clips.py`: `PRONE`, `PRONE_FEET`, `PRONE_ARMS`, `DEATH_FWD_GO`, `DEATH_FWD_ADD`, `DEATH_FWD_ARMS_*`, `DEATH_FWD_BOUNCE`, `ground_arms` |
| `swing_r`, `swing_l` | a swing of the main hand (0.7 s, a chop: the right hand goes up beside the head as the chest winds back, comes down in front of him at frame 9 of 21 and is brought home) and of the off hand (0.6 s, a thrust: the left hand drawn back beside the ribs and driven straight out). Never played whole: the game lays the chest, head and arms of the clip over whatever the legs are doing | `tools/blender/gnome_clips.py`, the `SWING_R` and `SWING_L` tables; the laying over is `scripts/race_overlay.gd` |
| `cast`, `cast_release` | a cast in two parts, both laid over the body like the swings. `cast` (a 1.2 s loop, held for as long as a spell's bar runs): both hands held out in front of the chest, each going round a small circle of its own, opposite ways, the left a little higher, the chest curled 5 degrees and the head down 7. `cast_release` (1.23 s since 2026-12-16, after 1.2, 0.8 and 0.5 s; as the spell goes off, and the whole of an instant spell): no gathering at the chest first (2026-12-16, "less time spent on the beginning sequence, to have more time for the spell fire sequence"); the hands are pushed out at once over a little over half a second, easing in and out, the palms turning out and the fingers fanning as they go, into a fan at chest height (2026-12-15: the user's "thumbs come together and point the fingers in opposite directions", then "lower his hands"; 2026-12-16: "move the hands a little closer together, and slow down when the hands push forward. make it look like a controlled push and not a spazz attack", then "closer hands"; his arms cannot bring the thumbs together below his mouth, so the wrists end about 10 cm either side of his middle, the shoulders rolled forward): arms nearly straight, palms ahead, each hand's fingers spread out to its own side and a little up (each hand swung 10 degrees within its palm, `hand_tilt`: "rotate the hands 10 degrees to make them point more up, and keep the palms facing forward"), the chest leaning back, the right a frame ahead of the left; held a moment, the forearms still straightening and the arms beginning to sink; then lowered over a third of a second with no kick or flick, the wrists letting go a little ahead, swinging a little past where they hang and settling, the right first. In the game the hands come up into a cast over 0.4 s (`RaceAnimator.CAST_RISE`; 2026-12-16, "the hands snap into place, have the hands gradually move into position": they came up in a tenth of a second), and the push takes over from the circling over 0.3 s, the circle playing on into it (`CAST_HANDOVER`) | `tools/blender/gnome_clips.py`: `CAST_ARMS`, `CAST_CIRCLE`, `cast_adds`, the `CAST_RELEASE` table and `clear_arms`; `scripts/race_animator.gd`: `CAST_RISE`, `CAST_HANDOVER` |
| `cast_stance` | the stand under a cast (added 2026-12-15; the user: "the stance look realy rigid"): a 3.2 s loop, the knees bent (the hips 3 cm lower than the idle), the right foot set back 4 cm and turned out, the trunk leaning 5 to 6.5 degrees into the spell, the knees giving a little more with each breath. Played from the bar's start until half a second after the spell goes off or is broken, ahead of the combat stance | `tools/blender/gnome_clips.py`: the `CAST_` numbers and `cast_stance_pose`; `CAST_HOLD` in `scripts/race_animator.gd` |
| Which gait | the run from 2 m/s up (given up again under 1.7), the walk below; each sped up or slowed to the body's speed, so the feet keep pace with the ground | `from_speed` in `gnome_clips.py`; `scripts/race_animator.gd` |
| At the game's 5 m/s | the run, about four steps a second | |
| `windup` | 0.2 s on the ground before a standing jump: three frames down into a crouch, three springing up onto the toes | same file, the `WINDUP_` numbers |
| `run_jump_l`, `run_jump_r` | the running jump (first version, 2026-12-09): a leap off one foot with the other knee leading, 0.7 s, out of the run's stride and back into it; one clip off each foot, and the game plays the one whose push-off is nearer where the stride is | same file, the `LEAP_` numbers; which one plays, `scripts/race_animator.gd` |

Tip: the debug console (backtick) should stay free of red lines throughout. If the model is
missing or frozen, look there first.

## Setup
- [ ] Godot opened on `F:\Projects\Project_Dawn-anim`, the import finished. notes:
- [ ] Logged in to the R720 on a Gnome, third-person camera. notes:

> **Known for now, not bugs** (each is a later clip or a later build): a bow's shot plays no
> clip; a Bard's song uses the cast's hands (there is no singing clip); other players see no
> clip for your instant spells (nothing about them is sent) and do not see you sit on this
> branch (the pose relay is on another); a slowed body moving sideways plays the forward
> walk; no weapon is drawn in the hands; every other race is still a capsule. When a standing Gnome shifts his weight
> or looks round is each screen's own picture: you and a partner will not see it happen on
> the same second. He looks at nothing in particular (not at his target, not at who spoke).

## 1 — Standing
- [ ] **Stand still and watch for ten seconds** → he breathes (the chest opens, he rises and settles a few millimetres), his head wanders a little, his arms hang and stir; his hips do not swing from side to side or go round (they did: "hoola-hooping really slowly"); he stands with his weight a little over his left foot; nothing snaps or hitches where the loop repeats. notes:
- [ ] **Keep standing for a minute** → every 10 to 19 seconds his weight goes over to the other foot: the hips slide across (about two centimetres) in about a second, the shoulders follow a moment later and the head after that, and he settles there; it goes once and stops, and never comes straight back (no sway, no hoop); nothing snaps as it starts or ends. Too often, too rare, too small, too big? notes:
- [ ] **Move or jump, then stand again** → he always settles with his weight on the left foot first, whichever foot it was on before. notes:
- [ ] **Keep standing and watch his head** → every 6 to 13 seconds he looks round: either a long look to one side (the head turns about 45 degrees, chin a little up, holds a second and comes back) or a double take to the other side (a quick glance down that way, then further round, and back); the chest turns the same way, less far and later, still arriving after the head has stopped and still going home after the head is back; the shoulders bring the arms round with them, hanging back a little; the feet do not move; nothing snaps as a look starts or ends. On the right foot the same two looks go to the opposite sides. Too often, too far, too quick, the torso too much or too little? notes:
- [ ] **Watch it from behind, as the game's camera sees it** → the head's turn reads (the ears swing round), the shoulders follow, and the neck does not pinch or twist oddly at the far end of a look. notes:
- [ ] **Move in the middle of a look** → he sets off at once, facing ahead; no stuck head. notes:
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
- [ ] **Crouch and move (2.5 m/s), or move snared** → still the run, slowed to the ground: long floating steps, about two a second. Say if a slowed character should look different. notes:
- [ ] **Judge the landing** → the heel comes down softly and the knee gives as it lands; nothing stabs into the ground. notes:
- [ ] **Judge the push-off** → the foot folds at the toes: the front of the foot comes up with the heel and only the toes stay flat. notes:

## 2b — Backing up, the walk and the jump (added 2026-12-02)
- [ ] **Back up (S) at full speed** → the run plays in reverse: the feet step backward and keep pace with the ground. notes:
- [ ] **Move slowly (heavily loaded, under about 2 m/s)** → he walks: a foot always on the ground, heel then toe, upright, arms swinging a little; near 2 m/s the walk is hurried, almost five steps a second. Speeding up past 2 m/s, the run takes over without a hitch or a swapped foot. notes:
- [ ] **Judge the walk** → the pace, the bob, the arms: what would you change? notes:
- [ ] **Jump standing still** → he bends his knees first, arms going back (about a tenth of a second down), springs up onto his toes, and only then leaves the ground, legs long; in the air he is not a mirror: both arms lift in front, the left high and nearly straight (fist above the brow), the right lower and more bent (fist in front of the chest) and a little later; the right knee leads and the left leg trails back behind him and is drawn up under him just after the top; the way down is not the way up run backwards: the high arm floats on up, both arms come out to the sides and the front, the leading leg goes long with its toes pointed down and the trailing leg follows, the trunk comes upright; the leading foot touches first, then the knees take the weight: the trunk goes on down after the feet have touched, to a crouch a little deeper than the wind-up's, the head nodding down with the impact a moment after; the arms come down with the impact and are not a mirror: each drops, swings a little past where it hangs with the elbow opening, comes back to its hang and settles there as he stands (the right arm first and less far, the left later, further and held a little wider), the hands bent back as the arms drop and flopping down as they stop; neither arm swings back up in front of him; he rises into the stand; nothing in it is stiff: the hands trail the forearms (hanging back as the arms swing up, bent up as they come down), the arms do not stop as he leaves the ground or as he touches it, the chin dips as he is driven up and the head comes up at the top and looks down for the landing, the chest opens at the take-off and curls a little over the knee at the top, the landing goes down the body (knees, then the trunk's lean, then the chest, then the head), and the head comes up a little past level before it settles; no part of him holds still for more than two frames anywhere in it, until he is standing. notes:
- [ ] **Judge the wind-up** → he leaves the ground 0.2 s after the key. Is that delay right, too long, or too short? Is the crouch deep enough to read as loading the jump? notes:
- [ ] **Press jump standing, then move before he leaves the ground** → he jumps at once, no waiting out the crouch. notes:
- [ ] **Hold the jump key standing** → each jump is wound up again; no stutter between them. notes:
- [ ] **Jump while running** → no wind-up, he leaves the ground on the key press, and it is a leap, not the standing jump: he goes up off one foot with the other knee leading, bent, the foot under it; the leg that pushed stays long behind him and its heel is then drawn up; the arm opposite the leading knee reaches forward and up and the other goes back and out; he comes a little upright at the top; on the way down the leading leg unfolds and reaches for the ground and he lands on it, heel first, with the run already under him: no crouch, no stutter, the next stride follows. Nothing in it holds still. notes:
- [ ] **Jump several times in a row while running** → some leaps go off the right foot and some off the left (whichever was nearer pushing off when you pressed), each the mirror of the other; none starts with a snap of the legs, the worst being a quick scissor of about a quarter of a stride. notes:
- [ ] **Jump while backing up, and while slowed to a walk** → the standing jump's pose in the air, as before (the leap is for a forward run). notes:
- [ ] **Jump while strafing or on a diagonal** → the standing jump's pose in the air, facing ahead, as when backing up; on landing he goes straight back into the sideways run. Say if a sideways jump should be a clip of its own. notes:
- [ ] **Run off a ledge with a jump** → if he is still in the air when the leap ends, he holds its last pose (the leading foot reaching for the ground) for a moment, then the fall's pedalling takes over until he lands. notes:
- [ ] **Judge the running jump** → how high the leading knee comes and how long it stays bent, how far the trailing leg goes back and how high its heel comes, how far the arms reach, how upright he gets, whether the landing reads as heavy enough for a jump that high, whether the leap should wait for a foot to push off (it leaves at once now), and anything that looks like a slowed-down stride: what would you change? notes:
- [ ] **Jump off a ledge or down a slope** → if he is still falling when the jump ends, he holds the end of the jump (one leg reaching, the other a little behind, arms out in front and to the sides) his feet pedalling and his arms circling slowly, one side against the other, until he lands; nothing in it holds still. notes:
- [ ] **Watch a partner jump** → the same jump on their Gnome: standing, the knees bend first and the hop follows; running, the hop is at once and it is the leap. notes:
- [ ] **Judge the jump** → the pose at the top (how different the two arms are, which is the high one, how far the legs split, which side leads), the way down (how far the arms spread, how early the leg reaches, one foot landing ahead of the other), the landing's crouch (how low the trunk drops after the feet touch, how far the head dips, how different the two arms are, how long he takes to stand up), how loose it is (how far the hands trail, how much the head and chest move), the arms on landing (how far they swing past their hang, how fast they settle, how different the two sides are, whether anything rises that should not), and whether anything still freezes: what would you change? notes:

## 2c — Running sideways and on the diagonals (added 2026-12-09)
Your character keeps facing where the camera's right-drag left it; these rows are about the
keys alone.
- [ ] **Strafe left (A) and right (D) at full speed** → his legs run the way he goes: the hips square to that side, the chest about half way round, the head still looking where he faces (turned a little); the feet keep pace with the ground, no slide. notes:
- [ ] **Run on a forward diagonal (W+A, W+D)** → the same, turned half as far. notes:
- [ ] **Run on a back diagonal (S+A, S+D)** → the opposite forward diagonal played backward: on S+A his hips are turned to his right and he steps backward; the feet keep pace with the ground. notes:
- [ ] **Go round the keys: W, W+A, A, S+A, S, S+D, D, W+D** → at each change the legs swing round to the new way in about a fifth of a second and the stride goes on; no swapped foot, no flicker, no pop. notes:
- [ ] **A, then D at once (and W, then S)** → he checks, is nearly upright and square for an instant, and pushes off the other way; the hips come round by the front, never by the back. notes:
- [ ] **Run ahead while turning fast with the right-drag** → still the forward run: the legs do not swing out to a side as he turns. notes:
- [ ] **Strafe while slowed under 2 m/s** → the walk, facing ahead as before (the walk has no side clips yet), so the feet slide sideways. Say if a slowed character needs them. notes:
- [ ] **Judge the sideways run** → how far the chest comes round (half way now) and the head (an eighth), whether a straight strafe should be a side shuffle instead of a twisted run, how quick the swing from one way to the next is, and the check between A and D: what would you change? notes:

## 2d — Turning on the spot (added 2026-12-10)
Stand still and turn with the right-drag. The camera turns with him, so to watch his feet
against the ground look down at them, or stand a second seat beside him (section 3).
- [ ] **Turn him at an easy pace, to each side** → he steps round: the inside foot lifts and opens the way he turns, the body comes over it, the other foot follows. A foot that is on the ground stays where it was put: nothing slides. notes:
- [ ] **Turn slowly, then quickly** → the steps keep pace with the turn: slow steps for a slow turn, quick ones for a quick turn. Slower than about 40 degrees a second he does not step and is carried round as before. notes:
- [ ] **Stop turning** → the feet stop at once, wherever they are; a moment later he steps them home (one foot, then the other) and stands. No foot glides over the ground. notes:
- [ ] **Move the mouse unevenly: fast, slow, a pause, on again** → the feet follow the turn exactly and never run on ahead of it or lag behind. notes:
- [ ] **A quick flick of the mouse, a quarter turn** → a quick scurry round, then the feet step home. notes:
- [ ] **Turn one way, then straight back the other** → he steps back the way he came, then shuffles the other way; no pop. notes:
- [ ] **Turn to his left and stop; turn to his right and stop** → after a left turn he stands with his weight on the left foot, after a right turn on the right. notes:
- [ ] **Turn, and press W in the middle of it** → off at a run with no hitch. **Turn, and press Space** → the standing jump, wound up first, then he stands. notes:
- [ ] **Run in a tight curve** → the run throughout: the shuffle is only for a body that stands. notes:
- [ ] **Judge the turn** → the size of the steps (two to every 80 degrees), how high the feet lift, how far the head and chest lead, the steps home at the end, and the slow turn under 40 degrees a second: what would you change? notes:

## 2e — Sitting down, sitting and getting up (added 2026-12-10)
Sit and stand with your sit key. A seated Gnome used to stand there breathing.
- [ ] **Stand still and sit** → his hips go back and down, the left arm reaching forward and the right back for the ground; as the seat lands his right hand comes down flat behind him and he rocks back onto it; then his left knee comes up with the left hand on it and his right leg slides out ahead. It reads as sitting at ease, leaning on one hand, not crouching, from the game's camera behind him. notes:
- [ ] **Stay seated half a minute** → he breathes and his head wanders, and every few seconds (one in every 1 to 3 loops of 3.2 s) he does something: a long look over his right shoulder, or a look up as at the sky. Each ends as he sat; nothing snaps where one begins or ends. notes:
- [ ] **Stand** → he pushes off the ground with his right hand and leans in over his knees, his feet come in under him, his hips come up over them into a squat and he pushes up; the arms come down last. About 1.2 s; his feet end where they stood before he sat. notes:
- [ ] **Stand in the middle of a look** → he gets up from where he is, with no snap back to the plain seat first. notes:
- [ ] **Sit, then press W** → he is off at a run at once; he does not get up on the spot while the body slides away. notes:
- [ ] **Sit and stand again inside a quarter of a second** → he straightens back up without going to the ground. notes:
- [ ] **Sit, and turn with the right-drag** → he is carried round where he sits (a seated turn has no steps of its own). notes:
- [ ] **Sit and do something that stands you** (a cast, taking a hit) → he gets up. notes:
- [ ] **Watch his thighs as he sits down and gets up** → the skin of each thigh turns smoothly with the leg; nothing twists or pops in a single frame. notes:
- [ ] **Watch his right hand while he sits** → it stays put on the ground as he breathes and looks round, never through the ground or his hip. notes:
- [ ] **Judge the seat and the two ways** → how he sits (the left knee up with the hand on it, the right leg out with the foot upright on its heel, leaning back on the right hand), how far back the hand is and how much he leans on it, the time each way takes (1.3 s down, 1.2 s up), the arms, and the two seated fidgets (which, how often): what would you change? notes:

## 2e2 — Crouching (added 2026-12-11)
- [ ] **Crouch standing still** → he goes down into a deep crouch: hips about half way to the ground and back over his heels, knees well bent and spread, leaning over them, head up, forearms low by the knees, the left foot a little ahead; he breathes. notes:
- [ ] **Move crouched** → a low scuttle at the crouch's speed, hips staying down, feet skimming the ground, knees over the feet, no sliding over the ground; it never breaks into the upright run, even with a speed buff. notes:
- [ ] **Turn with the right-drag while crouched** → he is carried round where he crouches (no turning steps). notes:
- [ ] **Stand up from the crouch, still and on the move** → he rises into the stand, or straight into the run when moving. notes:
- [ ] **Crouch on the run** → he drops into the scurry without a stop. notes:
- [ ] **Jump from the crouch** → the jump as standing, and he lands back in the crouch. notes:
- [ ] **Two seats: crouch, sit and feign death in view of a second player** → the second player sees the crouch and the scurry, the seat (sitting down, sat in at once for a player who comes into view seated) and, for a feign death, the death fall, all on the Gnome's own clips, never the squashed capsule. notes:
- [ ] **Judge the crouch** → how low, how far he leans, the arms, the scuttle's speed and step: what would you change? notes:

## 2e3 — Swimming (added 2026-12-11)
- [ ] **Wade into deep water and float still** → he treads water upright, chin at the surface: legs kicking in circles, hands sculling, head looking about; never the stand or the capsule. notes:
- [ ] **Swim ahead with no Swimming skill (1.75 m/s), then with a high skill** → the breaststroke, lying near flat with his head at the surface, the stroke slower at the low skill and quicker at the high; his hands and feet keep pace with the water (no sliding stroke). notes:
- [ ] **Look down and swim (dive), then look up and swim (rise)** → he tilts head down as he dives and head up as he rises, still stroking; level again when swimming level. notes:
- [ ] **Swim to one side** → he turns to face the way he swims. notes:
- [ ] **Back up in the water, straight and to one side** → he rolls onto his back and swims the backstroke head first the way he goes (toward the camera), both arms sweeping from past his head down to his thighs with a frog kick, like the forward stroke on his back; to one side his head leads that way. Looking up or down as he backs, his head (leading) comes up or goes down. notes:
- [ ] **Stop in the water** → he settles back into treading within a moment, no snap. notes:
- [ ] **Climb out onto the shore** → he stands up out of the swim into the stand or the run, upright, no tilt left over. notes:
- [ ] **Try to sit, and jump, in deep water** → he goes on swimming or treading (the server refuses the sit). notes:
- [ ] **Two seats: swim in view of a second player** → the second player sees the tread and the stroke on the Gnome's own model, tilted and turned as the swimmer's own screen shows it, never the capsule lying face down. notes:
- [ ] **Judge the swim** → the stroke (its size, its pace, the kick), how flat he lies and how deep, the backstroke (the arms' sweep, the kick, the glide, how fast it goes), the tread, the tilt into a dive: what would you change? notes:

## 2e5 — The combat stance (added 2026-12-12)
- [ ] **Target a mob and switch auto-attack on, standing** → he takes the combat stance: knees bent, the left foot ahead, the lead fist out at the chest and the rear fist up by his cheek, bouncing on his knees (12 mm since 2026-12-15, twice as deep as before); no looks round or shifts of weight. notes:
- [ ] **Swing from it, run, stop, turn on the spot** → swings play over the stance; the run is the ordinary run; stopping he is back in the stance; turning steps round and settles back into it. notes:
- [ ] **Switch auto-attack off** → back to the relaxed idle. notes:
- [ ] **Two seats: a second player fights in view** → their gnome takes the stance while it swings and drops it about six seconds after its last swing. notes:
- [ ] **Judge the stance** → how low, the fists, the bounce: what would you change? notes:

## 2e6 — Stepping into the blow (added 2026-12-13)
- [ ] **Swing from the combat stance a few times** → each blow, the back (right) heel peels up, the foot steps past the lead foot as the blow lands, the free arm is thrown back, and he hops back into the stance, both feet briefly off the ground. notes:
- [ ] **Keep auto-attack going for a minute** → the swings vary: the chop, a sideways hack, now and then a big two-handed overhead with a hop in; the off hand thrusts or throws an uppercut; nothing looks like the same blow over and over. The hand that is not striking keeps its guard up throughout (2026-12-15, the user: "dont completely drop the arm and keep the hand up"): it gives a little down and back as the blow lands and comes back up; it never drops to his side (the two-handed overhead uses both hands). notes:
- [ ] **Move off in the middle of a swing, and swing on the run** → the run takes over at once; on the run there is no step, only the swing. notes:
- [ ] **Two seats: a second player fights in view** → their gnome steps into its blows too (its swings are picked on your screen, so they need not match theirs). notes:
- [ ] **Judge it** → the step, the hop back, the overhead's hop: what would you change? notes:

## 2e7 — The hit reaction (added 2026-12-13)
- [ ] **Let a mob hit you, standing, auto-attack off** → each hit he flinches: the chest knocked back, the head snapping back and coming up slowly, the arms jerked out and gliding home; light hits alternate between two flinches. notes:
- [ ] **Let a mob hit you in the combat stance** → the hands come up to protect him: the lead forearm up in front of his face, or the elbows in with a crunch over them, then back to the fists-up stance; a hard hit brings both hands up by his face. notes:
- [ ] **Take a big hit (a tenth of your hit points or more)** → the hard flinch: knocked further, arms flung, a shake of the head after. notes:
- [ ] **Get hit while swinging, while casting, on the run, and dead** → mid-swing or mid-cast the arms keep doing that; on the run he flinches over the run; dead, nothing. notes:
- [ ] **Two seats: a second player gets hit in view** → their gnome flinches too, hard for a big hit. notes:
- [ ] **Judge it** → how big, how often (a mob's every swing flinches you): what would you change? notes:

## 2e8 — The bow shot (added 2026-12-14)
- [ ] **Equip a bow and arrows and auto-attack a mob** → each shot he turns well sideways, his left side to it (standing still, his hips and feet turn too, the hips at least 45 degrees, and he takes up the combat stance), raises the bow arm, brings the string hand up onto the arrow's line in front of him and draws it straight back along it to beside his ear, the elbow out level behind, and lets go; the string hand springs back fast for an instant, out beside his ear, then stops and drops down his side, never going round behind his head; the arrow flies as he lets go, not before he has drawn. notes:
- [ ] **Shoot while running** → only his upper body turns to the shot; the legs keep running. notes:
- [ ] **Shoot on the run and at a walk; use Aimed Shot** → the shot plays over the gait; the skill draws and looses too. notes:
- [ ] **Two seats: a second player shoots a bow in view from beyond melee reach** → their gnome draws and looses (a bow shot from within a few metres shows as a swing: the wire does not say which weapon). notes:
- [ ] **Judge it** → the draw, the hold, the release: what would you change? notes:

## 2e9 — Riding (added 2026-12-14)
Needs a build with mounts (the flying mounts of player flight) and this branch together: the animator's `set_riding` is told from the mount state at that merge. Until then the film `gnome_ride_v1.mp4` is the look.
- [ ] **Mount up and sit still** → he sits astride the saddle, hips down onto it, knees out over its sides, feet hanging in the stirrups at its sides, leaning a little forward with both hands low in front on the reins (not a mirror of each other); he breathes and sways a little with the mount, nothing frozen. notes:
- [ ] **Fly or ride forward** → he leans further in, hands lower; stopped, he sits up again, with no flicker between the two. notes:
- [ ] **Jump or sit while mounted** → nothing on foot plays; he stays astride. notes:
- [ ] **Swing a weapon or shoot a bow from the saddle** → the swing or the shot plays over his upper body; his legs stay astride. notes:
- [ ] **Get off the mount** → he stands. notes:
- [ ] **Two seats: a partner mounts in view** → their Gnome sits astride their mount as yours does. notes:

## 2e4 — Feet on slopes (added 2026-12-12)
- [ ] **Stand on a hillside, facing up it, then down it, then across it** → both feet on the ground, each lying along the slope: the uphill foot neither sunk into the hill nor the downhill one standing on air; across the hill the uphill leg bent more and the body sunk a little. notes:
- [ ] **Walk and run up, down and across a hill** → no foot sinks into the ground or treads air as the stride lands; no jolt in the body's height. notes:
- [ ] **Step from level ground onto a hill and back, and onto a crate or a deck** → the feet settle onto the new ground within a moment, no snap. notes:
- [ ] **Jump, sit and die on a hillside** → in the air and seated the legs are the clip's own; dead he lies as he fell (feet on slopes is only for a body on its feet). notes:
- [ ] **Two seats: a second player on a hillside in view** → the second player's feet are on the ground as yours are. notes:
- [ ] **Judge the feet** → how much the body sinks, how far a foot tips to lie on the slope: what would you change? notes:

## 2f — Dying (added 2026-12-10)
Die to a mob, or with the Test Panel's Trigger Death on a GM account.
- [ ] **Die standing** → a limp collapse (2026-12-15, on the user's "the way he falls to his butt first makes it look like he has control"): the knees go out from under him and he drops onto them, then pitches forward onto his chest with nothing catching him, folding at the hips, the head hanging; the arms hang limp (2026-12-15, on "the arms should fall to the ground"), are folded by the ground and never prop him up, then lie flat on it, the left out from his side and the right along it; the head bobs, the body bounces once and settles face down. Nothing sinks into the ground. notes:
- [ ] **Lie there until the respawn** → he lies still: no breathing, no looks, no steps if you turn the mouse. notes:
- [ ] **Respawn** → he is on his feet at the bind point. notes:
- [ ] **Die on the run** → the same collapse takes over from the run. notes:
- [ ] **Die seated** → he falls back from where he sits; he does not stand up first. notes:
- [ ] **A partner dies in front of you (two seats)** → their Gnome falls the same way on your screen and lies there; it is no longer tipped over stiff. It stands again when they respawn. notes:
- [ ] **Judge the death** → the fall onto the seat and then the back, how fast it is (0.7 s to the ground, 1.2 s in all), the way he lies (on his back, behind where he stood, next to his corpse's marker): what would you change? notes:

## 2g — Swinging (added 2026-12-10)
Fight a mob with auto-attack on (Q). The hands are empty: no weapon is drawn in them yet.
- [ ] **Swing standing** → each swing of the main hand, his right arm goes up beside his head and chops down in front of him as his chest turns into it; his head stays on the target; he swings from the combat stance, knees bent, and steps into the blow (2e5, 2e6). The swing starts as the attack goes out, so the damage number comes up about as the hand comes down. notes:
- [ ] **Swing on the run** (chase a mob, or run past one) → the legs go on running under the swing; the arm stays on its shoulder (nothing tears or stretches at the chest). notes:
- [ ] **Swing running sideways, walking (snared), and in the air (jump while fighting)** → the same swing over each. notes:
- [ ] **Two weapons** (a class and level that dual wields, a weapon in each hand) → the off hand's swing is a different one: a thrust with the left. When it comes before the main hand's swing is over, one runs into the other with no snap. notes:
- [ ] **A skill that strikes** (Kick, Backstab, any damage skill) → a swing of the main hand. With auto-attack off he takes up the combat stance for it (knees bent, a step into the blow) and holds it about 6 s before relaxing (2026-12-15). notes:
- [ ] **Sit, then attack** → he gets up swinging. notes:
- [ ] **A bow** → no swing (a bow's shot has no clip yet; the arrow effect is as before). notes:
- [ ] **Stand still and fight for a minute** → he does not look round between blows (the idle's looks wait until the fight is over). notes:
- [ ] **Die mid-swing** → the swing is dropped; the death plays. notes:
- [ ] **A partner fights in front of you (two seats)** → their Gnome swings as each of their hits or misses arrives; with two weapons you see both swings. A partner shooting a bow from range does not swing. notes:
- [ ] **Judge the swings** → the chop and the thrust, how long each is (0.7 and 0.6 s), that only the chest, head and arms take part (the legs and hips do not step into the blow): what would you change? notes:

## 2h — Casting (added 2026-12-10)
A caster with a spell that has a bar (Healing Light, Gate)
and an instant one; a Bard for the song row.
- [ ] **Cast a spell with a bar, standing** → as the bar starts both hands come up in front of his chest over a moment (not a snap) and work: each goes round a small circle of its own, not together and not as a mirror, the left a little higher; his chest curls a little and his head is down on his hands. He takes up the casting stance under it (2026-12-15, on the user's "the stance look realy rigid"): knees bent, the right foot set back and turned out, leaning into the spell, the knees giving a little with each breath. It goes on for as long as the bar runs, however long. notes:
- [ ] **Let it finish** → as the spell goes off he pushes his hands straight out from where they are, slowly and evenly, into a fan at chest height, below his chin, the wrists closer together than his shoulders: palms ahead, each hand's fingers spread out to its own side and a little up, the palms turning out on the way and not all at once, chest leaning back (the right a frame first); a controlled push, not a throw; he holds it a moment, then lowers his arms smoothly to his sides with no kick or flick; about 1.2 s; no arm through his chest. notes:
- [ ] **Let it finish at different moments** (cast several spells with bars of different lengths) → wherever his hands are on their circles when the spell goes off, they carry on round and flow into the push: no hand jumps or stops dead. notes:
- [ ] **Cast an instant spell** → the push alone, from his sides: the hands sweep up and out over a moment (not a snap), then home, with the casting stance under it. notes:
- [ ] **Let a spell go off, or break one off** → he holds the casting stance about half a second more, then eases back into his idle (or into the combat stance, with auto-attack on). notes:
- [ ] **Break a cast off** (move, press ESC, or get hit and interrupted) → the hands fall to his sides over a moment; no push. notes:
- [ ] **A fizzle on a spell with a bar** → the hands come up and fall again at once (the server ends the bar). An instant spell that fizzles has already shown its push: the fizzle is known only after it. notes:
- [ ] **Cast with an instant spell while running, walking and in the air** → the push is laid over the run, the walk and the jump; the legs carry on. notes:
- [ ] **Bard: sing a song on the move** → the hands work in front of him for the three seconds of the bar while he runs, then the push. (A song has no clip of its own yet.) notes:
- [ ] **Fight and cast** (auto-attack on, cast a spell with a bar) → a swing that comes due while the bar runs does not play (his hands are busy); the swings come back when the spell has gone or is broken off. notes:
- [ ] **Sit, then cast** → he gets up casting. notes:
- [ ] **Stand casting a long spell** → he does not look round while his hands are at work. notes:
- [ ] **Die mid-cast** → the cast is dropped; the death plays. notes:
- [ ] **A partner casts a spell with a bar in front of you (two seats)** → their Gnome's hands work while their bar runs over their head, and push as it lands; a cast they break off lets the hands fall. Their instant spells show no clip (known, above). notes:
- [ ] **Judge the cast** → where the hands are held (how high, how far out, how far apart), the circles (size, speed: one round in 1.2 s), the curl of the chest and the head, the push (how high, how hard, how long it is held out), that the legs and hips take no part, and whether a song should have this at all until it has its own clip: what would you change? notes:

Other players do not see you sit on this branch: they are told who is sitting by the pose
relay, which is on the swimming branch (`feat/swimming-air`). When the two meet, the relay
calls `RaceAnimator.set_seated` from `RemotePlayer._draw_pose` and the same clips play.

## 3 — Other players (two seats, both on this branch)
Run two copies from the editor (Debug, Customize Run Instances, two instances) and log a
second account in. A seat on the `fb88546` zip sees the old still model; that is expected.
- [ ] **Run past your partner** → on their screen your Gnome runs while you move and stands when you stop. notes:
- [ ] **Watch your partner's Gnome** → the same on your screen, and their feet keep pace with the ground. notes:
- [ ] **Walk out of view and back** → the Gnome is animated again when it reappears. notes:
- [ ] **Strafe and circle round your partner** → on their screen your legs run the way you go while your body faces where you look, as on your own. notes:
- [ ] **Stand and turn in front of your partner** → on their screen you step round as you turn and step your feet home when you stop, as on your own. notes:

## 4 — Regression: nearby behaviour unchanged
- [ ] **Zoom to first person** → your own model is hidden, as before. notes:
- [ ] **Target a Gnome, read its nameplate** → targeting and the nameplate are where they were. notes:
- [ ] **Look at a non-Gnome player** → still a capsule. notes:
- [ ] **Debug console after all of the above** → no red lines. notes:

## Notes / observations
-
