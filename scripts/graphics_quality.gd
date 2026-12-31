class_name GraphicsQuality
extends RefCounted

# The graphics quality setting (Options, Graphics): its three levels, and
# everything each of them sets. GameSettings keeps which one is in force;
# scripts/zone/zone_light.gd puts it on the zone.
#
#   Low     for a graphics chip built into the processor: the sun's shadows end
#           nearer and are drawn coarser, the lamps cast none, and the mist is
#           worked out in bigger cells;
#   Medium  the game as it was made to look;
#   High    for a strong card: daylight and lamplight thrown back by the walls and
#           the ground, and shade in the corners.
#
# A level changes how light and shade are worked out and never what can be seen:
# the mist is as thick, the grass as high and everything drawn from as far off at
# each of them, or turning the setting down would show one player what is hidden
# from another.
#
# What each costs, by card and by place: docs/design/lighting_research.md.

enum { LOW, MEDIUM, HIGH }

const NAMES: PackedStringArray = ["Low", "Medium", "High"]

# By level, and each says all of it, since any may follow any:
#   sun_splits    how many pieces the sun's shadow is cut into, the nearest finest
#   sun_reach     how many metres off it ends
#   sun_map       how many texels a side it is drawn on
#   sun_width     the sun's width in degrees: a shadow's edge blurs with it, the
#                 further what throws it stands off
#   lamp_shadows  how many lamps cast one (scripts/zone/lamp_walls.gd)
#   mist_cells    the cells the mist is worked out in: across the screen, and deep
#   corners       shade where surfaces meet (screen-space ambient occlusion)
#   bounce        light thrown back by what it falls on (SDFGI)
const LEVELS: Array[Dictionary] = [
	{"sun_splits": 2, "sun_reach": 160.0, "sun_map": 2048, "sun_width": 0.0,
		"lamp_shadows": 0, "mist_cells": Vector2i(32, 48), "corners": false, "bounce": false},
	{"sun_splits": 4, "sun_reach": 320.0, "sun_map": 4096, "sun_width": 0.05,
		"lamp_shadows": 32, "mist_cells": Vector2i(64, 64), "corners": false, "bounce": false},
	{"sun_splits": 4, "sun_reach": 320.0, "sun_map": 4096, "sun_width": 0.05,
		"lamp_shadows": 32, "mist_cells": Vector2i(64, 64), "corners": true, "bounce": true},
]


# Where a player starts who has never chosen.
static func first_choice() -> int:
	return first_for(RenderingServer.get_video_adapter_type())


# The level to start at on a kind of graphics card (RenderingDevice.DeviceType).
static func first_for(kind: int) -> int:
	return LOW if kind in [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU] else MEDIUM


# A saved choice as a level: whatever is not one is no choice at all.
static func from_saved(saved: Variant) -> int:
	if saved is int and saved >= LOW and saved <= HIGH:
		return saved
	return first_choice()


# The graphics card in one line, for debug.log.
static func card_line() -> String:
	var kind := "of a kind not told"
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU: kind = "built into the processor"
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU: kind = "a card of its own"
		RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU: kind = "virtual"
		RenderingDevice.DEVICE_TYPE_CPU: kind = "none, the processor draws"
	var named := RenderingServer.get_video_adapter_name()
	if named == "":
		return "Graphics card: none (no window)"
	return "Graphics card: %s (%s), %s %s" % [named, kind, RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version()]
