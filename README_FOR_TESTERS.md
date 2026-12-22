# Project Dawn — Pre-Alpha Tester Guide

Welcome, and thank you for kicking the tyres on **Project Dawn**.

This is a **pre-alpha multiplayer** build. There is a real server now: your character lives
on it, other players are actually there, and the world keeps running when you log off. The
rough edges are real and the point of this build is to find them.

**Your character can be wiped at any time.** Treat anything you build as throwaway.

> **New-look build (December 22, 2026).** New this time: **every window, bar and button has
> been redrawn** in dark iron and frost blue, and the launcher has a painting behind it. The
> keys are the same, with two changes: **P no longer opens anything**, because what you wear is
> now in the Character window (**C**), and **I opens that same window**, because your inventory
> is now the column down its right side (a bag still opens as a small window of its own, beside
> it). A few buttons have new names (a loot window's **Take
> all**, a group invitation's **Follow**). **Experience is a bar and never a number**: the chat
> says only "You gained experience.", or "You gained party experience." in a group. **Esc > Options > Interface > UI Colour** recolours
> the whole UI if blue is not your colour. A label that is cut off, a window that opens on top
> of another, or a key that does something it should not: those are what we want to hear about.
>
> **Coldrun build (late December 2026).** New then: **the town has moved to the coast.**
> New characters arrive in **Coldrun**, a walled harbour town on the Sundered Bay under the
> Anvil (`/loc` about -735, 820): a market on a terrace, the upper town and a chapel above
> it, a quay and a harbour below, fisher cottages on stilts, a shipyard outside the Shore
> Gate. Everyone who serves you lives there now. The old crossroads town is **the Old
> Watch** (`/loc` 0, 0), a tower and waystation on the roads; a character made before this
> build is still bound there until it binds again in Coldrun. The harbour road joins the
> two. The newbie camps moved with the town.
>
> **December 16, 2026 build.** New then: **the coast**. About a kilometre south-west of
> the town the land runs down to **the Sundered Bay** (`/loc` about -735, 1000): a sand beach
> between rocky headlands, with a wreck, upturned boats and driftwood on it. **The Mere
> Outflow** carries the Town Mere down to the bay. Swim far out and you reach **the open sea**:
> see "You can swim" below.
>
> **Mid-December 2026 build.** New then: the town stands on a rise, and **the Coldrun**
> runs the length of the zone, from the north door through the Greywood, down a **gorge**
> beside the north road's pass, and past the town into the Town Mere. **Three bridges** cross
> the rivers, and **the Great Tor**, south-east of the town, is a climb of more than a hundred
> metres. Druids, Shamans, Enchanters, Rangers and Beast Masters get **Enduring Breath**.
>
> **Early December 2026 build.** New then: **cliffs and big rocks** across the meadows,
> **water you can swim in** (two lakes and a river with a current), a **bridge** and two
> **lookout tors** you can climb (you can jump onto anything solid now: crates, barrels,
> walls, rocks), other
> players drawn **sitting, crouching and swimming**, and falls that hurt by their height.
>
> **November 2026 build.** The world was rebuilt on 2026-10-25 and every account made
> before that day was erased with it; anything registered since still exists. If your
> last visit was earlier, **register a fresh account**: the old name and password are
> gone, which is expected, not a bug. New since then: **a starting zone a hundred times
> the size** (four kilometres across, with a walled town, a forest, and somewhere to walk
> to), hills (and falls that hurt), food and water, factions, a trade window, your gear
> going back on when you loot your corpse, and a lot of server-side tightening. The login screen's bottom-right corner
> names the build; `/version` in chat prints it, and a bug report should quote it.
> If your hotbars show macros you never made, close the game and delete
> `social_hotkeys*.json` and `spell_bar*.json` from
> `%APPDATA%\Godot\app_userdata\Project_Dawn\`.

---

## Step 0: Tailscale (you cannot connect without this)

The server is not on the public internet. It sits on a private network called a **tailnet**,
and you have to join it before the game can reach it.

1. Ask the operator for an invite to the tailnet. You will get an email or a link.
2. Install Tailscale from **https://tailscale.com/download** (Windows).
3. Sign in with whatever account the invite went to, and accept.
4. Leave it running. The tray icon should say you are connected.

To check it worked, open PowerShell and run:

```
ping 100.93.108.112
```

Replies mean you are on. Timeouts mean Tailscale is not connected, and nothing below will
work until it is.

> Tailscale only carries traffic to this tailnet. It is not a VPN for your general browsing
> and it does not route the rest of your internet through anything.

---

## System requirements

- **OS**: Windows 10 or 11 (64-bit). Mac and Linux builds will follow.
- **CPU**: Anything from the last decade. Single-threaded performance dominates.
- **GPU**: Discrete or modern integrated, supporting Vulkan / Forward+. Roughly 2017 onward.
- **RAM**: 4 GB free.
- **Disk**: ~250 MB.

---

## Install and launch

1. Unzip the build wherever you like. Desktop is fine.
2. Keep `ProjectDawn.exe` and `gdext_net.dll` **in the same folder**. The game will not
   connect without that DLL beside it.
3. Double-click `ProjectDawn.exe`.

No installer, no auto-update. For a new version, delete the folder and unzip the new one.

**`CHECKLIST_FOR_TESTERS.md`, in the same folder, is a route through your first evening with a
box per step.** Open it in Notepad, tick the boxes as you go, and paste or attach it in our
Discord at the end of the night. This guide is the reference; that sheet is the plan.

`ProjectDawn.console.exe` is the same game with a console window attached. Ignore it unless
you are asked for it while chasing a bug.

---

## First connection

You land on a **login screen**: the form is in a panel at the right, and the build you are
running is named in the bottom-right corner.

1. **Server**: it defaults to `127.0.0.1:8765`, which is wrong for you. Replace it with:

   ```
   100.93.108.112:8765
   ```

   It is remembered after the first time.
2. **Register** with a username and password. This creates your account and logs you
   straight in. Use **Log In** on later visits.
3. **Create a character.** Names accept **letters, apostrophes and backticks only**, 2 to 24
   characters. Digits, spaces and punctuation are rejected.
4. Pick a race from the list and a class from the grid of emblems (each shows a line about
   itself as you choose) and press
   **Create**. The new character is the one chosen in the list: press **Play**. With
   several characters, click one (or use the Up and Down keys) and press **Play** or
   Enter; a double click plays it too. Every character is born wearing a ragged shirt, ragged pants
   and a trainee's weapon of its class: NO DROP, worth nothing to a merchant, and back on
   your body when you loot your corpse.
5. You land on a screen that shows your character and `Connected. Press Enter World to
   begin.` Press **Enter World**.

> **Delete** on the character list asks before it deletes. On the Enter World screen the
> only other button is **Quit**; there is no way back to the character list without
> starting the game again. (Older builds also had `Host Game`, `Join Game`, `Test Room`
> and `Delete Save`; they are gone.)

---

## Death works like EverQuest, and it will surprise you

This is the single biggest thing to know before you play.

- **When you die you drop everything.** Gear and coin stay on your **corpse** where you fell.
  You respawn with nothing, at your bind point (the town until a Soul Binder or your own
  Bind Affinity moves it).
- **You have to go and get it.** Walk back to your corpse and loot it. Only you can loot
  your own corpse. **Take all puts your gear back on** where it was worn; anything whose
  slot is already taken goes to your bags.
- **Corpses last 7 days**, so you can log off and do the corpse run tomorrow.
- **You lose XP**, and enough deaths can drop you a level. There is a floor and a grace
  period at low level.
- **Clerics and Paladins can resurrect you** and refund part of the lost XP. **A
  resurrection leaves you weak**: a quarter of your health, no mana and lower stats for
  five minutes, as in EverQuest. Make sure the spot is safe before you accept.
- **Falling hurts.** A drop of more than 2 metres costs health set by its height alone, and
  more the higher it is: about 10 from 10 m, 50 from 20 m, 120 from 30 m. So a tough
  character walks away from a drop that kills a new one (a level 1 dies from about 16 m).
  The corpse lies where you landed. Cliffs of 18 to 30 m stand in the meadows now, the
  nearest some 450 m from the Old Watch, and the Wraith Gate's is 60 m. Deep water breaks a fall.
- **The world is big now.** The nearest monsters are under a minute's run from the town
  gates, the furthest five or six minutes, and a road leaves each gate. Bind your soul with Sister
  Maelis before you go far: a death far out is a long walk back to your corpse.
- **Coldrun is built on three levels, and everyone you need is in it.** You arrive in the
  market by its cross. Elara's stall and Brom's shop are on the market. Down the stairs to
  the south is the quay: Thalia keeps the counting house there and Hadrik's forge is at its
  west end. Up the stairs to the north is the upper town: Sister Maelis serves Vethis in the
  chapel, and Aldric the Guard stands by the Charter Gate, where the harbour road leaves for
  the Old Watch. Four gates: the Charter Gate (north-east), the Water Gate (east, onto the
  shore), the Shore Gate (west, to the shipyard and the dunes) and a postern behind the keep.
  **Right-click the notice board** in the market to read who is paying for what and where
  it is, and the **signposts** outside the Charter Gate and round the Old Watch for what lies
  down each road.
  Lamps and windows light at dusk and go dark at dawn. A plank walk runs out over the harbour
  to the fisher cottages on stilts.
- **Walls, houses, trees and rocks are solid.** You stop at them and slide along them; use
  the town's gates and a building's doorways. They also block spells and arrows: a cast at something behind a tree or
  a house says `You cannot see your target.` and costs nothing, so step to one side. **Anything
  solid can be stood on**: jump onto a crate, a barrel, a wall, a rock or a cart, and climb
  taller things one onto the next. You stand level with the top, even on a rounded rock. Tree
  tops are not solid; you pass through them. Some things are built to be climbed: three bridges (the Tarn Bridge on the north road,
  `/loc` 340, -85; the covered Barrow Bridge on the west track, `/loc` -21, 125; the Eastrun's
  humpback, `/loc` 693, -1260; you can also swim under each, between its piers), the Great Tor
  (`/loc` -580, -1000), a stack of ledges more than a hundred metres high, the two lookout tors, eleven tiers of rock to climb a jump or a step at a time (`/loc`
  292, -226 and 228, 414), the Ossuary's dais, and the steps at the Wraith Gate and the
  Broken Crypt. You step up half a metre without jumping; a jump lifts you a little over a
  metre. Monsters are stopped by
  the same things; one that cannot get to you `evades` your attacks until it can, or gives
  up and walks home. This is new, so **do** report anything you get stuck on, pulled through
  or pulled back at, with a `/loc`. Inside a building the camera stays in the room with
  you; say so if it ever ends up outside a wall, and where. Grass blocks nothing (and
  there is far less of it than there was). Bones are solid piece by piece: you
  step over the low ones and a small skeleton, but a big skeleton's ribs stop you.
- **You need food and water.** Hunger and thirst tick down slowly (a loaf of bread lasts
  about 48 minutes, a flask of water about 36), and the game eats and drinks from your bags
  on its own, so keep some in them. Out of food your health stops regenerating, out of
  water your mana, and either stops your stamina. Nobody starves to death. The bars sit
  under your character bar.
- **You can swim.** Scar Tarn, the lake under the long cliff north-east of the town (`/loc`
  478, -890), is deep. Walk in and you float. Forward swims where the camera looks, **Space
  rises and Shift dives**, and you gather way and drift to a stop instead of stopping dead.
  Under water a bar shows your air (30 seconds at first; more as your Swimming skill grows,
  which it does by swimming). When the air is gone you drown, a little at first and then
  fast, so come up. Monsters do not follow you into deep water and cannot be hurt from it.
  A fall into deep water costs nothing. You can sit afloat or under water to rest (a caster
  meditates there, and with Enduring Breath under it), and `/camp` there. **The
  Eastrun**, a river east of the town, runs into Coldrun Mere (`/loc` 732, -1160). **The
  Coldrun** runs the length of the zone: from the north door through the Greywood, down a
  gorge on the west side of the pass (the north road runs along its lip; a fall into the gorge
  lands on its dry bank, not the water, and can kill), to the Meeting Pool (`/loc` 350, 60) and
  past the town to the Town Mere (`/loc` -275, 110). A river's current carries a swimmer
  downstream (not someone wading), and you can always swim against it, slowly. **Enduring
  Breath** (Druid 6, Shaman and Enchanter 12, Ranger 20, Beast Master 25) lets you, or a friend
  you cast it on, breathe under water for up to 27 minutes. **The Sundered Bay** is the sea: it
  shelves gently from the beach to about 15 m deep. Far out (south of `/loc` north -1550, or north
  -1750 toward the bay's eastern end) is **the open sea**: deep water, and swimming there never
  tires you; the sea ends at the edge of the map. A body that dies in the bay lies on the sea bed below it,
  no deeper than you can dive to loot it; out in the open sea it can lie deeper.
- **Other players are drawn as they are**: sitting, crouching, swimming, flying (a GM), or
  lying still when they feign death.

---

## Default controls

| Key | Action |
|---|---|
| **W A S D** | Move |
| **Space** | Jump; in the water, swim up |
| **Shift** | In the water, swim down |
| **X** | Crouch |
| **Z** | Sit / Rest (boosts HP/MP regen; suppressed in combat) |
| **Right-click + drag** | Camera control |
| **Right-click** (tap) | Interact: talk to an NPC, loot a corpse or bag, inspect a player's gear |
| **Left-click** | Click-target an enemy, NPC or corpse (targeting only — right-click interacts) |
| **Tab** | Cycle target |
| **F1** | Target self |
| **F2** to **F6** | Target group member 1 to 5 |
| **Q** | Toggle auto-attack |
| **Enter** | Open chat input |
| **/** | Open chat input with the slash already typed, ready for a command |
| **C** or **I** | The Character window: who you are, what you wear, your stats, skills and factions, and your inventory down its right side |
| **K / B / J** | Tradeskill / Spellbook / Quest Journal |
| **Esc** | Options menu |

Rebindable in **Options > Keybinds** (click an action's button, then press the new key; it is
kept from then on, with no Apply), except Enter, Numpad Enter, the slash key and Escape, which
the chat and menu systems own.

---

## Logging out properly

Your character lives on the server, so there is no save file to worry about. But **how** you
quit matters.

- **To log out cleanly:** use **Quit Game** in the Options menu.
- **The window X button is a deliberate crash simulation.** It kills the window with no
  clean logout, so the server keeps your character in the world for about 30 seconds,
  vulnerable, and refuses your own re-login during that window. This is intentional, for
  testing the linkdead system. It is not a bug.
- **After a crash or the X button, allow up to about 45 seconds before your login is
  accepted again:** the server needs up to 15 seconds to notice the connection is gone, and
  the 30-second linger starts from there. A refused login inside that window is the
  linkdead guard working; just try again.

Progress is written every minute, and a planned server restart saves everyone first and
says so in chat, so a restart costs nothing. A server crash can still lose up to a minute
of position, HP and XP; most item and coin moves (a drop, a pickup, a trade, a bank visit,
a quest reward, your corpse) are written the moment they happen. A clean logout flushes
immediately.

---

## Known rough edges

Please **do** still report these if you hit them, with any extra detail. Knowing they are
known just saves you writing them up from scratch.

- **Nine spells exist in the client but not on the server yet**: the seven zone teleports
  (there is one zone), Exsanguinate and Camouflage. Casting one says so and costs nothing.
  A `Your spell fizzles!` is a different thing: a low casting skill, and it costs a quarter
  of the mana, as in EverQuest.
- **Bard songs are new.** A song takes 3 seconds to sing and costs nothing; the server
  pulses it every 6 seconds and each pulse lingers 12, so a bard keeps several up by
  twisting. The numbers are still being tuned; say what feels off.
- **Tradeskills (mining, crafting, skinning) are not available online yet.** They refuse with a
  clear message rather than pretending to work.
- **No sound at all.** Combat, spells, ambience and music are all coming.
- **No mounts or weather** yet. Factions are new: `/con` your target to see how it
  regards you. PvP exists only as a `/pvp on` toggle for testing; both sides must turn it
  on.
- **No player portrait.**

---

## What to hammer on

**The checklist (`CHECKLIST_FOR_TESTERS.md`) walks you through all of this in order, with a
box per step.** The loose version, if you would rather roam:

- **Group up** with someone and check XP split, loot rights and the group window.
- **Die on purpose**, then do the corpse run. Check your gear all came back.
- **Fill your bags**, use the bank, trade, buy from vendors, and see if any coin or item
  count goes wrong.
- **The bank changed in this build.** A vault slot now works like a bag slot: left-click
  lifts an item onto your cursor or places the one you hold, onto a filled slot it merges
  or swaps. A pouch can be banked with everything in it (pick it up and click a vault
  slot), and a right-click on a banked pouch opens it. Try to make something double or
  vanish.
- **Take a quest to completion** and check the reward actually arrives.
- **Log out and back in** after anything significant, and confirm the world remembered.
- **Pets and charms changed this week**: send a pet in alone and let it die, charm something
  and let the charm run out (it comes back angry, at you), and watch for anything that pays
  out when it should not.
- **Climb the hills and jump off things** (carefully), and check the damage line against the
  drop; cast at something on the far side of a ridge and expect a refusal.
- **Climb a lookout tor to the top, swim the Coldrun upstream, stay under water until the air
  runs out** (then come up), and tell us where you got stuck, fell through something, or
  stood where you should not be able to.
- **Walk the beach and swim out to sea until you tire**, then turn back, and tell us anywhere
  the land and the water do not meet cleanly.

Anything that vanishes, duplicates, or gives you something you should not have is the
highest-value bug you can find.

---

## Chat and useful commands

The chat line keeps its channel: type `/g` (group), `/say`, `/shout`, `/ooc` or `/tell Name`
once and everything after it goes there until you switch. `/r` answers the last tell you
got, and **Tab** in an empty chat line addresses it for you.

| Command | What it does |
|---|---|
| `/con` | Consider your target: how its faction regards you, and how the fight would go |
| `/loc` | Your position, for bug reports and for meeting up: metres north, then west, then height, as EverQuest printed it (negative is south or east). `/loc raw` gives the world's x, y, z |
| `/ping` | Round trip to the server and packet loss, for lag reports |
| `/camp` | Sit first; a 30-second logout to the desktop, the EverQuest way |
| `/pet attack`, `/pet follow`, `/pet guard`, `/pet back` | Pet commands; the pet window has buttons for them |
| `/stopsong` | Stop the song you are singing |
| `/inspect` | Your targeted player's gear (a right-click on them does the same) |
| `/version` | The build you are running, for bug reports |

---

## How to report a bug

**Easiest path:** in-game, **Esc** then **Report a Bug**. That opens our Discord in your
browser:

> https://discord.gg/xpAv5Ra4aT

Please include:

1. **What you were doing** when it happened.
2. **What you expected** versus **what actually happened**.
3. **The debug log**, attached:
   - `%APPDATA%\Godot\app_userdata\Project_Dawn\debug.log`
   - Paste that into the Windows Explorer address bar and it opens the right folder.
4. **A screenshot or short clip** if it is visual.
5. **Roughly what time it happened**, which lets us match it against the server log.
6. **If it felt laggy** (rubber-banding, swings or spells landing late): type `/ping` in
   chat and copy the line it prints, `Round trip to the server: N ms, packet loss N%.`

Crashes, soft-locks, items disappearing, quests stuck, odd damage numbers, anything that
feels wrong. We want all of it.

---

## Troubleshooting

**Cannot reach the server / login fails immediately.** Tailscale is almost certainly not
connected. Check the tray icon and re-run the `ping` from Step 0.

**Login says "this copy of the game is out of date".** You are running an older zip than the
server needs. Get the newest build; nothing is wrong with your account or your characters.

**Login and character select work, then Enter World hangs.** That is the network path for
the game world specifically. Report it, and mention that login worked, which narrows it down
a lot.

**The game will not start, or connects but nothing happens.** Check `gdext_net.dll` is in
the same folder as `ProjectDawn.exe`.

**UI too small or too large.** **Esc > Options > Graphics > UI Scale**, drag between 75% and
150%, then **Apply**. The HUD scales, the 3D world does not, and the setting is kept for every
later login. If the whole window is wrong, change **Window Mode** and **Resolution** in the
same panel.

---

Thanks for testing. Have fun, and break things.
