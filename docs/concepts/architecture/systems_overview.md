# Systems Overview

What's built and how it hangs together — a per-system map of the client. This absorbs the
"what exists" knowledge that used to live in the completed (`[x]`) section of the root
`CLAUDE.md` to-do list. Dated history (what changed when, and why) lives in
`docs/session_notes/`; anything that crosses the wire is contracted in
`server/docs/server_design.md`.

This is a reference, not an exhaustive API. When in doubt, the code is truth.

---

## Built and live, not yet written up (2026-12-29)

A system is written up below when its playtest passes, and most of December's sheets wait until after the
door, so this page would otherwise be silent about half the world. Until then, this is where each one is
described. When one is ticked, write it up below and take its row out.

| System | What it is, in a line | Read | Sheet |
|---|---|---|---|
| The valley | The zone's ground, rocks, river, roads and camps, designed by Astra; scenery is placed as nodes | `docs/design/valley.md`, `docs/reference/placing_assets.md` | `valley_checklist.md` |
| Coldrun | The walled harbour town where new characters arrive, built by Blender generators | `docs/design/harbour_town_plan.md` | `coldrun_town_checklist.md` |
| Interiors and doors | Every building walked into, up its stairs; the doors are the server's (`world/doors.rs`) | `docs/design/interiors_and_doors.md` | `interiors_and_doors_checklist.md` |
| Vehicles | Griffon, ornithopter, gyrocopter, rowboat and an airship with a deck to walk on (`world/decks.rs`) | `docs/design/vehicles.md` | the three `vehicles_slice1*` sheets |
| Obstacles | Scenery stops bodies and spells on both sides, from one exported file (`world/obstacles.rs`) | `docs/design/obstacle_collision.md` | `obstacle_collision_checklist.md` |
| Standing on things, jumping | Any solid object can be stood on; the server simulates the jump | `docs/design/standing_on_scenery.md` | `standing_on_scenery_checklist.md` |
| Water | Swimming, air, drowning, the Swimming skill, rivers that carry you, the sea | `docs/design/water_and_swimming.md`, `rivers_and_currents.md`, `coast_and_ocean.md` | `swimming_air_checklist.md`, `coast_and_ocean_checklist.md` |
| Poses | Other players see you sit, crouch, swim, lie and fly | `docs/design/pose_relay.md` | `pose_relay_checklist.md` |
| Wandering wildlife | Animals and wolf packs that roam, some only at night (`world/roam.rs`) | `docs/design/wandering_wildlife.md` | `wandering_wildlife_checklist.md` |
| Creatures make room | Those striking one target stand round it (`world/entity/spread.rs`; merged, not on the R720 yet) | `docs/session_notes/session_2026_12_28_making_room_and_route_trial.md` | `making_room_checklist.md` |
| Creature and piece models | Astra's creatures, camps, harbour pieces and landscape | `docs/design/world_art_list.md` | `creature_models_checklist.md`, `harbour_pieces_checklist.md`, `camps_checklist.md` |
| The Gnome's animation | Clips chosen from how the body moves (`scripts/race_animator.gd`) | `docs/design/handoff_gnome_animation_2026_12_02.md` | `gnome_animation_checklist.md` |
| The UI, Rime Iron | One theme built from Astra's kit, every window rebuilt on shared pieces | `docs/session_notes/session_2026_12_21_ui_rime.md` | `ui_rime_checklist.md` |
| The sky | Sun, moon phases, named stars, clouds, one shader | `docs/design/sky_and_solar_system.md` | `valley_checklist.md` section 6 |
| Lamplight behind walls | Room lamps light their own room (`scripts/zone/lamp_walls.gd`; merged, in the next zip) | `docs/session_notes/session_2026_12_28_lamp_walls.md` | `lamp_walls_checklist.md` |

The rules each of these must keep are in `docs/reference/invariants.md`.

---

## Combat

- **Auto-attack:** `Combat._on_auto_attack()` fires on a timer. `MELEE_RANGE = 3.0` m;
  `RANGED_RANGE = 25.0` m when `ItemData.is_ranged`. Ranged damage uses the DEX bonus,
  melee uses STR. Each landing hit calls `WeaponSkills.try_advance()`. Magic numbers
  (ranges, evasion, crit constants) are named consts at the top of `autoloads/combat.gd`.
- **Dual wield:** an off-hand timer fires when the off-hand weapon slot is occupied; +20%
  miss penalty on off-hand swings, which also call `try_advance("dual_wield")`.
- **Critical hits:** auto/skill crits scale with DEX (0–30%); spell crits scale with INT
  (0–20%). Both roll a 1.5–2.0× multiplier and log with the bright-gold `MsgType.CRIT`.
- **Procs:** `ItemData.proc_chance/proc_damage/proc_damage_type/proc_name`;
  `Combat._try_fire_proc()` rolls on every main- and off-hand hit, with elemental FX + a
  combat-log line.
- **AOE:** `SpellData.TargetType.AOE` → `Combat.deal_aoe_spell_damage()` hits all enemies
  within a radius.
- **Elemental resistances:** enemies carry per-element resist values that reduce incoming
  spell damage; undead carry shadow resist, etc.
- **Damage shield (thorns):** attacker takes X damage when hitting the shielded target
  (Druid / Enchanter).
- **Enemy state machine:** IDLE → CHASE → ATTACK → FLEE/LEASH. Caster enemies kite at
  `caster_range`; healer enemies flee to spawn below `healer_flee_hp`. Relevant exports:
  `spell_damage`, `caster_range`, `flee_range`. Server-side, a mob's leash (how far it
  chases, and how far out it turns on something that hits it) is `leash` from
  `zone_camps.toml` or aggro x 2, floored at `MIN_LEASH_RANGE` (30 m, `world/mod.rs`) for
  any mob with an aggro radius, so nothing inside spell reach (25 m) can be nuked without a
  response (2026-10-06; aggro-0 dev dummies stay passive).
- **The CastSpell gate (server, hardened 2026-10-08, spell batch step 0):** in order, a
  cast is refused when the caster is dead (0 HP or `death_processed`), when the class or
  level is not eligible, when a timed cast's release falls outside its window (the bar must
  have run its length less 100 ms of jitter, and no more than `CAST_HOLD_GRACE_MS` 2 s past
  it, or the cast was being held), when an interrupt landed after the bar began (even in
  the same tick), when the caster moved more than 5 m since CastStart, when the spell is on
  cooldown, when the mana is short, and when the target pre-flight (`cast_target_refusal`)
  says no. The pre-flight is the one home of target resolution (since 2026-10-14): it
  returns a `ResolvedTarget` (a player, a mob, a pet, a corpse with its owner, or nothing)
  and the per-target-type arms act on it with no checks of their own, so a per-spell range
  or a new target kind is decided in one place. Every refusal is private and carries the
  server's true mana (`refuse_cast`);
  interrupts, silence and mez also fan to peers so the bar they drew cancels. Casting
  stands the caster. The pure timing and interrupt decisions are `world/cast_gate.rs`.
  **An interrupt costs mana (spell batch step 3, 2026-10-08, user call):** when a hit that
  did real damage interrupts a cast, `roll_cast_interrupt` takes the spell's mana cost times
  the fraction of the bar that had run (`cast_gate::interrupt_charge`; the server's own cast
  time, never the client's bar length, so a forged long bar cannot shrink it), capped at the
  mana held, and the caster alone gets the true `ManaUpdate` plus "Your concentration
  breaks: N mana lost." right behind the CastFail. A zero-damage or fully absorbed hit
  charges nothing (or a damage shield would be a mana-drain weapon), and a deliberate cancel
  never reaches the server, so it stays free. All five interrupt sites (enemy melee, PvP
  melee, PvP spell, both damage-shield reflects) pass the applied damage. The client refunds
  locally on the CastFail as before and settles on the ManaUpdate a frame later.
  **The global cooldown (spell batch step 4, 2026-10-08, user call):** after any accepted
  cast no spell may START for `GLOBAL_COOLDOWN` (2.0 s, `world/mod.rs`), stamped on
  `PerConnection::gcd_until` beside the per-spell cooldown. A timed cast is refused at its
  CastStart (handlers.rs: a private CastFail "You cannot cast again yet." plus the true mana,
  nothing cached, so its CastSpell fails the cast-time gate too; the caster loses no cast
  time), an instant cast at its CastSpell next to the per-spell cooldown gate. Bard songs are
  exempt on both sides (`Spell.is_song`, set on the six songs in `spells.toml` and compared
  by the lockstep check against the client's `is_song`): they neither start nor honour it,
  or twisting stops working. The client (`Spells.GLOBAL_COOLDOWN_SECS` 2.25 s, a quarter
  second longer so an honest player is never refused) refuses before any bar or mana, starts
  its countdown as a cast lands, clears it on a server refusal, and `hotbar.gd` greys every
  non-song gem for it, with a gem under a longer cooldown of its own keeping that one. A
  refused or interrupted cast starts no global cooldown. The point, besides feel: without it
  a modified client could fire every instant spell on its bar inside one second, metered only
  by each spell's own cooldown and the one-cast-per-tick rule.
  **Damage over time (spell batch step 5, 2026-10-08, user call):** `Spell.dot_dps` /
  `dot_duration` (Entangle, Dark Decay in `spells.toml`, the client's numbers). On a mob or
  pet the direct hit lands with the cast and `Entity::active_dots` carries the DoT (one per
  spell name, a re-cast refreshes), ticked by the AI sweep every `DOT_TICK_SECS` (3 s) for
  `dps x 3` per tick, whole ticks only; a tick builds the caster's aggro and threat (so an
  idle mob turns on them), breaks mez, fans the Hit and HealthUpdate to everyone and the
  caster's own "<spell> for N" line through the proc message, and a tick that kills goes
  through `kill_enemy`, the one kill step (XP via `award_kill`, quest credit, warder retreat,
  loot) that the spell arm now shares with it and with the two damage-shield reflect sites,
  so a mob finished off by Thorns pays like any other (it used to pay nothing; the reflect
  counts as the shielded player's or pet owner's damage). The kill step, like `award_kill`,
  pays nothing for an OWNED victim (a pet, a charmed mob): no XP and, since the step 5 review,
  no loot or coin on any path either; the melee and pet-kill paths had always rolled a
  warder's wolf table every free respawn, a bag two flagged accounts could farm. Anti-farming:
  `Entity::transition` to Leash or Dead clears every DoT, `apply_dot` refuses one while the
  mob is walking home and the home reset clears again (a DoT landed on the walk would tick on
  an idle mob that cannot acquire its caster beyond its leash: a kill from safety, caught in
  review), `wipe_hate` clears the caster's DoTs when they die or port, and `reap_connection`
  when they log out (a linkdead body keeps its DoTs for the linger; it can still be killed).
  Whole ticks are counted off the duration (`ticks_left`), so float drift between the two
  accumulators can never lose the last one (unit-tested at the real 20 Hz). On a PLAYER a DoT
  is an `ActiveBuff` with `BuffEffect::Dot`, ticked in the player buff sweep by elapsed time
  on the same cadence and fanned the same way, ended by `clear_player_dots_from` on the same
  three events; the death sweep handles a bearer at 0. **The target frame
  shows what is on a mob:** `Entity::status_pairs` (buffs, DoTs, and the crowd control as
  "Mesmerized" / "Rooted" / "Snared" / "Slowed") is the BuffSnapshot payload for every mob and
  pet, re-fanned by the AI sweep to the players who can see the mob whenever the set changes
  or a whole second passes on any entry (`last_status_fanned` holds "name:seconds", so a
  same-name refresh re-fans too); a body found at 0 HP with no tick to blame is killed
  through the same step rather than left standing;
  the client's `RemoteEnemyManager` routes it to `RemoteEnemy`, which mirrors the pet's buff
  surface, and `hud.gd`'s target frame reads it through the same icon row as a pet's or a
  peer's. Online the client no longer runs its own local DoT on a server mob (`spells.gd`).
  Reach (per-spell ranges 2026-10-19, the full 30 m 2026-10-27, playtested 2026-10-29):
  every targeted cast reaches `Spell.range` (0 = 30 m, `reach()`; hostile and friendly alike,
  also the resurrection's corpse and Evacuate's gather), the server's number exact (out of
  reach at 30.1) and the client checking the same number before the bar, so a target that
  walks out during the bar costs a free refusal ("Cast failed: That target is too far
  away."); the tooltip shows the spell's range; the leash floor is 35 m so no mob can be hit
  from beyond its own leash. One attack slow holds a mob at a time, strongest wins: in `Entity::apply_cc`
  a stronger slow replaces the holder, an equal one refreshes it, a weaker one is ignored,
  and the pre-flight refuses a weaker one at no cost.
- **The group share range (2026-10-08, user call of 10-05):** `GROUP_SHARE_RANGE` is 200 m
  (was 30) and covers the XP split, the quest journal tick and the auto-split coin drop; XP
  and journal credit also need the member alive (`!death_processed && hp > 0.0`, so a member
  killed in the same tick as the mob is already a corpse; a dead member gets no share and does
  not dilute the pool, which divides among the eligible members only; playtested 2026-10-07).
  The creditor is exempt from the range half only, so a pet owner may direct a kill from afar.
  **Whose kill it is** (2026-12-31, EverQuest's rule, `tick/kills.rs::credited`): the group's or the
  lone player's that did the most, a group for all its members did between them as it stands when
  the creature dies, paid through whoever of them did the most; and a blow counts for what it took
  off (`Entity::hurt_by`), not for what it rolled. Rule I8.
  A group-mate in town shares from the camps
  within 200 m of it, which the user accepted as the trade-off. Every new character is bound
  at the starter spawn from creation.
- **Hit reactions / VFX:** physical hits flash the mesh white; spell hits flash an
  elemental color + spawn an `OmniLight3D` burst at the impact point, via
  `enemy.flash_spell_hit(color)` from `Combat.deal_spell_damage()`. Color per type: fire
  orange, ice blue, lightning yellow, arcane purple, holy gold, nature green, spirit
  lavender, shadow dark-purple.
- **Death:** enemies and the player fall over rather than vanishing.

---

## Spells & casting

- **Cast flow:** `Spells.cast_spell(spell)` → optional cast bar → `_apply_spell()` →
  damage / heal / buff routed to the right system. Casting skills advance on cast;
  Channeling advances when a hit survives interruption.
- **Availability:** `SpellData.min_level` gates a spell; `setup_for_class()` filters
  `available[]` by class + level on every level-up.
- **Ranks:** `SpellData.rank` (1/2/3) + `SpellData.base_name`. `setup_for_class()` keeps
  only the highest accessible rank per base spell. Rank II ≈ lvl 6–12 (+40% power), Rank
  III ≈ lvl 14–16 (+90%). Discipline inherits from `base_name`, so rank variants need no
  separate `DISCIPLINE` entry.
- **Buffs route to `BuffManager`:** primary-stat buffs, HoT, DoT, absorb, haste, speed,
  clarity (MP regen), damage shield, stealth, lich form. Stat buffs apply directly to
  `PlayerStats` and undo on expire / death / zone change.
- **ALLY-target buffs cast on a peer** route through the server like heals. The 10 curated
  ally-castable buffs (`TargetType.ALLY` — Bless, Valor, Brilliance, Clarity, Strength,
  Gift of Insight, Spirit of the Bear, Spirit of Wolf, Haste, Thorns) skip the caster's
  local `BuffManager.add_*` when a `RemotePlayer` is targeted (`Spells._ally_target_is_remote`);
  the server applies them to the target conn (`tick.rs::apply_player_spell_buffs`, shared by
  the SELF and ALLY arms) and fans a `BuffSnapshot`. The recipient's
  `BuffManager.reconcile_with_server_snapshot()` is now **additive** — a snapshot buff it
  doesn't track locally is reconstructed from the spell definition by name
  (`Spells.get_spell_by_name`), so the buffed player's own `PlayerStats` + bar reflect it
  and the subtractive pass still undoes it on expiry/dispel. Self-cast (no target) keeps the
  local-apply path. Pet targets fall back to self for pure buffs (server pets have no
  replicated buff state yet); heals/HoTs still route to pets. Damage shields (Thorns,
  Spellshield, Rune/Primal Bond absorb) are self-only by design except Thorns, which is
  ally-castable.
- **Ports:** Gate, Succor and Evacuate are server moves (see "Respawn, bind points, and the
  death lock"); the client sends the cast and waits for the `Teleport`. The seven zone ports
  refuse: there are no zones to send anyone to.
- **Notable resolved spells:** Complete Heal (Cleric, self-heal for now), Torpor (Shaman),
  Clarity/Breeze (Enchanter), Haste (Enchanter), Spirit of Wolf (Druid/Shaman), Lich Form
  (Necromancer — skips HP regen, extreme MP regen), Gate (Wizard), Exsanguinate (Blood
  Mage — damage = min(drain, target.hp), converted to caster MP). Ranger (Ensnaring Roots,
  Camouflage, Hunter's Eye) and Witch Hunter (Spellbreak silence, Antimagic Ward dispel,
  Expose dispel) lines are in `data/spell_definitions.gd`.

---

## Status effects & control

- **Stun:** `SkillData.EffectType.STUN` → `enemy.stun()`; stunned enemies skip the whole
  physics state machine (no move, no attack). Shield Bash (Warrior/Paladin/Shadow Knight).
- **Slow:** `enemy.apply_attack_slow()`; attack cooldown scaled by `(1.0 + slow_amount)`.
  Shaman/Enchanter "Slow"; Torpor and some Bard songs also slow.
- **Root:** `enemy.root()`; blocks movement in `_tick_chase()` while still allowing attack.
  Ensnare (Druid), Immobilize (Enchanter).
- **Silence:** Witch Hunter Spellbreak (`silence_duration`).

---

## Active skills

- `Skills.use_skill(skill)` resolves via the `SkillData.EffectType` enum
  (STUN, FEIGN_DEATH, STEALTH, …). Defined in `scripts/skill_definitions.gd`.
- **Feign Death (Monk):** 80% success; all grouped enemies de-aggro via
  `feign_death_deaggro()`.
- **Sneak & Hide (Rogue):** `BuffManager.add_stealth()`; enemy aggro range vs. stealthed
  players is reduced; breaks on attacking.
- **Track (Ranger):** `scripts/track_window.gd` lists enemies within 60 m (name / level /
  distance), refreshing every 2 s.

---

## Passive skills

- `WeaponSkills`, `ArmorSkills`, `CastingSkills` all extend
  `autoloads/passive_skill_tracker.gd` (shared `try_advance()`).
- Weapon skills (1H Slashing, Piercing, 2H Blunt, Defense, Dodge, Archery, Dual Wield,
  Hand to Hand…) train through use; per-class caps at lvl 60 in
  `data/weapon_skill_definitions.gd`; higher skill = better hit/damage. Shown live in the
  character window's Combat Skills section.
- Casting disciplines (evocation, alteration, channeling, …) advance on cast / surviving
  interruption.

---

## Progression & sustain

- **PlayerStats** owns HP/MP/stamina, STR/AGI/INT/WIS/CON(/CHA), race/class, bind point.
  **Level and XP are server-authoritative** as of the corpse epic's Slice 0 (see "Death,
  corpses & resurrection" below); the client mirrors what the server sends.
- **Meditation:** sitting applies 5× HP/MP and 3× stamina regen multipliers in `regen.gd`;
  movement or acquiring a target auto-stands (`player.gd`, `Regen._on_target_changed`).
- **Food & drink:** `ItemData.is_food/is_drink/food_hp_regen/food_mp_regen/food_duration`;
  right-click in inventory calls `add_food_buff` / `add_drink_buff`; regen stacks
  additively on top of meditation. (Planned rework: gate base regen instead of stacking —
  see the to-do.)
- **Bind points:** server-authoritative since 2026-08-12 — see "Respawn, bind points, and the
  death lock" below. The client keeps no bind of its own (its offline bind went with the offline
  game, 2026-11-01): the server decides where you respawn and teleports you. XP loss is logged to the combat log.
- **Group XP:** split on the server at the kill (`tick/kills.rs`, `award_kill`), among the
  members who are alive and within 200 m; the client shows what `XpGained` says.

---

## Death, corpses & resurrection

The EverQuest corpse-run epic (design + as-built deviations:
`docs/design/corpse_and_resurrection_plan.md`). Shipped in four slices, wire PD_W0018 to
PD_W0022. The locked model: gear stays on your corpse, you respawn naked, XP loss can de-level
you, unretrieved gear is lost for good, and a Cleric/Paladin res refunds part of the loss.

- **Server-authoritative XP + leveling (Slice 0, PD_W0018).** `world/progression.rs` owns xp and
  level. `award_xp` is the single choke point that mutates `conn.xp`, resolves a level up *or
  down*, and fans `XpGained` (private, with authoritative current/to-next) plus `LevelUp`. The
  client mirrors and applies the same per-level intrinsic stat deltas from a lockstep table
  (`char_data::level_gains` vs the client's `CLASS_LEVEL_GAINS`, anchor-tested); only the delta is
  added, never an overwrite, so gear/buff bonuses survive. This closed the old "client leveling is
  provisional / a HealthUpdate rolls back a level-up" drift.
- **The XP curve.** Cubic level cost (`char_data::xp_to_next_for`) plus EQ's *quadratic* per-kill
  award (`kill_xp = mob_level^2 * ZEM * 3.5`, `ZEM_NORMAL = 75`), which keeps kills-per-level
  roughly constant (~11 on an even con). Replaced the old geometric x1.5 curve that saturated i32
  around level 43. Per-zone ZEM is a later content pass. See
  `docs/design/everquest_xp_curve_reference.md`.
- **Death penalty.** `DEATH_XP_LOSS_FRACTION = 0.05` (5% of the *current level's XP band*), and the
  loss **cascades past the level boundary with no per-death cap**, so repeated deaths keep
  de-leveling you. Levels 1 to 4 are exempt and no cascade can drop you below
  `DEATH_PENALTY_FLOOR_LEVEL = 5` (the grace line and the floor are the same line).
- **The corpse (Slice 1, PD_W0019).** `world/corpses.rs`: a corpse is a **persisted, owner-only
  `LootBag`**. On death your gear (equipped + bags) and **carried coin** move onto a corpse at the
  death spot and you respawn naked (banked items/coin are never touched). It survives a server
  restart (`db::{save_corpse, load_corpses, delete_corpse}`, migrations `0007_corpses.sql` /
  `0008_corpse_resurrection.sql`). Ids are minted from the loot-bag partition so despawn/AOI route
  exactly like a bag; a corpse is told apart on spawn by the dedicated `CorpseSpawn` message. The
  boot loader advances the shared `NEXT_BAG_ID` past the max loaded corpse id
  (`loot::reserve_bag_ids_through`) so a fresh bag can't reuse a corpse id.
- **Harsh decay.** `corpses::CORPSE_LINGER_SECS` (**7 days / 604800 s** as of 2026-07-17, off a
  300 s test value; Phase 4 sets the considered production value). On decay the corpse despawns and
  its row + items are deleted: unretrieved gear is gone for good. The characters of one account
  leave `corpses::MAX_OLD_CORPSES_PER_ACCOUNT` (10) bodies besides the newest (2026-12-30): one more
  and the one worth the least goes, a deleted character's before any other, and its owner is told.
  Distinct from
  `mod.rs::ENEMY_DESPAWN_LINGER_SECS` (5 s), the unrelated hold-at-death-pos for slain *mobs*
  (renamed off the once-shared `CORPSE_LINGER_SECS` name 2026-07-17).
- **Respawn (client-driven, gated).** On death you respawn immediately to ~25% HP / 25% MP / 50%
  stamina, in place (no server-side bind yet; see the To-Do). The client sends `Respawn`, but the
  server honors it **only when `conn.death_processed` is set** — the death path sets that flag
  alongside `hp = 0`, and `Respawn` clears it. So a *living* player's `Respawn` is a silent no-op,
  closing exploit-audit finding 3 (spamming `Respawn` to floor HP at 25% for near-invulnerability).
  Integration-tested (`respawn_requires_being_dead`); playtested 2026-07-20.
- **CastSpell class/level gate.** The cast resolver (`world/tick.rs`) rejects a `CastSpell` unless
  the caster's class is in the spell's `classes` AND their level meets `min_level` — checked right
  after the `spells::lookup` and before any mana / cooldown / skill side effect, so a forged cast
  costs nothing and leaves no state. Closes the audit's "any class can cast any spell it can name";
  the resurrection (`CORPSE`) arm keeps its own copy as defense-in-depth. Every `spells.toml` entry
  is class- and `min_level`-tagged (invariant-tested), and `conn.class` matches the toml class
  strings (same field `skills::cap_for` keys on). Playtested 2026-07-22
  (`cast_class_level_gate_checklist.md`): the regression sweep passed with zero gate rejections in
  `server.log`. *(Note: a client-only spell is dropped earlier as "unknown spell" by `lookup`,
  before this gate — see the "client-only spell backlog" To-Do.)*
- **Attack weapon_path derived server-side.** The `Attack` message carries the weapon the client
  claims to swing, but the resolver ignores it and reads the equipped weapon from the server's
  equipment map — `PerConnection::equipped_weapon_path(is_offhand)`, main hand = slot 0, off hand =
  slot 1 (protocol `EquipSlot` order). All five consumers (the `calc_swing` damage roll, PvP +
  enemy range checks, out-of-range log, weapon-skill advance) use it. Empty slot = unarmed 1-4 fist
  / `hand_to_hand` swing. Closes audit finding 5 (a modified client claiming a heavier / ranged /
  wrong-skill weapon). Equipping only routes through the server `EquipItem` intent, so the map is
  authoritative; new characters start bare (`create_character` seeds no gear). Playtested 2026-07-23
  (`attack_weapon_path_checklist.md`).
- **Melee swing-rate limit (per-hand).** A per-connection, per-hand minimum interval between swings
  (`conn.last_swing_at[2]`, 0 main / 1 off) closes the attack-speed hack (no swing timer existed).
  For each `Attack` the resolver takes the equipped weapon's `weapon_delay`, computes the fastest a
  fully-hasted client could swing that hand (`min_swing_interval_secs` = `weapon_delay x handMult x
  (1 - MAX_HASTE) - grace`, floored 0.4s), and silently drops (`continue`, no Miss) a same-hand swing
  that arrives faster; the timer advances only on an accepted swing. Per-hand so dual-wield's two
  independent streams don't throttle each other; assumes max haste so hasted players never trip; only
  rejects "too fast" (the client sends an `Attack` only on a landed hit, no burst). Also rejects an
  off-hand `Attack` with an empty off-hand slot (a forged free fist-damage stream). Mirrors the
  client pacing in `combat.gd`. Playtested 2026-07-29 (`swing_rate_limit_checklist.md`); the only
  rejections observed were a proc weapon's client-driven second Attack (see server-authoritative
  procs below).
- **Server-authoritative weapon procs (PD_W0025).** On each accepted, landed melee swing the server
  rolls the equipped weapon's `proc_chance` (read from the server equipment map, so unspoofable) and
  folds `proc_damage` into that swing's own HP/aggro/death resolution — a proc killing blow runs the
  single death cascade once (credit + loot). Gated on the target still alive (no proc-on-corpse);
  flat 5% proc crit; no elemental resist (the server has no enemy-resist model). A private
  `ProcTriggered` wire message drives the client's named "<proc> for N (Critical!)" hit + elemental
  flash (`remote_player_manager._on_proc_triggered`); the mob HP drop is fanned to all via the
  combined HealthUpdate. Replaces the old client-driven proc (a second Attack that double-hit as a
  full weapon roll). `proc_damage_type` is authored in the client's SpellData enum space
  (`proc_damage_type_to_wire` bridges it; Flamebrand corrected ICE->FIRE). Playtested 2026-07-31
  (`server_procs_checklist.md`): proc fires + fire flash + named line, damage real, proc killing blow
  grants loot/XP exactly once, non-proc weapons and spells unaffected, dual-wield procs per hand. Note
  the swing and its proc land **together** (the proc rides the swing) — two damage numbers, one
  combined HP drop; that is the intended EQ-style behavior, not a double hit. Deferred: proc resist
  model, PvP-player procs.
- **Corpse retrieval (Slice 2, PD_W0020).** Loot your own corpse via the existing `LootItem` /
  `LootAll` intents keyed by corpse id, plus a private `CorpseContents` snapshot to the owner.
  Owner-only. The persist is **atomic** (the corpse delete folds into the inventory-write
  transaction, with an in-memory revert on failure) — a pre-commit review caught a real loss window
  here. This is the only atomic cross-store transfer in the codebase (the audit flags the others).
- **Monster orb to corpse (PD_W0021).** Slain creatures leave a body with a "<creature>'s corpse"
  nameplate instead of a golden orb (`creature_name` appended to `LootBagSpawn`; shared
  `scripts/corpse_body.gd` builds the capsule + white nameplate for both player corpses and mob
  bodies). Player-dropped bags keep the golden-sack look.
- **Resurrection (Slice 3, PD_W0022).** Res spells are `target_type == "CORPSE"` with a
  `res_xp_percent`: Cleric **Resurrection (Minor) 25%**, **Resurrection 50%**, **Resurrection II
  75%**; Paladin **Reclaim Soul 20%**. Casting on a corpse sends a private `ResurrectOffer` to the
  owner (must be online; held as `pending_res_offer`); on `ResurrectAccept` the owner is
  `Teleport`ed to the corpse and refunded that percentage of **that death's actual lost xp**
  (captured on `Corpse.lost_xp` — the ACTUAL amount removed, not nominal, which closes a
  level-5-floor over-refund exploit). One res per corpse (persisted `resurrected` flag). An accept
  from somebody who still lies dead, or in the ten seconds after a blow of theirs at another player
  (by hand, pet or DoT), is refused and the offer made again (`offer_again`, 2026-12-31, rules A2 and
  A21), and the offer stays on the screen until it is answered, wherever the body is. Whoever is moved
  to their body has their pet called off.
- **Corpse auto-re-equip** (playtested 2026-10-26, `corpse_reequip_checklist.md`; server
  `d598ad6` + `5986f26`, migration `0014`). A corpse row remembers the equip slot each worn item
  died in. Looting your own corpse (Loot All or one item) puts a worn item back on that slot when
  the slot is empty and still takes it; anything else goes to your bags (a slot you have filled
  since is never displaced; a held cursor item and carried bags come back to the bags). Worn
  gear needs no bag room; what does not fit stays on the corpse with "Your bags are full: N items
  stay on your corpse." and keeps its slot for a later loot. The same holds after a resurrection
  and across a server restart. Log: `corpse loot put worn gear back on ... reequipped=N`.
- **Not built:** per-creature corpse models/scale. (Res-sickness is built and awaits its
  playtest; see the To-Do.) (Respawn-at-bind and the Soul Binder shipped
  2026-08-12; Bind Affinity and Gate joined them server-side 2026-10-08. See "Respawn, bind
  points, and the death lock".)

---

## Items, inventory, equipment

- **Inventory:** bag slots + item stacks; `add_item()` / `remove_item()` / `stack_all()`
  (the "Stack All" button per bag window calls the latter). Base layout is flat slots with
  bags-as-items.
- **Equipment:** paperdoll slots, equip/unequip. EQ's equip rule (2026-10-27, playtested
  2026-10-29; `skills::equip_refusal` on the server, `Equipment.equip_refusal` on the client
  asking first): a weapon of a type the class never trains ("Your class cannot wield that.")
  and armor of a kind it never trains ("Your class cannot wear that.") are refused at the
  equip, read off the cap tables both sides hold in lockstep (a cap of 0 is the flag); a
  weapon into the off hand needs the class's dual-wield level (`skills::dual_wield_level` /
  `DUAL_WIELD_LEVELS`: Monk 1; Ranger, Rogue 13; Warrior, Witch Hunter, Bard 15; Shadow
  Knight, Beast Master 20; the rest never), refused with "You will be able to dual wield at
  level N." or "Your class cannot dual wield."; `_pick_slot()` routes a second weapon to the
  off hand only past that level. The server line `EquipItem refused — the class cannot use
  it` marks a client that skipped its own check. The Attack path refuses an off-hand swing
  before the level and an off hand with no weapon in it (a Monk with both hands empty punches
  with both). Gear worn before a rule stays worn and keeps the 80% miss and half damage.
  **The two-hander rule** (2026-10-29, playtested the same day; the user's call: a two-hander
  beside an off-hand weapon is an end-game Warrior ability, nobody until then): a two-hander
  goes in the main hand only ("A two-handed weapon goes in the main hand.") and only while the
  off hand is empty ("Empty your off hand first."); nothing goes in the off hand beside one
  ("You cannot hold that with a two-handed weapon."); the player empties the hand by hand
  (EQ's way; the client no longer unequips it on their behalf); and the off hand never swings
  beside one: the Attack path's three off-hand gates live in `skills::offhand_swing_refusal`,
  the client's `Combat._is_dual_wielding` sends none, and both staves carry `is_two_handed`,
  which a unit test keeps in step with the `2h_` and archery skills.
- **The starting kit and NO DROP (built and playtested 2026-11-03, server `f06e88e`, client
  `12d4e5c`; `pre_door_check_checklist.md` §2):** every new character is born wearing a Ragged
  Shirt, Ragged Pants and its class's Trainee's weapon (sword: Warrior, Paladin, Shadow Knight,
  Bard, Ranger, Witch Hunter; knife: Rogue, Blood Mage; club: Cleric, Monk, Druid; one-handed
  piercing spear: Shaman, Beast Master; two-handed staff: Magician, Wizard, Sorcerer,
  Necromancer, Enchanter, who have 2H Blunt at 75 for it). The table is
  `world/starter_kit.rs`; `db::create_character` writes the kit worn and its `starter` ledger
  rows in the character's own transaction. All seven items are worth nothing and **NO DROP**
  (`no_drop` on `items.toml` and `ItemData`, lockstep-checked): the server refuses one for a
  ground drop, a trade offer, the account-shared vault and a sale, with "That item is NO DROP:
  it cannot leave you." and nothing moved, and the client asks first
  (`Inventory.refuse_no_drop`); destroying it, the character's own vault and its own corpse are
  fine. The tooltip leads with `NO DROP`. The kit weighs 3.5 at most, so no race and class is
  born encumbered. Rule I5 in `docs/reference/invariants.md`. Characters made before it have no
  kit. A Monk wearing the club swings one stream, not two fists.
- **Augmentation/socketing:** `ItemData.gem_slots`, `socketed_augments`, `Type.AUGMENT`
  (data shape only; combine UI deferred).
- **Item registry:** `ItemRegistry` autoload; the canonical item table is exported to the
  server's `items.toml` via `tools/export_items.gd`.
- **Currency (2026-05-21):** four-tier coin — copper/silver/gold/platinum at 100:1 per
  tier — held as **four independent stacks** on `PlayerStats` (`platinum/gold/silver/
  copper`), never silently consolidated. Tier math (totals, reduction, make-change
  `spend`) lives in the `Currency` autoload, mirroring the server's
  `protocol::world::Coins` (Rust) — keep the two in sync. Server-authoritative in
  launcher mode: `CoinsUpdate` carries the four-int wallet (wire bump PD_W0013, DB
  migration `0004_currency.sql` carries legacy `coins`→`copper`); legacy client saves
  load their single `coins` value into copper. Prices stay single-int copper
  (`ItemData.vendor_price`); the vendor window shows prices reduced ("2s 50c") but the
  wallet footer shows actual stacks (a 350-copper hoard reads "350c"). Design:
  `docs/concepts/world/currency.md`. Smoke: `tools/currency_smoke.gd` (headless).
- **Encumbrance (2026-05-21):** carry weight vs STR-driven capacity
  (`10 + STR`, in the `Encumbrance` autoload). Weight = coins (flat 0.02/coin **per
  coin regardless of tier** — the designed pressure to convert hoards) + inventory +
  worn equipment (`ItemData.weight`; **all 169 items tagged 2026-06-12** per the
  approved `docs/design/item_weight_proposal.md` — weapons 2–8, chain armor rescaled
  ~45% from the starter anchors, ore 0.25 / ingot 0.1 with mithril/adamantite lore
  exceptions, universal 0.1 floor so nothing weighs 0; coverage check:
  `tools/item_weight_audit.gd`, run headless with `--script`). Over capacity:
  movement slows linearly to a 0.25 floor and stamina regen halves (stops at 2×
  capacity); "You are encumbered!" CombatLog line on threshold crossings. **The server
  owns both penalties** (`world/encumbrance.rs`, from the 2026-10-19 client-authority
  audit): `items.toml` carries each item's `weight` (compared by
  `tools/check_item_lockstep.gd`), the server weighs coins and every carried and worn
  stack against 10 + STR, and applies the result to its own movement speed
  (`RUN_SPEED` 5 m/s x speed buffs x snare x load) and stamina regen. The client's
  `Encumbrance` predicts the movement half with the same constants so local movement
  agrees. Before, the client scaled its Move vector by its own speed against a 7.5 m/s
  ceiling, so a modified client ran 1.5x and the stamina half ran nowhere at all.
  Mounts are refused online until the server has a mount model. **The Move handler drops a
  non-finite direction or yaw whole** (2026-09-27, playtested 2026-10-07; invariant A3): a NaN
  component used to pass `clamp_length` (`len > max` is false for NaN), poison `conn.pos` for
  good, and then pass every `if dist > RANGE` gate (corpse and bag loot, resurrection, attack
  and spell reach), since a comparison with NaN is false; SQLite would have saved it as NULL.
  The guard runs before any state or sequence bookkeeping; the integration test
  `nan_move_direction_is_dropped` is the exploit-side evidence (an honest client never sends
  one). The range gates that mattered most were since rewritten keep-only-when-in-range, so a
  non-finite distance refuses on its own.
- **Currency & encumbrance visibility UI (2026-06-12):** the wallet renders in the
  inventory window (gold line above the trash slot — raw per-tier stacks via
  `Currency.format_coins`, live on `PlayerStats.coins_changed`) as well as the vendor
  footer; both use `UITheme.C_COINS`. The character window's attribute grid gained a
  `WT` row showing `Encumbrance.total_weight / capacity` ("12.4 / 60.0"), colored
  `UITheme.C_ENCUMBERED` (yellow) past capacity and `UITheme.C_OVERLOADED` (red) at
  ≥ 2×, tooltip explaining both thresholds. The HUD shows an encumbered/overloaded
  warning label under the stat panel only while over capacity
  (`hud.gd::_build_encumbrance_indicator`), so the slowdown is explained without
  opening any window.
- **Group loot rights & coin drops (2026-06-15, server-authoritative, wire PD_W0014):**
  the faucet + the rules the economy was missing. Design:
  `docs/design/group_loot_and_coin.md`.
  - **Coin drops** — mobs roll coin on death by tier (`loot::roll_coin_for_mob`, scaled
    by mob level per `currency.md`: wildlife 0, low humanoid 5–50c, mid 50–300c, named
    1–20s, boss 1–10g/rare plat; beasts identified by a name list). The coin rides on the
    `LootBag` (`coins: Coins`) and shows as a gold "Coins:" row in the loot window.
  - **Ownership** — a corpse belongs to the kill-creditor and the group they were
    in when it died (`LootBag.rights` and `LootBag.group`, written at the kill since 2026-12-31;
    it was looked up at loot time, so whoever left the group first had the body). Strangers are
    refused (`LootRejected` → "That isn't your loot."). Player-dropped bags stay public. Whoever
    leaves the world has no claim to a creature that is still alive (`reap_connection`). Rule I8.
  - **Drop to ground (client UI, 2026-06-16)** — `inventory_window.gd` invokes the
    long-existing `Net.broadcast_drop_item` two ways: a ⬇ **Drop cell** beside the Trash
    cell, and **releasing a drag out onto the 3D world** (detected via
    `gui_get_hovered_control() == null` — releasing over *any* Control, including this
    window's chrome or another panel, snaps the item back). Both confirm first and let the
    server's `InventoryDelta` empty
    the slot (no optimistic clear). Server `DropItem` spawns a public single-stack `LootBag`
    at the player's feet and now removes from **base or bag slots** via the shared bag-aware
    `inventory.destroy_at` (the same primitive behind DestroyItem; `drop_base` was retired).
  - **Bag click grammar (2026-08-18, client-only).** Left-click **lifts** a bag onto the cursor
    like any other non-stackable; right-click **opens** it
    (`inventory_interaction_grammar.md` §3). Until this landed, `_on_cell_input` called
    `_toggle_bag()` from the left-click path *as well as* the right-click one, so both buttons
    opened a bag and a bag could never be picked up or rearranged at all. Bags becoming movable
    reached two cases that had been unreachable: a non-empty bag could not move at the time
    (**superseded 2026-09-27 by full-bags-move**: online, a full bag now lifts and moves WITH
    its contents, re-keyed server-side under `CURSOR_BAG_KEY` while held; the empty-first rule
    survives only for selling, destroying and dropping —
    `Inventory.bag_has_contents()` now serves those callers; playtested 2026-10-09,
    `full_bags_move_checklist.md` all nine rows: two full bags dropped on each other swap
    PLACES and each keeps its own contents, a held full bag survives a relog, and a death
    while holding one puts the bag and everything in it on the corpse with nothing duplicated);
    and **bag windows are keyed by base slot index**, so a
    window could outlive the bag that opened it and show a slot holding no bag, now closed on
    refresh. Bag cells no longer stamp a static slot-count number; the tooltip reports capacity.
  - **Inventory stays in sync with the server (2026-08-20).** Three faults used to let the client's
    view drift and never recover, presenting as items sticking to the cursor or *vanishing* (nothing
    was ever lost; the server stayed correct and a relog resynced). All three are closed:
    a rejected `MoveItem` now answers with the true contents of both named slots
    (`correct_client_slots`, server) instead of logging and returning; a `bag_<i>` delta the client
    thinks it has no home for is applied and warned about rather than silently discarded; and
    **`Stack All` routes every merge through the server** rather than rewriting `base_slots` and
    `bag_contents` locally, which was the origin — one click turned the client's whole inventory
    into fiction. Stack All is also **merge-only** now (it used to relocate via `_first_free_slot()`,
    which scans base before bags and so emptied bags into the main window) and lives once, in the
    main inventory window rather than in every bag. It only pairs stacks that fit, because the
    server's move-merge has no `stack_size` cap (open To-Do).
  - **Right-click is the world-interact verb (2026-08-24, client-only).** One mouse grammar: a
    right-click *tap* interacts — NPC dialogue/vendor/bank, corpse and bag looting, ore veins,
    crafting stations, skinning — while left-click only ever targets, and a right-*drag* remains
    the camera (split by the same 6px threshold left-click targeting uses, measured as accumulated
    relative motion because the cursor parks during capture). Corpses: left-click targets (a res
    caster needs that), right-click targets *and* loots. Routing is central in
    `Targeting.interact_at()` — per-object `input_event` handlers fire on *press* and cannot tell a
    tap from the start of a camera drag — and ranges mirror the old F-key values exactly (NPC/loot
    6 m, gather 3 m). The proximity-F chain is retired deliberately: it interacted with anything
    nearby with zero cursor work, the easiest possible thing to bot.
  - **Tradeskills refuse honestly online (2026-08-24, client-only).** Mining, crafting and skinning
    were client-local (`Inventory.add_item()` with no server call) yet reachable online, creating
    phantom items — and crafting deleted *real* ingredients from the client mirror, desyncing slot
    indices so a legitimate Sell/Destroy executed against a different real item. All three entry
    points refuse before touching anything (there is no offline path since 2026-11-01). Real
    server-authoritative tradeskills are an open item under Tradeskill depth.
  - **Loot mode** (per `Group`, leader-set, default Round Robin; `groups::LootMode`)
    governs **item turns only**: **Round Robin** rotates per corpse (lazy first-loot claim
    via `next_loot_turn`, "Not your turn to loot." otherwise; a turn passes on from somebody who
    has left the world, and the bodies nobody has reached into are given out when a member leaves);
    **FFA** lets any member loot anything, any time.
  - **Coin distribution follows the looter's `/autosplit`, independent of mode**
    (`PerConnection.autosplit`, default on; revised in the 2026-06-15 playtest): **on** →
    split evenly among those whose kill it was and who are within `GROUP_SHARE_RANGE` (200 m) of
    the corpse (remainder→looter); **off** → looter keeps it (master-looter = FFA + autosplit off).
    A solo kill never splits. Credit reuses the vendor-payout path (`Coins::add_payout`
    + `CoinsUpdate`). Toggling `/autosplit` to a new value fans a `GroupNotice` ("X set
    auto-split on/off.") to the player's **other** online group-mates (2026-06-16) so the
    group sees who's splitting; the toggler gets only their local `hud.gd` echo (no
    double-log), and a solo/no-op toggle fans nothing.
  - **Group leadership** is server-authoritative end to end: invite/accept/leave/kick
    **and `PassLeadership`** all resolve in the tick loop and re-fan `GroupRoster` (the
    leadership handoff was added 2026-06-15 — it had been local-only, a latent bug now
    load-bearing since leadership gates `/loot`).
  - **Client**: `/autosplit on|off` and leader `/loot rr|ffa` chat commands (`hud_chat_commands.gd`);
    `GroupManager.loot_mode` mirrors the roster; group-panel header shows `[RR]`/`[FFA]`;
    coin + reject feedback flow through `RemoteLootBagManager`. XP split is unchanged
    (still distance-agnostic — a deliberate asymmetry vs coin's proximity gate).

- **Trade window** (player to player; design `docs/design/trade_window.md`; built 2026-09-29
  under PD_W0028, playtested 2026-10-27, `trade_window_checklist.md`, every row). Hold an item
  and left-click a player within 10 m: the click targets them and both windows open at the
  centre of the screen (a `DraggablePanel`), eight slots a side plus the four coin fields.
  **Escrow by locking.** `world/trade.rs` holds one session per player, and an offer is a
  reference to a slot in the owner's real inventory, never a copy: an offer from the cursor is
  parked into an empty inventory slot first (no merging, so the offer stays one discrete
  stack), an offered slot refuses Move / Split / Drop / Destroy / Equip / Unequip / Sell /
  BankStore with "That item is offered in a trade.", an offer inside a pouch locks the pouch,
  and an offered empty bag cannot be filled. Every edit clears both accepts, and an accept counts
  only once what the other side offers has stood as it is for a second and for as long as a
  message takes there and back ("What they offer has just changed. Look at it again before you
  accept."; since 2026-12-31: one pressed on the goods and landing just after they were taken back
  closed the trade on nothing). The commit (in the tick's apply block) re-checks liveness, range, coin coverage, the offered count AND item, and
  both receivers' capacity through the real placer (`can_accept`, `merge_capped`), swaps in
  memory, writes both characters in one transaction (`db::commit_trade`) and reverts on
  failure; the deltas go out only after the commit. An offered stack that changes under its
  owner (a merge from loot or a purchase) is dropped from the offer with "An item you offered
  changed..." and "Their offer changed..." Walking past 10 m, dying or leaving closes the
  session for both with a reason and frees every lock. Refused: trading yourself, a partner
  already trading, a coin overdraft ("You don't have that much coin."), a receiver who cannot
  hold the goods ("Your bags cannot hold their offer." / "Their bags cannot hold your offer."),
  a request to anyone not in reach ("There is no one here to trade with.", the same line for
  absent). Food offered in a trade is never auto-eaten (the tick passes the trade lock to
  `hunger::first_in_slot_order`; a loaf on the cursor is not eaten either, the cursor not being
  in the inventory). The client window (`scripts/trade_window.gd`) holds no state and renders
  the server's offer updates. The exploit ledger of the design is the integration test list
  (atomic commit, bait-and-switch, the escrow lock, the bag lock, a changed offer, self-trade,
  overdraft, the auto-eat skip). Still open: giving to an NPC (slice 2).
- **Banker NPC — slice 1 / coins (2026-06-17, server-authoritative, wire PD_W0015):** a town
  NPC (**Thalia Mourne**) giving **zero-weight coin storage** + **tier exchange** — the relief
  valve for the four-tier coin-weight system. Design: `docs/concepts/world/currency.md`.
  - **Bank balance** is a per-character four-tier wallet persisted in `bank_*` columns
    (`0005_bank.sql`), held on `PerConnection.bank_coins` (dirty-flag persisted via the
    checkpoint sweep + disconnect flush; seeded to the client by a `BankSnapshot` on
    enter-world). Zero weight on the player — banked coin doesn't count toward encumbrance.
  - **Deposit / withdraw** move per-tier amounts between the carried wallet and the bank;
    **exchange** converts coin between tiers on the carried wallet (value-preserving,
    **0% fee** for the MVP; up-conversions convert the whole-multiple part and leave any
    remainder, e.g. 150c → 1s + 50c). All math
    lives on `protocol::Coins` (`exchange` / `has_at_least` / `add_each` / `sub_each`,
    saturating) and is server-validated against minting (non-negative, affordable). Wire:
    `Bank{Deposit,Withdraw}Coins` / `BankExchange` → fan `CoinsUpdate` (wallet) +
    `BankSnapshot` (bank), or `BankRejected`.
  - **Client**: `BankerManager` autoload (proximity + open, caches the bank balance);
    `BankerNPC` in the `banker_npcs` group (targeted via `targeting.gd`, opened via
    `hud.gd`'s NPC-interact path); a `BankWindow` (`bank_window.gd`) with wallet + bank rows,
    per-tier deposit/withdraw, and tier-exchange controls — server-authoritative, refreshing
    off the fans (no optimistic mutation; entry fields clear only on the confirming snapshot).
  - **Slice 2 — item storage (2026-06-19, wire PD_W0016):** a 10-slot per-character item vault
    (`bank_items`, char-keyed) + a 2-slot **account-shared** vault (`account_bank_items`,
    account-keyed, EQ shared bank). One reusable `ItemVault` struct backs both (deposit
    stack-merge + capacity sizing, take/restore). **One character per account is now enforced**
    in-world (a duplicate login is **refused** — the session already playing is never
    force-disconnected, avoiding the Lineage II re-login boot exploit), which keeps the shared
    vault single-owner, persisted by `account_id`. Deposit
    is the right-click quick-transfer (right-click an inventory/bag item while the bank is open;
    `docs/design/inventory_interaction_grammar.md` §4); withdraw is right-click a vault slot; both
    move whole stacks. Server store sizes by vault room then debits inventory by the actual
    removed count (no dup); withdraw refunds overflow back to the source slot (no loss); bag-typed
    items rejected. Wire `BankStoreItem`/`BankWithdrawItem` (string location + `shared`, not the
    SlotRef tagged enum — gdext can't encode those from GDScript) + `BankItemSnapshot` (full vault
    per op). Client: `BankWindow` Coins/Items tabs; coins also gained per-tier clickable chips for
    right-click quick-transfer (slice-1 buttons kept). The full cursor grammar (partial grabs,
    split, drag-and-drop, a server-tracked cursor) is a separate deferred track.
  - **Vault cells render a name when the item has no icon (2026-08-17, client-only).** Until this
    landed, a deposited item looked like it *vanished*: the vault cell held only an icon and a
    stack-count label, `ItemData.icon` is `null` for **every** item in the game (172 of them; it is
    the declared default and nothing assigns one), and the count label is deliberately blank for a
    stack of 1. A null texture over an empty label is pixel-identical to an empty slot, so a stored
    item rendered as nothing. Nothing was ever lost, and the refresh path was never at fault: the
    server sends a `BankItemSnapshot` after every store, and `BankWindow._refresh_vault` repainted
    correctly each time. `_make_vault_cell` now carries a name-label fallback shown when
    `icon == null`, plus a tooltip, matching `inventory_window.gd` — which is why inventory and bags
    never exhibited this and the bank did. Playtested clean across 11 rows
    (`bank_vault_display_checklist.md`), including deposit, withdraw, relog persistence, both
    vaults, and the full-vault rejection.
  - **A held item at the bank and the merchant** (built 2026-10-30, playtested 2026-11-06 and
    11-09, `held_item_bank_and_vendor_checklist.md`). `SlotRef::Cursor` (appended last) lets
    `SellItem` and `UseConsumable` name what the player holds; the DLL maps the `"cursor"`
    location to it. A left click on any cell of a vault while holding deposits into that vault
    (a held bag with contents is refused up front with the bank's own line, nothing sent;
    `BankStoreItem` already took `"cursor"`); the merchant's SELL list leads with "In hand:
    <item>", sold from the cursor through `destroy_at` like a bag slot, and a held item with no
    vendor value is left off. The server verifies the hand, prices from the registry and gates
    on the banker's and the merchant's reach; a held item is part of the holdings (the death
    strip takes it). Not built: a drag gesture onto the vault (the held item follows the mouse,
    so the click is the drop); eating from the hand has the wire arm and no client affordance.
  - **Still open:** exchange fee bands; bags in the bank (the To-Do's vault entry: full bags,
    lifting from the vault, a swap on an occupied cell, decided 2026-11-09). The banker
    proximity gate shipped 2026-08-26 (see NPCs, dialogue, quests, vendors).

---

## Pets, warders, transforms, mounts

- **PetManager:** generic pet lifecycle (summon / unsummon / charm).
- **Charm (server):** a charm converts the enemy into a pet entity (new id in the pet
  partition, same template, current HP) for the spell's duration. **When it ends, the mob
  comes back** (2026-10-06, EQ's rule): the pet is despawned and the same creature is
  rebuilt as an enemy where the pet stood, back in the camp slot it came from, with the pet's HP
  (what players took off the pet it has back, `charm_wounds`, and a buff's hit points go with the
  buff) and with the damage ledger and the hate it had before the charm (`charm_ledger`,
  `charm_hate`). It goes straight for its former charmer (threat + Chase) if they are in the world
  and alive; if the charmer logged out or ported away it is a mob that has lost its target: it goes
  on with whoever of those it hated is there (`lost_its_charmer`, 2026-12-31) and walks home (Leash)
  when none of them is (2026-10-07; it used to stand where the pet was). Brought into a safe area and
  let go there it hates nobody but its charmer (`charmed_in_town`). The camp slot stays
  occupied for the charm's life, so a charm never makes the camp respawn a replacement early
  (the earlier v1 freed the slot on charm and deleted the pet at expiry as "mob runs away";
  reverting on top of that would have added a mob to the camp per charm). A pet that dies
  while charmed frees the slot through the ordinary corpse sweep and is never handed back: a
  charm that runs out on a dead pet, or a charmer leaving one, leaves the body to that sweep
  (2026-11-09; handed back, its 0 HP made a stray kill with the mob's loot). `Entity::released_from_charm`
  + `turn_on` (`entity.rs`), `return_charmed_mob` (`tick/pet_life.rs`), used by the expiry sweep and by
  `despawn_owned_pets`.
- **The owner is on the hate list (server, 2026-11-09, user call):** from the pet's first
  landed hit on a world mob, the owner holds `PET_OWNER_HATE_TOKEN` (1.0) on its threat map,
  inserted once and never added to. A mob whose only attacker was the pet turns on the owner
  when the pet dies (`next_hater_or_home`) instead of walking home; anyone who fought it
  outranks the owner. Threat only, so credit (the damage ledger, which already names the owner
  for the pet's hits), XP, quest credit and faction hits are unchanged; a hidden or feigning
  owner is left off; charmed pets go through the same path. The EQ pet pull (send the pet,
  never be on the list) is gone by design. Pending `pre_door_check_checklist.md` §8.
- **Pet heal (server, 2026-10-07):** `PET_HEAL` spells (Warder's Mend) mend the caster's OWN
  pet, whatever is targeted. The cast pre-flight resolves the pet (alive, in reach, else "You
  have no pet to mend."), the arm heals it by `heal_amount` capped at max and fans its
  HealthUpdate; the server's update moves the panel.
- **Pet levels (server, 2026-09-27, playtested 2026-10-07):** a pet's level follows its owner.
  The Beast Master's warder is owner level minus 1, always, on the auto-summon and the
  retreat-respawn; a manual summon rolls EQ's gamble, owner level minus 1 to 3; Summon Skeleton
  caps at 10. Pet stats interpolate the camp ladder at `PET_STAT_SCALAR` (0.70,
  `pet_templates.rs`) so a pet class is not a duo by itself; an anchor test fails if
  `zone_camps.toml` moves without the curve. All three summon paths go through
  `summon_scaled_pet`. A charmed mob keeps its own stats. The interim until Beast Master taming
  (`docs/design/pet_levels.md`, option C). A relog neither heals a warder nor brings a dead one
  back early (2026-12-30, `tick/cooldown_ledger.rs`).
- **Pet panel (`scripts/hud_pet_panel.gd`):** top left while you have a pet (summoned,
  warder or charmed): name, level, HP bar, and since 2026-10-07 a row of buttons for the five
  `/pet` commands (Attack, Back, Guard, Follow, Sit), each the same `PetManager` call the chat
  command makes. Draggable.
- **Pet stats & buffs (server-authoritative):** the server `Entity` carries `PrimaryStats`
  (`stats` + `base_stats`) and `active_buffs`. Pets get a level-derived stat base on summon;
  melee damage adds the STR *buff delta* `(stats.strength − base_stats.strength)/5` on top of
  `mob.dmg`, so unbuffed pets are unchanged and a Strength buff raises pet DPS like it does a
  player's. ALLY buffs cast on a pet route through `tick.rs::apply_pet_spell_buffs`: stat
  (str→damage, max_hp→Valor), Haste (→ `attack_interval`), Spirit of Wolf (→ `move_speed`),
  and HoT all apply; the pet's `tick_buffs` heals/expires them and a `BuffSnapshot` fans under
  the pet id (`RemotePet` renders it in the target frame). Thorns on a pet **reflects** onto
  the attacking enemy (enemy→pet hit path, mirroring the enemy→player reflect; a reflect-kill
  drops the enemy with no XP/loot, same as the player path; the owner sees a combat-log line +
  floating number). **Deferred:** AGI/INT/WIS combat effect (stored/buffable but display-only
  — no pet dodge / spell-power model). MP-regen / accuracy buffs aren't routed to pets (no pet
  mana / crit).
- **MountManager:** refuses every mount online, since the server has no mount model yet;
  the whistle items and `ZoneData.NO_MOUNT_ZONES` stay as data for that build (see to-do).

---

## World & environment

- **Zones:** `ZoneLoader` owns transitions and the current zone path/name.
- **Day/night: one sky for everyone, server-driven** (built 2026-10-04, playtested 2026-10-09,
  `time_of_day_checklist.md`). The server's `world/clock.rs` derives the hour from the wall
  clock over a 20-minute day (50 real seconds a game hour), so every player is told the same
  hour, a server restart does not reset the day, and nothing is persisted. The hour goes to
  each player on entering the world and to everyone once a minute (`ServerWorldMsg::TimeOfDay`,
  decoded by the DLL, re-emitted by `Net` as `world_time_of_day`). `TimeOfDay` follows it: a
  difference over one game hour is a jump (the first send after login), anything smaller is
  absorbed by running the clock up to 4x fast or down to a quarter speed, never backwards, so
  the sun never steps. The Test Panel's Pause holds a hand-set sky; unpaused, the clock rejoins
  the server at the next send. One rule on the server reads the hour, its night animals (21:00 to
  05:00); the sky is cosmetic. A DLL without the signal makes `Net` say so in the console
  and fall back to the local clock. `DAY_LENGTH_SECS` (server) and `DAY_DURATION` (client), both
  1200 s, must stay in lockstep. `TimeOfDay` emits `hour_changed`.
- **Nightfall:** the street lamps, lit windows, boats' lanterns, night vision and the moon on the HUD's
  clock go by how dark the painted sky is (`TimeOfDay.night_factor`, by the sun's height), so by the
  season and not by the hour (built 2026-12-31, `tools/probe_nightfall.gd`). The season is counted from
  the server's own time, which the login's world token carries (`TimeOfDay.server_time_is`), and not
  from the computer's date.
- **Vision:** `VisionSystem` adjusts brightness + infravision green tint at night by race —
  ultravision (Dark Elf, Ogre, Troll, Kel\`varath), infravision (Elf, Wood Elf, Half-Elf,
  Dwarf, Gnome, Halfling, Fae, Felhari, Kobold), normal (Human, Minotaur, Half-Ogre).
- **Spawns:** spawn points with respawn timers keep the world populated.
- **The phase 4 world (server camps, playtested complete 2026-09-27):** the replacement
  layout in `zone_camps.toml` — 21 camps / 54 spawns / 16 mob names in six difficulty rings
  around town, a continuous leveling ladder through 7 (the old 7-to-8 wall is closed by the
  Spider Copse), every quest target placed where its dialogue says, and all five named mobs
  placed as long-respawn dens (Rotfang, Sable, Ancient Crawler, Greth Bonecrusher, The
  Undying — HP/damage multipliers, enrage thresholds and payouts all verified to the digit
  in play). Ghoul and Undead Champion were renamed (Plagued Zombie, Skeleton Champion) so
  loot tables match. A boot-time spawner bug was fixed with it: first spawns no longer wait
  a full respawn timer when the server starts near machine boot. Plan + verified reward
  actuals: `docs/design/phase4_content_plan.md`; evidence: `phase4_content_checklist.md`.
- **Named/boss mobs:** server-side (`world/named.rs`, `named_mobs.toml`: the scaling, the
  enrage, the guaranteed and rare drops; see Combat). `data/named_mob_definitions.gd` (Rotfang,
  Greth Bonecrusher, Ancient Crawler, Sable, The Undying) is the client's copy of the names,
  read by the Test Panel's Spawn Named and the quest definitions.
- **The server height model and the first hills** (built 2026-11-04, playtested 2026-11-06 and
  11-09, `height_model_checklist.md` and `first_hills_checklist.md`; design
  `docs/design/server_height_model.md`, `server_fall_damage.md`, `first_hills_plan.md`). The
  server carries the client's ground: `data/terrain.toml`, exported from `world.tscn` by
  `tools/export_terrain.gd` and compiled in (its SHA-256 refuses a hand edit; the boot line
  names it, `terrain="40x40 cells of 10 m, floor 0, hash f2bd278da1c3"`), sampled by
  `world/terrain.rs` from the same triangles the client stands on. Everything stands on it:
  players each tick (`player_step` takes a tick as the client's body does, uphill `cos²θ` of the
  flat distance, and refuses a rising step onto ground past 60° whatever its direction; the
  refusals are counted on the `world health` line as `slope_refusals`), mobs and pets as they
  move, spawns, corpses, bags, every teleport and load; NPCs and safe areas derive their height
  at load. **Line of sight** (`terrain::can_see`, the segment raised 1.2 m checked where it
  crosses every cell edge) gates every targeted spell at the release, heals and buffs too, each
  AoE victim, ranged attacks and ranged skills (a Miss), an idle mob's scan and a song's pulse;
  never melee, a mob already on a hate list, or a pet. The client checks the same ray before a
  cast (`check_terrain_sight.gd` holds it to a port of the server's rule) and refuses with the
  server's line. **Falls** (`world/fall.rs`): after the XZ step the body follows the ground down
  as far as the client's floor snap reaches and only onto a floor; past that it falls at
  20 m/s² (a face is a wall it slides down); the landing costs an amount set by the height alone
  (since server `ba95f09`, 2026-12-01, pending its redeploy and playtest: nothing to 2 m,
  then 0.15 times the square of the metres past it, so 10 points at 10 m, 49 at 20 m and 505
  at 60 m, and hit points decide who survives; as playtested in November it was a share of
  max HP, all of it at 42 m), no armor or shield; "You hit the ground hard
  for N damage."; a death is the death sweep's, the corpse where the body landed. Leaving is
  no way out: a linkdead body still falls, a Quit mid-air is unclean, a port or a res summon
  settles the fall first, a respawn lands grounded, a dropped bag lands under the dropper. The
  jump stays cosmetic; mobs and pets never fall. **The hills:** the relief is data
  (`data/terrain_features.toml`, twelve features) composed into the scene's 40 x 40 grid of
  10 m cells by `tools/author_terrain.gd` (every camp spawn and NPC on a floor, the town flat,
  a rim of 63° faces all round so nobody leaves the plate), flat-shaded with a height tint. A
  mob held below a face by the slope rule gives up after `MOB_STUCK_SECS` (8 s) and walks home
  to heal (a following pet warps to its owner instead); a mob walking home or held at a face
  **evades** (WoW's rule): a swing is an Evade with no hate, a hostile spell is refused at no
  cost, AoE and DoT ticks deal nothing; and a mob whose target dies, ports, leaves or runs past
  its leash turns on the next hater within its leash (EQ's hate list). The GM Test Panel's
  Fling (`DevFling`, audited) throws the GM up to test a fall. Lockstep:
  `check_terrain_lockstep.gd` (scene against file, the collider, the NPCs on the ground),
  `check_terrain_sight.gd`, three constant pairs for the fall. Known: the ridge's south face
  climbs where the bandit knoll lifts it (content); the client's body sinks a little into a
  face it walks into (cosmetic); Levitate and Feather Fall are not modelled.
- **The walk soak** (built 2026-11-30, live on the R720 since 2026-12-01 inside server
  `5847ba2`; ticked on the tests, having no playtest surface; session note
  `session_2026_11_30_walk_soak.md`). The movement step (`tick/movement.rs`) is tested under
  random input, because it is where a client could be let off the map, through a wall, up a
  cliff or down one unhurt, and the handler's own soak only stores a Move. A walk
  (`world/fuzzing.rs`, `walk`; fuzz target `fuzz/fuzz_targets/walk.rs`) builds a small ground
  from random bytes (shelves, hills, cliffs, steps, solids on it and across its edge), stands
  a GM on it as a login would, and plays ticks through the real handler and the real step:
  Moves of any direction, several in one tick, stale sequence numbers, numbers that are not
  numbers, silences, flight on and off, flings, a death and a respawn, a dropped link. Every
  tick is held to the rules of where a body may be (`Walk::tick`): a position is a number and
  a message alone moves nobody; a body that stood on the plate is still on it; never under the
  ground; the dead lie still; a flier inside its speed, over the ground and under the ceiling;
  on the ground no solid entered, no further than a run, no climb past the slope limit, the
  ground followed down only onto a floor; in the air never upward and never into a solid, a
  landing only on a floor and for the fall design's cost of the height.
  `random_walks_never_break_the_rules_of_where_a_body_may_be` runs 3,000 walks (about 650,000
  ticks) in every `cargo test`. So the step can be called for one body, `run_movement`'s
  per-connection body is `move_body` and the fling and fly arms are `apply_fling` /
  `apply_fly` (`tick/intake.rs`). **Two rules the soak added to the falling branch**, each
  with a regression test: ground above a falling body is never where a fall takes it, after a
  slide as after a step (in a fold between two faces each wall used to pass the body to the
  other and stand it higher;
  `a_body_falling_into_a_fold_between_two_faces_is_never_carried_up`), and a turn past the
  plate's edge by a solid is not taken in the air, as it already was not on foot
  (`a_falling_body_turned_past_the_edge_by_a_solid_is_not_set_down_inside_it`). Rules A5 and
  A6 in `docs/reference/invariants.md` name the three tests. A change to the movement step,
  `fall.rs`, the terrain's step rules or the obstacle resolve reruns the soak (`cargo +1.95.0
  test -p projectdawn-server --lib random_walks`); a new rule about where a body may be goes
  into `Walk::tick` with a planted fault to prove the soak catches it. Known: mobs and pets
  have no soak of their own; the soak's body carries no speed buff, snare or load; a pit of
  faces with no floor in it holds a fallen body in the air for good (the fall design's own
  rule); a body inside a solid at the plate's very edge cannot walk out (no such solid
  exists; `/fly` gets out).

---

## NPCs, dialogue, quests, vendors

- **Dialogue:** `DialogueNPC` (Area3D proximity register) + `DialogueManager` autoload;
  trees in `data/dialogue_definitions.gd` (node ids → text + numbered responses with
  goto/close/open_vendor/give_quest/complete_quest actions; `quest_condition` filters
  responses by quest state). `scripts/dialogue_window.gd` renders it. Interact priority:
  DialogueManager > VendorManager > crafting station > skinning/mining.
- **Quests:** server-authoritative as of quest phase 2 (PD_W0024, shipped 2026-07-10 to 07-15;
  phase 1 kill credit landed 2026-07-08, PD_W0023). The server owns objective state: it counts
  quest kills itself (`active_quests` table + per-kill `QuestProgress`, killer-private with the
  group split), seeds the client journal from a `QuestSnapshot` on every login (survives relog
  AND server restart), rejects a turn-in until every objective is met (a forged `CompleteQuest`
  pays nothing), and grants XP + the authored item reward on turn-in via the same
  `InventoryDelta` path as loot, gated once-per-character by the `completed_quests` record. Kill
  quests go "Ready" in the field and pay only at the NPC turn-in (classic EQ), not on the last
  kill. Client side, `QuestManager` mirrors this state and `scripts/quest_journal.gd` (J key;
  Active/Completed tabs, Abandon button) renders it; quest data in `data/quest_definitions.gd`
  (client) / `quests.toml` (server). Dialogue NPCs give/turn-in quests (Aldric: wolf_threat,
  rotfang_hunt; Brom: rat_infestation, gnoll_raiders, wired 2026-07-15). **The second quest
  tier shipped with phase 4** (playtested complete 2026-09-27): restless_bones L2 / road_toll
  L5 / silk_harvest L7 / champions_crypt L9 / the_undying L12 (Flamebrand finale), every tier
  payout exact (0.15/0.30/0.50/0.80 x the cubic band at level_req), plus two new town NPCs —
  Hadrik the Blacksmith (weapons + the iron chain set) and Elara upgraded to a dialogue NPC
  with her shop behind "Let me see your wares." The quest reward
  items are confirmed in play: the ring's stat bonus (fixed 2026-07-14, `b1df906`,
  `gear_stat_display_checklist.md`) and the Hunter's Medal landing on turn-in (2026-09-22,
  `phase4_content_checklist.md`). The deliberately-cut low-level dialogue-refusal polish is
  the one follow-up left.
- **Vendors:** `VendorManager` + `scenes/vendor_npc.tscn` / `scripts/vendor_npc.gd`
  (proximity register, right-click to open since the 2026-08-24 interact grammar); types in
  `data/vendor_definitions.gd`; buy/sell window functional. The transaction is fully
  server-authoritative, and the window narrates only the *request* ("Asked the merchant for
  Honey x20.") — outcomes are the server's to report. The vehicles' deeds are handed over free
  until the game has prices, one of each to a character (2026-12-30, `Item::is_free_deed`).
- **NPC proximity gate (server, playtested 2026-08-26):** the server holds a static NPC
  position table (`data/npcs.toml` + `world/npcs.rs`, kept in lockstep with `world.tscn` the
  same way items/quests are) and refuses vendor buy/sell, all five bank ops, quest turn-in
  (optional `turn_in_npc` per quest in `quests.toml`; dev quests stay ungated) and soul-binding
  unless the player is within `NPC_SERVICE_RANGE` (15 m — deliberately looser than the client's
  6 m UI gate, a remote-abuse backstop that never refuses an honest player; a unit test pins the
  starter spawn reaching every town NPC). Closes the dungeon-bank death-penalty void, remote
  vendor/quest abuse, and the old "`BuyItem` ignores `vendor_id`" gap. Refusals answer in chat
  via `send_refusal` and log as `no <kind> within range`.

---

## Tradeskills & crafting

- `Crafting` autoload (XP, success formula, racial multipliers, access gates) +
  `crafting_window.gd` (K to open) + `data/recipe_definitions.gd` (15 tradeskills:
  Smelting, Tanning, Leatherworking, Tailoring, Blacksmithing, Weaponsmithing, Woodworking,
  Fletching, Alchemy, Poison Making, Baking, Brewing, Jewelry Crafting, Pottery, Tinkering).
- Mob crafting-material drops are rolled by the server (`world/loot.rs`). Skinning
  (`skinning_knife.tres`) refuses online until tradeskills are on the server.
- `StationManager` tracks station proximity (display; not yet enforced). Phase detail in
  `docs/concepts/tradeskills/todo_list.md`.

---

## UI / HUD

- **HUD core** (`scripts/hud.gd`) split into a `hud_*.gd` family: DeathScreen, CastBar,
  BuffBar, PetPanel, GroupPanel. Includes the always-visible XP bar, target frame with
  actual HP numbers, and a target-of-target frame.
- **The player's own cast bar** (`scripts/hud_cast_bar.gd`; placed 2026-10-29, playtested
  the same day, `two_hander_jump_reach_cast_bar_checklist.md`): the spell's name over a bar
  that fills across the cast time, centred left to right with its centre 110 px below the
  middle of the screen so it does not cover the target (it sat under the hotbars before, where
  nobody saw it); shown on `Spells.casting_started`, hidden on a cancel, a fizzle or the cast
  landing; draggable like the other panels. `tools/probe_cast_bar_place.gd` holds the
  placement.
- **Buff/debuff bar:** icons with countdown timers (absorb, HoT, evade, etc.).
- **`/loc` and the compass** (playtested 2026-10-09, `loc_command_checklist.md`, all five rows):
  `/loc` (or `/location`) prints your position the EverQuest way, `north, west, height` to
  one decimal (since the compass mirror of 2026-11-14; `/loc raw` prints the world's `x, y,
  z`, paste-ready for `zone_camps.toml` / `npcs.toml`), free for everyone and working while
  dead. Coordinates only (user, 2026-10-09): which way you face is the Sense Heading skill's
  job on `/sense`, whose roll is fuzzy below 75% of its cap. The world compass: **north is
  -Z and east is +X**, so facing north, east is on your right (rule L3 in
  `docs/reference/invariants.md`, held by `tools/check_compass.gd`; the 2026-09-27 ruling
  "+Z is north" was replaced by the mirror, user decision 2026-11-14). Known
  quirk: Sense Heading starts at the level-1 cap, so a fresh character always reads exact and
  the skill only shows after leveling; it is also client-local and resets each launch (the
  "L1 cap = starting score" item in the To-Do).
- **Floating numbers:** `DamageNumbers` — damage (with crit), incoming damage, heals,
  misses, XP gains; billboard `Label3D` that faces the camera; per-category toggles in
  Options → Interface.
- **Spell book** (view known spells, memorize workflow) and **Hotbar** (signal-driven from
  `spell_cooldown_updated` / `skill_cooldown_updated`). Memorize is gated through `SpellBar`;
  online the server holds the bar (`world/spell_gems.rs`). Memorizing takes two seated seconds and
  no mana, as in EQ (the mana is paid at the cast; free since 2026-10-26).
- **Multi-window chat:** `CombatLog` is a pure broker emitting `line_added(text, type)`;
  `ChatWindowManager` owns N `ChatWindow` instances (each a `DraggablePanel`). Per-window
  filters (by `MsgType`), display settings (bg/font alpha, font size, default channel), and
  tab docking (`group_id` groups windows; drag to dock/undock). Layout persists through
  `GameSettings.chat_windows`.
  **A `/say` carries 50 m** (`SAY_RANGE` in `world/mod.rs`; playtested 2026-10-29,
  `say_range_checklist.md`): the server's `tick::say_recipients` picks every in-world player
  within it, never the speaker, keep-only-when-in-range, and the eating emote uses the same
  helper (the jump relay did too until 2026-10-29, when it moved to the jumper's AOI view). A
  shout and OOC reach everyone in the world, a group line its group, a
  tell its target; hailing an NPC is the NPC gate's own range.
  **The chat line's channel is sticky, WoW style** (playtested 2026-10-27,
  `chat_channel_checklist.md`): the line always has a channel, shown beside it (`[Say]`,
  `[Shout]`, `[OOC]`, `[Group]`, `[Tell: Bob]`); a channel command at the start (`/say /s /shout
  /sh /ooc /g /group /gsay /tell /t /r`) switches it the moment its space is typed and leaves the
  text, however many are stacked or pasted; the channel stays until another command moves it;
  other commands run as typed. The rules live in `scripts/chat_channel.gd`, and `hud_chat_commands.gd` runs
  every submitted line through `ChatChannel.normalize` (plain text is a say). **Social macros**
  send each line through the same handler (`CombatLog.chat_submitted`), exactly as if typed.
  **A chat line is at most 250 characters** (user's call, 2026-10-27; playtested the same day,
  `chat_channel_checklist.md` §6), counted the same way on both sides so every screen shows the
  same line: the chat line's `max_length` stops typing and pasting at `ChatChannel.MAX_CHARS`,
  `normalize` cuts every message to it (macros included, so the echo is what is sent), and the
  server's `MAX_CHAT_CHARS` (`handlers.rs`, a lockstep pair) cuts a forged client's line by
  character, never by byte.
- **Settings:** keybinds, UI panel positions, and chat prefs persist to disk via
  `GameSettings`.

---

## Networking (client)

> The world simulation server is authoritative (renet UDP, 20 Hz), and the client is online
> only (the offline game was removed 2026-11-01). Read `server/docs/server_design.md` before
> touching anything here.

- **The enemy position stream (server, 2026-09-30, playtested 2026-10-07):** an enemy's
  Position fans only when it moved past 0.005 m or turned past 0.001 rad since its last
  send, or at the 500 ms `ENEMY_POSITION_KEEPALIVE`; the sequence advances only on a real
  send, and a mob nobody can see costs nothing (the audience is tested before anything is
  encoded). An idle camp therefore streams about 2 messages a second per mob instead of 20.
  Measured on the R720: about 5,000 sends a minute for 54 mobs and one player where the old
  stream was 64,800; a mob in motion adds about 1,200 a minute for as long as it moves. The
  `enemy position fan sent=N window_secs=60 enemies_alive=E players_in_world=P` log line
  reports it once a minute while anyone is online. The client renders 100 ms behind, so a mob
  setting off is nudged by at most one tick of travel; not visible in play.
- **AOI crossings (server, 2026-09-30, playtested 2026-10-07):** the world is a grid of
  120 m cells and a player sees the 3x3 around their own. When an enemy or pet crosses a
  cell edge, players in the cells its neighbourhood gained get its spawn message
  (`fan_out_entity_spawn` picks EnemySpawn or PetSpawn by kind, never by id partition) and
  players in the cells it lost get an EntityDespawn; a player crossing gets the same for
  everything in the cells they gained or lost, pets included (pets used to fall through the
  loot-bag arm because the id partitions stack). The EnterWorld seed keys a pet's visibility
  on the pet's own cell like every other path.
- **The own-pet rule (server, 2026-10-02, playtested 2026-10-07; user call: "You should
  absolutely see your own pet, wherever it is"):** `pet_owner_cid` puts the owner in their
  pet's Position audience regardless of distance, skips the owner in both view-loss despawn
  paths (the pet crossing a cell, the owner crossing), and includes the owner wherever the
  pet really ends (charm expiry, the body expiring). So a pet parked with `/pet guard` keeps
  its panel and every `/pet` command from any distance (the test parks one two cells away;
  the playtest walked past 300 m). Not a leak: the owner learns only their own pet's
  position.
- **The jump relay (both sides, 2026-10-14, playtested 2026-10-27):** the first piece of a
  remote animation-state channel. `player.gd` latches a jump and sends it on its next Move's
  `jumping` flag, once; the server relays only the rising edge, at most once per
  `JUMP_RELAY_MIN_INTERVAL` (500 ms), as a `PlayerJumped { id }` to the players within the
  players who can see the jumper (`aoi.entities_visible_from` of the jumper's cell, the
  Position fan's own set, since 2026-10-29, playtested the same day: the user's "jump check"
  on someone far off; the say channel's 50 m audience before that), never the jumper; each of
  their
  clients plays the hop (`RemotePlayer.play_jump`, the same arc as the local jump, 1.2 m in
  0.7 s) as an offset on the visual and the nameplate, never on the interpolated position.
  Nothing reads the flag into position: Y stays the server's zero, so a forged flag can only
  make a player look silly. A relayed jump stands the player; a corpse does not hop.
- `Net`: the connection and the wire message routing. The server is the save (the client's
  `SaveManager` and its `character.save` went with the offline game, 2026-11-01). `Net` also
  owns window-close, with two distinct exits (see the disconnect-lifecycle entry below): **Quit Game** is a clean save + app-layer `Disconnect`; the **window X button** is a
  hard self-kill that drives the server's linkdead path. (Watch the Godot-4 `_notification`-on-
  close save pitfall noted in past audits — close is handled via the root window's
  `close_requested` signal, not `_notification`.)
- **Disconnect lifecycle (clean vs linkdead):** how you leave the world decides whether the body
  reaps now or lingers. **Quit Game** (Options menu) sends an app-layer `Disconnect`, so the
  server reaps immediately and frees the account (but for whoever struck another player in the ten
  seconds before it: their account is let in again half a minute later, `tick/account_ledger.rs`,
  rule A21). The **window X button** is wired as a hard
  self-kill (`Net._on_close_requested`, which calls `OS.kill(OS.get_process_id())`, killing only
  that instance's PID) — it sends nothing, so the server treats it as an unclean drop and the
  character goes **linkdead**: the body lingers in-world ~30 s (`LINKDEAD_SECS`), still
  targetable and **killable** by mobs and PvP, frozen in place; a same-account relogin is refused
  ("You already have a character in this world.", with a `reconnect_after_secs` countdown) until
  it reaps. This is the EverQuest model and closes the log-off-to-escape / pull-the-plug exploits.
  Server side lives in `world/tick.rs` (`reap_connection` + the linkdead reaper sweep) and
  `world/connection.rs` (`linkdead_since` / `clean_disconnect`); detection costs up to the 10 s
  app-heartbeat or 15 s netcode timeout, so a hard crash is ~40-45 s end to end. See
  `docs/design/camp_and_linkdead.md`.
- **`/camp` (voluntary sit-gated logout, PD_W0017):** the deliberate mirror of linkdead. `/camp`
  (in `hud_chat_commands.gd`, `_cmd_camp`) requires the player to be seated (`Combat.is_player_seated()`,
  else "You must be sitting to camp."); it sends `ClientWorldMsg::Camp`, the server gates on
  `is_sitting` and starts a `CAMP_SECS` (30 s) countdown (`camp_since`), confirming with
  `ServerWorldMsg::CampUpdate{remaining_secs, active}`. An amber "Making camp... N" HUD label counts
  down. The camp **cancels** if the player stands/moves or takes damage (the server's per-tick camp
  sweep checks `!is_sitting` or `last_damaged_at >= camp_since`, the latter set at the 5 player-damage
  sites; death also clears it) — on cancel it fans `CampUpdate{active:false}` and the label hides.
  **Completion is client-driven:** at 0 the client runs the same clean logout as Quit Game (a clean
  `Disconnect`; exits to desktop), and the server just stops tracking — there's no in-game
  return-to-lobby flow yet, so a server kick would strand the player. `/camp cancel` aborts it. The
  client also cancels its countdown locally on stand for responsiveness and resets the overlay on any
  disconnect. Server: `world/tick.rs` "5c camp sweep", `world/handlers.rs` (`Camp`/`CancelCamp`,
  `send_camp_update`), `world/connection.rs` (`camp_since`/`last_damaged_at`).
- `RemotePlayerManager`, `RemoteEnemyManager`, `RemoteLootBagManager`, `RemotePetManager` —
  spawn and update peer-owned entities from server broadcasts; each exposes a `get_by_id()`
  accessor used by the target-of-target resolver.
- `NetCombatBroadcaster` — relays local combat events onto the wire.
- **Group panel seeding (server `01dd8fa`, playtested 2026-09-27):** every non-empty group
  roster fan — the shared intent-path closure and the disconnect-survivor re-fan — is
  followed by a one-shot Health/Mana/StaminaUpdate per member sent to the group, so panels
  show true bars the moment a roster lands instead of sitting blank until someone takes a
  hit (the server otherwise fans resources only on a >5% swing or the 500 ms regen clock).
  First two-seat session confirmed both panels full immediately on group form.
- **Incoming-attack combat-log feedback:** `RemotePlayerManager._on_hit` logs "X hits you
  for N." and `_on_miss` logs "X misses you." (added 2026-06-16) on the local player's
  combat log, for both enemy and PvP attackers (the server already fans `Hit`/`Miss` to the
  defender). Attacker naming (`_attacker_display_name`) reads the mob name for enemy ids and
  the peer name otherwise.
- **Pet PvP inheritance:** a player-owned pet inherits its owner's `/pvp` flag — it's only
  damageable when the attacker could attack the owner directly (`combat::can_attack(attacker,
  pet.owner)`; you can never damage your own pet). Gated on all three player→pet damage paths
  in `tick.rs`: melee, single-target spell, and AOE (the AOE arm now *includes* pets in its
  radius scan — they were previously excluded by the loot-bag id bound, so AOE hit no pets at
  all — and gates each by the same rule). World mobs (`entity.owner == None`) are always
  attackable.
- **Facing** (built 2026-10-27, playtested 2026-11-09, `remote_facing_checklist.md`; PD_W0029).
  `Move` carries a trailing `yaw` (the body's `rotation.y`, the one the right-drag turns; the
  DLL's `send_move` and `Net.send_movement` carry it); the handler drops a non-finite one whole
  and stores the rest wrapped into (-PI, PI]; `Position`, `EntitySpawn` and the checkpoint carry
  `conn.yaw`, so the facing reaches every watcher (`RemotePlayer` turns to it with
  `lerp_angle`, pets the same), survives a relog, and places a GM's dev spawn in front of the
  real facing. A rooted player may still turn; nothing on the server judges it (a
  behind-the-back rule, if one comes, must). Since 2026-11-09 the own body takes its facing
  from the first server Position at login and sends no Move before it (`player.gd`,
  `probe_login_facing.gd`): before, its first Move overwrote the saved facing with the scene's
  default, a small turn a tick after a relogin. About 80 bytes a second upstream per player.
- **Known gaps** (also in the root to-do): incoming `/tell`, the broader PvP-flagging design
  (when/how PvP is triggered + consequences), `RemotePet` friend/foe visual distinction.
  (ALLY-target buff routing and pet buffs both landed — see Spells & casting + Pets.)

## Respawn, bind points, and the death lock

Where you wake up after dying is server-authoritative (2026-08-12, playtested 08-13).

- **Bind point.** `characters.bind_x/y/z` (migration 0011) plus the pre-existing `bind_zone`.
  `Respawn` teleports you to it via the `Teleport` message; with no bind you go to
  `world::STARTER_SPAWN` (world origin, where new characters start). Never the death site.
  `PerConnection::respawn_destination()` owns that choice and is unit tested.
- **Setting a bind.** `ClientWorldMsg::BindAtCurrentLocation` (a variant that sat dormant with no
  sender AND no handler until now) captures *the player's* current position, not the NPC's. It is
  refused while dead, so a corpse cannot bind where it fell. Persisted immediately rather than on
  the 60 s checkpoint, since a crash (unlike a clean stop) saves nothing.
- **Sister Maelis**, Soul Binder, stands at the town spawn. She reuses the dialogue NPC and window
  via a `bind_soul` response action rather than bespoke UI.
- **The dead-state gate** (playtested 2026-10-26, `dead_gate_checklist.md`). While
  `death_processed`, the server accepts only a short list of messages (movement, chat, respawn,
  a res accept, targeting, group management, lifecycle traffic, a few GM tools) and refuses the
  rest with "You cannot do that while dead.", said once per death
  (`PerConnection::dead_refusal_told`, cleared on Respawn); each refusal is logged by its
  message name (`refused while dead refused="..."`), the first per death at info. The client
  refuses skills, spells and switching auto-attack on while dead before sending anything
  (`PlayerDeath.refuse_if_dead`, the same line once per death), so nothing is announced or put
  on cooldown, and it sends no `EquipUpdate` (the server derives armor from the equipment it
  holds).
- **Leaving dead, coming back dead** (playtested 2026-10-26,
  `dead_relogin_and_resend_checklist.md`). A character that leaves at 0 HP (a crash, the window
  X, a restart) loads with `death_processed` already set (`from_spawn`: `spawn.hp <= 0.0`), so
  the death sweep does not kill it a second time (no second XP penalty, no second corpse). On
  entering the world every player is sent their own HP, mana and stamina once, whatever the
  regen fan last sent: the fan sends only what changed, so a dead character with full pools
  used to hear nothing, and its client never learned it was dead or respawned. Told HP 0, the
  client runs the death screen and its respawn as after any death.
- **Death lock.** `Move` is refused server-side while `death_processed`, and the client stops
  predicting/sending in `player.gd::_physics_process`. Both halves are needed: the server alone left
  the corpse twitching as local prediction was repeatedly overridden.
- **Deaths are the server's alone** (fall damage slice 0, playtested 2026-10-26,
  `fall_damage_slice0_checklist.md`). HP only reaches zero on the server, and its death sweep
  runs the death (penalty, corpse, `EntityDied`) before the client hears. `DeathBroadcast` is a
  GM command (`dev_cmd_allowed`, audited as `death_broadcast`) and the client no longer sends it:
  ungated, it was an instant death on demand (a free trip home and a hate wipe). The Test
  Panel's Trigger Death sends a dev `DamageSelf` of the whole bar. **Online a fall does
  nothing** until the server simulates falls (slice 1, waiting on the height model;
  `docs/design/server_fall_damage.md`): the old client damage went through a GM-only command,
  so for ordinary players it never applied.
- **Aggro breaks on death.** Dead players are excluded from the enemy-AI target list and wiped from
  every enemy's aggro/threat table, so mobs disengage and leash home instead of beating the corpse.
  `wipe_hate` is the one helper (shared with the port arm below) and fans `EntityTarget None` for
  every mob it cleared, since the AI pass only reports target changes it made itself.
- **Bind Affinity and Gate, server-side (spell batch step 2, 2026-10-08; design
  `docs/design/bind_and_gate.md`, user calls D1 to D6).** Two cast arms in `tick.rs`, both behind
  `cast_target_refusal` so a refused cast costs nothing. **`BIND`:** no target, a self target or a
  mob target all mean "bind myself", anywhere (D1); a GROUP MEMBER can be bound only while they
  stand in a safe area (D2), and a non-member gets one line whether absent or present (no
  is-online oracle). The bind written is always the bound player's own server position. Every
  character is born bound at the starter spawn (`create_character`, D3), so an unbound Gate
  cannot arise. **`PORT`:** `Spell.port` is `"bind"` (Gate: the caster's bind) or `"safe"`
  (Succor, Evacuate: the nearest safe area's arrival point); the destination never comes from
  the client, and the move is the existing `Teleport` message, so no wire change. `port_group`
  (Evacuate) also moves the alive, present, non-linkdead group members within
  `FRIENDLY_SPELL_RANGE`, and nobody else. Every mover is wiped from every mob's hate (no trains
  into town, and a mob that loses its target leashes and heals, so "tag it, Gate out" pays
  nothing); the mover's summoned pets come along (D4), set to follow, with their AOI cell
  updated so nobody keeps a ghost, and the mover's `last_attacked_enemy` is cleared so the pet
  pre-pass cannot hand the pet its old target back and send it walking out of town (the review
  of the first cut found exactly that). Nobody is moved who has struck another player since the port
  began to be cast, or whose pet has (`pvp::attacked_since`, 2026-12-31, rule A21). A CHARMED mob is
  not carried: it is released where it
  stands, as when its charmer logs out, since carrying it would park a camp mob
  (a named one, even) inside the one safe area to turn hostile when the charm ends. Binding a
  group member reaches 30 m like any friendly cast. Gate: 50 mana, 5 s, 300 s cooldown, level 8, the ten Bind Affinity
  classes (D6); Succor: Druid/Wizard 12, 80 mana, 3 s, 60 s cooldown; Evacuate: Druid 16, 120
  mana, 5 s, 60 s cooldown (D5). **Safe areas** live in `data/safe_areas.toml` (`world/safe_areas.rs`;
  the town square, 10 m round the spawn, arrival at the spawn), with a unit test that no camp
  spawn's aggro plus jitter reaches into one. The client (`spells.gd`) no longer runs Gate or a
  bind locally online (Gate used to reload the whole world scene): the cast goes up, the
  `Teleport` or the bind line comes back. The client keeps no bind of its own.

**Why it was broken:** `Respawn` restored HP but never touched position. Because the server owns
position, the client's own respawn move was overridden by the next Position broadcast and the player
was dragged back to their corpse. It presented as "no bind point exists" when the real fault was that
respawn simply never moved anyone.

## Auth hardening (login rate limit + timing)

The auth WebSocket path (`crates/projectdawn-server/src/auth/mod.rs`) carries two brute-force /
enumeration defenses, both playtested 2026-07-31:

- **Per-IP attempt cap** (`LoginRateLimiter`): 5 attempts per 60 s window, shared across all
  connection tasks behind a `Mutex`. Keyed by **`(IpAddr, AuthKind)`** so Login and Register hold
  **separate** budgets — a login success clears only the Login budget, which matters because the
  launcher auto-logs-in after each Register (a shared counter meant Register never throttled). The
  slot is consumed **atomically at check time** (one lock), so concurrent same-IP attempts can't
  burst past the cap. Keyed by IP, never by username, so an attacker can only throttle their own
  address and can never lock a victim out. Applies to loopback too (testable + protected locally);
  dev is unaffected because a successful login clears the budget. Rejections log at **INFO** with the
  client IP so an operator can see brute-force attempts in `server.log`.
- **Timing equalization**: `db::verify_login` runs a dummy Argon2 verify when the username doesn't
  exist, so a missing account costs the same wall-clock as a wrong password (the error codes were
  already uniform — response time was the last enumeration signal). Warmed at startup so the first
  request never pays the one-time init.

- **What the port gives a stranger** (`auth/limits.rs`, built 2026-12-31, rule N6 in
  `docs/reference/invariants.md`): so many connections at once (at most half the files the process
  may open), twenty messages at once and then two a second on each, none over 64 KiB, ten journal
  lines a minute of each kind. Passwords are hashed two at a time on threads of their own
  (`db/passwords.rs`), over a few database connections of the port's own. An account has ten logins
  and twenty world tokens a minute, and thirty characters made or deleted in ten
  (`auth/account_budget.rs`).

Known residuals, deliberate for the friends build (revisit for a public host): NAT/CGNAT co-tenants
share one IP budget; the fixed window allows a ~2x burst across its boundary; an attacker rotating
IPs (e.g. an IPv6 /64) gets a fresh budget per address; and a banned account is distinguishable by
error code + a faster no-Argon2 path.

## One client and everybody else

Built 2026-12-31, for the public server; no playtest sheet, since an honest client meets almost none
of it. The rules are N1 to N6 in `docs/reference/invariants.md`, each with its tests; the code is:

- **`world/transport.rs`** reads the world's socket in place of the network library's own reader:
  every datagram and packet is looked at before the libraries see it (three kinds of malformed ones
  ended the world for everybody), a tick reads for so long and no longer, a character has one place
  and an account three. `world/fuzzing/wire.rs` is its soak and fuzz target (`wire`).
- **`world/budgets.rs`** says how much of what one client sends is carried out: sixteen messages a
  tick and forty a second, and a budget for each kind that costs others more; what is written in the
  database goes two a tick. `tick/intake.rs` reads by it.
- **`world/handlers.rs`** (`show`, `SHOW_ROOM`, `TALK_ROOM`) never fills a player's channel with what
  others do, since the library cuts off whoever has 64 KB on the way to them; `tick/fanout.rs`
  (`show_again`) tells a player what was left out once they have caught up.
- **`tick/session.rs`** puts a refused login out a second after it is told why, and asks the database
  about an account every quarter of a second at the soonest.
- **`tick/account_ledger.rs`** keeps by account, in memory, what is left of a player's budgets when
  they leave and whether they quit out of a fight with a player, so a relog is neither a fresh
  budget nor a way out.
- **`src/journal.rs`** writes one line for one event, whatever a client's text holds, and so many a
  minute about one account.

## GM access + dev tooling

Dev/GM commands (`/give`, and the Test Panel's Full Heal / Level Up / Grant XP / Spawn / give-coins)
are gated **server-side** on `PerConnection::can_use_dev_cmds()` = `is_dev || is_gm`, so an untrusted
player can never use them (exploit-audit finding #1). Two independent grants:
- **`is_dev`** is process-wide, from the `PD_DEV_CMDS=1` env var (`connection.rs`
  `dev_cmds_enabled()`, cached in a `OnceLock`). Turns the WHOLE server into a dev box — for local
  solo iteration. Logged at boot as `dev_cmds=true/false`.
- **`is_gm`** is per-account (`accounts.is_gm`). Read at world-token mint (`db::account_is_gm`),
  packed into the signed connect token's `user_data[8]` (`mint_connect_token`), unpacked into
  `PerConnection.is_gm` at connect (`world::gm_in`; logs `GM account connected`). A modified client
  can't forge it — the token is signed with the netcode key — but it can answer the handshake with
  an old one, so the database is asked again at connect and both must say so (since 2026-12-31).
  This is
  what lets a HOSTED friends server run with `PD_DEV_CMDS` off while the host keeps their tools.
  Server-only (no client/DLL/wire change); built 2026-07-17, playtested + integration-tested
  2026-07-19 (`is_gm_gates_dev_commands`, now in `tests/world/admin.rs`).
- Set the flag offline with the **`grant_gm`** bin (`cargo run -p projectdawn-server --bin grant_gm
  -- <username> on|off`; no args lists every account's GM status). Takes effect on that account's
  next login (the flag is read at token mint, so a live session must re-log).
- **The Test Panel is a client tool for GM accounts:** every button sends a dev command the
  server gates and audits (above), and with no world connection a button says so and does
  nothing (its client-only buttons went with the offline game, 2026-11-01). `_full_heal` still
  fills the bars at once for feel; if the server refuses `HealSelf`, the next `HealthUpdate`
  puts them back. Trigger Death sends a dev `DamageSelf` of the whole bar.
- **`admin_report`** bin: read-only `world.db` viewer (accounts + characters incl. soft-deletes,
  per-char four-tier coins + bank + inventory) → console + a local `world_report.html`. WAL-aware
  (`?mode=ro`), safe to run while the server is live.
- **`reset_password`** bin (operator tool, built 2026-09-30): `cargo run -p projectdawn-server
  --bin reset_password -- <username>` generates a password and prints it once (or `--stdin` reads
  one), writing the Argon2 hash and purging every session for the account in one transaction, so
  a live session cannot outlive the reset. The password is never an argv word (shell history,
  other users' `ps`). Like every ops tool that writes, it opens the database with `mode=rw` and
  never creates one: run it from the directory that holds `world.db`.

---

## Hosted deployment (the R720)

### Public hosting (built 2026-10-12, not deployed)
The move off Tailscale (`docs/design/public_hosting_plan.md`) is built on `feat/public-hosting`
in both repos and waits on the user's router work and one cutover evening
(`public_hosting_checklist.md`). What it is, server side: the auth socket takes a 64 KB message
and frame cap, a 10 s handshake timeout, a 10 min idle timeout and 8 open connections per
address (`AuthPolicy`); the client address comes from `X-Forwarded-For` only when the TCP peer
is loopback (Caddy on the same host), so a forged header from outside buys nothing
(`client_ip_for`); the login limiter keys IPv6 by its /64 and holds three budgets under one lock
(5 per source per minute, 120 per kind per minute in total, 20 per account per ten minutes,
the last cleared by the owner's login); a banned account answers `auth_failed` until the
password is right, so a ban is never an existence oracle; registration can require an invite
code (`PROJECTDAWN_REQUIRE_INVITE=1`, migration 0012, `Register.invite`, burned in the same
transaction that inserts the account, the `invite` bin to mint, list and revoke).
`PROJECTDAWN_WORLD_ENDPOINT` may be a name: resolved once at boot to its first IPv4 address,
which netcode is built with and every connect token names (a per-process boot-address
registry; netcode refuses a token naming any other address); an address watch re-resolves
every five minutes and, when the name moves, the world loop tells everyone in chat,
checkpoints every connection, flushes the GM audit, kicks with `KickCode::Restart` and exits
with an error, so systemd restarts it on the new address with nothing lost. Two per-connection
intent budgets (inventory 64 burst / 16 a second; the cosmetic broadcasts 40 / 20) drop a
forged flood past the burst with one log line a second. Client side: `NetProtocol.auth_url_for`
makes any non-local server `wss://` (a typed scheme is kept), the login form has an invite
field, and `README_FOR_TESTERS.md` on that branch has no Tailscale step.

**Live since 2026-08-10; first external tester 2026-08-11.** Until then every session in this
project's history had run on localhost. The game is now hosted on physical hardware that stays
up when the dev box is off.

**The machine.** A Dell PowerEdge R720 (service tag `6D8LBY1`, dual 8-core Xeons / 32 threads,
PERC H710P) running Ubuntu Server 26.04 LTS. Storage is two RAID volumes off eight SAS disks:
VD0, 4x300GB RAID 10 with a global hot spare, carrying the OS and `world.db`; VD1, 3x1.2TB
RAID 5, mounted at `/data` for backups. The hot spare only covers VD0, because it is smaller
than the VD1 members.

**How it runs.** systemd unit `projectdawn.service` (from `server/scripts/projectdawn.service`)
as a dedicated `projectdawn` system account out of `/opt/projectdawn`, `enabled` so it returns
after a reboot or power cut. Config is `/opt/projectdawn/.env`, loaded by the binary itself and
resolved **relative to the working directory**, which is why `WorkingDirectory=` in the unit is
load-bearing. The host tracks the `fix/xp-leveling-overflow` branch and deploys by pulling from
GitHub, so a server change reaches players only after being pushed.

**How it is reached.** Tailscale, not port forwarding. The server sits at `100.93.108.112`
(auth TCP 8765, world UDP 7777) and UFW only admits those ports `in on tailscale0`, so they are
closed to the LAN and to the internet. Testers are given **node shares** rather than tailnet
membership, which scopes them to the game server rather than to every device the operator owns.
`PROJECTDAWN_WORLD_ENDPOINT` carries the tailnet address; left at its `127.0.0.1` default every
remote client is told to connect to itself, and the world join silently fails after a
successful login.

**Production posture.** `PD_DEV_CMDS` is unset, so `is_dev` is false for everyone and dev tools
come solely from per-account `is_gm` (see "GM access + dev tooling" above). Verified in
production rather than by test alone: `GmGive applied` and `dev full restore` were accepted for
the GM account while the boot line read `dev_cmds=false`. The boot line is the standing check
after every start.

**Durability.** `world.db` lives on VD0 (RAID 10, hot-spare covered). `scripts/backup.sh` runs
nightly at 04:00 via `/etc/cron.d/projectdawn-backup`, writing `sqlite3 .backup` snapshots to
`/data` (VD1, a different physical array), 7 days retained. A weekly Windows scheduled task on
the dev box pulls those into Google Drive, putting one copy outside the building. Verified by
restoring a backup and reading a character out of it, not just by the files existing.

**Saving and shutdown** (housekeeping audit Phase 1, playtested 2026-10-23,
`phase1_durability_checklist.md`). Every save of a character goes through one function,
`persistence::flush_connection` (position, resources, the item and coin stores in one
transaction, skills, faction standings, quests; each part clears its flag only when it lands),
used by the 60 s checkpoint, logout, a retry queue and shutdown. A stop signal (SIGTERM from
`systemctl stop`/`restart`, Ctrl-C, a closed console on Windows) saves everyone first, retrying
failures for 12 s inside systemd's 20 s, then tells each player "The world is being restarted.
Your progress has been saved; please log in again in a minute." (or that their last moments
could not be saved), closes every connection and exits; non-zero if anyone was left unsaved;
a second signal quits at once. A logout whose save fails waits in a retry queue (every
second) and its account's relogin is refused until it lands, given up after 2 minutes to the
last saved state. XP is written inside the transaction that records why it changed (the
corpse, the quest completion, the resurrected flag). A failing world loop ends the process so
systemd restarts it. A crash still loses up to the last 60 s.

**The immediate saves** (housekeeping audit Phase 0, playtested 2026-10-26,
`hotfix_crash_and_dupes_checklist.md`). Some changes cannot wait for the checkpoint, because
a crash between the change and the next save would leave an item in two places or none: a
ground drop saves the dropper before the bag exists (two of one player's a tick at the most, and
the rest of a burst in the ticks after it), and whoever
loots a bag is saved that tick; a quest reward, a death, corpse loot and a trade first write
every dirty store of every character involved in one transaction
(`persistence::persist_dirty_stores`), so an unsaved bank withdrawal can never be saved in
the bags while the vault still holds it. A failed read of any store at login refuses the
login ("The server could not load your character.") rather than playing on with empty stores
that the next save would write over. A failed corpse save retries next tick. Chat is cut at
512 bytes on a character boundary (an accented letter at the cut used to crash the server).
Vendors sell only what a vendor in reach stocks (`stock` in `npcs.toml`, checked against the
client by `tools/check_vendor_lockstep.gd`) and, since factions, only to a buyer they serve.

**The item ledger** (the Monsters and Memories research, decided 2026-10-30, playtested
2026-10-30 and 10-31, `item_ledger_and_rtt_checklist.md`; the design and the calls in
`docs/design/item_log_research.md`). `item_events` (migration 0017) holds one row per
server-made movement of items or coin into or out of a character's holdings: a sale or a
purchase (`sell`, `buy`, the merchant in the detail), a drop and a pickup (`drop`, `pickup`,
the bag id), `destroy`, `eat` and `use` by hand, the vault moves (`bank_in`, `bank_out`, delta
0: the item stays the account's), the bank coin ops (`bank_coin_in`, `bank_coin_out`,
`bank_exchange`, copper 0 with the amount or the conversion in the detail), GM grants
(`gm_give`, `gm_coins`), both sides of a trade (`trade_out`, `trade_in`, `trade_coins`, each
naming the partner), the death strip (`death`, `death_coins`) and the corpse loot
(`corpse_loot`, `corpse_coins`, the corpse id), loot bags, quest rewards, conjured items and
NO RENT removals; `delta` is the signed change to the account's holdings and `copper` the
same for coin. Rows are queued on the connection as the move is made and written inside the
transaction that persists that character's stores (the flush, the trade commit, the corpse
loot, the death strip), cleared only on the commit and rolled back with the in-memory move on
a failed persist, so the table and the stores agree at every commit and nothing the client
sends is ever a row; internal moves (move, split, equip) write nothing. The migration wrote an
`opening` row per held item and per character's coin. A daily sweep (at boot and every 24 h,
its own task) folds rows older than 30 days into `carry` rows, prunes them and runs the
conservation check (`db::ledger_mismatches`: per account and item, the rows must sum to the
stores), logging `ledger swept`, `ledger check mismatches=N` and each mismatch at warn;
`admin_report` runs the same check on demand and shows the newest 50 rows. A partial GM
grant records the ask in `gm_actions` and the placed count in the ledger, and the ledger is
the one that balances. Not built: `/history` for the owner and M&M's group feed.

**Known operational gaps.** No shutdown warning ahead of time (a timed "restarting in 5
minutes" is not built). The database is not in WAL mode despite comments claiming otherwise.
(Kicking and banning exist since 2026-10-01/02: the `admin_account` bin and the ban sweep.)

**Operator docs.** `docs/deployment/server_operations.md` (run, update, recover, triage),
`docs/deployment/inviting_a_player.md` (onboarding checklist),
`docs/deployment/r720_host_setup.md` (how the machine was built),
`server/docs/deployment_linux.md` (deploying to a fresh Linux box).
