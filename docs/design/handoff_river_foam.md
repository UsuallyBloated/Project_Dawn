# Handoff: foam on the Coldrun (2026-12-09)

For a fresh session. The user asked for this plan to pass on ("Please write the plan for 2 and
i will pass it to a Fable session"). Item 2 of the terrain list: foam where the river's chute
lands and where the river meets the mere. **Client only, drawn only.** Nothing on the server,
the wire or in any lockstep check changes.

## Read first

- `CLAUDE.md` in the main checkout (`F:\Projects\Project_Dawn`): its rules apply. Plain
  punctuation (few em-dashes, no arrows), do the research and never fabricate, say before
  doing, stage files by name, never push, merge, export or deploy (the user, 2026-12-01: "we
  arent done yet").
- `docs/design/rivers_and_currents.md`, sections 3.8 and 9 (what the river is and what was
  built).
- The memory note on z-fighting: no two visible faces coplanar and overlapping. This plan adds
  no geometry, so it cannot z-fight; keep it that way.

## Where to work

The river lives on `feat/swimming-air`. Another session is working on that branch in
`F:\Projects\Project_Dawn-terrain` at the same time (standing on scenery: `player.gd`, the
obstacle scripts), so **do not edit that worktree**. Make your own:

```
git -C F:\Projects\Project_Dawn-terrain worktree add F:\Projects\Project_Dawn-foam -b feat/river-foam feat/swimming-air
copy F:\Projects\Project_Dawn-terrain\addons\gdext_net\gdext_net.dll F:\Projects\Project_Dawn-foam\addons\gdext_net\
"F:\GODOT Engine\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64_console.exe" --headless --path F:\Projects\Project_Dawn-foam --import
```

The DLL is gitignored and built for the unshipped wire `PD_W0033`, so it has to be copied; the
import fills a fresh worktree's `.godot` cache. Run every client check against the server
worktree that carries the river: `.\tools\check_all.ps1 -ServerRoot F:\Projects\server-terrain`
(from PowerShell, in your worktree). Do not touch `F:\Projects\server-terrain`.

The other session merges `feat/river-foam` back into `feat/swimming-air` when you are done;
just commit on your branch and say so.

## What exists

- **Data.** `ZoneLayout.RIVERS` (`data/zone_layout.gd`): the Coldrun, nine points in MAP
  coordinates, each `{at, level, speed}`, width 24. `ZoneLayout.river_at(river, p)` gives the
  nearest stretch within reach: `level`, `speed`, `along` (map unit vector), `off` (metres from
  the line), `half`. It does not give the segment index; add a small helper if you need it.
  `ZoneLayout.to_world_xz` / `to_map_xz` convert (world z = minus map y). The river ends in
  `Coldrun Mere` (an entry of `ZoneLayout.WATERS`, level 22.5).
- **The chute** is the segment from point 6 (map (1240, 692), level 26.6) to point 7 (map
  (1213, 704), level 23.4): a grade of about 0.11, the only one past the author's
  `RIVER_STEEP_GRADE` (0.1, `tools/author_terrain.gd`). Point 7 is the pool at its foot. The
  mouth is the last point, map (1180, 718), level 22.5.
- **The surfaces.** `scripts/zone/zone_water.gd`: `_surface` builds each lake as level cell
  quads (UV = world x/z, no UV2); `_river_surface` builds the river as sloped cell quads with
  UV2 = the current at each corner as a world x/z vector. Lake cells inside a river's reach
  are skipped, so near the mouth the river's mesh is the only surface.
- **The shader.** `assets/materials/water.gdshader`: depth-based colour and clearness, ripples
  as sums of sines on the world position (no texture, so every client draws the same water),
  the river's ripples advected along `flow` with two phases blended (`flow_period` 3 s), and
  the underside for a camera below the surface.

## The plan

1. **A foam weight per vertex, derived, not authored.** In `_river_surface`, give each corner
   a foam weight from 0 to 1 and pass it in `ARRAY_COLOR` (red channel; write the colour array
   on every surface, lakes too, with 0 for no foam). Derive it from the river data alone, so
   there is no new data and nothing to keep in lockstep:
   - **The foot of a steep reach:** for each segment whose grade (level drop over length) is
     past 0.1, foam strongest at its lower end and fading over about 20 m downstream (into the
     pool) and a few metres upstream (the lip of the drop).
   - **The mouth:** fading from the last point over about 15 m into the mere. Those cells are
     the river's (they are in its reach); check in a render whether the lake cells just past
     the reach need a weight too, and if so give `_surface` the same falloff from the mouth.
   - Scale by the current there (more foam in faster water), and fade it toward the banks a
     little less than the current does, so the edges of the pool show some.
   Put the distances in named constants at the top of `zone_water.gd`.
   **Trap to check, not assume:** what `COLOR` reads in a Godot 4.4 spatial shader when the
   mesh has no colour array. If it reads as white, any surface without the array would be all
   foam. Writing the array on every surface makes the question moot; say in a comment which
   you found.
2. **The shader draws it.** In the front-facing branch, read the weight (a `varying float foam`
   set from `COLOR.r` in `vertex()`), break it up with a pattern of the same kind as the
   ripples (sums of sines or a cheap hash on the world position, advected along `flow` with
   the same two phases so the foam drifts downstream with the ripples), and mix the albedo
   toward an off-white foam colour where the pattern passes a threshold set by the weight.
   Foam is opaque-ish (raise `ALPHA`) and rough (raise `ROUGHNESS`). Keep it lit by the scene
   (albedo, not emission), so it darkens at night. Uniforms for the colour and strength, with
   comments. Optionally, a faint lightening of the underside where there is foam; skip it if it
   adds risk.
3. **No particles, no extra meshes.** Spray particles would differ per client and add
   geometry; leave them out and flag it as a possible later step.

## Checking it

- **A probe**, `tools/probe_river_foam.gd`, on the same footing as `tools/probe_river.gd`
  (read it first): build `ZoneWater` and read the surfaces' meshes. Checks: every surface has a
  colour array; the foam weight is high (say over 0.5) at the vertices nearest the chute's foot
  and the mouth; it is 0 on Scar Tarn, on Coldrun Mere away from the mouth, and in the calm
  reaches upstream (say at points 2 to 4); it is never outside 0 to 1. Plant a fault (the
  weight forced to 0, or to 1 everywhere) and see the probe fail, then restore.
- **The checks:** `check_all.ps1 -ServerRoot F:\Projects\server-terrain` (23 checks, among
  them `check_zone_zfight.gd` and `check_zone_scenery.gd`), and every probe (`tools/probe_*.gd`,
  38 today), all green.
- **Renders** with `tools/shoot_zone.gd` (a window, not headless), into
  `F:\Projects\terrain_sample_renders\river_foam_v1`, at hour 15 and at hour 23, from the
  viewpoints the river's renders used:
  `"1250,6,-670:1185,22,-722"` (the chute into the mere),
  `"1420,110,-560:1330,24,-690"` (from above), and one close to the mouth, for example
  `"1205,4,-690:1180,22,-722"`. Eye heights are metres above the ground; look-at heights are
  absolute. Look at every picture before sending it: no foam on the lakes, no foam glowing at
  night, nothing that looks like a hard square edge at a cell boundary. Send them to the user
  (SendUserFile) and say which numbers are yours to change.

## Records

- **On your branch:** two rows in `docs/playtest_notes/terrain_and_swimming_checklist.md`
  section 9 (foam at the chute's foot and at the mouth, seen from the bank and by day and
  night; nothing on the lakes), in the file's `- [ ] **action** → expected result. notes:`
  form; the probe in `docs/reference/commands.md` beside `probe_river.gd`.
- **In the main checkout**, one short paragraph appended to the terrain To-Do entry ("More
  interesting terrain") in `CLAUDE.md` naming the commit, and a session note
  (`docs/session_notes/session_2026_12_09_river_foam.md` or the day you do it, plus its row in
  `docs/session_notes/README.md`). Stage files by name. Never stage
  `docs/playtest_notes/town_rebuild_checklist.md` (the user is filling it in) or any `.mp4` in
  the root (another session's).
- Commit lines end with `Co-Authored-By:` and the attribution your session is given.

## Not in this

The server, the wire, the river's data or shape, the current, any lake's level. If foam seems
to need any of those, stop and ask the user.
