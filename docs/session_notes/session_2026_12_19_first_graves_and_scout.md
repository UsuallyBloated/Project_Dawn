# Session 2026-12-19 (evening): the first graves, the fallen, the Bandit Scout

Steps B and C of the next group of art (`docs/design/world_art_list.md`), on the same branch as the
harbour pieces: `feat/harbour-pieces` in both repos (client worktree `F:\Projects\Project_Dawn-pieces`,
server worktree `F:\Projects\server-ship`, `2c2af02`). Local: not merged, pushed or exported.
Sheet: `harbour_pieces_checklist.md`, sections 5 to 7. Pictures:
`F:\Projects\terrain_sample_renders\graves\` and `\bones\`.

## The branch needs a server file after all

Step A was client only. This is not, for one reason: **the skeletons lying about the zone hung in the
air.** Our own generator bends joints and lets nothing fall, so they lay in planks and push-ups, one man
sat on nothing, and on a hillside every one stuck out level. Lumpy bones hid it since November; real ones
do not. Astra laid all sixteen down (each group of bones moved rigidly, checked: no solid changed shape,
every piece on the ground or on one that is), and `ZoneFlora` now lays bones and skeletons along the
slope (`lies`). That moves solids, so: obstacles **43,475 prisms (28,711 walk, 36,129 sight), hash
`811767f1ccde`** (48,614 before), minimum client **0.9.3** on both sides. No migration, no wire change.

With a server file going out, the things that waited for one went in: the beach boat out of the smithy's
doorway and two driftwood logs out of the harbour, lobster pots, two hand carts, folded canvas, an old
boat's ribs on the sand, and the milestones as carved slabs.

## What exists

- **Bones (66)**: 22 models in one painted sheet, each with a plain far version, one shader
  (`bone.gdshader`). The old skeleton solids are replaced by Astra's
  (`install_scenery_models.py <folder> skeleton --solids`): never export that kind from Blender again.
- **The Bonepile (33) and the Shallow Graves (34)**: 19 models stood in for the old shapes; a piece may
  now carry a plain far mesh (`piece_models.gd`, from 110 m).
- **The Bandit Scout (30)**: the first human, on the owner's approved Human, with a skin sheet and a
  clothes sheet. Two faults took rounds: the head, and the paint (1,756 scraps on the sheet bled at a
  distance into pale dotted lines; now cut like cloth).
- **Townspeople are ready to be drawn the same way** (`friendly_npc.gd`): one with a model in
  `creature_models.gd` wears it, the rest keep the capsule. None has one yet; Aldric is next.
- **The quay is paved with flagstones** (the street shader with larger stones); it read as sand.

## Checked

Server: 591 unit and 226 world tests and the rest, fmt and clippy clean. Client: 27 checks (against the
branch's server) and 45 probes, none failed.

## The owner's answer: redesign the Human

"Redesign the human. And have the hair, facial and head, be a piece of geometry instead of a painted on
texture." Aldric's run was stopped before it began. The new Human starts from nothing in
`astra/human2` (brief `human2.txt`), fitted to the owner's approved drawings by their outlines: first the
bare man, four heads of hair, four beards and two pairs of brows as separate pieces in one tintable
sheet; the owner sees him before anyone is dressed. Then the Bandit Scout is made again on him, then Aldric.

## The second Human dropped, the Scout taken out, the batch merged

The man in `astra/human2` was turned down on sight ("That human looks awful. Can we make a new model?
Maybe it would make something better without an art reference."). He was a realistic sculpt cut down to a
low mesh: waxy, lumpy hair, twig hands. The third begins from nothing in `astra/human3`, a fresh thread
with no drawing and told not to open the old ones, stylised; **three designs first, and the owner picks
one** before any paint, clothes or clips. The hair, beard and brows stay separate pieces.

The Bandit Scout on the first Human was taken out of this batch (he is a red capsule again, as in the
last zip). What he taught the game stays: `creature_model.gd` can dress a model in two sheets ("skin"),
and `friendly_npc.gd` draws a townsperson who has a model. `aldric.txt` waits for the new man.

**Merged, pushed and exported the same night (user: "Go ahead").** Server `2c2af02`, client `b33c792`,
`builds/ProjectDawn-alpha-b33c792.zip` (118,541,725 bytes), checked from inside the unpacked zip. The
boot line to expect: `build="2c2af02" min_client=0.9.3 dev_cmds=false`, terrain `842fd9fb6caf`,
`obstacles=43475 prisms (28711 walk, 36129 sight), hash 811767f1ccde`. No migration. The redeploy and the
zip go out together.
