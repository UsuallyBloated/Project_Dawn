# Session 2026-12-16 (night): a sky and a solar system

*User: "Our game needs a solar system and a sky box. I bet you could do it. Read this project lore
as a point of reference! ... Maybe we can find out how most games make them." Unattended, the user
back in the morning.*

## What was done

1. **Read the lore** for the sky: one moon ("a night with no moon", full-moon nights, the Ashfang
   arena at the Heartmonth full moon), the 360-day calendar with Solrath's Vigil on the longest
   night, the Architects' notation "calibrated to star positions that predate current star charts
   by three to five thousand years", the eighteen-month "sky was wrong" event of the Calibration
   State, the seven-yearly Architect Alignment, the observatories.
2. **Researched how games build skies** (a sub-agent, sources read): EverQuest's two panning dome
   layers with compiled gradients and the sun and moon between them; WoW's skybox models and
   time-keyed light tables; Morrowind's layered domes and moon-phase textures; Minecraft's eight
   phases; BeamNG's catalogue stars and sun-lit moon phase; Godot's sky-shader trap (any parameter
   change re-makes the ambient light). The design doc's section 1 has the table and the URLs.
3. **Built a prototype** on `feat/sky` (client `232236d`, worktree `F:\Projects\Project_Dawn-sky`,
   local): `assets/materials/sky.gdshader`, `data/sky_catalogue.gd`, the painting half of
   `autoloads/time_of_day.gd` (its public face unchanged), the scene's sky resource, and two tool
   additions (`shoot_zone.gd`: `day=`, `wrong=`, `fov=`, `look=`; `bench_sky.gd`). Design doc
   `docs/design/sky_and_solar_system.md` on the branch: research, lore ties (every name a
   proposal), exploit lens, performance, ten decisions.
4. **Rendered** today's sky (`F:\Projects\terrain_sample_renders\sky_before`) and the prototype
   through four passes (`sky_v1` to `sky_v4`; `sky_v4` is the set to look at: noon, golden hour,
   sunset, dusk, a full moon rising, full and new moon nights, the pole star, a half moon, a
   gibbous moon, crescents, the planet, the sky as the Architects charted it, midwinter noon).
5. **Measured**: about 0.17 ms a frame more at night on the dev machine, a little less by day.
   All 26 client checks pass on the branch.

## Found

- **A likely cause of "the sun seems to shine through the world"**: the sun's light faded by the
  hour, not its height, so it lit the world from under the ground for two hours after sunset and
  before sunrise. Recorded on that To-Do entry; the prototype fades it by height.
- The amber day fog was mixed into 40% of the sky (`fog_sky_affect`), turning every sunset pink;
  the prototype takes the fog's colour from the sky's horizon and the mix down to 10%.
- `world_calendar.md` says the game runs at 24x real time; it runs at 72x (20-minute days).
- "Heartmonth" (the Ashfang map) is not one of the calendar's twelve months.

## Left for the user

The look, and the ten calls in the design doc's section 7. Golden hour reads lilac, not gold;
left for tuning with the user looking. Nothing merged, pushed or exported.
