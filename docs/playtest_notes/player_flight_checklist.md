# Player Flight Playtest Checklist — 2026-12-12

Flying mounts for every player (docs/design/player_flight.md): buy the Clockwork Ornithopter
Key (Hadrik, 15 silver) or the Griffon Feather (Elara, 12 silver), right-click it, and fly.
The server flies the rider; the client draws the mount and predicts. **Needs both sides from
`feat/player-flight`:** the server built and running from `F:\Projects\server-flight` (wire
`PD_W0034`), and the client run from `F:\Projects\Project_Dawn-flight` (its DLL is built from
that server) or an export of it. An older client or server is refused or speaks another wire.

| Mount | Item | Sold by | Speed | Model |
|---|---|---|---|---|
| Clockwork Ornithopter | Clockwork Ornithopter Key (1500 c) | Hadrik | 20 m/s | brass hull, beating canvas wings, spinning propeller |
| Griffon | Griffon Feather (1200 c) | Elara | 16 m/s | tawny body, white head, slow wing beats |

Server log anchors: `mount on`, `mount off`, `mount lost in the air`. Lines the player is told
come on the System channel.

## Setup
- [ ] Server running from `server-flight`; boot line shows the build's sha → expected: no error. notes:
- [ ] Client from `Project_Dawn-flight`; two seats for §5 → expected: both in the world. notes:
- [ ] Coin for the mounts (GM: `/give` the items, or a coin grant) → expected: can buy. notes:

## 1 — Getting on
- [ ] **Buy the Griffon Feather from Elara** → expected: in the bags, 1 of it, weight 0.1. notes:
- [ ] **Right-click the feather in the bags** → expected: "You climb onto your Griffon Feather. Fly low and use it again (or /dismount) to land."; a griffon under you, you sit on it; the feather stays in the bag. notes:
- [ ] **Hover the feather (tooltip)** → expected: the description mentions right-click and landing. notes:
- [ ] **Buy the Ornithopter Key from Hadrik and use it on the ground** → expected: the ornithopter, propeller spinning, wings beating. notes:
- [ ] **Use the key while on the griffon** → expected: "You are already riding." notes:
- [ ] **Get hit by a mob, then try to mount within 10 s** → expected: "You cannot take to the air in the middle of a fight." notes:
- [ ] **With a mob chasing you (aggroed), try to mount** → expected: the same refusal. notes:
- [ ] **Swing at a mob, then try to mount at once** → expected: the same refusal. notes:
- [ ] **Cast a nuke or a DoT at a mob (or, both /pvp on, at the other seat), then try to mount at once** → expected: "You cannot take to the air in the middle of a fight." notes:
- [ ] **Jump and use the feather in the air** → expected: "You cannot take to the air while falling." notes:
- [ ] **Swimming in Scar Tarn, use the feather** → expected: "You cannot take to the air from the water." notes:

## 2 — Flying
- [ ] **Space climbs, Shift descends, WASD flies where the camera faces** → expected: smooth, at the mount's speed (HUD: "Flying 16 m/s" on the griffon, 20 on the ornithopter). notes:
- [ ] **Hold Ctrl (Fly Boost) on a mount** → expected: no faster. notes:
- [ ] **Hold Space for a long time** → expected: you stop about 120 m over the ground under you. notes:
- [ ] **Fly straight at a cliff low down** → expected: you stop at it; climbing takes you up and over. notes:
- [ ] **Fly low at a house or a tree trunk** → expected: you stop at it; higher up you fly over it, and you can settle on a roof. notes:
- [ ] **Fly over Scar Tarn low** → expected: you skim the surface, never go under. notes:
- [ ] **Fly over the Greywood ridge (not the pass)** → expected: you can cross it. notes:
- [ ] **High over the Wraith Gate plateau, fly off its edge** → expected: you come down steadily toward your new height, never in one jump. notes:
- [ ] **Fly at the mountains round the zone** → expected: held somewhere over the mountain's foot; you never leave the zone; no rubber-banding worse than a short pull back. notes:
- [ ] **Fly over a camp** → expected: the mobs ignore you. notes:
- [ ] **Try to cast, swing or use a skill in the air** → expected: "You cannot do that while flying." notes:
- [ ] **Try /sit in the air** → expected: "You cannot sit while flying." notes:

## 3 — Getting off
- [ ] **High up, right-click the feather (or /dismount)** → expected: "You are too high to get off. Fly lower first." and still flying. notes:
- [ ] **Hold Shift down onto the ground** → expected: you land ("You land."), the griffon is gone, you stand. notes:
- [ ] **Right after landing, right-click the feather** → expected: "You must wait a moment." notes:
- [ ] **Hover low over the ridge's crest, or a mountain's foot, and /dismount** → expected: "You cannot land here." notes:
- [ ] **Low over Scar Tarn, /dismount** → expected: "You cannot land here." (land on the shore). notes:
- [ ] **Settle on a roof, a crag or a tor's top and /dismount; and hover under a bridge and /dismount** → expected: "You cannot land here." each time. notes:
- [ ] **Low over open ground, /dismount** → expected: "You land.", standing on the ground at once (no drop). notes:
- [ ] **/dismount on foot** → expected: "You are not riding anything." notes:

## 4 — The mount's item, saving, leaving
- [ ] **In the air, drop the feather on the ground (drag it out of the bags)** → expected: "Your mount is gone, and you fall!"; you are put on the ground where you last flew over open ground, and lose what a fall from your height would cost (keep it low: 20 m costs 49 HP). notes:
- [ ] **Over the mountains past the zone's edge, or over a crag, drop the feather** → expected: put back on the ground where you last flew over open ground in the zone, never left on the mountains or the crag. notes:
- [ ] **In the air, sell the key to Hadrik from range** → expected: the sale is refused for distance (vendors need you near); if you are near and low, the same as dropping it. notes:
- [ ] **Log out (Quit Game) in the air, log back in** → expected: you come back on the ground where you last flew over open walkable ground (not a roof or a crag), on foot. notes:
- [ ] **Close the window (X) in the air, log back in after 30 s** → expected: the same. notes:
- [ ] **A GM: on a mount, type /fly** → expected: you fly as a GM from there (the mount goes). notes:

## 5 — Other players (two seats)
- [ ] **Seat B watches A mount up** → expected: B sees the griffon under A, A seated on it, wings beating. notes:
- [ ] **A flies about** → expected: B sees A move smoothly in the air. notes:
- [ ] **A lands** → expected: B sees the griffon go and A stand. notes:
- [ ] **A mounts, then B logs in near A** → expected: B sees A on the griffon at once. notes:
- [ ] **Both /pvp on; B attacks A in the air** → expected: refused, A takes nothing. notes:
- [ ] **Both /pvp on; A has a pet on the ground and mounts; B attacks the pet** → expected: the pet can be hit as if A were on foot. notes:

## 6 — Regression
- [ ] **A GM's /fly still works** (25 m/s, boost, land by descending) → expected: as before. notes:
- [ ] **The Brown Steed Whistle** → expected: still "Mounts are not available online yet." notes:
- [ ] **Walking, jumping, swimming** → expected: unchanged. notes:
