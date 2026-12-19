class_name CorpseBody

# Shared dead-body visual for player corpses (scripts/corpse.gd) and slain-
# creature bodies (scripts/loot_bag.gd, when the loot drop came from a kill).
# A body under a travelling cloak, its sword stood at its head with a ribbon that
# shows from a distance, and a billboarded white "<name>'s corpse" nameplate. One
# builder so the two render paths can't drift. A creature with a model of its own
# lies as that model instead (loot_bag.gd), under the same nameplate.

# Builds the body mesh + nameplate as children of `parent` (an Area3D/Node3D).
# Visual only on purpose: each caller still owns its own collider + click
# handling, because a player corpse is owner-gated while a creature body uses
# the loot bag's group loot rights.
static func build(parent: Node3D, display_name: String) -> void:
	var body := PieceModels.instance("body_shroud")
	if body != null:
		# Turned by the name, so it lies the same way for everyone who comes by.
		body.rotation.y = fposmod(display_name.hash() * 0.001, TAU)
		parent.add_child(body)
	plate(parent, display_name)


# The nameplate over a dead body.
static func plate(parent: Node3D, display_name: String) -> void:
	# White "<name>'s corpse", billboarded. Both player and creature bodies use
	# white so they read consistently; the name itself tells them apart.
	var label := Label3D.new()
	label.text = "%s's corpse" % display_name
	label.font_size = 22
	label.outline_size = 6
	label.modulate = Color.WHITE
	label.outline_modulate = Color(0.0, 0.0, 0.0, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.55
	parent.add_child(label)
