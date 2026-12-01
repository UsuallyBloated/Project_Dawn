# Session 2026-11-30: the December bump

The user: "Go ahead with the bump". Everything that was prepared on `bump/dec`
(`session_2026_11_29_bump_dec_prepared.md`) is now on the deploy branches, in a zip, and live
on the R720 since 14:09 UTC the same day.

## What moved

| | Before | After |
|---|---|---|
| Server deploy branch | `9a7c3ba` | `429f373`, pushed |
| Client deploy branch | `94e8831` | `05ccfdd`, pushed |
| The zip to send | `ade04e1` | `builds/ProjectDawn-alpha-05ccfdd.zip` (41,825,672 bytes) |
| The R720 | `9a7c3ba` | `429f373` since 14:09 UTC (see "Deployed") |

Neither deploy branch had moved since the pair was verified, so both were a
`merge --ff-only bump/dec`, pushed by name.

What rides it: the vault in the cursor grammar (wire `PD_W0032`, migration `0020`), the
command confirmations, the three dead wire messages removed, and the minimum client version
compiled into the server (0.3.0).

## Checked on the deploy checkouts, before the push

- `F:\Projects\server`: `migrations/` re-checked-out once (the LF pin), tree clean, then the
  whole suite with `cargo test --locked`: 754 tests, none failed (501 unit and 1 ignored, 1 in
  `admin_report`, 5 auth, 5 persistence, 3 ledger, 2 migration, 208 world, 29 protocol).
- `F:\Projects\Project_Dawn`: the DLL from `server-bump/target-gdext/release/` (md5
  `48848375...`, built from `429f373`) into `addons/gdext_net/`, a headless `--import` for the
  class cache, then `check_all.ps1` with its default server root: all 21 checks passed.

## The export

From the main checkout clean at `05ccfdd`: `[BuildStamp] stamped 05ccfdd
(2026-11-30T13:48:56)`, `--export-release`, no dirty or debug mark. The zip holds the exe, the
console exe, the DLL and the two tester files, in a `ProjectDawn-alpha/` folder as before.

The zip was then unpacked to a scratch folder and run from there:

- A headless boot of 300 frames: exit 0, no script error.
- The `debug.log` header reads `Build 05ccfdd | branch fix/xp-leveling-overflow | ... | gdext
  48848375 (4544512 bytes)`.
- `probe_vault_grammar.gd` and `check_wire_layer.gd` run from inside the export: both pass, so
  the new scripts and the rebuilt DLL are in the pack.

## The migration, rehearsed

The final server binary from the deploy checkout was booted on a copy of the dev database
(`F:\Projects\server\world.db`: at migration 11, 26 accounts, 137 characters, 24 vault rows),
with a throwaway key and its own ports:

- Boot line: `build="429f373" ... min_client=0.3.0 dev_cmds=false rate_limit=true roamers=on
  terrain=400x400 cells of 10 m, floor 0, hash f569ade0c331 obstacles=45620 prisms (30512
  walk, 32976 sight), hash c4df3370b3ca`.
- Migrations 13 to 17 and 20 applied with no error; `ledger check mismatches=0`.
- The vault tables have the new `bag_slot` column and the same 24 rows; character items,
  characters and accounts unchanged; `integrity_check` ok, no broken foreign key.

The R720's database is at migration 17, so it applies `0020` alone.

## The R720 steps (the user's)

Everyone logged out first. Migration `0020` is forward-only: the old binary will not boot on
the migrated database, so the backup is the only way back.

```
sudo -u projectdawn -H bash
cd /opt/projectdawn/src && git pull && cargo build --release
exit
sudo systemctl stop projectdawn
cd /tmp
sudo -u projectdawn env PROJECTDAWN_DB=/opt/projectdawn/world.db PROJECTDAWN_BACKUP_DIR=/data/projectdawn-backups /opt/projectdawn/src/scripts/backup.sh
sudo -u projectdawn cp /opt/projectdawn/src/target/release/projectdawn-server /opt/projectdawn/projectdawn-server
sudo systemctl start projectdawn
journalctl -u projectdawn -n 30 --no-pager
```

The backup must end with `backup complete: <path>` before the copy. The boot must show
`build="429f373"`, `min_client=0.3.0`, `dev_cmds=false`, no migration error and `ledger check
mismatches=0`. A warning that `PROJECTDAWN_MIN_CLIENT_VERSION` is below the compiled minimum is
harmless: the host's `.env` still names an older version and the line can come out.

To go back: the restore in `docs/deployment/server_operations.md` ("Restoring") with the backup
taken above, and the old binary (in the source tree, `git checkout 9a7c3ba`, build, copy)
before the start.

## Between the push and the redeploy

- Until the redeploy the R720 runs `9a7c3ba`: `ade04e1` plays as before, and `05ccfdd` logs in
  but cannot get into the world.
- After it, `05ccfdd` is the only build that logs in; `ade04e1` is told "this copy of the game
  is out of date (version 0.2.0; the server needs 0.3.0 or newer). Please get the newest
  build."

So the zip goes to the testers in the same hour as the redeploy, not before.

## Deployed

The user redeployed the same day and pasted the journal:

- The stop, 14:08:07 UTC: `stop signal: saving everyone and closing the world connections=0
  pending_saves=0`, then `world closed saved=0 unsaved=0`. Nobody was online. The old process
  had run 4 days 21 hours.
- The start, 14:09:06 UTC: `starting projectdawn-server build="429f373" ... min_client=0.3.0
  dev_cmds=false rate_limit=false roamers=on terrain=400x400 cells of 10 m, floor 0, hash
  f569ade0c331 obstacles=45620 prisms (30512 walk, 32976 sight), hash c4df3370b3ca`.
- No migration error (the server does not start past a failed one), `loaded persisted corpses
  count=14`, `ledger swept ... carried=82 deleted=112`, `ledger check mismatches=0`.
- Two warnings, both expected: `PROJECTDAWN_MIN_CLIENT_VERSION is below the minimum this build
  compiles in ... asked=0.1.0 in_force=0.3.0` (the host's `.env` line can come out), and the
  `PD_NO_RATE_LIMIT=1` notice (the user's tailnet decision of 2026-09-17).

The paste was the journal only, so the backup's `backup complete` line was not seen here.
Confirmed that evening from a listing of `/data/projectdawn-backups/`:
`world-20261130-140840.db`, 479,232 bytes, written at 14:08:40 UTC between the stop and the
start and the same size as the 04:00 nightly, so it is the database as it was before `0020`.
The nightly files run back to 11-23 (7 days kept). The prune deletes `world-*.db` older than
7 days, so this one goes on about 12-08 unless it is copied to a name that does not start
with `world-`. The user copied it the same evening to
`/data/projectdawn-backups/pre-0020-20261130.db` (the `cp` returned with no error), which the
prune leaves alone.

The zip to send is `ProjectDawn-alpha-05ccfdd.zip`; `ade04e1` is refused at login from now on.

## The public-hosting branch, merged forward

Done after the boot was confirmed. Both repos' `feat/public-hosting` are 0 behind the deploy
branches and pushed: server `6081df4`, client `142d849`.

- Server: one conflict, in `tests/auth_smoke.rs` (the branch's starter takes a policy, the
  deploy branch's takes a minimum client version; both are now thin wrappers over one
  `start_server_full`). `intent_class` places `BankMoveItem` on the inventory budget and no
  longer names the three removed messages. `config.rs` merged with no conflict. fmt and clippy
  clean; 778 tests, none failed (516 unit, 12 auth, 210 world).
- Client: no conflict, and `CLIENT_VERSION` was already 0.3.0 from the merge (the branch had
  never changed that line). The DLL from `server-bump`, a headless import, then all 22 checks
  green with `-ServerRoot F:\Projects\server-hosting`.

### Found: the hosting build refused to boot on the host's database

The cutover was rehearsed by booting the merged hosting build on the copy of the dev database
that the deploy build had just taken to migration `0020`, which is the R720's state now. It
stopped with `Error: migration 13 was previously applied but has been modified`.

- Cause: the 11-06 merge across the November bump (`df46291`) reworded a comment in
  `migrations/0013_hunger.sql` to explain the invites migration's renumbering. sqlx checksums
  each migration by its bytes, and the R720 applied `0013` from the deploy branch's file on
  2026-10-13.
- Why nothing caught it: every test on the branch migrates a fresh database.
- It fails closed: the server stops before touching anything. But cutover day would have met
  it with the old build already stopped.
- Fix (`6081df4`): the file is the deploy branch's bytes again; the two branches' `migrations/`
  now differ only by `0018` and `0019`.
- After the fix: the build boots on the same copy, applies `0018` and `0019` after `0020`
  (sqlx takes an unapplied lower number without complaint), keeps the 24 vault rows,
  `integrity_check` ok, `ledger check mismatches=0`; the suite is green again on `6081df4`.

Recommended the same hour: a test that pins the hash of every shipped migration, so an edit to
one fails `cargo test` on every branch. The user: "yes to the test". Next section.

## The guard: every shipped migration is pinned to its hash

Server `df9a343` on the deploy branch, pushed; test code and one paragraph in
`server_design.md`, no server code, so the R720 needs nothing.

- `every_shipped_migration_keeps_its_bytes` (`tests/migrations.rs`, which is
  `tests/vault_migration.rs` renamed, since it now holds all three tests about the migration
  files) holds two copies to a table of SHA-384 hashes: the files in `migrations/` as they are
  on disk, and the copy `migrate!` embedded in the build. The hash is the value sqlx stores in
  `_sqlx_migrations.checksum`, so the table can be read against any migrated database.
- It fails on three things: a shipped migration whose bytes changed, a shipped migration that
  is gone (a database that applied it refuses a build without it), and a migration with no
  line. So a new migration adds its line in the same commit; the failure prints the line.
- The table was checked before it was trusted: the 17 hashes equal the checksums stored in the
  rehearsal database, whose migrations 1 to 11 were applied by builds from months ago and the
  rest by the deployed binary. The R720 booted `429f373` on its own database this morning,
  which is the same comparison made by sqlx itself.
- Three planted faults, each caught and then undone: one extra space in a comment of
  `0013_hunger.sql` (the incident itself; both copies reported it), the line for `0017`
  removed, and a line for a version with no file.
- Seen with the first planted fault: cargo rebuilds when an existing migration is edited (sqlx
  emits an `include_str!` per file), so the edit failed the test on the next `cargo test` with
  nothing else touched.
- On the deploy checkout: fmt and clippy clean, and the whole suite, 755 tests, none failed
  (this morning's 754 and this one: 501 unit and 1 ignored, 208 world).
- Rule S5 in `docs/reference/invariants.md` ("A migration that a host has applied keeps its
  bytes"), held by this test and the LF test; `check_invariants.gd` reads 30 rules, all held.

Merged forward to `feat/public-hosting` the same hour (server `cb01f30`, pushed, 0 behind;
fmt, clippy and the three migration tests run there), with the lines for `0018` and `0019`
added in the merge. Those two have been applied on no host, so
their lines may still change with their files until cutover; their hashes equal the ones the
rehearsed cutover database stored.

## The three merged branches, removed

The user: "remove the branches". `bump/dec`, `feat/vault-grammar` and `feat/command-confirm`
were ancestors of the deploy branch in both repos, existed on neither remote, and their six
worktrees held nothing but ignored build output (`target/`, `.godot/`, a copied DLL). Checked
first: `git status` empty in each, no process running from any of them, and the DLL built in
`server-bump` already copied into the main client checkout (`addons/gdext_net/` and `builds/`,
md5 `48848375...`).

- Removed with `git worktree remove` and `git branch -d` (which refuses an unmerged branch):
  `F:\Projects\server-bump`, `server-vault`, `server-confirm`, `Project_Dawn-bump`,
  `Project_Dawn-vault`, `Project_Dawn-confirm`.
- Left alone: every other branch and worktree (`feat/public-hosting`, `feat/scenery-generators`,
  `feat/ui-theme`, `feat/gm-flight` and the older merged ones).
- The next DLL is built from the main server checkout (`build.ps1`'s default).

## The host rebooted, 16:30 UTC

Ubuntu was asking for a restart (queued kernel updates; 62 packages pending at the login
banner). The user rebooted by the runbook's routine maintenance and pasted the result. No
pull, build or copy: the pin test is test code, so the binary is the one deployed at 14:09.

- The service started itself at 16:30:21 UTC with the same boot line: `build="429f373"`,
  `world_endpoint=100.93.108.112:7777`, `min_client=0.3.0`, `dev_cmds=false`, `roamers=on`,
  terrain hash `f569ade0c331`, `obstacles=45620 prisms ... hash c4df3370b3ca`.
- `wandering wildlife ... slots=66 animals=84`, `loaded persisted corpses count=14`, `ledger
  check mismatches=0`.
- `ledger swept ... carried=82 deleted=82` is this morning's 82 carry rows folded again and
  nothing else: a carry row is stamped with the sweep's cutoff, the cutoff had moved 2 h 21 min
  later, and no other row had aged past it (`db::fold_item_events_before`).
- The same two warnings as this morning (the `.env` line asking for 0.1.0, still there and
  still overruled; `PD_NO_RATE_LIMIT=1`).
- `/data` remounted (2.2T, 6.1M used, against 2.1M when the disk was empty: about a week of
  backups), and `/var/run/reboot-required` is gone.

Not shown by the paste: the stop's `world closed` line, and whether the 62 updates were taken
before the reboot.

Seen in the backup listing, not changed: the backup files are mode 644 in a directory the
operator's own account can list, while the live database sits in `/opt/projectdawn` (750,
the service account's). A backup holds everything the live database does, so the isolation
the runbook describes does not cover the copies. Harmless with one operator on a tailnet;
noted on the public-host hardening entry.

## The refusal, seen on the real host

That evening the user logged in to the R720 with the old standalone launcher
(`F:\Projects\launcher`, a separate Godot project from May whose `CLIENT_VERSION` was never
raised from 0.1.0), run from the editor, and sent a screenshot: "Error (version_mismatch):
this copy of the game is out of date (version 0.1.0; the server needs 0.3.0 or newer). Please
get the newest build." The first sighting of the line outside the tests. It is not the
vault sheet's row for the previous zip, which would read 0.2.0 (every zip from the October
bump to `ade04e1` carried 0.2.0, checked in git). The launcher is refused from now on; the
game has had its own login since, so nothing a tester holds depends on it.

## The new zip gets in, and the first health reading with the wildlife live

The user then logged in with the game's own login on the `05ccfdd` zip and pasted the journal
(18:32 to 18:38 UTC, one GM, GBKJN, char 58, flying the zone).

- `client connected (transport) ... char_id=58 account_id=2` at 18:32:03: version 0.3.0 is
  admitted and the world door opens on the new wire. This is the other half of the refusal.
- GM flight at 25, 100 and 10 m/s, each toggle logged with its position; `fly off` from 30,
  98 and 232 m with no damage and no death, as designed (`fall::harmless_drop`);
  `slope_refusals=0` throughout.
- `world health`, six windows: median 0.4 ms, 99th percentile 0.5 to 2.9 ms, worst 13.1 ms
  (the login's window), `over_budget=0` in all, checkpoints 2.4 to 5.2 ms. The last reading
  was 11-11 (median 0.5 ms, worst 19.1 ms, 54 mobs, two players), before the 4 km zone, the
  wildlife and the obstacle rule. It has not climbed. One player, so the wildlife sheet's row
  (`world health` with everyone online) is not this.
- `enemies_alive=124` (54 camp spawns and the 70 day animals), then `138` in the 18:38 line:
  the 14 night animals arriving at dusk, the design's numbers exactly.
- `enemy position fan sent=339` to `1108` a minute for 124 to 138 mobs and one player;
  `rtt_ms=50.0 packet_loss=0.0`.

Also read from it: the launcher's refused login an hour or two earlier left no line. The
auth service logs a refusal at debug (`auth/mod.rs`, `auth error`), and only a throttled
attempt at info. So when a tester says they cannot log in with an old zip, the journal shows
nothing. Suggested to the user: one info line for a version refusal (peer, the client's
version, the minimum), rate-limited, since the version check runs before the login limiter
and an unthrottled line would let anyone flood the journal on a public host. Built the same
evening; next section.

## The journal line for an out-of-date login

The user: "go ahead and add the log line". Server `2c66c8d` on the deploy branch, pushed;
**not on the R720**, which runs `429f373` until its next redeploy (no migration, no client
change, so it can ride any redeploy).

- `auth/mod.rs`: at the version check, `Login refused: the client is out of date` at info
  with `ip`, `client`, `min_client` and `unlogged_before`.
- A budget of its own, `RefusalLogBudget`: ten lines a minute for the whole service (not per
  address, so cycling addresses buys nothing), the rest counted and reported as
  `unlogged_before` on the next line written.
- It logs the parsed version, never the client's string. The parser ignores everything after
  a `-` or `+`, so the raw string can carry a line break and a forged log line.
- Unit test `refused_version_lines_are_bounded_and_the_unwritten_are_counted`, failing with
  the budget disabled. The whole suite on the deploy checkout: 756 tests, none failed.
- Against the real binary on a scratch database (throwaway key, local ports): thirteen old
  logins wrote ten lines; a version string carrying a forged line was logged as
  `client=0.2.0` with no forged text in the log; a current client with a wrong password wrote
  no line; the first line after the window rolled over read `unlogged_before=3`.
- Merged forward to `feat/public-hosting` (`45059e1`, pushed, 0 behind; one conflict, both
  sections kept; fmt, clippy and the whole suite there, 780 tests).
- The runbook's `min_client` paragraph and its triage table name the line.

### Deployed, 19:02 UTC

The user redeployed (pull, build, stop, copy, start; no migration, so no backup step) and
pasted the journal.

- The stop, 19:01:58: `connections=0 pending_saves=0`, `world closed saved=0 unsaved=0`. The
  GM had logged out cleanly at 18:40:36 (`client requested disconnect char_id=58`).
- The start, 19:02:51: `build="2c66c8d"`, `world_endpoint=100.93.108.112:7777`,
  `min_client=0.3.0`, `dev_cmds=false`, `roamers=on`, terrain hash `f569ade0c331`, obstacles
  hash `c4df3370b3ca`; `wandering wildlife ... animals=84`; `ledger swept ... carried=82
  deleted=82` (the same carry rows folded again); `ledger check mismatches=0`. The same two
  warnings.
- `loaded persisted corpses count=15`, one more than at 16:30. A player died between the end
  of the 18:38 paste and the 18:40 logout; only the GM was online. The books balance after
  it. The lines for that death were not in either paste. The user, later: "that was me that
  died. I ran off the side of the map. also something that we might need to look into". Read
  in the code that evening: the plate's edge is held for a flier and for nobody on foot or in
  the air, so a GM who lands on the edge mountains can step off the mesh and fall to the
  floor at y = 0. Only a GM can reach it. The finding and the proposed fix (hold every body to
  the plate, both sides) are a To-Do entry under World systems. Built later that evening: the
  section "The plate's edge holds every body" below.
- The new line, seen on the host at 19:05:45 UTC after one login from the old launcher:
  `INFO projectdawn_server::auth: Login refused: the client is out of date ip=<the dev box's
  tailnet address> client=0.1.0 min_client=0.3.0 unlogged_before=0`. The address is the one
  the SSH banner names as the last login's source, so the line identifies the machine.

## The plate's edge holds every body

The user: "go ahead, build it." Server `e3d0407` on the deploy branch, pushed (on the
R720 since 22:23 UTC, below); hosting `d16ed7e`; client `e34f5df` on the deploy branch,
not exported. No wire change, no DLL rebuild, no migration.

**Server.**

- `Terrain::on_plate`, `leaves_plate` and `hold_to_plate` (`world/terrain.rs`). A body that
  stands on the plate stays on it: a step that would carry it off ends at the edge
  (`clamp_to_plate`, flight's own clamp), and what is left of the step runs along the edge.
  The edge holds from the inside only. A body already off the plate is left alone, so the
  hold never moves anybody onto the map in one tick, and a target that is not finite holds
  the body where it is.
- `player_step` holds its target before the slope rule reads it, so a held step that slides
  along the edge onto a face is refused like any other. A hold is not a slope refusal.
- `tick/movement.rs`: the walking branch does not take a step a solid turns past the edge;
  the airborne branch holds the falling body's step, and again after a slide down a face or a
  turn round a trunk. A falling body comes down at the edge, on the mesh.
- Flight, the dead and mobs are unchanged.

**Client.** `player.gd` holds the body the same way on each physics frame's whole movement
(`_hold_to_plate`, after the blend toward the server and after a turn round a solid).
`_fly_clamp` shares the plate arithmetic; `_fly_terrain` is `_zone_terrain`.

**Tests.**

- Unit: `a_step_off_the_plate_ends_at_its_edge`, `the_plates_edge_holds_from_the_inside_only`,
  `the_plates_edge_is_on_the_mesh` (the held point has the mesh under it on the compiled
  ground and on every test ground: one rounding step past the edge and the ground is the
  floor, the very fall the hold prevents), and `nobody_steps_off_the_plate` (3,924 walkers
  round the compiled plate's edge with the real step).
- With a real client, on a raised ground of their own (`tests/world/falls.rs`):
  `a_walk_to_the_plates_edge_ends_at_the_edge` and
  `a_fall_toward_the_plates_edge_lands_on_the_plate`.
- Planted faults. The hold disabled: the two rule tests, the compiled-ground test and both
  client tests fail (the walker ended at x = -125.5 on the floor, the faller at -124.75).
  The falling hold alone disabled: the fall test fails and the walk test passes. Only the
  first of the falling branch's two holds removed: everything passes, so the guard after the
  slide carries a plain fall by itself; the first one is there so the face and floor tests
  read the ground at the edge, not the floor past it (no test pins that).
- `tools/probe_plate_edge.gd`, 9 checks, 7 failing with the body's hold disabled (the body
  ran to x = 23 and stood on the floor at y = 0).
- The whole server suite: 763 passed, none failed, fmt and clippy clean. All 21 client checks
  and the nine probes that drive the body or the ground.

**Found by the suite: the harness's ground was 400 m wide.** Six camp-walking tests failed on
the first run. They enter at x = -200, exactly the old test plate's edge, and walk to the
Bonepile's spawn at -216, where the zone's camp file has it; with the hold they stopped at
the edge. The default flat ground is now as wide as the zone (4 km), and the flight test
that flies to the edge brings a 400 m plate of its own.

**Flagged, not built.**

- A body that comes to rest on a face too steep to stand on at the very edge, the face
  falling away outward, has nowhere to slide and stays until it flies or ports. A GM-only
  spot; `/fly` gets out.
- A mob a GM dev-spawns past the edge is not held (mobs are not held; none can get there by
  itself).
- The GM's corpse out there cannot be reached by anyone now and expires by itself.
- No export: the body's half is cosmetic for a GM at the edge and rides the next zip.

### Deployed, 22:23 UTC

The user redeployed and pasted the journal.

- The stop, 22:22:57: `connections=0 pending_saves=0`, `world closed saved=0 unsaved=0`.
  Nothing else in the journal since the 19:05 refused login: nobody played in between.
- The start, 22:23:49: `build="e3d0407"`, `min_client=0.3.0`, `dev_cmds=false`,
  `roamers=on`, terrain hash `f569ade0c331`, obstacles hash `c4df3370b3ca`; `wandering
  wildlife ... animals=84`; `loaded persisted corpses count=15`; `ledger check
  mismatches=0`. The same two warnings.
- `ledger swept ... carried=85 deleted=108`, where the two boots before read 82 and 82. As
  the fold is written (`db::fold_item_events_before`: every row older than the cutoff is
  summed into a carry row stamped with the cutoff, then deleted), a later cutoff folds the
  82 old carry rows again plus whatever aged past 30 days since: 26 rows from 2026-10-31
  between 19:02 and 22:23 UTC, the evening of the item ledger's second sitting. The books
  balance after it, which is the check that matters. The rows themselves were not read.

## Then

- `gm_flight_checklist.md` section 10 (the R720 runs `e3d0407` since 22:23 UTC).
- `vault_grammar_checklist.md` (41 rows, one seat plus a second character on the account).
- `command_confirm_checklist.md` (26 rows, two seats).

## Also

- `CLAUDE.md`'s architecture paragraph said the wire protocol was `PD_W0024`; it says
  `PD_W0032` now.
- Both sheets' headers name the pair to run on.
