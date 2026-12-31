# 2026-12-30: the graphics quality setting and the mist

User, on four calls from the lighting research: "1. Fog in the game: Yes! looks pretty cool 2. Yes
[the graphics card in `debug.log`] 3. Ill follow your recommendation [keep the Filmic picture] 4.
Keep it the same [the town's shade by day]. Go ahead with the graphics quality setting."

Built on `feat/graphics-quality` (client only; worktree `F:\Projects\Project_Dawn-quality`), from
`b39fa42`. Local: not merged, pushed or exported until the user has seen the pictures. No server,
wire, collision or minimum client change.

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

## At the merge
The planner's detail, the Trello board and `door_must_play_checklist.md`'s "Landed since the cut" take
their line then. No must-play row asks about light; the one that asks for three frame rates and the
graphics card's name is played before this ships, and the name can be read in `debug.log` from then on.
