# Command & Tooling Reference

One place for the commands you actually type: CLI / cargo tools, the server run wrappers,
in-game chat commands, and keybinds. **Keep this current** as commands are added or renamed.

- Server repo is `F:\Projects\server`; client repo (this one) is `f:\Projects\Project_Dawn`.
- Dev/GM-gated items are marked **[GM]** — they only work for a GM account (`grant_gm`) or when the
  server runs with `PD_DEV_CMDS=1`. See systems_overview → "GM access + dev tooling".

---

## 1. Server & CLI (run from `F:\Projects\server`)

| Command | What it does |
|---|---|
| `.\scripts\run-server.ps1` | **Preferred run wrapper** (Windows). Dev commands OFF (hosted / GM-playtest). Streams to a unique `logs/server_<timestamp>.log` + `server.log`, refreshes `world_report.html` on exit. |
| `.\scripts\run-server.ps1 -Dev` | Same, but `PD_DEV_CMDS=1` (dev commands ON for **every** connection; local solo). |
| `cargo run -p projectdawn-server` | Run the server directly (auth WS `0.0.0.0:8765`, world UDP `0.0.0.0:7777`). Dev commands OFF unless `PD_DEV_CMDS=1`. |
| `scripts/dev-run.sh` | Bash run helper: sources `.env`, sets `RUST_LOG`. |
| `cargo run -p projectdawn-server --bin admin_report` | **Read-only** `world.db` viewer → console summary + local `world_report.html`. Accounts + characters (incl. soft-deleted), per-char four-tier coins + bank + inventory, and the newest 50 rows of the **GM action audit log** (who issued which dev command, when; each row ends `via=gm`, and anything with `dev` in it means the server ran with `PD_DEV_CMDS` on). **Since 2026-10-30 also the item ledger**: the conservation check first (BALANCED, or one line per account and item whose ledger rows and stores disagree, a dupe or a loss), then the newest 50 `item_events` rows (who did what with which item or coin, when; `delta` is the change to the account's holdings, `copper` the same for coin). WAL-aware, safe while the server runs. Optional args: `[db_path] [output_html]`. |
| `cargo run -p projectdawn-server --bin grant_gm -- <username> on\|off` | Set a per-account GM flag (**writes** `accounts.is_gm`). No args = list every account's GM status. Takes effect on that account's **next login**. |
| `cargo run -p projectdawn-server --bin reset_password -- <username>` | Reset a locked-out tester's password (**writes** the Argon2 hash **and purges every session** for that account in one transaction, so a live session can't outlive the reset). Generates a password and prints it **once**; add `--stdin` to supply one instead (`echo newpass \| cargo run ...`). The password is never an argv word: argv lands in shell history and other users' `ps`. |
| `cargo run -p projectdawn-server --bin admin_account` | List every account: flags, ban reason, live characters, live sessions. |
| `cargo run -p projectdawn-server --bin admin_account -- ban <username> [reason...]` | Ban an account (**writes** the flag and reason **and purges its sessions** in one transaction). The reason is shown to them at login. Refused from then on: login, any use of an existing session, and world connect. **A character already in the world is kicked by the running server within about ten seconds** and leaves by the ordinary unclean-exit path (no restart). A client exported 2026-10-04 or later shows the reason in a "Disconnected" notice; an older client just freezes. Re-running with no reason purges sessions again and keeps the reason on file. |
| `cargo run -p projectdawn-server --bin admin_account -- unban <username>` | Lift a ban and clear its reason. |
| `cargo run -p projectdawn-server --bin invite` | List every invite code: minted when, note, redeemed by whom, revoked. On `feat/public-hosting` until cutover day (`docs/design/public_hosting_plan.md`). |
| `cargo run -p projectdawn-server --bin invite -- new [n] [note...]` | Mint `n` codes (default 1, at most 50) with an optional memo, shown ONCE. One code makes one account; `PROJECTDAWN_REQUIRE_INVITE=1` makes Register demand one. |
| `cargo run -p projectdawn-server --bin invite -- revoke <code>` | Stop an unredeemed code working. A redeemed code cannot be revoked (the account exists; ban it). |
| `cargo run -p projectdawn-server --example provision_test_characters -- ws://100.93.108.112:8765 <account>` | **Make a throwaway test account with one character per class** a checklist needs (the list is in the file), over the ordinary auth socket. Prints the account's random password ONCE and the sqlite command to run on the host to set the levels (new characters are always level 1; run it with none of them logged in). Not privileged; an example, not one of the ops bins. |
| `cargo test` | Run the test suite: the unit tests, then the world integration tests (`tests/world/`, one module per domain over the harness in `tests/world/common/`; about 75 s on top of the build). There is no known-flaky test: any failure is real, and one that passes when re-run alone is a timing race in the test to find, not noise. |
| `cargo fmt --all` | Format the server code. CI fails on unformatted code. Tables written one row per entry (skill caps, races, classes, level gains, loot tables) carry `#[rustfmt::skip]`: two client lockstep checks read some of them by row. |
| `cargo clippy --all-targets -- -D warnings` | The linter, exactly as CI runs it: any warning fails. The lint table is `[workspace.lints]` in `Cargo.toml`, each allow with its reason. |
| `cargo build --release` | Release build. |
| `scripts/backup.sh` | Deploy-host nightly `world.db` backup (cron/systemd; `sqlite3 .backup`, 7-day retention). Not a local-dev tool. |

**The crate has 6 binaries** (`projectdawn-server`, `admin_report`, `grant_gm`,
`reset_password`, `admin_account`, `invite`), so a bare `cargo run -p projectdawn-server` resolves
to the server via the `default-run` manifest key; `--bin` selects the tools. `admin_report` is
read-only; `grant_gm`, `reset_password`, `admin_account` and `invite` write.

**The three tools that write never create a database** (they open with `mode=rw`). Run them from
the directory that holds `world.db`, or set `PROJECTDAWN_DATABASE_URL`. On the R720 the source tree
(`/opt/projectdawn/src`) and the live data (`/opt/projectdawn`) are different directories, so a
tool run from the source tree fails with "unable to open database" instead of quietly making an
empty `world.db` there.

**`PD_DEV_CMDS`** enables dev commands only when it equals exactly `"1"`. To run with them off, unset
it (`Remove-Item Env:\PD_DEV_CMDS`) or set anything else. In PowerShell, bare `null`/`false` are not
literals (use `$null`/`$false` or a string).

**`PD_NO_ROAMERS`** set to exactly `"1"` turns the wandering wildlife off: the roam table
(`data/zone_roam.toml`) is not loaded and only the camps spawn. The boot line says
`roamers=on` or `roamers=off`, and a `wandering wildlife` line at world start gives the slots,
the animals and the roam map's share of the plate. It exists as the way back, without a rebuild,
if the wilds misbehave. To see the roam map and each region's room while authoring the table:
`cargo test -p projectdawn-server --lib print_the_roam_map -- --ignored --nocapture`.

---

## 2. Client (Godot 4.4)

| Command | What it does |
|---|---|
| Open the project in Godot 4.4 and Run | Normal dev loop. |
| `godot --path f:\Projects\Project_Dawn` | Headless / from CLI. Godot exe: `F:\GODOT Engine\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64.exe`. |
| `godot --headless --path . -s tools/check_login_url.gd` | **Login URL probe** (read-only, on `feat/public-hosting`). Checks `NetProtocol.auth_url_for` (a local host keeps `ws://` and the dev port, anything else gets `wss://` and 443, a typed scheme is kept) and that Register carries the invite only when typed. 14 checks, exit 1 on a failure. Runs without the global class cache, so a fresh worktree is fine. |
| `godot --headless --path . -s tools/check_wire_layer.gd` | Does the `gdext_net.dll` this checkout carries have everything `Net` reaches for by name (the `time_of_day` signal, the `rtt_ms` / `packet_loss` getters)? Prints OK / MISSING per name, exit 1 on any missing. Run it before an export: the DLL is gitignored and hand-copied, so a clean commit can carry a stale wire layer that presents as a server bug. |
| `godot --headless --path . -s tools/check_item_lockstep.gd` | **Item lockstep check** (read-only). Compares every `data/loot/items/*.tres` with the server's `items.toml` through the exporter's own field map and the server's defaults, and prints DRIFT, SERVER-ONLY and CLIENT-ONLY like the spell check. Exit code 1 on drift. Run it after editing an item on either side; on 2026-10-12 it found one drift (Arrow Bundle 200 vs 20) in 172 items. Add `-- <path>` to point at a different `items.toml`. |
| `.\tools\check_all.ps1` | **Every headless check in one go** (each `tools/check_*.gd` on the current branch, through the console build of Godot): one PASS/FAIL line each, the failing check's output, exit 1 if any failed. `-Verbose` prints every check's output. `-ServerRoot <server repo>` points every lockstep check at another server checkout (each gets the path it wants: a data file, the data or `src` directory, a `.rs` file, the root), e.g. `-ServerRoot F:\Projects\server-height` on a feature branch whose server half lives in a worktree; without it they compare against `F:\Projects\server`, the deploy branch. Run it before an export. Since 2026-10-23; `-ServerRoot` since 2026-11-04. |
| `godot --path . -s tools/shoot_zone.gd -- <output dir> [hour] [shot name or "x,y,z:x,y,z" ...]` | **Zone camera** (the 4 km zone, 2026-11-13). Renders `scenes/world.tscn`'s ground and scenery from 25 named viewpoints (the four composition sketches' among them) or from a viewpoint of your own, one PNG each, at a time of day (default 17). Opens a window (no `--headless`: the headless renderer draws nothing). The world's script, HUD and players are left out. |
| `godot --headless --path . -s tools/check_zone_scenery.gd` | **Zone scenery check** (read-only, in `check_all.ps1`, about 3 s). Builds the world's ground, flora, town and landmarks and holds them to their rules: the terrain is the chunks its grid makes with a collider each; no scenery is a physics body (invariant L2); the scatter is the same on a second build, stands on the ground and keeps off the roads, the town and the rim; every set piece was built; lights, smoke, triangles and batches inside a budget. Exit 1 on any FAIL. Since 2026-11-13. |
| `godot --headless --path . -s tools/probe_zone_world_loads.gd` | **Zone load probe**: the real world scene (script, HUD, player) loads with no server, and the player's own body stands on the chunked ground in eight places (the town, two chunk seams, the plateau, the hills' crest, the barrow's floor, the pass, the war camp's shelf). 15 checks, exit 1 on any miss. Since 2026-11-13. |
| `godot --headless --path . -s tools/author_terrain.gd -- <server data dir> [--report-only]` | **Terrain author** (the first hills; reworked for the 4 km zone 2026-11-13, and for its outline 2026-11-14: it raises the mountains outside `data/zone_layout.gd`'s `BASINS`, and the report holds the edge (60 m of room for every camp spawn and NPC), the roads (grade, nearest camp, inside the edge) and that no triangle outside the edge can be walked to; it now also reports who can walk where from the town (FAIL if a camp cannot be reached, or if the plate's edge or an `[[unreachable]]` point can), fails when a set piece in `data/zone_layout.gd` stands more than 80 m from its camp (a WARN until 2026-11-14, when it became the row that catches a client and a server mirrored differently), paints `assets/textures/environment/zone_paint.png` from that file, and writes the heights alone, since `TerrainMesh` builds its mesh and colliders at load; run `godot --headless --path . --import` after it, then the exporter). Composes the zone's relief from `data/terrain_features.toml` (hills, ridges, plateaus, cuts, the rim) into `scenes/world.tscn`'s TerrainMesh heights, after a report: the steepest slope under every camp spawn, its jitter corners and every NPC (FAIL past 55 degrees), the town square and the NPC row at the floor (FAIL), the steepest grade on the straight line from the town to each camp (WARN past 30), the rim round the edge, and a count of floor, too-steep and face triangles. Writes nothing when the report fails; `--report-only` writes nothing at all. When it writes, the mesh and the collider are rebuilt from the new heights and spliced into the scene's three terrain subresources; every other byte is left alone. Heights are rounded to 0.0001 m, the snap Godot's collider builder applies. The server data dir is where `zone_camps.toml` and `npcs.toml` are: pass it, the default is the deploy checkout. Then run `export_terrain.gd` and `check_terrain_lockstep.gd`. Since 2026-11-04. |
| `godot --headless --path . -s tools/export_obstacles.gd -- <path to the server's obstacles.bin>` | **Obstacle exporter** (obstacle collision, `docs/design/obstacle_collision.md`). Builds the world's scenery headless, bakes every solid (each closed solid of the town and the landmarks, every planted tree, bush, boulder and bone) into a prism that follows its own shape, and writes the same bytes twice: the client's `data/zone_obstacles.bin` and the server's `data/obstacles.bin`. Prints the prism counts by source and the file's hash (the server's boot line prints the same twelve digits). **Run it after any change to the scenery or the ground, always pass the server path** (the default is the deploy checkout), and commit both files, each in its own repo. Since 2026-11-17. |
| `godot --headless --path . -s tools/check_obstacle_lockstep.gd -- <path to the server's obstacles.bin>` | **Obstacle lockstep check** (read-only, in `check_all.ps1`, about 4 s). The obstacle data is one file held three times: SCENERY (what the scenery bakes to now is the client's file), SERVER (the client's file is the server's), SAME (a second bake gives the same bytes), LOADS, EXPORT (every export preset ships the file), CAMERA (the camera's blockers are on a layer the player's body does not read). Exit 1 on any FAIL, 2 when a file cannot be read. Since 2026-11-17. |
| `godot --headless --path . -s tools/check_obstacle_rule.gd -- <path to obstacle_rule_fixtures.txt>` | **Obstacle rule check** (read-only, in `check_all.ps1`). Replays the server's own answers (`data/obstacle_rule_fixtures.txt`, written by its tests: 600 steps, 150 placements, 400 sight lines over a small scenery of its own) through the client's GDScript copy of the rule and fails on any that differ. After a deliberate change to the rule: change both sides, run the server's tests once with `PD_WRITE_FIXTURES=1`, commit the file. Since 2026-11-17. |
| `godot --headless --path . -s tools/export_terrain.gd -- <path to terrain.toml>` | **Terrain exporter** (the server height model). Writes the server's `terrain.toml` from `scenes/world.tscn`: the TerrainMesh's grid, heights and origin, the Floor's height, and the hash the server checks at compile time (a hand edit fails it). Reads the scene as data, never instanced. **Always pass the path**: the default is the deploy checkout's `F:/Projects/server/.../data/terrain.toml`. Commit the TOML in the server repo with the scene change. Since 2026-11-03. |
| `godot --headless --path . -s tools/check_compass.gd -- <server data dir>` | **Compass check** (read-only, in `check_all.ps1`, rule L3). The world must be its map the right way round: the Greywood ridge (read from the scene's ground) is where `/sense` says North; facing it from the town, the server's Gnoll Raider Camp is on the right and `/sense` says East facing it; `ZoneLayout`'s map north is towards the ridge, its east on the right, a map facing turns the same way on the ground, and the raiders' set piece stands within 80 m of the server's camp (catches a client and a server mirrored differently). Exit 1 on any FAIL, 2 when a file cannot be read. Since 2026-11-14. |
| `godot --headless --path . -s tools/check_terrain_lockstep.gd -- <server data dir>` | **Terrain lockstep check** (read-only, in `check_all.ps1`). The server's `terrain.toml` must be the scene's ground: DRIFT (grid, origin, floor, a height, the hash), COLLIDER (since 2026-11-13 it builds the game's own `TerrainMesh` from the scene's heights and places every collider triangle of every chunk in its cell: one missing, doubled, split on the other diagonal or facing down fails), NPC (an `npcs.toml` NPC with no scene node, elsewhere in XZ, or off the ground by 5 cm). Exit 1 on any, 2 when a file cannot be read. Takes the server's `data` directory. Since 2026-11-03. |
| `godot --headless --path . -s tools/check_terrain_sight.gd` | **Terrain sight check** (read-only, in `check_all.ps1`, about 2 s). The client refuses a targeted cast it cannot see before the bar (`Spells._target_out_of_sight`, a physics ray against the terrain's own layer); the server refuses one at the release (`terrain.rs::can_see`). This builds the scene's stored collider and the floor on the terrain layer and, for 3,000 seeded random pairs of points on the ground, compares the ray with the exporter's port of the server's rule (`can_see_at`); pairs that graze within 5 cm are left out. Exit 1 on any disagreement, or if no pair was blocked. Since 2026-11-04. |
| `godot --headless --path . -s tools/probe_cast_sight.gd` | **Cast sight probe**: a targeted cast with terrain (the physics layer named `terrain`) between caster and target is refused before the bar with the server's line, "You cannot see your target."; with the terrain gone the cast begins; a body on layer 1 alone (a mob, a corpse) blocks nothing. 5 checks, exit 1 on any miss. Since 2026-11-04. |
| `godot --headless --path . -s tools/probe_ramp_speed.gd` | **Ramp speed probe** (measurement). How much ground the player's body covers on ramps of 0 to 60 degrees, up, down and across, after it settles: the numbers the server's slope step mirrors (uphill `cos²θ` of the flat distance). Exit 1 only if the flat control is not 5 m/s. Since 2026-11-03. |
| `godot --headless --path . -s tools/probe_terrain_stand.gd` | **Terrain stand probe**: every triangle the `TerrainMesh` builds faces up (flat-shaded and smooth), and a body dropped onto a raised plateau stands on top of it. Built the other way round the ground is culled from above and a body sinks 0.6 m into the one-sided collider. 6 checks, exit 1 on any miss. Since 2026-11-05. |
| `gh workflow run CI --ref <branch>` (server repo) | **Server CI, on demand** (`.github/workflows/ci.yml`; also Actions tab > CI > Run workflow). The test suite and `cargo-deny` (RustSec advisories, crate sources) block; rustfmt and clippy report only. Spends private-repo Actions minutes, about 10 to 15 per run, which is why it is not automatic. `deny.toml` records the two accepted advisories and why. Since 2026-10-23. |
| `godot --headless --path . -s tools/check_invariants.gd` | **Invariants check** (read-only). Every rule in `docs/reference/invariants.md` must name at least one test or check, and every name must still exist: a `.gd` name in `tools/`, any other name as a Rust `fn` under the server repo's `crates/`. A name tagged `(on <branch>)` is looked up on that server branch with git when the checkout lacks it. Prints NO HOLDER, MISSING and NO BRANCH; exit code 1 on any. Add `-- <path>` to point at a different server checkout. Since 2026-11-02. |
| `godot --headless --path . -s tools/check_vendor_lockstep.gd` | **Vendor lockstep check** (read-only). Compares each server vendor's `stock` in `npcs.toml` with the client's `data/vendor_definitions.gd` entry its `vendor_type` names, and checks that every vendor type placed in `scenes/world.tscn` has a server vendor. Prints UNKNOWN TYPE, SERVER-ONLY, CLIENT-ONLY and UNPLACED; exit code 1 on any. Run it after editing a stock list on either side: the server sells only what a vendor in reach stocks, so drift means an honest player is refused. Add `-- <path>` to point at a different `npcs.toml`. Since 2026-10-23. |
| `godot --headless --path . -s tools/check_faction_lockstep.gd` | **Faction lockstep check** (read-only). Compares `data/faction_definitions.gd` with the server's `factions.toml`: every id on both sides, the same name. Exit code 1 on drift. Add `-- <path>` to point at a different `factions.toml`. Since 2026-10-23. |
| `godot --headless --path . -s tools/check_constant_lockstep.gd` | **Constant lockstep check** (read-only). Reads 25 single values from the server's Rust source (`const NAME: T = value;`) and compares each with the client constant that mirrors it: the day length, the hungry threshold, carry weight, the spell bar's gem rules, memorize time and cost, Bard song timing and scaling, res sickness, run speed, the skill level cap, and the global cooldown (the client's may be longer, never shorter). Prints DRIFT and MISSING; exit code 1 on any. Add `-- <server crate src dir>` to point at another checkout. Since 2026-10-25. |
| `godot --headless --path . -s tools/check_skill_table_lockstep.gd` | **Skill table lockstep check** (read-only). Compares the weapon, armor and casting skill caps for every class (`world/skills.rs` against the three `data/*_skill_definitions.gd`) and the dual wield levels. Prints DRIFT, SERVER-ONLY and CLIENT-ONLY; exit code 1 on any. Add `-- <path to skills.rs>`. Since 2026-10-25. |
| `godot --headless --path . -s tools/check_character_lockstep.gd` | **Character lockstep check** (read-only). Compares `char_data.rs` with `data/character_data.gd` and `PlayerStats._hell_mod`: each race's stat bonuses, each class's bonuses and stamina, each class's per-level gains (and the default), and the XP curve's hell modifier at every level 1 to 60. Exit code 1 on drift. Add `-- <path to char_data.rs>`. Since 2026-10-25. |
| `godot --headless --path . -s tools/check_discipline_lockstep.gd` | **Spell school lockstep check** (read-only). Compares the server's spell-to-casting-skill map (`world/skills.rs`) with the client's `DISCIPLINE` (`data/spell_definitions.gd`); the server trains and rolls fizzles on that skill, and falls back to evocation for an unmapped spell. Exit code 1 on drift. Add `-- <path to skills.rs>`. Since 2026-10-25. |
| `godot --headless --path . -s tools/check_chat_commands.gd` | **Chat command check** (in `check_all.ps1`). Types every chat command into the real HUD (`scripts/hud_chat_commands.gd`) and compares what the game prints back; the commands that print nothing are held by what they do and by the function their table key names. Fails on a command in the tables with no row. `-- --dump` prints what each input answers today, for writing a row. Exit code 1 on failure. |
| `godot --headless --path . -s tools/probe_factions.gd` | **Factions client probe**: `Alignment` following the server, the prestige classes, the level names, the `/con` name helper. Exit code 1 on any miss. |
| `godot --headless --path . -s tools/probe_held_item_bank_vendor.gd` | **Held-item bank and vendor probe**: a click on a vault slot while holding asks the server to place the held stack in that slot of that vault (a held bag too, since PD_W0032) and asks nothing empty-handed on an empty slot; the vendor's SELL list leads with the item in hand, sold from the cursor. 12 checks, exit 1 on any miss. Since 2026-10-30; the bank half follows the vault grammar since 2026-11-28. |
| `godot --headless --path . -s tools/probe_vault_grammar.gd` | **Vault grammar probe** (on `feat/vault-grammar` until the bump): the client's mirror of a vault and the bags banked in it, which request a click sends (an empty hand lifts, a held stack is placed into the slot clicked, a right click opens a banked bag or quick-withdraws), the refusals said before anything is sent (a bag into a banked bag, NO DROP into the shared vault, loose or inside a held bag), the window on a banked bag, and a carried bag opening with the bank open. 45 checks, exit 1 on any miss. Needs the PD_W0032 DLL in `addons/gdext_net/`. Since 2026-11-28. |
| `godot --headless --path . -s tools/probe_login_facing.gd` | **Login facing probe**: the player's own body takes its facing from the first server Position and sends no Move until that Position has arrived; later Positions never re-seed it. 8 checks, exit 1 on any miss. Since 2026-11-09. |
| `godot --headless --path . -s tools/probe_ui_scale_persists.gd` | **UI scale probe**: the UI Scale the options screen saves is the window's scale the moment the world's HUD is on screen, over whatever the launcher set, and an Apply in game lands on the same number (it used to come back at 100% every login). 6 checks, exit 1 on any miss. Since 2026-11-11. |
| `godot --headless --path . -s tools/probe_swing_retime.gd` | **Swing re-time probe**: the auto-attack timers read the worn weapon's delay every time they start, so a weapon swapped with nothing targeted paces the next fight at its own delay. 6 checks, exit 1 on any miss. Since 2026-11-09. |
| `godot --headless --path . -s tools/probe_ammo_slot.gd` | **Ammo slot probe**: arrows pick the paperdoll's ammo slot and fit nowhere else, nothing else fits it, the quiver's count follows the server's deltas, and a bow with an empty quiver prints "You have no ammunition." and sends nothing. 16 checks, exit 1 on any miss. Since 2026-11-13. |
| `godot --headless --path . -s tools/check_window_click_blocking.gd` | **Window click check** (read-only, about two minutes). Runs the real `hud.tscn`, the hotbar, the Test Panel and the chat windows over a full-screen sentinel that stands for the world, and holds the stacking rule: Godot picks the control under the mouse by tree order and ignores `z_index`, so no window root may carry one, every window clicked on a 16 px grid keeps the click (26 windows, about 10,000 points), a window opened over another gets their overlap, a click on a window or on anything inside it brings it to the front, the disconnect notice covers a window opened before or after it, the debug console blocks only its own panel. Exit code 1 on any miss, and on a script error (a watchdog), since a headless run that never quits is not a verdict. Run it after touching any window. Since 2026-10-29. |
| `godot --headless --path . -s tools/check_ui_theme_lockstep.gd` | **UI theme lockstep check** (read-only). The palette has three homes: `data/ui_theme_palettes.gd` (the table), the generated Theme resources under `assets/ui/themes/` and `UITheme`'s defaults. Fails when a theme file is stale against the table (run the author tool), when `project.godot` does not name the default theme, when a theme's border widths or content margins differ from the default's (the geometry fixture depends on them), when a variation a script or scene names is missing from any theme, or when `UITheme`'s defaults are off the table. In `check_all.ps1`. Since 2026-11-18. |
| `godot --headless --path . -s tools/author_ui_themes.gd` | **Render the UI themes**: writes every palette in `data/ui_theme_palettes.gd` to `assets/ui/themes/<id>.tres` through one template. Run after any palette or template change, then `--import` once. Since 2026-11-18. |
| `godot --headless --path . -s tools/probe_window_geometry.gd [-- --write | --tolerance N]` | **Window geometry probe**: records where every window and every control inside it sits (28 windows, 966 controls, keyed by class and sibling index) into `tools/fixtures/window_geometry.txt` with `-- --write`, and otherwise compares a run against it: a window missing or moved, a control missing or added, a visibility change or a child drifted past the tolerance (8 px; `-- --tolerance 0` names every moved pixel) fails. The layout net for the theming pass. Since 2026-11-18. |
| `godot --headless --path . -s tools/probe_ui_theme_picker.gd` | **UI theme picker probe**: `GameSettings.apply_ui_theme` pours the chosen palette's theme into the project theme (Controls under a `CanvasLayer` inherit nothing from the root window) and the palette into `UITheme`; an unknown id falls back; the Options screen's Interface tab lists every palette and Apply moves the choice. Exit 1 on any miss. Since 2026-11-18. |
| `godot --path . -s tools/shot_windows.gd -- --out <dir> [--theme <id>]` | **Window screenshots** (a real, windowed run; not headless). Seven windows on a plain backdrop with no server: `ui_items.png` and `ui_reading.png`, or with `--theme <id>` one combined `ui_<id>.png` in that palette, the dev box's own theme setting put back after; `--login` shoots the login screen instead (`ui_login_<id>.png`). For looking at a theme before the rest follows it. Since 2026-11-18. |
| `godot --headless --path . -s tools/check_active_skill_lockstep.gd` | **Active skill lockstep check** (read-only). Compares `data/skill_definitions.gd` with the server's `active_skills.toml` (the server owns a skill's cooldown, stamina, multiplier, classes and effect online since 2026-10-19) and prints DRIFT, SERVER-ONLY and CLIENT-ONLY. Every skill is meant to exist on both sides, so all three exit 1. Add `-- <path>` to point at a different `active_skills.toml`. |
| `godot --headless --path . -s tools/check_spell_lockstep.gd` | **Spell lockstep check** (read-only). Compares `data/spell_definitions.gd` with the server's `spells.toml` and prints DRIFT (a value that differs, a bug), SERVER-ONLY (a bug) and CLIENT-ONLY (spells the server refuses as unknown, listed by target type). Exit code 1 on drift. Run it after editing a spell on either side. Add `-- <path>` to point at a different `spells.toml`. |
| `python tools/schedule_detail.py` | **Regenerate the planner's week-by-week schedule** (`docs/schedule_detail.md` + `.html`) from `docs/schedule_detail.toml`, the CLAUDE.md To-Do and the checklists in `docs/playtest_notes/`. Refuses to write (exit 1) if a row names a checklist or To-Do entry that no longer exists; warns about open checklists nothing schedules. Run it in any session that changes a To-Do status or a checklist, then commit the plan file with both outputs. |
| `python tools/trello_board.py` (`--dry-run` to see the changes first) | **Sync the Trello board** (https://trello.com/b/b8iQBiSH/project-dawn) from the CLAUDE.md To-Do, the session notes and the schedule: lists in the order a player meets the game, each To-Do entry a card with its status as a label, a "^^ FRIENDS BUILD ^^" divider per list, a Welcome list with the plan and one history card per month. Updates cards in place (each carries a `pd-id:` line) and archives any the records no longer hold, so hand edits on the board are overwritten. Reads `TRELLO_KEY` / `TRELLO_TOKEN` from `F:\Projects\trello.local.env` (outside both repos; a 30-day token, renewed by the user) and never prints them. Run it in the same sessions as `schedule_detail.py`. |
| `python tools/art_board/art_board.py` (or double-click `tools/art_board/open_art_board.bat`) | **Art Board**: a local page in the browser (127.0.0.1, ports 8790 to 8799) tracking the hand-built character workflow (`docs/design/character_model_workflow.md`): a card per race with a male and a female line through seven steps (pack, body, export, UV, texture, rig, in game), each detected from the files and then approved on the page; approving "in game" ticks the race's row in `art_assets_checklist.md`. Also a lineup of the exported models rendered at their measured heights, the checklist by section, and the shelved Meshy loop (credits, tripwire, style bible, concept-art cards). Reading `.blend` files and rendering need Blender (`PD_BLENDER` overrides the path); a background worker does it and caches the results in `Project_Dawn_Source/art_board/`. Never calls Meshy or touches the key. Close its console window to stop it. `--demo` keeps approvals, checklist ticks and renders in a throwaway folder on ports 8800 to 8809 (model files are only read); `--no-browser` starts it without opening a browser. |
| `python tools/art_board/glb_checks.py <model.glb>` | **What an export carries**, read from the file (standard library only): height, triangles, which way it faces, whether its UVs are a real unwrap (pieces, square used, overlap, how deep pieces pile up), a texture, a skeleton. The Art Board's race cards are built on it. |
| `python tools/art_board/measure_glb.py <model.glb> [--subject gnome/male] [--hide NAME ...] [--record]` | **Model height and triangle check** (review loop step 5). Reads the GLB's vertex data (standard library only) and prints height, width, depth and triangle count as drawn, per node and in total, with the triangles judged against the 2,000 bare-body budget (PASS / OVER); `--hide` leaves out scaffolds such as `Human_Framework`; `--subject` compares the height with `creature_heights.md` (PASS / OUTSIDE THE RANGE, 2% tolerance); `--record` writes it onto the subject's Art Board card. Refuses Draco / meshopt-compressed files. |
| `blender --background --factory-startup --disable-autoexec --python tools/art_board/blender_review.py -- <out dir> <file.blend> ...` | **Blender model review.** Opens each `.blend` read-only (never saves; embedded scripts stay off), renders front and side model-sheet views on light grey, and writes `summary.json` (visible meshes, scaffolds left out, height after modifiers, vertex counts, modifiers, armatures). Blender on this machine: `D:\Program Files (x86)\Steam\steamapps\common\Blender\blender.exe`. First run 2026-10-14 into `Project_Dawn_Source/reference/blender_review/`. |
| `blender --background --factory-startup --python tools/blender/gen_<family>.py -- <kind> <out.blend>` | **Scenery generators.** Builds one kind's Geometry Nodes group by code and one object per row of `tools/blender/scenery_variants.toml` (seed and sliders), saved to a `.blend` that opens with every slider live. Families: `gen_trees` (pine, broadleaf, dark_tree, dead_tree), `gen_rocks` (boulder), `gen_shrubs` (bush, scrub), `gen_bones` (bones), `gen_skeleton` (skeleton), `gen_grass` (grass). The built files go to `Project_Dawn_Source/models/scenery/ours/` and are script output: never edit them by hand. Rebuilding gives identical geometry. |
| `blender --background <kind>.blend --python tools/blender/preview_scenery.py -- <out.png> [high] [rows=N]` | **Scenery preview.** Renders a built `.blend`'s variants side by side (workbench, placeholder colours) beside a 1.8 m column, `high` from 40 degrees up; prints each variant's base, top, width and triangles. Never saves the `.blend`. |
| `blender --background --factory-startup --python tools/blender/export_scenery.py -- <kind\|all> [out_dir]` | **Scenery export.** Builds each variant fresh from the generators and writes `assets/models/scenery/<kind>/<kind>_<n>.glb` (the mesh, `Col` as the vertex colour, UVs, no material) and `<kind>_<n>.solids.json` (each solid piece's convex hull in Godot space and its sight scale, the shape of `LowPoly.volumes()`; a one-piece trunk's proxy columns included, decoration left out). Refuses a variant over its kind's triangle limit. Byte-identical from run to run. A collision change in a sidecar ships as a server redeploy and a new zip. |

---

## 3. In-game chat commands

Run by `scripts/hud_chat_commands.gd`: two lookup tables, one function per command, every command held by `tools/check_chat_commands.gd`. Press Enter to open chat, type the command. The group, loot, auto-split and PvP commands print nothing of their own: the server answers with the line ("You invite X to join your group.", "X has been removed from the group.", "PvP override: on") when it has done the thing, or with the reason it did not.

### Movement / state
| Command | Effect |
|---|---|
| `/sit`, `/stand` | Sit / stand. |
| `/camp`, `/camp cancel` | Sit-gated ~30s logout to desktop; cancels on stand/move/damage. |
| **[GM]** `/fly [m/s]`, `/fly off` | GM flight (docs/design/handoff_gm_flight.md): Minecraft's Creative movement for geometry tests. `/fly` lifts you at 25 m/s (1 to 100 with a number; `/fly 50` in flight changes speed); Space climbs, Shift (Fly Down) descends, Ctrl (Fly Boost) doubles the speed; descending into the ground lands, as does `/fly off` (a harmless fall) and a double-tap of Space. The server flies the body (its `fly` GM line, one audit row per toggle) and holds it above its own ground, on the plate and under 1,000 m; mobs ignore a flier and a flier cannot swing, cast or use a skill. A fling, a death and every server move of the body end it; a logout in the air saves you on the ground below. Test Panel: Fly 10 / 25 / 50 / 100, Land. Since 2026-11-15. |

### Pet
| Command | Effect |
|---|---|
| `/pet follow` \| `guard` \| `passive` \| `sit` \| `attack` \| `back` \| `dismiss` | Pet commands (owner's pet only). |

### Chat channels
| Command | Effect |
|---|---|
| `/say <msg>` (`/s`) | Local say: everyone within 50 m of you. |
| `/shout <msg>` (`/sh`) | Shout. |
| `/ooc <msg>` | Out-of-character channel. |
| `/tell <name> <msg>` (`/t`) | Private tell. The recipient sees it in their Tells (In) channel. |
| `/r <msg>` (`/reply`) | Reply to whoever last sent you a tell. `/r` alone puts the chat line on `[Tell: <name>]` and sends nothing. Reply targets last for the session and reset when you enter the world. |
| `/group <msg>` (`/g`, `/gsay`) | Group chat. |

### Social / info
| Command | Effect |
|---|---|
| `/inspect` | Inspect your current player target's equipment (a right-click on the player does the same). Works within 20 m; further away you get "You are too far away to inspect X." (the server has its own 30 m backstop). |
| `/sense`, `/sense heading` | Sense heading (direction readout, fuzzy below max skill). |
| `/stopsong` | Stop the Bard song being sung at once (EQ's command). Online the server pulses the song, so this tells it; the lingering effects run out on their own. Re-clicking the song being sung does the same. Since 2026-10-20. |
| `/loc` (or `/location`) | Your position the way EverQuest printed it, to one decimal: metres north, then west, then height (`-z, -x, y` of the world; negative is south or east). Coordinates only; which way you face is `/sense`. Free for everyone, works while dead. Compass since 2026-11-14: north is -Z, east is +X (`ZoneLayout.to_world`), so facing north, east is on your right. |
| `/loc raw` | Your world position as `x, y, z`, paste-ready for `zone_camps.toml` / `npcs.toml` and for `tools/shoot_zone.gd`'s viewpoints. |
| `/con` (or `/consider`) | Consider your target (EQ's command): the server answers how its faction regards you ("Brom regards you indifferently.") and, for a mob, how its level reads against yours ("Looks like an even fight."). A player or nothing gets "You cannot consider that." Since 2026-10-23. |
| `/factions` | Every faction standing the server has told you this session, with its level, e.g. `The Gnoll Raiders: -9 (Apprehensive)`. Factions you have never moved sit at Indifferent and are not listed. Since 2026-10-23. |
| `/track` | Tracking (ranger-style). |
| `/languages` | List languages you know. |
| `/lang <name>` | Set your active spoken language. |

### Group
| Command | Effect |
|---|---|
| `/invite [name]` | Invite a player (or your current target) to your group. |
| `/accept` (`/accept invite`) | Accept a pending group invite. |
| `/leave` (`/leave group`) | Leave your group. |
| `/kick <name>` | Leader-only: remove a member. |

### PvP / loot
| Command | Effect |
|---|---|
| `/pvp [on\|off]` | Toggle your PvP flag (both sides must be on to fight; not dev-gated). |
| `/autosplit [on\|off]` | Toggle auto-splitting looted coin to nearby group members. |
| `/loot [rr\|ffa]` | Leader-only loot mode: Round Robin or Free-for-all (`/loot` alone reports the mode). |

### Dev / diagnostics
| Command | Effect |
|---|---|
| `/console` | Toggle the in-game debug console (fallback for the backtick keybind). |
| `/ping` (or `/latency`) | Round trip to the world server in milliseconds and renet's packet-loss estimate, from the wire layer's own ack timing (the UDP path play runs on, smoothed), e.g. `Round trip to the server: 48 ms, packet loss 0%.` Not GM-gated: the point is to ask a tester for the number. The server logs the same per player once a minute as a `player link` line. A DLL older than 2026-10-13 answers that it predates the command. |
| `/version` (or `/build`) | Report the running client build: commit sha, branch, export timestamp, and the `gdext_net.dll` fingerprint. **Not GM-gated** — the point is to ask a tester to read it back. The same line is written into `debug.log`'s header, and the sha alone shows bottom-right on the login screen. A DEBUG export (the editor's Export dialog ticks "Export With Debug" by default) reads `<sha>-debug` with a `debug export` line, and the footer turns amber: never a build to send; the command on record uses `--export-release`. Since 2026-11-09. |
| **[GM]** `/testpanel` (or `/gm`) | Show/hide the dev Test Panel. It only mounts for GM accounts, so a normal player gets "not available". Deliberately a command, not a keybind. |
| **[GM]** Test Panel FACTIONS (GM) | One slider per faction; Set sends `DevSetFaction` and sets YOUR OWN standing with it to that value (GM-only, audited; a plain account's request is ignored). The labels follow the server's updates. Since 2026-10-23. |
| `/items <substring>` | List registry items matching a substring (no spawn; pairs with `/give`). |
| **[GM]** `/give <item name> [count]` | Spawn a registry item into your inventory (server-recorded). Needs a name matching ONE item. |
| **[GM]** `/heal <amount>` | Dev self-heal via the server `HealSelf` path. |
| **[GM]** `/damage <amount>` | Dev self-damage via the server `DamageSelf` path. |

The **Test Panel** (client debug tool) exposes the same dev actions as buttons (Full Heal, Level Up,
Grant 250 XP, Give Selected Item, Spawn Normal/Named, Despawn All Enemies, give-coins, Trigger
Death, Fling 5 m / 20 m, the FACTIONS (GM) sliders, and on the flight client Fly / Land). Every
one of those goes to the server and is **[GM]**-gated and audited there. Client-side and not
gated: time-of-day, and **Obstacle Outlines** (draws every obstacle prism: red stops a body, blue
blocks sight only; a view of the client's own copy of the file, which `check_obstacle_lockstep.gd`
holds equal to the server's). Note: Full Heal fills the bars optimistically client-side even when
the server refuses it (a display lie that self-corrects), so it can look like it worked for a non-GM.

**Every [GM] command that reaches the server is recorded** in the GM action audit log (read it with
`admin_report`), and a command that cannot be recorded is refused rather than run. The budget is
generous (a burst of 128, then 8 a second), so ordinary use never meets it; a script hammering dev
commands gets "Dev commands are rate limited; that one was not run."

---

## 4. Keybinds

Fixed keys (in code):
| Key | Action |
|---|---|
| `` ` `` (backtick) | Toggle the debug console (`ESC` closes; `/console` is the fallback). |
| `Enter` | Open / send chat. |
| `/` | Open the chat line with `/` already typed, ready for a command. Not rebindable. |
| `Tab` (chat line open) | Cycle tell reply targets: an empty line becomes `/tell <newest sender> `, and on a tell it moves to the next older sender, keeping the message. With the chat line closed, Tab is still Cycle Target (rebindable). |
| `1`–`0` | Hotbar slots 1-10. |
| `Space` twice (GM) | Toggle flight (`/fly`); in flight Space climbs. `Shift` descends and `Ctrl` boosts (the rebindable Fly Down and Fly Boost actions, read only by a GM's body in flight). |
| `Alt` + `1`–`0` | Spell-bar slots. |
| `F2` | Target group member 1. |
| Right-click (tap) | **World interact**: talk / vendor / bank on an NPC, loot a corpse or bag, inspect another player, mine a vein, use a station, skin a dead mob. A right-*drag* is still the camera. The old proximity-F interact is retired — the cursor must be on the object, deliberately (bot resistance). |
| Left-click | Target only (enemy, NPC, corpse). Never interacts. |

Window toggles (inventory, quest journal `J`, character, spellbook, crafting `K`, etc.) are input
**actions** and are **rebindable** in Options → Keybinds (`GameSettings.keybinds`,
`scripts/options_screen.gd`). The canonical control scheme lives in `docs/concepts/controls/`.
