class_name ToolRun
# Whether this run was started with a script of its own (godot -s tools/...:
# every check, probe and screenshot), and where such a run may write.
#
# A tool run loads the same autoloads the game does, in the same user://
# folder. It reads the player's files as the game does and must never write
# them: a probe that binds a key, fills a hotbar slot or plays a login
# through would otherwise leave that in the player's own files, and every
# run would start the player's debug.log over. So everything that writes a
# file for the player asks path() where to write.

const SUFFIX := "_tool_run"

# The main loop is the tool's own script in such a run; in the game it has
# none.
static func is_one() -> bool:
	var loop := Engine.get_main_loop()
	return loop != null and loop.get_script() != null

# Where a write to `player_path` goes: there in the game, to a scratch file
# beside it in a tool run (user://settings.cfg, user://settings_tool_run.cfg).
static func path(player_path: String) -> String:
	if not is_one():
		return player_path
	return "%s%s.%s" % [player_path.get_basename(), SUFFIX, player_path.get_extension()]
