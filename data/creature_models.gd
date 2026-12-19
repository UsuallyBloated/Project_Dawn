class_name CreatureModels

# Which model each creature wears: the mob's name as the server sends it, to a
# model in assets/models/creatures, a picture in assets/textures/creatures (the
# coat) and how much larger or smaller than made it stands. The models' own
# heights, clips and speeds are CreatureClips. A creature with no entry keeps
# the capsule. What a creature looks like is only looks: its reach, its speed
# and where it stands are the server's.
#
# "attack" names the model's attack clip where it has more than one.
# "tint" colours the coat. "stand_in" marks a creature borrowing another's
# model until its own is made (docs/design/world_art_list.md).

const ALL := {
	# Wolves: one body, six coats.
	"Grey Wolf": {"model": "wolf", "coat": "grey_wolf", "scale": 0.92},
	"Prairie Wolf": {"model": "wolf", "coat": "prairie_wolf", "scale": 0.95},
	"Timber Wolf": {"model": "wolf", "coat": "timber_wolf", "scale": 1.0},
	"Greywood Wolf": {"model": "wolf", "coat": "greywood_wolf", "scale": 1.04},
	"Hill Wolf": {"model": "wolf", "coat": "hill_wolf", "scale": 1.08},
	"Dire Wolf": {"model": "wolf", "coat": "dire_wolf", "scale": 1.18},
	"Rotfang": {"model": "rotfang", "coat": "rotfang"},
	# The Beast Master's warder.
	"Wolf": {"model": "wolf", "coat": "timber_wolf", "scale": 1.0},

	"Field Rat": {"model": "field_rat", "coat": "field_rat"},
	"Plague Rat": {"model": "plague_rat", "coat": "plague_rat", "scale": 1.3},

	"Black Bear": {"model": "black_bear", "coat": "black_bear"},
	"Brown Bear": {"model": "brown_bear", "coat": "brown_bear"},
	"Greywood Bear": {"model": "brown_bear", "coat": "brown_bear", "scale": 1.06, "tint": Color(0.72, 0.70, 0.70)},
	"Grizzly Bear": {"model": "brown_bear", "coat": "brown_bear", "scale": 1.2, "tint": Color(1.0, 0.94, 0.84)},
	"Wild Boar": {"model": "boar", "coat": "wild_boar"},

	"Bat": {"model": "bat", "coat": "cave_bat", "scale": 0.85},
	"Cave Bat": {"model": "bat", "coat": "cave_bat"},
	"Sable": {"model": "sable", "coat": "sable"},

	"Giant Spider": {"model": "spider", "coat": "giant_spider"},
	"Ancient Crawler": {"model": "spider", "coat": "giant_spider", "scale": 1.9, "tint": Color(0.62, 0.60, 0.64), "stand_in": true},

	"Grass Snake": {"model": "grass_snake", "coat": "grass_snake"},
	"Prairie Adder": {"model": "viper", "coat": "prairie_adder"},
	"Rock Adder": {"model": "viper", "coat": "prairie_adder", "tint": Color(0.72, 0.72, 0.76)},
	"Forest Viper": {"model": "viper", "coat": "prairie_adder", "scale": 1.1, "tint": Color(0.58, 0.80, 0.50)},
	"Rock Viper": {"model": "viper", "coat": "prairie_adder", "scale": 1.3, "tint": Color(0.62, 0.56, 0.54)},

	"Decrepit Skeleton": {"model": "decrepit", "coat": "decrepit", "attack": "attack_claw"},
	"Rotting Skeleton": {"model": "rotting", "coat": "rotting", "attack": "attack_swing"},
	"Skeleton Champion": {"model": "champion", "coat": "champion", "attack": "attack_swing", "scale": 1.08},
	# The Necromancer's summons.
	"Skeletal Warrior": {"model": "rotting", "coat": "rotting", "attack": "attack_swing"},

	"Plagued Zombie": {"model": "plagued", "coat": "plagued"},
	"Barrow Zombie": {"model": "barrow", "coat": "barrow"},
	"The Undying": {"model": "barrow", "coat": "barrow", "scale": 1.3, "tint": Color(0.74, 0.80, 0.72), "stand_in": true},
	"Bone Colossus": {"model": "bone_colossus", "coat": "bone_colossus"},

	"Wandering Shade": {"model": "wandering_shade", "coat": "wandering_shade"},
	"Barrow Shade": {"model": "barrow_shade", "coat": "barrow_shade"},
	"Ancient Wraith": {"model": "ancient_wraith", "coat": "ancient_wraith"},

	"Gnoll Raider": {"model": "raider", "coat": "raider"},
	"Gnoll Brute": {"model": "brute", "coat": "brute", "scale": 1.1},
	"Greth Bonecrusher": {"model": "brute", "coat": "brute", "scale": 1.35, "tint": Color(0.86, 0.74, 0.66), "stand_in": true},
}


# The entry for a creature's name, or {} when it has none. A named mob's name
# carries a title after it ("Sable the Dark"), so a name that begins with an
# entry's counts as it.
static func entry(creature_name: String) -> Dictionary:
	if ALL.has(creature_name):
		return ALL[creature_name]
	for known in ALL:
		if creature_name.begins_with(known + " ") or creature_name.begins_with(known + ","):
			return ALL[known]
	return {}
