class_name RaceModel

# Per-race visual model overrides for the player capsule.
#
# The player and every remote player are authored in their scenes as a plain
# 2 m capsule "Visual" MeshInstance3D. When a race has a custom model listed
# here, apply() hides that capsule mesh and mounts the imported model in its
# place. Races absent from MODELS keep the capsule, so this grows one race at
# a time without touching the scenes.
#
# The model is purely cosmetic: collision, camera height, targeting and
# nameplates still use the capsule, so per-race collision/camera tuning is a
# separate pass (see docs/reference/creature_heights.md).
#
# A model that was built with animation clips (tools/blender/build_gnome_anims.py)
# has a notes file beside it, `<model>_anim.tres`, written by the same build.
# apply() hands it to a RaceAnimator, which plays the clips from how the body
# moves; nothing in the player or remote-player scripts has to know.

# Which way models face: every model is built facing Blender's Front view and
# exported as glTF, which puts its face toward +Z (glTF's forward, and what
# Meshy's rigging expects). Characters here move toward -Z (player.gd: forward
# is -basis.z), so apply() turns every model around once. No model needs
# rotating in Blender.
const MODEL_FACING_YAW: float = PI

# Fields per race:
#   scene      - imported glb (a PackedScene under res://assets/models/...).
#   anim       - the model's notes file, for a model built with clips. Its
#                `feet_y` and `clips` metadata come from the build, so neither
#                is copied into this table by hand.
#   feet_y     - for a model with no notes file: its lowest point in its own
#                space (metres, usually negative). apply() lifts the model by
#                -feet_y so the feet rest on the ground instead of sinking or
#                floating.
#   yaw        - extra Y rotation (radians) on top of MODEL_FACING_YAW, for a
#                model that was not exported facing Blender's Front view.
#   hide_nodes - child nodes to hide, e.g. modeling scaffolds exported
#                alongside the body (reference planes, blockout frameworks).
const MODELS: Dictionary = {
	"Gnome": {
		"scene": "res://assets/models/characters/gnome/gnome.glb",
		"anim": "res://assets/models/characters/gnome/gnome_anim.tres",
		"yaw": 0.0,
	},
}

# Swap the scene's default capsule (`mount`, a MeshInstance3D) for `race`'s
# custom model. No-op for races without an entry. The model is parented under
# `mount` so the player's first-person hide (mount.visible = false) cascades to
# it; because `mount` sits at the capsule's centre we subtract mount.position.y
# so the model still lands feet-on-ground in world space. Returns the model's
# animator (which the body tells about jumps), or null for a model without
# clips or a race that keeps the capsule.
static func apply(mount: MeshInstance3D, race: String) -> RaceAnimator:
	if mount == null:
		return null
	var cfg: Dictionary = MODELS.get(race, {})
	if cfg.is_empty():
		return null
	var packed: PackedScene = load(cfg["scene"])
	if packed == null:
		push_warning("RaceModel: could not load %s for race %s" % [cfg["scene"], race])
		return null

	var notes: Resource = null
	if cfg.has("anim"):
		notes = load(cfg["anim"])
		if notes == null:
			push_warning("RaceModel: could not load %s for race %s" % [cfg["anim"], race])
	var feet_y: float = float(cfg.get("feet_y", 0.0))
	if notes != null:
		feet_y = float(notes.get_meta("feet_y", feet_y))

	# Keep the capsule node (its .visible drives first-person hiding) but stop
	# it drawing, then ride the model in as its child.
	mount.mesh = null
	var inst: Node3D = packed.instantiate()
	inst.position.y = -feet_y - mount.position.y
	inst.rotation.y = MODEL_FACING_YAW + float(cfg.get("yaw", 0.0))
	mount.add_child(inst)
	for part: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		for s in part.mesh.get_surface_count():
			RoomShade.ready(part.mesh.surface_get_material(s))

	for node_name in cfg.get("hide_nodes", []):
		var node: Node = inst.get_node_or_null(NodePath(node_name))
		if node is Node3D:
			(node as Node3D).visible = false

	if notes != null:
		return RaceAnimator.attach(inst, notes)
	return null
