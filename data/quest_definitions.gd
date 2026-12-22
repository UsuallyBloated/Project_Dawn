class_name QuestDefinitions

# All quest data. Key = quest id (must match dialogue "quest_id" fields).
#
# Quest fields:
#   id, name, description, zone, level_req, reward_tier
#   objectives: Array of {text, type ("kill"), target (mob name), count_needed}
#   item_rewards: Array of item dicts (same schema as NamedMobDefinitions items)
#   giver_npc, turn_in_npc: NPC name strings (informational; dialogue wires the actual flow)

# Quest XP is a difficulty TIER expressed as a fraction of ONE level at the
# quest's level_req. A low-level quest is a meaningful chunk to a same-level
# character but "gray" (negligible) to a high-level one — classic EQ. (Faction,
# when that system exists, is the parallel draw for high-levels doing low content;
# quests will grow a `faction_rewards` field then.) Tweak the whole quest XP
# economy from this one table — every quest of a tier moves together:
const REWARD_TIERS := {
	"trivial":  0.15,  # a quick fetch / a few weak kills
	"standard": 0.30,  # the bread-and-butter kill-several
	"hard":     0.50,  # many kills / tougher, a mini-boss
	"named":    0.80,  # a named-boss quest
}

# XP a quest grants at turn-in: tier% of the cubic band at its level_req (fixed
# per quest, NOT scaled to the turn-in-er's level — that's what keeps it gray to
# high-levels). An unknown tier yields 0, surfacing a typo as "no reward".
static func xp_reward_for(tier: String, level_req: int) -> int:
	return roundi(float(REWARD_TIERS.get(tier, 0.0)) * PlayerStats.band_for(level_req))

const ALL: Dictionary = {
	"wolf_threat": {
		"id": "wolf_threat",
		"name": "The Wolf Threat",
		"description": "Wolves have been attacking travelers on the roads near Coldrun. The garrison needs someone to thin their numbers before more people get hurt.",
		"zone": "Coldrun Wilds",
		"level_req": 1,
		"reward_tier": "standard",
		"objectives": [
			{"text": "Kill wolves near Coldrun", "type": "kill", "target": "Wolf", "count_needed": 5}
		],
		"item_rewards": [
			{
				"name": "Tarnished Silver Ring",
				"desc": "A plain ring given as payment for services rendered.",
				"type": "RING",
				"rarity": "COMMON",
				"vendor_price": 30,
				"bonus_agility": 1
			}
		],
		"giver_npc": "Aldric the Guard",
		"turn_in_npc": "Aldric the Guard"
	},

	"rat_infestation": {
		"id": "rat_infestation",
		"name": "Rat Infestation",
		"description": "Rats have gotten into the provisioner's storage cellar and spoiled half the supplies. Kill them where they breed, before the problem spreads.",
		"zone": "The Riddle",
		"level_req": 1,
		"reward_tier": "trivial",
		"objectives": [
			{"text": "Kill plague rats at the Riddle", "type": "kill", "target": "Plague Rat", "count_needed": 8}
		],
		"item_rewards": [],
		"giver_npc": "Brom",
		"turn_in_npc": "Brom"
	},

	"gnoll_raiders": {
		"id": "gnoll_raiders",
		"name": "Drive Back the Raiders",
		"description": "Gnoll war parties have been raiding the Charter Road from the high ground above it. Brom needs someone to hit them hard enough to buy the caravans some breathing room.",
		"zone": "Hide Rack",
		"level_req": 3,
		"reward_tier": "standard",
		"objectives": [
			{"text": "Kill gnoll raiders", "type": "kill", "target": "Gnoll", "count_needed": 8}
		],
		"item_rewards": [
			{
				"name": "Scout's Leather Boots",
				"desc": "Sturdy boots stripped from a gnoll patrol leader. Well-made despite their origin.",
				"type": "FEET",
				"rarity": "UNCOMMON",
				"vendor_price": 65,
				"bonus_agility": 2,
				"bonus_armor": 6
			}
		],
		"giver_npc": "Brom",
		"turn_in_npc": "Brom"
	},

	"rotfang_hunt": {
		"id": "rotfang_hunt",
		"name": "Hunt the Beast",
		"description": "Rotfang the Feared has killed three hunters this month. The garrison will pay well for proof of its death. Bring back Rotfang's Fang.",
		"zone": "Red Jaw",
		"level_req": 5,
		"reward_tier": "named",
		"objectives": [
			{"text": "Kill Rotfang the Feared", "type": "kill", "target": "Rotfang", "count_needed": 1}
		],
		"item_rewards": [
			{
				"name": "Hunter's Medal",
				"desc": "Awarded by the Coldrun garrison for outstanding service. Worn with pride.",
				"type": "NECK",
				"rarity": "UNCOMMON",
				"vendor_price": 100,
				"bonus_strength": 2,
				"bonus_constitution": 2
			}
		],
		"giver_npc": "Aldric the Guard",
		"turn_in_npc": "Aldric the Guard"
	},

	# ── Phase 4 second tier (2026-09-10, docs/design/phase4_content_plan.md) ──
	# Two chains through the existing givers: Aldric carries the undead line
	# (restless_bones → champions_crypt → the_undying), Brom the road line
	# (road_toll → silk_harvest). Server mirror: quests.toml, same commit.
	# Reward items are existing items.toml entries, granted by the server; the
	# inline dicts below mirror their real stats.

	"restless_bones": {
		"id": "restless_bones",
		"name": "Restless Bones",
		"description": "The dead around Coldrun will not stay buried. Aldric wants the walking bones broken before some traveler's night goes badly wrong.",
		"zone": "Coldrun Wilds",
		"level_req": 2,
		"reward_tier": "standard",
		"objectives": [
			{"text": "Destroy skeletons around Coldrun", "type": "kill", "target": "Skeleton", "count_needed": 8}
		],
		"item_rewards": [
			{
				"name": "Leather Cap",
				"desc": "Plain protective headgear from the garrison's stores.",
				"type": "HEAD",
				"rarity": "COMMON",
				"vendor_price": 35,
				"bonus_armor": 4
			}
		],
		"giver_npc": "Aldric the Guard",
		"turn_in_npc": "Aldric the Guard"
	},

	"road_toll": {
		"id": "road_toll",
		"name": "Road Toll",
		"description": "Bandits at Tithe Bend have started taxing everything that moves on the Lantern Road. Brom wants the road toll collected back, in kind.",
		"zone": "Coldrun Wilds",
		"level_req": 5,
		"reward_tier": "standard",
		"objectives": [
			{"text": "Kill bandits at Tithe Bend", "type": "kill", "target": "Bandit", "count_needed": 6}
		],
		"item_rewards": [
			{
				"name": "Copper Chain Coif",
				"desc": "Sturdy chain headgear. Traded to Brom by a caravan guard who owed him.",
				"type": "HEAD",
				"rarity": "COMMON",
				"vendor_price": 40,
				"bonus_armor": 5,
				"bonus_constitution": 1
			}
		],
		"giver_npc": "Brom",
		"turn_in_npc": "Brom"
	},

	"silk_harvest": {
		"id": "silk_harvest",
		"name": "The Silk Harvest",
		"description": "Giant spiders have webbed up the Spindle, a hollow in the eastern rocks, and their silk is worth more than the risk — to someone else. Brom pays for dead spiders.",
		"zone": "Coldrun Wilds",
		"level_req": 7,
		"reward_tier": "hard",
		"objectives": [
			{"text": "Kill giant spiders at the Spindle", "type": "kill", "target": "Spider", "count_needed": 10}
		],
		"item_rewards": [
			{
				"name": "Leather Vest",
				"desc": "Supple leather armor, well cured. Brom's thanks for dangerous work.",
				"type": "CHEST",
				"rarity": "COMMON",
				"vendor_price": 70,
				"bonus_armor": 8,
				"bonus_agility": 1
			}
		],
		"giver_npc": "Brom",
		"turn_in_npc": "Brom"
	},

	"champions_crypt": {
		"id": "champions_crypt",
		"name": "Champion's Crypt",
		"description": "Armoured dead patrol the Roll of Honour, above the Walk of Names — the last guard of a drowned people. Aldric wants to know they can be put down.",
		"zone": "Roll of Honour",
		"level_req": 9,
		"reward_tier": "hard",
		"objectives": [
			{"text": "Destroy skeleton champions at the Roll of Honour", "type": "kill", "target": "Skeleton Champion", "count_needed": 6}
		],
		"item_rewards": [
			{
				"name": "Iron Chain Leggings",
				"desc": "Heavy iron chain, garrison issue. Earned, not bought.",
				"type": "LEGS",
				"rarity": "UNCOMMON",
				"vendor_price": 110,
				"bonus_armor": 13,
				"bonus_constitution": 1
			}
		],
		"giver_npc": "Aldric the Guard",
		"turn_in_npc": "Aldric the Guard"
	},

	"the_undying": {
		"id": "the_undying",
		"name": "The Undying",
		"description": "The First Interment, a king's barrow in the north-east, was dug to hold something that does not die. It is awake. Aldric will give you the garrison's best for ending it.",
		"zone": "First Interment",
		"level_req": 12,
		"reward_tier": "named",
		"objectives": [
			{"text": "Destroy The Undying", "type": "kill", "target": "The Undying", "count_needed": 1}
		],
		"item_rewards": [
			{
				"name": "Flamebrand",
				"desc": "A blade that remembers fire. The garrison's finest weapon, promised to whoever ends the barrow's tenant.",
				"type": "WEAPON",
				"rarity": "RARE"
			}
		],
		"giver_npc": "Aldric the Guard",
		"turn_in_npc": "Aldric the Guard"
	},

	# Test Panel quest — dev/test content, but it must live here (not inline in
	# test_panel.gd) so the server QuestSnapshot can rebuild it after a relog
	# and so quests.toml has a client mirror to stay lockstep with. The "report
	# back" line is flavor (no type): the server counts only the wolf kills,
	# and the Test Panel's Complete button IS the turn-in (Captain Aldren
	# doesn't exist as an NPC).
	"test_q1": {
		"id": "test_q1",
		"name": "Slay the Infected Wolves",
		"description": "The wolves near the eastern road have grown diseased and aggressive. Thin their numbers before travelers are harmed.",
		"zone": "Eastern Road",
		"level_req": 1,
		"reward_tier": "standard",
		"objectives": [
			{"text": "Slay Infected Wolves", "type": "kill", "target": "Wolf", "count_needed": 5},
			{"text": "Report back to Captain Aldren"},
		],
		"item_rewards": [],
		"giver_npc": "Test Panel",
		"turn_in_npc": "the Test Panel (Complete Test Quest)"
	}
}
