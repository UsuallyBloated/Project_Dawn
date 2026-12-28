class_name BuffIcon
extends VBoxContainer
# One buff or debuff, as every strip shows it (the player's buffs, the
# player's debuffs, the target frame's row): the kit's buff frame with the
# picture of the spell or skill that gave it, and under the frame the time it
# has left. Built once here so the three strips cannot drift apart.
#
# A buff with no picture of its own (a state the server names, such as
# "Mesmerized") wears the status glyph of that name, and one with neither
# shows its initials. The full name is the tooltip. A harmful one has its
# frame tinted and its time in the warning colour.

const SIZE := 40.0
# The picture sits inside the frame's rail.
const INSET := 4.0
const TIME_FONT_SIZE := 14
# How tall one row of icons is with its line of time under it (what a second
# strip keeps clear of the first).
const ROW_HEIGHT := 60.0
const LETTERS_FONT_SIZE := 14
const FRAME := &"BuffFrame"
# At or past this many seconds a buff has no end to count down to (the
# server's "until removed": Lich Form).
const NO_END_SECS := 99999.0
const HARM_TINT := Color(1.0, 0.62, 0.58)

var buff_name := ""
var _frame: Panel
var _picture: TextureRect
var _letters: Label
var _time: Label

func _init() -> void:
	add_theme_constant_override("separation", 0)
	# PASS: the tooltip shows, and a drag that starts on an icon still moves
	# the strip it sits in.
	mouse_filter = Control.MOUSE_FILTER_PASS

	_frame = Panel.new()
	_frame.custom_minimum_size = Vector2(SIZE, SIZE)
	_frame.theme_type_variation = FRAME
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)

	_picture = TextureRect.new()
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.offset_left = INSET
	_picture.offset_top = INSET
	_picture.offset_right = -INSET
	_picture.offset_bottom = -INSET
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_picture)

	_letters = Label.new()
	_letters.set_anchors_preset(Control.PRESET_FULL_RECT)
	_letters.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letters.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_letters.add_theme_font_size_override("font_size", LETTERS_FONT_SIZE)
	_letters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letters.visible = false
	_frame.add_child(_letters)

	_time = Label.new()
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.add_theme_font_size_override("font_size", TIME_FONT_SIZE)
	_time.theme_type_variation = &"DimLabel"
	_time.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_time)

# What this icon is: the buff's name as the server or the buff book has it,
# and whether it harms its bearer.
func show_buff(shown_name: String, harmful: bool = false) -> void:
	buff_name = shown_name
	tooltip_text = shown_name
	var picture := picture_for(shown_name)
	_picture.texture = picture
	_letters.text = initials(shown_name)
	_letters.visible = picture == null
	_frame.self_modulate = HARM_TINT if harmful else Color.WHITE
	if harmful:
		_time.add_theme_color_override("font_color", UITheme.palette_colour("warning"))
	else:
		_time.remove_theme_color_override("font_color")

# The seconds left. Nothing is shown for a buff with no end, or one whose
# time is not known.
func set_time(remaining: float) -> void:
	_time.text = time_text(remaining)

# A word in place of the time (a shield's points left, "On").
func set_note(text: String) -> void:
	_time.text = text

func shown_time() -> String:
	return _time.text

func has_picture() -> bool:
	return _picture.texture != null

func shown_letters() -> String:
	return _letters.text if _letters.visible else ""

# The picture for a buff's name: the spell's or the skill's, else the status
# glyph of that name ("Mesmerized", "Rooted"), else none.
static func picture_for(shown_name: String) -> Texture2D:
	var picture := Icons.buff(shown_name)
	if picture != null:
		return picture
	return Glyphs.status(Glyphs.glyph_id(shown_name))

# Short enough for the frame and still told apart: a name of several words
# becomes the initials of its significant words ("Spirit of Wolf" is "SW",
# "Spirit of the Bear" is "SB"), a single word its first four letters, and a
# rank ("Rk. II") is left off.
const SMALL_WORDS := ["of", "the", "a", "an"]

static func initials(shown_name: String) -> String:
	var base := shown_name
	var rank := base.find(" Rk.")
	if rank != -1:
		base = base.substr(0, rank)
	var significant := PackedStringArray()
	for w in base.split(" ", false):
		if not (w.to_lower() in SMALL_WORDS):
			significant.append(w)
	if significant.size() >= 2:
		var out := ""
		for w in significant:
			out += w.substr(0, 1).to_upper()
		return out.left(4)
	return base.left(4)

# 27 minutes reads "27m", not "1620s"; under a minute, seconds.
static func time_text(remaining: float) -> String:
	if remaining <= 0.0 or remaining >= NO_END_SECS:
		return ""
	return "%dm" % ceili(remaining / 60.0) if remaining >= 60.0 else "%ds" % ceili(remaining)
