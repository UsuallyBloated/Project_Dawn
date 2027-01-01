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

### I3. An offered item is locked until the trade ends, and an accept is of what lies there
Nothing in a trade leaves its owner until the one commit, every edit clears both accepts,
and what was offered (and the bag holding it) cannot be moved or swapped meanwhile. An accept
counts only when what the other side offers has stood as it is for a second (`STANDS_STILL`)
and for as long as a word takes to its sender and back; sooner than that it is refused and its
sender told why. For as long it counts in no trade that has just been opened, nor after an amount
of its sender's own that they did not have: what they offered before still stands, and their window
shows the other. Why: bait-and-switch. An accept says
nothing of what its sender was looking at, so one pressed on goods that lay there a moment ago
closed the trade on nothing, and a modified client could try for that moment as often as it
liked; one trade closed and another opened in its place had the accept of the first (found
2026-12-31).
Held by: `trade_edits_clear_accepts_and_locks_hold`, `trade_locks_the_bag_holding_an_offered_item`,
`trade_refuses_self_and_coin_overdraft`, `an_accept_counts_only_for_what_has_stood_still`,
`an_accept_does_not_land_on_what_the_offer_has_become`,
`an_accept_does_not_count_in_a_trade_just_opened`,
`nobody_accepts_by_an_amount_they_do_not_have`,
`an_accept_is_of_what_its_sender_can_have_seen`, `probe_trade_coins.gd`

### I4. Prices, stock and rewards come from the server's own tables
What a vendor sells, at what price, and what a quest pays are read from the server's data,
never from the message. Why: a modified client can name any item and any number. A vehicle's
deed costs nothing until the game has prices (2026-12-30), one to a character while it holds
one; nothing else without a price is for sale.
Held by: `a_priced_item_no_merchant_stocks_cannot_be_bought`, `buy_item_rejected_when_no_vendor_in_range`,
`buy_item_rejects_insufficient_coins`, `a_quest_turn_in_saves_its_reward_xp_with_the_completion`,
`every_vendor_stocks_only_real_priced_items`, `a_deed_costs_nothing_and_a_character_holds_one`

### I5. A NO DROP item never leaves the character holding it
It cannot be dropped on the ground, offered in a trade or put in the account-shared vault
(loose, or inside a bag: the vault itself refuses a bag for what it carries), and the
starting kit that carries the tag is worth nothing to a merchant; it can be destroyed,
banked in the character's own vault and looted back off its own corpse. Why: without it, a
new character's free kit is a coin farm (make a character, sell or hand on its kit, delete
it, make another). A vehicle's deed is NO DROP for exactly as long as it is free: free and
droppable, it could be had and dropped every tick, with only the cap on drops and the two
minutes a bag lies there to bound the heap. The day a deed gets its price back the flag comes off
in the same edit, and a migration takes back the ones handed out for nothing, or each of them
sells for half of it.
Held by: `a_new_character_is_born_dressed_and_the_kit_cannot_leave`, `every_class_can_wear_its_kit`,
`the_starting_kit_comes_back_off_its_owners_corpse`, `no_one_is_born_encumbered`,
`a_fresh_character_holds_only_its_starting_kit`, `probe_no_drop.gd`,
`the_shared_vault_refuses_a_bag_carrying_no_drop`,
`the_shared_vault_takes_no_no_drop_item_loose_or_inside_a_bag`,
`a_deed_is_no_drop_exactly_while_it_is_free`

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

### I8. A kill is the group's that made it, and a turn belongs to somebody who can take it
A kill goes to the group, or the lone player, that did the most to the creature: a group for all its
members did between them, as it stands when the creature dies (EverQuest's rule), and every blow for
what it took off, however much more it would have done (`tick/kills.rs::credited`,
`Entity::hurt_by`). Who may take from the body, and who its coin is split between, is settled then:
whoever was in that
group (the coin is split between those of them who are there). Leaving the
group gives up nothing and gains nothing, and who joins it later has no part in it. A Round Robin
turn is given to one of them who is there, alive and near enough, by that group's turns wherever the
killer has gone since, and stays theirs while they are in the world, whoever leaves the group. When
somebody leaves it, is put out or quits the game, the turns at the group's bodies that nobody has
reached into yet, or whose holder has gone, are given out first, and whoever was next in turn still
is. Their invitations to it go with them. A leader who sets the
group to Free-for-all sets free what lies there too, but for the turn of somebody who has left it.
And whoever leaves the world leaves their claim to what is still alive: what they did to a creature
ends with them, as it does at a death or a port. Why: a turn left with somebody whose link had
dropped was nobody's until the loot was gone; a killer who left the group had the body to themself,
or left it to nobody; whoever left it first had all the coin; a leader could put out whoever was
next, or somebody listed before them, to pass them over; where whoever had done most had quit,
those who finished it had no experience and a body that was not theirs; one big spell at a creature
with a few hit points left, counted for all it rolled, took the kill from whoever had brought it to
that; and whoever had done more than any one other of their group had all of it by leaving just
before the last blow (found 2026-12-31). What is left is EverQuest's own: of two, the one who did
more can still leave with the kill, and a leader can put somebody out of it.
Held by: `a_turn_is_somebodys_who_can_take_it_whoever_leaves_the_group`,
`leaving_the_group_takes_nobodys_share`, `who_leaves_a_group_takes_nobodys_share_of_its_kills`,
`nobody_is_passed_over_when_another_leaves`, `a_group_that_is_no_more_has_no_turn`,
`a_kill_is_theirs_who_are_there`, `a_kill_is_theirs_who_did_the_most_between_them`,
`a_kill_is_theirs_who_did_the_most_to_it`, `a_blow_counts_for_what_it_takes_off`,
`a_big_spell_at_a_dying_creature_is_a_small_part_of_the_kill`,
`a_turn_whose_holder_has_gone_is_settled_as_well`, `an_invitation_goes_with_whoever_sent_it`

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
Held by: `a_store_that_fails_to_load_refuses_the_login`, `a_login_hears_why_its_character_was_not_loaded`,
`a_failed_logout_save_holds_the_relogin_until_it_lands`,
`a_stop_signal_saves_everyone_and_tells_them`

### S3. Leaving is never a way out
An unclean drop (a crash, a pulled cable, a killed client) leaves the body in the world,
vulnerable, for the linkdead window, and a relogin is refused until it is reaped and saved.
A panic while handling a player's message undoes that player's whole tick and then leaves
the same way. Why: an instant exit is an escape from any fight, and a relogin that boots a
live session is the Lineage II force-off. (Quit Game and a finished `/camp` do leave at once, in a
fight too, by the user's decision of 2026-12-01. Whoever quits within ten seconds of striking another
player is out of the world for as long as a dropped link would have kept them: A21.)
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

### S6. A cooldown outlives the connection that earned it
What a character still has on cooldown when it leaves the world (a spell's own, a skill's, the
global one) is kept by the server, by character, and handed back when the character comes in
again, by way of the lobby or not. It runs on while its owner is away and is over when it would
have been. Kept in the server's memory, as the air is (A8): a restart forgets it, with everyone
out of the world. Why: cooldowns lived on the connection and went with it, so a quit and a
login were a fresh Gate, a fresh Evade or any other long cooldown, and a clean quit is instant
(found 2026-12-23; as old as cooldowns). The same goes for a fight and for a warder (found
2026-12-24): the ten seconds after a blow in which nobody may take a seat, and the six in which
sitting rests no faster, end when they would have for one who stayed; and a Beast Master's
warder comes back as hurt as it was left (whole after five minutes away, and measured without the
buffs that end with the login), a dead one when it would have come, and none beside a body whose
link has dropped. Nothing but a spell heals a pet, and every login used to bring a whole warder.
The wait between two swings of one hand is kept the same way: a login, a swing and a quit in one
message, over and over, struck as fast as the logins went. And the six seconds to a meditation roll
begin anew with every login, which used to be a roll of its own (both found 2026-12-30).
Held by: `a_relog_keeps_what_was_on_cooldown`, `leaving_is_no_way_to_a_fresh_cooldown`,
`a_cooldown_runs_on_while_its_owner_is_away`, `a_ledger_entry_is_one_characters`,
`a_return_never_shortens_a_cooldown`, `leaving_is_no_way_out_of_a_fight`,
`a_relog_is_no_way_out_of_a_fight_and_into_a_seat`, `a_relog_heals_no_warder`,
`a_relog_brings_no_whole_warder_back`, `a_warder_is_measured_without_its_buffs`,
`a_dropped_link_notes_how_hurt_the_warder_was`, `a_dead_warder_comes_back_to_an_owner_who_is_there`,
`a_relog_is_no_fresh_swing`, `a_login_is_no_meditation`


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

### X3. An account leaves ten bodies besides the newest, and no heap of anything cuts anybody off
A body lies for a week, begun again at every start of the server. The characters of one account
leave ten of them besides the one just left, which is what its owner is raised from. One more and
one goes: a deleted character's first, which nobody can loot, and then the one worth the least, by
the price of the things on it and its coin, then the experience it would still give back, then how
many things there are, and of equals the oldest. A character's dearest body, if anything on it is
worth something, goes only when nothing else is left. So gear is not what is lost while an old body
lies there empty, and the owner is told whose body went and what was on it. And what lies about,
bodies and bags alike, fills at most half of the channel a player is sent things on (one's own
bodies three quarters): one's own bodies first, then other people's, then the bags, the nearest
first, at a login and at a cell crossing alike, and the rest is not shown. Why: a death can cost
nothing, a character costs nothing, neither bodies nor bags had a limit, and whoever came in sight
of a heap was sent all of it at once, which past 64 KB ends the connection. Some fourteen hundred
bodies in the square, an evening's work for one client, and nobody arrived there any more (found
2026-12-30, by the review of the free deeds).
Held by: `the_body_that_goes_is_the_one_with_the_least_on_it`,
`a_body_is_worth_what_the_things_on_it_are`,
`a_new_character_leaves_no_new_ten_and_a_deleted_ones_go_first`,
`a_characters_only_gear_outlasts_anothers_forgotten_bodies`,
`a_body_is_its_accounts_and_a_deleted_character_is_known_for_one`,
`an_account_leaves_ten_bodies_and_never_loses_the_one_with_the_gear`,
`a_heap_of_bodies_and_bags_cuts_nobody_off`,
`a_heap_of_bodies_shuts_nobody_out_and_hides_nobodys_own`

## One client and everybody else

### N1. What comes off the network is looked at before a library reads it
The server reads its own socket (`world/transport.rs`) and lets through only what an honest
client could have sent: a datagram long enough for its own head and seal, and a packet that
renet makes from the game's own messages. It reads for fifteen thousandths of a second a tick,
and so much of any one session, and a library that still panics on something costs its sender the
session and nobody else theirs. Why: the libraries under the world take some numbers from the wire on trust, and
three kinds of malformed input reached past the end of a buffer inside them. A panic there is a
panic of the world loop. One datagram of eighteen bytes ended the game for everybody, and two of
the three needed no account, only a player's address to write on the envelope (found 2026-12-31).
Held by: `a_slice_past_the_end_of_its_message_ends_nobody_elses_game`,
`an_unreliable_slice_past_the_end_ends_nobody_elses_game`,
`a_datagram_too_short_for_its_own_seal_ends_nobodys_game`,
`a_head_that_cannot_be_read_goes_no_further`,
`a_packet_is_one_an_honest_client_makes_or_it_is_refused`,
`whatever_a_client_sends_is_let_through`, `the_longest_line_a_player_can_send_arrives_whole`,
`a_tick_reads_for_so_long_and_no_longer`, `a_session_has_its_share_of_a_tick_and_no_more`,
`the_sessions_keep_time`, `random_datagrams_never_end_the_world`

### N2. A character has one place in the world, an account three, and a refused login none
A login that answers the server's challenge with another character's is closed in the datagram that
did it, and with it every place its character has; so is a fourth login of one account. What came
with that login is judged, and not what the library says of its character, which it says of the
first place the character has. One that is refused is told why, once something it sent
says that it is listening (or a second later, if nothing does), and put out a second after that,
whether or not it leaves by itself; nothing it says until then reaches the body its character may
have left behind, and nothing it does moves that body's half minute. An account is given twenty
world tokens a minute. One that comes again within a quarter of a second of its last login is closed
without a word: no honest one does. Why:
the world has 64 places. The library gives a login's place by one half of its handshake and asks
whether it is there already of the other, so one modified client with two characters could take
every place for one of them, and behind an honest login of its own unseen; one that ignored its
refusal kept its place until a restart, and gave
orders to its own lingering body; and every token is a place at the door, which has 4,096 for
everybody together (all found 2026-12-30 and 12-31).
Held by: `one_character_never_holds_every_place`,
`a_character_holds_one_place_whatever_door_it_comes_to`,
`no_place_is_had_behind_an_honest_login`, `no_account_hides_behind_the_challenges_of_others`,
`an_account_holds_a_few_places_and_no_more`,
`a_refused_login_that_will_not_leave_is_put_out`,
`a_refused_login_reads_why_on_a_link_that_loses_packets`,
`a_refused_relogin_does_nothing_with_the_body_it_left`,
`an_account_is_given_so_many_ways_into_the_world_a_minute`,
`an_account_has_so_many_of_each_until_its_time_is_over`,
`a_crowd_of_accounts_gives_nobody_a_new_budget`, `an_account_is_looked_at_once_in_a_while`

### N3. A client's messages are carried out at the world's pace, and a flood ends with its sender
Sixteen of a client's messages a tick and forty a second (after 160 at once) are carried out, in
the order they came; the rest wait in the network library's keeping, and somebody who goes on
sending faster than that fills it and is the one it cuts off (`world/budgets.rs`,
`tick/intake.rs`). Of the Moves only the newest sixteen are read, and nothing else is taken from
their channel. What costs others more has a budget of its own on top: things moved about in one's
own bags, things written down (a save in the middle of a tick, a row in the books), things others
are shown, things said to others who have not asked. Past one the message is dropped, and the player
told of all but the third kind (a skill, a door, a seat, `/pvp`: nobody honest comes to its end);
what is written down waits its turn besides, two a tick. A quit and a login are no fresh budgets:
they are kept by account (`tick/account_ledger.rs`). A new message does not compile until
it is placed in one (`handlers::intent_class`). What the game itself sends stays well inside all of
them: a field dragged in the trade window sends five offers a second, and the last amount always.
Why: everything a client had sent was carried out in one tick, up to sixty-five thousand messages of
it (found 2026-12-30); and with the budgets on the connection, sixty lines a second for whoever quit
and logged in three times in it (2026-12-31).
Held by: `what_is_over_waits_and_only_moves_come_with_the_moves`,
`a_flood_is_carried_out_at_the_worlds_pace`, `a_class_has_its_burst_and_then_its_rate`,
`a_relog_is_no_fresh_budget`, `a_quit_and_a_login_are_no_fresh_budget`,
`what_the_game_sends_at_once_is_within_budget`,
`what_was_dropped_is_told_once_a_second_for_each_kind`,
`what_is_written_down_is_spread_over_the_ticks_in_its_order`,
`a_burst_of_drops_is_made_over_the_next_ticks`,
`a_bar_and_a_bind_are_written_as_the_tick_left_them`, `an_empty_gem_is_not_written_down`,
`probe_trade_coins.gd`,
`a_hundred_moves_sent_at_once_are_all_made_in_their_order`,
`a_flood_of_long_lines_ends_with_the_one_who_sends_it`,
`only_what_a_player_writes_or_brings_is_long`

### N4. What others do never fills a player's channel
What a player is only shown or told of others (a hit, a cast, a jump, a line of chat, somebody
else's health, a bag on the ground) is sent while half of their channel is free, and left out past
that. What is about their own character is always sent: their health, a blow at them or of theirs,
their items, every refusal, what is left in the bag they are looting. Talk takes a quarter of it at
the most, and whoever told somebody something, or said it to their group, hears who did not get it.
What was left out is shown again, as it stands by
then, a second after the channel has emptied (`show_again`; sooner, and a player with one packet
lost was shown a heap twice behind it and cut off by their own program, which holds no more than the
channel does), and leaves room enough that showing it leaves nothing else out. And a thing that
changes many times in a tick is told once: a trade's two offers, a group's roster, the pools of
somebody changing their
gear, a bag that something was taken from (and one that nothing was taken from, not at all); the
effects on a creature are told when they change and not as they run out, and to whoever comes upon
it with the creature itself; and a cast that is refused
again and again is told to others once, of the bar they had drawn. Why:
the library cuts off a client that has 64 KB on its way to it, so whatever one client could make
the server say to the others was a way to cut them all off. Six such floods, a second of any of
them from one modified client, ended the game of everybody who stood by (found 2026-12-30, tried
with real clients on 12-31).
Held by: `what_others_do_never_fills_a_players_channel`,
`talk_leaves_room_for_what_has_to_be_seen`,
`a_line_that_was_not_heard_comes_back_to_its_sender`, `who_did_not_hear_is_named`,
`what_there_was_no_room_for_is_shown_again`,
`nobody_is_shown_a_heap_twice_behind_one_lost_word`, `whoever_is_at_a_bag_sees_what_is_left`,
`effects_are_told_when_they_change_and_not_as_they_run_out`,
`a_creature_comes_into_view_with_what_is_on_it`, `probe_effects_on_a_body.gd`,
`a_refused_cast_is_others_business_only_once`, `a_heap_of_bodies_and_bags_cuts_nobody_off`,
`a_flood_of_cast_cancels_cuts_nobody_off`, `a_loot_mode_set_without_end_cuts_nobody_off`,
`an_offer_changed_without_end_cuts_nobody_off`,
`two_things_worn_by_turns_without_end_cut_nobody_off`,
`a_bag_nothing_is_taken_from_is_not_shown_again`, `ten_edits_at_once_are_shown_as_one`,
`a_group_is_told_of_what_changed_and_of_nothing_else`

### N5. One event is one line of the journal, and nobody writes it full
Whatever in a client's words would begin a new line, or move a terminal's cursor, is written as the
letters it is spelled with. The lines about one player are bounded, whatever they send and whichever
of their account's characters sends it: three a
minute of each kind always, then 120 at once and one a second for all kinds together, and never more
than thirty a minute of one kind, so noise of one kind hides nothing of another
(`journal.rs::SoManyAPlayer`; once a minute the journal says about whom, and how many, were left
out). What a stranger can bring about without a character (a login over the limit, a datagram nobody
could read) is written ten times a minute, with how many like it were not. A line that names nobody
is held to the same, by itself. Why: what came after a break read as an event of the server's own,
one client could
write a gigabyte a day, and the journal, which throws away its oldest, is what a fault or a cheat is
looked for in (found 2026-12-31).
Held by: `what_a_client_wrote_begins_no_line_of_its_own`,
`a_players_noise_is_bounded_and_hides_nothing_else`,
`a_player_has_so_many_lines_a_minute_however_long_it_goes_on`,
`lines_are_bounded_and_the_unwritten_are_counted`

### N6. The login port has an end to what it gives a stranger
As many connections at once as leave the process half of the files it may open; on each, twenty
messages at once and then two a second, the rest waiting in the socket, none longer than 64 KiB;
passwords hashed two at a time on threads kept for it; a few database connections of its own (they keep strangers out of the
line the world's saves stand in; the database still has one writer, so what is written is bounded by
itself, and the use of a session writes nothing); for one account ten logins a minute and thirty
characters made or deleted in ten minutes; and at Register and at a reset, an e-mail address
and a password no longer than one can be (`auth/limits.rs`, `auth/account_budget.rs`,
`db/passwords.rs`). A right password gives back the attempt it took and no other, so it is no way to
go on guessing at somebody else's; it gives back none once its account has had its ten, or its owner
could keep both hashing threads at work for good; and a password changed while a login with the old one was being
looked at lets nobody in. Why: all of it comes before any password, or with somebody's own right one,
which no limit on wrong ones stops. Until 2026-12-31 one person could use up the files the database
needs for every save, stand in line before the world's own writes, or hash on the threads the world
runs on.
Held by: `a_connection_is_answered_so_many_times_a_second`,
`a_connection_is_answered_at_its_own_pace`, `a_place_is_free_again_when_its_connection_ends`,
`nobody_who_has_gone_holds_a_place`, `an_account_has_so_much_written_and_no_more`,
`a_right_password_buys_no_more_wrong_ones`, `a_login_clears_away_what_has_run_out`,
`the_handles_a_process_may_have_are_read_off_linuxs_own_table`, `hashing_holds_nobody_up`,
`no_more_than_two_are_at_work_at_a_time`, `a_message_has_an_end`,
`using_a_session_writes_nothing`, `an_address_or_a_password_without_end_is_refused`,
`a_password_is_neither_too_short_nor_without_end`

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
refusal sends the client the server's true state so its view is corrected. What is refused can be
had later: an accept of a resurrection that does not go through (whoever pressed it still lies dead,
or is in a fight with another player) leaves the offer standing and makes it again, and it is on
their screen until they answer it. Why: a refusal
that costs something is a grief or a free skill-up; one that says nothing leaves the
client's view wrong until a relog; and a resurrection accepted from the death view was spent, with its
player waking at the bind point all the same, or went from the screen as they woke there, the body
being out of sight (until 2026-12-31).
Held by: `enemy_spell_without_a_target_refunds_and_reports`, `ally_heal_refuses_out_of_range_and_costs_nothing`,
`an_accepted_resurrection_leaves_its_sickness`, `probe_overlays.gd`,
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
for far, offline and never-existed targets read the same. A pet is sent, and a consider of a
creature answers, only at what the asker can see (the town's people, who never move, answer from
anywhere). A swing asks reach before it says anything of what is there: a player, a pet or a mob
out of reach and an id that is nothing are all a swing at nothing, and the swinger alone hears of
it. (One that falls less than two metres short of a creature, or of somebody both flags let them
fight, everybody sees, as they see any miss.) Asked by id from anywhere, these named players and their pets, said who was online and which
creatures were alive; and a miss told to everybody wrote "misses you." on the screen of whoever a
client cared to name (found 2026-12-24 and 2026-12-30). A slowing song lands on what its singer can
see and may strike and on nothing else, and ends at the rest as it does at an id that is nothing; a
body to be raised and a thing to be picked up are answered for alike out of reach and not there at
all (2026-12-31). A melee swing or skill at a creature reaches as far as the client lets it start,
3 m, with 0.3 m for the
way there (it was 2.7 m, and an honest swing from between the two always missed); at a player
4.5 m; and past 2.7 m, at either, only what it has in sight, since a floor or a wall can stand
between. (Nearer than that sight is not asked, and a thin wall between two is struck through.) Why:
naming an id from across the world, or a datagram with fifty casts in it.
Held by: `heals_reach_30_m_and_not_past_it`, `pvp_nuke_refuses_out_of_range`, `inspect_player_refuses_beyond_range`,
`one_cast_per_caster_per_tick`,
`a_vault_click_needs_a_banker_in_reach_and_a_living_hand`,
`a_pet_and_a_consider_reach_no_further_than_their_owner_sees`,
`a_swing_at_an_id_says_nothing_of_who_it_is`, `a_swing_that_falls_short_is_seen_by_everybody`,
`a_song_slows_what_a_spell_may_and_says_nothing_of_the_rest`,
`resolves_each_target_kind_to_the_variant_its_arm_consumes`,
`a_pickup_says_the_same_of_a_bag_out_of_reach_and_of_none`,
`a_swing_lands_from_as_far_as_the_client_lets_it_start`, `a_long_swing_goes_through_no_wall`,
`check_constant_lockstep.gd`

### A5. The ground and the sight are the server's
Where everything stands is the server's own ground (the client's terrain, compiled in), a
player's step up a slope is what the client's body could take and no step climbs a face past
the limit however short or however slanted (a diagonal or a zigzag up a cliff), while one that
ends just over a crest, on ground that falls away ahead, climbs nothing and is taken, the body
off the ground in the next tick (refused, one run in 37 off a cliff stopped at the edge for as
long as the key was held, until 2026-12-23), a mob or pet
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
`a_diagonal_climbs_no_face`, `a_step_over_a_crest_is_no_climb`,
`a_body_that_comes_over_a_crest_is_off_the_ground_in_the_next_tick`, `nobody_walks_out_of_the_zone`,
`a_gap_in_the_mountains_is_a_way_out`,
`a_way_round_the_western_headland_is_a_way_out`, `nobody_swims_off_the_plate`,
`nobody_steps_off_the_plate`, `a_walk_to_the_plates_edge_ends_at_the_edge`,
`a_fall_toward_the_plates_edge_lands_on_the_plate`,
`a_body_falling_into_a_fold_between_two_faces_is_never_carried_up`,
`random_walks_never_break_the_rules_of_where_a_body_may_be`,
`a_mob_at_a_face_stops_and_gives_up`,
`a_mob_at_a_face_gives_up_and_walks_home`,
`a_mob_held_below_a_face_evades_until_it_is_home`,
`a_mob_below_a_rock_step_gives_up_on_a_player_on_its_lip`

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
ground a body could be put on and never leave. A door is the one solid that comes and goes (A18).
Why: a modified client that walked through a wall, a cast or a pet sent through one, a body or a
mob put where nothing can reach it.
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
was, at its depth, with the air it left with (kept in the server's memory by character, and
kept through a login that goes no further than the lobby; a restart forgets it, with everyone
out of the world). Water breathing (Enduring Breath) is a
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
would run into is a wall), `nobody_climbs_out_of_the_zone` and `a_stair_up_a_cliff_is_a_way_out`
(every chain of jumps over the tops, read generously, reaches no ground outside the zone; a
planted stair up a cliff is found; since 2026-12-11), and the walk soak, which stands
columns, standable blocks and bridges on its grounds and jumps when its bytes say to.

### A12. A vehicle goes where the server lets it, and a seat is no way out of anything
Vehicles (`docs/design/vehicles.md`, slice 1a, since 2026-12-15; the flying mounts of
`docs/design/player_flight.md` are its one-seat kinds): a vehicle is a server entity with
seats, summoned by a deed its owner holds. Using the deed asks the server, which alone puts a
vehicle in the world and a body in a seat. A seat is refused to the dead, to a GM in flight, in
a fight (a blow dealt or taken, or a hostile spell cast, in the last 10 s, a blow at another player
by their pet, song or DoT among them, or any mob hunting the player; what the world does to a body, a fall or drowning, is no fight, so a swimmer out
of air may climb into the boat beside them), while falling, rooted, stunned or mezzed, while swimming for anything but a
boat (a boat is boarded, and launched, from the water), and within 2 s of the last
seat change; a vehicle appears only where its whole hull has room, and a player has one
vehicle out at a time. One vehicle request a player is taken a tick, and a deed refused for
want of room waits half a second before another place is looked for (the search is the
dearest thing a request costs). Taking a seat settles the world round the boarder as a takeoff
does: every mob forgets them, what they left ticking ends, a spell they were casting ends
there (its bar would run on where no blow could break it), and their pet stands down and
stays stood down for as long as they are aboard: it takes no target and lands no blow, hit
or not.
The server moves the vehicle (`step_air`; a boat by `step_water`, A14), from the Move of whoever sits at the helm and
nothing else: a direction and a facing, never a position; at the kind's own speed with no
boost, turning at the kind's own rate; holding still when the driver's Moves stop coming. An
air vehicle nobody flies hangs where it was left or, within `VEHICLE_LAND_HEIGHT` of the floor
under its hull, comes to rest on it, however its helm emptied; where it was let go is told in
that tick. A vehicle shown to a player where lines of view are crossed is shown with who is
aboard it. Its
hull (a few circles as tall as the kind) moves whole or not at all: over the flight map's
flyable cells only (the ground a foot reaches from the town, a margin of 120 m round it, and
the holes it encloses; never the plate's outer ring of cells), so the mountains that close the
zone close it to a vehicle; never into ground that rises faster than a tick's reach (a cliff
is climbed, not flown into, and so is the wall where a lower water meets a higher one);
stopped by every solid as a body in the air is, over the whole
hull from its base to its top, the way there tested in pieces no circle can skip a wall
between; never more than `VEHICLE_MAX_HEIGHT` (120 m) over the floor under it; never with
its top in an underside. A passenger's Moves steer nothing, and a body aboard is where its
seat is, or where it stands on the deck (A15).
From aboard, seated or on a deck, nothing is fought, cast, dropped, looted or bound, mobs do
not see anyone aboard, nobody fights to or from a vehicle (`combat::can_attack`; a pet left on the ground is
fair game), and nothing is earned there: a kill credited to someone aboard pays nothing, and
nobody aboard takes an XP share. What a body asked for on the ground and the server has not
yet done is not done from the seat either: a door and a bag are worked by steps that run after
the boarding step, so each asks again when it acts (`handlers::untouchable_refusal`), or a
`Board` sent with a `UseDoor` and a loot in one tick had all three done. A seat counts as sitting for `/camp`, and so does sitting
down on a deck, but a helm that steers is not sitting still: steering ends a camp, as a step
does on foot or on a deck.
The client draws a vehicle and predicts its driver's step with the same numbers and the same
rule, both held to the server's.
Why: a vehicle that flew out of the zone, through a wall or onto a perch; a seat taken to
leave a fight, or to farm from where nothing can answer; a hull steered by someone who is
not at its helm; a client whose own idea of the step flies where the server's does not.
Held by: `a_seat_is_refused_in_a_fight_and_taken_after_it`,
`a_board_in_a_fight_says_so_whatever_it_names_and_a_fall_is_no_fight`,
`a_pet_left_on_guard_fights_nobody_while_its_owner_is_aboard`,
`a_burst_of_vehicle_requests_is_one_and_a_refused_summon_waits`,
`a_spell_being_cast_ends_where_its_caster_goes_aboard`,
`an_air_vehicle_nobody_flies_comes_to_rest_from_low_and_no_higher`,
`an_air_vehicle_nobody_flies_comes_to_rest_from_low`,
`a_vehicle_whose_helm_is_let_go_is_told_at_once`,
`a_vehicle_shown_at_a_crossing_is_shown_with_who_is_aboard`,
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
`nobody_fights_to_or_from_a_seat_or_the_air`,
`what_is_asked_in_the_tick_of_boarding_is_not_done_from_the_seat`,
`a_kill_credited_to_someone_aboard_pays_nothing`,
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
on or under a top, asked of the body's whole width, `Obstacles::bare_over`: a point fits
through the crack between the two halves of a roof and a body does not, and under a roof is
the inside of a house. On Coldrun's roofs the point's answer was fourteen sampled spots inside
one shut house, 2026-12-24. A door's leaf counts as a top there open or shut, so the ground
under a hung leaf answers the same whichever way it stands). Asking to get off (`Disembark`) is let only while the vehicle is within
`VEHICLE_LAND_HEIGHT` (3 m) of the floor under its hull and there is a landing spot no further
under it than that (`under_the_hull`): under its middle or, where that will not do, under the
part of the hull nearest the middle where it will. (A long hull with its bow over a cliff's top
is low there with its middle over the valley: getting off, or putting the vehicle away, was a
body set down on the valley's floor at no cost. They leave by the bow, onto the top, and so
they do from one at rest on a slope with its bow uphill.) The body is set down there, asking for
nothing: the direction and the jump it had were made for the vehicle.
However a vehicle ends (put away by its deed, that deed out of its owner's holdings: sold,
traded, dropped, banked, lost with a death; its owner out of the world), an air vehicle that is
low has landed: everyone aboard is set down where it could have been put away, and nobody has
fallen. From anywhere else, and from a boat, they are set down at its set-down spot, the last
landing spot its middle passed over. A body that dies aboard goes to whichever of the two that
would be at that moment (it is set down before the corpse is made, so no corpse lies on a crag
or past the zone's edge); and every server move of a body (a port, a resurrection summon, a
respawn) takes it off its vehicle first. A save writes the same spot, so nobody logs in in the
air, on a perch, or at the foot of a drop the bow lay over the top of. Only an owner whose
deed went while they rode up there pays for the height they were at, over the floor under the
hull or over the spot they are set down at, whichever is more; a passenger pays nothing for
what someone else did.
From a boat the spot is in the water, not on the ground (`water_spot`: water a swimmer
reaches from the town, with room for a body; afloat where it is deep enough to swim, on the
bed where it is waded): under the boat's middle for whoever climbs out, and the last such
spot its middle lay over for every other way out. Nobody leaves a boat for the bank, a pier
or a bridge, and nobody falls from one; a climb out where there is no room under the boat is
refused, never sent back to an earlier spot.
A doorway is never a spot, on the ground or in the water, whether its door stands open or shut
(`Obstacles::in_doorway`): a vehicle remembers the last spot that answered, a door is the one
solid that comes and goes (A18), and a door shut on that spot since would leave everyone aboard
nowhere to be put but the town's arrival point, a free trip home from wherever a door stands.
So what a place answers does not change when a door moves.
A seat is taken from within the kind's reach of the hull along a run a body could walk
(never through a wall), with no floor or roof between the body and the hull where the hull
is nearest it (never through a deck from under it or a roof from inside, asked over a body's
width, so not through a crack in the roof either), on a vehicle moving
no faster than a run, and only when it is free;
the seat asked for or, with none named, the helm for the owner and a passenger seat for
anyone else. A vehicle that is not there (made up, or gone) and one out of reach are refused
with one line, and what the body's own state refuses is said first, so no answer to a
`Board` tells which vehicles are out in the zone.
Why: a seat used as a ladder (ride over a wall, a cliff or the zone's edge and step off);
a corpse or a login where no foot reaches; a passenger killed by an owner who logs out; a
hand through a wall.
Held by: `a_body_is_set_down_on_bare_reachable_ground_only`,
`nobody_steps_off_a_hull_onto_ground_far_below_it`,
`a_ship_at_rest_on_a_slope_lets_everyone_off`,
`a_vehicle_is_put_away_onto_the_ground_it_is_low_over`,
`a_ship_that_ends_was_put_away_or_her_owner_falls`,
`whoever_is_left_aboard_a_landed_ship_is_on_the_ground_she_is_low_over`,
`a_mob_hunts_who_it_hates`,
`a_body_set_down_from_a_deck_asks_for_nothing_on_the_ground`,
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
`a_hull_is_not_boarded_through_a_floor_or_a_roof`,
`a_doorway_is_no_spot_to_set_a_body_down_open_or_shut`,
`a_crack_between_two_roofs_is_no_way_down_and_no_way_aboard`,
`the_ground_under_a_hung_leaf_answers_the_same_open_or_shut`,
`a_vehicle_sets_nobody_down_where_no_foot_comes_with_the_doors_shut` (the real town: every
landing spot in and about each building is ground the real step walks to from the street with
every door shut), and `probe_vehicles.gd`
(a Teleport takes the local body out of its seat at once).

### A14. A boat lies only where all of it floats, and climbs no rapid and crosses no wall of water
A boat (a vehicle whose medium is water, vehicles slice 1b, since 2026-12-15) is under A12 and
A13 with these in place of the air's rules. It is launched by its deed on water beside its
owner or round them (`boat_berth`: within the kind's reach of the owner along a clear run,
the whole hull afloat), never on land. Its hull lies whole on water or does not move: under
its middle and every point it is read at (each circle's middle and four points of its rim)
there is water a swimmer reaches from the town (the flight map's landable water, so no boat
is ever on a pond past the zone's edge, nor any part of its hull past the plate's, where the
bay lies open), at least the kind's draft deep, whose surface falls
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
`a_bend_falls_as_steeply_as_its_steeper_stretch`, `no_boat_is_rowed_off_the_sea` (the compiled
bay, rowed at from all along the plate's edge),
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

### A15. A deck is walked in the ship's own frame, by the server, and nobody comes off it but by a gangway
A vehicle may have a deck (vehicles slice 1c, since 2026-12-22). Whoever is aboard one is in one
place: a seat, or on their feet on the deck, at a place in the vehicle's frame that the server
alone holds and steps. The walk is the ground's rule on the deck's own solids, at the speed the
body has on the ground, with its jump and its fall; a wall stands round the deck's outline at
every height, so no step, jump or slide leaves it, and a step that would end outside is not
taken. A jump reaches a jump and no step more (1.2 m; it mounted 1.7 m until 2026-12-22). A
body on its feet stands on something, the deck or a top some part of it is over, and one
that comes down against the side of a thing it was part-way onto is put out of it by as far
as it was into it, never further than its own radius. What the ship does moves nobody on her, and what they do moves nothing of hers.
Every Move says what its sender stands on (`frame`: the ground, a seat, a deck). One made for
another place than the server has the body in is heard and asks for nothing: a run along a
quay is no pull on a helm, a facing in the world no facing on a deck.
A deck is come aboard by the nearest gangway, never into a seat, but that the ship's owner goes
straight to a helm nobody has; a seat is taken from within `SEAT_REACH` (2 m) of it along a
clear run, never through a cabin's wall; the way off is the gangway nearest on the deck whose
foot is a spot A13 allows, no further under the hull than a landing is low (3 m: on a slope the
low side's gangway was a free way down eight), and the ship could be boarded from, else under
her middle. No more are aboard than the kind carries, seated and standing. A
place aboard changes at most once in half a second; coming aboard and leaving wait the two
seconds of A12. All of A12's and A13's refusals and set-downs hold on a deck as in a seat. A
fall on a deck costs nothing, and nothing on one that can be stood on is higher than a drop
that costs nothing (a load check, with the deck inside the hull and every head under the
kind's top).
The walker is told their own place every tick, under the sequence of the Move taken into it;
the others who can see the ship when it changes, and twice a second.
Why: a body that slid as the ship turned would be thrown off by its pilot or left in the air; a
place on the deck chosen by a client is a walk through her walls, off her side onto a perch,
or into a seat out of reach; a stale Move read in the wrong frame flies a ship nobody is
flying.
Held by: `nobody_walks_or_jumps_off_a_deck`, `a_random_walk_never_breaks_a_deck`,
`a_jump_reaches_a_jump_and_no_step_more`,
`a_body_come_down_beside_a_step_it_was_part_way_onto_is_put_out_of_it`,
`a_shipped_deck_is_walked_from_end_to_end`, `a_bench_is_a_step_and_a_crate_is_a_jump`,
`a_jump_beside_a_step_is_not_shoved_aside`, `a_head_never_goes_into_a_beam`,
`a_body_never_falls_into_a_gap_it_does_not_fit`, `a_step_of_no_numbers_is_no_step`,
`a_seat_is_taken_from_beside_it`, `nothing_stood_on_is_higher_than_a_fall_that_costs_nothing`,
`a_bad_deck_does_not_load`, `a_passenger_walks_the_deck_while_the_ship_flies`,
`a_move_made_for_another_place_moves_nobody`,
`seats_are_taken_from_beside_them_and_a_gangway_is_the_way_off`,
`a_newcomer_is_shown_who_is_on_the_deck_and_its_end_sets_them_down`,
`random_voyages_never_break_the_rules_of_a_vehicle` (decks in the air and on the water,
walked, run and jumped about while they are flown and rowed, Moves made for the wrong place
among them, every tick held to all of this by the soak's own reading),
`a_crowded_ship_costs_little_and_sends_less_than_a_crowd_on_the_ground`,
`the_deck_fixtures_are_current` and `check_deck_step.gd` (the server's walks replayed through
the client's copy), `check_vehicle_lockstep.gd` (the deck's table), `probe_deck_walker.gd` (the
client's own prediction on bad links) and `probe_decks.gd` (run at a fixed frame rate, on its
own count of frames: its check lines are the same on every run).

### A16. From the lobby a character can come in or go, and nothing else
A connection that has not entered the world (`EnterWorld`) is in nobody's sight: no mob can
find it, no player is told of it, it neither breathes nor falls. So the one door is at the top
of the message handler: `Connect`, `EnterWorld`, `Heartbeat` and `Disconnect` are heard from
there, and every other message is dropped before anything reads it. The movement step moves
only bodies that are in the world. Why: a client that held its EnterWorld back walked the whole
zone unseen and unhurt, was told at each cell it crossed who and what was there, and entered (or
quit and was saved) where it liked: past every camp, at a corpse, at a named mob's door; it sat
and rested at the seated rate, trained Meditate, and came in with a cast bar already full
(found 2026-12-22 and 12-23; as old as the lobby). A character in the lobby gets its standing
regeneration, as it always has. One that vanishes from there leaves no body behind to linger:
it is gone in that tick, with its account free again, however it went (a dropped link, a kick,
a panic of its own), and what it owed when it logged in it still owes (its air, A8).
Held by: `nobody_walks_the_world_before_entering_it`,
`nobody_rests_or_casts_before_entering_the_world`,
`a_client_that_vanishes_from_its_lobby_holds_nothing`,
`a_body_that_leaves_under_water_comes_back_as_it_left` (by way of the lobby once), and
`random_client_messages_never_panic_the_handler` (every random message is sent from the lobby
too, and may change nothing about the character)

### A17. What holds a body holds it in that tick
A root, a stun or a mez stops a body in the tick it lands. The direction a body last asked
for is read through one function (`PerConnection::acting_direction`), which answers nothing
while the body is held: on the ground, on a deck and at a helm alike. Why: the hold used to
take effect only from the body's next Move, so a client that kept its Moves back walked on,
or flew a vehicle on, under a root for the half second a Move stays fresh (found 2026-12-22;
on the ground it is as old as roots, and PvP only).
Held by: `a_held_body_walks_nowhere_on_the_direction_it_had`

### A18. A door is the server's, and it never moves a body
Whether a door stands open is the server's word. A shut leaf is a solid to every step, every
creature and every sight line; an open one is not there at all. A door is opened or shut by the
living, on their feet, within reach on the server's own position, with no wall between them and the
doorway, and no faster than a hand could; it shuts by itself after ten seconds. No door shuts on
anyone: while a body stands where the leaf would be, or is about to, the door waits. Whatever walks
on two legs opens a shut door where its own walk through that door gets to its target
(`Entity::way_through`), and an animal is held at a shut door as at a wall (C5). A door that leads
nowhere for a creature is a wall to it, open or shut, to its feet and to the walk in its head alike
(`ShutDoors`), until its target has moved: the two never differ, or C5's second is open again (its
"never answer this with a guess at the way"). Once its target has moved, those doors are doors to it
again for good, also when the target steps back onto the old spot: no door is wall to a creature
standing in its doorway (one that had followed its target back through an open door was put out of
the leaf as out of a wall, half a metre in a tick, when they did; the fuzzer, 2026-12-24). On its way to a doorway a creature is held, as along
any wall: those steps are no run at its target, and one that could be struck on them was open for
six seconds a time on its way round a house (2026-12-23). Nobody is put out of a room because its
door is shut: a placement counts every door as open. A click meets a door only where it is seen:
one behind a wall takes no click from what is there. Nor does a door shut on a vehicle: while any
part of a hull is where the leaf would be, at any height the hull fills, the door waits, by itself
and for a hand alike ("Something is in the doorway."), since a leaf shut inside a hull would be a
wall the vehicle could never leave (`doors::doorway_held_by_hull`); and nobody works a door from a
seat or a deck (A12: refused with the rider's own line when the message comes and again when the
door step acts, and the client asks nothing). An open leaf
is no floor either (`Obstacles::top_under`). Why: a modified client that walks through a
door it draws open; one that works a door from across the street or through a floor; and a leaf
that pushes a body through to the other side.
Held by: `a_shut_door_is_a_wall_and_an_open_one_is_not_there`,
`a_door_holds_a_body_until_it_is_opened_and_shuts_by_itself`,
`a_door_is_worked_from_within_reach_by_the_living_and_not_by_a_flood`,
`a_door_is_worked_from_in_front_of_it_and_from_behind_it`,
`a_door_is_not_worked_through_the_wall_beside_it`,
`a_door_waits_for_whoever_stands_in_the_doorway`, `a_door_stays_open_for_anyone_in_its_way`,
`a_leaf_meets_a_body_in_its_doorway`, `a_spell_stops_at_a_shut_door_and_passes_an_open_one`,
`whatever_walks_on_two_legs_opens_doors_and_animals_do_not`,
`a_bandit_opens_the_door_and_a_wolf_is_held_at_it`,
`a_creature_that_opens_doors_finds_the_one_along_the_wall`,
`a_creature_opens_a_wide_door_it_meets_at_a_slant` (and slides by one that leads nowhere for it),
`a_creature_that_opens_doors_goes_round_a_house_in_its_way`,
`a_creature_passes_by_the_door_of_the_wrong_house_and_opens_the_right_one`,
`a_creature_goes_round_a_row_of_houses_whose_doors_lead_nowhere`,
`a_door_that_leads_to_nobody_is_left_shut`, `a_creature_that_opens_doors_gets_to_somebody_in_a_house`
(and on its way to a doorway it is worth its second, whether or not it gets there),
`a_creature_shut_in_a_house_comes_out_by_its_door`,
`a_creature_in_a_closet_comes_out_by_the_door_beside_it`,
`a_shut_door_keeps_out_the_walk_in_a_wolfs_head_and_not_in_a_bandits`,
`the_doors_left_shut_are_the_newest_few`,
`a_gnoll_opens_the_door_that_was_shut_on_it`, `a_fast_body_is_seen_coming_from_further_off`,
`a_login_in_a_shut_room_stays_in_the_room`, `a_body_put_in_a_shut_room_stays_there`,
`a_door_stays_open_for_a_hull_in_its_way`, `a_door_that_may_shut_is_never_in_a_hull`,
`a_door_does_not_shut_on_a_vehicle_and_is_not_worked_from_one`,
`the_chases_the_fuzzer_found_keep_the_rules` (its fourth: a door gone through is no wall when the
target comes back),
`probe_doors.gd` (what a click asks, that a hidden door takes none, and that a click from aboard
asks nothing), the walk and chase soaks,
whose grounds have doors that open and shut as their bytes say (both mob soaks ask before every
step that no door is wall to a mob standing in its doorway), and the keep-away soak and
`a_way_found_is_a_way_taken`, one in eight of whose grounds has doors and a mob that opens them.

### A19. Every room is walked to and left again, and only by its doors
Every room, landing and tower top in Coldrun is reached on foot from the arrival point and left
again, every door is worked from both sides, and with the doors shut no walk and no jump from
anywhere in a room gets a body out of the building: not through a window, whose panes are solids,
and not through a wall. The town's wall holds everywhere but at its gates. Whatever is built stands
on something. Why: a room with no way out holds whoever logs in there; a way out that is no door
makes a shut door worth nothing.
Held by: `every_room_in_coldrun_is_walked_to_from_the_arrival_point_and_left_again`,
`the_walk_along_coldruns_walls_is_one_way_from_harbour_to_harbour`,
`with_the_doors_shut_nobody_leaves_a_room_by_walking_and_jumping`,
`coldruns_walls_are_shut_everywhere_but_at_their_gates`, `check_interiors.gd`,
`check_held_up.gd`

### A20. A body has room wherever a step brings it, and none is found for it through a wall
The floor of a player's body counts its width: it comes down to the lowest floor it can reach with
room all the way (`Terrain::body_floor`), so it is held up over a gap it does not fit in and runs
across it, and a jump between two walls comes down on what is between them. What it could step onto
from the floor under it is no wall to it on its way up or down, and it comes down only to where it
has room on its feet as well (a top half a millimetre more than a step over the ground was no wall
on the way down and one to the body standing there; found by the walk fuzzer, 2026-12-23). A body
that is wedged all the same goes only where a straight way leads that its own feet could take. And a
player goes back where they stood (a login, a respawn, a port, a resurrection) when a walk, a stair
or a jump leads away from there (`Obstacles::place_player`), on a deck over deep water too, and
never further up than a step from their feet: one found inside a solid a later build stood there is
put beside it, not on its top. The search for a way out of a spot has an allowance (`CLIMB_WALK`), so
no placement holds the world up, and nothing in the zone makes a nook a player can leave that the
allowance does not reach (a search to the last corner of a closed gap, asked again of every spot near
it, took two seconds of the world loop for one login; found 2026-12-24 from the fuzzer's slow inputs,
before it shipped). A body standing in a solid that the search gives back its own place is looked
for once from there, and again only when a door has moved (`PerConnection::no_way_out`; it was
searched for on every tick), and no body the placement puts down anywhere in the zone is left in a
solid. A falling body lands only on a floor it would rest on, and a step takes only such a footing
(`Terrain::landing_floor`, which `Terrain::body_footing` takes; the client's `BodyFloor.landing`):
beside a stair with a wall at its corner the floor it first comes down to is a tread the next tick
would let it down from. It landed there for a tick, one fall counted as two, and a step off the
stair's side set it down there for a tick before it fell (the fuzzer, 2026-12-24, twice). Why: a
jump on a stair used to end between two treads, and the search that puts a buried body somewhere
free set it down in the street, through the wall of the house (found 2026-12-23 by the proof in A19;
the same rule was live until then). A login on a stair ended the same way; and one on a pier or the
ship ended the world for everyone, the floor there being higher than a body floats.
Held by: `a_gap_a_body_does_not_fit_in_is_no_floor_for_it`,
`a_body_is_held_up_where_a_push_brings_it_against_a_lower_top`,
`a_top_over_a_bodys_feet_holds_nothing_up_when_it_can_come_down_from_there`,
`a_top_a_hair_over_a_step_holds_up_a_body_that_has_no_room_beside_it`,
`the_walks_the_fuzzer_found_keep_the_rules`,
`a_body_runs_level_over_a_gap_it_does_not_fit_in_and_jumps_from_it`,
`a_body_comes_down_on_a_gap_it_does_not_fit_in_and_through_one_it_does`,
`a_jump_on_a_flight_between_two_walls_comes_down_on_it`,
`a_rising_body_is_lifted_onto_a_step_it_comes_over_and_goes_on_up`,
`a_step_up_with_no_room_for_the_head_is_not_taken_on_the_spot_or_out_of_the_water`,
`a_wedged_body_is_never_let_out_through_a_wall`,
`a_swimmer_comes_up_under_a_pier_no_further_than_its_head_has_room`,
`a_body_on_a_stair_is_put_back_where_it_stood`, `a_player_left_in_a_pocket_is_put_out_of_it`,
`a_body_put_somewhere_is_not_put_behind_the_wall_beside_it`,
`a_body_found_inside_a_block_is_not_put_up_on_it`,
`a_search_for_a_way_out_costs_no_more_than_its_allowance`,
`the_search_for_a_way_out_reaches_every_nook_a_body_can_leave`,
`a_body_against_the_wall_of_a_shut_room_is_put_just_outside_it`,
`a_body_nothing_frees_is_looked_for_once_until_a_door_moves`,
`a_body_put_in_any_solid_comes_free_and_is_looked_for_once` (every solid in the zone, the real step
played after each placement),
`a_step_off_the_side_of_a_stair_by_a_wall_is_one_fall_from_where_it_was_taken`,
`a_fall_past_the_side_of_a_stair_by_a_wall_is_one_fall_to_the_ground`,
`a_character_left_aboard_the_ship_comes_back_aboard`,
`with_the_doors_shut_nobody_leaves_a_room_by_walking_and_jumping` (no tick carries a body further
than its step and a push of its own radius, and a body put back at any place it reached is there
again), `probe_stairs.gd`, `probe_standing_on_scenery.gd` (seated and dead on a floor, too, and
bodies falling past the side of a stair or running off it, which are at rest only where they rest),
`check_obstacle_rule.gd` (170 landings and footings replayed through the client's copy, seventy of
them past the floor first come down to), and the walk soak (`random_walks_never_break_the_rules_of_where_a_body_may_be`), which finds a body with
room, or a push away from it, after every tick it was not already wedged in.

### A21. Whoever strikes somebody can be struck back
/pvp goes on at once, and off ten seconds after that is asked for and ten seconds after their last
blow at another player or a player's pet, by hand, spell, song, pet or DoT (`PVP_OFF_AFTER`,
`tick/pvp.rs`, where every such blow is noted). Asking again does not put it off. Asking calls
their pet and their song off whoever it was after; their own hand may answer until the flag is gone.
And whoever quits in those ten seconds is gone at once, as anybody is, but comes in again no sooner
than after a dropped link: half a minute (`tick/account_ledger.rs`, by account; one who quits in
mid-air has stood there that long already, and does not wait twice). Nor is a seat a way out: none
is given in the ten seconds after such a blow, nothing being able to touch whoever sits in one
(A12). Nor is a port (Gate, Succor, Evacuate) in the tick of a blow: it takes nobody, its caster or
one of their group, who has struck a player since it began to be cast, or whose pet has, so there is
the whole of its bar to answer them in. A DoT that was ticking already holds nobody up. Nor is a
resurrection, which has no bar: accepted in the ten seconds it is refused, and offered again. And
whoever is moved away, by a port or to their body, has nobody fight on for them where they were:
their pet is called off. Why: it went off at once, and somebody who turned it on for the tick their blow landed in and off in the next was struck
back by nobody. A chat macro was enough; and a login, `/pvp on`, a blow and a quit in one message did
the same as often as a weapon swings, and a spell cast beforehand did for the quit (found 2026-12-31).
Held by: `who_strikes_and_turns_pvp_off_can_be_struck_back`, `pvp_goes_off_in_its_own_time`,
`every_blow_at_a_player_or_their_pet_starts_the_ten_seconds_anew`,
`who_strikes_and_quits_stays_out_for_a_while`, `who_quits_out_of_a_fight_stays_out_for_a_while`,
`a_pet_goes_on_only_at_what_is_there_and_may_be_struck`, `probe_pvp_flag.gd`,
`a_port_takes_nobody_who_strikes_a_player_while_it_is_cast`, `no_port_is_instant`,
`a_tick_keeps_a_fight_going_and_holds_up_no_port`, `an_accepted_resurrection_leaves_its_sickness`,
`whoever_is_raised_has_their_pet_called_off`, `a_pet_called_off_is_after_nothing`,
`a_pet_stays_with_its_owner_after_gate`

### D1. Dev tools are gated and audited, or refused
A dev command runs only for a GM account or a dev-mode server, and only if its audit row
was queued; one that cannot be recorded is refused. A refused attempt writes nothing and
says nothing. A GM is one by the token a login brings and by the database when it comes in: the
handshake can be answered with one recorded long before, so the token's word alone outlived the
right (2026-12-31). Why: the tools are deliberate and essential for testing; this is what keeps
them from being anyone else's.
Held by: `is_gm_gates_dev_commands`, `a_gm_is_one_no_longer_than_the_account_says`,
`gm_commands_are_audited_only_when_authorized`,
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
the mob it was, hostile to its charmer, with the record of who had hurt it, the hate it had and the
HP of the pet, but for what players did to that, which it has back, and what a buff had added, which
it loses. With its charmer gone (out of the world, or ported away) it goes on with whoever of those it
hated is there, and walks home when none of them is. Brought into a safe area and let go there, it
hates nobody but its charmer; one that was charmed there has the fight it was in. A
charmed pet that has died stays a body. A charmed mob holds its place in its camp or its pack
for the charm's life. Why: each is a way a charm paid for nothing, or did somebody harm. A dead pet
handed back dropped its loot with no fight; a charm that wiped the damage record took the kill from
whoever did the work, and one whose caster quit sent it home, where nobody can strike it on the way
and it is whole when it gets there; a slot that refilled during a charm held one mob more after it,
every cast; two friends with /pvp on could bring the pet of one of them down to its last hit point
while it sat and struck nobody, and have the whole kill for one blow after the charm; a buff cast on
it stayed on the creature, fifty hit points more with every charm; and one led into town and let go
there would have gone for whoever had struck it once and walked home, its charmer out of its reach
(the last five found 2026-12-31). And a pet strikes only whom its owner may: in every tick, not once when it is sent, so it
leaves a player (and a player's pet) alone when either side turns /pvp off, and is after nothing that
has gone. It went on until they were dead, who could not strike back (found 2026-12-30).
Held by: `a_pet_leaves_a_player_alone_when_either_side_turns_pvp_off`,
`a_pet_goes_on_only_at_what_is_there_and_may_be_struck`,
`a_second_charm_drops_the_first_which_turns_on_the_caster`,
`a_new_pet_replaces_the_old_and_a_charmed_one_comes_back_angry`,
`a_charmed_member_holds_its_head_so_a_charm_never_overfills_a_slot`,
`a_charmed_pet_that_dies_as_its_charm_runs_out_is_not_handed_back`,
`a_creature_out_of_a_charm_goes_on_with_whoever_had_hurt_it`,
`a_charmer_who_quits_undoes_nothing_of_what_others_did`,
`a_creature_out_of_a_charm_has_nothing_of_what_players_did_to_the_pet`,
`a_creature_brought_into_town_is_set_on_nobody_there`, `whoever_is_gone_is_on_no_list`

### C4. A respawn is never handed to whoever waits for it
A wanderer comes back at a fresh spot in its region, at least 60 m from every player's body,
and a pack short of members is refilled without waiting for its last one to die. Why: a spawn
that appears beside the player who killed it is a farm, one that appears on a fight is a
death nobody earned, and a pack that waits for its last member can be kept out of the world
by anyone who leaves one alive.
Held by: `a_respawn_never_lands_beside_a_player`,
`a_wanderer_appears_in_its_region_clear_of_every_body`,
`a_pack_is_refilled_beside_its_leader_while_one_member_lives`

### C5. A mob is as wide as a player, and one that cannot reach its target is worth one second of blows
A mob or a pet is stopped by the same solids as a player, at the same body radius, so there
is nowhere a player fits and a mob does not. A mob held at a wall tries to walk round it;
while its steps are not going as aimed, past a second's grace, it takes no damage, and after
eight seconds with no way found it gives up on that target (the rule for a mob below a
cliff, A5), turns on the next it has hate for, and with nobody left walks home and heals.

**That second is one, wherever its target is out of its reach and whatever they do there.** Until
2026-12-23 each of these was a way to hit a mob for longer, several of them for as long as
anyone liked, at no risk:

- **On something** (a crate, a rock, a roof, a ship at rest): a held mob stays held through every
  step it swings round the thing, and the first step the thing turns aside holds it, whether it
  was stopped, slid along or slid clear as it stepped down. (One led round a rock by somebody
  walking the top ahead of it was never stopped, so nothing was ever asked. A crate it can
  strike over the edge of is no such place.)
- **Over its own head** (a bridge it has walked under, the roof of the house it is in): held from
  its first step under there, with no bump first, however the target paces or hops up there. A
  beam or a roof over the way to somebody it can walk to holds nobody.
- **Under its own feet** (the bridge it is on, with its target gone under it; the room below the one
  it is in): held from the first step up there that its own walk ends above them, with no bump
  first. Its steps along a deck are as free as any, and it followed whoever paced underneath, open
  to everybody else's blows for as long as they paced (the way-round soak, 2026-12-29). One that
  walks off the edge and in after them is not held.
- **Across water, over a cliff's edge, on a far bank:** a mob the ground itself has stopped asks
  whether a straight walk would bring it within reach (`Terrain::walk_reaches`), with every face
  and every pool on the line asked, however narrow. If it would not, none of its steps is
  progress, nor is any distance made good: that is the target's moving. (Hills and ponds lie on
  the line of half of all chases, so one that has only bumped a tree does not ask.)
- **Behind a wall:** a held mob takes the walk to its target in its head, by the very steps its
  feet would take (`Entity::own_walk`, `Feet::step`), with the clock it would have. If that walk
  does not get there it is held, whether or not its next step meets anything: by a house, a pen, a
  long fence met at a shallow angle, a rock that it slides round to the side where there is a
  cliff, a wall that ends at the edge of the ground. Where its walk meets something solid and
  then the ground, the two keep it out together and it is held at once; where the ground alone
  lies between them, it is held when it comes to that (the line above). What it saw is good for
  two seconds of somebody who stands, and that it gets there for not a tick of somebody who
  moves (a tick out in the open bought seven more). It is good for nobody once a door has moved or
  its own pace has changed: a door opened for a moment and shut again was open to it for two
  seconds, each time, and a walk that comes in at a door at a snared pace may miss that door at
  a run (2026-12-29). A tree is nothing, and neither is
  a wood, a raised floor with a drop beside it or a beam over the way. What a mob stands under or
  before without looking for a way round (the edge of a leaning rock) holds it, though there may
  be a way. **Never answer this with a guess at the way** (lanes beside the line, the next few
  metres): wherever the guess and the feet part, two people have a farm, and the zone's own rocks
  had them everywhere (2026-12-23).
- **However many they are:** a mob turned off somebody it is kept from, by hate, by giving up on
  them or by their going, is no nearer to a fight for it: its clock goes with it with what it has
  used of its second, and one that had met nothing yet has its clock begin then. (Two on two
  rocks, on two banks or in two pens, who turned it each time before it got to either, had it
  open for good.) Somebody gone in that tick is judged by where they last stood. Turned off
  somebody it could have got to, it has bumped a tree at most, and that is nothing to whoever it
  turns on.
- **A root, a stun, a mez, a charm:** the clock runs on through the first three while its target is
  where it cannot get to them, for the ground or for a wall, and a charmed mob is handed back
  with what it had used. And standing is not running free: none of the time it stands counts
  toward the second that lets go of it (a step before a root and a step after it were one,
  2026-12-29).
- **A touch:** coming within its reach lets go of nothing. A hop in and out of it from a crate was a
  new second of everybody's blows each time.
- **A dance:** a mob whose target steps out of its reach is after them again in the same tick.
  Somebody in its reach for one tick and out of it for the next had a mob beside them that
  neither stepped nor swung nor was held, for good, on open ground too (it took a speed buff).
- **A moment in the open:** a mob goes on evading for half a second (`EVADE_REFUSAL_RECENT_SECS`)
  after the last thing that held it, whatever lets go of its clock.

What lets go of it (`Entity::let_go`), and nothing else does: a swing of its own (it is open from
that tick); a second of running free, every step taken as aimed and the whole way open; as long
without being held again as it takes to give up; the end of the fight. A tree on the way costs a
step aside and never makes a mob immune: on the zone's own ground a mob evades for one tick in a
hundred of its way to somebody it can reach among solids, and for none in the open.

Two things stay open, as they are anywhere. A mob on its way that has not yet met what will hold
it is, rooted or stunned there or not: a cliff's edge it has not come to, a wall it only slides
along yet (a chain of roots from a cliff's top is worth what it is worth on a meadow). It is not
if it was drawn off somebody it was kept from. And so is one running free after somebody faster
than it is.

Older finds of the soaks that the rule still turns on (2026-12-12): a step aimed (nearly)
straight up or down at a target is held; a mob stepping off a top more than a step high slides
clear of that top's side by as far as it was into it, and only if that leaves it a real step
further along, or does not step (left overlapping, its next step was spent getting out by the
placement search, metres in a tick; slid back where it began, it stood there for good). Further
along is along the wall for a mob that follows one: judged by the way to its goal, which lay
behind it, one led along a raised floor went to and fro up there until it gave up (2026-12-23). A
wall that ends in deep water, at a face or under something low sends it back the other way, as a
corner does; the way round something is forgotten with whoever it led to.

A pet has come to its owner when it is near and on the owner's floor; a storey away it walks on,
and warps when it gets no nearer.

Why: a wall with a gap too narrow for a mob, or a spot a mob pushes at forever, is a place to
kill from in safety.
Held by: `a_mob_walks_round_a_house_to_its_target`,
`a_mob_rounds_a_long_wall_to_a_target_close_behind_it`,
`a_pet_a_storey_from_its_owner_has_not_arrived`,
`a_mob_slides_round_a_trunk_and_never_evades`,
`a_mob_glancing_along_a_wall_is_not_held`,
`a_clean_second_ends_the_stuck_clock`,
`a_mob_that_has_run_free_has_its_second_back`, `a_mob_running_through_a_wood_is_open`,
`a_mob_in_a_dead_end_evades_and_gives_up`,
`a_mob_below_a_crate_gives_up_on_a_player_on_its_top`,
`a_mob_held_below_a_top_evades_without_a_gap`,
`two_on_one_top_have_one_second_of_grace_between_them`,
`a_mob_glancing_round_a_rock_is_held_out_of_it`,
`a_change_of_target_is_no_second_of_grace`, `a_target_walking_a_top_is_no_progress`,
`a_target_pacing_a_deck_is_no_progress_for_the_mob_under_it`,
`two_on_one_deck_have_one_second_of_grace_between_them`,
`a_mob_outside_a_house_whose_roof_holds_its_target_evades_without_a_gap`,
`a_deck_on_the_way_holds_nobody_who_can_get_there`,
`a_target_beyond_water_or_a_cliff_is_no_clean_run`,
`a_walk_goes_over_no_facet_that_would_stop_a_step`,
`a_walk_goes_through_no_pool_that_would_stop_a_step`, `a_way_found_is_a_way_taken` (what the walk
says of a way, beside what mobs do that are sent down it, over random grounds),
`a_metre_nearer_behind_a_fence_is_no_second_of_grace`,
`a_wall_is_what_a_mob_finds_no_way_round`,
`in_its_head_a_mob_has_the_patience_it_has_left`,
`a_mob_rooted_under_a_deck_is_held_there`,
`a_target_pacing_under_a_deck_is_no_progress_for_the_mob_on_it`,
`a_door_opened_for_a_moment_is_worth_that_moment`,
`what_it_saw_of_its_walk_is_so_at_that_pace_alone`, `standing_still_is_no_run_at_anybody`,
`two_behind_one_wall_have_one_second_of_grace_between_them`,
`two_along_a_long_wall_have_one_second_between_them`,
`a_mob_drawn_to_and_fro_is_held_on_the_way_as_well`,
`a_mob_turned_before_it_gets_to_either_of_two_is_held`,
`a_mob_that_gives_up_on_one_is_held_on_the_way_to_the_next`,
`a_target_gone_is_judged_by_where_it_stood`,
`a_tree_on_the_way_to_one_is_nothing_to_the_next`,
`a_mob_drawn_between_two_it_can_walk_to_is_open`,
`a_mob_led_along_from_a_top_is_held_from_the_first_touch`,
`a_mob_led_down_off_a_ledge_is_held_from_there`,
`a_wall_that_ends_in_water_or_at_a_cliff_is_walked_the_other_way`,
`a_wall_that_ends_under_a_beam_or_at_a_gap_is_walked_the_other_way`,
`a_way_round_is_forgotten_with_whoever_it_led_to`,
`a_mob_drawn_off_a_crate_to_somebody_on_the_ground_is_open_again`,
`a_pet_and_a_mob_going_home_are_not_asked_about_the_ground`,
`a_pond_it_never_comes_to_does_not_hold_a_mob`,
`a_pond_is_met_when_it_is_met_after_somebody_in_the_open`,
`a_crate_it_can_strike_over_is_no_perch`,
`a_root_does_not_open_a_mob_held_below_its_target`,
`a_rooted_mob_is_open_to_who_comes_into_the_open`, `a_long_root_gives_no_second_back`,
`what_held_a_mob_long_ago_is_forgotten`,
`a_stun_or_a_mez_does_not_open_a_mob_held_below_its_target`,
`a_stun_in_the_tick_of_a_touch_does_not_open_it`,
`a_mob_frozen_on_its_way_to_somebody_is_open`, `a_charm_is_no_new_second_of_grace`,
`a_touch_of_its_reach_is_no_second_of_grace`, `a_swing_is_worth_a_second`,
`a_mob_danced_in_and_out_of_reach_still_comes_on`,
`a_dance_at_the_edge_of_its_reach_is_worth_one_second`, `a_dip_into_the_open_is_no_open_mob`,
`a_mob_under_a_bridge_gives_up_on_a_player_on_its_deck`,
`random_chases_never_break_the_rules_of_a_fight_with_a_mob` (the mob soak: random chases on
random grounds with perches, bridges and water, every tick held to where a mob may be, its
reach, and a chase and a walk home that end; fuzz target `mob_chase`),
`the_chases_the_fuzzer_found_keep_the_rules` (the fuzzer's finds, played again),
`random_keep_aways_are_worth_one_second` (the keep-away soak: one or two players who are never
in a random mob's reach, on tops, in water, across it and behind walls, standing, running,
hopping and striking whenever a blow would land, with every trick above among what they do, and
a second counted from the soak's own signs that something keeps the mob off, not from the mob's
clock; fuzz target `mob_keep_away`),
`the_keep_aways_that_broke_the_rule_keep_it` and
`the_keep_aways_a_mob_misjudged_its_way_in_keep_the_rule` (its finds, played again),
`two_people_out_of_reach_have_one_second_of_a_mob` (the same by the zone's own rocks and walls:
two in places a mob gets to neither of, taking turns),
`random_ways_round_are_worth_one_second` (the way-round soak, rule C10's),
`a_mob_that_can_walk_to_somebody_is_open_on_the_way` (the other half: mobs set down on the
zone's own ground get to people as often as they did under the old rule, whether those stand,
run or take turns drawing it, and are open on the way),
`a_mob_on_a_floor_of_the_zone_is_open_to_those_on_it` (the same on every raised floor the zone has)

### C6. Whatever is done to a mob, it resents, and one left alone is whole again
A spell or a song's pulse that lands on a mob puts its caster on the mob's list, damage or none:
a root, a snare or a slow counts for as much as a missed swing (one point). So the mob comes for
whoever did it, from as far as the spell reached. It is told apart from credit: only damage earns
the kill (`aggro`), while everybody the mob hated answers for its death in standing. An entry of
nothing is no hate: it answers for no kill and keeps nobody off a vehicle. A mob that evades is
touched by none of it, a song's pulse included.
A mob that nobody it hates is near enough to go for forgets them all, and if it was hurt it goes
home and heals: no wound waits for the next pull, a charm's end included.
Why: a snare or a root from beyond a mob's sight was a free opener (it stood there, held, and
did not know by whom); a mob charmed, worn down and let go stood at home with its wounds; a name
on its list with nothing against it answered for its death, and was kept off a vehicle as
somebody it hunted.
Held by: `a_mob_struck_or_held_from_afar_turns_on_the_caster`,
`whoever_a_mob_hated_answers_for_its_death`, `a_mob_hunts_who_it_hates`,
`an_idle_mob_is_not_left_wounded`, `a_sleeper_wakes_to_whoever_is_still_there`,
`idle_enemy_ignores_threat_beyond_leash`,
`released_from_charm_returns_the_same_mob_scaled_once`

### C7. Mobs on one target make room for one another, and it moves no mob a player could use
Mobs that strike at one target stand round it, not inside one another: one that stands on the
place of a mob that was at that target before it walks a few paces round to a free place and
fights on from there (`entity/spread.rs`). It is never a way to move a mob where somebody wants
it, to put one out of a fight, or to buy a blow:

- **Who:** only a mob that is striking (in its attack, alive, its target within the reach it
  strikes from, not rooted, stunned or mezzed, and not lined up on a doorway it took up on its
  way to about where they stand). It walks at half its pace and never faster than 2.5 m a
  second, and its swings come when they would have.
- **Every step is one its own feet take and take back:** nothing solid touched, footing level
  within 0.3 m, its head with room where it rises, dry, on the plate, into no doorway, and no
  further from its target than its reach. So it is never walked down a bank it could not climb,
  off a top or over a ledge: making room builds no perch (rule C5) and takes no mob out of a
  fight.
- **A place is one it faces its target from:** it sees them, and the straight walk at them from
  there is one a body takes as the doors stand. Never the far side of a wall's end, a fence, a
  ditch or a shut door.
- **And one it goes on striking from while they jump, and so is every step of the way there:**
  its target is within the reach it strikes from on their feet and at the top of a jump, so the
  widest ring is no wider than that, and round somebody well above it there is no place at all.
  That is asked of where the walk to the place ends: up a stair, on the tread it would stand
  on; under a deck, on the ground under it.
  A mob that strikes on through a jump where it stands takes no step to where it would not; one
  that does not (its chase ended at the edge of its reach, or below them) takes none that
  leaves the top of their jump further from it. A mob's attack is judged by where its target
  is, so from further out or lower down every hop took them out of it, brought the mob a step
  in after them, and had it walk out again: a mob moved to and fro at will, its swings late.
- **Who gives way is who came later:** a mob gives way only to those that have struck at that
  target, without a break, longer than it. Nobody moves on account of a later arrival, and a
  ring once sorted stands still, so a player cannot shuffle mobs by bringing more.
- **The ring is round where its target stands:** the floor under somebody in the air of a jump.
  A hop on the spot sizes no ring, and takes no mob out of its attack, on its walk or on its
  place, that it would not have taken out of it where the walk began. (One still where its
  chase ended, at the very edge of its reach or below its target, a hop may bring a step
  nearer, as it always could: that is the attack's own rule. So may a pace further off and
  then a hop, for any mob at the edge of its reach, on its place or not.)
- **Nothing of what judges whether a mob can get to its target is read or written** (rule C5: the
  stuck clock, what it used of its second, its way along a wall, its doors).
- **What it may cost a tick is bounded:** 640 steps of the walking rule over all its looks, 320
  in one look, six looks, no look at all by a mob with more than 32 before it at its target, and
  ten lookups of where a body could stand over each of the 24 places a look weighs at the most.

Why: a camp pulled together came to rest on one spot and fought from it, which read as one mob.
WoW's creatures spread round their target; EverQuest's did not. The rules are what six
reviews of the first build and its own soak left standing (2026-12-28): it had walked mobs down
banks they could not climb back up and to places behind a wall's end, a hop had ended every walk
under way and pulled a mob on the widest ring in and out, a mob with a doorway behind it never
made room at all, one step out from under the edge of a low slab was a step its feet would not
take back, on a hillside the way round to a good place led below its target, where a hop
ended the walk and drew the mob in, and a place three treads up a broad stair was read at the
ground under the stair, so the mob stood in the other for as long as their target stood there.
Held by: `three_that_came_to_rest_on_one_spot_stand_apart_and_strike_on`,
`nobody_makes_room_down_a_bank_it_could_not_climb_back`, `nobody_makes_room_off_a_ledge`,
`a_step_onto_other_footing_is_not_taken`, `nobody_makes_room_into_swimming_depth`,
`no_step_to_make_room_goes_into_a_doorway`, `a_place_behind_a_walls_end_is_not_taken`,
`the_one_there_first_keeps_its_place`, `a_hop_on_the_spot_moves_no_ring`,
`a_hop_takes_none_that_made_its_room_out_of_its_attack`,
`a_place_downhill_that_a_jump_would_take_it_out_of_is_not_taken`,
`a_step_keeps_them_within_a_jump_or_at_least_no_further`,
`a_walk_that_would_lead_below_them_is_not_set_off_on`,
`a_walk_goes_no_further_than_a_jump_allows_from_where_they_stand_now`,
`a_place_a_jump_would_take_it_out_of_costs_the_look_nothing`,
`a_place_is_asked_of_every_footing_over_it`,
`a_place_up_a_stair_is_asked_where_it_would_stand_on_it`,
`a_place_under_a_deck_is_asked_where_the_walk_to_it_ends`,
`a_step_down_to_where_the_body_has_no_room_is_none`,
`a_slow_creature_ends_on_its_place_and_not_a_step_short`,
`a_step_that_rises_under_something_too_low_is_none`, `past_the_first_few_dozen_none_looks`,
`a_look_weighs_only_the_first_few_dozen_that_came_after_it`,
`only_a_doorway_it_has_lined_up_on_holds_it`, `a_mob_that_is_held_makes_no_room`,
`making_room_leaves_what_holds_a_mob_alone`,
`a_tick_asks_no_more_of_the_walking_rule_than_a_tick_may`,
`a_look_asks_no_more_of_the_walking_rule_than_a_look_may`,
`random_rings_never_break_the_rules_of_making_room`, `a_pack_on_one_target_stands_round_it`

### C8. A creature helps its own kind, case by case, and helping is no more than noticing
Some creatures come to the help of their own kind and others do not, creature by creature (the
user, 2026-12-28: humanoids and intelligent creatures do, undead and animals typically do not,
and all of it within a range). Each has an `assist` range in its table or none
(`zone_camps.toml`, `zone_roam.toml`), and one with none helps nobody. Today the Gnoll Raider,
the Gnoll Brute, Greth and the Bandit Scout help their own faction from 15 m; nothing undead and
no animal does. One that helps, standing idle, takes up the fight of a creature of its own
faction (`entity/assist.rs`). It is never a way to get at a creature for free, to make somebody
answer for what they did not do, or to make the server work for nothing:

- **Who:** a creature with a range that stands idle. Not one on its way home (it evades and
  heals first), asleep or stunned, and not somebody's pet. A GM's dev spawn carries its camp's
  range.
- **Which fight:** that of a creature of its own faction, within the range, that is after
  somebody (chasing or striking) and does not evade. One that is held from its target and
  evades (rule C5) is in no fight to take up: nobody runs to the foot of a rock because one of
  its kind stands there helpless, so a fight that cannot be won does not go round a camp, each
  one coming as the last gives up. The same holds for one on its way round a wall or to a
  door toward somebody it will get to: held on that way, it is no fight to its kind until it
  has come clear and struck.
- **What it must see:** the one in the fight, or the one that fight is with, as the doors stand.
  A wall between it and both, and it has noticed nothing.
- **Against whom:** somebody a mob may notice (alive, in the world, not hidden by a Hide or a
  feigned death, not out of reach in a seat or in flight), inside nine tenths of the helper's
  OWN leash. Nobody a mob's own scan passes over is found through a fight. (Somebody in plain
  sight is, from further off than the helper sees by itself: that is the rule.) And a body at
  the leash's edge does not send a camp out and home with every step.
- **Helping is noticing:** it takes that body as its target, exactly as its own scan would, and
  writes no hate. Whoever a camp merely came for is on a helper's mind only while it is after
  them: once somebody else has drawn it off they are not hunted (no vehicle is refused them)
  and answer for its death in nothing. Nothing of what judges whether the helper can get to
  its target (rule C5) is written, and all that is read of it is whether the creature in the
  fight evades. So a helper at a perch, a door or the water is held, evades and gives up as
  any mob does: open to blows on its run and for one second where it is held, and to none
  after that until it has been home.
- **What it may cost a tick is bounded:** a creature weighs the four nearest fights of its kind
  and asks two sights for each at the most; a tick asks 128 sights and measures 4,096 fights
  against those that ask. That is more than every creature the zone itself spawns could ask at
  once, so none of them ever waits. In a crowd a GM spawned, those looked at last can wait for
  as long as the crowd stands as it does.
- **A table that would misbehave is refused:** a range that is none (0, less, not a number, over
  40 m), a range on a creature of no faction, and any key or table the reader does not know,
  in either file, stop the boot (the roam table is read at boot whether or not the animals are
  let out). A misspelt `assist` is never a creature that quietly helps nobody.

A wolf pack has its own reach: a pack helps its own pack from 30 m, whatever stands between
(`roam::pack_fight_to_join`). What joining means is the same: a target and no hate
(`Entity::help_kin`). It left a token of hate until 2026-12-30.

Why: nothing but a wolf pack ever joined a fight it was not struck in, so a camp was fought one
creature at a time whatever stood beside it. The first build of this rule gave a helper a
pack's token of hate and counted every creature with a target as a fight; eight read-only
agents read it before it was kept (2026-12-28). A passer-by a camp had come for stayed on a
helper's list after somebody else drew it off (hunted, so refused every vehicle, and paying in
standing for a kill they had no part in), and a creature held below a rock went on recruiting
its neighbours, who came, were held, gave up, healed and came again. A second read of the
mended rule found no way to use it, and eleven places where a test or this record claimed
more than was held; each is mended.
Held by: `a_creature_helps_its_own_kind_within_its_range`,
`one_with_no_range_helps_nobody_and_another_kind_is_not_its_own`,
`it_must_see_the_one_in_the_fight_or_the_one_it_is_after`,
`through_an_open_door_it_sees_the_fight_and_through_a_shut_one_it_does_not`,
`the_one_it_is_after_must_be_noticeable_and_well_inside_its_leash`,
`only_a_creature_standing_idle_helps`, `a_fight_is_a_creature_of_a_faction_after_somebody`,
`a_creature_held_from_its_target_is_no_fight_to_take_up`,
`the_nearest_fight_is_the_one_it_takes_up_whatever_the_order`,
`a_creature_weighs_a_few_fights_and_a_tick_asks_only_so_many_sights`,
`a_tick_weighs_only_so_many_fights`, `the_zones_own_creatures_never_wait_for_a_tick`,
`one_that_came_to_help_is_a_fight_its_kind_takes_up`,
`one_that_helps_is_as_one_that_noticed_its_target_itself`,
`a_wanderers_home_is_where_its_fight_began_and_never_where_a_charm_ended`,
`gnolls_and_bandits_help_their_kind_and_the_dead_and_animals_do_not`,
`a_dev_spawn_helps_its_kind_as_its_camp_does`, `an_assist_that_is_no_range_is_a_fault`,
`a_key_that_is_misspelt_is_refused`, `a_table_that_would_misbehave_is_refused`,
`a_creature_helps_its_own_kind_and_no_other`,
`whoever_a_pack_came_for_answers_for_no_wolf_they_never_touched`,
`a_gms_spawned_gnolls_help_each_other_and_spawned_wolves_do_not`,
`a_gms_named_spawn_helps_its_kind_as_the_camps_does`,
`a_hidden_player_is_not_found_through_a_fight`,
`whoever_a_camp_came_for_answers_for_no_kill_they_had_no_part_in`,
`a_fight_with_a_pet_is_a_fight_its_kind_takes_up`

### C9. The route map is made of the feet's own steps, is a map of the ground it ships with, and places nobody
The route map (`world/routes.rs`, `data/routes.bin`; `docs/design/mob_navigation.md`, section 3.1)
says where a land creature's own feet walk: blocks of standing places, and the ways out of each.
A tool makes it from the zone a build compiles in (`make_routes`), and it is compiled in beside
that zone. What creatures do with it is C10. Three things hold:

- **It is made of the feet's own steps, and of nothing else.** A making begins on ground an
  animal may be put on, where a body put down there comes to rest and has room, and goes on by
  the clean steps of a creature's feet (`entity::feet_step`, every door open). Every place of a
  block steps to its neighbours in the block and back, and every step of every way out is one
  the feet take and ends in the block the way names. No place stands on a face, in swimming
  depth, in a solid, or under a top that a body there would be standing on. The feet go down a
  face and never up one: the making follows them down it by the lattice's eight steps, with no
  place on the face and no way out down it, and the ground they come off it onto is in the map.
  Nothing the feet come to so is missing, and nothing is in the map that they do not come to.
  (Ground that only a slanting walk across a face comes to, between two of those eight steps,
  is not in the map, and no walk over the map says so: a limit that is kept, with a test that
  states it.) The tool walks the whole map
  for all of that before it writes the file (`make::walk`: what is wrong in it, what it lacks,
  what it has too much of), and writes none with a fault; three tiles of the zone's own map are
  walked in every `cargo test`, and two are made again and held against the file.
- **It is a map of the ground it ships with, or it is not used.** The file carries a fingerprint
  each of the ground, of what stands on it, of its waters and of the rules it was made by (the
  numbers the making reads, each by name, and `file::MAKER`, raised by hand for a change to the
  making's code or to a number that list does not name). A world is handed the map only when all
  four are its own,
  and a ground given other obstacles or waters drops it. A file that is no map (cut short,
  altered, made to be read wrong) is refused whole: reading it never panics and takes no count
  in it on trust. The server boots either way and its boot line says which (`routes=none
  (...)`). The tests are stricter: they fail until the compiled file is a map of the compiled
  ground, so a change to the zone that forgets the tool does not ship.
- **It says where to aim, never where a body may be.** Nothing puts a body where the map says.
  A spot that is not three numbers, is off the plate, or is in the air is nowhere on the map,
  and the search for the nearest place looks no further than a few metres whatever it is asked.

Why: a map made by anything but the step rule is a second opinion about where a body fits, and a
stale one aims a creature at a wall that has moved. The first flood of the zone climbed the
crests between cliff faces into the mountains (15.6 million blocks). A bound read off the
ground's triangles kept it out, and was itself a second opinion: it refused a cliff the feet
walk down and crossed a ridge that is a cliff on both sides, and no check saw it, since every
check read the ground the same way. Mended to agree with the feet, it let the mountains back in
(590,570 blocks, inside a bound that took in 91% of the plate), and the tool's own walk refused
to write that map. The
bound went, and the making goes down cliffs with the feet themselves. The walks over a made map
grew the same way: the first asked only whether what the map held was so, never whether it held
all there was, nor whether a creature could come to all it held (the reviews of 2026-12-29).
Held by: `the_lattice_is_laid_off_round_numbers_and_back`,
`a_floor_of_a_point_is_a_top_that_holds_it_or_ends_a_hair_from_it`,
`feet_on_a_top_are_on_a_floor_whatever_lies_a_centimetre_over_them`,
`a_hair_over_the_feet_is_not_added_to_a_hair`,
`two_treads_at_one_spot_are_two_floors`, `a_map_that_does_not_hold_together_is_refused`,
`a_lattice_point_lies_in_one_tile`, `a_spot_off_the_plate_is_nowhere_on_the_map`,
`the_nearest_place_is_found_up_a_hillside`, `near_looks_no_further_than_it_says`,
`near_finds_no_place_far_over_or_under_the_body`, `near_looks_in_every_tile_its_reach_touches`,
`near_lays_its_box_in_each_tiles_own_numbers_wherever_the_tile_lies`,
`near_answers_as_a_search_of_every_place_does`, `an_open_plate_is_one_block_a_tile`,
`a_wall_parts_the_blocks_and_a_gap_in_it_joins_them`,
`a_deck_reached_from_the_next_tile_is_flooded_from_there`,
`a_doorway_is_blocks_of_its_own_that_name_the_door`,
`a_leaf_wider_than_the_making_looks_for_is_found_by_the_walk`, `nothing_stands_on_a_face`,
`the_map_is_kept_to_ground_a_walk_comes_to`, `a_walk_down_a_face_is_handed_on_to_the_next_tile`,
`ground_only_a_built_way_leads_to_is_in_the_map`,
`a_place_in_more_doorways_than_a_block_names_is_counted`,
`the_flood_does_not_climb_the_crest_between_two_faces`,
`a_spot_is_one_place_whatever_height_a_step_onto_it_ends_at`, `nothing_stands_in_swimming_depth`,
`water_no_walk_crosses_parts_the_map`, `a_ford_waded_between_deep_triangles_is_in_the_map`,
`a_ford_in_a_rapid_between_two_swum_corners_is_in_the_map`,
`a_place_by_a_waded_corner_every_edge_falls_away_from_is_in_the_map`,
`a_walk_leaves_a_face_only_downhill`, `a_ridge_that_is_a_face_on_both_sides_is_not_crossed`,
`the_ground_at_the_foot_of_a_face_beyond_a_pass_is_in_the_map`,
`a_map_without_the_ground_below_a_face_is_told_of`,
`the_walk_down_a_face_does_not_climb_the_crest_between_two`,
`the_walk_asks_every_place_what_the_making_asked`,
`a_corner_step_inside_a_block_is_asked_of_every_place`,
`a_doorstep_whose_edge_lies_on_a_lattice_line_is_stepped_onto`,
`the_ground_under_a_slab_a_step_high_is_no_place`, `a_roof_that_nothing_leads_up_to_is_told_of`,
`a_floor_is_asked_for_by_what_it_is_and_not_by_its_height`,
`ground_a_making_begins_from_and_the_map_lacks_is_told_of`, `a_deck_over_deep_water_is_walked`,
`the_walk_finds_what_is_wrong_with_a_map`, `every_step_of_a_way_out_is_walked`,
`a_block_is_cut_where_its_rows_stop_stepping_along_themselves`,
`steps_side_by_side_are_one_way_out_and_others_are_not`,
`the_walk_asks_the_step_forth_and_back_along_x_and_along_z`,
`a_tile_that_claims_more_floors_than_any_ground_has_is_told_of`,
`a_window_keeps_the_map_to_its_tiles`, `only_ground_an_animal_may_be_put_on_is_begun_from`,
`a_point_of_a_face_is_gone_down_once_in_its_own_tile`,
`a_tile_flooded_again_begins_from_all_it_was_ever_handed`,
`the_walk_goes_down_a_face_only_from_a_block_it_has_come_to`,
`a_ledge_part_of_the_way_down_is_come_to_and_gone_on_down_from`,
`ground_under_a_walked_deck_is_begun_from_all_the_same`,
`a_making_begins_where_a_body_put_down_comes_to_rest`, `a_tread_under_the_next_tread_is_no_place`,
`a_stair_whose_treads_end_on_lattice_lines_is_climbed_and_come_down`,
`a_step_in_a_jetty_over_deep_water_is_gone_over_both_ways`,
`a_body_under_the_ground_or_at_the_foot_of_a_high_kerb_is_nowhere_on_the_map`,
`the_walk_of_everything_asks_a_whole_map_what_a_windows_map_is_not_asked`,
`ground_only_a_slant_across_a_face_comes_to_is_not_in_the_map`,
`a_mat_a_centimetre_thick_does_not_cut_the_map_along_its_edge`,
`a_making_begins_only_where_a_body_put_down_has_room`, `what_a_making_lost_is_counted`,
`a_tile_flooded_again_goes_on_down_every_face_it_was_ever_handed`,
`a_map_reads_back_from_its_file_as_it_was_written`,
`a_file_that_is_no_map_is_refused_and_nothing_it_holds_is_taken_on_trust`,
`a_file_made_to_be_read_wrong_is_refused`, `a_way_that_leads_back_is_kept_once`,
`a_map_of_other_ground_is_refused`, `every_number_of_a_water_is_part_of_what_a_map_is_made_from`,
`a_ground_drops_its_map_when_what_is_on_it_changes`,
`the_compiled_map_is_a_map_of_the_compiled_ground`,
`a_world_on_the_compiled_ground_starts_with_its_map`,
`a_block_or_a_way_written_as_none_is_is_refused`,
`the_towns_rooms_are_in_the_map_and_joined_to_the_arrival_point`,
`the_map_is_walked_where_the_town_is_thickest`, `a_tile_made_again_is_the_tile_in_the_file`,
`nobody_zigzags_up_the_crest_between_two_faces`

### C10. A creature goes round by the route map where its own walk does not get it there, and is held all the way
A creature after somebody runs straight at them, follows a wall round, looks for a doorway: as it
always has. Where one of its steps is held and its own walk does not get it there
(`Entity::kept_from`), it asks the route map (C9) for a way and walks that
(`entity/route.rs`, `routes/search.rs`; `docs/design/mob_navigation.md`, section 4). Six things
hold:

- **On a route it is held, in C5's sense, in every tick.** What is left of its second of blows, and
  then none, from anybody, until it has come and swung, or its own walk gets it there and it has
  run free for its second. However freely it steps: a route is no run at anybody. Rooted, stunned or
  asleep in the middle of one it is as held as it was, whatever lies between them.
- **It does not give up while it gets on.** A metre less of the route before it is progress, as a
  metre nearer is on a straight run; eight seconds without one and it gives up on them. A new route
  to somebody who keeps moving is the same walk: neither its progress nor the pace it has in hand
  begins again.
- **It cannot be worn down by being led about.** When it has walked its routes for as long as one
  that is kept out takes to give up (`route::HEALS_AFTER`, eight seconds, in all, since something
  last let go of it) it is whole again where it walks: its wounds, the record of who gave them, and
  what burned on it are gone, as they are when it goes home; whom it hates it keeps. (A fence
  hopped to and fro was a rest for whoever hopped it and none for the creature, which before
  routes gave up, went home and healed.) Time spent stunned in the open, or going round a corner
  by itself, does not count.
- **Every step is its own.** A step of a route is one step of its feet (`search::take`), clean, with
  a shut door wall to it; a step they refuse is not taken, and with no door there to be opened it
  leaves the route. Nothing is ever put where a route says.
- **Doors and the leash are what they were.** A shut door is on no route of a creature that opens
  none; one that opens doors walks up to it, asks for it as at any door, and stands held till it
  opens. No route goes further from whoever it leads to than nine tenths of the creature's leash.
- **Nobody can make the server search.** A creature asks at most twice a second and never again for
  somebody who has not moved, where the answer was no; a tick answers at most four, the one that
  has waited longest first, within a fixed number of ways looked at. One that waits is held.
  Nothing a client sends reaches the map or the search.

With no map (a file that is not of the ground: `routes=none`) no creature asks, and a chase is what
it was. A pet and a creature on its way home ask for nothing yet.

Why: somebody behind a hedge, up a stair or indoors was out of reach of anything that had to go
round for more than a few metres, and stood out its eight seconds there. A route that could be
struck at on the way would have been the longest farm in the game.
Held by: `a_mob_comes_round_a_wall_by_its_route_and_is_held_all_the_way`,
`with_no_map_its_chase_is_what_it_was`, `round_a_tree_it_asks_nothing`,
`it_leaves_its_route_when_its_own_walk_gets_it_there`, `a_pet_asks_nothing`,
`one_that_opens_doors_has_a_door_on_its_route_opened`,
`it_follows_through_a_door_and_up_a_stair`, `at_a_door_that_does_not_open_it_gives_up`,
`one_that_opens_none_goes_by_an_open_door_only`, `a_tick_answers_a_few_and_the_rest_wait`,
`whoever_moves_off_the_routes_end_is_asked_after_again`,
`held_on_its_routes_as_long_as_it_takes_to_give_up_it_is_whole_again`,
`only_the_time_it_walks_its_routes_makes_it_whole`,
`rooted_on_its_route_it_is_held_whatever_is_between`, `a_way_shorter_than_that_heals_nothing`,
`a_new_route_does_not_begin_its_time_again`,
`whoever_shuffles_at_the_routes_end_is_not_asked_after_again`,
`a_metre_got_on_over_two_routes_is_a_metre`,
`a_door_opened_late_lets_it_in_at_its_own_pace`, `the_door_asked_for_is_the_one_before_its_feet`,
`what_it_saw_standing_on_its_route_does_not_keep_it_on_it`,
`a_corner_step_its_feet_refuse_it_takes_as_a_straight_one`,
`a_search_cut_short_by_the_ticks_share_waits_for_the_next`,
`over_open_ground_a_route_is_the_straight_way`,
`a_way_out_is_taken_where_the_whole_way_is_shortest`,
`a_route_is_the_same_whenever_it_is_asked`, `a_route_goes_round_a_wall_by_its_end`,
`a_wall_from_edge_to_edge_is_no_way`, `a_route_keeps_within_the_leash`,
`a_longer_way_within_the_leash_is_the_way`, `a_way_past_the_leash_by_its_height_is_no_way`,
`a_route_begins_where_a_step_of_its_feet_comes`, `a_step_to_another_floor_is_none`,
`a_shut_door_is_a_way_only_to_one_that_opens_doors`,
`a_body_against_a_wall_begins_on_the_place_beside_it`,
`somebody_on_a_perch_is_come_to_where_they_are_in_reach`, `up_a_cliff_or_down_one_is_no_way`,
`a_route_climbs_a_stair_and_comes_down_off_a_deck`, `a_search_stops_at_its_budget`,
`a_route_is_found_wherever_on_the_plate_its_tiles_lie`,
`a_route_is_found_wherever_the_map_has_a_way_and_is_walked`,
`routes_between_the_towns_rooms_are_walked_by_the_feet` (a creature's feet walk a route between
rooms of Coldrun, some thousands of them),
`random_ways_round_are_worth_one_second` (the way-round soak: creatures set on players who hop
fences, go up a stair and drop off a deck, walk under it, shut doors behind them, swim a pond and
jump off a ledge, on sixteen small grounds each with its own map; every tick held to C5 and to the
six things above; fuzz target `mob_way_round`),
`a_mob_that_can_walk_to_somebody_is_open_on_the_way_with_the_zones_map` (with the shipped map the
fights of the open country are what they were),
`a_creature_comes_round_a_long_fence_by_its_route`,
`a_gnoll_follows_into_a_house_up_its_stair_and_through_a_shut_door`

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
`check_obstacle_lockstep.gd`, `check_obstacle_rule.gd`, `check_vehicle_lockstep.gd`,
`check_vehicle_step.gd`, `check_deck_step.gd`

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
`the_compiled_minimum_is_above_the_last_build_without_doors`,
`the_compiled_minimum_turns_the_previous_build_away_at_login`, `check_constant_lockstep.gd`

### L5. A picture setting never shows one player what another cannot see
The graphics quality (Options, Graphics) changes how light and shade are worked out and nothing
about what is drawn: the mist is as thick, the grass as high, and everything is seen from as far off
at every level; and no place is black at one and plain at another. What hides things is the same on
every machine too: the mist's banks drift by the game's clock, and the season, which says when it
gets dark, is counted from the server's time and not from the computer's date.
Why: a setting costs nothing and nobody can see it from outside. If one level thinned the night's
mist or drew further, everybody would play at the one that shows an enemy first, against a camp and
in PvP alike. The first build of High did (2026-12-30): back alleys were black in it by day and open
ground nearly three times as bright by night, and only measuring showed it. (A modified client can
always draw less than ours; what it is told of at all is the server's.)
Held by: `probe_graphics_quality.gd`, `probe_nightfall.gd`, `probe_launcher.gd`; and by hand, since it
needs a graphics card, `tools/compare_quality.gd` after any change to the zone's light or the levels
