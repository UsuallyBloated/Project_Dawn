# Builds the gnome's animated model for the game from the gnome's rigged .blend.
#
#   blender --background --factory-startup --disable-autoexec --python-exit-code 1 \
#       <Project_Dawn_Source>/models/characters/gnome/gnome.blend \
#       --python tools/blender/build_gnome_anims.py -- [out.glb] [--blend copy.blend]
#
# It opens the rig file read-only in effect: the clips are keyed in memory and the file it
# was started on is never saved. It writes:
#
#   out.glb          the body skinned to the rig's deform bones, with one animation per
#                    clip of gnome_clips.py (default: assets/models/characters/gnome/gnome.glb)
#   out_anim.tres    beside it: what the game needs to know about the clips that the glTF
#                    cannot carry (which loop, how fast each gait covers ground and from what
#                    speed it is used, which loops are a gait run to one side and how far
#                    round, which one-shots are a gait's own jump and where in its stride each
#                    begins and ends, which are a stand's looks and shifts of weight, which
#                    loops are a turn on the spot and how far round one loop brings him, which
#                    one-shots close a turn, from where in its loop and into which stand) and where
#                    the model's feet are, so no number is copied by hand into the game's code
#   copy.blend       only with --blend: a copy of the rig file with the clips in it, one NLA
#                    track each, to open and look at. Script output; never edit it by hand.
#
# Before it exports, every clip is checked against the things that went wrong while the run
# was being tuned: a leg stretched past its length, a planted foot off the ground or under
# it, a knee bowed off the line from hip to foot, a hand sunk into the body, a loop whose end
# does not meet its start; a running jump that does not begin and end in the run's own pose;
# a foot that moves over the ground while he turns on the spot, or while it is down in the
# steps that end a turn; a close that does not begin in the turn's pose and end in the stand's;
# and, in the jumps, any piece of the body held still for more than two frames
# (`check_alive`). A failed check stops the build with exit code 1.

import argparse
import json
import math
import os
import shutil
import struct
import sys
import tempfile

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gnome_clips as clips  # noqa: E402
from anim_measure import Measure, half_frames  # noqa: E402
from rigify_keys import Rig, find_character, rz  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DEFAULT_OUT = os.path.join(REPO, "assets", "models", "characters", "gnome", "gnome.glb")

LEG_LIMIT = 0.985        # a leg may straighten this far; past 1.0 Rigify stretches it
GROUND_SLACK = 0.004     # metres a planted foot may sit off the soles' level
KNEE_SLACK = 0.008       # metres a running knee may sit off the hip-to-ankle line
CLIP_SLACK = 0.001       # metres an arm may sink into the body
RIDE_SLACK = 0.02        # metres the seat may sit off the saddle, and the knees in from its sides
LEG_CLIP_SLACK = 0.002   # metres one lower leg may press into the other (cross-legged, they touch)
PLANT_SLACK = 0.001      # metres a hand held on the ground may move
TWIST_JUMP_LIMIT = 45.0  # degrees the bone halfway down a thigh may turn in half a frame (a flip is 60 to 150)
LOOP_SLACK = 0.0005      # metres any joint may differ between a loop's two ends
TURNED_SLACK = 0.001     # metres a leg joint of a gait run to one side may sit off the gait's own, carried round
TURN_SLIP = 0.0005       # metres a foot on the ground may move over it while he turns on the spot
TURN_STEP = 0.02         # metres a stepping foot must clear the ground by, turning on the spot
CLOSE_DOWN = 0.001       # metres off the ground under which a foot is down, in a turn's close
SEAT_PARTS = ("DEF-spine", "DEF-pelvis", "DEF-thigh")   # what he sits on
LYING = 0.30             # metres over the ground under which the top of the head of a body that lies is
STILL = 0.003            # metres: a piece neither of whose ends gets this far from where it was is still
STILL_FRAMES = 2         # and no piece of the jump may be still for more frames than this in a row


class Checks:
    def __init__(self):
        self.failed = 0

    def need(self, ok, what):
        print(("ok    " if ok else "FAIL  ") + what)
        self.failed += 0 if ok else 1


def joints(rig):
    return [rig.world(pb.name).copy() for pb in rig.bones if pb.name.startswith("DEF-")]


def check_loop(rig, scene, name, frames, checks):
    scene.frame_set(0)
    first = joints(rig)
    scene.frame_set(frames)
    worst = max((a - b).length for a, b in zip(first, joints(rig)))
    checks.need(worst <= LOOP_SLACK, "%s: the loop's end meets its start (joints differ by %.4f m)" % (name, worst))


def check_gait(name, rig, scene, measure, rest, sole, checks):
    gait = clips.CLIPS[name]["gait"]
    frames = gait.frames
    straightest, bowed, planted_off, sunk = 0.0, 0.0, 0.0, 0.0
    for frame, sub, phase in half_frames(frames):
        scene.frame_set(frame, subframe=sub)
        for side, own in (("L", phase), ("R", (phase + 0.5) % 1.0)):
            leg = measure.leg(side, rest.leg)
            straightest = max(straightest, leg["straight"])
            bowed = max(bowed, abs(leg["knee_out"]))
            low = measure.lowest(("DEF-foot", "DEF-toe"), side)
            sunk = max(sunk, sole - low)
            # on the ground from its landing until a twentieth of a cycle before it leaves
            if own < gait.stance - 0.05:
                planted_off = max(planted_off, abs(low - sole))
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(bowed <= KNEE_SLACK,
                "%s: knees on the hip-to-ankle line from the front (furthest off %.3f m)" % (name, bowed))
    checks.need(planted_off <= GROUND_SLACK,
                "%s: the planted foot stays on the ground (furthest off %.3f m)" % (name, planted_off))
    checks.need(sunk <= GROUND_SLACK, "%s: no foot under the ground (deepest %.3f m)" % (name, sunk))
    deepest, where = 0.0, "-"
    for frame in range(frames):
        scene.frame_set(frame)
        depth, at = measure.arm_clip()
        if depth > deepest:
            deepest, where = depth, "%s at frame %d" % (at, frame)
    checks.need(deepest <= CLIP_SLACK, "%s: arms clear of the body (deepest %.3f m, %s)" % (name, deepest, where))
    check_loop(rig, scene, name, frames, checks)


def check_idle(name, rig, scene, measure, rest, sole, checks):
    frames = clips.CLIPS[name]["frames"]
    straightest, off, deepest, where = 0.0, 0.0, 0.0, "-"
    for frame in range(0, frames, 4):
        scene.frame_set(frame)
        for side in ("L", "R"):
            straightest = max(straightest, measure.leg(side, rest.leg)["straight"])
            off = max(off, abs(measure.lowest(("DEF-foot", "DEF-toe"), side) - sole))
        if frame % 16 == 0:
            depth, at = measure.arm_clip()
            if depth > deepest:
                deepest, where = depth, "%s at frame %d" % (at, frame)
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(off <= GROUND_SLACK, "%s: both feet stay on the ground (furthest off %.3f m)" % (name, off))
    checks.need(deepest <= CLIP_SLACK, "%s: arms clear of the body (deepest %.3f m, %s)" % (name, deepest, where))
    check_loop(rig, scene, name, frames, checks)


def leg_joints(rig):
    """The pelvis and every joint of both legs, down to the tips of the toes."""
    legs = ("DEF-thigh", "DEF-shin", "DEF-foot", "DEF-toe")
    names = ["DEF-spine"] + [pb.name for pb in rig.bones if pb.name.startswith(legs)]
    return [rig.world(n).copy() for n in names] + [rig.world(clips.TIP_BONE + side, True).copy() for side in "LR"]


def facing(rig, bone):
    """How far round `bone` is turned, seen from above, in degrees (more is to the left)."""
    side = (rig.arm.matrix_world @ rig.bones[bone].matrix).col[0]
    return math.degrees(math.atan2(side.y, side.x))


def check_turned(name, rig, scene, measure, rest, sole, checks):
    """A gait run to one side. Its pelvis and legs are the gait's own, carried round to point
    the way he runs, so every check the gait's legs pass these pass too; and the trunk turns
    back toward the way he faces, the chest part of the way and the head further."""
    clip = clips.CLIPS[name]
    own, turned, frames = clip["turned_of"], clip["turned"], clip["frames"]
    spine = ("DEF-spine", "DEF-spine.003", "DEF-spine.006")
    off, turns = 0.0, []
    for frame in range(frames):
        rig.show(own)
        scene.frame_set(frame)
        legs, was = leg_joints(rig), [facing(rig, b) for b in spine]
        rig.show(name)
        scene.frame_set(frame)
        off = max(off, max((clips.turned_about(rest, turned, p) - q).length
                           for p, q in zip(legs, leg_joints(rig))))
        turns.append([(facing(rig, b) - a + 180.0) % 360.0 - 180.0 for b, a in zip(spine, was)])
    checks.need(off <= TURNED_SLACK, "%s: the legs are %s's own, carried %.0f degrees round (furthest off %.4f m)" % (
        name, own, turned, off))
    way = 1.0 if turned > 0.0 else -1.0
    pelvis, chest, head = (way * sum(t[i] for t in turns) / len(turns) for i in range(3))
    checks.need(0.0 < head < chest < pelvis,
                "%s: the trunk turns back toward the way he faces (pelvis %.0f, chest %.0f, head %.0f degrees round)" % (
                    name, pelvis, chest, head))
    arms_clear(name, rig, scene, measure, frames, checks)
    check_loop(rig, scene, name, frames, checks)


def check_turn(name, rig, scene, measure, rest, sole, checks):
    """A turn on the spot. While it plays the game turns the body at an even rate, `turns`
    degrees to the loop, about the upright line through the model's origin. So a foot on the
    ground must be carried round the other way at that rate about that line: seen from the
    ground, it stays where it was put. Each foot steps, and the loop begins with the foot
    that steps second where the stand has it, so a turn begun from the stand has that foot
    to stand on.

    Where a foot is on the ground is read on whole frames, which are what the export samples
    and the game plays between; between two keys Blender's own curves round the corner where
    a foot lands or lifts, by a millimetre or two, and none of that reaches the game."""
    clip = clips.CLIPS[name]
    frames, turns, lifts = clip["frames"], clip["turns"], clip["lifts"]
    air = 1.0 - clips.TURN_PLANTED
    straightest, sunk, off, slid = 0.0, 0.0, 0.0, 0.0
    put, rose = {}, {"L": 0.0, "R": 0.0}
    for frame, sub, phase in half_frames(frames):
        scene.frame_set(frame, subframe=sub)
        for side in ("L", "R"):
            straightest = max(straightest, measure.leg(side, rest.leg)["straight"])
            low = measure.lowest(("DEF-foot", "DEF-toe"), side)
            sunk = max(sunk, sole - low)
            rose[side] = max(rose[side], low - sole)
            since = (phase - lifts[side]) % 1.0        # share of the loop since this foot lifted
            if since < air - 1e-9:
                continue
            off = max(off, abs(low - sole))
            if sub:
                continue
            # where the foot is on the ground: the body has come this far round since it lifted
            round_by = rz(turns * (lifts[side] + since))
            spots = [round_by @ p for p in (rig.world("DEF-foot." + side), rig.world("DEF-toe." + side),
                                             rig.world(clips.TIP_BONE + side, True))]
            if side not in put:
                put[side] = spots
            slid = max(slid, max((a - b).length for a, b in zip(spots, put[side])))
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(sunk <= GROUND_SLACK, "%s: no foot under the ground (deepest %.3f m)" % (name, sunk))
    checks.need(off <= GROUND_SLACK, "%s: a foot that is down stays on the ground (furthest off %.3f m)" % (name, off))
    checks.need(slid <= TURN_SLIP,
                "%s: a foot that is down stays where it was put as the body turns %.0f degrees a loop (furthest %.4f m)" % (
                    name, turns, slid))
    checks.need(min(rose.values()) >= TURN_STEP,
                "%s: each foot steps clear of the ground (left %.3f m, right %.3f m)" % (name, rose["L"], rose["R"]))
    second = max(lifts, key=lifts.get)
    rig.show("idle")
    scene.frame_set(0)
    stood = rig.world("DEF-foot." + second).copy()
    rig.show(name)
    scene.frame_set(0)
    apart = (rig.world("DEF-foot." + second) - stood).length
    checks.need(apart <= GROUND_SLACK,
                "%s: it begins with the foot that steps second where the stand has it (%.4f m off)" % (name, apart))
    arms_clear(name, rig, scene, measure, frames, checks)
    check_loop(rig, scene, name, frames, checks)


def check_close(name, rig, scene, measure, rest, sole, checks):
    """The steps that end a turn. The body is not turning now, so a foot that is down must
    not move at all: each foot goes home through the air. (The clip's two ends, the turn's
    pose and the stand's, are held by check_seam in main.)"""
    frames = clips.CLIPS[name]["frames"]
    straightest, sunk, slid = 0.0, 0.0, 0.0
    before = {}
    for frame in range(frames + 1):
        scene.frame_set(frame)
        for side in ("L", "R"):
            straightest = max(straightest, measure.leg(side, rest.leg)["straight"])
            low = measure.lowest(("DEF-foot", "DEF-toe"), side)
            sunk = max(sunk, sole - low)
            spots = [rig.world(b).copy() for b in ("DEF-foot." + side, "DEF-toe." + side)]
            spots.append(rig.world(clips.TIP_BONE + side, True).copy())
            down = low - sole < CLOSE_DOWN
            if down and before.get(side) is not None:
                # over the ground: the last of its way down onto it is not a slide
                slid = max(slid, max((a - b).to_2d().length for a, b in zip(spots, before[side])))
            before[side] = spots if down else None
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(sunk <= GROUND_SLACK, "%s: no foot under the ground (deepest %.3f m)" % (name, sunk))
    checks.need(slid <= TURN_SLIP,
                "%s: a foot that is down does not move over the ground (furthest %.4f m in a frame)" % (name, slid))
    arms_clear(name, rig, scene, measure, frames, checks)


def arms_clear(name, rig, scene, measure, frames, checks, every=1):
    deepest, where = 0.0, "-"
    for frame in range(0, frames + 1, every):
        scene.frame_set(frame)
        depth, at = measure.arm_clip()
        if depth > deepest:
            deepest, where = depth, "%s at frame %d" % (at, frame)
    checks.need(deepest <= CLIP_SLACK, "%s: arms clear of the body (deepest %.3f m, %s)" % (name, deepest, where))


def check_air(name, rig, scene, measure, rest, sole, checks):
    """The jumps and the fall: the body is off the ground (the game lifts it), so no foot is
    held to the ground, except a jump's first frame, which is the moment it leaves, and a
    running jump's last, which is the moment its leading foot lands."""
    clip = clips.CLIPS[name]
    frames = clip["frames"]
    straightest, bowed = 0.0, 0.0
    for frame, sub, _ in half_frames(frames):
        scene.frame_set(frame, subframe=sub)
        for side in ("L", "R"):
            leg = measure.leg(side, rest.leg)
            straightest = max(straightest, leg["straight"])
            bowed = max(bowed, abs(leg["knee_out"]))
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(bowed <= KNEE_SLACK,
                "%s: knees on the hip-to-ankle line from the front (furthest off %.3f m)" % (name, bowed))
    if not clip["loop"]:
        scene.frame_set(0)
        low = min(measure.lowest(("DEF-foot", "DEF-toe"), s) for s in ("L", "R"))
        checks.need(abs(low - sole) <= GROUND_SLACK,
                    "%s: it leaves from the ground, on the toes (lowest point %.3f m off it)" % (name, low - sole))
    if "of_gait" in clip:
        scene.frame_set(frames)
        low = min(measure.lowest(("DEF-foot", "DEF-toe"), s) for s in ("L", "R"))
        checks.need(abs(low - sole) <= GROUND_SLACK,
                    "%s: it ends with a foot on the ground (lowest point %.3f m off it)" % (name, low - sole))
    arms_clear(name, rig, scene, measure, frames, checks, 2)
    if clip["loop"]:
        check_loop(rig, scene, name, frames, checks)


def check_land(name, rig, scene, measure, rest, sole, checks):
    """The landing, the wind-up and a shift of weight: both feet stay down throughout."""
    frames = clips.CLIPS[name]["frames"]
    straightest, off = 0.0, 0.0
    for frame, sub, _ in half_frames(frames):
        scene.frame_set(frame, subframe=sub)
        for side in ("L", "R"):
            straightest = max(straightest, measure.leg(side, rest.leg)["straight"])
            off = max(off, abs(measure.lowest(("DEF-foot", "DEF-toe"), side) - sole))
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(off <= GROUND_SLACK, "%s: both feet stay on the ground (furthest off %.3f m)" % (name, off))
    arms_clear(name, rig, scene, measure, frames, checks)


def check_step(name, rig, scene, measure, rest, sole, checks):
    """A step into a blow: a foot stays on the ground whenever it is down (a heel peeling up
    keeps its toes there), each foot clears the ground on every trip, nothing goes under it,
    no leg is stretched past what it may straighten, the legs never pass through each other
    and the arms stay clear of the body."""
    clip = clips.CLIPS[name]
    frames = clip["frames"]
    trips = clips.step_trips(clip["step_kind"])
    straightest, off, sunk, crossed = 0.0, 0.0, 0.0, 0.0
    rose = {(side, i): 0.0 for side in trips for i in range(len(trips[side]))}
    for frame, sub, _ in half_frames(frames):
        scene.frame_set(frame, subframe=sub)
        s = frame + sub
        for side in ("L", "R"):
            straightest = max(straightest, measure.leg(side, rest.leg)["straight"])
            low = measure.lowest(("DEF-foot", "DEF-toe"), side)
            sunk = max(sunk, sole - low)
            up = [i for i, m in enumerate(trips[side]) if m["a"] < s < m["b"]]
            if up:
                rose[(side, up[0])] = max(rose[(side, up[0])], low - sole)
            elif not sub:
                off = max(off, abs(low - sole))
        crossed = max(crossed, measure.leg_clip()[0])
    lowest_trip = min(rose.values())
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(off <= GROUND_SLACK, "%s: a foot that is down stays on the ground (furthest off %.3f m)" % (name, off))
    checks.need(sunk <= GROUND_SLACK, "%s: no foot under the ground (deepest %.3f m)" % (name, sunk))
    checks.need(lowest_trip >= clips.STEP_CLEAR, "%s: each foot clears the ground on every trip (lowest %.3f m)" % (
        name, lowest_trip))
    checks.need(crossed <= CLIP_SLACK, "%s: the legs clear of each other (deepest %.3f m)" % (name, crossed))
    arms_clear(name, rig, scene, measure, frames, checks)


def check_swim(name, rig, scene, measure, rest, sole, checks):
    """Swimming and treading water: no leg stretched past what it may straighten, no arm in
    the body and no leg through the other on any frame, and the loop's end meets its start."""
    frames = clips.CLIPS[name]["frames"]
    straightest, deepest, where, crossed = 0.0, 0.0, "-", 0.0
    for frame in range(frames):
        scene.frame_set(frame)
        for side in ("L", "R"):
            straightest = max(straightest, measure.leg(side, rest.leg)["straight"])
        depth, at = measure.arm_clip()
        if depth > deepest:
            deepest, where = depth, "%s at frame %d" % (at, frame)
        crossed = max(crossed, measure.leg_clip()[0])
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(deepest <= CLIP_SLACK, "%s: arms clear of the body (deepest %.3f m, %s)" % (name, deepest, where))
    checks.need(crossed <= CLIP_SLACK, "%s: the legs clear of each other (deepest %.3f m)" % (name, crossed))
    check_loop(rig, scene, name, frames, checks)


def check_ride(name, rig, scene, measure, rest, sole, checks):
    """Riding: as swimming (no leg overstretched, the arms and the legs clear, the loop closed),
    and on every frame the seat rests on the saddle (the lowest of the hips within RIDE_SLACK of
    RIDE_SEAT under the soles' ground) and the knees are out over its sides (each at least
    half RIDE_WIDTH off the centre line, less RIDE_SLACK)."""
    check_swim(name, rig, scene, measure, rest, sole, checks)
    frames = clips.CLIPS[name]["frames"]
    seat_off, knee_in = 0.0, 1.0
    for frame in range(frames):
        scene.frame_set(frame)
        seat = measure.lowest(("DEF-spine", "DEF-pelvis")) - sole
        seat_off = max(seat_off, abs(seat - clips.RIDE_SEAT))
        for side in ("L", "R"):
            knee = rig.world("DEF-shin." + side)
            knee_in = min(knee_in, abs(knee.x))
    checks.need(seat_off <= RIDE_SLACK, "%s: the seat rests on the saddle, %.2f m under the ground (furthest off %.3f m)" % (
        name, clips.RIDE_SEAT, seat_off))
    checks.need(knee_in >= clips.RIDE_WIDTH / 2.0 - RIDE_SLACK, "%s: the knees out over the saddle's sides (nearest the middle %.3f m)" % (
        name, knee_in))


def check_sit(name, rig, scene, measure, rest, sole, checks):
    """Sitting down, the seat and getting up: both feet stay on the ground (but a foot the
    clip says is `foot_up`, through those frames: the step across as he sits down), nothing
    goes under it, the legs never pass through each other, and through the frames the clip
    says he is `seated` the seat is on it."""
    clip = clips.CLIPS[name]
    frames = clip["frames"]
    up = clip.get("foot_up", {})
    straightest, off, under, crossed, where = 0.0, 0.0, 0.0, 0.0, "-"
    for frame, sub, _ in half_frames(frames):
        scene.frame_set(frame, subframe=sub)
        for side in ("L", "R"):
            straightest = max(straightest, measure.leg(side, rest.leg)["straight"])
            first, last = up.get(side, (frames + 1, -1))
            if not first < frame + sub < last:
                off = max(off, abs(measure.lowest(("DEF-foot", "DEF-toe"), side) - sole))
        under = max(under, sole - measure.lowest())
        if sub == 0.0:
            depth, at = measure.leg_clip()
            if depth > crossed:
                crossed, where = depth, "%s at frame %d" % (at, frame)
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(off <= GROUND_SLACK, "%s: both feet stay on the ground (furthest off %.3f m)" % (name, off))
    checks.need(under <= GROUND_SLACK, "%s: nothing goes under the ground (deepest %.3f m)" % (name, under))
    checks.need(crossed <= LEG_CLIP_SLACK, "%s: the legs keep out of each other (deepest %.3f m, %s)" % (
        name, crossed, where))
    first, last = clip["seated"]
    lifted = 0.0
    for frame in range(first, last + 1):
        scene.frame_set(frame)
        lifted = max(lifted, abs(measure.lowest(SEAT_PARTS) - sole))
    checks.need(lifted <= GROUND_SLACK,
                "%s: he sits on the ground from frame %d to %d (the seat furthest off it %.3f m)" % (
                    name, first, last, lifted))
    planted_still(name, rig, scene, measure, sole, clip, checks)
    arms_clear(name, rig, scene, measure, frames, checks)
    if clip["loop"]:
        check_loop(rig, scene, name, frames, checks)


def planted_still(name, rig, scene, measure, sole, clip, checks):
    """Through the frames the clip says the hand on the ground is held there (`planted`), it is
    on the ground and does not move: its skin within GROUND_SLACK of the ground and the hand
    within PLANT_SLACK of where it was at the start of the stretch."""
    side = clips.PLANTED
    off, moved = 0.0, 0.0
    for first, last in clip.get("planted", []):
        start = None
        for frame, sub, _ in half_frames(clip["frames"]):
            if not first <= frame + sub <= last:
                continue
            scene.frame_set(frame, subframe=sub)
            at = rig.world("DEF-hand." + side)
            if start is None:
                start = at.copy()
            moved = max(moved, (at - start).length)
            off = max(off, abs(measure.lowest(("DEF-hand",), side) - sole))
    if "planted" in clip:
        checks.need(off <= GROUND_SLACK and moved <= PLANT_SLACK,
                    "%s: the hand on the ground stays on it, and put (off it %.3f m, moved %.4f m)" % (name, off, moved))


def thigh_twist(rig, side):
    """How far (degrees) the bone halfway down a thigh's skin is turned about the thigh from
    the thigh itself: the rig spreads the thigh's own turn down its skin, and this bone takes
    half of it by the short way round, so it is the one that flips if that turn nears 180."""
    thigh = rig.bones["ORG-thigh." + side].matrix
    across, along_it = thigh.col[0].to_3d().normalized(), thigh.col[1].to_3d().normalized()
    skin = rig.bones["DEF-thigh.%s.001" % side].matrix.col[0].to_3d().normalized()
    return math.degrees(math.atan2(skin.cross(across).dot(along_it), skin.dot(across)))


def check_thigh_twist(name, rig, scene, frames, checks):
    """No thigh's skin flips over: the bone halfway down it turns by less than
    TWIST_JUMP_LIMIT between one half frame and the next (cross-legged, before the seat's
    turn of the top of the thigh was set by the clips, it jumped 150 degrees in one,
    `gnome_clips.key_thigh_skin`)."""
    worst, where, last = 0.0, "-", None
    for frame, sub, _ in half_frames(frames):
        scene.frame_set(frame, subframe=sub)
        now = {side: thigh_twist(rig, side) for side in ("L", "R")}
        if last is not None:
            for side in ("L", "R"):
                jump = abs((now[side] - last[side] + 180.0) % 360.0 - 180.0)
                if jump > worst:
                    worst, where = jump, "%s at frame %.1f" % (side, frame + sub)
        last = now
    checks.need(worst <= TWIST_JUMP_LIMIT, "%s: no thigh's skin flips over (most it turns in half a frame %.0f degrees, %s)" % (
        name, worst, where))


def check_death(name, rig, scene, measure, rest, sole, checks):
    """Dying: nothing goes under the ground on the way down, and from the frame the back is
    down to the last he lies on it, the trunk on the ground and the head low."""
    clip = clips.CLIPS[name]
    frames = clip["frames"]
    straightest, under = 0.0, 0.0
    for frame, sub, _ in half_frames(frames):
        scene.frame_set(frame, subframe=sub)
        for side in ("L", "R"):
            straightest = max(straightest, measure.leg(side, rest.leg)["straight"])
        under = max(under, sole - measure.lowest())
    checks.need(straightest <= LEG_LIMIT,
                "%s: no leg straighter than %.3f of its length (straightest %.3f)" % (name, LEG_LIMIT, straightest))
    checks.need(under <= GROUND_SLACK, "%s: nothing goes under the ground (deepest %.3f m)" % (name, under))
    down = clip["seated"][1]
    lifted, head = 0.0, 0.0
    for frame in range(down, frames + 1):
        scene.frame_set(frame)
        lifted = max(lifted, abs(measure.lowest(rest.trunk) - sole))
        head = max(head, rig.world("DEF-spine.006", True).z - sole)
    checks.need(lifted <= GROUND_SLACK and head <= LYING,
                "%s: he lies on the ground from frame %d on (the trunk furthest off it %.3f m, the top of the head %.2f m up)" % (
                    name, down, lifted, head))
    arms_clear(name, rig, scene, measure, frames, checks)


def check_over(name, rig, scene, measure, rest, sole, checks):
    """A clip the game lays over the body: it moves nothing but the bones the game lays over
    (what is below the chest is the body's own clip's), and its arms stay clear of the body."""
    clip = clips.CLIPS[name]
    frames = clip["frames"]
    laid = set(clips.OVER_BONES["trunk"]) | {clips.OVER_BONES["chest"]}
    for part in ("carried", "riders", "limbs"):
        laid |= set(clips.OVER_BONES[part])
    names = {pb.name for pb in rig.bones}
    missing = sorted(laid - names)
    checks.need(not missing, "%s: the model has every bone the game lays over (%s)" % (
        name, ", ".join(missing) if missing else "all there"))
    below = [pb.name for pb in rig.bones if pb.name.startswith("DEF-") and pb.name not in laid]
    scene.frame_set(0)
    first = [(rig.world(b).copy(), rig.world(b, True).copy()) for b in below]
    moved = 0.0
    for frame in range(1, frames + 1):
        scene.frame_set(frame)
        for (head, tail), b in zip(first, below):
            moved = max(moved, (rig.world(b) - head).length, (rig.world(b, True) - tail).length)
    checks.need(moved <= LOOP_SLACK, "%s: nothing below the chest moves (furthest %.4f m)" % (name, moved))
    arms_clear(name, rig, scene, measure, frames, checks)
    if clip["loop"]:
        check_loop(rig, scene, name, frames, checks)


def check_seam(rig, scene, first, second, checks, leave_arm=None):
    """One clip ends in the pose the next begins with: (clip, frame) pairs. `leave_arm` ("L" or
    "R") leaves that arm out: a swing's free arm begins and ends at the combat guard."""
    keep = [not (leave_arm and any(pb.name.startswith("DEF-" + part) and pb.name.split(".")[1] == leave_arm
                                   for part in ("upper_arm", "forearm", "hand")))
            for pb in rig.bones if pb.name.startswith("DEF-")]
    rig.show(first[0])
    scene.frame_set(first[1])
    a = joints(rig)
    rig.show(second[0])
    scene.frame_set(second[1])
    worst = max((p - q).length for p, q, k in zip(a, joints(rig), keep) if k)
    checks.need(worst <= LOOP_SLACK, "%s ends in the pose %s begins with (joints differ by %.4f m)" % (
        first[0], second[0], worst))


def check_shift(name, rig, scene, checks):
    """A shift of weight, or a look, is the stand it leaves for its first `edge` frames and
    the stand it goes to for its last, so the game can change from one to the other with
    nothing to blend."""
    clip = clips.CLIPS[name]
    last, edge = clip["frames"], clip["edge"]
    pairs = [((clip["from_idle"], frame), (name, frame)) for frame in (0, edge // 2, edge)]
    pairs += [((name, frame), (clip["to_idle"], frame % last)) for frame in (last - edge, last - edge // 2, last)]
    worst = 0.0
    for first, second in pairs:
        rig.show(first[0])
        scene.frame_set(first[1])
        a = joints(rig)
        rig.show(second[0])
        scene.frame_set(second[1])
        worst = max(worst, max((p - q).length for p, q in zip(a, joints(rig))))
    checks.need(worst <= LOOP_SLACK, "%s begins as %s and ends as %s (joints differ by %.4f m at most)" % (
        name, clip["from_idle"], clip["to_idle"], worst))


# Seated, the hips are on the ground and each leg runs from them to a foot on the ground.
SEATED = ("hips", "thigh L", "thigh R", "shin L", "shin R")
# What a clip laid over the body is not held to the rule for: the legs and hips are the
# body's own clip's, and the chest and head turn on their own axes, which the ends of a
# bone do not show.
NOT_LAID = frozenset(("head", "chest", "hips", "thigh L", "thigh R", "shin L", "shin R", "foot L", "foot R"))
# The pieces the jump is held to: name -> (the bone at one end, the bone at the other; None is
# the first bone's own tail) and the part of the trunk it hangs from.
PIECES = {"head": ("DEF-spine.006", None, None), "chest": ("DEF-spine.003", None, None),
          "hips": ("DEF-spine", None, None)}
for _side in ("L", "R"):
    PIECES.update({
        "upper arm " + _side: ("DEF-upper_arm." + _side, "DEF-forearm." + _side, "DEF-spine.003"),
        "forearm " + _side: ("DEF-forearm." + _side, "DEF-hand." + _side, "DEF-spine.003"),
        "hand " + _side: ("DEF-hand." + _side, None, "DEF-spine.003"),
        "thigh " + _side: ("DEF-thigh." + _side, "DEF-shin." + _side, "DEF-spine"),
        "shin " + _side: ("DEF-shin." + _side, "DEF-foot." + _side, "DEF-spine"),
        "foot " + _side: ("DEF-foot." + _side, "DEF-toe." + _side, "DEF-spine"),
    })


def check_alive(rig, scene, checks):
    """No piece of the body holds still for more than STILL_FRAMES frames, from the wind-up's
    first frame to the landing's last, in a running jump, or in the fall (the user,
    2026-12-09: "Lets avoid any piece freezing in one place for longer than 2 frames"). A
    piece holds still over frames in a row when, at each of them, neither of its ends is STILL
    from where it was at the first (the user's words: "freezing in one place"; measured from a
    place, not frame by frame, so a piece that keeps going, however slowly, is not held). A limb's piece is measured twice, as the eye has it:
    where it is on the screen, and against the part of the trunk it hangs from (an arm that
    rides the chest rigidly is held, however the chest moves; so is a hand that stays put in
    the air while the body moves under it). The head, the chest and the hips are measured on
    the screen alone, with the game's own rise and fall added in the air. A foot on the
    ground is where it should be: feet are measured only in the air. So is a seat on the
    ground: sitting down and getting up, the hips and the legs between them and the feet are
    measured only while he is off it; and the hand he sits leaning on, only while it is off
    the ground.

    The wind-up, the jump and the landing are one line, as a standing jump on flat ground
    plays them (the landing from its second frame: its first is the moment the jump ends on),
    so a piece held across a seam is counted whole. A running jump is a line of its own, from
    the frame it leaves the run to the frame it meets it again. Sitting down and getting up
    are a line each, and so is dying, from its first frame to the one his back is down on:
    after that he is coming to rest, and a body that lies dead is still. A clip laid over
    the body (a swing, a cast) is a line too, for its arms alone (NOT_LAID). The fall is a loop and is
    measured once round and far enough on that a hold across its seam is counted whole too."""
    def shot(clip, frame, lift, _in_air=False):
        rig.show(clip)
        scene.frame_set(frame)
        up = Vector((0.0, 0.0, lift))
        found = {}
        for name, (a, b, trunk) in PIECES.items():
            ends = (rig.world(a).copy(), rig.world(b).copy() if b else rig.world(a, True).copy())
            if trunk is None:
                found[name] = [(ends[0] + up, ends[1] + up)]
            else:
                inside = (rig.arm.matrix_world @ rig.bones[trunk].matrix).inverted()
                found[name] = [ends, (inside @ ends[0], inside @ ends[1])]
        return found

    # (clip, frame, the game's lift, whether the feet are off the ground from here to the next;
    # or, in place of that, the pieces that are on the ground from here to the next)
    jump = ([("windup", f, 0.0, f == clips.WINDUP_FRAMES) for f in range(clips.WINDUP_FRAMES + 1)]
            + [("jump", f, clips.jump_height(f), f < clips.JUMP_FRAMES)
               for f in range(1, clips.JUMP_FRAMES + 1)]
            + [("land", f, 0.0, False) for f in range(1, clips.LAND_FRAMES + 1)])
    lines = {
        "wind-up, jump and landing": jump,
        "fall": [("fall", f % clips.FALL_FRAMES, 0.0, True)
                 for f in range(clips.FALL_FRAMES + STILL_FRAMES + 2)],
    }
    for name, clip in clips.CLIPS.items():
        if "of_gait" in clip:
            lines[name] = [(name, f, clips.jump_height(f), f < clip["frames"])
                           for f in range(clip["frames"] + 1)]
    for name, clip in clips.CLIPS.items():
        if clip.get("kind") in ("sit", "death"):
            # dying is held to the rule while he falls: to the frame his back is down
            # and a hand held on the ground (`planted`) is where it should be, as a foot is
            first, last = clip["seated"]
            lines[name] = [(name, f, 0.0, frozenset(
                ("foot L", "foot R") + (SEATED if first <= f < last else ())
                + (("hand " + clips.PLANTED,) if any(a <= f < b for a, b in clip.get("planted", ())) else ())))
                for f in range((last if clip["kind"] == "death" else clip["frames"]) + 1)]
        if clip.get("kind") == "step":
            # the step into a blow: the body and the legs, but the feet while they are down; the
            # arms are never seen, the swing played over it laying its own on top
            air = clips.step_air(clip["step_kind"], clip["frames"])
            arms = tuple(part + " " + side for part in ("upper arm", "forearm", "hand") for side in "LR")
            lines[name] = [(name, f, 0.0, frozenset(
                arms + tuple("foot " + side for side in "LR" if f not in air[side])))
                for f in range(clip["frames"] + 1)]
        if clip.get("kind") == "over":
            # a swing, a cast: both arms, from its first frame to its last, and a loop
            # far enough on that a hold across its seam is counted whole
            last = clip["frames"] + (STILL_FRAMES + 2 if clip["loop"] else 0)
            lines[name] = [(name, f % clip["frames"] if clip["loop"] else f, 0.0, NOT_LAID) for f in range(last + 1)]
    for title, frames in lines.items():
        shots = [shot(*frame) for frame in frames]
        held = []
        for name in PIECES:
            if title == "fall" and PIECES[name][2] is None:
                continue                    # the body is dropping through the air
            # a hold: frames in a row over which the piece stays within STILL of where it was
            # at the first of them (the least it is away, of the ways it is measured)
            start, steps = 0, []
            for i in range(len(shots)):
                away = STILL
                if i < len(shots) - 1:
                    away = min(max((p[0] - q[0]).length, (p[1] - q[1]).length)
                               for p, q in zip(shots[start][name], shots[i + 1][name]))
                    grounded = frames[i][3]
                    if name in grounded if isinstance(grounded, frozenset) else name.startswith("foot") and not grounded:
                        away = STILL
                if away < STILL:
                    steps.append("%.1f" % (away * 1000.0))
                    continue
                if len(steps) > STILL_FRAMES:
                    first = frames[start]
                    held.append("%s for %d frames from %s frame %d (mm from there: %s)" % (
                        name, len(steps), first[0], first[1], " ".join(steps)))
                start, steps = i + 1, []
        checks.need(not held, "%s: no piece still for more than %d frames (%s)" % (
            title, STILL_FRAMES, "; ".join(held) if held else "none"))


def export_glb(rig, scene, path):
    """The body, its deform bones and every clip, as one .glb."""
    rig.show_all()
    scene.frame_start, scene.frame_end = 0, max(c["frames"] for c in clips.CLIPS.values())
    scene.frame_set(0)
    for obj in bpy.context.view_layer.objects:
        obj.select_set(False)
    rig.body.select_set(True)
    rig.arm.select_set(True)
    bpy.context.view_layer.objects.active = rig.arm
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True, export_yup=True,
        export_apply=False, export_materials="NONE", export_extras=False,
        export_texcoords=True, export_normals=True, export_tangents=False,
        export_skins=True, export_def_bones=True, export_animations=True,
        export_animation_mode="NLA_TRACKS", export_force_sampling=True,
        export_frame_range=False, export_anim_slide_to_zero=True,
        export_optimize_animation_size=True)


def read_glb(path):
    """What the written .glb holds: {clip name: seconds}, joints in the skin, triangles."""
    with open(path, "rb") as f:
        f.read(12)
        length, _ = struct.unpack("<I4s", f.read(8))
        doc = json.loads(f.read(length))
    lengths = {}
    for anim in doc.get("animations", []):
        ends = [doc["accessors"][s["input"]]["max"][0] for s in anim["samplers"]]
        lengths[anim["name"]] = max(ends)
    skin = len(doc["skins"][0]["joints"]) if doc.get("skins") else 0
    triangles = sum(doc["accessors"][p["indices"]]["count"] // 3
                    for m in doc["meshes"] for p in m["primitives"])
    return lengths, skin, triangles


def write_notes(path, feet_y):
    """The .tres beside the model: a plain Resource whose metadata the game reads."""
    lines = []
    for name in sorted(clips.CLIPS):
        clip = clips.CLIPS[name]
        fields = ['"length": %.4f' % (clip["frames"] / clips.FPS),
                  '"loop": %s' % ("true" if clip["loop"] else "false")]
        if "gait" in clip:
            fields.append('"ground_speed": %.3f' % clip["gait"].ground_speed)
            fields.append('"from_speed": %.2f' % clip["from_speed"])
        if clip.get("combat"):
            # the stand the game plays while he fights
            fields.append('"combat": true')
        if clip.get("casting"):
            # the stand the game plays while a spell is cast
            fields.append('"casting": true')
        if clip.get("crouched"):
            # played while the body crouches: the crouched stand, or the crouched gait
            fields.append('"crouched": true')
        if clip.get("sneak"):
            # set aside for the Sneak skill: the game plays it nowhere yet
            fields.append('"sneak": true')
        if "turned_of" in clip:
            # the gait this is, run so many degrees to the left of the way he faces
            fields.append('"turned_of": "%s"' % clip["turned_of"])
            fields.append('"turned": %.1f' % clip["turned"])
        if "turns" in clip:
            # a turn on the spot: degrees to his left one loop brings the body round
            fields.append('"turns": %.1f' % clip["turns"])
        if "closes" in clip:
            # the turn this ends, where in its loop (0 to 1) it takes over, the stand it ends in
            fields.append('"closes": "%s"' % clip["closes"])
            fields.append('"at": %.4f' % clip["at"])
            fields.append('"stand": "%s"' % clip["stand"])
        if "from_idle" in clip:
            # the stand this one-shot leaves and the stand it goes to
            fields.append('"from_idle": "%s"' % clip["from_idle"])
            fields.append('"to_idle": "%s"' % clip["to_idle"])
        if "of_gait" in clip:
            # where in the gait's cycle (0 to 1) its own jump begins and ends
            cycle = clips.CLIPS[clip["of_gait"]]["frames"]
            fields.append('"of_gait": "%s"' % clip["of_gait"])
            fields.append('"leaves_at": %.4f' % (clip["leaves_at"] / cycle))
            fields.append('"lands_at": %.4f' % (clip["lands_at"] / cycle))
        if "over" in clip:
            # laid over the body's own clip as a change from this clip's first pose
            fields.append('"over": "%s"' % clip["over"])
            if "strike" in clip:
                fields.append('"strike_at": %.4f' % (clip["strike"] / clips.FPS))
            if "hit" in clip:
                # a hit taken: "light" or "hard"
                fields.append('"hit": "%s"' % clip["hit"])
            if "hand" in clip:
                # a swing: of the main hand or the off hand, and its share of that hand's swings
                fields.append('"hand": "%s"' % clip["hand"])
                fields.append('"share": %.3f' % clip["share"])
        if "step_for" in clip:
            # played under this swing while he stands in the combat stance: the step into the blow
            fields.append('"step_for": "%s"' % clip["step_for"])
        if name == "swim":
            # metres a second the stroke carries him at its own rate: the game plays it by his speed
            fields.append('"swim_speed": %.3f' % (clips.SWIM_DISTANCE * clips.FPS / clip["frames"]))
        if name == "swim_back":
            # the backstroke: played forward when he swims backing up, paced the same way
            fields.append('"back_speed": %.3f' % (clips.BACK_DISTANCE * clips.FPS / clip["frames"]))
        if name == "swim_tread":
            # where he stays in the water
            fields.append('"tread": true')
        if "ride" in clip:
            # astride a mount: "still", or "moving" while the mount carries him along
            fields.append('"ride": "%s"' % clip["ride"])
        if clip.get("kind") == "death":
            # seconds in, his seat is on the ground: where a death begun sitting picks it up
            fields.append('"down_at": %.4f' % (clip["seated"][0] / clips.FPS))
        if clip.get("on_feet"):
            # a death the game plays for a body that dies on its feet (picked at random among them)
            fields.append('"on_feet": true')
        lines.append('"%s": { %s }' % (name, ", ".join(fields)))
    text = "\n".join([
        '[gd_resource type="Resource" format=3]',
        "",
        "[resource]",
        'metadata/built_by = "tools/blender/build_gnome_anims.py"',
        "metadata/feet_y = %.3f" % feet_y,
        # where the water's surface is on him while he swims, metres above his soles
        "metadata/swim_water = %.3f" % clips.SWIM_WATER,
        # the saddle the ride sits him on: its top this far under his soles' ground (the mount's
        # origin), this wide where his knees grip it; a mount model is fitted to these
        "metadata/ride_seat = %.3f" % clips.RIDE_SEAT,
        "metadata/ride_width = %.3f" % clips.RIDE_WIDTH,
        "metadata/over_bones = {",
        ",\n".join('"%s": %s' % (part, json.dumps(clips.OVER_BONES[part]))
                   for part in ("chest", "trunk", "carried", "riders", "limbs")),
        "}",
        "metadata/leg_bones = %s" % json.dumps(clips.LEG_BONES),
        "metadata/clips = {",
        ",\n".join(lines),
        "}",
        "",
    ])
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def main():
    parser = argparse.ArgumentParser(prog="build_gnome_anims.py")
    parser.add_argument("out", nargs="?", default=DEFAULT_OUT)
    parser.add_argument("--blend", help="also write a copy of the rig file with the clips in it")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    out = os.path.abspath(args.out)
    source = bpy.data.filepath

    scene = bpy.context.scene
    scene.render.fps = clips.FPS
    armature, body = find_character()
    # Repairs to the mesh's own bookkeeping (the exporter warns about them otherwise). In
    # memory only: the file this was started on is not saved.
    if body.data.validate(verbose=False):
        print("note  the body's mesh data needed repairs; made in memory for this export")
    rig = Rig(armature, body)
    rest = clips.setup(rig)
    measure = Measure(rig)
    sole = measure.lowest()                            # the rest pose stands on its soles
    print("rest  leg %.3f m, ankles %.3f m off centre, soles at z %+.3f, head top %.3f" % (
        rest.leg, rest.ankle_x, sole, rest.head_top))
    joint = rest.toe_joint
    checks = Checks()
    checks.need(abs(joint.y - clips.JOINT_TO_ANKLE.y) <= 0.003 and abs(joint.z - clips.JOINT_TO_ANKLE.z) <= 0.003,
                "the toe joint is where the clips hinge the foot (measured %.3f back, %.3f up)" % (joint.y, joint.z))
    toe = armature.data.bones["DEF-toe.L"]
    crease = armature.matrix_world @ toe.head_local - armature.matrix_world @ toe.tail_local
    checks.need(abs(crease.y - clips.CREASE_TO_BALL.y) <= 0.003 and abs(crease.z - clips.CREASE_TO_BALL.z) <= 0.003,
                "the toe crease is where the clips hinge the toes (measured %.3f back, %.3f up from it to the ball)" % (
                    crease.y, crease.z))

    clips.build(rig)
    kinds = {"idle": check_idle, "air": check_air, "land": check_land, "stand": check_land,
             "turned": check_turned, "turn": check_turn, "close": check_close,
             "sit": check_sit, "seat": check_sit, "death": check_death, "over": check_over,
             "swim": check_swim, "step": check_step, "ride": check_ride}
    for name, clip in clips.CLIPS.items():
        rig.show(name)
        check = check_gait if "gait" in clip else kinds[clip["kind"]]
        check(name, rig, scene, measure, rest, sole, checks)
        check_thigh_twist(name, rig, scene, clip["frames"], checks)
    # the one-shots hand over without a jump in the pose
    check_seam(rig, scene, ("windup", clips.WINDUP_FRAMES), ("jump", 0), checks)
    check_seam(rig, scene, ("jump", clips.JUMP_FRAMES), ("fall", 0), checks)
    check_seam(rig, scene, ("land", clips.LAND_FRAMES), ("idle", 0), checks)
    # he sits down out of the stand into the seat, and gets up out of the seat into the stand
    check_seam(rig, scene, ("idle", 0), ("sit_down", 0), checks)
    check_seam(rig, scene, ("sit_down", clips.SIT_DOWN_FRAMES), ("sit_idle", 0), checks)
    check_seam(rig, scene, ("sit_idle", 0), ("stand_up", 0), checks)
    check_seam(rig, scene, ("stand_up", clips.STAND_UP_FRAMES), ("idle", 0), checks)
    check_seam(rig, scene, ("idle", 0), ("death", 0), checks)
    for name, clip in clips.CLIPS.items():
        if clip.get("on_feet"):
            check_seam(rig, scene, ("idle", 0), (name, 0), checks)
    # a step into a blow, and the legs turned under a bow shot, leave the combat stance and
    # hand back to it
    for name, clip in clips.CLIPS.items():
        if clip.get("kind") == "step" or "step_for" in clip:
            check_seam(rig, scene, ("combat", 0), (name, 0), checks)
            check_seam(rig, scene, (name, clip["frames"]), ("combat", 0), checks)
    # a one-shot laid over the body begins and ends in the pose it is laid over: the game
    # lays it on as a change from that pose, so there it changes nothing. A swing's free arm
    # (`guard`) begins and ends at the combat stance's guard instead, where the body's own arm
    # is when he fights; `guarded` keys its ends there.
    for name, clip in clips.CLIPS.items():
        if "over" in clip and not clip["loop"]:
            free = clip.get("guard")
            check_seam(rig, scene, (clip.get("from", clip["over"]), 0), (name, 0), checks, free)
            check_seam(rig, scene, (name, clip["frames"]), (clip["over"], 0), checks, free)
    # a gait's own jump begins in the gait's pose and ends in it; a shift of weight is the
    # one stand as it begins and the other as it ends, and a look is its stand at both ends
    for name, clip in clips.CLIPS.items():
        if "from_idle" in clip:
            check_shift(name, rig, scene, checks)
        if "closes" in clip:
            turn = clips.CLIPS[clip["closes"]]
            check_seam(rig, scene, (clip["closes"], round(clip["at"] * turn["frames"])), (name, 0), checks)
            check_seam(rig, scene, (name, clip["frames"]), (clip["stand"], 0), checks)
        if "of_gait" in clip:
            check_seam(rig, scene, (clip["of_gait"], clip["leaves_at"]), (name, 0), checks)
            check_seam(rig, scene, (name, clip["frames"]), (clip["of_gait"], clip["lands_at"]), checks)
    check_alive(rig, scene, checks)
    if checks.failed:
        print("%d check(s) failed; nothing exported" % checks.failed)
        sys.exit(1)

    # Exported beside nothing the game reads, and moved into place only once the written
    # file has been read back and holds what it should.
    staging = tempfile.mkdtemp(prefix="gnome_anims_")
    staged = os.path.join(staging, "gnome.glb")
    export_glb(rig, scene, staged)
    lengths, skin, triangles = read_glb(staged)
    for name, clip in clips.CLIPS.items():
        want = clip["frames"] / clips.FPS
        checks.need(name in lengths and abs(lengths[name] - want) < 0.5 / clips.FPS,
                    "exported clip %s is %.4f s long (the file has %s)" % (
                        name, want, "%.4f" % lengths[name] if name in lengths else "no such clip"))
    checks.need(set(lengths) == set(clips.CLIPS), "the file holds these clips and no others: %s" % sorted(lengths))
    if checks.failed:
        shutil.rmtree(staging, ignore_errors=True)
        print("%d check(s) failed on the exported file; the game's model is left as it was" % checks.failed)
        sys.exit(1)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    shutil.move(staged, out)
    shutil.rmtree(staging, ignore_errors=True)
    notes = os.path.splitext(out)[0] + "_anim.tres"
    write_notes(notes, sole)
    print("wrote %s (%d bytes, %d joints, %d triangles)" % (out, os.path.getsize(out), skin, triangles))
    print("wrote %s (%s)" % (notes, ", ".join(
        "%s covers %.3f m/s at its own rate" % (name, clip["gait"].ground_speed)
        for name, clip in clips.CLIPS.items() if "gait" in clip)))

    if args.blend:
        rig.show("run")
        scene.frame_start, scene.frame_end = 0, clips.CLIPS["run"]["frames"]
        scene.frame_set(0)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(args.blend), copy=True)
        print("wrote %s (a copy; %s was not saved)" % (os.path.abspath(args.blend), source))


main()
