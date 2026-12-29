# 2026-12-29: the blue characters indoors

User, on the lamplight pictures: "yes, merge and push it, then fix the blue characters". The
lamplight work was merged into the client deploy branch and pushed first (client `99891a6`, all 101
checks and probes green on the merged tree). This was built on `feat/room-shade` (client only,
`e2c27ce`) and merged and pushed the same day (user, on the pictures: "yes, merge and push the blue
characters fix"); it goes out with the next zip. No server, wire, collision or minimum client change. Pictures: `F:\Projects\terrain_sample_renders\room_shade_2026_12_29`.

## What was wrong
Godot lights every surface by the sky alike and has no idea a room is indoors. Our rooms wear
materials that take 0.32 of the sky's light (`ZoneInsides`); whoever stood in them wore their
ordinary ones and took all of it. So they were blue on the side away from the lamp, and by day pale
and glowing all over.

## What was built
- `scripts/zone/room_shade.gd` (`RoomShade`): any material at one of eight steps between the street
  and a room, made once and shared. `ZoneInsides.indoors()` uses it too, so the room and the body
  have one number, `SKY_SHARE`.
- `LampWalls` already knew who stands in a room. It now brings them into its shade over a third of a
  second, and out again, down to the very materials they came in with.
- Doors between two rooms take the rooms' share.
- **Code that recolours a body says so.** A material it goes on changing (a mob's flash, the loot
  sack's glow, a capsule's tint) is marked `own()` and shaded in place; one it puts on a body goes
  on by `put()`. New code that gives a living body a material must do the same, or the body goes
  street-lit indoors.
- **A freeze found and removed.** The shade needs a shader of its own, and the first body ever to
  walk indoors stopped the game while it was made: 466 ms the first time, 42 ms with the driver's
  own cache warm. Bodies now wear the ready shader from the start: 6 ms, an ordinary frame.

The reflection-probe boxes proposed in `docs/design/lighting_research.md` (call 5) were not needed:
this has no cost worth measuring (RX 7800 XT 3.5 and 3.6 ms a frame, integrated 43.5 and 43.6).

## Checked
`check_lamp_walls.gd` has a new part, SHADE, and two more door rows; nine planted faults, each
caught (one was missed at first: the check called the step itself, so it could not see the game had
stopped calling it). All 36 checks and 65 probes on the finished code. Not walked in play.

## Left as it is
- The inside face of a door to the street still takes full daylight: a leaf has one material for
  both faces. The inn's green front door is brighter than the panelling beside it by day.
- The Gnome is flat white: its model has no skin painted yet.
- Bodies on a tower's top, a wall walk or a gallery keep the whole sky: those are not rooms.
