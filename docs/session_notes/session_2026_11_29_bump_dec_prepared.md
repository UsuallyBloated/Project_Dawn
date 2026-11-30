# Session 2026-11-29 (the night of 11-28): the December bump prepared

The user, heading to bed: "Anything you want to knock out?" What I picked, said before
starting: get the next bump ready so the day itself is a fast-forward, as `bump/nov` was
prepared on 2026-11-02. Nothing was merged to a deploy branch, pushed (but these records),
deployed or exported for sending. **The zip to send is still `ade04e1` and the R720 still runs
`9a7c3ba`.**

## Where it is

| | Branch | Worktree | Tip |
|---|---|---|---|
| Server | `bump/dec` | `F:\Projects\server-bump` | `6fe7081` at the end of the night; `0e2ae0e` after the morning; `429f373` since the compiled minimum (below) |
| Client | `bump/dec` | `F:\Projects\Project_Dawn-bump` | `546cab3` at the end of the night; `99028cc` plus a merge of these records since the compiled minimum |

Each is the deploy tip (server `9a7c3ba`, client `242b7ae`) plus `feat/command-confirm` plus
`feat/vault-grammar`. All four merges were clean; on the client the one place two branches met,
`scripts/hud_chat_commands.gd` (the confirmations against the flight client's `_cmd_fly`),
merged by itself and `check_chat_commands.gd` holds both. Local branches, not pushed.

## What is on it besides the two merges

- **The bank soak** (server `971936f`, committed on `feat/vault-grammar` and merged in). The
  existing fuzz targets and the handler soak only reach the message handler, which queues a
  bank intent and nothing more; the code where a stack moves between the bags, the hand and
  the two vaults (`tick/banking.rs`) had its integration tests and the vault's own property
  test, and no randomized test of the step itself. Now:
  - `apply_item_bank`'s body is `item_bank_step`, on the three pieces of the world it touches
    (no line of the body changed), with a test-and-fuzzing-only `run_item_bank_ops` in front.
  - `world/fuzzing.rs::bank_sitting` builds a character beside the banker from the input's
    bytes (bags, pouches with things in them, the hand, both vaults) and plays moves, destroys
    and ticks of bank intents with any slot numbers and location strings a client could send.
    Every tick is held to four rules: **no item made or lost; every changed store marked for
    saving** (a store the next save misses is a dupe at the next login); **the ledger rows
    exactly what crossed** into and out of each vault; **each vault what a save and a load of
    it give back**.
  - The seeded soak `random_bank_sittings_never_make_or_lose_an_item` runs in every
    `cargo test`: 4,000 sittings, 70,397 bank ticks, 53,864 stacks crossing, about 7 seconds.
  - `fuzz/fuzz_targets/bank_sitting.rs` is the coverage-guided version (`fuzz/README.md`).
  - Twelve planted faults in the step and the vault, each caught by the soak: a store, a
    withdraw or a click that skips a dirty flag; a withdraw that keeps the stack in the vault
    (a dupe) or does not put back what did not fit (a loss); a ledger row miscounted, misfiled
    or reversed; a bag leaving by the quick withdraw; NO DROP into the shared vault; a lift
    that leaves a copy in the cell.
  - Nothing found in the vault's code by it.
- **Bump paperwork, on the client branch** (`546cab3`): the rules file drops its
  `(on feat/vault-grammar)` tags and names the soak under I1 and I2;
  `README_FOR_TESTERS.md` says what changed at the bank; `CHECKLIST_FOR_TESTERS.md` gains step
  17b (lift, place, a banked pouch) and step 11 names the server's invite line; both playtest
  sheets say they ride the one bump; the vault probe's row in `commands.md` (46 checks).
- **The server worktree's migrations re-checked-out as LF** (the branch's `.gitattributes` pin;
  a worktree made before the merge held 16 of 17 as CRLF).

## Verified on the pair

- Server `bump/dec`: `cargo fmt --check` and `cargo clippy --locked --workspace --all-targets
  -- -D warnings` clean (also with `--features fuzzing`); 499 unit tests (481 on the deploy
  branch), the migration tests, and 208 world tests (201 on the deploy branch, 207 on the vault
  branch, plus the confirmations' one).
- The DLL built from `server-bump` (`target-gdext`, `+crt-static`), copied into the client
  worktree.
- Client `bump/dec`: all 21 checks green with `-ServerRoot F:\Projects\server-bump`; all 31
  probes; a headless boot with no script error.
- A scratch export of the client (stamped `546cab3`, in the session's temp folder, not for
  sending) boots headless with no script error and passes `probe_vault_grammar.gd` and
  `check_wire_layer.gd` from inside the export, so the new scripts and the DLL are in the pack.

## The fuzz hour (WSL, on `6fe7081`)

Three targets for an hour each, side by side on the 24 cores: `bank_sitting` (14 jobs),
`handle_arbitrary` (7) and `decode_and_handle` (2).

07:00 to 08:00 UTC, **no crash, no timeout and no out-of-memory on any of the three**:

| Target | Inputs | Edges covered | Corpus kept |
|---|---|---|---|
| `bank_sitting` | 25.3 million sittings (each up to 64 steps) | 5,255 | 3,261 |
| `handle_arbitrary` | 32.0 million messages | 5,191 | 758 |
| `decode_and_handle` | 11.8 million byte strings | 6,467 | 982 |

The bank target's coverage was still creeping at the end (5,221 at seven minutes, 5,255 at the
hour), so a longer run would not be wasted there; the two handler targets were flat. The logs
are in WSL (`~/fuzz/dec_bank_sitting.log`, `~/fuzz/dec_handle_arbitrary.log`,
`~/fuzz/dec_decode_and_handle.log`); a finding would have been a file under
`~/fuzz/server/fuzz/artifacts/<target>/`, and there is none.

After it finished, the whole server suite once more on the final tip `6fe7081`: 499 unit, 208
world, the migration, ledger, persistence and auth tests, all green.

## The morning: migration 0020 approved, the three dead wire messages removed

The user, on the morning report: "yes to the migration, remove the dead wire messages".

- **Migration `0020` is approved.** The bump now waits only on the user's go for a day.
- **The three messages are gone**, on `bump/dec` in both repos, local only (server `b79e05e`,
  client `b8ff8a5`): `CancelCast`, `StackAll` and `TurnInQuest` out of `ClientWorldMsg` (86
  variants to 83), their tag constants out of `scripts/net/protocol.gd`, three lines out of the
  design sketch in `server_design.md`. Nothing sent or handled them. The five other intents
  with no handler (`Interact`, `DialogueResponse`, `StartCombine`, `StartMining`,
  `StartSkinning`) stay: unfinished, not dead.
- **It is a removal from the middle of the enum, not an append.** Every client message after
  `UseSkill` moved up by one, two or three places (`MoveItem` 34 to 31, `EnterWorld` 41 to 38,
  `BankMoveItem` 85 to 82). It rides the unshipped PD_W0032; the DLL was rebuilt from the new
  tip (`server-bump/target-gdext/release/gdext_net.dll`, md5 `4cc5cb5d...`) and copied into
  the client worktree. Any PD_W0032 DLL built before it is wrong for this server: the vault
  worktree's (a pair with its own server branch, so left alone) and last night's scratch
  export, which is deleted.
- **Found reading for it: the server has never refused an old zip.** The world protocol id is
  not a gate. The DLL never reads `WORLD_PROTOCOL_ID`; it takes the id from the connect token
  the server mints, so any client connects (the note in `protocol/src/world.rs` has said so
  since PD_W0025, and `net.gd` and `protocol.gd` say it too). The one refusal is the auth
  service's minimum client version, and the R720 still runs `min_client=0.1.0` (its boot lines
  of 10-25 and 11-09; the Oct 22 ask to set 0.2.0 in the host's `.env` was never done). So
  "PD_W00NN refuses the old zip", written on several bumps' records and in my own notes, was
  untrue: an old zip logged in and whatever its wire layer still shared with the server worked.
- **After this removal an old zip fails closed**, read in the code before the edit. Its
  `EnterWorld` byte (old place 41) is `CastFailBroadcast` on the new server, which needs a
  string, fails to decode and is dropped, so the connection never becomes `in_world`; every
  item, coin, bank, vendor, trade and group arm returns at once outside the world. The arms
  that gate on a finished `Connect` instead (the quest three, sit and stand, camp, respawn,
  the PvP and auto-split toggles) were each checked against what a stale client's bytes land
  on, and none matters: they fail to decode, or land on a dev-gated arm, or stand or camp a
  character that is not in the world (a stale bank deposit reads as `Camp`, a stale chat line
  as `Stand`). Had it got in, a dragged item (`MoveItem`, old place 34) would
  have read as `DestroyItem` of four to six of the stack, which is why this was worked out
  first. The server's wire note says so (`0e2ae0e`, a comment-only commit after the removal). The other way round is the same:
  this client's `EnterWorld` (place 38) is `EquipItem` on the server live today and fails to
  decode, so the new zip cannot get into the old world either.
- **It fails closed with no message**: the old zip logs in, picks a character and sits at a
  world that never loads. `CLIENT_VERSION` is 0.3.0 on the client branch (it refuses nothing
  by itself); for a clear "update your game" at login the host's minimum must be 0.3.0 too.
  Two ways, put to the user: the server compiles the minimum in, so the host's setting can
  only raise it (about ten lines and a test, nothing to remember on the R720), or
  `PROJECTDAWN_MIN_CLIENT_VERSION=0.3.0` goes into `/opt/projectdawn/.env` on bump day. Until
  they pick, the `.env` line is in the bump-day steps below.
- **Verified on the pair again**: `cargo fmt --check` and clippy clean (also with the fuzzing
  feature); 499 unit tests, 208 world tests, the migration, ledger, persistence and auth
  tests; all 21 client checks with `-ServerRoot F:\Projects\server-bump`; all 31 probes; a
  headless boot with no script error. Ten minutes of the three fuzz targets in WSL on `b79e05e`, the new
  layout: 2.0 million bank sittings, 3.0 million handled messages, 1.4 million decoded ones,
  no crash, timeout or out-of-memory, no artifact.
- The two sheets' prerequisite lines on the client branch (`3abbf3b`) now say what an older
  client meets on the bump's server; they had said it could not read the vault snapshot, and
  that it would print each confirmation twice.

## The same day: the minimum client version compiled into the server

The user, on the two ways to turn an old zip away: "go with 1, build it into the server".
Built on `bump/dec` in both repos, local only (server `429f373`, client `99028cc`).

- **Server.** `config::MIN_CLIENT_VERSION` (0.3.0) is the oldest client the auth service lets
  log in. `config::effective_min_client_version` is what `Config::load` uses: the compiled
  minimum, or the host's `PROJECTDAWN_MIN_CLIENT_VERSION` when that is higher. A lower host
  setting is overruled and `main` warns at boot (`... is below the minimum this build compiles
  in; the compiled minimum stands`), so a stale line in the R720's `.env` is seen and can be
  removed; `.env.example` no longer sets one. The refusal's line is what the old launcher will
  print after its error code: "this copy of the game is out of date (version 0.2.0; the server
  needs 0.3.0 or newer). Please get the newest build." The provisioning example says the
  compiled minimum instead of 0.1.0.
- **Client.** `tools/check_constant_lockstep.gd` holds `NetProtocol.CLIENT_VERSION` equal to
  the server's constant (52 pairs now), so a wire cut-over raises both or the check fails.
  Rule L4 in `invariants.md` ("A build that speaks an older wire is turned away at login")
  names it and the server's three tests. The tester README has a troubleshooting line for the
  refusal; the vault sheet expects `min_client=0.3.0` on the boot line and gains a row for the
  previous zip being refused (41 rows now); `server_operations.md`, `r720_host_setup.md` and
  the hosting sitting's cutover step say the `.env` setting can only raise the minimum.
- **What it is and is not.** The version is the client's own word: this turns an honest stale
  build away with a message. It is not a security control; a client that lies about its
  version meets what a stale wire layer meets and cannot get into the world. Every honest
  launcher meets the gate after a redeploy, because the restart drops its auth socket and it
  goes back to the login screen (`login.gd`, `_on_ws_disconnected`).
- **Tests.** `the_host_can_raise_the_minimum_client_version_and_never_lower_it`,
  `the_compiled_minimum_is_above_the_last_build_with_the_old_wire_enum` (unit) and
  `the_compiled_minimum_turns_the_previous_build_away_at_login` (the auth service over a real
  socket: 0.2.0 refused with the line, 0.3.0 logged in). Two planted faults each fail them
  (the host's lower setting wins; the constant left at 0.2.0); a client left at 0.2.0 is DRIFT
  in the lockstep check and a server without the constant is MISSING.
- **The real binary**, booted three times in a scratch folder on a scratch database: host
  setting 0.1.0 gives `min_client=0.3.0` and the warning, unset gives `min_client=0.3.0`, 0.9.0
  gives `min_client=0.9.0`.
- **Green on the pair**: fmt and clippy; 501 unit tests, 5 auth, 208 world, the migration,
  ledger and persistence tests; the DLL rebuilt from `429f373` (md5 `48848375...`) and copied
  in; all 21 client checks with `-ServerRoot F:\Projects\server-bump`.
- **For the hosting branch's merge-forward:** `config.rs`'s `load` changed here and there, so
  expect a small conflict; its client says 0.2.0 and must say what the server's constant says.

## Bump day, on the user's go

Migration `0020` was approved on 11-29. It is forward-only: an older binary refuses to boot on
the migrated database, so there is no rolling back to `9a7c3ba` without restoring the backup.

1. If either deploy branch has moved, merge it into `bump/dec` and re-run the suite and the
   checks. Otherwise both deploy branches `merge --ff-only bump/dec`, pushed by name.
2. In `F:\Projects\server`: `git ls-files migrations | xargs rm -f`, then
   `git checkout -- migrations/` (once per Windows checkout; the guard test fails otherwise).
3. The DLL into the main client checkout (`server-bump/target-gdext/release/gdext_net.dll`,
   or `addons/gdext_net/build.ps1`), `check_all.ps1`, the export (`--export-release`, the
   stamp line), the zip.
4. On the R720, everyone logged out: the usual pull and build, `systemctl stop`, **the
   `world.db` backup** (`backup.sh`, the line in `server_operations.md`, "Backups"), the `cp`,
   `systemctl start`. Nothing to type for the client version: the server compiles its minimum
   in. The boot shows `dev_cmds=false`, the new `build=`, `min_client=0.3.0`, no migration
   error and `ledger check mismatches=0`; a warning that `PROJECTDAWN_MIN_CLIENT_VERSION` is
   below the compiled minimum means the host's `.env` still names an older one, harmless, and
   the line can come out.
5. The new zip to the testers in the same hour: an old zip is now told at login that it is out
   of date, and the new zip cannot get into the old server's world.
6. `vault_grammar_checklist.md` (40 rows, one seat plus a second character on the account) and
   `command_confirm_checklist.md` (26 rows, two seats).
7. Afterwards: `feat/public-hosting` merges the deploy branch forward, places
   `BankMoveItem` in `intent_class` and drops the three removed messages' arms from it
   (`handlers.rs` there names `StackAll`, `CancelCast` and `TurnInQuest`, so the merge will
   not compile until it does); the feature branches and their worktrees can go.

## Still the user's

- Migration `0020`: **yes, 2026-11-29.**
- The four calls made in the vault build (a bag moves by hand only; a carried bag opens on a
  right click at the bank; a stale click is corrected with no chat line; the migration's
  number).
- The three dead wire intents (`StackAll`, `TurnInQuest`, `CancelCast`): **removed on
  `bump/dec`, 2026-11-29**, on the user's word.
- How an old zip is turned away at login: **the compiled minimum, built 2026-11-29** on the
  user's word.
- When.

## Notes for the next session

- The integration suite was not run while the fuzzers held every core (its timing tests would
  have been starved); its final run on `6fe7081` came after, and is recorded under the fuzz
  hour above.
- The client's `bump/dec` had the deploy branch (tonight's records) merged into it last, so it
  was 0 behind when the night ended and the bump is a fast-forward; its tip is therefore one
  merge past the `546cab3` named above. Records written later put it behind again: merge the
  deploy branch into it first.
- `fuzz/Cargo.lock` had fallen behind the server crate (the `sha2` dependency of 11-04); it is
  caught up in `971936f`.
- Read while building the soak, no change needed: a trade offer never names the hand (a
  cursor offer parks the stack in a slot first), and the trade commit re-checks that an
  offered bag is still empty, so the bank's placer filling an offered pouch cannot ride a
  trade; a quick deposit from inside a held bag (`bag_255`) is refused by `destroy_at` before
  the vault is touched.
