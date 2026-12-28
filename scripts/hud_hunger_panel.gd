extends DraggablePanel

# The hunger window (docs/design/food_and_water.md section 8): two rows, a
# mark and a bar each, for the local player's food and water, on a small
# plate under the player frame (scenes/hud_hunger_panel.tscn). The server owns
# the counters and the rule (no food, no HP regen; no water, no mana regen);
# this panel only draws them. It is fed by Net.world_hunger, which the server
# sends on entering the world, after any eat or drink, on a stage change, on
# death and respawn, and about once a minute; between sends the bars run down
# at the rate the server gave, so they move smoothly and the next send only
# corrects drift. Hidden until the first update, so it never shows an empty
# window.

# Must match HUNGRY_AT_SECS in the server's world/hunger.rs (twelve 144 s
# units): the bar turns amber when the server would say "You are hungry."
const HUNGRY_AT_SECS := 1728.0
# How close to the cap counts as full when a hand-eat is asked for. The
# server refuses within half a second of the cap; the client's bar can trail
# the server by a round trip of drain, so it allows a little more.
const FULL_MARGIN_SECS := 2.0
const TOOLTIP_REFRESH_SECS := 1.0
const FLASH_SECS := 0.18

const C_FLASH := Color(1.6, 1.6, 1.6)
# A bar's stage: fed is green, hungry (the server would say so) amber, out
# red. The fills are the kit's own, so a stage is a change of fill.
enum Stage { FED, HUNGRY, OUT }

@onready var _food_bar: ProgressBar = $Frame/FoodRow/FoodBar
@onready var _drink_bar: ProgressBar = $Frame/DrinkRow/DrinkBar
@onready var _food_mark: TextureRect = $Frame/FoodRow/FoodMark
@onready var _drink_mark: TextureRect = $Frame/DrinkRow/DrinkMark

var _hunger: float = 0.0
var _thirst: float = 0.0
var _cap: float = 1.0
var _rate: float = 0.0
var _tooltip_timer: float = 0.0
# The stage each bar is drawn in (-1: not drawn yet).
var _food_stage := -1
var _drink_stage := -1


func _ready() -> void:
	visible = false
	_food_mark.texture = Glyphs.status("food")
	_drink_mark.texture = Glyphs.status("water")
	Net.world_hunger.connect(apply_update)
	Net.hand_eat_requested.connect(_on_hand_eat_requested)


## Adopt the server's values. Public so a headless probe can drive it.
func apply_update(hunger_secs: float, thirst_secs: float, cap_secs: float, drain_per_sec: float) -> void:
	_hunger = maxf(hunger_secs, 0.0)
	_thirst = maxf(thirst_secs, 0.0)
	_cap = maxf(cap_secs, 1.0)
	_rate = maxf(drain_per_sec, 0.0)
	visible = true
	_redraw()
	_refresh_tooltips()


func _process(delta: float) -> void:
	if not visible:
		return
	if _rate > 0.0:
		_hunger = maxf(_hunger - _rate * delta, 0.0)
		_thirst = maxf(_thirst - _rate * delta, 0.0)
		_redraw()
	_tooltip_timer += delta
	if _tooltip_timer >= TOOLTIP_REFRESH_SECS:
		_tooltip_timer = 0.0
		_refresh_tooltips()


func _redraw() -> void:
	_food_bar.value = 100.0 * _hunger / _cap
	_drink_bar.value = 100.0 * _thirst / _cap
	var food_stage := stage_of(_hunger)
	if food_stage != _food_stage:
		_food_stage = food_stage
		UITheme.style_bar(_food_bar, _stage_colour(food_stage), false)
	var drink_stage := stage_of(_thirst)
	if drink_stage != _drink_stage:
		_drink_stage = drink_stage
		UITheme.style_bar(_drink_bar, _stage_colour(drink_stage), false)


func _refresh_tooltips() -> void:
	_food_bar.tooltip_text = describe(_hunger, _rate, true)
	_drink_bar.tooltip_text = describe(_thirst, _rate, false)
	_food_mark.tooltip_text = _food_bar.tooltip_text
	_drink_mark.tooltip_text = _drink_bar.tooltip_text


static func stage_of(secs: float) -> int:
	if secs <= 0.0:
		return Stage.OUT
	if secs < HUNGRY_AT_SECS:
		return Stage.HUNGRY
	return Stage.FED


static func _stage_colour(stage: int) -> Color:
	match stage:
		Stage.OUT: return UITheme.C_BAR_HP
		Stage.HUNGRY: return UITheme.C_BAR_XP
		_: return UITheme.C_BAR_STAMINA


## The stage each bar is drawn in, food then water (the probes read this).
func shown_stages() -> PackedInt32Array:
	return PackedInt32Array([_food_stage, _drink_stage])


## The hover text: the stage in words and the real time left at this rate.
static func describe(secs: float, rate: float, is_food: bool) -> String:
	if secs <= 0.0:
		return "Out of food" if is_food else "Out of water"
	var left := ""
	if rate > 0.0:
		left = _duration_text(secs / rate)
	if secs < HUNGRY_AT_SECS:
		var stage := "Hungry" if is_food else "Thirsty"
		return "%s, %s left" % [stage, left] if left != "" else stage
	return "Fed, about %s" % left if left != "" else "Fed"


static func _duration_text(real_secs: float) -> String:
	var minutes := int(ceil(real_secs / 60.0))
	if minutes < 60:
		return "%d min" % minutes
	return "%d h %d min" % [floori(minutes / 60.0), minutes % 60]


## A hand-eat asked for while the bar is full: the server will refuse with
## EQ's "you would explode" line, and the bar flashes so the eye finds why.
func _on_hand_eat_requested(is_food: bool, is_drink: bool) -> void:
	if not visible:
		return
	if is_food and _hunger >= _cap - FULL_MARGIN_SECS:
		_flash(_food_bar)
	if is_drink and _thirst >= _cap - FULL_MARGIN_SECS:
		_flash(_drink_bar)


func _flash(bar: ProgressBar) -> void:
	var tween := create_tween()
	for i in 2:
		tween.tween_property(bar, "modulate", C_FLASH, FLASH_SECS)
		tween.tween_property(bar, "modulate", Color.WHITE, FLASH_SECS)
