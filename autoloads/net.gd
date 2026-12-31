extends NetClient

# Net — single-owner network adapter wrapping the gdext_net `NetClient`.
#
# This script *extends* the GDExtension class directly so all the typed
# signals (`transport_connected`, `position`, ...) are available as-is.
# On top, this layer:
#
#   1. Starts the world session: from the login screen in process
#      (`start_with_token`), or, for the retired standalone launcher, from
#      its CLI args and world-token tempfile on `_ready`. Either way the
#      connect flow is transport handshake → app Connect → ConnectOk.
#   2. Tracks the high-level state machine and re-emits coarser signals
#      callers care about: `app_connected`, `app_disconnected`.
#   3. Pumps `poll(delta)` every frame while a connection exists.
#   4. Owns window-close (the X button is a hard self-kill; see
#      `_on_close_requested`).

enum State {
	DISCONNECTED,
	CONNECTING_TRANSPORT,  # renet handshake in flight
	CONNECTED_TRANSPORT,   # transport up, waiting for ConnectOk
	CONNECTED_APP,         # ready for gameplay intents
}

# Server kicks at HEARTBEAT_TIMEOUT (10 s) of app-layer silence. Beat at 4 s
# so a single dropped packet still leaves headroom — the system channel is
# reliable so loss is unlikely, but cheap insurance. Any other inbound app
# message (Move, etc.) also resets the server's idle timer, so once
# `send_movement` is wired into player.gd this becomes redundant but
# harmless.
const HEARTBEAT_INTERVAL_SEC := 4.0

# Coarse, high-level signals — most callers want these, not the raw
# transport-level ones from the GDExtension.
signal app_connected(player_id: int)
signal app_disconnected(reason: String)
signal world_position(id: int, pos: Vector3, vel: Vector3, yaw: float, sequence: int)
# Track 3 entity replication. `char_class` rather than `class` because the
# latter is reserved in GDScript.
signal world_entity_spawn(
	id: int,
	player_name: String,
	race: String,
	char_class: String,
	level: int,
	pos: Vector3,
	yaw: float)
signal world_entity_despawn(id: int)
# Track 4 resource bars — relayed from each peer's owning-client broadcast.
signal world_health_update(id: int, hp: float, max_hp: float)
signal world_mana_update(id: int, mp: float, max_mp: float)
signal world_stamina_update(id: int, stamina: float, maximum: float)
# Track 4 sub-task 2 cast lifecycle — relayed from the casting peer's
# broadcasts. `duration` is the time the receiver should run the bar for.
signal world_cast_start(caster: int, spell_name: String, duration: float)
signal world_cast_complete(caster: int, spell_name: String)
signal world_cast_fail(caster: int, reason: String)
# The server refused one of our active skills (client-authority audit item 6):
# the skill's name, so Skills drops the cooldown it started, and the reason.
signal world_skill_fail(skill_name: String, reason: String)
# Factions and alignment (2026-10-23): one of our standings as the server
# holds it (the number the faction's NPCs see and its con level, 0 Scowls to
# 8 Ally), on entering the world, after every change and after a GM set; and
# our alignment score, on entering and whenever it has moved a hundredth of a
# point or crossed a tier. Alignment FOLLOWS these; nothing on the client
# moves either.
signal world_faction_update(faction_id: String, name: String, standing: float, level: int)
signal world_alignment_update(score: float)
# Track 4 sub-task 3 buff snapshot — names/durations are parallel arrays.
signal world_buff_snapshot(
	target: int,
	names: PackedStringArray,
	durations: PackedFloat32Array)
# Track 4 sub-task 4 combat events — pure visualization fan-out; the
# target's HP isn't driven by these (sub-task 6 / Track 6 lifts authority).
signal world_hit(attacker: int, target: int, amount: int, crit: bool, dmg_type: int)
# PD_W0025 — a server-authoritative weapon proc landed (named "<proc_name> for
# <amount>"). Damage is already applied server-side; this drives the client's
# proc number + elemental flash + combat-log line.
signal world_proc_triggered(attacker: int, target: int, proc_name: String, amount: int, crit: bool, dmg_type: int)
# PD_W0028 — the trade window (docs/design/trade_window.md). Re-emitted from
# the gdext signals for TradeWindow to render. `slots`/`counts` are parallel
# arrays, TRADE_SLOTS long; an empty path is an empty window slot.
signal world_trade_opened(partner_id: int, partner_name: String)
signal world_trade_offer_update(mine: bool, item_paths: PackedStringArray, counts: PackedInt32Array, platinum: int, gold: int, silver: int, copper: int)
signal world_trade_accept_state(you: bool, them: bool)
signal world_trade_closed(committed: bool, reason: String)
signal world_miss(attacker: int, target: int)
signal world_evade(attacker: int, target: int)
# Track 4 sub-task 5 — peer's HP hit zero. Receiver plays death anim;
# respawn lands silently via the next ResourceUpdate.
signal world_entity_died(id: int)
# Track 5 sub-task 2 — server announces a server-spawned enemy. `id` is
# in the reserved enemy-id partition (>= 1_000_000_000) so the client
# can distinguish from player EntitySpawns by id alone.
signal world_enemy_spawn(
	id: int,
	mob_name: String,
	level: int,
	max_hp: float,
	hp: float,
	pos: Vector3,
	yaw: float)
# Track 11 — server-spawned player-owned pet landed in AOI. `id` is in
# the pet-id partition (>= 3_000_000_000) so the client can distinguish
# from enemy / bag / player ids alone. `owner` is the summoner's
# char_id (always in the player range, < ENEMY_ID_BASE).
signal world_pet_spawn(
	id: int,
	owner: int,
	pet_name: String,
	level: int,
	max_hp: float,
	hp: float,
	pos: Vector3,
	yaw: float)
# Track 13.2 — full inventory snapshot privately seeded on EnterWorld.
# Parallel arrays: locations[i] / slots[i] / item_paths[i] / counts[i]
# all describe the same entry. Empty arrays = empty inventory.
signal world_inventory_snapshot(
	locations: PackedStringArray,
	slots: PackedInt32Array,
	item_paths: PackedStringArray,
	counts: PackedInt32Array)
# Track 13.2 — single-slot mutation. `item_path == ""` means the slot
# is now empty; otherwise the slot now holds `(item_path, count)`.
signal world_inventory_delta(
	location: String,
	slot: int,
	item_path: String,
	count: int)
# Track 5 sub-task 2 — server-driven aggro replication. `target_id == 0`
# encodes "no target" (drop / leash); non-zero is the targeted entity's id.
signal world_entity_target(id: int, target_id: int)
# Inbound chat. `channel` is one of CHAT_CHANNEL_*. Routing to a chat
# line happens in `_on_chat_message`.
signal world_chat_message(speaker: String, channel: int, text: String, lang: String)
# Reply to a broadcast_inspect_player request. `slot_keys` and
# `item_paths` are parallel arrays — slot_keys[i] is the EquipSlot
# discriminant (0–8) holding item_paths[i]. Empty arrays = target
# offline or unknown. The inspect window subscribes to render.
signal world_inspect_result(
	target_char_id: int,
	target_name: String,
	slot_keys: PackedInt32Array,
	item_paths: PackedStringArray,
)

# Wire-side ChatChannel discriminants. Must mirror the int returned by
# `gdext_net::chat_channel_to_int`. Outbound `broadcast_chat` takes one
# of these.
const CHAT_CHANNEL_SAY     := 0
const CHAT_CHANNEL_OOC     := 1
const CHAT_CHANNEL_GROUP   := 2
const CHAT_CHANNEL_TELL    := 3
const CHAT_CHANNEL_GUILD   := 4
const CHAT_CHANNEL_RAID    := 5
const CHAT_CHANNEL_AUCTION := 6
const CHAT_CHANNEL_SYSTEM  := 7
const CHAT_CHANNEL_SHOUT   := 8
# Track 5 sub-task 4 — server-spawned loot bag landed in the AOI.
# `item_paths` and `item_counts` are parallel arrays of the bag's
# current contents. Re-fires (with shrinking arrays) every time the
# server processes a successful LootItem / LootAll — clients update
# the bag's view by reassignment, not diff application.
signal world_loot_bag_spawn(
	bag_id: int,
	pos: Vector3,
	item_paths: PackedStringArray,
	item_counts: PackedInt32Array,
	coin_platinum: int,
	coin_gold: int,
	coin_silver: int,
	coin_copper: int,
	creature_name: String)
# PD_W0019 — corpse / resurrection Slice 1. A player corpse spawned in AOI (on
# death or boot-loaded). RemoteCorpseManager renders a body + nameplate;
# `owner_id` is the dead player's char_id.
signal world_corpse_spawn(corpse_id: int, owner_id: int, owner_name: String, pos: Vector3)
# PD_W0020 — corpse / resurrection Slice 2. The owner-only contents of a corpse
# (items + coins), so RemoteCorpseManager can drive a loot window. Re-sent in full
# after each partial loot.
signal world_corpse_contents(
	corpse_id: int,
	item_paths: PackedStringArray,
	item_counts: PackedInt32Array,
	coin_platinum: int,
	coin_gold: int,
	coin_silver: int,
	coin_copper: int)
# PD_W0022 — corpse / resurrection Slice 3. A Cleric/Paladin offered to resurrect
# the local player's corpse; the HUD shows an accept/decline prompt.
signal world_resurrect_offer(corpse_id: int, caster_name: String, xp_percent: int)
# PD_W0022 — server-forced reposition (a resurrection summon). Net snaps the local
# player to `pos` and re-emits for any other listener.
signal world_teleport(pos: Vector3)
# The server's world clock: the hour in [0, 24), sent as we enter the world and
# about once a minute after. TimeOfDay follows it so every player shares a sky.
signal world_time_of_day(hour: float)
# PD_W0028: the entity just spawned as `new_id` is the creature that was
# `old_id` (a charm landing or ending). Emitted after its spawn signal, so the
# new node exists. Targeting uses it to keep the target across the change.
signal world_entity_replaced(old_id: int, new_id: int)
# The hunger window: the local player's food and water counters in seconds of
# fullness, the cap, and the drain per real second right now (0 while dead).
# Owner-only on the server; the HUD's hunger panel draws it.
signal world_hunger(hunger_secs: float, thirst_secs: float, cap_secs: float, drain_per_sec: float)
# PD_W0033 — the air the local player has left, of what its Swimming skill
# gives it, in seconds: on entering the world, about twice a second while it
# is not full, and when it fills or runs out. The server keeps the air and
# deals the drowning; the breath bar (scripts/hud_breath_bar.gd) only draws it.
signal world_breath(air_secs: float, full_secs: float)
# PD_W0033 — the utility skills' scores (Swimming), parallel arrays, right
# after the skill snapshot on entering the world. UtilitySkills listens.
signal world_utility_skill_snapshot(keys: PackedStringArray, scores: PackedInt32Array)
# The memorized spell bar as the server holds it (index = gem, "" = empty);
# `seeded` false means the server holds none yet and SpellBar offers its own
# once. Client-authority audit fix 5: the server's bar decides what may be cast.
signal world_spell_gems(gems: PackedStringArray, seeded: bool)
# A food or drink was right-clicked in a bag or the inventory (the hand-eat
# is on its way to the server). The hunger panel flashes a full bar, since
# the server will refuse with EQ's "you would explode" line.
signal hand_eat_requested(is_food: bool, is_drink: bool)
# A player you can see began a jump (never your own): the server's one-shot
# for the rising edge of their Move's `jumping` flag. RemotePlayerManager
# plays a hop on that body; nothing about position rides on it.
signal world_player_jumped(id: int)
# The pose relay (PD_W0033): what a player you can see is doing, as the server
# works it out ("standing", "crouching", "sitting", "lying", "swimming",
# "flying"), on a change and right after the spawn that shows them to you.
# Never your own. RemotePlayerManager hands it to that body.
signal world_player_pose(id: int, pose: String)
# The doors (PD_W0035): one opened or shut, and, on entering the world, the
# whole word on them all. `open_doors` holds the ones standing open as the
# server last said (door number -> true), since that word arrives before the
# zone is built; ZoneDoors reads it and swings the leaves.
signal world_door_state(door: int, open: bool)
signal world_door_states
var open_doors: Dictionary = {}

# Vehicles (PD_W0036, docs/design/vehicles.md): things with seats that carry
# players. A vehicle came into view (it leaves by `world_entity_despawn`);
# `kind` is a row of data/vehicle_definitions.gd, `owner` the player whose
# deed summoned it. Before the spawn of anyone aboard it.
signal world_vehicle_spawn(id: int, kind: String, owner: int, pos: Vector3, yaw: float)
# Where a vehicle is: every tick while someone is at its helm, a keepalive
# while it is parked. `sequence` rises with each step the server takes with
# it; `driver_ack` is the sequence of the driver's last Move taken into this
# position (the helm's own prediction is held to it).
signal world_vehicle_position(id: int, pos: Vector3, yaw: float, sequence: int, driver_ack: int)
# Which vehicle and seat a player is in (seat 0 is the helm); `vehicle` is 0
# when they are on foot again. For this character too. Aboard, a player has
# no position of their own: they are where their seat is, or, for the seat
# VehicleDefinitions.ON_DECK, on their feet on its deck at `deck_pos` facing
# `deck_yaw`, both in the vehicle's own frame.
signal world_player_aboard(id: int, vehicle: int, seat: int, deck_pos: Vector3, deck_yaw: float)
# Where a player on a vehicle's deck is, in the vehicle's frame. For this
# character every tick, `sequence` the last Move the server took into it; for
# anyone else when it changes, `sequence` rising.
signal world_passenger_position(id: int, vehicle: int, deck_pos: Vector3, deck_yaw: float, sequence: int)
# Track 5 sub-task 4 — private confirmation that the local player's
# LootItem / LootAll intent landed. Carries one stack the looter just
# claimed; the GDScript handler loads `item_path` → ItemData and adds
# to Inventory.
signal world_loot_granted(item_path: String, count: int)
# PD_W0014 — a loot attempt was refused (not the owning group, or not
# your Round Robin turn). RemoteLootBagManager logs the reason.
signal world_loot_rejected(reason: String)
# PD_W0014 — a private one-line group notice (e.g. a group-mate toggled
# /autosplit). GroupManager logs the text to the combat log.
signal world_group_notice(text: String)
# PD_W0018 — private xp update (kill / quest credit, or a death loss with a
# negative amount). The server owns xp + leveling now; the receive-side handler
# mirrors the authoritative `current` / `to_next` onto PlayerStats and does not
# level up locally (a level change arrives via the inherited `level_up` signal).
signal world_xp_gained(amount: int, current: int, to_next: int)

# Track 14 follow-up — server-authoritative coin balance update.
# Vendor BuyItem / SellItem (and any future coin-mutating flow)
# fans this. Carries the four-tier wallet; PlayerStats overwrites its
# stacks and emits its own `coins_changed` so existing UI stays wired.
signal world_coins_update(platinum: int, gold: int, silver: int, copper: int)
# PD_W0015 — Banker, slice 1. The player's bank balance (four tiers) and a
# rejected bank action. BankerManager caches the snapshot; BankWindow logs the reject.
signal world_bank_snapshot(platinum: int, gold: int, silver: int, copper: int)
signal world_bank_rejected(reason: String)
# PD_W0016 — Banker, slice 2. Full contents of one item vault (shared = false is
# the 10-slot personal vault, true is the 2-slot account-shared vault). Parallel
# arrays of (slot, item_path, count) for filled slots. BankerManager caches it.
# PD_W0032: the bag_* arrays are what the bags banked in the vault hold,
# parallel (vault slot of the bag, inner slot, item_path, count).
signal world_bank_item_snapshot(shared: bool, slots: PackedInt32Array, item_paths: PackedStringArray, counts: PackedInt32Array,
	bag_slots: PackedInt32Array, bag_inner_slots: PackedInt32Array, bag_item_paths: PackedStringArray, bag_counts: PackedInt32Array)
# PD_W0017 — Camp, slice B. The server's /camp countdown state: active = true with
# remaining_secs on start, active = false (0) on cancel. The HUD drives a countdown
# label from this. Completion logs the player out (a disconnect), not an update here.
signal world_camp_update(remaining_secs: int, active: bool)
# Track 6 sub-task 5 — group state from the server.
# group_invited: someone is asking us to join their group.
# group_roster: the group we belong to has a new membership snapshot, also
# re-sent when a member's level changes (empty member arrays = the group
# dissolved or we were kicked). Levels and classes (full names) are parallel
# to the ids since PD_W0031.
signal world_group_invited(from_id: int, from_name: String)
signal world_group_roster(group_id: int, leader_id: int, member_ids: PackedInt64Array, member_names: PackedStringArray, loot_mode: int, member_levels: PackedInt32Array, member_classes: PackedStringArray)
# damage_shield_trigger: a player's Thorns / Spellshield reflected
# damage back at an attacker. defender = the player whose shield fired.
signal world_damage_shield_trigger(defender: int, attacker: int, amount: int, shield_name: String)

# Track 18.1 — passive skill leveling moved to the server. Skill
# tracker autoloads (WeaponSkills, ArmorSkills, CastingSkills) listen
# for these signals to refresh their `_skills` caches and emit
# `skill_advanced` so the character window repaints. `kind` is 0
# (weapon), 1 (armor), or 2 (casting), matching protocol::world::SkillKind.
signal world_skill_progress_update(kind: int, key: String, new_score: int)
signal world_skill_progress_snapshot(
	weapon_keys: PackedStringArray, weapon_scores: PackedInt32Array,
	armor_keys: PackedStringArray, armor_scores: PackedInt32Array,
	casting_keys: PackedStringArray, casting_scores: PackedInt32Array)

var _state: State = State.DISCONNECTED
var _session_token_bytes := PackedByteArray()
var _char_id: int = -1
var _client_version := ""
var _player_id: int = -1
# Set when the server kicks us with a reason (e.g. duplicate login). The kick is
# immediately followed by a transport drop, and our own disconnect_now() re-enters
# _on_transport_disconnected; without this, that generic transport reason would
# clobber the meaningful kick reason. Cleared when a fresh transport connects.
var _kick_reason: String = ""
# When the last kick said a relogin would be accepted (Time.get_ticks_msec()),
# or 0 when it said nothing: the duplicate-login refusal while the old body
# lingers linkdead carries the seconds. Display only; the server decides.
var _kick_retry_at_msec: int = 0
# The DLL's kick_retry_after arrives just before its `kicked`; it is held here
# and taken (or, when absent, the time cleared) by that kick, so a time from an
# earlier kick can never show on a later one that named none.
var _pending_kick_retry_secs: int = -1
var _move_sequence: int = 0
var _heartbeat_timer: Timer = null

# Server-authoritative identity, delivered in ConnectOk. The lobby reads
# these in _on_app_connected to call PlayerStats.apply_character before
# entering world.tscn — without it the local character spawns classless
# with default base stats.
var _own_name := ""
var _own_race := ""
var _own_class := ""
var _own_level: int = 1
# Phase 2 — GM flag from the auth LoginOk, stashed here (an autoload) so it
# survives the login -> lobby -> world scene changes. Used ONLY to decide
# whether to show the dev Test Panel; it is not a permission. The server gates
# every dev command on the is_gm bit inside the signed world token, so a client
# that lies to itself here still gets nothing server-side.
var _is_gm := false

func _ready() -> void:
	# Hook GDExtension signals — populated from the renet poll loop.
	transport_connected.connect(_on_transport_connected)
	transport_disconnected.connect(_on_transport_disconnected)
	connect_ok.connect(_on_connect_ok)
	kicked.connect(_on_kicked)
	position.connect(_on_position)
	entity_spawn.connect(_on_entity_spawn)
	entity_despawn.connect(_on_entity_despawn)
	health_update.connect(_on_health_update)
	mana_update.connect(_on_mana_update)
	stamina_update.connect(_on_stamina_update)
	cast_start.connect(_on_cast_start)
	cast_complete.connect(_on_cast_complete)
	cast_fail.connect(_on_cast_fail)
	buff_snapshot.connect(_on_buff_snapshot)
	hit.connect(_on_hit)
	proc_triggered.connect(_on_proc_triggered)
	trade_opened.connect(_on_trade_opened)
	trade_offer_update.connect(_on_trade_offer_update)
	trade_accept_state.connect(_on_trade_accept_state)
	trade_closed.connect(_on_trade_closed)
	miss.connect(_on_miss)
	evade.connect(_on_evade)
	entity_died.connect(_on_entity_died)
	enemy_spawn.connect(_on_enemy_spawn)
	entity_target.connect(_on_entity_target)
	pet_spawn.connect(_on_pet_spawn)
	inventory_snapshot.connect(_on_inventory_snapshot)
	inventory_delta.connect(_on_inventory_delta)
	loot_bag_spawn.connect(_on_loot_bag_spawn)
	corpse_spawn.connect(_on_corpse_spawn)
	corpse_contents.connect(_on_corpse_contents)
	resurrect_offer.connect(_on_resurrect_offer)
	teleport.connect(_on_teleport)
	# Connected by NAME, unlike its neighbours: a bare `time_of_day` is a parse
	# error against a wire layer built before the signal existed, and a parse
	# error here takes the whole Net autoload down. The DLL is hand-copied into
	# builds/, so a stale one is a real possibility; this way it costs the
	# shared sky and says so, instead of costing the client.
	# The kick's relogin time, by name: an older DLL has no such signal and
	# costs only the lobby's countdown (the reason still says "about Ns").
	if has_signal("kick_retry_after"):
		connect("kick_retry_after", _on_kick_retry_after)
	if has_signal("time_of_day"):
		connect("time_of_day", _on_time_of_day)
	else:
		DebugLog.error("Net: gdext_net.dll predates the world clock (no time_of_day signal). "
			+ "The sky will run on a local clock; rebuild the DLL with addons/gdext_net/build.ps1.")
	# By name for the same reason. A DLL built before this signal still
	# connects (the protocol id comes from the server's connect token; only
	# the auth min_client_version refuses a client) and still decodes the
	# spawns, so it costs only the charm re-target.
	if has_signal("entity_replaced"):
		connect("entity_replaced", _on_entity_replaced)
	else:
		DebugLog.error("Net: gdext_net.dll predates entity_replaced. A charm will drop "
			+ "your target; rebuild the DLL with addons/gdext_net/build.ps1.")
	# By name as well: an older DLL costs the breath bar and the Swimming
	# skill's display, not the client (tools/check_wire_layer.gd says so).
	if has_signal("breath_update") and has_signal("utility_skill_snapshot"):
		connect("breath_update", _on_breath_update)
		connect("utility_skill_snapshot", _on_utility_skill_snapshot)
	else:
		DebugLog.error("Net: gdext_net.dll predates air and the Swimming skill (no "
			+ "breath_update signal); rebuild the DLL with addons/gdext_net/build.ps1.")
	# By name as well: an older DLL costs the hunger window, not the client.
	if has_signal("hunger_update"):
		connect("hunger_update", _on_hunger_update)
	else:
		DebugLog.error("Net: gdext_net.dll predates the hunger window (no hunger_update "
			+ "signal); rebuild the DLL with addons/gdext_net/build.ps1.")
	# By name as well: an older DLL costs the remote hop, not the client.
	if has_signal("player_jumped"):
		connect("player_jumped", _on_player_jumped)
	else:
		DebugLog.error("Net: gdext_net.dll predates the jump relay (no player_jumped "
			+ "signal); other players' jumps will read as slides. Rebuild the DLL with "
			+ "addons/gdext_net/build.ps1.")
	# By name as well: an older DLL costs other players' poses, not the client.
	if has_signal("player_pose"):
		connect("player_pose", _on_player_pose)
	else:
		DebugLog.error("Net: gdext_net.dll predates the pose relay (no player_pose "
			+ "signal); other players will look standing whatever they do. Rebuild the "
			+ "DLL with addons/gdext_net/build.ps1.")
	# By name as well: an older DLL costs the doors (every one stays shut on
	# screen and cannot be worked), not the client.
	if has_signal("door_state") and has_signal("door_states"):
		connect("door_state", _on_door_state)
		connect("door_states", _on_door_states)
	else:
		DebugLog.error("Net: gdext_net.dll predates doors (no door_state signal); "
			+ "rebuild the DLL with addons/gdext_net/build.ps1.")
	# By name as well: an older DLL costs the vehicles, not the client.
	if has_signal("vehicle_spawn") and has_signal("vehicle_position") and has_signal("player_aboard"):
		connect("vehicle_spawn", _on_vehicle_spawn)
		connect("vehicle_position", _on_vehicle_position)
		connect("player_aboard", _on_player_aboard)
	else:
		DebugLog.error("Net: gdext_net.dll predates vehicles (no vehicle_spawn signal); "
			+ "nothing can be boarded. Rebuild the DLL with addons/gdext_net/build.ps1.")
	if has_signal("passenger_position"):
		connect("passenger_position", _on_passenger_position)
	else:
		DebugLog.error("Net: gdext_net.dll predates decks (no passenger_position signal); "
			+ "nobody will be seen to walk on one. Rebuild the DLL with addons/gdext_net/build.ps1.")
	# By name as well: an older DLL costs the server-held spell bar, not the
	# client (the bar then stays this machine's, and the server refuses casts
	# of spells it never saw memorized).
	if has_signal("spell_gems"):
		connect("spell_gems", _on_spell_gems)
	else:
		DebugLog.error("Net: gdext_net.dll predates the server-held spell bar (no spell_gems "
			+ "signal); rebuild the DLL with addons/gdext_net/build.ps1.")
	# By name as well: an older DLL costs active skills online (Skills refuses
	# them with a line when the send is missing), not the client.
	if has_signal("skill_fail"):
		connect("skill_fail", _on_skill_fail)
	else:
		DebugLog.error("Net: gdext_net.dll predates server-side active skills (no skill_fail "
			+ "signal); rebuild the DLL with addons/gdext_net/build.ps1.")
	# By name as well: an older DLL costs factions and the server's alignment
	# on screen (the standings and the score never arrive), not the client.
	if has_signal("faction_update"):
		connect("faction_update", _on_faction_update)
	else:
		DebugLog.error("Net: gdext_net.dll predates factions (no faction_update "
			+ "signal); rebuild the DLL with addons/gdext_net/build.ps1.")
	if has_signal("alignment_update"):
		connect("alignment_update", _on_alignment_update)
	else:
		DebugLog.error("Net: gdext_net.dll predates server alignment (no alignment_update "
			+ "signal); rebuild the DLL with addons/gdext_net/build.ps1.")
	loot_granted.connect(_on_loot_granted)
	loot_rejected.connect(_on_loot_rejected)
	group_notice.connect(_on_group_notice)
	xp_gained.connect(_on_xp_gained)
	quest_snapshot.connect(_on_quest_snapshot)
	quest_progress.connect(_on_quest_progress)
	quest_rejected.connect(_on_quest_rejected)
	quest_completed.connect(_on_quest_completed)
	level_up.connect(_on_level_up)
	coins_update.connect(_on_coins_update)
	bank_snapshot.connect(_on_bank_snapshot)
	bank_rejected.connect(_on_bank_rejected)
	bank_item_snapshot.connect(_on_bank_item_snapshot)
	camp_update.connect(_on_camp_update)
	group_invited.connect(_on_group_invited)
	group_roster.connect(_on_group_roster)
	damage_shield_trigger.connect(_on_damage_shield_trigger)
	skill_progress_update.connect(_on_skill_progress_update)
	skill_progress_snapshot.connect(_on_skill_progress_snapshot)
	chat_message.connect(_on_chat_message)
	inspect_result.connect(_on_inspect_result)

	_heartbeat_timer = Timer.new()
	_heartbeat_timer.wait_time = HEARTBEAT_INTERVAL_SEC
	_heartbeat_timer.one_shot = false
	_heartbeat_timer.autostart = false
	_heartbeat_timer.timeout.connect(_on_heartbeat_tick)
	add_child(_heartbeat_timer)

	# Net owns window-close. In Godot 4 the close request is delivered to the
	# root Window's `close_requested` signal; autoloads do NOT receive
	# NOTIFICATION_WM_CLOSE_REQUEST via _notification (that path is for Window
	# nodes only and does not propagate to scene-tree children).
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(_on_close_requested)

	var args: Variant = CliArgs.parse()
	if args == null:
		# No legacy launcher handoff: the login screen starts the session.
		return
	var ok := _start_from_args(args as Dictionary)
	if not ok:
		push_warning("Net: launcher handoff failed; staying disconnected")

func _process(delta: float) -> void:
	if _state == State.DISCONNECTED:
		return
	poll(delta)

# ─── Public API ─────────────────────────────────────────────────────

# The window X button simulates a HARD client crash so we can exercise the
# server's linkdead path: the body lingers in-world ~30 s (vulnerable,
# killable), a same-account relogin is refused meanwhile, then it reaps. See
# docs/design/camp_and_linkdead.md.
#
# So we deliberately do NOT call leave_session() here. Sending the app-layer
# Disconnect would make the server reap immediately (a CLEAN logout); that is
# exactly what "Quit Game" in the Options screen is for, and it stays the way
# to leave cleanly. Killing our own process is the in-app equivalent of ending
# the task in Task Manager, and it kills only THIS instance's PID, so a second
# client on the same machine keeps running.
func _on_close_requested() -> void:
	OS.kill(OS.get_process_id())

# True once a world session has been started in this process (it stays true
# after a drop: the character id is kept). The login screen reads it to hand a
# session the retired standalone launcher started straight to the lobby.
func has_world_session() -> bool:
	return _state != State.DISCONNECTED or _char_id >= 0

func is_app_ready() -> bool:
	return _state == State.CONNECTED_APP

func get_player_id() -> int:
	return _player_id

# Round trip to the world server in milliseconds, from the wire layer's own
# ack timing (renet's smoothed estimate of the UDP path play runs on), or
# -1.0 when the DLL predates the getter. Called by NAME for the reason the
# time_of_day signal is connected by name: a bare `rtt_ms()` against an
# older DLL is a parse error that takes the whole autoload down, and the
# DLL is hand-copied into builds/.
func get_rtt_ms() -> float:
	if not has_method("rtt_ms"):
		return -1.0
	return float(call("rtt_ms"))

# Renet's packet-loss estimate for the world connection, 0.0 to 1.0, or
# -1.0 when the DLL predates the getter.
func get_packet_loss() -> float:
	if not has_method("packet_loss"):
		return -1.0
	return float(call("packet_loss"))

# Server-authoritative identity from ConnectOk. Empty strings / 0 until the
# handshake completes; lobby's _on_app_connected uses these to drive
# PlayerStats.apply_character.
func get_own_name() -> String:
	return _own_name

func get_own_race() -> String:
	return _own_race

func get_own_class() -> String:
	return _own_class

func get_own_level() -> int:
	return _own_level

# Set by the login screen from LoginOk. Display-gating only (see `_is_gm`).
func set_is_gm(v: bool) -> void:
	_is_gm = v

func is_gm() -> bool:
	return _is_gm

# Send a Move intent. Server clamps the direction to unit length. Sequence
# is auto-incremented; out-of-order packets are dropped server-side. `yaw` is
# the body's facing (PD_W0029), which the server relays to peers as sent.
# `crouching` (PD_W0033) is read by the server into the pose other players
# are told (the pose relay) and into nothing else.
# `frame` (PD_W0036) is what this body stands on: the ground, a seat, or a
# deck, whose Moves are in the vehicle's own frame, facing and all. One made
# for another place than the server has the body in asks for nothing.
# Returns the Move's sequence number (the one the server echoes on the Position
# it fans for it), or -1 when nothing was sent. A GM in flight keys its
# prediction by it (scripts/fly_reconciler.gd).
const FRAME_WORLD := 0
const FRAME_SEAT := 1
const FRAME_DECK := 2

func send_movement(direction: Vector3, jumping: bool = false, yaw: float = 0.0,
		crouching: bool = false, frame: int = FRAME_WORLD) -> int:
	if _state != State.CONNECTED_APP:
		return -1
	_move_sequence += 1
	send_move(_move_sequence, direction, jumping, yaw, crouching, frame)
	move_sent.emit(_move_sequence, direction, jumping, yaw, crouching, frame)
	return _move_sequence

# A Move left for the server, as the wire was told it: what the headless probes
# read (`vehicle_request_sent` below is the same idea).
signal move_sent(sequence: int, direction: Vector3, jumping: bool, yaw: float, crouching: bool, frame: int)

# Track 6: Sit / Stand intents — server uses them to scale regen rates
# server-side. Movement auto-stands on either side, so a dropped Stand
# self-heals; the explicit intent just speeds the transition. Gated like
# every other send wrapper so nothing goes out before ConnectOk.
func broadcast_sit() -> void:
	if _state != State.CONNECTED_APP:
		return
	send_sit()

func broadcast_stand() -> void:
	if _state != State.CONNECTED_APP:
		return
	send_stand()

# PD_W0017 — Camp, slice B. Begin / abort a voluntary /camp. The server gates on
# sit state and runs the countdown; the HUD mirrors it via world_camp_update.
func broadcast_camp() -> void:
	if _state != State.CONNECTED_APP:
		return
	send_camp()

func broadcast_cancel_camp() -> void:
	if _state != State.CONNECTED_APP:
		return
	send_cancel_camp()

# Track 4 sub-task 2: cast broadcast wrappers. Gated like every other send
# so the login and lobby phases stay quiet on the wire.
func broadcast_cast_start(spell_name: String, duration: float) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_cast_start_broadcast(spell_name, duration)

func broadcast_cast_complete(spell_name: String) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_cast_complete_broadcast(spell_name)

func broadcast_cast_fail(reason: String) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_cast_fail_broadcast(reason)

# Track 4 sub-task 4 combat broadcasts.
func broadcast_hit(target: int, amount: int, crit: bool, dmg_type: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_hit_broadcast(target, amount, crit, dmg_type)

# Track 6 sub-task 2 — player → server attack intent. Server runs the
# damage formula against its own copy of attacker stats + the equipped
# weapon (looked up by path in its items table) + main/offhand flag.
# weapon_path is the .tres resource path ("" for bare-handed). Server
# fans Hit + HealthUpdate + (on kill) EntityDied to in_world peers.
func broadcast_attack(target_id: int, weapon_path: String, is_offhand: bool, dmg_type: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_attack(target_id, weapon_path, is_offhand, dmg_type)

# Track 22.H — peer target broadcast. Combat.set_target calls this
# whenever the local player retargets so the server can fan an
# EntityTarget to in-world peers. target_id == 0 (or negative) =
# no target (encoded as None on the wire).
func broadcast_set_target(target_id: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_set_target(target_id)

# Personal chat channels (Say / Shout / Ooc / Tell). `target_name` is the
# `/tell` recipient; pass "" for the other channels. Server fans
# `ChatMessage` to recipients (AOI peers for Say, every in-world peer for
# Shout/Ooc, the single target for Tell). The sender's own echo is added
# locally by the chat commands (`hud_chat_commands.gd`), not via the server.
func broadcast_chat(channel: int, text: String, target_name: String = "") -> void:
	if _state != State.CONNECTED_APP:
		return
	send_chat(channel, text, target_name)

# Request the equipped-items snapshot for another player by char_id.
# Server fans the reply privately as `world_inspect_result`.
func broadcast_inspect_player(target_char_id: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_inspect_player(target_char_id)

# Track 5 sub-task 4 — player → server loot pickup intents. Server
# validates pickup range + slot bounds, transfers the stack with a
# private LootGranted, and re-broadcasts the bag (or despawns it when
# empty).
func broadcast_loot_item(bag_id: int, slot: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_loot_item(bag_id, slot)

func broadcast_loot_all(bag_id: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_loot_all(bag_id)

func broadcast_miss(target: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_miss_broadcast(target)

func broadcast_evade(target: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_evade_broadcast(target)

# PD_W0018 — raw XP grant. DEV-ONLY server-side as of PD_W0023 (needs
# PD_DEV_CMDS, like Full Heal): kept for the Test Panel leveling buttons.
# Real quest turn-ins go through complete_quest below.
func grant_quest_xp(amount: int) -> bool:
	if _state != State.CONNECTED_APP:
		return false
	return send_grant_quest_xp(amount)

# PD_W0023 — quest turn-in by id. The server looks the id up in its own quest
# table, computes the XP itself (the client can no longer name an amount),
# records the completion (a quest pays once per character, ever), and replies
# with XpGained / LevelUp. As of PD_W0024 the server also requires every
# objective it counted to be met, and answers QuestCompleted (success) or
# QuestRejected (visible reason). Returns whether it was sent.
func complete_quest(quest_id: String) -> bool:
	if _state != State.CONNECTED_APP:
		return false
	return send_complete_quest(quest_id)

# PD_W0024 — accept a quest so the server starts counting its objectives.
# Fired alongside the optimistic local QuestManager.add_quest; a
# quest_rejected reply rolls the add back.
func accept_quest(quest_id: String) -> bool:
	if _state != State.CONNECTED_APP:
		return false
	return send_accept_quest(quest_id)

# PD_W0024 — drop an active quest server-side (progress is forgotten;
# re-accepting starts from zero; the pay-once completion record is untouched).
func abandon_quest(quest_id: String) -> bool:
	if _state != State.CONNECTED_APP:
		return false
	return send_abandon_quest(quest_id)

# Track 6: local death timer elapsed; tell the server we're back. Server
# resets conn.hp/mp/stamina to max and fans HealthUpdate / ManaUpdate /
# StaminaUpdate so peer RemotePlayer bars stand back up.
func broadcast_respawn() -> void:
	if _state != State.CONNECTED_APP:
		return
	send_respawn()

# Bind your soul where you're standing — this becomes your respawn point.
# Sent by the Soul Binder NPC's dialogue. The server refuses it while dead, so
# a corpse can't bind where it fell (which would rebuild the death loop).
func broadcast_bind_at_current_location() -> void:
	if _state != State.CONNECTED_APP:
		return
	send_bind_at_current_location()

# Local mirror of the server's per-connection pvp_override_on. The
# client tracks its own state so cast / attack code can pre-reject
# offensive actions vs. peers / peer-pets before sending an intent the
# server would just refuse. Peer state remains server-side; this only
# resolves the "I forgot I'm /pvp off" case.
#
# It follows the server's own words and not the asking: /pvp stays on for ten
# seconds after it is asked off, and whoever is struck in them may strike back.
# The words are the server's lines on the System channel, which nobody else can
# write on (PVP_ON_LINE and PVP_OFF_LINE, world/handlers.rs and tick/pvp.rs).
var _local_pvp_on: bool = false
const PVP_ON_LINE := "PvP override: on"
const PVP_OFF_LINE := "PvP override: off"

# Emitted whenever the local /pvp flag flips so UI that derives
# allegiance / threat colors from it (RemotePet tint, future
# RemotePlayer nameplate) can refresh without polling.
signal pvp_toggled(on: bool)

func is_local_pvp_on() -> bool:
	return _local_pvp_on

func _set_local_pvp(on: bool) -> void:
	if _local_pvp_on != on:
		_local_pvp_on = on
		pvp_toggled.emit(on)

# Track 6 sub-task 3: dev /pvp toggle. Server caches the flag on the
# sender's PerConnection; combat::can_attack requires both attacker and
# target to have the flag on.
func broadcast_pvp_toggle(on: bool) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_pvp_toggle(on)

# PD_W0014: per-player /autosplit toggle. Server caches the flag on the
# sender's PerConnection; coin the player loots splits to the nearby group
# (on, the default) or stays with them (off). See the loot-rights design
# doc. No local mirror needed — the chat command echoes the new state.
func broadcast_autosplit(on: bool) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_autosplit(on)

# PD_W0014: leader sets the group's loot mode (0 = Round Robin,
# 1 = Free-for-all). Server validates leadership and re-fans the roster
# with the new mode, which arrives back via world_group_roster.
func broadcast_set_group_loot_mode(mode: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_set_group_loot_mode(mode)

# PD_W0014: current leader hands leadership to new_leader (a member's
# char_id). The server validates and re-fans the roster, which updates
# every member's leader_peer_id / is_leader. Fixes the old gap where
# pass-leadership was a local-only change the next roster undid.
func broadcast_pass_leadership(new_leader: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_pass_leadership(new_leader)

# Track 6 sub-task 3b: spell cast intent. Server looks up spell_name in
# spells.toml, validates mana / target / range, applies authoritative
# damage or heal, and fans HealthUpdate / ManaUpdate. target_id = 0
# encodes "no target" (SELF / NONE spells); ENEMY / AOE spells supply
# the chosen target's char_id (for player targets) or enemy id.
func broadcast_cast_spell(spell_name: String, target_id: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_cast_spell(spell_name, target_id)

# Track 12 Piece A — direct a server-owned pet. `command` is one of
# the values in NetProtocol.PetCommand (ATTACK / BACK / etc.).
# `target_id` is required for ATTACK (the enemy id); pass 0 for
# commands that don't carry a target.
func broadcast_pet_command(command: int, target_id: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_pet_command(command, target_id)

# Track 13.2 — request a slot-to-slot inventory move. The wire
# format uses string `location`s (one of "base", "bag_<i>", "equip")
# to stay future-proof. Server validates and fans InventoryDelta per
# affected slot.
func broadcast_move_item(src_location: String, src_slot: int, dst_location: String, dst_slot: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_move_item(src_location, src_slot, dst_location, dst_slot)

# PD_W0027 — ground pickup: ask the server to move a loot bag's ONLY item
# stack onto the cursor slot. The server runs the full loot-window gate set
# plus the cursor rules (single stack, zero coin, empty hand); refusals
# arrive as System chat, success as an InventoryDelta at location "cursor".
func broadcast_loot_to_cursor(bag_id: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_loot_to_cursor(bag_id)

# ── PD_W0028 — the trade window (docs/design/trade_window.md). ──
func broadcast_trade_request(target_id: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_trade_request(target_id)

func broadcast_trade_offer_item(window_slot: int, from_location: String, from_slot: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	if Inventory.refuse_no_drop(from_location, from_slot):
		return
	send_trade_offer_item(window_slot, from_location, from_slot)

func broadcast_trade_retrieve_item(window_slot: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_trade_retrieve_item(window_slot)

func broadcast_trade_offer_coins(platinum: int, gold: int, silver: int, copper: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_trade_offer_coins(platinum, gold, silver, copper)

func broadcast_trade_accept() -> void:
	if _state != State.CONNECTED_APP:
		return
	send_trade_accept()

func broadcast_trade_cancel() -> void:
	if _state != State.CONNECTED_APP:
		return
	send_trade_cancel()

# Track 13.2.b — drop `count` of the entry at (location, slot) at the
# player's feet as a server-owned LootBag. `count <= 0` drops the
# whole stack.
func broadcast_drop_item(location: String, slot: int, count: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	if Inventory.refuse_no_drop(location, slot):
		return
	send_drop_item(location, slot, count)

# Track 13.3 — equip the item at (src_location, src_slot) into the
# given paperdoll slot. equip_slot indexes match
# NetProtocol.EquipSlot (WEAPON=0, OFFHAND=1, HEAD=2, ...).
func broadcast_equip_item(src_location: String, src_slot: int, equip_slot: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_equip_item(src_location, src_slot, equip_slot)

# Track 15.1 — destroy `count` of the entry at (location, slot)
# outright. Unlike broadcast_drop_item, no loot bag is spawned —
# the item is gone for good. `count <= 0` destroys the whole stack.
func broadcast_destroy_item(location: String, slot: int, count: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_destroy_item(location, slot, count)

# Track 15.2 — consume one unit of the entry at (location, slot).
# Server validates the item is a consumable (heal-on-use / food /
# drink), decrements one, fans InventoryDelta, applies the effect,
# fans HealthUpdate / ManaUpdate / BuffSnapshot.
func broadcast_use_consumable(location: String, slot: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_use_consumable(location, slot)

# Track 15.2 follow-up — GM command line (e.g. "give Crude Ale 3").
# Server parses + executes. Until accounts.is_gm exists, any in-world
# client can issue this; gate accordingly when the auth side lands.
func broadcast_gm_command(line: String) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_gm_command(line)
	gm_line_sent.emit(line)

# A GM line left for the server (`broadcast_gm_command`): what the headless
# probes read, since the wire layer's own send is not observable in-process.
signal gm_line_sent(line: String)

# Track 13.3 — unequip paperdoll slot into (dst_location, dst_slot).
# Server swaps on dst-occupied.
func broadcast_unequip_item(equip_slot: int, dst_location: String, dst_slot: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_unequip_item(equip_slot, dst_location, dst_slot)

# Track 14 follow-up — vendor purchase. Server validates item exists,
# charges vendor_price * qty from conn.coins, grants via
# add_item_locating, and fans CoinsUpdate + InventoryDelta. vendor_id
# is informational today (no server NPCs yet).
func broadcast_buy_item(vendor_id: int, item_name: String, qty: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_buy_item(vendor_id, item_name, qty)

# Track 14 follow-up — vendor sell. `location` is "base" or "bag_<i>"
# (equip slots reject server-side). Server credits coins = (vendor_price
# / 2) * qty and fans CoinsUpdate + InventoryDelta.
func broadcast_sell_item(location: String, slot: int, qty: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_sell_item(location, slot, qty)

# Track 6 sub-task 3 dev intents. Bypass the CastSpell pipeline so we
# can verify server-driven HP/heal application before the spell port
# lands.
func broadcast_damage_self(amount: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_damage_self(amount)

func broadcast_heal_self(amount: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_heal_self(amount)

# Dev intent — credit exact per-tier coin stacks (Test Panel money buttons).
# Server-gated on PD_DEV_CMDS; the wallet comes back via CoinsUpdate, so no
# optimistic local fill (a silently-ignored grant should LOOK ignored).
func broadcast_give_coins(platinum: int, gold: int, silver: int, copper: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_give_coins(platinum, gold, silver, copper)

# PD_W0015 — Banker, slice 1. Deposit/withdraw move per-tier coin amounts
# between the carried wallet and the zero-weight bank; exchange converts tiers
# on the wallet (tiers 0=copper..3=platinum). Server-authoritative: it fans
# CoinsUpdate (wallet) + BankSnapshot (bank), or BankRejected on failure. No
# optimistic local mutation — wait for the fans.
func broadcast_bank_deposit(platinum: int, gold: int, silver: int, copper: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_bank_deposit(platinum, gold, silver, copper)

func broadcast_bank_withdraw(platinum: int, gold: int, silver: int, copper: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_bank_withdraw(platinum, gold, silver, copper)

func broadcast_bank_exchange(from_tier: int, to_tier: int, qty: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_bank_exchange(from_tier, to_tier, qty)

# PD_W0016 — Banker, slice 2. Quick-transfer whole item stacks between inventory
# and a vault. shared = false is the personal vault, true is the account-shared
# vault. Server-authoritative: it fans an InventoryDelta + a BankItemSnapshot.
func broadcast_bank_store_item(src_location: String, src_slot: int, shared: bool) -> void:
	if _state != State.CONNECTED_APP:
		return
	# The shared vault passes items between characters; the character's own
	# vault takes NO DROP.
	if shared and Inventory.refuse_no_drop(src_location, src_slot):
		return
	send_bank_store_item(src_location, src_slot, shared)

# inner_slot >= 0 names an inner slot of the bag banked in vault_slot; -1 is
# the vault slot itself.
func broadcast_bank_withdraw_item(shared: bool, vault_slot: int, inner_slot: int = -1) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_bank_withdraw_item(shared, vault_slot, inner_slot)

# PD_W0032 — one click on a vault cell in the cursor grammar: to_cursor lifts
# the cell into the hand, otherwise the held stack is placed into it (the
# server moves, merges or swaps). It answers with InventoryDelta for the hand
# and a BankItemSnapshot, or BankRejected. BankerManager decides which way a
# click goes and refuses what the server would (BankerManager.click_cell).
func broadcast_bank_move_item(shared: bool, vault_slot: int, inner_slot: int, to_cursor: bool) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_bank_move_item(shared, vault_slot, inner_slot, to_cursor)

# Track 6 sub-task 5 — group action wrappers. Server processes the
# corresponding ClientWorldMsg variants, fans GroupInvited /
# GroupRoster back through the typed signals above.
func broadcast_group_invite(target_name: String) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_group_invite(target_name)

func broadcast_group_accept_invite(from_id: int) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_group_accept_invite(from_id)

func broadcast_group_leave() -> void:
	if _state != State.CONNECTED_APP:
		return
	send_group_leave()

func broadcast_group_kick(target_name: String) -> void:
	if _state != State.CONNECTED_APP:
		return
	send_group_kick(target_name)

func leave_session() -> void:
	# Send the app-layer Disconnect and drive renet a few times so the
	# message actually reaches the UDP socket. ~200 ms total.
	#
	# We deliberately do NOT call disconnect_now() here: it sends a
	# netcode-level disconnect packet, which races the app message at the
	# server. When both arrive in the same tick, renet's transport.update()
	# evicts the connection's channel buffers BEFORE our tick code drains
	# them, so the app Disconnect is silently lost and the server reports
	# `reason=Transport` instead of logging `client requested disconnect`.
	#
	# Skipping disconnect_now means the OS closes the UDP socket on
	# process exit; the server processes our message cleanly, calls
	# Outcome::Disconnect → server.disconnect(), and reports
	# `reason=DisconnectedByServer`. Both log lines land.
	#
	# This is fine for the current callers (window-close + Quit Game),
	# which both lead to immediate process exit. A future return-to-lobby
	# flow that needs to keep the process alive would need a different
	# teardown path (poll long enough for the message to be acked, then
	# disconnect_now).
	if _state == State.CONNECTED_APP:
		send_disconnect()
		for i in 4:
			poll(0.05)
	_stop_heartbeat()
	_state = State.DISCONNECTED
	_player_id = -1

# ─── Internal: launcher flow ────────────────────────────────────────

func _start_from_args(args: Dictionary) -> bool:
	if _state != State.DISCONNECTED:
		push_warning("Net._start_from_args called in state %d" % _state)
		return false

	var token_path := str(args.get("world_token_path", ""))
	var endpoint := str(args.get("world_endpoint", ""))
	var auth_token_hex := str(args.get("auth_token", ""))
	var char_id := int(args.get("char_id", -1))
	var client_version := str(args.get("client_version", ""))

	if token_path == "" or endpoint == "" or auth_token_hex == "" or char_id < 0:
		push_warning("Net: launcher args incomplete")
		return false

	var token_bytes := _read_and_delete_token_file(token_path)
	if token_bytes.is_empty():
		push_warning("Net: world token file unreadable: %s" % token_path)
		return false

	return start_with_token(token_bytes, auth_token_hex, char_id, endpoint, client_version)

# Phase 2 — in-process world handoff. The login screen (scripts/login.gd) lives
# in this same executable now, so it hands the renet ConnectToken straight over
# in memory instead of the old external-launcher dance.
#
# This is strictly safer than the CLI path above, which only exists for the
# legacy standalone launcher: the ConnectToken never touches disk (no tempfile
# to leak or race the 30 s TTL), and the session token never appears in a
# command line, which is readable by any process via Task Manager / `ps`.
func start_with_token(
		token_bytes: PackedByteArray,
		auth_token_hex: String,
		char_id: int,
		endpoint: String,
		client_version: String) -> bool:
	if _state != State.DISCONNECTED:
		push_warning("Net.start_with_token called in state %d" % _state)
		return false
	if token_bytes.is_empty() or endpoint == "" or auth_token_hex == "" or char_id < 0:
		push_warning("Net: world handoff incomplete")
		return false

	var session_bytes := _hex_to_bytes(auth_token_hex)
	if session_bytes.size() != 32:
		push_warning("Net: auth token decode produced %d bytes (expected 32)"
			% session_bytes.size())
		return false

	_session_token_bytes = session_bytes
	_char_id = char_id
	_client_version = client_version
	_move_sequence = 0

	if not connect_to_server(token_bytes, endpoint):
		push_warning("Net: NetClient.connect_to_server returned false")
		return false

	_state = State.CONNECTING_TRANSPORT
	return true

# Reads the token bytes and immediately removes the tempfile. Even if the
# subsequent connect fails, the token is gone — the 30 s server-side TTL is
# the secondary safeguard, not the primary defense.
func _read_and_delete_token_file(path: String) -> PackedByteArray:
	var bytes := PackedByteArray()
	if not FileAccess.file_exists(path):
		return bytes
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return bytes
	bytes = f.get_buffer(f.get_length())
	f.close()
	# Best-effort delete — log but don't fail if the OS won't let us remove it.
	var err := DirAccess.remove_absolute(path)
	if err != OK:
		push_warning("Net: could not delete world token file (err=%d): %s" % [err, path])
	return bytes

func _hex_to_bytes(hex: String) -> PackedByteArray:
	var pba := PackedByteArray()
	if hex.length() % 2 != 0:
		return pba
	@warning_ignore("integer_division")
	pba.resize(hex.length() / 2)
	for i in pba.size():
		pba[i] = hex.substr(i * 2, 2).hex_to_int() & 0xFF
	return pba

# ─── Internal: GDExtension signal handlers ──────────────────────────

func _on_transport_connected() -> void:
	_state = State.CONNECTED_TRANSPORT
	_kick_reason = ""
	# Now safe to send the app-layer Connect.
	if not send_app_connect(_session_token_bytes, _char_id, _client_version):
		push_warning("Net: send_app_connect returned false")

func _on_transport_disconnected(reason: String) -> void:
	_stop_heartbeat()
	_state = State.DISCONNECTED
	_player_id = -1
	# If the server already told us *why* via a Kick (e.g. duplicate login), keep
	# that reason. _on_kicked already surfaced it, then called disconnect_now(),
	# which re-enters here with a generic transport reason that would clobber it.
	if _kick_reason != "":
		return
	app_disconnected.emit(reason)

func _on_connect_ok(
		player_id: int,
		n: String,
		race: String,
		char_class: String,
		level: int,
		is_gm_flag: bool) -> void:
	_player_id = player_id
	_own_name = n
	_own_race = race
	_own_class = char_class
	_own_level = level
	# PD_W0026 — GM comes from the WORLD handshake, which is authoritative and
	# fires on every path into the world. It used to be cached from the auth
	# LoginOk, so anything that reached the world without going through the login
	# screen left the client thinking it was not a GM while the server knew it
	# was: the Test Panel never mounted even though /give worked fine.
	_is_gm = is_gm_flag
	# Off with every new session, there as here.
	_set_local_pvp(false)
	_state = State.CONNECTED_APP
	_heartbeat_timer.start()
	app_connected.emit(player_id)

# Arrives just before `kicked` when the server said how long until a relogin
# is accepted. Clamped to ten minutes so a malformed value cannot park a
# countdown on screen.
func _on_kick_retry_after(secs: int) -> void:
	_pending_kick_retry_secs = clampi(secs, 0, 600)

## Whole seconds until the last kick said a relogin would be accepted; 0 when
## that time has passed, -1 when the last kick named no time at all.
func get_kick_retry_remaining() -> int:
	if _kick_retry_at_msec == 0:
		return -1
	return maxi(0, ceili((_kick_retry_at_msec - Time.get_ticks_msec()) / 1000.0))

func _on_kicked(reason: String, code: String) -> void:
	_kick_retry_at_msec = 0
	if _pending_kick_retry_secs >= 0:
		_kick_retry_at_msec = Time.get_ticks_msec() + _pending_kick_retry_secs * 1000
	_pending_kick_retry_secs = -1
	push_warning("Net: kicked code=%s reason=%s" % [code, reason])
	_kick_reason = reason
	_stop_heartbeat()
	_state = State.DISCONNECTED
	_player_id = -1
	# Surface the server's reason verbatim (e.g. "You already have a character in
	# this world."). disconnect_now() below re-enters _on_transport_disconnected,
	# which defers to _kick_reason so this message isn't overwritten.
	app_disconnected.emit(reason)
	disconnect_now()

func _on_position(id: int, pos: Vector3, vel: Vector3, yaw: float, sequence: int) -> void:
	world_position.emit(id, pos, vel, yaw, sequence)

# GDExtension `entity_spawn` signal parameter names mirror the Rust side
# (id, name, race, class, level, pos, yaw). Receiver parameter names rebind
# safely: `n` instead of `name` so we don't shadow Node.name; `char_class`
# instead of `class` (GDScript reserved word).
func _on_entity_spawn(
		id: int,
		n: String,
		race: String,
		char_class: String,
		level: int,
		pos: Vector3,
		yaw: float) -> void:
	world_entity_spawn.emit(id, n, race, char_class, level, pos, yaw)

func _on_entity_despawn(id: int) -> void:
	world_entity_despawn.emit(id)

# Track 4: GDExtension signal parameter names mirror the Rust side. Receiver
# uses `maximum` for stamina_update's `max` to avoid shadowing GDScript's @max.
func _on_health_update(id: int, hp: float, max_hp: float) -> void:
	world_health_update.emit(id, hp, max_hp)

func _on_mana_update(id: int, mp: float, max_mp: float) -> void:
	world_mana_update.emit(id, mp, max_mp)

func _on_stamina_update(id: int, stamina: float, maximum: float) -> void:
	world_stamina_update.emit(id, stamina, maximum)

func _on_cast_start(caster: int, spell_name: String, duration: float) -> void:
	world_cast_start.emit(caster, spell_name, duration)

func _on_cast_complete(caster: int, spell_name: String) -> void:
	world_cast_complete.emit(caster, spell_name)

func _on_cast_fail(caster: int, reason: String) -> void:
	world_cast_fail.emit(caster, reason)

func _on_buff_snapshot(target: int, names: PackedStringArray, durations: PackedFloat32Array) -> void:
	world_buff_snapshot.emit(target, names, durations)

func _on_hit(attacker: int, target: int, amount: int, crit: bool, dmg_type: int) -> void:
	world_hit.emit(attacker, target, amount, crit, dmg_type)

func _on_proc_triggered(attacker: int, target: int, proc_name: String, amount: int, crit: bool, dmg_type: int) -> void:
	world_proc_triggered.emit(attacker, target, proc_name, amount, crit, dmg_type)

func _on_trade_opened(partner_id: int, partner_name: String) -> void:
	world_trade_opened.emit(partner_id, partner_name)

func _on_trade_offer_update(mine: bool, item_paths: PackedStringArray, counts: PackedInt32Array, platinum: int, gold: int, silver: int, copper: int) -> void:
	world_trade_offer_update.emit(mine, item_paths, counts, platinum, gold, silver, copper)

func _on_trade_accept_state(you: bool, them: bool) -> void:
	world_trade_accept_state.emit(you, them)

func _on_trade_closed(committed: bool, reason: String) -> void:
	world_trade_closed.emit(committed, reason)

func _on_miss(attacker: int, target: int) -> void:
	world_miss.emit(attacker, target)

func _on_evade(attacker: int, target: int) -> void:
	world_evade.emit(attacker, target)

func _on_entity_died(id: int) -> void:
	world_entity_died.emit(id)

func _on_enemy_spawn(
		id: int,
		mob_name: String,
		level: int,
		max_hp: float,
		hp: float,
		pos: Vector3,
		yaw: float) -> void:
	world_enemy_spawn.emit(id, mob_name, level, max_hp, hp, pos, yaw)

func _on_pet_spawn(
		id: int,
		owner: int,
		pet_name: String,
		level: int,
		max_hp: float,
		hp: float,
		pos: Vector3,
		yaw: float) -> void:
	world_pet_spawn.emit(id, owner, pet_name, level, max_hp, hp, pos, yaw)

func _on_inventory_snapshot(
		locations: PackedStringArray,
		slots: PackedInt32Array,
		item_paths: PackedStringArray,
		counts: PackedInt32Array) -> void:
	world_inventory_snapshot.emit(locations, slots, item_paths, counts)

func _on_inventory_delta(
		location: String,
		slot: int,
		item_path: String,
		count: int) -> void:
	world_inventory_delta.emit(location, slot, item_path, count)

func _on_entity_target(id: int, target_id: int) -> void:
	world_entity_target.emit(id, target_id)

func _on_chat_message(speaker: String, channel: int, text: String, lang: String) -> void:
	if channel == CHAT_CHANNEL_SYSTEM and text in [PVP_ON_LINE, PVP_OFF_LINE]:
		_set_local_pvp(text == PVP_ON_LINE)
	world_chat_message.emit(speaker, channel, text, lang)

func _on_inspect_result(
	target_char_id: int,
	target_name: String,
	slot_keys: PackedInt32Array,
	item_paths: PackedStringArray,
) -> void:
	world_inspect_result.emit(target_char_id, target_name, slot_keys, item_paths)

func _on_loot_bag_spawn(
		bag_id: int,
		pos: Vector3,
		item_paths: PackedStringArray,
		item_counts: PackedInt32Array,
		coin_platinum: int,
		coin_gold: int,
		coin_silver: int,
		coin_copper: int,
		creature_name: String) -> void:
	world_loot_bag_spawn.emit(bag_id, pos, item_paths, item_counts, coin_platinum, coin_gold, coin_silver, coin_copper, creature_name)

func _on_corpse_spawn(corpse_id: int, owner_id: int, owner_name: String, pos: Vector3) -> void:
	world_corpse_spawn.emit(corpse_id, owner_id, owner_name, pos)

func _on_corpse_contents(
		corpse_id: int,
		item_paths: PackedStringArray,
		item_counts: PackedInt32Array,
		coin_platinum: int,
		coin_gold: int,
		coin_silver: int,
		coin_copper: int) -> void:
	world_corpse_contents.emit(corpse_id, item_paths, item_counts, coin_platinum, coin_gold, coin_silver, coin_copper)

func _on_resurrect_offer(corpse_id: int, caster_name: String, xp_percent: int) -> void:
	world_resurrect_offer.emit(corpse_id, caster_name, xp_percent)

# PD_W0022 — the server summons us to our corpse on a resurrection. Snap the local
# player to pos (the server already moved us authoritatively) and re-emit.
func _on_teleport(pos: Vector3) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and is_instance_valid(player):
		player.global_position = pos
		if "velocity" in player:
			player.velocity = Vector3.ZERO
	world_teleport.emit(pos)

func _on_time_of_day(hour: float) -> void:
	world_time_of_day.emit(hour)

func _on_entity_replaced(old_id: int, new_id: int) -> void:
	world_entity_replaced.emit(old_id, new_id)

func _on_hunger_update(hunger_secs: float, thirst_secs: float, cap_secs: float, drain_per_sec: float) -> void:
	world_hunger.emit(hunger_secs, thirst_secs, cap_secs, drain_per_sec)

func _on_breath_update(air_secs: float, full_secs: float) -> void:
	world_breath.emit(air_secs, full_secs)

func _on_utility_skill_snapshot(keys: PackedStringArray, scores: PackedInt32Array) -> void:
	world_utility_skill_snapshot.emit(keys, scores)

func _on_player_jumped(id: int) -> void:
	world_player_jumped.emit(id)

func _on_player_pose(id: int, pose: String) -> void:
	world_player_pose.emit(id, pose)

func _on_door_state(door: int, open: bool) -> void:
	if open:
		open_doors[door] = true
	else:
		open_doors.erase(door)
	world_door_state.emit(door, open)

func _on_door_states(open: PackedInt32Array) -> void:
	open_doors.clear()
	for door in open:
		open_doors[door] = true
	world_door_states.emit()

# Ask the server to open or shut a door (by name: an older DLL has no such
# message). It answers with the door's new state, to everyone, or with a line
# of chat that says why not.
func use_door(door: int, open: bool) -> bool:
	return _state == State.CONNECTED_APP and has_method("send_use_door") \
			and bool(call("send_use_door", door, open))

func _on_vehicle_spawn(id: int, kind: String, owner: int, pos: Vector3, yaw: float) -> void:
	world_vehicle_spawn.emit(id, kind, owner, pos, yaw)

func _on_vehicle_position(id: int, pos: Vector3, yaw: float, sequence: int, driver_ack: int) -> void:
	world_vehicle_position.emit(id, pos, yaw, sequence, driver_ack)

func _on_player_aboard(id: int, vehicle: int, seat: int, deck_pos: Vector3, deck_yaw: float) -> void:
	world_player_aboard.emit(id, vehicle, seat, deck_pos, deck_yaw)

func _on_passenger_position(id: int, vehicle: int, deck_pos: Vector3, deck_yaw: float, sequence: int) -> void:
	world_passenger_position.emit(id, vehicle, deck_pos, deck_yaw, sequence)

# Take a seat aboard vehicle `vehicle`: `seat` is a seat's number (0 the
# helm) or VehicleDefinitions.ANY_SEAT for the server's pick; sent while
# aboard that vehicle it is a move to another free seat, or, with
# VehicleDefinitions.ON_DECK, up out of one onto its deck. The server answers
# with `player_aboard` or a line saying why not. By name: an older DLL costs
# the boarding, not the client.
func board(vehicle: int, seat: int) -> bool:
	if _state != State.CONNECTED_APP:
		return false
	var sent: bool = has_method("send_board") and bool(call("send_board", vehicle, seat))
	vehicle_request_sent.emit("board", vehicle, seat)
	return sent

# Leave the vehicle this character is aboard. The server lets it only where
# the vehicle is low over ground a body may be set down on, and answers with
# a teleport and `player_aboard` (vehicle 0) or a line saying why not.
func disembark() -> bool:
	if _state != State.CONNECTED_APP:
		return false
	var sent: bool = has_method("send_disembark") and bool(call("send_disembark"))
	vehicle_request_sent.emit("disembark", 0, 0)
	return sent

# A vehicle request left for the server (`board`, `disembark`): what the
# headless probes read, since the wire layer's own send is not observable
# in-process (the GM line's `gm_line_sent` is the same idea).
signal vehicle_request_sent(what: String, vehicle: int, seat: int)

func _on_spell_gems(gems: PackedStringArray, seeded: bool) -> void:
	world_spell_gems.emit(gems, seeded)

# The spell bar's sends, by name (see _on_spell_gems): false when not in the
# world or when the DLL predates them.
func memorize_start(gem: int, spell_name: String) -> bool:
	return _state == State.CONNECTED_APP and has_method("send_memorize_start") 			and bool(call("send_memorize_start", gem, spell_name))

func memorize_finish() -> bool:
	return _state == State.CONNECTED_APP and has_method("send_memorize_finish") 			and bool(call("send_memorize_finish"))

func forget_spell(gem: int) -> bool:
	return _state == State.CONNECTED_APP and has_method("send_forget_spell") 			and bool(call("send_forget_spell", gem))

func seed_spell_gems(gems: PackedStringArray) -> bool:
	return _state == State.CONNECTED_APP and has_method("send_seed_spell_gems") 			and bool(call("send_seed_spell_gems", gems))

# An active skill, by name (see _on_skill_fail): the server owns the stamina,
# the cooldown, the swing and the effect. `target_id` 0 for a SELF skill.
# False when not in the world or when the DLL predates the send.
func use_skill(skill_name: String, target_id: int) -> bool:
	return _state == State.CONNECTED_APP and has_method("send_use_skill") 			and bool(call("send_use_skill", skill_name, target_id))

func _on_skill_fail(skill_name: String, reason: String) -> void:
	world_skill_fail.emit(skill_name, reason)

# Stop the song being sung (the Bard song rework): the server pulses the
# song, so ending it is this message. By name: an older DLL costs the stop.
func stop_song() -> bool:
	return _state == State.CONNECTED_APP and has_method("send_stop_song") 			and bool(call("send_stop_song"))

func _on_faction_update(faction_id: String, faction_name: String, standing: float, level: int) -> void:
	world_faction_update.emit(faction_id, faction_name, standing, level)

func _on_alignment_update(score: float) -> void:
	world_alignment_update.emit(score)

# Consider an NPC (by its display name; "" for none) or a mob (by entity id;
# 0 for none): the server answers with EQ's con line on the System channel.
# By name: an older DLL costs the command, not the client.
func consider(npc_name: String, target_id: int) -> bool:
	return _state == State.CONNECTED_APP and has_method("send_consider") \
			and bool(call("send_consider", npc_name, target_id))

# The GM faction panel's slider: our OWN standing with one faction, set to an
# absolute value. GM-only and audited on the server; a plain account's
# request is ignored there, so the client never pretends it worked.
func dev_set_faction(faction_id: String, standing: float) -> bool:
	return _state == State.CONNECTED_APP and has_method("send_dev_set_faction") \
			and bool(call("send_dev_set_faction", faction_id, standing))

func _on_loot_granted(item_path: String, count: int) -> void:
	world_loot_granted.emit(item_path, count)

func _on_loot_rejected(reason: String) -> void:
	world_loot_rejected.emit(reason)

func _on_group_notice(text: String) -> void:
	world_group_notice.emit(text)

func _on_xp_gained(amount: int, current: int, to_next: int) -> void:
	world_xp_gained.emit(amount, current, to_next)
	# PD_W0018 — the server owns xp/leveling. Mirror the authoritative totals
	# onto the bar (no local level-up); a level change arrives separately via
	# the level_up signal. A negative amount is a death penalty.
	PlayerStats.apply_remote_xp(amount, current, to_next)
	if amount < 0:
		CombatLog.add_line("You lost experience.", CombatLog.MsgType.DAMAGE_IN)

# PD_W0024 — journal seed on EnterWorld: rebuild the quest journal from the
# server's authoritative active + completed sets. This is what makes the
# journal survive relog and server restart. Quest i's per-objective progress
# is the next objective_counts[i] values of progress_flat (flattened arrays).
func _on_quest_snapshot(active_ids: PackedStringArray, objective_counts: PackedInt32Array, progress_flat: PackedInt32Array, completed: PackedStringArray) -> void:
	QuestManager.apply_server_snapshot(active_ids, objective_counts, progress_flat, completed)

# PD_W0024 — one objective counter moved (the server counts kills now).
func _on_quest_progress(quest_id: String, objective_index: int, count: int) -> void:
	QuestManager.apply_server_progress(quest_id, objective_index, count)

# PD_W0024 — a quest accept / abandon / turn-in was refused. QuestManager
# prints the reason; `rollback` (accept-phase only) undoes the optimistic add.
func _on_quest_rejected(quest_id: String, reason: String, rollback: bool) -> void:
	QuestManager.on_server_rejected(quest_id, reason, rollback)

# PD_W0024 — a turn-in succeeded and paid out (the XP arrived via xp_gained).
# QuestManager flips the journal entry to COMPLETED — never optimistically.
func _on_quest_completed(quest_id: String) -> void:
	QuestManager.on_server_completed(quest_id)

# PD_W0018 — server-authoritative level change (up on xp gain, DOWN on a death
# penalty). Mirror it onto PlayerStats, which applies the intrinsic stat deltas.
func _on_level_up(new_level: int, xp_val: int, xp_to_next_val: int) -> void:
	PlayerStats.apply_server_level(new_level, xp_val, xp_to_next_val)

func _on_coins_update(platinum: int, gold: int, silver: int, copper: int) -> void:
	# Track 14 follow-up — server is authoritative. Push the wallet
	# through PlayerStats.apply_remote_coins so existing UI
	# subscribers (HUD coin label, vendor window footer) re-render
	# via the existing coins_changed signal.
	world_coins_update.emit(platinum, gold, silver, copper)
	PlayerStats.apply_remote_coins(platinum, gold, silver, copper)

# PD_W0015 — Banker, slice 1. The bank balance is display-only on the client
# (the wallet is the one PlayerStats tracks), so just relay the snapshot for
# the BankWindow; no PlayerStats mutation here.
func _on_bank_snapshot(platinum: int, gold: int, silver: int, copper: int) -> void:
	world_bank_snapshot.emit(platinum, gold, silver, copper)

func _on_bank_rejected(reason: String) -> void:
	world_bank_rejected.emit(reason)

func _on_bank_item_snapshot(shared: bool, slots: PackedInt32Array, item_paths: PackedStringArray, counts: PackedInt32Array,
		bag_slots: PackedInt32Array, bag_inner_slots: PackedInt32Array, bag_item_paths: PackedStringArray, bag_counts: PackedInt32Array) -> void:
	world_bank_item_snapshot.emit(shared, slots, item_paths, counts, bag_slots, bag_inner_slots, bag_item_paths, bag_counts)

# PD_W0017 — Camp, slice B. Relay the server's /camp countdown state to the HUD.
# Display-only; the server is authoritative on the timer and the logout.
func _on_camp_update(remaining_secs: int, active: bool) -> void:
	world_camp_update.emit(remaining_secs, active)

func _on_group_invited(from_id: int, from_name: String) -> void:
	world_group_invited.emit(from_id, from_name)

func _on_group_roster(group_id: int, leader_id: int, member_ids: PackedInt64Array, member_names: PackedStringArray, loot_mode: int, member_levels: PackedInt32Array, member_classes: PackedStringArray) -> void:
	world_group_roster.emit(group_id, leader_id, member_ids, member_names, loot_mode, member_levels, member_classes)

func _on_damage_shield_trigger(defender: int, attacker: int, amount: int, shield_name: String) -> void:
	world_damage_shield_trigger.emit(defender, attacker, amount, shield_name)

func _on_skill_progress_update(kind: int, key: String, new_score: int) -> void:
	world_skill_progress_update.emit(kind, key, new_score)

func _on_skill_progress_snapshot(
		weapon_keys: PackedStringArray, weapon_scores: PackedInt32Array,
		armor_keys: PackedStringArray, armor_scores: PackedInt32Array,
		casting_keys: PackedStringArray, casting_scores: PackedInt32Array) -> void:
	world_skill_progress_snapshot.emit(
		weapon_keys, weapon_scores,
		armor_keys, armor_scores,
		casting_keys, casting_scores)

func _on_heartbeat_tick() -> void:
	if _state == State.CONNECTED_APP:
		send_heartbeat()

func _stop_heartbeat() -> void:
	if _heartbeat_timer != null and not _heartbeat_timer.is_stopped():
		_heartbeat_timer.stop()
