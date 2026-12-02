class_name UtilitySkillDefinitions

# The utility skills: the passives that are neither a weapon's, an armor's nor
# a caster's. Every class trains every one, and a cap comes from the level
# alone (no class table). Swimming is the first: it makes a swimmer faster and
# its air last longer (docs/design/water_and_swimming.md), and is learned by
# swimming.
#
# Mirror of the server's `skills.rs` (UTILITY_KEYS, utility_cap, utility_start)
# and `water.rs`; tools/check_constant_lockstep.gd holds the numbers together.

const ALL: Array[String] = ["swimming"]

const DISPLAY: Dictionary = {
	"swimming": "Swimming",
}

# Swimming's cap is Project 1999's: 5 x level + 5, at most 200 (level 39).
const SWIM_CAP_PER_LEVEL: int = 5
const SWIM_CAP_BASE: int = 5
const SWIM_SKILL_MAX: int = 200
# Trolls and Kel`varath are born able to swim a little (docs/design/race_stats.md).
const RACIAL_SWIM_START: int = 5
const SWIMMING_RACES: Array[String] = ["Troll", "Kel`varath"]

# A swimmer's share of its run speed with no Swimming skill and with all of
# it, a straight line between (the server's SWIM_SPEED_SHARE and
# SWIM_SPEED_SHARE_MASTER).
const SWIM_SPEED_SHARE: float = 0.35
const SWIM_SPEED_SHARE_MASTER: float = 0.70


static func get_cap(skill_name: String, level: int) -> int:
	if skill_name == "swimming":
		return mini(SWIM_CAP_PER_LEVEL * maxi(level, 1) + SWIM_CAP_BASE, SWIM_SKILL_MAX)
	return 0


# What a race is born with. The server's snapshot replaces it on entering the
# world; this is what shows until then.
static func get_starting_value(race: String, skill_name: String) -> int:
	if skill_name == "swimming" and race in SWIMMING_RACES:
		return RACIAL_SWIM_START
	return 0


# A swimmer's share of its run speed at a Swimming skill.
static func swim_speed_share(skill: int) -> float:
	var t := float(clampi(skill, 0, SWIM_SKILL_MAX)) / float(SWIM_SKILL_MAX)
	return lerpf(SWIM_SPEED_SHARE, SWIM_SPEED_SHARE_MASTER, t)
