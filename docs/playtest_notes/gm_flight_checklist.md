# GM Flight Playtest Checklist — 2026-11-15

> **Triage 2026-12-12 (the door plan).** 3 open rows retired below, each with its reason. Every row still open is in `door_master_checklist.md` under the tag GF.n (n = the line here); fill that sheet, and Claude copies its marks back into this one.

Minecraft Creative-mode movement for a GM (docs/design/handoff_gm_flight.md): `/fly` lifts
the body, Space climbs, Shift descends, Ctrl doubles the speed, descending into the ground
lands. The server flies the body and clamps it; the client predicts it. **Needs the server
redeployed from `feat/gm-flight` (or its merge) AND a client built from the same branch**: on
the old client `/fly` does not exist, and on the old server the body flies alone until the
next Position snaps it back. GM account only (`grant_gm`); a plain account sees nothing.
**Since 2026-11-25 both halves are in the deploy branches:** the R720 (`9a7c3ba`) and the zip
`builds/ProjectDawn-alpha-ade04e1.zip` (since 2026-11-27, the review pass, section 9; `9d81945` before it had section 8's ease, `c4f5aa4` neither) are the pair to run this on.

| Thing | Value | Where |
|---|---|---|
| Default speed | 25 m/s (`/fly` with no number) | `DEFAULT_FLY_SPEED`, both sides |
| Speed range | 1 to 100 m/s (`/fly 50`) | `MIN_FLY_SPEED` / `MAX_FLY_SPEED` |
| Boost | Ctrl held: twice the speed | `FLY_BOOST` |
| Ceiling | 1,000 m | `FLY_CEILING` |
| Journal | `fly on` / `fly off` lines with `char_id`, speed and position; one `gm_actions` row (`command = 'fly'`) per toggle | `server.log`, `admin_report` |

Diagnostics: the HUD's "Flying N m/s" line at the top of the screen; `/loc` for the height;
`debug.log`; the journal's `fly on` / `fly off` lines.

## Setup
- [-] Server redeployed with the flight build (the boot line's `build=` is the branch's sha) notes: triage 2026-12-12: RETIRED, a setup row for a build long since live; the door master sheet's setup names the build.
- [-] Client built from the same branch; `/version` matches notes: triage 2026-12-12: RETIRED, a setup row for a build long since live; the door master sheet's setup names the build.
- [-] A GM account logged in (`GM account connected` in the journal); a second seat optional for section 6 notes: triage 2026-12-12: RETIRED, a setup row for a build long since live; the door master sheet's setup names the build.

## 1 — Taking off and steering
- [ ] **Type `/fly`** → "You take to the air (25 m/s). /fly off to land." in chat; "Flying 25 m/s" at the top of the screen; the body hangs where it was. notes:
- [ ] **Hold Space** → the body climbs smoothly, about 25 m in a second; no stutter, no snap back. notes:
- [ ] **WASD and the mouse** → the body flies where the camera points, level; turning in flight works as on foot. notes:
- [ ] **Hold Ctrl while flying forward** → about twice the speed; release, back to the speed set. notes:
- [ ] **Hold Shift** → the body descends. notes:
- [ ] **`/fly 100` in flight** → "You fly at 100 m/s."; the HUD line reads 100; the plate (4 km) crosses in about 40 s boosted. notes:
- [ ] **`/fly 0`, `/fly 500`, `/fly abc`** → refused in chat ("Flight speed must be between 1 and 100 m/s." or the usage line); nothing changes. notes:

## 2 — Where a flier is held
- [ ] **Fly down into a hillside while holding W (not Shift)** → the body slides along the ground's surface, never under it. notes:
- [ ] **Fly straight up for a minute at 100 m/s boosted** → stops at 1,000 m (`/loc` height); the world is small below. notes:
- [ ] **Fly at a mountain range at the plate's edge** → the body stops at the edge and cannot leave the plate. notes:

## 3 — Landing
- [ ] **Hold Shift until the body meets the ground** → "You stop flying."; the HUD line goes; walking works at once. notes:
- [ ] **`/fly off` at about 30 m up** → the body falls, lands, NO "You hit the ground hard" line, HP unchanged. notes:
- [ ] **Double-tap Space on foot** → takes off (as `/fly`); **double-tap Space in flight** → lands (falls harmlessly). notes:
- [ ] **Test Panel: Fly 10 / 25 / 50 / 100 and Land** → each as its command. notes:

## 4 — What flight ends
- [ ] **Fling 20 m while flying (Test Panel)** → flight ends, the body is flung and lands for the fling's damage (45% of max HP). notes:
- [ ] **Accept a resurrection or respawn while the flight ended elsewhere** (optional) → every server move of the body (a respawn, a port, a summon) arrives as a Teleport and lands you on foot; nothing is left flying. notes:
- [ ] **Trigger Death while flying (Test Panel)** → the body dies on the ground below; flight ends; `/fly` while dead is refused; the respawn is on foot. notes:
- [ ] **Log out (`/camp` on the ground, or Quit) at 40 m up, log back in** → standing on the ground under where you were, unhurt, on foot. notes:

## 5 — Mobs and fighting
- [ ] **Let a mob attack you, then `/fly` and hover beside it** → it drops you at takeoff (walks home or turns on someone else) and never swings at you in the air. notes:
- [ ] **Fly low over a camp of idle mobs** → none notice you. notes:
- [ ] **Q (auto-attack), a spell gem, a skill, while flying** → each refused locally with "You cannot do that while flying."; nothing spent; no `Attack rejected` or `cast rejected` line in the journal (the client refused first). notes:
- [ ] **Land beside the camp** → the mobs notice you as usual. notes:

## 6 — A second seat (optional)
- [ ] **The partner watches the GM take off and fly past** → they see the body rise and fly, drawn in the air, no sliding on the ground. notes:
- [ ] **The partner, a plain account, types `/fly`** → "Flight is not available."; nothing in the journal, no `gm_actions` row for them. notes:

## 7 — Regression: on foot, nothing changed
- [ ] **Run, jump, crouch, sit, autorun on foot** → as before. notes:
- [ ] **Walk off a ledge on foot** → the ordinary fall and its damage. notes:
- [ ] **`admin_report`** → one `fly` row per toggle of the sitting, `speed=N` or `off`, none for the plain account. notes:

## 8 — The ease (added 2026-11-26, the zip `9d81945`)
- [ ] **Take off and press W from a hover** → the body gathers speed over about a quarter of a second, no jolt to full speed. notes:
- [ ] **Release every key at 25 m/s, then at 100 m/s** → the body glides to rest (about 2 m at 25, about 7 m at 100, 13 m boosted), never a dead stop and never a slide back afterwards. notes:
- [ ] **Turn hard with A or D, and reverse with S at speed** → the body curves through the change instead of snapping to the new heading. notes:
- [ ] **Press and release Ctrl at speed** → the boost comes in and falls away smoothly. notes:
- [ ] **Fly low and fast past trees and along a hillside, the camera behind** → the world slides past without judder, on a monitor above 60 Hz too. notes:
- [ ] **Fly a minute of mixed flying, then check the journal and `debug.log`** → no rubber-banding seen; nothing new in either. notes:

## 9 — The review pass (added 2026-11-27, the zip `ade04e1`)
- [ ] **Test Panel open: click Fly 100 m/s, hold W to full speed, and click Fly 10 m/s without letting go of W** → the body slows to the new speed in about a quarter of a second and flies on; it is never pulled backwards. Then Fly 100 m/s again with W held: it gathers speed smoothly. notes:
- [ ] **Fly low at 100 m/s straight into the foot of the mountains (or any steep hillside), let go once the body has ridden up the face, and type `/loc`** → the body follows the ground up with its feet on it, and when it stops it stays where it is: no drop of several metres a moment later, and `/loc` reads the same height before and after. notes:
- [ ] **In flight, open the chat line and type `wasd` and a space, then close it** → the letters go to the chat line, the body glides to rest and does not climb; flight keys work again once the line is closed. notes:

## 10 — The plate's edge (added 2026-11-30; needs the R720 on `e3d0407` or later, live there since 22:23 UTC that day)
The server half works on any zip. The body's own half is in a zip from client `e34f5df` or
later: on `05ccfdd` the body may be seen stepping out at the edge and snapping back, which is
the server holding it.
- [ ] **Fly to any edge of the map, come down onto the mountain top there, `/fly off`, and run straight at the edge** → the body stops at the edge and stays standing on the mountain; no fall, no "You hit the ground" line. notes:
- [ ] **Still on foot at the edge, run at it at an angle** → the body slides along the edge and never past it. notes:
- [ ] **`/loc` while pressed against the edge** → one of the first two numbers reads 2000.0 or -2000.0, never more. notes:
- [ ] **Fly to the edge high above the mountains, `/fly off` there, and hold W outward all the way down** → the body comes down at the edge, on the mountain, unhurt (the drop from `/fly off` costs nothing); it does not land on flat ground below the map. notes:
- [ ] **The journal for the sitting** → no `fall damage` line from the edge runs and no death; `/fly` again lifts you away from the edge. notes:

## 11 — The camera at speed (added 2026-12-01; needs a zip built after that day's fix)
On `fb88546` and earlier the camera's arm hit the flier's own body from about 42 m/s up: the
view jittered and the model flickered at 50 m/s and above.
- [ ] **Fly forward at 50 m/s for ten seconds** (Test Panel's Fly 50, or `/fly 50`) → the camera keeps its distance behind the body the whole way; no jitter, the model does not flicker. notes:
- [ ] **The same at 100 m/s, then holding Ctrl at 100 m/s** → the same: steady camera, steady model. notes:
- [ ] **Land beside a building in town and back up to its wall** → the camera still comes in at the wall and does not look through it (the arm still feels what is really there). notes:

## Notes / observations
-
