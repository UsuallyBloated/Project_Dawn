# The world's art: what is there, and Astra's work through it

Started 2026-12-18 on the owner's word: one list of all the art standing in the world today, with
Astra remaking it one piece at a time and each piece checked off as it is done.

**Who does what.** Astra makes the visuals: models, textures, animations, pictures. It writes
no game code and cannot touch the game (it can save only in
`F:\Projects\Project_Dawn_Source\astra\`). Claude writes each brief, checks each piece, ticks
this list and, once the owner says yes, puts the piece in the game.

**The three boxes**

| Box | Means | Ticked by |
|---|---|---|
| **Made** | Astra has finished it and Claude has measured it and looked at it, in the game's engine where it can be | Claude |
| **Liked** | The owner has seen it and said yes | The owner's word |
| **In game** | It is in a build and the server knows its shape | Claude |

A piece with notes goes back to Astra and keeps its place. Nothing waits for a Liked to go on to
the next piece. Pieces go into the game in batches, because a changed shape needs a new zip and a
server redeploy together.

**What is there now**

- **Stand-in**: a plain capsule or ball. Nothing has been made yet.
- **Rough**: simple untextured shapes built by the game's own code.
- **Textured**: a model with painted textures. It works, and can be made better.

The order is the working order: roughest first, weighted by how early a new player meets it.

## Progress: 43 of 67 made, 6 retired with the old map; past the list, the valley and its great rocks, the House of Names, the UI and the sky (2026-12-21 and 22)

## What is left for Astra (gathered 2026-12-26)

From this list, `art_assets_checklist.md`, the To-Do, the session notes and the other Claude sessions.

**Agreed, in this order**

| # | What | Where it stands |
|---|---|---|
| 1 | **The pit round the portal** | Sketch 3 approved 2026-12-23. One finished slice first (started 2026-12-26), then the other five sixths, the island, the bell |
| 2 | **The Gnome's skin and face** (31) | Never painted; a plain tan stands in on `feat/portal-pit`. Promised for right after the pit |
| 3 | **The mountain, the keep and the town as one** (55 to 62) | Sketch 3 approved 2026-12-23. A house-making tool first, then the rock, the keep, the houses, the harbour |
| 4 | **The airship** | Brief written, not sent (`brief_airship_model.md`); the owner, 2026-12-24: "waiting for saturday". Opens with two or three sketches to choose from |
| 5 | **The other things to ride**: gyrocopter, ornithopter, griffon | Same brief. Built from plain shapes today; the griffon needs a skeleton and clips. The rowboat is done |
| 6 | **Five missing item icons**: Airship Bell, Rowboat Oar, Gyrocopter Key, Clockwork Ornithopter Key, Griffon Feather | The other 181 items have theirs |

**Waiting on the owner**

| What | The question |
|---|---|
| **The people**: Thalia, Aldric, Hadrik, Sister Maelis, Brom, Elara, the Bandit Scout (24 to 30), then the other 15 races (32) | The Human is parked (2026-12-20). To be taken up from the owner's own body |
| **Worn armour and held weapons** | None are made. They have to fit the bodies, so they come after the people |
| **The three closed roads** (47) | Drawn, version 4; "skip the closed roads for now. might be interesting later though." |
| **The furniture in Coldrun's houses**, 76 kinds | Made by our own generators; each can be swapped for one of Astra's. Not asked for |

**Ideas and wishes, nobody has said go**

- A wind-up before a creature's big hit (Rotfang rearing back), for the "swing and dodge" fighting the owner
  liked the sound of on 2026-12-18. The creatures exist; it would be new clips and a server change.
- Mouse cursors, a portrait for each race, map art: on the old wish list, never started.
- Ore veins and crafting stations: when tradeskills come back online.

## The group before (set 2026-12-19; A, B and D done, C and E parked with the Human)

The first group, the creatures, is done and in the game. This one is everything a new player walks
through in the first evening. Boxes stay in the tables below; this is only the order.

| Step | What | Pieces | Who | Needs |
|---|---|---|---|---|
| A | **The harbour pieces already made, put in the game**: crates and barrels, lamp posts and banners, boats, signs, the loot bag | 5 to 9 | Claude | **In the game: zip `b33c792`, 2026-12-19.** Client only: each is drawn where its old box still stops a body |
| B | **The first graves**: the bones and skeletons lying about, the Bonepile, the Shallow Graves | 66, 33, 34 | Astra | **In the game: zip `b33c792`, 2026-12-19.** The old skeletons hung in the air; laid down, they change what is solid, so this one needs the server too |
| C | **The first people**: a new Human, then the Bandit Scout, then Aldric the Guard | 30, 25 | Astra | **Parked by the owner, 2026-12-20**, after a third Human and three designs (`astra/human3`: "Feet and hands look awful"). When he is taken up again, start from the owner's own body, `Project_Dawn_Source/models/characters/human/human.blend` (1.79 m, flat planes, 1,442 triangles), not from drawings; hair, beard and brows always separate pieces |
| D | **The camps the creatures live in**: dens, gnoll camp, bandit outpost, the Mound, the Spider Copse, the war camp | 35 to 40 | Astra | **In the game with the valley, 2026-12-22**: `docs/session_notes/session_2026_12_20_camps.md` |
| E | **The rest of the town's people**: Thalia, Hadrik, Sister Maelis, Brom, Elara | 24, 26 to 29 | Astra, started with the owner | C settled first |

Only new solids need a server redeploy; a piece made to the size of what it replaces does not. After this group: the
landmarks (41 to 51), then the farms, then Coldrun's buildings.

### First sight: the harbour and the first camps

| # | Piece | Now | Made | Liked | In game |
|---|---|---|---|---|---|
| 1 | **The Abstention**, the Compact's merchant ship at Coldrun's quay | New | [x] | [x] | [x] |
| 2 | **Wolf** body, moving: Grey, Prairie, Timber, Greywood, Hill and Dire coats | Stand-in | [x] | [x] | [x] |
| 3 | **Skeleton** body, moving: Decrepit, Rotting and Champion | Stand-in | [x] | [x] | [x] |
| 4 | **Rat** body, moving: Field Rat and Plague Rat | Stand-in | [x] | [x] | [x] |
| 5 | Harbour and street props: crates, barrels, bollards, net frames, cargo | Textured | [x] | [x] | [x] |
| 6 | Lamp posts, wall lanterns and banner poles | Textured | [x] | [x] | [x] |
| 7 | Rowboats and the upturned beach boats | Textured / Rough | [x] | [x] | [x] |
| 8 | Signposts, the notice board and milestones | Rough | [x] | [x] | [x] |
| 9 | Loot bag, and the body a creature or player leaves behind | Stand-in | [x] | [x] | [x] |

### The creatures

| # | Piece | Now | Made | Liked | In game |
|---|---|---|---|---|---|
| 10 | **Boar**: Wild Boar | Stand-in | [x] | [x] | [x] |
| 11 | **Bat**: Cave Bat, Bat | Stand-in | [x] | [x] | [x] |
| 12 | **Gnoll**: Raider and Brute | Stand-in | [x] | [x] | [x] |
| 13 | **Spider**: Giant Spider | Stand-in | [x] | [x] | [x] |
| 14 | **Zombie**: Plagued Zombie, Barrow Zombie | Stand-in | [x] | [x] | [x] |
| 15 | **Snake**: Grass Snake, Prairie and Rock Adder, Forest and Rock Viper | Stand-in | [x] | [x] | [x] |
| 16 | **Bear**: Black, Brown, Greywood and Grizzly | Stand-in | [x] | [x] | [x] |
| 17 | **Shade and wraith**: Wandering Shade, Barrow Shade, Ancient Wraith | Stand-in | [x] | [x] | [x] |
| 18 | **Bone Colossus** | Stand-in | [x] | [x] | [x] |
| 19 | **Rotfang**, the great wolf | Stand-in | [x] | [x] | [x] |
| 20 | **Sable the Dark**, the shadow bat | Stand-in | [x] | [x] | [x] |
| 21 | **Greth Bonecrusher**, the gnoll chief | Stand-in | [x] | [x] | [x] |
| 22 | **The Ancient Crawler**, the old spider | Stand-in | [x] | [x] | [x] |
| 23 | **The Undying** | Stand-in | [x] | [x] | [x] |

### The people

The owner's own Blender bodies decide the shapes, so each race is started with the owner.

| # | Piece | Now | Made | Liked | In game |
|---|---|---|---|---|---|
| 24 | Thalia Mourne, the banker | Stand-in | [ ] | [ ] | [ ] |
| 25 | Aldric the Guard | Stand-in | [ ] | [ ] | [ ] |
| 26 | Hadrik, the smith | Stand-in | [ ] | [ ] | [ ] |
| 27 | Sister Maelis | Stand-in | [ ] | [ ] | [ ] |
| 28 | Brom, the shopkeeper | Stand-in | [ ] | [ ] | [ ] |
| 29 | Elara, the stallkeeper | Stand-in | [ ] | [ ] | [ ] |
| 30 | Bandit Scout (a first version was dropped with its Human) | Stand-in | [ ] | [ ] | [ ] |
| 31 | The Gnome: skin and face textures (its body and animations exist) | Untextured model | [ ] | [ ] | [ ] |
| 32 | The other 15 playable races, one at a time | Stand-in | [ ] | [ ] | [ ] |

### The camps

| # | Piece | Now | Made | Liked | In game |
|---|---|---|---|---|---|
| 33 | The Bonepile | Rough | [x] | [ ] | [x] |
| 34 | The Shallow Graves: markers, broken wall, lych gate | Rough | [x] | [ ] | [x] |
| 35 | The dens: rat burrows, wolf rocks, bat cave, Sable's crag, Rotfang's rocks | Rough | [x] | [ ] | [x] |
| 36 | The gnoll raider camp, its fire and the wrecked wagon | Rough | [x] | [ ] | [x] |
| 37 | The bandit outpost: lookout, lean-tos, tents | Rough | [x] | [ ] | [x] |
| 38 | The Festering Mound | Rough | [x] | [ ] | [x] |
| 39 | The Spider Copse: webs, cocoons, the Crawler's burrow | Rough | [x] | [ ] | [x] |
| 40 | The gnoll war camp and Greth's tent | Rough | [x] | [ ] | [x] |

### The landmarks

| # | Piece | Now | Made | Liked | In game |
|---|---|---|---|---|---|
| 41 | The Broken Crypt | Rough | [x] | [x] | [x] |
| 42 | The Sunken Barrow: ward stones and the glowing door | Rough | [x] | [x] | [x] |
| 43 | The Ossuary | Rough | [x] | [x] | [x] |
| 44 | The Wraith Gate | Rough | [x] | [x] | [x] |
| 45 | The Greywood pass: old stones and braziers | Rough | [x] | [x] | [x] |
| 46 | The overlook's waystones | Rough | [x] | [x] | [x] |
| 47 | The three closed roads: rockslide, fallen trees, gnoll barricade (drawn four times; the owner, 2026-12-22: "skip the closed roads for now. might be interesting later though.") | Not in the zone | [ ] | [ ] | [ ] |
| 48 | The beach: the wreck (the driftwood is still our own) | Rough | [x] | [x] | [x] |
| 49 | ~~The lookout tors and the Great Tor: stone textures (the climb stays as it is)~~ | Gone with the old map | - | - | - |
| 50 | ~~The Tarn Bridge and the Eastrun Bridge, in stone~~ | Gone with the old map | - | - | - |
| 51 | ~~The Barrow Bridge, covered timber~~ | Gone with the old map | - | - | - |

### The Old Watch and the farms

| # | Piece | Now | Made | Liked | In game |
|---|---|---|---|---|---|
| 52 | ~~The Old Watch: tower, palisade, yard~~ | Gone with the old map | - | - | - |
| 53 | ~~The farms: barn, shed, fences, sheaves, scarecrow~~ | Gone with the old map | - | - | - |
| 54 | ~~The windmill~~ | Gone with the old map | - | - | - |

### Coldrun

| # | Piece | Now | Made | Liked | In game |
|---|---|---|---|---|---|
| 55 | The quay, the mole and the harbour light, the piers, the treadwheel crane | Textured | [ ] | [ ] | [ ] |
| 56 | The counting house | Textured | [ ] | [ ] | [ ] |
| 57 | The smithy and the fish hall | Textured | [ ] | [ ] | [ ] |
| 58 | The market: cross, well, stalls, and the inn | Textured | [ ] | [ ] | [ ] |
| 59 | The townhouses | Textured | [ ] | [ ] | [ ] |
| 60 | The chapel and its yard, the watch house | Textured | [ ] | [ ] | [ ] |
| 61 | The keep, the walls and the gates | Textured | [ ] | [ ] | [ ] |
| 62 | The Stilts, the shipyard and its hull, the sawmill | Textured | [ ] | [ ] | [ ] |

### Nature

| # | Piece | Now | Made | Liked | In game |
|---|---|---|---|---|---|
| 63 | Trees: pine, broadleaf, dark and dead (24 models) | Model, plain colours | [x] | [ ] | [x] |
| 64 | Boulders and crags (18 models) | Model, plain colours | [x] | [ ] | [x] |
| 65 | Bushes, scrub and grass (25 models) | Model, plain colours | [x] | [x] | [x] |
| 66 | Bones and skeletons lying in the world (22 models) | Model, plain colours | [x] | [ ] | [x] |
| 67 | Ground textures: grass, dry grass, forest floor, road, sand, rock, snow | Colours from a shader | [x] | [ ] | [x] |

## Not on this list

- **The sky** is Astra's palette and painted clouds, moon and galaxy over Claude's shader, in the
  game since 2026-12-22 (`sky_and_solar_system.md` section 3e). **The water's surface** is shader code.
- **Icons, window art, portraits, worn armour and held weapons** are not standing in the world. They are in
  `art_assets_checklist.md`.
- **The mining veins and crafting stations** were taken out of the world in September and come back
  with online tradeskills.

## The log

One line a piece, newest last: what was made, what the check found, where the pictures are.
- **1.** **The Abstention**, 2026-12-18, two versions. 32 m, mast 27 m, 21,962 triangles with the gangplank and mooring lines (budget 22,000), no holes. Checked: a simulated body walks from the pier to all three decks (version 1's gangplank was a 0.53 m step and could not be climbed); stood in Coldrun in the engine. Open for the build: the windows must follow the town's lamps (the file has them always lit), one rowboat at the middle pier must move, swimming under the keel is untried. Files: `Project_Dawn_Source/astra/merchant_ship/export_v2`; pictures: its `renders_v2` and `F:/Projects/terrain_sample_renders/merchant_ship_v2`. Liked by the owner the same day (the name and the gold "both great"). Built into the game the same day on `feat/abstention` in both repos (`tools/blender/place_abstention.py`: moored at the middle pier, 236 solids, windows and stern lanterns on the town's clock, client 0.9.2); In game is ticked when a build carrying her is out.
- **2, first version.** **Wolf**, 2026-12-18. 2,928 triangles, 35 bones, seven clips, six coats, 0.95 m at the shoulder. Motion checked and kept: planted feet slip 0.0 cm a frame in the walk and 2.1 cm at worst in the run, loops close, nothing under the ground. Not ticked: one eye's paint is torn, the fur tufts read as thorns, the nose is too big, the front legs are plain, some coats too bright. Version 2 is for the look only. Files: `Project_Dawn_Source/astra/wolf`.
- **2.** **Wolf, second version**, 2026-12-18. The look reworked, the motion unchanged: both eyes whole, the thorns gone, a smaller nose, a straight mouth, shaped legs, duller coats. 3,100 triangles (budget 3,200), 35 bones, seven clips. Checked: nothing under the ground, no slip in the walk, 2.1 cm at worst in the run (one hind foot, one frame), loops close, seen in the engine. Could still be better: the ruff is modest and the eyes are round and staring. Files: `Project_Dawn_Source/astra/wolf/export_v2`; pictures: its `renders_v2`.
- **3.** **Skeleton**, 2026-12-18, two versions. One rig (27 bones), three dressings: Decrepit 3,608 triangles, claws; Rotting 4,600, short sword; Champion 4,464, armour and longsword (budget 4,800). Seven clips: idle, walk (1.8 m/s), run (2.5 m/s), claw, sword chop, hit, death. Checked: a planted foot does not slide, nothing under the ground, loops close, seen in the engine; that the blade clears the body is Astra's measurement, not repeated. Version 1's goggle eye sockets, red flesh pads, wooden-looking sword and bright cloth were sent back and fixed. Could still be better: the rotting shirt hangs a little stiffly. Files: `Project_Dawn_Source/astra/skeleton/export_v2`; pictures: its `renders_v2`.
- **4.** **Rat**, 2026-12-18, two versions. Field Rat 2,040 triangles and Plague Rat 2,142 (budget 2,200), 34 bones, 0.25 m high, six clips: idle, walk (1.6 m/s), run (4.2 m/s, 3.3 bounds a second), attack, hit, death. Checked: a planted foot does not slide in the walk or the run, nothing under the ground, loops close, seen in the engine. Version 1's yellow block teeth, bead eyes, pink sores and floating boil were sent back and fixed; the Plague Rat's ribs now show. Could still be better: its boils read as dark spots more than swellings. Files: `Project_Dawn_Source/astra/rat/export_v2`; pictures: its `renders_v2`.
- **5.** **Harbour and street props**, 2026-12-18, two versions. 24 pieces, 5,470 triangles in all, one 2048 atlas: four crates, four barrels, four bollards, the net frame (the game's present sizes, so they can stand in the old ones' places), and eleven pieces of trim (sacks, rope, baskets, lobster pots, a hand cart, canvas, boat hook and oars). Checked: every size, no open edges, seen in the engine. Version 2 fixed the net (it read as camouflage cloth), the teal barrel water, the blocky hawser and the slab herring. The Compact's mark on one crate (an anchor in a ring of seven marks) is Astra's proposal and waits for the owner's word. Files: `Project_Dawn_Source/astra/harbour_props/export_v2`; pictures: its `renders_v2`.
- **6.** **Lamp posts, wall lanterns, banner poles**, 2026-12-18, first version. Seven pieces, 200 to 418 triangles: two lamp posts (wrought iron, and a tarred quay timber), two wall lanterns, two banners on 7 m poles (the Dockmasters' Compact, two of its seven marks outlines for its two empty seats; the Watch's tower) and a wall banner. Checked: no open edges, sizes, each light point inside its glass, the lit glass seen in the engine at night. The two emblems are proposals and wait for the owner's word. Files: `Project_Dawn_Source/astra/lamps_and_banners/export`; pictures: its `renders`.
- **7.** **Rowboats and beach boats**, 2026-12-18, first version. Two moored rowboats (blue-grey, 1,358 triangles; black and red with a furled sail, 1,468), two upturned boats (tarred 740; stove in 788), the ribs of a wreck (276, new to the beach) and an oar. Checked: the game's present sizes, no open edges, the inside dry over the game's flat water sheet (12,760 points sampled a boat), seen in the engine. Files: `Project_Dawn_Source/astra/small_boats/export`; pictures: its `renders`.
- **8.** **Signposts, notice board, milestones**, 2026-12-18, two versions. The notice board (888 triangles, nine papers, no readable letters), three signposts, seven spare boards with picture marks (anchor, tower, pine, skull, mountain, gate, blank) and three milestones with tally cuts. Checked: the game's present sizes, no open edges, version 1's board seen in the engine. Version 2 fixed the stuck-on tally marks, the raccoon-like wolf and the bright reds. Files: `Project_Dawn_Source/astra/signs/export_v2`; pictures: its `renders_v2` (the signposts in `renders`).
- **9.** **Loot bag and the body left behind**, 2026-12-18, two versions. Two loot bags (332 and 354 triangles), a bundle (132), a fallen traveller wholly under a cloak with a sword upright at the head (892; no face and no race, so it serves every character), a small-folk one with a walking stick (760), an animal carcass (496) and a bone heap (554). Checked: sizes, no open edges, seen in the engine. Version 1's football skull, hat-shaped carcass and toy colours were sent back and fixed. Could still be better: the rag under the bones is stiff as a tray, and the ochre ribbon is still rather orange. Files: `Project_Dawn_Source/astra/loot_and_bodies/export_v2`; pictures: its `renders_v2`.
- **Owner, 2026-12-18, evening**, after seeing 1 to 9: "Looking good and making progress. Keep up the good work." Taken as Liked for 2 to 9; any piece goes back on a word. And: "our zone could use a rework from Astra also, but we will save that for next week." So a rework of the zone itself (its look as a whole, not piece by piece) is the owner's to open in the week of 2026-12-21; not started, and it begins with asking what they want changed.
- **10.** Boar, two versions (the second repainted the legs and scars; shape and clips unchanged). One body, two coats (wild, old); 2,508 triangles, 30 bones, six clips; planted feet do not slide, loops close, nothing under the ground, seen in the engine. 0.90 m at the shoulder is Claude's number: `creature_heights.md` has no boar.
- **11.** Bat, two versions (the second joined the shoulders to the body, closed the gap at the flank, and redid the brows and teeth; clips unchanged). One body, two coats (cave, night); 1,798 triangles, 36 bones, six clips; 1.70 m wingspan, hovers at about 1.3 m, loops close, the dead bat lies on the ground, seen in the engine.
- **12.** Gnoll, two versions (the second made the death again, sank the eyes, redid the lips and mane and dulled the colours). One rig of 36 bones, two bodies: Raider with a hatchet (3,742 triangles), Brute a third broader with a two-handed maul (4,114); six clips each; planted feet do not slide, loops close, nothing under the ground, seen in the engine. 1.70 m. Greth (21) goes on the same rig. The Brute's grip with both hands was looked at only from the side.
- **13.** Giant Spider, first version. One body, two coats (young, old); 3,196 triangles, 39 bones, six clips; 1.50 m across the legs, 0.60 m high; planted feet do not slide, loops close, seen in the engine. Two legs pass within 2 mm of each other in the run (Astra's measurement). The Ancient Crawler (22) goes on the same rig.
- **14.** Zombies, three versions (the second built both heads on the skeleton's skull and dried the barrow warrior out; the third repainted the plagued skin and remade the hands). One rig of 34 bones, two bodies: Plagued (3,784 triangles), Barrow with sword and cloak (4,396); six clips each; planted feet do not slide (the plagued walk drags one foot on purpose), loops close, nothing under the ground, seen in the engine. 1.74 m. The hands are plain from very close. The Undying (23) goes on the same rig.
- **15.** Snakes, first version. One rig of 19 bones, two bodies (grass snake 1.6 m, 1,628 triangles; viper 1.8 m, 1,676), five coats, six clips; nothing under the ground, loops close, the body follows its own track within 2 mm (Astra's measurement), seen in the engine. Larger than life on purpose, so they can be seen and clicked in grass.
- **16.** Bears, two versions (the second remade the nose, closed the mouth, calmed the moss and the grizzled tips, and laid the dead bear on its side with its legs out). One rig of 29 bones, two bodies (black 0.90 m at the shoulder, brown 1.10 m with the hump; 2,584 triangles each), four coats, six clips; planted feet do not slide, loops close, nothing under the ground, seen in the engine. The heights are Claude's: `creature_heights.md` has no bears. The grizzly is the brown body, to be scaled up in the game. The dead bear's shoulders overlap a little.
- **17.** Shades and the wraith, two versions (the first looked like plastic villains; the second hangs in colourless rotten cloth, with real faces). One rig of 41 bones, three bodies: Wandering Shade (3,090 triangles, 1.65 m), Barrow Shade (3,314, 1.8 m), Ancient Wraith (3,770, 2.1 m); six clips each; loops close, nothing under the ground, seen in the engine. The tatters use cut-out holes, no blending. The wraith's eyes are their own material, `glow_eyes`, for the game to light.
- **18.** Bone Colossus, first version. 5,974 triangles, 176 pieces on 24 bones, six clips; 3.0 m high standing, 3.6 m when it rears; planted feet do not slide, loops close, nothing under the ground, seen in the engine. The height is Claude's: `creature_heights.md` has none.
- **19.** Rotfang, two versions (the second gave him a whole collar, real feet, quieter scars, an ivory fang gone to rot, and a mane; clips unchanged). On the wolf's rig: 4,266 triangles, 35 bones, six clips, a limp in the walk; 1.40 m at the shoulder, 2.30 m long; planted feet do not slide, loops close, nothing under the ground, seen in the engine.
- **20.** Sable the Dark, first version. On the bat's rig: 2,788 triangles, 36 bones, six clips; 3.0 m across the wings, real holes in them; loops close, no wing touches the ground but in death, seen in the engine. Her ears and nose are more purple than the brief asked: a repaint if the owner wants her blacker.
- **10 to 20 liked** by the owner, 2026-12-19 ("everything is looking good").
- **21.** **Greth Bonecrusher**, 2026-12-19, two versions. 2.45 m, 4,786 triangles, the two-handed war axe in both hands; the second fixed the death pose, the panda face and the saw-tooth mane. `astra/greth/renders_v2`.
- **22.** **The Ancient Crawler**, 2026-12-19, two versions. 3.81 m across, 4,760 triangles, one leg a healed stump; the second made the shell old bark and sank the eyes. `astra/crawler/renders_v2`.
- **23.** **The Undying**, 2026-12-19, two versions. 2.45 m, chain with bones of its own, the Cursed Femur; the second remade the head, skin, spikes and feet. `astra/undying/renders_v2`.
- **2 to 4 and 10 to 23 in the game**, 2026-12-19 (client `b33607c`): `docs/session_notes/session_2026_12_19_creature_models.md`.
- **35 to 40.** **The camps, dens and lairs**, 2026-12-20 and 21. One set of gnoll parts for both camps (hide tents, stakes, totems, lookouts, Greth's tent, the wagon); the dens as rocks Astra designed with its own solids, three of them caves a body walks into; the bandit outpost (two rounds: colours, the loot pile, the cookfire); the Festering Mound and the Spider Copse with the Crawler's burrow (two rounds: earth, seeps, cocoons, stones). `astra/gnoll_camps`, `astra/dens`, `astra/bandit_outpost`, `astra/mound_and_copse`.
