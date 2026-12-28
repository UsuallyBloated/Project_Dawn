class_name NetProtocol
extends RefCounted

# Hand-mirror of the Rust types in Projects/server/crates/protocol/.
# Auth uses JSON over WebSocket; helpers below build/parse those messages.
# World types are bincode over UDP — only tags and enums are mirrored here;
# bincode ser/deser ships with the future net adapter (GDExtension shim).

# Sent with every Login; the auth server refuses anything below its minimum,
# which is compiled into it (config.rs MIN_CLIENT_VERSION; the host's
# PROJECTDAWN_MIN_CLIENT_VERSION can raise it, never lower it). The world
# protocol id does NOT refuse an old client (the client takes it from the
# server's connect token), so this pair is the one lever that makes a protocol
# bump a real cut-over: raise both together whenever a wire change is not a
# pure append, and whenever the zone changes in a way an older build would
# draw wrongly (the client draws the ground and the scenery from its own
# files, and nothing on the wire compares them with the server's).
# tools/check_constant_lockstep.gd holds the two equal.
# 0.3.0 with PD_W0032 (2026-11-29): three never-sent client messages were
# removed from the middle of the wire enum, so an older wire layer and this
# server disagree about every message from UseConsumable onward.
# 0.4.0 with the town rebuilt at 100 m (2026-12-01): a 0.3.0 build draws the
# old 180 m town over the server's, whose walls it then cannot see.
# 0.5.0 with the broken ground, the water and the standable scenery, and PD_W0033
# (2026-12-10): a 0.4.0 build draws no cliffs, crags, lakes, river, bridge or
# tors, and knows nothing of swimming, breath or poses.
# 0.5.1 with every solid in a body's way stood on (2026-12-11): a 0.5.0 build
# stops at a barrel, a crate or a wall the server stands the body on.
# 0.6.0 with the Coldrun across the zone, the town on its 10 m rise and the
# Great Tor (2026-12-14): a 0.5.1 build draws the town under the server's and
# no river, gorge, pools or Great Tor.
# 0.7.0 with the coast and the open sea, and PD_W0034 (2026-12-16): a 0.6.0
# build draws mountains where the server holds the Sundered Bay, no floor below
# 0 and no Mere Outflow, and is never told it is tiring in the open sea.
# 0.9.0 with Coldrun, the harbour town under the Anvil (2026-12-17; 0.8.0 is
# the hosting branch's, for TLS and invites): a 0.7.0 build draws the town at
# the crossroads and an open shore where the server stands Coldrun's walls and
# quay, every NPC and the spawn.
# 0.9.1 with Coldrun's fixes (2026-12-17): a 0.9.0 build draws the crates and
# barrels where the server no longer stands them.
# 0.9.2 with The Abstention (2026-12-18): a 0.9.1 build draws open water where
# the server stands her hull and decks.
# 0.9.3 with the fallen laid where they fell (2026-12-19): a 0.9.2 build draws
# the old skeletons, and no carts or pots on the quay.
# 0.9.4 with the camps, dens and lairs rebuilt (2026-12-20): a 0.9.3 build draws
# closed heaps where there are caves now, and no bandits' palisade.
# 0.10.0 with the valley (2026-12-22): a 0.9.4 build draws another zone than the
# server walks everyone over.
# 0.11.0 with doors and interiors, and PD_W0035 (2026-12-22): a 0.10.0 build
# draws closed houses where the server has rooms, stairs and doors, and cannot
# open one.
# 0.12.0 with vehicles, and PD_W0036: a build before it has no vehicle in it and
# draws a rider standing in the air.
# 0.13.0 with the public host: wss:// for any server that is not local, and
# registration by invite code (the hosting branch, which took 0.8.0 first). A
# 0.12.0 build speaks plain ws:// to a host name and sends no invite, so it can
# neither reach the auth service through the TLS proxy nor make an account.
const CLIENT_VERSION := "0.13.0"

# ─── Auth: message type tags ────────────────────────────────────────

const AUTH_REGISTER             := "Register"
const AUTH_LOGIN                := "Login"
const AUTH_CHAR_LIST            := "CharList"
const AUTH_CHAR_CREATE          := "CharCreate"
const AUTH_CHAR_DELETE          := "CharDelete"
const AUTH_LOGOUT               := "Logout"
const AUTH_REQUEST_WORLD_TOKEN  := "RequestWorldToken"

const AUTH_REGISTER_OK          := "RegisterOk"
const AUTH_LOGIN_OK             := "LoginOk"
const AUTH_CHAR_CREATED         := "CharCreated"
const AUTH_CHAR_DELETED         := "CharDeleted"
const AUTH_LOGOUT_OK            := "LogoutOk"
const AUTH_WORLD_CONNECT_TOKEN  := "WorldConnectToken"
const AUTH_ERROR                := "Error"

# ─── Auth: ErrorCode (snake_case wire form) ─────────────────────────

const ERR_NAME_TAKEN       := "name_taken"
const ERR_AUTH_FAILED      := "auth_failed"
const ERR_VERSION_MISMATCH := "version_mismatch"
const ERR_SESSION_EXPIRED  := "session_expired"
const ERR_BANNED           := "banned"
const ERR_INVALID_INPUT    := "invalid_input"
const ERR_NOT_FOUND        := "not_found"
const ERR_INTERNAL         := "internal"
# Register needs an invite code, or the one given is unknown, spent or revoked.
const ERR_INVITE_INVALID   := "invite_invalid"

# ─── Auth: the socket's scheme ──────────────────────────────────────
# docs/design/public_hosting_plan.md, slice 3. A local dev server has no
# TLS, so these hosts keep plain ws; everything else is wss. The hosted
# server sits behind Caddy on the TLS port, so a bare name needs no port.

const LOCAL_AUTH_HOSTS: Array[String] = ["127.0.0.1", "localhost", "::1"]
const LOCAL_AUTH_PORT := 8765
const PUBLIC_AUTH_PORT := 443

# The WebSocket URL for what was typed in the launcher's Server field. A
# scheme typed by hand (`ws://` or `wss://`) is kept as is, which is how a LAN
# or tailnet server without TLS is still reachable. Otherwise a local host
# gets plain `ws` and the dev port when none was typed; any other host gets
# `wss` (Godot verifies the certificate against its own CA bundle) and the TLS
# port when none was typed, so a tester types just the server's name.
static func auth_url_for(host: String) -> String:
	var h := host.strip_edges()
	if h.begins_with("ws://") or h.begins_with("wss://"):
		return h
	var name := h
	var has_port := false
	if h.begins_with("["):
		# An IPv6 literal: "[::1]" or "[::1]:8765".
		var close := h.find("]")
		if close > 0:
			name = h.substr(1, close - 1)
			has_port = h.length() > close + 1 and h[close + 1] == ":"
	elif h.count(":") == 1:
		name = h.get_slice(":", 0)
		has_port = true
	elif h.count(":") > 1:
		# A bare IPv6 literal without brackets; the URL needs them.
		return "ws://[%s]:%d" % [h, LOCAL_AUTH_PORT] if h in LOCAL_AUTH_HOSTS \
			else "wss://[%s]:%d" % [h, PUBLIC_AUTH_PORT]
	if name in LOCAL_AUTH_HOSTS:
		return "ws://%s" % h if has_port else "ws://%s:%d" % [h, LOCAL_AUTH_PORT]
	return "wss://%s" % h if has_port else "wss://%s:%d" % [h, PUBLIC_AUTH_PORT]

# ─── Auth: Client → Server builders ─────────────────────────────────

static func make_register(username: String, password: String, email: String = "", invite: String = "") -> Dictionary:
	var d := {"type": AUTH_REGISTER, "username": username, "password": password}
	if email != "":
		d["email"] = email
	# Omitted when empty: the server treats a missing key and an empty string
	# alike, and an old server ignores the key.
	if invite != "":
		d["invite"] = invite
	return d

static func make_login(username: String, password: String, client_version: String = CLIENT_VERSION) -> Dictionary:
	return {
		"type": AUTH_LOGIN,
		"username": username,
		"password": password,
		"client_version": client_version,
	}

static func make_char_list(session_token: String) -> Dictionary:
	return {"type": AUTH_CHAR_LIST, "session_token": session_token}

static func make_char_create(session_token: String, name: String, race: String, char_class: String) -> Dictionary:
	return {
		"type": AUTH_CHAR_CREATE,
		"session_token": session_token,
		"name": name,
		"race": race,
		"class": char_class,
	}

static func make_char_delete(session_token: String, char_id: int) -> Dictionary:
	return {"type": AUTH_CHAR_DELETE, "session_token": session_token, "char_id": char_id}

static func make_logout(session_token: String) -> Dictionary:
	return {"type": AUTH_LOGOUT, "session_token": session_token}

# Launcher → auth, after the user picks Play. Server validates the session and
# char ownership, then mints a renet ConnectToken and replies with
# WorldConnectToken. The launcher hands `token_bytes` to the game .exe via
# tempfile (NOT CLI arg — args are visible in `ps`/Task Manager).
static func make_request_world_token(session_token: String, char_id: int) -> Dictionary:
	return {
		"type": AUTH_REQUEST_WORLD_TOKEN,
		"session_token": session_token,
		"char_id": char_id,
	}

# Decode WorldConnectToken.token_bytes from the JSON wire form (Vec<u8> on the
# Rust side serialises as an Array of integers, not a base64 string) into a
# PackedByteArray suitable for `NetClient.connect_to_server` or for writing
# to the launcher → game tempfile.
static func decode_world_token_bytes(arr: Variant) -> PackedByteArray:
	var pba := PackedByteArray()
	if typeof(arr) != TYPE_ARRAY:
		return pba
	pba.resize(arr.size())
	for i in arr.size():
		pba[i] = int(arr[i]) & 0xFF
	return pba

# ─── Auth: JSON wire helpers ────────────────────────────────────────

static func encode_auth(msg: Dictionary) -> String:
	return JSON.stringify(msg)

# Returns the parsed message Dictionary on success, or null on parse failure
# / non-dict payload. Caller branches on the "type" field.
static func decode_auth(text: String) -> Variant:
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	return parsed

# ─── World: enums ───────────────────────────────────────────────────

# DamageType is #[repr(u8)] on the Rust side; values must stay aligned.
enum DamageType {
	PHYSICAL = 0,
	FIRE = 1,
	ICE = 2,
	LIGHTNING = 3,
	ARCANE = 4,
	HOLY = 5,
	NATURE = 6,
	SPIRIT = 7,
	SHADOW = 8,
	POISON = 9,
}

enum ChatChannel { SAY, OOC, GROUP, TELL, GUILD, RAID, AUCTION, SYSTEM }
enum EquipSlot { WEAPON, OFFHAND, HEAD, CHEST, LEGS, FEET, HANDS, RING, NECK, AMMO }
enum KickCode { SESSION_EXPIRED, RESTART, BANNED_NOW, DUPLICATE_LOGIN, UNKNOWN }
enum QuestStatus { ACTIVE, COMPLETED, FAILED }

# ─── World: Client → Server message tags ────────────────────────────

const W_CONNECT             := "Connect"
const W_DISCONNECT          := "Disconnect"
const W_HEARTBEAT           := "Heartbeat"
const W_MOVE                := "Move"
const W_SET_TARGET          := "SetTarget"
const W_ATTACK              := "Attack"
const W_CAST_SPELL          := "CastSpell"
const W_USE_SKILL           := "UseSkill"
const W_MOVE_ITEM           := "MoveItem"
const W_EQUIP_ITEM          := "EquipItem"
const W_UNEQUIP_ITEM        := "UnequipItem"
const W_DROP_ITEM           := "DropItem"
const W_USE_CONSUMABLE      := "UseConsumable"
const W_INTERACT            := "Interact"
const W_DIALOGUE_RESPONSE   := "DialogueResponse"
const W_BUY_ITEM            := "BuyItem"
const W_SELL_ITEM           := "SellItem"
const W_LOOT_ITEM           := "LootItem"
const W_LOOT_ALL            := "LootAll"
const W_ACCEPT_QUEST        := "AcceptQuest"
const W_ABANDON_QUEST       := "AbandonQuest"
const W_START_COMBINE       := "StartCombine"
const W_START_MINING        := "StartMining"
const W_START_SKINNING      := "StartSkinning"
const W_CHAT                := "Chat"
const W_SIT                 := "Sit"
const W_STAND               := "Stand"
# PD_W0017 — Camp, slice B. Voluntary sit-gated logout; CancelCamp aborts it.
const W_CAMP                := "Camp"
const W_CANCEL_CAMP         := "CancelCamp"
const W_BIND_AT_LOCATION    := "BindAtCurrentLocation"
const W_GROUP_INVITE        := "GroupInvite"
const W_GROUP_ACCEPT_INVITE := "GroupAcceptInvite"
const W_GROUP_LEAVE         := "GroupLeave"
const W_GROUP_KICK          := "GroupKick"
const W_GM_COMMAND          := "GmCommand"

# (Track 6 removed W_RESOURCE_UPDATE — resources are now server-
# authoritative; the client no longer broadcasts them. Incoming
# SW_HEALTH_UPDATE / SW_MANA_UPDATE / SW_STAMINA_UPDATE remain and are the
# source of truth for own + peer resource bars.)

# Track 4 follow-up: client signals it has left the lobby (Enter World button
# pressed). Server gates EntitySpawn / Position fan-out on this so peers
# don't see ghost bodies while a player is still on the Enter World screen.
const W_ENTER_WORLD         := "EnterWorld"

# Track 4 sub-task 2: cast lifecycle broadcasts. Server relays as
# SW_CAST_START / SW_CAST_COMPLETE / SW_CAST_FAIL to in_world peers; the
# casting peer's target frame renders a cast bar for the duration.
const W_CAST_START_BROADCAST    := "CastStartBroadcast"
const W_CAST_COMPLETE_BROADCAST := "CastCompleteBroadcast"
const W_CAST_FAIL_BROADCAST     := "CastFailBroadcast"

# Track 4 sub-task 3: full buff list broadcast on every BuffManager
# state change. Server relays as ServerWorldMsg::BuffSnapshot (with the
# casting peer's char_id as target) to in_world peers.
const W_BUFF_SNAPSHOT_BROADCAST := "BuffSnapshotBroadcast"

# Track 4 sub-task 4: attacker broadcasts a combat outcome so peers can
# render floating damage / "MISS" / "EVADE" text over the target. Pure
# visualization — target HP isn't driven by these in Track 4.
const W_HIT_BROADCAST   := "HitBroadcast"
const W_MISS_BROADCAST  := "MissBroadcast"
const W_EVADE_BROADCAST := "EvadeBroadcast"

# Track 4 sub-task 5 / Track 6: dying client signals HP-zero. Server
# zeroes its conn.hp + fans HealthUpdate(0) + EntityDied so peers play
# fall-over with their RemotePlayer bars dropping. Track 6 added the
# paired W_RESPAWN tag fired by the dying client's local respawn timer.
const W_DEATH_BROADCAST := "DeathBroadcast"
const W_RESPAWN         := "Respawn"

# Track 6 sub-task 3 tags. EquipUpdate ships the client's total armor
# class so the server can apply AC/(AC+100) reduction. PvpToggle flips
# the dev /pvp flag (combat::can_attack chokepoint gate). DamageSelf /
# HealSelf are dev intents for verifying the server-applied damage and
# heal paths without the CastSpell port landing first.
const W_EQUIP_UPDATE  := "EquipUpdate"
const W_PVP_TOGGLE    := "PvpToggle"
const W_DAMAGE_SELF   := "DamageSelf"
const W_HEAL_SELF     := "HealSelf"

# ─── World: Server → Client message tags ────────────────────────────

const SW_CONNECT_OK        := "ConnectOk"
const SW_KICK              := "Kick"
const SW_HEARTBEAT         := "Heartbeat"
const SW_ENTITY_DESPAWN    := "EntityDespawn"
const SW_ENTITY_SPAWN      := "EntitySpawn"
const SW_POSITION          := "Position"
const SW_HEALTH_UPDATE     := "HealthUpdate"
const SW_MANA_UPDATE       := "ManaUpdate"
const SW_STAMINA_UPDATE    := "StaminaUpdate"
const SW_COINS_UPDATE      := "CoinsUpdate"
const SW_XP_GAINED         := "XpGained"
const SW_LEVEL_UP          := "LevelUp"
const SW_ALIGNMENT_CHANGED := "AlignmentChanged"
const SW_HIT               := "Hit"
const SW_MISS              := "Miss"
const SW_EVADE             := "Evade"
const SW_ENTITY_DIED       := "EntityDied"
const SW_BUFF_APPLIED      := "BuffApplied"
const SW_BUFF_REMOVED      := "BuffRemoved"
const SW_HOT_TICK          := "HotTick"
const SW_DOT_TICK          := "DotTick"
const SW_CAST_START        := "CastStart"
const SW_CAST_COMPLETE     := "CastComplete"
const SW_CAST_FAIL         := "CastFail"
const SW_COOLDOWN          := "Cooldown"
const SW_TIME_OF_DAY       := "TimeOfDay"
const SW_CHAT_MESSAGE      := "ChatMessage"
const SW_ERROR             := "Error"
const SW_BROADCAST_MESSAGE := "BroadcastMessage"
# PD_W0017 — Camp, slice B. Server confirm for the /camp countdown (start /
# cancel). Completion is signalled by the clean disconnect instead.
const SW_CAMP_UPDATE       := "CampUpdate"

# Track 5 sub-task 2: server-authoritative enemies. SW_ENEMY_SPAWN carries
# the mob identity + initial state when a server-spawned enemy enters the
# recipient's AOI; ongoing Position / HealthUpdate / EntityDied reuse the
# generic variants. SW_ENTITY_TARGET fires on enemy aggro switch and lets
# the client render a "what is the mob targeting" indicator.
const SW_ENEMY_SPAWN       := "EnemySpawn"
const SW_ENTITY_TARGET     := "EntityTarget"

# Track 11: server-authoritative pets. SW_PET_SPAWN carries owner +
# template identity when a player-summoned pet enters the recipient's
# AOI. Pet ids land in the PET_ID_BASE partition (3B+); ongoing
# Position / HealthUpdate / EntityDied / EntityDespawn reuse the
# generic variants, routed by id partition on the client.
const SW_PET_SPAWN         := "PetSpawn"

# Track 12 Piece A — pet command codes mirroring
# `protocol::world::pet_command`. Sent on `ClientWorldMsg::PetCommand`
# via Net.broadcast_pet_command. Follow=0 today aliases to Back (the
# pet returns to following the owner); Guard/Sit are reserved.
class PetCommand:
	const FOLLOW := 0
	const GUARD  := 1
	const ATTACK := 2
	const BACK   := 3
	const SIT    := 4

# Track 13.2 — inventory authority. SW_INVENTORY_SNAPSHOT is fanned
# privately to the owning client on EnterWorld; SW_INVENTORY_DELTA on
# every server-side mutation (loot grant, MoveItem, drop). The wire
# uses string `location`s — INV_LOCATION_BASE today, with INV_LOC_BAG_*
# and INV_LOCATION_EQUIP reserved for Track 13.2.b / 13.3.
const SW_INVENTORY_SNAPSHOT := "InventorySnapshot"
const SW_INVENTORY_DELTA    := "InventoryDelta"
const INV_LOCATION_BASE     := "base"
const INV_LOCATION_EQUIP    := "equip"
# PD_W0027 — the server-side cursor slot: one held stack riding the mouse.
# A real location on the wire; the slot index is always 0 and ignored.
const INV_LOCATION_CURSOR   := "cursor"

static func inv_location_bag(base_idx: int) -> String:
	return "bag_%d" % base_idx
