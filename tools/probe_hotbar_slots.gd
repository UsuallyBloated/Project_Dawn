extends SceneTree
# Headless probe for what a hotbar slot and a spell gem show as they change,
# with the real hotbar on a level 14 Human Cleric and no server. It checks:
#   - a slot under a cooldown is shaded; turned to another page, where the
#     slot holds something else or nothing, it is not (the shade used to stay
#     on whatever the slot showed next, for good if the cooldown ran out
#     while another page was up); turned back, the running cooldown draws
#     itself again on its next tick;
#   - a spell gem emptied while under a cooldown keeps no shade;
#   - a gem being memorized into is drawn half shown, and when the memorizing
#     ends it is drawn whole again from what the bar really holds (a spell
#     memorized into the gem that already held it left it half shown);
#   - a tooltip never takes the mouse; it sits above a hotbar slot and left
#     of a spell gem, and with the bar against the screen's edge it goes to
#     the slot's other side, never over the slot it describes;
#   - a long description is wrapped between words at the kit's tooltip width,
#     with nothing lost, and a long tooltip shown after a short one is its
#     right size the moment it is shown (a label left to wrap its own text
#     stood four times too tall the first time).
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_hotbar_slots.gd

const HOTBAR_SCRIPT := "res://scripts/hotbar.gd"
const SCREEN := Vector2i(1920, 1080)
const WATCHDOG_SECS := 60.0
const GEM := 1
const LONG_WORDS := "A spear of ice is hurled at the target, dealing heavy cold damage and chilling it to the bone so that it moves more slowly for a short while afterwards."
# The room a tooltip's frame takes round its words, at most.
const TIP_FRAME_ROOM := 48.0

var _fails := 0

func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["OK     " if ok else "FAILED ", what])
	if not ok:
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(WATCHDOG_SECS).timeout.connect(func() -> void:
		print("FAILED  the probe did not finish within %d s" % WATCHDOG_SECS)
		quit(1))

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _run() -> void:
	root.size = SCREEN
	var stats = root.get_node("/root/PlayerStats")
	var spells = root.get_node("/root/Spells")
	var skills = root.get_node("/root/Skills")
	var hotkeys = root.get_node("/root/SocialHotkeys")
	var gems = root.get_node("/root/SpellBar")
	var memorize = root.get_node("/root/Memorize")
	stats.player_name = "Sigrid"
	stats.apply_character("Human", "Cleric", 14)
	stats.character_applied.emit()
	var hotbar: CanvasLayer = (load(HOTBAR_SCRIPT) as GDScript).new()
	root.add_child(hotbar)
	await _frames(3)
	_check(skills.available.size() > 0 and spells.available.size() > 1, "a Cleric has a skill and spells to place")
	var skill: SkillData = skills.available[0]
	var spell: SpellData = spells.available[0]
	var other: SpellData = spells.available[1]

	# ── A hotbar slot's shade belongs to what it shows ───────────────────────
	hotkeys.switch_bank(0)
	hotkeys.set_slot_skill(0, skill)
	await process_frame
	var slot: UISlot = hotbar._hotkey_slots[0]
	hotbar._on_skill_cooldown(skill.skill_name, 6.0, 12.0)
	# (A hotbar slot's label is the skill's name cut to the label's length.)
	_check(skill.skill_name.begins_with(slot.shown_name()) and slot.shown_name() != "" and slot.is_cooling(),
		"a skill under a cooldown shades its slot (\"%s\")" % slot.shown_name())
	hotkeys.switch_bank(1)
	await process_frame
	_check(not slot.is_cooling(), "turned to another page, the slot keeps no shade from the page before")
	hotkeys.switch_bank(0)
	await process_frame
	hotbar._on_skill_cooldown(skill.skill_name, 5.9, 12.0)
	_check(slot.is_cooling(), "turned back, the cooldown still running shades it again on its next tick")
	hotbar._on_skill_cooldown(skill.skill_name, 0.0, 12.0)
	hotkeys.clear_slot(0)

	# ── A spell gem emptied keeps no shade ───────────────────────────────────
	gems.set_slot(GEM, spell.spell_name)
	await process_frame
	var gem: UISlot = hotbar._spell_slots[GEM]
	hotbar._on_spell_cooldown(spell.spell_name, 20.0, 30.0)
	_check(gem.shown_name() == spell.spell_name and gem.is_cooling(), "a spell under a cooldown shades its gem")
	gems.clear_slot(GEM)
	await process_frame
	_check(gem.shown_name() == "" and not gem.is_cooling(), "emptied, the gem keeps no shade")

	# ── A gem memorized into is drawn whole again when it ends ───────────────
	gems.set_slot(GEM, spell.spell_name)
	await process_frame
	memorize.set("_commit_slot", GEM)
	hotbar._on_memorize_started(other, 2.0)
	_check(gem.shown_name() == other.spell_name and gem.picture_alpha() < 0.9,
		"a gem being memorized into shows the new spell half drawn (%.2f)" % gem.picture_alpha())
	# The server's answer changes the bar only when the gem's spell changes;
	# a refusal, or the same spell again, changes nothing and repaints nothing.
	hotbar._on_memorize_completed(other, GEM)
	memorize.set("_commit_slot", -1)
	_check(is_equal_approx(gem.picture_alpha(), 1.0) and gem.shown_name() == spell.spell_name,
		"when the memorizing ends the gem is drawn whole, from what the bar holds (\"%s\", %.2f)" % [gem.shown_name(), gem.picture_alpha()])
	gems.clear_slot(GEM)

	# ── A tooltip never lies over the slot it describes ──────────────────────
	var tip: Control = hotbar._tooltip_panel
	_check(tip.mouse_filter == Control.MOUSE_FILTER_IGNORE, "a tooltip never takes the mouse")
	hotkeys.set_slot_skill(0, skill)
	gems.set_slot(GEM, spell.spell_name)
	await _frames(2)
	hotbar._on_hotkey_hover(0)
	await process_frame
	_check(tip.visible and tip.get_global_rect().end.y <= slot.get_global_rect().position.y,
		"a hotbar slot's tooltip sits above it (%s over %s)" % [tip.get_global_rect(), slot.get_global_rect()])
	var bar: Control = hotbar._hotkey_panel
	bar.position.y = 0.0
	await process_frame
	hotbar._on_hotkey_hover(0)
	await process_frame
	_check(tip.visible and not tip.get_global_rect().intersects(slot.get_global_rect())
			and tip.get_global_rect().position.y >= slot.get_global_rect().end.y,
		"with the bar at the top of the screen it goes under the slot, not over it (%s, slot %s)" % [tip.get_global_rect(), slot.get_global_rect()])
	hotbar._on_spell_hover(GEM)
	await process_frame
	_check(tip.visible and tip.get_global_rect().end.x <= gem.get_global_rect().position.x,
		"a spell gem's tooltip sits to its left (%s, gem %s)" % [tip.get_global_rect(), gem.get_global_rect()])
	var gem_bar: Control = hotbar._spell_panel
	gem_bar.position.x = 0.0
	await process_frame
	hotbar._on_spell_hover(GEM)
	await process_frame
	_check(tip.visible and not tip.get_global_rect().intersects(gem.get_global_rect())
			and tip.get_global_rect().position.x >= gem.get_global_rect().end.x,
		"with the gems at the left of the screen it goes to the gem's right, not over it (%s, gem %s)" % [tip.get_global_rect(), gem.get_global_rect()])

	# ── A long tooltip wraps, and is its right size the moment it is shown ───
	var label: Label = hotbar._tooltip_label
	var widest: float = bar.TOOLTIP_WRAP_WIDTH
	var words: String = spell.description
	spell.description = LONG_WORDS
	hotbar._on_spell_hover(GEM)
	var lines := label.text.split("\n")
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var widest_line := 0.0
	for line in lines:
		widest_line = maxf(widest_line, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
	_check(lines.size() >= 5 and widest_line <= widest and tip.size.x <= widest + TIP_FRAME_ROOM,
		"a long description is wrapped (%d lines, the widest %.0f of %.0f px, the tooltip %.0f wide)" % [lines.size(), widest_line, widest, tip.size.x])
	_check(label.text.replace("\n", " ").contains(LONG_WORDS), "and none of its words are lost at the breaks")
	spell.description = words
	label.text = "Short"
	bar.show_tooltip_beside(tip, slot)
	await _frames(2)
	label.text = "A name\n" + LONG_WORDS
	bar.show_tooltip_beside(tip, slot)
	var at_once: Vector2 = tip.size
	await _frames(2)
	_check(at_once.is_equal_approx(tip.get_combined_minimum_size()) and at_once.is_equal_approx(tip.size)
			and at_once.x <= widest + TIP_FRAME_ROOM,
		"a long tooltip after a short one is its right size the moment it is shown (%s at once, %s settled)" % [at_once, tip.get_combined_minimum_size()])

	hotkeys.clear_slot(0)
	gems.clear_slot(GEM)

	print("ALL OK" if _fails == 0 else "%d FAILED" % _fails)
	quit(1 if _fails > 0 else 0)
