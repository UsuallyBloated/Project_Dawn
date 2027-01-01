# Project Dawn

A multiplayer MMORPG inspired by classic EverQuest-era games. **Two repos:** a Godot
4.4 client (this repo) and a Rust authoritative server (`F:\Projects\server`).

> Note for Claude: playtest feedback lands in `docs/playtest_notes/` — skim it before
> starting a session. You're doing great work; thanks for the care.

> Please do the required research and dont fabricate answers.

> Please minimize the amount of em-dashes and also the ←/→ arrows.  People use these very rarely and they look odd to us. 

> I need you to be vigilant of potential exploits that the player could use to break the game.  This is critical as any exploit, no matter how large or small, can be the comple undoing of this project.  Also keep in mind the tools that we are using for development; these might seem like exploits but they are critical tools for saving time while testing.
---

## Commands

### Client (this repo — Godot 4.4, GDScript only, no C#)
- Run from the editor (open project in Godot 4.4), or headless:
  `godot --path f:\Projects\Project_Dawn`
- Debugging: see the **Debugging / chasing bugs** section below.
- Tester instructions: `README_FOR_TESTERS.md`

### Server (`F:\Projects\server` — Rust, toolchain pinned to 1.95.0)
- Run:   `cargo run -p projectdawn-server`  (auth WebSocket on `0.0.0.0:8765`)
- **Playtest run (dev commands):** set `PD_DEV_CMDS=1` or the dev-gated handlers
  (`HealSelf`/`DamageSelf` behind the Test Panel's **Full Heal** etc.) are silently
  ignored server-side — the client fills the bars optimistically but the server doesn't,
  so Full Heal looks like it works and doesn't. PowerShell:
  `$env:PD_DEV_CMDS=1; cargo run -p projectdawn-server`. (`/pvp on` is *not* dev-gated, so
  it works regardless — which masked this.)
- Test:  `cargo test`                       (~30s including build)
- Build: `cargo build --release`
- DB:    SQLite `world.db`; `sqlx` auto-applies migrations on first boot. **Never edit a
  migration that has shipped, not even a comment** (sqlx checksums the bytes and the server
  then refuses the host's database; rule S5 in `docs/reference/invariants.md`). A change goes
  in a new migration, which adds its line to `SHIPPED_CHECKSUMS` in `tests/migrations.rs`.
- Dev helper: `scripts/dev-run.sh` (sources `.env` — put `PD_DEV_CMDS=1` there)
- **Windows run wrapper: `scripts/run-server.ps1`** — `.\scripts\run-server.ps1` (dev commands
  OFF, the hosted / GM-playtest mode) or `.\scripts\run-server.ps1 -Dev` (`PD_DEV_CMDS=1`, dev for
  everyone). Streams live to a unique `logs/server_<timestamp>.log` (never overwritten on restart)
  **and** `server.log`, and regenerates `world_report.html` on exit. Preferred over the raw
  `cargo run` for playtests, since it stops losing logs across restarts.
- **Ops bins (the crate has 6 binaries, so `--bin` selects — the plain
  `cargo run -p projectdawn-server` still runs the server via the `default-run` manifest key):**
  `--bin admin_report` (read-only: accounts + characters incl. soft-deletes, per-char
  coins/inventory, and the newest GM action audit rows → console + a local `world_report.html`),
  `--bin grant_gm -- <username> on|off` (set per-account GM; no args = list),
  `--bin reset_password -- <username>` (new password printed once, sessions purged),
  `--bin admin_account` (no args = list; `-- ban <username> [reason]` / `-- unban <username>`),
  and `--bin invite` (no args = list; `-- new [n] [note]` mints codes shown once; `-- revoke
  <code>`; on `feat/public-hosting` until cutover).
  The four that write open the DB with `mode=rw` and never create one: run them from the
  directory that holds `world.db` (on the R720 that is `/opt/projectdawn`, NOT the source tree)
  or set `PROJECTDAWN_DATABASE_URL`. Full detail in `docs/reference/commands.md`.
- **GM playtest (dev commands OFF, only `is_gm` accounts get tools):** `PD_DEV_CMDS` enables dev
  commands *only* when it equals exactly `"1"`, so to run with them off, unset it or set anything
  else. PowerShell (note: bare `null`/`false` are not literals — use `$null`/`$false` or a string):
  `Remove-Item Env:\PD_DEV_CMDS -EA Ignore; cargo run -p projectdawn-server`.

### Hosted server (the R720) — live since 2026-08-10

There is now a **real hosted server**, not just localhost. A Dell PowerEdge R720 in the
basement runs Ubuntu Server 26.04 and serves the game over a private **Tailscale** tailnet at
`100.93.108.112` (auth TCP 8765, world UDP 7777). It runs under systemd as the `projectdawn`
service account from `/opt/projectdawn`, starts itself after a reboot, and backs up nightly.

**This changes where a playtest can happen.** Local `cargo run` is still the dev loop; the
R720 is where anything involving another person happens.

| Doc | Covers |
|---|---|
| `docs/deployment/server_operations.md` | **Start here.** Running, updating, recovering, triage. |
| `docs/deployment/inviting_a_player.md` | Onboarding one tester. |
| `docs/deployment/r720_host_setup.md` | How the machine was built, and why. |
| `server/docs/deployment_linux.md` | Deploying the app to a fresh Linux box. |

Three things to know before touching it:

- **It runs with `PD_DEV_CMDS` unset.** Dev tools come from per-account `is_gm` instead, which
  rides the signed connect token. Verify `dev_cmds=false` on the boot log line after **every**
  start; `true` means every connected player has `/give`, mob spawning and instant levels.
- **It deploys from GitHub, not from your working tree.** A server change only reaches it
  after being committed **and pushed**. The host tracks `fix/xp-leveling-overflow`, not the
  default branch. (A stale deploy on 2026-08-08 was running a six-week-old `main` with none of
  the Phase 1 exploit gates in it; the only symptom was a missing field in one log line.)
- **Shutdown is graceful since build `6c2bc45` (deployed 2026-10-23 21:48 UTC).**
  `systemctl stop`/`restart` saves everyone and tells them before closing (see
  `server_operations.md`, "Stopping safely"); an older build discarded up to 60 s of
  position, HP, XP, inventory and coins for everyone online. Still get people to log out
  first: it costs nothing, and a crash is never clean.

### Shipping a change to the R720

Client and server changes travel **different paths**. Client-side edits never touch the R720.

**Server change** (`F:\Projects\server`), reaches players after a restart:

```
git push                                  # from the dev box
# then on the R720:
sudo -u projectdawn -H bash
cd /opt/projectdawn/src && git pull && cargo build --release
exit
sudo systemctl stop projectdawn           # BEFORE the cp — see below
sudo -u projectdawn cp /opt/projectdawn/src/target/release/projectdawn-server /opt/projectdawn/projectdawn-server
sudo systemctl start projectdawn
journalctl -u projectdawn -n 20 --no-pager   # confirm dev_cmds=false + the new build= sha
```

Two traps, both hit in real deploys: forgetting the `cp` entirely (systemd runs
`/opt/projectdawn/projectdawn-server`, not the one under `target/release/`), and running the
`cp` while the service is up — Linux refuses to overwrite a running executable
("Text file busy", hit 2026-08-27), which is why the stop comes BEFORE the copy.

**Client change** (this repo), reaches players only via a **new build**:

```
git push
# re-export from Godot into builds/
#   confirm the export log shows: [BuildStamp] stamped <sha>
# send the new zip to testers
```

The R720 needs nothing. Testers keep running whatever executable they last received, so a
client fix is not live until they have a fresh build.

**Every export is stamped automatically** by `addons/build_stamp`, which derives the commit from
git at export time and injects it into the build. Nothing to remember and nothing to bump by hand.
A tester's build identifies itself three ways: bottom-right on the login screen, in the `debug.log`
header, and via `/version`. Three things worth knowing:
- **`UNSTAMPED BUILD` in red on the login screen means the addon is disabled.** Godot silently
  disables an addon whose script fails to load, and rewrites `project.godot` to match, so the
  `[editor_plugins]` enable line must stay committed. A build that can't identify itself is a
  broken build, not a cosmetic problem.
- **The stamp fingerprints `gdext_net.dll` separately** from the commit sha, because the DLL is
  gitignored and hand-copied into `builds/`. A client on a clean commit can still carry a stale
  wire layer, which presents as a server bug.
- **`-debug` after the sha (amber on the login screen) means a DEBUG export.** The editor's
  Export dialog ticks "Export With Debug" by default; the command on record uses
  `--export-release`. The game files are identical and the engine is the debug one; never send
  one (found 2026-11-06, when a debug export read as a normal build).

> Don't modify anything above `F:\Projects\`.

---

## Secrets and paid services (absolute rules)

- **The private key folder.** API keys live in a private folder outside both repos. Its path
  is written only in `.claude/hooks/secret_paths.local.json`, which git ignores; never write
  that path anywhere else (no doc, commit, chat, artifact or log). **Claude never reads,
  lists, copies, prints, uploads, commits or pushes anything in that folder, under any
  condition.** Nothing needs it to: our own Meshy client (`.claude/hooks/meshy_client.py`)
  and the spend gate read the key themselves, outside any tool call. A PreToolUse hook
  (`.claude/hooks/meshy_spend_gate.py`) refuses any tool call that names the folder or the
  key file, and any shell command or new script that would reach the key or run the client
  outside a Meshy tool call. Never edit, disable or work around that hook, and never spell a
  path or name in pieces to get past it.
- **Meshy spending.** Never spend more Meshy credits than the account holds, and every paid
  call waits for the user's approval. The same hook enforces it (live balance check,
  worst-case prices, unknown tools refused), and the client checks the balance again itself.
  Never call Meshy's API outside the Meshy tools. **The price tripwire**
  (`.claude/hooks/meshy_tripwire.json`, written when a task cost more than expected) blocks
  every paid call until the **user** reviews and clears it; Claude never touches it. Only
  `meshy_client.py` may contain Meshy's API address (the user's narrow exception,
  2026-10-14), and every change to it is shown to the user before it runs. When Meshy changes
  anything, follow "When Meshy changes something" in `docs/design/meshy_asset_pipeline.md`.

---

## Debugging / chasing bugs

The fastest way to chase a bug is the **in-game debug console** (`scripts/debug_console.gd`)
— a live, in-memory tail of `DebugLog` shown inside the running game. No alt-tabbing to
read `debug.log`, and it keeps working even if file IO is broken (it reads
`DebugLog.recent_lines` + the `line_emitted` signal, not the file).

- **Toggle:** backtick `` ` ``; `ESC` closes; `/console` in chat is a fallback for
  when the keybind isn't reaching the game window. Intentionally *not* rebindable — it's
  a diagnostic tool, not a gameplay control. (`F2` used to toggle it too, but is now EQ's
  "target group member 1" — see `docs/concepts/controls/`.)
- **Color-coded by level:** ERROR (red), WARN (yellow), COMBAT (blue), info (gray).
- **The loop:** instrument the suspect path with `DebugLog.info/warn/error/combat(msg)`,
  run the game, and watch it live in the console. Lines also persist to `debug.log`
  (rotates to `debug_prev.log` at 2000 lines) for after-the-fact reading. A tool run
  (`godot -s tools/...`: every check, probe and screenshot) writes `debug_tool_run.log`
  instead, so running a check never starts the player's log over.
- Especially valuable here because it's a client/server game — there's no easy debugger
  across the wire, so logging the live path is often the only window into a bug.

### Cheap subagents (delegate mechanical work)

Two read-only project subagents live in `.claude/agents/`. Prefer them over doing the
work in the main session, which runs on the expensive model:
- **log-scanner** (Haiku): grep `server.log` / `debug.log` for a pattern and report hits.
- **doc-sweeper** (Sonnet): "everywhere we documented X" sweeps of `docs/`.
Keep the main model for design, code, and any exploit or verification work.

---

## Architecture: two repos, one game

- **Client** (this repo): Godot 4.4. Nearly all gameplay lives in ~50 autoload singletons.
- **Server** (`F:\Projects\server`): Rust authoritative server. Auth (Register / Login /
  CharList / Char{Create,Delete} / Logout over WebSocket) **plus a live world UDP
  simulation** (renet, 20 Hz): server-authoritative movement, combat, regen, enemy AI,
  pets, inventory/equipment, four-tier currency + coin loot drops, group state + loot
  rights, passive skills, XP/leveling, player corpses + resurrection, quests. Wire
  protocol is **PD_W0036** (`crates/protocol`; since the vehicles, 2026-12-25); the client
  bridges it via the `gdext_net` GDExtension (source in the server repo, shares the
  `protocol` crate). (This line was "auth-only, world not built" through ~early 2026 — long stale.)
- **The project is multiplayer-only.** There is no supported solo mode — don't scope
  features or tests around a solo path. The offline code was removed 2026-11-01.
- **Before any change that crosses the wire**, read the canonical contract:
  `docs/concepts/architecture/README.md` → `server/docs/server_design.md`. That covers
  networking/RPCs, save persistence (`autoloads/save_manager.gd`), and the
  server-authoritative state on `PlayerStats`, `Inventory`, `Equipment`, `QuestManager`,
  the passive skill trackers, `Combat`, and `Loot`.

### Known client↔server drift to watch
- Spells exist in **both** GDScript (`data/spell_definitions.gd`) and server `spells.toml`
  — adding/editing one without the other causes drift. Recounted 2026-10-08: the client has
  156 spells, `spells.toml` has 135, so **21 are client-only** and are refused server-side as
  an unknown spell (no effect; since 10-02 no mana is taken either). All 21 need something the
  server does not model yet (ports, prestige classes, damage over time, mana drain, stealth);
  no pet spell is among them since Warder's Mend was ported on 10-07, and Torpor joined the
  server on 10-08 — see the To-Do "Client-only spell backlog". **Check it with
  `tools/check_spell_lockstep.gd`** (see `docs/reference/commands.md`): it compares every
  field the server carries and exits 1 on drift. On 2026-10-05 the 133 shared spells showed
  ZERO drift. *(The check used to excuse Bard songs' damage and heal fields because their
  pulses were client-side; since the song rework of 2026-10-20 the server carries every song
  field and the exception is gone. Recounted then: 158 client, 142 server, 16 client-only,
  zero drift.)* *(Recounted 2026-11-10 with the check: 158 client, 149 server, **9
  client-only** (the seven zone ports, Exsanguinate, Camouflage), zero drift; the seven
  prestige spells and the two DoTs joined the server with factions and the spell batch.)*
  `tools/export_spells.gd` (Godot editor) is the intended regen path but is stale.
- *(Closed 2026-06-22: leveling used to be client-local and provisional. The corpse epic's
  Slice 0 moved XP + leveling server-side — `world/progression.rs::award_xp` is the single
  choke point and the client mirrors `XpGained` / `LevelUp`. The per-level stat tables are
  kept in **lockstep** on both sides (`char_data::level_gains` vs `CLASS_LEVEL_GAINS`) and
  anchor-tested, so editing one without the other IS still live drift to watch.)*
- *(Closed 2026-10-04, playtested 2026-10-09: time of day is server-driven. The server's
  `world/clock.rs` and the client's `autoloads/time_of_day.gd` each hold the day length
  (`DAY_LENGTH_SECS` / `DAY_DURATION`, 1200 s) and must stay in **lockstep**, since the client
  runs its own clock between the server's once-a-minute sends.)*

---

## What I'm building

- Classic-MMO feel: tab targeting, hotbar of skills/spells, auto-attack + casting,
  paperdoll equipment, bag inventory, group play, a living day/night world.
- **18 classes:** Warrior, Paladin, Shadow Knight, Cleric, Druid, Shaman, Beast Master,
  Rogue, Monk, Ranger, Witch Hunter, Bard, Magician, Wizard, Sorcerer, Enchanter,
  Necromancer, Blood Mage. Planned: Assassin, Warlock.
- **16 races:** Human, Elf, Dark Elf, Wood Elf, Gnome, Halfling, Dwarf, Half-Elf, Ogre,
  Troll, Kel\`varath, Minotaur, Fae, Felhari, Kobold, Half-Ogre.
- **Stats:** STR / AGI / INT / WIS / CON / CHA (CHA is the confirmed 6th primary).

### UI conventions
- **Right-click is the interact verb everywhere**: use/open in inventory, and (as a tap) talk /
  loot / mine / bank / read (a notice board, a signpost) on world objects; **left-click only
  targets**. Free mouse to click UI
  (skill/spell buttons); hold **right-click** (drag) to engage camera
  control. Tab targeting; full HUD overlay; inventory with paperdoll; equipment system.

---

## Project structure

- `scenes/` — `.tscn` scene files
- `scripts/` — standalone `.gd` not tied to a scene (incl. `scripts/test_panel.gd` debug tool)
- `autoloads/` — singletons registered in `project.godot`
- `data/` — game data as GDScript consts (`spell_definitions.gd`, `loot_tables.gd`, etc.)
- `assets/` — game-ready art/audio imported by Godot (`models/ textures/ materials/ sprites/ fonts/ audio/`)
- `addons/`, `tools/`, `builds/`
- `docs/` — `concepts/ design/ reference/ playtest_notes/ session_notes/`. Its `.gdignore` keeps
  Godot from importing or packing anything in it (since 2026-12-16), so an image or data file a
  build needs lives in `assets/` or `data/` (the exe's icon is `assets/ui/PD_Logo_discord_icon.png`).
- `../Project_Dawn_Source/` — raw source (`.blend`, `.psd`, `.kra`); kept outside the
  project to keep Godot's import DB lean. Export game-ready files into `assets/`.

---

## Code style

These are cheap rules — they apply to new code (or code we're already touching for
another reason). They are **not** a mandate to stop and refactor existing files.

### Naming & structure
- `snake_case` for variables/functions; `PascalCase` for `class_name`.
- Prefer signals over direct node references for cross-scene communication.
- Type hints on signatures and exported vars (`func foo(x: int) -> bool:`, `var hp: int = 100`).

### File and function shape
- ~500–600 lines is the "ask yourself if this still has one responsibility" threshold,
  not a hard cap. Split on *responsibility*, not line count — e.g. `Alignment` split out of
  `PlayerStats`, and `hud.gd` into the `hud_*.gd` family.
- `scripts/test_panel.gd` is a debug tool, not a feature drawer. It should only *invoke*
  systems (call public autoload methods), never hold gameplay logic.

### Comments
This is a project people read to learn from and enjoy, not just ship. Comments that help
a newcomer (or future-you) understand the code are welcome — explaining *what* a system
or block does is fine here, not just *why*.

- **File headers help.** A 2–4 line comment at the top of a script saying what the system
  is and how it fits the whole is high-value and low-maintenance.
- **Orient, don't narrate.** A one-line summary over a non-trivial block is great. A
  comment that just restates the next line (`hp -= 10  # lower hp by 10`) is noise.
- **For genuinely subtle code**, still explain the *why*: a hidden constraint, a bug
  workaround, an invariant, something that would surprise a reader.
- **Keep comments true.** When you change the code, update the comment in the same pass —
  a comment that contradicts the code is worse than none.
- No sprint labels in code (e.g. "Track 22.G —"); that context lives in `docs/session_notes/`.
- No commented-out code. Git history is the archive.

### UI / constants
- Prefer `.tscn` scenes over imperative `_build_xxx()` UI in new HUD work.
- Magic numbers/strings (group names, path templates, small transforms) live as named
  constants at the top of the file — `autoloads/combat.gd` is the reference.

### Touch hygiene
Leave a file cleaner than you found it — but keep it *adjacent* and *small*.

- Clean what you're already changing: drop a dead branch, rename a confusing local,
  extract a constant, add a missing file-header comment. Wins that sit right next to your
  diff.
- Don't go hunting. Unrelated cleanups elsewhere in the file are scope creep — they bury
  the real change and make review harder. Give them their own commit, or just mention them.
- Never *refactor* under cover of a feature change. If a file genuinely needs
  restructuring, that's its own task.

---

## Session workflow

1. Check `docs/playtest_notes/` for new user-reported bugs before starting.
2. Pick the next open item from **To-Do** (below) or the user's request. During the
   friends-build push, `docs/schedule.md` says which phase we're in and what's in it.
3. Implement it. **Don't tick anything yet** — built is not done.
4. Append a summary to `docs/session_notes/session_YYYY_MM_DD.md` and update
   `docs/session_notes/README.md`. If the session changed a To-Do status or a checklist,
   regenerate the planner's week-by-week detail: `python tools/schedule_detail.py` (edit
   `docs/schedule_detail.toml` first if a row needs to move), commit the plan file with both
   outputs and `docs/schedule_visualizer/schedule.json` (the same run writes it), and republish
   the page at the plan file's `published_url` and the visualizer (`docs/schedule_visualizer/`:
   index.html, schedule.json, anim/, gnome/, map/) at its `visualizer_url`. The detail carries
   dates and dependencies only, never status typed by hand (the visualizer's milestone lamps
   light from the master sheet's marks or a deploy line, worked out on every run; the rules are
   the milestones' `lights_when_*` keys). In the same sessions, sync the Trello board
   with `python tools/trello_board.py` (the user's planner reads it too; it is regenerated
   from the To-Do, never edited by hand). If its token has expired, say so and move on.
5. Run a review pass (`/code-review`) if the session touches 5+ files or a core system
   (combat, inventory, spells, PlayerStats, networking).
6. **Tick only on playtest evidence.** An item earns `[x]` when a filled checklist in
   `docs/playtest_notes/` shows it passing — not when it compiles, not when `cargo test` is
   green, not when it's committed. Claude proposes the tick and cites the checklist row; the
   tester's result is the evidence. No checklist means the item is *built*, not *done*.
   Then, in one pass: tick it here and move its "what exists" note into
   `systems_overview.md` (not back into the to-do). **The schedule copies hold no per-item
   status** (restructured 2026-09-09: their item lists are frozen snapshots and this To-Do is
   the only live list), so a tick touches them only when it **closes a phase** — then update
   the one-line §7 row in **both** `docs/schedule.md` *and* `docs/schedule.html`.

> **Why the gate exists.** Step 3 used to read "implement it; mark `[x]`", and two lists went
> stale in that gap. On 2026-07-16 a docs pass aimed *specifically* at stale claims still left
> quest phase 2 listed as open with six sub-items that had all shipped the week before. And
> `corpse_slice3_checklist.md` still reads FAILED for resurrection work that was playtested
> clean and committed 06-26. Both drifted the same way: "done" got recorded in a session note
> and never propagated to the list anyone reads. Ticking on playtest evidence, in the same
> pass, is what keeps them honest — and it means neither of us is marking our own homework.

---

## Architecture reference

### Autoloads (52, grouped — source of truth is the `[autoload]` block in `project.godot`)

| Domain | Autoloads |
|---|---|
| **Progression** | `PlayerStats`, `Alignment`, `Skills`, `Spells`, `WeaponSkills`, `ArmorSkills`, `CastingSkills`, `UtilitySkills`, `Memorize`, `SpellBar`, `Regen`, `CharacterSetup` |
| **Combat** | `Combat`, `BuffManager`, `DamageNumbers`, `PlayerDeath`, `Targeting`, `Loot`, `NetCombatBroadcaster` |
| **Items / economy** | `Inventory`, `Equipment`, `ItemRegistry`, `VendorManager`, `BankerManager`, `Crafting`, `StationManager`, `Currency`, `Encumbrance` |
| **Pets / mounts** | `PetManager`, `MountManager` |
| **World / environment** | `ZoneLoader`, `TimeOfDay`, `VisionSystem`, `SenseHeading` |
| **Social / quest / UI** | `GroupManager`, `QuestManager`, `DialogueManager`, `CombatLog`, `ChatWindowManager`, `BardSongs`, `Languages`, `SocialHotkeys`, `GameSettings`, `DebugLog` |
| **Networking (client)** | `AuthClient`, `Net`, `RemotePlayerManager`, `RemoteEnemyManager`, `RemoteLootBagManager`, `RemoteCorpseManager`, `RemotePetManager`, `RemoteVehicleManager` |

Per-autoload responsibilities and the combat/spell deep dive live in
`docs/concepts/architecture/systems_overview.md`.
### Godot .exe location

"F:\GODOT Engine\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64.exe"

### Key data files

| File | Purpose |
|---|---|
| `data/spell_definitions.gd` | All spells as `const ALL: Array`; `DISCIPLINE` maps spell → casting skill |
| `data/weapon_skill_definitions.gd` | Weapon skill keys, display names, per-class caps at lvl 60 |
| `data/weapon_item_table.gd` | Fallback weapon name → skill key (runtime items without `.tres`) |
| `data/loot_tables.gd` | Named mob loot archetypes from `.tres` |
| `data/dialogue_definitions.gd` | NPC → dialogue tree; responses filter by quest state |
| `data/quest_definitions.gd` | Quest id → objectives, rewards, giver/turn-in NPC |
| `data/named_mob_definitions.gd` | Boss/named-mob stats, enrage, guaranteed/rare drops |
| `scripts/spell_data.gd` / `item_data.gd` / `skill_data.gd` | Resource classes |
| `autoloads/passive_skill_tracker.gd` | Base for `WeaponSkills` / `ArmorSkills` / `CastingSkills` |

---

## Where things are documented

- **Current plan, dates & sequencing** → `docs/schedule.md` — the push to a playable friends
  build (target **Friday 2027-01-15**, set 2026-12-12; paused from 2026-11-19, the friends busy that evening; before that 11-19, slipped from 09-14 on 09-09, from 10-05 on 09-27, from 11-08 on 11-05, then from 11-12 on 11-13), with the phases, the critical path, and the velocity the estimates
  are measured against. **There is one checkbox list in this project and it's the To-Do below.**
  The schedule holds no boxes: its per-phase bullets are the plan, and its status table is just a
  progress readout of what the To-Do already says. (Restructured 2026-09-09: the schedule's
  item lists are frozen snapshots; only its one-line status table is live.) Time-boxed by design — when the target lands,
  fold anything unfinished back into the To-Do and retire this pointer.
  `docs/schedule.html` is a browser-readable rendering of it for non-repo readers (open it
  locally); keep it in sync when the plan changes.
  **The rows to play before the door** → `docs/playtest_notes/door_must_play_checklist.md` (2026-12-28, user:
  "cut testing to a short must-play list"; 62 rows in place of about 1,200; fill it, and Claude copies the marks
  back). It names its rows by sheet and line, so never add or remove a line in the sheets it cites. Every other
  sheet, `door_master_checklist.md` included, waits until after the door. No feature freeze ("we press on"):
  what lands says which of the 62 rows it touches.
  **Week-by-week detail for the planner** → `docs/schedule_detail.html` (+ `.md`), generated
  from `docs/schedule_detail.toml` by `tools/schedule_detail.py`: one row per checklist sitting,
  build step, redeploy, decision or friend session, with owner, needs and dependencies. Dates
  only, never status; every row names the checklist or To-Do entry its status lives in.
  **The animated view of the same plan** → `docs/schedule_visualizer/index.html` ("Road to the
  door"): the plan's weeks and lanes, a this-week panel with each step's slack, the path to the
  door, and the road before the plan from the session index and the To-Do's deploy lines. Its
  data, `schedule.json`, is written by `tools/schedule_visualizer_data.py` inside every
  `schedule_detail.py` run.
- **Rules for the art agent** (Codex / Astra, visuals only, since 2026-12-18) → `AGENTS.md`. It writes only in
  `F:\Projects\Project_Dawn_Source\astra\`; Claude brings an approved piece into the game from
  its `HANDOFF.md` and runs the checks. Keep the file under 32 KB. Start Codex only through
  `tools/codex_live/codex_live.py run`, so the user's live page shows it (`docs/reference/commands.md`).
- **What systems exist & how they work** → `docs/concepts/architecture/systems_overview.md`
- **The rules that must always hold** (an item in one place, a death stands, leaving is no way
  out, the server decides outcomes, a refusal costs nothing...) → `docs/reference/invariants.md`.
  Read the matching rules before changing saving, items, death, or anything a client sends; a
  fix that closes a hole adds its rule or its test there in the same commit.
  `tools/check_invariants.gd` (in `check_all.ps1`) fails if a rule's named test disappears.
- **Commands you type** (CLI/cargo tools, server run wrappers, in-game chat commands, keybinds) →
  `docs/reference/commands.md`. Keep it current when a command is added or renamed.
- **Server / wire protocol / DB / save migration** → `server/docs/server_design.md`
  (pointer at `docs/concepts/architecture/README.md`)
- **Design concepts** (lore, classes, races, tradeskills, alignment) → `docs/concepts/`
- **Per-session changelog** → `docs/session_notes/` (index in its `README.md`)
- **Playtest bug reports & checklists** → `docs/playtest_notes/`. Author new playtest
  checklists from `docs/playtest_notes/TEMPLATE_checklist.md` (the default format): numbered
  sections of `- [ ] **action** → expected result. notes:` rows the tester fills in place
  with `[x]`/`[-]` + findings. Keep the per-row `notes:` hooks — they're what makes a
  "didn't work" result triage-able against `server.log`.

---

## To-Do (open items only)

> Completed work is no longer tracked here — it's described in
> `docs/concepts/architecture/systems_overview.md` and dated in `docs/session_notes/`.
> **Current focus:** the friends-build push — see `docs/schedule.md` for the phase we're in.
> That doc sequences a subset of these items into dated phases; it does **not** replace this
> list. **This is the one checkbox list.** Tick per the gate in **Session workflow** step 6:
> code written *and* playtest-confirmed, never one without the other.

### Multiplayer / networking
- [x] **Group-mate HP/MP/stamina never reach the group panel in launcher mode** — **STALE
  ENTRY, CORRECTED 2026-08-26: the fix was BUILT 2026-08-11** (client `5bde067`, the same day
  the bug was found); only the two-player playtest never happened, and this entry kept
  describing the bug as fully open for two weeks (evidence for the standing audit item).
  **What actually exists** (verified against code + git, not the old description): (a)
  `_flush_stats` has the launcher guard — launcher mode refreshes only the local row and never
  fires the legacy ENet RPCs, so the "unknown peer ID" flood is dead; (a+) the local row is
  keyed by `Net.get_player_id()` (server char_id), not Godot's `get_unique_id()`, so the
  mislabeling is dead too; (b) member bars are server-driven WITHOUT the new wire message this
  entry used to call for — the server already fans every player's HealthUpdate / ManaUpdate /
  StaminaUpdate to all in-world clients with no range culling, `GroupManager._apply_peer_stat`
  merges them into member rows, and `regen.rs` carries the broadcast policy (a swing >5% of max
  fans immediately; `MAX_BROADCAST_GAP` 500 ms keeps idle regen ticking). Cheaper than the
  design proposed here, and already in place. **Needs only a two-player playtest** —
  `group_stats_and_tells_checklist.md` (two accounts; one-char-per-account permits two-boxing).
  **PLAYTESTED 2026-08-27, PASS** (`group_stats_and_tells_checklist.md`, a real two-account
  session: account 4's char joined account 1's, gid=1): bars live and correctly labeled in both
  directions, XP split logged (`pool=315 per_member=157 members=2`), round-robin loot enforced,
  clean logout, zero RPC-flood lines. Two follow-on findings, tracked separately: member rows
  are BLANK until the first resource update (own item below), and a skill's stamina cost is
  invisible to the partner (client-local spend — folded into the active-skills item).
- [x] **Remote players never show a jump** — **DONE + playtested 2026-10-27** (the user, after
  the day's two-seat sittings on the bumped server and export: "the jump relay works. I can see
  other players jumping."; `remote_jump_checklist.md` §1's headline row, the rest of its rows
  covered by the integration test; what exists is in systems_overview, Networking, "The jump
  relay"). *(Original entry:)* *(reported 2026-08-14)*. Player 1 jumps; player 2 sees
  them slide along the ground. Nothing about a jump crosses the wire, and it's dropped in three
  separate places: (a) **the client never reports it** — `scripts/player.gd:489` (was :444) is the only caller
  of `Net.send_movement()` and hardcodes `jumping = false`, even though `net.gd:374` and the gdext
  `send_move` both carry the flag; (b) **the server discards it** — `world/handlers.rs:494`
  (was :487) destructures `jumping: _`; (c) **there's nowhere to put it coming back out** —
  `ServerWorldMsg::Position` (`protocol/src/world.rs:953`) carries only `pos / vel / yaw /
  sequence`, and the server zeroes Y on every Move (`handlers.rs:518`, *"server does not simulate
  gravity or jumping"*), so even the vertical displacement is gone. `RemotePlayer` interpolates
  pos + yaw only (`remote_player.gd:243`).
  **Two ways to do it.** Cheap/cosmetic: send the real `jumping` flag, have the server relay it as
  a one-shot event alongside the jumper's next Position, and let each remote client play its own
  hop locally. The server stays free of gravity. Expensive: real server-side vertical physics —
  much larger, and it buys anti-cheat we don't need yet. Prefer the cosmetic version; it's also
  the first piece of a general **remote animation-state** channel (jump now, swing/cast/sit poses
  later). Needs a gdext rebuild + client re-export either way.
  **Exploit note:** cosmetic-only is safe precisely because the server keeps owning XZ — a forged
  `jumping` flag can then only make you *look* silly, not move you. Don't let the flag become an
  input to position.
  **BUILT 2026-10-14 (the cosmetic version), pending the Oct 22 bump** (on `feat/jump-relay` in
  both repos, server `4975e4d`, client `82cf979` (the shas were `%s` placeholders until
  2026-10-19), branched from `feat/trade-window` like the hunger window
  so it rides the same `PD_W0028`; awaits the trade session's merge, which was offline when it was
  built; `remote_jump_checklist.md`, 9 rows, on the branch). (a) `player.gd` latches a jump and
  sends it on the next Move's `jumping` flag, once. (b) The Move handler reads the flag:
  `PerConnection::note_move_jump` relays only its rising edge, at most once per
  `JUMP_RELAY_MIN_INTERVAL` (500 ms; an honest jump lasts 0.7 s), and a relayed jump stands the
  player; nothing reads the flag into position, Y stays the server's zero. (c) A new
  `ServerWorldMsg::PlayerJumped { id }` appended after `HungerUpdate`, fanned to the in-world
  players who can see the jumper (the Say reach), never the jumper; the DLL's `player_jumped`
  signal, connected by name; `RemotePlayer.play_jump` draws the local jump arc (the same 7 m/s
  and 20 m/s² as `player.gd`, 1.2 m, 0.7 s) as an offset on the visual and nameplate, never on
  the interpolated position; a corpse does not hop. Tests: a unit test on the edge-and-rate rule;
  an integration test with a watcher beside a jumper (one jump plus a forged burst of ten flags
  inside the interval reaches the watcher as exactly one cue and the jumper as none, an edge
  past the interval relays again, and the jumper's own Position keeps y = 0); a headless probe
  of the hop (lift along the arc, the apex, an exact landing, no hop on a corpse). The first
  piece of the remote animation-state channel.
- [x] **A jump should be seen as far as the body is** — **DONE + playtested 2026-10-29**
  (`two_hander_jump_reach_cast_bar_checklist.md`, the JUMP rows, two seats: the hop seen from
  about 100 m and from 40 m, nothing from out of view, no cue of your own, a `/say` and the
  eating emote still silent at 60 m. What exists is in systems_overview, Networking, "The jump
  relay".) *(Original entry:)* *(user 2026-10-29, on
  `say_range_checklist.md`'s jump row: "When my friends and i play games like this we use a
  'jump check' when we see someone in the distance but we arent sure if that person is our
  friend or not. I would like for jump to be broadcasted further.")*. The relay has used the
  say audience since it was built (`tick.rs` step 4b-jump calls `say_recipients`): the 3x3 AOI
  neighbourhood on 10-14, and 50 m since the say range landed on 10-27, my call that day. A
  jump is seen, not heard, so the cue should reach everyone the server already sends the
  jumper's Position to (the players whose cell can see the jumper's, `aoi.can_see`, the
  Position fan's own test: 120 to 240 m, the whole distance a body is drawn at), never the
  jumper; the eating emote stays at the say range. The rate stands (one cue per jumper per
  `JUMP_RELAY_MIN_INTERVAL`, 500 ms), so the wider fan is bounded; cosmetic, no position
  input. Server only, no export. **BUILT 2026-10-29 (user: "sounds good"), pending the
  redeploy and the playtest** (`two_hander_jump_reach_cast_bar_checklist.md`, the JUMP rows):
  step 4b-jump's recipients are the in-world players in `aoi.entities_visible_from` of the
  jumper's cell, the Position fan's own set, never the jumper; the say helper serves the say
  and the eating emote alone. The jump integration test gained a watcher at 128 m (in view,
  past the say range) who sees the cue and one two cells away who does not; it fails on the
  50 m audience at the far watcher. **DEPLOYED 2026-10-29 19:04 UTC** (R720 boot line
  `build="c7c96f6" dev_cmds=false`); the JUMP rows are runnable now on any client.
- [x] **Incoming `/tell` RPC** — **STALE ENTRY, CORRECTED 2026-08-26: built 2026-05-28**
  (`195891d`, "Chat wire-up: /say /shout /ooc /tell over the network"). The server fans
  `ChatMessage` to the single Tell target and `combat_log.gd:150` renders "%s tells you" into
  the Tells (In) channel — the full loop has existed for three months and was simply never
  exercised by two players. Rides the same two-player playtest as the group panel
  (`group_stats_and_tells_checklist.md`). **Playtested 2026-08-27, PASS both directions** —
  "X tells you" renders in Tells (In), sender echo correct. Follow-up request recorded as its
  own item: EQ-style `/r` reply + TAB tell-cycling.
- [ ] **EQ-style `/r` reply + TAB tell-cycling** *(requested 2026-08-27 during the tells
  playtest)*. `/r` replies to the most recent tell sender; pressing TAB cycles through everyone
  who has sent you a tell this session. Client-only chat UX (command parsing + a small
  tell-sender history in `ChatWindowManager` or `CombatLog`).
  **BUILT 2026-10-02, pending playtest** (client-only, rides the next export;
  `tell_reply_and_inspect_click_checklist.md` §1-2). `CombatLog` keeps the last ten tell
  senders, newest first, cleared on entering the world. `/r <msg>` (or `/reply`) answers the
  newest; a bare `/r` reopens the chat line holding `/tell <name> `. TAB in the chat line
  turns an empty line into a tell to the newest sender and, on a tell, steps to the next older
  one keeping the typed message; a `/say`, plain text, or a message addressed to someone who
  never sent a tell is left alone (TAB must not re-address words written for someone else). TAB no longer walks
  keyboard focus out of the chat line (which used to hide it mid-sentence). Headless probes
  cover the history and the TAB handler; the live key path and the reopen are the playtest.
- [ ] **Camp / kick return-to-lobby flow + live relogin countdown** *(deferred 2026-06-19 in the
  camp/linkdead session's "Not done"; recovered by the 2026-09-29 crack audit)*. `/camp`
  completion and a server kick both exit to the desktop because there is no in-game
  return-to-character-select flow; a kick strands the player. Also the lobby shows the
  server's one-shot "try again in ~Ns" string instead of a live-ticking countdown from
  `reconnect_after_secs`. Client-only (the wire already carries the seconds).
  **Scoped 2026-10-04, and it is three different sizes of job.** (1) **The stranding was worse
  than recorded and is BUILT, pending playtest** (client, next export;
  `inspect_range_gm_audit_ban_checklist.md` §3): when the world connection ended in game (a
  kick, a ban, a server restart, a network drop) the client showed NOTHING. `Net` emitted
  `app_disconnected(reason)` and in the world only the camp label listened, so the player
  stood in a frozen world with no message, and the 10-02 ban kick's "told why" was not true
  on screen. New `scripts/hud_disconnect_notice.gd`: the screen dims, a "Disconnected" panel
  shows the server's reason (or a plain line when there is none), a relogin hint, and Quit;
  the same line goes to chat and the debug log. **Found 2026-10-29 by the window click check:
  the notice was 0 by 0 when shown (its anchors were set inside `_ready`, which keeps the
  current size), so it dimmed nothing and its panel sat half off the top-left corner; fixed
  with the clicks build, same export, one row in `window_click_blocking_checklist.md` §4.**
  (2) **The live countdown is not client-only.**
  The wire carries `reconnect_after_secs` but the DLL drops it (the `kicked` signal passes
  reason and code only), so it needs a wire-layer change and a DLL rebuild, no protocol bump.
  (3) **A real return to character select is a multi-day client job, not a small one:** the
  session token and the auth socket live in the login SCENE and are lost on a scene change;
  `Net.leave_session` relies on process exit to close the socket; and 50 autoloads hold
  per-character state that a second character would inherit unless each is audited (the
  hotbar bleed of 08-26 was one of them). Needs its own design pass and a state-reset audit
  before any code.
  **(2) BUILT 2026-10-15, pending the Oct 22 export and the playtest** (server `33c7e28` the DLL,
  client `1159a79`; `relogin_countdown_checklist.md`, 8 rows; no protocol change, no server change).
  The DLL's `classify` keeps the kick's `reconnect_after_secs` and emits a separate
  `kick_retry_after(secs)` just before `kicked` (a third argument would have changed
  `kicked`'s arity; a separate signal costs an old client only the countdown). `Net` connects
  it by name, holds it as pending until the `kicked` that follows (so an earlier kick's time
  never shows on a later one that named none) and exposes `get_kick_retry_remaining()`; the
  lobby shows "You can log in again in N s." ticking to "now" in place of the server's "about
  Ns" sentence, and starts with its `_process` off. Display only: the server still decides.
  Tests: a `classify` unit test in the DLL crate (27 s carried, a ban carries -1) and a headless
  probe of the launcher-mode lobby (5, 2, now, stops; a later ban shows no stale countdown).
  **Bump-day note:** the trade branch edited the same `SIGNALS` line of
  `tools/check_wire_layer.gd`; the merge keeps both lists' entries.
- [x] **Tell testers about the ~45 s worst-case relogin after a crash** — **DONE 2026-09-30
  (a doc line with no playtest surface, ticked on the edit like the reset_password bin)**.
  `camp_and_linkdead.md` §Risks called the number out ("a hard crash can take up to the 15 s
  netcode timeout to detect, then about 30 s of linger, so up to ~45 s before relogin.
  Acceptable; document it.") and `systems_overview.md` carries it for developers, but
  `README_FOR_TESTERS.md`'s X-button paragraph said "about 30 seconds" and nothing about
  detection time, so a tester refused at 40 s had no reference saying that was expected. One
  bullet added there. Surfaced by the 2026-09-30 belt-and-braces sweep, one of the two
  findings the hand audit missed.
- [ ] **Reconnect grace on a brief network blip (session resurrection)** *(server_design.md
  "deferred enhancement"; audit 2026-09-29)*. Today a drop is linkdead: the body lingers ~30 s
  and a relogin is refused until it reaps. Seamless resume (the old 60 s frozen-and-untargetable
  model) would need session resurrection, AOI re-attach, and connect-token juggling. A design
  call before any build; not a friends-build need.
- [ ] **Target-of-target heal routing** *(memory note, "future feature"; audit 2026-09-29)*. An
  ALLY heal cast with an enemy targeted should route to the enemy's target (the EQ assist-heal
  pattern) instead of failing on the target type. Server cast resolver change plus the client's
  target-of-target frame as the visible hint.
- [x] **Held-item bank and vendor interactions** — **DONE + playtested 2026-11-06 and 11-09**
  (`held_item_bank_and_vendor_checklist.md`, all 19 rows: every bank and merchant row on 11-06,
  the `admin_report` card balanced on 11-09; what exists is in systems_overview, Items, "A held
  item at the bank and the merchant". The three asks from the notes are the vault entry
  directly below.) *(Original entry:)* *(cursor design's carried open question,
  `cursor_slot_and_reequip.md` §Open questions; audit 2026-09-29)*. Deposit-from-cursor and
  sell-from-cursor were deferred ("place it first"). `SlotRef` has no cursor variant, so both
  are small wire additions plus the `destroy_at`-style guard for a held full bag.
  **Raised by play 2026-10-26** (the hotfix checklist's §3): the tester dragged items onto the
  vault and nothing happened (the drop sends nothing; only right-click with the bank open
  deposits), concluded the bank could not take items, and could not run §3. Drag-and-drop is
  what a player reaches for first, so this is a usability gap, not a corner case. Queued
  next to the chat box cap.
  **BUILT 2026-10-30 (night; the user's "all three"), pending the next bump day and the
  playtest** (on `feat/facing` in both repos, server `b3e0790`, client `476c1e7`, so it rides
  PD_W0029 with the facing; `held_item_bank_and_vendor_checklist.md`, 19 rows). `SlotRef`
  gains a `Cursor` variant (appended last) so `SellItem` and `UseConsumable` can name what the
  player holds; the DLL maps the `"cursor"` location to it (rebuilt). The server's sell arm
  reads the hand, refuses a held bag with contents with the base slot's line, and takes the
  sold count through `destroy_at` (the review folded the three hand-rolled removal arms, base,
  bag and the new hand, into that one path; server `b3e0790` + the fold); `BankStoreItem`
  already took `"cursor"` as a location, so the bank half needed no server change. Client: a left click on any cell of a vault while holding
  deposits into that vault (a bag is refused up front with the bank's own line, nothing sent);
  the merchant's SELL list leads with "In hand: <item>", sold from the cursor, and a held item
  with no vendor value is left off like any other. Tests: an integration test (a stack banked
  from the hand, back, two sold from the hand, a held pouch with a potion in it refused by
  both, the ledger balancing) and `tools/probe_held_item_bank_vendor.gd` (17 checks; the old
  windows cannot run it). Exploit lens: the server verifies the hand, prices from the registry
  and gates on the banker's and the merchant's reach as for a bag slot; a held item is part of
  the holdings (the death strip takes it), so nothing moves that could not move from a bag.
  Not built: a drag gesture onto the vault (the held item follows the mouse, so the click is
  the drop); eating from the hand has the wire arm and no client affordance. **DEPLOYED
  2026-11-05 with the November bump** (server `267065f`, client `da83ea8`);
  `held_item_bank_and_vendor_checklist.md` is runnable now. **Part A of the master sheet run
  2026-11-06: 16 of 19 rows PASS** (every bank and merchant row; `admin_report` and the setup
  rows wait for the end of the sitting). **The last three rows PASSED 2026-11-09** (the card:
  the books balance over 759 rows, the sitting's `bank_out` and `sell` rows present). Three
  asks from the notes are the entry directly below.
- [ ] **The vault in the cursor grammar: lift from the vault, swap on an occupied cell, bags in
  the bank** *(user, 2026-11-06, on the held-item sheet's rows B1.1, B1.4 and B1.6)*. (a) "I
  cannot lift a stack of loaves onto the cursor if the loaves are in the vault": a left click on
  a vault item with an empty hand should lift it, as a bag cell does. `BankWithdrawItem` names a
  vault slot and no destination (the server places into the bags through the real placer), so it
  is a wire change (a destination on the intent, or a withdraw-to-cursor intent), the next bump.
  (b) "I would prefer the items swapped" when the held item is clicked onto an occupied cell:
  `BankStoreItem` names a vault, not a slot (the server merges, then picks a free slot), so a
  swap is a slot-targeted store plus the withdraw-to-cursor in ONE step; the same bump. (c) "We
  need to allow bags in the bank": the server refuses any bag-typed item from anywhere
  (`tick/banking.rs`, the MVP rule, empty or not) and the client refuses first. An EMPTY bag is
  small (lift both refusals; no wire change, an export). A bag WITH contents needs the bags map
  keyed to vault slots (as `CURSOR_BAG_KEY` did for the hand), its contents left out of
  encumbrance while banked, and a bank UI that opens a banked bag: EQ's bank held bags and
  opened them. **Decisions (user):** empty bags only or full bags; whether (a) and (b) ride the
  next bump. Exploit lens: every move stays a server move through the placer, and a swap must be
  one transaction (never a withdraw that lands beside a store that refuses, leaving two copies or
  none). **DECIDED 2026-11-09 (user): FULL bags in the bank ("It is by this method the player can
  expand their vault size": a banked bag's slots are the vault's extra room, EQ's model), and all
  three ride the next bump.** For the build: the bags map keyed to vault slots as the hand's
  `CURSOR_BAG_KEY` is, a bag-in-bag ban in the vault as in the bags, the banked contents out of
  encumbrance, every vault move (store, withdraw, lift, swap) through the placer in one
  transaction with the ledger rows, the death strip and the NO DROP rule unchanged (a banked bag
  is the owner's, like the vault), and the bank window opening a banked bag.
  **BUILT 2026-11-28 (user, asked what could be built unattended: "1 sounds good, go ahead") on
  `feat/vault-grammar` in BOTH repos, pending the merge, the export and the redeploy together,
  and the playtest** (server `127f11f` in `F:\Projects\server-vault`, client `b3b4223` in
  `F:\Projects\Project_Dawn-vault`, committed locally, not pushed, nothing deployed or exported;
  `vault_grammar_checklist.md`, 40 rows, on the client branch; session note
  `session_2026_11_28_vault_grammar.md`). Wire `PD_W0032`: `BankMoveItem { shared, vault_slot,
  inner_slot, to_cursor }` appended last (one click on a vault cell, or on an inner slot of a
  bag banked in one), a trailing `inner_slot` on `BankWithdrawItem`, a trailing `bag_entries` on
  `BankItemSnapshot`. `ItemVault` holds a bags map keyed by vault slot and knows whether it is
  the shared vault (`VaultKind`), so the NO DROP rule is the vault's own on every way in, a
  bag's contents included; `ItemVault::cursor_move` is the click (lift, place, a capped merge
  or a swap, a bag with its contents; every refusal decided before anything moves); the
  vault's placer fills banked bags after the vault's own slots; a bag leaves a vault only by
  the hand. **Migration `0020_bank_bag_contents.sql`, forward-only** (both vault tables rebuilt
  with a `bag_slot` key column; an older binary refuses to boot on the migrated database, so
  the redeploy starts with a `world.db` backup). Client: `BankerManager` mirrors the banked
  bags and owns the click rules; a left click on a vault slot lifts or places, a right click
  opens a banked bag (`VaultBagWindow`) or withdraws; with the bank open a carried bag opens on
  a right click (it used to be sent as a deposit and refused). Tests: a property test of random
  clicks and moves between the bags, the hand and both vaults (totals conserved, the vaults
  sound, a refused click changing nothing; 30,000 cases), seventeen unit tests, six end-to-end tests (the
  click law with its ledger rows, a bag banked and brought back across a relog, NO DROP in a
  bag refused by the shared vault, the banker and dead gates, a death holding a bag lifted from
  the vault, a crash after one), the migration on a database that already has vault rows; a
  dry run on a copy of the dev `world.db`; fourteen planted faults each caught;
  `tools/probe_vault_grammar.gd` (46 checks); all 21 client checks green against the branch.
  Reviewed (`/code-review`, eight findings, no dupe or exploit, seven fixed; the one left is a
  known limit: two clicks inside one 50 ms tick are applied by kind, not in the order sent).
  **Calls made in the build, the user's to overrule:** a bag moves by hand only (a right click
  on a banked bag opens it, and the quick deposit and withdraw refuse a bag); a stale click
  (the second of a double click) is corrected without a chat line; the migration is numbered
  0020 so the hosting branch's 0018 and 0019 stand; the command confirmations and the three
  dead wire intents are NOT on this branch. **At the merge:** each Windows server checkout
  re-checks-out `migrations/` once (the branch pins them to LF and tests it; the main checkout
  holds four as CRLF), and the hosting branch places `BankMoveItem` in `intent_class`. Rules I1,
  I2, I5, X2, A4 and a new I7 (a bag moves with what it holds, and never goes inside a bag) in
  `docs/reference/invariants.md` on the client branch.
  **PREPARED FOR THE BUMP 2026-11-28 (night; the user, heading to bed: "Anything you want to
  knock out?"): merged with the command confirmations on `bump/dec` in both repos** (server
  `6fe7081` in `F:\Projects\server-bump`, client `546cab3` in `F:\Projects\Project_Dawn-bump`;
  local branches, not pushed, nothing on the deploy branches, deployed or exported; session
  note `session_2026_11_29_bump_dec_prepared.md`, which has the bump-day steps). All four
  merges clean; fmt, clippy, the server suite (499 unit, 208 world), the DLL from the merged
  server, all 21 client checks, all 31 probes and a scratch export that boots and passes the
  vault probe from inside are green on the pair; the rules' branch tags are dropped and the
  tester README and checklist cover the new clicks, on the client bump branch. **The bank
  soak, built the same night** (server `971936f`): the handler fuzz only queues a bank intent,
  so the item-vault step itself now runs under random sittings at the banker (any slot numbers
  and location strings), each tick held to four rules: no item made or lost, every changed
  store marked for saving, the ledger rows exactly what crossed, each vault what a save and a
  load give back. `random_bank_sittings_never_make_or_lose_an_item` runs in every `cargo test`
  (4,000 sittings, about 70,000 bank ticks), `fuzz/fuzz_targets/bank_sitting.rs` is the
  coverage-guided version, and twelve planted faults were each caught; it found nothing in the
  vault's code. An hour of that fuzzing in WSL on the merged server (25.3 million bank
  sittings, 32.0 million handled messages, 11.8 million decoded ones): no crash. Bump day is then a fast-forward of both deploy branches, the export and the
  redeploy (a `world.db` backup first), on the user's go and their yes on migration `0020`.
  Not on `bump/dec`: removing the three dead wire intents, still the user's call.
  **Migration `0020` APPROVED and the three dead wire messages REMOVED 2026-11-29 (user: "yes
  to the migration, remove the dead wire messages")**: `CancelCast`, `StackAll` and
  `TurnInQuest` are out of `ClientWorldMsg` and the client's tag mirror (server `b79e05e`,
  tip `0e2ae0e`; client `b8ff8a5`; on `bump/dec`, local only; the session note's morning
  section). A removal
  from the middle of the enum, so every client message after `UseSkill` moved up; it rides the
  unshipped PD_W0032 and the DLL is rebuilt from it. Green on the pair again: fmt, clippy, 499
  unit and 208 world tests, all 21 client checks, all 31 probes. **Found reading for it: the
  R720 does not refuse an old zip** (the wire id is not a gate; the gate is the auth minimum
  client version, and the host still runs `min_client=0.1.0`). After the removal an old zip
  fails closed: it logs in and never gets into the world (its `EnterWorld` is misread and
  dropped, and every item, coin, bank, vendor, trade and group intent is ignored outside the
  world; worked out message by message, since a dragged item would otherwise have read as
  `DestroyItem`), with no message. `CLIENT_VERSION` is 0.3.0 on the client branch; for a clear refusal at login the
  host's minimum must be 0.3.0 too, by a compiled floor in the server or by
  `PROJECTDAWN_MIN_CLIENT_VERSION=0.3.0` in the host's `.env` on bump day (the user's call;
  the `.env` line is in the bump-day steps until then). The bump now waits only on the
  user's go for a day.
  **The compiled minimum DECIDED 2026-11-29 (user: "go with 1, build it into the server") and
  BUILT the same day on `bump/dec`, local only** (server `429f373`, client `99028cc`; the
  session note's third section). `config::MIN_CLIENT_VERSION` (0.3.0) is the oldest client the
  auth service lets log in; the host's `PROJECTDAWN_MIN_CLIENT_VERSION` can raise the minimum
  in force and never lower it, and a lower setting is overruled with a warning at boot, so the
  bump day has nothing to type on the R720 and its boot line must read `min_client=0.3.0`. The
  old zip is told at login: "this copy of the game is out of date (version 0.2.0; the server
  needs 0.3.0 or newer). Please get the newest build." The client's `CLIENT_VERSION` is held
  equal to the constant by `check_constant_lockstep.gd` (52 pairs), so a wire change that is
  not a pure append raises both or the check fails; rule L4 in `invariants.md`. Tests: the
  host raises and never lowers, the minimum is above the last build with the old enum, and
  the auth service over a real socket refuses 0.2.0 with the line and admits 0.3.0; two
  planted faults fail them, and the real binary booted with a host setting of 0.1.0 reads
  `min_client=0.3.0` with the warning. Green on the pair: 501 unit, 5 auth and 208 world
  tests, all 21 client checks. Exploit lens: the version is the client's own word, so this is
  a message for honest stale builds, not a control; a client that lies about it meets the
  world's door as before. `vault_grammar_checklist.md` gains a row for the previous zip being
  refused (41 rows).
  **THE DECEMBER BUMP MERGED, PUSHED AND EXPORTED 2026-11-30 (user: "Go ahead with the bump"),
  pending the R720 redeploy and the playtest** (session note
  `session_2026_11_30_december_bump.md`). Neither deploy branch had moved, so both
  fast-forwarded to `bump/dec` and were pushed by name: server `429f373`, client `05ccfdd`. On
  the deploy checkouts: the whole server suite (754 tests, none failed), all 21 client checks.
  The zip `builds/ProjectDawn-alpha-05ccfdd.zip` (stamped `05ccfdd`, a release export, DLL
  `48848375`) replaces `ade04e1`; unpacked, it boots clean headless and passes the vault probe
  and the wire-layer check from inside. Rehearsed: the final server on a copy of the dev
  database (at migration 11, 24 vault rows) applied every migration through `0020`, kept the
  24 rows, and booted to `min_client=0.3.0 dev_cmds=false` with `ledger check mismatches=0`.
  **Left, the user's:** the redeploy with everyone logged out (stop, the `world.db` backup,
  the copy, start; the boot line must read `build="429f373"`, `min_client=0.3.0`,
  `dev_cmds=false`, no migration error, `ledger check mismatches=0`), then the zip to every
  tester in the same hour. Until the redeploy the R720 runs `9a7c3ba` and only `ade04e1` gets
  into its world; after it only `05ccfdd` logs in. Then `vault_grammar_checklist.md` (41 rows)
  and `command_confirm_checklist.md` (26 rows, two seats).
  **DEPLOYED 2026-11-30 14:09 UTC** (R720 boot line `build="429f373" min_client=0.3.0
  dev_cmds=false roamers=on terrain=400x400 cells of 10 m, floor 0, hash f569ade0c331
  obstacles=45620 prisms (30512 walk, 32976 sight), hash c4df3370b3ca`; nobody online at the
  stop, `saved=0 unsaved=0`; no migration error, 14 corpses loaded, `ledger check
  mismatches=0`; the host's `.env` still asks for 0.1.0 and is overruled with the warning, so
  that line can come out). The zip to send is `05ccfdd`; `ade04e1` is refused at login from
  now on. Both sheets are runnable. The host was rebooted for OS updates at 16:30 UTC the same
  day and came back by itself on the same build with the same boot line (`build="429f373"
  dev_cmds=false`, `ledger check mismatches=0`). **Both halves of the minimum seen on the host
  that evening:** an old client (the standalone launcher, 0.1.0) was refused with the line, and
  the `05ccfdd` zip logged in and entered the world. **A refused old client now leaves a
  journal line, BUILT AND DEPLOYED 2026-11-30 (user: "go ahead and add the log line")**
  (server `2c66c8d` on the deploy branch, pushed; hosting `45059e1`): `Login refused:
  the client is out of date ip=... client=... min_client=... unlogged_before=...` at info, where
  the auth service logged every refusal at debug and the operator saw nothing. Ten lines a
  minute for the whole service, the rest counted (the version check runs before the login
  limiter, so an unbounded line would let anyone who reaches the port flood the journal); the
  parsed version is logged, never the client's string, which can carry a line break. Unit test
  and a run against the real binary; 756 tests green. No migration and no client change, so it
  rode an ordinary redeploy. **DEPLOYED 2026-11-30 19:02 UTC** (R720 boot line
  `build="2c66c8d" min_client=0.3.0 dev_cmds=false`, the same terrain and obstacle hashes, nobody
  online at the stop, `saved=0 unsaved=0`, 15 corpses loaded, `ledger check mismatches=0`). **Seen on
  the host at 19:05:45 UTC:** one login from the old launcher wrote `Login refused: the client is
  out of date ip=<the dev box's tailnet address> client=0.1.0 min_client=0.3.0
  unlogged_before=0`. The branches `bump/dec`, `feat/vault-grammar` and
  `feat/command-confirm` and their six worktrees were removed the same day (user: "remove the
  branches"; all merged, none ever pushed), so the worktree paths above are history.
- [ ] **No-drop / no-trade item flag** *(flagged in `inventory_interaction_grammar.md` §8 and by
  the trade design's ledger, which explicitly has no rule "until itemization grows one"; audit
  2026-09-29)*. `ItemData` carries no binding flag; the two account-shared bank slots and the
  trade window both traditionally reject bound items. One flag on `ItemData` + `items.toml`,
  refusals in the bank quick-transfer and `TradeOfferItem`, with a chat line.
  **DECIDED 2026-10-19 (user): conjured food and water are NO RENT.** Confirmed meaning (EQ's
  "Temporary" tag, which P99 shows on Summoned: Black Bread): the item is destroyed once the
  character has been logged out for 30 minutes, not at the instant of logout, so a quick relog
  or a crash keeps it (Allakhazam's EQ item-tag reference; no classic-only source found that
  differs). Built with this flag. **Waits on the user's yes for a migration** (2026-10-19):
  the 30-minute rule needs the time a character logged out, and the database keeps none per
  character (only an account's last login and a session's last-seen).
  **NO RENT BUILT 2026-10-19, pending the Oct 22 bump and the playtest** (`feat/server-speed`,
  same commits as audit fix 5, migration 0015; checklist §8). `no_rent` on items (both sides,
  lockstep-checked), set on conjured bread and water; every departure stamps
  `characters.logged_out_at`; at the next login 30 minutes or more later the server removes
  every NO RENT stack (inventory, worn, bags, the cursor, both bank vaults); the tooltip leads
  with "NO RENT" (**seen live 2026-11-09**: the ledger's first `no_rent` row, a Conjured Water
  removed from NERCO at a login 605,705 s after the logout, in the `admin_report` run after
  the master sheet's parts D and E). Test: 31 minutes away loses the conjured bread, 10 minutes keeps it, an
  ordinary loaf is never touched, logout stamps the time. **The no-drop / no-trade binding flag
  this entry is about is still open**; NO RENT was the part decided.
  **Rule DECIDED 2026-10-19 (user):** no-drop / no-trade is for items made only for a quest,
  with no other use (not a tradeskill ingredient, not usable like a potion); which items, not
  yet decided. **Checked the same day: nothing qualifies today.** Quests count kills only, so
  no quest-only item exists (the one quest item, the Hunter's Medal, is a reward worn at the
  neck). The flag waits on the first fetch or delivery quest (Quest and loot content plumbing,
  item (a)), and gets built with it.
  **NO DROP BUILT 2026-11-03 with the starting kit** (the entry under Items / economy): `no_drop`
  on items, both sides, lockstep-checked; the server refuses a NO DROP item for the ground, a
  trade offer, the account-shared vault and a sale; destroy, the own vault and the own corpse
  are allowed (rule I5 in `docs/reference/invariants.md`). The no-trade half for quest items is
  the same flag, set on those items when the first fetch quest is written.
- [ ] **Pet persistence across logout: a design call** *(server_design.md open question 2;
  audit 2026-09-29)*. Today the warder auto-summons on every EnterWorld and conjured pets
  simply vanish, which is a de-facto answer nobody made on purpose. Confirm or change it when
  the taming epic (pet option C) is designed, since maturity makes persistence matter.
- [ ] **Loot rights odds and ends** *(group_loot_and_coin.md "known v1 limitations" + the
  06-16 Round 2 checklist rows that were built but never ticked; audit 2026-09-29)*. (a) An RR
  corpse claimed by a member who never loots it expires with its items lost (use-it-or-lose-it;
  a fallback rotation was "revisit if playtest dislikes it"). (b) The `/autosplit` group-notice
  rows (`group_loot_coin_checklist.md` Round 2 §3) never got a two-seat tick: one toggle while
  grouped is the whole check. Rides the next two-seat session with the member-leaves refill.
- [x] **Idle enemies rebroadcast unchanged positions at 20 Hz** — **DONE + playtested
  2026-10-07** (`scale_readiness_checklist.md` §1 and §2, all rows PASS: the live stream sat
  at about 5,000 Position sends a minute for 54 mobs and one player, where the old code sent
  64,800; it rose by about one mob's worth, 1,200, during each fight and fell back the next
  minute; mobs kited, caught, killed, idled and set off without a visible seam). What exists
  is in systems_overview → Networking, "The enemy position stream". *(Original entry, for the
  record:)* *(found 2026-09-15 while
  triaging the phase 4 test breakage; user flagged the lag angle)*. `tick.rs` step 6b fans
  every living enemy's Position to all AOI-visible players every tick, and idle mobs in this
  game never move (`tick_idle` only watches for targets), so the phase 4 population doubling
  doubled a stream that is almost entirely redundant — a stalled or slow client drops packets
  sooner than it used to. Fix shape: fan only when the enemy moved since its last broadcast,
  with a slow keepalive — the exact pattern `regen.rs` already uses for resources (>5% swing
  or 500 ms gap). Server-only, but measure before/after (a bandwidth counter in the log)
  rather than eyeballing; needs its own small pass.
  **BUILT 2026-09-30, pending playtest** (server `ac38cc2`; `scale_readiness_checklist.md`
  §1-2; server-only, no client change). Exactly the regen pattern: `Entity` keeps the
  pos / yaw / time of its last send and fans only on a move past 0.005 m, a turn past
  0.001 rad, or the 500 ms `ENEMY_POSITION_KEEPALIVE`; the sequence advances only on a real
  send. **Measured:** the new integration test counts one idle mob's Position messages to one
  player over 2 s, 32 before and 4 after. A new `enemy position fan` log line (sends, window,
  alive enemies, players in world) reports the live stream once a minute while anyone is
  online, so the R720 shows the same before/after from one deploy (the old stream is
  `enemies_alive x players x 20 x window`). `AiEvents.moved`, whose comment claimed to gate
  this and which nothing ever read, is deleted. Ticks on the §1 log-line row.
  Review pass (`818a902`): step 6b now tests the audience first (allocation-free
  `aoi.can_see` per connection) and only marks and encodes when someone can see the mob, so a
  camp with no player near it costs nothing per keepalive. **The "known cosmetic" recorded here was overstated, corrected
  2026-10-02 after reading `remote_enemy.gd`'s interpolation:** the review predicted a mob
  easing into motion over up to 500 ms. The client renders 100 ms behind, so of the span
  between the last keepalive and the first moving snapshot only the final 100 ms is ever
  drawn: the mob is nudged forward by at most about one tick of travel (10 to 25 cm at the speeds in `zone_camps.toml`) as it
  sets off, then moves at full speed. No fix is planned; §2 of the checklist keeps a row in
  case it is visible after all.
- [x] **An owner's own pet "despawns" on the HUD when it is merely out of view** — **DONE +
  playtested 2026-10-07** (`scale_readiness_checklist.md` §4, all four rows PASS: a parked pet
  kept its panel past 300 m, `/pet follow` and `/pet attack` from out there brought it, the
  panel cleared on death and swapped on re-summon). What exists is in systems_overview →
  Networking, "The own-pet rule". *(Original entry, for the record:)* *(review
  finding on the cell-crossing fan, 2026-09-30; recorded, not built)*. The AOI despawn means
  "out of your neighbourhood", but `remote_pet_manager.gd::_on_entity_despawn` treats an
  own-pet despawn as "gone" and calls `PetManager.dismiss_remote_pet()`, clearing the pet
  panel and `/pet` commands while the server pet is alive. Reachable only when owner and pet
  are two cells apart (120 m plus): pre-existing via the owner walking away (step 5b's lost
  arm), and now also via the pet crossing away. The pet AI keeps pets within tens of metres,
  so it is theoretical today; the right fix is client-side (treat an own-pet despawn as
  hidden, not dismissed, and re-attach on the next PetSpawn) and rides an export.
  **Re-read 2026-10-02: it is not theoretical.** `/pet guard` and `/pet sit` pin the pet
  (`entity.rs::tick_pet_ai` returns before the follow step for both stances), so an owner who
  walks two cells away loses the panel and every `/pet` command (all gated on
  `PetManager.has_pet()`, a live node), and cannot call the pet back until they walk into
  view of it again. The client-only fix is also weaker than it looked: one `EntityDespawn`
  means both "left your view" and "is gone" (a charm ending, a replacement summon), and the
  client can only guess which from distance. Deaths and HP are not the problem; the server
  fans those to everyone in the world, not by view.
  **Needs a design call (user)**, each a small server change, none built: (1) the owner
  always sees their own pet (never send the owner a view-loss despawn for it, and always
  include the owner in its position fan), which keeps guard-and-walk-away working as in EQ;
  (2) a leash: a pet further than some distance from its owner drops its stance and returns
  or warps to the owner; (3) WoW's answer, the pet is dismissed past a distance with a line
  saying so.
  **DECIDED 2026-10-02 (user): (1), "You should absolutely see your own pet, wherever it
  is." BUILT same day, pending playtest** (server `43dc287`; `scale_readiness_checklist.md`
  §4; server-only, no client change, rides the next redeploy). One helper, `pet_owner_cid`,
  carries the rule: the owner is always in the pet's Position audience, is skipped by both
  view-loss despawn paths (the pet crossing a cell, and the owner's own crossing, which also
  no longer re-sends a PetSpawn the owner never lost), and is added wherever the pet really
  ends (charm expiry, the body expiring). Integration test
  `owner_keeps_seeing_a_pet_parked_two_cells_away` parks a skeleton, walks the owner two cells
  off, and calls it back; it fails on the previous code at the first assertion. Not an
  information leak: the owner learns only their own pet's position, and the pet goes only
  where the owner already sent it.
- [ ] **The cursor-slot epic: left-click ground pickup + corpse auto-re-equip** *(left-click
  requested 2026-08-27; the user chose the full server-side cursor slot — "Option B for sure.
  this sounds amazing and we need the corpse auto-re-equip feature" — over a client-only
  auto-loot shortcut)*. Design: `docs/design/cursor_slot_and_reequip.md`. Two slices:
  **Slice 1 (PD_W0027)** — a real `Inventory.cursor` slot server-side ("cursor" as a location
  string, which MoveItem / InventoryDelta / the DB column all carry with zero encoding
  changes), a `LootToCursor` intent gated exactly like the loot window (range, loot rights,
  single-stack + zero-coin bags only), death strip + encumbrance + persistence coverage, and
  the client mouse-attach render. **Slice 2** — corpse item rows gain equip-slot provenance
  (a real migration) and self-corpse loot restores gear to its slots, bags second, cursor as
  overflow. Corpses stay right-click loot throughout; left-click grabs only lone ground
  items. One protocol bump, one gdext rebuild, one re-export for slice 1.
  **Slice 1 BUILT 2026-08-27, pending playtest** (server `73074a8`, 210/210 unit tests incl. 8
  new cursor tests; client + refreshed gdext DLL in this commit; `cursor_slot_checklist.md`).
  What fell out nearly free: equip-from-hand (paperdoll click while holding, old piece pops to
  cursor), drop-from-hand and trash-from-hand via the existing Drop/Trash cells, eat-from-hand
  server-side. **Deploy note: BOTH sides move together** — an old client cannot connect once
  the R720 runs PD_W0027, so restart + new export are one step.
  **Playtested 2026-08-28: 13 of 14 rows PASS** (`cursor_slot_checklist.md` — the moves law,
  persistence across logout, weight, round-robin refusal all clean). **One CRITICAL find,
  fixed same morning: the death dupe** (server `f8c609b`) — `clear_all()` predated the cursor
  and left the hand full after the corpse had taken the copy; one line + a regression test on
  the exact death sequence. Retest §4 after the redeploy. **Slice 1.5 queued from the
  feedback**: (a) left-click on a kill-loot corpse/bag TARGETS it (consistent with left-click
  = target; also makes the standing `hud.gd::_tracked_target` guard item live — loot bags
  will need the `has_signal` guards or the signals); (b) left-click a WORN paperdoll item
  with an empty hand lifts it to the cursor (UnequipItem to "cursor"; small server support);
  (c) clicking the WORLD (terrain/sky) while holding = drop confirm, and the inventory's Drop
  cell is removed outright (user: clicking the environment is the intuitive drop; drag-drops
  already use the world-click path); (d) **every pickup attaches to the cursor regardless of
  source** — retire the local invisible-drag in launcher mode and route all lifts through the
  real cursor (the old drag ghost rendered `item.icon`, null for all 172 items, so lifts
  showed NOTHING on the mouse; the server cursor shows the name — unify on it).
  **Slice 1.5 BUILT 2026-08-28, pending playtest** (`cursor_slice15_checklist.md`; server
  `22837b9` unequip-to-cursor + the client batch; no protocol bump). All four asks plus the
  standing `hud.gd::_tracked_target` guards (loot bags are targets now, so the `has_signal`
  guards went in). One ask deferred as its own epic: **clicking an entity while holding should
  also open a TRADE window** (EQ give/trade) — recorded below; entity clicks target-only until
  then.
  **Slice 1.5 playtested — PASS, all 14 rows** (marks recovered 2026-09-09 after an unsaved-tab
  delay; the 08-28 log corroborates independently, and §1 confirms the death dupe is dead on
  the fixed build). **Two bugs from the notes, both diagnosed + FIXED 2026-09-09, retest
  pending:** (1) equip-from-hand SWAP blanked the held item — the EquipItem delta fan was
  cursor-blind and sent an empty cursor delta while the server still held the swapped-out
  piece; all five hand-rolled delta readers now go through `peek_at` (three were latent
  same-bug: partial drop/destroy from the hand, and eat-from-hand which the peek refused).
  Server-only. (2) Drop-confirm clicks passed through to the world and instantly re-prompted —
  the dialogs are native popup Windows invisible to the hovered-control check while player.gd
  polls hardware buttons; the dialogs now report closes and `request_ground_drop` ignores taps
  in a 400 ms echo window. Client-only. Also from the notes: the movable-full-bags design item
  directly below.
- [x] **Full bags should move with their contents** — **DONE + playtested 2026-10-09**
  (`full_bags_move_checklist.md`, all nine rows PASS; the log shows a held bag surviving a
  relog, a death while holding one leaving an 18-stack corpse looted empty, and the sell and
  bag-in-bag refusals). What exists is in systems_overview → Items (bags). The tester asked
  whether a swap swaps places or contents: places, each bag keeping its own contents, which is
  what they wanted. *(Original entry:)* *(asked 2026-09-09 on the slice 1.5
  checklist: "We plan on changing this, correct?")*. Today a non-empty bag refuses to lift or
  move ("Empty the bag before moving it.") because the server keys a bag's contents to the
  base slot holding it — moving the bag would orphan them. EQ moves full bags freely, so the
  ask is legitimate; the build is a server change (re-key the `bags` map entry when its parent
  base slot moves) with the client mirroring the same re-key.
  **Scope SETTLED 2026-09-17 (user): the cursor may hold a non-empty bag**, with the
  bag-in-bag ban unchanged. Death-path note for the build: a cursor holding a
  non-empty bag must strip bag AND contents to the corpse (extend the `clear_all` cursor
  coverage and its regression test).
  **BUILT 2026-09-27, pending playtest** (server `fd39b99` + client `8f27abb`;
  `full_bags_move_checklist.md`; no protocol bump, both sides ride the next
  redeploy + export together). The bags map entry follows its bag on every move: base moves
  and swaps re-key to the destination, lifts re-key under `CURSOR_BAG_KEY` (255), places
  re-key back; bags never merge, so same-path pairs swap. The sentinel key makes
  persistence, weight, snapshots and the death strip cover a held bag's contents for free
  (regression test `death_strips_a_held_bag_and_its_contents`). Held-bag inners are
  unaddressable from the wire, the placer never fills a held bag, and destroying/dropping
  a held full bag refuses rather than orphaning contents. Client mirrors bag_255 into a
  cursor-bag store that Encumbrance weighs.
- [x] **Trade window** — **Slice 1 DONE + playtested 2026-10-27** (`trade_window_checklist.md`,
  every row passing on two seats; the journal shows item swaps, coin-only gifts, an eight-stack
  trade, the walk-away and cancel closes, a relog straight after a commit, and a famished
  character whose offered bread stayed uneaten through an open trade, then ate the loaf the
  partner handed over the moment the commit placed it. The window opens centred and drags. What
  exists is in systems_overview, Items, "Trade window". Slice 2, giving to an NPC, is its own
  entry below.) *(Original entry:)* *(requested 2026-08-28 with the cursor work: "a click that lands on an
  entity (enemy, NPC, player) still targets but ALSO opens a trade window. EQ works like
  this")*. **DESIGNED 2026-09-19: `docs/design/trade_window.md`** — escrow by locking (offered
  items never leave the owner's inventory until a single-transaction commit, so a crash loses
  nothing), every offer edit clears both accepts, receiver placement through the real placer
  (`can_accept` both ways + `merge_capped`), a ten-point exploit ledger that doubles as the
  test list, and a PD_W0028 wire sketch (protocol bump, gdext rebuild, both-sides deploy).
  All four §6 calls DECIDED 2026-09-19 (user): 8 slots per side, instant open, 10 m range for
  now (user flags it as far; tuning candidate after the first playtest), NPC give stays slice 2
  WITH a standing instruction to pull it forward if slice 1 leaves it nearly free.
  **Slice 1 BUILT 2026-09-29 on the `feat/trade-window` side branch, pending playtest**
  (server `a67839a` + gdext/client; `trade_window_checklist.md`; protocol bumped PD_W0028, both
  sides deploy TOGETHER). Escrow by locking: `world/trade.rs` holds the session (one per player,
  offer references not copies, every-edit-clears-both-accepts); the tick apply block does the
  commit (re-validate liveness/range/coin-coverage/offered-count/both-receiver-capacity, then
  the in-memory swap, `db::commit_trade` one transaction across both characters, revert on
  failure, deltas deferred until commit); locked slots refuse Move/Split/Drop/Destroy/Equip/
  Unequip/Sell/BankStore with a chat line. The exploit ledger shipped as integration tests
  (atomic commit, bait-and-switch, escrow lock, self-trade, overdraft). Client: `trade_window.gd`
  (server-driven, holds no state), the holding-click-a-player trigger in `targeting.gd`, Net
  signal wiring. Kept on the side branch until a desk day merges it with a fresh export, so a
  casual R720 pull never bricks the testers' client. **Still slice 2:** NPC give (one-sided).
  **Pre-merge review 2026-10-12 found one real hole, FIXED on the branch** (server `bac726e`):
  the lock covered only the offered slot, but a full bag moves with its contents (09-27), so
  after the partner accepted, a player could swap the pouch HOLDING the offer with another
  pouch; the reference then named the other pouch's item, the commit checked only the count,
  and the partner's window never refreshed. Now an offer inside a bag locks the bag, an
  offered empty bag cannot be filled, the commit verifies the item as well as the count, and a
  trade request no longer tells absent from too-far (an is-online check by id). Test
  `trade_locks_the_bag_holding_an_offered_item`; three new rows in `trade_window_checklist.md`.
  **Placement fixed 2026-10-26, pending the next export** (client `0ae26a6`; user, in play: "the
  trade window needs to spawn in the middle of the screen... too far in the top left corner to
  move or use"): it opened at (-280, -180), off the top-left corner (its centering set `position`
  inside the HUD, measured from the screen's corner), and as a plain Panel it could not be
  dragged. Centered offsets now, as the dialogue window does, and a `DraggablePanel`; probe
  `tools/probe_trade_window_place.gd` fails on the old code; one checklist row.
- [ ] **Trade slice 2: giving to an NPC** *(the trade design's slice 2,
  `docs/design/trade_window.md`; split out of the trade entry when slice 1 ticked on
  2026-10-27)*. The one-sided variant (hand an item to an NPC, as EQ's quest turn-ins do) plus
  whatever quest-item consumption exists by then. The 2026-09-19 standing instruction was to pull
  it forward if slice 1 left it nearly free; my read is that it did not (slice 1 is a session
  between two players with two accepts and two inventories, and an NPC has none of those, so the
  give is its own handler with its own refusals). Pairs with the first fetch or delivery quest
  (Quest and loot content plumbing, item (a)) and the no-drop flag. Also from the sitting's
  notes: the only way to open a trade is a click on the player while holding an item, so a
  coin-only trade means lifting any item first; a trigger for coin on the cursor or a `/trade`
  command would close that, a small client ask if wanted.
- [ ] **PvP flagging** — when is PvP permitted, how is it triggered, consequences;
  alignment kill deltas defined in `docs/concepts/alignment/events.md`. (Pet PvP
  inheritance landed 2026-06-11 — pets inherit the owner's `/pvp` flag on melee, spell, and
  AOE; see systems_overview.)
- [ ] **Pet buffs — AGI/INT/WIS combat mappings** — pets are stat-driven and take ALLY buffs
  (STR→pet melee dmg, Valor→max HP, Haste→attack speed, Spirit of Wolf→move speed, HoT,
  Thorns reflect) as of 2026-06-10 (`Entity` has `PrimaryStats` + `active_buffs`; see
  systems_overview). Still open: AGI/INT/WIS are stored + buffable but have no pet
  dodge / spell-power model yet, so they're display-only.
- [x] **Pet level does not scale with owner level** — **DONE + playtested 2026-10-07 (interim
  A; ticked 2026-11-03)** (`xp_eligibility_and_pet_levels_checklist.md` §2, every row passing:
  Fennric's warder arrived at owner level minus 1 and respawned there, Summon Skeleton's level
  varied per cast; the fair-fight row was run with a charmed mob, which keeps the mob's own
  stats, so the 70% scalar has no tuning read yet. What exists is in systems_overview, Pets,
  "Pet levels". Option C, Beast Master taming, is its own entry below.) *(Original entry:)*
  *(found 2026-08-26: a level 22 Beast Master's warder is level 5)*. **Research DONE 2026-09-17 (user-commissioned): `docs/design/pet_levels.md`**
  — EQ classic (spell-owned pets, level rolled per summon, the max-pet ritual), EQ Legends'
  modern 1:1 simplification, WoW's owner-tracking shape, and SWG's taming + pet-maturity system
  (per the user's standing "more SWG influence" note). Three options in the doc: A =
  owner-derived levels now (warder = owner-1; Summon Skeleton capped ~10; optional variance
  roll), B = the EQ pet spell line with the content pass, C = SWG-style Beast Master taming as
  its own later epic. **DECIDED 2026-09-19 (user): C is the Beast Master's destination**
  ("Taming is needed... gives variation to pet classes") — summoners conjure, Beast Masters
  raise. **A proceeds as the interim** in the post-deploy server batch, with the discussion's
  two refinements: the variance roll on MANUAL summons only (warder deterministic owner-1),
  and pets at ~70% of the mob stat curve so a pet class is not a duo by itself (scalar is a
  playtest tuning knob). Accepted cost: A's free warder scaling is replaced by earned maturity
  when C lands — tell whoever mains Beast Master. B stays folded into the spell-backlog pass.
  **Interim A BUILT 2026-09-27, pending playtest** (server `1f73459` + `5cf7508`;
  `xp_eligibility_and_pet_levels_checklist.md` §2). Warder = owner-1 deterministic on both
  the auto-summon and the retreat-respawn; manual summons roll the EQ 0..=2 gamble; Summon
  Skeleton caps at 10; stats interpolate the hand-authored camp ladder at
  `PET_STAT_SCALAR = 0.70` (the tuning knob, `pet_templates.rs`), with an anchor test that
  fails if `zone_camps.toml` moves without the curve. All three summon paths route through
  one `summon_scaled_pet` helper. Integration test pins the original bug: a level 22 Beast
  Master now gets a level 21 warder.
- [ ] **Beast Master taming (pet option C)** *(split out of the pet level entry when interim A
  ticked, 2026-11-03)*. DECIDED 2026-09-19 (user) as the Beast Master's destination: SWG-style
  taming and pet maturity, summoners conjure and Beast Masters raise (`docs/design/pet_levels.md`,
  option C). Replaces the warder's free owner-1 scaling with earned maturity; tell whoever mains
  Beast Master when it lands. Also open from interim A: a tuning read on `PET_STAT_SCALAR`
  (0.70) with a summoned pet, the warder or a skeleton, alone against an even-con mob. Pairs
  with "Pet persistence across logout: a design call". Not designed; not a friends-build item.
- [ ] **Player inspect** — right-click a player to see their equipment *(audit 09-09 settled
  the 08-26 flag: this is BUILT, not "in progress" — the window is mounted by the HUD and
  opened by a chat command (`hud.gd` ~1399: `open_for` + `broadcast_inspect_player`) over the
  existing wire round-trip. Remaining: the right-click-a-player trigger this entry names, and a
  playtest — no checklist has ever exercised it)*
  **Right-click trigger BUILT 2026-10-02, pending playtest** (client-only, next export;
  `tell_reply_and_inspect_click_checklist.md` §3). A right-click tap on a living player targets
  them and opens inspect through the same path as `/inspect` (20 m client range, the server's
  30 m gate behind it); a right-drag is still the camera. The range gate itself has rows in
  `inspect_range_gm_audit_ban_checklist.md` §1.
- [ ] **LFG flag**, **Guild system**, **Dueling**, **Auction / bazaar**, and the later social
  layer recorded elsewhere and pulled in by the 2026-09-29 audit: **player-owned towns + guild
  taxes** (user idea 2026-06-18, "revisit later", sparked by the Banker fee mechanic) and a
  **mail system** (server_design.md open question 6, "defer until requested").
- [ ] **Language system wiring** — `hear_language()` passive gain not yet called from the
  chat-receive path; needs multiplayer chat RPC + trainer NPCs. (`hear_language`, `garble`
  and `grant_language` have no caller yet and are kept on purpose, user call 2026-11-18:
  unfinished, not dead.)
- [x] **Quest reward item follow-ups** — **STALE ENTRY, CORRECTED + TICKED 2026-10-02: both
  halves were done and playtested, and this entry never caught up.** (a) The **Tarnished
  Silver Ring's AGI +1 not applying** was fixed on 2026-07-14 (client `b1df906`, "Gear stat
  bonuses display in launcher mode": the six primary stats have no server-to-client sync, so
  the client's server-driven equip path now applies gear bonuses itself) and playtested with
  the ring as the test item: `gear_stat_display_checklist.md` §1-4, every row passing (equip
  toggles AGI, relog keeps it, death strips it, STR and CON items move too). The one note from
  that sitting ("unequip, relog, it is equipped again") was the disconnect-flush bug, fixed and
  passed in `disconnect_flush_checklist.md` §1. The 09-09 audit looked at this entry, disproved
  its hypothesis, and proposed a diff against the gnoll boots, without finding that the fix
  had shipped eight weeks earlier; a 2026-10-02 read of both sides of the equip path found
  nothing wrong because there is nothing wrong. (b) The **Hunter's Medal landing on turn-in**
  passed 2026-09-22 (`phase4_content_checklist.md`, the Rotfang turn-in row: refused on full
  bags, paid on the retry). One eyeball is left and has a row, not an entry: the Medal is a
  NECK item, the one slot nobody looked at for STR/CON on the sheet
  (`inspect_range_gm_audit_ban_checklist.md` §6).

### Security / exploits
- [ ] **A login on a pier or on the ship at the quay ends the live server** *(found 2026-12-23 by the
  review of the interiors, proved on the live commit with a real login)*. The login holds the saved
  height between the bed and the height a swimmer floats at (`tick/session.rs`, since 2026-12-01); on a
  deck over deep water the floor is the higher of the two, and `f32::clamp` panics: the world loop ends
  for everyone, each time that character logs in, until its saved position is changed by hand. Reachable
  by any player: log out on the pier. **FIXED on a local branch, `fix/login-on-a-deck` (server
  `aafd980`: one commit on the deploy tip `1f83186`, a one-line fix and its test; the whole suite green
  on the pair, 664 unit and 231 world tests), waiting on the user's word to push and redeploy** (server
  only: no zip, no migration; pushed before the redeploy the live holes below wait for, that one
  redeploy carries both). `feat/interiors` has it too.
  **One thing is left on the live code with only this fix shipped (measured 2026-12-24 on `1f83186`):**
  a login at one spot on the ship's deck, the gap between her two stairs that is boxed in by the rails
  and the capstan's bars, takes about a second of the world loop (0.4 to 1.4 s on this machine: the
  search for somewhere near to put the body tries sixteen straight walks from every spot it weighs),
  and the character is put a pace away. A hitch for everyone each time somebody logs in there, where
  today the same login ends the server. The interiors' placement search cures it (65 ms at worst, and
  the player stays where they stood); it is not a small patch for the live branch, whose rule for a
  spot a body can leave is an older one. Flagged, the user's call.
  **PUSHED 2026-12-24 (user: "Go ahead. And I'll handle the redeploy."), pending the R720 redeploy:**
  the server's deploy branch took `aafd980` and then the interiors on top of it (`e8512e1`, the entry
  "Interiors and doors in Coldrun"), so the one redeploy carries this fix, the live holes below and
  the interiors, whose placement search cures the slow spot on the ship's deck as well. Boot line
  `build="e8512e1" min_client=0.11.0 dev_cmds=false`; it needs the `b39dd2a` zip. Ticks on the test
  (`a_character_left_aboard_the_ship_comes_back_aboard`) once it is live. **2026-12-25:** the
  vehicles shipped on top (server `d6296e2`, zip `4aa36ce`, minimum client 0.12.0), so a
  redeploy made from now on reads `build="d6296e2" min_client=0.12.0` and carries this fix with
  it.
  **DEPLOYED 2026-12-28 19:55 UTC** in server `d6296e2` (R720 boot line `build="d6296e2"
  min_client=0.12.0 dev_cmds=false`; the vehicles' entry has the rest).
- [ ] **The live holes of December 23: closed on the server's deploy branch, pending the R720
  redeploy and the playtest** *(found 2026-12-22 and 12-23 by the reviews of vehicles slice 1c and
  its soaks; every one older than the vehicles and live on the R720; the user, 2026-12-23, asked
  whether to ship the fixes ahead of the vehicles: "Go ahead.")*. Server only: 23 commits on
  `b4c4df5` (`f9db5e5` to `1f83186`), **MERGED AND PUSHED 2026-12-23**. No wire change, no
  migration, no SQL, no zip, the minimum client unchanged (0.10.0): an ordinary redeploy whose boot
  line must read `build="1f83186" min_client=0.10.0 dev_cmds=false roamers=on`, the terrain and
  obstacle hashes unchanged (`a45ef5341205`, `c3b0578b0361`), `ledger check mismatches=0`. Proved
  apart from the vehicles on the deployed version, and again on the deploy checkout: fmt and clippy
  clean, 664 unit and 230 world tests, the fuzzing build. On the vehicles branch, where the same
  fixes were built first: 84 planted faults each caught, a million keep-away fights, 400,000
  chases, 123,764 fights searched for on the zone's own rocks and two and a half hours of fuzzing,
  clean. `live_holes_checklist.md` (33 rows); session note `session_2026_12_23_live_holes.md`. The
  seven entries below are what it closes. **Left, the user's:** the redeploy (stop, copy, start).
  **2026-12-24:** the login on a deck and the open doors build went onto the deploy branch on top
  of these (server `e8512e1`). If the redeploy of `1f83186` had not been made by then, the one
  redeploy carries all three: its boot line reads `build="e8512e1" min_client=0.11.0` and the
  obstacle line `obstacles=57941 prisms (46512 walk, 48330 sight, 275 doors), hash db4793308c8d`,
  and it needs the `b39dd2a` zip in the same hour. Whether `1f83186` ever ran on the R720 by itself
  is not known here (the host could not be reached from the dev box on the 24th); the entries
  below read "until the redeploy of `1f83186`" and mean the first redeploy at or past it.
  **2026-12-25:** the vehicles went onto the deploy branch too (server `d6296e2`, minimum client
  0.12.0, zip `4aa36ce`): the one redeploy made from now on reads `build="d6296e2"
  min_client=0.12.0` with the same terrain and obstacle lines, and carries all four.
  **DEPLOYED 2026-12-28 19:55 UTC** in server `d6296e2` (R720 boot line `build="d6296e2"
  min_client=0.12.0 dev_cmds=false`; the vehicles' entry has the rest).
- [ ] **A mob that could not reach its attacker could still be killed at no risk (the perch rule)**
  *(found 2026-12-22 and 12-23 by the reviews of vehicles slice 1c and a new soak; as old as the
  rule, and live on the R720 until the redeploy of `1f83186`)*. A mob that cannot reach its target
  is meant to be worth one second of blows, then to take no damage, and after eight to go home and
  heal (rule C5). Nearly every way of being out of its reach had a gap in that: a rock (it swung
  wide at each corner, and every new stuck clock had a second of its own, which a second player, a
  hop into its reach, a root, a stun or a step along the top each began), a bridge or a roof with
  open ground under it (nothing was ever asked: open for good), water, a cliff's edge, a fence met
  at a shallow angle, and two people in two such places turning it to and fro (on the valley's own
  rocks: 186 of 144,814 searched fights had a mob open past its second; 0 of 123,764 now). It never
  went home, never healed, and died for nothing. **BUILT, on the deploy branch (in
  `f9db5e5..1f83186`), pending the redeploy and the playtest** (`live_holes_checklist.md` sections
  1, 2 and 5). A held mob takes the walk to its target in its head, by the very steps its feet
  would take, and is held for as long as that does not get there; what it has used of its second
  stays used until it swings at somebody, has run free for a second or leaves the fight. Held by
  some sixty tests, by a soak that plays the cheat (one or two people a random mob can never reach,
  doing everything a player can; fuzz target `mob_keep_away`), by a search of the zone's own rocks
  for two places a mob can get to neither of (`PD_ZONE_FARMS`), and by the other half: on the
  zone's own ground a mob gets to people as often as before and is open on the way. **Flagged, not
  changed:** a mob whose way leads in under the edge of one of the valley's leaning rocks stands
  there, evading, until it gives up, about one chase in sixty on the zone's ground (the user,
  2026-12-23: "Can the mob not traverse the rock? is the player standing on top of the rock?" The
  player stands on the ground beyond the rock, where the mob could walk by going round; its head
  would meet the rock's underside on the straight way, and it looks for a way round a wall, not
  round a low ceiling. Nobody gains: it takes no damage there. Teaching it the way round is a
  change to the chase rule, offered, not built); a snared mob may give up going round a wide rock,
  since the eight seconds are flat; a mob that has not yet met what will hold it is open, rooted
  or not (an ordinary root-and-nuke).
- [ ] **One run in 37 off a cliff stopped at its edge, players and mobs alike** *(found 2026-12-23
  by the same soak; live until the redeploy of `1f83186`)*. The last step ending a hair past the
  edge, and still a little higher than it began, was refused as a climb onto the cliff's face, and
  refused again in every tick after, while the player's own screen had them over the edge. **BUILT,
  on the deploy branch (server `e7579f6`, `a47fe62`), pending the redeploy and the playtest**
  (`live_holes_checklist.md` section 3): a step over a crest climbs nothing. The body has left the
  ground in the next tick, key or no key. Tests `a_step_over_a_crest_is_no_climb`,
  `a_body_that_comes_over_a_crest_is_off_the_ground_in_the_next_tick` and the walk soak. Rule A5.
- [ ] **A client that held back its EnterWorld was a ghost** *(found 2026-12-22 by the reviews of
  vehicles slice 1c; as old as the lobby, and live until the redeploy of `1f83186`)*. A connection
  that has connected and not yet entered the world is in nobody's sight: no mob can find it, no
  player is told of it, it neither breathes nor falls. Its Moves moved it all the same: a modified
  client walked the whole zone unseen and unhurt, was told at each cell it crossed who and what was
  there, and then entered (or quit and was saved) where it liked. It rested at the seated rate in
  there, trained by it, and ran a cast bar nothing could break, to come in with the spell finished.
  A window closed on the character screen left its character linkdead for thirty seconds in a world
  it was not in; and a diver out of air had a fresh breath for a login, a quit from there and a
  login. **BUILT, on the deploy branch (server `b2efdee`, `0916cbd`, `4cd5b26`), pending the
  redeploy**: from the lobby a character can come in or go, and nothing else. Tests
  `nobody_walks_the_world_before_entering_it` and its neighbours in `tests/world/`. Rule A16. Ticks
  on the tests once it is live: an honest client cannot reach any of it.
- [ ] **A hostile spell that did no damage angered nothing** *(found 2026-12-23 by the reviews; live
  until the redeploy of `1f83186`)*. A snare, a root or a slow cast from beyond a mob's sight left
  it standing at home with nobody on its list: a free opener. And a mob charmed, worn down and let
  go stood at home with its wounds. **BUILT, on the deploy branch (inside server `9b88646`, tests
  `f906505`), pending the redeploy and the playtest** (`live_holes_checklist.md` section 4):
  whatever lands on a mob is resented (a point of hate, as a missed swing is), only damage is
  credit for the kill, and a mob nobody it hates is near goes home and heals. Rule C6.
- [ ] **A root, a stun or a mez held a body only from its next Move** *(found 2026-12-22; PvP only,
  and live until the redeploy of `1f83186`)*. A direction stored the moment before the hold landed
  was walked until the body's next Move came, and a Move stays fresh for half a second: a client
  that kept its Moves back walked on 2.5 m under every root, stun and mez. **BUILT, on the deploy
  branch (server `1e68bec`), pending the redeploy**: the direction a body acts on is read every
  tick through `PerConnection::acting_direction`. Test
  `a_held_body_walks_nowhere_on_the_direction_it_had`. Rule A17. Ticks on the test once it is live:
  an honest client always sends its Moves.
- [ ] **A relog cleared every spell and skill cooldown** *(found 2026-12-23 by the reviews; as old
  as cooldowns; the user, 2026-12-23: "relog/cooldown reset def needs to be fixed you can make note
  of it or fix it yourself.")*. Cooldowns lived on the connection and went with it, so a quit and a
  login were a fresh Gate (five minutes), Evacuate, Charm or Feign Death (a minute each), and a
  clean quit is instant. **BUILT 2026-12-23 (server `1f83186`), on the deploy branch with the
  rest, pending the redeploy and the playtest** (`live_holes_checklist.md` section 6): what is
  still running when a character leaves (a spell's own cooldown, a skill's, the global one) is
  kept by character in the server's memory (`tick/cooldown_ledger.rs`, the air ledger's shape) and
  handed back when the character comes in again, by way of the lobby or not. It runs on while its
  owner is away and is over when it would have been; a restart forgets it, with everyone out of
  the world. Tests: four unit tests and `a_relog_keeps_what_was_on_cooldown` (a Rogue's Evade
  refused after a quit, a login to the lobby, a quit from there and a login; an Enchanter's second
  Gate refused after a relog), three planted faults each caught. Rule S6. **Flagged, not built:**
  the client draws a relogged gem as ready and learns otherwise from the server's refusal (telling
  it needs a wire message, so a bump); buffs and debuffs still end at a relog, as they always have
  (resurrection sickness, a PvP snare or DoT: flagged on the Res-sickness entry in October), the
  user's call.
- [ ] **The fuzz targets had not built on the deploy branch since Coldrun** *(found 2026-12-22)*.
  Since `9a5023a` (2026-12-17) the bank soak reads the banker's place from `npcs::all()`, which was
  gated to test builds, so none of the `cargo-fuzz` targets compiled. **BUILT, on the deploy branch
  (server `4351824`)**: the gate is the one its neighbours have, and the on-demand CI checks the
  library with the fuzzing feature on. Two more of the same kind with it: a server run on Windows
  ticked 16 times a second, not 20 (`f9db5e5`; the R720 runs Linux and never did), and a swimming
  test failed about half its runs on a server that ticks a true twenty (`678a5f4`). No playtest
  surface: ticks on the builds and tests.
- [ ] **Six gaps the vehicles merge readers found and left** *(2026-12-24; given an entry of their own by the
  2026-12-29 audit, since they sat inside the vehicles entry where nobody would look for them; nothing
  built)*. All older than the vehicles but (d) and (f), and live on the R720; none makes or loses an item.
  (a) A relog brings a Beast Master's warder back at once at full health: its respawn wait is not kept in
  the cooldown ledger. (b) `/pet attack` on a player's id answers "Unable to attack <name>." from anywhere,
  so a modified client can learn who is online and match ids to names: the kind closed for spells in
  October. (c) `Consider` has no range or view check, so a client can ask which creatures are alive anywhere
  in the zone. (d) Merchants, quest turn-ins and the bank serve somebody in a vehicle's seat within their
  range: **the user's call**, allow it or not. (e) A relog clears the ten seconds "in a fight" that stop a
  boarding (low: a clean quit is an instant exit by design). (f) Three nooks on Coldrun's quay, about map
  (-770, 793), that a body set down there must jump out of. Proposed: (a), (b) and (c) as one small server
  build with a test each, no zip. Also noted then: a character in the lobby regenerates at the standing
  rate.
  **(d) DECIDED 2026-12-30 (user): it stays ("interesting. a midevil drive through."). (a), (b), (c) and
  (e) BUILT the same day** with the free deeds, local on `fix/free-deeds-and-four-gaps` (server `f8a6b8b`),
  pending the user's word to merge and the redeploy. (a) was wider than noted: nothing but a spell heals
  a pet, so a relog also healed a hurt warder for nothing; one comes back as hurt as it was left (whole
  after five minutes away, my number), a dead one when it would have come. (b) `/pet attack` goes only at
  what its owner can see, and everything else gets one line. (c) a consider answers only for a creature
  in view, or one's own pet. (e) the clocks of a fight are kept by the cooldown ledger. Rules A4 and S6;
  a test each with real clients, ten planted faults each caught. (f) is not built.
  **MERGED AND PUSHED 2026-12-31 (user: "yes to all four, go ahead and merge and push")** with the free
  deeds, server `fba7d9e`; pending the January 5 redeploy. The review before the push widened (e): a relog
  was a fresh swing timer too, and is not now.
- [ ] **Older holes the review of the free deeds found** *(2026-12-30; all but (g) closed 2026-12-31, **live on
  the R720 until the January 5 redeploy**, which has to come before strangers can reach the server)*. What it
  found: (a) a flood from one modified client ended everybody's connection; (b) a refused login kept its place,
  one of 64, until a restart; (c) bank coin and vault clicks without a limit; (d) a refused relogin drove its
  own linkdead body; (e) a pet went on at a player after `/pvp` off; (f) Aria of Dismay pulsed on anything; (h)
  a refused resurrection or pickup told what lies where; (i) a swing at a creature from 2.7 to 3 m always
  missed. **(g) is open, a build of its own after the door:** every creature's target, every hit, cast and
  death, and everybody's health, mana and stamina go to everyone in the world, so a client that only listens
  knows who is online and who is fighting what; the group panel needs some of it out of view.
  **BUILT, MERGED AND PUSHED 2026-12-31 (user, asked whether to fix them on a side branch before the cutover:
  "merge and push once the checks pass"), pending the January 5 zip and redeploy** (server `0feb839`, client
  `6b55be3`; no wire change, no migration, the minimum client as it was; session note
  `session_2026_12_31_older_holes.md`; rules N1 to N6, I8 and A21 new, I3, S2, S3, A4, A12, C3 and D1 amended).
  Building it found worse of the same kind, each shown with real clients on the code as it was pushed
  (`fba7d9e`): **one datagram could end the world for everybody** (three ways, in the network libraries
  themselves, renetcode and renet 2.0.0; two of them need no account), **one character could hold all 64
  places**, an accept landed on a trade the other side had just changed, and a blow with `/pvp` on for one tick
  could not be answered. What stands now: the server reads its own socket and looks at every datagram first
  (`world/transport.rs`); what one client sends is carried out at so many messages a tick and a budget for each
  kind (`world/budgets.rs`), and what others do never takes more than half of a player's channel; a character
  has one place, an account three; an accept counts once the other side's offer has stood for a second; `/pvp
  off` takes ten seconds from the last blow, whoever quits inside them is out for half a minute, no seat is
  given in them and no resurrection goes through, and a port takes nobody who has struck a player since it began
  to be cast; a kill goes to the group or the lone player that did the most, a group for all its members did
  between them (EverQuest's rule), each blow for what it took off, and its items, turns and coin are the group's
  as it stood then; a charm that ends gives the creature back the fight it was in, what players took off it
  while it was somebody's pet, and none of the hit points a buff had added (two friends could have any creature
  killed at no risk that way); a resurrection accepted while still lying dead is offered again, where it was
  used up; the login port has an end to what it gives a stranger, and the journal to what it writes of one
  account. The numbers are mine and the user's to change, each with its reason beside it in the code.
  Read-only agents read it six times over, each time what had changed since the last (seven, four, five, three,
  two and two of them; 46, 48, 17, 11, 10 and 7 findings); every finding was read in the source before anything
  was changed.
  On the final code: format and lints clean, 1,074 unit tests and 29 soaks, 308 tests with real clients, the
  login port's 11 and the rest, none failed; what reads the network on Linux as well, and 25 minutes of fuzzing
  there (22 million inputs, no crash); 224 rules of the server and 32 of the client broken one at a time, each
  noticed by a test; all 36 client checks and all 70 probes; the boot rehearsed on a copy of the dev database.
  **On the host, with the redeploy** (`docs/deployment/public_hosting_sitting.md`, step 3): the kernel's receive
  buffer raised and the new unit file with `LimitNOFILE=65536`; the boot then says `receive_buffer_kib=16384`.
  **For the hosting merge (Monday, b20):** seven server files and three client files conflict now; the session
  note's section 6 says which side stands where.
  **Left, noted, not built:** somebody invited by two groups has only the newest invitation, and the plate does
  not say whose it is; of two who fight together the one who did more can still leave with the kill, and a
  leader can put somebody out just before the last blow (EverQuest's rule is the same); a thing moved and
  offered in a trade in one tick can offer what took its place; 64 accounts between them can hold every place,
  and the login port's limits by address, a ban told only to whoever has the password and the cap of eight
  characters come with the hosting branch; a GM whose right is taken away keeps it until they leave; the session
  note's section 8 has the rest.
  **The user's:** whether the libraries' authors are told of the three faults (their current source still has
  them); how large a group may be (there is no limit today; EverQuest's was six); and whether anybody may charm
  a creature that others are fighting (today they may, and EQEmu's code asks nothing about it either: led 35 m
  away from them and let go, it walks home and is whole).
- [ ] **Splitting a bag destroyed what it held** *(found 2026-12-18 by a review run with Codex /
  Astra on an old copy of `inventory.rs`, then confirmed in the live code)*. `split_base` took a
  bag as a stack of one and moved it without its contents. No client code sends `SplitStack`, so
  only a modified client could, and it lost its own items (the books then mismatch); never a
  dupe. **BUILT 2026-12-18, pending the redeploy**: a bag with something in it is refused ("That
  stack won't split like that."); test `splitting_a_bag_never_loses_what_it_holds`, rule I7.
  Server only, no wire change, no migration. Ticks on the test once it is live, since an honest
  client cannot reach it.
- [ ] **Housekeeping audit 2026-10-23: the hotfix (Phase 0) and the later phases** *(the
  user asked for the code to be compared with the kodr-skills standards; findings and every
  id: `docs/security/housekeeping_audit_2026_10_23.md`)*. **Phase 0 DONE + playtested
  2026-10-26** (`hotfix_crash_and_dupes_checklist.md`, every row passing on `062ca07`: the chat
  line cut at "jumps ov" with no panic or restart in the journal; drops across a restart; a
  vault withdrawal and an item-paying quest turn-in surviving a hard kill 15 s later, past
  the last checkpoint, with nothing lost or duplicated; vendor stock; regression. What exists
  is in systems_overview, "Saving and shutdown"). Deployed 2026-10-23 (R720 boot line
  `build="3d938ca" dev_cmds=false`, 19:52 UTC) (server `6f18a5e` + review fixes `3d938ca` on
  the deploy branch, merged into `feat/server-speed` as `019bfb3`; client
  `tools/check_vendor_lockstep.gd`; `hotfix_crash_and_dupes_checklist.md`; server-only, no
  export). H1: one chat line with an accented letter at byte 512 crashed the whole server
  (a byte slice in the tick task); cut on a char boundary now. H2: a drop waited for the
  60 s checkpoint, so a restart after someone picked it up and logged out left the item with
  both; drops are saved at once (one commit per dropper per tick, at most four drops a tick)
  and so are pickups. H3: immediate saves wrote one store alone (the quest reward the bags
  only; corpse loot, death and the trade commit the bags and wallet but not the vaults), so a
  crash after an unsaved bank withdrawal left the item in two places; every store is written
  together now. H4: a failed read at login played on with empty stores and the next save
  wiped them (a whole account bank); the login is refused instead. H5: vendors sold any item
  with a price, named drops included; each vendor's stock now lives in `npcs.toml` too, and
  on `feat/server-speed` the vendor must also serve the buyer on faction. H6: a failed
  corpse save skipped the corpse for good; it retries next tick. Eleven tests, each failing
  on the unfixed code. **Phase 1, durability, DONE + playtested 2026-10-23**
  (`phase1_durability_checklist.md`: all ten required rows pass, the optional dev-box row not
  run; what exists is in systems_overview, "Saving and shutdown"). Deployed the same evening
  (R720 boot line `build="6c2bc45" dev_cmds=false`, 21:48 UTC) (server `b36904e` +
  review fixes `6c2bc45` on the deploy branch, merged into
  `feat/server-speed` as `a7a318f`; `phase1_durability_checklist.md`; server-only, no export;
  user calls: build on the deploy branch, the EQ-flavoured restart line). A stop or restart
  (SIGTERM, Ctrl-C, a closed console on Windows) now saves everyone first (failed saves
  retried for 12 s), then tells each player "The world is being restarted. Your progress has
  been saved; please log in again in a minute." (or that their last moments could not be
  saved), and exits non-zero if anyone was not saved; a second signal quits at once. One save
  path, `persistence::flush_connection`, for the checkpoint, logout, the retry queue and
  shutdown. A logout save that fails is retried every second and the account's relogin is
  refused until it lands (given up after 2 minutes with an error, to the last saved state).
  XP is written inside the corpse, quest-completion and resurrection transactions (a crash
  used to return a death's XP while its corpse kept the refund, and lose a quest's or a
  resurrection's XP). A failing world loop now ends the process. Five tests, each failing with
  its fix disabled. Accepted residual: a character whose corpse save failed (the database
  already failing) and who leaves before the retry is saved without its corpse. **The redeploy
  INTO this build is not clean** (the old binary is the one stopped): everyone logs out first.
  **Phase 3, guardrails, the part that leaves `tick.rs` alone, BUILT 2026-10-23** (server
  `01fd0ae` + review fixes `3f7c23a` on the deploy branch, merged into `feat/server-speed`;
  client `tools/check_all.ps1`; no playtest surface, tooling and tests). On-demand CI (user
  call: on demand, private-repo minutes; actions pinned by SHA, read-only, `--locked`): the
  suite and `cargo-deny` block, rustfmt and clippy report only until the reformat after the
  split. The advisory database matched against `Cargo.lock` found three real advisories,
  fixed by updating `tokio` 1.54.1, `anyhow` 1.0.104 and `event-listener` 5.4.2; two accepted
  in `deny.toml` with reasons (`bincode` unmaintained, the wire format; `rsa`, never
  compiled). The client decoder has a 16 KiB limit (trailing bytes still ignored, the
  append-a-field rule) and a throttled warning; `.env` loads before the runtime;
  `NetcodeKey` never prints; `#![forbid(unsafe_code)]` on three crates; property tests on
  coin arithmetic, inventory moves (base, bags, cursor; a planted merge dupe is caught) and
  the decoder. `check_all.ps1`'s first run found the dev box's wire-layer DLL missing
  `kick_retry_after`: the Oct 22 export must rebuild it. Not done: `cargo-fuzz` (needs a
  nightly toolchain outside `F:\Projects`), the lints turn-on and panic containment (after
  the split). The user chose to leave the PR rule on the deploy branch as it is (pushes
  bypass it). **Later phases (planned, not built):** 2 the `tick.rs` split, right after the
  Oct 22 bump merges (user decision); 3's remainder (lints, the reformat, panic
  containment); 4 the client/server line (fall damage on the server then `DeathBroadcast`
  gone, user decision; swing pacing on real haste; cast relays; intent budgets; a stats
  message; the ~20 unchecked lockstep pairs; wire hygiene); 5 remove the offline client code
  (user decision); 6 observability and auth polish.
  **Phase 5 step 1 DONE + playtested 2026-10-26** (`offline_save_online_checklist.md`: a
  level-up, Quit Game and a finished `/camp` left `character.save` at its 10/23 date; the
  optional Test Room row skipped, since Phase 5 removes the offline code; what exists is in
  systems_overview, `SaveManager`) (client
  `95354b3` on `feat/server-speed`; `offline_save_online_checklist.md`): `SaveManager.save()`
  refuses online, so an online character no longer lands in the Test Room's `character.save`
  (it was written on every level-up, zone load, Quit Game and finished camp, and the Test Room
  loaded it as its own); probe `tools/probe_save_manager_online.gd` fails on the old code.
  **Phase 4's fall damage DESIGNED 2026-10-23: `docs/design/server_fall_damage.md`**, five
  decisions waiting on the user (§7). Found while verifying: **online, falls have never hurt an
  ordinary player** (the fall goes through `DamageSelf`, a dev command; the client prints the
  hit, the server ignores it; a GM's falls apply and are each audited as a GM action), so
  `DeathBroadcast` has no honest online sender except the Test Panel's Trigger Death, and B1
  can close now (gate it as a dev command, slice 0) without waiting for the height model,
  which slice 1, the server simulating the fall, does need. That reverses the agreed order,
  so it is decision 1. **ALL FIVE DECIDED 2026-10-24 (user): "follow your recommendations"**
  (slice 0 now; a share of max HP, safe drop near 2 m; shields do not soak a fall; GMs take
  falls, no audit row; Safe Fall later). **Slice 0 DONE + playtested 2026-10-26**
  (`fall_damage_slice0_checklist.md`: Trigger Death kills the GM and is audited, mob deaths and
  respawns unchanged for a GM and a plain account; the jump row skipped, no high point online,
  the probe covering it; what exists is in systems_overview, "Respawn, bind points, and the
  death lock"). Server half deployed 2026-10-25 (R720 boot line `build="779a033"
  dev_cmds=false`, 19:34 UTC) (server `779a033` on the deploy branch, merged into
  `feat/server-speed` as `062ca07`; client `99f649b` on `feat/server-speed`;
  `fall_damage_slice0_checklist.md`): `DeathBroadcast` is a dev command (test
  `death_broadcast_is_a_dev_command` fails on the old handler; the eight tests that kill with it
  make the account a GM); online a fall computes nothing, Trigger Death sends a dev
  `DamageSelf` of the whole bar, and no `DeathBroadcast` follows a death (probe
  `tools/probe_fall_and_death_online.gd`). Slice 1 waits on the server height model.
  **The Oct 22 bump MERGED AND DEPLOYED 2026-10-25** (both deploy branches fast-forwarded:
  server `062ca07`, client `19f4ca3`; R720 boot line `build="062ca07" dev_cmds=false`,
  2026-10-26 00:27 UTC) **on a fresh world** (user: no accounts or characters carry over; the
  old `world.db` retired as `world.db.retired-2026-10-25` beside a backup snapshot, the new one
  built by every migration on boot). Every checklist written "pending the Oct 22 bump" is
  runnable once testers hold the export from `19f4ca3`. Prepared earlier the same day
  on `bump/oct22` (both repos' merges ready: the
  server's is a fast-forward, the client's merged with no conflicts; every check green with a
  DLL built from `feat/server-speed`). **Phase 4's lockstep item (B4) mostly BUILT the same
  day** on that branch: `check_constant_lockstep`, `check_skill_table_lockstep`,
  `check_character_lockstep`, `check_discipline_lockstep` (tooling, no playtest surface).
  **The overnight of 2026-11-01 (user: "do all four"), all pending the playtest**
  (`overnight_2026_11_01_checklist.md`; the findings doc's new §5 says where the audit stands
  and how to finish it). (1) **Phase 6's tick timing BUILT** (server `d4f1a2a` on the deploy
  branch, merged into `feat/facing`; unit tests on the window and percentiles): a once-a-minute
  `world health` log line (tick work at the median, 99th percentile and worst, ticks over the
  50 ms budget, the checkpoint's time) while anyone is online, or when a tick overran;
  **DEPLOYED 2026-11-02 16:24 UTC** (R720 boot line `build="d4f1a2a" dev_cmds=false`, nobody
  online at the stop, `saved=0 unsaved=0`, `ledger check mismatches=0`); **§1 PASSED 2026-11-02**
  (two seats: about 1,200 ticks a minute, `over_budget=0`, the median tick 0.5 to 0.8 ms and the
  worst 13.3 ms, one checkpoint a minute at 3 to 13 ms, no line once both had logged out). §2
  and §3 were marked the same day on the pre-bump builds and are run again after the bump.
  **Rerun on the bump build 2026-11-06 and 11-09 (the master sheet): every §2 and §3 row
  PASS** but the console row's rerun, which waits on the tester's word. (2) **Phase 2's split BUILT** on server `refactor/tick-split` (from
  `feat/facing`, eight commits, the suite green after each: 350 unit, 161 world tests):
  `tick.rs`'s 13,820 lines are `tick/`, `run` about 330 lines calling 23 step modules in the
  order they always ran, `WorldState` and `Intents` in `state.rs`, 5 modules of shared rules;
  moves only, checked line by line against the old file; and the integration tests are one
  binary, `tests/world/`, a module per domain over one harness (`world_smoke.rs`'s copy gone).
  (3) **Phase 5 BUILT** on client `refactor/remove-offline-code` (from `feat/facing`, 15
  commits, about 6,400 lines out): the offline game removed (`Network`, `SaveManager`,
  `Transformations`, `WarderAI`, local enemies, pets and loot, the offline lobby, the client's
  own regen and buff ticks, every `is_launcher_mode()` branch), the Test Panel's client-only
  buttons gone and its server-routed tools kept; all 12 checks, 11 probes and a headless boot
  pass; two online bugs fell out (the group panel marked the wrong own row; the pet's local
  assist errored on every hit). Both branches merge after `feat/facing` on the next bump day.
  (4) The older checklists triaged a second time (the planner's b9).
  **The audit's code items finished 2026-11-02** (user: "Lets finish the audit, not fold it
  into the To-Dos"; server `refactor/tick-split`, seven commits from `1c35cf7` to `8afc96c`,
  the suite green after each, 352 unit and 163 world tests; they ride the split's bump-day
  merge, and `overnight_2026_11_01_checklist.md` §2's rerun covers them): **panic containment**
  (a panic handling one client's message undoes that client's whole tick, then drops it as a
  cut connection, lingering and saved at the reap; the world carries on. The first version,
  `1c35cf7`, dropped the client unsaved, which the review found let a dead player relog alive
  and a low-health one leave a fight at once; fixed in `3f1d4f2`); one helper per duplicated job (F6);
  `IdKind` for what an entity id names (F7); `CoinAmount`, so a client's coin amount is checked
  once at the message (F8); `DbError`, `MoveError` and `TradeError` (F9); log lines name the
  acting player `char_id`, a `client{char_id, account_id}` span, the client id on decode
  warnings (M9); fuzzing (F11: a seeded soak of 20,000 random messages through the handler in
  every `cargo test`, and `cargo-fuzz` targets in `fuzz/` whose coverage-guided run needs
  Linux). M7 / F3 closed by measurement (worst tick 13.3 ms against 50). User calls the same
  day: `/pvp` stays a player toggle; B1 slice 1 handed to the fall damage design (noted in the
  height model handoff); the R720's tailnet-only bind and off-host backup wait. **Left:** the
  bump-day merges, reformat and lints; B6 wire hygiene and B4's stats message (the next protocol
  bump); M4, M6 / F4, L2, L8 on `feat/public-hosting`. F7's `CharId` newtype skipped (user,
  2026-11-02). **The long fuzz run DONE 2026-11-02** (WSL, an hour on `3f1d4f2`, 169 million
  messages, no crash). **The bump PREPARED 2026-11-02 night on `bump/nov` in both repos** (user:
  work through the night; nothing deployed or exported): `feat/facing`, the split and the
  offline removal merged, the one-time reformat, the lints turn-on with CI's fmt and clippy
  blocking; every server test, client check and probe green, a second fuzz hour clean (208
  million messages). The bump day is now a fast-forward of both deploy branches to it. **The
  `unwrap` / `expect` rule BUILT 2026-11-03 on `bump/nov`** (`29fa206`): denied in live code, the
  57 sites made checks before anything moves, logged unreachables or stated invariants; review
  pass folded in. **The bump was to wait until after the Nov 8 evening (user, 2026-11-03); on
  2026-11-05 the door moved to Thu Nov 12 (the friends busy on the 8th) and the bump moved in
  front of it** (user: "now that the date is pushed we can add this new tech"), and **MERGED AND
  DEPLOYED the same evening** (server `267065f`, client `da83ea8`: the split, the offline
  removal, the reformat and the lints are on the deploy branches and the R720; row o20); the
  sheets (`overnight_2026_11_01_checklist.md` §2 and §3 among them) and a second pre-door check
  follow before the last zip goes out.
  Status per finding: the findings doc's §5.
  **The cross-over audit of 2026-11-17** (user: confirm "no cross-overs or trips" after the ten
  parallel-session pieces since the bump; plan `docs/security/crossover_audit_plan_2026_11_17.md`,
  findings `crossover_audit_2026_11_17.md`): every code seam read clean; the trips were records
  (fixed the same night: the overview's compass line, the runbook's boot line, the Test Panel
  list, the author tool's "Next" line); three flaky tests found by a ten-run loop and made
  deterministic (test code only). Open from it: the hosting branch's merge-forward, the eleven
  worktrees at merged tips, the planner republish, and the fuzz and live-roamers hours. The
  companion structure assessment (`docs/design/code_structure_assessment_2026_11_17.md`) has six
  ranked recommendations; **R1 DONE 2026-11-18** (20 dead client functions deleted, five kept
  on the user's read as unfinished, the floating XP toggle wired instead; client `9f6c775` +
  `5940a0b`) and **R2 re-analyzed and DONE 2026-11-18** (the assessment's §8: `apply_casts`'s
  eleven arms moved into `cast_*` functions byte for byte, the 580-line prelude untouched as
  the security property; the `handle_message` half dropped, 77 arms averaging 25 lines; server
  `09b03ff` to `2ddfe7b`, one commit per arm, each token-compared and suite-green); **R3 DONE 2026-11-18** the same way (`RemoteEntity` under the three remote bodies, `RemoteEntityManager` under the five managers, a probe first; client `5b1347a` and the commit after); **R4 re-analyzed
  and DONE 2026-11-18** (the assessment's §10: the chat commands out of `hud.gd` into
  `scripts/hud_chat_commands.gd` as two lookup tables and one function per command, every body
  token-identical; `tools/check_chat_commands.gd` in `check_all.ps1` holds every command and
  fails on one with no row; bare `/give`, `/lang`, `/kick`, `/damage`, `/heal` and `/tell` print
  their usage; client `1cc2088` to `13b795a` and the commit after; rides the next export;
  `feat/gm-flight`'s `/fly` arm is re-added by hand at its merge, the flight handoff says how); **R5
  re-analyzed 2026-11-18** (the assessment's §11): a rule, not a task, nothing built (25 of 27 UI
  scripts are code, the rule has held once in four since 06-09, a scene saves a quarter of a window
  script with no shared seam, and every window converted before the theming pass is laid out
  twice); **R6 re-analyzed 2026-11-18 (the assessment's §12): a rule whose first step is a reading, not
  code.** The health line has not been read since the 4 km zone, the roamers and the obstacle rule
  landed (last: 11-11, median 0.5 ms, worst 19.1 ms, two players); the wildlife sheet's `world
  health` row is that reading; a per-step breakdown in the line only if it has climbed. **A
  first reading, 2026-11-30** (the December build on the R720, one GM flying the zone, 124
  mobs by day and 138 after dusk): median 0.4 ms, 99th percentile 0.5 to 2.9 ms, worst
  13.1 ms, `over_budget=0` in all six windows. Not climbed. One player only, so the wildlife
  sheet's row with everyone online still stands. **The
  assessment's list is finished; R5 was then executed on the user's call on `feat/ui-theme` (the
  UI theme entry it carries).** The three
  dead wire intents (`StackAll`, `TurnInQuest`, `CancelCast`) came off on `bump/dec` on
  2026-11-29 (server `b79e05e`, client `b8ff8a5`; the vault entry under Multiplayer /
  networking has the detail) and reached the deploy branches with the December bump on
  2026-11-30 (server `429f373`).
- [x] **Quit Game is an instant exit from a fight** — **CLOSED 2026-12-01 by user decision:
  "no, quit game works as intended right now."** Nothing is built and nothing changes: a
  clean `Disconnect` (the Options menu's Quit Game) leaves at once, the window's X and a
  dropped link linger 30 seconds, and rule S3 covers the unclean drop only, by design. Do not
  re-raise it as a finding; if the game is ever opened beyond people the user knows, it is
  one line of the public-host review. *(Original entry:)* *(found 2026-12-01 while checking how a
  diver leaves the water; read in the code, not tried in play; nothing built)*. A clean
  `Disconnect` reaps the body at once (`handlers.rs`: `conn.clean_disconnect = true`,
  unconditionally; `session.rs` treats it as clean unless the body is in mid-air), and the
  Options menu's Quit Game sends exactly that (`Net.leave_session`). So a player who is
  losing a fight, or any modified client at any moment, leaves the world at once, saved
  alive, where the window's X button and a pulled cable linger for 30 seconds. Rule S3
  ("an instant exit is an escape from any fight") holds the unclean drop only. This is the
  camp design's own shape (2026-06-20: "Completion is client-driven... the server just stops
  tracking"), written when a finished `/camp` needed some way to exit, so `/camp`'s 30
  seated seconds are a courtesy an honest client keeps and nothing the server asks for. For
  drowning it gains nothing (the air ledger of swimming slice 2 gives a returning body the
  air it left with); for a fight, a fall already in progress excepted, it is a free way out.
  **Proposed:** the server takes a `Disconnect` as clean only when the camp it started has
  run its full time on the server's own clock (`camp_since`, which the server already keeps
  and already cancels on a stand, a move or damage); any other `Disconnect` lingers like an
  unclean drop. The honest client's Quit Game then leaves the body 30 seconds in the world
  unless the player camped first, as EverQuest's exit did; the client says so before
  quitting. Server only for the rule; a line of client text. Waits on the user's go.
- [x] **The walk soak: the movement step under random input, and its two finds** — **DONE
  2026-12-01, ticked on the tests with the build live (user: "go ahead and tick the walk
  soak")**. It has no playtest surface of its own, as the entry said from the start: the
  seeded soak `random_walks_never_break_the_rules_of_where_a_body_may_be` runs in every `cargo
  test`, the two regression tests in `tick/movement.rs` each fail with their fix removed, 27
  of 28 planted faults are caught, and an hour of fuzzing on four targets found no crash; the
  build carrying both fixes (`5847ba2`) is live on the R720 since 2026-12-01 20:57 UTC. No
  fall has been taken in play on that build yet; the fall rows of `gm_flight_checklist.md`
  section 10 and the height sheet are the regression when they are next run. What exists is
  in systems_overview, World & environment, "The walk soak"; its flags (a body inside a solid
  at the plate's very edge, a pit of faces with no floor, no soak for mobs and pets) are kept
  there and below. *(Original entry:)* *(user,
  2026-11-30, heading to bed after the plate's-edge redeploy: "got something to work on?"; the
  bank soak's shape, for the step this morning's hole was in)*. **BUILT 2026-11-30 (night,
  unattended) on `test/movement-soak`; MERGED AND PUSHED 2026-12-01 (user: "merge the soak
  first, so one redeploy carries both"), pending the redeploy, which waits for the town
  rebuild** (the server deploy branch fast-forwarded to `9c83522` and pushed: `917ac49` the
  pure move, `9c83522` the soak and the fixes, two commits on `e3d0407`; not deployed, the
  R720 still runs `e3d0407`; server only: no wire change, no migration, no client change, no
  zip of its own; session note `session_2026_11_30_walk_soak.md`). The handler's soak only
  stores a Move; the step that takes it (`tick/movement.rs`) is where a client could be let off the map,
  through a wall, up a cliff or down one unhurt. A walk (`world/fuzzing.rs`, fuzz target `walk`)
  builds a small ground from random bytes (shelves, hills, cliffs, steps, solids on it and
  across its edge), stands a GM on it as a login would, and plays ticks through the real handler
  and the real step: Moves of any direction, several in one tick, stale sequence numbers,
  numbers that are not numbers, silences, flight on and off, flings, a death and a respawn, a
  dropped link. Every tick is held to the rules: a position is a number and a message alone
  moves nobody; a body that stood on the plate is still on it; never under the ground; the dead
  lie still; a flier inside its speed, over the ground and under the ceiling; on the ground no
  solid entered, no further than a run and nowhere on no input, no climb past the slope limit,
  the ground followed down only onto a floor and only as far as the snap; in the air never
  upward and never into a solid, the fall the one that began, a landing only on a floor and for
  the design's cost of the height (nothing after `fly off`).
  `random_walks_never_break_the_rules_of_where_a_body_may_be` runs 3,000 walks (about 650,000
  ticks, four seconds) in every `cargo test`. To make the step callable for one body,
  `run_movement`'s per-connection body became `move_body` and the fling and fly arms
  `apply_fling` / `apply_fly`, moved token for token (checked by script), in a commit of their
  own. **Its first run failed: two finds, both in the falling branch, both fixed on the branch
  with a test each.** (1) **A falling body could be carried upward.** Where two faces meet in a
  fold, the slide that clears a body from a face has nowhere lower to go: each wall passes the
  body to the other, and after its eight passes it stood up one of them, higher the faster it
  fell (1.45 m in one tick in the test's fold). **Live on the R720 since the falls shipped
  (2026-11-05):** the zone has 1,074 such folds, 578 of them within 10 m of walkable ground.
  Worth little to a cheat as far as I can see (the fall's cost is still measured from where it
  began, and every lift needs a fall first; not proven), a real fault in what players see. Now
  ground above the body is never where a fall takes it, after a slide as after a step. (2) **The
  morning's plate-edge hold set a falling body down at the edge without asking the solids:** a
  body turned past the edge by a column was put inside the column. Not reachable on the live
  zone (no solid stands within 98 m of the plate's edge); a turn past the edge is now not taken
  in the air, as it already was not on foot. Tests: the two regression tests in
  `tick/movement.rs` (each fails with its fix removed), the soak, and 28 faults planted one at a
  time in the movement, fall, terrain, handler and flight code: 27 fail the soak, the 28th
  removes a guard a second guard repeats. 150,000 walks (about 33 million ticks) clean; fmt and
  clippy clean; the whole suite green on the branch (766 tests). **An hour in WSL (24 cores, six
  forks a target) on `9c83522`, all four targets, no crash, no timeout, no out-of-memory: `walk`
  9.1 million walks, `bank_sitting` 6.5 million sittings, `handle_arbitrary` 24.2 million
  messages, `decode_and_handle` 34.6 million.** Rules A5 and A6 name the three tests.
  **Flagged, not built:** a body inside a solid at the plate's very edge (a GM
  landing there from flight) is put out past the edge and held back in, so it cannot walk out
  (`/fly` does; no such solid exists); a pit of faces with no floor in it holds a fallen body in
  the air for good, by the fall design's own rule (the terrain author's report does not look for
  one); mobs and pets have no soak of their own; the soak's body carries no speed buff, snare or
  load; the client's body (`player.gd`, not exported) still clamps a turn past the edge to the
  edge where the server keeps its place (the picture only). **Left (2026-12-01):** the redeploy
  (the town branch merged the deploy branch in and both deploy branches were fast-forwarded to
  it the same day, so the one redeploy's boot line reads `build="5847ba2"` and
  `min_client=0.4.0`; the town entry under World systems has it).
  The user's plan is one redeploy for this and the town rebuild: `feat/town-rebuild` merges
  the deploy branch in again first (a clean merge, checked with `git merge-tree`; until it
  does, a fast-forward of the deploy branch to it is refused), both deploy branches then
  fast-forward to it, and the boot line reads the town branch's tip and its obstacle hash
  (`403bdbc67c4c`), not `9c83522`. If the town slips, this is an ordinary redeploy by itself
  (boot line `build="9c83522"`, `dev_cmds=false`, the same terrain and obstacle hashes).
  `feat/public-hosting` has the deploy branch merged in again (server `102ef3a`, the suite
  green). No playtest surface of its own: it ticks on the tests once the build carrying it is
  live, the regression being any fall (`gm_flight_checklist.md` section 10, the height sheet's
  falls rows).
  **DEPLOYED 2026-12-01 20:57 UTC with the town rebuild** (R720 boot line `build="5847ba2"
  min_client=0.4.0 dev_cmds=false roamers=on`, the terrain hash unchanged, nobody online at
  the stop, `ledger check mismatches=0`). The build carrying both fixes is live; the
  regression rows (any fall) are runnable on the `fb88546` zip.
- [ ] **Client-decided outcomes (audit 2026-10-19)** *(user, 2026-10-19: "Events happening on
  the client are a no-go")*. Findings, verified by hand: `docs/security/client_authority_audit_2026_10_19.md`.
  Order, worst first (user: "go ahead with recommendations"): (1) the server stops relaying
  client-made Hit/Miss/Evade broadcasts (only the Test Panel sends them; since the 10-14
  stand-on-hit client change a forged one would stand another player, cancelling seated regen
  and `/camp`; not live until the Oct 22 export); (2) movement speed decided by the server (a
  modified client runs 1.5x; Spirit of Wolf counts twice for an honest one; mounts and carry
  weight need server models); (3) heal and nuke stat bonuses and casting-skill multipliers on
  the server; (4) the melee miss roll and weapon-skill damage on the server; (5) memorized
  spell gems tracked by the server (a wire message); (6) active skills, Bard songs, alignment
  and fall damage as their own builds (the first three have entries already).
  **Fixes 1 to 3 BUILT 2026-10-19, pending the redeploy, the Oct 22 export and the playtest**
  (`client_authority_fixes_checklist.md`, 15 rows). (1) server `23bba2c`, deploy branch: the
  three relays gated and audited like any dev command; the relay test has a plain account's
  forged hit reach nobody (fails on the old relay). (2) `feat/server-speed` in both repos,
  server `9a3e1aa`, client `291d433`: `RUN_SPEED` (5 m/s) x the server's speed buff x snare x
  the new `encumbrance.rs` (coins and every carried and worn stack against 10 + STR, a port of
  the client's `encumbrance.gd`; `items.toml` gained `weight`, compared by
  `check_item_lockstep.gd`); the stamina half of encumbrance, documented but never wired,
  now runs; mounts refuse online. Test: the per-tick step off the server's own Position fan
  (0.25 m run, the same for a forged over-long direction, the crawl floor at 40,000 copper),
  failing on the old formula at 0.375. **Must ship with the export**: an older client against
  the new server walks at two thirds speed. (3) server `b81da60`, deploy branch, works with
  any client: `spell_power.rs`, the client's formula as is (user: "stick with the client's
  spell formula for now"): `(base + INT x 0.5) x evocation` on hostile spells, `+ WIS x 0.3`
  on heals, abjuration on absorbs, alteration on durations, a per-hit crit off INT; the
  alignment multiplier waits for server-side alignment; six spells missing from the server's
  discipline map added. Tests: unit tests on the formula; a heal test (60 + WIS x 0.3, flat
  60 on the old code). Research for the later balance pass: `docs/design/spell_formula_research.md`
  (EQ, WoW, D&D 5e and 3.5e, M&M, Lineage II). Also found and fixed on the way: the
  hand-eating test raced the hunger drain (`3173fbc`).
  **Fix 4 BUILT 2026-10-19, pending the Oct 22 bump and the playtest** (`feat/server-speed`,
  server `fb49a20`, client `031d435`; checklist §4). `combat.rs` owns the whole swing, the
  client's `weapon_skills.gd` numbers: the miss (35% at no skill to a 5% floor, 80% with a
  weapon type the class cannot use, the off hand 20 points more, accuracy buffs off), the
  skill damage multiplier (1.0 to 1.15, 0.5 unusable); a seated target is never missed. A miss
  fans a Miss; on a mob it adds one point of hate (my call, EQ's: a swing angers a mob, and it
  keeps the pet's assist working) and trains the weapon skill and defense, as the client did.
  The client rolls no miss online and draws the server's on whatever it hit, with "You miss
  X.". Four weapons named no skill (the server judged them hand-to-hand, the client's name
  table otherwise, so they trained the wrong skill): both sides name it now. Test:
  `the_server_rolls_the_melee_miss` (a Rogue with a two-handed staff, a Miss in eight swings;
  fails with misses disabled). Tests that need a landed swing master the attacker's skill; the
  six camp-walking tests walk by the server's own position, not the wall clock. **Fix 5 waits
  on the user's yes for a migration** (the server has nowhere to keep a character's spell bar).
  **Fix 5 BUILT 2026-10-19 (migration approved: "go ahead"), pending the Oct 22 bump and the
  playtest** (`feat/server-speed`, server `ea9ff32`, client `817c786`; checklist §7; migration
  `0015_spell_gems_and_logout_time.sql`, forward-only, ships in the merged build). The server
  holds the bar (`spell_gems.rs`, the client's rules: ten gems, `3 + level/5` open, memorize
  seated 2 s at half the mana, forget free; **memorizing is free since 2026-10-26** (user: "spells
  will be memorized for no cost of mana. Casting the spell is where the cost of mana comes in.";
  server `c81dca9`, client `1927872`, test `memorizing_takes_two_seated_seconds_and_no_mana` and
  probe `tools/probe_memorize_free.gd`, both failing on the old code; server DEPLOYED 2026-10-27
  02:46 UTC, boot line `build="c81dca9" dev_cmds=false`; the client half rides the next export; `client_authority_fixes_checklist.md` §7's row updated)) and refuses a cast of a spell in no gem before
  anything is spent. New intents `MemorizeStart` / `MemorizeFinish` / `ForgetSpell` /
  `SeedSpellGems` and a `SpellGems` snapshot, under PD_W0028; the DLL's four sends and
  `spell_gems` signal, wired by name. **Existing bars** lived only on players' machines, so a
  character the server never held a bar for offers its bar once, each spell checked as a
  memorize would be (accepted residual: that one seed skips the memorize time and mana, for
  spells the character could memorize anyway). Tests: a refused unmemorized cast, the memorize
  timing (early, stood-up and closed-gem refusals, then half of 20 mana), the one-time seed
  across a relog; the harness pre-memorizes every class spell, so the 70 existing casts are
  unchanged. **Hosting-branch note:** add the four spell-bar intents to the per-connection
  intent budgets when `feat/public-hosting` merges (a refused one answers with the bar). **The
  client-authority list's fixes 1 to 5 are all built;** item 6 (active skills, Bard songs,
  alignment, fall damage) stays as their own builds. **Item 6's active skills BUILT
  2026-10-19** (the "Active skills partly do not work online" entry has it); **Bard songs
  BUILT 2026-10-20** (the "Bard song rework" entry); **alignment DESIGNED 2026-10-20** as
  part of the factions design (the "Faction system" entry, `factions_and_alignment.md`,
  decisions pending); **alignment BUILT 2026-10-23** with factions slice 1 (that entry);
  **fall damage BUILT 2026-11-04** (the height model entry under World systems, slice 2):
  the list is closed.
  **Phase 4's swing pacing and cast relays BUILT 2026-10-30 (night), pending the redeploy and
  the playtest** (server `3c10935` + review fixes `e8810db` on the deploy branch;
  `haste_limiter_and_cast_relay_checklist.md`, 15 rows; server only, no export). The
  swing-rate limit assumed everyone fully hasted (a modified client could swing at twice an
  unhasted honest rate); it reads the player's own Haste buffs now (`PerConnection::haste_total`,
  the sum, which can only be as lenient as the client's single strongest) and paces a swing
  at the greater of the current haste and the haste the hand's last accepted swing was judged
  at (`last_swing_haste`), since the client timed this swing when that one fired: a Haste
  that runs out between two swings costs no honest swing, and a forged client gains one swing
  at the expired haste and nothing more. The weapon never carries (the review caught that a
  carry of the last swing's whole pacing could be farmed by alternating a dagger and a staff
  every swing, the staff swung at the dagger's pace for good); the client re-times its swing
  on a weapon change instead (client `c572f7c`, next export; until it, a swap to a slower
  weapon inside its old interval may drop one swing). The same review found the client
  applying a self-cast Haste locally at the release, so a refused release left a phantom
  haste the limiter would have punished for eleven minutes: a CastSpell refusal now fans the
  caster's true BuffSnapshot (`e8810db`), and online the client waits for the snapshot
  instead of applying the haste itself (`c572f7c`). The gates: fists 1.65 s unhasted (0.65
  for everyone before), 1.05 s under the Enchanter's 30%. The cast relays sent peers whatever
  `spell_name`, `duration` and fail `reason` the client wrote (any string on every screen in
  view, a bar stretched at will, a non-finite duration never checked); only a spell the server
  knows is relayed now, under its own name and at its own cast time (the late-joiner seed
  reads the same number), and a cancel carries one fixed word, `cancelled` (no client shows the
  relayed reason). Tests: unit (the gate at each haste and the carry-over rule) and two
  integration tests failing on the previous source (a hasted Enchanter's four swings at 1.3 s
  all answered and an unhasted Warrior's at 0.9 s every second one dropped; B sees Ice Spear's 1.0 s
  bar against a forged 2.5, a made-up spell reaches nobody, a forged fail reason is not
  relayed); the attack-paced tests swing at the weapon's own delay; the suite 157 of 157.
  **DEPLOYED 2026-10-31 18:23 UTC** (R720 boot line `build="e8810db" dev_cmds=false`, nobody
  online at the stop, `saved=0 unsaved=0`, `ledger check mismatches=0` at the boot); the sheet
  is runnable on any client (§1's weapon-swap row has the current-export caveat written on it).
  **Sheet run 2026-11-01: every row marked, one finding.** One honest swing was dropped at
  22:07:11 (WAROI, a club, after a Haste had run out between fights). A Godot Timer applies a
  `wait_time` changed in its own timeout handler one gap late (measured with a headless
  probe), so the client paces swing N+1 by the interval set at swing N-1, and the server's
  one-swing haste carry is one swing short. **Fix BUILT 2026-11-01 night, pending the redeploy**
  (server `d40e505` on the deploy branch, merged into `feat/facing`): the server carries the
  haste of the last two accepted swings, and counts an expired Haste for one second (the client
  hears of the expiry a round trip late); a forged client gains at most two swings at an expired
  haste. Unit tests replay the client's timer against the rule (the old one-swing carry drops
  one swing in each expiry case, the new rule none); the late-joiner cast seed got its own
  integration test, which settles the server half of the sheet's inconclusive Gate row.
  **DEPLOYED 2026-11-02 04:20 UTC** (R720 boot line `build="d40e505" dev_cmds=false`, nobody
  online at the stop, `saved=0 unsaved=0`, `ledger check mismatches=0`); row 6 replays as
  written.
> Findings doc: `docs/security/exploit_audit_2026-07-08.md` (read-only audit, ran 2026-07-10/11).
> Finding #1 (ungated `/give`) is **fixed** (2026-07-16), and the **per-account `is_gm` keystone is
> DONE + playtested 2026-07-19** (server `82f55a9`, a green integration test, and
> `gm_access_checklist.md`): dev commands now gate on `conn.can_use_dev_cmds()` = `is_dev || is_gm`,
> so a hosted server runs with `PD_DEV_CMDS` off and grants tools to a GM account only (set it with
> the `grant_gm` bin). See systems_overview → "GM access + dev tooling". The **`Respawn` dead-check**
> (finding 3) is **DONE + playtested 2026-07-20** (server `0d908d1`, integration test
> `respawn_requires_being_dead`): `Respawn` gates on `conn.death_processed`, so a living player's
> Respawn is a no-op (no HP top-up). The **CastSpell class/level gate** is **DONE + playtested
> 2026-07-22** (server `a96826d`, `cast_class_level_gate_checklist.md`): the cast resolver rejects a
> `CastSpell` unless the caster's class is in the spell's `classes` and their level meets `min_level`,
> checked before any mana / cooldown / skill side effect; the regression sweep passed with zero gate
> rejections in `server.log`. The **`Attack` weapon_path trust gate** (finding 5) is **DONE +
> playtested 2026-07-23** (server `9089b4b`, `attack_weapon_path_checklist.md`): the resolver derives
> the swung weapon from the server's equipment map (`PerConnection::equipped_weapon_path`, slot 0
> main / 1 off) instead of the client's claim, so a modified client can't swing a weapon it hasn't
> equipped; regression sweep (melee / unarmed / dual-wield / ranged / range) all passed. The
> **melee swing-rate limit** (High) is **DONE + playtested 2026-07-29** (server `335b5b1`,
> `swing_rate_limit_checklist.md`): a per-connection, per-hand minimum swing interval derived from
> the equipped weapon's `weapon_delay` (assumes max haste so hasted players never trip; drops "too
> fast" same-hand swings silently, advancing the timer only on accepts). Adversarially reviewed (3
> lenses); folded in a HIGH bypass fix — an off-hand Attack with an empty slot 1 (a forged free
> fist-damage stream) is now rejected. Regression sweep passed with zero base-swing false positives;
> the only `server.log` rejections were Flamebrand's proc (a known client-driven second Attack, see
> the server-procs To-Do). The **login rate-limit + auth-timing gate** is **DONE + playtested
> 2026-07-31** (server `a75d9d0`, then `6cddff2` / `fcfdf9a` / `339ea97`,
> `login_rate_limit_checklist.md`): a per-IP attempt cap on Login **and** Register
> (`LoginRateLimiter`, 5 per 60 s, atomic check-and-reserve, a login success clears only the Login
> budget) plus a dummy Argon2 verify on the no-user path so response timing can't leak account
> existence. Two playtest-found bugs were fixed during the run: the original loopback exemption made
> it untestable *and* unprotected on localhost (dropped), and the launcher's auto-login after a
> Register cleared the shared counter so Register never throttled (Login/Register now hold separate
> per-IP budgets). Throttle rejections log at INFO with the client IP for operator visibility.
> **This was the last Phase 1 exploit gate — the phase is complete.** Framing from the audit: the
> server validates *magnitudes* well (damage, XP, heal amounts) but under-validates
> *eligibility/timing* (which weapon, which spell/class, is it time to swing, are you dead, did you
> finish the quest).

- [x] **Assorted trust gaps** (Medium/Low) — *(`Attack` weapon_path and login rate-limiting +
  auth-timing are both DONE + playtested — moved to the blockquote above.)* The last gap —
  `BuyItem` ignoring `vendor_id` — **closed 2026-08-26 by the NPC proximity gate** (vendor_id is
  now honoured and range-checked; evidence in `proximity_gate_checklist.md`).
  **Cross-store transfer atomicity (finding 8) is DONE + playtested 2026-08-21** (server
  `393cc64`, `atomic_transfers_checklist.md`: bank, vendor and death paths all clean). An item never simply changes, it *moves*, and every move spans
  two tables: a bank deposit touches `character_items` + `bank_items`, a vendor sale touches
  `character_items` + the wallet, and death touches both plus `corpses`. Each store had its own
  write function opening its own transaction with an `.await` between, so a crash in that gap either
  **lost** the item or **duplicated** it — and the dupe is the worse half, because losses get
  reported and dupes get exploited quietly. New `db::save_stores_atomic()` writes every store for a
  connection in one transaction, used by **both** the periodic checkpoint and the disconnect flush
  (both had the window). Death was the sharpest case: it wrote the corpse, then stripped the player
  in two further separate writes whose errors were discarded with `let _ =`, so a crash mid-strip
  duplicated the player's coin outright. `save_corpse` now takes `strip_owner` and clears the
  owner's inventory and wallet **inside the corpse transaction**. Regression test:
  `save_corpse_strips_the_owner_in_the_same_transaction`. Suites: 181 unit green, 41/42 integration
  (the one failure is the known-flaky `pet_pulls_aggro_via_threat_reaggro`, which passes alone).
- [x] **Login rate limit is too tight for real humans** — **CLOSED 2026-09-17 by user
  decision: "We don't need the login rate-limit."** The `PD_NO_RATE_LIMIT=1` kill-switch stays
  active on the R720 indefinitely; no threshold retune happens. Nothing is deleted — the
  limiter, the dummy-Argon2 timing defence, and the kill-switch all remain in the code, so
  re-enabling is removing one env var. **Standing security caveat (the reason this is safe):**
  the server is reachable only over the private tailnet, so brute-force exposure is near zero.
  **If the server is ever exposed beyond Tailscale, re-enabling the limiter is mandatory
  before the port opens** — that caveat is the surviving obligation of this item. (History:
  found 2026-08-11 when the 5-per-60s gate pushed the first tester into creating a duplicate
  account; the 2026-09-17 fresh-world wipe retired those duplicates.)
- [x] **No way to reset an account password** — **BUILT 2026-09-30** (server `1c1f523`;
  `cargo run -p projectdawn-server --bin reset_password -- <username>` generates and prints a
  password once, or `-- <username> --stdin` reads one; the password is never an argv word,
  since argv lands in shell history and other users' `ps`). `db::reset_password` writes the
  Argon2 hash AND purges every session row for the account in ONE transaction, so a live
  session cannot outlive the reset; the bin is a thin front end so there is one
  implementation. Unit-tested: new password works, old one stops, a pre-reset session token
  stops being redeemable, a short password is refused leaving the old intact, unknown account
  errors. Exercised against a COPY of the dev `world.db`. **This is a tool, not a feature —
  ticked on the tests plus the dry run, since there is no in-game surface to playtest.** The
  self-serve change-password flow stays open below. *(Original entry, for the record:)*
  A tester who forgets their
  password is locked out permanently, and their only recovery is registering *another* account —
  which is exactly how the duplicate accounts in the item above happened. Nothing in the server can
  change a password today: `db/mod.rs` hashes on `create_account` (`:76`) and verifies on login
  (`:162`), and there is no `ChangePassword` wire message, no `set_password` DB call, and no ops
  bin for it (the crate's only ops bins are `admin_report` and `grant_gm`).
  **Scope it as an operator tool first, not a self-serve flow.** `accounts.email` exists
  (`migrations/0001_init.sql:12`) but is nullable, nothing collects or verifies it, and there is no
  mail path; the server is also reachable only from inside the tailnet. So an emailed reset link is
  both unbuildable and unnecessary right now. The friends-build answer is a `reset_password` bin
  next to `grant_gm`: `cargo run -p projectdawn-server --bin reset_password -- <username>`, argon2
  the new password, write it, **and delete that account's rows from `sessions`** so a live session
  can't outlive the reset.
  **Exploit note:** a later in-game or launcher-facing "change my password" needs three things an
  operator bin doesn't: the *old* password re-verified, its own rate-limit budget (`LoginRateLimiter`
  is keyed to Login and Register only, so a change-password endpoint would be an unmetered Argon2
  oracle), and the same session invalidation. That's the argument for doing the bin first.
- [ ] **Self-serve change-password flow** *(the surviving half of the item above, 2026-09-30)*. The
  operator bin covers the lockout case; a player changing their own password needs the three
  things named directly above (old password re-verified, its own rate-limit budget, session
  invalidation), plus a launcher or in-game surface. Not a friends-build need.
- [x] **Server move-merge ignores `stack_size`** — **DONE + playtested 2026-08-21** (server
  `393cc64`, §5 of `atomic_transfers_checklist.md`). A playtest had built a **41-stack of Bread
  Loaf** whose cap was 10, because the move paths merged with a bare `saturating_add`. The helper
  `items::max_stack()` already existed with **zero callers** outside the deposit path. New
  `merge_capped()` backs all five move-merge sites, filling the destination and leaving the
  remainder in the source; the split path rejects instead, since it names an explicit count.
  Log proof: three consecutive `DestroyItem ... bread_loaf count=20` rather than one 60-stack.
- [ ] **Silent refusals: the server refuses without telling the client** *(found 2026-08-21 as
  the vendor bug; **audited and BATCH 1 BUILT 2026-08-23**, server-only; playtest
  `silent_refusals_checklist.md`)*. The server validates well but **reports** poorly: it logs a
  refusal and moves on, sending nothing. The client then keeps a stale view (the 08-18 inventory
  desync, which lasted until relog) or announces a success that never happened ("Ordered X" while
  the server refused for full bags). An audit counted **62 silent rejection arms against 40 that
  answer**.
  **The fix costs nothing to ship.** `ChatMessage` on the System channel is already encoded,
  decoded by gdext, re-emitted by `Net`, and rendered unattributed by `CombatLog` — so
  `handlers::send_refusal()` needs **no protocol bump, no gdext rebuild and no client re-export**.
  Do **not** build on `ServerWorldMsg::Error` or `BroadcastMessage`: both have zero senders and are
  absent from gdext's `Incoming` enum, so they would be silently discarded — the very failure being
  fixed. Prefer private `send_refusal` over `fan_out_cast_fail`, which broadcasts and would leak a
  caster's failures to bystanders.
  **Batch 1 done (16 sites):** all 6 `BuyItem` arms, all 7 `SellItem` arms, and the three worst
  spell arms. The spell ones matter most because **the client spends mana, starts the cooldown and
  applies local buffs BEFORE it sends the cast**, so a refusal drained the bar for nothing. The
  unknown-spell arm (the ~32 client-only spell backlog, so it fires in ordinary play) now **also
  refunds the mana** with `fan_out_mana_update` — the server never deducted it, so sending its own
  true value corrects the client's optimistic spend, the same principle as `correct_client_slots`.
  **Batch 2 SHIPPED 2026-08-23 — this entry sat stale for 17 days** *(caught by the 09-09
  audit)*: `f1aaf79` ("Report refusals, batch 2: inventory, group, and bind") covered the
  inventory family, the group arms, and `BindAtCurrentLocation`, and the 08-24
  `silent_refusals_checklist.md` playtest exercised the surface; later handler reads confirm
  EquipItem / UnequipItem / SplitStack / DropItem / DestroyItem / UseConsumable all answer
  today. **RECOUNTED + CLOSED OUT 2026-09-30** (server `2e59690` on the deploy branch,
  cherry-picked from the trade branch; pending playtest). The recount found **11 silent arms,
  8 player-reachable**, each charging full mana for nothing; all 8 now refund and report via
  the out-of-range arm's pattern: ALLY heal on someone who just died or zoned, an ENEMY nuke
  with NO target selected (the user reported exactly this on 2026-05-05 and the server half
  was that it ate the mana), an ENEMY spell on yourself, a PvP target dead or gone (liveness
  hoisted above the mutable borrow so the refusal can refund), AOE with no radius, PET_SUMMON
  with an empty or unknown pet_type (the client-only spell backlog reaches this in ordinary
  play), and all three PET_CHARM arms. Only PET_SUMMON's vanished-caster arm stays silent —
  nobody left to tell. Several arms went debug to info so player-visible failures show at the
  default log level. **Checked, no change needed:** `fan_out_cast_fail`'s broadcast is not a
  leak, because the client filters CastFail by caster id (`remote_player_manager.gd:216`) and
  bystanders only use it to cancel the caster's bar. Integration test
  `enemy_spell_without_a_target_refunds_and_reports` pins the headline case (line AND refund).
  Ticks when a playtest sees a refused cast keep its mana.
  **Superseded in shape 2026-10-02:** the cast refusals no longer refund, because they no
  longer take anything; a pre-flight refuses before the mana comes off (see "Spells had no
  reach" above), and the refusal arrives as "Cast failed: <reason>". The playtest row is the
  same: a refused cast keeps its mana.
  **Deliberately left silent** (confirmed correct): anti-cheat gates, dev/GM authorization (a reply
  is an oracle for whether `PD_DEV_CMDS` is on or an account is GM), transport/lifecycle gates, and
  rejections only a forged client can reach.
  **Also found:** 9 declared wire intents have no handler at all (`UseSkill`, `CancelCast`,
  `StackAll`, `Interact`, `DialogueResponse`, `TurnInQuest`, `StartCombine`, `StartMining`,
  `StartSkinning`) — they hit `_ => Outcome::Continue` with no log and no reply. **Audited
  2026-08-24**; the outcome is the three items directly below, plus these dispositions to save a
  re-audit: `StackAll` and `TurnInQuest` are correctly dead (superseded by `MoveItem` and
  `CompleteQuest`) and could be deleted from the protocol; `Track` needs no wire message and works;
  `Interact`/`DialogueResponse` as *conversation* are fine client-local, but the *proximity gate*
  a real `Interact` would have provided was never built — see the first item below.
- [x] **No server-side proximity gate on vendor / bank / quest turn-in** — **DONE + playtested
  2026-08-26** *(found 2026-08-24; built 2026-08-25, server `3b5359e`;
  `proximity_gate_checklist.md`: honest town play completely unaffected — zero range refusals
  during ordinary play — and the gate proven at ~190 m out: four
  `bank op rejected — no banker within range` log lines with the chat refusal shown. The only
  unexercised row is the die/corpse-run regression, whose path this change does not touch —
  corpse loot has its own pre-existing range check. What exists is in systems_overview →
  NPCs/vendors.)*. Because `Interact` was never built, the server has no NPC
  position model, so nothing checks *where the player is standing*. Confirmed against `tick.rs`:
  combat, spell targeting, resurrection (`RES_CAST_RANGE`), corpse loot and loot bags
  (`LOOT_PICKUP_RANGE`) all range-check; **vendor, bank and quest turn-in do not**. A modified client
  can therefore: (a) `BankStoreItem` its whole inventory from the bottom of a dungeon one second
  before dying, so the corpse holds nothing and the **gear-loss half of the death penalty is
  voided**; (b) buy/sell with no vendor nearby, and buy any `items.toml` entry with `vendor_price>0`
  regardless of which vendor stocks it (`BuyItem`'s `vendor_id` is explicitly informational); (c)
  turn in quests, collecting real server-granted rewards + XP, without walking to the NPC. An honest
  client cannot (a 6 m gate lives at `hud.gd`), which is exactly why the gate must move server-side.
  **Not a mint** — no items/coins/XP the server did not authorise; coins are spent at registry
  price and quest objectives are still verified. Medium because it nullifies a *designed consequence*
  (corpse-run stakes) and vendor access control is currently decorative.
  **Fix:** a small static NPC-position table (toml alongside `items.toml`), then honour `vendor_id`
  and range-check `BuyItem`/`SellItem` against that vendor, the four bank ops against the banker, and
  `CompleteQuest` against the quest's turn-in NPC — copying `RES_CAST_RANGE`/`LOOT_PICKUP_RANGE`.
  **Closes the standing "`BuyItem` ignores `vendor_id`" gap and the Banker proximity gate deferred
  from the Banker MVP, in one pass.** Server-only: push + R720 restart (the client dialogue tweak
  — dropping the optimistic bind line — is cosmetic and rides the next export).
  **Built as:** new `npcs.toml` + `world/npcs.rs` position table (mirror of `world.tscn`, same
  lockstep as items/quests), `NPC_SERVICE_RANGE = 15 m` (looser than the client's 6 m UI gate — a
  remote-abuse backstop, never refusing an honest player; a unit test enforces that the starter
  spawn reaches every town NPC). Gated: BuyItem/SellItem (vendor), all five bank loops (banker —
  the death-penalty arm), CompleteQuest (new optional `turn_in_npc` in quests.toml; dev quests
  stay ungated), BindAtCurrentLocation (soul_binder). Two integration tests prove it directly: a
  buy from 200 m out is refused with no coin change, the same char at spawn buys fine.
- [x] **Tradeskills create phantom items and can cause real item loss** — **DONE + playtested
  2026-08-24** (client `a065a19`, `tradeskill_guard_checklist.md`: every online row passes; the
  three Test Room regression rows were skipped, offline path untouched by inspection). What exists
  is in systems_overview → Items/economy. Mining, crafting and skinning now refuse honestly in
  launcher mode ("isn't available online yet") **before touching anything**, closing both the
  phantom-item ghost and the sharp edge — crafting deleting real ingredients from the client
  mirror and desyncing slot indices so a legitimate Sell/Destroy hit the wrong real item. Log
  proof: Pickaxe + ore in hand, zero tradeskill wire traffic, and a post-refusal inventory
  shuffle with zero `source slot empty` rejections. **Real server-authoritative tradeskills**
  (the CompleteQuest pattern) remain a later build — tracked under Tradeskill depth.
- [ ] **Active skills partly do not work online, and three abort with silent runtime errors** *(found
  2026-08-24; **GUARDS BUILT 2026-08-25, pending playtest** — `active_skill_guards_checklist.md`,
  rides the pending re-export; content gap, no security surface — the swing-rate limiter blocks skill-spam abuse)*.
  Three failure modes at once: (a) **damage multipliers discarded** — Backstab 3.0x, Harm Touch
  2.5x, Aimed Shot 3.0x, Flying Kick 2.2x go through `combat.gd:368` as a plain `Attack`, so the
  server rolls a *normal* swing and the multiplier is worth nothing; worse, that Attack shares the
  main-hand swing-rate limiter with auto-attack, so a skill fired mid-cycle is dropped for zero after
  the client already spent stamina + started a 6-20s cooldown. (b) **Three effects throw silent
  GDScript errors** — Shield Bash (`stun`), Feign Death (`feign_death_deaggro`) and Warder's Fury
  (`set_attack_target`) call methods that exist only on the *local* `Enemy`/`Pet`, which do not exist
  in launcher mode; the calls abort mid-function and are invisible (engine errors do not reach
  `debug.log` or the console). (c) **Evade/Hide/Holy Shield are decoration** — consumed only in
  `Combat.receive_player_damage`, which is not called for server-dealt damage.
  **Cheap correctness now:** `has_method()` guards / no-op stubs on `RemoteEnemy`/`RemotePet` for
  `stun`/`root`/`snare`/`feign_death_deaggro`/`set_attack_target` (matching the existing
  `get_spell_resist` precedent) so a missing method degrades to nothing-happens instead of aborting;
  and redirect Warder's Fury to `PetManager.command_attack`, which already has a working launcher
  branch (a one-line fix). Real server-authoritative active skills are their own build. Also correct
  the **stale comment at `tick.rs:3603`** claiming a client-side movement cast-cancel that does not
  exist, before someone trusts it as a backstop.
  **Built 2026-08-25:** STUN / FEIGN_DEATH / EVADE / ABSORB / STEALTH skills now refuse honestly
  online *before* any stamina or cooldown is paid (the tradeskill rule: refusal beats placebo);
  damage skills stay usable as normal swings. Warder's Fury routes through
  `PetManager.command_attack`, so the warder actually attacks online. CC no-op stubs added to
  `RemoteEnemy` (stun/root/snare/attack-slow/silence/feign-deaggro) and `RemotePet`
  (set_attack_target/heal) — **the audit undersold this**: the spell paths call
  root/snare/slow/silence directly on the target too, so every CC spell against a server enemy was
  aborting its own cast function mid-way. The stale `tick.rs` comment is corrected (server
  `9b320c8`): that movement gate is the ONLY cast-movement defence, not a backstop.
  **Still open in this item:** the discarded damage multipliers (needs a server skill model), and
  real server-side enemy CC (stun/root/slow as replicated state) — both server builds.
  **Guards playtested 2026-08-26** (`active_skill_guards_checklist.md` §1-3 all pass: refusals
  cost nothing, damage skills still swing, CC casts complete cleanly; the offline §4 rows are
  retired permanently — there is no offline version of this game). One new finding folded in:
  **Warder's Fury only engages when the warder is already beside the target** — the command lands
  but the pet does not path to the enemy first; server pet-AI follow-up for the server build.
  The playtest also surfaced how skills reach the player at all: the book window (B) now has a
  **Skills tab** with pickup-and-place hotbar assignment (client `274f015` + `c697cde`; the old
  "Assign Skill..." context menu is removed at user direction — it never worked from the
  tester's seat).
  **2026-08-27:** the group playtest showed a skill's stamina cost is invisible to group-mates —
  the spend is client-local (`skills.gd`), the server's stamina never moves, so nothing fans.
  Another face of the missing server skill model tracked here.
  **Seen again in the 2026-10-07 journal:** six `Attack rejected — swing-rate limit (too
  fast)` lines for char 1 in four minutes of melee, wielding Bonecrusher's War Axe
  (`weapon_delay` 3.2, no proc, so `min_interval` 1.25). With no proc on the weapon the only
  client-driven second Attack inside 1.25 s is an active damage skill fired mid-cycle: this
  gap in play, not a limiter false positive. Each one cost the stamina and the cooldown the
  client had already spent. The user can confirm which skill was on the bar.
  **SERVER-SIDE ACTIVE SKILLS BUILT 2026-10-19, pending the Oct 22 bump and the playtest**
  (client-authority audit item 6, the first of its four; user: "GO!!!"; `feat/server-speed`
  in both repos; `active_skills_checklist.md`, 23 rows). `UseSkill` carries the skill's name
  under the unshipped PD_W0028 (it was a never-sent `skill_id`), and the server owns all of
  it: `data/active_skills.toml` (every one of the client's 32 skills; `active_skills.rs`;
  `tools/check_active_skill_lockstep.gd` exits 1 on any difference either side), the class
  gate, a per-skill cooldown (`COOLDOWN_GRACE` 250 ms, the global cooldown's reasoning), the
  stamina (charged and fanned at once, so a group-mate's panel moves with it), and the swing:
  the ordinary main-hand roll times the skill's multiplier (Backstab x3 is real now), outside
  the auto-attack limiter, so a skill fired mid-cycle is no longer dropped. Effects, all
  server-side: **Shield Bash** stuns the mob for 3 s (a new `CcKind::Stun`, frozen like mez
  but damage does not wake it; "Stunned" on its frame; on a player, no move, swing, cast or
  skill); **Evade** and **Primal Instinct** deflect every melee swing for 5 s (fanned as an
  Evade); **Holy Shield** is a 60-point absorb; **Hide** keeps idle mobs from noticing the
  user (a mob already provoked still finds them; moving, the first swing, a damage skill or
  a hostile cast ends it); **Feign Death** rolls 80% on the server, a success wipes the user from every
  mob's hate and holds them unnoticed until they move (standing ends it, as in EQ; two
  minutes at most); **Warder's Fury** is the hit plus `/pet attack`; **Truesight Strike**
  never misses and ignores Evade. A refusal (unknown, not your class, stunned, on cooldown,
  too tired, no target, too far, dead) costs nothing and answers with a private `SkillFail`
  so the client drops the cooldown it drew. The client sends and shows: no stamina spent,
  no local effect, the buff bar follows the server's snapshot (Evade, Hide and the shield
  reconstructed from the skill definition, cleared when the server drops them). **Not
  built:** the four alignment variants (Paladin_Fallen, Shadow Knight_Redeemed) are refused
  for everyone until alignment is server-side; a stunned player's own bar shows nothing (the
  name reaches peers' frames); Feign Death ends the user's DoTs with their hate (an
  FD-and-DoT farm would otherwise pay from safety). Tests: unit (the table, the cooldown
  grace, the FD roll, a hidden player unseen by the idle scan yet found by threat, a stunned
  mob neither moving nor swinging) and seven integration tests (Backstab tripled, charged
  and refused on cooldown, class and stamina; the stun; feign death told and held until a
  move; hide until the first swing; evade; the shield; a guarding warder sent by the skill),
  every one failing on the previous server, which had no `UseSkill` handler at all. A
  headless probe covers the client half. **Hosting-branch note:** add `UseSkill` to the
  per-connection intent budgets when `feat/public-hosting` merges.
  **Review pass the same night, 12 findings, all fixed** (session note §9): the skill's
  target refusals were a char-id oracle (three lines told absent, unflagged and far apart;
  presence, liveness and reach share one line now, the 10-02 rule, and the plain Attack's
  "Unable to attack <name>" names only a target in reach); one `UseSkill` per user per tick
  (the CastSpell rule; every copy in a forged datagram was answered); **Hide ends on
  movement** (its 30 s on a 10 s cooldown was a free walk through every camp; classic EQ's
  Hide held only while you stood still, and a later Sneak skill is the EQ answer if walking
  hidden is wanted); a Hide while hidden and a Holy Shield while its pool holds are refused
  ("You are already hidden.", "Your shield still holds.": a re-press used to refill the pool
  for 10 stamina); a stun refuses a CastStart and ends a running cast outright (a bar begun
  under the stun and released after it went through); the stamina spend rides the regen fan
  alone (it was fanned twice); a skill-backed success line goes through `send_system_line`,
  not `send_refusal`; the helpers sit where rustdoc attaches their own comments. Tests
  strengthened: Backstab's bound skips a crit (a crit alone could reach it), Feign Death
  tries fresh monks until a success so the hold path is always exercised, Hide covers the
  step and the re-use refusal, and the harness heartbeats through long waits (a 10.3 s silent
  wait had read as a drop at the server's 10 s timeout).
  **DECIDED 2026-10-20 (user): Hide ending on movement stands ("Good choice"), and a Sneak
  skill will be built** (EQ's: the rogue moves at a walk while sneaking, unseen from behind;
  with Hide it is the classic move-while-hidden pair). Not designed yet: its own entry below.
- [ ] **Sneak skill (Rogue)** *(user 2026-10-20, with the Hide decision)*. The skill that lets
  a hidden rogue move: in classic EQ, Sneak alone makes the rogue invisible to mobs facing
  away and walks them at a reduced speed; Sneak and Hide together let them move unseen. Needs
  a design pass on the server side (a Sneak buff that `end_on_move` spares, a speed multiplier
  while it holds, and whether facing matters, which needs the facing model this project does
  not have); a new entry in both skill tables and the lockstep check. Not a friends-build
  need; sequenced after the remaining client-only systems (Bard songs, alignment).
- [x] **Right-click is the world-interact verb** — **DONE + playtested 2026-08-24** (client
  `fa2ff04`, all 13 rows of `right_click_interact_checklist.md`). One mouse grammar everywhere:
  right-click (tap) interacts — NPC talk/vendor/bank, corpse + bag loot, veins, stations,
  skinning — left-click only targets, a right-*drag* is still the camera (same 6px threshold as
  left-click targeting), and the proximity-F chain is retired for bot resistance. Corpses:
  left-click keeps targeting for res casts; right-click targets AND loots. The camera section
  playtested clean — drags starting over NPCs/corpses open nothing. Central router
  `Targeting.interact_at()`; ranges unchanged from the F values. The same session also exercised
  a full death→res cycle on the 08-23 offer-consumption rewrite (`refund=82156`), verifying the
  riskiest recent server change incidentally.
- [x] **`CancelCast` is a missing feature, not a broken one** *(found 2026-08-24; **BUILT
  2026-08-25, pending playtest** — `cancel_cast_checklist.md`, rides the pending re-export)*.
  Movement (WASD/jump/autorun) and ESC now abort a live cast — ESC cancels the cast *before*
  touching windows — with "You stop casting." and an immediate **mana refund**. The refund is the
  substance: mana is spent optimistically at cast start, but the server only deducts when the
  completed cast arrives, so on every cancel path (deliberate, and server interrupts too, which
  share `cancel_cast`) nothing was ever truly taken and the client now says so instantly. This
  also makes the corrected `tick.rs` movement-gate comment's ideal true: the client genuinely
  cancels on movement now, with the server gate as the forged-client backstop it was meant to be.
  **No wire change**: the dead `CancelCast` intent stays unsent — a dangling server-side CastStart
  cache is overwritten by the next cast's own CastStart, so client-only cancel is clean. That
  intent is now confirmed deletable alongside `StackAll`/`TurnInQuest`.
  **Deliberate call, flagged not decided:** an interrupted cast also refunds (consistency with
  server truth). Classic-EQ interrupts *eat* the mana; wanting that is a server design change —
  deduct at CastStart — not a client tweak. One cosmetic gap: peers' view of a cancelled cast bar
  runs out on its own (telling them needs the wire intent + a gdext rebuild; not worth it yet).
  **Playtested 2026-08-26** (`cancel_cast_checklist.md`): every row passes except
  hit-while-casting, which never fired (zero `interrupted (hit during cast)` lines in the log —
  unexercised, not failed; the server's Track 19A channeling roll is real). The tester's "mana
  refunded then immediately consumed again" observation was **triaged as the immediate re-cast's
  own optimistic spend, not a refund failure**: the chat log shows a *completed* Regrowth right
  after the cancel (feel-effects + "You cast" + Alteration skill-up — lines only a finished cast
  produces), and client regen is launcher-gated so no drift alternative exists. Tick waits on one
  15-second re-check: cancel and touch nothing; the bar must stay refunded. **CLOSED 2026-08-27,
  item DONE + playtested**: the deliberate cancel-and-wait ran clean (plump, Reclaim Soul on
  FIGHTME's corpse, ESC mid-bar, 20 seconds untouched, mana never re-consumed on either group
  display), and the hit-while-casting row exercised itself in the same session (`cast
  interrupted by incoming damage caster=4 spell=Reclaim Soul`, 21:37:03) with a clean re-cast
  and res offer/accept after. Every row of `cancel_cast_checklist.md` now passes.
- [x] **Bank coin deposit will not break a larger coin** *(found 2026-08-21; **BUILT 2026-08-21,
  pending playtest** — `Coins::take_breaking_higher`, applied to deposit AND withdraw)*. With
  `1p 5g 5s 75c`, depositing `6s` is refused ("You don't have that coin to deposit") rather than
  breaking a gold into silver. The four tiers are **deliberately independent stacks** with flat
  per-coin weight, so auto-breaking would cut against that design. A design call, not a bug: either
  the banker breaks coin as a service (fits the Banker's "relief valve" role), or the refusal
  message should explain the tier rule instead of sounding like a bug. **DONE + playtested
  2026-08-27** (§1 of `coin_and_stack_checklist.md`: deposit and withdraw both break a higher
  tier; asking for more value than held is still refused, with the refusal line).
- [x] **Coin normalises through a corpse, which changes its weight** *(found 2026-08-21; **BUILT
  2026-08-21, pending playtest** — corpse loot now returns coin tier by tier)*. Died
  with `1p 5g 7s 312c`, looted back `1p 5g 10s 12c`. The **value is identical** (312c = 3s 12c) so
  nothing is lost, but the game charges *flat weight per coin*, so 312 coins became 15 and the
  player returned lighter than they died. Dying compresses your coin. Minor, but exploit-shaped:
  a player carrying a large copper float could deliberately die to shed weight. The corpse stores
  a total and reconstitutes it normalised; preserving the original per-tier split would keep the
  four-independent-stacks design honest.
  **Fixed at `tick.rs`'s corpse-loot block**, which flattened the corpse to `total_copper()` and
  added it back with `add_payout` (which normalises). It now returns the corpse's coin with
  `add_each`, tier by tier: what went onto the body is what comes back off it. **DONE + playtested 2026-08-27**
  (§2: per-tier counts return exactly; encumbrance identical before the death and after the
  corpse run).
- [x] **Stack All scope** *(requested 2026-08-21; **BUILT 2026-08-21, pending playtest** — both the
  hosted and offline paths now consolidate within a container only)*. Ask for it to consolidate only within a
  container rather than across the whole inventory. The tester's note is cut off mid-sentence, so
  **the exact rule wanted needs confirming** before building anything — most likely "merge within a
  bag, and within the base slots, but never move items between the two". **DONE +
  playtested 2026-08-27** (§3: merges stay within each container; post-merge dragging produced
  zero `source slot empty` rejections — the desync canary stayed quiet).

- [x] **Audit the schedule and the To-Do for accuracy end to end** *(raised 2026-08-24 by the user:
  "the schedule seemed a bit fucked... it's just a pile of inaccurate information. Some boxes are
  checked, and others aren't even though the task is listed as Done. This needs a review or 10.")*.
  **The concern is well founded**, and there is hard evidence: on 2026-08-24 `schedule.md` and
  `schedule.html` were found drifted in **opposite** directions (named mobs done in one and open in
  the other, atomic transfers stale in both, and neither carried the `stack_size` cap or the
  silent-refusal work). Either file read alone looked plausible, which is the worst kind of wrong.
  Fixed in `433fc69`, but that was one spot check, not an audit.
  **Suspected causes, to confirm rather than assume:** (a) the tick gate says update both schedule
  copies in the same pass, and that has been missed more than once; (b) work that arrives as a
  *finding* rather than a planned bullet (the whole refusal audit) never gets added to the schedule
  at all, so the phase looks emptier than it is; (c) the To-Do and the schedule describe the same
  work in different words, so neither reads as authoritative; (d) **six of the eight closed Phase 3
  items were originally recorded under a cause that was wrong**, so even accurate checkboxes sit
  next to inaccurate descriptions.
  **Scope when picked up:** walk every schedule bullet and every To-Do entry against the session
  notes and the git history, reconcile the two schedule copies line by line, and decide whether the
  schedule should keep prose descriptions at all or just point at the To-Do. Worth doing as its own
  pass with fresh eyes, not squeezed alongside feature work.
  **Audit RUN 2026-09-09** (full read of both schedule copies + code-verified walk of the open
  To-Do entries; closes when the two decisions below land). Stale entries found and corrected in
  the same pass: silent-refusals batch 2 (shipped 08-23, listed open for 17 days), player
  inspect ("in progress" but built + command-triggered), the ring-reward hypothesis (disproven
  on BOTH data sources), the rate-limit entry (missing the active kill-switch), the group-bars
  verify step (settled: server-side fan), stale line refs on the jump entry. Schedule drift
  found and synced: the html header chip still read "Status · Aug 11", the md status row and
  html item lists had again drifted opposite ways (html carried four phase-3 entries the md
  bullet list lacks; md's row carried three sittings the html lacked), both risk tables still
  taught the retired "flaky trio" rule, and neither copy mentioned the Aug 28 to Sep 9
  cursor-slot epic at all — confirming suspected cause (b): finding-shaped work never reaches
  the schedule. **Decision 1 (structural): DECIDED 2026-09-09 — yes.** Stop carrying per-item status in the schedule —
  freeze each phase's bullets as "the plan as drafted", keep one-line status-table entries, and
  let this To-Do be the only live list. That is the html's own "one home per fact" rule, which
  both copies violate; three hand-synced tellings of phase 3 is the root cause of every
  recurrence. **Decision 2 (the date): DECIDED 2026-09-09 — slipped.** New
  target **2026-10-05**, the mechanical re-base (phase 4's full three weeks now Sep 10 to
  Oct 1, plus the original slack); the three-hour content bar stands. Applied to both schedule
  copies same pass. Decision 1 landed the same day: both copies' item lists frozen as dated snapshots, the
  one-line §7 status table is the schedule's only live part, and Session workflow step 6 now
  reflects it. **Item CLOSED 2026-09-09** — both decisions applied.

- [ ] **Gate and the Soul Binder use two different bind points** *(found 2026-08-24 while
  playtesting the refusals)*. Binding at Sister Maelis then casting Gate says *"You have no bind
  point. Cast Bind Affinity first."* **There are two unconnected bind concepts:**
  | | Set by | Read by |
  |---|---|---|
  | **Server bind** (`bind_x/y/z`) | the Soul Binder, via `broadcast_bind_at_current_location()` | **Respawn** |
  | **Client bind** (`PlayerStats.bind_zone_path`) | casting Bind Affinity, `spells.gd:446` | **Gate** (`spells.gd:136`) |
  The NPC sets the one Gate does not read. Casting Bind Affinity then sets the *client* field
  locally — while the server refuses the BIND target type, which is now the "That magic has no
  effect here yet." line — after which Gate starts working. That is the exact sequence the tester
  hit.
  **And Gate returns you to where you cast it**, because `set_bind_point(zone_path, "default", ...)`
  stores a **zone and entry id, not a position**, so Gate resolves to the zone's default entry. In a
  one-zone game that is roughly where you stand. Succor behaves the same way.
  **Fix direction:** one bind, server-owned, **as its own sprint** (agreed 2026-08-24). The server
  already persists a real position; the client should learn it (there is no message carrying it —
  the 2026-08-23 bind confirmation is chat text, not data) and Gate should read that rather than its
  own legacy field, which is vestigial from the offline era. Deliberately not patched quickly,
  because this is the bind system that produced the first tester's unwinnable death loop.
  **Sprint scope, and it is smaller than the To-Do implies.** The "9 PORT spells" line
  miscategorises the work:
  | Spell | Actually blocked on |
  |---|---|
  | Gate, Succor, Evacuate | **server handling** — implementable now, no new content |
  | 4x `Teleport:`, 3x `Circle of` | **seven zone scenes that do not exist** (`scenes/zones/` has never existed) — content, not engineering |
  So the sprint is: server-side `PORT` for the bind-return / same-zone cases (3 spells), server-side
  `BIND` for Bind Affinity, a wire addition so the client learns its bind position (protocol bump,
  gdext rebuild, re-export), Gate reading it, and retiring `PlayerStats.bind_zone_path`. Server
  support for the other seven would be moot — there is nowhere to send anyone.
  **DESIGNED 2026-10-04: `docs/design/bind_and_gate.md`** (EQ and SWG reference, what exists,
  a twelve-point exploit ledger, three slices). **Six decisions wait on the user (§7)**, each
  with a recommendation: where Bind Affinity may bind (recommended: not within 60 m of a
  hostile spawn point, which keeps the caster perk and removes the self-built death loop),
  binding others (self only for now), an unbound Gate (goes to the starter spawn like
  Respawn), the pet on Gate (comes along unless parked), Succor and Evacuate (wait for the
  content pass: their numbers are offline-era leftovers and the only safe point is the town),
  and who gets Gate (content call). **The scope shrank again:** the wire addition this entry
  expected is NOT needed. The client never has to know where the bind is; the server moves
  the player with the existing `Teleport` message and confirms a bind with a chat line. So
  slice 1 (Bind Affinity + Gate) needs no protocol bump and no DLL rebuild, and does not have
  to wait for the trade window's deploy day. Also verified while writing it: online today the
  client runs its own Gate and bind in the same function that sends the cast, so Gate
  reloads the whole world scene and Bind Affinity prints "You are now bound" next to the
  server's "That magic has no effect here yet."
  **ALL SIX DECIDED 2026-10-05 (user), recorded in the design doc's §7:** self-bind anywhere;
  a GROUP MEMBER can be bound only inside a safe area (town); every character is bound at the
  starter spawn from birth; the pet always comes on Gate; Succor and Evacuate get built now;
  Gate goes to the nine pure casters plus Bard. Build-ready as step 2 of
  `docs/design/spell_batch_plan_2026_10_05.md` (approved 10-07).
  **BUILT 2026-10-08, pending playtest** (server `75ab979`; client `spells.gd` + the Gate class
  list in the same-day commit; `bind_and_gate_checklist.md`, 23 rows; needs the redeploy AND
  the next export, since the old client still reloads the world scene on Gate). One bind, the
  server's: a `BIND` arm (self anywhere; a group member only inside a safe area; a non-member
  gets one line whether absent or present, so no is-online oracle) and a `PORT` arm
  (`Spell.port` "bind" for Gate, "safe" for Succor and Evacuate: the nearest safe area's
  arrival point; the destination never comes from the client; the move is the existing
  `Teleport`, no wire change). `data/safe_areas.toml` holds the town square, with a unit test
  that no camp's aggro plus jitter reaches into a safe area. Every mover is wiped from every
  mob's hate and the cleared mobs are fanned as `EntityTarget None` (`wipe_hate` is shared
  with the death sweep, which had never fanned the change either); pets come along in Follow
  with their AOI cell updated; Evacuate takes the alive, present, non-linkdead members within
  30 m and nobody else. Gate: ten classes at 8, 50 mana, 5 s, 300 s cooldown; Succor:
  Druid/Wizard 12; Evacuate: Druid 16. `PlayerStats.bind_zone_path` is offline-only now.
  Tests, all failing on the previous code: Gate lands at the bind and the aggroed mob drops
  the caster; a second Gate inside the cooldown is refused; a Warrior cannot Gate; a group
  member is bound only in the square; Evacuate moves the member in reach and not the stranger
  beside them; binding a stranger is refused before the mana comes off. What exists is in
  systems_overview → "Respawn, bind points, and the death lock". The seven zone ports stay
  client-only and refuse online (no zones to send anyone to).
  **Review pass, two HIGH finds fixed same day** (server `7e07351`, both test-pinned, failing
  on `75ab979`): a CHARMED mob is a pet with the charmer as owner, so it rode every port into
  the town square and stood there hostile when the charm ended (a named mob, even); it is now
  released where it stands and walks home, as when its charmer logs out, and only summoned
  pets are carried. And the arm cleared the pet's target but not the owner's
  `last_attacked_enemy`, so the pet pre-pass handed the pet its old target back within 10 s
  and it walked out of town to fight unsupervised (a pet kill credits the owner); the mover's
  last-attacked fields are cleared with the port. Smaller: bind-other reaches 30 m like any
  friendly cast; the pet's move fans next tick, not at the keepalive; the group-bind test reads
  both binds back from the DB and Evacuate's test has a grouped member out of reach.
  **Flagged, not changed (content):** the square is 10 m round the spawn and cannot grow much
  (the Bonepile's nearest spawn leaves 10.3 m of aggro clearance), so a group member standing
  at the far NPCs on the z = 5 row (x out to 14) cannot be bound; the user may want a second
  safe area there or the NPCs closer in.
- [x] **The vendor window claims a quantity and price the server never agreed to** *(found
  2026-08-24; **BUILT 2026-08-24, pending playtest** — client `vendor_window.gd`, needs a
  re-export)*. Chat correctly said "Only 7 fit in your bags." while the vendor dialog said
  "Ordered Honey x20 for 1s." `vendor_window.gd:366-370` prints its success line the instant it
  sends, using a quantity and a price it computed **itself**, before the server has answered. The
  server half is fixed (it now reports every refusal); this is the remaining client half.
  **Fixed by describing the REQUEST, never the outcome:** "Asked the merchant for Honey x20." and
  "Offered Iron Short Sword to the merchant.", with no price asserted. The outcome is the server's
  to report — a refusal arrives as a chat line, a success shows up as the items and coin actually
  changing. The sell path had it worse and got the same treatment: its price was computed locally as
  `vendor_price / 2` for an intent with **seven** silent refusal paths, so a player could be shown a
  coin total for a sale that never happened.
  **Note this is not a shift of authority.** The vendor transaction has been server-authoritative
  since Track 14 — the server looks up the item, computes the price from `vendor_price`, validates
  coin and bag space, charges, and fans `CoinsUpdate` + `InventoryDelta`. The client was only
  narrating an outcome it could not know. The offline paths still transact locally and keep their
  "Purchased" / "Sold" wording, which is accurate there. **DONE + playtested 2026-08-27** (§4:
  request wording shown, server refusal arrives in chat, no coin charged on refusal, sell price
  is the server's number). The full-bags row surfaced the separate bag-space finding directly
  below.
- [ ] **Buying and granting ignore bag space** *(found 2026-08-27 during the vendor-narration
  playtest: "Your bags are full" with empty slots in two carried pouches)*. Server-side:
  `inventory.rs::add_item_locating` places into the `BASE_SLOT_COUNT` base slots only — the
  `bags` map is never considered — so `BuyItem` and `GmGive` (they share the refusal string)
  refuse a purchase the player has room for. Log: three consecutive
  `BuyItem rejected — inventory full, no stack placed` with both pouches empty. Scope when
  fixing: every `add_item`/`add_item_locating` caller (loot and quest rewards likely share the
  placer — confirm), a pass-3 bag scan, and nothing new on the wire (`InventoryDelta` already
  speaks `bag_<i>`). Decide deliberately whether any path should stay base-only by design; the
  tester's expectation is that bags fill.
  **BUILT 2026-09-09, pending playtest** (server `393e0eb`; `bagspace_groupbars_checklist.md`;
  no client change, no protocol bump). The placer runs its two passes over bag inners too —
  base top-ups, bag top-ups, base empties, bag empties, deterministic bag order — with the
  bag-in-bag ban intact, and all six call-site delta fans (BuyItem, GmGive, bank withdraw,
  quest rewards, corpse loot, loot bags) went location-aware through `peek_at`. Per the user's
  call ("have them both use the same system"), `can_accept` — the quest turn-in pre-flight —
  now clones the inventory and probes the REAL placer instead of hand-simulating base-only
  placement, so capacity answers and actual placement can never disagree. 217/217 tests, four
  new. **Field evidence so far (09-25 to 09-27):** the loot refund path ("partially placed;
  remainder refunded", seven-plus firings), the GmGive full-bags refusal, and the can_accept
  turn-in pre-flight all behaved correctly in real play — but the pouch-interior placement
  rows (`bagspace_groupbars_checklist.md` §1) remain unexercised because no tester has
  carried a pouch on the fresh world yet. Ticks when §1 runs.
- [x] **Group panel bars are blank until the first resource update** — **DONE + playtested
  2026-09-27** (server `01dd8fa`; `bagspace_groupbars_checklist.md` §2 +
  `phase4_content_checklist.md` §6: the first two-seat session on the build, and both
  members' panels showed full HP/MP/stamina the moment the group formed). What exists is in
  systems_overview → Networking ("Group panel seeding"). One row rides the next two-seat
  session: a member leaving while the survivor watches their panel (unobserved — both seats
  disconnected 2 s apart).

- [x] **NaN Move direction poisons position and bypasses range gates** — **DONE + playtested
  2026-10-07 (ticked 2026-11-03; user: "movement has felt normal on the guarded build")**
  (`xp_eligibility_and_pet_levels_checklist.md` §4, the ordinary-movement regression row across
  three sittings on builds carrying the guard; the exploit half is pinned by the integration
  test `nan_move_direction_is_dropped`, since only a forged client can send one. What exists
  is in systems_overview, "Movement speed and encumbrance", and rule A3 in
  `docs/reference/invariants.md`.) *(Original entry:)* *(found 2026-09-25
  during the zone-size research; verified in source, not yet exploited in play)*. A forged
  Move whose `direction` carries NaN/Infinity slips through `clamp_length`
  (`connection.rs:43` tests `len > max`, false for NaN) and the tick makes `conn.pos`
  permanently NaN. Every rejection gate shaped `if dist > RANGE { refuse }` then passes
  (comparisons with NaN are false): corpse loot `tick.rs:7898`, loot bags `:8123`/`:8406`,
  res `:3817`, attack and spell range. A modified client could loot any corpse/bag and act
  from anywhere; NaN also spreads into mob positions via chase AI, and SQLite persists NaN
  as NULL (reloads 0.0). An honest client can never send one. **Fix is a few lines:**
  reject non-finite direction components in the Move handler, mirroring the `is_finite`
  guard `DevSpawnMob` already has (`handlers.rs:793`). Server-only. Fits the audit frame:
  magnitudes validated, eligibility inputs less so. Details in
  `docs/design/zone_size_limits.md` §5.
  **BUILT 2026-09-27** (server `4a55be7`): the guard drops the packet before any state
  including sequence bookkeeping; integration test `nan_move_direction_is_dropped` pins the
  exploit end to end (only a forged client can send one, so the test is the exploit-side
  evidence, the respawn-dead-check precedent). Ticks after the redeploy's ordinary-movement
  regression row (`xp_eligibility_and_pet_levels_checklist.md` §3).
- [ ] **Public-host hardening checklist (mandatory before any exposure beyond Tailscale)**
  *(the residuals from the 2026-07-29 rate-limit build and systems_overview's "known
  residuals", plus server_design.md's "add later" list; gathered by the 2026-09-29 audit so
  they stop living in three places)*. The friends build deliberately accepts all of these on a
  private tailnet. (1) Re-enable `LoginRateLimiter` (remove `PD_NO_RATE_LIMIT`; the standing
  caveat on the closed rate-limit item). (2) A banned account is distinguishable by error code
  and a faster no-Argon2 path (needs a ban-UX decision). (3) The fixed window allows a ~2x
  burst across its boundary; an attacker rotating IPs (an IPv6 /64) gets a fresh budget per
  address; NAT/CGNAT co-tenants share one budget (no global cap). (4) From server_design: a
  per-account login budget, action rate limits (e.g. 30 inventory ops/s), position-anomaly
  logging, a nightly dupe-detection query, an optional client integrity hash, input replays.
  (5) TLS for the auth WebSocket. None of it is a friends-build blocker; all of it gates a
  public port.
  **Plan 2026-10-08, BUILT 2026-10-12 (slices 1 to 3), pending the host sitting and the
  cutover playtest** (`docs/design/public_hosting_plan.md`; `feat/public-hosting` in both
  repos, server `e977cf4` + `eb7d96f` + `fe004db`, client `198c333`;
  `public_hosting_checklist.md`). The user is leaving Tailscale for good (a tester runs Nord
  Meshnet, which will not run beside it): a port forward, DuckDNS, Caddy for TLS, invite
  codes, one cutover day. Server: socket limits (64 KB cap, 10 s handshake, 10 min idle, 8
  connections per address), `X-Forwarded-For` trusted from loopback only, the limiter keyed
  by IPv6 /64 with a global ceiling and a per-account budget (items 1, 3 and 4), a ban that
  answers like a wrong password until the password is right (item 2), an `invites` table
  (migration 0012, forward-only) with `Register.invite` burned in the account's own
  transaction and the `invite` bin, `PROJECTDAWN_WORLD_ENDPOINT` as a name with an address
  watch that checkpoints everyone and exits for systemd when it moves, and two
  per-connection intent budgets (inventory 64/16 s, cosmetic broadcasts 40/20 s; finding
  10c's rate cap). Client: `wss://` for any non-local server (item 5), an invite field,
  `tools/check_login_url.gd`. Kept off the deploy branches until cutover: exported early,
  the wss rule would stop the tailnet testers connecting, and the migration means an older
  binary cannot boot on the migrated `world.db`. Still later, by the plan: a per-account
  login budget is in; position-anomaly logging, the nightly dupe query, the client
  integrity hash and input replays are not. **Reviewed 2026-10-12** (server `72fa214`,
  client `9a43c33`; session note §6): the account and global caps were lockout levers
  (one address could keep an owner out indefinitely, two dozen could refuse every login),
  closed by exempting the source an account last logged in from and refunding a success;
  every auth send under the idle timeout; canonical addresses; wider intent budgets; the
  launcher keeps its session across the idle close. The review also found two bugs older
  than the branch, fixed on the deploy branch as their own entry (Death / corpses).
  **Latency readout BUILT 2026-10-13, pending the export** (on the DEPLOY branches, server
  `a18e355`, client `f6aa0ff`; `public_hosting_checklist.md` §1 has its row; session note §5).
  Asked for after the user's "keeping latency in mind?" question: `/ping` prints renet's
  smoothed round trip and packet-loss estimate for the world connection (the DLL's new
  `rtt_ms` / `packet_loss`, called by name so a stale DLL costs the command, not `Net`), the
  server logs a `player link` line per player once a minute, and `tools/check_wire_layer.gd`
  says whether a checkout's DLL carries what `Net` calls by name. Needs the DLL rebuild the
  Oct 22 export already carries; the server half rides the next redeploy.
  **Found 2026-10-29: that `player link` line reads `rtt_ms=0.0` for every player on every
  send** (the 10-27 and 10-29 journals, two seats). Cause, read in `tick.rs` and renet 2.0's
  `remote_connection.rs`: the world loop calls `transport.update` (which hands the clients'
  acks to renet, each timed against the connection's clock) BEFORE `server.update` (the only
  call that advances that clock), so an ack that arrives within a tick of its packet measures
  zero and any RTT is under-read by one tick; renet's documented order is the reverse. Two
  call swaps (the live loop and the shutdown drain), server only, waiting on the go. `/ping`'s
  number is the DLL's own renet client, whose loop order is unchecked.
  **BUILT 2026-10-30 (user: "yes"), PLAYTESTED the same evening** (server `088d8f5`,
  with the item ledger; `item_ledger_and_rtt_checklist.md` §4): the two calls swapped in the
  live loop and the shutdown drain, renet's README order; an RTT now reads in whole ticks,
  rounded up (50 ms is the floor). The DLL's own client loop was checked the same day and
  already has the documented order, so `/ping` was right all along. No test pins the loop
  order; the journal's `player link` line after the redeploy is the evidence. **DEPLOYED
  2026-10-30 14:38 UTC** (R720 boot line `build="088d8f5" dev_cmds=false`, nobody online at
  the stop, `saved=0 unsaved=0`). **§4 PASSED 2026-10-30 evening** (`item_ledger_and_rtt_checklist.md`
  §4, two seats over the tailnet: every `player link` line across thirty minutes read
  `rtt_ms=50.0` for both players, never 0.0, where the 10-29 lines on the old build in the
  same journal read 0.0; `/ping` still a real number). The zero readout is closed; the entry
  stays open on its public-host items.
  **The branch MERGED ACROSS THE NOVEMBER BUMP 2026-11-06 (overnight)**: `feat/public-hosting`
  in both repos now carries the deploy branches (server `df46291`, client `daac86c`; the
  pre-merge tips kept as `feat/public-hosting-pre-nov`), the Phase 2 branch note's "rebase
  across the split" done as the branch's own merge-tracking convention. What changed in the
  port, each re-read against the new code: the restart for a moved world address rides Phase
  1's stop channel instead of its own signal (the channel carries `Stop`: `Run`, `Signal`,
  `AddressChanged`; `main` spawns the address watch; `shut_down_world` saves everyone and
  tells them with the address line; the loop then ends with an error so systemd restarts the
  process on the new address: one stop path, one save path); `intent_class` is an exhaustive
  match, so every intent added since the branch was written is placed (the trade window, the
  spell bar, `UseSkill`, `Consider`, `StopSong` in the budgets; the dev commands stay on the GM
  command bucket, which refuses a plain account before anything runs) and a new intent does not
  compile until it is placed; the auth service's three entry points share one accept loop (F6);
  the lints met (poisoned-lock recovery for `expect`, no string indexing, tungstenite's forced
  large error type marked with its reason); the invites migration is `0018` (was 0012) so it
  applies after everything the host has already run; the branch's two world tests live in
  `tests/world/hosting.rs` on the new harness (the flood test floods says, since Hit/Miss/Evade
  are dev commands now). fmt, clippy and the whole suite green (420 unit, 183 world, 10 auth, 5
  persistence, 3 ledger); all 16 client checks green against the merged pair (the hosting
  worktree's Godot class cache was from 10-12 and had to be rebuilt first). Still off the deploy
  branches until cutover, as planned; L2 (hashed session tokens, a purge of expired sessions)
  and L8 (a characters-per-account cap) are not on the branch yet.
  **L2 and L8 BUILT 2026-11-10 (night, unattended) on `feat/public-hosting`, server `f12052c`**,
  after the deploy branch (`e358270`) was merged in (`f0178bf`, the branch's convention).
  A session row is keyed by the SHA-256 of the token the launcher holds (`db::session_key`),
  so a copy of `world.db` (a backup, the off-host copy) carries no redeemable session, and
  migration `0019_hashed_sessions.sql` clears the rows stored raw (one fresh login per
  launcher at the cutover, which the day asks for anyway); the auth service purges expired
  rows at boot and hourly (`SESSION_PURGE_INTERVAL`; `expired sessions purged` in the journal
  when any went); the ban-before-password half of L2 was already on the branch (10-12). An
  account holds at most `MAX_CHARACTERS_PER_ACCOUNT` (8, EQ's count, a knob) live characters,
  counted inside the create transaction AFTER the insert (the write lock is held, so two
  creates in flight cannot both pass a count of seven), the next refused with "This account
  already has 8 characters. Delete one to make another." on the `InvalidInput` wire code, so
  the launcher shows it unchanged; a refused create writes no row and no kit. Tests: three db
  unit tests (the stored bytes are the hash and redeem nothing; the purge takes the expired
  row and keeps the live one; the cap, the refusal writing nothing, a delete making room) and
  an auth smoke test over the wire; fmt and clippy clean; the suite green on the branch at `f12052c` (423 unit, 185 world, 11 auth, 5 persistence, 3 ledger); its first run failed one world test, the bank ledger test, on a fixed 300 ms sleep before reading the table under the whole suite's load (it passes alone), so the deploy branch's `cef31f0` (test code only, merged forward) has the eight ledger reads poll for their rows (`ledger_rows_at_least`, 50 ms steps, five seconds at most) instead. Two rows in
  `public_hosting_checklist.md` §4. Still off the deploy branches until cutover; the audit's
  hosting-branch list is closed with this.
  **MERGED ACROSS THE DECEMBER BUMP 2026-11-30** (both repos 0 behind the deploy branches,
  pushed: server `6081df4`, client `142d849`). `BankMoveItem` draws on the inventory budget in
  `intent_class` and the three removed messages' arms are out of it; one conflict, in the auth
  smoke tests' server starter; fmt and clippy clean, the suite green (778 tests: 516 unit, 12
  auth, 210 world), all 22 client checks green on the pair. **Found by rehearsing the cutover:
  this branch's build refused to boot on the host's database.** The 11-06 merge had reworded a
  comment in `0013_hunger.sql`, and sqlx checksums a migration by its bytes ("migration 13 was
  previously applied but has been modified"); every hosting test runs on a fresh database, so
  nothing had caught it. Restored to the deploy branch's bytes (`6081df4`); the fixed build
  boots on a copy of a database at `0020` and applies `0018` and `0019` after it, vault rows
  kept. It failed closed (no data at risk), but cutover day would have met it. **The guard
  BUILT the same day (user: "yes to the test")**: server `df9a343` on the deploy branch,
  pushed, test code only, no redeploy. `every_shipped_migration_keeps_its_bytes`
  (`tests/migrations.rs`) holds the files on disk and the copy embedded in the build to a
  table of SHA-384 hashes, the values sqlx stores, and fails on an edited migration, a deleted
  one, or a new one with no line; three planted faults caught, the 17 hashes equal the
  checksums a migrated database stores, 755 tests green. **A new migration adds its line to
  that table in the same commit.** Merged forward here (`cb01f30`) with the lines for `0018`
  and `0019`. Rule S5 in `docs/reference/invariants.md`.
  **Seen 2026-11-30 in a listing of the host's backups, for the cutover list:** the files in
  `/data/projectdawn-backups` are mode 644 and the directory is listable by the operator's own
  account, while the live database is behind `/opt/projectdawn` (750, the service account's).
  A backup holds what the live database does (password hashes, and session tokens until the
  hashed sessions of `0019`), so before any public exposure: the directory to 750 and a
  `umask 077` in `scripts/backup.sh`, and the runbook's `ls` check gains a `sudo`. Not built.
  **IPv4 ONLY, DECIDED 2026-12-28 (user: "yes, it should be IPv4").** The name publishes no IPv6
  address and the game ports open for IPv4 alone. Found while writing it into
  `docs/deployment/public_hosting_sitting.md` step 4: the host was set up with `ufw allow OpenSSH`,
  which opens SSH over IPv6 too, on a machine with a global IPv6 address; the step now closes it.
  Not checked on the host yet.
  **MERGED FORWARD 2026-12-28 across Coldrun, the new UI, the valley, the doors and the vehicles**
  (user: "push it and start on the public hosting branch"; server `7e20695`, client `4cc95b7`, local
  until the user says push; nothing live). The minimum client is **0.13.0** (0.12.0, the vehicles'
  zip, has no TLS and no invite field); `UseDoor`, `Board` and `Disembark` draw on the cosmetic
  intent budget. The login screen had been rebuilt under the branch, so its half was ported by
  hand: the invite field, `wss://`, and one thing that would have failed on the public host only:
  the rebuilt Play, Create and Delete sent straight to the socket, and the hosted server closes an
  idle one after ten minutes, so each would have done nothing. They reconnect now, and an expired
  session goes back to the password. `probe_launcher.gd` runs a small server of its own for it (109
  checks). Green on the pair: fmt, clippy, 819 unit tests with the soaks, 259 with real clients, the small
  suites, all 36 client checks, all 65 probes. Rehearsed on a copy of the dev database, the live
  build first and this one on it: `0018` and `0019` applied, every character, item and vault row
  kept, sessions cleared; `min_client=0.13.0 rate_limit=true require_invite=true dev_cmds=false`,
  `ledger check mismatches=0`; 0.12.0 refused as out of date, no code refused, one code one
  account. `check_held_up.gd` failed once in a parallel run ("cannot be read") and passed four times
  after; not explained.
  **MERGED FORWARD 2026-12-12** across the December ships (the water build and every object
  stood on): server `45fe431`, client `d80ceec`, both pushed; clean merges, fmt and clippy
  clean, the suite green (585 unit, 12 auth, 222 world), the DLL rebuilt from the hosting
  server (`b5c838c0`), all 26 client checks green on the pair.
  **MERGED FORWARD 2026-12-16 across the coast, the minimum client raised to 0.8.0** (user:
  "fix the hosting branch"; server `e6cec2d`, client `56eb1e6`, both pushed). The coast took
  0.7.0 on the deploy branch, the number this branch had taken for TLS and invites, so the
  coast's zip would have logged in to the public host over plain `ws://` with no invite field;
  `MIN_CLIENT_VERSION` and `CLIENT_VERSION` are 0.8.0 here, the test
  `the_compiled_minimum_is_above_the_last_build_without_tls_and_invites` names 0.7.0 as the
  build turned away, and the login test refuses 0.7.0. PD_W0034 adds no client intent, so
  `intent_class` is unchanged; no migration changed. fmt and clippy clean, the suite green (603
  unit, 228 world, 12 auth, the rest), the DLL rebuilt from the hosting server (`7020cf7e`),
  all 27 client checks green on the pair; a boot on a copy of the dev database read
  `min_client=0.8.0`, the coast's ground and sea, `ledger check mismatches=0`. The cutover's
  boot line reads `min_client=0.8.0`.
- [ ] **Exploit-audit finding 10 residuals (Low)** *(`docs/security/exploit_audit_2026-07-08.md`
  §Finding 10; the only audit finding with open parts, never given a To-Do home until
  2026-09-29)*. (a) `InspectPlayer` has no range or line-of-sight gate (any in-world paperdoll
  readable from anywhere; minor disclosure, and the NPC proximity idiom makes it a five-line
  fix). (b) Movement has a speed cap but no server-side collision, so a modified client clips
  through walls at legal speed (the height model work is the natural home). (c)
  Hit/Miss/Evade and the cast broadcasts are cosmetic fan-outs a client can forge onto peers'
  screens (no state change; worth a rate cap when public). `EquipItem` item-vs-slot, the
  fourth part, is DONE (Track 14.1).
  **(a) BUILT 2026-10-01, pending playtest** (server `3523bd1` + review fixes `30f0474`, client
  `cd9f1d1`; `inspect_range_gm_audit_ban_checklist.md` §1). `InspectPlayer` requires the two
  players within `INSPECT_RANGE` (30 m, written keep-only-when-in-range so a non-finite
  distance refuses); the client checks its own tighter 20 m first so an honest player gets a
  clean "too far" line. The review caught that the first cut's refusal NAMED the target and
  answered far and absent ids differently, which would have made the gate a char_id to name map
  and an is-online oracle; far, offline and never-existed now get one generic line and the same
  empty result. No line-of-sight half (there is no server collision model; that stays with
  (b)). (b) remains open. **(c) narrowed 2026-10-30:** its Hit/Miss/Evade relays were gated
  as dev commands on 10-19, and its cast relays now carry only spells the server knows, at the
  server's cast time, with a fixed cancel word (the client-decided outcomes entry); what is
  left of (c) is the rate cap when public, the hosting branch's cosmetic budget.
- [ ] **GM action audit log** *(deferred "to a fast follow" when `is_gm` shipped 2026-07-17;
  server_design's day-one rule "all GM actions audited"; the `gm_actions` table has existed
  since the auth schema; audit 2026-09-29)*. Write one row per dev/GM command (`/give`, coin
  grants, dev spawns, Full Heal, Level Up) with account, char, payload, timestamp. Read-only
  value today (one operator), load-bearing the day a second GM exists.
  **BUILT 2026-10-01, pending playtest** (server `b47aadb` + review fixes `30f0474`;
  `inspect_range_gm_audit_ban_checklist.md` §2; server-only). The gate and the audit are ONE
  call, `PerConnection::authorize_dev_cmd`: a dev command runs only if its `gm_actions` row
  was queued, and one that cannot be recorded is REFUSED, never run unrecorded. All six
  dev-gated handlers go through it (`grant_xp`, `dev_spawn_mob`, `damage_self`, `heal_self`,
  `give_coins`, `give`). Rows are written in one transaction per tick, before any reap, and
  `reap_connection` flushes its own. Each row ends `via=gm`, `via=dev` or `via=gm+dev`: on the
  R720 anything with `dev` in it means the server ran with `PD_DEV_CMDS` on. A refused
  (unauthorized) attempt writes nothing, so no ordinary client can make the server write. The
  write bound is a per-connection token bucket (burst 128, refill 8/s), sized so the Test
  Panel's crafting-materials button (about 34 gives in one frame) is recorded whole.
  `admin_report` shows the newest 50 rows (console + HTML card). **The review's catch, and why
  the shape changed:** the first cut capped a tick at 8 rows but still RAN the commands past
  the cap, so a GM client could bury a coin grant behind eight fillers.
- [ ] **Account admin tooling: ban/unban and delete/purge bins** *(`handoff_account_admin.md`
  2026-07-31; audit 2026-09-29)*. `is_banned` is enforced at login but nothing can set it, and
  there is no account delete or purge. Same shape as `grant_gm` and the scoped
  `reset_password` bin above: operator-only, session rows cleared on ban.
  **Ban/unban BUILT 2026-10-01, pending playtest** (server `81150c7` + review fixes `30f0474`;
  `inspect_range_gm_audit_ban_checklist.md` §3). New `admin_account` bin: no args lists accounts
  (flags, ban reason, live characters, live sessions), `ban <username> [reason]`, `unban
  <username>`. `db::set_account_banned` writes the flag and reason AND purges the account's
  sessions in one transaction. The ban bites at login, at EVERY session redemption
  (`touch_session`; the review found that a login in flight when the ban landed got a usable
  session, because only the login path checked the flag), and at world connect
  (`KickCode::BannedNow`, for a connect token minted just before the ban). A re-ban with no
  reason keeps the reason on file. **Delete/purge is deliberately NOT built and stays open
  here:** the 2026-09-17 wipe retired the throwaway accounts that motivated it, and every child
  table cascades from accounts or characters EXCEPT `gm_actions` (which now has rows), so a
  delete must first decide what happens to audit history.
- [ ] **Kick by account: a ban or password reset does not remove a character already in the
  world** *(the stated limit of both ops tools, 2026-10-01)*. `admin_account ban` and
  `reset_password` close every way IN (login, session use, world connect), but a connection
  that is already in the world keeps playing until it drops; today the operator's only lever is
  a server restart, which costs everyone up to 60 s of progress. Shape: at the 60 s checkpoint
  (the world loop already has the pool there), read the banned account ids, and kick any
  connection whose account is in the set with `KickCode::BannedNow`. One small query a minute.
  Decide deliberately whether the kicked character reaps at once or lingers linkdead like any
  other unclean exit (lingering is the anti-force-off default and is probably right).
  **Ban half BUILT 2026-10-02, pending playtest** (server `9b0bf87` + `8e662d6`;
  `inspect_range_gm_audit_ban_checklist.md` §3). The world loop runs a ban sweep every
  `BAN_SWEEP_INTERVAL` (10 s, tighter than the checkpoint this entry proposed, since the query
  runs on its own task and never blocks the loop): any connection whose account is banned is
  sent `KickCode::BannedNow`, its messages are ignored from that moment, and the server drops
  the transport `KICK_FLUSH_GRACE` (1 s) later so the kick arrives first. The character then
  leaves by the ordinary unclean-exit path (the linger was kept, as proposed). **Found
  2026-10-04: the kicked CLIENT showed nothing** (no in-world listener for the kick reason);
  the disconnect notice built that day is what makes "told why" true, and it needs the
  export. **Still open:
  the password-reset half.** Nothing in the database says "end sessions that began before
  now", and adding a column for it means a migration, after which an older binary refuses to
  boot on that database (no rollback). `reset_password` names the lever instead: ban, wait
  for the `banned account kicked from the world` log line, unban.
  **DEFERRED FAR OUT 2026-10-16 (user): "I dont want the password-reset kick for a long time.
  Im not worried about systems being abused by the people who are using the server."** Not a
  friends-build item; it sits in the planner's after-the-door strip. Revisit only if the
  player base grows beyond people the user knows, alongside the public-host hardening.
  **Scope of the deferral (user, same day):** it covers this one operator tool only. It does
  NOT relax anti-cheat work: development stays vigilant for hacks, dupes and cheats in every
  build, whoever is playing.
- [ ] **PET_CHARM had no range check** *(found 2026-10-01 while reading the charm arm for a test
  fix; **BUILT same day, pending playtest**, server `30f0474`;
  `inspect_range_gm_audit_ban_checklist.md` §4)*. The charm arm checked that the target id was a
  live enemy and nothing else, so a modified client could charm ANY mob in the world by id from
  anywhere (a named mob from the safety of town). It now has the nuke arm's reach
  (`RANGED_ATTACK_RANGE`, 25 m), written keep-only-when-in-range, refunding and answering "That
  target is too far away." Integration test `charm_refuses_a_target_out_of_range` runs the
  exploit as a client would: the caster names the id of a mob two cells away that it was never
  even told exists. Same audit frame as always: the server validated what the spell does and
  not whether the caster was entitled to cast it there. The sweep of the other target-type
  arms ran 2026-10-02 and found two more; see the entry directly below.
- [ ] **Spells had no reach on heals, buffs or PvP nukes, and a refused cast was a free
  skill-up** *(found by the 2026-10-02 sweep; **BUILT same day, pending playtest**: server
  `fe0e789` + `8e662d6`, client `228db25`; `inspect_range_gm_audit_ban_checklist.md` §4)*.
  **ALLY spells** (heals and buffs, on a player or a pet) and **ENEMY spells against a player**
  had no range check at all: a modified client could keep a friend alive in a dungeon from
  town, or nuke a PvP-flagged player from across the world, by naming an id. Separately, the
  09-30 refund work handed mana back AFTER the handler had stamped the cooldown and rolled
  the casting skill, so a cast the server was always going to refuse was a free skill-up
  attempt and still burned its cooldown; Bind Affinity (no server arm, on ten classes' bars
  at level 1) made that reachable from an HONEST hotbar every three seconds.
  **Built as** `cast_target_refusal`, one pre-flight that runs before the mana comes off and
  covers every target type: presence, liveness, reach (`RANGED_ATTACK_RANGE`, 25 m, written
  keep-only-when-in-reach) and the PvP gates for ENEMY / ALLY / PET_CHARM; CORPSE; an AOE with
  no radius; a summon with no known pet; any type with no arm. A refused cast costs nothing
  at all. Also: **one CastSpell per caster per tick** (one cast bar used to authorise any
  number in a single datagram); refusals are a **private CastFail** (the client's signal to
  drop the cooldown it started; current builds print "Cast failed: <reason>"); and **no
  refusal names a player** (far, offline and never-existed targets share one line; "Unable to
  attack <name>" used to answer for any connected char id from anywhere). Client half, next
  export: a 24 m range check before the cast bar, and the cooldown handed back on a refused
  cast. Tests run the exploits as a client would and fail on the previous code.
  **Design note, flagged not decided:** heals now share the nuke's 25 m reach because spells
  have no range field; say so if heals should reach further (a per-spell range is the real
  answer, with the content pass).
  **DECIDED 2026-10-19 (user): per-spell ranges, "we should do this for sure", on the
  Monsters and Memories baseline.** Research (the M&M wiki, three pages re-checked by hand):
  every single-target spell there lists 30 m (nukes, DoTs, heals, buffs on others, snares,
  roots, slows, mez, stun, charm, fear, lifetaps, debuffs, dispels, bind, resurrection); only
  shapes differ (group spells 30 m to the target plus a 15 to 20 m radius, point-blank AoE a
  10 m radius, one 15 m cone). Build: a real `range` field per spell on both sides, every
  single-target spell defaulting to 30 m (hostile goes from 25 m to 30 m), an AoE radius kept
  separate from the range, the tooltip showing the spell's own number.
  **BUILT 2026-10-19, pending the Oct 22 bump and the playtest** (`feat/server-speed`, server
  `aa225c5`, client `6ab89f1`; checklist §6). `Spell.range` / `SpellData.range` (0 = 30 m) and
  `reach()`, the one reach for every targeted cast, the resurrection's corpse and Evacuate's
  gather; hostile spells go 25 to 30 m; the client checks one metre inside. **The leash floor
  moved 30 to 35 m** (it exists so no mob can be hit from beyond its own leash; a unit test now
  holds every spell inside it). `check_spell_lockstep.gd` compares `range` even when only one
  side writes it (a planted one-sided range is caught). Test: `a_nuke_reaches_thirty_metres`
  (a Smite at about 28 m lands, at 33 m is refused; fails at the old 25 m).
  **The full 30 m, BUILT 2026-10-27, PLAYTESTED 2026-10-29** (client `spells.gd`;
  `equip_gates_and_fizzle_checklist.md`, the RANGE rows, all five passing: the tooltip's 30 m,
  Smite landing at 29.5 m, the client refusing at about 31 m with no bar and no mana, a
  Greater Heal on a partner who walked past 30 m during its bar refused by the server's
  pre-flight with the mana untouched, Healing Light landing on a partner at 30 m. The entry
  stays open on `inspect_range_gm_audit_ban_checklist.md` §4's never-run rows: charm, PvP and
  resurrection reach. User, on the 10-27 checklist: "Smite max
  range is 30m, but i cant cast on an enemy that is 30m away"). The client checked one metre
  inside the reach (`REACH_MARGIN`), so the tooltip said 30 m and the cast refused at 29. Now
  the client checks the full reach, the server's exact number; a metre of server slack was
  built and taken out the same hour (user: "if the max range of the spell is 30m then the
  spell is out of range at 30.1m"), so a target that walks out between the client's check
  and the server's costs a free refusal and nothing else. `a_nuke_reaches_thirty_metres`
  now refuses just past 30 (it checked at 33).
- [ ] **A charmed pet that dies just before its charm expires comes back as a dead mob and
  drops its loot** *(found 2026-11-09 in the part B and C journal; the mechanism verified in
  the code)*. At 15:57:14 UTC a Bard's charmed Sable the Dark (Siren's Song, 30 s) was killed
  by a Cave Bat; four seconds later the charm expired and the sweep in `tick/spawning.rs`
  handed the DEAD pet back as a mob (`released_from_charm` copies the pet's HP, 0), the
  zero-HP stray sweep killed it the next tick (`loot bag spawned (stray kill) mob=Sable the
  Dark`), and the bag held 47 copper and whatever `roll_for_mob` gave Sable (a guaranteed
  Sable Wing Membrane, a 20% Shadow Signet). No XP, since nobody had damaged it. The expiry
  filter tests only `charm_expires_at`, never the pet's liveness, and a body lingers
  `ENEMY_DESPAWN_LINGER_SECS` (5 s), so any charmed pet that dies inside the last five
  seconds of its charm pays its loot for nothing; `despawn_owned_pets` (the charmer leaving)
  has the same gap. **A loot faucet with no fight:** charm a named mob, let something kill
  it as the charm runs out, loot its drops, repeat on the den's respawn. Fix: both paths skip
  a pet that is not alive (the corpse sweep already frees its slot, and a pet's death drops
  nothing, the 10-08 rule); a test charms, kills the pet, lets the charm expire and asserts
  no replacement spawn and no bag. Server only, no export; should ride the pre-door
  redeploy. **BUILT 2026-11-09 (user: "go"), pending the redeploy and the pre-door check**
  (server `a137b96`, `tick/spawning.rs` and `tick/pet_life.rs`; `pre_door_check_checklist.md` §8): the
  expiry sweep hands back only a living pet, and `despawn_owned_pets` leaves a dead charmed
  pet to the corpse sweep, which despawns it and frees its camp slot (the port path already
  filtered on liveness). Test `a_charmed_pet_that_dies_as_its_charm_runs_out_is_not_handed_back`
  (a Bard 14 charms a 10 HP dummy and, 26 s into the 30 s charm, sends it at a mob that kills
  it in one hit; through the expiry and the linger no EnemySpawn replaces the pet, no bag
  drops, and the corpse sweep despawns the body), failing on the previous code at the
  hand-back. Server only, no export. **DEPLOYED 2026-11-10 14:56 UTC** (R720 boot line `build="e358270" dev_cmds=false`,
  nobody online at the stop, `saved=0 unsaved=0`, `ledger check mismatches=0` at the boot).
- [ ] **A caster can hold any number of charmed mobs at once** *(found 2026-11-16 verifying
  the user's rule during the wandering-wildlife review)*. The user's rule: "If someone casts
  charm on a second creature, the charm on the first creature should drop immediately, and when
  a creature comes out of charm it should be aggressive towards the caster." The second half
  already holds (every charm ending goes through `pet_life::return_charmed_mob`, which calls
  `turn_on(charmer)`). The first does not: the `PET_CHARM` arm in `tick/casting.rs` never
  looks for a pet the caster already has, so an Enchanter can keep charming and hold a
  private army. Also found: a summon cast with a charm up kills the charmed mob
  (`summon_pet_for_owner` marks the first owned pet Dead) instead of handing it back. Fix
  designed as step 0 of the wildlife build (`docs/design/wandering_wildlife.md` §3.10): the
  charm arm hands back every charmed pet the caster owns, hostile to the caster, before making
  the new pet; a test charms A then B and fails on the current arm. **DECIDED 2026-11-16
  (user): the same rule covers every pairing**: a new pet replaces the old one, and a charmed
  one is handed back angry (a charm with a summoned pet out dismisses it; a summon with a
  charmed pet out hands the charmed mob back hostile instead of killing it). One helper in
  `pet_life.rs` called by the charm arm and `summon_pet_for_owner`. No class has both a charm
  and a summon today (charmers: Enchanter, Bard; summons: Necromancer, the Beast Master's
  warder), so the cross pairings are covered by a unit test until one does; flagged for that
  day: a warder's own respawn would hand a Beast Master's charm back. Not built.
  **BUILT 2026-11-16 (night), MERGED AND PUSHED 2026-11-17 with the wildlife build, pending
  the redeploy and the playtest** (server `c1758f0`, on the deploy branch under `f388b96`;
  `wandering_wildlife_checklist.md` section 9). `pet_life::release_owned_pets` dismisses the
  owner's living summoned pet and hands back each living charmed one hostile;
  `pet_life::charm_mob` (the charm arm's body, moved beside `summon_pet_for_owner`) and
  `summon_pet_for_owner` both call it first. **Corrected in the build: nothing in play could
  stack charms today**, because each charm spell's cooldown is at least its duration (Charm
  60 s and 60 s, Siren's Song 45 s against 30 s); only the data prevented it, and the rule now
  holds whatever the data says. Two things the fourth review added: only LIVING pets are
  released (a charmed pet that has died is the corpse sweep's; handed back at 0 HP it drops the
  mob's loot for no fight, the Sable faucet again), and **the mob's damage ledger rides the
  charm** (`Entity::charm_ledger`, given back by `released_from_charm`, cleared by `wipe_hate`):
  before, a charm wiped the record of who had hurt a mob and kept its wounds, so charming a
  nearly dead mob and letting it go took the kill from whoever did the work. Tests (unit, at
  the helpers, since no cast can reach the pairings today):
  `a_second_charm_drops_the_first_which_turns_on_the_caster` (fails with the release removed)
  and `a_new_pet_replaces_the_old_and_a_charmed_one_comes_back_angry` (a summoned pet, a
  living charmed one and a dead charmed one); the 18 pet integration tests green. Rule C3 in
  `invariants.md`. **DEPLOYED 2026-11-17 16:55 UTC** with the wildlife build (R720 boot line
  `build="f388b96" dev_cmds=false roamers=on`); `wandering_wildlife_checklist.md` section 9 is
  runnable now.
- [x] **Unclean-kill relogin was not refused** — **RE-TESTED 2026-10-13, the refusal holds;
  ticked on the integration test** (server `f58b796`,
  `an_unclean_drop_refuses_relogin_until_the_body_is_reaped`, 43 s of the server's own
  timers) **plus the 06-19 to 06-20 camp-and-linkdead verification**; the test suite is its
  own checklist, as with the flaky-trio item. What the test pins, from the client's seat: a
  client dropped without a Disconnect leaves its body in the world; for the 10 s until the
  heartbeat timeout the old netcode connection still holds the client id and a second
  handshake is ignored outright (a relogin can never boot a live session, the Lineage II
  force-off); from then until the 30 s linger ends, the Connect is refused with a
  DuplicateLogin kick carrying the countdown; after it the login succeeds, and knocking
  every few seconds through the window does not extend it (the dodge-the-reap trap the
  disconnect handler guards against). The checklist row's note ("immediately logged back in
  successfully") does not reproduce against the current server and is annotated in place.
  *(Original entry:)* `banker_slice2_checklist.md:54` is ticked `[x]`
  but its own note reads *"Killed A's client, then immediately logged back in successfully"*,
  which contradicts the row's stated expectation and the design. This guard is what blocks the
  Lineage II force-off pattern (a live session should linger vulnerable ~30s after an unclean
  kill, and a relogin inside that window should be refused). Security-adjacent. Re-test first —
  it may not reproduce.

> **Closed by quest phase 2** *(no longer open)*: "CompleteQuest doesn't verify objectives".
> Slice A moved objective state server-side — a forged `CompleteQuest` now pays nothing because
> the turn-in is rejected until every server-counted objective is met. See systems_overview.

### Hosting / deployment
> **DONE + playtested 2026-08-11.** The game is hosted on a physical Dell PowerEdge R720 over
> Tailscale. What exists is in `systems_overview.md` → "Hosted deployment (the R720)"; how to
> run it is in `docs/deployment/server_operations.md`; the session evidence is
> `docs/playtest_notes/first_external_tester_2026_08_11.md`.
- [x] **Stand up a deploy target + host it** — **CLOSED on tester evidence 2026-08-11.** A
  second person, on a machine that is not the operator's, connected over the tailnet,
  registered account 2, created a character, killed a Plague Rat (`kill credit granted
  killer=2`), grouped, and logged out clean (`client requested disconnect char_id=2`) — with no
  `GM account connected` line, confirming she held no elevated access. That is the definition
  of done, met by someone other than the author.

> **Two findings came out of that first session** and are open below: the respawn death-loop
> (Death / corpses) and the login rate limiter forcing a duplicate account (Security).

### Death / corpses
> The corpse epic **SHIPPED** (Slices 0-3 + the monster-orb unification, wire PD_W0018 to
> PD_W0022, committed 2026-06-22 to 06-26). Server-authoritative XP/leveling + death penalty,
> the corpse run (gear + coin to a persisted corpse, naked respawn, harsh decay), owner-only
> corpse retrieval, and Cleric/Paladin resurrection all exist. "What exists" now lives in
> `systems_overview.md` → "Death, corpses & resurrection"; the design + as-built deviations are
> in `docs/design/corpse_and_resurrection_plan.md`. Only the follow-ups below are open.

- [x] **Dead group members would receive XP shares** — **DONE + playtested 2026-10-07 (ticked
  2026-11-03; user: "dead group members should not receive experience")**
  (`xp_eligibility_and_pet_levels_checklist.md` §1: a member died beside a Decrepit Skeleton
  and the killer finished it, `kill credit granted ... pool=263 per_member=263 members=1`; the
  range half of the entry was since widened to 200 m for XP, journal and coin, its rows on
  `small_rules_checklist.md` §1. What exists is in systems_overview, "The group share range".)
  *(Original entry:)* *(code-confirmed, never seen in play)* *(raised 2026-08-27; the original log observation was MISREAD — the tester corrected it:
  FIGHTME had respawned at bind and was alive and in range when the 21:35:30 share landed,
  then took the res teleport later, which the log alone could not show)*. What survives is the
  code fact, verified after the correction: the kill-credit split's member filter is
  online-only (`tick.rs` ~504, `connections.contains_key(m)`) with no dead-check, and a dead
  player stays connected under the death lock — so a member lying dead awaiting a res would
  collect full shares. Classic EQ pays a corpse nothing. A one-line alive filter, but a design
  call — discuss before building. Not exploit-shaped: dead is strictly worse for farming.
  **DECIDED 2026-09-19 (user): "30m plus the alive filter sounds good."** Build shape, settled
  from the 09-09 brainstorm: gate XP shares by proximity to the dying enemy at 30 m (mirroring
  the coin split's `GROUP_COIN_SHARE_RANGE` — verified: the XP split has no range gate today
  while coin does) AND filter out dead members, since a corpse lying beside the mob would
  still collect under pure proximity. The user's companion wish —
  remove a dead player from NPC aggro lists — is ALREADY BUILT and verified (`tick.rs` ~8990:
  the death sweep wipes aggro + threat and clears the mob's target so it leashes; shipped with
  the 08-13 corpse-beating fix).
  **BUILT 2026-09-27, pending playtest** (server `ba2af81` + review fixes `5cf7508`;
  `xp_eligibility_and_pet_levels_checklist.md` §1). As decided: XP shares require online AND
  alive AND within 30 m of the dying enemy (creditor exempt from the range half only — a pet
  owner may direct a kill from afar); alive means `!death_processed && hp > 0.0` so a member
  dropped in the same tick as the kill is already a corpse. The pool divides among eligible
  members only. Integration test pins the exact scenario (dead member beside the mob: no
  share, no dilution — the killer collects 263, not a 157 split). **One deliberate scope
  call, flagged for the user:** quest kill-credit takes the alive filter but NOT the range
  gate — the decision covered XP shares, and range-gating journal ticks would silently change
  quest play; say the word if journal ticks should be range-gated too.
- [ ] **A dead character died again on relogin, and lost reliable packets were never resent**
  **(a) DONE + playtested 2026-10-26** (`dead_relogin_and_resend_checklist.md` §1 and §4 on
  `3f09fbd`: one death and one corpse across the relogin, the death screen and the respawn, the
  corpse looted; what exists is in systems_overview, "Respawn, bind points, and the death
  lock"). **Open for (b) only:** the resend has had no lossy-link test (§2 skipped, no lossy
  link to hand); it matters once players connect over the internet. The §4 row for the silent
  login reset passed 2026-10-27 on the new export (no heal line at login; a real heal still
  prints one), so (a) is closed on both sides.
  *(both found 2026-10-12 by the review of the hosting branch; both older than it; **BUILT
  the same day on the deploy branch, pending redeploy + playtest**: server `6a09aa1` +
  `645606a`, `dead_relogin_and_resend_checklist.md`)*. (a) `from_spawn` set `death_processed: false`
  for every spawn, so a character persisted at 0 HP (a crash, a window-X, a restart while
  dead) was killed again by the death sweep on its first tick back: a second XP penalty and
  a second, empty corpse. Now `death_processed: spawn.hp <= 0.0`; Respawn still works (it
  gates on that flag); the client learns it is dead from the HP seed as before. The
  integration test fails on the old code at the XP assertion. (b) The world loop never
  called `RenetServer::update`, the only place renet's per-connection clock moves, and its
  reliable channels resend a lost packet only when that clock passes the resend time: a
  lost inventory delta, chat line, kick or teleport was never resent. Invisible on a
  lossless tailnet; on the internet it would have read as random desyncs. Called every
  tick now. No client change for either.
  **(a) passed its first half 2026-10-26 and exposed a third bug, BUILT the same day**
  (`dead_relogin_and_resend_checklist.md` §1 and §4): the relogin no longer died again (one
  death line, one corpse), but the character was stuck. The server sent your own HP only when
  it changed since the last send, so a character who left dead with full mana and stamina was
  never told it was dead: the client never showed the death screen or respawned, while the
  server refused every move. Server `3f09fbd` sends a joiner its own HP, mana and stamina once
  on entering the world (test `a_dead_character_with_full_pools_is_told_it_is_dead`, failing
  on the old code; the earlier test passed only because its stamina was regenerating); needs
  the redeploy. The login's "You were healed for 22 health." was the client resetting the bars
  from a 100 HP placeholder, nothing mechanical; client `4a93d6e` makes the reset silent
  (probe `tools/probe_login_reset.gd`), next export.
- [ ] **Res-sickness** — specced in the plan's Slice 3 but dropped from v1: a short debuff on
  res-accept (reduced stats/regen for a few minutes) via the server buff system. The last piece
  of the plan as written.
  **BUILT 2026-10-14 and REBUILT 2026-10-15 to the P99 design, pending the redeploy, the export
  and the playtest** (server `528ae23`, client `9c5e333`; `res_sickness_checklist.md`, 13 rows; the
  server half works on the client testers hold, the sheet and buff-bar entry need the export).
  **DECIDED 2026-10-15 (user): "Lets keep the design you found on the P99 wiki page. Difficult
  is what we are looking for."** So, classic EQ's Resurrection Effects as Project 1999 keeps
  them: five minutes; "You are exhausted." on landing, "You feel your strength return." when it
  wears off; the player **lands at a quarter of max HP with no mana** (one-shot at the accept,
  announced at once; not damage, so no stand or camp cancel rides on it); and STR, AGI, INT, WIS
  and CON (EQ's STA) lose a **level-scaled fraction of their intrinsic value** (race, class and
  level via `char_data::compute`, never gear or buffs), a tenth at level 1 to a half at 60
  (`buffs::RES_SICKNESS_CUT_AT_1 / _AT_60 / _ARRIVAL_HP_FRACTION / _SECS`, tuning knobs). P99's
  shape: about half a level 60's STR. The first build's level/4 cut and regen halving are gone
  (the regen half was never P99's). The debuff rides the stat-buff path, so the buff tick
  expires it and undoes its deltas like any stat buff. Intrinsic because the client computes the
  same cut from the race, class and level it knows: `PlayerStats.intrinsic_character` (the
  race-class-level math `apply_character` always ran, now callable on its own) and
  `BuffManager`'s reconcile, the fraction in f64 in the same order of operations on both sides
  so they round the same product (kept in lockstep by hand). **Unchanged, by the 2026-06-22
  lock:** the XP refund tiers (25/50/75%). **Flagged:** buffs are not persisted, so a relog
  clears the sickness, as camping did in classic (the dodge costs the camp or linkdead wait; a
  knob if it should persist). Tests: unit (the fraction at 1, 20, 60 and past 60; the cut on
  sample stats and on a level 60 Human Warrior, half off STR 142 and nothing below zero) and an
  integration test where a Warrior dies and respawns, a Cleric 20 casts Resurrection (Minor) on
  the corpse, the owner accepts, is summoned, is told the line, lands at a quarter HP with no
  mana and carries the sickness with five minutes on it; a headless probe for the client half
  (a Human Warrior at 1, 20 and 60). Full suite green (276 unit, 98 integration). *(History:
  the 2026-10-14 build took one point per four levels and halved regen, sized on a wrong claim
  about the stat scale; the user caught it the same evening.)*
  **Server half DEPLOYED 2026-10-19** (R720 boot line `build="33c7e28" dev_cmds=false`, no
  migration); the landing at a quarter HP with no mana, the two chat lines and the
  stat cut are live on the 10-13 export; the sheet and the buff-bar countdown wait for the Oct 22 export.
- [x] **Respawn at bind / Soul Binder NPC + a real death state** — **DONE + playtested 2026-08-13**
  (proof: after die/respawn/logout the character's `pos` equals `bind_x/z` to every decimal, where a
  fallback would have written 0/0). What exists is in systems_overview → "Respawn, bind points, and
  the death lock". Playtest found and fixed two follow-ons: mobs kept beating the corpse (server
  `97c7fac`) and the corpse twitched on movement keys (client `80cbf55`). **The §6 regression sweep
  passed 2026-08-14** — the death path was the real risk of this change, and it is intact: the
  de-level penalty fired (`36` to `35`), the corpse was created with gear (`item_stacks=3`),
  Reclaim Soul offered/accepted with an XP refund (`45372`), and the corpse looted empty and
  despawned. Three cosmetic rows remain unexercised (bind-while-dead refusal, offline Test Room
  respawn, corpse-at-death-site as its own row); see `respawn_bind_checklist.md`.
  *(was: BUILT 2026-08-12, server
  `9e42a76` + gdext `c576d75` / client `973e846`, pending playtest.)* Respawn is now
  server-authoritative: it teleports you to your **bind point**, or the **starter spawn** when
  unbound, never the death site. **Sister Maelis** (Soul Binder, at the town spawn) sets the bind via
  a new `bind_soul` dialogue action, wiring up `BindAtCurrentLocation` (a dormant wire variant that
  had no sender AND no handler). Migration `0011` adds `bind_x/y/z`; the pre-existing `bind_zone` is
  reused and the `bind_entry`/`bind_zone_name` TEXT columns stay dormant (they modelled the old
  client-local save). A **death lock** refuses `Move` while dead. Binding is refused while dead so a
  corpse can't bind where it fell.
  **Root cause was not the missing bind.** `Respawn` restored HP but never touched *position*, and
  the server owns position — so the client's own respawn move (seeded in `player.gd`) was overridden
  by the next Position broadcast and you were dragged back to your corpse. `player_death.gd` now
  defers to the server's Teleport in launcher mode.
  **Requires a client re-export** (gdext gained the bind send). Playtest:
  `respawn_bind_checklist.md`. Deliberately NOT included: post-respawn invulnerability (a safe
  respawn location should make it unnecessary — revisit if the playtest says otherwise).
  Original evidence: `docs/playtest_notes/first_external_tester_2026_08_11.md`.
- [x] **Corpse auto-re-equip on loot** — **DONE + playtested 2026-10-26**
  (`corpse_reequip_checklist.md`: every row passing but the pre-feature corpse, which cannot
  exist on the fresh world; the journal shows eight Loot All runs each putting 8 worn pieces back,
  one across a server restart, and a resurrected corpse looted the same way. What exists is in
  systems_overview, "Death, corpses & resurrection".) *(Original entry:)* Looting your own corpse returns gear to your bags; you
  re-equip by hand. A clean version needs the corpse to remember each item's equip-slot
  provenance. **Now slice 2 of the cursor-slot epic** (user-committed 2026-08-27; design:
  `docs/design/cursor_slot_and_reequip.md`) — the cursor slot is the overflow home that makes
  an honest version possible.
  **BUILT 2026-10-13, pending a redeploy and playtest** (server `d598ad6` + `5986f26`, migration
  `0014_corpse_equip_slot.sql`, approved by the user with the instruction to clear the R720's
  four old corpses by hand; `corpse_reequip_checklist.md`, 11 rows; server-only, no export).
  Worn gear goes back on the slot it died in when that slot is empty and still takes it,
  everything else to the bags; overflow stays on the corpse with "Your bags are full: N items
  stay on your corpse." rather than going to the cursor (design doc, slice 2's note). Tests: the
  corpse list covers exactly the stacks the death strip takes, the restore rule refuses an
  occupied or wrong slot, the slot survives a partial loot in the DB, and an integration test
  has a Warrior die in a cap and robe and loot them back onto slots 2 and 3 with the bread in
  the bags and the gear persisted as worn.
  **DEPLOYED 2026-10-14** (R720 boot line `build="5986f26" dev_cmds=false`, the four old
  corpses cleared by hand in the same stop, `loaded persisted corpses count=0`), so
  `corpse_reequip_checklist.md` is runnable now on the 10-13 export.
- [ ] **Per-creature corpse models / scale** — corpses (player + mob) share
  `scripts/corpse_body.gd`'s capsule; needs authored per-creature meshes.
- [ ] **Tune `corpses::CORPSE_LINGER_SECS` for the considered production value** — **raised to 7
  days (604800 s) in Phase 0 (2026-07-17)** off the 300 s (5 min) test value (user-accepted
  without a separate playtest: a pure value change, mechanic unchanged), so a friend who dies deep
  can log off and corpse-run the next evening. What remains open is only Phase 4's *considered*
  production tuning (EQ used tens of minutes to days); 7 days is a fine friends-build value. The
  duplicate-name trap was resolved 2026-07-17 (the enemy-despawn constant is now
  `ENEMY_DESPAWN_LINGER_SECS`).

### Combat / weapons
- [ ] **The spell batch (decisions of 2026-10-05; plan APPROVED 2026-10-07)**.
  One sitting of user answers decided a cluster of spell-system work. Plan and build order:
  `docs/design/spell_batch_plan_2026_10_05.md`. **APPROVED 2026-10-07 (user: "Approved.
  Thanks!")**; step 0's leash and charm halves had already shipped and passed (the cast-code
  entry below), the remaining four step 0 items start 10-08, then steps 1 to 5 in order,
  each its own commit with its own tests and checklist.
  **Step 0 BUILT 2026-10-08** (server `5d8d385`; `cast_hardening_checklist.md`; the
  cast-code entry has the detail). **Step 1 BUILT 2026-10-08, pending playtest** (server
  `c71b686`, client in the same-day commit; `small_rules_checklist.md`; needs a redeploy AND
  the next export, since Slow, Torpor and Aria's numbers and the 29 m friendly check changed
  on the client too). What it is: `GROUP_SHARE_RANGE` 200 m for XP, journal ticks and the
  coin split (journal credit takes the same alive-and-in-range test as XP now);
  `FRIENDLY_SPELL_RANGE` 30 m for ALLY and PET_HEAL in the pre-flight, hostile spells keep
  25 m; Slow 5% for 30 s at 10 mana, Torpor on the server at 10% for 60 s at 20 mana with
  no heal, Aria of Dismay 8%, none with a cooldown of its own until step 4; one attack slow
  per target with the strongest winning (`Entity::apply_cc` ignores a weaker one, the
  pre-flight refuses it at no cost); every new character born bound at the starter spawn
  (`create_character`). Tests: a share reaches a group-mate at 150 m and stops past 200 m, a
  heal lands at 28 m and is refused at about 34 m, Slow is refused while Torpor holds, a new
  character loads bound. "Ships silent" is recorded in both schedule files' §4.
  **Step 2 BUILT 2026-10-08, pending playtest** (server `75ab979`, client in the same-day
  commit; `bind_and_gate_checklist.md`; needs the redeploy AND the export; detail on the
  "Gate and the Soul Binder" entry above; the review pass's two HIGH finds are fixed in
  `7e07351`). **Step 3 BUILT 2026-10-08, pending playtest** (server `4303459`, server-only;
  `interrupt_charge_checklist.md`, 13 rows; needs the redeploy, no export). An interrupt from a
  hit that did real damage charges the spell's mana times the fraction of the bar that had run
  (`cast_gate::interrupt_charge`, the server's own cast time so a forged long bar cannot
  shrink it), capped at the mana held; the caster alone gets the true ManaUpdate behind the
  CastFail and "Your concentration breaks: N mana lost."; a zero-damage or absorbed hit
  charges nothing (a damage shield must not be a mana drain), and a deliberate cancel never
  reaches the server. All five interrupt sites pass their applied damage. Integration test
  pins the line, the charge and the settled mana; fails on the previous code.
  **Step 4 BUILT 2026-10-08, pending playtest** (server `9c4895e`, client in the same-day
  commit; `global_cooldown_checklist.md`, 16 rows; needs the redeploy AND the export, since
  the gem greying and the client-side refusal are client code). After any accepted cast no
  spell may START for `GLOBAL_COOLDOWN` (2.0 s server, 2.25 s client, so an honest player is
  never refused): a timed cast is refused at its CastStart with a private "You cannot cast
  again yet." and the true mana (nothing cached, no cast time lost), an instant one at its
  CastSpell. Bard songs are exempt on both sides (`Spell.is_song` on the six songs, compared
  by the lockstep check), or twisting stops working. The client refuses before any bar or
  mana, `hotbar.gd` greys every non-song gem for it (a gem under a longer cooldown of its own
  keeps that one), and a refused or interrupted cast starts none. Tests: refused at the start
  and the release fails the cast-time gate, lands after the cooldown, an instant cast refused
  (fails on the previous code); three songs 100 ms apart all accepted. Exploit lens: without
  it a modified client fires every instant spell on its bar inside one second.
  **Step 5 BUILT 2026-10-08, pending playtest, the last of the batch** (server `d593609`,
  client `9783d3a`; `damage_over_time_checklist.md`, 17 rows; needs the redeploy AND the
  export: the ticks, lines and kills work on the old client, the target-frame icons and the
  client no longer running its own DoT online do not). Entangle and Dark Decay are server
  spells: the direct hit with the cast, then `Entity::active_dots` ticks every 3 s for dps x 3
  (whole ticks counted off the duration), builds aggro, breaks mez, fans the hit and the
  caster's "<spell> for N" line, and a tick that kills goes through `kill_enemy`, the one kill
  step now shared by the spell arm and both damage-shield reflect sites (a Thorns kill paid
  nothing before). Anti-farming: a mob entering Leash or Dead sheds its DoTs and takes none
  on the walk home; the caster's DoTs end on death, any port, and logout, on mobs and on
  flagged players alike (PvP DoTs ride the player buff list as `BuffEffect::Dot`). The
  target frame shows what is on a mob (DoTs plus Mesmerized / Rooted / Snared / Slowed) via
  the mob's BuffSnapshot, fanned to the players who can see it. **The review pass caught two
  exploits before the commit:** a DoT cast on a mob walking home kept ticking on an idle mob
  that could never acquire its caster, paying a full kill from safety (now refused on the
  walk and cleared at the door); and the kill step rolled LOOT for owned victims, which the
  melee and pet-kill paths had ALWAYS done (a warder is "Wolf" with a wolf's table and
  returns free every 15 s, so two flagged accounts could farm its bag); every path now drops
  nothing for a pet or a charmed mob, as none ever paid XP for one. Also from the review: the
  last tick of a DoT was a float coin-flip (now a count), PvP DoTs outlived a caster who
  logged out, a 0-HP body could stand unkilled, mob snapshots went to everyone in the world.
  Tests: entity cadence incl. exactly six ticks at the real 20 Hz; a DoT kill pays XP and
  loot, a DoT ends when its caster Gates, a DoT ends when the mob leashes, a Thorns kill
  pays; all fail on the previous code. **Not built, flagged:** per-spell DoT resistance (no
  resist model exists), a DoT on a charmed pet carried through a charm ending (the charm
  rebuilds the mob fresh, so none crosses), and `/pvp off` ending a DoT already on you (a dev
  toggle today). **The spell batch is built end to end**; five checklists wait on one redeploy
  and one export: `cast_hardening`, `small_rules`, `bind_and_gate`, `interrupt_charge`,
  `global_cooldown`, `damage_over_time`.
  **Deliberate scope note:** PvP attack slows on players go through `apply_buff` (same-named
  refresh) and are not under the strongest-wins rule yet; only slows on mobs are. **Decided (user):** the group share range
  becomes **200 m** for XP shares, quest journal ticks AND the coin split (was 30 m; journal
  ticks had no range rule); friendly spells reach **30 m**; **Slow** = level 8, 10 mana, 1.0 s
  cast, 5% attack slow for 30 s; **Torpor** = level 20, 20 mana, 1.5 s cast, 10% for 1 minute,
  NO heal; attack slows do not stack (one at a time, strongest wins); a **global cooldown**
  gets built now; **damage over time** gets a server model (Dark Decay, Entangle); an
  **interrupted cast costs mana in proportion to progress, hits only** (a deliberate cancel
  stays free); the friends build **ships silent** (no time to source audio by 11-08). Bind and
  Gate decisions are on that item. **Known trade-off, user informed:** at 200 m a group-mate
  can sit in town and share XP and coin from the nearest camps. **Aria of Dismay DECIDED
  2026-10-07 (user): "needs to be adjusted to fit on par with Slow and Torpor. 35% is a nutty
  slow."** Step 1 takes it to 8% (level 16, between Slow's 5% at 8 and Torpor's 10% at 20),
  on both sides; the server entry carries no slow at all today, so online the song does
  nothing. d2 (Torpor, no heal) was re-confirmed the same day.
- [ ] **Cast-code findings from the 2026-10-05 design review** *(a reviewer agent's read of
  the code; status marked per item)*. Step 0 of the spell batch plan.
  (a) **CONFIRMED IN PLAY 2026-10-06 and BUILT the same day, pending redeploy** (server
  `6a802f4`; `ported_spells_checklist.md` §4, whose rows rerun as the regression after the
  redeploy). Mobs with a leash shorter than spell reach could be nuked with no response:
  `tick_idle` ignores attackers beyond `leash_range()`, leash defaulted to aggro x 2, and
  spells reach 25 m. Seen as a Wild Boar (aggro 10, leash 20) taking Chorus of Misery from
  about 22 m without moving while Plagued Zombies (leash 28) came at once. Fix: new
  `MIN_LEASH_RANGE` (30 m, `world/mod.rs`) floors the leash of every mob that aggros at all;
  aggro-0 dev dummies stay passive; a long leash is untouched. A unit test pins the floor and
  an integration test nukes a 1 m-aggro dummy from 20 m and waits for the mob to turn (it
  checks its own setup off the server's Position fan, because a first cut passed on the old
  code on a stale target message from spawn time). **PLAYTESTED 2026-10-06 evening, PASS**
  (`ported_spells_checklist.md` §5: the boar came for the bard from 22 m on the redeployed
  `6a802f4`).
  (b) **CONFIRMED IN PLAY 2026-10-06 and BUILT the same day** (same commit, same checklist
  rows). Charm expired the tick after it landed: the decay sweep tested
  `now.duration_since(exp) >= 0.0`, which saturates to zero while `exp` is still ahead. Seen
  twice in the log as `charm expired` 50 ms after the charm. One line (`now >= exp`);
  `charm_converts_enemy_to_pet` now also asserts no despawn for 1.5 s after the PetSpawn and
  fails on the old code. **PLAYTESTED 2026-10-06 evening, PASS** (§5: the charm held its full
  60 s). The tester's follow-up from that row, that the mob should come back hostile at expiry
  instead of vanishing, is its own entry directly below. Both fixes were built ahead of the
  batch plan's approval because they were proven bugs on the host, not design; the other four
  parts of step 0 still wait on the plan.
  (c) **Verified and BUILT 2026-10-08, pending playtest** (server `5d8d385`;
  `cast_hardening_checklist.md`, needs a redeploy). The dead-state gate at message arrival
  already refused a cast once the death sweep had run; the real window was the tick in
  which hp hit zero with a cast queued before the sweep (a PvP hit or dev damage lands
  before the cast step, the sweep runs after it). The cast step now refuses any caster at
  0 HP or `death_processed`. Test: `a_dead_caster_casts_nothing` sends the dev damage and a
  Smite in one batch; on the old code the Smite landed.
  (d) **BUILT 2026-10-08, pending playtest** (same commit and checklist). Every refusal from
  the cast handler goes through `refuse_cast`: a private CastFail plus a ManaUpdate with the
  server's true mana (class/level, the cast-time gate, moved, cooldown, not enough mana, the
  resurrection arm's four). The silenced and mesmerized refusals, which fan to every peer
  BUT the sender, now also reach the caster with a ManaUpdate. **Deliberate exception:**
  interrupts keep their fan to peers, so the bar peers drew cancels; the caster is already
  among the recipients. Test: `a_refusal_reaches_only_the_caster_with_the_true_mana` (a
  bystander hears nothing).
  (e) **BUILT 2026-10-08, pending playtest** (same commit). A finished cast cannot be held:
  past `CAST_HOLD_GRACE_MS` (2 s) after the bar's end the release is refused as lapsed and
  the stale bar dropped (`a_finished_cast_cannot_be_held`). An interrupt that lands after a
  bar began beats that bar's completion even in the same tick
  (`PerConnection::cast_interrupted_at`, stamped by `roll_cast_interrupt`; the gate read the
  cache as of dispatch, which let a hit earlier in the tick clear the live cache while the
  cast still went through). Casting stands the caster at CastStart and on an instant cast.
  The pure decisions are `world/cast_gate.rs` with unit tests. Client follow-up, not built:
  the client should stand the local player on cast start too; **BUILT 2026-10-12, pending
  playtest** (client, next export; `chat_wrap_and_pet_buttons_checklist.md` §4): `cast_spell`
  stands a seated caster and goes on instead of refusing with "You cannot cast while
  sitting.", and Regen forwards the Stand (today it only stops drawing
  you seated when the server's regen or the next Sit/Stand catches up).
  (f) **Verified: a mob finished off by a damage shield (Thorns) pays nothing**, no XP, no
  quest credit, no loot (`tick.rs` ~8085 marks it dead and fans EntityDied, nothing else).
- [x] **A charm that ends should hand the mob back, not delete it** — **DONE + playtested
  2026-10-07** (`charm_return_checklist.md`, all 9 rows PASS on `e3a6fa8`: the mob came back
  with its HP and attacked; the Bonepile count did not grow across a charm; a charmed pet
  that died respawned on the camp's timer; the quit case logged `charm broken by owner
  leaving — mob returned`; re-charming the returned mob worked. What exists is in
  systems_overview → Pets, "Charm (server)".) **One refinement from the sitting, BUILT
  2026-10-07, pending redeploy** (server `3e1c200`): a returned mob with nobody to hate now
  walks home instead of standing where the pet was, so the quit case ends like the walk-away
  case; one re-check row in the checklist's §3. *(Original entry, for the record:)* *(user,
  2026-10-06, on the §5 rerun: "When charm expires the target vanishes. It should revert to
  being its original npc enemy type.")*. Today the charm arm (`tick.rs` ~5378) converts the enemy into
  a pet entity and frees its camp slot at once (`spawner.on_enemy_died`), and the expiry sweep
  (~3117) removes the pet with no body and no replacement: the Track 12 v1 call, "mob runs
  away". EQ breaks a charm by handing the mob back, hostile and usually straight onto the
  charmer, which is what makes charm dangerous to lean on. Build shape: the charmed pet keeps
  its `spawn_point_idx` and the slot stays occupied for the charm's life; at expiry (and on
  the owner's logout) the pet is rebuilt as an enemy at its position with its current HP, back
  in its slot, with threat on the former owner so it comes for them; a pet that dies while
  charmed frees the slot as any death would. **Exploit lens, and the reason for the slot
  rule:** with the slot freed at charm time (as now), a revert would add a mob to the camp on
  every charm whose replacement had already spawned, a charm-and-wait farm for XP and loot.
  Server-only. **DECIDED 2026-10-06 (user): yes, it attacks the charmer, EQ-authentic. BUILT
  the same evening, pending playtest** (server `e3a6fa8`; `charm_return_checklist.md`; needs a
  redeploy, no export). As shaped: the slot and home ride on the pet and the charm arm no
  longer frees the slot; one helper, `return_charmed_mob`, serves both ways a charm ends (the
  expiry sweep, and `despawn_owned_pets` when the charmer goes linkdead or is reaped): the pet
  is despawned for everyone who saw it and `Entity::released_from_charm` rebuilds the enemy
  (fresh id, same template, the pet's HP and position, its slot and home; a named mob is not
  scaled twice), then `turn_on` sets threat and Chase on the charmer when they are in the
  world and alive. A pet that dies charmed frees the slot through the ordinary corpse sweep.
  Tests: a unit test on the rebuild, and an integration test that charms with a Bard's 30 s
  Siren's Song in real time and waits for the EnemySpawn, the EntityTarget and the first hit
  on the bard; it fails on the previous code at the EnemySpawn.
- [ ] **Proc follow-ups** *(the server-authoritative proc core shipped + playtested 2026-07-31, PD_W0025
  — see systems_overview)*: (a) **elemental resist for procs** — the server has no enemy-resist model
  at all, so proc damage is flat; needs resist fields on `MobTemplate`/`Entity` first. (b) **PvP-player
  procs** — procs fire on enemies/pets only; the PvP branch has no server death cascade, so it was
  left out of v1.
- [ ] **Bard song rework** — songs are half-built: they auto-pulse client-only (never re-broadcast),
  so the server applies a song's effect once on cast and nothing sustains it; heal songs do a raw
  `set_hp` (HP-bar bounce, no buff-window entry). Make them server-authoritative + weaving-aware +
  buff-window-visible. A real subsystem, not a fix. Design note: `docs/design/bard_song_rework.md`.
  **DECIDED 2026-10-20 (user) and BUILT the same day, pending the Oct 22 bump and the playtest**
  (`feat/server-speed`, server `6afcf6a`, client `e1be328`; `bard_songs_checklist.md`, 16 rows;
  the research in session note 2026-10-20 §2: P99's rules, a 3 s sing, a 6 s pulse, 12 to 18 s
  of linger, one song at a time, four songs the practical twist). Classic EQ's model: **a song
  takes 3 s to sing** (the song's `cast_time`, so the existing cast-time gate enforces it, which
  makes twisting a skill and an instant four-song cycle a forgery), **costs nothing** (user:
  "Please stick with this", clarified: EQ's were free, not cheap; mana stays the cost of the
  bard's real spells), and the **server pulses the one active song every 6 s**
  (`SONG_PULSE_SECS`), each pulse's effect **lingering 12 s** (`SONG_LINGER_SECS`, the low end
  of EQ's range, so four songs hold and a fifth drops) as the ordinary buffs, refreshed by name:
  the heal song is a heal-over-time of its per-pulse heal spread over the pulse (the Slice 0
  ask, buff-window visible, no bounce), speed, haste, mana regen and accuracy/crit go through
  the buffs the server had. A new song replaces the current one while the old one's effect
  lingers (twisting); re-singing the active song, the new `StopSong` intent (`/stopsong`, or
  re-clicking the song), any non-song cast and death end it; **movement never does** (the cast
  movement gate and the client's cancel-on-move both pass songs). Aria of Dismay pulses its
  slow on the bard's current target while it is a live mob in reach, skips a pulse out of
  reach and stops when the target dies or goes. **Every song scales with level** (user: "a
  level 1 character should not be as capable as a level 10 character"; EQ scaled each song by
  level, Selo's +20% at 5 to +65% at 50): a song runs at `SONG_SCALE_AT_LEARN` of its
  listed effect at the level the class learns it, climbing to the full effect at
  `SONG_FULL_AT_LEVEL` (50); the data carries the level-50 values; both knobs are mirrored in
  `bard_songs.gd`. **Selos' Melody alone carries EQ's Selo's curve** (user, the same day: "our
  speed spell should match the scaling of the EQ Selos'", after a first reading had put every
  song on it for an hour): a per-song `song_scale_at_learn` (0.3077, 20/65; 0 means the
  global 0.4) and `move_speed_mult` 1.65, so a level 1 bard runs +20% and a level 50 +65%,
  faster than Spirit of Wolf only from the 30s. **Poet's Mending and Wanderer's Chord were
  matched to their P99 counterparts the same day** (user: "go ahead with matching"): 11 a
  pulse at 50 (Hymn of Restoration's line, about 4 when learned at 4) and +10% haste
  (Anthem de Arms); Aria of Dismay (your 8%) and Anthem of the Hunt (no counterpart) on hold. **Mana Weave cut to P99's mana song** (user: "adjust ours to what the P99
  numbers are"): 6 mana per 6 s pulse (1.0 a second), down from 12 a second, twelve times
  EQ's; EQ gave it to the group and not the bard, so when group songs come, follow that. The
  other five checked against P99 and found at or under it (Selos' +35% ceiling vs EQ's +65%;
  Poet's 8 vs Hymn of Restoration's 13 at 60; Wanderer's +12% vs Anthem de Arms' +10%; Aria 8%
  vs Largo's 15 to 35%); three of them matched to EQ's later the same day, below. The client sends
  and shows: no local pulse online, the buff bar follows the server's snapshot through
  `BardSongs.apply_song_buffs` (scaled the same way), the spell lockstep check no longer
  excuses songs (zero drift, 158 client, 142 server). **Not built, flagged:** instruments and
  the singing skill; group-wide songs (ours are self-only); a PvP target under Aria (the song
  stops on one); a singing pose for peers. Tests: unit (the scale at the learn level, 25 and
  50; the pulse effects of Selos', Poet's and Mana Weave; every song a 3 s sing and free) and
  four integration (a forged instant release refused, the first pulse's 12 s linger, the
  refresh at 6 s, the stop and the effect running out 12 s after the last pulse, read off the
  clock; two songs twisted and both up, the active song re-sung stops it, a nuke ends it; a
  sing on the move through fifteen metres, and a level 1 bard's Selos' measured at 0.300 m a
  tick, 1.2x, where the flat data would give 1.65x), every one failing on the previous server; the
  GCD song test rewritten for the sing time; a headless probe for the client half.
  **Harness lessons:** the position channel clogs through a long wait and a later speed
  measurement reads the stale positions it kept (the heartbeating pumps drain it now), and a
  timing assertion reads the clock, not the windows' nominal lengths.
  **Open, 2026-11-13: a first sing of Selos' sped the bard up before the bar had filled**
  (user, on the 11-09 journal's song lines; §70 item 6 had read it as a re-sing inside the
  12 s linger, and the user says it was a first sing from cold). Read on both sides the same
  day: nothing applies a song before its release (the client spends no local effect on a song,
  the server starts and pulses it at the CastSpell after the 3 s cast-time gate, the only
  speed inputs on the client are the buff, the crouch and the encumbrance), so no mechanism is
  known. Three debug-log lines added to the client for the next Bard sitting (the bar's start
  with the speed multiplier at that moment, the release, and every speed buff applied with its
  name and multiplier): `debug.log` then says whether the speed arrived before or after the
  release. Instruction for the sitting: stand still, sing Selos' once from cold, and send
  `debug.log`.
- [ ] **Dwarf racial ability: Stone Skin** *(user idea 2026-10-19, instead of making Dwarves
  permanently stone; "go ahead with stone skin")*. Active: the skin turns to granite, a large
  cut to physical damage taken and no knockback, paid for by being rooted in place, on a long
  cooldown (starting knobs 50%, 10 s, 10 min). Shape follows Lineage II's Ultimate Defense (the
  user's comparison: huge defence, unable to move); EQ's Monk Stonestance and WoW's Stoneform
  are the nearer-but-costless cousins. Written up in `docs/design/race_stats.md` under Dwarf,
  with sources in the 2026-10-19 session note. **Open (user):** whether it also cuts magic
  damage. **Before it can be built:** no racial ability exists on the server yet (all of
  `race_stats.md`'s are design only; Troll regen is the one race perk that shipped), so Stone
  Skin is the first and needs a server-side home: a race-gated intent, a server cooldown, a
  self buff carrying the cut and the root, and the no-stacking rule with Guard and Dark Bond.
  **Exploit lens:** never a client-side effect, or a modified client gives any race a free
  damage cut; the server checks the race on every use.
- [ ] **Ranged attacks consume no ammo** *(user 2026-11-09, master H2.3: "Bow fires and does
  damage, currently does not consume ammo. I also dont think we have an arrow item to act as
  the ammo.")*. Verified: neither side has an ammo model (the server's swing path never reads
  one; the client has only the arrow effect), so the Hunter's Shortbow fires forever for free;
  the Arrow Bundle exists on both sides with nothing that consumes it. EQ: an ammo slot, one
  arrow a shot, no arrows no shot. Two shapes: an ammo slot on the paperdoll (a new equip slot
  on both sides) or the first Arrow Bundle in slot order consumed per shot, as food is eaten
  (no new slot). A design call; not a friends-build item, and not a dupe (a missing cost, not
  a mint). **DECIDED 2026-11-13 (user): an ammo slot**, EQ's shape: a new equip slot on the
  paperdoll on both sides (the slot tables in lockstep; the death strip, the corpse re-equip
  and the ledger cover it like any worn slot), one arrow taken from it per shot, no arrows no
  shot; the Arrow Bundle is the first ammo. Both sides and the paperdoll UI change, so it
  rides a zip and a redeploy: recommended for the bump after the door, not the Nov 19 zip (a
  new slot the friends would be the first to test). **Into the zip after all (user, the same
  day: "lets add it", the zip open until the 17th), BUILT AND EXPORTED 2026-11-13, pending the
  Monday redeploy and the pre-door check** (`pre_door_check_checklist.md` §9; server `d3cceef`,
  client `f5b8b24`, both on the deploy branches, PD_W0030; the zip
  `builds/ProjectDawn-alpha-f5b8b24.zip`, refused by the R720 until it runs `d3cceef`). *(Superseded the same evening: the 4 km zone merged on top, so the build to deploy and send is server `162c151` and `builds/ProjectDawn-alpha-68c3e13.zip`, and the boot line reads `terrain=400x400 cells of 10 m, floor 0, hash 35a3f1a15f4f`.)* `EquipSlot::Ammo` appended last (slot 9; the slot index
  rides the existing `EquipItem` bytes, so the protocol id is the only wire change, and the DLL
  moves with the server). An `ItemType::Ammo` / `ItemData.Type.AMMO` that fits the ammo slot
  alone, nothing else fitting it (`items::is_equippable_in_slot`, the client's slot picker);
  the Arrow Bundle is the first, its count the arrows (weight 0.1 and 1 copper per arrow, so a
  full bundle of twenty is 2.0 and 20 copper; the 06-12 weight ruling's "bundle of twenty" unit
  is superseded, noted in `item_weight_proposal.md`); Elara sells arrows and Hadrik the
  Hunter's Shortbow (no vendor sold a bow). The server takes one arrow from the slot on every
  bow shot (`tick/melee.rs::spend_arrow`, after the PvP gate so an unflagged target costs
  none, before the reach and the roll so a miss or an out-of-reach shot costs one: the arrow
  flies), fans the slot's delta and queues a `shoot` ledger row (delta -1); with the slot empty
  there is no shot and "You have no ammunition." (a bow skill is refused the same way before
  its stamina); a melee swing spends nothing. The death strip, the corpse re-equip and the
  persistence cover the slot as any worn one (`restore_worn` puts the arrows back in it). The
  client refuses a bow shot or a bow skill with an empty quiver before sending (the same line,
  at the swing cadence as the range line is), keeps the slot's count from the deltas
  (`Equipment.equipped_counts`), shows "Arrow Bundle (17)" on the paperdoll's new Ammo cell
  and the inspect window's tenth row. Tests: `ammo_fits_the_ammo_slot_alone`,
  `the_quiver_gives_one_arrow_a_shot_until_empty`, and the integration test
  `a_bow_shot_takes_an_arrow_and_an_empty_quiver_fires_nothing` (arrows refused for the main
  hand and a bow for the quiver, two arrows worn, a sword swing spending none, two shots each
  taking one with the second emptying the slot, a third shot refused with the line and no Hit
  or Miss, two `shoot` rows in the books), failing on the previous server at the first equip;
  `tools/probe_ammo_slot.gd` (16 checks). Rule I6 in `docs/reference/invariants.md`. **Not
  built, flagged:** arrows add no damage (EQ's did); no arrow is dropped on a miss to be picked
  up; the Fletcher's recipes still make the bundle as before; a crossbow or a thrown weapon has
  no ammo of its own.
  **Found 2026-12-30: the Hunter's Shortbow, the only bow in the game, could not be bought from Hadrik**,
  who has stocked it since 2026-11-13. The client's list looks an item up by its name and kept the
  apostrophe, so it found nothing and drew no row for it. Fixed (client `6279731`), and `probe_no_drop.gd`
  now asks that every row of every merchant is a real item. Rides the January 5 zip.
- [ ] **A weapon swap with no target keeps the old swing interval for one swing** *(found
  2026-11-09 in the journal: one `Attack rejected — swing-rate limit (too fast)` for a Druid at
  15:30:08 UTC, `weapon_delay=3.0 min_interval=2.65`, nineteen seconds after swapping the
  Trainee's Club (no `weapon_delay` in the data, so the 2.0 s default) for the Hunter's
  Shortbow with nothing targeted)*. `Combat._on_equipment_changed` returns before re-timing
  when `current_target` is null, and `_sync_auto_attack_timer` starts the timer with whatever
  `wait_time` the last swing left, so the first interval of the next fight is the old weapon's
  and the server drops the second swing. One honest arrow lost per such swap; a forged client
  gains nothing (the server's gate is the rule). Fix: refresh both intervals in
  `_sync_auto_attack_timer` before the timers start. Client only, a few lines; could ride the
  Wednesday zip. **BUILT 2026-11-09 (user: "go"), pending the next export and the pre-door
  check** (`pre_door_check_checklist.md` §8): the sync reads both intervals fresh before
  starting the timers, so every fight starts on the weapon worn now, and the equipment hook no
  longer needs a target to matter. `tools/probe_swing_retime.gd` (6 checks, 2 failing on the
  old code: a bow fight after a club fight started on the club's 2.0 s).
- [ ] **A mob whose only attacker was a pet walks home when the pet dies: should the owner
  be on its hate list?** *(user 2026-11-09, on the master's F9.7 row: "When a charmed mob
  vanishes and the player who charmed it hasnt engaged with the enemy, the enemy does not
  aggro the player when the charm wears off. Does this make sense?"; the event itself was
  the morning's dead-pet charm return, the Security entry, but the question stands on its
  own)*. Today a pet's hits are the pet's: a mob's threat map names the pet, the owner gets
  the kill credit and no hate, so a mob that fought only a pet turns on whoever else hit it
  when the pet dies or is dismissed, or walks home; a charmed pet's victim the same. An EQ
  pet pull works exactly because of it (send the pet, the mob follows it, you were never on
  its list), and the cost is a pet class that can farm with the pet alone at no risk to
  itself. The alternative is a token hate on the owner the moment their pet engages, so a
  mob whose pet-tank dies comes for the owner. A design call, after the door.
  **DECIDED 2026-11-09 (user: "The owner should receive hate token as you said. Go ahead.")
  and BUILT the same night, pending the redeploy and the pre-door check** (server `e358270`;
  `pre_door_check_checklist.md` §8). `PET_OWNER_HATE_TOKEN` (1.0, `world/mod.rs`, the point a
  miss adds for the swinger): the pet swing path puts the owner on the mob's threat map at
  the token when the pet's first hit lands, inserted once and never added to, so a mob whose
  only attacker was the pet turns on the owner when the pet dies (`next_hater_or_home`)
  instead of walking home, while anyone who fought it outranks the owner. Threat only: the
  damage ledger decides credit and already names the owner for the pet's hits, so XP, quest
  credit and faction hits are unchanged. A hidden or feigning owner stays off the list (their
  own hate was wiped), and only a world mob takes the token (a pet's own threat map steers
  nothing). Charmed pets go through the same path, so a charmed mob's victim comes for the
  charmer when the charm ends or the pet dies. The EQ pet pull is gone with it: send the
  pet at a mob and you are on its list. Test
  `a_mob_that_fought_only_a_pet_turns_on_the_owner_when_the_pet_dies` (a Necromancer 6 sends
  its skeleton at a 1 m-aggro mob that kills it in one hit; the mob then targets the owner
  and hits them), failing on the previous code at the EntityTarget. Server only, no export.
  **DEPLOYED 2026-11-10 14:56 UTC** (R720 boot line `build="e358270" dev_cmds=false`,
  nobody online at the stop, `saved=0 unsaved=0`, `ledger check mismatches=0` at the boot).
- [ ] **Creatures that find their way** *(user, 2026-12-24, on the limits of the open doors build:
  "Since EQ wasnt the most cutting edge npc intelligence, would you look into other games like WoW.
  Im not sure if there is any difference, but i would like if our mobs werent complete dipshits.")*.
  **RESEARCHED 2026-12-24: `docs/design/mob_navigation_research.md`, four calls waiting on the user
  (its section 9), nothing built.** Read in the games' own source: the servers that rebuild WoW
  (TrinityCore, AzerothCore) and EverQuest (EQEmu) all route creatures over a map of the walkable
  world made automatically from the world's geometry (Recast and Detour, the library inside Unity,
  Unreal and Godot), with a route search whose answer is a way, the nearest point, or none; WoW's
  answer to a target that cannot be reached is ours (evade: 5 s there, with health regeneration).
  Original EverQuest ran straight and cheated (through the wall, or summon); L2J still walks through
  the wall; Ragnarok drops the target. Today ours run straight at the target, follow a wall round
  small things and look for one doorway (`world/entity.rs`); they lack a route, spreading round a
  target, camp-mates helping (wolf packs only), running away and spells; they have the evade rule
  and, unlike the emulators, every step tested against the world. **Recommended: a route map made
  from our own ground, solids, standable tops, doors and water, made again with each obstacle
  export, server only (no zip), in place of the trail and of route points from the building
  generators** (the entry "Interiors and doors in Coldrun" has those two); a two-day trial on
  Coldrun first (the Rust port `rerecast` against a map flooded by our own step rule), then a design
  note. A few weeks, most of it proving rule C5 again on routes. **Calls (user):** (1) build it in
  place of the trail; (2) spreading round the target meanwhile (small, no change to difficulty);
  (3) camp-mates joining a fight and creatures running for help (both make camps harder, as in
  EverQuest and WoW); (4) left as they are unless said otherwise: the leash (ours follows a kiter
  anywhere), the shore (land creatures do not swim, the 12-01 decision), evade as the only answer to
  a perch (the other honest one is summon or snap, for named creatures and dungeons). Exploit lens:
  the map says where to aim, never where a creature may step, so a wrong map leaves a creature held
  and evading, never a free kill; nothing a client sends reaches it; the route search needs a budget
  so nobody can make a camp plan again every tick.
  **ALL FOUR ANSWERED 2026-12-28 (user): "1. Build the route map 2. go ahead 3. Some mobs are social
  and help eachother, and others dont. this will be a case-by-case basis. Undead and animals arent
  typically social, but humanoids and intelligent creatures assist eachother. This all happens
  within a particular range also. 4. Understood. i like your idea."** Work is on the side branch
  `feat/mob-navigation` in both repos (worktrees `F:\Projects\server-nav` and
  `F:\Projects\Project_Dawn-nav`); making room was merged from it the same day (below), the rest
  is local; session note `session_2026_12_28_making_room_and_route_trial.md`.
  **(2) Creatures make room: BUILT 2026-12-28; merged and pushed the same day (below), pending
  the R720 redeploy and the playtest** (server only: no wire change, no migration, no zip; server
  `c7bed94`; `making_room_checklist.md`, 35 rows; rule C7 in
  `docs/reference/invariants.md`). Creatures striking at one target stand round it: one that stands
  on the place of a creature that was there first walks a few paces round to a free place and
  fights on (`world/entity/spread.rs`; about ten fit, the rest stand as before). Only a creature
  that is striking moves, its swings come when they would have, every step is one its own feet
  take and take back, a place is one it sees and walks at its target from and goes on striking
  from while they jump (and so is every step of the way there), the first there keeps its place,
  nothing of rule C5's state is touched, and a tick's cost is bounded. Its own soak
  (`world/fuzzing/ring.rs`, fuzz target `mob_ring`; 400 rings in every `cargo test`, 20,000 on
  request) and six reviews by read-only agents. What they and the soak found, each fixed with a
  test that fails without the fix: a creature on the widest ring pulled in and out by a jump on
  the spot; a step from under a low slab's edge that its feet would not take back; on a hillside,
  a walk that led below its target, where a jump ended it and drew the creature a pace in; a walk
  that went on after its target shuffled aside and ended where a jump took the creature out of
  its attack; and, a fault of the fix before it and no gain for a player, places up a stair
  never taken. On the final code: 60 unit tests, the daily soak, 20,000 rings (14,429 played,
  31.4 million ticks, no rule broken), 102 rules broken one at a time in a copy and each caught by
  a test, one test with real clients, the whole server suite (1,168 tests, none failed), clippy
  and fmt clean, and the fuzz target built for the first time and run for fifty minutes in two
  runs (no crash). The route trial is its own commit (`55fdaa2`), so this can merge without it.
  **Flagged, the user's to judge after play:** about ten fit round one
  target; a creature at the very edge of its reach still steps in after somebody who backs off a
  pace and then jumps (the attack's own rule, older than this); creatures that fight from a
  doorway stand as they came; round somebody more than about 0.6 m above them they make no room;
  a slow creature whose nearer places all turn out to be ones it cannot walk to (round a post,
  under a platform) can stay where it is (a look that went on where the last one stopped would
  mend it; not built).
  **(1) The route map: TRIED AND DESIGNED 2026-12-28, not built:
  `docs/design/mob_navigation.md`, its calls answered the same day (below).** A trial on Coldrun
  (`world/entity/route_trial.rs`, test code) flooded the town by a creature's own step on a 0.2 m
  lattice and cut the flood into blocks: 616 of 619 named spots reached, 13,143 blocks, a search
  across the town under half a millisecond, routes of about twenty points once straightened, 598 to
  615 of 616 walked to the end by a creature's own feet. The design: the map is blocks and their
  ways out, made by a tool beside the obstacle export and refused when stale; a creature asks for a
  route only when its feet are held, and every step stays its own; **a creature on a route is held
  (one second of blows, then none until it swings) and does not give up while it gets nearer along
  the route; a route never takes it further from its target than its leash** (both decided
  2026-12-28: yes); four slices, about three to four weeks, server only. Not run: the Recast port
  (`rerecast` has no tiles and no path queries of its own). Not measured: the whole zone.
  **(3) Creatures that help each other: the table of every creature in the design note's section
  6 APPROVED 2026-12-28 as proposed; built the same night on the side branch (below).** Gnoll
  Raiders, Gnoll Brutes (and Greth) and
  Bandit Scouts help their own faction from 15 m when they see the fight; undead and animals do
  not; wolf packs as today. **(4) As they are:** the leash, the shore, evade.
  **MAKING ROOM MERGED AND PUSHED 2026-12-28 (user: "yes to all three, go ahead and merge and
  push"), pending the R720 redeploy and the playtest.** The server's deploy branch fast-forwarded
  to `c7bed94` and pushed by name (the route trial, `55fdaa2`, stays on the side branch). On the
  deploy checkout: fmt clean, clippy clean with and without the fuzzing feature, the whole server
  suite (1,168 tests, none failed), and the client's `check_invariants.gd` against it (47 rules,
  554 names, every rule held). Rehearsed on a copy of the dev database with the deploy checkout's
  release binary: `build="c7bed94" min_client=0.12.0 dev_cmds=false roamers=on`, the terrain and
  obstacle lines as on `d6296e2`, `vehicle table kinds=5`, `ledger check mismatches=0`, still up
  ten seconds later. Server only: no zip, no wire change, no migration, no SQL; the `4aa36ce` zip
  keeps working and the minimum client is unchanged (0.12.0). The R720's boot line must read
  `build="c7bed94" min_client=0.12.0 dev_cmds=false roamers=on`, the terrain and obstacle lines
  unchanged (`hash a45ef5341205`; `57941 prisms (46512 walk, 48330 sight, 275 doors), hash
  db4793308c8d`), `vehicle table kinds=5`, `ledger check mismatches=0`.
  **Of the 62 must-play rows it changes one expectation, the boot line's `build=`;** it touches no
  other (a creature alone on its target never moves, and no row asks for two creatures striking one
  player at once), and part 4 is where a fault of it would show; the sheet says so under "Landed
  since the cut". `making_room_checklist.md` waits until after the door with the other sheets.
  **The three calls DECIDED the same day (user: "yes to all three"):** a creature on a route is
  held (one second of blows, then none until it has arrived and swung) and does not give up while
  it gets nearer along its route; a route never takes it further from its target than its leash;
  who helps whom, as proposed. **Next, on `feat/mob-navigation`:** creatures that help each other
  (the design's slice S), then the map (slice 1: the tool, the file, the loader, the boot line; no
  creature uses it yet); each slice waits for the user's word before it is merged or deployed.
  **Left:** the user's redeploy; `feat/public-hosting` takes the deploy branch in again (its
  convention).
  **(3) CREATURES THAT HELP THEIR OWN KIND BUILT 2026-12-28 (night) on `feat/mob-navigation` in
  both repos, local, pending the user's word to merge, then the redeploy and the playtest**
  (server `2aeb9d7` in `F:\Projects\server-nav`, the records in `F:\Projects\Project_Dawn-nav`;
  server only: no wire change, no migration, no zip; `creatures_help_checklist.md`; rule C8 in
  `docs/reference/invariants.md`; the design's section 6; the session note's section 6). A
  creature's table line may carry `assist`, a range in metres; without one it helps nobody. Gnoll
  Raiders, Gnoll Brutes (Greth too) and Bandit Scouts help from 15 m; nothing undead and no animal
  does; wolf packs are as they were. An idle creature with a range takes up the fight of a creature
  of its own faction within that range that is after somebody and is not evading, when it sees
  that creature or the one it is after, and that one may be noticed and stands inside nine tenths
  of the helper's own leash (`world/entity/assist.rs`). **Helping is noticing: a target and no
  hate.** The first build gave a helper the wolf packs' token of hate, and the first review found
  what that costs: somebody a camp had merely come for stayed "hunted" (refused every vehicle)
  while another player kept a helper busy, and paid in standing when it died, for a kill they had
  no part in. A creature that evades is no fight to take up, so a perch gathers no camp. A tick
  weighs at most 4,096 fights and asks at most 128 sights; the zone's own eleven helpers need 73
  and 88 at the most. A GM's dev spawn helps as its camp does. A key nobody reads in either zone
  table is refused, and the roam table is read at boot with the animals on or off (it was first
  read by a GM's dev spawn in the middle of play when they were off). **Two reviews by read-only
  agents** (sixteen in all; 23 and 27 findings, each checked in the source before anything was
  changed; the second found no way to use the rule). Tests: 14 unit tests of the rule, the tables'
  and the boot's, six with real clients; 61 rules broken one at a time in a copy, each caught; on
  the final code fmt, clippy with and without the fuzzing feature, the whole server suite (1,194
  tests, none failed) and all 35 client checks against it. **Exploit lens:** nothing a client
  sends reaches it; a hidden or feigning player is not found through a fight; a creature that
  cannot reach its target recruits nobody; a helper is, field for field, a creature that noticed
  its target itself, so rule C5 holds it as it holds any. **Limits, the user's to judge after
  play:** a pull from full spell reach takes only the creature struck and its kind within about
  31 m of the puller (the leash, which answer 4 kept); under somebody on a perch a camp stirs and
  settles, again and again while they stay in sight; a creature on its way round a wall or to a
  door is not helped on the way (to be weighed again with routes); in the camps the rule can
  seldom be told from a creature's own sight (a Raider sees 14 m and helps from 15 m), so most of
  the sheet's rows are GM rows. **Flagged then, mended 2026-12-30: wolf packs still wrote the token of hate**
  (the wildlife design's call of 2026-11-16, live): somebody a pack came for stays on a packmate's
  list, hunted and answering in standing, while another player keeps that wolf busy. One line
  mends it; the user's to say. **Of the 62 must-play rows it touches none** (no row has a camp of
  gnolls or bandits; the door row spawns one Gnoll Raider and one wolf, which are not of one
  kind). **Next on the side branch:** the map (slice 1).
  **(1) THE ROUTE MAP, SLICE 1 (the tool, the file, the server holding it) BUILT 2026-12-28 and
  12-29 on `feat/mob-navigation` in both repos, local, pending the user's word to merge** (server
  `1801c2d` in `F:\Projects\server-nav`; server only: no wire change, no migration, no zip; rule
  C9 in `docs/reference/invariants.md`; the design's sections 3.1 and 3.2; session note
  `session_2026_12_29_route_map_slice1.md`). **No creature reads the map yet** (that is slice 2),
  so nothing in play changes. The map is every place a creature's own feet stand at on a 0.2 m
  lattice, flooded from where animals may be put by the feet's own steps and down the cliffs those
  steps lead onto, cut into blocks with the ways out between them: 476,143 blocks, 1,760,024 ways
  out, 206 million places. `make_routes` (a binary beside the server) makes it in about two
  minutes on every core, walks every place and step of it again in two more, and writes no file
  whose walk found a fault. `data/routes.bin` (7.8 MB) is committed and compiled in like the
  obstacle file, so the redeploy does not change; a stale or broken file never stops a boot (the
  boot line says `routes=none (why)`), and a test fails until the map is made again. Boot line:
  `routes=476143 blocks, 1760024 ways out, 2262 tiles, hash 7a2a547bea12`. **After any change to
  the ground, the scenery or the water:** the obstacle export, then `cargo run --release -p
  projectdawn-server --bin make_routes -- --out crates/projectdawn-server/data/routes.bin`, and
  the file committed (the repository grows by its 8 MB each time; `docs/reference/commands.md`).
  **Five reviews by read-only agents** (9, 5, 3, 10 and 6 of them; 27, 26, 19, 26 and 13
  findings, each read in the source before anything was changed; none a way to cheat, since
  nothing reads the map). The first version kept the flood inside a bound read off the ground's
  triangles; the third read found the bound wrong both ways, and with it corrected the mountains
  came into the map (590,570 blocks, inside a bound that took in 91% of the plate) and the tool's
  own walk refused to write it (545,700 faults). The making now goes down a cliff by the
  creature's own steps and nowhere its feet do not go. A proof on the zone caught 28 of Coldrun's
  rooms, in four buildings, cut off at their own doorsteps (a step that ends a hair beside a kerb
  has come to the kerb); the fourth read found stray places under furniture, the fifth two
  knife-edge rules the zone does not meet and six rules no test held; each mended with a test.
  **A sixth pass, four agents, checked what was written against the code and the saved outputs:**
  thirty corrections to these records, and one more number named in the file's fingerprint (the
  map made again for it is the same map). **On the final code:** 81 route tests, the
  whole server suite (1,276 tests, none failed), clippy with and without the fuzzing feature,
  rustfmt, all 36 client checks against it, the boot rehearsed on a copy of the dev database
  (`ledger check mismatches=0`), the tool's refusals by hand, the same map under Linux (the host's
  system: the Windows file walked there with no fault, and made again there to the same bytes),
  and planted faults: 203 rules of the making, the map, the walks, the file and the tool's walk,
  each broken alone in a copy of the final code and the route tests run: 198 caught by a test, 5
  passing as expected because the same is asked again elsewhere, none missed; and 23 of the file
  reader's own refusals, which no list had planted: 23 caught (one more is left unplanted on
  purpose: without it the reader asks the machine for 86 GB). The list before, run whole twice, had
  still missed four (a hole in the tests, a check hidden behind another, a condition that did
  nothing, a second lock); the design's 3.2 has each.
  **Limits, said plainly** (the design's 3.1): no way out leads down a cliff or off a solid more
  than a step high (a route goes round); ground that only a slanting walk across a cliff comes to
  is not in the map (none known in the zone, none searched for); 616 of Coldrun's 619 named rooms
  are joined to the arrival point (two kitchen spots lie behind a table with less than a lattice
  step of room beside it); 7,045 blocks are patches cut off by rocks, cliffs or water, and scraps
  indoors; the map is the zone with every door open. **Found on the way, older than the map: a crack 5 cm wide under
  the Watch house's door upstairs** (its outside stair stands 8 cm off the wall): the third room,
  and the one door of the 275 with no block. Read in the feet's code, not tried in play: a
  creature running in there can be refused the step and stand held (it evades, rule C5, so
  nothing is killed from the barracks). Closing it means the town built again, with a zip and a
  redeploy: it waits for the next change to the town. **Exploit lens:** nothing a client sends
  reaches the map and nothing reads it; when slice 2 does, the map says where to aim and every
  step stays the creature's own. **Of the 62 must-play rows it touches one, when merged: the
  boot line gains `routes=...`.**
  **Slice 2, chasing by route: BUILT 2026-12-29 on `feat/mob-navigation` in both repos, local, pending
  the user's word to merge, the redeploy and the playtest** (server only: no wire change, no
  migration, no zip; server `17cc839`; `creatures_find_their_way_checklist.md`, 25 rows, after the
  door; the design's section 4.5; rule C10; session note `session_2026_12_29_chasing_by_route.md`). A
  creature whose own walk does not get it to whoever it is after asks the map for a way and walks it by
  its own feet: round a fence, in by a door, up the stair, never further from them than nine tenths of
  its leash. On its way it is held (rule C5): what is left of one second of blows, then none, from
  anybody, until it has come and swung. **Mine to have decided, the user's to overrule:** after eight
  seconds in all of walking its routes it is at full health again (`route::HEALS_AFTER`), or hopping a
  fence would rest the player and not the creature. On the zone's open country nearly nothing changes
  (a route in 22 of 4,000 chases); in Coldrun creatures follow into houses. It makes a chase through
  the town cheaper for the server, not dearer (the design has the figures).
  **Four holes of the older chase found by its soak, ALL FOUR LIVE ON THE R720 until this branch (or
  the four mends taken ahead of it) ships**, each shown on the deployed code (`d6296e2`) by its test
  and mended here (rule C5): (1) a creature on a bridge, a pier or an upper floor whose target walks to
  and fro underneath is open for good to a second player's blows; (2) a door opened for a moment and
  shut again is worth two seconds of blows at an animal outside, each time; (3) the same when a snare
  lands or wears off at the right spot; (4) a root or a stun counts toward the second of running free
  that gives everybody a new second of blows. None makes or loses an item; the first is a way to kill
  at no risk, for two players and a creature that has walked onto a bridge.
  **SLICES S, 1 AND 2 MERGED AND PUSHED 2026-12-30 (user, asked whether to merge the side branch,
  creatures helping their own kind, the route map, chasing by route and the four mends, into both
  deploy branches and push: "Go ahead. ill wait to redeploy."), pending the R720 redeploy and the
  playtest.** The server's deploy branch fast-forwarded from `c7bed94` to `17cc839`; the client's
  took the records and two reminder lines in the export tools (no zip: `4aa36ce` keeps working, and
  the minimum client is unchanged, 0.12.0). No wire change, no migration, no SQL. **One redeploy
  carries these, making room and the four mended holes.** The boot line must read `build="17cc839"
  min_client=0.12.0 dev_cmds=false roamers=on`, the terrain and obstacle lines unchanged
  (`a45ef5341205`, `db4793308c8d`), `routes=476143 blocks, 1760024 ways out, 2262 tiles, hash
  7a2a547bea12` (not `routes=none`), `vehicle table kinds=5`, `ledger check mismatches=0`.
  **Of the 62 must-play rows it changes three:** the boot line, and two of part 4 (a creature on its
  way round shows "evading" until it has come and swung, and somebody on the lip of a cliff may be
  come round to where a way leads up); the sheet says so in each. **Left:** the user's redeploy; the
  user's answers on healing after eight seconds of walking round, on bystanders, and on the wolf
  packs' token of hate; `feat/public-hosting` takes the deploy branch in again (planner b20); slice 3
  (walking home and pets by route), after the door.
  **DEPLOYED 2026-12-31 01:47 UTC** (December 30, evening; R720 boot line `build="17cc839"
  min_client=0.12.0 dev_cmds=false roamers=on`, terrain `a45ef5341205`, obstacles `57941 prisms (46512
  walk, 48330 sight, 275 doors), hash db4793308c8d`, `routes=476143 blocks, 1760024 ways out, 2262
  tiles, hash 7a2a547bea12`, `vehicle table kinds=5`, seven corpses loaded, nobody online at the stop,
  `saved=0 unsaved=0`, `ledger check mismatches=0`). Making room, creatures that help their own kind,
  chasing by route and the four mended holes are live; the host had run `d6296e2` since December 28.
  The zip to send is still `4aa36ce`. The three sheets are runnable (after the door).
  **The three calls answered 2026-12-30** (the user, after asking how other games do it, the
  comparison in `mob_navigation_research.md` section 11: "keep the first two and fix the wolves"):
  a creature is whole again after eight seconds of walking round, and nobody, bystanders included,
  can hurt it on its way after the first second; both stay. **The wolf packs' token of hate is
  gone, MERGED AND PUSHED the same evening, pending the next R720 redeploy** (server `f0cc895`, one
  commit on `17cc839`; server only: no zip, no wire change, no migration): a wolf joins its pack's
  fight as gnolls and bandits help theirs, with a target and no hate, so a wolf somebody else is
  fighting no longer has whoever its pack first came for refused a vehicle. (What its death cost them
  in standing was with Wildlife, which nothing reads.) Test
  `whoever_a_pack_came_for_answers_for_no_wolf_they_never_touched` (fails with the token put back);
  1,328 server tests, the boot rehearsed. No hurry: it can wait for the next redeploy, whose boot
  line then reads `build="f0cc895"` with every other field as now. No must-play row changes but that
  `build=`.
- [ ] **Two-handed damage arc (cleave)** — large 2H weapons (axes/polearms) hit multiple
  enemies in a frontal cone on auto-attack, giving 2H its own identity vs. dual-wield.
  Per-weapon opt-in flag (not all 2H), narrow cone + secondary-target damage/cap so it
  doesn't trivialize multi-pulls; needs server-side resolution like spell AOE. Design note:
  `docs/design/two_handed_cleave.md`.
- [ ] **Seated-combat penalties (EQ-style)** *(follow-ups the attack-while-seated fix surfaced;
  that fix — a swing stands the attacker, and the seated regen bonus is suppressed in combat —
  shipped + playtested 2026-07-20, server `3bb9b6d` / client `9303682`)*: (a) a seated player should
  take **bonus damage** and be a **bonus crit target** (higher crit chance + crit damage against
  them); (b) **taking damage should stand you up** (another stand trigger, alongside movement +
  attacking). Both EQ-authentic; neither is in the shipped fix.
  **Researched 2026-10-14, and the rule is exactly what the sources keep:** the Project 1999
  wiki (Decoy's Enchanter Notebook) says an enemy hitting a sitting player always hits for the
  maximum it can, taking damage while sitting forces you to stand, and that stand closes an open
  spellbook; EQEmu's `attack.cpp` has both halves (a seated client is always hit, and the damage
  table returns its top entry). Not a separate crit bonus: the "bonus damage" of (a) is the max
  roll with no mitigation. **DECIDED 2026-10-14 (user): "Both halves, the P99 rule... Changes
  the med game for casters: sitting near a mob is now dangerous, as in EQ."**
  **BUILT 2026-10-14, pending the redeploy, the export and the playtest** (server `d4f6b47`, client
  `2495276`; `seated_combat_checklist.md`, 16 rows; the server half works on the client testers
  hold, the body standing on a hit needs the export). The damage half is `combat::mitigated`
  (one home: the mob swing and the PvP swing both call it; a seated target gets no armor off)
  and `combat::calc_swing_max` (the top of the attacker's band for a seated PvP target; the
  crit roll stays, a crit being luck on top of the roll; a mob's swing is flat, so its max is
  the amount). The stand half is one line in `PerConnection::note_damage_taken`, which every
  player-damage site already calls (melee, spells, DoT ticks, damage shields), so the seated
  regen rate, `/camp` and the seated rule all end with the first hit. Nothing on the wire
  carries the flag, so the client stands its own body on the Hit it receives, never on a
  zero-damage one. Tests: unit (the band max, the offhand, the mitigation table, the stand) and
  an integration test where a seated player is hit by bare fists for exactly 4 + STR/5, a
  `/camp` straight after is refused (the one intent that needs the server's own seated flag)
  and the same `/camp` after sitting again is accepted; it fails on the previous code at the
  camp assertion. Headless probe for the client half. Full suite green (275 unit, 97
  integration). **Exploit lens:** both rules key on the server's own seated flag, which the
  client can only set through the Sit intent, so a client that lies about standing simply
  forgoes the seated regen; a client that ignores the stand keeps drawing itself seated but is
  standing to the server and gets no seated regen and no seated rule.
  **Server half DEPLOYED 2026-10-19** (R720 boot line `build="33c7e28" dev_cmds=false`, no
  migration); `seated_combat_checklist.md` §1 and §2 are runnable now on the 10-13
  export; the body standing on a hit (§3) waits for the Oct 22 export.
- [x] **Named mobs lost enrage + guaranteed drops** — **DONE + playtested 2026-08-21**
  (server `393cc64`, `named_mobs_checklist.md`). What exists is in systems_overview → Combat.
  **They were never placed in the world**, which the old wording missed: no scene or spawner ever
  set `named_mob_id`, so even offline the only way to meet one was the Test Panel. Now server-side
  via `named.rs` + `named_mobs.toml`, with three hooks each chosen as the single place that covers
  every case: scaling in `Entity::from_spawn`, enrage from the once-per-tick AI sweep (enemy HP is
  cut in six places with no shared helper), and loot folded into `roll_for_mob`, which all three
  kill paths already call. `DevSpawnMob` recovers the id from the name the client already sends, so
  the Test Panel spawns a real one with no wire change.
  **The log confirms every number:** `max_hp=175.0` (50 x 3.5, scaled once — 612 would be double),
  `raw_amount=9` calm (5 x 1.8), `named mob enraged` at 27/175 = 15.4%, then `raw_amount=13`
  (9 x 1.4). Ordinary mobs untouched. Still open by design: nothing places one in the world (a
  one-line camp tag, but which camp is content). `xp_mult` was REMOVED 2026-10-13 (user decision):
  a named kill pays by its level alone, as in EQ.
- [ ] **Heal magnitude client/server drift** *(deferred 2026-06-22 when the heal-bar bounce was
  fixed; still the case per the launcher-gaps memory; audit 2026-09-29)*. The server applies a
  flat `heal_amount` while the client's spell data adds `WIS*0.3 * effectiveness`, and at least
  one spell disagrees by rank (server "Mending Rk. II" 38 vs client "Mending" 25). Displayed
  heals are the server's number now, so nothing is wrong on screen, but the formulas need one
  owner: port the WIS term server-side or delete it client-side, and make `spells.toml` and
  `spell_definitions.gd` agree per rank. Also gate consumable-heal prediction the same way the
  self-heal gate works (masked today only because food heals are 0).
  **DECIDED 2026-10-19 (user): the WIS bonus moves to the server**, with the standing rule
  "Events happening on the client are a no-go." Re-read the same day: the rank mismatch is
  stale (both sides carry "Mending" 25 and "Mending Rk. II" 38), and the drift is wider than
  heals: nukes add `INT x 0.5` on the client only, and the casting-skill multipliers too. Fix 3
  of the client-authority audit (Security, "Client-decided outcomes").
- [ ] **EQ parity: the inflation pass** *(user, 2026-10-20, after the Bard song pass found Mana
  Weave at twelve times P99's: "A lot of our spells, skills, effects, etc are pretty over
  inflated"; baseline P99, scope and format settled the same day; **research DONE 2026-10-20,
  `docs/design/eq_parity_audit.md`, nothing built, the user's calls pending on §8**)*. Every
  server spell (142), the 16 client-only ones, the 32 active skills, the mobs, the weapons, the
  player pools, regen and XP set against their P99 counterparts (PQDI's class lists for the
  level-scaled spell figures, the P99 wiki and forums for mobs and weapons, EQEmu's source for
  the pool and skill formulas), as ratios at the same level. **The finding: the inflation is on
  the player's side at levels 1 to 10 and almost nowhere else.** Player pools at level 1 are 5
  to 10x EQ's (a Human Warrior 200 HP against 32; a Wizard 210 mana against 22) while the
  per-level gains are EQ's, so level 50 lands in line for melee and priests (casters' HP under);
  level 1 to 10 nukes and heals are 4 to 6x (Smite 35 against Strike 7; Healing Light 60 against
  Minor Healing 10; Ice Spear 50 against Frost Bolt 5 to 7) and in line from 12 to 20 (Meteor
  130 against Force Shock 171); the regeneration buffs are 6 to 12x and 12 to 33 levels early
  (Clarity 8 mana a second at 14 against 4 a tick at 29; Regrowth 5 HP a second at 1 against
  Regeneration 5 a tick at 34); Haste 50% against 30%. **Already EQ's:** mob damage per hit (the
  2 x level + 2 rule to the point), the HP and mana regen tables, the XP curve, the weapon bands,
  the stat buffs, shields, absorbs, roots, mez, snare and speed; mob hit points sit 1.5 to 3x
  above at levels 1 to 6. **Recommendations, worst first (§8, the user's calls):** (1) EQ's pool
  formula outright (`5 + level x factor / 10 + STA x level x factor / 3000`, mana `22.5 x
  level`), the one change that fixes the feel of level 1 to 10 by itself; (2) the level 1 to 10
  spells reshaped to EQ's lines per the class tables, the 12+ spells left alone; (3) the regen
  buffs to P99's per-tick figures and levels; (4) Haste to 30%; (5) low-level mob HP toward
  P99's, after the pools move; (6) leave alone everything already EQ's and the user's own calls
  (Slow and Torpor under EQ, Aria 8%, conjured food x10, the 25/50/75 res tiers, the spell
  formula "for now"); (7) a second pass on mana costs and cast times (not in PQDI's lists) and
  mid-level mob HP if wanted. All data edits on both sides, held by the lockstep checks; no new
  knobs. Planner row d9.
  **DECIDED 2026-10-20 (user): "yes to all"** five, then three calls on the spell formula when
  the build plan was laid out: the INT and WIS bonuses go ("If the INT and WIS bonus is not P99
  accurate, then we can discard it"), the casting skills follow P99's rules (where they never
  scaled an effect but decided whether a cast FIZZLED), and the INT spell crit stays ("even
  though its not classic"). **BUILT 2026-10-20, pending the Oct 22 bump and the playtest**
  (`feat/server-speed` in both repos, server `0b60460`, client `92c1442`;
  `eq_parity_checklist.md`, 36 rows; the audit's §9 has every number). (1) EQ's pool formula
  on both sides (`char_data::base_hp` / `base_mana` / `hp_level_factor`, mirrored in
  `CharacterData`; EQEmu's integer arithmetic so the sheet shows the server's number; our
  CON, INT and WIS in EQ's stats' place; a Human Warrior 28 HP at 1 and 1,886 at 50, a Wizard
  17 HP and 17 mana; the pure melee keep a token 20 mana; the per-level HP and mana gains are
  gone from both gain tables and a level change recomputes, up and down; existing characters
  recompute at login with current values clamped). (2) The level 1 to 10 spells at EQ's
  numbers AND EQ's mana costs: the costs were the audit's "second pass", but the first test
  run showed that with 16 mana at level 1 and 15-to-35-mana spells nobody could cast, so each
  changed spell took its PQDI counterpart's cost (Strike 12, Minor Healing 10, Burst of Flame
  7, Fire Bolt 40, about one mana a point); Rune and Bind Affinity to 10 for the same reason.
  (3) The regen buffs at P99's rates, levels, durations and costs (Breeze 16, 2 a tick for 27
  min at 35; Clarity 29, 4 a tick at 75; Regrowth 34, 5 a tick for 20.5 min at 100, Rk. II 44
  at 200; Haste 30% for 11 min at 80; Lich Form at 4 a tick; Healing Wave's HoT dropped),
  because a 2-a-tick Breeze over the old 30 s would have been a net loss. (4) The mobs at
  levels 1 to 9 toward P99's (16 at 1, 80 at 6, 160 at 9), the pet curve with them. (5)
  `spell_power::empower` and the client's three terms deleted; a spell does its listed
  number; the crit stays. (6) **Fizzles**: EQEmu's `CheckFizzle` as `cast_gate::fizzle_chance`
  (par `5 x spell level - 10`, at most 235, plus the level, against skill plus level; a Bard's
  CHA against 110; base 10%, clamped 1 to 95), rolled by the server at a timed cast's
  CastStart and an instant cast's CastSpell, after the target checks and before the mana: a
  fizzle answers "Your spell fizzles!" (the client prints EQ's line as is), burns a quarter of
  the mana (EQEmu's rule; classic charged for a fizzle too, "reduced and capped" in June 1999
  per P99's patch notes), starts the gem's refresh (the global cooldown; P99's pages list a
  2.25 s "fizzle time") and trains nothing; songs never fizzle (no singing skill yet).
  **`Config::fizzles`**, always on for a running server with no env var, exists only so the
  integration harness can turn the roll off (a 10% coin flip on every single-cast test) and
  back on for the one test about it. **Exploit lens:** every roll and every number is the
  server's; a forged CastStart that fizzles costs the forger mana and the refresh; a client
  that skips CastStart fails the cast-time gate as before. Tests: unit (the pools at both
  ends against EQEmu's formula, the fizzle formula at par, under, over, the stat term, the
  Bard, both clamps, the quarter mana; the pet curve anchors) and integration (`a_heal_is_its_
  listed_number`, the DoT test on the new numbers, `a_cast_can_fizzle_on_a_low_casting_skill`:
  a level 16 Magician with no evocation fizzles Fireball Rk. III at its start, loses 10.5 of
  42, is refused inside the refresh, and fizzles the instant Frost Bolt Rk. III from its
  CastSpell); every test that pinned an old number moved (310 unit, 129 integration green);
  the client probe (the formula's anchors, a level 1 to 5 to 3 round trip through
  `apply_server_level`) and the spell lockstep check (zero drift, 142 shared). **Flagged, not
  built:** cast times (most level 1 nukes are instant; EQ's took 1.1 to 1.8 s); mid-level mob
  HP; Lich Form's hit point drain (EQ's lich line paid HP for the mana; ours is a free Breeze
  at 20); a fizzle's line to bystanders; per-spell `base_difficulty`.
  **Three integration tests this pass made timing-dependent, FIXED 2026-10-23** (server
  `b25a19d`; the suite then ran 134 of 134 six full runs in a row). (1)
  `pet_pulls_aggro_via_threat_reaggro` failed every time: the camp's Decrepit Skeleton has
  16 HP now and the pet killed it before its threat could pass the owner's; the test fights its
  own 500 HP dev spawn and still fails with the 1.3x switch rule broken. (2)
  `owner_keeps_seeing_a_pet_parked_two_cells_away` failed about one full run in four: the
  owner's walk ended 7.4 m from a Cave Bat, a level 6 Necromancer can now die to it, and a
  dead owner leaves the AI's target list so the pet stood still; the walk moved to a row clear
  of every camp. (3) `a_cast_can_fizzle_on_a_low_casting_skill` read the regen fan's
  full-mana update instead of the fizzle's when one landed first; it reads the update after
  the fizzle line. All three were test faults; the server was right.
  **A fizzle now keeps the gems greyed, BUILT 2026-10-27, PLAYTESTED 2026-10-29**
  (client `spells.gd` / `remote_player_manager.gd`; `equip_gates_and_fizzle_checklist.md`, the
  FIZZLE rows: six Smite fizzles each greyed every gem; the re-click met the client's own "You
  cannot cast again yet." and sent nothing, which the user keeps as is; a refused cast greyed
  nothing; no server cooldown refusal in the journal. The timed-cast row is `[-]`: the server
  fizzled Healing Light at its CastStart twice, `burned=2.5`, but the player never sees a cast
  bar of their own, a HUD layout finding filed under the UI layout entry).
  Found in the 2026-10-27 journal: `CastSpell fizzled ... Smite` at 20:48:09.757, then
  `rejected — inside the global cooldown remaining_ms=200` at 20:48:11.557. The server starts
  the gem's refresh on a fizzle, but the client treated the fizzle line as a refusal and
  CLEARED its global cooldown, so the gems never greyed and the next click met the server's
  "You cannot cast again yet.". `Spells.on_server_fizzle` keeps (an instant cast) or starts (a
  timed one, fizzled at its CastStart) the 2.25 s cooldown, drops the spell's own (the server
  stamps none on a fizzle) and cancels a running bar with its mana back for the ManaUpdate to
  settle; an ordinary refusal still clears everything. `tools/probe_fizzle_cooldown.gd` (7
  checks, 2 failing on the old code).
- [ ] **Regen model and race trade-off follow-ups** *(`regen_model.md` §Deferred + §Open tuning,
  `race_xp_regen_tradeoffs_plan.md` slices 1 and 3; audit 2026-09-29 confirmed no race XP
  multiplier exists in `progression.rs`)*. Open: the pool-size formulas (STA to max HP, the
  `((80 x level)/425) x WIS/INT` mana equation) as their own task; Feign Death posture regen
  (needs an FD state); more fast-regen races beyond Troll; the Meditate cap formula and
  training rate; whether stamina gets a sitting bonus; low-level HP regen feel (1-2 per 6 s).
  Race plan slice 1 (per-race XP rate multiplier applied before the group split, shown in
  character creation) and slice 3 (the other perks, e.g. Ogre stun immunity once CC exists)
  were never built; only slice 2 (Troll regen) shipped.
- [x] **Dual wield as an unlockable passive** — **DONE + playtested 2026-10-29**
  (`equip_gates_and_fizzle_checklist.md`, the DW rows: a Cleric's club refused at the off-hand
  slot and a second club swapping the main hand only; a Warrior refused below 15, then worn
  with both hands swinging after the Level Up to 15; a Monk 1's off hand taking a club; no
  `EquipItem refused` line in the journal, so the client refused first every time. The
  pre-rule two-club Cleric row is `[-]` by the user's call: that character is being deleted,
  and no code goes to grandfathered character state. What exists is in systems_overview,
  Items, "Equipment".) *(Original entry:)* *(user ask 2026-05-02: "unlocked by those who can
  use it at somewhere between 13 and 20"; today `dual_wield` is an ordinary weapon skill with
  a per-class cap and no level gate; audit 2026-09-29)*. Design call on the level, then a
  server-side gate on the off-hand swing plus a client "you cannot dual wield yet" refusal.
  **DECIDED 2026-10-19 (user), ordered by the class caps already in
  `weapon_skill_definitions.gd`, Rangers earliest at the user's wish:** level 13 Ranger, Rogue;
  15 Warrior, Witch Hunter, Bard; 20 Shadow Knight, Beast Master; **Monk born with it (level
  1)**, as in classic EQ (P99 wiki: Monk 1, Rogue and Warrior 13, Ranger and Bard 17; Paladin
  and Shadow Knight never). Monk's `dual_wield` cap is 0 today and becomes 250 (EQ's Monk had
  the highest). The build must let a Monk's empty off-hand swing a fist, which the server
  refuses for everyone today (the 2026-07-29 swing-limit review closed a forged fist stream
  that way), so the opening is Monk-only and server-decided. Paladin, the casters and the
  priests stay at none.
  **BUILT 2026-10-19, pending the Oct 22 bump and the playtest** (`feat/server-speed`, server
  `803d7f4`, client `bfd8753`; `client_authority_fixes_checklist.md` §5). `skills::dual_wield_level`
  and the client's `DUAL_WIELD_LEVELS`; the Attack path refuses an off-hand swing before the
  level; a Monk with both hands empty punches with the off hand (no one else swings an empty
  off hand); an off-hand swing trains dual wield on the server; the client prints "You will be
  able to dual wield at level N." on equipping an off-hand weapon early. Test:
  `dual_wield_is_earned_by_class_and_level` (a Warrior 1's off hand unanswered, answered past
  15; a bare-handed Monk 1's answered), failing on the previous code. The dual wield skill
  itself still changes nothing about the swing (as on the client); a later pass could tie the
  off hand's chance to swing to it, as EQ did.
  **The equip itself is refused since 2026-10-27, pending the redeploy, the export and the
  playtest** (user, on a Cleric wearing two clubs on the R720: the class "should be restricted
  from dual wield"; server + client the same day; `equip_gates_and_fizzle_checklist.md`, the DW rows).
  The 10-19 build let the weapon go on and refused only the swing; EQ refused the equip
  (Allakhazam's 2003 comments on caster daggers: "will not equip in the secondary melee slot",
  "any item with damage and delay can't equip in the secondary slot of any non-dual-wielding
  class"; EQEmu's server trusts the client for it and skips the secondary slot in auto-loot
  when `CanThisClassDualWield()` is false). Now `skills::equip_refusal` runs before
  `equip_from_location`: a weapon into slot 1 before the class can dual wield is refused with
  "Your class cannot dual wield." or "You will be able to dual wield at level N."; the client
  asks the same question first (`Equipment.equip_refusal`), so an honest player gets the line
  with no round trip and the server line (`EquipItem refused — the class cannot use it`) marks
  a modified client. `Equipment.can_dual_wield` now reads the level rule (it read the skill's
  score, which let a Warrior 1's second sword auto-pick the off hand). Gear worn before the
  rule stays worn; the swing gate still keeps that off hand idle.
- [x] **Class-restricted equipping (EQ's rule)** — **DONE + playtested 2026-10-29**
  (`equip_gates_and_fizzle_checklist.md`, the CLASS rows: a Cleric's Iron Short Sword refused
  from the bags and from the cursor, its chain boots worn; a Warrior's sword and chain boots
  worn; a Monk's leather vest and a Wizard's chain boots refused; no `EquipItem refused` line in
  the journal. What exists is in systems_overview, Items, "Equipment".) *(Original entry:)*
  *(user 2026-10-27, on the fix 4 checklist row:
  "Why dont we restrict access to weapons instead of weakening the use of non-optimal
  weapons?")*. **BUILT the same day, pending the redeploy, the export and the playtest**
  (`equip_gates_and_fizzle_checklist.md`, the CLASS rows). The 10-19 miss model let any class wear any
  weapon and miss 80% with one it never trains; EQ's item flags refused the equip ("Your class,
  deity and/or race may not equip that item"). The same `skills::equip_refusal` refuses a
  weapon whose skill the class never trains ("Your class cannot wield that.": a Cleric's sword)
  and armor of a kind it never trains ("Your class cannot wear that.": a Wizard's chain boots,
  a Monk's leather), read off the cap tables both sides already hold in lockstep
  (`check_skill_table_lockstep.gd`); a cap of 0 is the flag. The client refuses first with the
  same lines. The 80% miss and half damage stay as the backstop for gear worn before the rule
  (it is not stripped). Tests: a unit test on the gate and an integration test (a Cleric's
  off-hand club and sword refused with their lines and no paperdoll delta, its main-hand club
  worn; a Monk's off-hand club worn and its leather vest refused), failing on the previous
  server at the first line; `tools/probe_equip_gates.gd` for the client (13 checks, the old
  code sent every one). Not changed: race or deity restrictions (none exist), shields (the
  shield skill has no items yet), the Test Panel's loadouts (`/give` places in the bags; the
  gate applies at the equip). **Server DEPLOYED 2026-10-27 22:22 UTC** (R720 boot line
  `build="0e58643" dev_cmds=false`; nobody online at the stop, `saved=0 unsaved=0`); the
  client half waits for the export from `31c3393` or later.
- [x] **A two-hander needs an empty off hand, and the off hand swings beside one today** —
  **DONE + playtested 2026-10-29** (`two_hander_jump_reach_cast_bar_checklist.md`, every DW2
  row on a Warrior 15 and a Monk 1: the staff worn with the off hand empty, a club refused
  beside it, a club swapping in for it, the staff refused beside two clubs and worn once the
  off hand was emptied by hand, the staff refused for the off hand, one swing stream with the
  staff and two with two clubs; the Monk the same. The journal has no `EquipItem refused` and
  no `Attack rejected — off-hand swing` line, so the client refused first every time and sent
  no off-hand swing beside a two-hander. What exists is in systems_overview, Items,
  "Equipment". The end-game Warrior ability is its own entry below.) *(Original entry:)*
  *(found 2026-10-29 on the equip sheet's Warrior regression row: a Carved Staff went on with
  a club still in the off hand; user: "We are allowing warriors to equip two handed weapons in
  one hand? Not too sure about this.")*. Verified in both repos: the server has no two-handed
  rule at all (`is_two_handed` is read nowhere under `world/`); the only rule is a client
  convenience in `Equipment.request_equip_from`, which sends an UnequipItem for the off hand
  before a two-hander's EquipItem, keyed on the item's `is_two_handed` flag; and only two
  items carry the flag (Bonecrusher's War Axe, the Hunter's Shortbow) while the Carved Staff
  and the Splintered Staff are `2h_blunt` by skill with the flag false on both sides. So a
  staff goes on beside an off-hand weapon even for an honest client, and the Attack path then
  swings the off hand (its gates are the dual-wield level and a real off-hand weapon, nothing
  about the main hand): a Monk 1 (2h_blunt cap 100) or any dual-wielder past its level gets a
  two-hander's roll plus an off-hand swing; a modified client gets it with the axe too.
  **DECIDED 2026-10-29 (user): a two-hander with anything in the off hand is an END-GAME
  WARRIOR ability** ("being able to dual weild two handers is a fucking crazy damage
  advantage. Perhaps it could be at a huge sacrifice of gear. But either way, they wont have
  access until they are near or at level cap"; the shape is WoW's Titan's Grip, the top Fury
  talent, dual two-handers with a damage penalty). **Until that ability exists, nobody.
  BUILT 2026-10-29 (user: "Sounds good"), pending the redeploy, the export and the playtest**
  (server + client the same day; `two_hander_jump_reach_cast_bar_checklist.md`, the DW2
  rows). (1) Data: `is_two_handed = true` on both staves on both sides (the item lockstep
  check holds the pair), and a server unit test that the flag follows the skill both ways
  (every `2h_` or archery weapon carries it, nothing else does). (2) Server:
  `skills::equip_refusal` reads the other hand: a two-hander into the main hand while the off
  hand holds anything is "Empty your off hand first.", anything into the off hand while the
  main hand holds a two-hander is "You cannot hold that with a two-handed weapon.", a
  two-hander into the off hand is "A two-handed weapon goes in the main hand."; the class and
  dual-wield lines answer first. The Attack path's three off-hand gates (the dual-wield level,
  a real off-hand weapon or a Monk's two fists, and now never beside a two-handed main hand)
  live in one `skills::offhand_swing_refusal`, the old two log lines unchanged and a third
  (`Attack rejected — off-hand swing beside a two-handed weapon`): the backstop for gear worn
  before the rule and for a modified client. (3) Client: `Equipment.equip_refusal` asks the
  same questions first; the old convenience that unequipped the off hand on the player's
  behalf before a two-hander is gone (EQ's way: the player empties the hand), and
  `Combat._is_dual_wielding` sends no off-hand swing beside a two-hander. Tests: unit (the
  flag, the gate's six new cases, the swing rule's seven) and the integration test
  `a_two_hander_needs_an_empty_off_hand` (a Warrior 15 refused the staff beside a club and
  the club beside the staff, each with its line and no paperdoll delta; a second Warrior 15
  seeded wearing both swings the staff and is unanswered on the off hand), failing on the
  previous server at the first refusal; `tools/probe_equip_gates.gd` gained nine checks (22
  now). The end-game ability is its own later design (the level, the gear sacrifice, the
  penalty). **Server DEPLOYED 2026-10-29 19:04 UTC** (R720 boot line `build="c7c96f6"
  dev_cmds=false`, nobody online at the stop, `saved=0 unsaved=0`); the client half rides the
  export from `677f292` or later.
- [ ] **Dual-wielding two-handers as an end-game Warrior ability** *(user 2026-10-29: "being
  able to dual weild two handers is a fucking crazy damage advantage. Perhaps it could be at a
  huge sacrifice of gear. But either way, they wont have access until they are near or at
  level cap")*. The one exception to the two-hander rule above, not designed: the level (near
  or at the cap), the gear sacrifice, a damage penalty (WoW's Titan's Grip, the top Fury
  talent, is the shape), how it is earned and switched on, and the server's gate on the equip
  and the swing (both refuse the pairing for everyone today, so the ability is a server-held
  flag those two gates read). Not a friends-build item.
- [ ] **Facing and view angle** *(user 2026-05-05: "currently doesn't seem like any PC or NPC has
  a view angle. Everything has to face the direction of their combat target"; audit
  2026-09-29)*. No facing model exists: mobs snap to their target and remote players show
  yaw only. Scope with the remote animation-state channel (the jump relay is its first piece).
- [ ] **Two small verifies the closed gates left behind** *(audit 2026-09-29)*: (a) the
  swing-rate limiter's **haste spot-check** (assumes max haste; the schedule's own caveat says
  it is "unit/design-covered but never eye-tested"): cast Haste, swing a fast weapon, confirm
  zero `too fast` rejections in the log; (b) the passive-skill **"L1 cap = starting score"**
  quirk (handoff_track_22 Option F, "deferred for next playtest's verdict", never revisited):
  a level 1 character cannot advance any weapon or armor skill because the cap equals the
  start; decide whether that is EQ-authentic enough to keep.
  **Seen again 2026-10-09 on Sense Heading** (`loc_command_checklist.md` note: "I don't think
  there is a skill for /sense"): it starts at the level-1 cap, so a fresh character always reads
  exact and the skill is invisible until leveling raises the cap; it is also client-local and
  resets every launch (`character_setup.gd` re-initializes it).
  **(a) PASSED 2026-11-01** (`haste_limiter_and_cast_relay_checklist.md` row 32: a Haste on a
  Warrior, fought through from 21:53 to 22:01 with no rejection line in the journal), against a
  limiter that since 2026-10-30 reads the player's real haste instead of assuming the most; the
  entry stays open for (b), a design call.
- [ ] **Client-only spell backlog (~32 spells missing from `spells.toml`)** *(quantified
  2026-07-22 from a Life Drain / Dark Shroud playtest; those two are now ported)*. The client's
  `spell_definitions.gd` has 156 spells; the server has 124. A client-only spell is dropped as
  "unknown spell" (mana spent, no effect). The simple base-class ENEMY/SELF ones can be ported
  as-is; the rest need server support first: **9 `PORT` teleport/gate/evac spells** (no server
  target-type handler), **prestige-class tags** (`Paladin_Fallen`, `Shadow Knight_Redeemed` — the
  cast gate keys on base `conn.class`, so these need the prestige-class model), and **`Warder's
  Mend` PET_HEAL** (also its own long-standing gap). `tools/export_spells.gd` is the intended regen
  path but is stale. Audit list: see the "Known drift" note + the 2026-07-22 session note.
  **Recounted and partly PORTED 2026-10-05, pending playtest** (server `c0046af`;
  `ported_spells_checklist.md`; server-only, works on the client testers already have). The
  32 split into 13 ordinary class nukes, 10 ports, and 9 blocked on other systems. **Nine of
  the 13 are plain direct damage and are now in `spells.toml` with the client's values
  unchanged:** Blizzard and Thunder Clap (Wizard), Bloodfire, Void Lance and Tempest Bolt
  (Sorcerer), Cascade of Stars (Enchanter), Chorus of Misery (Bard), Feral Shriek (Beast
  Master), Judgment (Paladin). A unit test pins all nine and an integration test has a level
  4 Sorcerer land Bloodfire (it fails without the data). **The nine PLAYTESTED 2026-10-06,
  PASS** (`ported_spells_checklist.md` §1 to §3: six characters, one per class, all with
  spell kills; Cascade of Stars reached the server's interrupt roll, which the old server
  could not do; no unknown-spell line all evening; an old Bard song still resolves). **The 22
  that remain (23 until Warder's Mend was ported on 10-07, below), by what blocks each:** 10 ports (Gate, Succor, Evacuate: the bind and Gate design; seven zone ports:
  zones that do not exist); 7 prestige-class spells (`Paladin_Fallen` x4, `Shadow
  Knight_Redeemed` x3: the cast gate keys on the base class); **damage over time, which the
  server does not model at all** (Dark Decay, Entangle: the only two DoT spells in the game,
  and most of their damage is the DoT, so porting the direct hit alone would misrepresent
  them); Exsanguinate (mana drain, no server field); Camouflage (stealth); and **Torpor**.
  **Warder's Mend, the one PET_HEAL, PORTED 2026-10-07, pending playtest** (server `8a826a5`;
  the tester asked for no client-only pet spells; `xp_eligibility_and_pet_levels_checklist.md`
  §3's pet-spell row, after the redeploy): the cast pre-flight resolves PET_HEAL to the
  caster's own live pet in reach ("You have no pet to mend." otherwise) and the arm heals it
  by `heal_amount` and fans its HealthUpdate, whatever the client had targeted. The lockstep
  check now reads 134 server spells, 22 client-only, no pet spell among them. *(Corrected the same day: this entry first said Torpor's data
  "looks wrong", an ENEMY spell that heals. That was a misreading. The data matches the
  design in `docs/concepts/classes/shaman.md`: Torpor slows the TARGET's attacks by 70% and
  puts a heal-over-time on the CASTER, the Shaman's signature line. The client applies
  `hot_hps` to the local player whatever the target type.)* It is blocked only because the
  server's ENEMY arm applies the slow but has no step that gives the caster the HoT, a small
  addition. The user was asked on the wrong premise and answered "remove the heal";
  **re-confirmed 2026-10-07 on the corrected premise: no heal.** Torpor became the 10%, one
  minute attack slow of the spell batch's step 1 (Slow is 5% for 30 s at level 8) and
  **joined the server on 2026-10-08** (`c71b686`), leaving 21 client-only. The file header in `spells.toml` now states what the server models and what it
  does not.

### World systems
- [x] **Phase 4 content: the replacement world** — **DONE + playtested 2026-09-27**
  (`phase4_content_checklist.md`, all 28 rows PASS across the 09-22 to 09-27 sittings;
  plan + verified reward actuals in `docs/design/phase4_content_plan.md`). What exists is
  in systems_overview → World & environment ("The phase 4 world") and NPCs/quests (the
  second quest tier, Hadrik, Elara). Every tier payout, named-mob multiplier and per-level
  XP value landed to the digit in play, and the gates (level_req, proximity, bag-space
  pre-flight, round-robin, dead-state) all refused correctly under real use. Standing
  watch item: Flamebrand's Flaming Strike procs have not yet been observed in a server
  log — check on the next melee session with it equipped. **2026-11-09: they never will be from
  the journal.** The proc path (`tick/melee.rs`, `fan_out_proc_triggered`) writes no log line,
  so a melee session with Flamebrand worn (the Bard's, 16:04 to 16:17 UTC, four kills) shows
  nothing either way; the client's chat "<proc> for N" line is the only witness. A one-line
  `tracing::info!` at the proc would close the watch. **The line BUILT 2026-11-09 (user: "go"),
  pending the redeploy** (server `a137b96`): `weapon proc` with `char_id`, `target`, `proc`, `amount` and `crit`
  (`tick/melee.rs`); the watch closes on the first such line in a journal
  (`pre_door_check_checklist.md` §8); the server carrying it is live since the redeploy of
  `e358270` on 2026-11-10 14:56 UTC. `xp_mult` on named mobs was removed
  2026-10-13 (user decision; a named kill pays by level alone).
- [x] **Enemy AOI cell-crossing spawn/despawn gap** — **DONE + playtested 2026-10-07**
  (`scale_readiness_checklist.md` §3, the two-seat rows, all four PASS: a partner's pet
  appeared with them, vanished with them, and was already there when the tester walked into
  view of it; the mob-into-view row ticked as well). What exists is in systems_overview →
  Networking, "AOI crossings". *(Original entry, for the record:)* *(found 2026-09-25 in the
  zone-size research, recorded only in that session note until the 2026-09-29 audit)*. When an enemy crosses an
  AOI cell boundary (a mob chasing into a player's view), the server never fans an
  `EnemySpawn` / `EntityDespawn` for it: the client receives Position updates for an id it
  was never given a spawn for, so the mob is invisible until a re-enter. Server-only; a
  scale-readiness prerequisite next to the idle-enemy rebroadcast fix.
  **BUILT 2026-09-30, pending playtest** (server `c121341`; `scale_readiness_checklist.md`
  §3; server-only). The crossing loop now uses the `(gained, lost)` cells `aoi.update`
  already returned and discarded: players in the gained cells get the entity's EnemySpawn
  or PetSpawn, players in the lost cells an EntityDespawn, a mirror of the step 5b player
  handler. **A third gap found while verifying, never recorded until now: pets were
  invisible to a player walking INTO view of them**, because the player crossing handler
  tested ids against `LOOT_BAG_ID_BASE` first and the partitions stack (player < enemy <
  bag < pet), so a pet matched the bag arm, found neither a bag nor a corpse, and was
  skipped; it gains a pet arm ahead of the bag arm. Three integration tests seed the second
  client two cells from spawn through the characters table (no 240 m walk) and all three
  fail on the previous tick.rs with their asserted messages. Ticks on the §3 two-seat rows
  (the mob-into-view row may stay `[-]`; the test is its evidence).
  Review pass (`818a902`) folded in three more of the same class: the EnterWorld pet seed
  keyed visibility on the OWNER's cell while every other pet path keys on the pet's own (a
  ghost pet with no Positions, or Positions with no spawn, depending on which was near); the
  EnterWorld ENEMY seed iterated the whole `enemies` map with no pet skip, and the client's
  enemy manager has no partition guard, so a late joiner got a second, enemy-flavoured node
  for every visible pet riding the pet's Positions; and the spawn-by-kind choice now lives in
  one `fan_out_entity_spawn` used by both the player crossing and the entity crossing, so no
  partition-test ordering can swallow a kind again.
- [x] **The server height model** — **DONE + playtested 2026-11-09** (`height_model_checklist.md`,
  all 23 rows, and `first_hills_checklist.md`, every row, across the master sheet's parts A to
  E on 11-06 and 11-09, one and two seats; what exists is in systems_overview, World &
  environment, "The server height model and the first hills". The two flags the hills sheet
  left, the knoll-ridge climb and the body pushed into a face, are the entry after this one;
  Levitate and Feather Fall stay under "Fall damage follow-ups".) *(Original entry:)* *(phase 5, Track D item 1; the user, 2026-11-03: "Claude
  will be building the height model")*. **DESIGNED 2026-11-03: `docs/design/server_height_model.md`**,
  six decisions waiting on the user (§8), nothing built. The server learns the ground so its 3D
  range checks stop measuring a fiction: today it zeroes Y on every Move and keeps a mob's camp Y
  forever, so a 2 m ledge breaks combat. The client's ground is exactly the `TerrainMesh`
  triangles plus the y = 0 `Floor` plane, so the server samples those same triangles (exact, not
  bilinear) from a `terrain.toml` the editor exports, with a lockstep check in `check_all.ps1`.
  Everything stands on the ground: players each tick, mobs and pets as they move, spawns,
  corpses, bags, every teleport and every load. A server slope rule (60° against the client's
  55°) closes the perch a modified client could climb to. No protocol change. Slices: the ground
  read only; everything pinned; falls (`server_fall_damage.md` slice 1); the first hills, its own
  plan. Builds on a branch from `bump/nov`, redeployed after the bump.
  **ALL SIX DECIDED 2026-11-03 (user): "Yes to all, 5 in important too."** The recommendations,
  except that **terrain line of sight is built now** with slices 0 and 1, and **heals and buffs
  need it too** (user: "Heals and buffs require line of sight"): every spell with a target and
  every ranged attack. **Line of sight DESIGNED the same day (§3.8):** `terrain::can_see`, the
  segment between two points raised 1.2 m checked where it crosses every triangle edge (exact
  for the client's collider, total, symmetric); required for every targeted spell at the release
  (EQEmu's timing; it exempts heals, ours does not, the user's call), each AoE victim, ranged
  attacks and ranged skills (a Miss, as out of reach), the idle mob's scan (EQEmu's
  `CheckWillAggro`) and a song's pulse; never for melee, a mob already on a hate list, a pet, or
  an effect already applied. Five exploit rows (12 to 16), unit and integration tests; the
  client's own ray comes with the hills. Nothing changes on the flat world. Builds inside
  slice 1.
  **Slices 0 and 1 BUILT 2026-11-04, line of sight included, pending the November bump's
  redeploy and the playtest** (unattended, the user asleep; server `feat/height-model` from
  `bump/nov`: `9c16f12` the ground, `8980187` the pinning and sight, then the review fixes;
  client `feat/height-model`: `2980120` and the review fix; `height_model_checklist.md`, 23
  rows, a regression sheet on the flat world, one seat; the session note of 11-04 has the
  detail). What exists: `data/terrain.toml` written by `tools/export_terrain.gd` from
  `world.tscn` and compiled in (its SHA-256 refuses a hand edit; the boot line names the
  ground); `world/terrain.rs`: `ground` samples the client's own triangles (exact, total),
  `player_step` takes a player's tick as the client's body does (measured with
  `tools/probe_ramp_speed.gd`: uphill `cos²θ` of the flat distance, downhill and across the
  full speed, past 55° a slide), refuses a rise past 60° as an angle with a relative slack
  (the review caught a fixed allowance letting micro-steps climb any cliff), and pins the
  player; mobs and pets step by the XZ delta and are pinned on every move, at spawn and at
  summon; corpses at creation and at load; every teleport, port and the resurrection summon
  land on the ground; NPCs and safe areas derive their height at load (the files keep a 0.0
  placeholder); `can_see` checks a sight line where it crosses every cell edge and diagonal,
  gating every targeted spell at the release (heals too), each AoE victim, ranged attacks and
  ranged skills (a Miss, as out of reach), the idle mob's scan and the song's pulse.
  `tools/check_terrain_lockstep.gd` (in `check_all.ps1`) fails on scene-vs-file drift, a
  collider never rebuilt, or an NPC off its position or off the ground. Tests: 26 unit (the
  sampler against a ray down the client's triangles, the march proof of the sight shortcut,
  the slope and step rules) and nine integration on a ramp and a ridge
  (`tests/world/height.rs`), each failing on the previous server; the suite 384 unit, 174
  world. **The slope refusal counter BUILT 2026-11-04** (user: "Ill follow your rec"; server
  `7e51b53` on `feat/height-model`, rides the same merge): `player_step` returns a `Step`
  (the position and whether the slope rule refused it), the movement step counts each
  refusal, and the once-a-minute `world health` line reports it as `slope_refusals`,
  printing for a window with a refusal even when nobody is left online. On flat ground none
  can happen, so a count there is a modified client or a scene edit nobody exported (the
  sheet's §7 row); on hills a key held into a cliff counts too, honest or not, since a Move
  carries the input (the falls review's correction). The first piece of the position-anomaly
  logging the public-host hardening entry asks for.
  **Slice 2, falls, BUILT 2026-11-04 (user: "Go ahead"; server `351e732`, client `763a4ab`,
  both on `feat/height-model`, the same merge; `server_fall_damage.md` §3.2 as built; the
  height sheet gained a jump-and-quit regression row, since nothing falls on the flat world).**
  `world/fall.rs`: a player's vertical state; after the XZ step the body follows the ground
  down as far as the client's floor snap reaches and only onto a floor (ground no steeper
  than the client's 55°); past that, or onto a face, it has left the ground and falls at
  20 m/s². A face it would meet is a wall it slides down, as the client's body slides off one,
  onto the first floor the slide reaches; a floor above the body blocks the step. The landing
  is measured from the height the body left the ground at (exact at any tick rate) and costs
  a share of max HP: nothing to 2 m, all of it at 42 m, 2.5% a metre between (both knobs), no
  armor, evasion, shield or attacker; "You hit the ground hard for N damage."; a death goes
  through the death sweep, the corpse where the body landed. Leaving is no way out of a fall:
  a linkdead body still falls and lands, a Quit from mid-air is judged unclean where the
  transport drops, a port or a resurrection summon settles the fall first (a mover it kills is
  not moved), a respawn lands grounded whatever its bind was saved with, a dropped bag lands
  under the dropper. The jump stays cosmetic; mobs and pets never fall. Client: three lockstep
  pairs (gravity by magnitude, the floor angle and snap named in `player.gd`). Tests: fourteen
  unit and three integration on a 0.5 m-cell ledge (a 10 m walk-off costs a fifth of max HP
  with the line; a Quit in mid-air lingers, slides, lands and is saved hurt; a lethal fall
  leaves the corpse where the body landed), each failing with the fall disabled; the suite 396
  unit, 177 world. Reviewed (twelve findings, six fixed before the commit: the grounded
  follow-down ignored the floor angle, so a slow enough step descended a vertical cliff
  grounded and unhurt; the quit rule was judged a step too early; a floor above a falling
  body landed it upward; a respawn's saved bind height read as a walk-off; a res summon mid-air
  erased the fall; a bag dropped mid-air floated out of reach). Rule A5 covers falls.
  **Flagged:** the server's slide is a free fall pushed clear of the face, faster than the
  client's slope-constrained slide (visible on a long steep face; the hills plan decides); the
  60° climb limit's slack lets a modified client climb a 55° to 60° face, where it slides as
  soon as it stops; the fling tool comes with the hills; a landing interrupts no cast;
  Levitate and Feather Fall stay the open follow-up; the counter says how many, not who (a
  per-player line is the follow-up if it ever reads non-zero on flat ground); the NPC and
  safe-area tables stand on the compiled
  ground, not a harness terrain (one
  binary, one terrain, so moot on a server; a test ground keeps the town flat); the client's
  own sight and slope pre-checks come with the hills (slice 3), so until then an honest
  player's refusal on a hill is the server's line, a round trip late; the NaN entry's rule A3
  and the sight test's totality are the same rule.
  **Slice 3, the first hills, PLANNED 2026-11-04 (user: "go on 1!"): `docs/design/first_hills_plan.md`,
  seven decisions waiting on the user (§10): the resolution (10 m cells recommended), the map
  (a proposal from the camp names: the western hills with the Sunken Barrow as a pit and the
  Ossuary on top, the Greywood ridge with a pass, the Wraith Gate plateau with the one real
  cliff, low rises for the bandits, the spiders, Rotfang and the war camp), a rim of high
  ground round the plate, flat shading, the GM fling tool as a dev command, mobs refused up a
  face and giving up after 8 s stuck with pets warping to an owner they cannot reach, and the
  harness moving to a flat default ground. Heights become data (a features file and a headless
  generator that writes the scene's heights line and reports the slope under every spawn and
  NPC); the client gets its own sight check before a cast, held by a probe against a port of
  the server's rule. About three days once decided; rides the bump (an export).** **ALL SEVEN
  DECIDED 2026-11-04 (user: "sounds fuckin awesome"), each as recommended:** 10 m cells, the map
  as proposed, the rim, flat shading and the tint, the fling tool, the 8 s give-up with the pet
  warp (`MOB_STUCK_SECS`, a knob), the flat harness default. **The build is handed to the next
  session on Opus 5.5 (user: "make sure Opus 5.5 can accomplish this same goal"):
  `docs/design/handoff_first_hills_build.md`**, every anchor read in both repos that night, the
  five pieces in order with their tests and the records pass; its traps: `build.ps1` and every
  client check default to `F:\Projects\server` (the deploy branch), not the height worktree, so
  the DLL is built by hand from `server-height` and `check_all.ps1` gains a `-ServerRoot`
  parameter first; the exporter's default output is the deploy checkout too; and `DevFling` is
  appended LAST in `ClientWorldMsg` (after `DevSetFaction`), not after `DevDespawnEnemies` as the
  plan's §6 said. **Step 4.0 of the handoff DONE 2026-11-04** (this session, on the user's go):
  `check_all.ps1 -ServerRoot`, all 14 checks green against `server-height`, the server
  baseline 396 unit and 177 world green on `351e732`, the terrain tool rows in `commands.md`.
  The Opus session takes 4.1 onward. Nothing else built.
  **Slice 3 BUILT 2026-11-04 (night, the Opus 5.5 session from the handoff), pending the
  November bump (the export and the redeploy, together) and `first_hills_checklist.md`**
  (server `d5de613` the slope fix, `e5db8a8` the hills, `b78d11b` the fling, `8d21d97` mobs at
  a face; client `18f3bdb` the hills, `4c54789` the Fling buttons, `2f97a4a` the sight check;
  all on `feat/height-model`, pushed; session note §55 to §59). What exists: the relief as data
  (`data/terrain_features.toml`, twelve features) composed by `tools/author_terrain.gd` into
  `world.tscn`'s 40 x 40 grid of 10 m cells after a report (every camp spawn, its jitter
  corners and every NPC on a floor; the town and the NPC row at 0; route grades; the rim),
  heights rounded to Godot's 0.0001 m collider snap, the mesh and collider spliced in; the
  server's `terrain.toml` exported from it (boot line `terrain="40x40 cells of 10 m, floor 0,
  hash f2bd278da1c3"`) and held by `world/terrain_content.rs` (spawns and NPCs on floors, the
  town flat, nobody climbs out over the rim); flat shading and a height tint
  (`terrain_mesh.gd`: `LOW_COLOR`, `HIGH_COLOR`, `TINT_TOP` 30 m, knobs). Four features took
  new numbers so their shapes exist at 10 m cells (the plan's §11: the ridge 24, the pass half
  width 12, the two dips as a rim with a hollow, the rim 40 m); no camp moved. **The slope
  rule's hole, found building the rim:** it judged a step's own grade, so a diagonal or a
  zigzag climbed any face; a rising step onto ground past the 60° limit is now refused
  whatever its direction. **The fling:** `DevFling { height }` appended last under PD_W0029,
  dev-gated and audited (`dev_fling`), a height outside (0, `MAX_FLING_HEIGHT` 100 m] or not
  finite dropped silently, then the ordinary fall; the Test Panel's Fling 5 m and 20 m. **Mobs
  at a face:** every mob and pet step goes through the slope rule; held for `MOB_STUCK_SECS`
  (8 s, a knob, `world/mod.rs`) a chasing mob forgets everyone and walks home to heal, a mob
  walking home warps there, a following pet warps to its owner, an attacking pet drops its
  target; a mob healed at home is now told to every player (a leash never fanned it). **The
  client's sight check:** `Spells` refuses a targeted cast the terrain hides before the bar,
  with the server's line; the terrain on a physics layer of its own (`terrain`, layer 2); held
  by `tools/check_terrain_sight.gd` (in `check_all.ps1`, now 15 checks: the ray against a port
  of `can_see` over 3,000 pairs, no disagreement) and `tools/probe_cast_sight.gd`. The harness
  runs every test with no ground of its own on a flat plate. Suites: 404 unit, 179 world,
  clippy and fmt clean; every new test fails with its rule disabled. **Exploit lens:** a
  modified client with its own scene walks the server's hills, not its own (the
  reconciliation pulls it back, the slope rule refuses any climb onto a face, the sight rule
  reads the server's ground), and the hash refuses a hand-edited `terrain.toml`; the rim's
  outer cells are 63° faces all round, so nobody leaves the plate; a player on a lip nuking a
  mob at its foot gets no kill unless they can burst it inside 8 s (the mob walks home and
  heals; it never hits back meanwhile; the knob is the lever), and cannot cast through the
  face; the pet warp moves a pet only to where its owner stands; the fling is a GM's, audited,
  bounded and finite before anything moves, and its landing costs the GM; the client's sight
  check is a courtesy, the server's `can_see` at the release the rule. **Flagged, not built:**
  the bow's client sight check (a bow at a hidden target gets the server's Miss); the corpse,
  pet-heal and bind-on-another cases of the client check (the server's line, a round trip
  late); a client-side slope pre-check (the body's own floor angle is it); the pet-warp
  integration test (its route runs past 25 s; the unit test holds the rule); mobs take a slope
  at full speed; terrain chunking; a navmesh; a per-creature `LOS_HEIGHT`;
  `addons/terrain_editor` left disabled; `check_terrain_lockstep.gd` and
  `check_terrain_sight.gd` join invariant L1's holders after the merge (the deploy branch's
  `tools/` lacks them).
  **Review pass the same night** (`/code-review`, nine findings, eight fixed: server
  `094ec29`, client `2dc49a8`; session note §60): the stuck clock is a progress clock keyed
  to its goal (`StuckClock`, cleared only by coming `STUCK_PROGRESS_M`, 1 m, closer or a new
  goal; any step taken used to clear it, so a mob sliding along a face's foot after a player
  walking the lip never gave up, and a new target inherited the old one's time); giving up
  forgets only the unreachable target and turns on the best present hater (it used to wipe
  the whole hate list, so a Warrior at the foot got free swings); the heal at home is an
  explicit `AiEvents` flag; the client's reach and sight checks share `_checked_target`;
  `check_terrain_sight.gd` fails when `world.tscn`'s TerrainBody or Floor loses the terrain
  layer; a test on the compiled hills (a Cleric on the Greywood crest above the crypt's
  bowl). Flagged: a kited mob that brushes a face once and is then outrun gives up after 8 s
  (the safe side; ordinary kiting never starts the clock). **The perch** (the crest is
  walkable from the ridge's ends; from its north edge a crypt champion sits inside spell
  reach, held at the foot without answering): **DECIDED 2026-11-05 (user: "your rec for
  stuck enemies"), WoW's evade, BUILT the same day** (server `08aad00`, client `f184a70`, on
  `feat/height-model`; session note §61). `Entity::is_evading` is true while a mob walks home
  (any leash, so a mob pulled past its leash is no longer free damage all the way home either)
  and while the slope rule has held it below a face past `EVADE_GRACE_SECS` (1 s) and refused
  it within `EVADE_REFUSAL_RECENT_SECS` (0.5 s); never a pet. A swing or a pet's swing is an
  Evade and adds no hate (the client draws it and logs "<mob> evades your attack."), a
  hostile spell is refused in the pre-flight at no cost ("Your target is evading."), an AoE
  skips the mob, a DoT's ticks deal nothing. Tests: a unit test on the rule; the crest test's
  second Smite refused; the plateau test's Warrior swing an Evade; each fails with its guard
  off (the AoE, DoT and pet guards have no test of their own). Residual: the walk to the foot
  and the grace, about 4 s, are still damage from the edge, so a burst caster still needs the
  kill inside that window. **EQ's hate list, DECIDED 2026-11-05 (user: "Make the mob turn to
  the next player on its hate list") and BUILT the same day** (server `267065f`; session note
  §62): a mob whose target dies, ports, leaves the world or runs past its leash turns on the
  present attacker with the most hate within its leash (`next_hater_or_home`) and walks home
  only with nobody left; a target past the leash loses its hate but keeps its damage (kill
  credit). Before, it walked home with the group still on it, and with the evade it would have
  healed out from under them. Tests: a unit test and
  `a_mob_whose_target_dies_turns_on_the_next_hater` (a GM tank dies, the dummy comes for the
  other Cleric), both failing with the mob sent home.
  **The ground faced down, FIXED 2026-11-05** (client `3785cb6`; session note §63; the user,
  looking at the hills in the editor: "We appear to be looking through the terrain."). Every
  triangle `TerrainMesh` has ever built (the 2026 original too) ran its corners the wrong way
  round, so its front face pointed down: the ground was culled from above, and a body dropped
  on a 10 m plateau sank 0.6 m into the one-sided collider and never stood on it (the flat
  world hid both; the Floor plane caught everyone). The corners now run the other way, same
  triangles and diagonal, so the heights, `terrain.toml` and its hash are unchanged; the
  lockstep check fails on a triangle facing down; `tools/probe_terrain_stand.gd` (6 checks,
  all failing on the old winding); `world.tscn` rebaked. Server untouched.
  Also found: from (152, 0) the Wraith Gate's lip cannot see its own foot (only the last half
  metre can), so the sheet's two-seat face rows moved to the crest.
  **MERGED, EXPORTED AND DEPLOYED 2026-11-05 with the November bump** (the user, the hour the
  door moved to Nov 12: "i want to run around these hills!"): both deploy branches
  fast-forwarded to `bump/nov` with this branch merged (server `267065f`, client `da83ea8`); the
  export `builds/ProjectDawn-alpha-da83ea8.zip`; R720 boot line `build="267065f" dev_cmds=false
  terrain=40x40 cells of 10 m, floor 0, hash f2bd278da1c3` at 22:29 UTC, nobody online at the
  stop. `height_model_checklist.md` and `first_hills_checklist.md` are runnable now; nothing
  ticked. **Parts B and C of the master sheet run 2026-11-09, every row passing** (the one-seat
  rows of both sheets; the falls read the formula to the point). **Two flags from F2.2:** the
  ridge's south face can be climbed where the bandit knoll meets it (the knoll, radius 25 at
  z = 60, reaches the ridge's foot at z = 70 and lifts it, so the face there is under the 60°
  rule; content: a smaller or more southerly knoll in `terrain_features.toml`, re-authored and
  re-exported, a server rebuild and an export; the crest is the known perch and the evade
  rule covers it), and walking into a face pushes the client's body a little into it until the
  player stops (the server holds the foot; the reconciliation pulls the body out), cosmetic.
  **Parts D and E run 2026-11-09 (two seats): every remaining row of both sheets passes**
  (`height_model_checklist.md` all 23 rows across 11-06 and 11-09, `first_hills_checklist.md`
  every row): the group-mate heal at range, the resurrection (the character landed at a
  quarter HP beside the skeleton that had killed it and died again twelve seconds later, the
  P99 landing by design), the partner drawn on the hills and seen falling off the cliff (18 m,
  40% of max HP in the journal, five falls across both seats), the sight rows at the Wraith
  Gate (refused from the foot, landed from the top, the server agreeing with the client on
  the lip, a bow's arrow missing a hidden mob), the mob held below the crest giving up after
  8 s and healing at home, the evade refusals on nukes and swings (`Your target is evading.`
  on Smites from the plateau at mobs below its edge), the hate list turning on the next
  attacker, the pet warping to its owner, `/camp` and the window X, the journal clean. **Ticked
  2026-11-09 (user: "go ahead")**; the what-exists note is in systems_overview.
- [ ] **The starting zone at 4 km** *(user, 2026-11-13: "build the updated 3D zone using the
  comp made by a previous session"; the comp is `docs/design/starting_area_comp_sketches.html`;
  the five calls the same day: 10 m cells, keep the 54 spawns and tune after, the three painted
  concept sheets reviewed, "put it in front of the friends", placeholder shapes and trees)*.
  **BUILT, MERGED AND EXPORTED 2026-11-13, pending the redeploy and the playtest** (built on
  `feat/zone-4km` in both repos, the deploy branch with the ammo slot merged into it, both
  deploy branches then fast-forwarded: server `162c151`, client `68c3e13`; the export
  `builds/ProjectDawn-alpha-68c3e13.zip`, stamped `68c3e13`, a release export;
  `zone_4km_checklist.md`; session note `session_2026_11_13_zone_4km.md`; both sides move
  together, no wire change of its own and no migration; **the R720's boot line must read
  `terrain=400x400 cells of 10 m, floor 0, hash 35a3f1a15f4f`**, and this zip replaces
  `f5b8b24` as the one to send).
  **The ground:** `data/terrain_features.toml` is the comp's plate, 400 x 400 cells of 10 m:
  the western hills to 110 m with the Sunken Barrow dug 45 m into them, the Greywood ridge as a
  wall 62 m high with the pass cut through it, the Wraith Gate plateau at 60 m (its cliff a
  lethal fall), rolling ground everywhere but the town's 150 m, mountains round the edge.
  `tools/author_terrain.gd` gained the shapes for it and a walk report (from the town every
  camp is reached, the plate's edge and the ridge's crest are not), and paints the ground
  texture (roads, farms, forest floor) from `data/zone_layout.gd`. `TerrainMesh` builds its
  meshes and colliders from the heights at load in chunks of 40 cells (the scene stores the
  heights alone; baked in, the mesh was 55 MB of text), same triangles in the same order, so
  the server samples the same surface. **The server:** `terrain.toml` re-exported (hash
  `35a3f1a15f4f`), every camp at the comp's position with its spawns three times wider, the
  town's safe area 60 m (was 10). **Scenery, client only** (`scripts/zone/`): 40,908 scattered
  trees, bushes, boulders and bones; the walled town with its gates, banner tower, houses and
  what each NPC keeps; a set piece at every camp (the barrow's ward stones and glowing door,
  the Ossuary's spires, the Wraith Gate's arch at the cliff's lip, the crypt, the gnolls' and
  bandits' camps, graves, dens). All placeholder shapes built in code by `LowPoly`, none of
  them a physics body (rule L2 in `docs/reference/invariants.md`, held by
  `tools/check_zone_scenery.gd`): the walls and trees are walked through until the server
  knows obstacles. The fog thinned so the ridge and the hills read from the town; the sun now
  rises east and sets west. Tests: server 408 unit and 183 world (the camp-walking tests enter
  beside the Bonepile's new place; the compiled-ground perch test moved to the plateau ramp's
  edge); client 16 checks and 21 probes, the lockstep and sight checks building the real
  chunked node, two planted faults caught. **Exploit lens:** the ground is the server's own
  compiled file; scenery never collides, so the client and the server never disagree about
  where a body is; the ridge's crest and the cliff are out of every spell's reach, the one
  reachable perch (the ramp's side wall) is under the evade rule and its test; nobody leaves
  the plate. **Flagged, not built:** server obstacles (so walls stop a body on both sides);
  the mob count (54 spawns in 16 square km is thin between camps: tune after the first walk);
  the 120 to 240 m view distance for players and mobs in a zone with kilometre sightlines;
  water; the world reads mirrored against the comp's map (+Z north with +X east puts east on
  the left when facing north); `systems_overview.md`'s terrain paragraphs move with the tick;
  the planner's page is republished at the merge.
  **DEPLOYED 2026-11-14** (the user's redeploy; R720 boot line `build="162c151" dev_cmds=false
  terrain=400x400 cells of 10 m, floor 0, hash 35a3f1a15f4f`, `ledger check mismatches=0`; the
  old process's last health line read `slope_refusals=308`, the old edge refusing steps 180 m
  from the square, which was the "invisible wall" reported that morning with the floating mobs:
  a new client on the old server).
  **The outline, the roads and the doors BUILT, MERGED AND EXPORTED 2026-11-14, pending the
  redeploy and the playtest** (both deploy branches fast-forwarded and pushed, server `9a7e0fa`,
  client `7c7a810`; the export `builds/ProjectDawn-alpha-7c7a810.zip`, stamped `7c7a810`, a
  release export, which replaces `68c3e13` as the zip for the door; the zip and the redeploy go
  together, since either side alone stands people on the other's ground; user, on the outline sketches at https://claude.ai/artifact/HFL7DK4yvDe1SjkGPrXF91:
  "outline: Two basins with arms", "i prefered the way Greywood Ridge is designed in the B
  option", "making the roads mor interesting. Winding between and avoiding points of interest",
  "south door: Sounds good", "Go ahead!"; server `9a7e0fa`, client `8c09944`, built on
  `feat/zone-outline` in both repos; `zone_4km_checklist.md` §7; session note
  `session_2026_11_14_zone_outline.md`; both sides move together, no wire change, no
  migration; **the boot line must read `terrain=400x400 cells of 10 m, floor 0, hash
  a9942be36dff`**). **The edge:** the walkable world is two basins the mountains close round,
  joined only by the pass (`data/zone_layout.gd` `BASINS`, 8.25 square km of the plate's 16, so
  the same 54 spawns stand at 6.5 a square km against 3.6): the town's basin with an east arm
  (the road's door at its end), a vale that holds the gnoll war camp, and the barrow hills
  running up into the range; north of the ridge the Greywood, a shelf with one arm up to the
  north door. The ridge runs from mountain to mountain. No camp, hill or cliff moved.
  `tools/author_terrain.gd` marks each grid vertex inside or outside the edge (a ridge's own
  footprint counts as inside), takes each outside vertex's distance to the nearest inside one
  (an exact distance transform) and raises it: 30 m in the first 10 (72 degrees, so every
  triangle with a corner on each side of the edge is a face whatever the ground under it does),
  a 60 m cliff at the foot, then the flank climbing to between 180 and 440 m, with crags; the
  square rim is gone.
  The ground paint turns to rock outside the edge and the shader lays bare rock above the hills
  and snow on the tops; nothing is scattered outside (`ZoneLayout.inside`). **The roads** run
  into no camp: the north road bends east of Bat Hollow and swings east round the Broken
  Crypt's bowl (it climbed the bowl's wall and ran through the crypt, 12 m from its middle; now
  204 m); the south road passes west of Rotfang's rocks and round the foot of the war camp's
  shelf to a new south door (it ran through the den at 2 m and ended inside the camp; now 227
  and 294 m); the barrow track skirts the bone fields and stops at an overlook on the hill
  between the barrow's pit (329 m) and the Ossuary (403 m) (it ended on the pit's wall); the
  east road keeps its line past the wagon wreck and runs under the Wraith Gate cliff. Three
  doors (north fallen trees, east rockslide, south the gnolls' stake barricade) and the
  overlook's waystones are set pieces. **The pass:** its floor is at the level of the ground
  at its mouths (6 m); cut to 0 it was a trench with an 8 m step at the south mouth and a 16 m
  bank at 58 degrees at the north one. **Server:** `terrain.toml` re-exported;
  `nobody_climbs_out_over_the_rim` becomes `nobody_walks_out_of_the_zone` (the slope rule read
  over every triangle from the town must reach about half the plate and none of its outer
  rows; then walkers with the real `player_step`, three from every walked triangle beside
  unreached ground (more than 3,000 in all), heading for it and 45 degrees either side, never
  stand on ground the walk did not reach), and `a_gap_in_the_mountains_is_a_way_out` plants a level corridor
  behind the east door and requires the same reading to see it. Suites: server 411 unit and
  184 world, clippy and fmt clean; client 16 checks and the zone probes. **Exploit lens:** the
  edge is the server's own compiled ground, so a modified client walks the server's mountains,
  not its own; the foot is a face on every boundary triangle by construction and by test, the
  author's report fails on any walked triangle outside the edge, and nothing behind the foot
  is reachable, so its shape is free; scenery still never collides (L2). **Found on the way:**
  `check_zone_scenery.gd`'s SCATTER rules read flora positions back from the MultiMeshes,
  which the headless renderer returns as identity, so they tested each batch's origin and
  nothing else since the zone was built; `ZoneFlora` keeps what it planted and the check reads
  that (16,350 things now, the Greywood being a third of its old size). The Godot editor had
  switched the ground paint to VRAM compression in the main checkout (uncommitted); its import
  now has `detect_3d` off. **At the redeploy, one statement during the stop** (a character
  saved or bound where the mountains now stand would log in on top of them, and the only way
  down is a lethal fall): `sqlite3 /opt/projectdawn/world.db "UPDATE characters SET pos_x=0,
  pos_y=0, pos_z=0, bind_x=NULL, bind_y=NULL, bind_z=NULL; UPDATE corpses SET pos_x=0,
  pos_z=20;"` (everyone back to the square and bound there; old corpses beside it). No server
  rule was written for it (the no-fix rule for older characters). **Flagged, not built:** the
  far fog tints the range tan (a scene setting from the first build); the mountains' foot is
  one unbroken cliff 60 m high, which reads as a wall up close in the arms; mob count, view
  distance, server obstacles and water as before.
  **DEPLOYED 2026-11-14 21:07 UTC** (R720 boot line `build="9a7e0fa" dev_cmds=false
  terrain=400x400 cells of 10 m, floor 0, hash a9942be36dff`, nobody online at the stop,
  `saved=0 unsaved=0`, `ledger check mismatches=0`; the user's character logged in at the town
  square on the `7c7a810` zip); `zone_4km_checklist.md` is runnable now, section 7 with it.
  **Superseded the same night by the compass build** (the entry directly below): the zip to send
  is `fd17ff1`, and after its redeploy the boot line reads `hash 6bedde1c663e`; run the sheet
  on that pair.
  **Rolling hills BUILT 2026-11-16, MERGED AND EXPORTED the same day for the door zip, pending
  the redeploy and the playtest** (user: "Do you think you could add
  rolling hills? right now the sight line allows a player to see across the entire flat land",
  then "12, 25, 35. Also have variation between those or everything will look static.";
  `feat/rolling-hills` in both repos, client `dfbda40` + `260f42c`, server `86aa72a` + `a3b226d`; session note
  `session_2026_11_16_rolling_hills.md`; both sides move together, no wire change, no
  migration and no SQL, since a login, a respawn and a saved corpse all land on the ground as
  it is now; **the boot line must read `terrain=400x400 cells of 10 m, floor 0, hash
  f569ade0c331`**). Three layers of rolling ground in place of the old 3.5 m and 9 m ones:
  swells about 12 m every 280 m, rolls about 25 m every 650 m and broad rises about 35 m every
  1,300 m, each varied by a broad noise of its own from half to one and a half times its
  height, so stretches of meadow alternate with hill country; the town stays flat. The plateau
  and the pass now shape the ground before the rolling ground is laid over them
  (`tools/author_terrain.gd`, `rolling_at`), so the Wraith Gate cliff keeps a 58 m drop and
  the pass floor follows the ground at its mouths (its floor is 0 under the noise, and the cut
  ends at the ridge's north foot so its rounded ends lie on level base ground; two earlier cuts
  left a bank at a mouth).
  Measured from 60 standing players: 79% of the ground within 250 m is in sight (89% before),
  39% at 250 to 500 m (62%), 30% at 500 m to 1 km (44%). The author report is clean (every
  camp spawn and NPC on a floor, the roads at most 17.3 degrees, nobody walks out of the zone);
  camps now stand as high as 148 m (the Ossuary), and the highest walkable ground is 151 m,
  under the shader's rock line at 190 m. Server: the compiled-terrain test holds the cliff by its
  drop and walks the line through the pass every 2 m for a step past 30 degrees (it caught
  both earlier cuts); the plateau-ramp perch test moved 14 m down the
  ramp (the wall at its old perch grew to about 30 m, which put the dummy past Smite's reach);
  412 unit and 191 world green, fmt and clippy clean; all 17 client checks and the zone probes
  green. **What changes in play:** line of sight is the server's rule, so a swell now blocks a
  spell, an arrow and an idle mob noticing you. Not built: the GM flight client is on its own
  branch, so the hills branch is walked on foot.
  **Reviewed before the merge** (the user asked; session note §10): the camera, flight, fling,
  falls, the edge, perches, the landmarks' visibility from the town and the roads, and spell
  sight lines all checked on both grounds (a sight line inside 30 m blocked 1.4% of the time,
  1.2% before; no new face beside walkable ground but six triangles on the plateau ramps'
  sides). Two visual effects, both left as they are: a set piece stands at one anchor point, so
  on a slope it floats or sinks up to about a metre at a corner (worst, the Wraith Gate arch's
  stone base, -1.0 to +0.7 m); and the plateau ramps' side walls are about 5 m taller (8.6 m at
  the very bottom, about 16% of max HP to step off). **DECIDED 2026-11-16 (user): "they will
  go into the door zip." Merged the same day** (both deploy branches fast-forwarded to
  `feat/rolling-hills` and pushed: server `a3b226d`, client `397e207`, the deploy branch's
  records merged into the hills branch first); all 17 client checks green against the merged
  server; **the export `builds/ProjectDawn-alpha-397e207.zip`** (stamped `397e207`, a release
  export from the clean hills worktree, booting clean headless, the DLL unchanged: no wire
  change), **which replaces `fd17ff1` as the zip for the door**. The zip and the redeploy go
  together; no SQL. `zone_4km_checklist.md` (its header, the pass row, sections 7 and 8) and
  `pre_door_check_checklist.md` §9 name the new pair; section 7's passed rows are walked again.
  **DEPLOYED 2026-11-16 22:34 UTC** (R720 boot line `build="a3b226d" dev_cmds=false
  terrain=400x400 cells of 10 m, floor 0, hash f569ade0c331`, nobody online at the stop,
  `saved=0 unsaved=0`, 14 corpses loaded, `ledger check mismatches=0`); the zip to send is
  `397e207`, and both sheets are runnable on that pair.
- [ ] **The compass is mirrored: facing north, east is on your left** *(user, 2026-11-14: "If
  the Greywood ridge is North, then the gnoll raider camp is currently to the west, when it
  should be to the east. Please confirm before changing any thing.")*. **Confirmed the same
  day, nothing changed.** The ridge is at +Z and the gnoll raiders at +X; in a right-handed
  engine, facing +Z puts +X on the left, so against a real compass anchored on "the ridge is
  north" the gnolls are west. The game's own labels still call +X east (`/sense`, the east
  road, the sunrise), by the 2026-09-27 ruling "+Z is north, +X is east", whose note in
  `autoloads/sense_heading.gd` already recorded the mirror as "invisible in game". It was, on a
  flat world; with a ridge, roads and a map it shows, and the comp's map (north up, east right)
  cannot be built on those two labels without it. **The fix is to mirror the whole world
  once**; the player sees the same world either way and only the numbers differ: (1) north
  becomes -Z, so x still grows east and z grows going south (Godot's own layout, the editor's
  top view then matches the comp's map; my recommendation), or (2) east becomes -X, so z still
  grows north and x grows going west (how EverQuest's `/loc` printed it: y north, x west).
  About a day: every position on both sides (the features, the layout and its roads and
  edge, the camps, the NPC row, the scenery's hand-set places and yaws, the sun's path, the
  sense ring, the tests' coordinates, the checklists' `/loc` numbers), a new terrain file, a
  redeploy with a new zip, and the saved positions, binds and corpses mirrored by hand in the
  same stop. **The user asked back (2026-11-14): "isnt Z indicative of altitude and XY are
  latitude/longitude?"**: in EverQuest, yes (`/loc` printed y, x, z with z the height); in
  Godot the height is Y and the ground is X and Z, and our `/loc` prints x, y, z in that
  order. `/loc` could print EQ's order and letters whatever the engine's axes are, a display
  change of a few lines. **Waits on the user: mirror or not, which numbering, and whether
  `/loc` reads the EQ way.** Best decided before the door: afterwards the friends will have
  learned the mirrored world.
  **DECIDED 2026-11-14 (user, on the handoff's two questions: "yes, please" to both): mirror
  the world with north = -Z, and `/loc` the EverQuest way. BUILT, MERGED AND EXPORTED the same
  night, pending the redeploy with its SQL and the playtest** (built on `feat/compass-mirror` in
  both repos; both deploy branches fast-forwarded and pushed, server `27d5ea7`, client `fd17ff1`;
  the export `builds/ProjectDawn-alpha-fd17ff1.zip`, stamped `fd17ff1`, a release export, which
  replaces `7c7a810` as the zip for the door; the zip and the redeploy go together, since either
  side alone stands people on the other's ground; `zone_4km_checklist.md` §8; session note
  `session_2026_11_14_compass_mirror.md`; **the boot line must read `terrain=400x400 cells of
  10 m, floor 0, hash 6bedde1c663e`**). The ruling of 2026-09-27 ("+Z is north") is replaced:
  north is the world's -Z and east its +X, so facing north, east is on your right, as on the
  comp. **One mapping, the authored data unchanged:** `ZoneLayout.to_world` / `to_world_xz` /
  `to_map` / `to_map_xz` / `yaw_to_world` (`PI - yaw`) carry every map point and map facing
  into the world; `data/zone_layout.gd` and `data/terrain_features.toml` keep their numbers
  (rewriting them would not mirror: the noise is sampled at the map point and the plateau's
  ramps are keyed by compass name), so the ground is the exact mirror of the old one, hill for
  hill. The client: `ZoneDressing`'s `ground` / `on_ground` / `stand` (the choke point for the
  town and the set pieces), the flora sampling the ground at the world point, the graves' wall
  boxes, the town's and the crypt's walls drawn the other way round so their merlons stay
  outside, the six NPC nodes at z = -5 and turned to face the square again, `SenseHeading`'s ring (rotation.y = 0 faces North),
  `tools/author_terrain.gd` (the vertex read at its map point; the report converting every map
  point and printing world coordinates; a set piece drifted 80 m from its camp is now a FAIL,
  the check that catches a half-mirrored pair; the paint painted on the map and flipped once
  before the mountains' rock), the zone tools' viewpoints and drop points, and the top view
  north-up. The server: every z in `zone_camps.toml` (54 spawns) and `npcs.toml` (6) negated by
  a script that counted them, `terrain.toml` re-exported, five tests' positions mirrored (the
  camp-pull constants, the plateau ramp perch, the compiled terrain's ridge and pass, the gap
  test's corridor) and one hard-coded walk derived from the constants instead; no code change.
  `/loc` prints `north, west, height` (`-z, -x, y`, never `-0.0`), `/loc raw` (or `/location raw`) the world's `x, y, z`. The town's four signposts now all point out along their roads (half had pointed back at the town, before and after the mirror). The sun
  needed nothing (it arcs east to west with no north-south lean). New check
  `tools/check_compass.gd` (in `check_all.ps1`, rule L3): the ridge read from the scene's
  ground is where `/sense` says North, the server's Gnoll Raider Camp is on the right facing
  it, the map's frame reaches the world the same way round, and the raiders' set piece stands
  at the server's camp; it failed on the old world at the chirality row, and on a mirrored
  client against the unmirrored server at the set-piece row. Suites: server 411 unit and 184
  world, fmt and clippy clean; client 17 checks, the zone probes. **At the redeploy, during the
  stop, after a `.backup`,** one statement mirrors every saved position, bind, facing and
  corpse with the world, and leaves a one-row `compass_mirrored` table so a second run (a
  repeated stop-and-start) changes nothing (tested twice on a copy of the dev database):
  `sudo -u projectdawn sqlite3 /opt/projectdawn/world.db "BEGIN; UPDATE characters SET pos_z =
  -pos_z, bind_z = -bind_z, yaw = 3.141592653589793 - yaw WHERE NOT EXISTS (SELECT 1 FROM
  sqlite_master WHERE type = 'table' AND name = 'compass_mirrored'); UPDATE corpses SET pos_z =
  -pos_z WHERE NOT EXISTS (SELECT 1 FROM sqlite_master WHERE type = 'table' AND name =
  'compass_mirrored'); CREATE TABLE IF NOT EXISTS compass_mirrored (at TEXT NOT NULL); INSERT
  INTO compass_mirrored (at) SELECT datetime('now') WHERE NOT EXISTS (SELECT 1 FROM
  compass_mirrored); COMMIT;"` (one line when pasted; no server code for older characters,
  the standing rule). **Flagged:** pieces turn but never mirror, so an asymmetric piece keeps its own
  handedness (a banner, a door's rubble); the triangle diagonals do not mirror, so a few faces
  changed shape (the pass's west mouth shows one long facet), and the report barely moved
  (8.81 square km inside both times; 51.1% of the triangles walked to against 51.2%; 9,423
  faces against 9,335; the steepest road 15.2 degrees both times).
  **DEPLOYED 2026-11-15 13:47 UTC** (R720 boot line `build="27d5ea7" dev_cmds=false
  terrain=400x400 cells of 10 m, floor 0, hash 6bedde1c663e`, nobody online at the stop,
  `saved=0 unsaved=0`, 11 corpses loaded, `ledger check mismatches=0`; the backup taken before
  the SQL is `/opt/projectdawn/world.db.pre-compass`). The first start, at 13:34, ran the old
  binary (the pull and build had been skipped, so the `cp` copied `9a7e0fa` back in) on the
  already-mirrored database for four minutes with nobody connected, so nothing was written;
  the SQL was not run twice. `zone_4km_checklist.md` (sections 7 and 8) is runnable now on
  the `fd17ff1` zip. **Section 7's nine one-seat rows PASS 2026-11-15** (the user, on the
  compass build, the same afternoon as the redeploy: the four roads walked to their doors with
  the camps left alone from the road, the mountains' foot held in four places, the ridge closed
  at both ends so the pass is the only way north, the doors passed through as scenery with the
  cliff behind them, the range seen from the square and from inside the Greywood), **and the
  journal row** (`slope_refusals` only in the minutes at the cliffs, no error). Still to run:
  section 7's two-seat row and the GM fling-and-relog row, and sections 1 to 6 and 8.
- [ ] **Wandering wildlife to fill the open ground** *(user, 2026-11-15: "We need wandering NPCs
  to fill the open spaces. Wolves, bears, snakes, rats etc.")*. **DESIGNED 2026-11-15:
  `docs/design/wandering_wildlife.md`, eight decisions waiting on the user (its section 9),
  nothing built.** Today every one of the 54 spawns stands on its spot (`tick_idle` only scans).
  The shape: a roam table (`data/zone_roam.toml` since the review; species, a region circle or ring, count,
  respawn, temperament, pack size); the test-only walkable flood fill (`terrain_content.rs::
  walk_from_town`) moved to runtime; spawn spots drawn walkable and clear of the town (150 m),
  every camp (60 m) and every player (60 m); roaming inside `Idle` (pause, a 20 to 80 m leg at
  0.4 of the mob's speed, the same scan on the way), so a roamer is never evading; the leash
  home rewritten to where a fight began; passive animals need no code (`aggro = 0` with a leash
  of at least 35 m, enforced at load). Proposed population 70 animals in five level bands
  following the camp rings (rats and grass snakes by town, wolf packs, bears and vipers further
  out), 124 mobs in all. Found while reading: the Snake and Bear loot tables and all their
  items already exist; quest kills match by substring, so a wandering wolf counts for the wolf
  quests (decision 6). Server only: no wire change, no export, no migration. Slices: the
  roamers (about a day), wolf packs with pack-scoped social aggro, then optional night spawns
  and new species.
  **ALL EIGHT DECIDED 2026-11-16 (user), recorded in the design's §9:** as recommended, except
  no camp clearance (roamers may spawn and walk through camps); wolves count for the wolf
  quests, rats do not (the rat quest's target becomes `"Plague Rat"` on both sides; the same
  read found that "Rattlesnake" would have counted as a rat and rolled rat loot, so the snake
  is a Prairie Adder); build now, before the door (server only, the zip unaffected); night
  animals in scope: bats and ghosts. Build-ready; not built.
  **REVIEWED three times against the code 2026-11-16 and corrected in the design** (its §10 lists
  each finding and where it was fixed). The ones that would have shipped wrong: adders and
  vipers matched no loot table and no beast word (no snake loot, coin like a humanoid), fixed
  by adding `adder` and `viper` to `loot.rs`'s rules with a load check over every name; a home
  reset in `transition` would fire on a charm ending in town, so it lives in `tick_idle`'s
  acquire paths only; the integration harness runs the real camp file, so a `Config::roamers`
  switch keeps roamers out of every test but their own. Also added: the spawner gets player
  positions and per-slot member counts (packs refill rather than wait for the last member); a
  roam map of floors reachable both ways, and roam steps refused onto a face in either
  direction (mobs never fall, so they could walk down cliffs); a stray rule (idle, outside its
  region, unseen for 120 s, respawned in region); night as 21:00 to 05:00 in lockstep with the
  client's sky, with Bat, Wandering Shade and Barrow Shade numbers; a `PD_NO_ROAMERS=1`
  off switch for the R720. The third pass: a slot's head count includes its charmed members
  (else charm, wait for the refill, release: a charm-and-wait farm); social aggro only to a
  packmate whose leash reaches the target; the roam data in its own file, since the client
  tools' camp parser would read appended entries as part of the last camp. Still build-ready;
  not built.
  **Reviewed a fourth time (Fable) and BUILT 2026-11-16 (night, unattended; user: "what can you
  run tonight? go ahead"); MERGED AND PUSHED 2026-11-17 (user: "go ahead"), pending the
  redeploy and the playtest** (built on `feat/wandering-wildlife` in both repos; both deploy
  branches fast-forwarded and pushed: server `f388b96`, client `b73a6a9`, all 17 client checks
  green on the merged pair; `wandering_wildlife_checklist.md`, 39 rows; the design's section
  10 has the fourth review's table and section 11 the as-built summary). The review's corrections: the stray rule cut (every fight ends with the
  walk home, and home is ground the roamer stood on in its region); no roam stuck clock (a
  refused step ends the leg at once); snare applied by hand (`move_speed` carries none); the
  clock-driven work in the spawn step (the AI step sleeps on an empty server); packs held
  together (social aggro moves the joiner's home and is asked every tick; a follower regathers
  on its leader); regions take a z band (a ring round the town crosses the ridge). What exists:
  `world/roam_map.rs` (the floors reachable from the town without crossing a face in either
  direction, 55 degrees, shared edges: 51.1% of the plate; the one answer to where a wanderer
  may appear, where a leg may end and whether a roam step may be taken); `world/roam.rs` and
  `data/zone_roam.toml` (66 slots: 70 animals by day, 30 of them wolves in 12 packs, and 14 at
  night; a region is a circle, a ring round the town and a z band, with the 150 m town
  clearance part of every region; unknown keys and a passive mob without a 35 m leash are
  refused at load); the spawner's roam slots (a slot counts heads by looking at the world,
  charmed members included; a pack is refilled beside its leader when no player is within
  60 m of it; a night slot waits for dusk); `Entity::tick_roam` (inside Idle, after the idle
  scan; pause 5 to 25 s, a leg of 20 to 80 m at 0.4 of its speed, every step onto the roam
  map), `roam_fight_began` (home becomes where the fight began, set when it picks a target
  while idle or joins a packmate's fight, never by a charm ending) and `join_pack_fight`;
  packs (the leader is the lowest id, read fresh each tick; followers stand within 4 m, amble
  after it, run past 12 m, and never take a line through the town); night (`clock::is_night`,
  21:00 to 05:00, the pair `NIGHT_START_HOUR` / `NIGHT_END_HOUR` in lockstep with the client's
  sky; a night animal that is idle, unhurt and unseen by day is removed and its slot waits for
  dusk); `adder` and `viper` in `loot.rs`; the rat quest's target `"Plague Rat"` on both sides
  (the client's objective text now names the Rat Warrens); `Config::roamers`
  (`PD_NO_ROAMERS=1`, boot line `roamers=on|off`, and a `wandering wildlife slots=66
  animals=84 roam_map_share=51.1%` line at world start) and `Config::roam_table` for the
  harness, which runs with roaming off except in `tests/world/roam.rs`. Tests: 31 unit and
  four integration (a wanderer seen walking its region; home is where the fight began, not the
  first spawn; six respawns in a row past 60 m of a player; a passive packmate joining its
  smitten packmate's fight), 19 planted faults each caught; the suite 445 unit and 195 world,
  fmt and clippy clean, all 17 client checks green against the branch; the real binary booted
  with roaming on and off. Rules C1 to C4 in `invariants.md`. **Calls
  made in the build, the user's to overrule:** Field Rats stay aggressive but see only 6 m (a
  level 1 has 17 to 28 HP and their ring holds the three starter camps; one line makes them
  passive); the far reaches (the war camp's vale, the barrow hills, the east arm) are one ring
  region past 1,350 m. **Deploy shape:** the server half needs no zip, no SQL and no client
  change: the usual redeploy, the boot line reading `build="f388b96"` and `roamers=on`, then
  `wandering wildlife slots=66 animals=84`; `PD_NO_ROAMERS=1` in the server's `.env` and a
  restart turns the animals off. The client half (the rat quest's objective text and tooling)
  rides the next zip; the door zip `397e207` works without it. **Flagged, not built:** a
  stunned leader's followers keep following; wanderers stand still on an empty server and are
  placed afresh at a restart; a pack split by a cliff can stay split for a while; no species
  shape or tint on the client.
  **DEPLOYED 2026-11-17 16:55 UTC** (R720 boot line `build="f388b96" dev_cmds=false roamers=on
  terrain=400x400 cells of 10 m, floor 0, hash f569ade0c331`, then `wandering wildlife
  roamers=on slots=66 animals=84 roam_map_share=51.1%`; nobody online at the stop, `saved=0
  unsaved=0`, 14 corpses loaded, `ledger check mismatches=0`);
  `wandering_wildlife_checklist.md` is runnable now on the door zip `397e207`.
- [ ] **Obstacle collision: trees, rocks, walls and set pieces that stop a body** *(user,
  2026-11-17: "Currently players are able to run through structures and trees etc.. We need
  something for collision. Can you write a plan for this? or perhaps Godot has something built
  in?")*. **DESIGNED AND BUILT 2026-11-17 (user, on the eight calls: "build it now, please");
  MERGED, PUSHED AND EXPORTED the same day (user: "lets go for it"): both deploy branches
  fast-forwarded and pushed, server `87c58fe`, client `a1a154e`; the export
  `builds/ProjectDawn-alpha-a1a154e.zip`, stamped `a1a154e`, a release export, which replaces
  `54ca951`. Pending the R720 redeploy (both sides together; boot line `build="87c58fe"`,
  `obstacles=33199 prisms (19580 walk, 31012 sight), hash f97d25964ce4`) and the playtest**
  (planner rows b64, o30 and v65; built on `feat/obstacles` in both repos, worktrees
  `F:\Projects\Project_Dawn-obstacles` and `F:\Projects\server-obstacles`; design as
  built: `docs/design/obstacle_collision.md`; `obstacle_collision_checklist.md`; session note
  `session_2026_11_17_obstacle_collision.md`; no wire change, no DLL rebuild, no migration, no
  SQL). Godot's built-in collision would stop the client's body only: the server moves every
  player from the direction sent, so it would walk the player through the wall and the client
  would snap after it, and a modified client deletes its own walls. So the server holds the
  obstacles. **The user's calls:** everything solid blocks (the first plan left bushes, bones,
  fences and clutter out); boundaries mirror each object's own geometry; a tree or a rock that
  is in the line blocks a cast; mobs and pets collide; bodies still pass through each other;
  the camera stops at walls and buildings, not trees. **What exists:** every closed solid the
  `LowPoly` builder makes records its corners; `ZoneObstacleBake` turns each, and every planted
  tree, bush, boulder and bone, into a prism (its outline from above, its base and top);
  `tools/export_obstacles.gd` writes the same bytes to the client's `data/zone_obstacles.bin`
  and the server's `data/obstacles.bin` (33,199 prisms, 2.2 MB, compiled in, hash checked,
  boot line `obstacles=33199 prisms (19580 walk, 31012 sight), hash f97d25964ce4`). One rule on
  both sides (`world/obstacles.rs`, `scripts/zone/zone_obstacles.gd`): a step is taken in 0.1 m
  pieces and a body inside an outline grown by its radius is moved out the shortest way, a
  slide; no piece may move a body much further than it asked, which makes crossing a solid
  impossible whatever the scenery. The server resolves every player step (on the ground and in
  the air), every placement stands clear and out of any gap it could not leave (`place`,
  `can_leave`: login, respawn, ports, the resurrection summon, camp, dev and wanderer spawns; a
  pet is summoned on its owner's side of a wall), the ground carries the obstacles so every
  sight check includes them, and mobs and pets use the same rule at the same radius: a held
  mob scouts both ways along the wall, sets off the shorter and keeps to the wall until 3 m of
  its run at the goal is clear, so it comes round (no pathfinder); only a step that does not
  get on with it feeds the stuck clock and the evade rule (after 1 s it takes no damage, after
  8 s it gives up, as below a cliff), and a second of clean steps ends the clock, so a wood
  sheds no mob. A sight line that begins or ends inside a prism is not blocked by it (a body
  beside a small tree on a slope has its eye in the crown). Client: the player's body
  runs the rule after the blend toward the server; a cast is refused before the bar when a
  solid is in the line; 630 big solids are camera blockers on physics layer 5, which only the
  spring arm reads (click targeting unchanged); the Test Panel's **Obstacle Outlines** draws
  every prism (red stops a body, blue blocks sight only). For walking a prism is a column:
  **nothing is stood on or jumped over** (the data carries real heights, so that is an added
  rule later, with the server simulating the jump). Floors (the Ossuary's dais, the Wraith
  Gate's and the crypt's steps) are built `solid = false`. Scenery changed: fences follow the
  ground in 3 m stretches and each field has a 4 m gateway on its town side. Checks:
  `check_obstacle_lockstep.gd` (the three copies are one file; every preset ships it; the
  camera's layer and the body's are apart) and `check_obstacle_rule.gd` (the server's answers
  for 600 steps, 150 placements and 400 sight lines, replayed through the GDScript rule; it
  caught a slip in the port the day it was written), both in `check_all.ps1` (19 checks
  green); thirteen constant pairs. Tests: server 481 unit and 201 world, clippy and fmt clean
  (41 new: the rule, the file, the real zone's gates, spawns and pockets, mobs round a house,
  a long wall and a trunk, five with a real client); each player, sight, mob and spawn test
  was run against the rule switched off and failed. **Reviewed the same day** (`/code-review`,
  ten findings, nine fixed: the first wall-follow never rounded a wall with its target close
  behind it, one bump on a tree ended a chase 8 s later, and a crown blinded a body standing
  under it on a slope, at 653 trees; session note 4b). Rules A6, C5 and a rewritten L2 in
  `invariants.md`. Closes the wall half of
  exploit-audit finding 10 (b). **Exploit lens:** the server takes every step itself; a
  hand-edited file fails its hash at boot; one body radius for everything, so nowhere a player
  fits and a mob does not; a mob that cannot reach its target is immune after a second.
  **Residuals, none a free kill:** a mob sliding along a long low fence is damageable for the
  slide plus the grace; a building sheds a chasing mob in 8 s if it finds no way round; a
  space sealed between solids and a cliff is not found by the pocket test (the road doors).
  **Flagged:** a body run square into a flat face stops until it steers, and a low-poly trunk
  has five or six flat faces; the rule's lookups allocate on every pass (unmeasured in play);
  the obstacle file is rewritten whole (2.2 MB in each repo) on every scenery
  change, and `export_obstacles.gd` must be run after any scenery or terrain edit; when the
  GM flight client (`feat/gm-flight`) merges, its flying body must skip the obstacle step in
  `player.gd`; nobody has walked the zone with it yet. The tester README and checklist in the
  zip now say scenery is solid and blocks spells (they said walking through it was not a bug).
  The exported build was booted headless and passes `probe_obstacle_walk.gd` from inside the
  export, so the obstacle data is in the pack.
  **DEPLOYED 2026-11-17 22:21 UTC** with the group levels (R720 boot line `build="87c58fe"
  dev_cmds=false roamers=on`, `obstacles=33199 prisms (19580 walk, 31012 sight), hash
  f97d25964ce4`, nobody online at the stop, `saved=0 unsaved=0`, `ledger check mismatches=0`);
  the zip to send is `a1a154e`, and `obstacle_collision_checklist.md` is runnable now.
- [ ] **The town rebuilt smaller, with walk-in buildings, things to read and night lamps; the
  grass thinned** *(user, 2026-11-30: "I would like the size of the town reduced. If you think
  of something to make the town interesting to interact with or navigate, tell me about it. I
  would the amount of those grass assets greatly reduced also."; then, on the size and five
  ideas put to them: "Your rec 100m sounds good", "NPCs around town would be awesome", "this
  sounds good" (a lopsided layout), "yes, walk in buildings would be cool. rooms and floors?",
  "this might be cool. show it to me" (a notice board and signposts), "this sounds cool. lets
  see it" (lamps at dusk))*. **BUILT 2026-11-30 on `feat/town-rebuild` in BOTH repos, pending
  the merge, the export and the redeploy together, and the playtest** (worktrees
  `F:\Projects\Project_Dawn-town` and `F:\Projects\server-town`, committed locally, not
  pushed, nothing merged, exported or deployed; `town_rebuild_checklist.md`, 56 rows; session
  note `session_2026_11_30_town_rebuild.md`; no wire change, no migration, no SQL; **the boot
  line must read `obstacles=45524 prisms (30529 walk, 32898 sight), hash 403bdbc67c4c`**, the
  terrain unchanged at `hash f569ade0c331`). **The town** is 100 m wall to wall
  (`ZoneLayout.TOWN_HALF` 90 to 50; the same wall, four mid-side gates and watchtower), nothing
  mirrored from quarter to quarter. A new arrival stands in the middle of a small square with
  everyone who serves them on it, each at their own place and all 12.4 to 13.8 m from the
  arrival point (the server's `NPC_SERVICE_RANGE` is 15 m and a server test holds every town
  NPC inside it of the spawn, so nobody moved further; spreading them wider is a server rule
  change, not built): Thalia's bank east, Sister Maelis' walled shrine garden and Hadrik's
  smithy north, Elara's stall west, Brom's shop and the inn south, Aldric's guard post on the
  street to the tower gate. Eighteen closed houses on the streets and the lanes behind, a
  different yard in each quarter, a lane inside the wall. Roads are painted from the square
  out through their gates; trees and grass come to 110 m (was 150); the flat ground is
  unchanged, so no height moved. **Walk-in buildings** (`scripts/zone/zone_building.gd`): the
  bank (counter across an open front, a strongroom), the smithy (open front, forge, a store),
  the shop (counter, a store room, a back door) and the inn (common room with a hearth and a
  bar, three bedrooms, a kitchen, a back passage, three outside doors) are built wall by wall,
  so the obstacle bake's own rule leaves the doorways open; nothing in the bake or the
  obstacle rule changed. Rooms, **no upstairs** (the server knows one ground height per
  spot). The camera is held indoors: the blockers took only big solids, so a builder now marks
  a walk-in building's thin walls and roof (`LowPoly.blocks_camera`). **Things to read**
  (`ZoneLayout.READABLES`, `scripts/readable_sign.gd`, `scripts/zone/zone_readables.gd`): a
  right-click within 6 m on the notice board or the signpost outside a gate opens its text in
  the dialogue window (the Watch's bounties and Brom's bill with where each is, warnings, a
  plan of the town; what lies down each road); a sign is never a target, and reading is
  client-only and gives nothing. **Night**: lamp posts, lanterns and windows follow
  `TimeOfDay.night_factor()` (dull by day, lit from dusk to dawn); fires burn all day.
  **Grass**: `GRASS_PER_M2` 0.6 to 0.1, the tufts left a sixth of those there before, in the
  same places. **Z-fighting** (user, the same day: "Can we make note of this and keep it in
  mind when building?"): the rule is in `low_poly.gd`'s header, and a new
  `tools/check_zone_zfight.gd` (in `check_all.ps1`) reports two faces of different solids
  drawn in one plane, or a face lying in the terrain; its first run found 6,336 places, nearly
  all older than the session (two fence posts at every joint and corner, tower tops, gate
  lintels, lookout rails, the arches' stones, the Wraith Gate's steps), all fixed, and it
  reads zero. Server: the six positions in `npcs.toml`, the re-exported `obstacles.bin`, the
  town's safe area 60 to 45 m so it stays inside the walls, the gate test's wall as
  `TOWN_WALL_HALF` (a new lockstep pair with `ZoneLayout.TOWN_HALF`), two unit tests reading
  positions from the table. Tests: 502 unit and 208 world, fmt and clippy clean; all 22
  client checks; a new `tools/probe_town.gd` (68 checks: a body walks from the square into
  every room, to each of the six and out of each gate with the shipped obstacle file; the
  camera's blockers; the signs; the lamps); three planted faults each caught (a floor laid on
  the ground, flush beams and a rug, a door too narrow). `tools/draw_town_plan.gd` draws the
  town from the bake. Exploit lens: the layout is the server's compiled data; the service
  range is unchanged and the safe area smaller; no pocket (the server's test, and the probe);
  a character saved where a house now stands is stood clear at login; a wall blocks every
  spell and a counter none; a mob that cannot reach a player indoors evades. **My numbers, the
  user's to change:** eighteen houses, grass at a sixth. **Flagged, not built:** the closed
  houses are still boxes; windows are panes, not holes; wildlife still keeps 150 m from the
  middle and the flat ground is still 150 m (either can come in); an indoor light shines
  through its walls a little at night. **At the merge:** the deploy branches of 2026-11-30 (the plate-edge fix,
  client `b1b7ba7`, server `e3d0407`) are merged INTO this branch (the build itself is client
  `34adf2b`, server `51a30ae`) and the pair is green again (506 unit and 210 world tests, 22
  checks, the same obstacle bytes), so the bump is a fast-forward of both deploy branches;
  the planner's detail and the Trello board are regenerated then.
  **Review pass and the two unseen things, 2026-11-30 (night, unattended; the user: "got
  something to knock out?"), local on the branch** (client `16452bb` and two uid commits,
  server `8181b1e`; session note section 14; the checklist is 59 rows). `/code-review`, six
  findings, all fixed: Elara's and Brom's shop did not open from across their counters (the
  dialogue opens from 6 m; the vendor it opened was whichever one the body was within 2.5 m
  of; `DialogueManager.current_npc` now names the speaker; older than the town, which made it
  the usual case); a signpost's click box did not reach its boards' ends; the garden's
  metre-high walls were camera blockers; the z-fighting check could split two equal normals
  across its buckets; Brom gave the gnoll camp as a mile east (it is a third of a mile); four
  constants out of place. **The bill seen:** new `tools/shot_dialogue.gd` (a windowed run; a
  headless one has no real font and reads every text as too long) opens each page in the real
  window: all nine sign pages fit, the Watch's bill with 14 px to spare. **The camera swung:**
  `probe_town.gd` (79 checks) turns the player's camera arm round every room, 86,400 rests,
  each held against the drawn walls and roofs. The blockers were right; Godot's default cast
  of the camera's own shape slipped a thin wall in 63 of them. The arm now feels with a 0.3 m
  ball (`player.gd` `CAMERA_ARM_RADIUS`): none. **In play, everywhere, the user's to
  overrule:** the camera stops 0.3 m short of a wall or a big rock, and a creature close
  behind the player pulls it in a little more readily (the arm has always read the bodies'
  layer). Server, test code only: the town's wall is held shut everywhere but at its gates
  (all the free ground inside it walked on a 0.1 m grid, the gates plugged: 48.4 m reached of
  50), with a self-test (a 1 m slit found, a 0.7 m one not); 508 unit tests. A scratch export
  (stamped `1da1df2`, not for sending) boots clean and passes the town probe, the z-fighting
  check and the wire-layer check from inside the pack. **Not done:** the fuzz hour I named
  (the three targets never run the movement step, so it would have shown nothing about the
  edge or the town; a movement-step target is the real answer, not built).
  **The old town audited, the minimum client raised to 0.4.0, and the deploy branches merged
  in, 2026-12-01** (user: "Can we confirm that the old town has been deleted and it isnt an
  invisible artifact waiting to cause an issue in the future?", then "yes to 0.4.0, go ahead
  and merge"; server `5847ba2` on `feat/town-rebuild`, the client's tip beside it, local
  only; session note sections 15 to 17). **Nothing of the old 180 m town is drawn, solid or
  collidable.** The scene stores no town (code builds it at load, and no old builder is left);
  between the new wall and the old town's edge the only town pieces drawn are the four road
  signposts; where the old wall stood (58 to 110 m out) the old obstacle file held 114
  walk-blocking and 347 sight-only solids and the new one holds 4, the signposts; no solid of
  the old town survives (the 87 unchanged within 150 m are 139 m out or more: the Rat
  Warrens' rocks and a roadside skeleton); the only physics objects are the ground, the NPCs'
  click areas and the signs' click boxes; nothing is planted within 110 m; and a character,
  bind point or corpse saved where a building now stands is stood clear by the server at
  login, respawn and boot (read in the code), so the redeploy needs no SQL. **The leftover
  that mattered: an old zip on the new server.** Nothing on the wire compares a client's
  ground or scenery with the server's, so the `05ccfdd` zip would have logged in, drawn the
  old town and been stopped at walls it could not see (the "invisible wall" a mismatched pair
  gave on 2026-11-14). `MIN_CLIENT_VERSION` and `CLIENT_VERSION` are **0.4.0** (the
  mechanism of 11-29), so that zip is refused at login with the out-of-date line and **the
  boot line must read `min_client=0.4.0`**; test
  `the_compiled_minimum_is_above_the_last_build_with_the_old_town`, the login test refuses
  0.3.0, a planted mismatch fails `check_constant_lockstep.gd`; rule L4 now covers a change
  to the zone. **Merged in:** both deploy branches had moved (the walk soak: server
  `9c83522`, client `4194f0e`); they are merged into this branch (one conflict, two rows of
  the session index, both kept) and the pair is green: fmt and clippy clean, 512 unit and
  210 world tests (769 in all), all 22 checks and all 33 probes, the obstacle bytes
  unchanged (`403bdbc67c4c`). Shipping is again a fast-forward of both deploy branches, and
  one redeploy carries the walk soak and the town. Also that day: the zone camera's night
  pictures were wrong and the tool is fixed (a run's first shot was lit by the daytime sky,
  and no night had a moon; `race=<name>` shows a race's night vision), and its two town
  viewpoints are re-aimed. Left sized for the old surroundings, on purpose: wildlife keep
  150 m from the middle and the ground is flat to 150 m. The sheet has 60 rows (the previous
  zip refused at login).
  **MERGED, PUSHED AND EXPORTED 2026-12-01 (user, asked whether to ship: "Ship it"), pending
  the R720 redeploy and the playtest.** Both deploy branches fast-forwarded to
  `feat/town-rebuild` and pushed by name: server `5847ba2`, client `fb88546`; in the main
  checkouts all 22 client checks and the town probe pass again. The zip
  `builds/ProjectDawn-alpha-fb88546.zip` (stamped `fb88546`, a release export, the DLL unchanged) replaces `05ccfdd`;
  unpacked, it boots clean headless and passes the town probe, the z-fighting check and the
  wire-layer check from inside. **The redeploy and the zip go together, in the same hour:**
  from the new server's first start the `05ccfdd` zip is refused at login, and until then the
  new zip is refused by nothing but shows the new town over the old server's walls. The boot
  line must read `build="5847ba2"`, `min_client=0.4.0`, `dev_cmds=false`, `roamers=on`,
  `terrain=400x400 cells of 10 m, floor 0, hash f569ade0c331` and `obstacles=45524 prisms
  (30529 walk, 32898 sight), hash 403bdbc67c4c`; no migration and no SQL; the same redeploy
  carries the walk soak. Found at the export: the tester checklist inside the zip still sent
  people to the old row of NPCs; it describes the new square now. Then
  `town_rebuild_checklist.md` (60 rows). Not done here: `feat/public-hosting` merges the
  deploy branch in again (its convention). The two town worktrees and the
  `feat/town-rebuild` branches were removed the same day (user: "remove them"; both fully
  merged, never pushed), so the worktree paths above are history.
  **DEPLOYED 2026-12-01 20:57 UTC** (R720 boot line `build="5847ba2" min_client=0.4.0
  dev_cmds=false roamers=on terrain=400x400 cells of 10 m, floor 0, hash f569ade0c331
  obstacles=45524 prisms (30529 walk, 32898 sight), hash 403bdbc67c4c`; nobody online at the
  stop, `saved=0 unsaved=0`; no migration error, `wandering wildlife slots=66 animals=84`, 15
  corpses loaded, `ledger check mismatches=0`; the host's `.env` still asks for 0.1.0 and is
  overruled with the warning, so that line can come out). The zip to send is `fb88546`;
  `05ccfdd` is refused at login from now on. `town_rebuild_checklist.md` is runnable now.
- [ ] **Coldrun: the town moved to the coast, the old crossroads made the Old Watch** *(user,
  2026-12-17, after "The buildings in our world are nondescript boxes", "Please use Blender
  Give it some style ... Perhaps the whole town needs to be moved closer to the ocean and have
  docks. Plan first. Try to impress me!"; plan `docs/design/harbour_town_plan.md`; all nine
  decisions the same day, the last "Build directly into the game. Go nuts.")*. **BUILT
  2026-12-17 on `feat/coldrun-town` in BOTH repos** (server `9a5023a`, client `ff5145b`; session
  note `session_2026_12_17_coldrun_town.md`; the plan's section 10 is the as-built account).
  **Coldrun**, a walled harbour town on the Sundered Bay under the Anvil, built in Blender
  (`tools/blender/build_coldrun.py`, kits `town_kit.py` and `harbour_kit.py`) on terraces the
  terrain author sets (the quay 2.5 m, the market 8 m, the upper town 15 m, the basin -4 m, the
  shipyard's hard 0.8 m): eleven textured parts (220,124 triangles, 4,873 solids, 24 lights,
  24 painted tiling textures in `assets/textures/town/`), the walls and four gates, the keep,
  the counting house, the smithy, the fish hall, the inn, the chapel, the watch house,
  townhouses, the quay, the mole and its light, piers and a crane, the Stilts, the shipyard,
  the sawmill. The six NPCs spread through it (Elara and Brom in the market, Thalia and Hadrik
  on the quay, Sister Maelis, who serves Vethis, and Aldric in the upper town); a new character
  arrives by the market cross. The old town is **the Old Watch** (a tower, a palisade, a yard).
  The newbie camps, quest and dialogue texts, the notice board and signposts moved with the
  town. Server: `STARTER_SPAWN` and `ARRIVAL_LEVEL`, `npcs.toml`, two safe areas, the camps,
  wildlife clear of both settlements, the 15 m test replaced, a walk test to every NPC and
  back, the gates held open and the walls shut; minimum client **0.9.0** on both sides. Terrain
  hash `842fd9fb6caf`, obstacles 48,423 prisms, hash `e0ef54aed177`. Checks: all 27 client
  checks, `tools/check_town_lockstep.gd` new, `probe_town.gd` rewritten (57 checks, PAINT among
  them, which caught the models exported with no material names, every surface grey); server
  fmt, clippy, 586 unit and 226 world tests. **Calls made in the build, the user's to
  overrule:** the stair steps are not obstacles (each pokes 0.2 m above the bank under it, so a
  body walks the bank); the scenery check's budgets went to 40 lights and 320,000 set-piece
  triangles; characters made earlier keep their saved spot and their bind at the Old Watch.
  **MERGED, PUSHED AND EXPORTED 2026-12-17 (user: "Go ahead!"), pending the R720 redeploy and
  the playtest.** Both deploy branches fast-forwarded to `feat/coldrun-town` and pushed by name:
  server `9a5023a`, client `ff5145b`, then the testers' sheet rewritten for Coldrun (rows 3 to 6,
  17, 19, 20, 24, 28g, and new 4b, 28k, 28l; client `00daaf6`). On the deploy checkouts: fmt and
  clippy clean, 586 unit and 226 world tests, all 27 client checks. The zip
  `builds/ProjectDawn-alpha-00daaf6.zip` (51,893,059 bytes; stamped `00daaf6`, a release export,
  the DLL unchanged) replaces `13d83f0`; unpacked, it boots clean headless and passes
  `check_wire_layer`, `probe_town`, `probe_zone_world_loads` and `check_zone_scenery` from inside
  it. Rehearsed on a copy of the dev database: `build="9a5023a" min_client=0.9.0 dev_cmds=false
  roamers=on terrain=400x400 cells of 10 m, floor -60, hash 842fd9fb6caf`, `obstacles=48423
  prisms (33683 walk, 36026 sight), hash e0ef54aed177`, `wandering wildlife ... slots=78
  animals=96`, `ledger check mismatches=0`. No migration, no SQL. **Left, the user's:** the
  redeploy (stop, backup, copy, start) and the zip to every tester in the same hour (from the
  first start `13d83f0` is refused at login); then `coldrun_town_checklist.md`. Also left: the
  planner regenerated and republished, and `feat/public-hosting` takes the deploy branch in again
  with its own minimum moved above 0.9.0.
  **DEPLOYED 2026-12-17 22:52 UTC** (R720 boot line `build="9a5023a" min_client=0.9.0
  dev_cmds=false roamers=on terrain=400x400 cells of 10 m, floor -60, hash 842fd9fb6caf
  obstacles=48423 prisms (33683 walk, 36026 sight), hash e0ef54aed177`, `wandering wildlife
  roamers=on slots=78 animals=96`, 4 corpses loaded, nobody online at the stop, `saved=0
  unsaved=0`, `ledger check mismatches=0`). The zip to send is `00daaf6`; `13d83f0` is refused
  at login from now on. `coldrun_town_checklist.md` is runnable.
  **Fixes after the first look, SHIPPED 2026-12-18 (user: "go ahead"), pending the R720 redeploy**
  (user, on the deployed build: crates sunk into each other, flicker at the house corners, "the
  ground tiling is extremely repetitive"). The Blender build checks every piece before it exports
  (`tools/blender/zfight.py`: faces flush in one plane, faces in the ground, a crate or barrel
  sunk into another solid; 5,172 flush faces found, all fixed; signs and wall lanterns had been
  built inside their buildings); cargo placed by footprint; the streets a world-space cobble
  shader (`assets/materials/town_cobble.gdshader`) that never repeats. Minimum client **0.9.1** on
  both sides (a 0.9.0 build draws the crates where the server no longer stands them). Server
  `d8456b8`, client `7f5e7d3`, both pushed; obstacles 48,389 prisms, hash `3b903a5d6776`; the zip
  `builds/ProjectDawn-alpha-7f5e7d3.zip` replaces `00daaf6`. Server 587 unit and 226 world
  tests, all 27 client checks; the unpacked zip boots clean and passes `check_wire_layer`,
  `probe_town` and `check_zone_scenery`; the rehearsal boot read `build="d8456b8"
  min_client=0.9.1 dev_cmds=false`, `ledger check mismatches=0`. No migration, no SQL, no wire
  change. Checklist section 5b (7 rows); testers' row 28m.
- [ ] **More interesting terrain: cliffs and large rocks** *(user, 2026-12-01: "I would really
  like to see some more interesting terrain. some cliffs and large rocks to break up the
  scenery for instance. I think you can tackle this. Let me know when you're ready.")*.
  **Read 2026-12-01, nothing built; four calls wait on the user.** What the code allows today:
  the ground is a 400 x 400 grid of 10 m cells composed from `data/terrain_features.toml`
  (hills, rings, ridges, one rectangular plateau, cuts, rolling noise, the mountains outside
  the edge) by `tools/author_terrain.gd`. A slope past 60 degrees is a face nobody climbs,
  which at 10 m cells is a rise of more than 17.4 m from one grid row to the next, so **a
  cliff made of ground is at least about 18 m high**; anything lower is a steep bank people
  walk up. The ground shader already draws a steep triangle as bare rock
  (`assets/materials/terrain.gdshader`). The rocks that exist are the twelve boulder models,
  2 to 3.5 m across and scattered at half to twice that, none big enough to break a view. So
  there are two tools. **(A) Cliffs in the ground:** escarpments, bluffs, buttes and gorges as
  new feature kinds in the author (a scarp along a line with ramps at its ends so both levels
  stay reachable, a butte with faces all round), 20 to 45 m high. **(B) Large rocks as
  scenery:** crags, slabs, spires and stacked tors 6 to 25 m high from our own Blender
  generator (`tools/blender/gen_rocks.py`), placed by hand at landmarks, in outcrop clusters,
  and along cliff tops and feet to break the 10 m facets; each is an obstacle solid on both
  sides (it stops a body, blocks a spell and a mob's sight, and stops the camera), and nothing
  is stood on. A rock wall lower than 18 m can only be (B). **What it changes in play:** a
  fall costs 2.5% of max HP a metre past the first 2 (20 m is 45%, 30 m is 70%, 42 m kills);
  mobs have no pathfinding, so a mob below a cliff or behind a big rock tries a way round and
  otherwise evades and walks home after 8 s (the standing rule: no kill from a perch), so
  broken ground near a camp means more evades; sight lines break, for spells and for a mob
  noticing you. The author's report already fails on a camp spawn or an NPC off a floor, a
  camp the town cannot walk to, a road too steep and a way out of the zone, and the wildlife's
  roam map is read from the ground at boot. **What it costs to ship:** new terrain and
  obstacle hashes, the minimum client raised (rule L4), the zip and the redeploy together, no
  SQL. **Calls (user):** (1) a sample first, one stretch of country with three or four pieces
  and renders to look at before the whole zone (recommended); (2) new rock shapes from the
  Blender generator rather than the boulders scaled up (recommended: scaled up they read as
  giant pebbles); (3) how deadly: mostly cliffs of 20 to 30 m that hurt badly with a lethal
  one rare and plain to see (recommended), or lethal ones freely; (4) whether a butte's top
  may be reached by a ramp, as a lookout (ground only; a rock is never stood on). If rivers
  or lakes are wanted in this zone, their beds are cut in the same pass ("Water and swimming",
  below).
  **ALL DECIDED 2026-12-01 (user):** (1) a sample first, yes; (2) new rock shapes from the
  Blender generator, yes; (3) "a range of heights up to 30m" (so ground cliffs of 18 to 30 m,
  and anything lower as scenery rock); (4) a butte's top reached by a ramp, yes; and water:
  "lets give water a shot. This zone is our sample zone so it will need one of every mechanic
  we will have in the game."
  **THE SAMPLE BUILT 2026-12-01 on `feat/terrain-sample` (client worktree
  `F:\Projects\Project_Dawn-terrain`, commit `2ca2627`, local, not pushed, nothing merged,
  exported or deployed), shown to the user as four renders
  (`F:\Projects\terrain_sample_renders`), waiting on their eye.** In the north-east meadows,
  between the Shallow Graves, the Spider Copse and the ridge: **the Long Scar** (a scarp 460 m
  long, its cliff facing south, 21 to 31 m along its length, the high ground falling away
  north at about 9 degrees, its ends fading into banks that are the ways up); **Watch Rock**
  (a butte 22 m high with a top 60 m across and one causeway up its north-east side, a
  lookout); **Scar Tarn** (a lake under the Scar, its level at 29 m, six metres deep, the
  shore about 150 m across, water drawn); **25 crags** stood by hand (along the Scar's foot
  and lip, round Watch Rock with a broken tower on its rim, by the tarn, and the Meadow Tor,
  five standing together, the tallest about 28 m). How: the terrain author has three new
  shapes (`scarp`, `butte`, `lake` in `data/terrain_features.toml`; a scarp's step is a true
  step between grid vertices, so its triangles are faces wherever the rise passes 17.4 m; a
  lake is set after the rolling ground so its shore is level, and ground well above the shore
  is left alone so a cliff runs down to the water); `ZoneWater` lays the surface over every
  grid cell with ground below the level (`ZoneLayout.WATERS`, `assets/materials/water.gdshader`:
  clear in the shallows, dark in the middle, small ripples), and nothing is planted under it;
  six crag models from `gen_rocks.py` (7 to 19 m high at scale 1, one convex solid each, about
  55 triangles), stood from `ZoneLayout.ROCKS` by `ZoneFlora` into the same batches as the
  scatter, so the obstacle bake reads them as it reads a boulder; `tools/survey_ground.gd`
  prints the composed ground over a map rectangle, for choosing sites. The author's report is
  clean (every camp spawn on a floor, every camp walked to, nobody out of the zone, 51.1% of
  the plate walked, as before), and the scenery and z-fighting checks pass (the per-cell
  variant cap now skips kinds stood by hand). **Not done on the branch, on purpose until the
  look is approved:** the server's `terrain.toml` and the obstacle export (so the terrain,
  obstacle and constant lockstep checks fail there), the server's tests on the new ground
  (the cliff, the pass, the perch, the roam map), the minimum client, a checklist. **What a
  player would meet today:** the tarn's water is drawn only, so a body walks its bed under
  the surface (swimming is the entry below); the crags are solids nobody stands on; a fall
  from the Scar costs what its height costs (its lip is up to 36 m over the tarn's bed).
  **My read of the renders:** the pieces work and sit together; the butte is a plain block
  at 10 m cells and leans on the crags round it; the whole is modest against 4 km of meadow,
  which is the question for the user (bigger pieces, more of them, or both) before it is
  carried across the zone.
  **The look APPROVED 2026-12-01 (user: "all 4 sample renders look great! nice work."), and
  the server side of the sample done the same day, local only.** Server worktree
  `F:\Projects\server-terrain` on `feat/terrain-sample`: `terrain.toml` (hash
  `760eb831ad54`) and `obstacles.bin` (45547 prisms: 30553 walk, 32921 sight; hash
  `e0070624c2e7`) exported from the client branch, which carries the same obstacle bytes.
  The whole server suite passes on them with no test changed (512 unit, 210 world: every
  camp spawn on a floor, nobody out of the zone, no pocket a body could be put in, every
  roam region with room), and all 22 client checks pass against that worktree. **Before it
  can ship:** the minimum client raised on both sides (rule L4), a checklist, the zip and the
  redeploy together. **Found:** the server takes the tarn's bed for ordinary ground, so
  wandering animals and players can walk through the lake under its surface; the tarn should
  not ship before the server knows water (the entry below). **Open (user):** carry the
  cliffs and rocks across the rest of the zone next, or design swimming first (recommended).
  **DECIDED 2026-12-01 (user): "design swimming first".** The design is the entry below; the
  rest of the zone waits behind its decisions.
  **THE REST OF THE ZONE BUILT 2026-12-01 (user, after swimming slice 1: "excellent. lets keep
  building") on `feat/terrain-sample` in both repos, local, pending the same ship as the
  sample and swimming slice 1** (client `9dfe126`, server `de219a8`; nothing pushed, merged,
  exported or deployed; renders in `F:\Projects\terrain_sample_renders\rollout_pass_1` and
  `rollout_pass_2`; `terrain_and_swimming_checklist.md` is 44 rows, its section 7 the new
  ground). **Ground** (`data/terrain_features.toml`): the Giant's Steps (two scarps one
  behind the other in the north-west meadows, 18 to 26 m, facing south-west over the barrow
  track), the Barrow Scar (a bench on the western hills' flank south of the bone fields, 20 to
  28 m, facing east), the Sour Shelf (under the southern mountains, 18 to 24 m, facing north
  to the Festering Mound), the Greywood Stair (in the western wood, 19 to 27 m), and two
  buttes with a causeway: the Anvil (south-west, 25 m, a top about 100 m across) and the
  Crow's Stack (the eastern wood, 28 m, over the pines). No cliff stands within 450 m of the
  town (a level 1 dies of a fall from about 16 m) and none on a camp's own ground. **Rocks**
  (`ZoneLayout.ROCKS`, 25 to 199): along every new cliff's foot and lip; along the foot of
  the Wraith Gate cliff and both feet of the ridge (the pass's two mouths flanked, its floor
  left clear); tors and standing stones across the open country (the Sheepstones, the Boar
  Stones and the Old Men near the town, the Gnoll Teeth on the flats, the old rocks behind
  Rotfang's den, the Teeth across the war camp vale's mouth, the Crown on the western hills'
  skyline with a spire of about 30 m, the Grey Sisters in the wood); and beside the three
  road doors. **Tools:** the terrain author's report has a rocks section (FAIL on a rock
  outside the edge, in the town, on a road, on a camp's spawn ground or an NPC, in a set
  piece's clearing or in swimming water), `tools/suggest_cliff_rocks.gd` finds a cliff's foot
  on the composed ground and prints rows for it, and nothing is scattered inside a stood
  rock's footprint (no tree through a crag). **Server:** `terrain.toml` (hash `aa24e556d127`)
  and `obstacles.bin` (45420 prisms: 30570 walk, 32794 sight; hash `9e5b8d857cba`)
  re-exported, no code and no test changed; the whole suite passes on the new ground (523
  unit, 211 world: every camp spawn on a floor, nobody out of the zone, no pocket, every roam
  region with room); the author's report is clean (every camp walked to, the roads as steep
  as before, the mountains and the ridge's crest unreached); all 23 client checks and the
  town, swimming, obstacle, plate-edge and camera probes pass. **Corrected:** the crag models
  are 4.5 to 14 m high at scale 1, not the "7 to 19 m" the sample's notes said (the Meadow
  Tor's tallest is about 17 m, not 28). **Exploit lens:** the new tops are perches like the
  plateau's and the same rule holds them (a mob that cannot reach its target evades after a
  second and walks home after eight); a cliff is a way down and out of a fight and never a
  way up; rocks are solids on both sides at one body radius, so nowhere a player fits and a
  mob does not; the server's own tests hold the edge with the new ground against it.
  **Flagged:** the mountains' foot away from the doors is still one unbroken cliff; ten rocks
  first set on the ridge's crest were taken out (the crest is outside the walkable edge, and
  all scenery keeps inside it); the rocks along the 60 m Wraith Gate cliff are small against
  it; nobody has walked any of it. **To ship (the user's word):** the minimum client raised
  on both sides (rule L4), both branches merged, a zip and the redeploy together.
  **Not shipping yet (user, 2026-12-01, asked whether to ship the terrain, swimming and air
  in one zip and one redeploy: "we arent dont yet").** The side branches stay local and
  nothing is merged, exported or deployed until the user says the build is done.
  **The mountains' foot broken up and the Wraith Gate cliff dressed, 2026-12-09 (user, on the
  next terrain steps: "This all sounds great. Go ahead."), on `feat/swimming-air` in both repos,
  local** (client `0e1ad07`, `5ee4929`, `a674154`; server `6d54d45`, `3a2347a`; session note
  `session_2026_12_09_swim_glide_pose_relay.md` sections 6 and 7). The cliff that closes the
  zone varies along its length (about 30 to 85 m, buttresses on top), scree aprons up to 20 m lie
  at its foot in stretches (none within 150 m of a door), and 546 large crags stand in clusters
  all round it (`suggest_cliff_rocks.gd`'s new foot mode); the first 10 m past the edge still
  rise 30 m, so every triangle across the edge stays a face. The Wraith Gate's foot has 26 crags
  at two to three times life in place of its life-size ones. `check_zone_scenery.gd` now holds
  each hand-placed rock to its own sink. Hashes: terrain `eb112b5511cc`, obstacles
  `10ee8623f3e9` (44,728 prisms). The author's report is clean, the server suite (539 unit, 219
  world) and all 23 checks green; renders in `F:\Projects\terrain_sample_renders\mountain_foot`
  and `\wraith_gate`; `terrain_and_swimming_checklist.md` section 8 (7 rows). **The river
  DESIGNED the same day: `docs/design/rivers_and_currents.md`, seven decisions waiting on the
  user (its section 8), nothing built**: a sloped water along a line, a current that carries
  swimmers (never waders, fliers, pets, corpses or bags) under two hard rules (a fresh swimmer
  always makes headway; swim plus current never beats a run), falls into pools deep enough to
  catch a body, fords where crossings are needed, and the current never training Swimming.
  Recommended site: a stream of about 600 m from the eastern range's foot into Scar Tarn. No
  wire change. Then, by the agreed order, a fuzz hour on the `walk` target.
  **The fuzz hour RAN 2026-12-09** (WSL, on server `3a2347a`, before the river): `walk` 12.6
  million walks, `handle_arbitrary` 13.5 million messages, `decode_and_handle` 19.7 million, no
  crash, timeout or out-of-memory. **ALL SEVEN river decisions DECIDED the same day (user: "All 7
  sound great. Go ahead."), each as recommended, and the river BUILT, local on
  `feat/swimming-air`** (server `b701903`, client `74a079e`; no wire change, no migration;
  `terrain_and_swimming_checklist.md` section 9, 11 rows; the design's section 9 "As built";
  rule A10). **The Coldrun**: about 390 m from a spring at the eastern range's foot (map
  (1530, 590)) to a new lake, **Coldrun Mere** (map (1160, 732), level 22.5), 24 m wide, falling
  10.1 m, 0.8 to 1.2 m/s, a ford at map (1335, 698), a chute of 3.2 m into a 3 m pool. Not into
  Scar Tarn (it sits in a hollow, and the valley east of it is below its level) and not 600 m
  (the walkable ground is no longer); no true fall (the ground allows 3.2 m, and on 10 m cells
  anything under about 18 m is climbed, so the chute is swum down and up). The river decides
  the level within 2.25 half widths of its line, before any lake. The current carries a swimmer
  (a lingering one too) and nothing else, is added before the plate's edge, the solids and the
  slope rule, is at most 1.3 m/s (a fresh swimmer makes headway, a master is never faster than a
  run; held at load), and never trains Swimming (a roll needs a stroke). The client's body
  predicts it, the surface slopes with the level and its ripples run downstream. The walk soak
  lays a river across half its watered grounds; its first run found its own still-water rule
  too strict on a sloped river (a step upstream into deeper water lifts the body by the
  surface's rise), not a server fault. Hashes: terrain `f38b0f870655`, obstacles `c10b33f44688`
  (44,720 prisms); boot line `water waters=2 (Scar Tarn, Coldrun Mere) rivers=1 (the Coldrun)`.
  Tests: six server unit tests on the river, three on the swimming step, one end to end (carried
  at the current's rate, headway upstream), `probe_river.gd` (15 checks); three planted faults
  each caught; the server suite (547 unit, 220 world), fmt and clippy clean; all 23 checks and
  all 38 probes green against the branch. Renders: `F:\Projects\terrain_sample_renders\river_v2`.
  **Flagged:** no foam; the soak bounds the drift from above only, so a current that carried
  nobody is caught by the unit and end-to-end tests, not the soak.
  **Next, the user's order (2026-12-09: "go ahead with 1 then 3", and the foam to a Fable
  session):** (1) a second fuzz hour on `walk`, now with rivers: its first run found within 44 s
  that the soak's wade-in rule assumed every water's edge is closed (a body far off a tiny random
  plate walked into a river standing over the floor); not a server fault, since the compiled
  waters are held closed, and the soak now judges the lift against the surface (server
  `d26ce3b`); the hour reran on it, clean (19.5 million walks). (2) Foam at the chute and the mouth, handed off:
  `docs/design/handoff_river_foam.md` (client only, its own worktree `feat/river-foam`). (3)
  **Standing on scenery DESIGNED: `docs/design/standing_on_scenery.md`, seven decisions waiting
  on the user (its section 8), nothing built**: a standable flag on flat-topped pieces, the floor
  under a body asked with the body's own height (TrinityCore's `Map::GetHeight` shape), a solid a
  wall only where it meets the body's span (so bridges and arches can be walked under), a 0.5 m
  step, the jump simulated by the server (the `jumping` flag starts a jump from the ground and
  nothing else), mobs stepping up but never jumping (the evade rule covers a jumped-to perch), a
  bridge over the Coldrun and the dais and steps made real first; no wire change.
  **ALL SEVEN DECIDED 2026-12-09 (user: "yes to all seven, go ahead and build it"), each as
  recommended, and slices 1 and 2 BUILT the same day on `feat/swimming-air` in both repos,
  local** (server `ec8f09c`, `fa5af01`, `915063f`; client `a2465f9`, rule A11 `1864c44`;
  `standing_on_scenery_checklist.md`, 36 rows, `6748cce`; no wire change, no migration; the
  design's section 9 "As built"). The obstacle file (version 2) carries a standable flag; a
  body's span decides what meets it (a solid with its base 2 m or more over the feet is walked
  or swum under; any other column meets it from the ground up; a standable top meets it only
  above the 0.5 m step), the floor is the higher of the ground and a standable top within the
  step, and a top over the head is a ceiling. The server simulates the jump (7 m/s, 20 m/s²,
  the exact parabola: 1.225 m), taken only from a footing and not afloat, flying, dead, rooted,
  stunned or mezzed; a fall counts from its top. Mobs and pets step up and walk under by the
  same rule and never jump. The client's body mirrors it (`check_obstacle_rule.gd` replays the
  server's step, top and ceiling answers); the remote hop is retired (the arc arrives in the
  Positions). Content: a bridge over the Coldrun, two lookout tors of three tiers, the
  Ossuary's dais, the Wraith Gate's and the crypt's steps; obstacles 44,742 prisms.
  `tools/check_standables.gd` (now 24 checks) holds every top reachable, leavable, dry, out of
  the client's jump band and hiding nothing; `nobody_jumps_out_of_the_zone` runs the real
  step from every walkable triangle with the jump held. Tests: eleven new server tests, the
  walk soak with standable blocks and bridges, `probe_standing_on_scenery.gd`; the suite 559
  unit and 220 world, fmt and clippy clean; all 24 checks and 39 probes green. Found on the
  way: the river test measured the current by the wall clock and failed 1 run in 3 on a loaded
  machine (the world loop delays a late tick); it now measures per tick. Renders:
  `F:\Projects\terrain_sample_renders\standing_pass_1`. **Flagged:** `place` does not know the
  zone's edge (a body moved out of a crag at the mountains' foot could be set past the face;
  closed 2026-12-10, below); the client's jump peaks at 1.28 m against the server's 1.225
  (closed 2026-12-10, below); a refused jump still sends the `PlayerJumped` cue; no integration test of a mob below a tor;
  upstairs is slice 3, later.
  **Fuzzed 2026-12-10 (user: "Go ahead with fuzz"), local on `feat/swimming-air`:** six hours of
  the `walk` target; the first five each stopped on a find, the sixth (server `ad861c7`) ran
  clean, 12.4 million walks. Fixed, each with a test that fails without it: a step bent along a
  hillside onto a block's edge stands on the block (`927caf2`); a step up a ramp under a deck
  stops before the head meets its underside, players and mobs (`2786de2`; the client's body
  walked right up through such a deck and now stops too, client `e0e9a6d`); `place` judges a
  spot where the body comes to rest on the tops within a step (`492169c`); a jump held by an
  underside under deep water's floating height is afloat (`ad861c7`). The soak's own rules were
  corrected twice (`21a86cb`, `492169c`). None was usable by a plain player. Session note
  section 13; rules A7 and A11.
  **Two flagged gaps closed and the tors rebuilt 2026-12-10 (user: "fixes first, then the
  tors"), local on `feat/swimming-air`:** `place` takes only a spot the body could walk to
  from where it was asked (`Terrain::walks_to`), so a body put out of a crag at the mountains'
  foot is no longer set on the cliff top outside the zone (41 of 237,947 measured before, 0
  after; server `8284449`, tests `a_body_put_out_of_a_rock_at_a_cliff_foot_is_not_put_on_the_cliff_top`
  and `nobody_is_put_out_of_the_zone`; rule A6); the client's jump peaks at the server's
  1.225 m (was 1.283; client `27dffca`, a probe check). The two lookout tors are eleven rocky
  tiers (alternating 0.8 to 0.85 m jumps and 0.45 m steps, the top about 7.3 m up, the base
  about 21 m across, slabs and boulders round the foot; client `5729480`, `2de4803`); obstacles
  44,794 prisms, hash `335b84d5bbdb`; `check_standables` 59 tops clean; the checklist is 37
  rows (`e57ab0a`). Server suite 566 unit and 220 world, all 24 client checks green. Session
  note section 14; renders `F:\Projects\terrain_sample_renders\tors_pass_3b`.
  **Stone spires on the tors 2026-12-10 (user: "add the stone spires to the tors"), local on
  `feat/swimming-air`** (client `68a6366`, server `eab1d9a`): twelve weathered pillars on the
  tiers from the third up, rooted down to the ground (the bake makes a solid stop a body only
  when its underside is near the ground, so a spire standing on a high tier alone was walked
  through), each leaving 0.9 m to every tier above it. New `tools/check_tor_climb.gd` (in
  `check_all`, now 25 checks; rule A11) walks a body up each tor and requires every top
  reached; it caught a spire that cut off the Shepherd's Tor's upper tiers. Obstacles 44,806
  prisms, hash `5040e694d485`; the checklist 39 rows. Server suite 566 unit and 220 world, all
  25 client checks green. Session note section 14, item 5.
  **Every solid in the zone checked for floating 2026-12-10, and the bake fixed** (user:
  "check every piece in the zone for that", then "go ahead with the bake fix and the check";
  client `16bdc63`, server `17c9643`, local): ten solids on the Ossuary's dais (rim spires,
  arch piers, fallen stones) were walked through, and a body could stand inside a spire,
  since the dais became a floor on 2026-12-09, because the bake measured them from the
  hillside under it. `ZoneObstacleBake.floor_under` now measures a solid from the highest
  standable top under it within 1 m of its underside (13 solids changed, all the
  Ossuary's); `check_standables` gained ON (every solid a body on a top would run into is a
  wall; fails on the ten with the old rule); `tools/scan_floating_solids.gd` lists the 34
  head-height bits over the ground the bake walks under by its rule (left as they are).
  Obstacles 44,806 prisms, hash `25838318e67a`; rule A11; checklist 40 rows. Server suite
  and all 25 client checks green. Session note section 14, item 6.
  **MERGED, PUSHED AND EXPORTED 2026-12-10 (user: "I would like to play this on our regular
  server by morning", then "lets get everything current!"), pending the R720 redeploy and the
  playtest.** Everything on `feat/swimming-air` (the cliffs, crags, mountains' foot, the two
  lakes and the Coldrun, swimming slices 1 and 2 with air and drowning, the glide and the dive
  key, the pose relay, standing on scenery with the server's jump, the tors and their spires,
  the bake fix) is on both deploy branches, pushed: server `bf11514`, client `cc3309f`. The
  minimum client is **0.5.0** on both sides (test
  `the_compiled_minimum_is_above_the_last_build_without_the_water`), so the `fb88546` zip is
  refused at login from the redeploy on. Wire `PD_W0033`, no migration, no SQL. The zip:
  `builds/ProjectDawn-alpha-cc3309f.zip` (stamped `cc3309f`, a release export, DLL `7852c56e`
  built from the deploy branch), exported from a clean detached worktree so the user's
  uncommitted `town_rebuild_checklist.md` edit stayed untouched (its `debug.log` header reads
  `branch HEAD`). Unpacked and run: a clean headless boot, and the wire-layer check, the
  standing, pose-relay, breath-bar, swimming, river, town and plate-edge probes and
  `check_standables` all pass from inside it (two probes crash in the engine's teardown after
  every check passed, a camera leaked at exit; not the game). Verified on the deploy checkouts:
  all 25 client checks, fmt, clippy and the whole server workspace (567 unit, 220 world, auth,
  ledger, migration, protocol). Rehearsed on a copy of the dev database: boot line
  `build="bf11514" min_client=0.5.0 dev_cmds=false roamers=on terrain=400x400 cells of 10 m,
  floor 0, hash f38b0f870655 obstacles=44806 prisms (30554 walk, 32174 sight), hash
  25838318e67a`, then `water waters=2 (Scar Tarn, Coldrun Mere) rivers=1 (the Coldrun)`,
  `ledger check mismatches=0`. The tester README and checklist in the zip are rewritten for it
  (30 rows). Not in it: the Gnome animation branch (another session's, and it needs the pose
  relay's capsule poses handed to its clips first). Left: the redeploy (the usual stop, copy,
  start; the boot line above) and the zip to every tester in the same hour; then
  `terrain_and_swimming_checklist.md`, `swimming_air_checklist.md`, `pose_relay_checklist.md`
  and `standing_on_scenery_checklist.md`. `feat/public-hosting` merges the deploy branch in
  again (its convention). Session note section 15.
  **DEPLOYED 2026-12-11 16:27 UTC** (R720 boot line `build="bf11514" min_client=0.5.0
  dev_cmds=false roamers=on terrain=400x400 cells of 10 m, floor 0, hash f38b0f870655
  obstacles=44806 prisms (30554 walk, 32174 sight), hash 25838318e67a`, then `water waters=2
  (Scar Tarn, Coldrun Mere) rivers=1 (the Coldrun)` and `wandering wildlife ... roam_map_share=50.8%`;
  nobody online at the stop, `saved=0 unsaved=0`; no migration error, `ledger check
  mismatches=0`; the host's `.env` still asks for 0.1.0 and is overruled with the warning). The
  zip to send is `cc3309f`; `fb88546` is refused at login from now on. The four sheets are
  runnable. The user played on the zip the same morning: smooth (a slowdown first seen came from
  running the game from the editor beside Monsters & Memories and the animation session's
  checks, not from the build).
  **Every object stood on, BUILT 2026-12-11 on `feat/swimming-air` in both repos, local,
  pending the ship and the playtest** (user, on the deployed build: "characters dont appear to
  be able to jump on top of some objects still, like walls and barrels", then "If it is an
  object of any size, the player can stand on it", "we arent trying to achieve realism", and
  on keeping tree crowns walk-through: "that is something a player should pass through";
  server `034b878`, client `45992fc`; `standing_on_scenery_checklist.md` section 9, 13 rows;
  session note `session_2026_12_11_stand_on_everything.md`). Decision 1 of
  `standing_on_scenery.md` reversed: every solid that stands in a body's way is a floor, flat
  at its highest corner whatever its shape (crates, barrels, walls, boulders, crags, carts,
  roofs, trunks); a tree's crown, a lintel or a lantern stays walk-through. Only the bake
  changed (`ZoneObstacleBake`): the server and the client read the flag from the obstacle file,
  no wire change. A solid is judged from the floor it rests on, which can be another solid's
  top (a merlon on a wall, a crate on a crate, a roof on its room, an arch stone sunk into its
  pier). Obstacles 44,892 prisms, 31,380 stood on, hash `46f73ed1402d`; the terrain hash
  unchanged. **Exploit lens:** a new server proof, `nobody_climbs_out_of_the_zone`, reads every
  chain of jumps over the tops generously (the jump's whole 1.225 m lift, a Selo's-hasted run
  over its airtime, ledges carried on from) and finds no way out of the zone (it reaches 19,068
  of the 31,380 tops); `a_stair_up_a_cliff_is_a_way_out` plants a stair of crates up a cliff
  and requires the proof to find it. A mob's reach is 3D (1.8 m), so it still hits a body on a
  crate beside it, and one it cannot reach evades and gives up (C5): a top is a way out of a
  fight, never a way to kill from. Tests: the server suite (570 unit, 220 world, the rest),
  fmt and clippy clean; all 25 client checks and all 39 probes (the town and world-loads probes
  now ask as a body on the ground, since a roof is a floor now). The minimum client is
  **0.5.1** on both sides, so the `cc3309f` zip, which stops at every barrel the server lets a
  body climb, is refused once this ships. Rule A11 rewritten.
  **MERGED, PUSHED AND EXPORTED 2026-12-11 (user: "Go ahead with merge, push and export the
  zip"), pending the R720 redeploy and the playtest.** Both deploy branches fast-forwarded and
  pushed: server `034b878`, client `b0a93c5` (the deploy branch's records merged into the side
  branch first). The zip `builds/ProjectDawn-alpha-b0a93c5.zip` (stamped `b0a93c5`, a release
  export from a clean detached worktree, DLL `7852c56e` unchanged, no wire change) replaces
  `cc3309f`; unpacked, it boots clean headless and passes `check_wire_layer`,
  `check_standables` (31,380 tops, 0 failures) and `check_tor_climb` from inside the pack.
  Verified on the deploy checkouts: the whole server workspace (570 unit, 220 world, the
  rest) and all 25 client checks. **Left, the user's:** the redeploy (stop, copy, start; no
  migration, no SQL; the boot line must read `build="034b878" min_client=0.5.1` and
  `obstacles=44892 prisms (31380 walk, 32174 sight), hash 46f73ed1402d`, the terrain hash
  unchanged at `f38b0f870655`) and the zip to every tester in the same hour; then
  `standing_on_scenery_checklist.md` section 9.
  **DEPLOYED 2026-12-12 14:23 UTC** (R720 boot line `build="034b878" min_client=0.5.1
  dev_cmds=false roamers=on terrain=400x400 cells of 10 m, floor 0, hash f38b0f870655
  obstacles=44892 prisms (31380 walk, 32174 sight), hash 46f73ed1402d`, the `water` line,
  nobody online at the stop, `saved=0 unsaved=0`, one corpse loaded, `ledger check
  mismatches=0`). The zip to send is `b0a93c5`; `cc3309f` is refused at login from now on.
  `standing_on_scenery_checklist.md` section 9 is runnable.
  **Two fixes after the ship, BUILT 2026-12-12 on `feat/swimming-air`, local** (user: "Go
  ahead with 1 and 2"; server `c084a90`, client `48df50c`; server only, no wire change, no
  zip; rides the next redeploy). (1) **Only a jump the server took is shown:** the cue went
  out on the `jumping` flag's edge, so a press the server turned down (in the air, afloat,
  rooted) still showed peers a hop; the movement step now marks a jump it takes and relays
  that one. (2) **A mob below a top really gives up (an exploit, older than the build, made
  common by it):** a new integration test with a Cleric on a 2.6 m crate found the mob
  circling the crate for good (each lap it swung wide at a corner, ran back in clear for a
  second and its stuck clock started over), so it never gave up or healed, and a Smite
  landed 18 s in: a free chip from the top. A step now counts toward the clear second only
  with the whole way to the goal open, and a glance never does; the mob gives up after 8 s,
  walks home and heals. Tests: the crate fight (fails on the old code), a unit test of each
  rule, the walk soak holding the jump mark (two planted faults caught); the whole suite
  green, 570 unit and 221 world. Rules A11 and C5; two rows in
  `standing_on_scenery_checklist.md` section 9.
  **The mob soak, BUILT 2026-12-12 (user: "Fucking cool. Lets get after it."), local on
  `feat/swimming-air`** (server `8b80bad`, client `0318b68`; server only, rides the same
  redeploy). Players have had a soak since 2026-11-30; mobs had none, which is how the crate
  hole lived until a hand-written test found it. `world/fuzzing/mobs.rs` (fuzz target
  `mob_chase`) plays random chases through a mob's real AI step on the walk soak's grounds plus
  a tall perch or two: a wounded mob set on a player standing on the ground or a top, who moves
  now and then. Every tick: out of every solid at its own height, out of swimming depth, on a
  floor, never climbed more than a step, swinging only within reach; a chase of a player who
  stands still ends within the stuck clock's bound; a walk home ends at home, healed. 1,000
  chases in every `cargo test` (20,000 on request, clean; a failure prints its bytes to
  replay); eight planted faults each fail it. **Two finds, both fixed, each with a test that
  fails without the fix:** (1) a mob under a bridge its target stood on stood there for good,
  neither evading nor giving up, open to a second player beside it (a step aimed straight up
  now counts as held); (2) a mob stepping off a top more than a step high ended overlapping the
  top's side and was shoved 1.5 m in its next tick by the placement search (it slides clear by
  the overlap now, or does not step). The whole suite green, 571 unit and 222 world. Rule C5;
  a checklist row.
  **Fuzzed the same day (WSL, five hours of `mob_chase`; the `walk` target's hour beside the
  first ran clean, 6.1 million walks), local on `feat/swimming-air`, server `31b9238`, client
  `b631d1c`.** Four stops, three in the game, all the same hole (a mob that neither reaches its
  target nor gives up, so it can be hit for free), each fixed with the fuzzer's input kept as
  `the_chases_the_fuzzer_found_keep_the_rules`, failing with its fix removed: (3) beside a
  crate a step over its spot, the ground falling away toward it, the slide off the top pushed
  the mob back where it began, or round a loop of a few steps, every step judged clear; the
  slide must now leave it a real step's worth along its aim, or the step is held (`feddee0`);
  (4) held along a wall, it worked a metre closer, which cleared its stuck clock, drifted back
  out and was held again, a five-second lap that never let the clock reach eight; a clock
  cleared by progress now leaves a mark, and one that starts again on the same goal within 8 s
  counts progress from it (`5789687`). The fourth stop was the soak's own setup (a home packed
  in by perches, where `place` found no floor and handed back a point inside a solid, which no
  zone spawn can be; the soak rejects such a home, `31b9238`). The fifth hour ran clean: 6.7
  million chases. The suite green (572 unit, 222 world), 20,000 chases clean, fmt and clippy
  clean. Rule C5 and the design's section 11 have them. **Ship with build `31b9238` or later.**
  **Foam on the Coldrun, BUILT 2026-12-12 (user: "Lets see the river foam"), local on
  `feat/swimming-air`** (client `79ef76e`; client only, drawn only, no server, wire or lockstep
  change; it rides the next zip). Where the chute lands in its pool and at the mouth into the
  mere: spots derived from `ZoneLayout.RIVERS` alone (`ZoneWater.foam_spots`: the foot of every
  reach steeper than the author's `RIVER_STEEP_GRADE`, and every mouth), handed to every water
  surface as uniforms and faded per pixel in `water.gdshader` (28 m into the pool, 6 m up the
  chute, 18 m from the mouth, 5 m up the river; scaled by the current), broken up by value noise
  streaked along the current and carried down it with the ripples. Per pixel because the grid's
  10 m cells would show their triangles in a 20 m fade (the handoff's per-corner weight). Lit by
  the scene, dim at night; no particles. `tools/probe_river_foam.gd` (16 checks; a planted
  zero-strength fault fails three); all 25 checks and 40 probes green against server-terrain;
  renders in `F:\Projects\terrain_sample_renders\river_foam_v2`, approved ("good work").
  Three rows in `terrain_and_swimming_checklist.md` section 9.
  **MERGED, PUSHED AND EXPORTED 2026-12-12 (user: "Go ahead and ship what is build"), pending
  the R720 redeploy and the playtest.** Both deploy branches fast-forwarded to
  `feat/swimming-air` and pushed: server `31b9238` (the two fixes after the ship, the mob soak
  and its three fuzz finds), client `495dd42` (the foam, the records, two rows on the testers'
  sheet: the foam, and a creature giving up below a rock). No wire change, no migration, no SQL,
  the minimum client unchanged (0.5.1), so the `b0a93c5` zip still logs in (without the foam).
  On the deploy checkouts: fmt and clippy clean, the whole server workspace green (572 unit,
  222 world, the rest), all 25 client checks. The zip `builds/ProjectDawn-alpha-495dd42.zip`
  (42,251,590 bytes; stamped `495dd42`, a release export from a clean detached worktree, the DLL
  `7852c56e` unchanged), unpacked: a clean headless boot, and the foam probe, the wire-layer
  check and the standing probe pass from inside it. **Left, the user's:** the redeploy (stop,
  copy, start); the boot line must read `build="31b9238" min_client=0.5.1 dev_cmds=false`, the
  terrain and obstacle hashes unchanged (`f38b0f870655`, `46f73ed1402d`), `ledger check
  mismatches=0`; then the zip to the testers.
  **DEPLOYED 2026-12-13 02:09 UTC** (R720 boot line `build="31b9238" min_client=0.5.1
  dev_cmds=false roamers=on`, terrain `f38b0f870655`, obstacles `44892 prisms (31380 walk,
  32174 sight), hash 46f73ed1402d`, the `water` line, nobody online at the stop, `saved=0
  unsaved=0`, one corpse loaded, the ledger's sweep `carried=230 deleted=230`, `ledger check
  mismatches=0`). The zip to send is `495dd42`; `b0a93c5` still logs in.
  **Superseded 2026-12-22 by the valley** (its entry, by the camps'): the ground this entry
  describes is gone; the rules it set stand.
- [ ] **Water and swimming** (breath, drowning) *(split out of the weather line 2026-12-01;
  user: "You will also have to tackle swimming at some point.")*. Not designed, nothing built
  on either side: no water exists in the zone, the server knows one ground height per spot
  and no water level, and the terrain author composes nothing below the floor at 0. What is
  written so far: a Swimming passive with a breath meter
  (`docs/concepts/passive_skills/utility_passive.md`: trained by time underwater, a
  Kel`varath bonus) and a +5 Swimming racial start in `docs/design/race_stats.md`; the height
  model's design lists water as not covered. What a design has to settle: where water is (a
  level per lake or river reach, data the server compiles in as it does the ground), movement
  in it (the server carrying a swimmer in 3D between the bed and the surface, as it carries a
  flier, at a speed from the skill), breath and drowning on the server, a fall into deep
  water (EQ: no damage, so a lethal cliff over water becomes a safe way down, on purpose or
  not at all), what a mob does at the shore, casting and fighting while swimming, and the
  client's water surface, underwater tint and breath bar. A wire change, both sides. Pairs
  with the terrain entry above: river beds and lake basins are cut by the terrain author.
  **Direction 2026-12-01 (user): "lets give water a shot. This zone is our sample zone so it
  will need one of every mechanic we will have in the game."** So the starting zone gets
  water and, in time, swimming. The first water is drawn on the terrain sample's branch
  (Scar Tarn: the bed dug by the author's new `lake` shape, the surface by `ZoneWater`); the
  server knows the bed only, so a body walks it under the surface until swimming is designed
  and built. The design (a doc with the calls above) is the next step here, not started.
  **DESIGNED 2026-12-01 (user: "design swimming first"): `docs/design/water_and_swimming.md`,
  nine decisions waiting on the user (its section 8), nothing built.** Water is data both
  sides hold (a level per lake). A body wades where the water is shallower than 1.3 m and
  floats where it is deeper; the server carries a swimmer in three dimensions between the bed
  and the surface, as it carries a flier, at 35% of run speed rising to 70% with a Swimming
  skill (P99's cap, `5 x level + 5`, at most 200). Air: 30 seconds rising to 90 with skill,
  then drowning damage that doubles every two seconds (an amount, like the fall rule). A fall
  into water 2 m deep or more costs nothing. Land mobs stop at the shore and evade, so the
  water is an escape and never a place to kill from; pets swim with their owner; a corpse
  sinks to the bed. Slices: swimming without air first (no wire change, ships with the
  terrain), then air, drowning and the skill (one new message, a bump day). An eleven-point
  exploit ledger; the one new idea in it is that water is a road, so the author's walk report
  and the server's walk-out test must learn to swim. Researched: EverQuest's own air and
  drowning numbers are not in any source reached, so the numbers are ours; WoW's are (67% of
  run speed, 60 seconds of air in the original game, mobs that cannot swim evading at the
  shore).
  **ALL NINE DECIDED 2026-12-01 (user: "yes to all"), each as recommended:** swim where you
  look, Space rises; 35% to 70% of run speed by skill; air 30 to 90 seconds by skill;
  drowning an amount that doubles every two seconds; a fall into 2 m or more of water costs
  nothing; land mobs stop at the shore and evade, pets swim with their owner; fighting and
  casting allowed, no sitting; corpses sink; slice 1 (swimming without air, no wire change)
  ships with the terrain and slice 2 (air, drowning, the skill) at the next bump day.
  **SLICE 1 BUILT 2026-12-01 on `feat/terrain-sample` in BOTH repos, pending the merge, the
  export and the redeploy together, and the playtest** (server `50cad77` in
  `F:\Projects\server-terrain`, client `6db0268` in `F:\Projects\Project_Dawn-terrain`,
  committed locally, not pushed, nothing merged, exported or deployed;
  `terrain_and_swimming_checklist.md`, 31 rows, on the client branch; no wire change, no
  migration). **Server:** `data/waters.toml` and `world/water.rs` (a level over whatever
  ground lies below it within reach of a centre; `FLOAT_DRAFT` 1.3 m, `CUSHION_DEPTH` 2 m,
  `SWIM_SPEED_SHARE` 0.35), carried by the terrain (`Terrain::water_level`, `float_height`;
  the compiled ground has the compiled waters, a test's ground has none unless it asks). The
  movement step has a swimming branch: a body at or under the floating height over water
  deeper than its draft is carried in three dimensions at 35% of its run speed, clamped
  between the bed and the floating height whatever vertical is sent; a walker stepping into
  swimming depth is afloat; a fall that reaches 2 m or more of water ends afloat at no cost
  and shallower water catches nothing; ground standing above a swimmer is climbed by the
  slope rule or holds it (a face is a wall from the water too); leaving over low ground is a
  fall like any other. The Move handler keeps a swimmer's vertical (clamped to one length)
  and still zeroes everyone else's; Sit is refused with "You cannot sit while swimming."
  A land mob's step into swimming depth is refused exactly as a step up a face is, so the
  stuck clock and the evade rule hold at a shore; a pet is carried at the floating height;
  the roam map leaves swimming depth out; the zone's walk-out test reads a vertex under
  swimming depth at the floating height (water is a road). **Client:** the body predicts the
  same step (`player.gd` `_swim_step`, position by position as the server takes it, with no
  collider in the way), forward follows the camera's pitch and the jump key rises, the
  depth is blended to the server's word, sitting is refused; `ZoneWater` washes the screen
  under a surface; `ZoneLayout.FLOAT_DRAFT`, `WATER_REACH`, `float_height_over`; five new
  constant pairs and `tools/check_water_lockstep.gd` (23 checks now); the terrain author's
  report has a water section (a lake matches its water, has swimming depth, is closed at
  the edge of its reach, nothing that stands is put in it) and its walk swims. **Tests:**
  twelve server unit tests and one end to end with a real client (walk in, float at 7.7 m
  over a bed at 4 m, dive to the bed, rise, sit refused), the suite 523 unit and 211 world,
  fmt and clippy clean; three planted faults each caught (no clamp between bed and surface,
  a mob allowed into swimming depth, any water catching a fall); `tools/probe_swimming.gd`,
  12 checks on the real body; all 23 client checks and the flight, plate-edge and town
  probes green against the server branch; rule A7 in `invariants.md` on the branch.
  **Exploit lens, as built:** the server takes every swim step itself; a forged vertical is
  ignored on land and clamped in water; speed is the server's; a mob held at the shore is
  evading after a second, so nothing is killed from the water; a swimmer cannot climb what a
  walker cannot. **Not built, by the plan:** air, drowning and the Swimming skill (slice 2),
  so nobody drowns yet and everyone swims at the skill-less 35%. *(Corrected 2026-12-01,
  late: this line also said corpses and bags do not sink. Wrong: the height model puts every
  corpse and dropped bag on the ground under the body, which under water is the bed; slice 2
  added the test that holds it.)* **Flagged:** a login while
  afloat comes back on the bed and swims up (harmless without air; slice 2 must save the
  depth); a charmed mob released in deep water cannot step out, evades, and warps home when
  its stuck clock runs out (the design's "handed back at the nearest shore" is not built);
  other players see a swimmer's body riding low with no swimming pose; the surface is not
  drawn from below (under water you see the tinted sky); the walk soak has no water in its
  random grounds yet; the client's body is a point in the water (it can come closer to an
  underwater rock face than its capsule would on land). **To ship with the terrain:** raise
  the minimum client on both sides (rule L4), merge both branches, export and redeploy
  together.
  **SLICE 2 BUILT 2026-12-01 (user, after slice 1: "excellent. lets keep building") on
  `feat/swimming-air` in BOTH repos, branched from `feat/terrain-sample`, pending the merge,
  the export and the redeploy together, and the playtest** (server `e12e433` in
  `F:\Projects\server-terrain`, client `af5164d` in `F:\Projects\Project_Dawn-terrain`,
  committed locally, not pushed, nothing merged, exported or deployed;
  `swimming_air_checklist.md`, 26 rows, on the client branch; the design's "As built: slice
  2"). On its own branch so the terrain and slice 1 can still ship without it. **Wire
  `PD_W0033`** (a bump: the DLL is rebuilt): `BreathUpdate { air_secs, full_secs }` appended
  to `ServerWorldMsg`, `SkillKind::Utility` appended, a trailing `utility` list on
  `SkillProgressSnapshot`. **No migration** (the Swimming score rides `character_skills`
  under kind `utility`). **Server:** `tick/breath.rs`, a step after the movement step: a body
  whose head is under (its feet more than 0.3 m below the floating height) uses a second of
  air a second, and gets it back ten times as fast with its head out; 30 seconds with no
  skill to 90 at 200. Out of air it is hurt every two seconds, 10 and doubling, the first hit
  two seconds after the air runs out, until it breathes or dies (an amount, like a fall: a
  level 1 Warrior's 28 hit points last four seconds, 1,900 last sixteen); "You are drowning!
  You take N damage."; a death goes through the death sweep. The owner alone is told its air
  (on entering the world, twice a second while it moves, at once when it fills or runs out).
  **The Swimming skill** is the first of a fourth skill kind (`Skill::Utility`, a
  `utility_skills` map): capped at `5 x level + 5` and 200 for every class (P99's), Trolls
  and Kel`varath born with 5 (`race_stats.md`), one roll per six seconds of swimming that
  moved the body (the meditate skill's roll); it takes a swimmer from 35% to 70% of its run
  speed. **Leaving is no way to a fresh breath:** a body that leaves the world short of air
  comes back with the air, the drowning step and the clock it left with (an in-memory ledger
  by character: a relog in the middle of a long dive would otherwise be a full breath for the
  price of a login; a server restart forgets it), and a body saved in the water comes back at
  its depth, not on the bed. **Client:** a breath bar under the cast bar
  (`scenes/hud_breath_bar.tscn`: hidden on a full breath, the seconds left, "Drowning!" at
  none; looked at in three states); `UtilitySkills`, a fourth tracker autoload, with an "Other
  Skills" group in the character window and the chat's skill-up line; the body's swim speed
  from the skill; `Net` wiring `breath_update` and `utility_skill_snapshot` by name
  (`check_wire_layer.gd` lists both); six new constant pairs; the window geometry fixture
  re-recorded for the bar and the rows. **Tests:** nine server unit tests (the breath step,
  the cap, speed and training) and four end to end with a real client (a diver drowns by the
  numbers and leaves its corpse on the bed; a body that dies afloat leaves its corpse on the
  bed; a body that leaves under water comes back at its depth short of air; a saved score
  and a Troll's start reach the snapshot); the suite 533 unit and 215 world, fmt and clippy
  clean; eight planted faults, seven caught and the eighth a guard a second guard repeated,
  so the redundant branch was removed and the guard left is now held; client
  `tools/probe_breath_bar.gd` (19 checks), the swimming probe with the skilled speed (13),
  all 23 checks against the server branch. Rule A8 in `invariants.md` on the branch.
  **Exploit lens:** nothing a client sends changes its air, its drowning or its skill; a
  lingering body keeps breathing and drowns like any other; the dead hold no breath; a relog
  and a clean quit both come back to the same air. **Calls made in the build, the user's to
  overrule:** the first drowning hit comes two seconds after the air runs out, not at once;
  the racial start is `race_stats.md`'s +5 where `utility_passive.md` says +50 for
  Kel`varath (the two documents disagree); the air is kept in memory, not in the database.
  **Flagged, not built:** a charm ending in deep water still leaves the mob to evade and
  warp home; the walk soak has no water; no Enduring Breath; no swimming pose for others; a
  rooted swimmer drowns (PvP, the design's row 11). **At the ship:** this branch contains the
  terrain branch, so merging it ships all three; CLAUDE.md's protocol line moves to PD_W0033
  then; the minimum client is raised either way.
  **The user's three answers, 2026-12-01 ("1. we arent dont yet 2. no, quit game works as
  intended right now 3. +25"), and the rest of the design built the same day, local on
  `feat/swimming-air`** (server `28599b6`, client `6ff47f3`; no wire change over slice 2, no
  migration; `swimming_air_checklist.md` is 31 rows; session note sections 11 to 13). (1)
  Nothing ships yet. (2) Quit Game stays as it is (its entry under Security is closed). (3)
  **A Kel`varath is born with 25 Swimming**, between `race_stats.md`'s 5 and
  `utility_passive.md`'s 50 (both documents now say 25); a Troll keeps 5. The start stands
  above the cap of a Kel`varath's first four levels (10 to 25): nothing lowers a score, the
  character window reads 25 / 25, and the server adds to it only from level 5, where the
  level's cap (30) passes it. A head start, never a higher ceiling: 38 seconds of air and
  39% of run speed from birth. **The walk soak swims** (the flagged "no water in the walk
  soak"): half its random grounds lie partly under one still water, a seventh ground shape
  is an even bank, half the watered walks begin at the water's edge, a Move carries a dive
  or a rise some of the time, the body has a Swimming skill of 0, 60 or 200 and may begin
  short of air, and the breath step runs after the movement step against the walk's own
  book of the air and the drowning. Every tick is held to the water's rules as the design
  has them, written out again in the soak. **Its first runs found two faults, both in the
  falling branch, both fixed with a test each:** a body let go under the surface of deep
  water (a GM flung, or out of flight, down there) was set at the floating height, 13 m up
  in a tick in the soak's walk, and is now in the water where it is
  (`a_body_let_go_under_deep_water_stays_at_its_depth`); and a body that came down on the
  bed of water too shallow to catch it was not counted as in the water until the next tick,
  so a tick with its head under used no air
  (`a_body_landed_on_a_shallow_bed_is_in_the_water_at_once`). Neither paid a plain account
  anything: the first needs a GM's fling or flight, and the second was one tick, on a
  landing, in which the air came back instead of going (half a second of it, and the
  drowning's count started over), which nobody can repeat without climbing out and falling
  in again, head out. Four thousand walks in every `cargo test` now (850,000
  ticks, seven seconds), `PD_SOAK_WALKS=<n>` for more; 200,000 walks (about 42 million
  ticks) ran clean, and sixteen faults planted one at a time in the swimming, falling,
  handler and breath code were each caught. **A land mob found in swimming depth is set down
  ashore** (the flagged "a charm ending in deep water"): a charmed mob swims with its
  charmer as any pet does, and when the charm ends out in a lake the mob it becomes is set
  down, before it takes a step, on the first ground out of swimming depth on the straight
  line to its home, placed as every body is placed; from there it comes for the swimmer as
  far as the water lets it and evades at the shore. One home for the rule, the mob's step
  itself, so it holds however the charm ended; a pet is left where it swims
  (`a_land_mob_found_in_swimming_depth_is_set_down_ashore`, failing with the rule removed).
  Suite: 537 unit and 215 world tests, fmt and clippy clean; all 23 client checks green
  against the server branch. **Still flagged, not built:** Enduring Breath; a swimming pose
  for other players; the surface drawn from below; a rooted swimmer drowns (PvP); the fuzz
  hour in WSL on the changed `walk` target (the corpus there was made for the old byte
  layout). **DECIDED 2026-12-02 (user: "Sounds good"):** the first drowning hit comes two
  seconds after the air runs out, as built. No call of the build's is left open.
  **Direction 2026-12-02 (user, a quick note): "Guild Wars 2 water movement was pretty
  fucking slick. I liked how it felt like navigating in space."** Not built. Ours already
  swims where the camera looks in three dimensions; what it lacks against that feel is a
  glide (the body starts and stops dead, where the GM flight eases), a key to dive without
  looking down, and speed (35% to 70% of a run, the decided numbers). A glide and a dive key
  are client only: the server already moves a swimmer by the length of the direction sent,
  as it does a flier. Speed and air are decided numbers on both sides.
  **The glide, the dive key and the surface from below BUILT 2026-12-09 (user: "sounds
  great. go ahead!") on `feat/swimming-air`, client only, local** (client `a7d2ed5` to
  `af37edb` in `F:\Projects\Project_Dawn-terrain`; no server change; session note
  `session_2026_12_09_swim_glide_pose_relay.md`; `swimming_air_checklist.md` section 6, 13
  rows, the sheet now 44). `scripts/swim_glide.gd`: a swimmer's velocity eases toward what the
  keys ask (95% in 0.5 s) and drifts to a stop (speed / 3.5 m: 0.5 m with no skill, 1 m with
  all of it), FlyGlide's math at slower rates; each Move carries where the ease goes over the
  next tick, never longer than 1, so the server swims the same track. A run carried into the
  water goes on at a swimmer's speed. Shift (the rebindable "Swim / Fly Down", the flight's
  key) dives with the camera level, Space rises, together they cancel; in water Shift stops a
  cast. The water shader draws the surface's underside (a bright window of sky about fifty
  degrees overhead, a dark mirror round it, dim at night via `ZoneWater`). Probe
  `probe_swimming.gd` 22 checks, five planted faults each caught; all 23 checks and all 36
  probes green against `server-terrain`. My numbers, the user's to change: the two rates.
  **The pose relay DESIGNED 2026-12-09: `docs/design/pose_relay.md`, five decisions waiting
  on the user (its section 8), nothing built.** The user's rule of 12-02 (other players see a
  character sitting, swimming, and later fishing): the server works out a pose per player
  from its own state (Flying, Swimming, Lying for feign death, Sitting, Crouching, Standing),
  fans `PlayerPose { id, pose }` on change to the players who can see them (never the player,
  at most one per 500 ms, the jump relay's shape), and sends it after every `EntitySpawn` of
  a player not standing. EverQuest's `OP_SpawnAppearance` is the precedent (read in EQEmu's
  source). Recommended: ride the unshipped PD_W0033; a cosmetic crouch flag on `Move`; feign
  shows as lying; poses drawn on the capsule until a race has clips.
  **ALL FIVE DECIDED 2026-12-09 (user: "yes to all five, go ahead and build the pose relay")
  and BUILT the same day on `feat/swimming-air` in BOTH repos, local, pending the ship and
  `pose_relay_checklist.md` (two seats, 24 rows, on the client branch)** (server `804a6b8` in
  `F:\Projects\server-terrain`, client `cb14868` in `F:\Projects\Project_Dawn-terrain`; it
  rides PD_W0033 with air, no migration). Server: `PerConnection::pose()` (flight, swimming,
  a feign, the seated flag, the crouch flag, else standing; a dead body stands),
  `tick/pose_relay.rs` after regen and before the position fan tells the players who can see
  the character (the `Position` audience, never the character) when the pose moves off what
  they were last told, at most once per `POSE_RELAY_MIN_INTERVAL` (500 ms), states compared
  so a burst ends on the true pose; `send_entity_spawn` follows a spawn with the pose told
  when it is not standing (the newcomer rule, at all four call sites at once). Wire:
  `PlayerPose { id, pose }` and a `Pose` enum appended to `ServerWorldMsg`, a trailing
  `crouching` on `Move`; the DLL's `player_pose(id, pose)` signal and a five-argument
  `send_move`. Client: `Net.world_player_pose`, `RemotePlayer.set_pose` (a dead body keeps
  the pose and draws it on the respawn; a relayed hop rides on top), `scripts/pose_capsule.gd`
  drawing each pose on the body's visual (seated 40% height, crouched half height leaning in,
  lying flat, swimming face down just under the surface, flying upright), the player's own
  body the same from its own state (`player.gd` `own_pose`; a feign is the server's, so others
  see it and the feigner does not), the crouch sent on every Move. Tests: two unit tests (the
  order, the interval) and four end to end (a watcher told the sit, the step, a forged burst
  and the crouch while the sitter and a player out of view are told nothing; a newcomer told
  after the spawn; a GM's takeoff and landing; a swimmer seen from the bank), six planted
  faults each caught, 539 unit and 219 world tests green, fmt and clippy clean;
  `tools/probe_pose_relay.gd` (21 checks, two planted faults caught), all 23 checks and all
  37 probes green against the server branch. Rule A9 in `invariants.md` on the branch. **My
  numbers, the user's to change:** a seat at 40% height (the design's half would look like the
  crouch, which is half), the crouch's lean, the swimmer's depth. **For the animation work:**
  a race's clips take over in `RemotePlayer._draw_pose` and `player.gd`'s `_draw_own_pose`
  (one call each), and `RaceModel`'s model rides inside the visual `PoseCapsule` squashes, so
  a Gnome is drawn squashed until its sit clip exists; the animation branch has conflicted
  with this one in `player.gd` since `e201ea0` and now does in `remote_player.gd` too.
  **Flagged, not built:** a feign is not drawn on the feigner's own body; the player's own
  client is still not told its pose by the server (the design's section 7); emotes; poses for
  mobs and pets.
  **A river with a current BUILT 2026-12-09** (the Coldrun into Coldrun Mere, server `b701903`,
  client `74a079e`; the terrain entry above has it): swimming, wading, air and the fall cushion
  work in it as in a lake, against a level that falls along the river; the current carries
  swimmers only and never trains Swimming (rule A10).
  **MERGED, PUSHED AND EXPORTED 2026-12-10 with the terrain, pending the R720 redeploy** (server
  `bf11514`, client `cc3309f`, zip `ProjectDawn-alpha-cc3309f.zip`, minimum client 0.5.0,
  `PD_W0033`; the terrain entry above has the boot line and what is left).
  **DEPLOYED 2026-12-11 16:27 UTC** with the terrain (R720 boot line `build="bf11514"
  min_client=0.5.0 dev_cmds=false`, the `water` line present, `ledger check mismatches=0`);
  `swimming_air_checklist.md` and `pose_relay_checklist.md` are runnable on the `cc3309f` zip.
  **Enduring Breath BUILT 2026-12-13 (user: "Go ahead with Enduring Breath"), local on
  `feat/swimming-air` in both repos, pending a ship (a zip and a redeploy together) and the
  playtest** (server `e6310ee`, client `0b2f63c`; no wire change, no migration;
  `swimming_air_checklist.md` section 6b, 6 rows; the design's "As built: Enduring Breath").
  EverQuest's spell (Allakhazam's raw data for spell 86, the EQ Legends wiki): Druid 6,
  Shaman and Enchanter 12, Ranger 20, Beast Master 25 (the Beastlord's); 35 mana, a 4 s cast,
  1.5 s recast, on a friend within 30 m or yourself; 180 s a level of the CASTER, 27 minutes
  at most (18 at level 6, 27 from 9), the first spell whose length grows with the caster's
  level. A new buff kind, `BuffEffect::WaterBreathing`; the breath step treats its bearer as
  breathing under water (air comes back, no drowning). The client takes it only from the
  server's snapshot, shows it in minutes on the buff bar and prints EverQuest's "You feel no
  need to breathe." and "You resume breathing." Tests: two server unit tests and one end to
  end (a level 6 Druid on a lake bed stays under past its thirty seconds of air), both breath
  tests failing with the rule removed; `tools/probe_enduring_breath.gd` (15 checks). 574 unit
  and 223 world tests, all 25 checks and 41 probes green. Found on the way: the spell
  lockstep check kept the quotes on a quoted key (`"Beast Master" = 25`); fixed. **Not
  built:** the Fish Scales reagent (no reagents exist), the line to bystanders, a worn item
  with the effect.
  **The open sea tires nobody, a swimmer may sit, and the slowest swim is 40% of a run: BUILT
  2026-12-17, local on `feat/swim-rules` in both repos, pending the ship and the playtest**
  (user: "Swimmers don't exhaust in open water. See EQ swimming and monster and memories
  swimming", then "Allow sitting while swimming. This will allow players to use enduring breath
  for dungeons. SItting allows casters to regen mana. Follow the slowest swim speed also.";
  worktrees `F:\Projects\server-swim` and `F:\Projects\Project_Dawn-swim`; session note
  `session_2026_12_17_swim_rules.md`). Researched first: the EverQuest wikis (Allakhazam, EQ
  Legends) give swimming a speed and a breath under water and nothing that tires a body at the
  surface, and EQ's oceans ended at zone walls; the Monsters and Memories wiki and its official
  patch notes (2 to 82) give speed, breath and currents, no fatigue, "Allow sitting while
  swimming (and medding in Sunken Resort)" (patch notes 35) and "Raise minimum swimming speed to
  40% of run speed" (patch notes 4). The coast's fatigue was World of Warcraft's rule. **Server:**
  the breath bar runs down only with the head under, everywhere; the open sea's outline stays as
  the far water's mark (corpse depth, where the sea meets the plate) and the plate's hold is the
  edge; `BreathUpdate.fatigue` is always false and goes at the next protocol bump, so no wire
  change; Sit is no longer refused in water (the seated body holds its depth, a current still
  carries it, drowning stands it like any hit, so a camp under water without Enduring Breath
  ends at the first drowning hit); `SWIM_SPEED_SHARE` 0.35 to 0.40 (70% at skill 200 stays).
  **Client:** a swimmer sits and stays seated afloat or under (the swim step holds it, a current
  carries it; any key, Space or Shift stands it); other players and a Gnome's own model see it
  treading water (the Swimming pose, unchanged); the breath bar has no Fatigue label; the swim
  share 0.40. **Tests:** server unit `the_open_sea_tires_nobody_with_its_head_out` (seated or
  not, three breaths afloat, no hurt, a full bar; under water and Enduring Breath as anywhere),
  the swim speed test pinned at 40, 55 and 70% of a run, `a_walker_swims_the_lake_and_dives_to_its_bed`
  now sits on the bed and camps, and `a_swimmer_sits_afloat_in_the_open_sea_and_never_tires`
  (35 s seated far out on the compiled sea, never a short bar or a drowning line, the camp
  accepted) in place of the five fatigue tests; three planted faults (fatigue back, the sit
  refused, 35%) each caught; `probe_swimming.gd` sits afloat and holds still,
  `probe_breath_bar.gd` ignores the old flag. **Not changed:** the pose relay draws a seated
  swimmer swimming, not sitting (a sit pose afloat would put the head under the surface; a
  floating-seat clip is the animation work's if wanted). **For the vehicles merge:** the
  open-sea question is closed: boats cross the open sea like swimmers, and the plate's hold is
  the edge.
  **MERGED AND PUSHED 2026-12-17 (user: "merge and push both branches"), pending the R720
  redeploy and the next zip:** both deploy branches fast-forwarded (server `0e352fa`, client
  `186aa2a`); on the deploy checkouts all 26 client checks and the 584 server unit tests green.
  No wire change and no migration: an ordinary redeploy (boot line `build="0e352fa"`, the same
  hashes); the zip `13d83f0` keeps working (it draws no Fatigue bar once the server stops
  sending one, but refuses a sit in water until the next zip).- [ ] **The ridge's south face climbs where the bandit knoll meets it, and a body walked into
  a face sinks into it a little** *(the hills sheet's F2.2, 2026-11-09; recorded here when the
  height model entry ticked)*. (a) The knoll (radius 25 at z = 60) reaches the ridge's foot at
  z = 70 and lifts it, so the face there is under the 60° rule and can be walked up: content, a
  smaller or more southerly knoll in `terrain_features.toml`, re-authored
  (`tools/author_terrain.gd`) and re-exported, a server rebuild and an export; the crest is the
  known perch and the evade rule covers it. (b) Walking into a face pushes the client's body a
  little into it until the player stops (the server holds the foot; the reconciliation pulls
  the body out): cosmetic. Both after the door. **(a) BUILT 2026-11-13 (the zip open until the
  17th), BUILT AND EXPORTED 2026-11-13, pending the Monday redeploy and the pre-door check**
  (`pre_door_check_checklist.md` §9; server `d3cceef`, client `f5b8b24`): the knoll is at `[-58, 48]` with radius 22 (was `[-58, 60]`, 25), so its
  north edge ends at the foot row (z = 70 reads 0.0 along it, checked from the exported file)
  and the camp sits on its north slope (spawns at 5.9, 2.4 and 0.9 m, the steepest 25.9°, the
  route from town 25.6°, no WARN); every triangle of the ridge's south face is a face again
  (the shallowest outside the pass 60.7°, checked from the exported file). `world.tscn`
  re-authored, `terrain.toml` re-exported (`hash 5324d5d0c754`; the boot line must read it),
  the lockstep check green. (b) stays. **Superseded the same evening by the 4 km zone** (the
  entry "The starting zone at 4 km"): that plate replaces this ground whole, its knoll stands
  at (-600, 640), 150 m clear of the ridge's foot, every triangle of the ridge's faces is a
  face (the author's walk report holds the crest unreachable), and the boot line reads `hash
  35a3f1a15f4f`.
  **Superseded 2026-12-22 by the valley** (its entry, by the camps'): the ground this entry
  describes is gone; the rules it set stand.
- [ ] **NPC placeholder capsules sit half in the ground** *(user, 2026-11-06, part A of the master
  sheet, with a screenshot: "This isnt an issue now, but i want to make sure it wont be an issue
  when they get models")*. Verified: `dialogue_npc.tscn`, `vendor_npc.tscn` and `banker_npc.tscn`
  draw a centred 1.8 m `CapsuleMesh` at the node origin, so 0.9 m of it is below the ground
  (`remote_player.tscn` raises its capsule 1 m). Always so, nothing to do with the hills: the
  town is flat at 0 and the server derives each NPC's height from the ground. A real model will
  not sink: its origin sits at its feet (Blender's export convention; the gnome body in the same
  screenshot stands right) and the node origin is on the ground. The placeholder fix is a 0.9 m
  offset on the mesh in the three scenes, three lines; waits on the go. **BUILT 2026-11-09 (user:
  "go ahead"), pending the next export** (`pre_door_check_checklist.md` §1): the click capsule
  and the mesh raised 0.9 m and the name label to 2 m in the three scenes, so an NPC stands on
  the node origin as a player does; `tools/probe_npc_capsule_stand.gd` (12 checks) fails on the
  old scenes. Nothing on the server or the wire.
- [ ] **The edge of the plate is held for a flier and for nobody on foot** *(user, 2026-11-30,
  on the GM death behind the 15th corpse at the 19:02 boot: "I ran off the side of the map.
  also something that we might need to look into")*. Read in the code the same evening, nothing
  built. The mesh ends 2,000 m from the middle; past it `Terrain::ground` is the floor (y = 0),
  on the client too (its `Floor` is an endless plane). The movement step holds a body to the
  plate only in its flight branch (`tick/movement.rs`, `clamp_to_plate`); on foot and in the air
  nothing does, so a step past the edge is an ordinary downhill step and the fall rule takes it
  from there: from the mountains' height that is a lethal fall, and the corpse lies on the floor
  outside the plate, where a flier cannot follow (flight is held to the plate). **Only a GM can
  get there:** flight crosses the mountains, and `nobody_walks_out_of_the_zone` holds everyone
  on foot inside the two basins. So no player path and no exploit, but a body can stand, die and
  leave a corpse on ground that is not part of the map. Also read, not tried in play: a flier
  who ends flight at the edge and drifts outward during the harmless drop lands outside alive.
  **Proposed:** hold every body to the plate. The walking and falling branches pass their XZ
  through `clamp_to_plate` as flight does, the client's body the same (or a GM's body
  rubber-bands at the edge until the next zip), rule A5 gains the sentence, and a test walks and
  falls at the edge. It also means a gap in the mountains, if a terrain edit ever left one,
  would stop a player at the edge instead of dropping them to a corpse nobody can reach. Waits
  on the go. Not confirmed from the journal: the lines for 18:38 to 18:41 UTC were not pasted;
  the timing says flight (the town to the edge is 2 km, and the logout came under three minutes
  after the last pasted line). The GM's corpse (char 58) lies out there until its 7 days run out.
  **BUILT 2026-11-30 (user: "go ahead, build it"), pending the redeploy, the next zip and the
  playtest** (server `e3d0407` on the deploy branch, pushed, hosting `d16ed7e`; client
  `e34f5df` on the deploy branch; `gm_flight_checklist.md` section 10, 5 rows; no wire change,
  no DLL, no migration, so the server half is an ordinary redeploy whose boot line reads
  `build="e3d0407"`). `Terrain::hold_to_plate`: a body that stands on the plate stays on it. A
  walking step that would carry it off ends at the edge and what is left of it runs along the
  edge, under the same slope rule as any step (`player_step`); a falling body is held the same
  way and comes down at the edge, on the map (the airborne branch of `tick/movement.rs`, a
  slide down a face or a turn round a trunk included); a step turned past the edge by a solid
  is not taken. The edge holds from the inside only: a body already off the plate is left
  alone and nothing is ever moved onto it. A hold is no slope refusal and is not counted as
  one. The client's body does the same on each frame's movement (`player.gd`
  `_hold_to_plate`), so it stops at the edge without being pulled back; that half rides the
  next zip, and until then a GM on the `05ccfdd` zip sees the body step out at the edge and
  snap back while the server holds it. Tests, each failing with the hold disabled: three unit
  tests on the rule, `nobody_steps_off_the_plate` (3,924 walkers round the compiled plate's
  edge with the real step), two with a real client on a raised ground of their own (a walk to
  the edge ends there unhurt and slides along it; a 30 m fall toward the edge lands on the
  plate), and `tools/probe_plate_edge.gd` (9 checks, 7 failing with the body's hold off). 763
  server tests, fmt and clippy clean, all 21 client checks green. **The test harness's default
  ground went from 400 m to the zone's 4 km** (flat): six camp-walking tests start at x = -200
  and walk to the Bonepile's spawn at -216, across the old test plate's edge. Rule A5 has the
  sentence. **Flagged:** a body that comes to rest on a face too steep to stand on at the very
  edge, the face falling away outward, has nowhere to slide and stays there until it flies or
  ports (a GM-only spot; `/fly` gets out); a mob a GM dev-spawns past the edge is not held
  (mobs are not); a body already off the plate (none but that corpse's owner, who respawns at
  the bind) is not pulled in. **DEPLOYED 2026-11-30 22:23 UTC** (R720 boot line
  `build="e3d0407" min_client=0.3.0 dev_cmds=false roamers=on`, the same terrain and obstacle
  hashes, nobody online at the stop, `saved=0 unsaved=0`, 15 corpses loaded, `ledger check
  mismatches=0`); `gm_flight_checklist.md` section 10 is runnable now, the server's half on
  any zip.
- [ ] **A zone built on the lookout tors** *(user, 2026-12-13, on the two tors of 2026-12-10,
  the stacked rock tiers climbed by jumping, with stone spires: "the rock structure you built
  recently should be 20x larger to make it interesting", then "Really there should be an
  entire zone based on the concept of the rock you made.")*. A whole zone of climbable rock:
  tors and stacks at every scale, routes up them by steps and jumps, ledges, spires. Not
  designed. Needs the multi-zone epic (the server runs one zone); the standing-on-scenery
  rules and `check_tor_climb.gd` are its foundation. Meanwhile, a far bigger tor in the
  starting zone is the proposed prototype (a 20x scale-up kept climbable: jumpable steps,
  many more tiers), not yet decided.
  **The prototype BUILT 2026-12-13 (night, the user: "show me what you come up with"), local
  on `feat/great-tor` in both repos** (client `18d933f`, server `b974409`, from
  `feat/swimming-air`; renders in `F:/Projects/terrain_sample_renders/great_tor_v3`; session
  note `session_2026_12_11_stand_on_everything.md` section 13): the Great Tor at map
  (1000, -580), 11 times as broad and 16 times as high as the lookout tors, the summit 118 m
  over its foot, 21 stairs of 328 blocks, every one of its 350 tops reached by
  `check_tor_climb.gd`; the stairs authored into `data/great_tor_stairs.gd` by
  `tools/author_great_tor.gd` and held by `tools/check_great_tor_stairs.gd`. Waits on the
  user's eye on the shape and the numbers (the scale, the site, the lean, the stairs per
  cliff). Not shipped; it would ride a zip and a redeploy with the minimum client raised.
  **The Coldrun across the zone, BUILT 2026-12-14 on `feat/coldrun` in both repos** (from
  `feat/great-tor`, so it carries the Great Tor and Enduring Breath; client `386fffd`, server
  `b913af3`, local, nothing shipped; user: "Coldrun should run by or through the town. Likely
  accross the entire zone", then "raise the town 10m, the gorge through the pass sounds cool,
  yes to the east branch"; session note `session_2026_12_11_stand_on_everything.md` section 14;
  renders `F:/Projects/terrain_sample_renders/coldrun_v1`). The town on a 10 m rise
  (`TOWN_LEVEL` on both sides, a lockstep pair; the starter spawn on it); the Coldrun from the
  north door through the Greywood, a gorge up to about 30 m deep down the pass's west side, and
  rapids to the Meeting Pool, then the Lower Coldrun past the town to the Town Mere; the old
  Coldrun renamed the Eastrun, the Merebeck into Scar Tarn (now 19 m), the Tarnrun to the
  Meeting Pool; the north road on the pass's east side (`PASS_ROAD_X`), fords where the roads
  cross. Terrain hash `105bf318e7ec`, obstacles `3ffd9eb11248`; minimum client 0.6.0. Every
  server test, all 26 client checks and every probe green. Waits on the user's eye; flagged: a
  fall from the gorge's lip lands on its dry bank (up to about 110 HP), 10 to 15 m off the north
  road, and the crossings are fords, not bridges.
  **Three bridges BUILT 2026-12-14 on `feat/coldrun`, local** (user: "add some bridges, but make
  them interesting and make them structurable and visibly sound. The other bridge has gaps in
  the geometry"; client `520ee98`, server `0115779`; session note section 15; renders
  `F:/Projects/terrain_sample_renders/bridges_v5`). `scripts/zone/zone_bridges.gd` builds each
  out of closed solids that meet each other and the ground with no gap (the old Eastrun bridge's
  deck floated over its banks): the Tarn Bridge, three stone arches with refuges, carrying the
  north road over the Tarnrun; the Eastrun Bridge, a stone humpback in place of the old slab;
  the Barrow Bridge, a covered timber span on stone piers, carrying the barrow track over the
  Lower Coldrun. Both road crossings are bridges now, so the "fords" flag above is closed.
  Decks step at most 0.3 m; the decks, refuges and piers are floors, the parapets, newels and
  trusses ordinary solids. Obstacles 44,349 prisms, hash `9fcf0750358c`; the suite and all 26
  checks green. **Not their final form (user):** `docs/design/bridges.md` (client `e0d55ee`) is
  the way back in, every field, rule and check a refinement needs. **No guard rail at the
  gorge (user, 2026-12-14: "Guard rails are for cowards.")**: the fall stays a hazard.
  **MERGED, PUSHED AND EXPORTED 2026-12-14 (user: "1. yes"), pending the R720 redeploy and the
  playtest.** Both deploy branches fast-forwarded to `feat/coldrun` and pushed: server
  `0115779`, client `6d5fabb` (the deploy branch's records merged into the side branch first).
  It ships the Coldrun, the town on its rise, the gorge, the three bridges, the Great Tor and
  Enduring Breath. Minimum client **0.6.0**, so the `495dd42` zip is refused at login from the
  redeploy on. No wire change, no migration, no SQL. On the deploy checkouts: fmt and clippy
  clean, the whole server suite green (575 unit, 223 world, the rest), all 26 client checks (a
  stale class cache on the client checkout hung the stair check until a `--import` rebuilt it;
  the build itself was fine). The fuzz hour on `0115779` ran clean (`walk` 5.1 million runs,
  `mob_chase` 3.2 million). The zip `builds/ProjectDawn-alpha-6d5fabb.zip` (stamped `6d5fabb`, a
  release export from a clean detached worktree, the DLL `7852c56e` unchanged) boots clean
  headless and passes the wire-layer, standables, tor-climb and stair checks and the foam and
  town probes from inside the pack. The testers' sheet in the zip has rows 28 to 28f.
  **Left, the user's:** the redeploy (stop, copy, start); the boot line must read
  `build="0115779" min_client=0.6.0 dev_cmds=false`, `terrain=400x400 cells of 10 m, floor 0,
  hash 105bf318e7ec`, `obstacles=44349 prisms (31072 walk, 32295 sight), hash 9fcf0750358c`,
  `ledger check mismatches=0`; then the zip to every tester in the same hour.
  **DEPLOYED 2026-12-15 13:44 UTC** (R720 boot line `build="0115779" min_client=0.6.0
  dev_cmds=false roamers=on`, terrain `105bf318e7ec`, obstacles `44349 prisms (31072 walk, 32295
  sight), hash 9fcf0750358c`, `water waters=4 (Scar Tarn, Coldrun Mere, the Meeting Pool, the Town
  Mere) rivers=5`, nobody online at the stop, `saved=0 unsaved=0`, one corpse loaded, `ledger check
  mismatches=0`). The zip to send is `6d5fabb`; `495dd42` is refused at login from now on. The
  same morning the backup folder on the host was closed to all but the `projectdawn` group, the
  operator added to it (the hosting branch's runbook step, done early).
  **Superseded 2026-12-22 by the valley** (its entry, by the camps'): the ground this entry
  describes is gone; the rules it set stand.
- [ ] **Multi-zone epic** *(deliberately out of every phase so far: phase 4 plan §4.5, phase 5
  plan Track D item 5, the procedural dungeon memory; audit 2026-09-29 gives it a home)*.
  The server simulates one zone (`conn.zone` unpopulated, `npcs.toml` has no zone field);
  zones need server zone keying, zone lines and a transition wire message, the AOI split, and
  corpse/bind zone handling (the 06-23 "cross-zone bind corpse rendering" caveat). The
  procedural dungeon (`F:\Projects\ProceduralDungeon`, seed-deterministic BSP) is its first
  customer. Caves and stacked floors additionally need real Y (the height model), not a sample.
  **Structure to carry into the design** *(from the 2026-10-12 research on how EQ, WoW,
  Lineage II, SWG and Ragnarok split their servers; user agreed all five)*. Stay one process
  for now; build the seams so a later split is a deployment change, not a rewrite.
  (1) **Zone as a self-contained unit** (EQ's zone-per-process shape, inside one process): each
  zone owns its entities, AOI and tick, keyed by zone id, under a world layer. (2) **Keep the
  login/world split as it is**: the signed connect token already lets auth move to its own
  process. (3) **Cross-zone services stay out of zone code** (tells, groups, guilds, the ban
  sweep; Ragnarok's Inter server, EQ's chat service). (4) **One path for database writes**
  (Lineage II's CacheD role): `save_stores_atomic` and the corpse transaction are the rule,
  not a coincidence. (5) **Every object is owned by exactly one zone at a time** (Blizzard's
  JAM talk, GDC 2013): the zone handoff is the dupe vector, so a character or item crossing
  zones moves in one atomic step, never existing in both or neither. Deliberately NOT
  borrowed: a separate NPC/AI process (Lineage II, Aion) and EVE's single-shard cluster.
- [ ] **Quest and loot content plumbing deferred by phase 4** *(`phase4_content_plan.md`
  §4.3/§4.5; audit 2026-09-29)*. (a) Quest objective types beyond kills: fetch, delivery,
  dialogue (the server counts kills only). (b) Loot tables as data: `loot.rs` is code, so
  gear drops and tables for the Ossuary/Wraith Gate line wait on a data-driven table format.
  (c) Per-vendor server-side stocking: the server sells anything with a `vendor_price` to
  anyone in range of any vendor; stock lists are client-only. Fine at friends scale, a
  correctness gap for a public host. (d) **Ask 2026-10-07 (user): humanoid mobs (bandits,
  gnolls, anything with a lore history) should have gear tables and be equipped from them,
  and carry coin; animals carry none.** This wants a creature type on the mob template
  (humanoid / beast / undead / ...), the hook EQ keys loot by creature and WoW keys both loot
  and spell eligibility on (its charm takes only humanoids and beasts). Content and data;
  sequenced behind (b).
  **DECIDED 2026-10-19 (user): the table format for (b) and (d) uses cascading rarity tiers**
  (from candlesan's short "Making an RPG with Loot? Let me save you some time."). Each roll
  tries the table's tiers rarest first, each at its own fixed chance; the first that hits makes
  a weighted pick from that tier's own list. Materials sit in the bottom tier, so adding one
  never moves a rare rate. Why: today's tables are one weighted pool with an empty bucket
  (`loot.rs::roll_for_mob`), where every entry's chance depends on every other (a Fresh Wolf
  Pelt is 1/8.5, about 11.8%, and one new 2.0 entry drops it to about 9.5%); harmless while the
  tables hold only materials, wrong once gear arrives. Named rares already have fixed chances
  (`named_mobs.toml` `drop_chance`). **Decide when building:** what a tier that hits with an
  empty list does (after a hotfix disables its last item): drop nothing, or fall through, which
  quietly makes the lower tiers more common. Rolls stay server-side; a fixed rate per tier is
  directly testable, like the 400-roll collar test.
- [ ] **Character creation follow-ups** *(scattered: race expansion memory 2026-06, the CHA
  memory, `item_weight_proposal.md` §Findings, `classes.md`; audit 2026-09-29)*. (a) The three
  drafted races (Aerathi, Vesperin, Sylphari) exist as docs only (`race_expansion_brainstorm.md`
  + race files), no code. (b) CHA's distribution by race is still open (CHA itself is the
  confirmed sixth primary). (c) There is no creation-stat floor, so a Fae caster's STR can go
  negative and its carry capacity (5.0) falls under the 5.5 cloth kit; pairs with the Fae gear
  line under Items. (d) Race/class restrictions are "design targets, not fully implemented"
  (`LOCKED_COMBOS` partial vs `race_class_restrictions.md`). (e) The Citizen class concept
  (non-combat: mobile merchant + field money-changer + bodyguard pet; field-exchange role
  committed 2026-06-16) and the planned Assassin/Warlock need class-kit design before code.
- [ ] **Change your appearance in game, at any time** *(user, 2026-10-15, while setting the
  art pipeline's base-body rule)*. Players will be able to modify their character's look
  whenever they want, from in game. This is why every race's base body is made bald,
  beardless and with no accent colour (`docs/design/meshy_asset_pipeline.md`, "The bare base
  body"): hair, beards, markings and accent colours become separate, swappable pieces on top
  of it. Not designed yet: which pieces, where the choice is made, what it costs, and how the
  server stores and fans an appearance (others must see the change). **Idea, same day (user):
  body sliders**, e.g. a Gnome's build from wiry to stout ("Perhaps a caster would be wiry
  while a melee character would be more stout"); the approved Gnome base pack is the wiry end.
  **Needs its own research session first (user):** how customisable characters are done in
  comparable games (EQ's and SWG's character creators, later MMOs), and what sliders mean for
  the art pipeline. A Meshy model is one fixed mesh, so a build slider would likely need extra
  shapes of the same body authored in Blender (blend shapes), and every piece of equipment
  would have to follow them; that cost belongs in the research, before any slider is promised.
  **Second slider idea (user, same day): height**, from the race's minimum to its maximum in
  `creature_heights.md` (a Gnome 0.90 to 1.05 m). Cheap by comparison: a uniform scale of the
  model, so equipment follows with no extra shapes. Two calls for the design: the server must
  clamp the stored height to the race's range (a forged value would otherwise reach every other
  player), and whether the collision capsule and camera scale with it or it stays cosmetic (a
  shorter character hiding behind cover is a PvP edge, small within one race).
- [ ] **Fall damage follow-ups** *(the `TODO` in `player.gd::_on_land` since 2026-05-01 and the
  pet-collision memory; audit 2026-09-29)*. (a) Skip fall damage under Levitate / Feather
  Fall once those buffs are checked. (b) A player caught between their own pet and an enemy
  takes repeated fall-damage ticks from physics knock-around (a client `_on_land` threshold or
  collision-layer fix). **(b) closed by the server fall model (2026-11-04):** online the
  client computes no fall damage (slice 0) and the server's fall begins only where the ground
  drops away under a step, so physics knock-around can no longer hurt anyone. (a) stays, as a
  server check at the landing once those buffs exist.
  **(c) Direction 2026-12-01 (user): "I would like falls to not include a guarantee kill at
  any distance if the character has enough HP to survive the fall."** Today the landing takes
  a share of MAX HP (`fall::damage`: nothing to 2 m, 2.5% a metre, all of it at 42 m, the
  10-24 call), so 42 m kills everyone whatever their hit points. My read of the direction,
  put to the user and not yet confirmed: a fall does an amount of damage set by its height
  alone, like any other hit, and a character with more hit points than that lives, so a
  level 50 Warrior survives a drop that kills a level 1 Wizard. Proposed curve, a knob:
  `0.15 x (metres past the first 2) squared` (10 m is 10 points, 20 m is 49, 30 m is 118,
  the Wraith Gate's 60 m is 505), growing faster than the height so a big drop stays
  dangerous at high level. No published EverQuest fall formula was found (two searches,
  2026-12-01), so the curve is ours. Server only (`fall.rs`, its tests, the walk soak's
  landing rule); the wording of "a fall from its lip kills" in the terrain notes moves with
  it. Not built: waits on the user's yes to the reading and the numbers.
  **DECIDED 2026-12-01 (user: "yes to the fall rule") and BUILT the same day, pending the
  redeploy and the playtest** (server `ba95f09` on the deploy branch, pushed; server only,
  no wire change, no migration, no zip; `fall_damage_by_height_checklist.md`, 12 rows).
  `fall::damage(drop)` is `FALL_DAMAGE_PER_M2` (0.15, a knob) times the square of the metres
  past `SAFE_DROP` (2 m), never less than a point once it hurts; the faller's hit points do
  not enter it, and `LETHAL_DROP` is gone. A level 1 Warrior (28 HP) survives 10 m with 18
  left and dies from about 16 m; a level 50 Warrior walks away from the Wraith Gate's 60 m
  with about three quarters of its hit points. Tests: the unit test on the table and on the
  curve never flattening; the walk soak writes the cost out again for itself, so a change to
  one alone fails it (a planted 0.30 fails both); the fall tests use drops their level 1
  walkers survive where a survivor is needed (15.5 m, a 12 m fling, a 14 m shelf) and a 50 m
  ledge where a death is; fmt and clippy clean, 512 unit and 210 world tests green.
  **Exploit lens:** nothing a client sends enters the cost, as before. What changes in play:
  a tough character can jump off any cliff in the zone and live, so a cliff is a way down and
  a way out of a fight (the mob walks round or goes home; it takes no damage while it cannot
  reach, the standing evade rule), and never a way up. **Not built:** Safe Fall (a skill that
  cuts the cost) and Levitate / Feather Fall, as before.
- [ ] **Mount system** — *`MountManager` autoload exists (client-side v1); feature is not
  fully wired* (server speed clamp, Animal Husbandry / Spirit-of-Wolf stacking / Selos'
  Melody interactions still pending). **Planned 2026-12-30 as ground vehicles**, horses and carts:
  section 9 of `docs/design/vehicles_damage_horses_ships_crafting.md`.
- [ ] **Player flight: a small airplane or a flying creature** *(user, 2026-12-12: "a flying
  system for the game. Something that allows a character to hop in a small airplane or a
  creature and zip around under their own control. This is likely a chore for Fable.")*. Not
  designed, nothing built; a design doc first, handed to a Fable session. **What exists to
  build on:** GM flight (the server's flight branch in `tick/movement.rs`: 3D at a set speed,
  held over the ground, inside the plate and under `FLY_CEILING`; the client's `FlyGlide` and
  `FlyReconciler`), the pose relay's Flying pose, falls by height, and `MountManager`
  (client-side v1; mounts are refused online today). **What GM flight gets away with that a
  player's flight cannot:** it is GM-only, mobs ignore a flier and a flier cannot fight, and
  the zone's edge is held only by the plate (the mountains stop a body on foot; nothing stops
  a flier crossing them). **Calls for the design:** how a character gets the vehicle (an
  item, a vendor, a tamed creature, or a craft: a Gnome's airplane fits the Clockwork
  Engineering prestige under Tradeskill depth); who may fly and where (the whole zone, a
  ceiling, no-fly ground such as the town or dungeons); speed; fighting and casting from the
  air, and whether mobs and players can hit a flier; mounting, dismounting and a dismount in
  mid-air (a fall); the vehicle as something others see (a model, the pose relay, passengers);
  logout and death in the air; costs (fuel, upkeep, a cooldown). **Exploit lens:** the server
  moves the vehicle, never the client; flight must be no way out of every fight, over every
  wall or out of the zone; no perch from the air to kill a mob that cannot reach (the evade
  rule, C5); `nobody_walks_out_of_the_zone` has a flying counterpart; position saved and
  restored on the ground or as a fall, never left hanging. Not a friends-build item.
  **BUILT 2026-12-12 (user: "Take your time and build it. dont worry too much. its for fun.")
  on `feat/player-flight` in BOTH repos, local, pending the merge, the export and the redeploy
  together, and the playtest** (worktrees `F:\Projects\server-flight` and
  `F:\Projects\Project_Dawn-flight`, from the deploy tips `31b9238` / `238b9e6`; design as
  built `docs/design/player_flight.md`; `player_flight_checklist.md`, 49 rows; session note
  `session_2026_12_12_player_flight.md`; rule A12). Two mounts: the Clockwork Ornithopter Key
  (Hadrik, 1500 c, 20 m/s) and the Griffon Feather (Elara, 1200 c, 16 m/s); right-click to fly
  (WASD, Space up, Shift down, no boost), land by holding Shift onto the ground, `/dismount`
  or the item again. Wire `PD_W0034` (`Dismount`, `PlayerMount { id, kind, speed }`), no
  migration. Server: GM flight with a `Mount` on it; `flight_map.rs` (fly within 120 m of
  ground a foot reaches from the town and over the holes it encloses, never the plate's rim;
  land only on that ground); `movement::mount_step` (solids stop a rider, a cliff is climbed,
  120 m over the floor at most, skims water); `tick/mounts.rs` (refused in a fight, while
  falling, swimming or held, 2 s between changes; off only within 3 m of the floor; a rider
  who no longer holds the item is set down at its last landing spot and pays for the height;
  the rider and the players in view told, a newcomer with the spawn); no PvP to or from the
  air. Client: the body flies on the server's word through the
  GM flight code; `MountModel` draws both in code, the rider seated. Tests: 13 unit and 2
  integration (586 unit, 224 world green), all 25 client checks, `probe_player_mount.gd` (23
  checks). **Reviewed the same day** (`/code-review`, ten findings, all fixed: server
  `9fcfc6d`, the client's step mirrored; session note section "Review"): a hostile spell
  now starts the combat lockout (a caster could strike a flagged player from range and fly
  off); a rider is let down and saved only on bare, dry ground a foot reaches, set on it
  with no drop to steer (it could be let down on a crag or tor top no foot reaches); a lost
  mount sets the rider down at the last such spot (a fall from where they were could be
  steered onto a perch, or left them on the mountains past the edge); a head never goes into
  an underside; off a plateau the rider descends a reach a tick; no takeoff while swimming;
  a rider's pet is fair game in PvP; the flight map is built at boot. Each fix has a test
  that fails with it planted back out. **Calls made in the build, the user's to overrule:** the speeds, prices and
  vendors; anyone may ride; no fuel or upkeep; the item is tradeable; a rider gets no XP share
  in the air. **Flagged:** the client does not hold the flight map (a rider is pulled back at
  the zone's edge by the reconciler); no fuzz target drives the rider's step; placeholder
  models; passengers and fighting from the air not built; up a 45 degree slope a rider
  covers up to 1.4 times its speed (the ground lifts it on top of its step); no landing in
  water or under a bridge. **At the merge:** raise the minimum
  client (rule L4), CLAUDE.md's protocol line to PD_W0034, `feat/public-hosting`'s
  `intent_class` places `Dismount`, regenerate the planner and the Trello board.
  **Vehicles DESIGNED 2026-12-13: `docs/design/vehicles.md`, fourteen decisions waiting on the
  user (its section 9), nothing built** (user: "a solid design for vehicles would be very wise",
  "multiple characters should be able to ride on the same vehicle and move around on the same
  vehicle without killing the server", Space Engineers and Star Citizen as references). A
  vehicle is a server entity with passengers stored in its own frame (Star Citizen's local grid,
  one level, turning only; WoW's transport offset on the wire), moved kinematically once a tick
  by the rules already built (the flight map, water and currents, the roam map), deck walking
  against a dozen local prisms, passengers' Positions gated like mobs'; player building later
  with a Space Engineers style budget, compiled into simple shapes and never simulated part by
  part. **REVIEWED AND REVISED the same night** (the user: "i want this to be ironed out and
  ready when Fable becomes available"; an independent review against the code, each finding
  verified and folded in; the design's section "The review of 2026-12-13"): nobody is ever set
  down from their deck position (`Obstacles::place` returns the asked point, climbs onto tops
  and searches 40 m with no solids check: a perch and a way through walls), the deck walk is
  held inside the deck outline (no stepping or jumping off), every hull circle is tested over
  its disc up to the kind's full height and the pose taken whole or not at all, one
  `untouchable()` replaces `is_flying()` at every immunity and share site (a boat passenger
  would otherwise collect XP while immune), pets stand down and earn nothing for an owner
  aboard, every server move detaches a passenger first, corpses and saves go to a checked
  set-down spot, boats stay off the Coldrun's chute, the pet id range is closed below the
  vehicles', and the cost is measured by a step benchmark and message counts (a 50-client test
  cannot run in this harness: registration is throttled, `MAX_CLIENTS` is 64). Slice 1 split
  into 1a (seats; the mounts move over), 1b (boats), 1c (walking on decks), the soak landing
  with 1a. **Fifteen decisions** now (the fifteenth: hold player flight to ship with 1a, or ship
  it now). **The build handoff: `docs/design/handoff_vehicles_slice1.md`** (every anchor read
  in the code, the order, the tests, the traps).
  **DECIDED 2026-12-14 (user), four in their words:** "For now hold it and ship once with the
  vehicles" (decision 15); who may board, "For now anyone. Player should be able to choose who
  they allow. Perhaps a "Group", "all", "friends", etc. options for filtering vehicles. but for
  now in testing its open by default." (3); pets, "your rec sounds great" (13); "all seats
  should be accessible by anyone who is allows" (14). The other eleven are taken as
  recommended until the user says otherwise.
  **SLICE 1a (SEATS) BUILT 2026-12-14 and 12-15 on `feat/player-flight` in both repos, local,
  pending the user's word to ship and the playtest** (server `0970959`, `6f21397`, `4cbeffb`;
  client `90190a7`, `5259b4d`; nothing pushed, merged, exported or deployed; the design's
  "As built: slice 1a"; `vehicles_slice1a_checklist.md`, 83 rows, two seats, which replaces
  `player_flight_checklist.md`; session note `session_2026_12_15_vehicles_slice1a.md`; rules
  A12 and A13). The mount above is replaced before it ever shipped, under the same unshipped
  PD_W0034 (`Board`, `Disembark`, `VehicleSpawn`, `VehiclePosition`, `PlayerAboard`; `Dismount`
  and `PlayerMount` are gone; no migration). A vehicle is a server entity with seats, summoned
  by its owner's deed: the Griffon Feather and the Clockwork Ornithopter Key (one seat each,
  gone when empty) and a new Gyrocopter Key (Hadrik, 2,500 c) for the two-seat Gnomish
  Gyrocopter (waits five minutes empty). Whoever sits at the helm steers, with a direction
  and a facing; the hull moves whole or not at all, over flyable cells, stopped by every solid
  from its base to its top, 120 m over its floor at most. Everyone else rides where their seat
  is, with no Position of their own. Anyone in reach may take a free seat (a right-click,
  `/board [seat | helm]`) and move between seats (`/seat`); nobody leaves except low over
  ground a body could walk to (`/disembark`, the sit key), and whoever is aboard when a vehicle
  ends (put away, its deed or its owner gone, a death, a save) is set down on such ground,
  never where their seat was. One predicate, `untouchable()`, for a GM in flight and anyone
  aboard: nothing is fought, cast or earned to or from a seat, and a kill credited to someone
  aboard pays nothing (a pet left at a camp farms nothing). **The vehicle soak**
  (`world/fuzzing/vehicles.rs`, fuzz target `vehicle_voyage`; 400 voyages in every `cargo
  test`, 60,000 clean): its first run found a climb through a deck (a 2.6 m hull stopped
  exactly under an underside rounded into it; `CEILING_GAP`); 48 planted faults caught. **The
  step is held for the client's copy:** the server keeps its answers for 800 steps and 150
  hull floors (`data/vehicle_step_fixtures.txt`) and `tools/check_vehicle_step.gd` replays
  them through `scripts/vehicle_step.gd` (20 client and 5 server planted faults caught).
  Client: `RemoteVehicleManager`, `RemoteVehicle`, `VehicleDriver` (the helm's prediction,
  reconciled by `driver_ack`), `VehicleModel`; `probe_vehicles.gd` (92 checks, 31 planted
  faults caught). **Reviewed** (`/code-review`, eight small findings, seven fixed, each with a
  test that fails on the old behaviour): a `Board` no longer tells a vehicle that is not there
  from one out of reach (it let a modified client in town count the vehicles out in the
  zone); an owner aboard lands what is theirs to fly before the deed puts it away (a step to
  the passenger seat was a way round the landing); steering ends a camp; a seat number past
  255 no longer arrives as "any seat"; a held landing key asks once; the vehicle table is
  read at boot. Tests: 602 unit and 229 world green, fmt and clippy clean, all 27 client
  checks and all 41 probes. **Flagged, the user's to judge after play:** a passenger cannot
  leave in the air except by `/camp` (a bail-out that pays for the height is one answer); the
  boarding filter (all, group, friends) is not built; a seat is not sitting for regen or the
  spell book; the hulls are taller than a body (no griffon through a doorway); a vehicle
  taken on the run starts forward for a round trip ("stand still to board" would end it); the
  camera stays the rider's own; the client holds no flight map. **Left:** the fuzz hour in
  WSL; slices 1b (boats) and 1c (walking on decks, the cost numbers); at the merge, the
  minimum client (rule L4), the protocol line, `feat/public-hosting`'s `intent_class`
  (`Board`, `Disembark` in place of `Dismount`), the deploy branch merged in, the planner
  and the Trello board.
  **Slice 1b (boats) BUILT 2026-12-15 and REVIEWED 2026-12-16, local on `feat/player-flight`
  in both repos, unshipped** (server `05a4647`, `3490a25`, `e5247c8`, `fb678f1`; client
  `0868555`, `b3a487d`, `0d50282` and the records commit; no wire change;
  `vehicles_slice1b_boats_checklist.md`, unrun; the design's "As built: slice 1b"; rule A14). A six-seat Rowboat (deed the Rowboat Oar, 600 c, Elara) that
  lies only where all of its hull floats, is carried by the river, is launched at the water's
  edge or from the water and left into the water. Two rule holes found and closed before any
  play (a small fast hull hopping a wall of water on the slant; an air hull lifted over a wall
  of water in one tick, old since 1a, found by the long soak and the fuzzer). **For the user:
  no boat passes any of the three bridges** (a Rowboat needs 2.10 m clear, they give 1.32 to
  2.07 m), rapids stop boats, an empty boat does not drift. **The review (2026-12-16, an Opus
  session; the user: "Do it all"; the design's "The review of slice 1b"):** a boat no longer
  rides over a sunken wall a swimmer cannot pass (rule A14), a seat is no longer reached
  through a floor or a roof (rule A13, older than 1b), the helm's heading holds below 20
  frames a second, a bend in a rapid is as steep as its steeper stretch, a diver is told to
  come up; the water wall is held by the fixtures and now by the 400-voyage soak (it fails at
  voyage 135 with the fault planted). 619 unit and 231 world tests, the 60,000-voyage soak,
  all 28 client checks and 42 probes; eleven faults planted one at a time, each caught; the
  fuzz hour in the session note. **Left:** slice 1c (Fable); at the merge, the handoff's
  "When it ships" (the coast took `PD_W0034` on the deploy branch, so this takes `PD_W0035`;
  the minimum client above 0.7.0, the hosting branch holding 0.8.0); and **the user's call on
  the coast's open sea: a merged boat would cross its fatigue line freely**.
  **Slice 1c (walking on decks, the airship) BUILT 2026-12-22 and REVIEWED in four rounds that
  night, local on `feat/player-flight` in both repos, unshipped** (the user, 2026-12-22: "Please
  review this and pick up where we left off", then "Swarm that shit. I believe in you!"; server
  `9f56410` to `04c9aad`, client `372a216` to `f059474`; wire `PD_W0035`, minimum client 0.11.0 on
  both sides, no migration; nothing pushed, merged into a deploy branch, exported or deployed; the
  design's "As built: slice 1c" and "The reviews of slice 1c";
  `vehicles_slice1c_decks_checklist.md`, 76 rows, two seats, and the two older sheets now 94 and
  62 rows; session note `session_2026_12_22_vehicles_slice1c.md`; rules A15, A16, A17 and C6 new,
  A5, A12, A13, A14, C5 and L1 amended). **An Airship** (the Airship Bell, 12,000 c, Hadrik): 22 m
  long, 12 m/s, nine seats, twelve aboard, waits five minutes empty. Everyone out of a seat walks,
  runs, crouches, jumps and sits on her deck while she flies: up the step to the stern, into the
  cabin, onto the crates. **The deck is walked in the ship's own frame, by the server**
  (`world/decks.rs`): a body's place aboard is kept from her middle and her heading, so nothing
  she does moves anyone on her; the walk is the ground's own rule on the deck's solids, with a
  wall round the outline at every height, so nobody walks, jumps or slides off; every Move says
  what its sender stands on (the ground, a seat, a deck), and one made for another place than the
  server has the body in asks for nothing. A walker is told their own place every tick, the others
  when it changes and twice a second; nothing is sent for anyone seated. The client predicts its
  own body with the same step (`check_deck_step.gd` replays the server's answers) and draws
  everyone else a tenth of a second behind, on the ship as she is drawn. **What it costs** (the
  user's "without killing the server"; a release build, the shipped zone): fifty aboard an airship
  under way with twenty of them walking take the vehicle step 0.13 ms a tick, and the step and the
  relay together 0.29 ms at the 99th percentile, against a tick of 50 ms; they cost 968 messages a
  tick where the same fifty standing together on the ground cost 2,500; twelve real clients over
  their own sockets cost 84 messages a tick aboard against 144 ashore, with ticks of 0.54 ms, and
  the ship's place reached every client on every tick. A ship full of people costs less to carry
  than the same people standing in a field. **The reviews** (four rounds on the user's word, 34
  read-only agents on Opus in all, the later rounds on what the one before had changed; every
  finding read in the source and fixed alone, with a test that fails without the fix): holes older
  than vehicles and live on the R720 (the entries at the top of Security / exploits: the perch
  rule in all its forms, a run off a cliff that stopped at its edge, the lobby's ghost, hostile
  spells that angered nothing, a hold that held only from the next Move); in the deck's step, a
  jump that mounted a jump and a step, a body standing in the air beside a crate; a long hull with
  its bow over a cliff's top that set everyone down on the valley's floor for nothing, by a
  gangway, by ending or by a save; a spell's bar that ran on in a seat; a pet on guard that earned
  for an owner safe in a seat; a fall or drowning refusing a seat as a fight does; an airship let
  go low that hung unless her driver left one way of four; riders left standing in the air where a
  vehicle and its watcher crossed a line of view in one tick; on the client, a ship parked over
  one's own corpse taking every right-click, a dead rider drawn at the seat's height, autorun
  carried into a seat and ashore, a snared walker surging on a deck, a spell memorized on a deck
  broken off because the ship had moved; and fourteen sheet rows that said what the code does not
  do. **Found on the way:** a server run on Windows ticked 16 times a second (`eeecd32`; the R720
  never did); the fuzz targets had not built since Coldrun (`d82015e`); the deck probe went by the
  wall clock and failed some runs on a busy machine (one clock now,
  `RemoteVehicleManager.deck_clock`, which a probe or a film sets to its own count of frames; its
  check lines are the same on every run); a swimming test that passed by luck (`6d1716a`). **Tests
  on the final tips:** the whole server suite (1,030: 721 unit tests and sixteen soaks, 246 with
  real clients, and the rest), clippy, fmt and the fuzzing build clean; 33 of 33 client checks and
  62 of 63 probes; 135 faults planted one at a time, each caught; a million keep-aways, 400,000
  chases, 60,000 voyages and a million walks of the soaks, 123,764 fights of two people out of
  reach on the zone's own ground, and fuzzing (two and a half hours over the four targets), all
  clean. **Both deploy branches are merged in** (the valley; the client's records to `ff6e050`).
  **The open sea question above is closed** (2026-12-17: the sea tires nobody, so boats cross it
  as swimmers do, and the plate's hold is the edge). **Flagged, the user's to judge after play:**
  nobody rests aboard (no seated regeneration on a deck or in a seat; memorizing is allowed
  sitting on a deck); a pet stands and takes it while its owner is aboard; a fall on a deck costs
  nothing; an airship hovering under three metres comes to rest when her driver gets up; half a
  second between two places aboard and after a refusal for want of room; the airship's speed,
  places and price; the camera turning with the vehicle for passengers; a walking key getting a
  passenger up; the rowboat wearing the art agent's harbour boat (its bailer moved, the moored
  boats' oars left out); `probe_window_geometry.gd` fails on the dev box since 2026-12-22 because
  it reads the player's saved chat layout (the UI's probe, not touched). **Left:** the user's word
  to ship all three slices at once (whatever the deploy branches have gained merged in, the DLL
  rebuilt from the merged server, `Board` and `Disembark` into the hosting branch's
  `intent_class`, the zip and the redeploy together, the planner and the Trello board); the three
  sheets; the airship's own model (placeholder shapes now; a brief for the art agent is written,
  `docs/design/brief_airship_model.md`, and no run has been made); and, noted and not built, the
  boarding filter (all, group, friends), boats that pass what they fit under, ground vehicles,
  building your own.
  **2026-12-23 (evening), the user's answers to the report.** The fixes for the live holes
  shipped ahead (the Security entries above; server `1f83186` on the deploy branch), so this
  server branch has the deploy branch merged in again with its own tree kept (`54417c6`: every
  one of those fixes already stands here in its own commit) and the new cooldown ledger picked on
  top (`cc127bf`); the client's records are merged to `3d0dc4a`. Shipping the vehicles:
  "understood", still the user's word to give. **The airship will be expensive, in money, in
  materials or in both (user: "i think it will be expensive in either money, materiels or
  both")**: she cost 1 gold 20 silver then, a testing price (free since 2026-12-30, until the game has
  prices); the number and the materials are the user's, and materials wait on server-side tradeskills.
  **Her model waits for Saturday 12-26**
  (user: "waiting for saturday"; the art agent's week resets then, the brief is written, and no
  run is made without the user's word). The interiors branch took the same wire id and client
  version (PD_W0035, 0.11.0): whichever of the two ships second moves up.
  **2026-12-24: the open doors build merged in, local** (user: "Go ahead with the merge."; server
  `a6bc287` the merge, `10500c4` the rules and `222f227` two soak rules corrected, client
  `6fb7068`, `8041a4d` and `4d8cab1`; nothing
  pushed, merged into a deploy branch, exported or deployed; session note
  `session_2026_12_24_vehicles_merge_open_doors.md`; the design's "The open doors build merged
  in"). The open doors build shipped first with `PD_W0035` and 0.11.0, so **the vehicles are wire
  `PD_W0036` and minimum client 0.12.0** on both sides (test
  `the_compiled_minimum_is_above_the_last_build_without_vehicles`; the login test refuses 0.11.0).
  The doors' messages keep their places on the wire and the vehicles' follow them; the world loop
  runs the doors, then the vehicles, then the movement. A deck walks by the ground's own step,
  which the interiors changed, so the deck fixtures are recorded again and the client's deck walk
  follows. **Three things were wrong where a door and a vehicle meet, none live, each fixed with a
  test that fails without the fix:** a rider's click on a door was answered with the flier's
  words (refused with the rider's own line now, and the client asks nothing); a door could shut on
  a hull standing in its doorway and leave the vehicle inside a wall (a door waits for a hull as
  for a body, `doors::doorway_held_by_hull`, and a hand is told "Something is in the doorway.");
  and a doorway could be the spot a vehicle remembered for setting people down, so a door shut on
  it since sent everyone aboard to the town's arrival point, a free trip home from wherever a door
  stands (a doorway is never a set-down spot, open or shut, `Obstacles::in_doorway`). An open leaf
  is no floor. Rules A13 and A18. **On the committed tips:** fmt and clippy clean, 783 unit tests
  and 17 soaks, 256 tests with real clients, the small suites; all 35 client checks and all 65
  probes against that server; five planted faults each caught. Four door rows on the decks sheet
  (section 9). **The long runs** on the merged server: 200,000 walks, 20,000 chases, 20,000
  keep-aways (and 20,000 with doors), 20,000 ways, every solid's placements and the placement's
  cost (17 microseconds on average over Coldrun, as on the deploy branch) clean; **60,000 voyages
  stopped at voyage 684 and the fuzzer stopped two targets, both on the soaks' own rules, neither
  a fault of the game's** (server `222f227`, tests only). On a deck a jump beside a step now peaks
  about 1.4 m over its footing, not 1.225 m: the ground's rule since the interiors carries a
  rising body onto a floor it meets and lets it rise on, and a deck is walked by the ground's
  rule; nothing new is reached and the outline is a wall at every height; the voyage soak's book
  asks that rule tick by tick now, and the old bug planted back (the step going up with the body)
  is caught by it. And the walk soak counted a top within 2 cm over a body's feet as its floor
  where its head had no room on it (a GM flown into a rock and flung up under a slab): the walk
  is the eighth of the found walks. **That walk fails the same way on the deploy branch
  (`e8512e1`): the gap is in the open doors build's soak as shipped; the server is right in it
  and only a GM's flight and fling lead there, so it holds no redeploy.** After the corrections:
  200,000 walks and 60,000 voyages clean. **Flagged, not built:** the voyage soak's sceneries have no doors; a hull at rest
  on a shut gate's top hangs when the gate opens, until it moves; a parked vehicle holds a door
  open, which matters once doors lock. The interiors' note that a moving deck must count as a
  door that moved does not apply (bodies on the ground do not collide with vehicles). **To ship
  both in one redeploy** (the user asked, 2026-12-24): the vehicles must be shipped first (both
  branches to the deploy branches, a fast-forward each as of this note; the wire layer from the
  deploy server; a new zip; the boot rehearsed), the boot line then reading `min_client=0.12.0`
  and the `b39dd2a` zip refused at login. That push and export wait on the user's word.
  **The merge read again the same night by five read-only readers** (the user: "if it would be
  beneficial for you to swarm this issue with some Opus 5.6 assistants, you have my
  authorization."; one seam each: the wire, the client, movement with decks and placement, doors
  against vehicles, the handlers; the session note's section 8). Each finding was checked in the
  source; four were faults, none live, each fixed with a test that fails without the fix
  (server `d6296e2`, client `489d4db`, local). (1) **A door worked, or a bag looted, from the
  seat, in the tick of boarding:** a `UseDoor` or a loot that arrives while the body still stands
  on the ground is only stored, and the door and loot steps run after the boarding step; each
  asks again when it acts now (`handlers::untouchable_refusal`; test
  `what_is_asked_in_the_tick_of_boarding_is_not_done_from_the_seat`). (2) **A vehicle could set
  its riders down inside a shut house:** `landing_spot` asked whether the sky was open over the
  point under a body's middle, and a point fits through the crack between the two halves of a
  roof; on Coldrun fourteen sampled spots inside one waterfront house answered, a way into any
  such room and, once doors lock, past a lock. It asks a body's whole width now
  (`Obstacles::bare_over`), and going aboard from below asks the same of the underside, so a
  hull at rest on a roof is not boarded through the crack; tests
  `a_crack_between_two_roofs_is_no_way_down_and_no_way_aboard` and, over the real town,
  `a_vehicle_sets_nobody_down_where_no_foot_comes_with_the_doors_shut` (every landing spot in
  and about each of the 75 buildings is ground the real step walks to from the street with every
  door shut: 12,252 spots, none unreached; the old rule planted back fails on the fourteen).
  (3) The ground under a leaf hung over open ground answers the same open or shut
  (`the_ground_under_a_hung_leaf_answers_the_same_open_or_shut`). (4) The client stood a rising
  body on a step the server had carried it onto in a jump on a deck, a hitch beside a ship's
  stair (`DeckWalker._put_right`; two probe checks). Rules A12, A13 and A18; three rows added to
  the decks sheet's section 9. **On the final tips:** fmt and clippy clean, 786 unit tests and
  17 soaks, 257 tests with real clients, 60,000 voyages, all 35 client checks and all 65
  probes; the boot rehearsed (`build="d6296e2" min_client=0.12.0 dev_cmds=false`, the terrain
  and obstacle hashes those of the open doors build, `vehicle table kinds=5`, `ledger check
  mismatches=0`). **The fuzz hours:** the first, on `10500c4`, ran the two mob targets clean
  (`mob_chase` 332,518 runs, `mob_keep_away` 204,412) and stopped the other two on the soaks'
  own rules; the second, on `222f227`, ran `walk` (646,553 runs) and `vehicle_voyage` (170,566)
  clean; the third, `vehicle_voyage` alone on `d6296e2` with the review's fixes in, 289,529
  runs clean.
  **Found by the readers and not touched, the user's calls** (all older than both builds but
  the second): a relog brings a Beast Master's warder back at full health at once (its respawn
  timer is not in the cooldown ledger); a relog clears the ten seconds "in a fight" that stop a
  boarding (low: a clean quit is an instant exit by design); `Consider` has no range or view
  check, so a client can ask which mob ids are alive anywhere in the zone; `/pet attack` on a
  player's id answers "Unable to attack <name>." from anywhere (an id-to-name map and an
  is-online test, of the kind closed for spells in October); merchants, quest turn-ins and the
  bank answer a body in a seat within their range (a design question); three nooks on the quay
  (about (-770, 793)) a set-down body must jump out of.
  **MERGED, PUSHED AND EXPORTED 2026-12-25 (user, asked whether to ship so that one redeploy
  carries flying and buildings: "Excellent work. Go ahead."), pending the R720 redeploy and the
  playtest.** Neither deploy branch had moved overnight, so both fast-forwarded to
  `feat/player-flight` and were pushed by name: server `d6296e2`, client `4aa36ce` (the testers'
  guide and checklist name the vehicles: what there is to ride, the deeds' prices and sellers,
  the keys, ten rows 29l to 29u). Wire `PD_W0036`, minimum client **0.12.0**, no migration, no
  SQL; the terrain and the obstacles are the open doors build's. On the deploy checkouts: fmt
  and clippy clean with and without the fuzzing feature, the whole server suite (786 unit tests,
  17 soaks, 257 tests with real clients, the small suites), all 35 client checks and all 65
  probes (after an `--import`, with the wire layer built from the deploy server). A third fuzz
  hour ran on `d6296e2` before the push (`vehicle_voyage`, 289,529 runs, clean). The zip
  `builds/ProjectDawn-alpha-4aa36ce.zip` (182,263,636 bytes; stamped `4aa36ce`, a release
  export from the clean pushed checkout, the DLL built from the deploy server) replaces
  `b39dd2a` and every zip before it; unpacked, it boots with nothing in its log and passes
  `check_wire_layer`, `probe_vehicles`, `probe_decks`, `probe_deck_walker`, `probe_doors`,
  `probe_town`, `probe_zone_world_loads`, `probe_standing_on_scenery`, `check_zone_scenery`,
  `check_interiors` and `check_vehicle_lockstep` from inside the pack. Rehearsed on a copy of
  the dev database with the deploy checkout's release binary: `build="d6296e2"
  min_client=0.12.0 dev_cmds=false roamers=on terrain=400x400 cells of 10 m, floor -60, hash
  a45ef5341205 obstacles=57941 prisms (46512 walk, 48330 sight, 275 doors), hash db4793308c8d`,
  then the water line, `wandering wildlife roamers=on slots=89 animals=113`, `flight map
  flyable_share=75.7%`, `vehicle table kinds=5`, `ledger check mismatches=0`. **The one
  redeploy now carries the live holes (`1f83186`), the login on a deck (`aafd980`), the open
  doors build (`e8512e1`) and the vehicles.** **Left, the user's:** the redeploy (stop, copy,
  start) and the zip to every tester in the same hour (0.11.0 and older are refused at login
  from the first start); then `vehicles_slice1a_checklist.md`,
  `vehicles_slice1b_boats_checklist.md` and `vehicles_slice1c_decks_checklist.md`, beside the
  interiors and live holes sheets. **Left for the other branches:** `feat/public-hosting` takes
  the deploy branch in, places `UseDoor`, `Board` and `Disembark` in `intent_class` and goes
  above 0.12.0; `feat/portal-pit` and `feat/gnome-animation` take it in (the riding pose is
  wired to `RaceAnimator.set_riding` then). **Still open, the user's calls:** who may board (an
  owner's filter: all, group, friends), the airship's price (free for now, 2026-12-30; she
  is to be expensive), her model (the brief waits for the user's word to send it to Astra), and
  the six things the readers found and left.
  **DEPLOYED 2026-12-28 19:55 UTC** (R720 boot line `build="d6296e2" min_client=0.12.0
  dev_cmds=false roamers=on`, terrain `a45ef5341205`, obstacles `57941 prisms (46512 walk, 48330
  sight, 275 doors), hash db4793308c8d`, `flight map flyable_share=75.7%`, `vehicle table kinds=5`,
  seven corpses loaded, nobody online at the stop, `saved=0 unsaved=0`, `ledger check
  mismatches=0`). One redeploy for the live holes, the login on a deck, the open doors and the
  vehicles. The zip to send is `4aa36ce`; 0.11.0 and older are refused at login from now on.
  **The next slices PLANNED 2026-12-30, nothing of them built but the free deeds:
  `docs/design/vehicles_damage_horses_ships_crafting.md`** (the user's answers to the status report,
  each quoted in its section 1, then "Go ahead and begin planning the way you want to."; session note
  `session_2026_12_30_vehicles_next_plan_and_free_deeds.md`). One rule for who can strike whom in place
  of "anyone aboard is untouchable" (a creature hunts only the vehicles it is as fast as, and only
  those can be fought from one); a vehicle becomes a row in its owner's stable that keeps its damage (a
  migration: the user's yes first); wrecks are mended, never lost; creatures of the sea and the sky;
  horses and carts ("Riders can be attacked and dismounted."); a crew's repairs; The Abstention's twin
  as the first big ship, and the sea cave; vehicles crafted from a frame and parts ("similar to
  speeders in SWG"), so block building is set aside; an owner who can put people ashore
  ("Eventually"). The airship's model keeps its place in the art order; merchants, quests and the bank
  go on serving somebody in a seat ("a midevil drive through"). **The four calls that change the most
  ANSWERED the same day, each as recommended (user: "yes to all four"):** vehicles are crafted from a
  frame and parts, and block building is dropped; the first blow that hurts throws a rider (the rule of
  2026-05-24 kept, no chance of it); a vehicle lives in its owner's stable and not in the bag (its
  migration still waits for its own yes); something hunts the sky at night and over the mountains. The
  five smaller calls stand as recommended unless the user says otherwise (the plan's section 16).
  Slices after the door, each on its own yes.
  **FREE DEEDS BUILT 2026-12-30** (user: "We havent figured out the cost of anything yet. right now it
  should be free so people can test it."), **MERGED AND PUSHED 2026-12-31 (user: "yes to all four,
  go ahead and merge and push"; server `fba7d9e`, client `ef12eec`), pending the January 5 zip and redeploy
  together.** All five cost nothing until the game has prices, one of each to a character, and NO DROP
  while they are free (my call: coin is the only thing that bounds how much a modified client can throw
  on the ground; a test holds the pair, so whoever sets a price takes the flag off); the merchant's
  list says Free. Rules I4 and I5. No wire change, no migration; none of the 62 must-play rows changes.
  **The review before the push** (read-only readers, four rounds; session note section 5) closed more of
  the same kind, each with a test that fails without the fix, and all live on the R720 until the January 5
  redeploy: a heap of bodies or bags in the square could keep everybody from arriving there, since whoever
  came in sight of it was sent all of it at once and past 64 KB the connection ends (an account's characters
  leave **ten bodies besides the newest** now, my number; one more and the one worth the least goes, a
  character's dearest only when nothing else is left; and bodies and bags fill at most half of a player's
  channel, rule X3); a relog was a fresh swing and a meditation roll (S6); and a swing at an id told from
  anywhere whose pet it was and who was online (A4).
  What it found that is older has an entry of its own under Security, "Older holes the review of the free
  deeds found".
- [ ] **Faction system** — race/class affects NPC standing; guards attack on sight. Also the
  user's 2026-05-05 framing, recovered by the 2026-09-29 audit: players should be able to
  attack NPCs and suffer the consequences (evil races farming reputation by killing good
  merchants/guards/villagers, good races by killing bad guards); ask the user for the
  reputation rules before designing.
  **DESIGNED 2026-10-20: `docs/design/factions_and_alignment.md`**, nine decisions waiting on
  the user (§6), nothing built. The user's direction, the same day, turned the alignment
  build into this: "I think casting spells should have a pretty miniscule effect in the over
  all... We need factions: Killing mobs and running quests are the big two", and the
  equation: **"spells: .001% of their spell cost."** Researched: EQEmu's faction code (a
  kill's hits go to every player on the mob's hate list, each NPC's hit table negated for
  quests, standing capped per faction, nine levels at 1100 / 750 / 500 / 100 / 0 / -100 /
  -500 / -750, no charisma term, merchants con Dubious at worst), P99's table and rules
  (vendors refuse at Dubious, quests need Indifferent, kill-on-sight at Threatening), SWG's
  two systems (GCW points from kills and missions, spent at a recruiter; every other faction a
  -5000 to 5000 standing moved by killing its enemies). The design: `factions.toml` (six to
  start: the town, the Watch, gnolls, bandits, the restless dead, wildlife, with ally and
  enemy links), a `faction` on every mob and NPC, a kill paying `-hit` to its faction and
  `+hit / 2` to each enemy (`hit = 4 + level`, named x3, derived from the links instead of a
  table per mob), quests with explicit `faction_hits`, standing persisted and clamped at
  2000, a `Consider` intent for the con line, vendors refusing at Dubious and quest givers at
  Apprehensive; and **alignment server-owned**: a float score moved by kills (per-mob tiers
  from `events.md`), quests (`alignment_delta`) and spells at a hundred-thousandth of their
  mana, the momentum rule, seeded once from the class start, feeding the prestige-class
  gates and the 0.7 / 0.4 off-side penalty on the server, the client told by
  `AlignmentUpdate`. Migration 0016 and a bump. Ten-point exploit ledger. Three slices:
  the system; guards that fight and attackable NPCs (the user's 2026-05-05 framing);
  SWG's joinable faction with spendable standing. After the door by the schedule.
  **ALL NINE DECIDED 2026-10-23 (user), recorded in the design's §6; build-ready, not
  built:** the six factions and the derived hit rule; **a kill's hits go to EQ's hate list**
  ("EQ's hate list is the way"), not the XP group; EQEmu's thresholds ("I think we can trust
  EQEmu"; P99's two pages are player estimates 50 to 100 points either side); vendors and
  the banker refuse at Dubious, quest givers at Apprehensive, the soul binder always serves;
  alignment seeded from the class start once; the 0.7 / 0.4 off-side penalty kept, on the
  server; everyone Indifferent in v1 **with the race-and-class start table built and empty**
  ("can we build the system for this?"); the content values as proposed; no GM freeze, and
  **a GM faction tool**: sliders in the Test Panel setting the GM's OWN standing with each
  faction to an absolute value through a `DevSetFaction` intent, GM-only and audited like
  every dev command (EQEmu's own are `#faction review / reset / view` and
  `#factionassociation`, a delta; EQ Live's Guide robes were identification with small stats,
  the powers being the account flag, so a "Breastplate of Indifference" is a later cosmetic).
  Planner d10 answered; the build sits on the after-the-door strip.
  **SLICE 1 BUILT 2026-10-23, pending the Oct 22 bump and the playtest** (user: "Lets rock
  and roll!"; `feat/server-speed`, server `5efd45d` + `30c270a`, client `22ebde7`;
  `factions_checklist.md`, 37 rows; migration `0016_factions_and_alignment.sql`, forward-only,
  ships in the merged build). Server: `data/factions.toml` (six factions, ally and enemy
  links, empty race and class start tables read from day one), a `faction` and `alignment`
  tier on every camp mob and NPC, `faction_hits` and `alignment_delta` on all nine quests;
  `world/factions.rs` and `world/alignment.rs`; a kill pays `-(4 + level)` (x3 named) to its
  faction and half of it to each enemy, to everyone on the mob's hate list (its damage and
  threat maps together, so a missed swing or a healer it hated counts), and the kill's
  alignment move goes to the top damager; quest turn-in pays its explicit hits and delta;
  standing per character in `character_factions`, clamped at 2000, conned at EQEmu's nine
  levels, sent as `FactionUpdate`; merchants and the banker refuse at Dubious or worse ("X will
  not deal with you."), quest givers at Apprehensive or worse, at accept and turn-in ("X has
  nothing to say to you."), the soul binder never; alignment held by the server
  (`alignment_score`, existing since 0001 and never written, plus `alignment_seeded`), seeded
  once from the class start, moved by kills, quests and every cast (0.001% of its mana, the
  user's equation, through the momentum rule), sent as `AlignmentUpdate` on a 0.01 move or a
  tier crossing; the prestige class decided by the server at the cast, memorize and skill gates
  (a Paladin at Evil casts the Fallen kit and loses the Paladin's), the seven prestige spells on
  the server with the client's numbers (spell lockstep 149 shared, 9 client-only, zero drift);
  the 0.7 / 0.4 off-side penalty applied as a penalised copy of the spell. Wire, under PD_W0028:
  `Consider` (an NPC by id or display name, a mob by entity id; EQ's faction phrase plus one
  level phrase per colour, the colour bands from the P99 wiki's Consider page; anything else
  gets "You cannot consider that.") and the GM-only, audited `DevSetFaction` (the GM's own
  standing, set to an absolute value), `FactionUpdate`, `AlignmentUpdate`; the DLL's signals and
  sends. Client: `Alignment` follows the server (the class seed applies only until the server
  speaks, so a class re-apply no longer resets it; the first server score re-runs the kits);
  `/con` (`/consider`) and `/factions`; the Test Panel's FACTIONS (GM) sliders; its normal
  mobs renamed to camp names, so a dev spawn (named or not) carries its camp's faction;
  `data/faction_definitions.gd` held by `tools/check_faction_lockstep.gd`. Tests: unit (the
  table, hits, levels, the con bands, the penalty copy, momentum, a dev spawn's camp faction)
  and five integration tests, each failing on the previous server (a kill pays the hate list
  and moves the killer's alignment; a quest pays its hits and a shunned Brom refuses, the
  standing surviving a relog; a plain account's slider is a silent no-op and Consider names no
  standing; a Paladin at Evil casts the Fallen kit and not the Paladin's; a Neutral Paladin
  casts at 0.7); `tools/probe_factions.gd`, 17 checks. Suite: 324 unit, 133 of 134
  integration; the one failure, `pet_pulls_aggro_via_threat_reaggro`, fails on the branch
  without this build too (filed under the EQ parity entry). **Calls made in the build, for the
  user to overrule:** the hate list is damage plus threat; the alignment move goes to the top
  damager, not the group; the con line is two sentences, not EQ's double-dash join, with one
  level phrase per colour (the P99 page varies them by level band above 6); `/con` names an
  NPC by its display name (the client holds no server ids for NPCs); the quest-accept gate
  uses the quest's turn-in NPC as its giver; the GM slider sets the standing NPCs see.
  **Not built, flagged:** the faction on the character sheet and a dialogue header (the
  design's slice 1 named both; `/factions` is the readout for now); a per-tick budget on
  `Consider` (add `Consider` and `DevSetFaction` to the intent budgets when
  `feat/public-hosting` merges); a GM tool for alignment (the checklist sets it by hand in
  SQLite); coloured con lines; conning players.
- [x] **Time of day is per-client; make it server-driven** — **DONE + playtested 2026-10-09**
  (`time_of_day_checklist.md`, every row PASS including §2's two seats: the clocks agreed to the
  minute and through a full day, dusk came together, the sky carried on across a relaunch and a
  server restart, no step at the minute sends, the Test Panel's Pause behaves, night vision
  intact; the old-client row skipped by choice). What exists is in systems_overview → World &
  environment. *(Original entry:)* *(reported 2026-08-14; this is the
  "server broadcast is planned" line in "Known client↔server drift" made into a real item)*. No two
  players share a sky. `autoloads/time_of_day.gd` starts at `START_HOUR = 8.0` and advances purely
  from `_process(delta)` against a 20-minute `DAY_DURATION`, so the clock restarts at 8 AM every
  time the **game process** launches (it's an autoload, so it's already ticking at the login screen,
  not from character login) and then drifts by client uptime. Two friends who launched an hour apart
  are in different parts of the day.
  **Half the wire already exists, dormant.** `ServerWorldMsg::TimeOfDay { hour: f32 }` is declared
  at `protocol/src/world.rs:1074` and `server_design.md:348` documents it as broadcast *"every 1
  minute"* — but **nothing in the server ever constructs it**, and neither `gdext_net` nor `Net`
  handles it. Same shape as `BindAtCurrentLocation` before the respawn sprint: a variant with no
  sender and no receiver.
  **Work:** a server-side world clock ticked in the world loop and broadcast on a cadence; a gdext
  decode plus a `Net` signal; and `TimeOfDay` becoming a *follower* — adopt the server hour and keep
  interpolating locally between broadcasts so the sky doesn't step once a minute. The authoritative
  day length moves server-side; `DAY_DURATION` stays only as the offline / Test Room fallback. No
  protocol bump (the variant is already in the shared enum), but it does need a gdext rebuild and a
  client re-export.
  **BUILT 2026-10-04, pending playtest** (server `e8164b1`, client in this commit;
  `time_of_day_checklist.md`; needs the redeploy AND the export, in either order). The server's
  new `world/clock.rs` derives the hour from the wall clock over a 20-minute day, so every
  client is told the same hour, a restart does not reset the day, and nothing is persisted.
  The hour goes to each player on entering the world and to everyone once a minute. The wire
  layer decodes it (`time_of_day` signal, rebuilt DLL), `Net` re-emits `world_time_of_day`,
  and `TimeOfDay` follows: a difference over one game hour is a jump (the first send after
  login), anything smaller is absorbed by running the clock up to 4x fast or down to a
  quarter speed, never backwards, so the sun does not step. The Test Panel's Pause holds a
  hand-set sky; unpaused, the clock rejoins the server at the next send. Nothing on the server
  reads the hour (the sky is cosmetic; night vision is a client-side tint). An older client
  drops the message harmlessly, so the server half can deploy first. If a build ever
  carries a DLL without the signal, `Net` says so in the console and falls back to the local
  clock instead of failing to load. **Export note:** the DLL is hand-copied into `builds/`;
  the copy there today (09-25) predates this, so the export must take the rebuilt
  `addons/gdext_net/gdext_net.dll` with it.
- [ ] **A coastline and an ocean** *(user, 2026-12-15: "We need a coastline! and an ocean!")*.
  **DESIGNED 2026-12-15: `docs/design/coast_and_ocean.md`, nine decisions waiting on the user
  (its section 8), nothing built.** Researched (WoW's fatigue in open water; EverQuest's ocean
  zone walls, player reports). Proposed: the sea in the zone's south-west corner (a block of
  mountains today, no camp or road in it), a sandy bay with rocky headlands, the Coldrun running
  on from the Town Mere to the bay; a new `[[sea]]` water (a level over an outline) on both
  sides; sea level 0 with the ground's floor moved to -60 (the author's clamp, the server's
  `floor_y`, the client's Floor plane); fatigue past an open sea line as an amount (the breath
  bar relabelled, drowning's damage), the plate's hold behind it; a horizon, a small visual
  swell and surf; the walk-out proof taught that the sea's edge is held by the plate. Four
  slices. **Plans written 2026-12-15:** slices 1, 3 and 4 (the floor, the sea, the proofs,
  fatigue, dressing; one zip and redeploy, minimum client 0.7.0) are Opus's,
  `docs/design/plan_coast_and_ocean_opus.md`; slice 2 (the horizon's look, the swell, the surf;
  client only) is Fable's, `docs/design/handoff_coast_look_fable.md`, after Fable finishes the
  flying system. **ALL NINE DECIDED 2026-12-15 (user: "yes to all nine, go with your
  recommendations. Begin with the Opus work")**; the Opus build began that night on
  `feat/coast`.
  **SLICES 1, 3 AND 4 BUILT 2026-12-15 (night, unattended) on `feat/coast` in both repos,
  local, pending the user's word on the ship and the playtest** (server `a439e3a` to
  `f69a48b`, client `4edc881` to `73d09da`; nothing pushed, merged, exported or deployed;
  `coast_and_ocean_checklist.md`, 8 sections, on the client branch; session note
  `session_2026_12_15_coast_and_ocean.md`; the design's section 9 is the as-built account).
  **The Sundered Bay** in the south-west corner: a sand beach shelving to 15 m (16.5 m at most
  short of the open sea line, 36 m at the deepest), the land within 250 m eased to dunes, rocky
  headlands; the floor at -60 on both sides (no land height moved); a sea on both sides (a level
  over an outline, the bay grown 45 m so the water never ends in mid-air; an open sea polygon at
  map z -1550 / -1750, 364 m from the beach at its nearest); **the Mere Outflow** from the Town
  Mere to the bay. **Fatigue:** past the open sea line a swimmer's bar drains with its head out,
  refills only inside the line, and runs into the usual drowning; Enduring Breath does not cover
  it; GM flight exempt; `BreathUpdate` gains a trailing `fatigue` flag (`PD_W0034`; the
  vehicles branch took the same number, so whichever merges second takes `PD_W0035`); the bar
  reads `Fatigue`. **The beach:** sand painted inside the outline, nothing planted on it, a
  beached wreck, three upturned boats, fourteen driftwood logs. Terrain hash `df745666aac0`,
  obstacles 44,308 prisms, hash `d873ae0a3e32`. **The proofs:** the walk-out proof allows the
  plate's outer rows only in the open sea (165 cells, none on land), a planted way round the
  western headland is caught, `nobody_swims_off_the_plate`, the sea's closure test, three
  end-to-end tests on the compiled sea (a walker to the corpse on the floor; a mob held at the
  waterline; a swimmer fatigued and turning back), each failing with its rule off. Server 586
  unit and 226 world tests, fmt and clippy clean; all 26 client checks; rules A5, A7 and A8 on
  the branch. **Found:** the client's ground lookup clamped at the old floor of 0 (fixed:
  `TerrainMesh.FLOOR_Y`, held by the terrain lockstep check), and a body with no zone entry
  spawned inside the town's rise (fixed). **Left, the user's word first:** the ship (the
  minimum client to 0.7.0 on both sides with its test, both branches merged, the zip and the
  redeploy together, no migration, a look at saved positions inside the sea's outline before
  the stop; the door plan's freeze at `31b9238` is the user's to set aside, as for the
  Coldrun); slice 2 (Fable: the horizon, which from high up shows its edges, the swell, the
  surf); for the vehicles session, a boat or a flier over the open sea is not fatigued by this
  code. Renders: `F:/Projects/terrain_sample_renders/coast_v2`.
  **MERGED, PUSHED AND EXPORTED 2026-12-16 (user: "Push then ship"), pending the R720
  redeploy and the playtest.** The minimum client is **0.7.0** on both sides (test
  `the_compiled_minimum_is_above_the_last_build_without_the_sea`; the login test turns 0.6.0
  away), so the `6d5fabb` zip is refused at login from the redeploy on. Wire `PD_W0034`, no
  migration, no SQL. The deploy branch's records were merged into `feat/coast` and both deploy
  branches fast-forwarded and pushed by name: server `30c4783`, client `25ada02`. Verified on
  the deploy checkouts: fmt and clippy clean, the whole server workspace (587 unit, 226 world,
  auth, ledger, persistence, migration, protocol), all 26 client checks. **Found there:**
  `check_water_lockstep.gd` could not read a CRLF server file (the main checkout's `waters.toml`
  has CRLF line ends; the sea parser looked for a bare newline after an outline and read the bay
  as having no outline); fixed at read, client `25ada02`. The zip
  `builds/ProjectDawn-alpha-25ada02.zip` (43,158,188 bytes; stamped `25ada02`, a release export
  from the clean, pushed main checkout, the DLL `76602e72` rebuilt for PD_W0034), unpacked: a
  clean headless boot, and the wire-layer check, the sea probe and the water check pass from
  inside it. The testers' README and checklist in it gain the coast (rows 28g to 28i). Rehearsed
  on a copy of the dev database: boot line `build="30c4783" min_client=0.7.0 dev_cmds=false
  roamers=on terrain=400x400 cells of 10 m, floor -60, hash df745666aac0 obstacles=44308 prisms
  (31040 walk, 32248 sight), hash d873ae0a3e32`, then `water waters=4 (...) rivers=6 (..., the
  Mere Outflow) seas=1 (the Sundered Bay)`, `ledger check mismatches=0`. **Saved positions
  inside the sea need nothing:** a login over water holds the saved height between the bed and
  the surface (`tick/session.rs`), so a character saved where the bay now is comes back afloat,
  and the open sea was mountains only a GM could stand on. **The vehicles branch moves to
  PD_W0035 at its merge.** **Left, the user's:** the redeploy (stop, copy, start; the boot line
  above) and the zip to every tester in the same hour; then `coast_and_ocean_checklist.md`.
  `feat/public-hosting` merges the deploy branch in again (its convention). Session note
  `session_2026_12_15_coast_and_ocean.md`, "Shipped".
  **DEPLOYED 2026-12-16 18:52 UTC** (R720 boot line `build="30c4783" min_client=0.7.0
  dev_cmds=false roamers=on terrain=400x400 cells of 10 m, floor -60, hash df745666aac0
  obstacles=44308 prisms (31040 walk, 32248 sight), hash d873ae0a3e32`, then `water waters=4
  (...) rivers=6 (..., the Mere Outflow) seas=1 (the Sundered Bay)`, `roam_map_share=50.5%`, four
  corpses loaded, nobody online at the stop, `saved=0 unsaved=0`, `ledger check mismatches=0`).
  The zip to send is `25ada02`; `6d5fabb` is refused at login from now on;
  `coast_and_ocean_checklist.md` is runnable. **Before the redeploy the zip was played for 23
  minutes on the old server** (`0115779`, whose minimum client, 0.6.0, let 0.7.0 in): the server
  walked the character over the mountains it still had where the zip draws the bay, so a fall
  there read as a drowning, its corpse lay on those mountains about 380 m up, and a flier could
  not come down below them. Nothing refuses a new zip on an old server (the minimum client turns
  away only older zips). Session note `session_2026_12_15_coast_and_ocean.md`, "Deployed".
  **User note 2026-12-16, in play, with a screenshot
  (`F:\Projects\terrain_sample_renders\user_notes\water_ripples_look_tiled_2026_12_16.png`): "The
  water pattern is repetitive and looks tiled. please make this look better from a distance."**
  Read in `assets/materials/water.gdshader`, nothing changed yet: the ripples are five fixed trains
  of sines (1.1 to 7.6 m long) at one strength on every water, the sea and its horizon plane
  included, so one crossing pattern runs unbroken across the whole sea; and nothing fades a train
  as it shrinks on screen, so from a few tens of metres out the short ones are under a pixel and
  the per-pixel sample of them turns into the bands toward the horizon, made sharper by the glossy
  surface (roughness 0.08). The shape of a fix: fade each train out as it nears a pixel and roughen
  the surface in its place; vary the ripples' strength and heading over tens to hundreds of metres
  (calm slicks, rougher patches) so no one pattern repeats. Drawn only, client only. Filed as item
  6 of Fable's slice 2 (`docs/design/handoff_coast_look_fable.md`); the shader is every water's, so
  the lakes and rivers change with it (their foam kept as approved).
  **BUILT 2026-12-16 by Opus instead (user: "Let's go ahead and fix the water now with Opus."), on
  `feat/water-ripples` (client `f9e6667`, worktree `F:\Projects\Project_Dawn-water`), local,
  pending the user's look at the renders** (`F:\Projects\terrain_sample_renders\water_ripples\`,
  before and after; session note `session_2026_12_16_water_ripples.md`). Eight ripple trains, 0.6
  to 8.8 m, running with a wind (the longer ones within about 20 degrees of it); a gradient-noise
  warp that bends their crests; each longer train strong in patches of its own and the short chop
  in patches that drift with the wind; each train faded by how many radians of it one pixel spans,
  the slope variance it loses kept as roughness, so far water is smooth with a soft glint. Found on
  the way: value noise bending the crests left long straight seams along its grid lines (gradient
  noise has none). The research the user asked for agrees: Unity's water sample fades ripples with
  distance to hide tiling, GPU Gems chapter 1 spreads waves round a wind direction and filters out
  what cannot be resolved, Quilez band-limits procedural cosines by their footprint, Toksvig turns
  lost normal detail into roughness. Drawn only, client only; no server, wire or lockstep change.
  **MERGED, PUSHED AND EXPORTED 2026-12-16 (user: "yes, merge it and export the zip"), pending
  the playtest.** The deploy branch's records merged into `feat/water-ripples`, then the deploy
  branch fast-forwarded to it and pushed by name (client `13d83f0`, with the testers' row 28j);
  all 26 checks green on the deploy checkout. The zip `builds/ProjectDawn-alpha-13d83f0.zip`
  (stamped `13d83f0`, a release export, the DLL `76602e72` unchanged) replaces `25ada02`;
  unpacked, it boots clean headless and passes `check_wire_layer`, `check_water_lockstep`,
  `probe_sea` and `probe_river_foam` from inside it. Client only: no redeploy and the minimum
  client unchanged (0.7.0), so `25ada02` still logs in and draws the old ripples. The rows are
  `coast_and_ocean_checklist.md` section 9. Not timed: the new ripples do more work per pixel,
  so the sheet has a frame-rate row. The side branch and its worktree were removed the same
  evening (user: "yes, push it and remove the branch"), so the worktree path above is history.
  **The open sea's fatigue REVERSED 2026-12-17 (user: "Swimmers don't exhaust in open water. See
  EQ swimming and monster and memories swimming"), BUILT on `feat/swim-rules`, local:**
  decisions 3 and 4 of `coast_and_ocean.md` were World of Warcraft's rule; neither EverQuest nor
  Monsters and Memories tires a swimmer. The open sea now tires nobody and the plate's hold is
  the edge (the Water and swimming entry above has the build).
- [ ] **Weather system**; **Doors & locks** (lockpicking). (Water and swimming has its own
  entry above since 2026-12-01.) **Locks (user, 2026-12-22, on the doors build: "none for now okay,
  but we need it eventually. Make note in to-do"):** the doors of Coldrun open for everyone; locks,
  keys and a lockpicking skill come later, on the same doors (EQEmu's shape: a key carried in the bags,
  or a lockpicking skill at least equal to the door's lock value; the server decides, and a locked door
  opens from the inside). **Two ways round a lock to close when locks are built (noted 2026-12-24):**
  the search that puts a body somewhere it can stand counts every door as open (`Span::past_doors`),
  and a body it finds shut in is put at the nearest good spot, through a wall if nothing nearer will
  do (`Obstacles::place`); so a login must never be put on the far side of a locked door, and a room
  behind one must not be a "good spot" for a body that was not in it. And a creature opens any door
  its walk leads through. **Weather goes to a Claude session (user, 2026-12-12: "We
  will save weather for claude")**, a design pass first; the sample zone needs one of every
  mechanic. **DESIGNED 2026-12-14 (user: "If you're capable of planning go ahead"):
  `docs/design/weather.md`, ten decisions waiting on the user (its section 7), nothing built.**
  Researched with sources (EQEmu's weather code, WoW's `SMSG_WEATHER` and TrinityCore's drift,
  SWGEmu's damaging storms, M&M's roadmap, FFXI's elemental weather): the classic games kept
  weather cosmetic for years. Proposed: server-owned weather per region (about four), drifting
  every 10 real minutes on server RNG, one appended `Weather` message; slice 1 cosmetic (the
  look round the camera, EQ's chat lines, dry under roofs, a GM tool), effects later as server
  rules (spells, wind on arrows, weather spawns, storms that hurt with shelter judged by the
  obstacle ceiling). Found: the server has no date or season, and `world_calendar.md`'s time
  scale is stale against the 20-minute game day.
- [ ] **Lighting: a graphics quality setting, and the mist** *(user, 2026-12-28: "I need some research done on
  lighting in Godot and for our game"; 2026-12-30: "Go ahead with the graphics quality setting."; 2026-12-31, on
  the pictures: "merge and push it")*. **BUILT 2026-12-30, gone over, MERGED AND PUSHED 2026-12-31 (client only,
  `7953742`: no server, wire, collision or minimum client change), pending the next zip and
  `graphics_quality_checklist.md` (28 rows, after the door)** (session note
  `session_2026_12_30_graphics_quality.md`; the levels, what High needed and the costs in
  `docs/design/lighting_research.md` section 12; pictures in
  `F:\Projects\terrain_sample_renders\graphics_quality_2026_12_30`). Options, Graphics, **Quality**: Low
  (shorter, coarser sun shadows, none from lamps; where a chip built into the processor starts), Medium (the game
  as it was, with the mist; where every card starts), High (light thrown back by walls and ground, shade in the
  corners; only when chosen). **Mist** by the sun's height, thick at dawn and by night and gone by noon (user:
  "Yes! looks pretty cool"). The graphics card is on `debug.log`'s third line. The user's other answers: the
  Filmic picture stays, the town's shade by day stays. **Rule L5: a level changes how light and shade are worked
  out, never what can be seen**, or a setting would show one player what is hidden from another. A review before
  the merge found the first build of High breaking it (back alleys black by day, open ground nearly three times
  as bright by night), the mist not one for everybody (thinner at Low, drifting by each machine's own clock) and
  the season read from the computer's own date; all mended. `tools/probe_graphics_quality.gd` holds what is
  drawn; `tools/compare_quality.gd` measures how bright each view comes out and wants a graphics card, so **run it
  by hand after any change to the zone's light, the sky, the mist or the levels.** 93 planted faults, each caught.
  **Street lamps, lit windows, night vision and the HUD's moon come with the dark** (user, 2026-12-31: "yes, i
  think so"), by the painted sky and so by the season, and no longer at 19:00 (`TimeOfDay.night_factor`,
  `tools/probe_nightfall.gd`); the season is counted from the server's time, which the login already carried.
  **Open (user):** whether the server's night animals should follow the dark too; they keep 21:00 to 05:00 all
  year. Not timed again on the RX 7800 XT.
- [ ] **The sun seems to shine through the world** *(user, 2026-12-12: "we also need to stop
  the sun from seeming to shine through the world. but that is a Fable task also.")*. For a
  Fable session. Not looked into yet: what is seen and where (through the terrain, the
  mountains, buildings or rocks; the sun's disc, its glow or its light) is the first thing to
  find out, with a render from `tools/shoot_zone.gd` at a low sun.
  **A likely cause, found 2026-12-16 by the sky work (not confirmed against the report):** the
  sun's light fades by the HOUR (`night_factor`: full strength until 19:00 and from 05:00), while
  the sun sets at 18:00, so from 18:00 to about 20:00 and 04:00 to 06:00 it lights the hills and
  walls from under the ground. The sky prototype (entry below) fades it by its own height.
  **The cause found 2026-12-30, BUILT, MERGED AND PUSHED 2026-12-31 (user, on the picture: "yes"), pending the next
  zip and `graphics_quality_checklist.md` section 6** (client only, with the entry above; the first cause above
  went with the sky): the sun's shadows had had a soft edge since April (`light_angular_distance` in
  `scenes/world.tscn`), and Godot 4.4 blurs a shadow without end where what casts it stands near the start of the
  sun's shadow range, so hills, mountains and tall houses cast none on the ground in front of you, mornings and
  evenings. The sun has no width at any level now: the shade falls where it should, every shadow's edge is crisp,
  and a frame is 3 to 7 ms cheaper on a weak chip. `probe_graphics_quality.gd` fails if the edge comes back. The
  engine's own line in `docs/design/lighting_research.md` section 12; `5_the_sun_through_the_hills.jpg` in the
  folder above. Ticks on the user's word that this is what they saw.
- [ ] **A sky and a solar system** *(user, 2026-12-16: "Our game needs a solar system and a sky
  box. I bet you could do it. Read this project lore as a point of reference!", "Maybe we can
  find out how most games make them")*. **Researched, designed and PROTOTYPED 2026-12-16 (night,
  unattended) on `feat/sky`, client only, local** (client `232236d`, worktree
  `F:\Projects\Project_Dawn-sky`; nothing merged, pushed or exported; no server or wire change).
  Design and research: `docs/design/sky_and_solar_system.md` (on the branch), ten decisions
  waiting on the user (its section 7). Renders: `F:\Projects\terrain_sample_renders\sky_v4`
  (seventeen shots) against today's sky in `sky_before`. How games do it: EverQuest's two panning
  dome layers and compiled horizon/zenith gradients, WoW's time-keyed light tables, Morrowind's
  layered domes; the prototype is the modern form of the same, one sky shader
  (`assets/materials/sky.gdshader`) replacing `PhysicalSkyMaterial`: a gradient keyed to the
  sun's height, the sun, one moon lit by the sun so its phases fall out of its orbit (full on the
  15th of every month), a star field, 28 named stars in proposed constellations tied to the four
  deities (`data/sky_catalogue.gd`), a band of stars, a wandering planet on a seven-year lap (the
  Architect Alignment), clouds, and "the sky is wrong" (the stars where the Architects charted
  them, by precession). The zone gains a latitude (40 degrees) and seasons; the sun's light fades
  by its height. The day number comes from the wall clock aligned to the server's hour, no wire
  change. Night costs about 0.17 ms a frame more on the dev machine, day a little less. All 26
  client checks pass on the branch. Waits on the user's eye and calls.
  **Repainted by Astra and SHIPPED 2026-12-22 with the valley** (user: "The sky will need to be
  reworked by astra."; `docs/design/sky_and_solar_system.md` section 3e): Astra's palette by the sun's
  height, painted cloud in two layers, the moon's face and the galaxy, over this machinery. Pending
  the redeploy's zip and `valley_checklist.md` section 6. Still the user's: the calendar's epoch,
  whether an eclipse means anything, the Marches' night.
- [ ] **Zone transition effects** — fade/loading screen
- [ ] **Test Panel "Despawn All Enemies" leaves enemies invisible, not gone** (playtest
  2026-07-20) — the button appears to drop the client visual while the enemy persists (server
  entity / `RemoteEnemy` not actually despawned), so "cleared" enemies may still be there. Dev-tool
  bug (`test_panel.gd::_despawn_all_enemies`); likely needs the despawn to route through the server
  like `DevSpawnMob` does, not a client-only removal.
  **BUILT 2026-10-19, pending the Oct 22 bump and the playtest** (on `feat/jump-relay` in both
  repos, server `9500051`, client `827de57`, so it rides the jump relay into the merge;
  `despawn_all_enemies_checklist.md`, 13 rows, on that branch). A new `DevDespawnEnemies`
  appended to `ClientWorldMsg` under the unshipped PD_W0028, gated and audited exactly like
  `DevSpawnMob` (a plain account's request is ignored and writes no row). The server removes
  every UNOWNED enemy in the GM's AOI neighbourhood (the set the client button used to hide):
  pets and charmed mobs stay; no XP, loot or corpse; loot bags and player corpses are a
  separate map and stay; the camp slot is freed as the body sweep frees it, so camp mobs
  respawn on their timer. The GM is told "Despawned N enemies." The Test Panel calls the
  DLL's `send_dev_despawn_enemies` by name (an older wire layer costs the button, not the
  panel) and keeps the local free for the offline Test Room; `check_wire_layer.gd` lists the
  send. Tests: an integration test (the plain request does nothing; the GM's despawns two
  dummies for a bystander, leaves the bystander's warder, reports the count, writes one
  audit row; a Smite at a removed id is refused) that fails on a no-op despawn, and a
  headless probe of both button paths that fails on the old button.
- [ ] **GM flight: Minecraft Creative-mode movement for geometry tests** *(user, 2026-11-15:
  "the ability to fly and quickly would be very helpful in these geometry tests")*.
  **DESIGNED 2026-11-15: `docs/design/handoff_gm_flight.md`; all eight calls (its section 9)
  DECIDED the same day as recommended** (user: "sounds good" to 1 to 7, and to 8, "lets get it
  done"). The shape: a `fly <m/s>` / `fly off` sub-command of the
  existing `GmCommand` line (dev-gated, one audit row per toggle) and the vertical riding the
  existing `Move.direction.y`, so no protocol change and the door zip is unaffected; the server
  integrates the flight in 3D, clamped above its own ground, inside the plate and under a
  ceiling, and saves a flier at the ground under it; mobs ignore a flier and a flier cannot
  fight; any server move ends flight with a `Teleport`. The client flies its body on Space,
  Shift and Ctrl (double-tap Space to toggle, as in Minecraft) and needs a sequence-keyed
  reconciler, since the walking one would snap the body back on every Position at flight speed.
  **BUILT 2026-11-15 (both halves), pending the redeploy, a client build and the playtest**
  (`feat/gm-flight` in both repos, from the deploy tips: server `5a0cf7e` + the review pass
  `8d1dc67`, client `a414978` + the review pass `73cfd8e`; `gm_flight_checklist.md`, 30 rows; session note
  `session_2026_11_15_gm_flight.md`, its 5b and 5c the two review passes).
  As designed, every call as recommended. Server: `PerConnection.flight`, the `fly` branch of
  `GmCommand` (`parse_fly_arg`, the dead refused there since the line is whitelisted for the
  dead, one audit row per toggle), the Move handler keeping a flier's vertical clamped to
  `FLY_BOOST`, the flying gate (a swing dropped, a cast and a skill refused privately with
  "You cannot do that while flying."), the flight branch of the movement step (3D at the
  flier's speed, `Terrain::clamp_to_plate`, the ground, `FLY_CEILING`), fliers out of the
  mobs' target list, the takeoff's hate wipe, `saved_pos` (the ground below), `teleport_to`
  (every server move ends flight, through one `end_flight`), `fall::harmless_drop` for `fly
  off`; from the server review: the takeoff stands the flier's pets down, stops a Bard's song
  and clears the last-attacked fields, `/pet attack` from the air is refused, a flier takes no
  XP share, and a pet's follow distance is measured on the ground. Seven integration tests in
  `tests/world/flight.rs`, each failing with its rule disabled; 412 unit, 191 world. Client:
  `FlyReconciler` (sequence-keyed, the prediction advanced one tick along the direction sent,
  since the echoing Position is fanned after the tick that took it; every applied correction
  shifts the predictions still in flight, the client review's catch; a dead band of 1.5
  ticks, a snap past 8, floors for a body holding still), `player.gd`'s `_fly_tick`,
  `start_flight` (cancels a running cast) / `stop_flight` / `toggle_flight`, the double tap,
  the Teleport and death hooks (a dead flier is put on the ground); `/fly`, the HUD line, the
  Test Panel row, `fly_down` (Shift) and `fly_boost` (Ctrl); the local refusals in Combat,
  Spells, Skills and the pet panel, said once per flight. Probes `probe_fly_reconciler.gd` (a
  20 Hz server model at 100 m/s with 100 ms each way: no correction needed on a clear
  track, the body at rest at an edge the server holds; with the shift disabled it ran off to
  millions of metres) and `probe_flight_toggle.gd` (20 checks); the five lockstep pairs; all
  17 checks green against the branch's server. **Deploy shape:** the server half is wire-compatible with
  every client in the field (the door zip included) and can merge and redeploy any time; the
  client half stays out of the door zip (it rewrites `player.gd`'s movement) and reaches the
  user through the editor or a personal export until the bump after the door.
  **Server half MERGED AND DEPLOYED 2026-11-16 02:29 UTC** (the server deploy branch
  fast-forwarded to `8d1dc67`; R720 boot line `build="8d1dc67" dev_cmds=false
  terrain=400x400 cells of 10 m, floor 0, hash 6bedde1c663e`, nobody online at the stop,
  `saved=0 unsaved=0`). No wire change, so the door zip `fd17ff1` connects as before and a
  player sees nothing new. The client half stays on `feat/gm-flight`: fly from the Godot
  editor in `F:\Projects\Project_Dawn-zone`, which `gm_flight_checklist.md` runs on (planner
  row v63).
  **Client half MERGED AND EXPORTED 2026-11-25** (user, asking for better movement: "go
  ahead"; the door's date paused, so the bump-after-the-door wait no longer held): the deploy
  branch merged into `feat/gm-flight` (the only conflict was `hud.gd`'s `/fly` arm, re-added
  as `_cmd_fly` in `scripts/hud_chat_commands.gd` with three rows in
  `tools/check_chat_commands.gd`, as the flight handoff said), then the deploy branch
  fast-forwarded to it and pushed (client `c4f5aa4`). All 21 checks green against the server
  deploy branch, the flight probes and the obstacle, slash, theme, levels and facing probes
  green. The zip `builds/ProjectDawn-alpha-c4f5aa4.zip`, stamped `c4f5aa4`, a release export
  booting clean headless, the DLL unchanged, replaces `074ab5b`. Client only: the R720's
  `9a7c3ba` already carries the server half, so no redeploy. A plain account sees nothing new
  (every control is gated on `Net.is_gm()`, and the server refuses the `fly` line for anyone
  else); the keybind list shows Fly Down (GM) and Fly Boost (GM) to everyone.
  `gm_flight_checklist.md` runs on the zip now.
  **Smoothed 2026-11-26** (user, after flying: "a little clunky... do you think you could
  smooth it out?"; client `9d81945` on the deploy branch, pushed; client only, no wire or
  server change; `gm_flight_checklist.md` section 8, six rows): the flight velocity eases toward
  what the keys ask for (`scripts/fly_glide.gd`, 95% in 0.25 s toward a heading and 0.2 s toward
  rest, so a stop glides speed / 15 m), each Move carries where the ease takes the body over the
  next tick (the server flies a direction for one tick, so it runs the same track a tick late),
  and flight moves the body every rendered frame in `_process` instead of the 60 Hz physics
  step, the judder the camera showed at speed. `probe_fly_reconciler.gd` gains the ease and a
  144 fps run through the 20 Hz server model (no snap, no Position a tick off its prediction,
  about half the error of sending the velocity of the moment); all 21 checks green. The zip
  `builds/ProjectDawn-alpha-9d81945.zip`, stamped `9d81945`, a release export booting clean
  headless, the DLL unchanged, replaces `c4f5aa4`; no redeploy.
  **Review pass 2026-11-27** (user: "Please review as Fable."; nine findings, all client only,
  none exploitable, since the server clamps every Move and every position itself; client
  `ade04e1` on the deploy branch, pushed; `gm_flight_checklist.md` section 9, three rows;
  session note `session_2026_11_27_flight_review.md`): a flight speed lowered while moving (a
  Fly button on the Test Panel with W held) no longer pulls the body back, the velocity carried
  from the old speed being cut to what the new one can fly (`FlyGlide.carry_over`: 1.5 m left
  of the 16 m from 100 to 10 m/s with the boost held); under 20 frames a second the Moves a
  frame could not send are no longer banked and paid back as one a frame (`_move_due`, walking
  and flight); a Move's recorded prediction is clamped as the server clamps the body
  (`_fly_clamp`), so skimming into a steep face no longer leaves the body floating above where
  the server has it (6.8 m at 100 m/s into a 72 degree face, which `/loc` then read); the
  text-focus scan runs once a physics step, not once a frame; the body's frame step runs before
  Net's, so a flight Move leaves in the frame that queued it. `probe_flight_toggle.gd` times
  flight by frame time, holds the climb to a centimetre of the ease and has four new checks,
  each failing with its fix removed; `probe_fly_reconciler.gd` runs the speed drop with and
  without the cut. All 21 checks green. The zip `builds/ProjectDawn-alpha-ade04e1.zip`, stamped
  `ade04e1`, a release export booting clean headless, the DLL unchanged, replaces `9d81945`; no
  redeploy.
  **Found 2026-12-01 (user, flying on the `fb88546` zip: "The flying is smooth at 25 m/s but
  gets jittery and the character model flickers at 50 m/s, 100 m/s, and when i hold ctrl while
  on 100 m/s"), reproduced the same day; the fix is proposed and waits on the user's go.** The
  camera's spring arm is hitting the flier's own body. Measured headless at 144 frames a
  second, in level flight 200 m over an empty floor with nothing else in the space: with the
  shipped arm (the 0.3 m ball of the town build) the camera sits at its full 3 m on every
  frame at 25 m/s and is pulled in on a third of the frames at 50 m/s and on a third to all of
  them at 100 m/s, to as little as 0.33 m from the head, at every camera pitch tried but the
  steepest; with the body excluded from the arm (`spring_arm.add_excluded_object(get_rid())`,
  one line in `player.gd`'s `_ready`) it is never pulled in, at any speed or pitch. The
  camera's own shape, used before the ball, did the same at other speeds (a third of the
  frames at 25 m/s with the camera level), so the fault is older than the town build and the
  ball only moved where it shows. Why, as I read Godot's physics (not checked in its source):
  flight moves the body every rendered frame by setting its position, the physics space takes
  a kinematic body's new place only at its next step, so the capsule the arm's cast meets
  trails the body by a step or more of travel (0.4 m at 25 m/s, 1.7 m at 100); a cast that
  starts inside a shape ignores it, which is why standing, walking and slow flight are clean.
  Client only, the next zip. Not shown by the probe: whether any jitter is left at 100 m/s and
  above once the camera holds (the reconciler's own probe says no; flying on the live link is
  the test). The probe is not in the repo yet; it becomes `tools/probe_flight_camera_arm.gd`
  with the fix.
  **BUILT 2026-12-01 (user: "go on the flight fix"), pending the next export and the
  playtest** (client only, on the deploy branch; `gm_flight_checklist.md` section 11, 3
  rows). The arm excludes the body it rides (`player.gd` `_ready`,
  `spring_arm.add_excluded_object(get_rid())`). `tools/probe_flight_camera_arm.gd` (9
  checks): level flight at 25, 50, 100 m/s and 100 with the boost, at two camera pitches,
  the camera at its full 3 m on every rendered frame, and a wall 1.5 m behind a standing
  body still pulling it in (0.95 m), so the arm is not blind; green at the game's own pacing
  and at a fixed 60 and 144 frames a second, and five of its eight flight checks fail with
  the line removed. The town's camera swing (`probe_town.gd`, 79 checks), the three flight
  probes and all 22 checks stay green. Nothing on the server or the wire.

- [ ] **Lamplight goes through walls** *(user, 2026-12-28: "Currently lights shine through walls. can we
  fix that?")*. **BUILT 2026-12-28 on `feat/lamp-walls`, MERGED AND PUSHED 2026-12-29** (user, on the
  pictures: "yes, merge and push it"; client only, `833708d`), **pending the next zip and
  `lamp_walls_checklist.md`** (after the door; session note
  `session_2026_12_28_lamp_walls.md`; pictures in
  `F:\Projects\terrain_sample_renders\lamp_walls_2026_12_28`). The 32 lamps nearest the camera cast
  shadows, of the buildings' walls, floors and doors alone; every other room lamp lights only what is
  indoors; a character is lit as the room it stands in. 0.1 to 0.3 ms a frame on the RX 7800 XT.
  Integrated graphics gets no lamp shadows (12 ms in the inn), so there light still goes from room to
  room. No server, wire, collision or minimum client change.
  **The blue characters indoors, BUILT, MERGED AND PUSHED 2026-12-29** (user: "then fix the blue
  characters", then "yes, merge and push the blue characters fix"; client only, `e2c27ce`), **pending the
  next zip and the same sheet** (14 rows): a body in a room took all of the sky's light where the room takes 0.32 of it;
  it now takes the room's share, eased in over a third of a second as it comes through the door
  (`scripts/zone/room_shade.gd`), and doors between rooms do too. No measurable cost on either card.
  Session note `session_2026_12_29_room_shade.md`; pictures in
  `F:\Projects\terrain_sample_renders\room_shade_2026_12_29`. **Flagged:** the inside face of a door to
  the street still takes full daylight, and the Gnome is flat white (its model has no skin painted yet).

### UI polish
- [x] **Sticky chat channel, WoW style** — **DONE + playtested 2026-10-27**
  (`chat_channel_checklist.md` §1 to §4, every row passing on two seats; what exists is in
  systems_overview, "Multi-window chat"). *(Original entry:)* *(user 2026-10-26, during the hotfix checklist: "This is
  how chat works in most games. This is critical for us to iron out."; sticky chosen over EQ's
  one-shot)*. **BUILT 2026-10-26, pending the next export and the playtest** (client `75586db`;
  `chat_channel_checklist.md`). The chat line always has a channel, shown beside the text
  (`[Say]`, `[Shout]`, `[OOC]`, `[Group]`, `[Tell: Bob]`); a channel command at the start
  (`/say /s /shout /sh /ooc /g /group /gsay /tell Name /t Name /r`) switches the line the moment
  its space is typed and leaves the text, however many are stacked or pasted (`/say /say hi`
  used to send "/say hi"); the channel sticks until another command moves it; other commands
  run as typed. Also fixed: plain text with no default channel was echoed on the sender's
  screen and never sent. Rules in `scripts/chat_channel.gd`; `hud.gd` normalizes every line;
  probe `tools/probe_chat_channel.gd` (31 checks). The tell reply checklist's rows now expect
  the `[Tell: Name]` label.
- [x] **The chat box must match what every player sees** — **DONE + playtested 2026-10-27**
  (`chat_channel_checklist.md` §6, all four rows passing on two seats: the pasted fox line
  stopped at character 250 and both screens ended at "6-The quick bro", a macro's long line and a
  line of é the same on both, the journal clean through it; what exists is in systems_overview,
  "Multi-window chat"). *(Original entry:)* *(user 2026-10-26, after the hotfix
  checklist's chat row: the sender's echo showed the whole fox line while the partner saw it cut
  at "jumps ov")*. The server cuts a chat line at 512 bytes (`MAX_CHAT_LEN`, `handlers.rs`); the
  client's chat box has no limit, so a long line shows in full to its sender and cut to everyone
  else. Build: cap the chat box at the server's limit **in UTF-8 bytes, not characters** (an
  accented letter is 2 bytes, an emoji 4; a character cap would still let a line full of them
  overflow), refusing input past the cap on a whole-character boundary; apply the same cap
  where `hud.gd` builds the echo, so a long social macro line echoes exactly what is sent; a
  lockstep pair (`MAX_CHAT_LEN` against the client constant) for `check_constant_lockstep.gd`.
  Client only. Not built; queued after the current checklist.
  **DECIDED 2026-10-27 (user, on `chat_channel_checklist.md` §3): 250 characters**, the cap
  typed and pasted ("players arent allowed to type more than that"); EQ II's chat box took about
  250 (the ACT FAQ); no documented figure for the original EQ was found. **BUILT the same night,
  pending the redeploy, the next export and the playtest** (server `0cf170d`, client `8b378b6`;
  `chat_channel_checklist.md` §6). Counted in characters on both sides, not bytes, so the two
  can never disagree (a Godot String's length and Rust's `chars()` both count Unicode scalar
  values): the chat line's `max_length` stops typing at 250, `ChatChannel.normalize` cuts every
  message to it (typed lines and macros, so the echo is what is sent), and the server's
  `MAX_CHAT_CHARS` replaces its 512-byte cut (still never a byte slice, the H1 crash). Lockstep
  pair `MAX_CHAT_CHARS` / `ChatChannel.MAX_CHARS`. Tests: the chat crash test checks the
  listener gets exactly 250 characters (fails on the old cut); unit tests on accents and emoji;
  six probe checks. **Server DEPLOYED 2026-10-27 15:49 UTC** (boot line `build="0cf170d"
  dev_cmds=false`); the client half rides the export from `ce75b0e` or later.
- [x] **`/say` reaches far too far** — **DONE + playtested 2026-10-29** (`say_range_checklist.md`,
  all seven rows passing on two seats: heard at 40 m and 45 m, nothing at 60 m while a shout
  arrived, the eating emote and the jump following the same reach, shout, OOC, group, tell and
  the NPC gate unchanged. What exists is in systems_overview, "Multi-window chat". One ask from
  the sitting has its own entry under Multiplayer / networking: a jump should be seen as far as
  the body is.) *(Original entry:)* *(user 2026-10-27, `chat_channel_checklist.md` notes: "The
  range for /say should me much shorter. This should be considered to be at the volume of a
  conversation.")*. Today a say goes to every player in the speaker's 3x3 AOI neighbourhood of
  120 m cells (`tick.rs`, the chat fan's Say arm): anyone from about 120 to 240 m away hears it,
  and the reach changes with where the speaker stands in the cell. EQEmulator (read in its
  source, 2026-10-27): a player's say reaches other players within **200 units**
  (`EntityList::ChannelMessage`, `Distance(...) < 200`), and hailing or saying to an NPC needs
  **15 units** (`RuleI(Range, Say)`). Build shape: a fixed distance from the speaker in place of
  the AOI cells, the same distance the hunger emote and the jump relay use for "the room".
  **DECIDED 2026-10-27 (user): 50 m. BUILT the same evening, pending the redeploy and the
  playtest** (server `2157fd9`; `say_range_checklist.md`, 7 rows; server only, no export).
  **DEPLOYED 2026-10-27 22:51 UTC** (R720 boot line `build="2157fd9" dev_cmds=false`, nobody
  online at the stop). `SAY_RANGE` (50 m,
  `world/mod.rs`) and one helper, `tick::say_recipients` (every in-world player within it,
  never the speaker, keep-only-when-in-range), used by the Say fan, the eating emote and the
  jump relay in place of the three copies of the AOI-neighbourhood filter. Test
  `a_say_carries_fifty_metres_and_no_further` (a listener at 40 m hears, walked to 60 m hears
  nothing while a shout still arrives), failing on the previous server at the 60 m assertion.
- [x] **Other players never turn** — **DONE + playtested 2026-11-09** (`remote_facing_checklist.md`,
  all nine rows passing on two seats, parts D and E of the master sheet; what exists is in
  systems_overview, Networking, "Facing". The one gap the sheet found, the own body's facing at
  login, is its own entry directly below.) *(Original entry:)* *(user 2026-10-27, `chat_channel_checklist.md` notes: "Dip
  does not see Bun's character models spinning, or looking in different directions.")*.
  Verified in the server: `Move` carries a direction and no facing, and nothing on the server
  ever sets a player's `yaw` after login, so every Position it fans carries the facing the
  player logged in with (the same stale yaw also places a GM's dev spawn "in front"). Two
  shapes: (a) the client sends its facing with each Move (a protocol bump and a DLL rebuild;
  the server takes any finite value, cosmetic today; if facing ever matters, such as a
  backstab-from-behind rule or Sneak, the server must judge it) or (b) the server faces each
  player along its movement (no wire change, but turning in place, strafing and walking
  backwards would show wrong). Recommended (a), riding the next bump. Pairs with "Facing and
  view angle" and the remote animation channel. **DECIDED 2026-10-27 (user): (a)**, after a
  look at what EQ and WoW do (both: the client reports its heading with every movement
  packet, EQ's as a 12-bit `heading` plus `delta_heading`, WoW's as the orientation in
  `MovementInfo` with `MSG_MOVE_SET_FACING` for a turn in place; neither derives it from
  movement or polices it). Cost here: one number on each 20 Hz Move (about 80 bytes a second
  upstream per player), copied into the `yaw` the Position fan already carries; no extra
  packets, no latency change. **BUILT the same night on `feat/facing` in both repos, pending
  the next bump day and the playtest** (user: "Build it."; server `496b689`, client `a282334`;
  `remote_facing_checklist.md`, 12 rows, on the branch). PD_W0029: `Move` gains a trailing `yaw` (the client's `rotation.y`,
  the body the right-drag turns; `send_move` in the DLL and `Net.send_movement` carry it); the
  handler drops a non-finite one whole and stores the rest wrapped into (-PI, PI]; the
  `Position` fan, `EntitySpawn` and the checkpoint already carried `conn.yaw`, so the facing
  reaches every watcher, survives a relog, and the Test Panel's spawn lands in front of the
  real facing. A rooted player may still turn. Test `a_players_facing_reaches_the_watcher`
  (sees 1.25, keeps it through a NaN Move, sees 4.0 wrapped), failing with the yaw ignored.
  Both sides deploy together; the export comes from the merged branch with the rebuilt DLL.
  **DEPLOYED 2026-11-05 with the November bump** (server `267065f`, client `da83ea8`);
  `remote_facing_checklist.md` is runnable now. **The sheet RUN 2026-11-09, every row marked**
  (two seats, parts D and E of the master: turning in place, the circle, strafing, backing up,
  the camera orbit leaving the body, the facing kept across a relog, a late joiner seeing the
  facing from the first frame, the running, jump and sit regression on the hills, all PASS;
  the Test Panel spawn row on 11-06). **One gap from the relog row, read in the code the same
  day** (user: "character appears to login facing the correct direction then is suddenly
  rotated a small amount"): the client's own body never reads its facing back from the
  server. It logs in facing the scene's default, and its first Move (sent every 50 ms, input
  or not) overwrites the facing the server saved, so the watcher sees the saved facing for a
  tick and then a turn, and the player's own screen never showed the saved facing at all.
  Older than the bump (the facing's first build). Fix, client only, a few lines in
  `player.gd`: seed the body's `rotation.y` from the first server Position's yaw and send no
  Move before that Position has arrived (a probe for both); could ride the Wednesday zip with
  the swing re-time. **BUILT 2026-11-09 (user: "go"), the entry directly below.**
- [ ] **The own body never read its facing back at login** *(the relog row of the facing
  sheet, 2026-11-09; user: "character appears to login facing the correct direction then is
  suddenly rotated a small amount")*. The client's body logged in facing the scene's default
  and its first Move (sent every 50 ms, input or not) overwrote the facing the server had
  saved, so a watcher saw the saved facing for a tick and then a turn, and the player's own
  screen never showed it. Older than the bump. **BUILT 2026-11-09, pending the next export
  and the pre-door check** (client, `player.gd`; `pre_door_check_checklist.md` §8): the body
  takes its `rotation.y` from the first server Position's yaw (the first only; from then on
  its own facing is the truth the Moves carry), and sends no Move until that Position has
  arrived. `tools/probe_login_facing.gd` (8 checks, 2 failing on the old code: six Moves went
  out before the first Position, and the body kept the scene's 0.3 against the saved 1.25).
  Nothing on the server or the wire.
- [x] **"You cannot do that while dead." flooded the chat** — **DONE + playtested 2026-10-26**
  (`dead_gate_checklist.md`, every row passing: server `8127a70` and client `6ddeddc`). The
  flood was the client's `EquipUpdate`, one per gear slot as a death strips the gear, which the
  server already ignored; the client no longer sends it, refuses skills, spells and auto-attack
  locally while dead, and the server's gate says its line once per death, lets targeting
  through and logs each refusal by name. What exists is in systems_overview, "Respawn, bind
  points, and the death lock".
- [ ] **Clicks pass through UI windows to what is behind them** *(hotfix checklist notes,
  2026-10-26: "Clicking on the bank UI window... the clicks are going THROUGH the window and
  effecting the windows/interface below")*. **Scope (user): every UI window, not only the
  bank.** A click on any part of an open window, background included, must stop at that window:
  never reach a window under it, the HUD, or the world (a world click while holding an item is
  a ground drop, so a pass-through click can drop an item). Likely cause: window backgrounds
  or containers with `mouse_filter` IGNORE or PASS. Build: audit every window scene and
  imperatively built panel (bank, inventory, bags, vendor, character, book, quest journal,
  dialogue, trade, loot, options, chat, group, pet, test panel), fix each, and add a headless
  check that instantiates every window and fails if a click on its background would pass
  through, so a new window cannot regress it. Client only. Not built.
  **BUILT 2026-10-29 (night), pending the next export and the playtest** (client only;
  `window_click_blocking_checklist.md`, 18 rows). **The cause was not a mouse filter.** Every
  window is a `Panel` and stops clicks on its own rect; what passed through was the STACKING:
  Godot picks the control under the mouse by tree order and ignores `z_index` (verified on
  4.4.1 with a two-panel probe), and `hud.gd` raised the bank, vendor, crafting and options
  windows with `z_index = 20` (the dialogue window 25) while the spell book, journal, inspect,
  trade and group windows are added to the tree after them. So those four drew on top of
  whatever was open and the clicks went to the window underneath, the bank over the journal or
  the trade window being the reported case. Now no window carries `z_index`; a window moves to
  the front of its siblings when it opens and when anything in it is pressed (`DraggablePanel`,
  the base of every window, raising from `_input` on the hovered control, since a button or a
  cell takes a press before the window's own input sees it), so drawing and picking agree and
  the window on top is the one that gets the click, and ESC closes the highest closable window
  in the tree instead of a hand-kept stack; bag windows are parented beside the inventory
  window under the HUD instead of inside it (and die with it), so a bag and its destroy confirm
  can come to the front over the bank; the debug console follows the rule, and the disconnect
  notice is a modal overlay every raise puts back on top, swallowing keys while it is up (a
  shortcut could otherwise open a window under it). **Two more findings from the check:** the
  disconnect notice was 0 by 0 when shown
  (`set_anchors_preset` inside `_ready` keeps the current size), so it dimmed nothing and
  blocked nothing, and fills the screen now; and `LootWindow`'s own constructor skipped the
  base one (GDScript does not chain `_init` for a subclass that defines its own), so it had no
  raise-on-show hook. `tools/check_window_click_blocking.gd` runs the real `hud.tscn`, the
  hotbar, the Test Panel and the chat windows headless over a full-screen sentinel that stands
  for the world: 26 windows clicked on a 16 px grid (about 10,000 points) with nothing reaching
  the sentinel, no window root carrying `z_index`, four overlapping pairs where the window
  opened last gets the overlap and a click on the one beneath brings it to the front, the
  notice covering a window opened before it and one opened after it, the console blocking only
  its own panel. It fails on the previous scripts in 16 places. Reviewed the same night
  (`/code-review`, eight findings, six real and fixed before the commit: the raise reached only
  bare-background clicks; a window opened by key went above the notice; the ESC stack mirrored
  what tree order already said; an ancestor's visibility flip re-raised every window; a bag
  outlived the inventory it reads; a stale console comment). **EXPORTED 2026-10-30**
  (`992bc26`, the first command-line export, stamped clean after all 12 checks;
  `builds/ProjectDawn-alpha-992bc26.zip`): the checklist is runnable once testers hold it.
- [ ] **Client crashed moving items in the inventory** *(hotfix checklist, 2026-10-26)*. A
  native crash, not a script error: Godot's engine log for the session reads "Program crashed
  with signal 11" with no symbols (the export carries none). The server's last line for that
  client was `UnequipItem applied ... equip_slot=0` (the main hand to the cursor) at 15:31:01
  UTC; nothing followed, and the heartbeat timeout linkdead it at 15:31:11. Needs repro
  steps, ideally run with `builds/ProjectDawn.console.exe`, which prints the engine's last
  lines before a crash. Not yet reproduced.
- [x] **Research: the Monsters and Memories item log** — **DONE + playtested 2026-10-31**
  (`item_ledger_and_rtt_checklist.md`, every row marked across two sittings, 10-30 and 10-31,
  with the journal and `admin_report` behind each: the opening rows at the migration, a sale, a
  purchase, a drop and pickup, destroys, an eat and a potion, five vault moves each way, the
  bank coin deposit and withdrawal with the copper in the detail, GM grants of items and coin,
  two stack trades on both sides naming the partner (one with 1p 1g alongside), a death's seven
  rows and the corpse loot's seven back; the check card balanced after every move of both
  sittings, 138 rows; the daily sweep ran on its own at 14:38 on 10-31 over the first sitting's
  rows with zero mismatches; the wallets and holdings add up by hand. What exists is in
  systems_overview, "The item ledger". `/history` (B) and the group feed (C) stay flagged, not
  built.) *(Original entry:)* *(user, 2026-10-26, hotfix checklist
  notes: "We need to take a look at the Item Log that Monsters and Memories uses.")*. Find out
  what M&M's item log shows and to whom before proposing anything; a design note first.
  **RESEARCH DONE 2026-10-29: `docs/design/item_log_research.md`, four calls waiting on the
  user (§6), nothing built.** M&M's "ledger": the server keeps one JSON file per character per
  day of every item and party action (loot, coin purses, drops, pickups, destroys, both sides
  of a trade, vendor sales and buys, harvests, level-ups, own deaths), hands it to the client on
  launch and deletes it on exit (about a week kept); a second "social" file carries only what
  the group and nearby players looted and the party's membership, never their sales, trades or
  split amounts; combat is excluded by design and the game says it always will be. No in-game
  view could be verified; fan tools (a loot splitter, a loot meter, a price book) are its
  readers. Ours today: thirteen journal lines and the GM-only `gm_actions` table, nothing a
  player can read back. Proposed: (A) a server-side `item_events` table written inside each
  move's transaction, read by `admin_report` and a nightly dupe query (recommended, small,
  server only); (B) a `/history` command for the owner, after the door; (C) M&M's full
  client-side feed only if a group asks.
  **ALL FOUR DECIDED 2026-10-30 (user: "yes"): build A, every server item mutation, the operator
  first, 30 days kept. BUILT the same morning, pending the playtest** (server
  `088d8f5` on the deploy branch; `item_ledger_and_rtt_checklist.md`, 15 rows; migration
  `0017_item_events.sql`, forward-only, runs at the boot before any login; server only, no
  export). One row per server-made movement of items or coin into or out of a character's
  holdings, queued on the connection as the move is made and written INSIDE the transaction
  that persists that character's stores (the flush, the trade commit, the corpse loot, the
  death strip), cleared only on the commit and rolled back with the in-memory move on a failed
  persist, so the table and the stores agree at every commit and nothing the client sends is
  ever a row; internal moves (move, split, equip) write nothing. `delta` is the signed change
  to the account's holdings (a vault deposit is 0), `copper` the same for coin; the books
  balance per account, and `db::ledger_mismatches` names every account and item where the rows
  and the stores disagree. The migration writes an `opening` row per held item. A daily sweep
  (at boot and every 24 h, its own task) folds rows older than 30 days into carry rows, prunes
  them, runs the check and logs `ledger swept`, `ledger check mismatches=N` and each mismatch
  at warn; `admin_report` leads with the check and shows the newest 50 rows. Tests, each
  failing on the previous server: three on the table (`tests/item_ledger.rs`: a planted stack
  and a drained wallet are each the one mismatch; the fold keeps the sums; the operator's
  read) and three integration (a sale, a purchase, a drop and a pickup, balanced, then a
  planted stack the one mismatch; a trade's rows on both sides; a death and the corpse loot
  balanced at both ends). The migration dry-run on a copy of the dev database booted to
  `ledger check mismatches=0`. **Flagged, not built:** `/history` (B) and the group feed (C).
  **DEPLOYED 2026-10-30 14:38 UTC** (R720 boot line `build="088d8f5" dev_cmds=false`, nobody
  online at the stop, `saved=0 unsaved=0`; migration 0017 applied at the boot, then `ledger
  swept carried=0 deleted=0` and `ledger check mismatches=0`, so the opening rows balance
  against every account's stores on the live world, §1's first row); the sheet is runnable now.
  **First sitting 2026-10-30 evening: the moves ran, the report did not.** The journal
  corroborates §2's drop and pickup (a 9-stack), eat, destroy and nine `gm_give` grants and
  §3's death (7 stacks to the corpse) and Loot All, but `admin_report`, the only reader of the
  rows and the balance, died on its first run before the ledger cards: `alignment_score` read as
  `i64`, and the factions build (10-23) made alignment a float every cast moves, which SQLite
  keeps as a REAL in the 0001 `INTEGER` column; the server's own loader casts it, the report
  did not, and no run had met a fractional score on this world. Older than the ledger. **FIXED
  the same evening** (server `851a8cb`, pushed: the report reads the column through the same
  CAST and prints two decimals; the query has one home, `CHARACTER_QUERY`, so a bin test with
  a planted 0.37 runs exactly the report's query and fails on the old field; a dry run on a
  migrated copy of the dev database with 0.37 planted printed both cards). A `git pull` in
  `/opt/projectdawn/src` and the same command, no restart (a read-only bin). **The rerun, the
  same evening, on `851a8cb`: the report ran whole and the books balance.** 112 rows, the check
  card clean after the death and the loot, and every row the sitting's moves owed is there
  with the count, delta and detail the sheet asked for: the sell (20:00:47, before the pasted
  journal began, so it had run), the buy, the 9-stack drop and pickup, the eat, the destroys,
  the vault deposit (delta 0), eight `gm_give` and the `gm_coins` grant to the copper, the
  coin trade on both sides naming the other, seven `death` rows and the coins at the death and
  the same seven back plus the coins at the loot; the two wallets add up by hand. Nothing lost
  or doubled. **Still unplayed, and the entry waits on them:** the vault withdraw and both
  bank coin ops (`bank_out`, `bank_coin_in`, `bank_coin_out`; a test plays all five bank kinds
  since the night of 10-30, `the_ledger_records_the_bank_and_balances`, server `046abb4`, the
  sheet staying the play evidence), a stack trade (`trade_out` / `trade_in`; the integration
  test covers those), then one more report. The RTT half (§4) passed and is ticked above.
  **Second sitting 2026-10-31 (two seats, CLARANCE and VIRT): the three asks played**, by the
  journal: the vault withdrawal five times, a one-gold coin withdrawal twice and a one-gold
  deposit, two stack trades (one with 1p 1g alongside). Every row of the sheet is marked by
  the tester. **The paste came the same evening: every row and the card balanced (138
  rows); ticked above, the description in systems_overview, "The item ledger".**
- [x] **Social macros never send chat** — **DONE + playtested 2026-10-27**
  (`chat_channel_checklist.md` §5, every row passing; what exists is in systems_overview,
  "Multi-window chat"). *(Original entry:)* *(found 2026-10-26 while building the sticky channel)*.
  `SocialHotkeys._execute_command` printed `/say`, `/shout`, `/group` and `/tell` lines locally
  as `[Say] text` and sent nothing; `/sit` and `/stand` printed a line without sitting. A macro
  online was decoration. **FIXED 2026-10-26 (user: "fix the problem"), pending the next export
  and the playtest** (`chat_channel_checklist.md` §5): each macro line goes through the real
  chat handler (`CombatLog.chat_submitted`), exactly as if typed; the hud already handled
  `/lang` and `/languages`. `/attack`, which the old code faked by re-setting the target, was
  not added as a command (user: not needed; the Q keybind toggles auto-attack). Probe
  `tools/probe_chat_channel.gd` gained two checks, both failing on the old code.
- [ ] **The consider command (`/con`)** *(user, 2026-10-23, on seeing the P99 Consider page:
  "This is 1000% a mechanic we need in Project Dawn. Please add it to the list.")*. **First
  piece BUILT 2026-10-23 with factions slice 1, pending the bump and the playtest**
  (`factions_checklist.md` §2): `/con` (or `/consider`) on the target asks the server, which
  answers with EQ's faction phrase from the player's standing ("Brom regards you
  indifferently.") and, for a mob, one level phrase per con colour (white "Looks like an even
  fight.", yellow one or two above "Looks like quite a gamble.", red three or more above "What
  would you like your tombstone to say?", blue "Looks like you would have the upper hand.",
  green "Looks like a reasonably safe opponent."), blue reaching 3 levels below at levels 1 to
  12, 4 at 13 to 17, then one more every four levels (15 at 58), the colour ranges the P99 wiki's
  Consider page calls accurate. **Open:** the page's per-band wording (its phrases change with
  the player's level band); coloured con lines in chat; a keybind; conning players; and a
  design call on whether the con colour decides XP as EQ's light blue and green did.
- [ ] **The UI theme: dark wood and brass** *(R5 of the structure assessment, executed 2026-11-18
  on the user's call: "lets get into R5... lets execute"; the direction chosen the same evening
  from a list of ten: "dark wood and brass sounds good")*. **BUILT 2026-11-18 on `feat/ui-theme`
  (worktree `F:\Projects\Project_Dawn-theme`, client only, from the deploy tip `dd9098a`) and
  MERGED into the deploy branch 2026-11-19 (user: "lets merge"); rides the next export**
  (session note `session_2026_11_18_r5_ui_theme.md`; assessment §11.4). One `Theme` resource,
  `assets/ui/dark_wood_brass.tres`, is the project theme (`gui/theme/custom`): walnut fields
  with a brass band and shadow, brass titles, amber text, brass-plate buttons, wood input
  fields, brass tab strips; eight named variations (`WindowPanel`, `SectionPanel`, `SlotCell`,
  `Tooltip`, `SpeechPanel`, `BarStrip`, `TitleLabel`, `CoinsLabel`); `UITheme` retuned to the
  same palette and `tools/check_ui_theme_lockstep.gd` (in `check_all.ps1`) holding the two
  together and failing on a variation a script names that the theme lacks. Nineteen window
  frames moved into scenes (21 of the 27 UI scripts are scene-backed; the hotbar, Test Panel,
  console, bag and chat windows stay code, being dynamic through and through); 564 theme
  overrides became 323, 53 style boxes 25, the UI scripts 9,737 lines to 8,422. The net:
  `tools/probe_window_geometry.gd` and its fixture (28 windows, 962 controls); every step at
  zero drift but two named 2 px moves. `tools/shot_windows.gd` takes the two screenshots the
  user saw. All 21 checks and every probe green on the branch. **Open (user):** the fields may
  read too dark for wood (one number); the identity tints on the group, pet and track panels
  (walnut with an accent, or as they are); real wood-grain and brass textures (two nine-slice
  PNGs into the same Theme). No playtest sheet yet: the look is the user's eye, the geometry
  the fixture's. **The other nine themes and a picker BUILT the same night** (user: "I would
  like the other UI options you listed designed and the option to change added to the options
  screen -> interface"; plan `docs/design/handoff_ui_theme_picker.md`, session note §7):
  `data/ui_theme_palettes.gd` holds ten palettes, `tools/author_ui_themes.gd` renders them to
  `assets/ui/themes/<id>.tres` through one template (the structural numbers agree, so one
  geometry fixture holds for all), `UITheme` is runtime (`apply_palette`), `GameSettings.ui_theme`
  persists the choice and `apply_ui_theme()` pours the theme into the PROJECT theme in place
  (Controls under a CanvasLayer inherit nothing from the root window, which the first build
  missed and the parchment screenshot caught), and Options, Interface has a UI Theme row.
  `check_ui_theme_lockstep.gd` fails on a stale or structurally drifted theme file, a missing
  variation in any theme, or `UITheme` off the table; `probe_ui_theme_picker.gd` covers the
  switch. All ten shots went to the user; which to keep, retune or drop is theirs.
  **Superseded 2026-12-21 by Rime Iron (the entry directly below):** the ten themes and the
  picker are removed on `feat/ui-rime`.
- [ ] **The UI rebuilt from scratch: Rime Iron** *(user, 2026-12-21: "we can keep using our theme
  as inspiration but it really does look like dog shit. some buttons dont fit in the windows and
  generaly lacks depth. You can have it start from scratch", then "Go with Rime Iron" (Astra's
  direction B of three), "yes, remove the old themes and the picker", "go ahead and start
  rebuilding the windows", and "a color selector ... that allowed someone to change the color of
  their UI")*. **BUILT 2026-12-21 and 12-22 on `feat/ui-rime` (worktree
  `F:\Projects\Project_Dawn-ui`, client only, local: not merged, pushed or exported), pending the
  user's word to merge, the next zip and `ui_rime_checklist.md` (104 rows)** (session note
  `session_2026_12_21_ui_rime.md`). Astra's kit (72 nine-slice pictures, 372 icons, 71 glyphs) and
  one theme built from its manifest (`RimeTheme`, `tools/author_rime_theme.gd`,
  `check_ui_theme.gd`); one UI turned to any colour by a wheel in Options, Interface (the bars,
  coins and warning colours keep theirs); and every screen rebuilt on shared pieces (`UISlot`,
  `WindowHeader`, `TabPages`, `UIRowList`, `CoinRow`, `QuestionWindow`, `ModalPrompt`,
  `BuffIcon`, `HudNotices`, `ResizeGrip`): the HUD's standing pieces, every window, the death
  view and level banner, the drop, destroy and delete questions (the engine's pop-ups are gone),
  the launcher (with Astra's painting of Coldrun and the game's name), the chat settings and
  socials, the GM Test Panel (a tabbed window) and the debug console (a resizable window). The
  character sheet and the paperdoll are one Character window (the `P` key is gone). No server,
  wire or lockstep change, and no minimum client raise: every window still only shows what the
  server says. **Held by:** `check_window_fit.gd` (every window and every tab page: nothing
  outside its window, no cut words, no text under 14 px, no hand-made boxes, first opening on the
  screen; and the HUD's pieces apart at start), `check_icons.gd`, `check_glyphs.gd`, the click
  check, the geometry fixture, and a probe per group of windows (30 checks and 59 probes green on
  the branch). **Faults found and fixed on the way, older than the branch:** after a character
  was created, Play entered the one chosen before; a Server field edited with a socket open sent
  the name and password to the old server; a text field kept the keyboard after Enter, so the
  body would not move until a click elsewhere; a key bound in Options was only saved by Apply;
  every check and probe started the player's `debug.log` over and wrote their saved settings
  (`ToolRun` now keeps tool runs out of the player's files); the hunger panel threw an error on
  every update; the HUD's default spots overlapped; the level banner cheered a level lost to a
  death; a window sized from its left edge past its least size slid across the screen; the Test
  Panel said "Granted" before the server had answered, and with no connection. **Two review
  passes over every window (2026-12-22; 40 findings, all fixed, each held by a probe check that
  fails with its fix taken out).** Older than the branch: the merchant's chosen Sell row moved
  to another item when the list changed, and Sell sold that one; Drop and Destroy acted on
  whatever the hand held when answered, not what the question named; a click on a window lying
  over the trash cell asked to destroy the held item; a trade's Accept kept the keyboard, so
  Space accepted an offer since changed; the target frame stayed up after its target despawned;
  a hotbar slot kept its cooldown shade through a page turn; the pet plate jumped back under
  the group plate after the player had dragged it; Follow stayed up after it was pressed, and
  a second press invited the player's target; a key waited for in Options was bound and saved
  from the next key typed anywhere. Made by the rebuild and caught before any merge: a clicked
  button kept the keyboard, so Space (Jump) pressed it again (Buy, Abandon, Take); a number
  typed at the bank and not entered was ignored (Exchange sent the old one); a number box's
  arrows left the player unable to walk; a loot window's chosen row moved when another player
  took a stack; a loot window lay over the Drop question. The rules that hold these: in the
  world only a text field being typed in holds the keyboard (`hud.gd`,
  `probe_keyboard_rules.gd`); a chosen row is the thing chosen, not its place; a question about
  the held item is for that stack (`Inventory.ask_about_held`); the question and the
  disconnect notice have layers of their own over every layer of the UI; a target that leaves
  the world is no longer the target (`Combat`, `probe_target_leaves.gd`). **Calls made in
  the build, the user's to overrule:** the inventory stays its own window (the 2026-05 ask was
  character, equipment and inventory in one); the trash can's question says Destroy (it said
  Delete); "Log Out", "New Character", "Resting", "Making camp: N"; Escape closes the console
  only when it is the window on top. **The theme code read and tooltips that wrap
  (2026-12-22, early morning):** `rime_theme.gd`, `ui_theme.gd`, `icons.gd` and `glyphs.gd`, the
  one part no review had read, were read by one reader with no second; nothing was found wrong in
  what they do, and twenty names in `UITheme` that nothing reads any more (three functions and
  seventeen colours, listed in the session note) are left for the user's word. Tooltips: the
  hotbar's never wrapped (one line 815 px wide for a long description), and a window's first long
  tooltip after a short one stood 593 px tall for words that need 154 (a label that wraps its own
  text learns its height a frame late); `DraggablePanel.wrap_tooltip` now puts the breaks into
  the text at 320 px for both, held by three checks in `probe_hotbar_slots.gd` (16), each proven
  with a planted fault. A scratch release export of `67e61df` (never for sending) carries the
  three `.json` files the UI reads at start, boots to the login screen with no error, and passes
  the wire-layer check, four probes and the window fit check from inside it. **Not done then:** a
  class emblem grid on New Character; a grip on the chat windows; a second reader for the theme
  code. Exploit lens: client only; the Test Panel still only sends dev commands the server
  gates and audits; the confirm questions are HUD pieces whose dim takes the click, with the old
  400 ms guard kept as a second lock.
  **MERGED, PUSHED AND EXPORTED 2026-12-22 (user: "merge the UI and export the zip"), pending
  the playtest.** The twenty unused `UITheme` names were deleted first on the user's word ("Ok")
  and the testers' README and checklist in the zip name the new UI (the P key gone, Take all,
  Follow; rows 29c to 29h); client `5b42839`. The deploy branch fast-forwarded to `feat/ui-rime`
  and pushed by name; on the deploy checkout all 30 checks against server `2c2af02` and all 59
  probes. The zip `builds/ProjectDawn-alpha-5b42839.zip` (122,734,667 bytes, stamped `5b42839`,
  a release export, the DLL unchanged) replaces `b33c792`; unpacked, it passes the wire-layer
  check and eleven more checks and probes from inside and boots clean twice (as a new player,
  and with a copy of this machine's saved settings; `APPDATA` pointed at a scratch folder keeps
  such a boot off the player's own files). Client only: no redeploy of its own, the minimum
  client unchanged (0.9.3), so it needs the server at `2c2af02` as `b33c792` did. **The user's
  answers the same morning:** yes to the class emblem grid, the chat grip and the inventory
  inside the Character window (not built yet); closed roads v4, the launcher's painting, old
  stone v4 and the three terrain proposals were sent as pictures ("Show me"), undecided; no
  Astra runs "until we know what we are making". Then `ui_rime_checklist.md` (104 rows).
  **The three pieces BUILT 2026-12-22 on `feat/ui-rime`** (shipped the same day, below; client `d31892f`, `01ee768`, `f080a48`, `54022e3`, `6394214`; session note section
  10). A grip at the right end of each chat window's entry sizes the window from its bottom right
  corner. On New Character the class is chosen from a grid of the eighteen emblems, nine by two,
  in place of the drop-down: a click or the arrow keys choose, the chosen one is lit and named,
  and what is sent is built from the lit cell (the server still decides what a character may be).
  The inventory is the Character window's right-hand column (the entry "Combine character,
  equipment, and inventory into one window", below). Client only: no server, wire or minimum
  client change. All 30 checks and 59 probes pass on the branch; twenty-three planted faults each
  caught. **A second read by other agents was started and read nothing** (it stopped at once on
  the plan's usage limit; not started again, the user's call), so the second read was my own,
  which is not an independent one: it found five things, all fixed with a check and a planted
  fault each (Tab and the arrow keys changing the class on the way through the grid; a chat
  window's size saved only on a clean quit; a plain click on a grip writing the settings file; a
  bag opening past the screen's edge). The fix commits `a6a3df0` and `67e61df` and the theme code
  still have had no second reader. **Calls made in the build, the user's to overrule:** `C` and
  `I` both open the one window; the purse is a column; the grid is nine by two and Enter on it
  creates the character; a bag opens at the window's right first and its left second.
  **Experience is never a number, BUILT 2026-12-22** (user: "I don't want numbers assigned to the
  XP bar. Players won't see experience by number, instead they will see "You gained experience." Or
  "You gained party experience.""; client `3b09f59`; session note section 11): the player frame and
  the Character window show experience as a bar with no count, percent or tooltip; a kill in a group
  reads "party", a quest's reward never does (it replaces July's "quest experience" line), a death
  says "You lost experience.", the optional floating text reads "+XP". The resurrection offer keeps
  its percent and the Test Panel its grant buttons. `tools/check_experience_unnumbered.gd` holds it
  (in `check_all.ps1`; seven planted faults each caught). Known, older: the wire does not say why
  experience came, so a resurrection's refund reads "party" to a player in a group.
  **ALL OF IT MERGED, PUSHED AND EXPORTED 2026-12-22 midday (user: "Make the change on the UI
  branch. If we need to merge and push again, that is fine."), pending the playtest.** Client
  `3b09f59`; on the deploy checkout all 31 checks against server `2c2af02` and all 59 probes. The
  zip `builds/ProjectDawn-alpha-3b09f59.zip` (122,751,981 bytes, stamped `3b09f59`, a release
  export, the DLL unchanged) replaces `5b42839`; unpacked, it passes fourteen checks and probes from
  inside and boots clean. Client only: no redeploy of its own, the minimum client unchanged (0.9.3),
  so it needs the server at `2c2af02`. Then `ui_rime_checklist.md` (113 rows).
- [ ] **In-game UI layout is "pretty busted"** *(user, machine day 2026-09-22, on the fresh
  1280x720 startup window)*. No specifics captured yet — needs a screenshot pass naming which
  windows/anchors misbehave at which sizes. Belongs to the deferred cohesive UI theming/polish
  pass (direction TBD, do not start a redesign unprompted; central lever is
  `scripts/ui_theme.gd`); likely interacts with the canvas_items/expand stretch at non-16:9
  window sizes. Same-day context: the startup window shrink to 1280x720 (login.gd) may have
  surfaced layout sins the old full-screen window hid.
  **One specific, found 2026-10-29 on the equip sheet: the player's own cast bar never shows**
  (user: "Player cannot see their own casting bar."). `scripts/hud_cast_bar.gd` is drawn 72 to
  120 px above the bottom edge at the centre, the band the hotbars occupy (`hotbar.gd` anchors
  its panels to the bottom centre), so whichever draws last hides the other; the fizzle row
  that needed it is `[-]`. **BUILT 2026-10-29 (user: "Yes, please. You can put it in the center
  for now.") and PLAYTESTED the same day** (`two_hander_jump_reach_cast_bar_checklist.md`, the
  BAR rows, all six: the bar centred and filling over Healing Light's 1.2 s, clearing on the
  landing, on ESC and on a fizzle, staying where it is dragged, clear of the inventory and
  bank windows; what exists is in systems_overview, UI / HUD): the bar anchors at the screen's midpoint with offsets (the trade window's
  idiom), its centre 110 px below the middle so it does not cover the target, draggable as
  before; `tools/probe_cast_bar_place.gd` (10 checks: centred, below the middle, clear of the
  hotbars' band, shown on a cast's start and hidden on its cancel) fails on the old placement.
- [ ] **Combine character, equipment, and inventory into one window** *(user ask, twice:
  2026-05-02 "paperdoll, character, inventory combined to one window?" and 2026-05-05
  "Character, Equipment and Inventory to be combined to a single window"; never filed until the
  2026-09-29 audit)*. Belongs to the theming/layout pass; a design call on the layout first.
  **Half done by Rime Iron (2026-12-21): the paperdoll is inside the Character window. Yes again
  2026-12-22 (user, on the Rime Iron build's open calls): the inventory goes inside it too.**
  **BUILT, MERGED AND EXPORTED 2026-12-22, pending the playtest** (client `01ee768`, in the
  `3b09f59` zip; `ui_rime_checklist.md` section 4, 12 rows; session note
  `session_2026_12_21_ui_rime.md` section 10.3). The inventory window is gone; what it held is
  the Character window's right-hand column (`scripts/inventory_panel.gd`, `InventoryPanel`):
  the eight base slots, the purse as a column, Stack all and the trash can. `C` and `I` both
  open and close the one window (611 by 682; it was 452 by 682). Every click rule is the old
  window's, unchanged: moves go through the server's cursor slot and the client changes nothing
  by itself. A bag still opens as a window of its own, beside the Character window: at its
  right, at its left where the screen ends, and on the screen when neither side has room (it
  used to open at the right always, past the screen's edge when the inventory stood there);
  closing the window closes its bags. `probe_character_window.gd` (50 checks), eleven planted
  faults each caught. Client only.
- [ ] **ESC-menu UI scale slider** *(user 2026-05-05; audit 2026-09-29)*. The two code-level
  dials now exist (`LOGIN_UI_SCALE` in login.gd, `GAME_UI_SCALE` in hud.gd); expose the game
  one as a slider persisted in `GameSettings`. Also from the same notes: window backgrounds
  should scale with the display, and "be critical" about HUD scaling at every resolution.
  **STALE ENTRY, CORRECTED 2026-11-10: the slider has existed since 2026-05-05** (client
  `145aa8e`, the day it was asked for: `options_screen.gd` builds a UI Scale row, 75% to
  150% in 5% steps, and `README_FOR_TESTERS.md` has pointed testers at it under
  Troubleshooting since). The 09-29 audit filed it from the notes without reading the options
  screen. No checklist row has ever named it, so it is not ticked here; it ticks on the
  user's word or on a row. The two HUD-scaling asks (backgrounds scaling with the display,
  HUD scaling at every resolution) belong to the UI layout entry.
  **Verified before the tick 2026-11-11 (user: "good to tick the UI"), and the tick was not
  earned: the saved value never took effect at login.** `hud.gd`'s `_ready` reset the window's
  scale to a constant 1.0 on every world load (`ae48504`, 2026-09-23, the launcher-vs-game
  split), so a saved 125% showed in the slider while the HUD ran at 100% until an Apply in
  that session, and `/camp` and Quit end the session. **BUILT 2026-11-11 (user: "build it
  now"), pending the next export and the pre-door check** (`pre_door_check_checklist.md` §8,
  its last row): `GameSettings` owns the in-game scale (`GAME_UI_SCALE` moved there, the dial
  times the slider, and one `apply_ui_scale` that the options screen's Apply and the HUD's
  `_ready` both land on), so the saved value is the window's scale the moment the world is on
  screen; the login flow keeps its own 1.6 (the 09-23 call unchanged). Client only.
  `tools/probe_ui_scale_persists.gd` (6 checks; on the old code the settings autoload has no
  scale and the HUD check reads 1.0 against a saved 1.25). The tester README's line now says
  the setting is kept for every later login, true from that zip. **EXPORTED 2026-11-11 evening**
  (`builds/ProjectDawn-alpha-919671b.zip`, the Wednesday zip: this fix is its one game-file
  change over `e0d0c65`); the row is runnable once the testers hold it.
- [ ] **Nameplate and targeting polish** *(user 2026-05-01/05; audit 2026-09-29)*. (a) NPC and
  enemy name labels are visible through walls ("not good"; the dungeon checklist called it
  intentional-for-now, fix before ship). (b) Merchant/guard NPC names do not flash when
  targeted. (c) The target-of-target frame was called "huge, taking up too much space"; make
  it adjustable/movable with the other HUD pieces.
  **(a) BUILT 2026-10-15, pending the export and the playtest** (client `fc0042f`;
  `nameplates_through_walls_checklist.md`, 9 rows; client only). Verified before building:
  enemy and NPC plates have depth-tested since `40dcad6` (2026-05-01, the day the complaint
  was written; `enemy.tscn` went from `no_depth_test = true` to false), and every mob, NPC,
  pet and station scene since carries false. The one plate still drawn through walls was
  **other players'** (`remote_player.tscn`, true since `7faceef`, 2026-05-11), now false.
  Exploit lens: that was a PvP information leak (a player hiding behind a wall showed their
  name through it); a group-mate gets no exception, as in EQ. `tools/check_nameplates.gd`
  instantiates all ten nameplate scenes headless and exits 1 if any draws through geometry;
  it failed on the previous code for `remote_player.tscn` alone. Damage numbers stay drawn
  over everything on purpose. (b) and (c) remain open.
- [ ] **Playtest asks from the charm-return sitting (2026-10-07)** *(the tester's notes on
  `charm_return_checklist.md`)*. (a) **Chat lines did not wrap**: long combat lines were
  clipped at the window's right edge. **BUILT 2026-10-07, pending playtest** (client;
  `chat_wrap_and_pet_buttons_checklist.md` §1): message labels wrap at the window's width and
  re-wrap on resize (`autowrap_mode` on the label; the scroll container never scrolls
  sideways, so the width is bounded). (b) **Pet panel buttons** ("Buttons for attack, guard,
  etc. would be terrific"). **BUILT 2026-10-07, pending playtest** (§2): a row of five buttons
  on the pet panel, each the same `PetManager` call as its `/pet` command. (c) **Re-target
  the returned mob when a charm ends**: the returned mob is a fresh enemy id, so the client
  sees a pet despawn and an enemy spawn with no link, and the player must click it again. EQ
  keeps the target because the mob is one entity throughout. **DECIDED 2026-10-07 (user):
  "I want ours to work the same as EQ", one entity throughout, the target kept across the
  charm landing and ending.** Not built. The honest shape is a wire change, not a client
  guess: the charm re-keys the mob between the enemy and pet id partitions (the client routes
  every message by partition), so the spawn that replaces a despawn has to SAY what it
  replaces, a `replaces: Option<EntityId>` on `PetSpawn` and `EnemySpawn`, and the client's
  `Targeting` moves its target to the new id when the old one was targeted (the same hook
  keeps the target when the mob is charmed, not only when it is released). That is a
  protocol bump plus a DLL rebuild and an export, so it rides the next bump day (the trade
  window's) rather than forcing one of its own. The client-heuristic alternative (same name,
  same frame, within a metre) is rejected: it guesses, and a camp of same-named mobs makes it
  wrong. **BUILT 2026-10-12 on the `feat/trade-window` branches, pending playtest** (server
  `98ff015`, client `20ba679`; `charm_retarget_checklist.md`, on the branch until the merge;
  rides the Oct 22 bump with the trade window, nothing on the deploy branch). Both spawns
  carry a trailing `replaces`, set only at the charm landing (pet replaces enemy) and the
  charm ending (mob replaces pet), on charm expiry and on the charmer leaving alike. The DLL
  emits a separate `entity_replaced(old, new)` after the spawn so the spawn signals keep their
  arity; `Targeting` keeps the target's id (a despawn frees the node without clearing
  Combat's target) and moves to the new node on a match. The real-time charm test pins all
  three values and fails on either site sending `None`; a headless probe covers the client
  handler and fails with it disconnected. (d) **Spell tooltips should show max
  range** with MP, cooldown and description. All spells share one reach today (client 24 m,
  server 25 m; heals decided to 30 m), so the tooltip can show that now and a per-spell
  number when spells get their own ranges. **BUILT 2026-10-12, pending playtest** (client,
  next export; `chat_wrap_and_pet_buttons_checklist.md` §3): `Spells.spell_range_text` gives
  the kind's reach (hostile 24 m, friendly 29 m to others, a corpse 30 m, nothing for a
  spell with no target to reach) and all three tooltips (hotbar gem, spell bar gem, book
  row) end with it. (e) **Design question from the 10-07
  journal, for the user: should named mobs be charm-immune?** Mirelle (Enchanter 20) charmed
  The Undying (a named, 1,325 HP, the `the_undying` quest's target), used it as a pet to kill
  a Giant Spider and a Barrow Zombie, re-charmed it each time the charm ended (it did turn on
  her in the gaps: one hit for 57), and killed it at 327 HP for the kill credit and the
  317,600 XP quest reward. EQ-authentic as play goes (charming above your level is the
  Enchanter's signature and the gaps are the danger), and EQ makes most raid and quest bosses
  charm-immune for exactly this reason. Nothing in the server is charm-immune today.
  **DECIDED 2026-10-07 (user): "dont make named mobs charm-immune."** Named mobs stay
  charmable; no flag. (EQ's other gate, a maximum target level on each charm rank, was
  described but not asked about and is not decided; charm today has no level cap at all.)
- [ ] **Four chat commands say they succeeded before the server has answered** *(found
  2026-11-18 by the review pass on R4; older than it)*. `/kick <name>` as leader prints "Kicked
  <name> from the group." and `/invite <name>` "Invited <name> to your group." the moment they
  send, whatever the server then decides (a name that is not in the group, or not online, gets
  the same line, followed by the server's refusal if it sends one); `/pvp on` and `/autosplit
  on` print their "on" line with no world connection at all. The vendor window had the same
  fault and was changed on 2026-08-24 to describe the request, never the outcome ("Asked the
  merchant for ..."). Display only: the server decides every one of these, so nothing here is
  exploitable. Fix shape: word each as a request ("Asked to kick <name>."), or drop the line
  where the server already answers with one of its own; `tools/check_chat_commands.gd` pins
  today's wording, so its rows move with it. Client only. The user's call on the wording; not
  built.
  **DECIDED 2026-11-18 (user: "Can you change the success lines to send at the correct
  time?") and BUILT the same day on `feat/command-confirm` in BOTH repos, pending the merge,
  the export and the redeploy together, and the playtest** (server `406b10c` in
  `F:\Projects\server-confirm`, client `524e623` in `F:\Projects\Project_Dawn-confirm`,
  committed locally, not pushed; `command_confirm_checklist.md`, 26 rows, on the client
  branch; session note `session_2026_11_18_command_confirm.md`). Not client only after all:
  the server answered these commands' refusals and never their successes, so the right time
  did not exist on the wire. Now the server says each line, to the player who gave the
  command, when it has done the thing (the System chat line, no wire change): "You invite
  <Name> to join your group." (EQ's line, under the invitee's own name), "You have joined the
  group.", "You have left the group.", "<Name> has been removed from the group.", "Loot mode
  set to Round Robin.", "Auto-split loot: on" (whether or not the flag moved; the group notice
  to the others unchanged) and "PvP override: on"; three cases that were silent now answer
  (inviting yourself, an accept with no open invitation, a leave with no group). The client
  prints none of them itself (`/invite`, `/accept`, `/leave`, `/kick`, `/loot rr|ffa`,
  `/autosplit`, `/pvp`, and the group panel's Invite button). The same fault in five more
  places than the review named: accept, leave, the loot mode, and `/damage` and `/heal`, which
  the server never answers by design (no oracle for a plain account) and which now say what
  was asked ("Requested 5 damage to yourself from the server."). Tests: the integration test
  `the_server_confirms_a_group_command_when_it_is_done` (two clients through every command,
  each success told once to its giver, a command that did nothing given no success line),
  failing on the previous server at its first line; 481 unit and 202 world, fmt and clippy
  clean; `check_chat_commands.gd` 155 checks, all 20 checks and 25 probes green against the
  server branch. **Both sides move together:** this client on the deployed server says
  nothing for these commands, and the door zip on the new server says each line twice, so
  neither branch is on a deploy branch; they merge at the bump after the door. Exploit lens:
  every line goes only to the player who gave the command and names only what they already
  named or their own group (the invitee's real spelling is of a name they typed and that is
  online, which "isn't online." already told apart). **Flagged:** the others in a group still
  get no line when someone joins, leaves or is removed (their panel changes; EQ told them),
  not asked for and not built; `GroupManager.leave_group` still clears the panel before the
  server answers. **Merged onto `bump/dec` in both repos 2026-11-28 (night) with the vault
  grammar** (clean merges; the flight client's `/fly` arm and its check rows intact; the suite,
  the 21 checks and the probes green on the pair), so both halves reach the deploy branches in
  one fast-forward on the bump day; the vault entry under Multiplayer / networking has the
  detail. **On the deploy branches since the December bump, 2026-11-30** (server `429f373`,
  client `05ccfdd`, the zip `ProjectDawn-alpha-05ccfdd.zip`), **deployed the same day** (R720
  boot line `build="429f373" dev_cmds=false`, 14:09 UTC); `command_confirm_checklist.md` is
  runnable now on that pair.
- [ ] **Other players' levels** *(user 2026-11-02, `overnight_2026_11_01_checklist.md` §3:
  "We cant currently see eachother's levels in game")*. Read in the code, not yet designed: the
  group panel seeds every member at level 0 (`GroupManager`, the row's "Lv %d"; `GroupState`
  carries no level); a player's level reaches others only in `EntitySpawn`, and `LevelUp` goes to
  the player alone, so a level gained in view is never seen. Shape: a level on the group state
  and a level relay to the players who can see the leveller (a wire addition, so a bump day).
  **Designed 2026-11-16: `docs/design/peer_levels.md`** (three shapes; it also found the group
  panel showing "Lv 0" for every member but yourself). **DECIDED 2026-11-17 (user): "Players
  should see the class and level of their group mates. Class should be abbreviated by using
  three letters. Warrior = WAR and Necromancer = NEC"** (the note's shape A plus the class; the
  target frame keeps the 2026-05-12 rule, no peer level there). **BUILT, MERGED AND EXPORTED the
  same day, pending the redeploy and the playtest** (server `58332bb` + the review pass
  `7e0095f`, client `54ca951`, both on the deploy branches; PD_W0031; the zip
  `builds/ProjectDawn-alpha-54ca951.zip` replaces `397e207`, refused by the new server, so the
  redeploy and the send go together; `group_levels_checklist.md`; session note
  `session_2026_11_17_group_levels.md`). `GroupRoster`'s members are `GroupMember { id, name,
  level, class }`; `progression::award_xp` marks a level move and a tick step after the death
  sweep re-sends that member's group roster (up and down); every live roster goes through
  `handlers::fan_current_roster`, every ended one through `fan_group_ended`. The panel shows
  "12 WAR" (`CharacterData.CLASS_ABBREV`: EQ's letters where a class has an EQ counterpart, WHT,
  SOR and BLM for ours; nothing before a level is known, never "Lv 0"); a re-sent roster keeps
  known bars; `check_wire_layer.gd` reports a DLL with the old argument count. Tests: the
  integration test `group_mates_see_each_others_level_and_class_both_ways` (a level-up and a
  death's de-level each reach the partner, an ungrouped player beside them is sent nothing;
  fails with the re-send step removed and with the roster sent to everyone) and
  `tools/probe_group_levels.gd`. Not built: a level relay to players in view, `/who`, `/anon`.
  **DEPLOYED 2026-11-17 22:21 UTC** with the obstacle collision on top (R720 boot line
  `build="87c58fe" dev_cmds=false`); the zip carrying both is `a1a154e` (it replaces
  `54ca951`), and `group_levels_checklist.md` is runnable on it.
- [ ] **Remaining EQ keybinds** *(`docs/concepts/controls/README.md`:179; audit 2026-09-29)*:
  F7/F8 nearest PC/NPC target, F10 UI toggle, and the rest of that list are not mirrored.
  **The `/` key BUILT 2026-11-18, pending the next export and the playtest** (user, on being
  asked whether the chat line's unused prefill should go: "yes i want this", EQ's "/" key;
  client only, on the deploy branch; `tell_reply_and_inspect_click_checklist.md` §4b, 5 rows).
  With the chat line closed, the bare `/` key opens it with the slash already typed and the
  caret after it (`hud.gd`'s key handler, through `CombatLog.show_chat_input(prefill)`, the
  prefill the chat line already took and nothing used since R4). With the line open, or any
  other text field focused, the key is typed as usual; a chord on it (Shift, Ctrl, Alt) does
  nothing. `/` joined Enter and Escape in `RESERVED_KEYS`, so no action can be bound to it.
  `tools/probe_slash_opens_chat.gd` (11 checks, 5 failing on the old code). Nothing on the
  server or the wire.
- [ ] **Chat: persist the active tab per window group** *(22G chunk 4 follow-up, "small,
  ~5 minutes", 2026-05-26; audit 2026-09-29)*. Rides with the `/r` + TAB item.
  **Mostly existed already; the gap is closed 2026-10-02, pending playtest**
  (`tell_reply_and_inspect_click_checklist.md` §4). The layout has carried `is_active_tab`
  and the restore has read it for months, and a clean quit saved it; what was missing was a
  save when the tab is clicked, so the window X (a hard kill) lost the choice. One line.
- [ ] **Art asset pipeline** *(pointer; audit 2026-09-29)*. The art work is tracked in its own
  checkbox list, `docs/design/art_assets_checklist.md` (the one deliberate exception to
  "one checkbox list", since it is an asset manifest, not a task queue); "future zone themes"
  are deferred there per the atlas. Nothing in it is on any schedule.
- [ ] **Astra makes the visuals** *(user, 2026-12-18: "I want art, assets, models, animations
  handled by Astra")*. Codex (the ChatGPT extension) with GPT-6.3-Astra, under `AGENTS.md` and a
  sandbox profile with one writable folder, `F:\Projects\Project_Dawn_Source\astra\`. The pieces
  are worked through and ticked in `docs/design/world_art_list.md` (67; **1 to 20 made and liked by
  2026-12-19, 21 to 23 made that day**). Session notes `session_2026_12_18_astra_art_agent.md` and
  `session_2026_12_19_landscape.md`. **Open (user):** whether to lock the panel's permission menu
  machine-wide.
  **The Abstention and the bag fix PUSHED AND EXPORTED 2026-12-19 (user: "Please push then
  proceed"), pending the R720 redeploy:** the merchant ship at Coldrun's middle pier (solid, boarded
  by her gangplank), minimum client **0.9.2**; server `405c2bc`, client `6b6c56d`; the zip
  `builds/ProjectDawn-alpha-6b6c56d.zip` (stamped `6b6c56d`, a release export, the DLL unchanged)
  replaces `7f5e7d3`. The server suite and all 27 client checks green; unpacked, the zip boots clean
  and passes `check_wire_layer`, `probe_town`, `check_zone_scenery` and `probe_zone_world_loads`; on a
  copy of the dev database the boot read `build="405c2bc" min_client=0.9.2 dev_cmds=false roamers=on
  terrain=400x400 cells of 10 m, floor -60, hash 842fd9fb6caf obstacles=48614 prisms (33863 walk,
  36114 sight), hash 46988ea7fbea`, `ledger check mismatches=0`. No migration, no SQL, no wire
  change. **Left, the user's:** the redeploy and the zip to every tester in the same hour (0.9.1 and
  older are refused at login from then).
- [ ] **The landscape repainted with Astra** *(user, 2026-12-19: "you can begin working on the
  landscape with Astra ... I cant wait to be impressed by the landscape you two create!")*. **BUILT
  2026-12-19 on `feat/landscape`** (client only, worktree `F:\Projects\Project_Dawn-landscape`, tip
  `96038d8`, local: not merged, pushed or exported), **pending the user's eye and word**. Pictures,
  before and after: `F:\Projects\terrain_sample_renders\landscape_2026_12_19\`; session note
  `session_2026_12_19_landscape.md`. Eight painted grounds blended by slope, height and surface maps;
  every tree, rock, bush and grass model repainted with three levels of detail and wind; grass,
  flowers, straw, ferns and mushrooms in drifts by kind of ground; everything `LowPoly` builds
  (ruins, tents, palisades, bridges, webs, bones) painted with what it is made of, named in its
  colour's alpha; cooler haze and light in the shade. **Nothing solid changed** (the obstacle and
  terrain files are the same bytes), so no redeploy and no minimum client raise. **The user's calls:**
  the grass amount (about two and a half times the tufts of 11-30, when the old spiky grass was cut on
  their word: `ZoneLayout.GRASS_PER_M2`, one number); merging it, which would ride the next zip.
  **MERGED, PUSHED AND EXPORTED 2026-12-19 (user: "Grass is not too much. You can merge the
  landscape."), pending the playtest** (client `cadd28a`; the zip
  `builds/ProjectDawn-alpha-cadd28a.zip`, 84 MB against 53, stamped `cadd28a`, a release export, the
  DLL unchanged, replaces `6b6c56d` as the one to send with the redeploy of server `405c2bc`). All 27
  checks green on the deploy checkout; the unpacked zip boots clean, passes the wire-layer check and
  the town, world-loads and swimming probes, and draws the Greywood as the branch did. Testers' rows
  28o to 28q. Not measured: a weaker graphics card.
- [ ] **The creatures wear their own models** *(user, 2026-12-19, on the next thing to do: "proceed
  when you are ready")*. **BUILT 2026-12-19 on `feat/creature-models`** (client only, worktree
  `F:\Projects\Project_Dawn-creatures`, local: not merged, pushed or exported), **pending the user's
  eye and word, then the next zip and the playtest** (`creature_models_checklist.md`, 19 rows; session
  note `session_2026_12_19_creature_models.md`; pictures in
  `F:\Projects\terrain_sample_renders\creatures\`). Every mob, named mob and pet but the Bandit Scout
  is drawn as Astra's model instead of the capsule (`data/creature_models.gd`), walking and running by
  its body's speed, biting, flinching and dying on the server's own messages; the body to loot is the
  creature as it fell; a click anywhere on a creature picks it; the target ring, under the ground
  since it was made, shows; thin bodies cast whole shadows. Astra made the last three the same day:
  Greth Bonecrusher, the Ancient Crawler and The Undying, each its own model. No server, wire or minimum client change. Forty in
  view cost about 1 ms a frame. Closes "per-creature models" for mobs; a player's corpse is still a
  capsule.
  **MERGED, PUSHED AND EXPORTED 2026-12-19 (user: "Nice work! merge away!"), pending the
  playtest** (client `4bc952e`; the zip `builds/ProjectDawn-alpha-4bc952e.zip`, 102 MB against 84,
  stamped `4bc952e`, a release export, the DLL unchanged, replaces `cadd28a` as the one to send with
  the redeploy of server `405c2bc`). All 27 client checks on the merged checkout; the unpacked zip
  boots clean and passes the creature, town and world-loads probes and the wire-layer check. Testers'
  rows 28r and 28s. The next group of art, in order, is at the top of `docs/design/world_art_list.md`.
- [ ] **The harbour pieces in the game** *(the next group of art, step A; user, 2026-12-19: "good
  work")*. **BUILT 2026-12-19 on `feat/harbour-pieces`** (client only, worktree
  `F:\Projects\Project_Dawn-pieces`, local: not merged, pushed or exported), **pending the user's word,
  then the next zip and the playtest** (`harbour_pieces_checklist.md`, 14 rows; session note
  `session_2026_12_19_harbour_pieces.md`; pictures in
  `F:\Projects\terrain_sample_renders\harbour_pieces\`). Astra's crates, barrels, bollards, lamps,
  banners, nets, boats, signs and sacks are drawn where the plain boxes stood, and the boxes still do the
  stopping (`drawn_as` in `town_kit.py`, `stand_in` in `low_poly.gd`, `scripts/piece_models.gd`): the
  obstacle file is the same bytes, so no redeploy and no minimum client raise. A dropped item is a
  bundle or a sack, a fallen player lies under a cloak, and the lit windows glow warm instead of plain
  white. All 27 client checks and 45 probes green. **For the next build with a server file:** a beach
  boat stands in Coldrun's smithy doorway and two driftwood logs in the harbour (`BEACH_BOATS[1]`, two
  `DRIFTWOOD` entries); the hand cart, lobster pots, ground sacks, boat ribs and milestones wait for it too.
  **Steps B and C's first BUILT the same evening on the same branch, now in BOTH repos** (server
  worktree `F:\Projects\server-ship`, `2c2af02`; session note
  `session_2026_12_19_first_graves_and_scout.md`; the sheet's sections 5 to 7): the zone's bones and
  skeletons, the Bonepile, the Shallow Graves and the Bandit Scout, the first human. **The branch needs
  a server file now:** the old skeletons hung in the air (our generator's poses) and lie along the
  ground since, and the waiting pieces above went in with them. Obstacles 43,475 prisms, hash
  `811767f1ccde`, minimum client **0.9.3** on both sides; no migration, no wire change. Server suite, 27
  checks and 45 probes green. **If merged before the pending redeploy of `405c2bc`, one redeploy carries
  both.**
  **MERGED, PUSHED AND EXPORTED 2026-12-19 (user: "Go ahead"), without the Bandit Scout, pending the
  R720 redeploy and the playtest.** The Scout stood on the first Human, which the user turned down, so
  he is a capsule again until the new one is picked (`astra/human3`: three designs, no drawing). Server
  `2c2af02`, client `b33c792`; the zip `builds/ProjectDawn-alpha-b33c792.zip` (118,541,725 bytes,
  stamped `b33c792`, a release export, the DLL unchanged) replaces `4bc952e` and every zip before it.
  On the deploy checkouts: the server suite (591 unit, 226 world, the rest), fmt, all 27 client checks,
  45 probes. Unpacked, the zip boots clean and passes the wire-layer and scenery checks and the town,
  world-loads and creature probes. On a copy of the dev database the boot read `build="2c2af02"
  min_client=0.9.3 dev_cmds=false roamers=on terrain=400x400 cells of 10 m, floor -60, hash 842fd9fb6caf
  obstacles=43475 prisms (28711 walk, 36129 sight), hash 811767f1ccde`, `ledger check mismatches=0`. No
  migration, no SQL, no wire change. **Left, the user's:** the redeploy and the zip to every tester in
  the same hour (0.9.2 and older are refused at login from then); then `harbour_pieces_checklist.md`.
- [ ] **The valley: the zone redesigned by Astra, the House of Names round the portal, Astra's sky**
  *(user, 2026-12-22: "I would like Astra to redesign the map. I like the Spillway look, but i think we
  are carrying over too much of the old map's geometry. ... Ideally placing assets is as simple as
  placing 3D premade assets"; the same size, the beach wreck kept, no closed roads for now; "The sky
  will need to be reworked by astra."; "When you are done here I would like to get everything uploaded
  and redeployed")*. **BUILT, MERGED, PUSHED AND EXPORTED 2026-12-22 with the camps, dens and lairs and
  the sky, pending the R720 redeploy and the playtest** (`valley_checklist.md`, `camps_checklist.md`;
  design `docs/design/valley.md`; session note `session_2026_12_22_valley.md`). The outline, the
  mountains, the bay and Coldrun are as they were; everything between is new: Astra's ground, about 900
  great rocks (13 to 88 m as made), one river from the snow to the sea with two rapids and a ford, five
  tarns, three roads and two tracks, thirty-three places, the camps moved into sixteen of them with
  their creatures and levels unchanged, every quest, notice and signpost rewritten to match. **The House
  of Names** (Astra's first idea for the portal) stands round the gate past a slate bridge. **Placing an
  asset is moving a node**: `assets/placeable/` into `scenes/zone/valley.tscn`, then
  `export_obstacles.gd` (`docs/reference/placing_assets.md`). The old map's places are gone (the Old
  Watch, the lookout tors, the Great Tor, the three bridges, the ridge and its pass, the Wraith Gate
  plateau), so the older terrain sheets' rows that name them cannot be run. **Found on the way:** about
  4,000 faces of leaning or half-buried rock did not stop a body (the bake looked under a solid's middle
  only); fixed and held by the scenery check and the server's proofs. Minimum client **0.10.0** on both
  sides; no wire change, no migration, no SQL. Server `b4c4df5` (593 unit and 226 world tests, fmt,
  clippy), client `cfb46e4` (29 checks, 60 probes). The zip `builds/ProjectDawn-alpha-cfb46e4.zip` (162,634,170
  bytes, a release export, the DLL unchanged) replaces `3b09f59` and every zip before it. On a copy of
  the dev database the boot read `build="b4c4df5" min_client=0.10.0 dev_cmds=false roamers=on terrain=400x400 cells of 10 m, floor -60, hash a45ef5341205 obstacles=44490 prisms (34774 walk, 41711 sight), hash c3b0578b0361`, `ledger check mismatches=0`. **Left, the user's:** the
  redeploy and the zip to every tester in the same hour (0.9.3 and older are refused at login from
  then). **Open:** portal idea 2 or another (idea 1 is built); the weather, unanswered; the closed
  roads, later.
  **DEPLOYED 2026-12-23 00:44 UTC** (R720 boot line `build="b4c4df5" min_client=0.10.0
  dev_cmds=false roamers=on`, the terrain and obstacle hashes as above, `wandering wildlife slots=89
  animals=113`, four corpses loaded, nobody online at the stop, `saved=0 unsaved=0`, `ledger check
  mismatches=0`). The host had run `9a5023a` since 12-17, so this one redeploy carries every server
  change merged between. The zip to send is `cfb46e4`; `valley_checklist.md` is runnable.
  **The portal: idea 2 CHOSEN 2026-12-22 (user: "looks pretty sick, and pulls the portal out of direct
  view on top of the hill. I like it tucked away like this."), not built**: a round pit in the hill, the
  gate on an island in a pool at the bottom, broken terraces and stairs down to it, a cracked bell on
  the rim (`Project_Dawn_Source/astra/valley/painted/portal_2.png`). It replaces the House of Names'
  courts and rides the next zip and redeploy together.
  **Design started the same evening (user: "Go ahead, start Astra on the pit design")**, in
  `Project_Dawn_Source/astra/portal_pit`; the models wait for Astra's week to reset (Sat 12-26).
  **Found in play the same evening (user, with a screenshot): Coldrun's keep floats** about 20 m over
  the ground at map (-830, -520). It was built for the Anvil, the 25 m hill behind the town, which the
  valley's ground does not have; the town's other 5,011 solids stand on something. No check asks
  whether a built piece is held up (`scan_floating_solids.gd` lists head-height gaps only), so the fix
  comes with one. The same picture shows the Gnome flat white: its model has never had a material (art
  list item 31).
  **The pit's third sketch APPROVED 2026-12-22 (user: "Pit 3 is looking good.")**, not built
  (`astra/portal_pit`: `layout_v3.json`, `renders/rim_v3.png`, `shore_v3.png`, `plan_v3.png`): one
  spiral floor sinking 68 m to the pool, a second steep old stair, the bell at the arrival, the rim open
  east and south-west. To fix while the stone is made: collapsed walls back in, the rim's slate as a few
  great slabs, falls that drop straight into basins, larger ruins, and the gate's hiding measured again
  with the pieces standing.
- [ ] **The keep's mountain, the keep and the town, redesigned as one by Astra** *(user, 2026-12-22, on
  the floating keep: "it is supposed to be on a mountain. We will get the mountain back in there, so dont
  worry about the hill. we will also redesign that keep to look more interesting like the image at the
  login screen. The mountain it sits on should be daunting aswell. We will also have Astra redesign the
  town, and that might be best to do at the same time. It should flow together in some capacity, like the
  houses are built against he mountain the keep sits on.")*. The picture meant is
  `assets/ui/login/backdrop.png`: a sheer flat-topped rock over the roofs, the keep on its lip with a
  teal beacon, houses climbing its foot. Not designed. The old hill is NOT put back. To carry into the
  design: the ship, the harbour's approved pieces and the six townsfolk's jobs; a new character's arrival
  point and the server's safe area, NPC table and gates (`check_town_lockstep.gd`); Penny Graves, the
  level 1 skeletons at (-805, -357), and the Charter Road stand where a larger mountain would spread. New
  ground and solids, so a zip, a redeploy and a raised minimum client together.
  **Sketched 2026-12-23 (user: "Ready to proceed. Go ahead with astra.", then "Let's follow your rec.
  go ahead."), three rounds, the third waiting on the user's eye**
  (`Project_Dawn_Source/astra/coldrun_rock`: `layout_v3.json`, `check_v3.txt`, `renders/*_v3.png`;
  thread `01a2a33f-f839-7b50-a004-273e2d17577c`). A rock with its top at 120 to 142 m and one sheer sea
  face, a fortress along its lip, a town of bent streets and gabled houses, houses climbing its shoulder
  to about 54 m, a stair of 474 m (95 s) cut into the cliff and over a bridge to the keep, a curved mole.
  Read against the valley: the ground's edge meets it, every tower stands on ground or rock. Astra's own
  check: no reachable ground between 45 and 60 degrees, all six townsfolk within 120 m, about 254,000
  triangles. For the real models: four thin slabs at the back (map (-975, -587), (-982, -541),
  (-907, -514), (-747, -572)) hang out over nothing; the cliff wants deep cracks and scree; the lower
  town still has bare ground.
  **Sketch 3 APPROVED 2026-12-23 (user: "This is looking good."), as the design to build after the pit.**
  Astra makes everything seen (the stone, the keep, a house-making tool and the houses, the harbour);
  Claude places it, makes it solid, moves the townsfolk and the arrival, tests and ships.
  **The floating keep taken out, BUILT 2026-12-23 on `feat/portal-pit` in both repos** (user: "Please
  proceed"; client `e565b81` in `F:\Projects\Project_Dawn-pit`, server `126ccbe` in
  `F:\Projects\server-pit`; local, not pushed, merged or exported: it ships with the pit; session note
  `session_2026_12_23_pit_update.md`). With it: `tools/check_held_up.gd` (nothing built or planted hangs in
  the air; in `check_all.ps1`), which also found and closed the ship on the stocks standing in the bay, the
  fish hall's roof over its posts and four hovering stones; the town built again on the valley's ground
  (the sawmill had stood 1.3 m in it); the Gnome in one plain skin colour. Obstacles 44,426 prisms, hash
  `987f7b59ac8f`; minimum client **0.10.1** on both sides. 30 client checks, the whole server suite, 59 of
  60 probes: `probe_window_geometry.gd` fails the same on the deploy branch (it reads the chat window's
  place saved on this machine; the fixture was recorded with another).
- [ ] **Interiors and doors in Coldrun** *(user, 2026-12-18: "Every building needs an interior and the
  doors need to open and close."; the eight decisions answered 2026-12-22 with "Start cranking on this
  plan.": every storey reached by stairs, "Design the stairs well. dont just make them a stack of
  blocks, please"; the towers, gatehouses and keep climbed to their tops; doors shut by themselves
  after 10 seconds and by a click on an open one; humanoids and the undead open doors, animals don't;
  no locks yet; Brom and Thalia served indoors; windows seen through both ways; doors and interiors in
  one zip and one redeploy)*. **BUILT 2026-12-22 and 12-23 on `feat/interiors` in both repos, pending
  the user's word to merge, the export and the redeploy together, and the playtest** (worktrees
  `F:\Projects\Project_Dawn-interiors` and `F:\Projects\server-interiors`, local, not pushed;
  `interiors_and_doors_checklist.md`, 69 rows; design `docs/design/interiors_and_doors.md`, its section 9 the
  as-built account; session note `session_2026_12_23_interiors.md`). Wire `PD_W0035` (`UseDoor`,
  `DoorState`, `DoorStates`), minimum client **0.11.0**, no migration, no SQL, the terrain unchanged;
  the boot line reads `min_client=0.11.0`, `terrain=... hash a45ef5341205` and `obstacles=57941 prisms
  (46512 walk, 48330 sight, 275 doors), hash db4793308c8d` (rehearsed on a copy of the dev database,
  `ledger check mismatches=0`).
  **75 buildings with 619 rooms, landings and lookouts** and **275 doors**: townhouses, shops, the
  counting house, inn, smithy, chapel, Watch house, fish hall, sawmill, shed, cottages, nine towers,
  four gatehouses, the harbour light and the keep to its roof; the town wall walked from harbour to
  harbour. Everything is made by generators in `tools/blender/` (stairs of ten kinds, 76 pieces of
  furniture, rooms, houses, halls, walls), and the pieces are named, so a model of Astra's takes a
  piece's place and the new town of sketch 3 (the entry above) reuses the lot. The doors are the
  server's (`world/doors.rs`; rules A18 to A20 in `invariants.md`). **The rule for a body's floor
  changed with it:** it counts the body's width, so nobody drops into a gap they do not fit in, and no
  step or jump is ever put right by carrying the body through a wall (live until this ships).
  **Held by:** `check_rooms.sh` (Blender walks a body to every room), `check_interiors.gd`,
  `check_held_up.gd`, `probe_doors.gd`, `probe_stairs.gd`, and in the server the real step walking
  every room from the arrival point and back, and nobody leaving a room with its doors shut. A review
  by five readers and three sceptics (2026-12-23) found eleven things, nine mended here (the session
  note, section 3), two mended since on the server's deploy branch (the live holes, `1f83186`), which
  is merged in. Frames, on this
  machine's integrated chip (`tools/bench_zone.gd`): the market 29 to 41 ms, the upper street 37 to 52, about
  what the deep wood has always cost (50); not measured on a player's card. Pictures:
  `F:\Projects\terrain_sample_renders\interiors_2026_12_23`.
  **Fuzzed, the deploy branches merged in, and how a creature uses a door built again, 2026-12-23
  (evening)** (server `4ab5cc7`, `a68125a`, `ea45b62`, `f99aed5` and `92ff7f2`, local; the session
  note's section 7; the design's section 9).
  The first fuzz run stopped on a find, mended (server `f19ed56`, client `d3a6f21`: a body let down
  beside a top came to rest where its feet had no room), and an hour then ran clean. Both deploy
  branches (the live holes: server `1f83186`, client `3d0dc4a`) are merged into `feat/interiors`, and
  their chase rule (the walk a held mob takes in its head) carries the door rule now. **Measured first,
  a bandit got to somebody standing in a one-room house in 264 of 600 chases, and walked into any house
  that only stood in its way. Built again:** a door is opened only where the creature's own walk
  through it gets to its target; a doorway is a place it walks to (lined up before the door, through,
  and no turning back); a door that leads nowhere is wall to it, open or shut. 544 of the 600 now, and
  every one from the door's side. **Two holes of that rebuild, found by measuring and closed the same
  evening:** on its way round a house to the door a creature could be struck for up to six seconds and
  then went home (it is held on that way now: one second, whether or not it arrives); and a creature
  that said it had a way through a door walked past the door in 55 of 9,245 ways on random grounds (a
  door that changes a step is asked for: 0 now, and 0 of 39,165 with doors on every ground). The live
  holes' keep-away soak and way test play doors (one fight in eight; `PD_SOAK_DOORS=1` for all of
  them). **Held by:** ten new unit tests, the two soaks, and the planted faults: 51 rules of the
  movement, placement and door code (18 of them the doors') broken one at a time in a copy, each
  caught by a test. Five were caught by nothing at first, and each was a missing test or code that
  did nothing: two pieces of the rebuild were taken out again (a second, nearer door search, and a
  door counted as a way to one side), one condition that changed nothing went, and three tests were
  added or made to hold more (the session note has each). On the
  merged pair: server 712 unit and 238 world tests, fmt and clippy clean; all 31 client checks; and the
  long soaks on that code (20,000 keep-aways three ways, 20,000 chases, 200,000 walks, 2,000 zone
  chases, 600 zone farms, 20,000 ways). A live-holes test that swam by the clock and failed once on a
  busy machine has its diver's depth set beforehand (`a_body_that_leaves_under_water_comes_back_as_it_left`).
  **Fuzzed on the merged code:** an hour on `4ab5cc7` ran the two mob targets clean (`mob_chase` 305,149
  runs, `mob_keep_away` 134,978) and stopped `walk` after 19 minutes on a find that was the soak's own
  fault, not the server's: a GM's flight ended inside a low block under a lintel exactly a body's height
  over the block's top; the server stands that body on the top, the last digit of a number low, and the
  soak took it for a body left under the block. Server `ea45b62` mends the soak's comparison and plays
  that walk in every `cargo test` (it fails with the comparison put back; 200,000 walks pass). Then an
  hour on `ea45b62`: `walk` 222,730 runs, `mob_chase` 356,692, `mob_keep_away` 167,949, no crash,
  timeout or out-of-memory.
  **That hour's slow inputs were a real cost, found and mended before anything shipped (server
  `f99aed5`, 2026-12-24): one login could hold the world loop up for two seconds.** The search that
  decides where a body is put (`Obstacles::place_player`, `place`) went through a closed gap to its
  last corner with every kind of stride, then asked the same of every spot near it. Measured on
  Coldrun's own file (309,174 placements): 82 microseconds on average, 2.08 s at worst. It has an
  allowance now (`CLIMB_WALK`: 16,000 steps of 0.1 m for the spot asked for, 2,000 for the spots near
  it together), sized from the whole zone: of 4,562 nooks on a half-metre grid a player can leave
  4,384, and the longest search for the way out walks 8,612 steps. A player's searches go long strides
  first (the ship's deck between her stairs took 12,222 steps the other way round, 6,310 now). The
  worst placement is 65 ms and the average 17 microseconds; nobody who stood where they could leave is
  moved (60 of the 309,174, every one a body asked for inside a solid or shut in, come out at another
  spot near by). Held by three new tests, one of them over every nook in the zone, which fails when scenery makes
  a nook that takes over two thirds of the allowance (rule A20); the measurement is kept as a test run
  by name (`how_long_a_placement_takes`, server `df01fc4`, in `commands.md`). On `92ff7f2`: 715 unit
  and 238 world tests, the boot rehearsed, all 31 client checks, the long soaks, and the planted
  faults (58, of which 57 were caught; the one missed, the placement's second look, has a test since).
  **Two fuzz hours on that fix found four more things, all mended (2026-12-24; server `c7c856f`,
  `2c5a84c`, `74b586e`, `2e351ed` and `f851505`, client `c30ddbc` and `5f2bba3`, local; the
  session note's section 8).** The hour on `f99aed5` ran `mob_keep_away` clean (143,982 runs) and
  stopped the other two targets on finds; with those mended, the hour on `74b586e` ran both mob
  targets clean (`mob_chase` 355,481 runs, `mob_keep_away` 122,492) and stopped `walk` after 29
  minutes on a fourth. Each was the game's fault and none the soaks', and none is live (doors, and a
  body's floor that counts its width, exist only on this branch). (1) A door a creature had gone
  through was wall to it
  again when its target stepped back onto the old spot, and a creature standing in that doorway was
  put out of the leaf as out of a wall, 0.59 m in a tick: the doors a creature holds to be wall are
  forgotten at its first step after its target has left. (2) A body in a solid that nothing could
  free (a GM's flight ended in a rock at the plate's edge) was searched for a way out on every tick,
  3 ms of each: it is looked for once from a place, and again only when a door has moved; on the real
  zone 1,042,578 placements over every solid leave nobody stuck, with that memory or without. (3)
  Beside a stair with a wall at its corner a falling body landed for one tick on a tread it could not
  rest on, one fall counted as two: a falling body lands only on a floor it would rest on
  (`Terrain::landing_floor`). (4) The same on foot, and older than the landing rule (the fuzzer's
  walk fails the same way on `92ff7f2`): a step off the edge of a stack of crates set a body down a
  hand lower, on a top under its rim that let it down a tick later; a step takes its footing by the
  landing's rule now (`Terrain::body_footing`), and where the floor it rests on is out of the step's
  reach the body has left the ground where it stepped off. The client's body follows both
  (`BodyFloor.landing`, in the air and on foot), and the shared fixtures hold the two copies to 170
  landings and footings, seventy of them past the floor first come down to. Each find's input is
  played in every `cargo test` and fails with its fix taken out; rules A18 and A20. Found on the way:
  the wall-clock test
  `the_world_ticks_twenty_times_a_second` failed in two runs of the suite once a fifth proof that
  uses every core ran beside it; those tests run one at a time now (test code only).
  **Two more stops of `walk` were the soak's own rules, not the game's (server `621d7c8` and the
  tip `7c180d1`, test code only):** the hour on `f851505` ran both mob targets clean (`mob_chase`
  359,756 runs, `mob_keep_away` 123,370) and stopped `walk` after six minutes on the rule added for
  the second find (a body the search HAD found a way out for, put down on the same spot again by a
  respawn, is rightly found one again; the soak remembers a spot only when the search left the body
  on it); `walk` alone on `621d7c8` then stopped after 13 minutes where the soak's copy of the room
  rule asked more than the server's of a body with room where it is (a body buried in a stair under
  a low deck came to rest a tread lower than the soak allowed, free and held; the client's copy
  already asked as the server does). Both walks are kept in the found walks (seven now) and fail
  with the soak as it was; with the real fault of the second find planted, the mended rule still
  catches it. **Then an hour of `walk` on `7c180d1` ran clean: 335,351 runs, no crash, timeout or
  out-of-memory.** (Every stop hides whatever lies behind it, so each fix was given a fresh hour.)
  **On `f851505` and client `5f2bba3`:** the whole server suite (720 unit and 238 world tests, 1,005
  in all), fmt and clippy clean, the boot rehearsed (`build="f851505"`, the same hashes, `ledger
  check mismatches=0`), all 31 client checks and all 62 probes, and the long soaks again (20,000
  keep-aways three ways, 20,000 chases, 200,000 walks with a report identical to the last, 20,000
  ways and 10,000 with doors, 2,000 zone chases, 600 zone farms). **On the tip `7c180d1`** (the
  game unchanged since `f851505`): the unit suite, fmt and clippy, 200,000 walks, every solid's
  placements once more (1,042,578, nobody left in a solid), the placement's cost measured again
  (309,174 placements in Coldrun, 19 microseconds on average, 69 ms at worst), and the planted
  faults (66 rules broken
  one at a time in a copy, 66 caught, the eight for these fixes among them; one of them was caught
  at first only by a test that never ended, the fixture writer's search for its landings, which is
  bounded now and fails with a message, `2e351ed`).
  **The live build has the same fault in a milder form, cured when this ships:** on the code the R720
  runs, a login at one spot on the ship's deck (between her two stairs) takes about a second of the
  world loop (0.4 to 1.4 s measured here) and a creature respawning in one den 20 ms. Today that login
  ends the server instead (the entry under Security); with only that fix shipped it is a one-second
  hitch for everyone, each time somebody logs in there.
  **A scratch export, never for sending,** proved a zip can be made from this
  branch: 18 seconds, the exe 311 MB (287 MB in the live zip), the ten room models, the door leaves and
  the server's obstacle file in the pack (hash `db4793308c8d`); from inside it `check_wire_layer`,
  `probe_doors`, `probe_stairs`, `probe_town`, `check_interiors`, `probe_zone_world_loads` and
  `check_zone_scenery` pass, and a plain boot logs no error.
  **Limits, flagged, not built:** a creature follows through one door, not two in a row; it climbs no
  stairs after anyone (upstairs is a perch: it evades after a second and gives up after eight, so
  nothing is killed from there); from the far side of a large building it gives up before it is round.
  One answer to all three is a creature that follows the way its target went: the
  user's call, since it touches the live holes' chase rule and its soaks. A pet, and a mob walking
  home, open any door their step is held or turned by.
  **Corrected and scoped 2026-12-24 (user: "what needs to be built?"), nothing built:** this entry said
  "as EverQuest's did", which no source supports. EQEmu routes its creatures over a walkable map baked
  for each zone (its docs: a navmesh in `maps/nav/`, the older path-node files deprecated); nothing
  found says a creature there retraces the player's own steps. Two ways to build it, written up in
  the session note's section 11 with the pieces, the exploit ledger and five calls for the user: (A)
  the target's trail, the server keeping the last hundred metres each player walked and a held
  creature walking it, each step still its own (server only, about three days with its soaks); (B) a
  map of routes as EQEmu has, from our own building generators (it also finds somebody who logged in
  upstairs; two weeks or more). Recommended: A now, B when dungeons come.
  **Superseded the same day by research into WoW and the rest** (the entry "Creatures that find their
  way" under Combat / weapons): a route map made from the world itself is recommended in place of
  both.
  **At the merge:** `feat/portal-pit` took the keep out and has a `check_held_up.gd` of its own, the
  fuller one; here the keep stands on the ground with rooms in it, so keep this branch's town and that
  branch's check, and build and export the obstacles again. The vehicles branch takes `PD_W0036`, and
  a deck that moves must count as a door that moved (`Obstacles::door_moves`), since the movement
  step keeps what it found until that number changes;
  its rules are A12 to A15, the live holes' A16 and A17, this branch's A18 to A20. `feat/public-hosting`
  places `UseDoor` in `intent_class` and goes above 0.11.0. If the login fix (`aafd980`, the entry under
  Security) is pushed first, the server's deploy branch is merged in once more, and the merge changes
  nothing here (tried 2026-12-24 on a throwaway branch): `tick/session.rs` merges by itself to this
  branch's text; the one conflict is in `tests/world/common/mod.rs`, where the fix's harness helper
  `start_in_the_zone` is this branch's `start_in_the_town` under another name (keep this branch's); and
  the fix's test in `tests/world/sea.rs` is already here in `tests/world/rooms.rs` (drop the copy).
  After any merge that changes what stands in the zone or where a body may be put (the vehicles'
  decks, the pit, the new town), `how_long_a_placement_takes` is run by hand; the proof that no nook
  is beyond the search's allowance runs in every `cargo test`.
  **MERGED, PUSHED AND EXPORTED 2026-12-24 (user, asked whether to push the login fix and to ship
  the interiors or hold them for the new town: "Go ahead. And I'll handle the redeploy."), pending
  the R720 redeploy and the playtest.** The login fix went onto the server's deploy branch first
  (`aafd980`, pushed) and was merged into `feat/interiors` as the notes above say (server `e8512e1`,
  the same tree as `7c180d1`). Neither deploy branch had moved otherwise, so both fast-forwarded to
  `feat/interiors` and were pushed by name: server `e8512e1`, client `b39dd2a`. On the deploy
  checkouts: fmt and clippy clean, the whole server suite (720 unit and 238 world tests, 1,005 in
  all), all 31 client checks and all 62 probes (after a `--import`, with the wire layer built from
  the deploy server for `PD_W0035`). The zip `builds/ProjectDawn-alpha-b39dd2a.zip` (182,037,004
  bytes; stamped `b39dd2a`, a release export, the DLL `2e2a1796`) replaces `cfb46e4` and every zip
  before it; unpacked, it boots clean headless and passes `check_wire_layer`, `check_interiors`,
  `probe_doors`, `probe_stairs`, `probe_town`, `probe_zone_world_loads`, `check_zone_scenery` and
  `probe_standing_on_scenery` from inside the pack. Rehearsed on a copy of the dev database:
  `build="e8512e1" min_client=0.11.0 dev_cmds=false roamers=on terrain=400x400 cells of 10 m, floor
  -60, hash a45ef5341205 obstacles=57941 prisms (46512 walk, 48330 sight, 275 doors), hash
  db4793308c8d`, `wandering wildlife roamers=on slots=89 animals=113`, `ledger check mismatches=0`.
  No migration, no SQL. The one redeploy carries the live holes (`1f83186`) and the login on a deck
  with it. Until the town is redesigned with its mountain, the keep stands on the ground with rooms
  in it. **Left, the user's:** the redeploy (stop, copy, start) and the zip to every tester in the
  same hour (0.10.0 and older are refused at login from the first start); then
  `interiors_and_doors_checklist.md` (69 rows). **Left for the other branches:** `feat/portal-pit`,
  `feat/player-flight` and `feat/public-hosting` merge the deploy branch in, as the notes above say.
  **2026-12-25: the vehicles shipped on top of this build** (server `d6296e2`, client and zip
  `4aa36ce`, wire `PD_W0036`, minimum client 0.12.0; the entry "Player flight: a small airplane
  or a flying creature"). A redeploy made from now on reads `build="d6296e2" min_client=0.12.0`
  with the same terrain and obstacle lines and needs the `4aa36ce` zip; the `b39dd2a` zip is
  for a host still on `e8512e1`. Where a door and a vehicle meet (a rider works no door, a door
  never shuts on a hull, a doorway and the inside of a house are never a set-down spot) is in
  that entry and in rules A12, A13 and A18.
  **DEPLOYED 2026-12-28 19:55 UTC** in server `d6296e2` (R720 boot line `build="d6296e2"
  min_client=0.12.0 dev_cmds=false`; the vehicles' entry has the rest).
- [ ] **The camps, dens and lairs** *(step D of the art list, 2026-12-20; the owner parked the Human:
  "Lets move on to something else for now.")*. **BUILT 2026-12-21 on `feat/camps` in both repos**
  (client worktree `F:\Projects\Project_Dawn-pieces`, server worktree `F:\Projects\server-ship` at
  `68fa8fa`; local, not merged, pushed or exported), **shipped with the valley (2026-12-22, the entry
  above); pending the redeploy and `camps_checklist.md`** (session note `session_2026_12_20_camps.md`). Astra's gnoll camps,
  dens (the bat cave, the wolves' lair and Rotfang's lair walked into), bandit outpost, Festering Mound
  and Spider Copse; big pieces stop bodies with their own solids (`LowPoly.add_solids`,
  `data/piece_solids.gd`). Obstacles 44,273 prisms, hash `947a3fb798c4`; minimum client **0.9.4** on
  both sides; no migration, no wire change. Server 592 unit and 226 world tests, all 27 client checks and
  46 probes green.
- [ ] **The UI, with Astra** *(owner, 2026-12-21: "I also want to have Astra work on our UI. Keep me in
  the loop.")*. Round one, a style study (three directions as full-screen mock-ups, nine-slice parts, 8
  item and 4 spell icons) in `astra/ui`; the owner picks a direction before any real pieces are made.
  **From scratch (owner, 2026-12-21: "it really does look like dog shit. some buttons dont fit in the
  windows and generaly lacks depth... I dont want to be hamstrung by our old work. make note of that.")**:
  the old theme inspires and binds nothing; every label must fit with room; real depth.
  **Rime Iron chosen 2026-12-21 (owner: "Go with Rime Iron")** from three directions (`astra/ui/renders`:
  A Hearth Pine, B Rime Iron, C Saffron Vellum): cold blue iron, teal accents, rune-scratched edges,
  Inter. Round two, the kit (every frame, button, slot and bar as nine-slice images from a generator,
  with `kit.json` giving margins, palette and font), started the same day; icons for every item and
  spell next; then Claude builds the theme and the windows.
  **Built into the game on `feat/ui-rime`** (worktree `F:\Projects\Project_Dawn-ui`, local): the kit and
  Inter (OFL, licence beside it) in `assets/ui/`, `tools/author_rime_theme.gd` builds
  `assets/ui/themes/rime_iron.tres` from the manifest, `UITheme` reads the manifest's colours,
  `tools/check_ui_theme.gd` holds the three together (a planted wrong margin fails it). **The ten flat
  themes and the picker REMOVED (owner, 2026-12-21: "yes, remove the old themes and the picker")**: their
  palettes, generator, check, probe and Options row; the window geometry fixture re-recorded for the new
  font. Left: each window still draws its own flat boxes (about 90 places in 19 scripts and 24 scenes),
  so the look arrives window by window as each is rebuilt to Astra's layout (frames, hotbar, inventory
  and bags, chat first). Icons for 181 items, 159 spells and 32 skills are with Astra.
- [ ] **The lie of the land: verticality and gigantic objects** *(owner, 2026-12-21: "more verticality
  and more gigantic objects that would break line of sight in every direction", the level changes to
  "match the theme of the current zone")*. `tools/draw_relief_map.gd` draws the zone from above with
  its height grid; Astra is painting three proposals (glacial land: eskers, moraines, erratics, tors;
  the older people's ruins gone colossal) with eye-level renders and a visibility measure from four
  spots. The owner picks one; it ships as new ground and solids, a raised minimum client, a zip and a
  redeploy together.
  **Answered 2026-12-22 by the valley** (the entry above): none of the three as painted; the Spillway's
  look, designed again from nothing.
- [ ] **Scenery models from our own Blender generators** *(user, 2026-11-20: the tutorial
  generators are not used; we write our own)*. **BUILT 2026-11-20 to 11-24 on
  `feat/scenery-generators` in both repos; MERGED, PUSHED AND EXPORTED 2026-11-24 (user: "go
  ahead!"; both deploy branches fast-forwarded, server `9a7c3ba`, client `074ab5b`; the zip
  `builds/ProjectDawn-alpha-074ab5b.zip`, stamped `074ab5b`, a release export, which replaces
  `a1a154e`); DEPLOYED 2026-11-25 16:08 UTC (R720 boot line `build="9a7c3ba" dev_cmds=false
  roamers=on`, terrain hash `f569ade0c331`, `obstacles=45620 prisms (30512 walk, 32976 sight),
  hash c4df3370b3ca`, nobody online at the stop, `saved=0 unsaved=0`, `ledger check
  mismatches=0`), so the zip to send is `074ab5b`; pending `scenery_models_checklist.md`**
  (session note `session_2026_11_24_scenery_generators.md`; plan
  `C:\Users\tyler\.claude\plans\cosmic-marinating-prism.md`). Python scripts in `tools/blender/`
  build Geometry Nodes generators headless in Blender 5.3, every variant one row of
  `scenery_variants.toml` (built twice, identical); `export_scenery.py` writes 83 variants to
  `assets/models/scenery/<kind>/` as a `.glb` and a `.solids.json` each: pine and broadleaf,
  dark and dead trees with one-piece twisted trunks (six each), twelve boulders, eight bushes,
  eight scrub, six beast-bone piles (horns, antlers), sixteen humanoid skeletons (one per race
  at its height, each posed), nine grass tufts. `ZoneFlora` draws them (`SceneryModels` loads
  them): the variant from a hash of the spot, at most three per 400 m cell, the regular pine
  variants 1 to 3 and the tall pine 4 to 6 (user), about one tree in 40 colossal (1.5 to 2.0),
  far stand-ins fitted per variant; skeletons among the bone fields, round the four undead camps
  and beside the roads (user). The bake: trees each trunk piece alone plus a sight-only crown
  (the old merge would have let a small dark tree's whole canopy stop a body), bones and
  skeletons every piece alone (user: a body steps over the low ones). `ZoneGrass` grows grass
  round the camera from per-square dice (the same on every client), up to 0.6 tufts a square
  metre, thin under the woods, dry on the steppe and as the hills climb, none on roads, the town,
  fields or camp middles, faded out by 60 m (user: adjust after seeing it). 16,554 things in
  1,021 batches; 45,620 prisms (hash `c4df3370b3ca`, was `f97d25964ce4`); `check_zone_scenery.gd`
  gained VARIANTS and GRASS; 21 checks, 481 unit and 201 world tests green; about 1 ms a frame
  on the dev machine in the densest spots. Not built: hand-placed poses (a skeleton against a
  wall), ferns and mushrooms, textures (UVs are laid out for them).
- [ ] **Character animation: the Gnome's clips, and a pose relay so everyone sees them** *(user,
  2026-12-01: "Want to try your hand at animating the gnome model?"; ten passes of notes on a
  run cycle; then on 2026-12-02 "Go on first slice", "Ok for the script to be the source. We
  can adjust and tune as we go", and the rule: "Players should see each other's characters
  emoting correctly. Sitting when sitting, running when running, fishing hole fishing etc.")*.
  **Slice 1 (idle, and two gaits: a jog and a long-stride run) BUILT 2026-12-02 on
  `feat/gnome-animation` (client worktree `F:\Projects\Project_Dawn-anim`, commits `255fcb5`,
  `53855ce` and `840265e`, local, not pushed, nothing merged or exported; the run's video
  approved 2026-12-02, "Looking great", after its head turn was cut to 2 degrees), pending the user's eye in
  the editor and `gnome_animation_checklist.md` (21 rows, on the branch)** (session note
  `session_2026_12_02_gnome_animation.md`). **Handed to an Opus session on the user's word
  ("this will be passed to an opus session"): `docs/design/handoff_gnome_animation_2026_12_02.md`
  has the state, the pipeline, the rig's traps, how the user gives notes and what is next.**
  Client only: no
  server change, nothing on the wire. **What exists:** the game's `gnome.glb` was a still mesh
  exported the day before the user rigged it; it is now built by script from the Gnome's
  Rigify rig. `tools/blender/build_gnome_anims.py` opens the user's `gnome.blend` (never saves
  it; its hash is the same before and after), keys the clips of `tools/blender/gnome_clips.py`
  in memory, checks them, and writes the body skinned to its 35 deform bones with one
  animation per clip (398 KB, 1,666 triangles; byte-identical from run to run) and
  `gnome_anim.tres` beside it: which clips loop, how fast each gait covers ground and from
  what speed it is used, and where the soles are, so no number is copied into the game's code
  by hand. `--blend` also writes
  `gnome_anim.blend` beside the user's file, a copy with the clips in it to open and look at.
  The **jog** is the cycle tuned with the user (feet under the hips, the head nodding as each
  foot lands, a real arm swing, a longer stride, the foot folding at the toe joint to push
  off, the front leg kicked out as the user drew it and landing on its heel, the knees
  tracking straight ahead); it covers 1.27 m a cycle, which at the game's 5 m/s is eight
  steps a second on a 0.32 m leg. **The long-stride run, the same day** (user, on seeing
  that at full speed: "i think we could double the stride length, maybe adding a slide while
  both feet are off of the ground. Also the hand movement is excessive at full speed."): the
  same footfall and push with a foot on the ground a sixth of the cycle (the jog: a third),
  so 2.53 m a cycle and about four steps a second at 5 m/s; the body leaves the ground
  between steps and glides, front leg out in the user's drawn pose and back leg trailing,
  rising as a thrown thing does with the feet rising with it; the arms swing about two
  thirds as far and the hands trail less. First version; the user has its video and has not
  answered. The **idle** is a first version too (one breath a loop, the weight drifting from
  foot to foot, the head wandering), with no notes yet. `RaceModel` hands the notes to a new
  `RaceAnimator`, which plays `idle` or the gait that suits how fast the body it rides is
  moving (the run from 3.7 m/s, given up again under 3.4; the jog below) and paces it to the
  ground, carrying the step over when one gait takes over from the other; it reads movement
  only, so `player.gd` and `remote_player.gd` are untouched and both animate, and the branch
  merges clean with the swimming branches. **Checks:** the build refuses to export a clip with a leg stretched past
  its length, a planted foot off the ground or under it, a knee off the hip-to-foot line, an
  arm in the body, or a loop whose end misses its start (each was a real fault met while
  tuning the run); `tools/probe_race_animator.gd` (30 checks: the clips, their lengths and
  loops against the notes, soles on the ground, facing, the right clip and rate for the
  body's speed, no flicker between the gaits at one speed, the step carried over, a teleport
  not read as a sprint); `tools/shot_race_model.gd` pictures a model animating in the engine;
  `preview_gnome_anims.py` renders a gait at the game's speed (the first run was approved at
  its own rate and looked frantic at 5 m/s) and prints the table a gait is tuned from; all 22
  project checks pass on the branch. Reviewed
  (`/code-review`, two nits, both fixed: the export is staged and moved into place only once
  read back, and `run_rate` guards a clip with no ground speed). **Exploit lens:** cosmetic;
  the animator reads the body's position and feeds nothing back, so no clip can move a body,
  and nothing new is sent or trusted. **Flagged, the user's to judge in the editor:** how
  the long-stride run and its arms read at 5 m/s (time in the air, the glide, the arm
  swing); under about 1.4 m/s the feet slide (a walk clip is what is missing); a dead Gnome
  lies down and keeps breathing,
  a seated one stands, and casting, swinging and jumping play no clip yet; strafing and
  backing up play the forward gait; the hands have no finger bones and stay open; the
  exporter still warns of more than four bone influences on some vertices (the four heaviest
  are kept); every other race is still a capsule. **Next, slice 2:** jump, sit, death, cast
  and a melee swing, each tuned with the user as the run was. Jump, cast, swing and death
  need no wire change (peers already receive `PlayerJumped`, `CastStart` / `CastComplete` /
  `CastFail`, `Hit` / `Miss` with the attacker's id, and `EntityDied`). **The pose relay
  is BUILT (2026-12-09, on `feat/swimming-air`, riding PD_W0033; the Water and swimming
  entry has it):** other players are told standing, crouching, sitting, lying, swimming or
  flying, and a race's clips take over in `RemotePlayer._draw_pose` and `player.gd`'s
  `_draw_own_pose`, which draw the pose on the capsule until then.
  **The animation list (user, 2026-12-02: "Build a todo list for these animations"; order
  agreed the same day: backing up, then one-shot clips with the jump, then the walk; the jog
  stays as tuned).** Each clip is tuned with the user on its video before it counts as built:
  (1) **backing up** plays the gait in reverse (no new clip; the animator reads the direction
  of travel against the facing); (2) **one-shot clips** in `RaceAnimator` (a clip played once
  over the loop, then back), the base every clip below needs; (3) **jump** (take-off, hang,
  landing; peers already get `PlayerJumped`); (4) **walk** for under about 1.4 m/s (the feet
  slide there now). **(1) to (4) BUILT 2026-12-02 on the branch (`e201ea0`, local), the jump
  and walk videos with the user for notes:** the jump is three clips, `jump` (0.7 s, the
  flat-ground airtime), `fall` (loops if still coming down) and `land` (a crouch into the
  idle; skipped on the move); `player.gd` and `remote_player.gd` tell the animator when a jump
  starts and lands; the walk runs to 1.2 m/s, where the jog takes over. (5) **strafing**, side-step clips left and right, the gaits blended toward
  them by direction; (6) **turning on the spot**, a short shuffle while the facing turns
  standing; (7) **lean** into turns and forward on speeding up, in code; (8) **idle notes**
  and short one-off fidgets; (9) **sit and stand**, then **death** (a dead Gnome keeps
  breathing now), **cast** and a **melee swing** (sit needs the pose relay for peers);
  (10) **swimming** strokes once swimming ships (the relay again); (11) **feet on slopes**
  (each foot bent onto the ground), last.
  **The walk tuned, a bone for the toes, a softer run, and the jog DROPPED, 2026-12-04 to
  12-08 (branch tip `0fa8a52`, 21 commits on `e201ea0`, local, client only; session note
  `session_2026_12_08_gnome_walk_toes_two_gaits.md`).** The walk went through nineteen passes
  with the user (approved 12-08: "Sick! Looking good."): a 0.49 m stride at 2.4 steps a
  second at 1 m/s, the body riding over nearly straight legs, the heel landing slowly with
  the knee already giving, the rear foot pushing off with its toes flat. On a picture of the
  foot's bones the user asked for toe bones ("we need to add bones for the toes"): the build
  splits the rig's toe bone at the crease in memory (their `gnome.blend` is never saved), so
  the model has 37 joints and a push folds at the toes, not at the ball of the foot; the walk
  and the run use it. The run's landing is softened (the heel meets the ground at 35 mm a
  frame, 56 before, the leg straightest a frame before contact). Both approved again on video
  ("really good"). **Then the user dropped the jog (2026-12-08: "I like the run. lets just
  use the run and drop the jog", "we will just use the walk and the run"):** two gaits, the
  run from 2 m/s up (my number, one line in `CLIPS`; it was 3.7 with the jog below it) and
  the walk under it, so a crouched or snared character (2.5 m/s) plays the run slowed, which
  reads as slow motion; the jog as last tuned is commit `48ba102`. The probe holds the two
  gaits and the hand-over (60 checks); the checklist on the branch is rewritten for it.
  **Corrected:** three step rates given to the user were computed wrongly (the walk at 1 m/s
  is 2.4 steps a second, not 2.0). **Next:** the user's notes on the jump and the idle, then
  the list above from (5), strafing.
  **The jump's first two notes, 2026-12-08 (branch tip `60222d8`, local, client only; the
  session note's section 8).** The take-off folds at the toe crease (user: "a great place
  to start"), and a standing jump is wound up first (user: "In order to build the energy to
  jump he will have to bend his knees. he is currently springing into the air without
  preloading energy."): a `windup` clip of 0.2 s on the ground (three frames down into a
  crouch with the arms going back, three springing up onto the toes), the body leaving the
  ground as it ends; other players see the same crouch before the hop. A jump on the move
  has no wind-up. My numbers, the user's to change: the 0.2 s, the depth of the crouch.
  Probe 71 checks. **Third note, the same day (`95e18d0`):** the jump is not a mirror (user:
  "lift one arm infront and one arm lifts behind", the legs "moving in slightly opposit
  directs"): the left arm lifts in front, the right behind, the right knee leads and the
  left leg trails, most at the top. **Fourth note, the same day (`696f68d`):** the way down
  was the way up run backwards (user: "it is played forward at the beginning and reverse
  when coming back down"); now the front arm floats on up and both arms come round to the
  sides and the front, the leading leg goes long and reaches for the ground with the
  trailing one after it, and the trunk comes upright. **Fifth note, the same day (`b73fa26`):**
  both arms lift in front and are not a mirror (user: "lets have both arms lift infront of
  the body, but not mirror eachother"): the left high and nearly straight, the right lower,
  more bent and a little later; the arm lifted behind is gone. **Sixth note, the same day
  (`0136664`):** the trunk drops lower on landing (user: "Lets have his torso drop a little
  lower on impact"): 8 cm under the stand, reached after the feet touch (5.7 cm before,
  nearly all of it at the touch); the landing clip is two frames longer. **Seventh note,
  the same day (`971972a`):** the head dips on landing (user: "give the head a little more dip
  on impact"): 10 degrees, a frame after the trunk is lowest; it rode the landing level
  before. **Eighth note, the same day (`96ba6a1`):** the arms are not a mirror as he lands
  (user: "after impact the arms appear to be tightly mirrored. can we add variation
  please"): the left is late and still up in front of him at the bottom of the crouch, the
  right drops to the side of the thigh first. **Ninth note, 2026-12-09 (`8744781`):** looser
  (user: "We could use a little more looseness in the movements to make it less rigid").
  Measured first: every limb stopped on the frame he left the ground and the frame he
  touched it (the arm at 40 degrees a frame, then 1), the hands were fixed to the forearms,
  and the head's pitch moved 2 degrees in the whole jump. Now a limb in motion leaves a
  clip's first row at speed and the jump's tables end past share 1; the forearms and hands
  follow late, as in the gaits; the chest and head have paths of their own in the air
  (chin down as he is driven up, head up at the top, looking down for the landing); the
  landing goes down the body (knees, the trunk's lean, the chest, the head) and the arms
  and head settle a little past their rest. The landing clip is 16 frames (14). **Tenth
  note, the same day (`b9cd5a8`):** a bounce, and nothing freezes (user: "hands and arms
  need a little more bounce when landing. now they just freeze in place. Lets avoid any
  piece freezing in one place for longer than 2 frames"). Measured first: against the
  chest the right upper arm moved under 3 mm a frame for six frames of the landing, and
  the trailing thigh held one angle from frame 4 of the jump to the touch. Now each arm
  drops past where it hangs, comes back up in front and settles as he does, the right
  about a frame and a half ahead of the left, the hands flicking the other way; the body
  arrives on the landing's last frame (two frames later than before); in the air each
  limb's columns turn round on different frames, the trailing leg trails back and is
  drawn up under him, and the fall pedals and circles. The rule is a build check
  (`check_alive`): a piece (head, chest, hips, each upper arm, forearm, hand, thigh, shin
  and foot) is still over a frame when neither end moves 3 mm, on the screen or against
  the chest or hips it hangs from; none may be still for more than two frames from the
  wind-up to the landing's end or in the fall; two planted holds fail it. My definition,
  the user's to change. **Eleventh note, the same day (`9257cd6`):** no swing back up
  (user: "lets remove the upward bounce in the arms. that is making it look pretty
  goofy"). The tenth note's bounce had the arms rise in front of him as he rose, the
  forearms to about level, and drop again. Now each arm drops with the impact, swings a
  little past where it hangs, comes back and settles: the right first and less far, the
  left later, further and held a little wider; neither comes forward of its rest by more
  than 2 degrees. The two-frame rule still holds. 45 build checks and the probe (71)
  pass. The user on `jump_preview_v12.mp4`: "I like this." **Then (user: "I would like
  to see the run, walk, and jump together. can you show me an MP4 of that?"):** a tool
  films the model in the engine (`tools/film_race_model.gd` and
  `tools/blender/frames_to_mp4.py`, `d981378`): one take of standing, walking, running, a
  jump on the run, slowing to a stop and a standing jump, the clips chosen and blended by
  the game's own `RaceAnimator`, side view and the game camera's view, at full speed and
  at half. `gnome_walk_run_jump_v1.mp4` (refilmed with the running leap as `v2`) is with the user, not answered (session note
  `session_2026_12_09_gnome_jump_looseness.md`).
  **Then the running jump (user: "lets build a running jump clip"), the same day
  (`16933ad`):** a jump out of the run is a leap, not the standing jump played over the
  stride. `run_jump_l` and its mirror `run_jump_r` (0.7 s): up off one foot with the other
  knee leading and bent, the leg that pushed long behind and its heel then drawn up, the
  opposite arm reaching forward and up, down on the leading foot with the run already under
  him. The clip is the run's own flight drawn out over the game's jump, beginning in the
  run's pose on the pushing foot's last frame on the ground and ending in its pose as the
  leading heel lands (the build holds both seams to the run), with the leap's own tables on
  top; no limb stops at either end and no piece is still for more than two frames.
  `RaceAnimator` plays the leap that leaves from nearer where the stride is and takes the
  run up where the leap set it down; backing up and the walk keep the standing jump; other
  players see it as the jumper does. Build 63 checks, probe 95. `gnome_run_jump_v1.mp4`
  (filmed in the engine, `--take run_jump`: off each foot, then from mid-stride): the user,
  "looking pretty cool!", no notes. My calls, not remarked on, still the user's to overrule: a leap off one foot; it leaves
  at once from wherever the stride is (waiting for a foot to push off would delay the jump
  key up to 0.13 s); the landing goes straight into the run with no extra give.
  **The idle's first note, the same day (`623320a`):** "his hips move back and forth look like he
  is hoola-hooping really slowly". Measured: the pelvis swung 26 mm side to side and tilted
  5.4 degrees once a loop, rising and falling 6 mm a quarter-loop behind, under a head that
  stayed put. The weight now stays a little over the left foot and the hips do not swing;
  the breath, the head and the arms move as before; the jump's clips are unchanged.
  **The idle's second note, the same day (`7b8fca8`):** "Can we have an occasional light weight
  shift from one foot to the other?" A second stand, `idle_r` (the mirror, the weight on the
  right foot), and a shift of weight each way (`idle_shift_r`, `idle_shift_l`): one loop of
  the stand in which the hips go 21 mm across in about a second, the trunk's lean following
  four frames behind and the head seven. `RaceAnimator` plays a stand for 3 to 6 loops (10
  to 19 s, picked afresh each time), then the shift as the loop comes round, then the other
  stand; each clip is the last one exactly where it takes over, so nothing blends. A fresh
  stand (after moving or a jump) is always the left-footed one. When he shifts is each
  client's own dice (a fidget; nothing is sent). Build seams exact, probe 118 checks, five
  planted faults each caught. My numbers, the user's to change: how often, how far.
  The user on `idle_preview_v3.mp4`: "pretty fucking cool. nice work."
  **The idle's third note, the same day (`81fa883`):** "please have the the head look around
  and the torso to softly follow". Two looks from each stand, made as the shift is (one loop
  of the stand, the stand exactly at both ends, played between loops): a long look (the head
  40 degrees to one side in half a second, a little up, on to 46, held, back) and a double
  take to the other side (a quick glance 27 degrees and down, then on to 47, back); the
  right-footed stand's two are the mirrors. The head leads; the chest takes 30% (24% in the
  double take) of its turn, starting 4 frames later with each move spread over 8 more; the
  hips take 7%; the arms hang back. `RaceAnimator` plays a look after 1 to 3 plain loops (one
  starts every 6 to 13 s), a shift of weight due on the same loop going first. He looks at
  nothing in particular, and when is each client's own dice. Build seams exact, probe 143
  checks, five more planted faults each caught. The model is 1.38 MB with its 16 clips (0.64
  before the stand's seven). The user on `idle_preview_v4.mp4`: "Looking pretty fucking cool", no notes.
  **Strafing, the list's item (5), the same day (`fa6220a`; user: "Strafing sounds good!
  go ahead."), with the user for their eye:** a body moving sideways used to play the
  forward run, its feet sliding. Four clips made from the approved run, `run_left`,
  `run_right`, `run_fwd_left` and `run_fwd_right`: the run's own pelvis and legs pointed
  the way he goes (the build holds them to a millimetre of the run's, carried round), the
  chest half way back toward where he faces and the head nearly all the way (at 90
  degrees: pelvis 90, chest 46, head 12). `RaceAnimator` reads the way the body moves in
  the body's own frame and plays the nearest, backward behind the sides (S+A is the
  forward-right run in reverse), keeping the clip in play until another is nearer by 15
  degrees and swinging from one to the next in 0.2 s with the stride carried on. The walk
  has no side clips (a slowed body still slides sideways) and a jump on the way is the
  standing jump. Nothing is sent: other players' bodies are read the same way (not looked
  at on two seats). The 16 earlier clips are byte for byte unchanged; the model is 1.60 MB.
  Probe 197 checks, seven planted faults each caught. `gnome_strafe_v1.mp4` (filmed in the
  engine, `--take strafe`: the eight ways, left straight to right, a jump on the way).
  My calls, the user's to overrule: a twisted run and not a side shuffle; how far the
  chest and head come round; the standing jump on the way.
  Still parked by the user: clips blending as the character moves. **Found:** this
  branch has conflicted with the swimming branches in `player.gd` since `e201ea0` (two
  small hunks, merged by hand; the handoff says how), where the records said it did not.
  **Turning on the spot, the list's item (6), 2026-12-10 (`6e91d11`; user: "go ahead with
  turning on the spot. Good work."):** a standing body turned by the mouse used to be
  carried round like a figure on a turntable. `turn_left` and its mirror `turn_right`
  (two steps to every 80 degrees, a down foot keyed where the ground has it) are moved on
  each drawn frame by the degrees the body actually turned, so a planted foot moves 2 to
  4 mm (a turntable carried it 9 cm) and the feet stop on the frame the body does; ten
  closing steps a side bring the feet home into the stand. The user on the films ("Looking
  pretty fucking awesome!"): no notes. **The lean, item (7), DROPPED by the user**; the
  smaller gaps (side-steps for the walk, a strafe jump) wait ("We will revisit the
  "smaller gaps" idea later."). **Then item (9), on "Go ahead with sit and stand, then
  death, then melee, then casting", BUILT the same day, each filmed in the engine and with
  the user, not answered:** sit down, a seat loop and stand up (`c613d4a`; other players
  see it once the branch meets the pose relay on `feat/swimming-air`); a death he falls
  into from a stand, a run or the seat and lies in until revived, played for other players
  in place of the stiff tip-over (`bab0a2c`); a chop for the main hand and a thrust for the
  off hand (`4b1ecb1`); a cast loop held while the spell's bar runs and a push as it goes
  off, the push alone for an instant spell (`8937b45`). Swings and casts are laid over
  whatever the legs are doing by a new `RaceOverlay` (the imported skeleton's arm roots are
  not children of the chest, so a plain blend tears the arm off a running body). Other
  players' swings are read from their physical hit, miss or evade within 6 m; their casts
  from the cast messages already sent, so their instant spells show nothing. Client only,
  nothing on the wire. Probe 392 checks; all 22 project checks pass at `8937b45`; the
  model is 2.75 MB. Session note `session_2026_12_10_gnome_turn_sit_death_swing_cast.md`
  has my calls (upper body only, no swing during a cast, a song uses the cast's hands, a
  bow plays nothing). **Next, the user's word:** their notes on the strafe, walk-run-jump
  (v2), sit, death, swing and cast films; then (10) swimming strokes and (11) feet on
  slopes.
  **Sit smoothed, a crouch, and swimming strokes, 2026-12-11 and 12-12 (branch tip
  `3fa533c`, local, client only; the deploy branch's water build merged in, `5d0222d`;
  recorded here from the branch's commits, no session note yet).** Sitting down takes 1.3 s
  and getting up 1.2 s, the poses unchanged and the worst jerk a third of what it was (user:
  "it doesnt need to be quick. i like the speed"; `b4245df`). **The crouch** (user: "Crouch
  first"): a crouched stand and a low scuttle for the crouch's 2.5 m/s, drawn for other
  players from the pose relay's crouching; the first version is kept as the **sneak** (user:
  "a good animation for sneaking... Keep this as the sneak"), unplayed until a Sneak skill
  exists, and the crouch now goes much lower (head top 0.71 m against the stand's 0.99), to
  pass under small things; the server still treats every body as 2 m tall, and the user has
  another session building the duck-under (`e4a974f`, `b4f7cfe`). **Swimming** (list item
  10): the model draws the swimming pose for the swimmer and for other players in place of
  the face-down capsule, the chin at the surface, tilted to a dive or a rise; a breaststroke
  whose pull sweeps each hand out and down along its thigh like a wing, with no breath
  (user: "Almost like a wing flapping", "Please take out the breathing"), treading water when
  still, and for backing up an elementary backstroke, the forward stroke turned over (user:
  "lets use a similar stroke to the forward swim"; `4ca98b4` to `3fa533c`). Probe about 450
  checks. **Films with the user, not answered:** swim v5 (the backstroke), and the earlier
  strafe, walk-run-jump v2, death, swing and cast films. **Next:** (11) feet on slopes, then
  flying.
  **Feet on slopes, the combat stance, the step into a blow, the hit reactions and the bow
  shot, 2026-12-12 to 12-14 (branch tip `ed1f3db`, local, client only; recorded here from the
  branch's commits, no session note yet).** Both strokes' feet held 45 degrees off the shin
  (user: "match the forward stroke's feet too"; `cad3918`, `2a43897`). **Feet on slopes**
  (list item 11): `RaceFootIK` sets each foot on its own ground, sinks the body for the lower
  one and lays a planted foot along the slope, only while he is on his feet (`cf86e79`;
  `probe_feet_on_slopes.gd`, 31 checks). **The combat stance:** a `combat` stand (knees bent,
  left foot ahead, fists up, a small bounce) while auto-attack is on, and for six seconds after
  a swing seen on another player (`f64b40b`). **The step into a blow** (user: "he should step
  forward with is back foot"): a step under each swing in the stance, the back heel peeling up
  first, the free arm thrown back, a hop back into the stance, and more swings picked at
  random (main hand: the chop, a sideways hack, a rare two-handed overhead; off hand: the
  thrust, an uppercut) (`d8f6f7c`, `5231d18`). **Hit reactions:** two light flinches and a
  hard one (a tenth of the hit points or more), laid over whatever the body does, on every hit
  the server reports on him or another player in view; none while dead or swimming, a swing or
  cast keeps the arms. Tuned on four notes (the head back as fast and up slower, the twitch
  slowed, the arms' shake smoothed into one jerk and a glide home), and in the combat stance
  he guards instead (user: "cover the face or the body"): the lead forearm up before the face,
  or elbows in and a crunch (`f5cc4ea` to `aaae692`). **The bow shot:** the body turns
  sideways, the bow arm goes out, the string is drawn to the cheek and let go 0.4 s in, then
  the hand eases down beside the face (user's second pass: "sideways, and no hand behind the
  head"); in the stance the hips and feet turn too, on the move only the upper body; a bow
  skill plays it, and another player's blow from 6 to 30 m is drawn as a shot (`9e81bc2`,
  `ed1f3db`). The shot still goes to the server at once; only the drawn arrow waits for the
  release. Probe 558 checks. **Newest films:** slope v1, combat stance v1, strike step v1,
  strike character v1, hit reaction v1 to v5, bow shot v1 and v2, swim v9.
  **The bow shot finished and a riding pose, 2026-12-14 (branch tip `ca67daf`, local, client
  only; session note `session_2026_12_14_gnome_stance_hit_bow_ride.md`).** Three more bow
  notes: the string hand comes straight back from the bow and never behind the head
  (`63bb541`, the draw arm solved frame by frame); a longer draw to beside the ear and a snap
  back at the release (`0bab3ca`); standing, the hips and legs turn 49 degrees while he aims
  (`f3c1fe2`, a `shoot_stance` body clip under the shot). The user on v5: "we will keep this
  for now. nice work." **Riding** (`e44a178`): astride a mount, `ride` (still) and `ride_move`
  (carried along, leaning in), the seat on the saddle and the knees round the mount's back, a
  build check of each; `RaceAnimator.set_riding` is wired when the player-flight branch's
  mounts meet this one (they draw the rider at the mount's origin). The user: "hahahahaha i
  love it. lets keep this here for now." The deploy branch (the Coldrun build, client 0.6.0)
  merged in (`ca67daf`); all 26 client checks and every probe pass on it (probe 577; the feet
  and pose-relay probes run without `--fixed-fps`, as `commands.md` says). **Films still
  unanswered:** strafe v1, walk-run-jump v2, death v1, swing v1, cast v1.
  **Swings, casts and death worked over with the user, 2026-12-15 and 12-16 (branch tip
  `b2580bc`, local, client only; session note
  `session_2026_12_16_gnome_swing_cast_death.md`).** **Knees bent**
  (user: "the stance look realy rigid"; `4dfd905`): a `cast_stance` loop (knees bent, right
  foot back and turned out, leaning into the spell) from a cast's start until a moment after it
  goes off or breaks, and a swing with auto-attack off takes up the combat stance for a moment,
  as a bow shot does. **More bounce and a looser release** (`b4d4404`): the combat stance
  bounces 12 mm (6), the cast stance 13; the release never locks the elbows and the arms drop
  past their hang and settle. **The free hand keeps its guard** (user: "they always drop their
  other hand, that is a lapse in guard"; `6a447ef`): in all four swings the arm that does not
  strike stays at the stance's guard, dipping a little at the blow. **The limp collapse**
  (user: "The fall is too stiff... he has control"; `6ebcfc3`, `79e2dda`, `961a95f`):
  `death_fwd` for a death on his feet, the knees buckling, a pitch forward onto the chest with
  nothing catching him, the arms falling after, a small bounce, the toes relaxed; the seated
  death keeps `death`. Approved by the user on 12-16. **The cast's release, five passes**
  (`961a95f`, `69ba46f`, `9868d04`, `6c102cd`, `b2580bc`): a fan, thumbs together and fingers
  pointing out, thrown open at chest height (his arms cannot bring the thumbs together lower),
  pushed out as a controlled push over about half a second, the hands about 10 cm either side of his
  middle; the hands rise into place over 0.4 s (`RaceAnimator.CAST_RISE`; a tenth of a second
  before) and the push takes over from the casting loop over 0.3 s (`CAST_HANDOVER`) with the
  loop played on while it gives way, so nothing snaps; any overlay crosses over the same way;
  then the hands turned 10 degrees within the palm (user: "rotate the hands 10 degrees to make
  them point more up, and keep the palms facing forward"; `hand_tilt`), the fingers about 33
  degrees above level (23), the palms still ahead. The user on v8: "Fine for now. Good work."
  `probe_race_animator` (592 checks), `probe_feet_on_slopes` and `probe_pose_relay` pass at
  `b2580bc`. **Newest films:** cast v8, strike v3, death v4.
  **MERGED INTO THE CLIENT DEPLOY BRANCH 2026-12-16 (user, told the plan had it in the January 5
  zip: "merge it into the deploy branch"), pushed, not exported; pending the next zip and the
  playtest.** The deploy branch was merged into `feat/gnome-animation` first (`9b66d03`: the
  coast, the new water ripples, records; no conflicts, and nothing it brought touches the five
  game files the animation changes), then the client deploy branch fast-forwarded to it (client
  `74e1930`). Client only: no server change, nothing on the wire, no minimum client raise, so the
  `13d83f0` and `25ada02` zips still log in and draw a Gnome unanimated. On the merged pair,
  in the worktree and again in the main checkout: all 26 client checks against the deploy server
  (`30c4783`) and all 44 probes (the animation probe's 592 checks at `--fixed-fps 60`). Any zip
  exported from now carries it. What a player notices beyond the look: a Gnome standing still
  leaves the ground 0.2 s after the jump key (the wind-up; on the move it jumps at once), and a
  Gnome's arrow is drawn flying from the bow's release, 0.4 s after the shot goes to the server.
  `gnome_animation_checklist.md` (159 open rows) is on the deploy branch now, unrun and not yet
  in the plan; the master sheet's F5 rows play with it. Not in it: every other race is still a
  capsule; the riding pose waited on `feat/player-flight` and has been wired since the vehicles
  shipped (`player.gd` and `remote_player.gd` call `RaceAnimator.set_riding`; checked 2026-12-29); flying
  has no clip; three films wait on notes (strafe v1, walk-run-jump v2, strike v3).
- [ ] **Player portrait** in HUD *(slugify + slot landed; art pending)*; **Map / minimap**
- [x] **`/loc` command** — **DONE + playtested 2026-10-09** (`loc_command_checklist.md`, all five rows
  PASS on the 10-05 build: matches Sister Maelis's position, the four facings, `/sense`, works
  while dead, NPC directions read true). What exists is in systems_overview → UI / HUD. **One
  change from the sitting, BUILT same day, rides the next export:** `/loc` prints coordinates
  only (user: "should only show coordinates, not direction facing. that's what Sense heading
  is for"); `SenseHeading.exact_facing` is removed. *(Original entry:)* *(designed 2026-09-25, `docs/design/location_command.md`)*.
  **BUILT 2026-09-27, pending playtest** (client-only, rides the next export;
  `loc_command_checklist.md`). Prints `x, y, z` to one decimal (paste-ready for the toml
  authoring files) plus an exact facing, free for everyone, working while dead; `/sense`
  keeps the skill's fuzzy roll. **The compass is SETTLED (user, 2026-09-27): +Z is north,
  +X is east** — the camp labels and quest dialogue stand, and `sense_heading.gd`'s ring
  flipped to match (the audit found the content already consistent; sense_heading was the
  only -Z-north code). GM drift extra deliberately not in v1. `commands.md` updated.
- [x] **Hotbar + socials bleed between characters** *(found 2026-08-26 during the active-skill
  playtest: skills placed on the Warrior's hotbar appeared on the Monk's; **BUILT 2026-08-26,
  pending playtest** — `hotbar_per_character_checklist.md`, needs a re-export)*. `SocialHotkeys`
  persisted every bank, slot and the macro library to a single global
  `user://social_hotkeys.json`, loaded once at process start — every character on a machine
  shared one hotbar state, though the Track 16.2 header claimed "per-character". The audit
  found **`SpellBar` had the same disease** (`user://spell_bar.json`), so the memorized spell
  bar bled too; `Memorize` itself persists nothing (its state lives in SpellBar).
  **Built as:** both stores keyed by server char_id (`social_hotkeys_c<id>.json` /
  `spell_bar_c<id>.json`), reloaded on `Net.app_connected` (fires on every path into the
  world), with the previous character's pending debounced save flushed BEFORE the swap so the
  timer can't write one character's bars into another's file. Each character's first login
  seeds from the legacy global file so nobody's existing bars vanish (one visible echo of the
  old shared layout per character, then permanent divergence); the legacy file is never
  written again in launcher mode and remains the Test Room's store. SpellBar's reload runs
  before the lobby's `apply_character` handler in the same emission, so the existing
  `spells_changed` prune clears any seeded spell the class can't use. Headless proof ran green:
  two simulated characters, isolation + persistence + legacy files untouched.
  **DONE + playtested 2026-08-27** (all rows pass: isolation both directions across
  Warrior/Monk, memorized bar per-character on Chumby, macro library isolated Funk to Zoltan,
  pickup-and-place + bank switching intact). The "PATK" macro that appeared on every character
  was legacy user data riding the seed, not a code default — removed from the legacy file and
  all seven per-character files at user request, same day.
- [x] **Bank Items-tab: a deposited item renders as an empty slot** — **DONE + playtested
  2026-08-17** (client `8ad7f39`, all 11 rows of `bank_vault_display_checklist.md` pass, including
  the relog row that proves nothing was ever lost). What exists is in systems_overview → Banker
  NPC. **It was never a refresh bug**, despite this entry previously being titled "does not
  live-refresh on deposit" — the repaint ran every time and drew nothing, because a vault cell had
  only an icon and a count label, `ItemData.icon` is null for all 172 items, and the count label is
  blank for a stack of 1. Fixed with the name-label fallback `inventory_window.gd` already had,
  which is why bags never showed it. Highest *perceived* severity on the friends-build list, and
  the whole of it was one absent `Label`.
- [x] **Bags open on left-click instead of right-click** — **DONE + playtested 2026-08-18**
  (client `c3ef9f4`, all 14 rows of `bag_click_grammar_checklist.md` pass). What exists is in
  systems_overview → Inventory. **Not stale pre-grammar bag items**, which was the standing guess:
  `_on_cell_input` called `_toggle_bag()` from the **left**-click path as well as the right-click
  one, so both buttons opened a bag and a bag could never be picked up at all. Left-click now
  lifts, per `inventory_interaction_grammar.md` §3. Bags becoming movable reached two previously
  unreachable cases, both handled: the client mirrors the server's non-empty-bag refusal up front,
  and orphaned bag windows (keyed by base slot index) are closed on refresh. The playtest also
  removed the static slot-count badge from bag cells at the user's request.
- [x] **Inventory desyncs from the server and cannot recover until relog** — **DONE + playtested
  2026-08-20** (server `4f86796` + client `2310e8b`; 19 of 20 rows of
  `inventory_desync_checklist.md`, the only gap being offline Test Room Stack All). What exists is
  in systems_overview → Inventory. Presented as items sticking to the cursor or **appearing to
  vanish**; no item was ever lost, but it read exactly like loss.
  **Three faults, found in two rounds.** (1) The server logged a rejected `MoveItem` and sent the
  client nothing, so a wrong client never learned it was wrong; it now answers with the true
  contents of both named slots. (2) The client silently discarded `bag_<i>` deltas it thought it
  had no home for, trusting a "next snapshot" that only happens at enter-world; it now makes room,
  applies them, and warns. (3) **The origin, found by the tester:** `Stack All` rewrote the whole
  inventory **locally** and told the server nothing, so one click turned the client's view into
  fiction. It now asks the server to perform each merge, and is merge-only (it used to relocate via
  `_first_free_slot()`, which scans base before bags and so emptied bags into the main window).
  **Proof in the log:** Stack All fires six `MoveItem applied` inside one millisecond, and the
  following seven minutes of heavy dragging produce **zero** rejections, where the same activity
  before the fix refused one slot six-plus times in a row until a relog.
  The test `move_item_empty_source_drops_silently` had **asserted the bug as the contract**;
  rewritten as `move_item_empty_source_corrects_client`.
- [x] **Confirm what can become `hud.gd::_tracked_target`.** Two `is_connected()` calls in
  `_show_self_target()` (`hud.gd:821`, `:823`) check `hp_changed` and `died` **without** a
  `has_signal()` guard. That is safe only while `_tracked_target` is restricted to
  `RemotePlayer` / `RemoteEnemy` / `RemotePet`, all of which declare both. But
  `scripts/corpse_body.gd` declares **no** signals and `scripts/loot_bag.gd` declares only
  `items_changed`, so if a corpse or loot bag can reach that variable, targeting one and
  pressing F1 logs `Nonexistent signal` twice. Surfaced 2026-08-10 while fixing the same class
  of bug on the `mp_changed` / `stamina_changed` lines a few lines below, which **were**
  firing (targeting an enemy then switching away). Left unfixed deliberately: adding guards
  speculatively would be changing working code on a hunch. Check `Targeting` /
  `Combat.set_target` for whether corpses reach the HUD target frame; guard both lines if they
  can. **Resolved in code 2026-08-28:** slice 1.5 made loot bags real targets (left-click a
  kill corpse), so the precondition flipped and the `has_signal` guards went in on all three
  unguarded lines. **Ticked 2026-09-09 on `cursor_slice15_checklist.md` §4's F1-retarget row:
  corpse targeted, F1 self-target, retarget — console clean.**

### Items / economy
> New section 2026-09-29 (the crack audit): economy and itemization items used to sit in
> memory notes and design docs with no To-Do home. Runtime inventory mechanics stay under
> Multiplayer / networking; what an item IS lives here.
- [x] **The starting kit** — **DONE + playtested 2026-11-03** (`pre_door_check_checklist.md`
  §2, every row passing on a new Gnome Shadow Knight: born wearing the sword, shirt and pants,
  `NO DROP` in each tooltip, the sale, the drag onto the world and the shared vault refused, the
  own vault in and out, the kit back on from the corpse after a death; the trade and destroy
  rows are covered by the integration test. What exists is in systems_overview, Items, "The
  starting kit and NO DROP".) *(Original entry:)* *(user, 2026-11-03: every character starts equipped with a Ragged
  Shirt, Ragged Pants and one class Trainee's weapon, NO DROP and worth 0, so the
  make-sell-trade-delete loop pays nothing)*. **BUILT 2026-11-03, pending the redeploy, the
  export and the pre-door check** (server `f06e88e`, client `12d4e5c`, on the deploy branches; `pre_door_check_checklist.md` §2).
  Seven items on both sides (`data/items.toml`, `data/loot/items/{ragged_*,trainees_*}.tres`),
  each a step under the cheapest shop weapon of its kind: sword (Warrior, Paladin, Shadow
  Knight, Bard, Ranger, Witch Hunter), knife (Rogue, Blood Mage), club (Cleric, Monk, Druid),
  one-handed piercing spear (Shaman, Beast Master), two-handed staff (Magician, Wizard,
  Sorcerer, Necromancer, Enchanter). The five pure casters gain 2H Blunt at 75, their 1H Blunt
  cap, as P99 gives them (user: "give them 2h blunt"); every 2H blunt staff is now theirs to
  wield, the Carved Staff included. `db::create_character` writes the kit worn (main hand,
  chest, legs) and its `starter` ledger rows in the character's own transaction. The kit
  weighs 3.5 at most, so no race and class is born encumbered (a Fae caster carries 5.0).
  Existing characters get no kit (the no-fix rule for older characters). Server-side NO DROP
  refusals as in the flag's entry; the client refuses first with the same line. Tests: unit
  (every class can wear its kit, nobody is born encumbered, the user's table), integration (born
  dressed; sale, drop, trade and shared vault refused with nothing moved; own vault and destroy
  allowed; the kit back off its owner's corpse; the ledger balanced throughout), the persistence
  test rewritten for the kit, `tools/probe_no_drop.gd`. Older tests keep their bare characters
  (the harness strips the kit). **Flagged:** a Monk wearing the club swings one stream, not its
  two bare fists (the off-hand punch needs both hands empty); unequip it to fight hand to hand.
  **DEPLOYED 2026-11-03 17:21 UTC** (R720 boot line `build="f06e88e" dev_cmds=false`, nobody
  online at the stop, `saved=0 unsaved=0`, `ledger check mismatches=0`); the friends' zip is
  `builds/ProjectDawn-alpha-c37bebd.zip` (since `c37bebd`, the username hint; it replaced `de600ba`).
- [ ] **Banker exchange fee bands** *(systems_overview "Still open: exchange fee bands";
  `handoff_banker_npc.md`: the plumbing is in place so a rate is a one-line change, currency.md's
  bands (2-5% up, 0-1% down) come "in a later pass as named constants"; audit 2026-09-29)*.
  The MVP exchanges at 0%. A design call on the bands, then the constants; the Citizen class's
  field exchange is the intended premium alternative.
- [ ] **Fae gear line** *(user direction 2026-06-12: Fae get their own clothing/gear category,
  far smaller and lighter than even gnomes; the item-weight proposal's "Findings out of scope";
  audit 2026-09-29)*. Design work, not a patch: its own weights and stock, and it is what makes
  the Fae carry-capacity problem (Character creation follow-ups, above) go away.
- [ ] **Gem sockets / augments** *(Track 13 deferred 2026-05-19; `ItemData.gem_slots` exists and
  is unused; audit 2026-09-29)*. Needs an item-identity decision first (server_design open
  question 1: unique runtime items as UUID rows vs JSON snapshots), since a socketed item is
  no longer its registry entry.
- [ ] **Itemization oddities from the weight pass** *(`item_weight_proposal.md` §Findings;
  audit 2026-09-29)*: Damaged Wolf Pelt stacks to 20 (12.0 weight) while Fresh/Pristine stack
  to 5, so the junk pelt is the heaviest to hoard; Adamantite Ore's full stack (120.0) exceeds
  every carry cap (harmless fiction, the carry limit binds first); the Brown Steed Whistle's
  0.5 weight wants one description clause. Content-pass fodder, not bugs.

### Tradeskill depth
> **2026-12-29 audit:** the plan for server-side tradeskills that the schedule placed in the week of
> December 21 was never written, though the after-the-door list spoke of it as done. It is planned again
> for the week of January 4 (`docs/schedule_detail.toml`, row b3).
- [ ] **Tradeskill content gaps** *(`docs/concepts/items/equipment.md`, `items/README.md`, and
  `docs/concepts/tradeskills/todo_list.md`, the tradeskill sub-list that lives outside this
  To-Do; audit 2026-09-29)*. Plate armor, bow/crossbow, and necklace recipes are not in
  `recipe_definitions.gd`; several raw materials are blocked on mobs (spiders and bats now
  exist in phase 4, so spider venom/silk and bat blood can unblock), on elementals (not
  designed), and on Farming (not implemented). Content, sequenced behind the server build below.
- [ ] **Server-authoritative tradeskills** — mining/crafting/skinning currently refuse online
  (guarded 2026-08-24 after the phantom-item finding); building them for real means the
  CompleteQuest pattern (client sends intent, grants nothing optimistically, server owns the
  roll/ingredients/skill-ups + persists skill levels, which currently reset every launch) plus
  server-side node state. Pairs naturally with the NPC proximity-gate table, since nodes need
  server positions too.
  **2026-09-22 (user, first lap of the new world): the five crafting stations and three ore
  veins are REMOVED from `world.tscn` "for the time being"** — the Forge sat one meter from
  Hadrik and blocked him, and all eight have been dead furniture since the online guards.
  Git holds them (commit removing: see session 09-22); re-place them WITH npcs.toml-style
  server positions when this item is built.
- [ ] **Consumables system** (food/drink regen loop, fermentation, ritual components).
  **Ask 2026-10-07 (user):** a consumable's cooldown should equal its effect's length, so
  drinking a second Water Flask while the first still works is refused rather than wasted
  (Water Flask: 180 s). Confirmed in play that stacking flasks does not stack the regen.
  Belongs with the server-side consumables pass; consumable effects are client-side today.
  **Traced and stopgapped 2026-10-12** (server `a9219b9`, pending redeploy;
  `dead_relogin_and_resend_checklist.md` §3): the server DID refuse a second drink while one
  ran, but the mana-only leg of the drink buff is named `Drink MP: X` and the check looked
  only for `Drink: X`, so a Water Flask (mana only) was taken again. Both names are checked
  now. **Superseded in shape by the EQ food and water design above**, where eating by hand
  when full is refused with EQ's own line and nothing is ever "wasted" by stacking.
- [ ] **Bookbinding / player-authored lore**
- [ ] **Clockwork Engineering prestige** (Tinkering 150+ for Gnomes/Kobolds)

### Audio & tech debt
- [ ] **Sound system** — combat/spell/ambient/music. **DECIDED 2026-10-05 (user): the friends
  build ships silent**; there is no time to source audio by 2026-11-08. This answers the
  schedule's one standing open question (§4); the schedule files get the note with the spell
  batch's first step.
- [ ] **EQ-style food/water gating** — food/water should gate base HP/MP regen (no food =
  no regen) instead of stacking as additive buffs; passive consumption from inventory,
  no buff-bar entry. **DIRECTION CONFIRMED 2026-10-12 (user): "Our food and water system
  needs to work like EQ. Instead of like quick consumables." DESIGNED 2026-10-12:
  `docs/design/food_and_water.md`** (EQ's rules from the Project 1999 wiki and forums and
  EQEmulator: hunger and thirst counters, the first food in slot order eaten by itself when
  the counter empties, sizes in 144 s units, stages with "You are hungry." and the explode
  line, no HP or mana regen when out, nobody dies of it; the design, an eight-point exploit
  ledger, three slices). **Six decisions wait on the user (§7)**: the scale (a Bread Loaf as a
  20-minute meal, a 2-hour cap), what stops when famished, race timing, the hand-eat rules,
  Summon Food/Drink for Mag/Cle/Dru, the HUD form. Slice 1 needs one protocol bump
  (`HungerUpdate`), so it rides a bump day. Supersedes the buff model in
  `docs/concepts/tradeskills/consumables.md` "The Regen Loop".
  **ALL SIX DECIDED 2026-10-13 (user), recorded in §7:** EQ's own pace (a Bread Loaf is a
  48-minute meal, a Water Flask a 36-minute drink, the cap 4 hours); no food stops HP regen,
  no water stops mana regen, either stops stamina; the drain is per race (Human 1.0,
  Halfling 2.0 from the sources, the rest 1.0 with Ogre/Troll 1.5 and Fae 0.75 as our own
  flagged calls); hand-eating by EQ's rules exactly; **Summon Food/Drink corrected on the
  user's challenge** (one item per cast; Magician 1, Cleric and Shaman in the single digits,
  Druid 10 to 14; stacks only from Magician 21/22 and Cleric 29/33) for slice 2; the bars in
  their own small window (two icons beside a progress bar), planned as a note before the
  client half is built. Build-ready: slice 1 is the server half plus the chat lines, aimed
  at the Oct 22 bump day.
  **Slice 1 BUILT 2026-10-13, pending review, merge and playtest** (server
  `feat/food-and-water` `40d9f03`, client `7728793`; `food_and_water_checklist.md`, 20
  rows; no wire change, so it needs the redeploy and the export but no bump). What exists:
  `world/hunger.rs` (the counters in seconds of fullness, EQ's 144 s unit, a 4-hour cap,
  the per-race drain, the three stages told once each, the first-in-slot-order search,
  `feed`), migration `0013_hunger.sql` (every existing character full), persistence with
  the resource checkpoint and the reap, the drain and auto-eat at the regen step for the
  living in the world (the dead and the lobby do not drain; a famished character eats the
  tick it runs out, fans the delta and is told "You eat a Bread Loaf."), the regen gate
  (`regen::natural_regen_allowed`: food for HP, water for mana, both for stamina), the
  UseConsumable arm under EQ's hand-eat rules (refused when full with the explode line,
  half size when early), the food and drink buffs deleted. Bread Loaf 2880 s, Water Flask
  2160 s on both sides (the item lockstep check is green). Tests: unit (drain by race, the
  immune Revenant, the stage lines, the cap, slot order through bags and past a held bag)
  and integration (base slot before pouch and regen back, out of food means no HP regen
  while the dead do not drain, the full refusal and the halved hand-eat).
  **Reviewed 2026-10-13** (session note §3): a forged `race: "Revenant"` at creation was
  starvation-immune for life (the transformation's stat block was reachable;
  `create_character` validated only the name), closed by `char_data::CREATION_RACES` and
  `PLAYABLE_CLASSES` refusing anything off the creation lists, with the immunity no longer
  keyed on the race; meditate skill-ups gated on water; the eat runs before the stage
  lines; a famished login is told its stage; the server narrates a hand-eat and the client
  stopped (`6b63ffe`). Accepted residual: one loaf per character per crash between the
  resource and store writes. Merge into the deploy branch next, then the Oct 22 redeploy.
  **Slice 1 DEPLOYED 2026-10-13** (server `f58b796` on the R720, migration `0013` applied;
  client exported from `25eefb1`), so `food_and_water_checklist.md` is runnable now.
  **The hunger window DECIDED and BUILT 2026-10-13, pending the Oct 22 bump** (design §8 with
  the user's five answers: below the character bar, never hidden, bars tick between sends, EQ's
  eating emote for the room, glyphs for now; built on `feat/hunger-window`, server `993c82d`,
  client `c7c53b3`, branched from `feat/trade-window` so it rides the same `PD_W0028`; **MERGED
  into `feat/trade-window` 2026-10-13** by the trade session (a fast-forward, both repos), so it
  rides the Oct 22 bump; `hunger_window_checklist.md`, 18 rows, on that branch). A
  `HungerUpdate` to the owner only (entering, any eat or drink, a stage change, death and
  respawn, once a minute) carrying the counters and the drain rate; the panel under `$Panel`,
  hidden until the first update; a full bar flashes on a hand-eat the server will refuse; EQ's
  `Chomp, chomp, chomp... X takes a bite from a Y.` (EQEmu's `EATING_MESSAGE`) to everyone
  within say range, never the eater. Tests: an integration test with a watcher beside a
  starving Halfling (the update carries the meal and the 2.0 rate, the watcher hears the emote
  and never the eater's counters); a headless panel probe, 17 checks.
  **Slice 2, Summon Food and Summon Drink, BUILT 2026-10-15, pending the redeploy, the export and
  the playtest** (server `4577350`, client `ec4fff2`; `summon_food_checklist.md`, 15 rows; both sides
  move together: an old client knows neither the spell nor the item). **The user's numbers
  (2026-10-15, from Monsters and Memories): "conjure 1 to 4 slices of bread / flasks of water,
  scaling by level."** Built as a new `SUMMON_ITEM` target type: the spell's `summon_item` goes
  into the caster's bags through the real placer, `summon_count` of them (one at the level the
  class learns the spell, one more per `SUMMON_LEVELS_PER_EXTRA` = 10 levels, capped at
  `summon_max` = 4; the step is a knob, M&M does not publish theirs), with "You conjure X xN."
  and the inventory deltas; the pre-flight refuses "Your bags are full." before the mana comes
  off (the placer's own `can_accept`). The design's per-class levels (Summon Drink: Magician 1,
  Shaman 2, Cleric 3, Druid 10; Summon Food: Magician 1, Cleric 9, Shaman 9, Druid 14) are
  honoured by a new `class_min_levels` table on a spell (the cast gate's level check and the
  client's spell book both read `required_level(class)`, `min_level` for a class absent from
  it); the lockstep check learned inline tables and dictionaries for it. Two new items on both
  sides, Conjured Bread (a 48-minute meal) and Conjured Water (a 36-minute drink), with no
  vendor value, so the existing SellItem rule refuses them (no coin faucet from free food); the
  item lockstep check is green with 174 on each side. 10 mana, 4 s cast, no cooldown of its
  own. **Flagged, not built:** EQ landed summoned items on the cursor (ours go to the bags), and
  EQ's were NO RENT and vanished on logout (ours persist; a no-rent flag is the open "no-drop /
  no-trade item flag" item). Tests: a unit test on the count and the per-class levels; an
  integration test where a Magician 1 conjures one bread and is told, and a Magician 35
  conjures four water; a headless probe of the client's data and the two item resources.
  **DECIDED 2026-10-19 (user): +1 item per level after the class learns the spell, cap 10**
  (was +1 per ten levels, cap 4): a Magician conjures 10 per cast from level 10. Safe because
  conjured food cannot be sold and becomes NO RENT (the no-drop flag item).
  **BUILT 2026-10-19** (`feat/server-speed`, server `f7c0d05`, client `d0d4c4d`;
  `summon_food_checklist.md` updated on that branch).
  **Server half DEPLOYED 2026-10-19** (R720 boot line `build="33c7e28" dev_cmds=false`, no
  migration); the spells stay unreachable until the Oct 22 export, since the 10-13
  client knows neither the spells nor the items.
- [ ] **Exporter drift** *(the "Known drift" note names `tools/export_spells.gd` as stale; the
  2026-07-10 session flagged the `items.toml` exporter emitting `weapon_delay` /
  `proc_damage_type` on every item plus a stale `arrow_bundle`; audit 2026-09-29)*. Both
  generators are the intended lockstep tools for the two client/server data pairs and neither
  is trusted; one regen-and-diff pass each, then keep them honest.
  **Spells half answered a different way, 2026-10-05:** `tools/check_spell_lockstep.gd` is a
  read-only CHECK (drift, server-only, client-only; exit 1 on drift) that reads the client's
  real `SpellDefinitions.ALL`, so the two files can be verified without trusting or running
  the stale exporter. It found the files in step. The exporter itself is still stale, and the
  items pair (`items.toml` vs the `.tres` files) has no check yet; the same shape would do.
  **Items half answered the same way, 2026-10-12:** `tools/check_item_lockstep.gd` compares all 172
  `.tres` items with `items.toml` through `export_items.gd`'s own field map and the server's serde
  defaults (proc fields compared only on items that proc). First run: one drift, the Arrow
  Bundle's stack (200 on the server, 20 in the `.tres`), fixed in the TOML the same day (server
  `93f5360`); the exporter itself stays stale and unrun. Both checks are in `commands.md`.
- [x] **Docs debt** *(audit 2026-09-29; DONE 2026-11-13, the last part a user decision)*: `server/README.md` is "badly stale" (still claims the
  world sim is unbuilt, per `deployment_linux.md`); `server/docs/flaky_integration_tests.md`
  still describes the flaky trio the 09-16 fix retired; `docs/concepts/passive_skills/*` says
  casting passives are "not yet implemented" while `CastingSkills` has shipped for months;
  `docs/deployment/` remains untracked by decision and CLAUDE.md links it as canonical (decide
  one way). Small, but each is a trap for the next reader.
  **Checked 2026-10-12:** three of the four are closed. `server/README.md` was rewritten on 10-08 (`c6fccd1`, no unbuilt-world claim remains); `flaky_integration_tests.md` has carried a RESOLVED header since 10-01 with no known-flaky test; `casting_passive.md` now says the system is implemented and where (client `CastingSkills`, server `world/skills.rs`). The `weapons_passive.md` line is about Parry and Riposte, which really are unbuilt. **Closed 2026-11-13 (user): `docs/deployment/` is tracked.** The four runbooks are committed (placeholders only, checked); `test_accounts.md`, a temporary credential, is deleted and its name kept in `.gitignore`; the password it held is in the private repo's history since `0beb8e2` (the 11-02 sweep), so the `spelltest` account wants a `reset_password` or a ban on the host. The entry's last open part; ticked on the edit, as doc lines are.
- [x] **The cast arms duplicate the pre-flight** — **DONE 2026-10-14, ticked on the suites**
  (server `c377a66` on the deploy branch; server-only, no wire change, no behaviour change, so no
  checklist: a refactor with no playtest surface, and a test suite is its own checklist, the
  flaky-trio precedent; the five spell checklists queued for the Oct 22 redeploy exercise every
  arm and are its regression sweep). `cast_target_refusal` returns a `ResolvedTarget` (Nothing /
  Player / Mob / Pet / Corpse) and the per-target-type arms act on it; every arm's own copy of
  the presence, reach, liveness and PvP checks is deleted (594 lines out, 230 in), along with
  the CORPSE arm's private class/level copy, which the general gate covers. The one fallback
  left in an arm is `cast_resolution_lost`: a target the pre-flight resolved a moment ago
  cannot be gone at the arm (they run back to back for one intent), so if it ever is, the
  server logs it at error, refunds and refuses rather than charging for nothing. The full suite
  was green before and after (272 unit, 96 integration) and a new unit test pins the variant
  each target kind resolves to (a mob, a rival's pet, a flagged player, one's own pet refused,
  an untargeted heal as a self-heal, Warder's Mend to the own pet whatever is targeted, a corpse
  with its owner, Bind on oneself). *(Original entry:)* *(review finding, 2026-10-02; recorded, not
  built)*. `cast_target_refusal` decides target presence, reach, liveness and the PvP gates
  before any side effect, and the per-target-type arms in `tick.rs` still carry their own
  copies of the same checks (now unreachable, with slightly different lines and the old
  refund-after-stamp order). Two homes for one rule: the next change to one (a per-spell
  range, a new target kind) silently reopens the free-roll or the disclosure if the other is
  missed. The right shape is for the pre-flight to return the RESOLVED target and for the arms
  to consume it, deleting their refusal branches. A refactor of the cast handler, so its own
  task, never under cover of a feature.
- [ ] **Procedural dungeon: pick the canonical copy** *(surfaced by the 2026-09-30
  belt-and-braces sweep, the other of its two findings)*. The generator exists twice:
  `addons/procedural_dungeon/` in this repo (12 scripts dated 2026-05-01 to 05-05, the plugin
  enabled in `project.godot` while its `plugin.gd` is an empty `_enter_tree` / `_exit_tree`
  shell that registers nothing) and the standalone project `F:\Projects\ProceduralDungeon\`
  (`dungeon_gen/`, its own README, todo list and session notes). No decision was ever
  recorded about which is the source of truth, there is no sync script, and the two are in
  step by luck. Decide when the multi-zone epic (the dungeon's first customer) is scheduled;
  until then either disable the empty plugin or write down why it stays enabled.
- [ ] **Localization scaffold** *(server_design.md open question 8: "wrap UI text in `tr()`
  calls preemptively so the i18n migration is just a translation file later"; audit
  2026-09-29)*. Nothing is wrapped. Cheapest done early, expensive done late.
- [ ] **Factor-later cleanups from 2026-06-16** *(deliberate, not bugs; audit 2026-09-29)*:
  `_on_hit` resolves attacker names inline instead of via `_attacker_display_name`; the
  base/bag post-state read is duplicated across ~6 apply blocks in `tick.rs`; the trash and
  drop confirm dialogs are parallel copies. Adjacent-touch material, never a standalone refactor.
- [ ] **Weapon item table gaps** — `data/weapon_item_table.gd` maps only a few weapons;
  others fall back to `hand_to_hand` for passive skill tracking
- [x] **`world_two_clients.rs`: three genuinely flaky enemy-AI tests** — **CLOSED 2026-09-16:
  the suite ran fully green (44/44) three consecutive times, the first in its history**
  (server `ebb161f` + `96c6036`; this item's definition of done was "make them
  deterministic", and a test suite is its own checklist, so this tick rests on the runs,
  not a playtest). The "load sensitivity" theory was wrong — three real mechanisms:
  (a) every camp-walking test shared one hardcoded walk into the old camp 0, so any layout
  or AI drift moved all of them at once (they now aim at a designated isolated single-pull
  spawn the camp data guarantees); (b) **casting while a mob melees you rolls a real ~70%
  interrupt per hit at channeling 0** — the pet tests summoned under fire and the AOE test
  cast under fire, so they were coin flips by construction (summon-first reorders + the AOE
  test dev-spawns its victim after the cast bar, via a new harness `send_dev_spawn` +
  `is_gm` grant); (c) a bare multi-second tokio sleep leaves the harness socket unserviced
  while the world's 20 Hz enemy-position fan fills it, dropping datagrams (including
  reliable slices) faster than the 150 ms resend lands — all cast-bar sleeps now pump the
  transport, and `wait_for` reports a mid-wait renet disconnect instead of reading as a
  silent timeout. `server/docs/flaky_integration_tests.md` should be updated to match when
  next touched. *(Original history below for the record.)* — *(the 13 stable failures are
  FIXED, server `6a1a92e` + `db3df02`, 2026-08-11)*. The suite sat at a stable `29 passed; 13 failed`
  for three weeks. It was **not** flakiness and **not** a server regression: the file was last edited
  07-19 and three gates landed after it, so the fixtures asserted pre-gate behavior — the CastSpell
  class/level gate (11 tests casting spells a **level 1** character can't, three also as the wrong
  class), the melee swing-rate limit (a test bursting 10 Attacks in one frame, correctly dropped as
  forgery), and the `meditate` skill (6 casting keys became 7). Fixed the fixtures, not the server.
  Now **39-42 of 42, with a fully green run reachable**. What remains is the pre-existing
  load-sensitive flakiness in `aoe_spell_damages_nearby_enemies`, `pet_attacks_owners_target` and
  `pet_pulls_aggro_via_threat_reaggro` — all pass in isolation, all vary run to run.
  **The "three" is wrong, and the rule built on it is a triage hazard** *(corrected 2026-08-23)*.
  On 2026-08-23 **five** distinct tests were observed failing under load in a single sitting, each
  passing in isolation: the three above plus `charm_converts_enemy_to_pet` and
  `player_attack_kills_enemy_and_corpse_despawns`. Proven not to be a regression by an A/B — the
  **clean tree failed too**, with a different subset each run.
  The old rule read *"a failure outside those three is a real regression"*, which cuts both ways:
  it sends you chasing a phantom, and it invites waving away a genuine regression as "probably
  flake". **Better rule: any failure that reproduces IN ISOLATION is real; a failure that passes
  alone is load-sensitivity, whichever test it is.** Closing this item means making them
  deterministic (the harness waits on enemy AI reaching the player) rather than maintaining a list;
  see `server/docs/flaky_integration_tests.md`.

### From the Monsters and Memories roadmap
> Added 2026-11-22 from `docs/design/mnm_roadmap_gap_list.md` (user: "everything they've done
> would probably be the way"). One entry per area, naming the M&M features no other entry
> covers; the gap list says what we have today for each. A feature picked up for real gets its
> own entry then. None is a friends-build item.

- [ ] **M&M roadmap: support and safety tools**. An in-game `/bug` form; `/petition` to a GM;
  `/report` for a player and for a chat line; `/ignore` (block a player's messages); a chat word
  filter, and a name filter at character creation; account deletion by the player (pairs with
  the delete/purge half of "Account admin tooling"); data export and erase, for a public host; a
  landing page and an installer in place of the zip; a customer-service tool. Exploit lens: a
  report or a petition is player-written text sent to the server, so it takes chat's length cap
  and a rate limit.
- [ ] **M&M roadmap: character creation**. Choosing a deity and a starting city; EQ's free
  attribute points at creation; resist types (the server has no resist model, which "Proc
  follow-ups" needs too). Racial traits sit in "Dwarf racial ability".
- [ ] **M&M roadmap: the world**. A moon cycle and a night sky that changes; seasons (weather,
  textures, spawns, forage); scheduled world events and the changes they leave; indoor and
  outdoor areas with their own rules for spells and weather; hazards (lava, currents, strong
  wind); forage and fishing tables online; non-combat animations for NPCs. Weather sits in
  "Weather system" and water in "Water and swimming".
- [ ] **M&M roadmap: getting around**. `/stuck` (wanted more now that scenery is solid);
  climbing; dragging a corpse (EQ's `/corpse` drag); boats; text interaction with objects (M&M's
  "MUD objects"). Exploit lens: `/stuck` moves a player, so the server picks the spot (a nearby
  open one, never the player's choice), and it must be no way out of a fight or a fall.
- [ ] **M&M roadmap: items**. Light sources (held torches and lanterns, fuel, a slot, and a
  darkness rule for them to matter); click effects on items; treasure maps; artifacts and relics
  (one-of-a-kind items); storage placed in the world (a chest you own); consignment containers
  (pairs with "Auction / bazaar"). Spell reagents sit in "Consumables system". Exploit lens: a
  relic is unique, so every move, drop, trade and death path must keep it one item, held by the
  item ledger's books.
- [ ] **M&M roadmap: NPCs and quests**. Trainer NPCs for skills and languages ("Language system
  wiring" needs them); merchant prices that move with faction; a faction window; NPCs that
  remember you; NPC names unknown until you ask "Who are you?"; quest flags that gate
  progression ("Quest and loot content plumbing", item (a)); spell scrolls and scribing in place
  of spells learned by level.
- [ ] **M&M roadmap: combat and PvP**. Mobs that cast and use special attacks; more mob
  behaviour (fleeing, calling for help; wolf packs already join each other's fights); combat
  animations; PvP arenas, PvP nametag colours, a PvP server ruleset, guild wars and PvP-flagged
  NPCs (the "PvP flagging" entry has no plan yet).
- [ ] **M&M roadmap: mounts, homes and rest**. Pack animals, pulled carts and vessels; player
  and guild housing ("player-owned towns" is an idea in the social-layer entry); buildable
  campfires and inn rooms that give a rested buff; a benefit for chatting in a tavern; non-combat
  pets; transformations (the offline-era system was removed 2026-11-01).
- [ ] **M&M roadmap: bigger ideas**. Monster cities (a city for the evil races, with its own
  factions and services); playing as an NPC (M&M's "Project N"); a storyteller system where
  trusted players run events and spawn NPCs (beyond GM tools, with its own audit and limits like
  `gm_actions`).
- [ ] **M&M roadmap: suspicious-pattern metrics**. Flag accounts whose kills, coin or items move
  unusually fast, and currency outliers. The item ledger's daily balance check and the nightly
  dupe query named in "Public-host hardening" are the start.
