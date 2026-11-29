# Session 2026-11-29 (the night of 11-28): the December bump prepared

The user, heading to bed: "Anything you want to knock out?" What I picked, said before
starting: get the next bump ready so the day itself is a fast-forward, as `bump/nov` was
prepared on 2026-11-02. Nothing was merged to a deploy branch, pushed (but these records),
deployed or exported for sending. **The zip to send is still `ade04e1` and the R720 still runs
`9a7c3ba`.**

## Where it is

| | Branch | Worktree | Tip |
|---|---|---|---|
| Server | `bump/dec` | `F:\Projects\server-bump` | `6fe7081` |
| Client | `bump/dec` | `F:\Projects\Project_Dawn-bump` | `546cab3` |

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

## Bump day, on the user's go

Needs first: a yes on migration `0020` (forward-only: an older binary refuses to boot on the
migrated database, so there is no rolling back to `9a7c3ba` without restoring the backup).

1. If either deploy branch has moved, merge it into `bump/dec` and re-run the suite and the
   checks. Otherwise both deploy branches `merge --ff-only bump/dec`, pushed by name.
2. In `F:\Projects\server`: `git ls-files migrations | xargs rm -f`, then
   `git checkout -- migrations/` (once per Windows checkout; the guard test fails otherwise).
3. The DLL into the main client checkout (`server-bump/target-gdext/release/gdext_net.dll`,
   or `addons/gdext_net/build.ps1`), `check_all.ps1`, the export (`--export-release`, the
   stamp line), the zip.
4. On the R720, everyone logged out: the usual pull and build, `systemctl stop`, **the
   `world.db` backup** (`backup.sh`, the line in `server_operations.md`, "Backups"), the `cp`,
   `systemctl start`. The boot shows `dev_cmds=false`, the new `build=`, no migration error and
   `ledger check mismatches=0`.
5. The new zip to the testers in the same hour (PD_W0032 refuses the old one).
6. `vault_grammar_checklist.md` (40 rows, one seat plus a second character on the account) and
   `command_confirm_checklist.md` (26 rows, two seats).
7. Afterwards: `feat/public-hosting` merges the deploy branch forward and places
   `BankMoveItem` in `intent_class`; the feature branches and their worktrees can go.

## Still the user's

- Migration `0020`: yes or no.
- The four calls made in the vault build (a bag moves by hand only; a carried bag opens on a
  right click at the bank; a stale click is corrected with no chat line; the migration's
  number).
- The three dead wire intents (`StackAll`, `TurnInQuest`, `CancelCast`): not removed on
  `bump/dec`. The To-Do says they come off at the next bump; I asked alongside the vault
  offer and was not answered, so they stay until the user says.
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
