# Session 2026-12-19: the harbour pieces in the game

The first step of the next group of art (`docs/design/world_art_list.md`): pieces 5 to 9, finished by
Astra on 12-18, drawn in the game. Built on `feat/harbour-pieces` (worktree
`F:\Projects\Project_Dawn-pieces`), local: not merged, pushed or exported.
Sheet: `harbour_pieces_checklist.md` (14 rows). Pictures: `F:\Projects\terrain_sample_renders\harbour_pieces\`.

## Client only after all

The plan said these are solid, so a zip and a server redeploy together. They are not a server change:
Astra built each piece to the size of the box it replaces, so **the old box still stops a body and the
new model is drawn in its place**. The zone's obstacle file is the same bytes as before (48,614 prisms,
`46988ea7fbea`). No redeploy, no minimum client raise.

## What exists

- **A stand-in, on both builders.** `drawn_as(piece, where)` in `tools/blender/town_kit.py` (Coldrun)
  and `stand_in` / `stand_in_end` in `scripts/zone/low_poly.gd` (everything built by code): the solids
  between are recorded and checked as ever and not drawn. Coldrun's go to the game as `pieces` in
  `assets/models/town/coldrun.json`.
- **`scripts/piece_models.gd`** draws them: one batch per model and 60 m square, one material a picture.
  `tools/install_pieces.py` brings them from `Project_Dawn_Source/astra` (41 models, 5 pictures).
- **162 pieces stand in the zone**: 128 in Coldrun and the Old Watch, 34 in the camps and on the beach.
- **Dropped things**: a tied bundle for one item, a sack for several, a fat one with coin in it, with a
  slow faint gold glow in place of the bobbing ball. A fallen player lies under a cloak, a sword at the
  head (`corpse_body.gd`).
- **The lit windows are warm.** Every pane burned plain white at night: the glass's colour was added to
  its picture where it should have been laid through it. Found because the lamps now share that glass.

## Found, not fixed here

A beach boat stands in the smithy's doorway and two driftwood logs lie on the quay and in the basin:
the town was built over that stretch of beach on 12-17. Moving them changes what is solid, so it waits
for the next build that needs a server file (`BEACH_BOATS[1]`, two `DRIFTWOOD` entries, `zone_layout.gd`).

Not used yet: the hand cart, lobster pots, sacks on the ground, canvas, hook and oars, the boat's ribs
and the milestones. Each would be a new solid; the same build.
