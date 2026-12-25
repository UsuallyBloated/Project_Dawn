# Session 2026-12-23: the live holes shipped ahead of the vehicles; a relog keeps its cooldowns

Server only. Merged and pushed to the server's deploy branch; waits on the R720 redeploy.

## 1. What the user said

On the report of vehicles slice 1c (the vehicles session, `feat/player-flight`, still local), which
listed the holes its reviews had found in the game that is live:

- "the live fixes ahead of vehicles: Go ahead."
- "relog/cooldown reset def needs to be fixed you can make note of it or fix it yourself."
- "Can the mob not traverse the rock? is the player standing on top of the rock?"
- "im also curious of the controls of the airship. i think it will be expensive in either money,
  materiels or both."
- Shipping the vehicles themselves: "understood." The airship model: "Understood, waiting for
  saturday."

## 2. What shipped

Server `1f83186`: 23 commits on `b4c4df5` (the valley build, live since 2026-12-23 00:44 UTC), on
the deploy branch, pushed. No wire change, no migration, no SQL, no zip, the minimum client
unchanged (0.10.0). The redeploy is the ordinary one; the boot line must read
`build="1f83186" min_client=0.10.0 dev_cmds=false roamers=on`, the terrain hash `a45ef5341205`,
the obstacles hash `c3b0578b0361`, `ledger check mismatches=0`.

The fixes were built first on the vehicles branch, where the reviews found the holes, and were
then proved apart from the vehicles on a copy of the deployed version (twenty-two commits, each
one a fix as it stands on the vehicles branch with the vehicle code left out). The twenty-third
is new today.

| Commits | What |
|---|---|
| `5896ce7`, `5436104`, `716291a`, `e1e4287`, `9b88646`, `74066e4`, `9cb9cfc`, `d94be02`, `1705873`, `1eee768` | **The perch rule (C5).** A mob that cannot reach its target is worth one second of blows, then evades, and after eight seconds goes home and heals, wherever the target stands (a rock, a roof, a bridge with ground under it, water, a cliff's lip) and whatever is done to it (a second player, a hop into its reach, a root, a stun, a charm). A held mob takes the walk to its target in its head, by its own steps. `9b88646` also carries rule C6: whatever lands on a mob is resented, only damage is credit, and a mob left alone goes home and heals. |
| `e7579f6`, `a47fe62` | **A step over a crest is taken (A5).** One run in 37 off a cliff stopped at its edge. |
| `b2efdee`, `0916cbd`, `4cd5b26` | **The lobby (A16).** A client that held back its EnterWorld walked the zone unseen, rested, trained and finished casts in there; a quit from the lobby was a fresh breath. From the lobby a character can come in or go, and nothing else. |
| `1e68bec` | **A hold holds in its tick (A17).** A root, a stun or a mez held a body only from its next Move. |
| `1f83186` | **A relog is no fresh set of cooldowns (S6).** New today, section 3. |
| `4351824`, `9c82f3e`, `f9db5e5`, `678a5f4`, `f8972f0`, `f906505` | The fuzz targets build again and CI checks the library as they build it; the world's clock keeps twenty ticks a second on Windows; two tests made exact (a swimming test, the interrupt charge); tests for C6. |

## 3. A relog keeps its cooldowns (`1f83186`)

Spell and skill cooldowns and the global cooldown are fields of the connection, and a connection
ends when its character leaves the world. A quit and a login were a fresh Gate (300 s), Evacuate,
Succor, Charm or Feign Death (60 s each), and a clean quit is instant (the user's decision of
2026-12-01, which stands).

`world/tick/cooldown_ledger.rs`, the shape of the air ledger in `tick/breath.rs`: when a
connection is reaped, whatever is still running is written to a map by character id; when the
same character connects again it is handed back. Because the handing back happens at the connect
and the writing at every reap, a login that goes no further than the lobby does not lose it. The
instants are the server's own, so a cooldown runs on while its owner is away. Entries whose
cooldowns have all run out are dropped at the next departure. In memory only: a restart forgets
it, with everyone out of the world.

Tests: four unit tests on the ledger; `a_relog_keeps_what_was_on_cooldown` in
`tests/world/durability.rs` with real clients (a Rogue's Evade refused after a quit, a login to
the lobby, a quit from there and a login; an Enchanter's second Gate refused after a relog, past
the global cooldown). Three faults planted one at a time each fail it: nothing handed back,
nothing written, spells left out of the handing back.

Not built: the client is not told, so a relogged gem draws as ready and the server's refusal is
the first the player hears of it (a wire message, so a bump). Buffs and debuffs still end at a
relog, as they always have.

## 4. Checked

- The copy of the deployed version with all 23: `cargo fmt --check` and clippy with
  `-D warnings` clean, with and without the fuzzing feature; 664 unit tests (1 ignored), 230
  world tests, protocol 29, the auth, ledger, migration and persistence suites.
- The same suite on the deploy checkout after the fast-forward, before the push.
- From the vehicles branch, where the same code runs under the vehicles: 84 planted faults each
  caught, a million keep-away fights on two seeds, 400,000 chases, 123,764 fights searched for
  on the zone's own rocks (none past its second; 186 of 144,814 were on the old code), two and a
  half hours of fuzzing with no crash.

## 5. The user's questions

**The leaning rock.** The finding was that about one chase in sixty on the valley's ground ends
with the mob standing under the edge of a leaning rock until it gives up. The player is not on
the rock: both stand on the ground, and the mob could get there by going round. Its straight
way runs in under the rock's overhang, where its feet fit and its head does not; the rule that
takes a mob round things looks for a way round a wall, not round a low ceiling, so it stops,
takes no damage while it stands there, and goes home after eight seconds. Nobody gains by it; a
player loses a mob that way now and then. Teaching it the way round is a change to the chase
rule and means the long soaks again: offered, not built.

**The airship's controls and price** (as built on the vehicles branch, not shipped). At the
wheel W A S D fly where the character faces (hold right-click and drag to turn her), Space
climbs, Shift descends; she does 12 m/s and turns 0.6 rad/s. Letting go of the wheel in the air
leaves her hanging where she is. Everyone else walks the deck with the ground's keys. A
right-click on her from the ground boards; `/board`, `/seat helm`, `/seat deck` and
`/disembark` do the same. She is bought from Hadrik as an Airship Bell for 1 gold 20 silver,
which is a testing price. **Direction (user): she will be expensive, in money, in materials, or
in both.** The number, and which materials, are the user's; materials wait on server-side
tradeskills.

## 6. Records

`CLAUDE.md` (eight Security entries), `docs/reference/invariants.md` (A5, A8 and C5 as the fixes
leave them; new A16, A17, C6 and S6; A12 to A15 are the vehicles' and arrive with them),
`docs/reference/commands.md` (four soak rows), `docs/playtest_notes/live_holes_checklist.md` (33
rows), `docs/schedule_detail.toml` and its outputs (rows b13, o8, v13).

## 7. Left

- **The user's:** the redeploy of the R720 at `1f83186`.
- `live_holes_checklist.md`.
- The vehicles branches take the deploy branches in again (the same fixes are on both, so the
  merge is the vehicles' own text wherever they differ, plus today's cooldown ledger).
- Not in this ship and not this session's: the interiors session's fix for a login on a pier
  (`fix/login-on-a-deck`), which waits on the user's word.

## 8. 2026-12-24: the login fix, and what the one redeploy now is

The user, asked whether to add the login-on-a-deck fix to the server's deploy branch: "Yes, add
the login-crash fix and push it". **It was already there.** The interiors session had pushed it
that morning on the user's word to it (`aafd980`, the same patch as `f22f7a9`: the two have one
patch id), and then merged the open doors build on top (`e8512e1`). Nothing was left to push for
the server. Checked here, not taken on trust:

- GitHub's deploy tip is `e8512e1` (`git ls-remote`), and `aafd980` and `1f83186` are both in it.
- The guard is in the code at the tip (`tick/session.rs`: the float height is used only when the
  body's floor is not above it, so `f32::clamp`'s limits never cross).
- The fix's test passes on the deploy checkout at the tip
  (`rooms::a_character_left_aboard_the_ship_comes_back_aboard`; the interiors keep it in
  `tests/world/rooms.rs`, not `sea.rs`).

**So the redeploy is no longer the ordinary one section 7 names.** A pull on the R720 builds
`e8512e1`: boot line `build="e8512e1" min_client=0.11.0 dev_cmds=false`, the terrain hash
unchanged (`a45ef5341205`), `obstacles=57941 prisms (46512 walk, 48330 sight, 275 doors), hash
db4793308c8d`; it needs the `b39dd2a` zip in the same hour, since `cfb46e4` and older are refused
at login from its first start. No migration, no SQL. `live_holes_checklist.md`'s header and setup
row now say so (they named `1f83186`, 0.10.0 and "no new zip").

**The vehicles branches are behind the deploy branch again**, by the login fix and the open doors
build (server: 44 files, about 11,000 lines). A dry run of that merge into the vehicles server
branch (`git merge-tree`, nothing changed) stops in eleven files: `protocol/src/world.rs`,
`gdext-net/src/lib.rs`, `config.rs`, `world/mod.rs`, `world/terrain.rs`, `tick/fanout.rs`,
`tick/mod.rs`, `tick/movement.rs`, `tick/state.rs` and the world tests' `main.rs` and
`common/mod.rs`. At that merge the vehicles take `PD_W0036` and a minimum client above 0.11.0, a
deck that moves must count as a door that moved (`Obstacles::door_moves`), and the login fix
arrives with it (not cherry-picked alone: the interiors moved its test, and a copy would be left
behind). Not started; it waits on the user's word.
