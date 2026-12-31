# 2026-12-30: the graphics quality setting and the mist

User, on four calls from the lighting research: "1. Fog in the game: Yes! looks pretty cool 2. Yes
[the graphics card in `debug.log`] 3. Ill follow your recommendation [keep the Filmic picture] 4.
Keep it the same [the town's shade by day]. Go ahead with the graphics quality setting."

Built on `feat/graphics-quality` (client only; worktree `F:\Projects\Project_Dawn-quality`), from
`b39fa42`. No server, wire, collision or minimum client change. The pictures were shown the same
night; what follows up to "2026-12-31" is the build as it was then.

## What was built
- **Options, Graphics, Quality: Low, Medium, High** (`scripts/graphics_quality.gd` has the levels,
  `scripts/zone/zone_light.gd` puts one on the zone at load and at Apply, `GameSettings` keeps the
  choice). A player starts at Medium, or at Low on a chip built into the processor.
- **Mist** (`scripts/zone/zone_mist.gd`, `assets/materials/mist.gdshader`): thick at dawn and by
  night, a thin haze by noon, lying on the ground and the water and lit by lamps and sunbeams.
- **The graphics card in `debug.log`**, on the third line, beside the build; the level when the zone
  loads and when it changes.
- **The water mirrors the sky by its own sums** (`water.gdshader`, `sky_gradient.gdshaderinc`), so it
  looks the same at every level.
- `quality=` on `shoot_zone.gd` and `bench_zone.gd` (and `hour=` on the second).

What each level is, what High needed beyond two switches, the engine's habits found on the way and
the timings are in `docs/design/lighting_research.md`, section 12.

## The rule it is held to
A level changes how light and shade are worked out, never what can be seen: no level thins the mist
or draws less, or a player could turn the setting down to see somebody hidden from others. That is
the first thing `tools/probe_graphics_quality.gd` asks, over some 15,000 drawn things, and rule L5 in
`docs/reference/invariants.md`.

## Found on the way
- **The sun shines through hills, and why** (very likely the user's report of 2026-12-12). A soft
  shadow edge has been on since April, and Godot 4.4 blurs a shadow without end where what casts it
  stands near the start of the sun's shadow range. Mornings and evenings no hill, mountain or tall
  house shades the ground in front of you. Not changed: with the edge off the shade is right and a
  weak chip gains 3 to 7 ms, but every shadow's edge turns sharp, so the user decides. Low already
  has it off. Pictures: `5_the_sun_through_the_hills.jpg`; the engine's line: section 12.
- **In winter the street lamps and night vision come two hours after dark.** Both go by the hour (from
  19:00); the sun sets at about 17:15 since the sky got its seasons. Not changed.
- For a race that sees in the dark, a lamp-lit room burns nearly white at night, at every level: night
  vision brightens lit rooms too. Not changed.

## Checked
- All 36 checks, all 66 probes (two failed at first: the window fixture lacked the new row, and the new
  probe read a log that probes running beside it write too; both fixed and run again).
- 38 planted faults, each caught. One was missed at first: a script error ends a part of a probe
  without a word, so each part now says when it has come to its end.
- A scratch export (not for sending): it starts, names the card in `debug.log`, draws High from inside
  the pack, and passes the probe from inside.
- Both graphics cards timed; the built-in one only when nothing else was running.
- Not seen in play: nobody has walked the zone with it. Creatures were stood in the mist and in rooms at
  High for the pictures, and looked right.

## Pictures
`F:\Projects\terrain_sample_renders\graphics_quality_2026_12_30`: the mist before and after, the mist by
the hour, the three levels by day and by night, and the sun through the hills.

## 2026-12-31: three answers, a review, and the merge
User: "1. merge and push it. 2. yes [sharp sun shadows at Medium and High] 3. yes, i think so [the
street lamps and night vision when it gets dark, not at 19:00]."

**The two asked for.** The sun has no width at any level, so a hill, a mountain or a row of tall houses
shades the ground again (very likely the user's "sun shining through the world" of 12-12). Lamps, lit
windows, boats' lanterns, night vision and the moon on the HUD's clock go by how dark the painted sky
is, so by the season: at midwinter from about half past four, at midsummer from about half past seven.

**A review before the merge** (eight read-only readers over the branch; 21 findings, each read in the
source or measured before anything was changed). All but one was this branch's own and not live; the
season's date is older, and hurt nobody while the lamps and night vision went by the hour:
- **High was not fair.** Against Medium, measured in the same views, the alley behind the market had a
  fiftieth of the light at eight in the morning and the market two fifths, and open ground by night
  nearly three times as much. The pictures had not shown it: none of them stood in an alley. High now
  asks the engine for half of what fills a shadow by day and a tenth by night and lays the rest evenly on
  everything, as Medium does with all of it. In thirteen places at four hours it now has two thirds to all of
  Medium's light by day, and about the same as Medium from dusk to dawn.
- **The mist was not the same for everybody:** thinner at Low (bigger cells), drifting by each machine's
  own running time (one player's gap was another's bank), and changing at a stroke at noon in winter. One
  set of cells, the game's clock, and a change from ten to two.
- **The season came from the computer's own date.** A game year is five real days: with lamps and night
  vision going by the sun, a player could have had nearly three more hours of evening light by setting
  the date two days on. It is counted from the server's time now, which the login already carried: no
  wire change.
- The moon lit the mist inside closed rooms; trees and rocks took part in the light thrown back by where
  they stand from the middle of the zone; a room's lamp lit the mist a moment before its wall held it.
- The probe did not ask about any of these. It does now, and `tools/compare_quality.gd` measures how
  bright the same view is at each level, which only a graphics card can say.

**A second, smaller look** at those fixes (three readers, 21 findings) found nothing wrong in play that is
new. It sharpened four checks that could not have failed and the measuring tool (it settled by the frame,
so a fast card would have photographed Low with Medium's lamps), and corrected words, the date in a
playtest row among them. Three small things it found are older than this branch and stand: "Left as it
is" in the design note.

**What that changes in the pictures approved on the 30th:** High is a little lighter in deep shade by day,
and as dark as Medium in the open by night. Low and Medium are as they were, but for the crisp shadows.

**Checked on the final code:** all 36 checks and all 67 probes; 93 planted faults, each caught (one was
missed at first, a crag set down by hand). Not timed again on the RX 7800 XT, which was in
use: the built-in chip gives High's even light 5 to 9 ms and Low's finer mist 2 to 3.

**Left, small:** `docs/design/lighting_research.md`, "Left as it is". The server's comment on
`NIGHT_START_HOUR` still speaks of a pair with the client's sky, to be put right with its next change.
Its night animals keep 21:00 to 05:00 all year, whatever the season; the user can say if they should
follow the dark too.
