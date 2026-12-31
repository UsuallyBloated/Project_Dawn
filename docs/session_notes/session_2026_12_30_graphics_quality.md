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
the first thing `tools/probe_graphics_quality.gd` asks, over some 15,000 drawn things.

