# Handoff: the sea's look (for a Fable session)

**Written 2026-12-15. Start only after two things:** Fable has finished the flying system (the
user: "we will do the Fable work after Fable is done making the flying system"), and the Opus
build of the sea (`docs/design/plan_coast_and_ocean_opus.md`, slice 1) is merged into the deploy
branch, so there is a sea to draw on. Check both before starting: `git log` on
`fix/xp-leveling-overflow` for the sea's merge, and the To-Do entry "A coastline and an ocean".

## What you are making

The design is `docs/design/coast_and_ocean.md` (read sections 3 and 4.3). The sea exists when
you start: a bay in the zone's south-west corner at level 0, its bed shaped by the terrain
author, swimming and air working in it, a plain flat surface over the bay and a plain flat
horizon plane out to the camera's far plane (7 km), both drawn with the existing water shader.
Your job is to make it look like the sea:

1. **The horizon.** The plane past the plate's edge should meet the sky with no seam: colour by
   distance into the fog, the sun's glint on it, no visible edge where the bay's per-cell surface
   meets the plane, and nothing of the plate's edge showing through (the ground stops at the
   plate; under the plane there is nothing).
2. **The swell.** A slow, broad motion of the surface, in the vertex shader only. At most 0.3 m
   in deep water and fading to nothing at the beach. Waves rolling in toward the shore read
   better than a bobbing sheet.
3. **Surf.** Foam where the water is shallow, breaking along the beach and washing up and back;
   white water against the rocky headlands. The river foam already does foam per pixel (spots
   from `ZoneWater.foam_spots`, noise streaked by the current); for the shore, drive it by depth
   (the shader already reads `depth_texture` for its shallow-to-deep colour and its shore fade).
4. **Colour by depth.** Clear and green-blue over the beach and the bay's shelf, darker over
   the bay floor, near black past the drop-off; it should read where the bottom falls away.
5. **At night** it follows the scene (dim, the moon's glint if there is one); under water the
   existing wash and the surface seen from below keep working.
6. **The ripples from a distance** (added 2026-12-16; the user, in play: "The water pattern is
   repetitive and looks tiled. please make this look better from a distance."; their screenshot
   is `../terrain_sample_renders/user_notes/water_ripples_look_tiled_2026_12_16.png`). The cause,
   read in the shader: `ripple_slope` is five fixed trains of sines (1.1 to 7.6 m long) at one
   strength everywhere, so the same crossing pattern repeats over the whole sea and its horizon
   plane; and nothing fades a train as it shrinks on screen, so from a few tens of metres out the
   short ones are under a pixel and alias into the bands toward the horizon, made sharper by the
   glossy surface (roughness 0.08). Two parts to the answer: fade each train by its size on screen
   (the world position's change per pixel, from the screen derivatives, against the train's
   length) and raise the roughness as the detail goes, so far water still glints, softly; and
   vary the ripples' strength and heading over tens to hundreds of metres (calm slicks, rougher
   patches) so no single pattern shows. Unlike items 1 to 5 this is every water's: the shader is
   shared, so the lakes and rivers get it too, with the river foam kept as approved. Show the
   user the far water from the shore, from a cliff and from the air.
   **Not yours any more: built by Opus on 2026-12-16** (the user: "Let's go ahead and fix the
   water now with Opus."; branch `feat/water-ripples`, session note
   `session_2026_12_16_water_ripples.md`), merged into the deploy branch and shipped in the zip
   `13d83f0` the same evening, so branch from the deploy tip. Its
   `ripple_slopes`, distance fade and roughness are what the swell, the horizon and the surf draw
   on: keep the fade working (a new pattern that shrinks on screen needs one too) and keep the
   seams away (bend things with gradient noise, not cubic value noise).

Stretch, only if the above is done and the user wants it: spray on the headlands, a wet sheen on
the sand at the waterline (ground paint is the author's, `_write_paint`; a shader sheen is
yours).

## Hard rules

- **Drawn only** (invariant L2 in `docs/reference/invariants.md`). The sea's level, depth and
  every rule about a body in the water are the server's (`world/water.rs`). Nothing you make is a
  physics body or changes where anything is.
- **The swell is capped at 0.3 m and fades to 0 at the shore.** The server's surface is flat. A
  bigger swell would let a swimmer's drawn head dip under where the server says it is out, or let
  a trough look like cover that is not (the exploit lens, row 6 of the design).
- **No z-fighting:** no two visible faces coplanar and overlapping (the rule in
  `scripts/zone/low_poly.gd`'s header). The bay's per-cell surface and the horizon plane must
  not overlap at the same height; `tools/check_zone_zfight.gd` must stay at zero.
- **Client only.** No server change, no wire change, no lockstep constant. If you find something
  that needs the server, stop and write it down for the user.
- **Minimize em-dashes and arrows** in comments and docs (the user's rule).

## Where things are

- `scripts/zone/zone_water.gd`: builds every surface (`_surface` for a lake, `_river_surface`,
  and the sea's surface and horizon plane that the Opus slice adds), the foam spots, the
  underwater wash (`camera_depth`, `UNDER_COLOR`), the night light for the underside.
- `assets/materials/water.gdshader`: `render_mode blend_mix, depth_draw_never, cull_disabled`;
  uniforms `shallow_color`, `deep_color`, `deep_at`, `shore_fade`, `ripple_height`,
  `flow_period`, the foam uniforms (`foam_spot`, `foam_shape`, `foam_count`, `foam_cover`,
  `foam_scale`, `foam_streak`), the underside (`under_window_color`, `under_mirror_color`,
  `under_light`). The sea may want its own material instance or its own shader; keep the lakes
  and rivers looking exactly as they do (the user approved the river foam: "good work").
- `scenes/world.tscn`: the environment (fog density 0.0004, sun scatter, aerial perspective);
  `scenes/player.tscn`: the camera's far plane, 7000.
- `data/zone_layout.gd`: `SEAS` (the sea's outline and level, map coordinates: map (x, z) is
  world (x, -z)), `water_level_over`.
- `docs/design/handoff_river_foam.md`: how the river foam was handed off and built; the same
  shape works here.

## How to work

- **A worktree of your own:** a branch `feat/sea-look` from the deploy tip, in a new client
  worktree (for example `F:\Projects\Project_Dawn-sealook`). Never switch the main checkouts'
  branch. After creating it, run `godot --headless --path . --import` before any check (a stale
  class cache hangs some checks), then delete the two `docs/schedule_visualizer/*.png.import`
  files the import makes.
- **Look before you call it done:** renders from `tools/shoot_zone.gd` (viewpoints the Opus slice
  adds: the beach, the headland, the bay from the barrow hills, the river mouth, under water), at
  noon, at dusk and at night, and a short film if the swell's motion needs judging
  (`tools/film_race_model.gd` on the `feat/gnome-animation` branch shows how the project films
  the engine, with `tools/blender/frames_to_mp4.py`). Put the renders where the
  user can open them and give clickable links (`../terrain_sample_renders/<folder>/<file>`, or a
  new folder beside it).
- **The user judges the look.** Show renders, take notes, change, show again. Do not ship.
- **Checks before handing back:** `tools/check_all.ps1` (all of them green), the water probes
  (`probe_river_foam.gd`, `probe_swimming.gd`, the sea probe the Opus slice adds),
  `check_zone_zfight.gd` at zero. A probe of your own if the swell has a rule worth holding (the
  cap and the fade to zero at the shore are).
- **Records when done:** a section in the day's session note, the To-Do entry's line for the
  look, and a short paragraph in `docs/design/coast_and_ocean.md` saying what was built.

## What is not yours

The sea's shape, depth and edge, fatigue, the Mere Outflow, the beach's scenery and the ground
paint are the Opus slices. Tides, boats, sea creatures and weather on the waves are later designs.
