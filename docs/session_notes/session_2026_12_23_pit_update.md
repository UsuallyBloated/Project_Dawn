# 2026-12-23: the pit update begun: the floating keep out, and a check that nothing hangs

Branch `feat/portal-pit` in both repos (client `e565b81`, worktree `F:\Projects\Project_Dawn-pit`; server
`126ccbe`, worktree `F:\Projects\server-pit`). Local: not pushed, merged or exported. It waits for Astra's
stone for the portal's pit (the week's allowance resets Saturday 12-26, 15:45) and ships with it.

## 1. Decided

- Sketch 3 of the mountain, the keep and the town is the design to build (user: "This is looking good.").
- Asked who builds it: Astra makes all that is seen, the houses by a tool of its own; Claude places it,
  makes it solid, moves the townsfolk, the arrival, the safe area and the signs, tests and ships.
- Three jobs that need no Astra done now, on a side branch (user: "Please proceed.").

## 2. The keep

It was built for the Anvil, a hill the valley does not have, and stood about 20 m up. It is gone from
`build_coldrun.py`, and with it its beacon, smoke and banner. Two lines of speech and the testers' README
no longer name it. The town was built again on the valley's ground: the walls, the market, the upper town
and the harbour came out byte for byte the same, so the builder still makes what is live.

## 3. `tools/check_held_up.gd`

Every solid built or planted must touch the ground, or something that is held itself. About 25 seconds.
What has no footing is asked of the physics engine what it touches; for what is still loose the drawn faces
round it are read too, since a tower's roof rests on a cornice with no solid, and Astra's great rocks have
their solids fitted inside the stone. The first run named 190 groups; with the drawn pieces read, 7, and
all 7 were true. `--plant` hangs three faults on the beach and stands one stack on the ground: the three
are found, the stack is not.

What it found beside the keep, all fixed:

- The ship on the stocks stood in the bay, 1.2 m over its bed: the shore had moved. It is on its hard
  again, its slipway running into the water.
- The fish hall's roof hung about 16 cm over its posts: a wall plate under the rafters.
- Four fallen stones hovered 10 to 16 cm over the grass: two name rooms set 0.2 m down.
- The sawmill had stood 1.3 m in the ground since the valley. Up on it, its log pile hung 13 cm: bedded in.

## 4. The Gnome

`race_model.gd` takes a `skin` colour for a model with no material of its own: a warm tan between the
cream and the deep tan of the race's page. Goes when the Gnome is painted.

## 5. Tests

30 client checks; server fmt, clippy, 594 unit and 226 world tests and the rest; 59 of 60 probes.
`probe_window_geometry.gd` fails the same on the deploy branch: the chat window's place is read from what is
saved on this machine, and it has moved since the fixture was recorded. Not touched. Pictures:
`F:\Projects\terrain_sample_renders\pit_update_2026_12_23`.

## 6. Next

After Saturday: Astra's stone for the pit, the ground, the placing, then one zip and one redeploy together
(minimum client 0.10.1). Then the mountain, the keep and the town.
