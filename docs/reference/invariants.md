# The rules that must always hold

These are the rules this game depends on to stay fair and to lose nothing. Each one names
the tests that enforce it, so it can't go stale without someone noticing.

**How to use it**
- Before you change code in one of these areas, read its rules. If the change would break
  one, stop and say so; don't patch around it.
- When a fix closes a hole, add its rule here, or add its test to a rule that already
  exists, in the same commit as the fix.
- `tools/check_invariants.gd` (run by `tools/check_all.ps1`) fails if a rule names no
  test, or names a test or check that no longer exists. A renamed or deleted test can't
  silently leave a rule unenforced.

**Format.** Each rule is a heading, a sentence saying why it matters, and a `Held by:` line.
Names ending in `.gd` are client checks in `tools/`; every other name is a Rust test
function in the server repo. A name followed by `(on <branch>)` lives only on that server
branch for now, and is checked there instead; drop the tag once the branch merges.

Dev tools (the Test Panel, GM commands, `PD_DEV_CMDS`) are deliberate. A rule about what a
player can do does not forbid what a GM is allowed to do; rule D1 says how that stays safe.

---

## Items and coin

### I1. An item or a coin is in exactly one place
Every move between stores (bags, worn gear, the hand, the vaults, the wallet, a corpse,
the ground, another player) commits both sides in one transaction, or neither does. Why:
a crash between two separate writes either loses the item or duplicates it, and the
duplicate is the one that gets exploited quietly (RuneScape's 2020 crash dupe was exactly
this: trade, log out, crash the server).
Held by: `moves_never_create_or_destroy_items`, `save_corpse_strips_the_owner_in_the_same_transaction`,
`trade_commits_atomically_and_pays_both_sides`, `a_dropped_item_leaves_the_droppers_saved_inventory_at_once`,
`a_picked_up_drop_is_saved_on_the_picker_at_once`, `a_death_after_an_unsaved_bank_withdrawal_leaves_the_item_in_one_place`,
`a_traded_bank_withdrawal_leaves_the_givers_saved_vault`,
`vault_clicks_never_create_or_destroy_items`,
`a_bag_taken_out_of_the_vault_is_in_one_place_after_a_crash`,
`migration_0020_keeps_every_vault_row_and_then_holds_a_bags_contents`,
`random_bank_sittings_never_make_or_lose_an_item` (the bank step under random clicks: nothing
made or lost, and every changed store marked for saving)

### I2. Every change to what a character holds is in the ledger, and the books balance
A server-made change to items or coin writes its ledger row inside the same transaction
that saves it, so the ledger and the stores agree at every commit, and the daily check
names any account where they don't. Why: it's how a dupe or a loss gets found after the
fact.
Held by: `rows_ride_the_store_transaction_and_the_check_names_a_dupe_and_a_loss`,
`the_ledger_records_a_sale_a_purchase_a_drop_and_a_pickup_and_balances`, `the_ledger_records_the_bank_and_balances`,
`a_trade_writes_both_sides_of_the_ledger_and_balances`, `a_death_and_the_corpse_loot_keep_the_books_balanced`,
`a_click_on_a_vault_cell_lifts_places_merges_and_swaps`,
`random_bank_sittings_never_make_or_lose_an_item` (each bank tick's rows are exactly what
crossed into and out of each vault)

### I3. An offered item is locked until the trade ends
Nothing in a trade leaves its owner until the one commit, every edit clears both accepts,
and what was offered (and the bag holding it) cannot be moved or swapped meanwhile. Why:
bait-and-switch.
Held by: `trade_edits_clear_accepts_and_locks_hold`, `trade_locks_the_bag_holding_an_offered_item`,
`trade_refuses_self_and_coin_overdraft`

### I4. Prices, stock and rewards come from the server's own tables
What a vendor sells, at what price, and what a quest pays are read from the server's data,
never from the message. Why: a modified client can name any item and any number.
Held by: `a_priced_item_no_merchant_stocks_cannot_be_bought`, `buy_item_rejected_when_no_vendor_in_range`,
`buy_item_rejects_insufficient_coins`, `a_quest_turn_in_saves_its_reward_xp_with_the_completion`

### I5. A NO DROP item never leaves the character holding it
It cannot be dropped on the ground, offered in a trade or put in the account-shared vault
(loose, or inside a bag: the vault itself refuses a bag for what it carries), and the
starting kit that carries the tag is worth nothing to a merchant; it can be destroyed,
banked in the character's own vault and looted back off its own corpse. Why: without it, a
new character's free kit is a coin farm (make a character, sell or hand on its kit, delete
it, make another).
Held by: `a_new_character_is_born_dressed_and_the_kit_cannot_leave`, `every_class_can_wear_its_kit`,
`the_starting_kit_comes_back_off_its_owners_corpse`, `no_one_is_born_encumbered`,
`a_fresh_character_holds_only_its_starting_kit`, `probe_no_drop.gd`,
`the_shared_vault_refuses_a_bag_carrying_no_drop`,
`the_shared_vault_takes_no_no_drop_item_loose_or_inside_a_bag`

### I6. A shot costs an arrow, and the server takes it
Ammunition goes in the ammo slot and nowhere else, nothing else goes there, and every bow
shot takes one arrow from it on the server, hit or miss, as a ledger row; with the slot empty
there is no shot. Why: a bow that fires for nothing has no cost, and a client that decided
its own ammo could shoot forever.
Held by: `a_bow_shot_takes_an_arrow_and_an_empty_quiver_fires_nothing`,
`the_quiver_gives_one_arrow_a_shot_until_empty`, `ammo_fits_the_ammo_slot_alone`,
`probe_ammo_slot.gd`

### I7. A bag moves with what it holds, and never goes inside a bag
A bag's contents follow it wherever it rests (a bag slot, the hand, a vault slot) in the
same step that moves the bag, and no path puts a bag inside another: not a move, not a
swap, not the placer, not a vault. A bag leaves a vault only by the hand, which takes its
contents along; the quick withdraw refuses one. Why: contents left behind are destroyed,
contents copied are a dupe, and a bag inside a bag is a place no window can reach.
Held by: `moves_never_create_or_destroy_items`, `death_strips_a_held_bag_and_its_contents`,
`a_granted_bag_never_lands_inside_a_bag`,
`vault_clicks_never_create_or_destroy_items`,
`a_bag_moves_between_the_hand_and_the_vault_with_its_contents`,
`two_bags_swap_with_their_own_contents`,
`a_bag_never_goes_inside_a_banked_bag`,
`the_quick_withdraw_never_takes_a_bag`,
`a_bag_lifted_out_of_the_vault_dies_with_its_holder`,
`a_bag_is_banked_with_what_it_holds_and_comes_back_whole`,
`splitting_a_bag_never_loses_what_it_holds`

## Saving and leaving

### S1. A character's stores are saved together, through one path
Every save (the checkpoint, logout, the retry queue, shutdown) writes all of a character's
stores in one transaction through `persistence::flush_connection`. Things that must land
together, like a death's XP loss and its corpse, or a quest's XP and its completion, share
one transaction. Why: a save of one store alone recreates the I1 window.
Held by: `a_death_saves_its_xp_loss_with_the_corpse`, `a_quest_turn_in_saves_its_reward_xp_with_the_completion`,
`a_death_after_an_unsaved_bank_withdrawal_leaves_the_item_in_one_place`

### S2. A failed load refuses the login; a failed save holds the relogin
A character whose stores could not be read is not let in to play on empty stores, and a
logout save that failed keeps retrying while the account's relogin is refused. Why: the
next save after an empty load wipes the real rows; a relogin before the save lands loads
older state over newer.
Held by: `a_store_that_fails_to_load_refuses_the_login`, `a_failed_logout_save_holds_the_relogin_until_it_lands`,
`a_stop_signal_saves_everyone_and_tells_them`

### S3. Leaving is never a way out
An unclean drop (a crash, a pulled cable, a killed client) leaves the body in the world,
vulnerable, for the linkdead window, and a relogin is refused until it is reaped and saved.
A panic while handling a player's message undoes that player's whole tick and then leaves
the same way. Why: an instant exit is an escape from any fight, and a relogin that boots a
live session is the Lineage II force-off.
Held by: `an_unclean_drop_refuses_relogin_until_the_body_is_reaped`,
`a_panic_undoes_only_its_own_tick_and_drops_the_sender_as_cut`,
`a_panic_puts_the_connection_back_as_it_was_before_the_batch`

### S4. Handling a message touches only the sender
`handlers::handle_message` changes the sender's own connection and sends only to the sender;
everything that reaches another player, a mob or the database happens in the steps after
the drain, from the outcomes it returns. Why: this is what makes S3's undo complete. A
handler that reached any other state would let a panic leave half a change behind.
Held by: `a_panic_puts_the_connection_back_as_it_was_before_the_batch`,
`a_panic_undoes_only_its_own_tick_and_drops_the_sender_as_cut`

### S5. A migration that a host has applied keeps its bytes
A file in the server's `migrations/` is never edited once a host has applied it, not even a
comment, and never deleted. A change goes in a new migration, whose line is added to the
test's table in the same commit.
Why: sqlx checksums each migration by its bytes, and a server refuses to boot on a database
that applied different ones. Every other test migrates a fresh database, so nothing else
notices. On 2026-11-06 a merge on the public-hosting branch reworded a comment in the
already-applied `0013_hunger.sql`; that build would have refused the host's database on
cutover day, with the old build already stopped (found 2026-11-30 by rehearsing the cutover).
Held by: `every_shipped_migration_keeps_its_bytes`,
`every_migration_is_embedded_with_lf_line_endings`

## Death

### X1. A death stands
A death writes its corpse, the stripped gear and coin, and the XP loss together, and a
character that left dead comes back dead (once, with no second penalty). Nothing a player
does afterwards (a relog, a crash, a panic) undoes it.
Held by: `a_dead_character_stays_dead_on_relogin_and_pays_once`, `a_dead_character_with_full_pools_is_told_it_is_dead`,
`a_death_saves_its_xp_loss_with_the_corpse`, `a_panic_undoes_only_its_own_tick_and_drops_the_sender_as_cut`

### X2. The dead can only do what the dead may do
A dead player can talk, respawn, accept a resurrection, manage the group and leave;
everything else (loot, inventory, combat, casting) is refused. Why: a dead player looting
their own corpse before respawning voided the corpse run.
Held by: `dead_players_cannot_loot_or_touch_inventory`, `a_dead_caster_casts_nothing`,
`respawn_requires_being_dead`, `dead_group_member_gets_no_xp_share`,
`a_vault_click_needs_a_banker_in_reach_and_a_living_hand`

## What the client may and may not decide

### A1. The server decides every outcome
Rolls, damage, heals, speed, swing timing, what a class may equip or cast: the server
computes them. A client message is a request, never a result. Why: anything a client
decides, a modified client decides in its own favour (the user's rule of 2026-10-19).
Held by: `the_server_rolls_the_melee_miss`, `a_heal_is_its_listed_number`, `the_server_decides_run_speed`,
`the_swing_rate_limit_reads_the_players_haste`, `cast_spell_rejected_before_cast_time`,
`equipping_is_refused_by_class_and_dual_wield`, `a_spell_not_memorized_is_refused`

### A2. A refusal costs nothing and tells the truth
Every gate runs before anything is spent (mana, stamina, a cooldown, a skill roll), and the
refusal sends the client the server's true state so its view is corrected. Why: a refusal
that costs something is a grief or a free skill-up; one that says nothing leaves the
client's view wrong until a relog.
Held by: `enemy_spell_without_a_target_refunds_and_reports`, `ally_heal_refuses_out_of_range_and_costs_nothing`,
`binding_a_stranger_is_refused_and_costs_nothing`, `a_refusal_reaches_only_the_caster_with_the_true_mana`,
`move_item_empty_source_corrects_client`

### A3. Untrusted input is checked once, at the message
A non-finite number, a negative coin amount or a malformed message is dropped where it
arrives, and range checks are written so that a bad number refuses (keep only when in
range). Random messages and random bytes never crash the handler. Why: NaN passes every
`if dist > range { refuse }` test.
Held by: `nan_move_direction_is_dropped`, `a_players_facing_reaches_the_watcher`,
`a_forged_negative_coin_amount_moves_nothing`,
`random_client_messages_never_panic_the_handler`, `random_bytes_never_panic_the_decoder`,
`a_chat_line_cut_inside_a_multibyte_char_does_not_crash_the_server`,
`a_flung_gm_lands_for_the_formulas_damage`

### A4. Reach and rate are the server's
Everything aimed at something (a spell, an inspect, a vendor, a loot) checks the distance on
the server, and things a client could repeat are limited per tick or per swing. Refusals
for far, offline and never-existed targets read the same. Why: naming an id from across the
world, or a datagram with fifty casts in it.
Held by: `heals_reach_30_m_and_not_past_it`, `pvp_nuke_refuses_out_of_range`, `inspect_player_refuses_beyond_range`,
`one_cast_per_caster_per_tick`, `a_burst_of_drops_in_one_tick_is_capped`,
`a_vault_click_needs_a_banker_in_reach_and_a_living_hand`

### A5. The ground and the sight are the server's
Where everything stands is the server's own ground (the client's terrain, compiled in), a
player's step up a slope is what the client's body could take and no step climbs a face past
the limit however short or however slanted (a diagonal or a zigzag up a cliff), a mob or pet
climbs nothing a player cannot and gives up on a target above a face, taking no damage while
it is held there or walks home (it cannot answer), and nothing targeted
reaches through the terrain: a spell, an arrow, an AoE's reach or an idle mob's notice. A fall is the server's too: it begins where
the ground drops away under a step, lands on the server's ground and costs what the height
says (an amount set by the height alone since 2026-12-01, so hit points decide who survives it
and no height kills by rule), and neither a Quit nor a port mid-air gets out of the landing. And the walkable
world is closed: the mountains outside its edge are a face at their foot all the way
round, so nobody walks out of the zone or off the plate. The one place the walkable world
meets the plate's edge is the open sea (the Sundered Bay, since 2026-12-15): there the
plate's edge holds a swimmer as it holds everyone, and no land reaches the edge behind it.
The plate's edge itself holds
every body that stands on it, on foot, swimming and in the air: a step or a fall that would carry it
off the map ends at the edge. A fall never carries a body upward. A GM's flight is the one body
not on the ground, and it is the server's too: flown by the server above its own ground, on
the plate and under a ceiling, saved on the ground below, unseen by mobs and unable to
fight. Why: a modified client
that sent its own height, walked up a cliff, cast from behind a hill, or never reported a
fall.
Held by: `micro_steps_climb_no_face`, `a_step_up_a_face_too_steep_to_climb_is_refused`,
`a_nuke_and_a_heal_across_a_ridge_are_refused_and_land_from_the_crest`,
`a_bow_needs_sight_of_its_target`, `an_idle_mob_behind_a_ridge_notices_a_player_only_at_the_crest`,
`a_mob_on_a_rise_closes_to_melee_with_a_player_at_its_foot`,
`a_walk_off_a_ten_metre_ledge_costs_what_ten_metres_cost`,
`a_quit_in_mid_air_still_takes_the_landing`,
`a_fall_to_zero_leaves_the_corpse_where_the_body_landed`,
`a_flier_is_held_above_the_ground_on_the_plate_and_under_the_ceiling`,
`a_diagonal_climbs_no_face`, `nobody_walks_out_of_the_zone`,
`a_gap_in_the_mountains_is_a_way_out`,
`a_way_round_the_western_headland_is_a_way_out`, `nobody_swims_off_the_plate`,
`nobody_steps_off_the_plate`, `a_walk_to_the_plates_edge_ends_at_the_edge`,
`a_fall_toward_the_plates_edge_lands_on_the_plate`,
`a_body_falling_into_a_fold_between_two_faces_is_never_carried_up`,
`random_walks_never_break_the_rules_of_where_a_body_may_be`,
`a_mob_at_a_face_stops_and_gives_up`,
`a_mob_at_a_face_gives_up_and_walks_home`,
`a_mob_held_below_a_face_evades_until_it_is_home`,
`a_mob_below_the_plateau_ramp_gives_up_on_a_player_on_its_edge`

### A6. What stands on the ground stops a body and a line of sight, and it is the server's
The zone's trees, rocks, walls and set pieces are solids the server holds (the client's
scenery, baked and compiled in). The server takes every step itself and turns it aside or
stops it at a solid, so a client that ignores its own obstacles is held at the server's. No
step crosses a solid, however fast or however squeezed. Everything put somewhere without
walking there (a login, a respawn, a port, a resurrection summon, a spawn, a landing) stands
at a point clear of every solid that a body can also walk away from, and that its feet could
have taken it to from where it was asked (never the top of a cliff over it: at the mountains'
foot that is outside the zone), and a pet is summoned
on its owner's side of a wall. Nothing targeted reaches through a solid: every sight check
asks the ground, and the ground carries what stands on it. And nothing in the zone closes
ground a body could be put on and never leave. Why: a modified client that walked through
a wall, a cast or a pet sent through one, a body or a mob put where nothing can reach it.
Held by: `a_direction_held_through_a_house_ends_at_its_face`,
`a_body_slides_round_a_trunk_and_carries_on`,
`the_largest_step_crosses_nothing`,
`a_body_squeezed_between_solids_is_never_squirted_across_one`,
`random_walks_never_end_inside_anything`,
`a_body_is_never_put_in_a_gap_it_cannot_leave`,
`a_login_inside_a_solid_lands_beside_it`,
`a_spawn_under_scenery_stands_beside_it`,
`a_pet_summoned_at_a_wall_appears_on_its_owners_side`,
`a_spell_through_a_house_is_refused_and_lands_round_the_corner`,
`a_line_through_a_solid_is_blocked_and_one_over_it_is_not`,
`coldruns_four_gates_are_open_and_the_wall_beside_them_is_not`,
`coldruns_walls_are_shut_everywhere_but_at_their_gates`,
`every_one_of_the_towns_people_is_walked_to_from_the_arrival_point_and_back`,
`nothing_in_the_zone_closes_a_pocket_a_body_could_be_put_in`,
`a_file_round_trips_and_a_damaged_one_is_refused`,
`a_body_moved_out_of_a_solid_is_stood_on_a_floor`,
`a_line_from_inside_a_crown_sees_out_and_other_solids_still_block`,
`a_falling_body_turned_past_the_edge_by_a_solid_is_not_set_down_inside_it`,
`a_body_put_out_of_a_rock_at_a_cliff_foot_is_not_put_on_the_cliff_top`,
`nobody_is_put_out_of_the_zone` (every solid near the zone's edge, a body put inside it: 41 of
237,947 bodies put inside solids on walkable ground were set on the mountains before
2026-12-10)

### A7. Water is the server's
Where water is, and what it does to a body, is the server's own (`data/waters.toml`, held to
the client's `ZoneLayout.WATERS`, `RIVERS` and `SEAS` by `tools/check_water_lockstep.gd`).
A lake is a level within reach of a centre; a sea is a level over an outline, and its
open sea is the far water past a line inside it. A body in water deeper
than its draft is carried by the server between the bed and the floating height at a
swimmer's share of its run speed: no vertical a client sends puts it above the one or under
the other, and on dry ground a vertical moves nobody. Deep water catches a fall at no cost
and shallow water catches nothing. A land creature never stands in swimming depth: its step
there is refused as a step up a face is, so it evades at a shore as below a cliff, and the
water is an escape and never a place to kill from; nothing roams or is put there. Water is a
road (a swimmer lands wherever the ground rises gently out of it), so the walk that proves
nobody leaves the zone swims too, and a water is closed at the edge of its reach. A sea is
closed everywhere inside the plate and reaches the plate's edge only in its open sea, where
the edge holds a swimmer (A5); a corpse that sinks short of the open sea lies no deeper than
a swimmer with no skill dives. Why: a
modified client that sent its own depth or walked the bed at a run, a lake that was a free
perch over every mob on its shore, and a shore that was a way onto ground the walkers'
proof never looked at.
Held by: `a_walker_wades_then_floats_and_a_face_holds_it_in_the_water`,
`a_swimmer_dives_to_the_bed_and_rises_to_the_surface_and_no_further`,
`deep_water_catches_a_fall_and_shallow_water_does_not`, `a_swimmer_walks_out_up_a_bank`,
`a_land_mob_stops_at_swimming_depth_and_evades_there`, `a_pet_swims_where_a_land_mob_does_not`,
`a_land_mob_found_in_swimming_depth_is_set_down_ashore`,
`swimming_depth_is_never_roamable`,
`every_compiled_water_is_deep_somewhere_and_closed_at_its_edge`,
`every_compiled_sea_is_deep_and_closed_inside_the_plate`,
`a_sea_is_where_the_ground_is_below_its_level_inside_its_outline`,
`a_river_may_end_in_a_sea_at_its_level_and_nowhere_else`,
`a_walker_wades_into_the_bay_swims_dives_and_sinks`,
`a_mob_chasing_a_swimmer_stops_at_the_waterline_and_gives_up`,
`a_walker_swims_the_lake_and_dives_to_its_bed`, `nobody_walks_out_of_the_zone`,
`a_body_let_go_under_deep_water_stays_at_its_depth`,
`a_jump_stopped_under_a_floating_height_is_afloat` (a jump held by an underside under deep
water's floating height is afloat: the walk soak's find of 2026-12-10), and the walk soak
(`random_walks_never_break_the_rules_of_where_a_body_may_be`), which swims half its walks.

### A8. Air is the server's, and leaving is no way to a fresh breath
A body whose head is under water uses a second of air a second on the server's count, and
gets it back only with its head out. Out of air it is hurt every two seconds, 10 the first
time and double each time after, until it breathes or dies: an amount, so hit points buy
time and nothing kills by rule. The client is told the number (`BreathUpdate`, to the owner
alone) and draws a bar; nothing it sends changes its air, its drowning or its Swimming skill
(the server rolls it, one roll per six seconds of swimming that moved the body, and a
swimmer's speed and air are what the server's score gives). A body that leaves the world
under water lingers and goes on breathing like any other; when it comes back it is where it
was, at its depth, with the air it left with (kept in the server's memory by character; a
restart forgets it, with everyone out of the world). Water breathing (Enduring Breath) is a
buff the server puts on and the server reads: its bearer breathes under water as above it,
for as long as the server's own buff lasts (by the caster's level); the client only shows it.
Nothing else uses air: the open sea tires nobody with its head out (since 2026-12-17; its
fatigue of 2026-12-15 was World of Warcraft's rule, not EverQuest's or Monsters and Memories'),
and a seated swimmer breathes as any other. The dead hold no breath and are hurt no
more, and a corpse lies on the bed, where its owner dives for it. Why: a modified client that
held its breath for ever or swam at any speed, and a relog in the middle of a long dive that
would have been a full breath for the price of a login.
Held by: `air_runs_down_under_water_and_comes_back_ten_times_as_fast`,
`out_of_air_the_drowning_doubles_until_the_body_breathes`,
`hit_points_decide_who_drowns_and_when`, `leaving_is_no_way_to_a_fresh_breath`,
`the_dead_hold_no_breath_and_come_back_with_all_of_it`,
`the_swimming_skill_makes_a_swimmer_faster_and_is_learned_by_moving`,
`swimming_is_capped_by_level_alone`, `a_diver_runs_out_of_air_and_drowns`,
`a_body_that_dies_afloat_leaves_its_corpse_on_the_bed`,
`a_body_that_leaves_under_water_comes_back_as_it_left`,
`a_body_landed_on_a_shallow_bed_is_in_the_water_at_once`,
`a_racial_start_above_the_cap_stands_and_waits_for_the_cap`,
`water_breathing_needs_no_air_and_its_end_brings_the_need_back`,
`enduring_breath_lets_a_diver_stay_under`,
`the_open_sea_tires_nobody_with_its_head_out`,
`a_swimmer_sits_afloat_in_the_open_sea_and_never_tires`, and the walk soak, which keeps
its own book of every body's air

### A9. What other players see a character doing is the server's, and it moves nothing
The pose the players in view are told (`PlayerPose`: standing, crouching, sitting, lying,
swimming, flying) is worked out by the server from its own state: its flight, its swimming,
its feign roll, the seated flag set by the Sit intent it checks. The one exception is the
crouch flag on a Move, read into the pose and into nothing else. It goes only to the players
who already receive the character's position, never to the character, at most once per
half second however many Sit and Stand a client sends, and a newcomer is told it with the
spawn. Nothing reads a pose back: not movement, combat, regen or any mob. Why: a stance
another player could fake would lie to every screen in view, and a relay with no limit is a
flood any client can start.
Held by: `a_pose_is_the_first_state_that_holds`,
`a_pose_is_told_on_change_and_not_again_inside_the_interval`,
`a_watcher_is_told_a_players_pose_and_nobody_else_is`,
`a_newcomer_is_told_the_pose_with_the_spawn`, `a_flier_is_told_as_flying`,
`a_watcher_on_the_bank_is_told_a_swimmer_swims`, `probe_pose_relay.gd`

### A10. A current carries only a swimmer and a boat, never trains a swimmer, and never beats a run
A river is a line of points, each with a water level and a speed, held to the client's
`ZoneLayout.RIVERS` by `tools/check_water_lockstep.gd`; within its reach the river decides
the water level, before any lake. The current runs along the line, strongest in the middle
and nothing at the banks, and the server adds it to a swimmer's step before the obstacles and
the slope rule, so a current carries a body nowhere a stroke could not. It carries a swimmer
and nobody else on their own: a wader, a flier, a pet, a corpse and a dropped bag stay where
they are. Since vehicles slice 1b it carries a boat with someone at its helm as well, read
under the boat's middle and added to the pull before the boat's own rules (A14), so it
carries a boat nowhere an oar could not; a boat with nobody at its helm lies where it was
left (a boat's speed is its kind's own, A12, so the two limits that follow are the
swimmer's). It is never more than `MAX_CURRENT` (1.3 m/s), so a swimmer with no skill (40% of a run, 2.0
m/s) always makes headway upstream, and a master swimming with it (70% of a run plus the
current) is never faster than a run. Drift alone teaches nothing: a Swimming roll needs a
stroke of the body's own. A river's levels never rise along its line, its grade is never
steeper than 1 in 1, and it ends in still water at that water's level. Why: a river that
carried a corpse or a bag away from its owner, a swimmer that sat in a current and learned
its skill for free, a current that was a faster road than running, and a river with nowhere
to end.
Held by: `a_rivers_level_falls_along_its_line`,
`the_current_runs_down_the_middle_and_dies_at_the_banks`,
`a_river_that_breaks_a_rule_is_refused`, `the_current_obeys_both_rules`,
`every_compiled_river_is_deep_somewhere_and_closed_at_its_banks`,
`a_current_carries_an_idle_swimmer_and_teaches_it_nothing`,
`a_fresh_swimmer_makes_headway_and_a_master_is_no_faster_than_a_run`,
`a_wader_in_a_river_is_not_carried`, `a_swimmer_is_carried_down_a_river_and_can_swim_up_it`,
`a_rivers_current_carries_a_boat`, `probe_river.gd`, the walk soak, which lays a river
across half its watered grounds, and the vehicle soak, which holds a boat to its speed and
the current's and a boat nobody rows to the current alone

### A11. Every solid in a body's way is a floor, and the jump is the server's
A solid carries a standable flag or it does not, and the server's compiled obstacle file
says which (the client's bake writes it, the lockstep check holds the two copies equal).
Since 2026-12-11 every solid that stands in a body's way is standable, flat at its highest
corner whatever its shape (the user's call: "If it is an object of any size, the player can
stand on it"; "we arent trying to achieve realism"): a barrel, a crate, a wall, a boulder, a
crag, a trunk, a roof. What a body walks under (a tree's crown, a lintel, a lantern) stands in
nobody's way and is no floor; before 2026-12-11 only the pieces built standable were floors
and everything else was a column from the ground up. A body stands on a top only when it
reached that top by a step of at most `STEP_UP` (0.5 m) or by a jump. A solid whose
underside is above a body's head is walked or swum under, and a top over the head stops a
rising body there. The jump is the server's: the client's flag asks for one, and the server
takes it only from a body standing on its footing (the ground or a top), not afloat, flying,
dead, rooted, stunned or mezzed, at `JUMP_SPEED` (7 m/s) against the fall's gravity, so it
rises about 1.2 m whatever the client says, and a fall counts from the top of the jump. Only
a jump the server took is shown to the players in view (`PlayerJumped`, at most one a half
second); one it turned down is shown to nobody (before 2026-12-12 a refused jump still sent
the cue, so peers saw a hop that never happened). Every
top built to be stood on is reachable from walkable ground and not in the last band a jump
barely reaches; every top can be left again and is out of the water
(`tools/check_standables.gd`); no jumper gets out of the zone or onto ground it could not
leave, and no chain of jumps across the tops does either (`nobody_climbs_out_of_the_zone`).
Why: a modified client that jumped higher or twice, climbed a cliff by hopping up crags or
crates, or put itself on a perch nothing can reach; and a bridge or an arch that could not
be walked under. A top a mob cannot reach is a perch, and the evade rule (C5) holds there as
below a cliff. A solid set on a top is a wall there as it is on the ground: the bake measures
a solid from the floor it rests on, the ground or another solid's top
(`ZoneObstacleBake.floor_under`), so a spire on a dais or a tier, a merlon on a wall or a roof
on its room is not walked through (before 2026-12-10 ten on the Ossuary's dais were).
Held by: `a_step_is_stepped_onto_and_a_block_or_a_rock_is_a_wall`,
`a_body_walks_under_a_bridge_whose_underside_clears_its_head`,
`the_top_under_a_point_and_the_ceiling_over_a_body`,
`a_stand_flag_without_the_walk_flag_is_refused`,
`a_body_steps_onto_a_low_deck_and_off_it_again`,
`a_block_higher_than_a_step_is_a_wall_to_a_walker`,
`a_body_jumps_onto_a_block_and_lands_on_it_for_nothing`,
`no_jump_reaches_a_block_higher_than_a_jump`,
`a_jump_is_taken_only_from_a_footing_and_a_fall_counts_from_its_top`,
`a_jump_is_asked_on_the_rising_edge_and_relayed_only_when_taken`,
`a_jump_reaches_the_players_nearby_once_and_moves_nobody`,
`a_body_walks_under_a_bridge_and_a_jump_under_it_stops_at_its_underside`,
`nobody_jumps_out_of_the_zone`, `a_step_bent_onto_a_top_stands_on_it` (a step bent along a
hillside onto a top stands on it), `a_step_up_under_a_deck_stops_before_the_head_meets_it`
and `a_body_walking_up_under_a_deck_stops_with_its_head_under_it` (a step up a ramp under a
deck stops before the head meets the underside; the walk soak's two finds of 2026-12-10),
`a_body_is_not_put_where_it_would_be_lifted_into_a_deck` (a body put down is judged where it
comes to rest, on the tops within a step of it),
`probe_standing_on_scenery.gd` (its body's jump peaks at the server's 1.225 m; it peaked at
1.283 m before 2026-12-10), `check_standables.gd` (its ON rule: every solid a body on a top
would run into is a wall), `check_tor_climb.gd` (a body walks and
jumps up each lookout tor and reaches every tier, so a solid set on a tier cannot cut the climb
off; since 2026-12-10), `nobody_climbs_out_of_the_zone` and `a_stair_up_a_cliff_is_a_way_out`
(every chain of jumps over the tops, read generously, reaches no ground outside the zone; a
planted stair up a cliff is found; since 2026-12-11), and the walk soak, which stands
columns, standable blocks and bridges on its grounds and jumps when its bytes say to.

### A12. A vehicle goes where the server lets it, and a seat is no way out of anything
Vehicles (`docs/design/vehicles.md`, slice 1a, since 2026-12-15; the flying mounts of
`docs/design/player_flight.md` are its one-seat kinds): a vehicle is a server entity with
seats, summoned by a deed its owner holds. Using the deed asks the server, which alone puts a
vehicle in the world and a body in a seat. A seat is refused to the dead, to a GM in flight, in
a fight (a blow dealt or taken, or a hostile spell cast, in the last 10 s, or any mob hunting
the player), while falling, rooted, stunned or mezzed, while swimming for anything but a
boat (a boat is boarded, and launched, from the water), and within 2 s of the last
seat change; a vehicle appears only where its whole hull has room, and a player has one
vehicle out at a time. Taking a seat settles the world round the boarder as a takeoff does:
every mob forgets them, what they left ticking ends, their pet stands down.
The server moves the vehicle (`step_air`; a boat by `step_water`, A14), from the Move of whoever sits at the helm and
nothing else: a direction and a facing, never a position; at the kind's own speed with no
boost, turning at the kind's own rate; holding still when the driver's Moves stop coming. Its
hull (a few circles as tall as the kind) moves whole or not at all: over the flight map's
flyable cells only (the ground a foot reaches from the town, a margin of 120 m round it, and
the holes it encloses; never the plate's outer ring of cells), so the mountains that close the
zone close it to a vehicle; never into ground that rises faster than a tick's reach (a cliff
is climbed, not flown into, and so is the wall where a lower water meets a higher one);
stopped by every solid as a body in the air is, over the whole
hull from its base to its top, the way there tested in pieces no circle can skip a wall
between; never more than `VEHICLE_MAX_HEIGHT` (120 m) over the floor under it; never with
its top in an underside. A passenger's Moves steer nothing, and a body aboard is where its
seat is.
From a seat nothing is fought, cast, dropped, looted or bound, mobs do not see anyone
aboard, nobody fights to or from a seat (`combat::can_attack`; a pet left on the ground is
fair game), and nothing is earned there: a kill credited to someone aboard pays nothing, and
nobody aboard takes an XP share. A seat counts as sitting for `/camp`, but a helm that
steers is not sitting still: steering ends a camp, as a step does on foot.
The client draws a vehicle and predicts its driver's step with the same numbers and the same
rule, both held to the server's.
Why: a vehicle that flew out of the zone, through a wall or onto a perch; a seat taken to
leave a fight, or to farm from where nothing can answer; a hull steered by someone who is
not at its helm; a client whose own idea of the step flies where the server's does not.
Held by: `a_seat_is_refused_in_a_fight_and_taken_after_it`,
`a_vehicle_is_held_inside_the_zone_and_under_its_ceiling`, `a_cliff_is_climbed_not_flown_into`,
`a_wall_of_water_is_climbed_not_flown_into`,
`a_vehicle_flies_over_a_house_and_never_through_it`,
`a_vehicle_never_puts_its_top_into_an_underside`,
`a_hull_stops_a_hair_under_a_deck_and_still_moves`,
`a_vehicle_off_a_plateau_comes_down_a_reach_a_tick`, `a_long_hull_stops_whole_at_a_wall`,
`a_turn_into_a_wall_is_refused`, `a_tall_hull_does_not_pass_under_a_low_bridge`,
`a_hull_rests_on_the_highest_ground_under_it`, `a_bad_kind_does_not_load` (a kind too fast,
too thin, in two pieces, or whose tick outruns its sweep),
`every_deed_names_a_vehicle_in_the_table`, `no_rider_reaches_the_rim_of_the_compiled_zone`,
`nobody_fights_to_or_from_a_seat_or_the_air`, `a_kill_credited_to_someone_aboard_pays_nothing`,
`nobody_aboard_takes_an_xp_share`, `an_owner_flies_their_griffon_and_gets_off_near_the_ground`,
`a_helm_that_steers_is_not_sitting_still`,
`an_owner_alone_camps_only_while_it_holds_and_lands_before_putting_away`,
`random_voyages_never_break_the_rules_of_a_vehicle` (the vehicle soak: every tick of every
voyage, each vehicle where one may be and no further than its kind allows, through nothing
solid; a slow hull is flown at walls of water it cannot climb in a tick), `the_step_fixtures_are_current` and `check_vehicle_step.gd` (the server's answers for
860 steps in the air, 60 of them at a wall of water, replayed through the client's copy of
the step), `check_vehicle_lockstep.gd` (the kinds table), and `probe_vehicles.gd` (the body
sits, steers and leaves only on the server's word, and the helm's prediction holds at 60, 15
and 10 frames a second).

### A13. Nobody leaves a vehicle to wherever their seat happened to be
A body leaves a seat for the ground, and only for a spot the server chose: a landing spot
(`landing_spot`: bare, dry ground a foot reaches from the town, with room for a body; never
on or under a top). Asking to get off (`Disembark`) is let only while the vehicle is within
`VEHICLE_LAND_HEIGHT` (3 m) of the floor under its hull and its middle is over a landing
spot, and the body is set down there. Every other way out of a seat ends at the vehicle's
set-down spot, the last landing spot its middle passed over: the vehicle put away (an owner
aboard a vehicle that is theirs to fly, the helm their own or empty, lands it first; with
someone else at the helm, or from the ground, the deed puts it away where it is), its deed
out of its owner's holdings (sold, traded, dropped, banked, lost with a death), its owner out
of the world, its park time run out empty; a death (the body is set down before the corpse is
made, so no corpse lies on a crag or past the zone's edge); and every server move of a body
(a port, a resurrection summon, a respawn) takes it off its vehicle first. A save writes that
spot, so nobody logs in in the air or on a perch. Only an owner whose deed went while they
rode pays for the height they were at; a passenger pays nothing for what someone else did.
From a boat the spot is in the water, not on the ground (`water_spot`: water a swimmer
reaches from the town, with room for a body; afloat where it is deep enough to swim, on the
bed where it is waded): under the boat's middle for whoever climbs out, and the last such
spot its middle lay over for every other way out. Nobody leaves a boat for the bank, a pier
or a bridge, and nobody falls from one; a climb out where there is no room under the boat is
refused, never sent back to an earlier spot.
A seat is taken from within the kind's reach of the hull along a run a body could walk
(never through a wall), with no floor or roof between the body and the hull where the hull
is nearest it (never through a deck from under it or a roof from inside), on a vehicle moving
no faster than a run, and only when it is free;
the seat asked for or, with none named, the helm for the owner and a passenger seat for
anyone else. A vehicle that is not there (made up, or gone) and one out of reach are refused
with one line, and what the body's own state refuses is said first, so no answer to a
`Board` tells which vehicles are out in the zone.
Why: a seat used as a ladder (ride over a wall, a cliff or the zone's edge and step off);
a corpse or a login where no foot reaches; a passenger killed by an owner who logs out; a
hand through a wall.
Held by: `a_body_is_set_down_on_bare_reachable_ground_only`,
`a_body_aboard_is_saved_on_the_ground_and_a_port_takes_it_off`,
`a_passenger_rides_and_is_set_down_when_the_owner_leaves`,
`a_passenger_who_quits_in_the_air_is_saved_on_the_ground`,
`a_port_takes_a_rider_off_their_vehicle`,
`a_newcomer_is_shown_the_vehicle_then_who_sits_on_it`,
`an_owner_lands_what_is_theirs_to_fly`,
`the_owner_is_given_the_helm_and_anyone_else_a_passenger_seat`,
`an_owner_alone_camps_only_while_it_holds_and_lands_before_putting_away`,
`an_owner_flies_their_griffon_and_gets_off_near_the_ground` (too high to get off, the quick
second summon refused, the deed destroyed in the air a fall its owner pays for, a made-up
vehicle asked for in a fight answered with the fight),
`random_voyages_never_break_the_rules_of_a_vehicle` (seats and bodies agree every tick, a
seat is taken only by someone who might, and whoever leaves one is on the ground at a
landing spot, unhurt unless they let their own deed go in the air; from a boat, in the water
where it lay), `a_body_leaves_a_boat_into_the_water`,
`a_rowboat_is_launched_rowed_and_left_into_the_water`,
`a_hull_is_not_boarded_through_a_floor_or_a_roof`, and `probe_vehicles.gd`
(a Teleport takes the local body out of its seat at once).

### A14. A boat lies only where all of it floats, and climbs no rapid and crosses no wall of water
A boat (a vehicle whose medium is water, vehicles slice 1b, since 2026-12-15) is under A12 and
A13 with these in place of the air's rules. It is launched by its deed on water beside its
owner or round them (`boat_berth`: within the kind's reach of the owner along a clear run,
the whole hull afloat), never on land. Its hull lies whole on water or does not move: under
its middle and every point it is read at (each circle's middle and four points of its rim)
there is water a swimmer reaches from the town (the flight map's landable water, so no boat
is ever on a pond past the zone's edge), at least the kind's draft deep, whose surface falls
no more steeply than `BOAT_MAX_GRADE` (0.05: a rapid, a chute or a fall is a wall to a boat
from above and from below), and the levels under all of them are within
`WATER_LEVEL_TOLERANCE` (0.3 m, and the most such water falls over the distance between
them) of the level under its middle, so no hull lies across a step in the water. It rides
with its base the kind's draft under the surface, and no solid is in it from there to its
top: a pier or a rock stops it, and a bridge it does not fit under. Nor is any solid under it
that a swimmer at the surface could not pass over (its top between a swimmer's feet,
`FLOAT_DRAFT` under the surface, and the hull's base): a boat goes nowhere a swimmer could
not. A river falls as steeply at a corner of its line (the wedge outside a bend) as the
steeper of the stretches that meet there. A step is tested in
pieces no longer than 1.5 of the hull's smallest radius, each one afloat by all of that and
riding within the same tolerance of the piece before it (the points a hull is read at are a
cross along the world's axes, which on the slant leaves room between two pieces for a wall
of water). The driver's climb and dive are not read: a boat has no up. A boat with nobody at
its helm does not move; one whose driver's Moves have stopped is carried by the current
alone.
Why: a boat rowed up a chute or over a fall, or over a sunken wall, is a road a swimmer does
not have, and nobody aboard could climb out over what it crossed; a hull across a step in the
water or over a shoal is a hull that is nowhere; a boat launched inland, or
berthed past a wall, is a way through it; a small fast hull that is only asked about where
its step ends goes through a post, over a spit and across a wall of water.
Held by: `a_boat_rides_at_the_waterline_and_is_held_by_the_shallows`,
`a_boat_slides_along_a_bank`, `a_boat_is_held_at_the_head_of_a_rapid`,
`a_hull_never_lies_across_a_step_in_the_water`,
`a_small_hull_rowed_slantwise_never_hops_a_step_in_the_water`,
`a_fast_boat_is_tested_all_the_way`, `a_boat_fits_under_a_bridge_or_does_not`,
`a_rivers_current_carries_a_boat`, `a_boat_is_berthed_on_the_water_beside_its_owner`,
`a_boat_is_held_by_a_sunken_wall_a_swimmer_cannot_pass`,
`a_bend_falls_as_steeply_as_its_steeper_stretch`,
`a_bad_kind_does_not_load` (a boat with no draft, a flier with one, a seat under the
waterline), `a_rowboat_is_launched_rowed_and_left_into_the_water` (inland the oar launches
nothing; a climb in the helm's Moves lifts no boat; a swimmer's flier is refused from the
water), `random_voyages_never_break_the_rules_of_a_vehicle` (every boat afloat by the soak's
own reading after every step, no stretch of its way longer than a piece off water it floats
on, its middle across no wall of water, through nothing solid), `the_step_fixtures_are_current`
and `check_vehicle_step.gd` (the server's answers for 400 boat steps and 120 berths, over
shoals and walls in the water too, replayed through the client's copy),
`check_water_lockstep.gd`, and `probe_vehicles.gd` (the helm's prediction rows the server's
step, the current included, the fastest river's at low frame rates too).

### D1. Dev tools are gated and audited, or refused
A dev command runs only for a GM account or a dev-mode server, and only if its audit row
was queued; one that cannot be recorded is refused. A refused attempt writes nothing and
says nothing. Why: the tools are deliberate and essential for testing; this is what keeps
them from being anyone else's.
Held by: `is_gm_gates_dev_commands`, `gm_commands_are_audited_only_when_authorized`,
`gm_command_burst_is_recorded_whole`, `death_broadcast_is_a_dev_command`,
`a_flung_gm_lands_for_the_formulas_damage`,
`a_gm_flies_where_it_steers_and_lands_unhurt`,
`mobs_forget_a_flier_and_a_flier_cannot_fight`

## Creatures

### C1. A wanderer never chooses ground inside the town
The wandering animals of the roam table pick where they appear and where they walk, and none
of it is ever within 150 m of the town's middle: not a spawn spot, not the end of a leg, not a
leg's line, not a pack follower's line to its leader, and never the home a fight or a charm
leaves it with. A chase can still bring one in, as it can a camp mob, and it walks home after.
Why: an aggressive animal that settled among the vendors would kill everyone who logs in there.
Held by: `a_wanderer_never_chooses_ground_inside_the_town_ring`,
`a_follower_keeps_to_its_leader_and_never_cuts_through_the_town`,
`a_wanderers_home_is_where_its_fight_began_and_never_where_a_charm_ended`,
`a_line_through_the_town_is_refused_and_one_round_it_is_not`

### C2. A wanderer stays on ground it can walk back from
Wanderers appear and walk only on the roam map: floors reachable from the town without
crossing a face, in either direction. A mob never falls and the slope rule refuses only a step
that rises onto a face, so without this an animal would walk down a cliff into a pocket it can
never leave, or out onto a perch. Why: a mob somewhere no path leads is a mob nobody can reach
or one that can be hit from where it cannot answer.
Held by: `a_roam_step_onto_a_face_is_refused_going_down_as_well_as_up`,
`a_pit_reachable_only_downhill_is_not_roamable`,
`a_face_is_never_roamable_and_the_ground_behind_it_is_not_reached`,
`an_idle_wanderer_off_the_map_steps_onto_its_home`

### C3. One pet at a time, and a charm takes nothing from anyone
A new pet replaces the old one: a summoned pet is dismissed, a charmed one is handed back as
the mob it was, hostile to its charmer, with its HP and with the record of who had hurt it. A
charmed pet that has died stays a body. A charmed mob holds its place in its camp or its pack
for the charm's life. Why: each is a way a charm paid for nothing. A dead pet handed back
dropped its loot with no fight; a charm that wiped the damage record took the kill from
whoever did the work; a slot that refilled during a charm held one mob more after it, every
cast.
Held by: `a_second_charm_drops_the_first_which_turns_on_the_caster`,
`a_new_pet_replaces_the_old_and_a_charmed_one_comes_back_angry`,
`a_charmed_member_holds_its_head_so_a_charm_never_overfills_a_slot`,
`a_charmed_pet_that_dies_as_its_charm_runs_out_is_not_handed_back`

### C4. A respawn is never handed to whoever waits for it
A wanderer comes back at a fresh spot in its region, at least 60 m from every player's body,
and a pack short of members is refilled without waiting for its last one to die. Why: a spawn
that appears beside the player who killed it is a farm, one that appears on a fight is a
death nobody earned, and a pack that waits for its last member can be kept out of the world
by anyone who leaves one alive.
Held by: `a_respawn_never_lands_beside_a_player`,
`a_wanderer_appears_in_its_region_clear_of_every_body`,
`a_pack_is_refilled_beside_its_leader_while_one_member_lives`

### C5. A mob is as wide as a player, and one that cannot reach its target takes no damage
A mob or a pet is stopped by the same solids as a player, at the same body radius, so there
is nowhere a player fits and a mob does not. A mob held at a wall tries to walk round it;
while its steps are not going as aimed, past a second's grace, it takes no damage, and after
eight seconds with no way found it gives up on that target (the rule for a mob below a
cliff, A5). A tree on the way costs it a step aside and never makes it immune. Only a step
with the whole way to its target open counts toward the clear second that ends a mob's being
held; a glance never does. So a mob circling a crate or a roof whose top holds its target
gives up after eight seconds, walks home and heals, whatever it lost meanwhile (before
2026-12-12 it swung wide at each corner, ran back in clear and started over, circled for
good, and could be chipped down from the top at no risk). A step aimed (nearly) straight up
or down at its target is held too: a mob under a bridge or an arch its target stands on can
get no closer, and before 2026-12-12 it stood there for good, neither evading nor giving up,
open to anyone beside it (the mob soak's first find). A mob stepping off a top more than a
step high slides clear of that top's side, or does not step: left overlapping it, its next
step began inside a solid and the placement search shoved it metres in a tick (the soak's
second find), and that slide must leave it a real step's worth further along its aim or
the step is held: a mob beside a crate a step over its spot, the ground falling away toward
it, was slid back where it began (or round a loop of a few steps) and stood there for good
(the fuzzer's finds, 2026-12-12). A stuck clock cleared by coming a metre closer leaves a
mark, and one that starts again on the same target within eight seconds counts progress from
that mark: a mob held along a wall that worked a metre closer, drifted back out and was held
again cleared its clock every five-second lap and never gave up (the fuzzer's third find). Why: a wall with a gap too narrow for a mob, or a spot a mob pushes at forever,
is a place to kill from in safety.
Held by: `a_mob_walks_round_a_house_to_its_target`,
`a_mob_rounds_a_long_wall_to_a_target_close_behind_it`,
`a_mob_slides_round_a_trunk_and_never_evades`,
`a_mob_glancing_along_a_wall_is_not_held`,
`a_clean_second_ends_the_stuck_clock`,
`a_mob_in_a_dead_end_evades_and_gives_up`,
`a_mob_below_a_crate_gives_up_on_a_player_on_its_top`,
`a_mob_under_a_bridge_gives_up_on_a_player_on_its_deck`,
`random_chases_never_break_the_rules_of_a_fight_with_a_mob` (the mob soak: random chases on
random grounds with perches, bridges and water, every tick held to where a mob may be, its
reach, and a chase and a walk home that end; fuzz target `mob_chase`,
`the_chases_the_fuzzer_found_keep_the_rules` (the fuzzer's finds, played again)

## Client and server agree

### L1. A number both sides hold has a check
Spells, items, vendor stock, skills, characters, factions, shared constants, the terrain and the wire
layer each live on both sides, and each pair has a check that exits 1 when they differ.
Why: the client draws what the server decides; when they disagree, the player sees one
thing and gets another.
Held by: `check_spell_lockstep.gd`, `check_item_lockstep.gd`, `check_vendor_lockstep.gd`,
`check_active_skill_lockstep.gd`, `check_character_lockstep.gd`, `check_constant_lockstep.gd`,
`check_discipline_lockstep.gd`, `check_faction_lockstep.gd`, `check_skill_table_lockstep.gd`,
`check_wire_layer.gd`, `check_terrain_lockstep.gd`, `check_terrain_sight.gd`,
`check_obstacle_lockstep.gd`, `check_obstacle_rule.gd`

### L2. What stops a body is one set of data and one rule, the same on both sides
The zone's obstacles are exported once from the scenery and held as the same bytes by the
client and the server; the rule that turns a step aside at them is written once on each
side, and the client's copy gives the server's answers. What stops the client's body is that
rule on that data and nothing else: no scenery node is a physics body the player's body
reads (the one set of physics shapes made from the scenery, the camera's blockers, is on a
layer of its own; a notice board's or a signpost's click box is an area a click reads and no
body stops at, and it lives under its own node, not the scenery's). Why: the client sends a direction and the server moves the player; a
wall that stopped the client's body and not the server's, or stood in a different place,
would leave the player drawn in one place and standing in another, and the next correction
would pull them through it.
Held by: `check_obstacle_lockstep.gd`, `check_obstacle_rule.gd`, `check_zone_scenery.gd`,
`the_rule_fixtures_are_current`

### L3. The world is its map, the right way round
The zone is authored on a map (north up, east right) and reaches the world through one
mapping (`ZoneLayout.to_world`: north is the world's -Z, east its +X). Facing north, east is
on the right; `/sense` names the directions the map names; the client's set pieces stand at
the server's camps.
Why: Godot is right-handed, so a world with north at +Z is the map's mirror image (the zone
stood that way until 2026-11-14). A half-mirrored pair, the client's ground one way and the
server's camps the other, puts every mob where the zone shows nothing.
Held by: `check_compass.gd`

### L4. A build that speaks an older wire, or draws an older zone, is turned away at login
The server compiles in the oldest client version it lets log in; the host's setting can raise
it and never lower it; the client's own version is held equal to it. A change to a wire enum
that is not a pure append raises both, and so does a change to what stands where in the zone
that an older build would draw wrongly.
Why: the world protocol id refuses nobody (the client takes it from the connect token the
server mints), and the host ran at a minimum of 0.1.0 for a month while the records said old
builds were refused. Since three messages came out of the middle of the client's wire enum
(2026-11-29), an older build's dragged item would read as a destroy if it ever got into the
world; it cannot (its `EnterWorld` is misread and dropped), and this rule is what tells the
player why instead of leaving them at a world that never loads. The zone is the same case by
another road: the client draws the ground and the scenery from files of its own, nothing on
the wire compares them with the server's, and the server moves every body. A build from before
the town was rebuilt (2026-12-01) would have logged in, drawn the old 180 m town, and been
stopped at the new one's walls with nothing on screen to stop at (the "invisible wall" a
mismatched pair gave on 2026-11-14).
Held by: `the_host_can_raise_the_minimum_client_version_and_never_lower_it`,
`the_compiled_minimum_is_above_the_last_build_with_the_old_wire_enum`,
`the_compiled_minimum_is_above_the_last_build_with_the_old_town`,
`the_compiled_minimum_turns_the_previous_build_away_at_login`, `check_constant_lockstep.gd`
