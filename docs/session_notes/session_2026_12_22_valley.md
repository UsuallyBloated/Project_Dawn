# 2026-12-22: the valley, the House of Names, and Astra's sky

The user, on the zone questions of the same morning: "I would like Astra to redesign the map. I like
the Spillway look, but i think we are carrying over too much of the old map's geometry. The plateau is
too gigantic and flat; lacks anything interesting. I also feel like there should probably be something
built around the portal, like ruins or something similar. ... The outline/shape of the zone is good,
but the contents of the zone need to be re-done. ... Ideally placing assets is as simple as placing 3D
premade assets. Keep me posted." With it: the zone keeps its size; the beach wreck stays and the closed
roads wait; the old-stone landmarks, the camps and the launcher's painting are in; "The sky will need
to be reworked by astra"; "When you are done here I would like to get everything uploaded and
redeployed to check out all of the work that has been done."

Both repos, `feat/valley` (on top of `feat/camps`, with `feat/sky` merged in). Design:
`docs/design/valley.md`. How to move things: `docs/reference/placing_assets.md`.

## 1. The ground

Astra designed the valley from nothing but the outline, the town and the sea: one height every 10 m,
what kind of ground lies where, roads, one river, five tarns and thirty-three places, with a script of
its own that checks it (`astra/valley`). `tools/import_valley.py` brings it in; the terrain author
makes the mountains round it and reports it clean (63.7% walked to from the town, nothing outside
reachable, no road too steep). A separate reading of the exported ground found no point inside from
which the town cannot be reached again.

## 2. Ready-made assets

Every camp, den, ruin, landmark and great rock is one scene in `assets/placeable/`, and where they
stand is one scene, `scenes/zone/valley.tscn` (987 of them). Dragged in the editor, an asset stands itself
on the ground. `tools/export_obstacles.gd` then tells the server.

## 3. The House of Names

Astra's first idea for the portal, built (its picture and the second idea are in
`astra/valley/painted`): two terraces of roofless record halls, hooded mourners, tally walls, a roll
tower, a long stair, a slate bridge before it. Taken in with it: the bridge's deck set level with the
road (it stood a metre over it); masonry pictures evened out so a long wall does not repeat a blotch
(`tools/tile_even.py`); the light in the gate and in the barrow's door a falling curtain
(`gate_veil.gdshader`; its first version tore across the middle, because a driver worked a sine of a
large number out differently on either side of a cell).

## 4. The sky

Astra's palette by the sun's height, two layers of painted cloud, the moon's face and the galaxy, over
December 16's machinery (`docs/design/sky_and_solar_system.md` section 3e). The galaxy waits for full
dark; a Troll's night vision was turned down to suit.

## 5. Faults found on the way

- **About 4,000 rock faces did not stop a body.** The obstacle bake asked for the ground under a
  solid's middle; a leaning or half-buried rock meets it somewhere else, so it was taken for something
  in the air. It asks all round the foot now. Older than the valley in kind, new in number, since the
  old zone's rocks stood upright.
- The server's pocket test counted a lintel as a wall; it knows height now.
- The ground's paint followed each triangle's own slope, so rock met grass along straight lines, and
  every hillside past 26 degrees turned to scree. It follows the rounded slope now, scree in patches.
- The valley floor was one sheet of gravel. Turf grows over it in patches, its grass with it.

## 6. Tests

Server: fmt, clippy, 593 unit and 226 world tests; the "nobody leaves the zone" proofs (walking,
jumping, climbing, swimming, being put out of a rock) read the new ground and every solid on it. Seven
world tests stood on the old map and were moved. Client: 29 checks and 60 probes, five probes rewritten
for the new river, camps and town. The scenery at five places costs 1.35 to 2.3 ms of the card a frame.
Every sign's text fits its window. Not measured: a weaker graphics card.

## 7. Open

- The portal: idea 1 is built; the user chose idea 2 the same evening ("I like it tucked away like
  this"). Not built.
- The weather (call 8 of the zone questions) had no answer.
- The Bandit Scout is a capsule until there is a Human.
- The closed roads wait. The bridge builder has an empty list.
- Seen on the map and never from inside: long straight creases in the mountains to the north-east.

## 8. Deployed

The user redeployed the R720 on 2026-12-23 at 00:44 UTC (the evening of the 22nd): `build="b4c4df5"
min_client=0.10.0 dev_cmds=false`, terrain `a45ef5341205`, obstacles `c3b0578b0361`, five tarns, the
Coldrun and the bay, 113 animals, four corpses, nobody online at the stop, `ledger check mismatches=0`:
the rehearsed boot line to the letter. The process it stopped had been up since 12-17, build `9a5023a`.
