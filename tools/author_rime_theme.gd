extends SceneTree
# Saves Rime Iron, the game's one UI theme, as the project theme,
# assets/ui/themes/rime_iron.tres, built by RimeTheme from the art agent's kit
# (the pieces in assets/ui/rime/ and the manifest data/rime_kit.json). Run after
# the kit or RimeTheme's mapping changes, then `--import` once:
#   godot --headless --path . -s tools/author_rime_theme.gd

const OUT := "res://assets/ui/themes/rime_iron.tres"


func _initialize() -> void:
	var t := RimeTheme.build(RimeTheme.load_kit())
	if t == null:
		quit(1)
		return
	var err := ResourceSaver.save(t, OUT)
	print("wrote %s (%s)" % [OUT, error_string(err)])
	quit(0 if err == OK else 1)
