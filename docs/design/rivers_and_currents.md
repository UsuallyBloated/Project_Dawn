# Rivers and currents

**Status: DESIGNED 2026-12-09; seven decisions wait on the user (section 8). Nothing built.**

The user, 2026-12-09, on the next terrain steps (the mountains' foot, a river design, the
Wraith Gate's rocks, a fuzz hour): "This all sounds great. Go ahead." The zone is the sample
zone and "will need one of every mechanic we will have in the game" (2026-12-01). It has one
still water, Scar Tarn; a river is the moving kind. Swimming, air and drowning are built
(`water_and_swimming.md`, on `feat/swimming-air`, not shipped), so this design is about a
water whose surface slopes and whose current moves a swimmer.

## 1. What other games do

What could be sourced. Several wikis refuse automated readers, so a few answers stayed open.

- **Guild Wars 2, Janthir Wilds (2024).** Rivers with a current: "if you fall into the
  river, you're moved along the current", and the poster had not seen "flowing water with
  current physics that moves the player" on earlier maps. A reply: the currents "proved to be
  more annoying than fun" around the expansion's fishing. (Forum thread, through a search
  summary; the forum and the wiki refused the fetch, so strength and details are unknown.)
- **Minecraft.** Flowing water "pushes players and mobs at a speed of about 1.39 meters per
  second"; swimming is "considerably slower against currents... but faster when going with
  the current"; "Players that are flying in creative mode do not get pushed." Players and
  mobs are pushed alike. (minecraft.wiki, Water, the Current section.)
- **World of Warcraft.** The swimming page describes no current. Unhindered swimming is "just
  a bit over two-thirds the speed of running", and rivers and lakes never fatigue a swimmer.
  Vashj'ir's currents were not confirmed either way. (warcraft.wiki.gg, Swim and River.)
- **EverQuest.** Not confirmed either way: no page found describes a current that moves a
  swimmer, and the Project 1999 wiki refused the fetch. EQEmu's water map has region types
  (normal, water, lava, zone line, PvP, slime, ice, "VWater") and none carries a direction or
  a force, so the emulator models no current (`zone/water_map.h`).

What to take: a current is a GW2 and Minecraft idea, not an EQ one. Minecraft's figure is a
useful size (about a third of a walk). GW2's reply is a warning: a current where people stand
and do something else (fishing) annoys, so fishing water stays still.

## 2. What exists today

- **Water is still.** `world/water.rs` (server) and `ZoneLayout.WATERS` (client) hold one
  level per lake, over whatever ground lies below it within `WATER_REACH` (1.9) radii of its
  centre. Shallower than `FLOAT_DRAFT` (1.3 m) a body wades; deeper it swims, carried in three
  dimensions between the bed and the floating height at 35% to 70% of its run speed (5 m/s)
  by Swimming skill. Water at least `CUSHION_DEPTH` (2 m) deep catches a fall for nothing.
- **The ground is a 10 m grid.** A bed is dug by the terrain author (`[[lake]]`), so a
  channel narrower than about two cells (20 m) cannot be cut at all.
- **Nothing is stood on.** Every solid is a column a body walks round, so a bridge cannot be
  walked over (`obstacle_collision.md`).
- **Land mobs stop at the shore** and evade; nothing roams in swimming depth (`roam_map.rs`),
  so swimming-depth water cuts the wanderers' map.
- **Roads**: none crosses water today.
- **The candidate ground.** East of Scar Tarn (map 880, 478, level 29 m) the ground runs about
  23 to 33 m from x 880 to 1600 along z 450 to 780, and about 30 m at the range's foot
  (`tools/survey_ground.gd -- 880 1600 420 780 60`, 2026-12-09). Room for a gentle stream
  falling a few metres to the tarn, not for rapids.

## 3. The design

### 3.1 What a river is

A river is a line of points from its source to its mouth, each with a **level** (the surface
there), a **width** and a **speed** (the current mid-stream). Data on both sides, as the lakes
are: `[[river]]` in the server's `waters.toml` and `ZoneLayout.RIVERS` on the client, the
terrain author digging the bed from the same `[[river]]` in `terrain_features.toml`, and
`check_water_lockstep.gd` holding the copies together. Rules held at load and by the author:

- the level never rises from source to mouth;
- every river **starts** at a spring or a fall at the mountains' foot and **ends** in still
  water (a lake), so nothing is carried into a wall or off the map;
- the width is 20 to 40 m (the 10 m grid);
- the ground along each bank stands above the surface there.

### 3.2 Where the water is, and how deep

A point is in a river when it lies within half the width (with a little slack for the bed's
blend into the banks, as `WATER_REACH` does for a lake) of the line, and the ground there is
below the level at the nearest point of the line, interpolated along it. Wading, swimming,
breath, drowning and the fall cushion then work exactly as in a lake, against that level. A
lake and the river's mouth share a level, so the hand-over is seamless.

### 3.3 The current

Mid-stream a swimmer is carried along the river at its speed; the push falls away to nothing
at the banks (a smooth curve across the width), so a swimmer who reaches the side is out of
it. The same at every depth. The server adds the current's step to the swimmer's own step
each tick, before the obstacles, the plate's edge and the slope rule are asked: the current
goes through every check the swimmer's own stroke does.

Two hard rules, held when the data loads (the server refuses to boot otherwise):

- **A fresh swimmer always makes headway**: the fastest current anywhere is below the
  slowest unhindered swim (35% of 5 m/s, 1.75 m/s), with room to spare.
- **A river is never a faster road than running**: the best swim (70%, 3.5 m/s) plus the
  fastest current is no more than the run speed (5 m/s). A speed buff raises the swim with
  the run and not the current, so the rule holds under one.

Proposed: **0.8 m/s** in a calm reach, up to **1.2 m/s** in a fast one (Minecraft's 1.39
would also pass both rules). A snared swimmer can be carried (a snare can take the swim under
the current); the push is along the river, so it can still cross to a bank, and every river
ends in still water.

### 3.4 What the current carries

- **Carried:** every body swimming, a lingering (linkdead) one too, as a fall carries a body
  whose player has gone: leaving is no way out, and the server saves where the body is.
- **Not carried:** a body wading (the shallows are where people cross); a flier (Minecraft's
  rule); a pet (it keeps with its owner as now); a corpse or a dropped bag (they lie on the
  bed where they fell, the swimming design's decision 8); land mobs never enter swimming
  depth.
- **The Swimming skill** trains on the body's own stroke only. The current's push is not
  swimming: an idle body carried downstream learns nothing (otherwise a river is an AFK
  skill farm).

### 3.5 Falls

Where the level drops by more than a step between two points of the line, that is a fall.
A swimmer carried past the lip leaves the water and **falls** by the fall rule; the pool at
the foot is at least `CUSHION_DEPTH` (2 m) deep, so it catches the body for nothing. It is
never a clamp down to the lower surface (that would be a free drop of any height). A fall can
be swum away from above the lip (rule A), and climbed by nobody (the face rule).

### 3.6 Crossings

Where a road or the wanderers' map must cross, a **ford**: a reach of the river at wading
depth (under 1.3 m), so people walk across, mobs too, and the current does not push. No
bridges until something can be stood on. The author's report checks that every camp is still
walked to, that the roam map still reaches every roam region, and that no road runs through
swimming depth.

### 3.7 Mobs and the wanderers

Unchanged rules: land mobs stop at swimming depth and evade after a second; nothing roams in
it. A river with a ford leaves the roam map whole; without one it cuts off what lies beyond,
which the report would catch.

### 3.8 What the player sees

A ribbon of water along the line, its surface following the level, the ripples moving
downstream at the current's speed (the shader scrolls along the ribbon), slack water at the
edges; foam where a fall lands. Under the surface the existing underside. The breath bar,
the swimming pose and the pose relay work as in a lake.

### 3.9 The client

The client predicts the current exactly as the server applies it (a function of position
only, from the same data), so a swimmer drifts smoothly with no correction; a client that
ignores the current is pulled to where the server has it. The glide eases the body's own
stroke; the current is added outside the ease.

## 4. What changes on the wire

Nothing. A river is static data both sides hold; the Move carries the swimmer's own
direction as now, and the server adds the current itself.

## 5. Exploit ledger

1. **A river as a fast road.** Rule B: swim plus current never beats a run.
2. **Carried through a solid or off the map.** The current's step goes through the obstacle
   resolve and the plate's edge hold, as the swimmer's own does.
3. **Carried up a bank or a face.** The slope rule judges the combined step; a face holds the
   body as it does a swimmer.
4. **A trap.** Rule A, and every river ends in still water; the pocket test reads with the
   current (from anywhere in a river a bank can be reached).
5. **A fall as a lift or a free drop.** A fall is a fall (`fall.rs`), never a clamp; the pool
   catches it as any deep water does; nobody is carried up.
6. **Leaving.** A lingering body is carried like any other and saved where it is.
7. **A forged current.** The client sends only its own direction; the server adds the
   current from its own data.
8. **AFK skill-ups.** Only the body's own stroke trains Swimming.
9. **Items drifting.** Corpses and bags lie on the bed; nothing moves them.
10. **Kiting from the water.** Unchanged: a land mob at the shore evades, so nothing is
    killed from the water, drifting or not.
11. **Pets used to ferry.** Pets are not carried; they follow their owner.
12. **A hand-edited river.** The data is compiled in with the ground; the boot refuses a
    river breaking rules A, B or 3.1.

## 6. Slices

One build, no wire change, rides with the terrain (recommended):

1. **The river:** the author's `[[river]]` (bed, banks, fords), the sloped level on both
   sides, the surface ribbon, the report's checks, the server and client data and lockstep.
   Swimming, wading, breath and the cushion then work in it with no current.
2. **The current:** the server's push and its rules, the client's prediction, the skill
   rule, the walk soak's random grounds gaining a river (its rules: carried never into a
   solid, off the plate, up a face or faster than rule B), tests, renders, a checklist.

## 7. Not in this design

Bridges (standing on scenery); boats; water creatures; fishing (in still water when it
comes, per GW2's lesson); sound; rivers in other zones; a current in lakes (wind, tides).

## 8. Decisions (user)

1. **Site and size.** One river of about 600 m, from a spring at the eastern range's foot by
   the plateau's north end, west into Scar Tarn; 20 to 30 m wide; one ford. Surveyed and
   rendered first, as the cliffs were, before anything ships. *Recommended.* The ground there
   allows only a gentle fall of a few metres.
2. **Strength.** 0.8 m/s calm to 1.2 m/s fast, mid-stream, slack at the banks, under hard
   rules A and B. *Recommended.* Alternative: up to 1.4 m/s (Minecraft's).
3. **What is carried.** Swimmers (lingering ones too) yes; waders, fliers, pets, corpses and
   bags no. *Recommended.* Alternative: waders feel a weak push too.
4. **Falls.** Allowed, each into a pool at least 2 m deep, so a ride over costs nothing.
   *Recommended.* Alternative: no falls in the first river (the candidate ground has room for
   little more than a step anyway).
5. **Crossings.** Fords where a road or the wanderers' map needs them; no bridges until a
   body can stand on scenery. *Recommended.*
6. **Training.** The current never trains Swimming; only the body's own stroke does.
   *Recommended* (an AFK farm otherwise).
7. **Order.** Both slices together on `feat/swimming-air`, shipping with the terrain.
   *Recommended.* Alternative: the river first with no current.

## Sources

- [GW2 forum: Flowing Water with Currents in Janthir Wilds](https://en-forum.guildwars2.com/topic/150915-flowing-water-with-currents-in-janthir-wilds/)
  (through a search summary; the forum refused the fetch)
- [Minecraft Wiki: Water](https://minecraft.wiki/w/Water) (the Current section)
- [Warcraft Wiki: Swim](https://warcraft.wiki.gg/wiki/Swim) and
  [River](https://warcraft.wiki.gg/wiki/River)
- [EQEmu: zone/water_map.h](https://github.com/EQEmu/Server/blob/master/zone/water_map.h)
- Not reachable: the Project 1999 wiki, the GW2 wiki, UESP (Skyrim's rapids).
