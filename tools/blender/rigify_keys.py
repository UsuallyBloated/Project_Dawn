# Keys a Rigify character rig from numbers given in the world's own terms.
#
# A clip script says what it wants in the world the body stands in ("the chest
# turns 11 degrees left", "the left ankle is 9 cm ahead and 3 cm up"). This
# module turns that into pose values on the rig's controls, whichever way the
# armature object and its bones happen to be turned, and keeps each clip in an
# action of its own on an NLA track of its own, which is how the glTF exporter
# is told there are several clips.
#
# World axes, for a character built to the art pipeline's facing rule: it
# faces -Y (Blender's Front view shows its face), its left is +X, up is +Z.
#
# Nothing here saves the .blend it is run in.

import math

import bpy
from mathutils import Matrix, Vector


def rx(deg):
    """Pitch: more than 0 tips the top of a thing forward (a foot: toes down)."""
    return Matrix.Rotation(math.radians(deg), 3, "X")


def ry(deg):
    """Roll about the way the body faces."""
    return Matrix.Rotation(math.radians(deg), 3, "Y")


def rz(deg):
    """Yaw: more than 0 turns a forward-pointing thing toward the body's left."""
    return Matrix.Rotation(math.radians(deg), 3, "Z")


IDENT = Matrix.Identity(3)


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3.0 - 2.0 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def hermite(p0, m0, p1, m1, s):
    """From p0 to p1 over s in 0..1, leaving at slope m0 and arriving at slope m1."""
    s2, s3 = s * s, s * s * s
    return ((2.0 * s3 - 3.0 * s2 + 1.0) * p0 + (s3 - 2.0 * s2 + s) * m0
            + (3.0 * s2 - 2.0 * s3) * p1 + (s3 - s2) * m1)


def keyed(points, s):
    """Piecewise value through (s, value) points, eased between them."""
    for (s0, v0), (s1, v1) in zip(points, points[1:]):
        if s <= s1:
            return lerp(v0, v1, smooth((s - s0) / (s1 - s0)))
    return points[-1][1]


def find_character():
    """(armature, body) of the file: the generated Rigify rig (the one with a `torso`
    control; the metarig has none) and the mesh its armature modifier deforms."""
    rigs = [o for o in bpy.data.objects if o.type == "ARMATURE" and "torso" in o.pose.bones]
    if len(rigs) != 1:
        raise SystemExit("expected one generated Rigify rig in the file, found %d" % len(rigs))
    rig = rigs[0]
    bodies = [o for o in bpy.data.objects if o.type == "MESH"
              and any(m.type == "ARMATURE" and m.object is rig for m in o.modifiers)]
    if len(bodies) != 1:
        raise SystemExit("expected one mesh skinned to %s, found %d" % (rig.name, len(bodies)))
    return rig, bodies[0]


class Rig:
    """One character's armature and body, and the keys being laid on it."""

    def __init__(self, armature, body):
        self.arm = armature
        self.body = body
        self.bones = armature.pose.bones
        self.turn = armature.matrix_world.to_3x3()     # the armature object's own turn in the world
        self.tracks = {}                               # clip name -> its NLA track
        self._last = {}

    # ---- the pose -----------------------------------------------------------

    def reset_pose(self):
        """Every control back to rest (a rig file is often saved mid-pose)."""
        for pb in self.bones:
            pb.location = (0.0, 0.0, 0.0)
            pb.rotation_quaternion = (1.0, 0.0, 0.0, 0.0)
            pb.rotation_euler = (0.0, 0.0, 0.0)
            pb.scale = (1.0, 1.0, 1.0)

    def world(self, name, tail=False):
        """Where a bone's head (or tail) is in the world, in the pose as it stands."""
        pb = self.bones[name]
        return self.arm.matrix_world @ (pb.tail if tail else pb.head)

    def _in_arm(self, turn_world):
        return self.turn.inverted() @ turn_world @ self.turn

    # ---- keys ---------------------------------------------------------------

    def key_rot(self, name, frame, total, parent=IDENT):
        """Key control `name` so it is turned by `total` from rest, when the chain above it
        has already been turned by `parent` (both as the body sees them)."""
        pb = self.bones[name]
        pb.rotation_mode = "QUATERNION"
        rest = pb.bone.matrix_local.to_3x3()
        local = self._in_arm(parent).inverted() @ self._in_arm(total)
        q = (rest.inverted() @ local @ rest).to_quaternion()
        prev = self._last.get(name)
        if prev is not None and prev.dot(q) < 0.0:
            q.negate()                                 # the short way round between keys
        self._last[name] = q.copy()
        pb.rotation_quaternion = q
        pb.keyframe_insert("rotation_quaternion", frame=frame)

    def key_loc(self, name, frame, delta):
        """Key control `name` moved by `delta` (metres, world axes) from rest. Only for a
        control that takes its location in its own axes and whose parent stays at rest."""
        pb = self.bones[name]
        rest = pb.bone.matrix_local.to_3x3()
        pb.location = rest.inverted() @ (self.turn.inverted() @ Vector(delta))
        pb.keyframe_insert("location", frame=frame)

    def key_at(self, name, frame, point):
        """Key control `name` so its head is at `point` in the world, by its finished
        position. For a control `key_loc` cannot serve: Rigify's knee targets do not take
        their location in their own axes (use_local_location is off on them)."""
        pb = self.bones[name]
        bpy.context.view_layer.update()
        placed = pb.matrix.copy()
        placed.translation = self.arm.matrix_world.inverted() @ Vector(point)
        pb.matrix = placed
        pb.keyframe_insert("location", frame=frame)

    def key_prop(self, name, prop, value, frame=0):
        """Set and key a custom property on a control (Rigify's IK and parent switches)."""
        pb = self.bones[name]
        pb[prop] = value
        pb.keyframe_insert('["%s"]' % prop, frame=frame)

    # ---- clips --------------------------------------------------------------

    def begin_clip(self, name):
        """A fresh action for clip `name`, made the one keys go to."""
        data = self.arm.animation_data_create()
        for track in data.nla_tracks:
            track.is_solo = False
            track.mute = True                          # earlier clips must not show through
        action = bpy.data.actions.new(name)
        data.action = action
        if hasattr(action, "slots"):                   # Blender 4.4 on: actions have slots
            data.action_slot = action.slots.new(id_type="OBJECT", name=self.arm.name)
        self._last = {}
        return action

    def end_clip(self, name, action):
        """Put the finished action on an NLA track named after the clip."""
        data = self.arm.animation_data
        slot = getattr(data, "action_slot", None)
        data.action = None
        track = data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, int(action.frame_range[0]), action)
        strip.name = name
        if slot is not None and hasattr(strip, "action_slot"):
            strip.action_slot = slot
        strip.extrapolation = "HOLD"
        track.mute = True
        self.tracks[name] = track
        self.reset_pose()

    def show(self, name):
        """Make clip `name` the one a frame change shows (for measuring and rendering)."""
        for clip, track in self.tracks.items():
            track.mute = clip != name
        self.reset_pose()

    def show_all(self):
        """Every clip's track live again, as the exporter wants them."""
        for track in self.tracks.values():
            track.mute = False
            track.is_solo = False
        self.reset_pose()
