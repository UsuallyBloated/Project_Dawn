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
# Two races are born able to swim: a Kel`varath well (25, the user's call of
# 2026-12-01), a Troll a little (5, docs/design/race_stats.md). The server's
# KELVARATH_SWIM_START and TROLL_SWIM_START.
const KELVARATH_SWIM_START: int = 25
const TROLL_SWIM_START: int = 5
const RACIAL_SWIM_START: Dictionary = {
	"Kel`varath": KELVARATH_SWIM_START,
	"Troll": TROLL_SWIM_START,
}

# A swimmer's share of its run speed with no Swimming skill and with all of
# it, a straight line between (the server's SWIM_SPEED_SHARE and
# SWIM_SPEED_SHARE_MASTER). With none, Monsters and Memories' minimum of 40%
# (the user, 2026-12-17; it was 35%).
const SWIM_SPEED_SHARE: float = 0.40
const SWIM_SPEED_SHARE_MASTER: float = 0.70


static func get_cap(skill_name: String, level: int) -> int:
	if skill_name == "swimming":
		return mini(SWIM_CAP_PER_LEVEL * maxi(level, 1) + SWIM_CAP_BASE, SWIM_SKILL_MAX)
	return 0


# What a race is born with. The server's snapshot replaces it on entering the
# world; this is what shows until then.
static func get_starting_value(race: String, skill_name: String) -> int:
	if skill_name == "swimming":
		return int(RACIAL_SWIM_START.get(race, 0))
	return 0


# The cap a race's character is shown at a level: the level's cap, and never
# less than what the race is born with. A Kel`varath's 25 is above the cap of
# its first four levels (10 to 25); the score stands, and the server adds to it
# only once the level's cap has passed it (level 5, cap 30).
static func get_cap_for_race(race: String, skill_name: String, level: int) -> int:
	return maxi(get_cap(skill_name, level), get_starting_value(race, skill_name))


# A swimmer's share of its run speed at a Swimming skill.
static func swim_speed_share(skill: int) -> float:
	var t := float(clampi(skill, 0, SWIM_SKILL_MAX)) / float(SWIM_SKILL_MAX)
	return lerpf(SWIM_SPEED_SHARE, SWIM_SPEED_SHARE_MASTER, t)
