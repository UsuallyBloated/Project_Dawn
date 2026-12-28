extends SceneTree
# Writes one scene per ready-made asset into assets/placeable/, for dragging
# into scenes/zone/valley.tscn in the editor (docs/reference/placing_assets.md).
# Run it after tools/install_pieces.py brings a new asset:
#
#   godot --headless --path . -s tools/make_placeables.gd

const DIR := "res://assets/placeable"


func _initialize() -> void:
	var wanted := {}
	for asset in ZoneAssets.names():
		var node := Node3D.new()
		node.name = asset.to_pascal_case()
		node.set_script(load("res://scripts/zone/placed_asset.gd"))
		node.set("asset", asset)
		var packed := PackedScene.new()
		packed.pack(node)
		var path := "%s/%s.tscn" % [DIR, asset]
		wanted[asset + ".tscn"] = true
		if ResourceSaver.save(packed, path) != OK:
			printerr("could not write %s" % path)
			quit(1)
			return
		node.free()
	for old in DirAccess.get_files_at(DIR):
		if not wanted.has(old):
			DirAccess.remove_absolute("%s/%s" % [DIR, old])
	print("%d placeable assets in %s" % [wanted.size(), DIR])
	quit(0)
