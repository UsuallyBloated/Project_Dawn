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

Recommended and not built (the user's call, since it goes on the deploy branch): a test that
pins the hash of every shipped migration, so an edit to one fails `cargo test` on every branch.

## Then

- `vault_grammar_checklist.md` (41 rows, one seat plus a second character on the account).
- `command_confirm_checklist.md` (26 rows, two seats).
- The branches `bump/dec`, `feat/vault-grammar` and `feat/command-confirm` and their
  worktrees are now behind the deploy branches and can go.

## Also

- `CLAUDE.md`'s architecture paragraph said the wire protocol was `PD_W0024`; it says
  `PD_W0032` now.
- Both sheets' headers name the pair to run on.
