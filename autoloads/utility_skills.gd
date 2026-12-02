extends PassiveSkillTracker

# The utility skills' scores (Swimming), as the server holds them: the fourth
# passive tracker beside WeaponSkills, ArmorSkills and CastingSkills. The
# server runs every roll (a Swimming roll per six seconds of swimming that
# moved the body); this mirrors the scores for the character window, the
# chat's skill-up line and the body's own swim speed (scripts/player.gd).

const KIND_UTILITY := 3

# The race decides what a skill starts at, and so the least its cap reads.
var _race: String = ""

func _ready() -> void:
	super._ready()
	Net.world_skill_progress_update.connect(_on_skill_progress_update)
	Net.world_utility_skill_snapshot.connect(_on_utility_skill_snapshot)

func _on_skill_progress_update(kind: int, key: String, new_score: int) -> void:
	if kind != KIND_UTILITY:
		return
	apply_remote_score(key, new_score)

func _on_utility_skill_snapshot(keys: PackedStringArray, scores: PackedInt32Array) -> void:
	var entries: Dictionary = {}
	for i in keys.size():
		entries[keys[i]] = scores[i]
	apply_remote_snapshot(entries)

func initialize(race: String, level: int) -> void:
	_race = race
	_level = level
	_skills.clear()
	for skill in UtilitySkillDefinitions.ALL:
		_skills[skill] = UtilitySkillDefinitions.get_starting_value(race, skill)

func get_cap(skill_name: String) -> int:
	return UtilitySkillDefinitions.get_cap_for_race(_race, skill_name, _level)

# A swimmer's share of its run speed: what the server moves it at.
func swim_speed_share() -> float:
	return UtilitySkillDefinitions.swim_speed_share(get_current("swimming"))
