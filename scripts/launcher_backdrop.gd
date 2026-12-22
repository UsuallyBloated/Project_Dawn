class_name LauncherBackdrop
extends Control
# What stands behind the launcher's panel (the login, character and lobby
# screens): the painting of the game where the build has one, a night sky
# with the first light at its foot until then; a scrim that darkens the side
# the panel stands on so the panel reads over any picture; and the game's
# name at the top left: the painted wordmark where the build has one, else
# the game's own logo in a small frame, else the name in the banner type.
# The build's stamp stands at the bottom right of every launcher screen, so
# a tester's screenshot says which build it is.
#
# The pictures are optional files: the screens work without them, and a
# build picks them up by their being there.

const PICTURE := "res://assets/ui/login/backdrop.png"
const WORDMARK := "res://assets/ui/login/wordmark.png"
const LOGO := "res://assets/ui/PD_Logo_discord_icon.png"
const GAME_NAME := "PROJECT DAWN"
# The fallback sky, top to foot: where each palette shade sits, and the
# first light under them.
const SKY_STOPS := [0.0, 0.55, 0.82, 0.94, 1.0]
const SKY_ROLES := ["well", "panel", "button"]
const FIRST_LIGHT := [Color(0.48, 0.36, 0.26), Color(0.78, 0.56, 0.32)]
const SKY_SHADE := 0.75
# The scrim: clear at the left, this dark at the right.
const SCRIM_ALPHA := 0.78
const SCRIM_FROM := 0.35
# The wordmark's width on the launcher's canvas.
const WORDMARK_WIDTH := 300.0
# The stamp's tint: quiet for a build that knows what it is, amber for a
# debug export (testers should never hold one), red for one with no stamp.
const STAMP_PLAIN := Color(1, 1, 1, 0.55)
const STAMP_DEBUG := Color(1, 0.75, 0.3)
const STAMP_MISSING := Color(1, 0.35, 0.35)
const STAMP_MISSING_TEXT := "UNSTAMPED BUILD"

@onready var _picture: TextureRect = $Picture
@onready var _scrim: TextureRect = $Scrim
@onready var _wordmark: TextureRect = $Wordmark
@onready var _logo: Control = $Logo
@onready var _logo_picture: TextureRect = $Logo/Picture
@onready var _name: Label = $Name
@onready var _stamp: Label = $Stamp

func _ready() -> void:
	_show_build_stamp()
	_picture.texture = _optional(PICTURE)
	if _picture.texture == null:
		_picture.texture = _sky()
		_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_scrim.texture = _scrim_texture()
	var mark := _optional(WORDMARK)
	if mark != null:
		_wordmark.texture = mark
		_wordmark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_wordmark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		_wordmark.size = Vector2(WORDMARK_WIDTH, WORDMARK_WIDTH * float(mark.get_height()) / float(mark.get_width()))
		_wordmark.visible = true
		return
	var logo := _optional(LOGO)
	if logo != null:
		_logo_picture.texture = logo
		_logo.visible = true
	else:
		_name.text = GAME_NAME
		_name.visible = true

# A build that cannot identify itself is a real problem, not a cosmetic one:
# it means the export plugin did not run, and every stamp triage would trust
# is absent. So it shouts rather than showing a blank.
func _show_build_stamp() -> void:
	if not BuildInfo.is_trustworthy():
		_stamp.text = STAMP_MISSING_TEXT
		_stamp.modulate = STAMP_MISSING
		return
	_stamp.text = BuildInfo.short()
	_stamp.modulate = STAMP_DEBUG if BuildInfo.is_debug_export() else STAMP_PLAIN

func _optional(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

# A night sky in the UI's own shades with the first light at its foot.
func _sky() -> GradientTexture2D:
	var colours := PackedColorArray()
	for role: String in SKY_ROLES:
		colours.append(UITheme.palette_colour(role).darkened(1.0 - SKY_SHADE) if role == "button" else UITheme.palette_colour(role))
	colours.append_array(PackedColorArray(FIRST_LIGHT))
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(SKY_STOPS)
	gradient.colors = colours
	var sky := GradientTexture2D.new()
	sky.gradient = gradient
	sky.fill_from = Vector2(0.0, 0.0)
	sky.fill_to = Vector2(0.0, 1.0)
	return sky

func _scrim_texture() -> GradientTexture2D:
	var dark := UITheme.palette_colour("well")
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, SCRIM_FROM, 1.0])
	gradient.colors = PackedColorArray([Color(dark, 0.0), Color(dark, 0.0), Color(dark, SCRIM_ALPHA)])
	var scrim := GradientTexture2D.new()
	scrim.gradient = gradient
	scrim.fill_from = Vector2(0.0, 0.0)
	scrim.fill_to = Vector2(1.0, 0.0)
	return scrim

# Whether the painting is in the build, and what the stamp reads (the probes
# read these).
func has_painting() -> bool:
	return ResourceLoader.exists(PICTURE)

func shown_stamp() -> String:
	return _stamp.text
