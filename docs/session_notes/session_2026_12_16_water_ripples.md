# Session 2026-12-16: water ripples that never repeat

The user, in play on the coast build, with a screenshot (kept at
`F:\Projects\terrain_sample_renders\user_notes\water_ripples_look_tiled_2026_12_16.png`): "The
water pattern is repetitive and looks tiled. please make this look better from a distance." First
recorded as item 6 of Fable's sea-look handoff; then, the same day: "Let's go ahead and fix the
water now with Opus", and, mid-build, "maybe research how artists online have solved this issue
in the past."

Built on `feat/water-ripples` (client worktree `F:\Projects\Project_Dawn-water`, from the deploy
tip `e224154`), client `f9e6667`; merged, pushed and exported the same evening (client
`13d83f0`, the zip `13d83f0`; "Shipped" below). One file:
`assets/materials/water.gdshader`. Drawn only: nothing on the server, the wire or any lockstep
constant.

## The cause

The ripples were five fixed sine trains (1.1 to 7.6 m long) at one strength on every water, the
sea and its horizon plane included, and nothing faded them with distance. So one crossing pattern
ran unbroken across the whole sea (from above it read as a woven lattice), and from a few tens of
metres out the shorter trains were under a pixel and aliased into bands toward the horizon, made
sharper by the glossy surface (roughness 0.08).

## What exists now

- **Eight trains, 0.6 to 8.8 m**, each about 1.47 times the next so no two keep in step, running
  with the wind (the uniform `wind`): the three longer ones within about 20 degrees of it, the
  short chop out to 85; speeds from the deep-water dispersion relation in a slow world (as
  before).
- **A warp that bends the crests**: gradient noise, quintic blend, up to about 3.5 m over 55 m.
- **Patches**: each longer train strong in places of its own (three fields, 125, 160 and 203 m
  across), so
  which one leads changes from one stretch of water to the next; the short chop gathers in
  patches about 38 m across that drift with the wind at 1.2 m/s, calm water between.
- **The distance fade**: each train fades by how many radians of it one pixel spans (the world
  position's screen derivatives against the train's heading), from 0.6 to 1.9 radians a pixel,
  so it is gone before it could draw as bands. The patch fields fade to their averages before
  they could speckle.
- **Lost detail becomes roughness**: the slope variance the fade removes is added to the GGX
  alpha squared, so far water is smooth with a soft glint instead of a mirror (0.08 where every
  ripple is drawn, about 0.2 to 0.3 where none is, by the patches).
- The foam is unchanged (its value noise is the same function, renamed `water_noise`); the
  underside's window still shakes with the ripples.
- New uniforms, all with the values above as defaults: `ripple_roughness`, `ripple_fade_start`,
  `ripple_fade_end`, `lost_ripple_roughness`, `wind`, `gust_speed`, `patch_size`,
  `strength_size`, `calm_strength`, `rough_strength`, `bend`, `bend_size`.

## Found on the way

The first version bent the crests with value noise blended with the cubic, as the foam's noise
is. Every crest kinked where it crossed a line of that noise's grid (the noise's slope has a
crease there), and the kinks lined up into long straight seams across the water, visible from
30 m up. Found by rendering with each part switched off in turn (the distance fade off: still
there; the warp off: gone). Gradient noise with the quintic blend has no crease, and the seams
went.

## The research (the user asked for it)

What others do agrees with the build:

- Unity's Shader Graph "Production Ready Water" sample breaks up the repetition of the ripples
  with two sets of scrolling normals at different scales, and fades the ripples out at a distance,
  to hide the tiling and to give the lake a mirror finish far off (as the search summarised the
  page; not read in full).
  https://docs.unity3d.com/Packages/com.unity.shadergraph@17.1/manual/Shader-Graph-Sample-Production-Ready-Water.html
- Mark Finch, "Effective Water Simulation from Physical Models" (GPU Gems, chapter 1), the
  classic sum-of-sines water: "we begin with a constant vector that is roughly the wind direction.
  We then choose randomly from directions within a constant angle of the wind direction";
  wavelengths "between half and double" a median; "about 15 waves of varying frequency and
  orientation" in its texture, because otherwise "patterns are more prone to form"; and "to
  prevent aliasing artifacts, we automatically filter out waves for which the sampling frequency
  of the mesh is insufficient".
  https://developer.nvidia.com/gpugems/gpugems/part-i-natural-effects/chapter-1-effective-water-simulation-physical-models
- Inigo Quilez, "Band-limiting": a procedural cosine is filtered by how much of its phase one
  pixel covers (`fwidth`), the cheap form being `cos(x) * smoothstep(2pi, 0, w)`; "all that
  matters is that we attenuate things that oscillate more than once per pixel".
  https://iquilezles.org/articles/bandlimiting/
- Michael Toksvig, "Mipmapping Normal Maps" (NVIDIA): when normal detail is averaged away, the
  variance it carried should become roughness, or the highlight goes wrong at a distance.
  https://developer.download.nvidia.com/whitepapers/2006/Mipmapping_Normal_Maps.pdf

Where ours differs: most games draw ripples from normal-map textures, whose mipmaps do the
distance filtering by themselves. Ours has no texture (every client draws the same water from the
same sums), so the fade is done by hand per wave, as Quilez does for procedural patterns, and the
variance each wave loses is known exactly, so Toksvig's roughness needs no estimate.

## Renders

`F:\Projects\terrain_sample_renders\water_ripples\`: `before\` and `after_v2\` (ten views each at
12:00 and 17:00: the bay from 30 m up, from 6 m on the water, the beach, the beach east, from the
barrow hills, the open sea, the overview, the river mouth, Scar Tarn, the Town Mere);
`compare\` (before on top, after below, five views); `after_v1\` (the version with the seams).

## Tests and checks

On the branch, against the deploy server checkout: all 26 client checks pass
(`check_zone_zfight.gd` at zero among them); the water probes pass (`probe_river_foam.gd` and
`probe_sea.gd` with no failure, `probe_swimming.gd` 22 of 22, `probe_breath_bar.gd` 27 of 27). No
check can see a shader's look (the headless renderer draws nothing), so the renders are the
evidence: both sets ran with no shader error in their logs.

## Shipped (2026-12-16, evening)

The user, on the renders: "yes, merge it and export the zip".

- **The deploy branch's records merged into `feat/water-ripples`** (`b305dce`, a clean merge:
  the side branch differs from the deploy branch in the shader alone), then the testers' row 28j
  (`13d83f0`), then the deploy branch fast-forwarded to it and pushed by name: client `13d83f0`.
  The push carried the Gnome session's records (`2527f15`) and this session's (`1106d04`) with it.
- **Verified on the deploy checkout:** all 26 client checks against `F:\Projects\server`.
- **The export** from the main checkout (clean and pushed), `--export-release`, `[BuildStamp]
  stamped 13d83f0 (2026-12-17T03:57:54)`, no error or warning in the log. The `debug.log` header
  reads `Build 13d83f0 | branch fix/xp-leveling-overflow | exported 2026-12-17T03:57:54 UTC |
  gdext 76602e72 (4557312 bytes)`. The DLL is unchanged.
- **The zip** `builds/ProjectDawn-alpha-13d83f0.zip` (43,161,760 bytes: the exe, the console
  exe, the DLL, the README and the checklist), built with Python's zipfile. Unpacked, a 300-frame
  headless boot exits 0 with no error, and `check_wire_layer`, `check_water_lockstep`,
  `probe_sea` and `probe_river_foam` pass from inside it.
- **Client only:** no redeploy, and the minimum client stays 0.7.0, so the `25ada02` zip still
  logs in (with the old ripples).
- **The rows:** the testers' checklist row 28j, and `coast_and_ocean_checklist.md` section 9
  (the far water, the water up close, the lakes and rivers, the surface from below, the frame
  rate).

## Left

- The playtest: `coast_and_ocean_checklist.md` section 9, and the testers' row 28j.
- Not timed: the new ripples do more work per pixel than the old (eight trains in place of five,
  plus the noise for the warp and the patches); no frame time was measured, so the sheet asks
  for one by eye.
- Fable's sea-look slice (the horizon, the swell, the surf) starts from this shader; its item 6
  is this work.
- Not done: the motion has not been filmed (the drift of the patches and the ripples is only seen
  in game or in a film).
- Done: the side branch `feat/water-ripples` (never pushed) and its worktree
  `F:\Projects\Project_Dawn-water` were removed the same evening, fully merged (user: "yes, push
  it and remove the branch"), so the worktree path above is history.
- `feat/public-hosting` merges the deploy branch in again (its convention).
- Done the same night (user: "add a .gdignore to docs so the images stay out", then "yes, move
  the logo and add the gdignore"): every build had packed about 0.7 MB from `docs/` (the planner
  visualizer's two PNGs and its three JSON files, `schedule.json` with the whole plan among
  them), the coast's `25ada02` and `13d83f0` included. `docs/.gdignore` (empty, as in
  `tools/art_board/`) now keeps Godot from importing or packing anything there. The exe's icon
  was the one game file in `docs/`: the export preset names it by id (`uid://beefcr5ykpgh1`),
  so `PD_Logo_discord_icon.png` moved to `assets/ui/` with its `.import` file and was reimported
  under the same id. A throwaway export: nothing from `docs/` in the pack, 715,584 bytes smaller,
  and the `.rsrc` sections (icon and version info) of both exes byte-identical to the `13d83f0`
  build's. `tools/check_invariants.gd` still reads `docs/reference/invariants.md` (a plain file
  read, which the `.gdignore` does not stop).
