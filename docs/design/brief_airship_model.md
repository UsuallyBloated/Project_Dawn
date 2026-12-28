# Brief for the art agent: the airship, then the other vehicles

*Written 2026-12-22 by Claude, for Astra. **Not sent: no run until the owner says so.** The game side
is built (`docs/design/vehicles.md`, slices 1a to 1c, on `feat/player-flight`); all a player sees of
it but the Rowboat is placeholder shapes built in code. Pictures of the placeholder airship:
`F:\Projects\flight_renders\airship_v2\`, and a film of her under way:
`F:\Projects\flight_renders\vehicles_film_v1.mp4`. They show what must fit where, not what she
should look like.*

## The piece: an airship people live on

A ship that flies, owned by a player, that up to twelve people walk about on while she is under
way. She is bought from a smith in a cold harbour town, so she is a working vessel somebody built
and mended, not a palace. **Design her from nothing.** The hull under a gas bag is only what the
placeholder does; anything that flies and has a deck is open (sails, wings, ribs, a keel of
something found). Start with two or three small sketches in different directions and let the owner
pick one before modelling.

What makes a good one: you know her outline from the ground against the sky; the deck is a place with
corners worth walking to; it looks right from a metre away, because people stand on her for
minutes; and something on her moves.

## What the game needs of her

The game will be fitted to your design, not the design to the placeholder. These are the few things
that cannot give:

| | |
|---|---|
| Size | About 22 m long, 7 m wide and 13 m tall at the most, everything included. Smaller is welcome. |
| Deck | One walkable level about 15 m by 4.5 m, and a raised part at one end if you like. Level floors. Every step up 0.45 m or less, or a jump of at most 1.0 m onto something meant to be climbed. |
| Edges | A rail all round. Nobody can fall off her: the game puts its own wall there, so the rail only has to look as if it would hold. |
| Room for a body | A body is 0.8 m wide and 2 m tall. Ways through at least 1.1 m wide; 2.2 m clear under any roof, beam or bag over the deck. |
| Seats | The wheel (or whatever steers her) and eight more, on benches, chairs or coils of rope. A body sits with its feet on the floor before them. |
| Ways aboard | One on each side, at about the middle or toward the stern: a gap in the rail with a plank, a ladder or steps outside it. |
| Indoors | A cabin or a covered part people walk into. Its walls need thickness (0.1 m or more) on both sides. |
| Origin | On the ground under her middle, the keel's lowest point at height 0, the bow toward Blender's Front view. |
| Budget | About 22,000 triangles (The Abstention's), textures as for the ship. |

**Separate objects**, named so, because the game moves them: `screw_port` and `screw_starboard` (or
whatever drives her), `wheel`, `pennant`, and anything else that should turn, sway or flap: give each
its own origin where it turns. Lamp glass and lit windows in the material `glass_emit`.

**`airship.solids.json`** as in `AGENTS.md`: closed convex pieces for everything on the deck that stops a
body or can be stood on, and the floors. The game's deck is made from it.

## After her, in this order

1. **The five deeds' icons**, in the UI kit's style: Airship Bell, Rowboat Oar, Gyrocopter Key,
   Clockwork Ornithopter Key, Griffon Feather.
2. **The Gnomish Gyrocopter**: two seats in tandem, the pilot in front; 3 m long, 2.6 m tall to the
   riders' heads; its rotor and its propeller separate.
3. **The Clockwork Ornithopter**: one seat; wings that beat (separate), a propeller.
4. **The Griffon**: a creature with a saddle, one rider at 1.35 m. This one needs a skeleton and clips
   (standing, taking off, beating, gliding, landing), so it is a creature job, not a prop.

The Rowboat needs nothing: it is your blue one of 2026-12-18, with its oars on their locks
(`scripts/rowboat_model.gd`).

## When a piece is liked

`HANDOFF.md` as always. Claude rebuilds the deck's table from the solids, checks that nothing drawn
lies outside the hull the game flies, walks it, and shows it in the engine.
