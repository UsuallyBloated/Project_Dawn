# The gnome's animation clips: what each one is, in numbers, and how one frame of it is keyed.
#
# The clips are built by code on the gnome's own Rigify rig (never by hand in a .blend), so a
# clip is retuned by changing a number here and rebuilding. `build_gnome_anims.py` builds them
# and exports the game's file; `preview_gnome_anims.py` renders one to look at.
#
# The body faces -Y, its left is +X, up is +Z; lengths are metres on a body 0.98 m tall whose
# leg, hip to ankle, is 0.32 m. Angles are degrees. In a pitch, more than 0 is toes down.
#
# The clips: `idle`; two gaits, `walk` and `run`; the jump's three, `jump`, `fall` and
# `land` (see "the jump" further down); and `turn_left` and `turn_right`, the shuffle round
# while the game turns a standing body, with the closing steps that end one (see "turning
# on the spot").
#
#   walk  a foot always on the ground, heel then toe, the trunk nearly upright. For slowed
#         movement (crouched, snared, overloaded): the game uses it up to 2 m/s.
#   run   the character's own way of moving, at the game's run speed and faster. The gnome's
#         legs are short and the game runs fast, so each step is a third ground and two thirds
#         air: the body leaves the ground between steps and glides, front leg out and back leg
#         trailing, and the arms swing little (the user, 2026-12-02: "double the stride
#         length, maybe adding a slide while both feet are off of the ground", "the hand
#         movement is excessive at full speed"). Feet under the hips, the head nodding as each
#         foot lands, the push off the toes, the front leg kicked out and landing on its heel,
#         the knees tracking straight ahead. Four steps a second at the game's run speed.
#
# There was a third, a short-striding jog between the two; the user dropped it on 2026-12-08
# ("we will just use the walk and the run").

import math

import bpy
from mathutils import Matrix, Quaternion, Vector

from anim_measure import Measure
from rigify_keys import IDENT, hermite, keyed, lerp, rx, ry, rz, smooth

FPS = 30

# ---- the rig's own measurements, taken on the rest pose -------------------------------------


LIMBS = ("DEF-upper_arm", "DEF-forearm", "DEF-hand", "DEF-thigh", "DEF-shin", "DEF-foot", "DEF-toe")
LEGS = ("DEF-thigh", "DEF-shin", "DEF-foot", "DEF-toe")


class Rest:
    """What the clips need to know about the body as it stands at rest."""

    def __init__(self, rig):
        self.ankle_x = abs(rig.world("DEF-foot.L").x)              # how wide the rest pose stands
        self.leg = ((rig.world("DEF-thigh.L") - rig.world("DEF-shin.L")).length
                    + (rig.world("DEF-shin.L") - rig.world("DEF-foot.L")).length)
        self.toe_joint = rig.world("DEF-foot.L") - rig.world("DEF-toe.L")   # joint -> ankle
        self.head_top = rig.world("DEF-spine.006", True).z
        self.ankle = rig.world("DEF-foot.L")                       # where the left foot's target rests
        # each forearm's line at rest, elbow to wrist: a hand placed by IK is turned with it
        self.forearm = {side: (rig.world("DEF-hand." + side) - rig.world("DEF-forearm." + side)).normalized()
                        for side in ("L", "R")}
        self.pivot = rig.world("torso")                            # the point the trunk turns about
        self.pelvis_pivots = {}                # a turned clip's `turned` -> pelvis_pivot() for it
        self.thigh_skin = {}                   # key_thigh_skin()'s count, by side, through a clip
        self.planted = None                    # planted_spot(), once found


def pelvis_pivot(rig, turn):
    """The point, seen from above, the pelvis turns about when the hips control is turned
    `turn` degrees under a trunk at rest. Measured: this rig turns the pelvis about a point a
    centimetre off the trunk's own pivot, and not quite the same point for every angle."""
    hips = rig.bones["hips"]
    rig.reset_pose()
    bpy.context.view_layer.update()
    before = rig.world("DEF-thigh.L").to_2d()
    at_rest = hips.bone.matrix_local.to_3x3()
    hips.rotation_mode = "QUATERNION"
    hips.rotation_quaternion = (at_rest.inverted() @ rig._in_arm(rz(turn)) @ at_rest).to_quaternion()
    bpy.context.view_layer.update()
    after = rig.world("DEF-thigh.L").to_2d()
    rig.reset_pose()
    bpy.context.view_layer.update()
    round_by = rz(turn).to_2x2()
    centre = (Matrix.Identity(2) - round_by).inverted() @ (after - round_by @ before)
    return Vector((centre.x, centre.y, 0.0))


def setup(rig):
    """Rest pose, the limbs driven the way the clips key them, and the rest measurements."""
    rig.reset_pose()
    for side in ("L", "R"):
        rig.bones["upper_arm_parent." + side]["IK_FK"] = 1.0     # arms by rotation
        rig.bones["thigh_parent." + side]["IK_FK"] = 0.0         # legs by a foot target
        rig.bones["thigh_parent." + side]["pole_vector"] = True  # knees aim at a target of their own
        rig.bones["thigh_parent." + side]["pole_parent"] = 0     # which stays put in the world
    add_toe_tips(rig)
    bpy.context.view_layer.update()
    rest = Rest(rig)
    # for a clip that lays the body on the ground: the body's skin, where the soles are, and
    # which of its parts are the trunk and the head
    rest.measure = Measure(rig)
    rest.sole = rest.measure.lowest()
    rest.trunk = tuple(sorted({name for name in rest.measure.top if name and not name.startswith(LIMBS)}))
    for clip in CLIPS.values():
        turned = clip.get("turned", 0.0)
        if turned and turned not in rest.pelvis_pivots:
            rest.pelvis_pivots[turned] = pelvis_pivot(rig, turned - TURNED_CHEST * turned)
    return rest


def add_toe_tips(rig):
    """The rig's toe bone runs from the ball of the foot to the tip, so the toes could not bend
    on their own (the user, 2026-12-07: the toes are only the front of that bone). This splits
    its front off at the toe crease, CREASE_TO_BALL ahead of the ball, into a bone of its own,
    TIP_BONE, and hands the mesh ahead of the crease to it, blended over CREASE_BLEND either
    side. In memory only, like everything here: the rig file is not saved. Run twice, it
    does nothing the second time."""
    arm, body = rig.arm, rig.body
    if TIP_BONE + "L" in arm.data.bones:
        return
    view = bpy.context.view_layer
    active = view.objects.active
    view.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    bones = arm.data.edit_bones
    for side in ("L", "R"):
        toe = bones["DEF-toe." + side]
        ball, end = arm.matrix_world @ toe.head, arm.matrix_world @ toe.tail
        crease = toe.head.lerp(toe.tail, CREASE_TO_BALL.y / (ball.y - end.y))
        tip = bones.new(TIP_BONE + side)
        tip.head, tip.tail, tip.roll = crease, toe.tail.copy(), toe.roll
        toe.tail = crease                    # same line and roll: the toe bone turns as before
        tip.parent, tip.use_connect, tip.use_deform = toe, True, True
        for collection in toe.collections:
            collection.assign(tip)
    bpy.ops.object.mode_set(mode="OBJECT")
    view.objects.active = active
    for side in ("L", "R"):
        toe = arm.data.bones["DEF-toe." + side]
        ball, crease = arm.matrix_world @ toe.head_local, arm.matrix_world @ toe.tail_local
        ahead, at = (crease - ball).normalized(), (crease - ball).length
        group_toe = body.vertex_groups["DEF-toe." + side]
        group_tip = body.vertex_groups.new(name=TIP_BONE + side)
        for v in body.data.vertices:
            w = next((g.weight for g in v.groups if g.group == group_toe.index), 0.0)
            if w <= 0.0:
                continue
            share = smooth(((body.matrix_world @ v.co - ball).dot(ahead) - at + CREASE_BLEND)
                           / (2.0 * CREASE_BLEND))
            if share <= 0.0:
                continue
            group_tip.add([v.index], w * share, "REPLACE")
            if share >= 1.0:
                group_toe.remove([v.index])
            else:
                group_toe.add([v.index], w * (1.0 - share), "REPLACE")


THIGH_SKIN_BONE = "MCH-thigh_tweak."


def thigh_skin_turn(rig, side):
    """How the rig turns the top of a thigh's skin, and how far that is from the thigh's own
    turn: (the turn the rig gives it, the thigh's, degrees from the first to the second about
    the thigh). The rig points THIGH_SKIN_BONE down the thigh from its rest by the least turn
    (a swing), so the top of the skin follows the thigh's swing and not its roll, and the rest
    of the roll is spread down the skin to the knee (the bone halfway down takes half, the
    short way round)."""
    pb = rig.bones[THIGH_SKIN_BONE + side]
    parent = pb.parent
    at_rest = (parent.matrix.to_3x3() @ (parent.bone.matrix_local.inverted()
                                         @ pb.bone.matrix_local).to_3x3()).normalized()
    thigh = rig.bones["ORG-thigh." + side].matrix.to_3x3().normalized()
    swung = at_rest.col[1].rotation_difference(thigh.col[1]).to_matrix() @ at_rest
    across, along_it = swung.col[0], thigh.col[1]
    return swung, thigh, math.degrees(math.atan2(across.cross(thigh.col[0]).dot(along_it),
                                                 across.dot(thigh.col[0])))


def key_thigh_skin(rig, rest, frame, keep=1.0):
    """Key the top of each thigh's skin turned `keep` of the rig's way (`thigh_skin_turn`)
    and the rest of the way with the thigh. When a thigh rolls far (getting up, the right leg
    coming in under him), the rig's way passes 180 degrees: the bone halfway down the skin,
    which takes half of it the short way round, then flips to the other side in a frame. Here
    that distance is followed from frame to frame through a clip (so it may read past 180 and
    come back), and only `keep` of it is given to the skin, the bone pointed down the thigh
    already. `keep` of 1 is the rig as it is; every clip keys this bone (a clip that never
    sits leaves it to the rig, `key_modes`), so none is left turned by another. Call it at a
    clip's frames in order: frame 0 starts the count afresh, where the rig reads it (every
    clip keeps all of it at frame 0)."""
    if frame == 0:
        rest.thigh_skin = {}
    for side in ("L", "R"):
        swung, thigh, apart = thigh_skin_turn(rig, side)
        last = rest.thigh_skin.get(side)
        if last is not None:
            apart = last + (apart - last + 180.0) % 360.0 - 180.0
        rest.thigh_skin[side] = apart
        skin = Matrix.Rotation(math.radians((1.0 - keep) * apart), 3, thigh.col[1]) @ swung
        pb = rig.bones[THIGH_SKIN_BONE + side]
        parent = pb.parent
        at_rest = (parent.matrix.to_3x3() @ (parent.bone.matrix_local.inverted()
                                             @ pb.bone.matrix_local).to_3x3()).normalized()
        q = (at_rest.inverted() @ skin).to_quaternion()
        prev = rig._last.get(pb.name)
        if prev is not None and prev.dot(q) < 0.0:
            q.negate()                                 # the short way round between keys
        rig._last[pb.name] = q.copy()
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = q
        pb.keyframe_insert("rotation_quaternion", frame=frame)


def key_modes(rig, knee_aim, turned=0.0, rest=None):
    """Key the limb switches into the clip, and aim each knee: `knee_aim` is how far off the
    centre line, how far ahead and how high the point each knee points at is. Without an aim
    of its own a knee follows the pelvis as it turns, and the leg bows in and out. In a clip
    whose legs run `turned` degrees to the left of straight ahead, the aims are turned with
    them (about `rest`'s pivot)."""
    for side, sign in (("L", 1.0), ("R", -1.0)):
        rig.key_prop("upper_arm_parent." + side, "IK_FK", 1.0)
        rig.key_prop("thigh_parent." + side, "IK_FK", 0.0)
        rig.key_prop("thigh_parent." + side, "pole_vector", True)
        rig.key_prop("thigh_parent." + side, "pole_parent", 0)
        aim = Vector((sign * knee_aim[0], -knee_aim[1], knee_aim[2]))
        rig.key_at("thigh_ik_target." + side, 0, turned_about(rest, turned, aim) if turned else aim)
    for side in ("L", "R"):              # the rig turns the thighs' skin, unless the clip does
        pb = rig.bones[THIGH_SKIN_BONE + side]
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Quaternion()
        pb.keyframe_insert("rotation_quaternion", frame=0)


def turned_about(rest, turned, point):
    """`point` (in the world) carried `turned` degrees to the left about the upright line
    through the trunk's pivot: where a thing of the legs' is when they run that way."""
    pivot = Vector((rest.pivot.x, rest.pivot.y, 0.0))
    return pivot + rz(turned) @ (Vector(point) - pivot)


def key_toes(rig, side, frame, foot, toes, at_crease=False):
    """Key one foot's front: `foot` is the foot's turn and `toes` the turn of the part that
    folds at the hinge. At the ball (the default) the whole front folds and the toe bone runs
    on in line with it; `at_crease`, the front stays with the foot and the toes fold alone.
    Every clip keys the toes, so none leaves them where another clip put them."""
    front = foot if at_crease else toes
    rig.key_rot("toe_ik." + side, frame, front, foot)
    rig.key_rot(TIP_BONE + side, frame, toes, front)


def rolled(rig, bone, degrees):
    """A turn of `degrees` about the bone's own length as it lies at rest (as the body sees it)."""
    if not degrees:
        return IDENT
    along_it = (rig.turn @ rig.bones[bone].bone.matrix_local.to_3x3().col[1]).normalized()
    return Matrix.Rotation(math.radians(degrees), 3, along_it)


def tilted(rig, bone, degrees):
    """A turn of `degrees` about the axis through the bone's flat side as it lies at rest (for a
    hand, through the palm): the bone swings within that flat."""
    if not degrees:
        return IDENT
    through_it = (rig.turn @ rig.bones[bone].bone.matrix_local.to_3x3().col[2]).normalized()
    return Matrix.Rotation(math.radians(degrees), 3, through_it)


def key_arm(rig, side, frame, down, carry, bend, wrist, roll=0.0, tilt=0.0):
    """Key one arm from an A-pose rest. Built in order: bring the arm down (`down`), bend the
    elbow, then `carry` the whole arm (the swing from the shoulder and its turns). `roll` turns
    the hand about the forearm's length (the palm over), the forearm taking half of it; `tilt`
    swings the hand sideways at the wrist, within the flat of the palm (turned first, so the
    palm faces where it would without it)."""
    upper = carry @ down
    fore = carry @ rx(-bend) @ down @ rolled(rig, "forearm_fk." + side, 0.5 * roll)
    hand = carry @ rx(-bend + wrist) @ down @ rolled(rig, "hand_fk." + side, roll) @ tilted(rig, "hand_fk." + side, tilt)
    rig.key_rot("upper_arm_fk." + side, frame, upper)
    rig.key_rot("forearm_fk." + side, frame, fore, upper)
    rig.key_rot("hand_fk." + side, frame, hand, fore)


def spline(points, slope_first, slope_last, s):
    """A smooth curve through (s, value) points: it leaves the first at `slope_first`, reaches
    the last at `slope_last`, and passes each point between at the slope of its neighbours."""
    last = len(points) - 2
    for i in range(last + 1):
        (s0, v0), (s1, v1) = points[i], points[i + 1]
        if s <= s1 or i == last:
            m0 = slope_first if i == 0 else (v1 - points[i - 1][1]) / (s1 - points[i - 1][0])
            m1 = slope_last if i == last else (points[i + 2][1] - v0) / (points[i + 2][0] - s0)
            span = s1 - s0
            return hermite(v0, m0 * span, v1, m1 * span, (s - s0) / span)


# ---- the foot, measured on the rest pose (+Y is backward) -----------------------------------
# The joint between the toes and the foot is the head of the toe bone; the toes' front edge is
# the front of their mesh, at the sole. A heel lift hinged anywhere else lifts the toes.
JOINT_TO_ANKLE = Vector((0.0, 0.039, 0.062))   # from that joint back and up to the ankle
EDGE_TO_JOINT = Vector((0.0, 0.100, 0.033))    # from the toes' front edge back and up to the joint
HEEL = Vector((0.0, -0.036, 0.094))            # from the heel's back corner, at the sole, to the ankle
# The toes proper are only the front of the rig's toe bone; add_toe_tips gives them a bone of
# their own from the crease. A gait that hinges its push there ("hinge": "crease") keeps the
# front of the foot, ball to crease, in line with the foot as the heel comes up.
TIP_BONE = "DEF-toe_tip."
CREASE_TO_BALL = Vector((0.0, 0.0605, 0.0105))  # from the toe crease back and up to the ball joint
CREASE_BLEND = 0.008                            # metres either side of the crease the mesh's weight is shared
CREASE_TO_ANKLE = CREASE_TO_BALL + JOINT_TO_ANKLE
EDGE_TO_CREASE = EDGE_TO_JOINT - CREASE_TO_BALL

# ---- a step: the numbers a gait uses unless it gives its own (the run's) ---------------------
REACH_FRONT, REACH_BACK = 0.20, -0.23    # where the planted foot is as it lands and as it leaves
HIP_TURN = 11.0               # the pelvis turns the leading hip forward
LEAN = 13.0                   # the trunk leans into the run
KNEE_AIM = (0.060, 5.0, 0.22) # far enough ahead that the knees point straight forward
KNEE_AIM_REACH = 1.0          # metres ahead of the leg a knee aimed frame by frame is aimed at
# Landing: on the heel, toes up, then a roll flat.
HEEL_LAND = 24.0              # degrees the toes are up as the heel touches
HEEL_ROLL = 0.28              # share of the time on the ground the foot takes to roll flat
# The push, in shares of the time a foot is on the ground.
HEEL_OFF = 0.36               # the heel starts to lift; the toes stay flat on the ground
BEND_FULL = 0.95              # the joint between the toes and the foot has bent all it will
TOE_BEND = 58.0               # how far that joint bends
TIP_FROM, TIP_UP = 0.78, 20.0 # the last of the push tips the toes up onto their front edge
# How far an ankle is from the body's centre line. The rest pose stands wide (0.129 m, the
# legs splayed out from hips 0.065 m off centre); a run lands its feet under the hips.
TRACK = 0.055                 # planted
TRACK_SWING = 0.066           # a little wider in the air, to pass the planted leg
SWAY = 0.009                  # the body shifts over the planted foot
# The head and chest give a little as each foot lands, the head a moment after the chest.
HEAD_NOD = 4.5                # degrees, chin down
CHEST_GIVE = 1.5
HEAD_LAG, CHEST_LAG = 0.24, 0.14         # shares of a step (half a cycle) after the footfall
# The arms hang from an A-pose rest (44 out from straight down). Swing is the upper arm about
# the shoulder in the chest's own frame (the chest leans about 15 forward, so 30 back here is
# 45 back to the eye); more than 0 is back. The arms are short and the head is big: a forward
# swing past about 35 with a tight elbow puts the hand in the face.
ARM_DOWN = 34.0               # from the rest pose to hanging
ELBOW_OUT = 6.0               # the elbow flares clear of the ribs and hip on the back swing
ARM_IN = 4.0                  # the whole arm turns toward the centre line in front
TWIST_BACK, TWIST_FRONT = 4.0, 14.0      # the forearm points in across the chest in front
ELBOW_LAG = 0.06              # share of a cycle the elbow runs behind the shoulder
WRIST_LAG = 0.07              # and the hand behind the forearm
# A gait run to one side (the user, 2026-12-09, on the animation list's next item: "Strafing
# sounds good! go ahead."). The game moves a body sideways and on the diagonals as fast as
# forward, facing the way it faced. So the legs run the gait exactly as they run it ahead,
# pelvis, knees and feet turned to point along the way he travels, and the trunk above them
# turns back toward where he faces: the chest part of the way, the head nearly all of it.
# He leans the way he runs. `turned` is how far to the left of straight ahead the legs run:
# 90 is a run to his left, 45 the diagonal, less than 0 to his right.
TURNED_CHEST = 0.5            # of the legs' turn the chest keeps
TURNED_HEAD = 0.13            # and the head


class Gait:
    """One way of moving over the ground: the numbers the gaits do not share. A number the
    gait does not give is the one above (the run gives few; the walk, which is not a run,
    gives most)."""

    def __init__(self, **numbers):
        self.__dict__.update(numbers)

    def get(self, name, default):
        return self.__dict__.get(name, default)

    @property
    def ground_speed(self):
        """Metres a second the ground passes under the planted foot when the clip plays at
        its own rate. The game plays the clip by the body's real speed over this."""
        reach = self.get("reach_front", REACH_FRONT) - self.get("reach_back", REACH_BACK)
        return reach / self.stance * FPS / self.frames


def heel_shift(pitch):
    """Where the ankle goes, (forward, up), when the foot stands on its heel's back corner
    with the toes up."""
    moved = rx(pitch) @ HEEL - HEEL
    return -moved.y, moved.z


def push_shift(bend, tip, at_crease=False):
    """Where the ankle goes, (forward, up), when the toes tip up by `tip` about their front
    edge and the foot folds a further `bend` at the joint behind them: the ball, or with
    `at_crease` the toe crease, the front of the foot then going up with the heel."""
    edge, ankle = (EDGE_TO_CREASE, CREASE_TO_ANKLE) if at_crease else (EDGE_TO_JOINT, JOINT_TO_ANKLE)
    moved = rx(tip) @ edge - edge + rx(tip + bend) @ ankle - ankle
    return -moved.y, moved.z


def stance_state(s, gait):
    """(forward, lift, foot pitch, toes' pitch) of the ankle at share s of the time on the
    ground. Lands on the heel, rolls flat, then pushes: the heel comes up about the toe joint
    while the toes lie flat, and at the end the toes tip up onto their front edge."""
    fwd = lerp(gait.get("reach_front", REACH_FRONT), gait.get("reach_back", REACH_BACK), s)
    heel_roll = gait.get("heel_roll", HEEL_ROLL)
    roll = 0.0
    if s < heel_roll:
        settle = gait.get("roll_settle", 0)
        if settle:
            # turns soonest just after the heel lands and slows over the rest, so the toes
            # settle onto the ground rather than slapping down: (1 - u)^n (1 + n u) of the
            # landing pitch is left at share u of the roll, starting and ending still
            # `roll_start` (0 to 1) is the share of its fastest the turn already has as the heel
            # touches: at 0 the foot waits a moment on its heel before it starts down, which
            # reads as a stiff landing; above 0 it gives at once (1 + k u, with k under n)
            u = s / heel_roll
            left = (1.0 - u) ** settle * (1.0 + settle * (1.0 - gait.get("roll_start", 0.0)) * u)
        else:
            left = 0.5 * (1.0 + math.cos(math.pi * s / heel_roll))
        roll = -gait.get("heel_land", HEEL_LAND) * left
    # The push: the heel comes up about the toe joint. A gait may start it before the roll has
    # quite finished (the walk does, so the back foot rises onto its toes as the shin leans
    # over it instead of bending at the ankle); the two then add, both small where they meet,
    # and both start and end still, so neither jumps.
    heel_off = gait.get("heel_off", HEEL_OFF)
    tip_from = gait.get("tip_from", TIP_FROM)
    bend_full = gait.get("bend_full", BEND_FULL)
    bend = gait.get("toe_bend", TOE_BEND) * smooth((s - heel_off) / (bend_full - heel_off))
    tip = gait.get("tip_up", TIP_UP) * max(0.0, (s - tip_from) / (1.0 - tip_from)) ** 1.6
    rf, rz = heel_shift(roll)
    pf, pz = push_shift(bend, tip, gait.get("hinge", "ball") == "crease")
    return fwd + rf + pf, rz + pz, roll + tip + bend, roll + tip


def leaving_slope(gait):
    """How fast the ankle is going forward as the foot leaves the ground, per share of the
    swing: the swing starts at the speed the push ended at."""
    eps = 1e-4
    return ((stance_state(1.0, gait)[0] - stance_state(1.0 - eps, gait)[0]) / eps
            * (1.0 - gait.stance) / gait.stance)


def landing_turn(gait):
    """How fast the foot is turning toes-down as the heel lands, per share of the swing: what
    the roll flat starts at (`roll_start`). The swing's turn arrives at this rate, so the foot
    turns through the landing without stopping."""
    eps = 1e-4
    return ((stance_state(eps, gait)[2] - stance_state(0.0, gait)[2]) / eps
            * (1.0 - gait.stance) / gait.stance)


def landing_slope(gait):
    """How fast the ankle is going backward as the foot lands, per share of the swing: the
    gait's share of the ground's own speed. Set, not read off the way the foot rolls flat:
    it decides how far the kick goes, and the two should not move each other."""
    reach = gait.get("reach_back", REACH_BACK) - gait.get("reach_front", REACH_FRONT)
    return gait.land_speed * reach * (1.0 - gait.stance) / gait.stance


def foot_state(gait, phi):
    """(forward, lift, pitch, toes' pitch, track) of an ankle at phase phi of the cycle."""
    phi %= 1.0
    planted = gait.get("track", TRACK)
    if phi < gait.stance:
        fwd, lift, pitch, toes = stance_state(phi / gait.stance, gait)
        return fwd, lift, pitch, toes, planted
    s = (phi - gait.stance) / (1.0 - gait.stance)
    f0, z0, p0, t0 = stance_state(1.0, gait)
    f1, z1, p1, _ = stance_state(0.0, gait)
    fwd, lift = gait.swing(gait, s, (f0, z0), (f1, z1), phi)
    if gait.get("pitch_flowing", False):
        # one smooth curve through the keys, never stopping at them: the foot turns as a whole
        # from the push to the landing, and arrives turning as fast as the roll flat begins
        # (still, unless the gait has a `roll_start`)
        pitch = spline([(0.0, p0)] + gait.pitch_keys + [(1.0, p1)], 0.0, landing_turn(gait), s)
    else:
        pitch = keyed([(0.0, p0)] + gait.pitch_keys + [(gait.toes_up_by, p1), (1.0, p1)], s)
    track = planted + (gait.get("track_swing", TRACK_SWING) - planted) * math.sin(math.pi * s) ** 2
    # the toes stay folded back for a moment after they leave, then fall in line with the foot
    bend = (p0 - t0) * (1.0 - smooth(s / gait.bend_gone))
    return fwd, lift, pitch, pitch - bend, track


def impact(phi, lag):
    """A pulse on every footfall (two a cycle): 1.0 at `lag` of a step after the foot lands,
    sharp at the dip and flat on the way back (about -0.55 at its lowest). Smooth and looping."""
    a = 2.0 * math.pi * ((2.0 * phi) % 1.0 - lag)
    return (math.cos(a) + 0.3 * math.cos(2.0 * a)) / 1.3


def arm_state(gait, ph):
    """(back share, swing, bend) of an arm whose own-side foot is at phase ph. The arm is all
    the way back as that foot lands in front."""
    back = 0.5 + 0.5 * math.cos(2.0 * math.pi * ph)
    late = 0.5 + 0.5 * math.cos(2.0 * math.pi * (ph - ELBOW_LAG))
    return (back, lerp(gait.arm_front, gait.arm_back, back),
            lerp(gait.elbow_front, gait.elbow_back, late))


def key_gait(gait, turned=0.0):
    """The per-frame keyer of a running gait: straight ahead, or with `turned` the same gait
    run that many degrees to the left of the way he faces."""

    lean = gait.get("lean", LEAN)
    hip_turn = gait.get("hip_turn", HIP_TURN)
    chest_turn = gait.get("chest_turn", 11.0)
    chest_give = gait.get("chest_give", CHEST_GIVE)
    head_pitch = gait.get("head_pitch", -9.0)
    head_nod = gait.get("head_nod", HEAD_NOD)
    sway_by = gait.get("sway", SWAY)
    arm_in = gait.get("arm_in", ARM_IN)
    twist_front = gait.get("twist_front", TWIST_FRONT)
    twist_back = gait.get("twist_back", TWIST_BACK)

    def key(rig, rest, frame, phi):
        c = math.cos(2.0 * math.pi * phi)             # +1 when the left foot lands in front
        # the body: leaning in, over the planted foot, rising and falling with the steps
        sway = sway_by * math.cos(2.0 * math.pi * (phi - gait.sway_at))
        if turned:
            # the pelvis and the legs are the gait's own, carried round by `way`; the trunk
            # leans the way he runs and faces `chest_way`, between that and straight ahead
            way = rz(turned)
            chest_way = TURNED_CHEST * turned
            trunk = way @ rx(lean) @ rz(chest_way - turned)
            # the pelvis turns under the trunk about a point of its own, a little off the
            # trunk's: without this it would sit that far from where the gait has it
            off = rest.pelvis_pivots[turned] - Vector((rest.pivot.x, rest.pivot.y, 0.0))
            slip = way @ rx(lean) @ (rz(chest_way - turned) @ off - off)
            rig.key_loc("torso", frame, way @ Vector((sway, 0.0, gait.height(gait, phi))) - slip)
            rig.key_rot("torso", frame, trunk)
            rig.key_rot("hips", frame, rz(turned - chest_way - hip_turn * c))
            rig.key_rot("chest", frame, rz(chest_turn * c) @ rx(2.0 + chest_give * impact(phi, CHEST_LAG)))
            # the head is turned from straight ahead, whatever the trunk under it does
            head = (rz(TURNED_HEAD * turned) @ rx(lean) @ rz(-gait.head_turn * c)
                    @ rx(head_pitch + head_nod * impact(phi, HEAD_LAG)))
            rig.key_rot("head", frame, head, trunk)
        else:
            rig.key_loc("torso", frame, (sway, 0.0, gait.height(gait, phi)))
            rig.key_rot("torso", frame, rx(lean))
            rig.key_rot("hips", frame, rz(-hip_turn * c))  # the hip of the leading leg goes forward
            # shoulders counter the hips; the chest gives a little on each footfall
            rig.key_rot("chest", frame, rz(chest_turn * c) @ rx(2.0 + chest_give * impact(phi, CHEST_LAG)))
            # eyes stay on the road; the head nods as the foot lands, a moment after the chest
            rig.key_rot("head", frame, rz(-gait.head_turn * c) @ rx(head_pitch + head_nod * impact(phi, HEAD_LAG)))

        for side, sign, ph in (("L", 1.0, phi), ("R", -1.0, phi + 0.5)):
            fwd, lift, pitch, toes, track = foot_state(gait, ph)
            step = (sign * (track - rest.ankle_x), -fwd, lift)
            foot, front = rx(pitch), rx(toes)
            if turned:
                spot = Vector((sign * rest.ankle.x, rest.ankle.y, rest.ankle.z))
                step = turned_about(rest, turned, spot + Vector(step)) - spot
                foot, front = way @ foot, way @ front
            rig.key_loc("foot_ik." + side, frame, step)
            rig.key_rot("foot_ik." + side, frame, foot)
            key_toes(rig, side, frame, foot, front, gait.get("hinge", "ball") == "crease")
            # arms: opposite the legs
            back, swing, bend = arm_state(gait, ph)
            _, swing_was, bend_was = arm_state(gait, ph - WRIST_LAG)
            # the hand points where the forearm pointed a moment ago
            wrist = max(-gait.wrist_max, min(gait.wrist_max, (swing_was - bend_was) - (swing - bend)))
            down = ry(sign * (ARM_DOWN - ELBOW_OUT * back))
            carry = (rz(-sign * arm_in * (1.0 - back)) @ rx(swing)
                     @ rz(-sign * lerp(twist_front, twist_back, back)))
            key_arm(rig, side, frame, down, carry, bend, wrist)

        if gait.get("knees_on_line", False) and not turned:
            # A leg folded deep (the crouch) swings its knee so far that no one aim keeps it on
            # the line from hip to ankle through the whole stride: the pose as keyed is read
            # back, and each knee is aimed straight ahead across that line on this frame
            bpy.context.scene.frame_set(frame)
            for side in ("L", "R"):
                hip, ankle = rig.world("DEF-thigh." + side), rig.world("DEF-foot." + side)
                down_leg = (ankle - hip).normalized()
                ahead = Vector((0.0, down_leg.z, -down_leg.y)).normalized()   # square to the leg, no sideways part
                rig.key_at("thigh_ik_target." + side, frame, (hip + ankle) * 0.5 + ahead * KNEE_AIM_REACH)

    return key


# ---- what the gaits share in the air and through the push -----------------------------------
def kick_swing(gait, s, start, end, _phi):
    """The foot's way through the air, (forward, lift). It leaves at the speed it had on the
    ground, so it goes on backward for a moment after the push; late on it kicks out past
    its landing spot, and up, and is drawn back and down onto that spot."""
    late = max(0.0, (s - gait.reach_from) / (1.0 - gait.reach_from))
    kick = math.sin(math.pi * late) ** 2
    fwd = hermite(start[0], leaving_slope(gait), end[0], landing_slope(gait), s) + gait.reach_out * kick
    def lift_at(s):
        k = math.sin(math.pi * max(0.0, (s - gait.reach_from) / (1.0 - gait.reach_from))) ** 2
        return (lerp(start[1], end[1], s) + gait.swing_lift * math.sin(math.pi * s ** gait.swing_peak)
                + gait.kick_lift * k)
    return fwd, lift_at(touch_time(gait, s))


def touch_time(gait, s):
    """The share of the swing the foot's height is read at. Over the last `touch_soft` of the
    swing the foot's way down is slowed so it meets the ground at `touch_speed` of the speed
    it would have had, instead of arriving at full speed and stopping dead. The time is
    warped, not the height: the foot reaches the ground at the same moment, and keeps its own
    speed where the window begins."""
    soft = gait.get("touch_soft", 0.0)
    if not soft or s <= 1.0 - soft:
        return s
    r = gait.get("touch_speed", 0.0)
    x = (1.0 - s) / soft
    return 1.0 - soft * (r * x + (2.0 - 2.0 * r) * x * x + (r - 1.0) * x * x * x)


def push_rise(gait, phi):
    """How much higher the body is than its own height curve has it, for a gait with a
    `lift_off`: nothing as a foot lands, `lift_off` as one leaves. The push ends up on the
    toes, which lifts the ankle, and the leg can only stay long behind if the hip goes up with
    it. It comes down again through the flight at an even pace, and the rise on the ground
    starts and ends at that pace, so the body's height has no corner."""
    lift = gait.get("lift_off", 0.0)
    u = (phi % 0.5) / 0.5                             # share of a step since a foot landed
    ground = gait.stance / 0.5
    if u < ground:
        slope = -ground / (1.0 - ground)              # the flight's own fall, at both ends
        return lift * hermite(0.0, slope, 1.0, slope, u / ground)
    return lift * (1.0 - (u - ground) / (1.0 - ground))


# ---- the run: a footfall, a push and a glide between them -------------------------------------
# A foot is on the ground for a sixth of the cycle, so each step is one part ground to two
# parts air. The clip is keyed slow, 32 frames a cycle, so a foot's five frames on the ground
# are keyed finely; at the game's run speed it plays about twice as fast as it is keyed.
#
# The swinging foot's way through the air, as (share of the swing, forward, lift) between
# leaving the ground and landing. In order: it trails behind the body while the other leg
# leads the glide; it comes through under the hips while the other foot is on the ground
# (0.40 to 0.60 of the swing); it kicks out in front and holds there, leading the next
# glide; then it is drawn back and down onto its heel.
RUN_PATH = [
    (0.20, -0.140, 0.118),    # trailing: the leg long behind, the heel starting up
    (0.38, -0.120, 0.135),    # the heel up, about to come through
    (0.50, 0.040, 0.125),     # under the hips
    (0.62, 0.200, 0.100),     # the knee driven forward as the other foot leaves
    (0.72, 0.268, 0.078),     # kicked out: the leg the user drew (thigh 60, shin 34 ahead)
    (0.86, 0.264, 0.066),     # held there through the glide
]


def run_swing(gait, s, start, end, phi):
    """The foot's way through the air, (forward, lift), through the gait's `path` (RUN_PATH
    unless it gives its own). The path is where the foot is against the body, so the body's
    rise through each flight is added: a foot in the air goes up with the body that carries
    it, and the legs keep their shape."""
    path = gait.get("path", RUN_PATH)
    fwd = spline([(0.0, start[0])] + [(p[0], p[1]) for p in path] + [(1.0, end[0])],
                 leaving_slope(gait), landing_slope(gait), s)
    steps = [(0.0, start[1])] + [(p[0], p[2]) for p in path] + [(1.0, end[1])]
    # how steeply it comes down onto the heel, against a straight line from the hold
    drop = gait.land_drop * (end[1] - path[-1][2]) / (1.0 - path[-1][0])
    start_up = (path[0][2] - start[1]) / path[0][0]

    def lift_at(s):
        # the body is `lift_off` higher as this foot leaves than as it lands; that much is in
        # where the foot leaves from already, so it is taken off as the swing goes
        at = gait.stance + s * (1.0 - gait.stance)
        return (spline(steps, start_up, drop, s) + gait.height(gait, at) - gait.base
                - gait.get("lift_off", 0.0) * (1.0 - s))
    return fwd, lift_at(touch_time(gait, s))


def run_height(gait, phi):
    """Up through each flight as a thrown thing goes, down in a dip through each time on the
    ground; the dip is as deep as it must be for the two to meet without a corner. With
    `lift_off` the body is that much higher as a foot leaves than as one lands (`push_rise`);
    the flight then comes down by as much, still without a corner."""
    u = (phi % 0.5) / 0.5                             # share of a step since a foot landed
    ground = gait.stance / 0.5
    if u < ground:
        dip = 4.0 * gait.rise * ground / (math.pi * (1.0 - ground))
        return gait.base - dip * math.sin(math.pi * u / ground) + push_rise(gait, phi)
    t = (u - ground) / (1.0 - ground)
    return gait.base + push_rise(gait, phi) + gait.rise * (1.0 - (2.0 * t - 1.0) ** 2)


RUN = Gait(
    frames=32,
    stance=0.17,
    swing=run_swing,
    # The landing (2026-12-08, "soften the run's landing"): the heel came down speeding up, met
    # the ground at 56 mm a frame and stopped dead, with the leg reaching into the ground and
    # then buckling. Now the foot is drawn back nearer the ground's speed as it lands and its
    # way down is slowed over the last four frames, so the heel meets the ground at 35 mm a
    # frame; the leg is at its straightest a frame before the heel touches (knee 28) and is
    # already giving as it lands (45), on its way to 60 under the body.
    land_speed=0.85,
    land_drop=1.2,
    touch_soft=0.14, touch_speed=0.25,
    # The push folds at the toe crease (the toes' own bone): the front of the foot goes up with
    # the heel and only the toes stay flat, so the foot leaves pointed, 58 degrees up, rather
    # than hooked under at the ball. Up on its toes the ankle is 5 cm higher than the old fold
    # left it, so the body rises 2 cm more through the push than it lands at (`lift_off`) and
    # the foot leaves 2 cm further back: the pushing leg stays long behind.
    hinge="crease", toe_bend=44.0, tip_up=14.0,
    reach_back=-0.25,
    lift_off=0.020,
    pitch_keys=[(0.20, 66.0), (0.40, 60.0), (0.62, 12.0)],   # toes down while it trails
    toes_up_by=0.90,
    bend_gone=0.12,
    height=run_height,
    sway_at=0.085,            # the middle of the left foot's time on the ground
    base=-0.016,              # the body's height as a foot lands and as it leaves
    rise=0.035,               # how far it rises above that in the air
    # the arms swing through a small arc and the hands trail little
    arm_back=20.0, arm_front=-24.0,
    elbow_back=58.0, elbow_front=76.0,
    wrist_max=8.0,
    # the head holds nearly steady (the user, 2026-12-02: less left and right)
    head_turn=2.0,
)


# ---- the walk: for the slowest movement --------------------------------------------------------
# Not a run: a foot is always on the ground, and both are for a moment as the weight changes
# feet. The body is highest as it passes over the planted foot and lowest as the weight
# changes, the opposite of a run. The stride is short (the leg is 0.32 m), the trunk nearly
# upright, the arms swing a little from the shoulder. Second pass, 2026-12-04: the body rides
# higher so the planted leg straightens to about 15 degrees as it passes under the hips (it was
# bent 26 to 40 the whole way, a crouch), and the arms hang nearly straight. Third pass, the
# same day ("slightly rigid"): a fifth longer stride, the body dipping a little more as the
# weight changes feet so the leg reaching forward is not stretched, the arms swinging further
# with a looser elbow and the hands trailing. Fourth pass: a small kick of the front leg before
# the heel lands, and the back foot stays down longer and rolls up onto its toes. Fifth pass:
# the heel comes down with the toes 45 degrees up (16 before); landing on so steep a heel pulls
# the ankle back, so the foot lands 3 cm further ahead to keep the front leg reaching. Sixth
# pass ("less snappy", "a little longer"): the foot turns through the swing on one flowing curve
# instead of stopping at each key, its toes coming up over the second half of the swing rather
# than in the last two frames; it rolls flat after landing over more of the step; the toes
# straighten more slowly after the push; the stride is 0.435 m. Seventh pass: a 0.5 m stride. At
# that length a gentle up-and-down wave kept the body low too long and bent the knees to 47
# degrees after each landing, so the body's height is now worked out from the planted feet
# (`walk_height`); a slightly shorter time with both feet down; the toes start up earlier in the
# swing and the kick is smaller; the heel waits for the foot to roll flat before it rises.
# Eighth pass ("the impact on the heel is pretty abrupt"): the heel came down at 0.37 m/s and
# stopped dead, still sliding forward over the ground at 0.6 m/s (at a walk of 1 m/s), and the
# body dropped 1.5 mm in the instant of landing and bounced up again. Now the foot's last way
# down is slowed so the heel touches at 0.06 m/s, it lands nearer the ground's speed (0.3 m/s),
# and the body's height is the planted legs' height smoothed into one even dip a step.
# Ninth pass ("the front foot kinda flaps down"): the roll from heel to flat takes 0.55 of
# the time on the ground (0.42 before) and slows as the toes near the ground (`roll_settle`),
# so they settle rather than slap; the push runs to the end of the step so the heel's rise
# after it is not hurried more than it must be.
# Tenth pass ("roll up onto the toes instead of bending at just the ankle"): the heel starts
# up at 0.38 again, overlapping the last few degrees of the roll (the two add, so nothing
# jumps), and the push folds less at the toe joint (46 degrees, 56 before) while the toes tip
# up sooner and further (from 0.65, to 30 degrees): the foot rises as a whole onto the toes'
# front edge. With the back foot up sooner the body no longer has to dip so low as the feet
# change, so the knee after landing bends 23 degrees (42 before); the back knee 46 (37).
# Eleventh pass ("the model is dipping down with its knees as it steps... it should be slightly
# lifting up when it rolls from the heel to the toes"; "not enough lift or flex in the toes"):
# the body's height is worked out from straight legs (`walk_height_held`), so it is lowest as
# a heel lands and rises as the foot rolls through, and the legs, not the knees, carry the dip;
# the back leg lets go once the other heel is down. The stride sits 2 cm further back so the
# heel lands nearer under the body, and the back foot folds 56 degrees at the toe joint and
# tips 52 degrees onto its toes over the last fifth of the step, so its ankle comes forward
# and up and the body is free to rise. A holding leg's knee stays at 15 to 22 degrees (it was
# 17 to 46); the back knee bends to 29 as the foot leaves.
# Twelfth and thirteenth passes (the user's drawings, 2026-12-04 and 12-07: the back foot's toes
# flat on the ground and the bend at the ball of the foot, not the whole foot tipped past
# upright with the toes hooked under; the front toes 30 degrees up as the heel lands): the
# toes lie flat until the last tenth of the step and then tip only 20 degrees, the heel rising
# from 0.34 by the fold at the toe joint, so the back foot already stands about 46 degrees
# up with its toes flat as the front heel lands. The gnome's foot is long for its leg: with the
# toes flat the ankle sits further back as the foot leaves, so the stride is 0.45 m (0.50) or
# the back leg could not reach and the body would dip. The body rises 3.5 cm a step.
# Fourteenth pass ("reduce the amount of impact when the heel hits the ground"): the heel
# already touched at 0.08 m/s; the jolt was the body, falling into each heel strike and turning
# up at 13.6 m/s2 (at a walk of 1 m/s). Its height keeps two rises and falls a step (four
# before), so the turn is rounder: 9.2 m/s2, the knee after landing unchanged at 33 degrees.
# One (a plain wave) turns at 4.2 but bends that knee to 37.
# Fifteenth pass (a drawing: "the foot needs to be moved slightly forward and the bend in the
# ankle needs to be reduced and the bend in the foot increased"): as the front heel lands the
# back heel was barely up while its shin leaned 40 degrees, so the ankle carried the bend. The
# fold at the toe joint is now 62 degrees and done by 0.92 of the step (56 by 1.05), so the
# foot stands 52 degrees up two frames before it leaves (37), the ankle open and over the ball.
# The body rises 3.7 cm a step.
# Sixteenth pass (the user, 2026-12-07, on a picture of the foot's bones: the toes are only the
# front of the rig's toe bone): the toes have a bone of their own from the crease (add_toe_tips)
# and the walk's push folds there (hinge "crease"), the front of the foot rising with the heel and
# the toes flat. The longer lever lifts the ankle more for the same fold, so the heel comes up
# later (0.52 of the step, 0.34), when the planted leg is already behind the body: the back foot
# stands 45 degrees up as the front heel lands and 84 as it leaves, and the body rises 3.0 cm.
# Seventeenth pass ("lengthen the stride by allowing the pushing leg to get slightly straighter,
# then slow down the pace"): the foot leaves 7 cm further back (a 0.52 m stride, 0.45), the
# pushing leg reaching 0.93 of its length as it leaves (0.83, its knee bent 50 degrees), and the
# cycle is 24 frames (20). In the game the pace at a given speed follows the stride alone: at
# 1 m/s, 2.2 steps a second (2.6). The body rises 3.2 cm, the turn at the heel strike softer.
# Eighteenth pass (a screenshot: "the rear foot angle can be reduced on push off", drawn about
# 37 degrees up with the toes flat): the fold at the crease is 38 degrees (64) and the last tip
# 14 (20), so the rear foot stands 36 degrees up as the front heel lands, 40 late in the push
# and 52 only as it leaves (60, 67 and 84 before). A flatter foot keeps the ankle lower and
# further back, which the leg has to reach: the stride is 0.49 m (0.52) and the pushing leg
# ends at 0.96 of its length (0.93). 2.4 steps a second at 1 m/s; the body rises 3.0 cm.
# Nineteenth pass ("the impact of the heel feels a little too rigid"): the leg came down
# straightening 19 degrees a frame until the frame the heel touched, met the ground locked out
# at 0.68 m/s (at its own rate), the foot then waited on its heel while the knee buckled 11
# degrees in one frame and straightened again. Now the foot is drawn back nearer the ground's
# speed and comes down over its last four frames (`land_speed`, `touch_soft`), so the heel
# meets the ground at 0.38 m/s; the leg is at its straightest a frame before the heel lands
# and held a little short of locked (`straight_arrive`), so the knee is already giving as it
# touches and bends 5 degrees in the frame after (11); and the foot is turning toes-down as it
# lands and keeps on (`roll_start`), at no more than the old roll's fastest, instead of waiting
# a frame. The ankle now moves back under the hip at an even pace through the landing (21, 23,
# 23 mm a frame; 17, 32, 26 before). The swing is a centimetre lower. The body rises 3.2 cm.
# Where the hip is against the numbers `foot_state` gives, measured on the Gnome (2026-12-04):
# the hip joint is 0.389 m over the ground when the torso is at its rest height, the ankle
# 0.081 m when the foot is flat, and the hip is 0.057 m behind the foot's forward number, less
# 0.006 m as that side's hip turns forward with the leading leg.
HIP_HEIGHT, ANKLE_HEIGHT = 0.389, 0.081
HIP_BEHIND, HIP_TURN_SHIFT = 0.057, 0.006
LEG_LENGTH = 0.323


def walk_height(gait, phi):
    """The body's height: what straight legs would hold it at (`walk_height_held`), smoothed.
    Held by straight legs alone the body turns from falling to rising in an instant as the
    heel lands, a bounce; the smoothed curve keeps the first `smooth_terms` rises and falls a
    step of it, so the turn is rounded, and is pushed down only where it would ride above the
    highest the legs allow (`straight_max`): the knees give a little as the heel lands and
    nowhere else. The body is lowest as a heel lands and rises as the foot rolls from heel to
    toe (the user, 2026-12-04: "it should not do this. instead it should be slightly lifting up
    when it rolls from the heel to the toes")."""
    terms = gait.__dict__.get("_height_terms")
    if terms is None:
        terms = gait._height_terms = smooth_height_terms(gait)
    mean, waves, drop = terms
    return mean - drop + sum(a * math.cos(4.0 * math.pi * k * phi) + b * math.sin(4.0 * math.pi * k * phi)
                             for k, (a, b) in enumerate(waves, start=1))


def smooth_height_terms(gait, samples=360, rounds=60):
    """(mean, [(cos, sin) per harmonic], drop) of the smoothed body height: the held height's
    Fourier series over a step, cut after `smooth_terms` harmonics and tapered (Lanczos) so the
    cut does not ring. Where it rides above the highest the legs allow, the curve it is made
    from is pushed down there and smoothed again, so it is lowered where it must be and not
    everywhere; what little is left over is the drop, taken off the whole curve."""
    phis = [i / samples for i in range(samples)]
    ceiling = [walk_height_held(gait, p, gait.straight_max) for p in phis]
    target = [walk_height_held(gait, p) for p in phis]
    count = gait.smooth_terms
    cos_k = [[math.cos(4.0 * math.pi * k * p) for p in phis] for k in range(1, count + 1)]
    sin_k = [[math.sin(4.0 * math.pi * k * p) for p in phis] for k in range(1, count + 1)]

    def fit(values):
        mean = sum(values) / samples
        waves = []
        for k in range(1, count + 1):
            taper = 1.0 if k == 1 else math.sin(math.pi * k / (count + 1)) / (math.pi * k / (count + 1))
            a = sum(v * c for v, c in zip(values, cos_k[k - 1])) * 2.0 / samples
            b = sum(v * s for v, s in zip(values, sin_k[k - 1])) * 2.0 / samples
            waves.append((a * taper, b * taper))
        curve = [mean + sum(a * cos_k[k][i] + b * sin_k[k][i] for k, (a, b) in enumerate(waves))
                 for i in range(samples)]
        return mean, waves, curve

    for _ in range(rounds):
        mean, waves, curve = fit(target)
        over = [max(0.0, c - top) for c, top in zip(curve, ceiling)]
        if max(over) < 1e-5:
            break
        target = [t - o for t, o in zip(target, over)]
    drop = max(0.0, max(c - top for c, top in zip(curve, ceiling)))
    return mean, waves, drop


def walk_height_held(gait, phi, straight_most=None):
    """The body's height worked out from straight legs. Each planted leg holds the hip at a
    share of its length from its ankle (the body rides over the foot as over the top of a
    pole): `straight_land` as the heel lands, `straight` through the step. The back leg holds
    until the other heel is down, then lets go over the rest of its push (`loose`), so its
    knee bends only as the foot leaves; a landing foot takes hold over the last `arriving` of
    its swing. While both hold, the lower wins, blended over `blend` metres. With
    `straight_most`, every leg on the ground (let go or not) and the landing one are held at
    that share instead (the landing one at `straight_arrive` if that is less): the highest the
    body may go."""
    release = 0.5 / gait.stance                 # the other heel lands at this share of the step
    heights = []
    for ph in (phi, phi + 0.5):
        ph %= 1.0
        if ph < gait.stance:
            s = ph / gait.stance
            straight = lerp(gait.straight_land, gait.straight, smooth(s / 0.5))
            if straight_most is not None:
                straight = straight_most        # a planted leg cannot reach further, held or not
            elif s > release:
                straight = lerp(straight, gait.loose, smooth((s - release) / (1.0 - release)))
        elif ph > 1.0 - gait.arriving * (1.0 - gait.stance):
            span = gait.arriving * (1.0 - gait.stance)
            if straight_most is not None:
                # nor can a foot about to land; a gait may hold it a little short of that
                # (`straight_arrive`), so the knee is not locked out as it comes down
                straight = min(straight_most, gait.get("straight_arrive", straight_most))
            else:
                straight = lerp(gait.loose, gait.straight_land, smooth((ph - (1.0 - span)) / span))
        else:
            continue
        reach = straight * LEG_LENGTH
        fwd, lift = foot_state(gait, ph)[:2]
        dx = fwd - HIP_BEHIND - HIP_TURN_SHIFT * math.cos(2.0 * math.pi * ph)
        heights.append(ANKLE_HEIGHT + lift + math.sqrt(reach * reach - dx * dx) - HIP_HEIGHT)
    if len(heights) == 1:
        return heights[0]
    a, b, k = heights[0], heights[1], gait.blend
    low = min(a, b)
    return low - k * math.log(math.exp((low - a) / k) + math.exp((low - b) / k))


WALK = Gait(
    frames=24,                # 0.8 s a cycle at its own rate: two and a half steps a second
    stance=0.58,              # over half: both feet down for 0.08 of the cycle at each change
    swing=kick_swing,
    reach_front=0.25, reach_back=-0.24,   # 0.49 m: the pushing leg straightens to 0.96 of its length as the foot leaves
    reach_out=0.02, reach_from=0.40, kick_lift=0.008, # a small kick out before the heel lands
    land_speed=0.85,          # the foot is near the ground's speed as it lands: it does not skid to a stop
    touch_soft=0.40, touch_speed=0.10,   # and comes down onto the heel over its last four frames
    swing_lift=0.040,
    swing_peak=0.7,           # highest a little before halfway: the heel comes up as it leaves
    pitch_keys=[(0.30, 30.0), (0.62, -14.0)],
    pitch_flowing=True,
    toes_up_by=0.92,
    bend_gone=0.45,
    heel_land=30.0, heel_roll=0.55,     # the heel comes down with the toes 30 degrees up, then rolls flat
    roll_settle=2.5,          # slowing as the toes near the ground, so they settle rather than slap
    roll_start=0.75,          # and already turning as the heel touches: the foot gives at once
    bend_full=0.92,           # the fold at the toe joint is still going as the foot leaves
    hinge="crease",           # the push folds at the toe crease: the front of the foot rises with the heel, the toes stay flat
    heel_off=0.52, toe_bend=38.0, tip_from=0.90, tip_up=14.0,   # the heel rises late, so the planted leg is already behind the body; the toes tip only at the very end
    height=walk_height,
    straight_land=0.980,      # share of the leg's length the landing leg holds the hip at
    straight=0.975,           # and the planted leg through the step
    loose=1.12,               # the back leg's hold once it lets go: past its length, so it holds nothing
    arriving=0.25,            # share of the swing, at its end, over which the landing foot takes hold
    blend=0.005,              # metres over which the change from one leg to the other is rounded
    smooth_terms=2,           # rises and falls a step the smoothed height keeps: 2 rounds the turn at the heel strike
    straight_max=0.979,       # and no holding leg straighter than this (the build's limit: 0.985)
    straight_arrive=0.975,    # nor the leg coming down to land than this: its knee stays soft
    sway_at=0.29,             # the middle of the left foot's time on the ground
    sway=0.013,
    track=0.070, track_swing=0.075,
    lean=3.0, hip_turn=6.0, chest_turn=5.0, chest_give=0.5,
    head_pitch=-2.0, head_nod=1.0, head_turn=1.5,
    arm_back=22.0, arm_front=-21.0,
    elbow_back=8.0, elbow_front=18.0,
    arm_in=2.0, twist_front=5.0, twist_back=2.0,
    wrist_max=9.0,
)


# ---- the idle -------------------------------------------------------------------------------
# Standing and breathing: one breath a loop, the weight a little over the left foot, the head
# wandering a little. A first version, 2026-12-02.
#
# First note (the user, 2026-12-09: "the way his hips move back and forth look like he is
# hoola-hooping really slowly"). The weight drifted onto one foot and back onto the other once
# a loop, on a sine: the pelvis swung 26 mm from side to side and tilted 5.4 degrees, one hip
# then the other riding 6 mm higher, while it rose and fell 6 mm with the breath a quarter of
# a loop behind. So the hips went round an ellipse every 3.2 s under a chest that moved 7 mm
# and a head that moved 8 the other way. Now the weight stays where the loop's first frame
# has it (IDLE_WEIGHT) and the hips do not swing at all; the breath, the head and the arms
# are what move.
#
# Second note (the user, the same day, on that: "Can we have an occasional light weight shift
# from one foot to the other?"). So there are two stands and a way between them. `idle` has
# the weight over the left foot and `idle_r`, its mirror, over the right. `idle_shift_r` is
# one loop of the stand in which the weight goes over from the left foot to the right, and
# `idle_shift_l` is its mirror, back again. The game plays a stand for a few loops, then the
# shift, then the other stand (scripts/race_animator.gd: how many loops is its number). A
# shift is as long as a loop and breathes as the loop does, so it takes over from a stand as
# the loop comes round and hands on to the other with nothing to blend: its first frames are
# the one stand exactly and its last are the other.
#
# The shift itself is light and takes about a second, on the out-breath, as he settles: the
# hips go over first (21 mm, and the tilt of the pelvis with them), the trunk's lean follows
# a few frames behind and the head after that, he sinks 2 mm as the weight passes between
# the feet, and the arms are left behind a little and catch up. It goes once and stops; it
# does not come back by itself, which is what made the hoop.
#
# Third note (the user, the same day, on the shift: "pretty fucking cool. nice work. please
# have the the head look around and the torso to softly follow"). A look is made the way the
# shift is: one loop of a stand, the same breath, in which he looks round and comes back, the
# stand exactly at both ends, played by the game between loops now and then. Each stand has
# two, and they are not one look mirrored: a long look (round to one side and a little up,
# held, a little further, back) and a double take to the other side (a quick glance down,
# then further round, back). The right-footed stand's two are the mirrors of the left's, so
# across both feet he has each look to each side.
#
# The head leads. The chest takes a share of the head's turn and takes it softly: it starts a
# few frames after the head and spreads each of the head's moves over more frames, so it is
# still arriving when the head has stopped and still going home when the head is back. The
# hips take a little of it, later still, and the arms hang back from the shoulders as the
# chest turns under them. The head, the chest and the hips are each turned from straight
# ahead (on this rig the head does not ride the chest's twist), so the head's number is where
# he looks and the others are what follows.
IDLE_FRAMES = 96              # 3.2 seconds
IDLE_TRACK = 0.095            # each ankle this far off the centre line (the rest pose: 0.129)
IDLE_TOES_OUT = 8.0
IDLE_DROP = -0.005            # the body sits this much under its rest height: knees not locked
IDLE_BREATH = 0.003           # and rises this much on the in-breath
IDLE_SHIFT = 0.008            # metres the body would stand over a foot with all its weight on it
# The share of that the weight sits over the left foot (less than 0 would be the right): the
# trunk a little to that side and leaning back toward the middle, that hip a little higher.
# It is what the loop's first frame always had, and the wind-up begins in that frame's pose
# and the landing ends in it, so the jump's clips are as they were.
IDLE_WEIGHT = math.sin(2.2)
IDLE_SHIFT_AT = 26            # the frame of the loop at which the weight starts to go over
IDLE_SHIFT_FRAMES = 30        # how long the hips take to go over: a second
IDLE_SHIFT_TRUNK = 4          # frames the trunk's lean runs behind the hips
IDLE_SHIFT_HEAD = 7           # and the head behind them
IDLE_SHIFT_DIP = 0.002        # metres he sinks as the weight passes between the feet
IDLE_SHIFT_ARMS = 1.5         # degrees the arms are left behind as the trunk goes over
IDLE_SHIFT_ARMS_LATE = 3      # frames after the hips the arms are furthest behind
LOOK_EDGE = 6                 # frames at each end of a look that are the stand's own
SHIFT_EDGE = 16               # and at each end of a shift of weight
LOOK_HIPS = 0.07              # of the head's turn the hips take
LOOK_CHEST_LATE = 4           # frames the chest starts after the head
LOOK_CHEST_OVER = 8           # and the frames it spreads each of the head's moves over
LOOK_HIPS_LATE = 5
LOOK_HIPS_OVER = 8
LOOK_ARMS = 0.8               # of how far the chest's turn is ahead of them, the arms hang back
LOOK_ARMS_LATE = 3            # frames the arms run behind the chest
# A look: where the head is turned, frame of the loop by frame (degrees: `head` to his left,
# `nod` chin down, `tilt` the top of the head toward his left shoulder), eased from row to
# row, and the share of the head's turn the chest takes. The head is home by frame 75: the
# chest is then home 12 frames later and the arms 3 after that, on the frame the look's last
# LOOK_EDGE frames begin.
# The long look: round to his left and a little up, a little further, held, and back.
LOOK_LONG = {
    "head": [(8, 0.0), (22, 40.0), (40, 46.0), (50, 44.0), (70, -1.5), (75, 0.0)],
    "nod": [(9, 0.0), (24, -2.5), (50, -2.0), (72, 0.0)],
    "tilt": [(10, 0.0), (26, 3.0), (52, 2.5), (74, 0.0)],
    "chest": 0.30,
}
# The double take: a quick glance to his right and down, then further round, and back.
LOOK_TWICE = {
    "head": [(6, 0.0), (15, -27.0), (27, -25.0), (36, -47.0), (53, -45.0), (71, 1.0), (75, 0.0)],
    "nod": [(6, 0.0), (16, 3.0), (27, 2.5), (38, 6.0), (53, 5.5), (73, 0.0)],
    "tilt": [(7, 0.0), (17, -1.5), (28, -1.5), (39, -4.0), (54, -3.5), (75, 0.0)],
    "chest": 0.24,
}
IDLE_CHEST = 1.6              # degrees the chest opens on the in-breath
IDLE_LOOK = 3.0               # degrees the head wanders to either side
IDLE_ARM_DOWN = 36.0
IDLE_ELBOW = 20.0
IDLE_KNEE_AIM = (0.45, 5.0, 0.22)        # the knees point a little out, with the toes


# What a crouch adds to the stand (the landing's knees taking the weight), at its deepest.
CROUCH_DROP = 0.060           # metres the body sinks
CROUCH_LEAN = 12.0            # degrees the trunk leans forward over the knees
CROUCH_ARMS = 18.0            # degrees the arms come forward, which keeps them hanging as he leans
CROUCH_ELBOW = 25.0           # and the elbows bend this much more


def key_pose(rig, rest, frame, p):
    """Key one frame of a standing or airborne pose from its numbers: the trunk (`shift`
    sideways, `sink`, `roll`, `lean`), `hips`, `chest`, the head (`look`, `nod`, and `tilt`
    where a pose gives it) and, for each
    side, the foot (`track` off the centre line, then `across` and `fwd` over the ground and
    `lift`; turned `out`, pitched `pitch` with its toes at `toes`, folding at the crease, and
    rolled onto its outer edge by `bank`, only where a pose gives it) and
    the arm (`arm_down` from the A-pose rest, `arm_in`, `swing`, `elbow`, `wrist`; `arm_turn`,
    how far the forearm points in across the body, only where a pose gives it). A pose is
    numbers so that two can be mixed (`mix_pose`): the stand, a crouch, the jump's take-off.
    `turn` swings the right hip forward and `twist` the right shoulder (less than 0, the left).
    A pose that sits or lies also gives `aft`, the metres the trunk is behind where it stands,
    and for each leg where its knee aims (`aim_x` off the centre line, `aim_y` ahead, `aim_z`
    up): a knee that is not standing points somewhere other than ahead."""
    rig.key_loc("torso", frame, (p["shift"], p.get("aft", 0.0), p["sink"]))
    rig.key_rot("torso", frame, ry(p["roll"]) @ rx(p["lean"]))
    rig.key_rot("hips", frame, rz(p["turn"]) @ ry(p["hips"]))
    rig.key_rot("chest", frame, rz(p["twist"]) @ rx(p["chest"]))
    head = rz(p["look"]) @ rx(p["nod"])
    rig.key_rot("head", frame, head @ ry(p["tilt"]) if p.get("tilt") else head)
    for side, sign in (("L", 1.0), ("R", -1.0)):
        f = p[side]
        out = rz(sign * f["out"])
        # a foot lying on its outer edge (cross-legged) is rolled about its own length
        bank = ry(sign * f.get("bank", 0.0))
        foot = out @ rx(f["pitch"]) @ bank
        rig.key_loc("foot_ik." + side, frame,
                    (sign * (f["track"] - rest.ankle_x) + f["across"], 0.0 - f["fwd"], f["lift"]))
        rig.key_rot("foot_ik." + side, frame, foot)
        key_toes(rig, side, frame, foot, out @ rx(f["toes"]) @ bank, at_crease=True)
        carry = rz(-sign * f["arm_in"]) @ rx(f["swing"]) @ rz(-sign * f.get("arm_turn", 10.0))
        key_arm(rig, side, frame, ry(sign * f["arm_down"]), carry, f["elbow"], f["wrist"],
                sign * f.get("hand_roll", 0.0), sign * f.get("hand_tilt", 0.0))
        # the shoulder rolled forward (`shoulder`, degrees), carrying the arm with it; keyed in
        # every pose so none leaves it where another put it
        rig.key_rot("shoulder." + side, frame, rz(-sign * f.get("shoulder", 0.0)))
        if "aim_x" in f:
            rig.key_at("thigh_ik_target." + side, frame, (sign * f["aim_x"], -f["aim_y"], f["aim_z"]))


def mix_pose(a, b, w):
    """Pose a at w = 0, pose b at w = 1, every number between."""
    return {k: mix_pose(v, b[k], w) if isinstance(v, dict) else lerp(v, b[k], w) for k, v in a.items()}


def mirror_pose(p):
    """The same pose with left and right changed over."""
    mirrored = dict(p)
    for part in ("shift", "roll", "hips", "turn", "twist", "look"):
        mirrored[part] = -p[part]
    if "tilt" in p:
        mirrored["tilt"] = -p["tilt"]
    for side, other in (("L", "R"), ("R", "L")):
        mirrored[side] = dict(p[other], across=-p[other]["across"])
    return mirrored


def stand_pose(t, crouch=0.0, fold=None, curl=None):
    """The stand at share t of the idle's loop, sunk by `crouch` (0 to 1) toward a crouch, in
    key_pose's numbers. With no crouch it is the idle exactly (the crouch terms add nothing).
    `fold` is how far into the crouch the trunk's lean is and `curl` how far the chest's give,
    for a crouch that does not take the whole body down on one frame (the landing); left out,
    both are `crouch`."""
    fold = crouch if fold is None else fold
    curl = crouch if curl is None else curl
    turn = 2.0 * math.pi * t
    breath = math.sin(turn)                           # +1 at the top of the in-breath
    after = math.sin(turn - 0.5)                      # what follows the chest: head, arms
    shift = IDLE_WEIGHT                               # +1 with the weight over the left foot
    look = math.sin(turn + 4.0) + 0.3 * math.sin(2.0 * turn + 1.0)
    pose = {
        "shift": IDLE_SHIFT * shift,
        "sink": IDLE_DROP + IDLE_BREATH * breath - CROUCH_DROP * crouch,
        # the trunk leans back toward the middle, the hips being out from under it
        "roll": -1.2 * shift,
        "lean": 1.5 + CROUCH_LEAN * fold,
        # the hip over the planted foot rides a little higher
        "hips": -1.5 * shift,
        "turn": 0.0, "twist": 0.0,
        "chest": -1.0 - IDLE_CHEST * breath + 3.0 * curl,
        "look": IDLE_LOOK * look / 1.3,
        # in a crouch the head comes up to keep the eyes ahead
        "nod": 0.5 + 1.0 * after - (CROUCH_LEAN * fold + 3.0 * curl) * 0.8,
    }
    for side in ("L", "R"):
        pose[side] = {
            "track": IDLE_TRACK, "across": 0.0, "fwd": 0.0, "lift": 0.0,
            "out": IDLE_TOES_OUT, "pitch": 0.0, "toes": 0.0,
            # arms hanging, the shoulders lifting them a hair on the in-breath
            "arm_down": IDLE_ARM_DOWN - 1.0 * breath - 8.0 * crouch,
            "arm_in": 3.0,
            "swing": 4.0 + 1.2 * after - CROUCH_ARMS * crouch,
            "elbow": IDLE_ELBOW + 1.5 * after + CROUCH_ELBOW * crouch,
            "wrist": 5.0,
        }
    return pose


def key_idle(rig, rest, frame, t, crouch=0.0):
    key_pose(rig, rest, frame, stand_pose(t, crouch))


def key_idle_r(rig, rest, frame, t):
    key_pose(rig, rest, frame, mirror_pose(stand_pose(t)))


def shift_pose(t):
    """The stand at share t of its loop, with the weight going over from the left foot to
    the right on the way: the first frames are `idle` exactly and the last are `idle_r`."""
    frame = t * IDLE_FRAMES

    def over(late):
        """How far over the weight is `late` frames behind the hips: 0 on the left foot, 1 on the right."""
        return smooth((frame - IDLE_SHIFT_AT - late) / IDLE_SHIFT_FRAMES)

    pose = stand_pose(t)
    hips = over(0.0)
    # the mirror of each of these is its negative, so 1 - 2 x takes it from one stand to the other
    pose["shift"] *= 1.0 - 2.0 * hips
    pose["hips"] *= 1.0 - 2.0 * hips
    pose["roll"] *= 1.0 - 2.0 * over(IDLE_SHIFT_TRUNK)
    pose["look"] *= 1.0 - 2.0 * over(IDLE_SHIFT_HEAD)
    pose["sink"] -= IDLE_SHIFT_DIP * math.sin(math.pi * hips)
    # the trunk goes to his right; the arms hang back to his left for a moment, the left one
    # out from the body and the right one in toward it
    behind = IDLE_SHIFT_ARMS * math.sin(math.pi * over(IDLE_SHIFT_ARMS_LATE))
    pose["L"]["arm_down"] -= behind
    pose["R"]["arm_down"] += behind
    return pose


def key_idle_shift(mirrored):
    """The keyer of a shift of weight: onto the right foot, or with `mirrored` onto the left."""

    def key(rig, rest, frame, t):
        pose = shift_pose(t)
        key_pose(rig, rest, frame, mirror_pose(pose) if mirrored else pose)

    return key


def trailing(path, frame, late, over):
    """`path` (a number for each frame) as something heavy follows it: `late` frames behind,
    and each move spread over `over` frames more. It starts softly, is still arriving when
    what it follows has stopped, and never goes past it."""
    steps = max(1, round(over / FOLLOW_STEP))
    return sum(path(frame - late - over * k / steps) for k in range(steps + 1)) / (steps + 1)


def look_pose(t, look):
    """The left-footed stand at share t of its loop, looking round as `look` says: the first
    and last LOOK_EDGE frames are `idle` exactly."""
    frame = t * IDLE_FRAMES

    def head(f):
        return keyed(look["head"], f)

    def chest(f):
        return look["chest"] * trailing(head, f, LOOK_CHEST_LATE, LOOK_CHEST_OVER)

    pose = stand_pose(t)
    pose["look"] += head(frame)
    pose["nod"] += keyed(look["nod"], frame)
    pose["tilt"] = keyed(look["tilt"], frame)
    pose["twist"] += chest(frame)
    pose["turn"] += LOOK_HIPS * trailing(head, frame, LOOK_HIPS_LATE, LOOK_HIPS_OVER)
    # the chest turning to his left brings the right shoulder forward: the right arm hangs
    # back from it and the left arm, whose shoulder goes back, hangs forward
    ahead = LOOK_ARMS * (chest(frame) - chest(frame - LOOK_ARMS_LATE))
    pose["R"]["swing"] += ahead
    pose["L"]["swing"] -= ahead
    return pose


def key_idle_look(look, mirrored):
    """The keyer of a look from the left-footed stand, or with `mirrored` the same look to
    the other side from the right-footed one."""

    def key(rig, rest, frame, t):
        pose = look_pose(t, look)
        key_pose(rig, rest, frame, mirror_pose(pose) if mirrored else pose)

    return key


# ---- turning on the spot ----------------------------------------------------------------------
# `turn_left` loops while the body, standing, is turned to its left (the player turns it with
# the mouse, as fast or as slowly as the hand moves); `turn_right` is its mirror. The game
# turns the body itself, about the upright line through the model's origin; the clip keys
# what he does against that: a shuffle round, two steps to a loop. The inside foot lifts and
# is set down opened the way he turns, the body comes round over it, and the outside foot
# follows it round and is set down beside it.
#
# One loop is TURN_PER_LOOP degrees of turn, and the game moves the clip on by how far the
# body has turned over that, frame by frame: the clip is geared to the turn, and stops when
# the turning does. So a foot on the ground is carried round the other way by exactly as
# much as the body turns, about that same line: seen from the ground it stays where it was
# put (`check_turn` in build_gnome_anims.py holds it to that).
# A foot in the air leaves the ground and meets it again at the ground's own rate, so it
# neither scuffs as it lifts nor skids as it lands.
#
# The loop begins as the inside foot lifts, with the outside foot where the stand has it
# (TURN_PLANTED and TURN_PER_LOOP put it there), so a turn begun from the stand has little to
# blend. Nothing in it is a mirror: the feet do different things by nature (one opens, one
# closes), and the arms are given apart.
#
# The turning can stop anywhere in the loop, with a foot in the air or both feet down and
# turned out. Blended back into the stand from there, the feet would slide home over the
# ground. So the turn has closes: `turn_left_close_0` to `_9` (and the right's), one for
# every second frame of the loop. A close begins in the loop's own pose at that frame and
# steps the feet home: the foot that is in the air (or, with both down, the one further from
# home) first, then the other, the weight over whichever is down; and it ends in the first
# pose of the stand (the right's closes: of the stand on the right foot). The game plays
# the close nearest to where the turning stopped, then the stand.
TURN_FRAMES = 20              # two steps: two thirds of a second at the clip's own rate
TURN_PER_LOOP = 80.0          # degrees the body comes round in a loop: 120 a second at its own rate
TURN_PLANTED = 0.6            # share of the loop each foot is on the ground
TURN_OPEN = 32.0              # degrees round from where the stand has it the inside foot is set down
TURN_LIFT = 0.040             # metres a stepping ankle rises
TURN_TOES_DOWN = 10.0         # degrees a stepping foot hangs from its ankle, toes down, soon after it lifts
TURN_KNEE = 0.8               # of a foot's turn its knee points round with it
TURN_SINK = -0.011            # the body sits lower than in the stand: the legs reach round
TURN_BOB = 0.003              # and rises this much as each foot steps
TURN_SHIFT = 0.012            # metres the body goes over the foot that is down
TURN_WEIGHT_AT = 0.2          # share of the loop at which the inside foot is mid-step: the weight is on the other
TURN_HIPS = 3.0               # degrees the pelvis runs ahead of the body as a foot steps, and behind as one lifts
TURN_CHEST = 4.0              # degrees the chest is turned into the turn
TURN_HEAD = 9.0               # and the head: he looks where he is turning to
# The arms, given apart: how far `down` from the A-pose rest and `in`; the `swing`, how far it
# rocks with the steps and the share of the loop at which it is furthest forward; the `elbow`,
# how far it gives and when; the wrist. The outside shoulder is the one coming round: its arm
# hangs a little out and forward, and the inside arm stays close.
TURN_ARM_INSIDE = {"down": 34.0, "in": 3.0, "swing": 2.0, "rock": 4.0, "rock_at": 0.55,
                   "elbow": 27.0, "give": 3.0, "give_at": 0.70, "wrist": 6.0}
TURN_ARM_OUTSIDE = {"down": 31.0, "in": 2.0, "swing": 6.0, "rock": 3.0, "rock_at": 0.08,
                    "elbow": 23.0, "give": 2.5, "give_at": 0.20, "wrist": 4.0}
TURN_CLOSES = 10              # closes to a loop: one for every second frame
CLOSE_FRAMES = 12             # two fifths of a second
CLOSE_LIFT = 0.030            # metres an ankle rises stepping home from as far out as it gets
CLOSE_FAR = 20.0              # degrees from home at which a step home is that high; nearer, it is lower
CLOSE_NEAR = 0.5              # degrees from home under which a foot is home already and does not step
CLOSE_FIRST = (0.0, 0.46)     # the shares of the close the first foot's step takes,
CLOSE_SECOND = (0.46, 0.92)   # and the second's
CLOSE_SHIFT = 0.008           # metres the body goes over the foot that is down as the other steps
CLOSE_OVER_BY = 0.85          # share of its step by which a foot is over its place: it comes straight down onto it
CLOSE_DIP = 0.004             # metres the body sinks on the standing leg as the other foot steps
# When each part of the body sets off for the stand and when it is there, as shares of the
# close: no two on the same frame.
# The body rises to the stand's height only as the second foot comes home: sooner, the leg
# still reaching out to it would be pulled straight.
CLOSE_PARTS = {"shift": (0.0, 1.0), "roll": (0.05, 1.0), "hips": (0.0, 0.95), "sink": (0.35, 1.0),
               "lean": (0.0, 0.9), "chest": (0.05, 0.85), "turn": (0.0, 0.7), "twist": (0.1, 0.9),
               "look": (0.15, 1.0), "nod": (0.0, 0.8)}
CLOSE_ARMS = {"L": (0.05, 1.0), "R": (0.0, 0.9)}


def turn_foot(t, lifts_at, set_down):
    """One foot at share t of the turn's loop: how far round it is from where the stand has
    it (degrees, the way he turns), its lift, and its pitch. It lifts at share `lifts_at` and
    is set down `set_down` degrees round, 1 - TURN_PLANTED of the loop later."""
    air = 1.0 - TURN_PLANTED
    since = (t - lifts_at) % 1.0
    if since >= air:
        # on the ground: carried back against the body's turn, at the body's own rate
        return set_down - TURN_PER_LOOP * (since - air), 0.0, 0.0
    step = since / air
    carried = -TURN_PER_LOOP * air          # the ground's rate, per share of the step
    round_by = hermite(set_down - TURN_PER_LOOP * TURN_PLANTED, carried, set_down, carried, step)
    lift = TURN_LIFT * math.sin(math.pi * step ** 0.85) ** 1.5
    # the heel leaves first: the foot hangs toes down early in the step, and is level again
    # before it is set down
    pitch = TURN_TOES_DOWN * math.sin(math.pi * min(1.0, step / 0.9) ** 0.7) ** 2
    return round_by, lift, pitch


def turn_pose(t, rest):
    """Turning to his left on the spot, at share t of the loop, in key_pose's numbers. Each
    foot also has `knee_out`: how far round, away from the centre line, its knee points
    beyond where the stand aims it."""
    turn = 2.0 * math.pi * t
    at = 2.0 * math.pi * TURN_WEIGHT_AT
    over = -math.cos(turn - at)                       # +1 with the weight on the left foot
    stepping = math.cos(2.0 * (turn - at))            # +1 as either foot is mid-step
    # the pelvis runs ahead as a foot steps round and is behind as the next one lifts, a
    # little more for the inside foot's step than for the outside one's
    hips = TURN_HIPS * math.sin(2.0 * turn - 2.0 * math.pi * 0.31) + 0.8 * math.sin(turn - 2.0 * math.pi * 0.6)
    pose = {
        "shift": TURN_SHIFT * over,
        "sink": TURN_SINK + TURN_BOB * stepping,
        "roll": -1.2 * over,
        "lean": 3.0,
        "hips": -2.0 * over,
        "turn": hips,
        # the chest follows the pelvis a moment later and less
        "twist": TURN_CHEST + 1.2 * math.sin(2.0 * turn - 2.0 * math.pi * 0.45),
        "chest": -1.0 + 0.5 * stepping,
        "look": TURN_HEAD + 1.5 * math.sin(turn - 1.1),
        "nod": 1.5 - 0.8 * math.cos(2.0 * turn - 2.0 * math.pi * 0.52),
    }
    for side, sign, lifts_at, set_down, arm in (
            ("L", 1.0, 0.0, TURN_OPEN, TURN_ARM_INSIDE),
            ("R", -1.0, 0.5, TURN_PER_LOOP * (TURN_PLANTED - 0.5), TURN_ARM_OUTSIDE)):
        round_by, lift, pitch = turn_foot(t, lifts_at, set_down)
        # the foot goes round the line the game turns the body about: the model's origin
        stood = Vector((sign * IDLE_TRACK, rest.ankle.y, 0.0))
        spot = rz(round_by) @ stood
        pose[side] = {
            "track": IDLE_TRACK, "across": spot.x - stood.x, "fwd": stood.y - spot.y, "lift": lift,
            "out": IDLE_TOES_OUT + sign * round_by, "pitch": pitch, "toes": pitch,
            "knee_out": sign * TURN_KNEE * round_by,
            "arm_down": arm["down"], "arm_in": arm["in"],
            "swing": arm["swing"] + arm["rock"] * math.cos(turn - 2.0 * math.pi * arm["rock_at"]),
            "elbow": arm["elbow"] + arm["give"] * math.cos(turn - 2.0 * math.pi * arm["give_at"]),
            "wrist": arm["wrist"],
        }
    return pose


def key_turning(rig, rest, frame, pose):
    """Key one frame of a turn's pose or a close's: key_pose's numbers, and each knee pointing
    round with its foot (key_modes aimed both where the stand has them)."""
    key_pose(rig, rest, frame, pose)
    for side, sign in (("L", 1.0), ("R", -1.0)):
        aim = Vector((sign * IDLE_KNEE_AIM[0], -IDLE_KNEE_AIM[1], IDLE_KNEE_AIM[2]))
        rig.key_at("thigh_ik_target." + side, frame, rz(sign * pose[side]["knee_out"]) @ aim)


def key_turn(mirrored):
    """The keyer of a turn on the spot: to his left, or with `mirrored` to his right."""

    def key(rig, rest, frame, t):
        pose = turn_pose(t, rest)
        key_turning(rig, rest, frame, mirror_pose(pose) if mirrored else pose)

    return key


def eased(u, span):
    """0 until share span[0] of a clip, 1 from span[1], smoothly between."""
    return smooth(min(1.0, max(0.0, (u - span[0]) / (span[1] - span[0]))))


def close_pose(at, u, rest):
    """Share u of the close that ends a turn to his left stopped at share `at` of its loop:
    the loop's pose there at u = 0, the stand's first pose at u = 1, the feet stepping home
    one at a time between."""
    was, stand = turn_pose(at, rest), stand_pose(0.0)
    feet = {"L": turn_foot(at, 0.0, TURN_OPEN),
            "R": turn_foot(at, 0.5, TURN_PER_LOOP * (TURN_PLANTED - 0.5))}
    # the foot in the air goes first; with both down, the one further from home
    first = max("LR", key=lambda side: (feet[side][1] > 0.0, abs(feet[side][0])))
    second = "R" if first == "L" else "L"
    slots = {first: CLOSE_FIRST, second: CLOSE_SECOND}
    pose = {part: lerp(was[part], stand[part], eased(u, span)) for part, span in CLOSE_PARTS.items()}
    for side, sign in (("L", 1.0), ("R", -1.0)):
        round_by, lift, pitch = feet[side]
        w = min(1.0, max(0.0, (u - slots[side][0]) / (slots[side][1] - slots[side][0])))
        if abs(round_by) > CLOSE_NEAR or lift > 0.0:
            # a step home: the lower the nearer home it starts
            high = CLOSE_LIFT * (0.25 + 0.75 * min(1.0, abs(round_by) / CLOSE_FAR))
            bump = math.sin(math.pi * w) ** 1.3
            lift = lift * (1.0 - smooth(w)) + max(0.0, high - lift) * bump
            pitch = pitch * (1.0 - smooth(min(1.0, 2.0 * w))) + (0.0 if feet[side][1] > 0.0 else 6.0 * bump * bump)
            round_by *= 1.0 - smooth(min(1.0, w / CLOSE_OVER_BY))
            # the body goes over the other foot while this one is off the ground
            over = -sign * math.sin(math.pi * w)
            pose["shift"] += CLOSE_SHIFT * over
            pose["hips"] += -1.0 * over
            pose["roll"] += -1.0 * over
            pose["sink"] -= CLOSE_DIP * math.sin(math.pi * w)
        else:
            round_by, lift, pitch = round_by * (1.0 - smooth(u)), 0.0, 0.0
        stood = Vector((sign * IDLE_TRACK, rest.ankle.y, 0.0))
        spot = rz(round_by) @ stood
        arm = eased(u, CLOSE_ARMS[side])
        pose[side] = {
            "track": IDLE_TRACK, "across": spot.x - stood.x, "fwd": stood.y - spot.y, "lift": lift,
            "out": IDLE_TOES_OUT + sign * round_by, "pitch": pitch, "toes": pitch,
            "knee_out": sign * TURN_KNEE * round_by,
        }
        for part in ("arm_down", "arm_in", "swing", "elbow", "wrist"):
            pose[side][part] = lerp(was[side][part], stand[side][part], arm)
    return pose


def key_turn_close(at, mirrored):
    """The keyer of the close for a turn stopped at share `at` of its loop: of the turn to
    his left, or with `mirrored` of the turn to his right."""

    def key(rig, rest, frame, t):
        pose = close_pose(at, t, rest)
        key_turning(rig, rest, frame, mirror_pose(pose) if mirrored else pose)

    return key


# ---- the jump: four clips -----------------------------------------------------------------------
# `windup` plays once on the ground before a standing jump: the knees bend to load the legs,
# then the legs straighten, the heels come up and the arms swing through, and the body leaves
# the ground as it ends (the user, 2026-12-08: "In order to build the energy to jump he will
# have to bend his knees. he is currently springing into the air without preloading energy").
# The game holds the body on the ground for as long as the clip is; a jump on the move has
# none, the stride being the push. `jump` plays once from the moment the body leaves the
# ground: the push finished on the toes with the legs long, then one knee up in front and the
# other leg trailing at the top, both arms lifted in front, one high and one lower. The way
# down is its own motion, not the way up run backwards: the arms float on up and come round to the sides
# and the front, the leading leg unfolds and reaches for the ground with the trailing one
# after it, and the trunk comes upright. It is as long as the game's jump on flat
# ground (7 m/s up under 20 m/s2 of gravity, player.gd: 0.7 s), so on flat ground it ends as
# the leading foot touches. `fall` loops on from its last pose if the body is still coming down (onto
# lower ground). `land` plays once on touching down when standing: the knees take the weight
# and the body rises into the idle's first pose. Moving, the game goes straight back into the
# gait instead.
#
# The game raises and lowers the body itself; these clips key only what the limbs do against
# it, so the body's root stays at its standing height throughout.
#
# Follow-through (the user, 2026-12-09: "We could use a little more looseness in the movements
# to make it less rigid"). Three things made the jump rigid. Every limb came to a stop on the
# frame he left the ground and again on the frame he touched it, each table having a row
# there and a row being a stop: the arms swung through at 40 degrees a frame in the spring
# and at 1 the frame after. The hands were fixed to the forearms and the trunk bent nowhere
# between the hips and the head, whose pitch moved 2 degrees in the whole jump. And the
# landing took everything down on one frame and stopped it on one frame. So now:
#   - a limb that is moving as a clip begins leaves the first row at speed and slows into the
#     next (THROWN), and the jump's tables end past share 1, still moving as he touches;
#   - what is carried runs behind what carries it: the forearm behind the upper arm and the
#     hand behind the forearm (`following`, the gaits' rule), the chest and head on paths of
#     their own in the air (JUMP_SPINE), and in the landing the trunk's lean behind the knees,
#     the chest behind the lean and the head behind the chest;
#   - the landing's arms, chest and head go a little past where they rest and come back.
# The poses at the rows are as they were; what changed is how he gets from one to the next.
#
# No piece holds still (the user, 2026-12-09, on the looser jump: "hands and arms need a
# little more bounce when landing. now they just freeze in place. Lets avoid any piece
# freezing in one place for longer than 2 frames"). A row stops every column it has a value
# in, so a limb whose columns shared their rows stopped whole at each one, and a limb with
# little way to go was slow enough between them to read as held. So the columns of one limb
# now turn round on different frames (a None in a row is a column passing through): the
# elbow is folding and the arm moving out as its swing tops, the trailing ankle is coming
# forward as its lift tops. The build measures it (`check_alive` in build_gnome_anims.py)
# and refuses a clip that holds any piece still for more than two frames.
THROWN = 2.4                  # the speed a moving limb leaves a first row at, over its mean speed
#                               to the next row (3: slowing evenly all the way; 0: from rest)
FOREARM_LAG = 1.5             # frames the forearm runs behind the upper arm
FOREARM_GIVE = 0.6            # of how far the upper arm's swing is ahead of it, the elbow gives
ELBOW_LEAST = 6.0             # which never straightens the elbow past this
HAND_LAG = 2.0                # frames the hand runs behind the forearm
HAND_MOST = 28.0              # by this many degrees at most
FOLLOW_STEP = 0.25            # frames between the steps the following is worked out at
WINDUP_FRAMES = 6             # 0.2 s on the ground before a standing jump leaves it
WINDUP_LOW = 0.5              # share of the wind-up at which he is lowest: three frames down, three up
# The spring quickens all the way (the body's rise as a power of its share of the spring), and
# the heels come up later still: the legs push the body up first and roll onto the toes last.
SPRING_RISE, SPRING_HEELS = 1.6, 2.2
# The arms lead the spring: they swing through fastest in the middle of it and are already
# slowing as he leaves the ground, at about the speed they then carry on up at. On the body's
# own curve they were at their fastest on the last frame and stopped on the next. This is the
# slope their share of the swing ends at (0 would stop them at the take-off).
SPRING_ARMS = 0.35
# The crouch he winds up into: the landing's crouch and a little more, with the arms drawn
# back, nearly straight and a little out from the hips (the thighs come up under them), so
# they can swing through as he springs.
WINDUP_CROUCH = 1.3
WINDUP_ARMS = (26.0, 36.0, 14.0)           # down from the A-pose rest, swing back, elbow bend
JUMP_FRAMES = 21
JUMP_UP, JUMP_GRAVITY = 7.0, 20.0          # the game's jump (player.gd): m/s up, m/s2 down
FALL_FRAMES = 24
LAND_FRAMES = 16
JUMP_TRACK = 0.075            # each ankle this far off the centre line in the air
JUMP_GATHER = 0.30            # share of the jump by which the feet have come in from where they stood
# The jump is not a mirror (the user, 2026-12-08: "the arms mirror eachother and the legs
# mirror eachother which makes the jump look rigid. Lets have the model lift one arm infront and
# one arm lifts behind", the legs "moving in slightly opposit directs giving the character a
# more animated pose at the zenith"). One arm lifted behind at first; then (the user, the same
# day: "lets have both arms lift infront of the body, but not mirror eachother") both lift in
# front, the left high and nearly straight, the right lower, more bent and a little later. The
# right knee leads and the left leg trails; the hips turn a little with the leading leg and
# the chest against them, the high arm's shoulder forward.
#
# Nor is the way down the way up run backwards (the user, 2026-12-08: "the animation looks
# like it is played forward at the beginning and reverse when coming back down"). Every limb
# used to go out to its pose at the top and come back along the same path. Now each has
# somewhere else to go once the body starts to drop, and the top of each comes a little after
# the body's own (share 0.5), as a thrown limb's does.
#
# Every table below is (share of the jump, values...), eased from row to row, so a row is a
# moment the value stops at. A None leaves the row out of that column, which then passes
# through without stopping. A row past share 1 is where the limb is headed when the clip
# ends: it is still moving as the feet touch.
#
# The take-off: forward, fold, tip. The fold is at the toe crease (the user, 2026-12-08: "make
# the take-off fold at the new toe joint"): the front of the foot goes up with the heel, 55
# degrees, and only the toes stay down, on their front edge. It folded at the ball before, the
# whole front of the foot hooked under. The toes leave from where the stand had them (forward
# 0), since the wind-up stands on them until then.
JUMP_PUSH = (0.0, 40.0, 15.0)
# Each ankle's path after the push: (share, forward, lift, foot pitch, toes' pitch). The end
# of the push, on the toes' front edge, goes in front of both (worked out in takeoff_foot).
# The leading leg (the right): the knee comes up in front with the shin hanging under it, the
# foot flatter; then the leg unfolds early and reaches down and a little ahead, toes first,
# and waits for the ground.
JUMP_FOOT_LEAD = [
    (0.18, 0.004, 0.061, 42.0, 32.0),      # just left the ground, toes still pointed
    (0.54, 0.130, 0.160, 10.0, 10.0),      # the knee up in front
    (0.84, None, 0.000, 32.0, 24.0),       # the leg long, toes pointed down at the ground; the
    #                                        foot is still coming back under him (0.06 ahead)
    (1.00, 0.035, 0.016, 8.0, 6.0),        # touching, toes first, the knee starting to give
]
# The trailing leg (the left) hangs lower and behind, its toes pointed back, and is drawn up
# a little later; it follows the leading foot down and is still coming as that one touches,
# so he lands one foot a beat ahead of the other. Its thigh had held one angle to the hips
# from the fourth frame of the jump to the touch while the shin folded and unfolded under
# it. Now the leg trails back first (the thigh swings to about 5 degrees behind straight
# down, at frame 8), is drawn up under him after the top (the thigh about 20 ahead, at frame
# 15) and reaches down and back from there (the thigh nearly straight down at the touch, the
# foot about 5 cm behind where it will stand and 3 cm off the ground): the foot is furthest
# back before it is highest and is still coming forward as its lift tops. It does not come
# forward again on the way down: a foot coming forward as its leg straightens leaves the
# thigh where it is, which is the hold this replaced.
JUMP_FOOT_TRAIL = [
    (0.18, -0.044, 0.055, 50.0, 40.0),
    (0.40, -0.110, None, None, None),      # trailing furthest back
    (0.62, None, 0.150, 38.0, 38.0),       # highest
    (0.72, -0.040, None, None, None),      # drawn up under him
    (1.12, -0.050, 0.012, 10.0, 8.0),      # where it is headed: down, a little behind the other
]
# The trunk: (share, sink, lean). It leaves the ground at the top of the spring, up on its
# toes with the legs long (knee about 35), 5.5 cm above the stand, and is back at its height
# in the air once the feet have left and the knees are coming up. It leans into the push on
# the way up, comes upright as the legs reach down, and starts forward again for the landing.
JUMP_BODY = [(0.0, 0.055, 10.0), (0.18, -0.0058, 9.4), (0.5, -0.010, 8.0), (0.80, None, 3.0),
             (1.0, -0.006, None), (1.15, None, 6.5)]
# Its turn: (share, degrees the hips turn the leading hip forward, degrees the chest turns the
# right shoulder forward; less than 0 is the left, the high arm's). Both unwind on the way
# down as the leading leg goes down and the arms come round; the chest is a little past
# square as he touches and still turning. JUMP_HEAD is the share of the chest's turn the head
# turns back, so the eyes stay ahead.
JUMP_TURN = [(0.0, 0.0, 0.0), (0.5, 7.0, -9.0), (1.15, 1.2, 2.6)]
JUMP_HEAD = 0.6
# The spine: (share, degrees the chest curls forward, degrees the head nods down past where it
# rides the trunk's lean). The trunk was one piece from the hips to the crown. Now the back
# is open as he leaves the ground, the chest lifted into the arms' swing, and the chin is
# down: the legs drive the body up under a big head, which is a moment behind. Let go, the
# head comes up and looks out; the chest curls over the knee as it comes up, a little after
# it; and from the top he looks down at where he will land, the back long again as the legs
# reach.
JUMP_SPINE = [(0.0, -3.0, 7.0), (0.32, None, -4.0), (0.60, 7.0, None), (0.86, None, 5.0),
              (1.15, 1.0, 0.0)]
# The arms: (share, down from the A-pose rest (less is further out to the side), swing (less
# than 0 is forward), elbow bend). Both are drawn back in the wind-up's crouch and both swing
# through in the spring and lift in front, but not as a mirror. The high arm (the left) is
# further through as he leaves the ground and goes on floating up after the body has started
# down, nearly straight, the fist past the brow. The low arm (the right) follows it: less far
# through at the take-off, its top later and lower, the elbow more bent and a little out, the
# fist at about the shoulder. On the way down both come out to the sides, and he lands with
# them forward and wide, for balance, not where they began. The arms do not stop as he leaves
# the ground: they carry on up out of the spring's swing, slowing to their tops as a thing
# thrown does (THROWN). Nor do they stop as he touches: the last row is past share 1, set so
# that at the touch they are about where they were (the high arm down 11, swing -42, elbow
# 32; the low arm 9, -22, 28) and still coming down.
# An arm's three columns turn round on different frames, so the arm never stops whole. The
# high arm straightens as it reaches up (elbow 14 at share 0.42) and is folding again and
# moving out as its swing tops (0.58), where it is about what it was (down 16.5, elbow 22;
# 18 and 24 before). The low arm's elbow flares out a little as it lifts and tucks back in
# (down 17 at 0.33, 26 at 0.60), its forearm is folded before the swing tops (elbow 52 at
# 0.52), and it is moving out as the swing tops (0.66).
JUMP_ARM_HIGH = [(0.0, 24.0, -40.0, 22.0), (0.40, 22.0, None, None), (0.42, None, None, 14.0),
                 (0.58, None, -105.0, None), (0.78, None, None, 34.0), (0.84, 7.0, None, None),
                 (1.15, 14.5, -29.0, 31.0)]
JUMP_ARM_LOW = [(0.0, 26.0, -14.0, 28.0), (0.33, 17.0, None, None), (0.52, None, None, 52.0),
                (0.60, 26.0, None, None), (0.66, None, -46.0, None), (0.88, 6.0, None, None),
                (1.15, 13.0, -15.0, 23.5)]
# The fall's loop on the jump's last pose: the feet pedal and the arms circle, one side
# against the other, FALL_BEATS times in a pass of the loop. Each goes round a small circle
# that starts where the jump left it, so nothing in it turns round and stops (it was a
# 1 cm paddle and a 4 degree flutter, back and forth, slow enough to read as a held pose).
FALL_BEATS = 2
FALL_PADDLE = 0.015           # metres: the radius of each ankle's circle
FALL_FLUTTER = 5.0            # degrees: the radius of each upper arm's
# The landing's crouch through the clip: (share of the landing, crouch). He meets the ground
# with the knees already giving and the trunk goes on down after the feet have touched (the
# user, 2026-12-08: "Lets have his torso drop a little lower on impact"): to 8 cm under the
# stand, a little deeper than the wind-up's crouch, 0.14 s after the feet touch; it stopped
# at 5.7 cm before, nearly all of it there at the touch. The clip is two frames longer than
# it was, so he stands up out of the deeper crouch no faster; and two longer again since the
# arms, chest and head were given their settle.
# The drop does not start from rest (THROWN): the body is coming down as the feet touch, so
# most of it is in the first two frames and it slows into the bottom. The trunk does not all
# go down with the knees: its lean over them (LAND_FOLD) is deepest a frame after the knees
# are, and the chest's give (LAND_CURL) a frame after that, rounding further than the crouch
# alone had it; then the chest opens a little past where it rests before it settles.
# Nothing in it is up early and waiting: the knees, the lean, the chest and the head all
# arrive on the last frame (the knees were up at frame 14 of 16 and stood there).
LAND_CROUCH = [(0.0, 0.6), (0.2625, 1.4), (1.0, 0.0)]
LAND_FOLD = [(0.0, 0.6), (0.3125, 1.4), (1.0, 0.0)]
LAND_CURL = [(0.0, 0.6), (0.3625, 2.6), (0.84, -0.5), (1.0, 0.0)]
# And the head's dip: (share, degrees it nods down past where the crouch holds it). The crouch
# by itself brings the head up as the trunk leans, to keep the eyes ahead, so the head rode
# the landing nearly level. Now the impact takes it too (the user, 2026-12-08: "give the head
# a little more dip on impact"): it nods down as the trunk drops and is lowest a frame after
# the trunk is, as a thing carried on top of it would be, then comes up as he stands. It is
# the last of the trunk to go down (a frame after the chest), it starts a little down, where
# the jump leaves him looking at the ground, and it comes up a little past level before it
# settles.
LAND_NOD = [(0.0, 2.0), (0.40, 13.0), (0.86, -3.0), (1.0, 0.0)]
# And the arms: (share, down, swing, elbow). Down and swing are added to the crouch's own
# arm, which swings forward as the trunk leans and so keeps hanging; the elbow is given whole,
# from the stand's bend (the crouch folds the elbows, forearms out in front, and a landing's
# arms hang). The two sides are not a mirror (the user, 2026-12-08: "after impact the arms
# appear to be tightly mirrored. can we add variation please"). Both start where the jump
# leaves them (within a few degrees) and are moving as he touches (THROWN).
#
# The impact takes them down (the user, 2026-12-09: "hands and arms need a little more bounce
# when landing. now they just freeze in place": the left had been held up in front through
# the crouch, and the right, once down, rode the chest). Each arm drops, swings past where it
# hangs with the elbow opening, comes back to its hang and settles there as he stands. It
# does not swing back up in front: that was built first, the arms rising to the waist as he
# rose and dropping again, and it read as goofy (the user, the same day: "lets remove the
# upward bounce in the arms"). So after the drop a row only brings a column back toward 0.
# From the side, in degrees below level (90 is straight down; the stand has the upper arm at
# 103 and the forearm at 54):
#   - the right arm, lower at the touch (82), has less far to fall: it is 110 at frame 4 and
#     back at its hang by frame 7, its forearm at 66;
#   - the left, up in front at the touch (64, the forearm level), swings further and later:
#     116 at frame 6, back by frame 10, its forearm at 72. It is also held wider from the
#     body through the impact and comes in as he rises.
# Neither comes forward of where it rests by more than 2 degrees on the way back. The hands
# follow the forearms (`following`): bent back as the arms drop, flopping down as they stop.
LAND_ARM_HIGH = [(0.0, -16.0, -34.0, 11.0), (0.30, -9.0, None, None), (0.36, None, 16.0, None),
                 (0.42, None, None, -12.0), (0.60, None, 2.5, None), (0.68, 2.0, None, None),
                 (1.0, 0.0, 0.0, 0.0)]
LAND_ARM_LOW = [(0.0, -17.0, -16.0, 11.0), (0.20, None, 13.0, None), (0.27, None, None, -7.0),
                (0.33, 2.0, None, None), (0.42, None, 2.0, None), (0.66, None, None, -5.5),
                (1.0, 0.0, 0.0, 0.0)]
LAND_BEFORE = 10              # frames of the jump's end the landing's following is worked out from
LAND_REST = 4                 # frames before the landing's end over which the following is let go


def takeoff_foot(share=1.0):
    """(across, forward, lift, foot pitch, toes' pitch) of the left ankle `share` of the way up
    onto its toes for the take-off: the heel comes up about the toe crease and the toes tip
    onto their front edge, which stays where the stand had it. The foot is turned out as it
    is in the stand, so the ankle goes a little outward as it goes forward."""
    fwd, bend, tip = JUMP_PUSH
    df, dz = push_shift(bend * share, tip * share, at_crease=True)
    out = math.radians(IDLE_TOES_OUT)
    return df * math.sin(out), fwd + df * math.cos(out), dz, (tip + bend) * share, tip * share


def jump_foot(path):
    """One ankle's path with the take-off in front, and how far across the ankle is as the
    last column: on its toes it stands a little out from where the stand had it, and comes in."""
    across, fwd, lift, pitch, toes = takeoff_foot()
    return [(0.0, fwd, lift, pitch, toes, across)] + [row + (0.0,) for row in path]


def interp(points, t, index, thrown=0.0):
    """Column `index` of (t, ...) points at t, eased between them; a None leaves its row out.
    With `thrown`, the value is already moving at the first row and slows all the way into
    the second, as a limb that was swung does: it leaves at `thrown` times its mean speed
    between the two (up to 3; 0 is leaving from rest)."""
    rows = [(p[0], p[index]) for p in points if p[index] is not None]
    (s0, v0), (s1, v1) = rows[0], rows[1]
    if thrown and t < s1:
        return hermite(v0, thrown * (v1 - v0), v1, 0.0, max(0.0, t - s0) / (s1 - s0))
    return keyed(rows, t)


def air_pose(t):
    """The jump at share t, in key_pose's numbers, before the forearms and hands are let
    follow (`following`)."""
    sink, lean = interp(JUMP_BODY, t, 1), interp(JUMP_BODY, t, 2)
    twist = interp(JUMP_TURN, t, 2)
    pose = {"shift": 0.0, "sink": sink, "roll": 0.0, "lean": lean, "hips": 0.0,
            "chest": interp(JUMP_SPINE, t, 1),
            "turn": interp(JUMP_TURN, t, 1), "twist": twist,
            # the eyes stay ahead as the shoulders turn; the head rides the trunk's lean, with
            # a path of its own on top
            "look": -JUMP_HEAD * twist, "nod": -0.7 * lean + interp(JUMP_SPINE, t, 2)}
    # the feet leave from where they stood, turned out, and come in under the body in the air
    gathered = smooth(t / JUMP_GATHER)
    # the left leg trails and the left arm lifts high; the right leg leads, its arm lower
    for side, sign, path, arms in (("L", 1.0, JUMP_FOOT_TRAIL, JUMP_ARM_HIGH),
                                   ("R", -1.0, JUMP_FOOT_LEAD, JUMP_ARM_LOW)):
        foot = jump_foot(path)
        pose[side] = {
            "track": lerp(IDLE_TRACK, JUMP_TRACK, gathered), "across": sign * interp(foot, t, 5),
            "fwd": interp(foot, t, 1), "lift": interp(foot, t, 2),
            "out": IDLE_TOES_OUT * (1.0 - gathered),
            "pitch": interp(foot, t, 3), "toes": interp(foot, t, 4),
            # the swing carries on up out of the spring; the arm's way out and the elbow
            # start afresh
            "arm_down": interp(arms, t, 1), "arm_in": 0.0,
            "swing": interp(arms, t, 2, THROWN), "elbow": interp(arms, t, 3),
            "wrist": 0.0,
        }
    return pose


def windup_pose(t):
    """The wind-up at share t: down from the stand into the crouch, then the spring, quickening
    all the way, into the jump's first pose as the toes leave the ground. The feet stand where
    the idle has them throughout; in the spring the heels come up about the toes."""
    low = stand_pose(0.0, WINDUP_CROUCH)
    for side in ("L", "R"):
        low[side]["arm_down"], low[side]["swing"], low[side]["elbow"] = WINDUP_ARMS
    if t <= WINDUP_LOW:
        pose, heels = mix_pose(stand_pose(0.0), low, smooth(t / WINDUP_LOW)), 0.0
    else:
        spring = (t - WINDUP_LOW) / (1.0 - WINDUP_LOW)
        leaving = air_pose(0.0)
        pose, heels = mix_pose(low, leaving, spring ** SPRING_RISE), spring ** SPRING_HEELS
        swung = hermite(0.0, 0.0, 1.0, SPRING_ARMS, spring)
        for side in ("L", "R"):
            for part in ("arm_down", "swing", "elbow"):
                pose[side][part] = lerp(low[side][part], leaving[side][part], swung)
    for side, sign in (("L", 1.0), ("R", -1.0)):
        across, fwd, lift, pitch, toes = takeoff_foot(heels)
        pose[side].update(track=IDLE_TRACK, out=IDLE_TOES_OUT, across=sign * across, fwd=fwd,
                          lift=lift, pitch=pitch, toes=toes)
    return pose


def land_pose(t):
    """The landing at share t, before the forearms and hands are let follow: the stand, sunk
    into a crouch that goes down the body from the knees up, with the head's dip and each
    arm's own way down on top."""
    crouch = interp(LAND_CROUCH, t, 1, THROWN)
    pose = stand_pose(0.0, crouch, keyed(LAND_FOLD, t), keyed(LAND_CURL, t))
    pose["nod"] += keyed(LAND_NOD, t)
    for side, arms in (("L", LAND_ARM_HIGH), ("R", LAND_ARM_LOW)):
        # The crouch folds the elbows, forearms out in front; the landing's arms hang, so its
        # tables give each elbow whole, from the stand's bend.
        pose[side]["elbow"] -= CROUCH_ELBOW * crouch
        for column, part in enumerate(("arm_down", "swing", "elbow"), 1):
            pose[side][part] += interp(arms, t, column, THROWN)
    return pose


def takeoff_line(s):
    """The wind-up and the jump on one clock: the pose at frame s, counted from the frame he
    leaves the ground. Before 0 is the wind-up, and before that the stand."""
    if s <= 0.0:
        return windup_pose(max(0.0, 1.0 + s / WINDUP_FRAMES))
    return air_pose(min(1.0, s / JUMP_FRAMES))


def landing_line(s):
    """The end of the jump and the landing on one clock, counted from the frame he touches."""
    if s < 0.0:
        return air_pose(1.0 + s / JUMP_FRAMES)
    return land_pose(min(1.0, s / LAND_FRAMES))


def following(line, first, s, share=1.0):
    """The pose `line` has at frame s, with each forearm and hand following late. The upper
    arm is where the clip puts it. The elbow gives by FOREARM_GIVE of how far the upper arm's
    swing is ahead of where it was FOREARM_LAG frames ago, so the forearm trails a swing and
    carries on after the upper arm has slowed; and the hand points where the forearm pointed
    HAND_LAG frames ago, up to HAND_MOST. Both run behind as a thing towed does (it closes a
    share of the gap each step), so nothing snaps when the arm's speed changes on one frame.
    Worked out step by step from frame `first`, where the arms are taken to have been still,
    and a last, shorter step to s itself when s falls between two steps (a clip timed in beats
    plays them at a frame and a half or two frames a beat; rounded to the nearest step, the
    arms would stutter); `share` scales the result (the landing lets go of it as he comes to
    rest)."""
    count = int(math.floor((s - first) / FOLLOW_STEP + 1e-9))
    times = [first + i * FOLLOW_STEP for i in range(count + 1)]
    if s - times[-1] > 1e-9:
        times.append(s)
    was = {}
    for i, at in enumerate(times):
        step = FOLLOW_STEP if i == 0 else at - times[i - 1]
        forearm_gain = 1.0 - math.exp(-step / FOREARM_LAG)
        hand_gain = 1.0 - math.exp(-step / HAND_LAG)
        pose = line(at)
        for side in ("L", "R"):
            arm = pose[side]
            # where the upper arm's swing and the forearm were a moment ago
            trail = was.setdefault(side, [arm["swing"], arm["swing"] - arm["elbow"]])
            trail[0] += forearm_gain * (arm["swing"] - trail[0])
            elbow = max(min(arm["elbow"], ELBOW_LEAST),
                        arm["elbow"] + FOREARM_GIVE * (arm["swing"] - trail[0]))
            points = arm["swing"] - elbow
            trail[1] += hand_gain * (points - trail[1])
            arm["wrist"] += share * max(-HAND_MOST, min(HAND_MOST, trail[1] - points))
            arm["elbow"] = lerp(arm["elbow"], elbow, share)
    return pose


def key_windup(rig, rest, frame, t):
    key_pose(rig, rest, frame, following(takeoff_line, -WINDUP_FRAMES, (t - 1.0) * WINDUP_FRAMES))
    # the knees point a little out with the toes in the stand and straight ahead in the air
    aim = [lerp(a, b, t) for a, b in zip(IDLE_KNEE_AIM, KNEE_AIM)]
    for side, sign in (("L", 1.0), ("R", -1.0)):
        rig.key_at("thigh_ik_target." + side, frame, (sign * aim[0], -aim[1], aim[2]))


def key_jump(rig, rest, frame, t):
    key_pose(rig, rest, frame, following(takeoff_line, -WINDUP_FRAMES, t * JUMP_FRAMES))


def jump_height(frame):
    """How high the game has the body at a frame of the jump, on flat ground."""
    t = frame / FPS
    return max(0.0, JUMP_UP * t - 0.5 * JUMP_GRAVITY * t * t)


def key_fall(rig, rest, frame, t):
    turn = 2.0 * math.pi * FALL_BEATS * t
    up, along = math.sin(turn), 1.0 - math.cos(turn)  # both 0 at the start: the jump's last pose
    pose = following(takeoff_line, -WINDUP_FRAMES, JUMP_FRAMES)
    for side, sign in (("L", 1.0), ("R", -1.0)):
        pose[side]["lift"] += sign * FALL_PADDLE * up
        pose[side]["fwd"] += sign * FALL_PADDLE * along
        pose[side]["arm_down"] -= sign * FALL_FLUTTER * up
        pose[side]["swing"] += sign * FALL_FLUTTER * along
    key_pose(rig, rest, frame, pose)


def key_land(rig, rest, frame, t):
    s = t * LAND_FRAMES
    key_pose(rig, rest, frame,
             following(landing_line, -LAND_BEFORE, s, smooth((LAND_FRAMES - s) / LAND_REST)))

# ---- the running jump: a leap out of the stride and back into it ------------------------------
# The user, 2026-12-09: "lets build a running jump clip". Until now a jump on the move played
# the standing jump: both feet under him, both arms up in front, out of a stride and back into
# one. A running jump is a leap: he goes up off one foot with the other knee leading, and comes
# down on the leading foot with the run already under him.
#
# So the clip is the run's own flight, the part of the stride between one foot leaving the
# ground and the other landing, drawn out over the game's jump (0.7 s; the run's flight is
# about 0.18 s at the game's run speed) and given a leap's shape while it hangs:
#   - it begins in the run's pose at LEAP_FROM (frame 21 of 32: the right foot's last frame on
#     the ground, up on its toes, the left knee coming through) and ends in the run's pose as
#     the left heel lands in front (frame 0), which is where the game starts the run again
#     after a landing. Both seams are exact (the build compares them to the run);
#   - between them the run's phase goes on, quickly at first and at the end and slowly in the
#     middle (`leap_phase`), so every limb leaves the ground moving as the run had it and
#     meets the ground moving as the run will have it: nothing stops on the frame he leaves
#     or the frame he lands;
#   - and on top of the run's pose at that phase go the leap's own tables (LEAP_*): what the
#     leap does that a stride does not. Each is 0 at both ends.
# `run_jump_l` is that clip: the left leg leads and lands. `run_jump_r` is its mirror, half a
# stride on (the left foot pushes, the right leads). The game plays whichever leaves from
# nearer where the run's stride is when the jump comes, so the legs never have more than a
# quarter of a stride to make up.
#
# As with the standing jump, the game raises and lowers the body; the clip keys what the
# limbs do against it. No piece of it may hold still for more than two frames (the user's
# rule, `check_alive`), and the phase alone would break that in the middle, where it nearly
# stops; so each limb's tables keep it moving there, their columns turning round on
# different frames.
RUN_JUMP_FRAMES = 21          # the game's jump on flat ground, as the standing jump
LEAP_FROM_FRAME = 21          # of the run: the pushing foot's last frame on the ground
LEAP_FROM = LEAP_FROM_FRAME / RUN.frames
LEAP_TO = 1.0                 # the run's phase it lands in: the leading heel touching
LEAP_HANG = 0.25              # how fast the phase goes in the middle of the leap, over its mean
LEAP_BEFORE = 8               # frames of run-in the forearms' and hands' following is worked out from
LEAP_EASE = 3                 # frames at each end over which that following comes in and goes out
# The leading foot (the left in `run_jump_l`): (share of the leap, forward, lift, foot pitch),
# added to where the run has it. The run kicks this leg out in front as soon as the other
# foot leaves and holds it there; over a leap that is a long time to hold a straight leg. So
# the knee stays bent as it left the ground (82 to 93 degrees through frame 12) with the foot
# under it and the toes hanging, and the folded leg lifts (the thigh from 70 degrees ahead of
# straight down to 85 at frame 12, a little after the top); then it unfolds into the run's
# reach, late, for the ground (the knee 48 at frame 17, 29 at frame 20). The foot's forward
# column is under way from the first frame (LEAP_LEAD_THROWN: it has to match the run's own
# kick or the shin swings out and back again); its lift tops later than its forward, so the
# leg is never still.
LEAP_LEAD = [(0.0, 0.0, 0.0, 0.0), (0.30, -0.100, None, None), (0.34, None, None, 30.0),
             (0.57, None, 0.056, None), (0.84, None, None, 0.0), (0.88, None, 0.0, None),
             (0.90, 0.0, None, None), (1.0, 0.0, 0.0, 0.0)]
LEAP_LEAD_THROWN = 3.0        # the speed the leading foot's forward column leaves the first row at
# The trailing foot (the one that pushed). A stride folds this leg at once; a leap keeps it
# long behind first (the knee about 20 through frame 6, the thigh going back to 43 degrees
# behind straight down; the leg at 0.97 of its length, so the ankle goes back and not down,
# which would stretch it). Then the heel is drawn up behind him (the knee 80 by frame 16) as
# the thigh comes forward, steadily, to where the run has it as the other foot lands. The
# first rows hold both columns at nothing for a frame or two: any sooner and the leg, still
# near its full length from the push, is stretched.
LEAP_TRAIL = [(0.0, 0.0, 0.0, 0.0), (0.05, 0.0, None, None), (0.20, None, 0.0, None),
              (0.36, -0.063, None, None), (0.62, None, 0.080, None), (1.0, 0.0, 0.0, 0.0)]
# The trunk: (share, lean, chest, nod). It comes upright out of the run's lean on the way up
# (7 degrees, at the top), the chest lifted and the head up; from the top he looks at where
# he will land, and he is 3 degrees further into the run's lean than the run as he comes
# down. The lean turns round after the leading thigh does: turning with it, the two cancel on
# the screen and the thigh reads as held.
LEAP_BODY = [(0.0, 0.0, 0.0, 0.0), (0.28, None, -5.0, None), (0.36, None, None, -6.0),
             (0.46, -7.0, None, None), (0.72, None, 3.0, None), (0.80, None, None, 6.0),
             (0.90, 3.0, None, None), (1.0, 0.0, 0.0, 0.0)]
# Its turn: (share, the hips, the chest), added to the run's. The hip of the leading leg goes
# a little further forward and the shoulder of the reaching arm with the arm; the head turns
# back by JUMP_HEAD of the chest's, so the eyes stay ahead.
LEAP_TURN = [(0.0, 0.0, 0.0), (0.45, -4.0, 7.0), (1.0, 0.0, 0.0)]
# The arms: (share, down from the A-pose rest, swing, elbow), added to the run's. The two are
# not a mirror, as a stride's are not. The arm opposite the leading leg is swinging forward
# as he leaves; in a leap it reaches forward and up, opening at the elbow (the upper arm 42
# degrees ahead of straight down at frame 9, the forearm 16 above level a frame later), and
# is drawn back to the run's carry on the way down. The other arm goes back and out from the
# body, straighter, for balance (the upper arm 51 degrees behind straight down at frame 14),
# and folds to the run's elbow as he lands. Each arm's three columns turn round on different
# frames.
LEAP_ARM_FRONT = [(0.0, 0.0, 0.0, 0.0), (0.34, None, None, -30.0), (0.42, None, -40.0, None),
                  (0.50, -8.0, None, None), (0.90, None, 0.0, None), (0.94, None, None, 0.0),
                  (0.96, 0.0, None, None), (1.0, 0.0, 0.0, 0.0)]
LEAP_ARM_BACK = [(0.0, 0.0, 0.0, 0.0), (0.40, None, None, -40.0), (0.50, -12.0, None, None),
                 (0.60, None, 16.0, None), (0.90, None, 0.0, None), (0.93, None, None, 0.0),
                 (0.95, 0.0, None, None), (1.0, 0.0, 0.0, 0.0)]


def gait_pose(gait, phi):
    """What `key_gait` keys at phase phi of a gait, in key_pose's numbers, so that a one-shot
    can begin or end in a stride exactly and add to it between."""
    c = math.cos(2.0 * math.pi * phi)                 # +1 when the left foot lands in front
    pose = {
        "shift": gait.get("sway", SWAY) * math.cos(2.0 * math.pi * (phi - gait.sway_at)),
        "sink": gait.height(gait, phi), "roll": 0.0, "lean": gait.get("lean", LEAN),
        "hips": 0.0, "turn": -gait.get("hip_turn", HIP_TURN) * c,
        "twist": gait.get("chest_turn", 11.0) * c,
        "chest": 2.0 + gait.get("chest_give", CHEST_GIVE) * impact(phi, CHEST_LAG),
        "look": -gait.head_turn * c,
        "nod": gait.get("head_pitch", -9.0) + gait.get("head_nod", HEAD_NOD) * impact(phi, HEAD_LAG),
    }
    for side, ph in (("L", phi), ("R", phi + 0.5)):
        fwd, lift, pitch, toes, track = foot_state(gait, ph)
        back, swing, bend = arm_state(gait, ph)
        _, swing_was, bend_was = arm_state(gait, ph - WRIST_LAG)
        pose[side] = {
            "track": track, "across": 0.0, "fwd": fwd, "lift": lift, "out": 0.0,
            "pitch": pitch, "toes": toes,
            "arm_down": ARM_DOWN - ELBOW_OUT * back,
            "arm_in": gait.get("arm_in", ARM_IN) * (1.0 - back),
            "swing": swing, "elbow": bend,
            "wrist": max(-gait.wrist_max, min(gait.wrist_max, (swing_was - bend_was) - (swing - bend))),
            "arm_turn": lerp(gait.get("twist_front", TWIST_FRONT), gait.get("twist_back", TWIST_BACK), back),
        }
    return pose


def leap_phase(t):
    """The run's phase at share t of the leap. It leaves and arrives at (3 - 2 LEAP_HANG)
    times its mean rate, near the rate the run itself plays at in the game, and goes at
    LEAP_HANG of the mean in the middle: the stride carries him off the ground, hangs, and
    is there to meet it."""
    eased = 4.0 * t ** 3 - 6.0 * t ** 2 + 3.0 * t     # from 0 to 1, stopping in the middle
    return LEAP_FROM + (LEAP_TO - LEAP_FROM) * lerp(eased, t, LEAP_HANG)


def leap_line(s):
    """The leap's pose at frame s of `run_jump_l`, before the forearms and hands are let
    follow. Before 0 is the run he came out of, at the rate the leap leaves it."""
    if s <= 0.0:
        rate = (3.0 - 2.0 * LEAP_HANG) * (LEAP_TO - LEAP_FROM) / RUN_JUMP_FRAMES
        return gait_pose(RUN, LEAP_FROM + s * rate)
    t = min(1.0, s / RUN_JUMP_FRAMES)
    pose = gait_pose(RUN, leap_phase(t))
    for column, part in enumerate(("lean", "chest", "nod"), 1):
        pose[part] += interp(LEAP_BODY, t, column)
    turn, twist = interp(LEAP_TURN, t, 1), interp(LEAP_TURN, t, 2)
    pose["turn"] += turn
    pose["twist"] += twist
    pose["look"] -= JUMP_HEAD * twist                 # the eyes stay ahead
    for side, foot, arm in (("L", LEAP_LEAD, LEAP_ARM_BACK), ("R", LEAP_TRAIL, LEAP_ARM_FRONT)):
        thrown = LEAP_LEAD_THROWN if foot is LEAP_LEAD else 0.0
        pose[side]["fwd"] += interp(foot, t, 1, thrown)
        pose[side]["lift"] += interp(foot, t, 2)
        pose[side]["pitch"] += interp(foot, t, 3)
        pose[side]["toes"] += interp(foot, t, 3)
        for column, part in enumerate(("arm_down", "swing", "elbow"), 1):
            pose[side][part] += interp(arm, t, column)
    return pose


def key_run_jump(mirrored):
    """The keyer of a running jump: `run_jump_l`, or with `mirrored` its mirror."""

    def key(rig, rest, frame, t):
        s = t * RUN_JUMP_FRAMES
        loose = smooth(s / LEAP_EASE) * smooth((RUN_JUMP_FRAMES - s) / LEAP_EASE)
        pose = following(leap_line, -LEAP_BEFORE, s, loose)
        key_pose(rig, rest, frame, mirror_pose(pose) if mirrored else pose)

    return key


# ---- the sneak ------------------------------------------------------------------------------
# Made as the first crouch (2026-12-11); on its film the user: "This is actually a good animation
# for sneaking", "Keep this as the sneak and we can revisit it later". Nothing plays it yet: the
# Rogue's Sneak skill is not built, and the notes mark both clips `sneak` so the game leaves them
# alone until it is. `sneak` is the stand's breath with the hips down and back over bent knees,
# the trunk leaned over them and the head up to keep the eyes ahead, the feet a little wider,
# turned out and staggered (the left ahead), the arms carried forward with the elbows bent, the
# left further than the right. `sneak_run` is a low, quick scurry: the run's way of moving with
# the hips held down, short floats between short steps, the trunk well over and the arms carried
# in front, made for the crouch's 2.5 m/s.
SNEAK_SINK = 0.12            # metres the hips are under where they stand
SNEAK_AFT = 0.04             # and behind it, over the heels
SNEAK_LEAN = 22.0            # degrees the trunk leans forward past the stand's
SNEAK_CHEST = 6.0            # and the back rounds
SNEAK_WIDE = 0.015           # metres each foot is further out
SNEAK_TOES_OUT = 8.0         # degrees more each foot turns out
SNEAK_FEET_FWD = {"L": 0.030, "R": -0.020}                  # the left foot ahead, the right back
SNEAK_ARMS = {"L": (-30.0, 44.0, -3.0), "R": (-21.0, 34.0, -5.0)}   # swing, elbow, arm_down added
# Where the scurry's knees point: a little out, as a crouch carries them. Aimed straight
# ahead as the run's are, the bent knees wandered up to 12 mm off the line from hip to ankle.
SNEAK_KNEE_AIM = (0.16, 5.0, 0.22)

SNEAK_RUN = Gait(**dict(
    RUN.__dict__,
    frames=28,                # keyed densely: the game plays it near twice its own rate at 2.5 m/s, a little over four steps a second
    stance=0.30,              # each foot down for longer than in the run: short floats
    reach_front=0.17, reach_back=-0.19,  # 0.36 m under him: a step of 0.6 m with the float
    base=-0.11,               # the hips held low, the knees bent through every step
    rise=0.012,               # and barely rising between steps
    lift_off=0.006,
    lean=26.0,                # the trunk well over
    head_pitch=-22.0,         # the head up against it, the eyes ahead
    arm_back=4.0, arm_front=-34.0,       # the arms carried in front, swinging little
    elbow_back=70.0, elbow_front=86.0,
    pitch_keys=[(0.20, 24.0), (0.40, 16.0), (0.62, 4.0)],   # the toes down less than the run's: the foot is low
    # the foot kept low through the air, not kicked up behind as in the run: with the knees
    # this bent, a heel drawn up to the seat folds the leg so far that the knee wanders
    path=[
        (0.20, -0.140, 0.080),    # trailing, the toes clear of the ground
        (0.40, -0.070, 0.080),    # coming through, at its highest
        (0.55, 0.050, 0.060),     # under the hips
        (0.72, 0.150, 0.040),     # reaching ahead
        (0.86, 0.170, 0.030),     # and held there to land
    ],
))


def sneak_pose(t):
    """The sneak's stand at share t of its loop: the stand's breath (`stand_pose`) with the
    body down and forward over its knees."""
    pose = stand_pose(t)
    pose["sink"] -= SNEAK_SINK
    pose["aft"] = SNEAK_AFT
    pose["lean"] += SNEAK_LEAN
    pose["chest"] += SNEAK_CHEST
    pose["nod"] -= 0.8 * (SNEAK_LEAN + SNEAK_CHEST)
    for side in ("L", "R"):
        f = pose[side]
        swing, elbow, down = SNEAK_ARMS[side]
        f["track"] += SNEAK_WIDE
        f["out"] += SNEAK_TOES_OUT
        f["fwd"] += SNEAK_FEET_FWD[side]
        f["swing"] += swing
        f["elbow"] += elbow
        f["arm_down"] += down
    return pose


def key_sneak(rig, rest, frame, t):
    key_pose(rig, rest, frame, sneak_pose(t))


# ---- the crouch ------------------------------------------------------------------------------
# The game's crouch (player.gd's CROUCHING: 2.5 m/s, half the run). The user, 2026-12-11, after
# the first crouch became the sneak: "the crouch needs to bend more at the knees and get lower to
# the ground in order to pass under something small". So it is the sneak taken much lower: the
# hips sunk most of the way to the heels with the knees well bent and spread, the trunk over
# them and the head ducked and up so the eyes stay ahead, the feet wide, turned out and
# staggered (the left ahead), the forearms carried low by the knees, the left further forward.
# `crouch` is the stand, one breath a loop; `crouch_run` is the low scuttle the game plays at
# whatever speed a crouched body moves: short quick steps, the hips held down and barely
# rising, the feet skimming the ground.
CROUCH_SINK = 0.20            # metres the hips are under where they stand
CROUCH_AFT = 0.07             # and behind it, over the heels
CROUCH_STAND_LEAN = 30.0      # degrees the trunk leans forward past the stand's
CROUCH_CHEST = 9.0            # and the back rounds
CROUCH_WIDE = 0.030           # metres each foot is further out
CROUCH_TOES_OUT = 14.0        # degrees more each foot turns out
CROUCH_FEET_FWD = {"L": 0.035, "R": -0.020}                  # the left foot ahead, the right back
CROUCH_STANCE_ARMS = {"L": (-36.0, 52.0, -2.0), "R": (-26.0, 44.0, -6.0)}   # swing, elbow, arm_down added
CROUCH_HEAD_UP = 0.9          # share of the trunk's lean the head takes back, to look ahead
# Where the scuttle's knees point: well out, as a deep crouch spreads them.
CROUCH_KNEE_AIM = (0.10, 5.0, 0.22)

CROUCH_RUN = Gait(**dict(
    SNEAK_RUN.__dict__,
    stance=0.36,              # each foot down a little longer than in the sneak: the floats barely there
    knees_on_line=True,       # the knees aimed frame by frame (key_gait): folded this deep, no one aim serves
    reach_front=0.20, reach_back=-0.21,  # 0.41 m under him: steps of about 0.57 m
    base=-0.19,               # the hips held low, the knees deeply bent through every step
    rise=0.006,               # and hardly rising between steps
    lift_off=0.004,
    lean=32.0,                # the trunk well over
    head_pitch=-28.0,         # the head up against it, the eyes ahead
    pitch_keys=[(0.20, 12.0), (0.40, 6.0), (0.62, 0.0)],   # the toes barely down: the foot skims
    toe_bend=30.0, tip_up=8.0,           # a gentler push than the run's: it leaves low, not up on its toes
    arm_back=2.0, arm_front=-30.0,       # the forearms carried low in front, swinging little
    elbow_back=60.0, elbow_front=74.0,
    # the foot skimming the ground through the air
    path=[
        (0.20, -0.130, 0.055),    # trailing, the toes just clear
        (0.40, -0.060, 0.055),    # coming through, at its highest
        (0.55, 0.050, 0.045),     # under the hips
        (0.72, 0.170, 0.032),     # reaching ahead
        (0.86, 0.200, 0.024),     # and held there to land
    ],
))


def crouch_pose(t):
    """The crouched stand at share t of its loop: the stand's breath (`stand_pose`) with the
    body low over its knees."""
    pose = stand_pose(t)
    pose["sink"] -= CROUCH_SINK
    pose["aft"] = CROUCH_AFT
    pose["lean"] += CROUCH_STAND_LEAN
    pose["chest"] += CROUCH_CHEST
    pose["nod"] -= CROUCH_HEAD_UP * (CROUCH_STAND_LEAN + CROUCH_CHEST)
    for side in ("L", "R"):
        f = pose[side]
        swing, elbow, down = CROUCH_STANCE_ARMS[side]
        f["track"] += CROUCH_WIDE
        f["out"] += CROUCH_TOES_OUT
        f["fwd"] += CROUCH_FEET_FWD[side]
        f["swing"] += swing
        f["elbow"] += elbow
        f["arm_down"] += down
    return pose


def key_crouch(rig, rest, frame, t):
    key_pose(rig, rest, frame, crouch_pose(t))


# ---- the combat stance -----------------------------------------------------------------------
# The user, 2026-12-12: "Combat Stance". The stand he takes while he fights (auto-attack on): the
# knees bent and the weight down, the feet apart with the left ahead and the right back and
# turned out, the hips and shoulders turned a little so the left side leads, the fists up in front
# of him, the left (the lead) out and higher, the right back by his chin, each with its own bend.
# One loop of IDLE_FRAMES: the breath, and a bounce on the knees twice a loop, the arms
# answering it a moment late; the head still, eyes on what he fights. It is the idle's stand with
# these added, so a swing laid over it works as over the idle.
COMBAT_SINK = 0.045           # metres the body sinks into the knees
COMBAT_BOUNCE = 0.012         # and bounces this much, twice a loop (0.006 until
                              # 2026-12-15, the user: "a little more bounce in the legs")
# Where in its bounce the loop starts: chosen so the stance's first frame is as low as it was
# with the old bounce (0.003 m into it), since every step into a blow begins and ends there.
COMBAT_BOUNCE_START = math.asin(2.0 * 0.003 / COMBAT_BOUNCE - 1.0)
COMBAT_LEAN = 9.0             # degrees the trunk leans in
COMBAT_TURN = -10.0           # the hips turned, the left forward
COMBAT_TWIST = -6.0           # and the shoulders a little less
COMBAT_WIDE = 0.025           # metres each foot is further out
COMBAT_FEET_FWD = {"L": 0.065, "R": -0.055}       # the left foot ahead, the right back
COMBAT_TOES_OUT = {"L": 4.0, "R": 22.0}           # the back foot turned out more
# each arm: (swing forward, elbow bend, arm raised from hanging, arm in, forearm across), degrees
COMBAT_ARMS = {"L": (-60.0, 42.0, 0.0, 10.0, 8.0), "R": (-52.0, 78.0, 0.0, 10.0, 16.0)}
COMBAT_NOD = -6.0             # the chin tucked a little


def combat_pose(t):
    """The combat stance at share t of its loop: the stand (`stand_pose`) with the knees bent,
    the feet set, the fists up."""
    turn = 2.0 * math.pi * t
    bounce = math.sin(2.0 * turn + COMBAT_BOUNCE_START)
    pose = stand_pose(t)
    pose["sink"] -= COMBAT_SINK + COMBAT_BOUNCE * (0.5 + 0.5 * bounce)
    pose["lean"] += COMBAT_LEAN
    pose["turn"] += COMBAT_TURN
    pose["twist"] += COMBAT_TWIST
    pose["look"] = 0.6 * math.sin(turn + 1.0) - COMBAT_TWIST * 0.8
    pose["nod"] += COMBAT_NOD - COMBAT_LEAN * 0.7
    for side, lag in (("L", 0.0), ("R", 0.25)):
        f = pose[side]
        swing, elbow, raised, arm_in, across = COMBAT_ARMS[side]
        give = math.sin(2.0 * turn - 0.7 - lag)
        f["track"] += COMBAT_WIDE
        f["fwd"] += COMBAT_FEET_FWD[side]
        f["out"] += COMBAT_TOES_OUT[side]
        f["swing"] = swing + 2.0 * give
        f["elbow"] = elbow - 3.0 * give
        f["arm_down"] -= raised
        f["arm_in"] = arm_in
        f["arm_turn"] = across
        f["wrist"] = -6.0
    return pose


def key_combat(rig, rest, frame, t):
    key_pose(rig, rest, frame, combat_pose(t))


# ---- the casting stance ----------------------------------------------------------------------
# The user, 2026-12-15, on the cast's film: "Same thing with the knees here. the stance look realy
# rigid." The cast was laid over the idle, whose legs are all but straight. This is the stand he
# takes while a spell's bar runs and as it goes off: the knees bent and the weight down (less
# than the combat stance), the right foot set back and turned out so the feet are not a pair, the
# trunk leaning into the spell and the hips turned a little with the right foot, and the knees
# giving with the breath, a slow sink and rise once a loop with the trunk following late. The
# arms are the cast's (it is laid over this); the stand's own hang under it.
CAST_SINK = 0.032             # metres the body sinks into the knees
CAST_GIVE = 0.013             # and gives this much more at the bottom of each breath (0.007 until the
                              # user's "a little more bounce in the legs", the same day)
CAST_LEAN = 5.0               # degrees the trunk leans into the spell
CAST_TURN = -6.0              # the hips turned, the left a little forward
CAST_WIDE = 0.015             # metres each foot is further out
CAST_FEET_FWD = {"L": 0.020, "R": -0.040}         # the right foot set back
CAST_TOES_OUT = {"L": 2.0, "R": 12.0}             # and turned out more


def cast_stance_pose(t):
    """The casting stance at share t of its loop: the stand (`stand_pose`) with the knees bent,
    the right foot back, the trunk leaning in."""
    turn = 2.0 * math.pi * t
    give = 0.5 - 0.5 * math.cos(turn)                 # 0 at the loop's start, 1 half way
    late = 0.5 - 0.5 * math.cos(turn - 0.6)           # the trunk a moment behind the knees
    pose = stand_pose(t)
    pose["sink"] -= CAST_SINK + CAST_GIVE * give
    pose["lean"] += CAST_LEAN + 1.5 * late
    pose["turn"] += CAST_TURN
    pose["twist"] += CAST_TURN * 0.5
    # the eyes stay on the spell's target
    pose["nod"] -= (CAST_LEAN + 1.5 * late) * 0.8
    pose["look"] -= CAST_TURN * 0.4
    for side in ("L", "R"):
        f = pose[side]
        f["track"] += CAST_WIDE
        f["fwd"] += CAST_FEET_FWD[side]
        f["out"] += CAST_TOES_OUT[side]
    return pose


def key_cast_stance(rig, rest, frame, t):
    key_pose(rig, rest, frame, cast_stance_pose(t))


# ---- the steps into a blow -------------------------------------------------------------------
# The user, 2026-12-12: "When the character strikes he should step forward with is back foot."
# Then, on what would give it character ("doesnt need to be too realistic. go ahead!"): the
# back foot pushes off before it leaves, the free arm is thrown back for balance as the blow
# lands, he has more than one swing, and he hops back into the stance after each.
#
# A swing is laid over whatever the legs do (RaceOverlay), so standing in the combat stance the
# game plays one of these under it, one for each swing and as long as it, its blow on the
# swing's own frame. Each begins and ends in the stance's first pose. The back foot (the right)
# peels up about its toe crease and comes forward past the lead foot, set down just before the
# blow; the body drives forward and down over it; then both feet leave the ground in a quick
# little hop that puts him back in his stance, the right foot home, the left up and down where
# it is. The overhead swing hops in as well: both feet forward together, the blow landing as
# he comes down, too far over his feet, and the hop back takes him out of it.
STEP_PUSH = 2                 # frames the back heel takes to peel up before the foot leaves
STEP_PUSH_BEND = 38.0         # degrees it comes up about the toe crease
STEP_PUSH_TIP = 10.0          # and the toes tip onto their front edge at the last
STEP_HANG = 9.0               # degrees a foot in the air hangs, toes down
STEP_TOES_IN = 12.0           # degrees the stepping foot turns to point ahead
STEP_CLEAR = 0.012            # metres a foot must clear the ground by on a trip (the build checks it)
STEP_SHIFT = 0.011            # metres of shift that is one degree of roll's worth (the roll and the hips follow it)


def foot_moves(s, moves, out, sign):
    """One foot through a step: (forward, across, lift, pitch, toes' pitch, out, in the air).
    `moves` are the foot's trips in order, each {"a": leaves, "b": lands, "to": where it is
    set down (metres ahead of where the stance has it), "high": how far it rises, "push":
    frames before `a` the heel peels up, "turn": degrees it turns in to point ahead}. Between
    trips the foot is on the ground where the last one set it."""
    fwd, turn = 0.0, 0.0
    for m in moves:
        a, b, push = m["a"], m["b"], m.get("push", 0)
        peel = None
        if push and s >= a - push:
            # the heel comes up about the crease, the toes flat on the ground, then tip
            u = smooth(min(1.0, (s - (a - push)) / push))
            bend, tip = STEP_PUSH_BEND * u, STEP_PUSH_TIP * u * u
            df, dz = push_shift(bend, tip, at_crease=True)
            turned = math.radians(out - turn)
            peel = (df * math.cos(turned), sign * df * math.sin(turned), dz, bend + tip, tip)
        if s < a:
            if peel is None:
                return fwd, 0.0, 0.0, 0.0, 0.0, out - turn, False
            pf, pa, pz, pp, pt = peel
            return fwd + pf, pa, pz, pp, pt, out - turn, False
        if s < b:
            w = (s - a) / (b - a)
            here = fwd + (m["to"] - fwd) * smooth(w)
            now_turn = turn + (m.get("turn", turn) - turn) * smooth(w)
            lift = m["high"] * math.sin(math.pi * w) ** 1.2
            # the toes hang no lower than the foot has risen
            hang = min(STEP_HANG * math.sin(math.pi * min(1.0, 1.3 * w)), math.degrees(0.4 * lift / 0.12))
            across, pitch, toes = 0.0, hang, hang
            if peel is not None:
                # the push let go of over the first part of the trip
                fade = 1.0 - smooth(min(1.0, w / 0.45))
                pf, pa, pz, pp, pt = peel
                here += pf * fade
                across = pa * fade
                lift += pz * fade
                pitch = pp * fade + hang * (1.0 - fade)
                toes = pt * fade + hang * (1.0 - fade)
            return here, across, lift, pitch, toes, out - now_turn, True
        fwd, turn = m["to"], m.get("turn", turn)
    return fwd, 0.0, 0.0, 0.0, 0.0, out - turn, False


def hop_back(a, b):
    """The trips of the hop back into the stance, both feet leaving between frames a and b: the
    right home from wherever its step put it, turned to the stance again, and the left home a
    frame behind it and lower."""
    return ({"a": a, "b": b, "to": 0.0, "high": 0.03, "turn": 0.0},
            {"a": a + 1, "b": b, "to": 0.0, "high": 0.024})


STEPS = {
    # the chop: the back foot steps in, the body goes over it, the hop back
    "chop": {
        "R": [{"a": 3, "b": 8, "to": 0.18, "high": 0.035, "push": STEP_PUSH, "turn": STEP_TOES_IN}],
        "hop": (14, 18),
        "aft": [(0, 0.0), (3, 0.012), (8, -0.05), (10, -0.07), (13, -0.06), (16, -0.012), (18, 0.008), (21, 0.0)],
        "sink": [(0, 0.0), (3, -0.014), (6, 0.004), (10, -0.025), (13, -0.02), (16, 0.018), (18, -0.012), (21, 0.0)],
        "turn": [(0, 0.0), (2, -3.0), (6, 9.0), (9, 15.0), (13, 10.0), (17, -2.0), (21, 0.0)],
        "twist": [(0, 0.0), (3, -2.0), (10, 6.0), (14, 3.0), (18, -1.5), (21, 0.0)],
        "lean": [(0, 0.0), (9, 5.0), (12, 6.0), (16, 1.0), (18, -1.0), (21, 0.0)],
        "shift": [(0, 0.0), (2, 0.008), (4, 0.016), (7, 0.004), (10, -0.006), (14, 0.0), (21, 0.0)],
    },
    # the hack: a longer turn of the hips into a sideways blow
    "hack": {
        "R": [{"a": 3, "b": 9, "to": 0.16, "high": 0.032, "push": STEP_PUSH, "turn": 2.0 * STEP_TOES_IN}],
        "hop": (15, 19),
        "aft": [(0, 0.0), (2, 0.007), (9, -0.045), (11, -0.06), (14, -0.05), (17, -0.01), (19, 0.007), (22, 0.0)],
        "sink": [(0, 0.0), (2, -0.01), (6, 0.003), (11, -0.03), (14, -0.024), (17, 0.017), (19, -0.012), (22, 0.0)],
        "turn": [(0, 0.0), (3, -9.0), (10, 20.0), (14, 16.0), (18, -2.0), (22, 0.0)],
        "twist": [(0, 0.0), (4, -4.0), (11, 9.0), (15, 5.0), (19, -2.0), (22, 0.0)],
        "lean": [(0, 0.0), (5, -1.0), (10, 4.0), (13, 5.0), (17, 1.0), (19, -1.0), (22, 0.0)],
        "shift": [(0, 0.0), (2, 0.013), (7, 0.006), (11, -0.008), (15, 0.0), (22, 0.0)],
    },
    # the overhead: he crouches, hops in on both feet with the weapon high, comes down on the
    # blow too far over his feet, and hops back out of it
    "over": {
        "R": [{"a": 4, "b": 11, "to": 0.20, "high": 0.045, "push": STEP_PUSH, "turn": STEP_TOES_IN}],
        "L": [{"a": 4, "b": 10, "to": 0.07, "high": 0.04, "push": STEP_PUSH}],
        "hop": (18, 23),
        "aft": [(0, 0.0), (3, 0.01), (9, -0.05), (13, -0.09), (16, -0.085), (20, -0.03), (23, 0.008), (27, 0.0)],
        "sink": [(0, 0.0), (3, -0.025), (6, 0.03), (9, 0.01), (11, -0.03), (14, -0.035), (17, -0.02), (20, 0.02),
                 (23, -0.012), (27, 0.0)],
        "turn": [(0, 0.0), (3, -4.0), (8, 4.0), (13, 12.0), (17, 9.0), (22, -2.0), (27, 0.0)],
        "twist": [(0, 0.0), (4, -2.0), (13, 4.0), (17, 3.0), (22, -1.0), (27, 0.0)],
        "lean": [(0, 0.0), (3, 3.0), (7, -6.0), (13, 13.0), (16, 11.0), (21, 1.0), (24, -1.0), (27, 0.0)],
        "shift": [(0, 0.0), (3, 0.005), (9, -0.003), (13, -0.006), (18, 0.004), (23, 0.0), (27, 0.0)],
    },
    # the thrust: a shorter step
    "thrust": {
        "R": [{"a": 2, "b": 7, "to": 0.15, "high": 0.03, "push": STEP_PUSH, "turn": STEP_TOES_IN}],
        "hop": (12, 16),
        "aft": [(0, 0.0), (2, 0.005), (7, -0.045), (9, -0.06), (11, -0.05), (14, -0.01), (16, 0.007), (18, 0.0)],
        "sink": [(0, 0.0), (2, -0.007), (5, 0.003), (9, -0.022), (11, -0.018), (14, 0.016), (16, -0.011), (18, 0.0)],
        "turn": [(0, 0.0), (2, -2.0), (8, 11.0), (11, 8.0), (15, -2.0), (18, 0.0)],
        "twist": [(0, 0.0), (3, -1.5), (9, 4.0), (12, 2.0), (16, -1.0), (18, 0.0)],
        "lean": [(0, 0.0), (8, 4.0), (10, 5.0), (14, 1.0), (16, -1.0), (18, 0.0)],
        "shift": [(0, 0.0), (2, 0.011), (5, 0.005), (9, -0.005), (12, 0.0), (18, 0.0)],
    },
    # the uppercut: down into the knees, then up through it
    "hook": {
        "R": [{"a": 2, "b": 7, "to": 0.12, "high": 0.03, "push": STEP_PUSH, "turn": STEP_TOES_IN}],
        "hop": (12, 16),
        "aft": [(0, 0.0), (2, 0.004), (7, -0.035), (9, -0.05), (11, -0.042), (14, -0.008), (16, 0.007), (18, 0.0)],
        "sink": [(0, 0.0), (3, -0.02), (5, -0.032), (8, 0.0), (10, 0.012), (12, 0.002), (14, 0.018), (16, -0.011),
                 (18, 0.0)],
        "turn": [(0, 0.0), (3, -4.0), (8, 12.0), (11, 9.0), (15, -2.0), (18, 0.0)],
        "twist": [(0, 0.0), (3, -1.0), (9, 3.0), (12, 2.0), (16, -1.0), (18, 0.0)],
        "lean": [(0, 0.0), (4, 6.0), (8, -2.0), (11, -1.0), (14, 1.0), (16, -1.0), (18, 0.0)],
        "shift": [(0, 0.0), (2, 0.011), (5, 0.005), (9, -0.004), (12, 0.0), (18, 0.0)],
    },
}


def step_trips(kind):
    """Each foot's trips in a step: its own, then the hop back."""
    step = STEPS[kind]
    back_r, back_l = hop_back(*step["hop"])
    return {"R": list(step.get("R", [])) + [back_r], "L": list(step.get("L", [])) + [back_l]}


def step_air(kind, frames):
    """For each foot, the frames (whole ones) it is off the ground."""
    air = {}
    for side, moves in step_trips(kind).items():
        air[side] = {f for f in range(frames + 1) for m in moves if m["a"] < f < m["b"]}
    return air


def step_pose(s, frames, kind):
    """The stance's first pose with the step `kind` at frame s."""
    step = STEPS[kind]
    pose = combat_pose(0.0)
    shift = along(step["shift"], s)
    pose["aft"] = along(step["aft"], s)
    pose["sink"] += along(step["sink"], s)
    pose["turn"] += along(step["turn"], s)
    pose["twist"] += along(step["twist"], s)
    pose["lean"] += along(step["lean"], s)
    pose["shift"] += shift
    pose["roll"] += -1.0 * shift / STEP_SHIFT
    pose["hips"] += -1.2 * shift / STEP_SHIFT
    for side, sign in (("L", 1.0), ("R", -1.0)):
        f = pose[side]
        fwd, across, lift, pitch, toes, out, _ = foot_moves(s, step_trips(kind)[side], f["out"], sign)
        f["fwd"] += fwd
        f["across"] += across
        f["lift"] = lift
        f["pitch"] = pitch
        f["toes"] = toes
        f["out"] = out
    return pose


def key_step(frames, kind):
    """The keyer of the step `kind`, `frames` long."""

    def key(rig, rest, frame, t):
        key_pose(rig, rest, frame, step_pose(t * frames, frames, kind))

    return key


# ---- swimming ------------------------------------------------------------------------------
# The user, 2026-12-11: "Lets go with breastroke. that will look better on surface and
# underwater." Two clips, both loops: `swim`, the breaststroke he moves with, and `swim_tread`,
# treading water where he stays. The game lifts the model in the water so the surface is at
# SWIM_WATER in it (the notes carry the number), and tilts `swim` with the way he swims, so the
# clip itself swims level, face down, the back at the surface.
#
# The stroke, in a cycle: the glide, arms out ahead and legs long behind, the face in the
# water; the pull, like a wing's downstroke (the user, 2026-12-11: "pull his hands down so it
# looks like he has an actual swimming stroke... hands should be on opposite side of the body
# and pull down to be parrallel with the thigh... Almost like a wing flapping"): each hand
# sweeps out wide on its own side and round, arm nearly straight, down to lie along its thigh,
# the head and chest staying down (no breath: the user, "Please take out the breathing"); the
# hands come back tucked in under the belly and chest to meet under the chin, and shoot forward
# as the heels are drawn up toward the seat, knees down and apart, feet turned out; the kick,
# the feet whipping out and back together as the arms reach full length; the glide again. The
# left leads the right a little, in arms and legs, so the two are never a mirror.
#
# The limbs are placed in the body's own frame, frame by frame (`key_swim_frame`): the trunk
# is keyed first and read back, then each hand and foot is put where the tables say, measured
# from its shoulder or the hips along the body's own axes (x out to the side, u along the spine
# toward the head, f toward the belly), and the knees and elbows aimed the same way. The arms
# swim by IK (their hands placed), not by turning each bone as the other clips do.
SWIM_FRAMES = 36              # 1.2 s a stroke at its own rate
TREAD_FRAMES = 48             # 1.6 s a cycle of treading water
SWIM_WATER = 0.80             # the surface's height in the model while he swims: his chin, treading
SWIM_DISTANCE = 1.60          # metres a stroke carries him at the clip's own rate
SWIM_SINK = 0.27              # how far the trunk is raised from the stand to lie at the surface
SWIM_LAG = 0.025              # share of a stroke the right side follows the left by

# share of the stroke -> number, round the loop (the last row runs on into the first)
SWIM_TRUNK = {   # no breath (the user, 2026-12-11: "Please take out the breathing"): the trunk and
    # head stay down, only easing a little with the pull
    "lean": [(0.00, 80.0), (0.40, 77.0), (0.70, 81.0)],
    "sink": [(0.00, 0.0), (0.40, 0.01), (0.70, 0.0)],
    "nod": [(0.00, -12.0), (0.40, -15.0), (0.75, -11.0)],
    "chest": [(0.00, 0.0), (0.40, -3.0), (0.70, 1.0)],
}
# the left hand from the middle of the shoulders (x out, u ahead, f toward the bed): out ahead,
# swept wide, down along the thigh (0.48), back under the belly and the chin, out ahead again
SWIM_HAND = [(0.00, (0.12, 0.24, 0.25)), (0.12, (0.14, 0.24, 0.24)), (0.22, (0.27, 0.15, 0.13)),
             (0.32, (0.30, -0.04, 0.10)), (0.42, (0.27, -0.24, 0.08)), (0.48, (0.25, -0.27, 0.10)),
             (0.55, (0.19, -0.22, 0.16)), (0.64, (0.09, 0.00, 0.22)), (0.73, (0.08, 0.12, 0.26)),
             (0.83, (0.10, 0.22, 0.25))]
# where the left elbow aims: high and out through the pull, in under him on the way forward
SWIM_ELBOW = [(0.00, (0.55, 0.10, 0.30)), (0.22, (0.45, 0.05, -0.10)), (0.36, (0.40, -0.05, -0.30)),
              (0.48, (0.40, -0.10, -0.10)), (0.60, (0.25, -0.05, 0.40)), (0.74, (0.45, 0.10, 0.30))]
# the left ankle from the middle of the hips (x out, u toward the head, f toward the bed): the legs
# stay long through the pull and draw up only once the hands are back under him
SWIM_FOOT = [(0.00, (0.06, -0.30, 0.00)), (0.52, (0.06, -0.30, 0.00)), (0.62, (0.09, -0.22, -0.06)),
             (0.70, (0.14, -0.14, -0.11)), (0.78, (0.26, -0.18, -0.04)), (0.87, (0.10, -0.29, 0.00)),
             (0.95, (0.065, -0.30, 0.00))]
# the left foot's turn: held 45 degrees off the line of the shin all round the stroke, as the
# backstroke's (the user, 2026-12-12: "match the forward stroke's feet too"; solved row by row,
# see BACK_FOOT_TURN); turned out only a little; the kick reaching 0.26 m out ("match the forward
# stroke's kick too")
SWIM_FOOT_TURN = {
    "point": [(0.0000, 14.8), (0.0556, 14.3), (0.1111, 13.2), (0.1667, 11.5), (0.2222, 9.8),
              (0.2778, 8.3), (0.3333, 7.4), (0.3889, 7.8), (0.4444, 9.6), (0.5000, 12.9),
              (0.5556, 24.7), (0.6111, 49.4), (0.6667, 70.7), (0.7222, 64.6), (0.7778, 30.5),
              (0.8333, 23.6), (0.8889, 13.0), (0.9444, 14.3)],
    "out": [(0.00, 4.0), (0.56, 6.0), (0.66, 16.0), (0.76, 18.0), (0.86, 6.0)],
}
# where the left knee aims: at the bed, and out as the heels come up
SWIM_KNEE = [(0.00, (0.10, -0.15, 0.50)), (0.56, (0.10, -0.15, 0.50)), (0.68, (0.35, -0.10, 0.45)),
             (0.80, (0.30, -0.15, 0.45)), (0.90, (0.10, -0.15, 0.50))]


def loop_curve(points, s):
    """A smooth closed curve through (share, value) points round a loop of 1: at each point
    it runs at the slope of its two neighbours, and the last runs on into the first. Values
    may be numbers or tuples (each part its own curve)."""
    n = len(points)
    s = s % 1.0
    for i in range(n):
        s0, v0 = points[i]
        s1, v1 = points[(i + 1) % n]
        s1 = s1 if i + 1 < n else s1 + 1.0
        if s0 <= s < s1 or (i == n - 1 and s >= s0):
            break
    else:
        i = n - 1
    sp, vp = points[(i - 1) % n]
    sp = sp if i > 0 else sp - 1.0
    s2, v2 = points[(i + 2) % n]
    s2 = s2 + (1.0 if i + 2 >= n else 0.0)
    s0, v0 = points[i]
    s1, v1 = points[(i + 1) % n]
    s1 = s1 if i + 1 < n else s1 + 1.0
    span = s1 - s0
    u = ((s - s0) % 1.0) / span if span > 0 else 0.0

    def one(a, b, c, d):
        m0 = (c - a) / (s1 - sp) * span
        m1 = (d - b) / (s2 - s0) * span
        return hermite(b, m0, c, m1, u)

    if isinstance(v0, tuple):
        return tuple(one(vp[k], v0[k], v1[k], v2[k]) for k in range(len(v0)))
    return one(vp, v0, v1, v2)


def body_turn(lean, roll=0.0):
    """The trunk's turn: lean forward `lean` degrees, rolled `roll` to his right."""
    return ry(roll) @ rx(lean)


def in_body(turn, side_sign, point):
    """A point given in the body's own frame for the left side (x out, u toward the head, f
    toward the belly) as a vector in the world, for the side `side_sign` (1 left, -1 right)."""
    x, u, f = point
    return turn @ Vector((side_sign * x, -f, u))


def key_swim_frame(rig, rest, frame, trunk, hands, elbows, feet, foot_turns, knees, chest=0.0, nod=0.0, look=0.0,
                   wrists=None):
    """Key one frame of a swimming or treading pose. `trunk` is (lean, roll, sink, aft);
    `hands`, `elbows`, `feet`, `knees` each side's point in the body's frame (by side, the
    left's numbers mirrored for the right by in_body), `foot_turns` each side's (point, out)."""
    lean, roll, sink, aft = trunk
    turn = body_turn(lean, roll)
    if frame == 0:
        for side in ("L", "R"):
            rig.key_prop("upper_arm_parent." + side, "IK_FK", 0.0)
            rig.key_prop("upper_arm_parent." + side, "pole_vector", True)
            rig.key_prop("upper_arm_parent." + side, "pole_parent", 0)
    rig.key_loc("torso", frame, (0.0, aft, sink))
    rig.key_rot("torso", frame, turn)
    rig.key_rot("hips", frame, IDENT)
    rig.key_rot("chest", frame, rx(chest))
    rig.key_rot("head", frame, rz(look) @ rx(nod))
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()
    shoulders = (rig.world("DEF-upper_arm.L") + rig.world("DEF-upper_arm.R")) * 0.5
    hips = (rig.world("DEF-thigh.L") + rig.world("DEF-thigh.R")) * 0.5
    for side, sign in (("L", 1.0), ("R", -1.0)):
        rig.key_at("hand_ik." + side, frame, shoulders + in_body(turn, sign, hands[side]))
        rig.key_at("upper_arm_ik_target." + side, frame, shoulders + in_body(turn, sign, elbows[side]))
        rig.key_at("foot_ik." + side, frame, hips + in_body(turn, sign, feet[side]))
        point, out = foot_turns[side]
        foot = turn @ rz(sign * out) @ rx(point)
        rig.key_rot("foot_ik." + side, frame, foot)
        key_toes(rig, side, frame, foot, foot, at_crease=True)
        rig.key_at("thigh_ik_target." + side, frame, hips + in_body(turn, sign, knees[side]))
    # the hands: each turned as its forearm has been from rest, read back once the arms are placed
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()
    for side, sign in (("L", 1.0), ("R", -1.0)):
        now = (rig.world("DEF-hand." + side) - rig.world("DEF-forearm." + side)).normalized()
        flex = wrists[side] if wrists else 0.0
        rig.key_rot("hand_ik." + side, frame, rest.forearm[side].rotation_difference(now).to_matrix() @ ry(sign * flex))


# Treading water: the trunk nearly upright and raised so the head and neck are out
TREAD_LEAN = 8.0              # degrees forward
TREAD_SINK = 0.05             # metres the trunk is raised from the stand
TREAD_BOB = 0.008             # and rises and falls this much with each leg's push
TREAD_HAND = (0.25, -0.07, 0.17)   # the left hand from the middle of the shoulders: before the chest, under the surface
TREAD_SCULL = 0.07            # metres it sweeps out and in either side of that
TREAD_HAND_LAG = 0.07         # share of a sweep the right hand is behind the left
TREAD_FOOT = (0.14, -0.18, -0.08)   # the left ankle from the middle of the hips: the knees bent, the shins under them
TREAD_CIRCLE = 0.05           # the radius each foot goes round
TREAD_FOOT_POINT = 40.0       # its toes down this far, give or take
TREAD_FOOT_OUT = 25.0         # and turned out


def key_swim(rig, rest, frame, t):
    trunk = {k: loop_curve(v, t) for k, v in SWIM_TRUNK.items()}
    sides = {"L": t, "R": t - SWIM_LAG}
    key_swim_frame(
        rig, rest, frame,
        (trunk["lean"], 0.0, SWIM_SINK + trunk["sink"], 0.0),
        {k: loop_curve(SWIM_HAND, ph) for k, ph in sides.items()},
        {k: loop_curve(SWIM_ELBOW, ph) for k, ph in sides.items()},
        {k: loop_curve(SWIM_FOOT, ph) for k, ph in sides.items()},
        {k: (loop_curve(SWIM_FOOT_TURN["point"], ph), loop_curve(SWIM_FOOT_TURN["out"], ph)) for k, ph in sides.items()},
        {k: loop_curve(SWIM_KNEE, ph) for k, ph in sides.items()},
        chest=trunk["chest"], nod=trunk["nod"])


def tread_pose(t):
    """Treading water at share t of its loop, as key_swim_frame's arguments: upright, the
    head out, each leg circling under its knee half a loop after the other (an eggbeater), and
    the hands sculling out and in before the chest, the right a little behind the left and
    sweeping less far. The body bobs with each leg's push."""
    turn = 2.0 * math.pi * t
    trunk = (TREAD_LEAN + 1.5 * math.sin(turn), 0.0, TREAD_SINK + TREAD_BOB * math.cos(2.0 * turn), 0.0)
    hands, elbows, feet, turns, knees = {}, {}, {}, {}, {}
    for side, lag, reach in (("L", 0.0, 1.0), ("R", TREAD_HAND_LAG, 0.8)):
        scull = 2.0 * math.pi * (2.0 * t - lag)       # two sweeps out and in a loop
        hands[side] = (TREAD_HAND[0] + reach * TREAD_SCULL * math.sin(scull), TREAD_HAND[1],
                       TREAD_HAND[2] + 0.02 * math.cos(scull))
        elbows[side] = (0.50, -0.05, -0.15)
    for side, start, sign in (("L", 0.0, 1.0), ("R", 0.5, -1.0)):
        circle = 2.0 * math.pi * (t + start)
        # each foot goes round under its knee, inward at the front (the left one way and the
        # right the other, as an eggbeater's do); higher as it comes forward
        feet[side] = (TREAD_FOOT[0] + TREAD_CIRCLE * math.sin(circle), TREAD_FOOT[1] + 0.02 * math.cos(circle),
                      TREAD_FOOT[2] + TREAD_CIRCLE * math.cos(circle))
        turns[side] = (TREAD_FOOT_POINT + 10.0 * math.sin(circle), TREAD_FOOT_OUT)
        knees[side] = (0.25, 0.05, 0.50)
    head = (6.0 * math.sin(turn + 1.0), -4.0 + 3.0 * math.sin(2.0 * turn))
    return trunk, hands, elbows, feet, turns, knees, head


def key_tread(rig, rest, frame, t):
    trunk, hands, elbows, feet, turns, knees, (look, nod) = tread_pose(t)
    key_swim_frame(rig, rest, frame, trunk, hands, elbows, feet, turns, knees, nod=nod, look=look)


# The backstroke (the user, 2026-12-11: "Lets give him a backstroke animation also instead of
# the same for both"; 2026-12-12: "lets use a similar stroke to the forward swim"): what he
# swims backing up, an elementary backstroke, the forward stroke turned over. On his back, face
# up, head leading the way he goes (behind where he faces), so the game plays it forward, not
# the stroke reversed. In a cycle: the glide, arms along his sides and legs long; the hands come
# up along his sides to his armpits as the heels drop and the knees part; the arms reach out
# past his shoulders; then the pull, both arms sweeping round nearly straight, wide under the
# surface, down to lie along the thighs, as the legs whip out and back together; the glide
# again. Like the forward stroke the left leads the right a little, in arms and legs, so the two
# are never a mirror, and nothing lifts for a breath. Tables are the left's (x out, u toward the
# head, f toward the belly, here toward the surface).
BACK_FRAMES = 48              # 1.6 s a cycle
BACK_DISTANCE = 2.0           # metres a cycle carries him at the clip's own rate
BACK_LEAN = -82.0             # degrees: lying back
BACK_SINK = 0.25              # how far the trunk is raised from the stand to lie at the surface
BACK_NOD = 12.0               # the chin in a little, looking up past his feet
BACK_TRUNK = {   # easing a little with the stroke, no breath
    "lean": [(0.00, -82.0), (0.45, -80.0), (0.75, -83.0)],
    "nod": [(0.00, 12.0), (0.45, 14.0), (0.75, 11.0)],
    "chest": [(0.00, 0.0), (0.45, 2.0), (0.75, -1.0)],
}
# the left hand: along the thigh, up the side to the armpit, out past the shoulder, swept round
# wide and down to the thigh again
BACK_HAND = [(0.00, (0.25, -0.27, 0.02)), (0.10, (0.24, -0.26, 0.03)), (0.22, (0.26, -0.13, 0.05)),
             (0.34, (0.26, 0.01, 0.05)), (0.44, (0.28, 0.14, 0.03)), (0.52, (0.32, 0.10, 0.00)),
             (0.62, (0.33, -0.05, -0.03)), (0.72, (0.29, -0.20, -0.02)), (0.81, (0.25, -0.27, 0.01))]
# where the left elbow aims: out to the side as the hand comes up, down under him through the pull
BACK_ELBOW = [(0.00, (0.50, -0.10, 0.00)), (0.22, (0.50, -0.10, -0.05)), (0.38, (0.50, 0.00, -0.10)),
              (0.52, (0.45, 0.05, -0.20)), (0.66, (0.45, 0.00, -0.20)), (0.82, (0.50, -0.10, 0.00))]
# the left ankle from the middle of the hips: long through the glide, the heels dropped and the
# knees out as the hands come up, whipped out and together with the pull
BACK_FOOT = [(0.00, (0.06, -0.30, 0.00)), (0.26, (0.06, -0.30, 0.00)), (0.38, (0.10, -0.21, -0.08)),
             (0.48, (0.16, -0.15, -0.10)), (0.58, (0.26, -0.17, -0.03)), (0.68, (0.10, -0.29, 0.00)),
             (0.78, (0.065, -0.30, 0.00))]
# the left foot's turn: the toes tilted up, the foot held 45 degrees off the line of the shin
# all round the stroke (the user, 2026-12-12: "tilt the toes up more on the backwards-stroke.
# have them at a 45 degree angle from the shin"; measured as the shin against the line from
# the ankle to the toe tip, 0 pointed straight on, and solved row by row since the shin turns
# with the kick); turned out only a little ("reduce the angle the feet are at"); the kick
# reaches 0.26 m out ("kick out a little further"; it was 0.21)
BACK_FOOT_TURN = {
    "point": [(0.0000, 14.8), (0.0417, 13.9), (0.0833, 11.8), (0.1250, 9.3), (0.1667, 7.9),
              (0.2083, 8.8), (0.2500, 13.0), (0.2917, 23.9), (0.3333, 41.8), (0.3750, 56.5),
              (0.4167, 63.3), (0.4583, 66.3), (0.5000, 61.9), (0.5417, 49.5), (0.5833, 37.2),
              (0.6250, 29.2), (0.6667, 19.1), (0.7083, 11.9), (0.7500, 13.0), (0.7917, 14.1),
              (0.8333, 14.1), (0.8750, 14.2), (0.9167, 14.4), (0.9583, 14.7)],
    "out": [(0.00, 4.0), (0.30, 6.0), (0.42, 16.0), (0.52, 18.0), (0.66, 6.0)],
}
# where the left knee aims: up (the belly's side), and out as the heels drop
BACK_KNEE = [(0.00, (0.10, -0.15, 0.50)), (0.30, (0.10, -0.15, 0.50)), (0.42, (0.35, -0.10, 0.40)),
             (0.54, (0.30, -0.15, 0.40)), (0.66, (0.10, -0.15, 0.50))]


def key_back(rig, rest, frame, t):
    trunk = {k: loop_curve(v, t) for k, v in BACK_TRUNK.items()}
    sides = {"L": t, "R": t - SWIM_LAG}
    key_swim_frame(
        rig, rest, frame,
        (trunk["lean"], 0.0, BACK_SINK, 0.0),
        {k: loop_curve(BACK_HAND, ph) for k, ph in sides.items()},
        {k: loop_curve(BACK_ELBOW, ph) for k, ph in sides.items()},
        {k: loop_curve(BACK_FOOT, ph) for k, ph in sides.items()},
        {k: (loop_curve(BACK_FOOT_TURN["point"], ph), loop_curve(BACK_FOOT_TURN["out"], ph)) for k, ph in sides.items()},
        {k: loop_curve(BACK_KNEE, ph) for k, ph in sides.items()},
        chest=trunk["chest"], nod=trunk["nod"])


# ---- sitting down, sitting and getting up ----------------------------------------------------
# The user, 2026-12-10: "Go ahead with sit and stand"; on the third seat: "Lets have one leg
# bent and one leg extented. bet leg has a hand on the knee other hand is on the ground", "left
# knee up, leaning on the hand". Three clips:
#   - `sit_down` begins in the stand's first pose and ends exactly in the seat's first: he
#     reaches back with his hips and lowers himself, the right hand reaching back for the
#     ground as he lands; then the feet slide out in front, the right further, and he leans
#     back onto the hand;
#   - `sit_idle` is the seat: one breath a loop, the stand's length;
#   - `stand_up` begins exactly in the seat's first pose and ends in the stand's first. It is
#     not the way down run backward: he leans in, pushes off the ground with the right hand
#     and on the left knee, the feet come in under him, and he pushes up out of the squat.
# The seat: the left knee up with the forearm across it and the hand on the knee, the right
# leg out in front with the knee a little bent and fallen outward, the foot upright on its heel,
# its sole square to the ground (the user, 2026-12-10), the right arm straight down
# behind him to the ground, the trunk leaning back and to the right onto it. The planted hand
# is held where it is put by the rig's arm IK (`key_planted_hand`), so it stays put on the
# ground as he breathes and looks round; the arm numbers put it there to start with.
# Sitting down and getting up are timed in beats: every table below that counts frames of
# them counts beats, and the clip plays its beats over more frames than it has beats, so the
# body moves smoothly from frame to frame (the user, 2026-12-11: "The joints and motion need to
# be smoothed out"; played a beat a frame, he got up in 0.6 s and the head moved 10 cm a frame).
# Getting up is unhurried on purpose (the user, 2026-12-11: "it doesnt need to be quick. i like
# the speed").
SIT_DOWN_BEATS = 26
STAND_UP_BEATS = 18
SIT_DOWN_FRAMES = 39          # 1.3 s: a beat and a half a frame
STAND_UP_FRAMES = 36          # 1.2 s: two frames a beat
SIT_BEFORE = 4                # beats of the pose before a clip the arms' following is run in from
SIT_LOOSE = 6                 # beats at the end of a clip over which the following is let go
SIT_DOWN_SEATED = 15          # the beat of sitting down at which the seat is on the ground
STAND_UP_SEATED = 4           # and the beat of getting up to which it still is
SEAT_AFT = 0.28               # metres the hips sit behind where they stand
SEAT_SINK = -0.340            # and under: a first height for the hips; the ground decides it
SEAT_SHIFT = -0.025           # the trunk to his right, over the hand
SEAT_ROLL = -10.0             # and leaning that way
SEAT_LEAN = -8.0              # degrees the trunk leans (back, onto the hand)
SEAT_CHEST = 4.0              # and the back rounds
SEAT_NOD = 8.0                # the head brought forward, the eyes ahead
SEAT_LOOK = 4.0
SEAT_SKIN = ("DEF-spine", "DEF-pelvis", "DEF-thigh")     # what he sits on
# Of the rig's turn of the top of each thigh's skin, what getting up keeps (`key_thigh_skin`),
# by beat. Seated it reads some 55 degrees on the left and 99 on the right, and the seat
# keeps all of it; as the right leg comes in under him it passes 180 and the skin would flip,
# so for those beats half of it is kept.
STAND_UP_KEEP = [(0, 1.0), (3, 1.0), (5, 0.5), (12, 0.5), (16, 1.0)]
SEAT_AIMS = {"L": (1.5, 5.0, 14.0), "R": (6.0, 5.0, 2.0)}    # where each knee points: the left up, the right out a little
# Metres ahead of where each foot stood (the right leg out nearly straight, at 0.97 of its
# length), how far each turns out, and the toes' pitch over the ground (0 lies them flat). The
# right foot stands upright on the back of its heel, the sole square to the ground and the toes
# in line with it (the user, 2026-12-10: "the sole of the right foot to be perpendicular to the
# ground").
SEAT_FEET = {
    "L": {"across": 0.0, "fwd": 0.030, "lift": 0.0, "out": 4.0, "pitch": 0.0, "toes": 0.0},
    "R": {"across": 0.0, "fwd": 0.085, "lift": 0.0, "out": 25.0, "pitch": -90.0, "toes": -90.0},
}
SEAT_ARMS = {      # the left hand on its knee, the right straight down behind him to the ground
    "L": {"arm_down": 36.0, "arm_in": 0.0, "swing": -25.0, "elbow": 40.0, "wrist": 10.0, "arm_turn": 40.0},
    "R": {"arm_down": 52.0, "arm_in": -4.0, "swing": 42.0, "elbow": 16.0, "wrist": -30.0, "arm_turn": 20.0},
}
PLANTED = "R"                 # the hand on the ground
# how much the hand on the ground is held there (`key_planted_hand`), by beat: it takes the
# ground as he lands, and lets go as he pushes himself up
SIT_DOWN_HAND = [(11, 0.0), (17, 1.0)]
STAND_UP_HAND = [(0, 1.0), (3, 1.0), (7, 0.0)]
# and how far above its spot it is held (metres): caught a few centimetres up and lowered
# onto the ground as he lands and rocks back; lifted off it before it lets go
SIT_DOWN_LIFT = [(10, 0.07), (17, 0.0)]
STAND_UP_LIFT = [(3, 0.0), (6, 0.05)]
ARM_PARTS = ("arm_down", "arm_in", "swing", "elbow", "wrist", "arm_turn")
OPTIONAL_PARTS = ("bank",)    # parts a pose may leave out, being 0 there

# Sitting down: the share of the way from the stand to the seat each part has gone, by beat
# (a part not named goes as its group, or as "rest"), and what is put on top on the way (0 at
# both ends). The hips reach back first and are down at beat 15; the trunk, the knees and
# each arm settle after, none on the same beat as another; the feet slide out only once the
# seat is down, the right one a little after the left and further.
SIT_DOWN_GO = {
    "rest": [(0, 0.0), (26, 1.0)],
    "aft": [(0, 0.0), (5, 0.30), (10, 0.80), (14, 1.0)],
    "sink": [(0, 0.0), (5, 0.14), (10, 0.62), (13, 0.93), (15, 1.0)],
    "shift": [(0, 0.0), (15, 1.0)],
    "roll": [(0, 0.0), (8, 0.3), (17, 1.0)],
    "lean": [(0, 0.0), (13, 1.0)],
    "chest": [(0, 0.0), (16, 0.7), (24, 1.0)],
    "nod": [(0, 0.0), (17, 0.7), (25, 1.0)],
    "aim L": [(0, 0.0), (6, 0.45), (15, 0.9), (24, 1.0)],
    "aim R": [(0, 0.0), (7, 0.35), (15, 0.75), (26, 1.0)],
    "foot R": [(7, 0.0), (15, 1.0)],
    "fwd L": [(15, 0.0), (23, 1.0)],
    "fwd R": [(16, 0.0), (25, 1.0)],
    "arm L": [(0, 0.0), (6, 0.5), (13, 0.95), (18, 1.0)],
    "arm R": [(0, 0.0), (6, 0.3), (12, 0.85), (15, 1.0)],
}
SIT_DOWN_ADD = {
    # he leans in over his feet as the hips go back; as he lands he rocks back onto the hand
    # past the seat's lean, and comes up to it, quickly at first, so the turn at the bottom
    # of the rock is short (played slower, a long one held the planted arm still)
    "lean": [(0, 0.0), (6, 20.0), (10, 13.0), (15, 2.0), (18.5, -6.0), (22, -1.0), (26, 0.0)],
    "chest": [(0, 0.0), (8, 4.0), (15, 6.0), (20, -4.0), (26, 0.0)],
    # the head stays up while the trunk leans in, and dips a moment after he lands
    "nod": [(0, 0.0), (7, -14.0), (13, -8.0), (18, 9.0), (26, 0.0)],
    # the left arm reaches forward for balance and comes down onto its knee after he lands,
    # a little past and back; the right reaches back and down for the ground as he lowers
    # himself, out from the body first
    ("L", "swing"): [(0, 0.0), (5, -20.0), (10, -30.0), (15, -6.0), (19, 10.0), (26, 0.0)],
    ("L", "elbow"): [(0, 0.0), (15, 0.0), (19, -12.0), (26, 0.0)],
    # the left arm rises and falls a little of its own as it swings, turning when the swing
    # does not, so the upper arm never stops with both (beats 10 and 19)
    ("L", "arm_down"): [(0, 0.0), (6, -11.0), (14, -2.0), (17, -5.0), (22, 0.0), (26, 0.0)],
    ("R", "arm_in"): [(0, 0.0), (5, -10.0), (10, -8.0), (15, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (5, -14.0), (10, -20.0), (14, -14.0), (18, 0.0)],
    ("R", "elbow"): [(0, 0.0), (5, 18.0), (10, 14.0), (15, 0.0)],
}
# Getting up, from the seat to the stand: he leans in, pushes off the ground with the right
# hand and on the left knee, the feet come in under him, the hips come forward over them into
# a squat, and the legs push him up; the arms come down last, the right swinging past.
STAND_UP_GO = {
    "rest": [(0, 0.0), (18, 1.0)],
    "aft": [(0, 0.0), (4, 0.04), (6, 0.25), (8, 0.46), (11, 0.80), (16, 0.97), (18, 1.0)],
    "sink": [(0, 0.0), (4, 0.0), (6, 0.18), (8, 0.45), (11, 0.78), (16, 0.93), (18, 1.0)],
    "shift": [(0, 0.0), (6, 0.6), (12, 1.0)],
    "roll": [(0, 0.0), (5, 0.5), (13, 1.0)],
    "lean": [(0, 0.0), (8, 0.3), (16, 1.0)],
    "chest": [(0, 0.0), (10, 0.4), (17, 1.0)],
    "nod": [(0, 0.0), (11, 0.4), (18, 1.0)],
    "aim L": [(0, 0.0), (6, 0.3), (11, 0.8), (15, 1.0)],
    "aim R": [(0, 0.0), (5, 0.3), (10, 0.85), (14, 1.0)],
    "foot R": [(1, 0.0), (6, 1.0)],
    # the feet come in under him before the hips leave the ground
    "fwd L": [(0, 0.0), (4, 1.0)],
    "fwd R": [(0, 0.0), (5, 1.0)],
    "arm L": [(0, 0.0), (8, 0.15), (13, 0.8), (15, 1.0)],
    "arm R": [(0, 0.0), (5, 0.15), (11, 0.75), (14, 1.0)],
}
STAND_UP_ADD = {
    # he leans in over his knees, furthest as the hips leave the ground, and straightens as
    # the legs push
    "lean": [(0, 0.0), (3, 8.0), (5, 26.0), (8, 34.0), (12, 12.0), (18, 0.0)],
    "chest": [(0, 0.0), (6, 5.0), (12, 2.0), (18, 0.0)],
    "nod": [(0, 0.0), (4, -12.0), (7, -20.0), (13, -4.0), (18, 0.0)],
    # the left hand pushes on its knee, elbow out; the right, let go of the ground, swings
    # forward a little past where it hangs and settles
    ("L", "swing"): [(0, 0.0), (5, 9.0), (10, -26.0), (13, -8.0), (15, 7.0), (18, 0.0)],
    ("L", "elbow"): [(0, 0.0), (5, 36.0), (10, 12.0), (14, 0.0)],
    ("L", "arm_down"): [(0, 0.0), (7, -16.0), (13, -4.0), (18, 0.0)],
    ("R", "swing"): [(0, 0.0), (5, 6.0), (9, -18.0), (12, -14.0), (15, 6.0), (18, 0.0)],
    ("R", "elbow"): [(0, 0.0), (6, 10.0), (11, 16.0), (15, 2.0), (18, 0.0)],
    # (rising on through beat 12, where the swing turns: it used to cancel the stand's own fall)
    ("R", "arm_down"): [(0, 0.0), (5, -8.0), (8, -16.0), (13, -1.0), (18, 0.0)],
    ("R", "arm_in"): [(0, 0.0), (5, -12.0), (10, -16.0), (14, -4.0), (18, 0.0)],
}


def along(rows, s):
    """A smooth curve through (frame, value) rows at frame s, held before the first row and
    after the last."""
    return spline(rows, 0.0, 0.0, min(max(s, rows[0][0]), rows[-1][0]))


def aimed(pose, aim):
    """A standing pose made ready to mix with one that sits or lies: `aft` and each knee's
    aim written in (the stand's knees aim at `aim`)."""
    pose = dict(pose, aft=pose.get("aft", 0.0))
    for side in ("L", "R"):
        pose[side] = dict(pose[side], aim_x=aim[0], aim_y=aim[1], aim_z=aim[2],
                          arm_turn=pose[side].get("arm_turn", 10.0))
    return pose


def seat_pose(t):
    """The seat at share t of its loop: one breath, the head wandering as it does standing.
    The hips and the feet do not move: they are on the ground."""
    turn = 2.0 * math.pi * t
    breath = math.sin(turn)
    after = math.sin(turn - 0.5)
    look = math.sin(turn + 4.0) + 0.3 * math.sin(2.0 * turn + 1.0)
    pose = {
        "shift": SEAT_SHIFT, "aft": SEAT_AFT, "sink": SEAT_SINK, "roll": SEAT_ROLL,
        "lean": SEAT_LEAN, "hips": 0.0, "turn": 0.0, "twist": 0.0,
        "chest": SEAT_CHEST - IDLE_CHEST * breath,
        "look": SEAT_LOOK + IDLE_LOOK * look / 1.3,
        "nod": SEAT_NOD + 1.0 * after,
    }
    for side in ("L", "R"):
        aim = SEAT_AIMS[side]
        arm = SEAT_ARMS[side]
        pose[side] = dict(arm, track=IDLE_TRACK, **SEAT_FEET[side],
                          aim_x=aim[0], aim_y=aim[1], aim_z=aim[2])
        # the forearms ride the breath a hair, each a little after the chest
        pose[side]["elbow"] = arm["elbow"] + 1.2 * after
        pose[side]["swing"] = arm["swing"] + 0.8 * breath
    return pose


def staged(a, b, go, add, s):
    """The pose between a and b at frame s: each part has gone the share of the way its table
    in `go` gives, with what `add` gives for it on top."""
    def share(part):
        return along(go.get(part, go["rest"]), s)

    def extra(part):
        return along(add[part], s) if part in add else 0.0

    pose = {}
    for key, value in a.items():
        if not isinstance(value, dict):
            pose[key] = lerp(value, b[key], share(key)) + extra(key)
            continue
        pose[key] = {}
        # a foot's `bank` is given only by a pose that rolls the foot: 0 in one that does not
        parts = list(value) + [part for part in OPTIONAL_PARTS if part in b[key] and part not in value]
        for part in parts:
            v = value.get(part, 0.0) if part in OPTIONAL_PARTS else value[part]
            w = b[key].get(part, 0.0) if part in OPTIONAL_PARTS else b[key][part]
            group = "aim" if part.startswith("aim_") else "arm" if part in ARM_PARTS else "foot"
            # a part may go on its own table ("fwd L"), ahead of its group's
            own = part + " " + key
            pose[key][part] = lerp(v, w, share(own if own in go else group + " " + key)) + extra((key, part))
    return pose


def sit_down_line(s):
    """Sitting down at frame s, before the ground has had its say; before 0, the stand."""
    return staged(aimed(stand_pose(0.0), IDLE_KNEE_AIM), seat_pose(0.0), SIT_DOWN_GO, SIT_DOWN_ADD, s)


def stand_up_line(s):
    """Getting up at frame s, before the ground has had its say; before 0, the seat."""
    return staged(seat_pose(0.0), aimed(stand_pose(0.0), IDLE_KNEE_AIM), STAND_UP_GO, STAND_UP_ADD, s)


def ground_feet(rig, rest, frame, pose, sides=("L", "R")):
    """Key each foot of `sides` at the height that puts its lowest point on the ground, the
    foot turned and rolled as `pose` has it. A foot turned or rolled goes up and down in a way
    no table follows; its skin says where the ground is."""
    bpy.context.view_layer.update()
    for side, sign in (("L", 1.0), ("R", -1.0)):
        if side not in sides:
            continue
        f = pose[side]
        low = rest.measure.lowest(("DEF-foot", "DEF-toe"), side) - rest.sole
        rig.key_loc("foot_ik." + side, frame,
                    (sign * (f["track"] - rest.ankle_x) + f["across"], 0.0 - f["fwd"], f["lift"] - low))


def ground_seat(rig, rest, frame, pose, seated):
    """Key the hips at the height that puts the seat's skin on the ground if he is `seated`,
    and never under it. The legs move under him as he sits and the trunk rolls on the seat as
    it leans; the skin says where the ground is. Found by trying heights (the secant rule)
    until the seat is within a tenth of a millimetre: the seat does not follow the hips one for
    one, as the legs, held by their feet, tip the pelvis as it moves."""
    def low_at(sink):
        rig.key_loc("torso", frame, (pose["shift"], pose["aft"], sink))
        bpy.context.view_layer.update()
        return rest.measure.lowest(SEAT_SKIN) - rest.sole

    s0 = pose["sink"]
    bpy.context.view_layer.update()
    f0 = rest.measure.lowest(SEAT_SKIN) - rest.sole
    if (not seated and f0 >= 0.0) or abs(f0) < 0.0001:
        return
    s1 = s0 - f0
    f1 = low_at(s1)
    for _ in range(12):
        if abs(f1) < 0.0001 or f1 == f0:
            break
        s0, f0, s1 = s1, f1, s1 - f1 * (s1 - s0) / (f1 - f0)
        f1 = low_at(s1)


def planted_spot(rig, rest, frame):
    """Where the hand on the ground (PLANTED) is in the seat: the hand's turn and place as the
    seat's arm numbers put it, lowered so its skin is on the ground, and a point for the elbow
    to point at (out from the elbow, away from the line from shoulder to wrist). Found once by
    putting the seat on the rig at `frame`, which the caller then keys over (so it is called
    before the frame's own pose is keyed)."""
    if rest.planted is None:
        counted = dict(rest.thigh_skin)
        key_seated(rig, rest, frame, seat_pose(0.0), True, hold=0.0)
        rest.thigh_skin = counted
        bpy.context.view_layer.update()
        side = PLANTED
        hand = rig.bones["ORG-hand." + side].matrix.copy()
        low = rest.measure.lowest(("DEF-hand",), side) - rest.sole
        hand.translation -= rig.arm.matrix_world.inverted().to_3x3() @ Vector((0.0, 0.0, low))
        shoulder, elbow, wrist = (rig.world(name + side) for name in ("ORG-upper_arm.", "ORG-forearm.", "ORG-hand."))
        out = (elbow - (shoulder + wrist) * 0.5).normalized()
        rest.planted = (hand, elbow + out * 0.25)
    return rest.planted


def key_planted_hand(rig, rest, frame, hold, lift=0.0):
    """Key how much the hand on the ground (PLANTED) is held there: `hold` of 1 is the rig's
    arm IK holding the hand where the seat puts it (`planted_spot`), raised `lift` metres,
    whatever the trunk does; 0 is the arm as its numbers have it; between, the two are mixed
    (the rig's own IK-FK switch). The hand rises off the ground before it lets go and is
    caught in the air and lowered onto its spot, so the mix never drags it through the ground
    or the hip. The IK's hand and elbow are keyed at every frame of a clip that sits, so the
    switch can come and go; every clip keys the switch to the numbers (`key_modes`)."""
    side = PLANTED
    switch = "upper_arm_parent." + side
    rig.key_prop(switch, "IK_FK", 1.0 - hold, frame)
    if hold <= 0.0 and rest.planted is None:
        return
    hand, pole = planted_spot(rig, rest, frame)
    rig.key_prop(switch, "IK_parent", 0, frame)          # the hand stays put in the world
    rig.key_prop(switch, "pole_vector", True, frame)
    rig.key_prop(switch, "pole_parent", 0, frame)
    bpy.context.view_layer.update()
    pb = rig.bones["hand_ik." + side]
    pb.rotation_mode = "QUATERNION"
    raised = hand.copy()
    raised.translation += rig.arm.matrix_world.inverted().to_3x3() @ Vector((0.0, 0.0, lift))
    pb.matrix = raised
    q = pb.rotation_quaternion.copy()
    prev = rig._last.get(pb.name)
    if prev is not None and prev.dot(q) < 0.0:
        q.negate()
        pb.rotation_quaternion = q
    rig._last[pb.name] = q.copy()
    pb.keyframe_insert("location", frame=frame)
    pb.keyframe_insert("rotation_quaternion", frame=frame)
    rig.key_at("upper_arm_ik_target." + side, frame, pole)


def key_seated(rig, rest, frame, pose, seated, keep=1.0, hold=1.0, lift=0.0):
    """Key a pose that sits or is on its way down or up: the feet on the ground, the thighs'
    skin keeping `keep` of the rig's turn (`key_thigh_skin`), the seat on the ground or above
    it, the skin again for the thighs as the seat leaves them, and the hand on the ground held
    there `hold` of the way, `lift` metres up (`key_planted_hand`)."""
    if hold > 0.0:
        planted_spot(rig, rest, frame)
    key_pose(rig, rest, frame, pose)
    ground_feet(rig, rest, frame, pose)
    bpy.context.view_layer.update()
    key_thigh_skin(rig, rest, frame, keep)
    ground_seat(rig, rest, frame, pose, seated)
    bpy.context.view_layer.update()
    key_thigh_skin(rig, rest, frame, keep)
    key_planted_hand(rig, rest, frame, hold, lift)


def beat_frame(beat, beats, frames):
    """The first frame of a clip of `frames` frames, timed in `beats` beats, at or after `beat`."""
    return math.ceil(beat * frames / beats - 1e-9)


def key_sit_down(rig, rest, frame, t):
    s = t * SIT_DOWN_BEATS
    pose = following(sit_down_line, -SIT_BEFORE, s, smooth((SIT_DOWN_BEATS - s) / SIT_LOOSE))
    key_seated(rig, rest, frame, pose, s >= SIT_DOWN_SEATED, hold=along(SIT_DOWN_HAND, s), lift=along(SIT_DOWN_LIFT, s))


def key_sit_idle(rig, rest, frame, t):
    key_seated(rig, rest, frame, seat_pose(t), True)


def key_stand_up(rig, rest, frame, t):
    s = t * STAND_UP_BEATS
    pose = following(stand_up_line, -SIT_BEFORE, s, smooth((STAND_UP_BEATS - s) / SIT_LOOSE))
    key_seated(rig, rest, frame, pose, s <= STAND_UP_SEATED, along(STAND_UP_KEEP, s), along(STAND_UP_HAND, s),
               along(STAND_UP_LIFT, s))


# ---- seated fidgets ----------------------------------------------------------------------------
# The user, 2026-12-10, on the first seat ("very still: only the breath moves"): seated he
# does now and then what the stand does, each one loop of the seat and the seat exactly for
# its first and last LOOK_EDGE frames, so the game plays one as the loop comes round with
# nothing to blend (as it plays the stand's looks). Each its own kind of thing, not a mirror
# of the other: a long look over his right shoulder, and a look up and to his left, as at the
# sky. (A stretch, both arms up over his head, was taken out by the user, 2026-12-10.) A table
# is (frame, degrees or metres added to the seat); one not given adds nothing; `hand` is how
# much the hand on the ground is held there (`key_planted_hand`), 1 where it is not given,
# and `lift` how far above its spot, 0 where it is not given.
SEAT_LOOK_CHEST = 0.18        # of the head's turn the chest takes, seated (0.30 standing): the arms rest on the knees
SIT_LOOK_ROUND = {
    "head": [(8, 0.0), (26, -34.0), (44, -38.0), (58, -37.0), (72, 1.0), (76, 0.0)],
    "nod": [(9, 0.0), (28, -4.0), (56, -3.0), (74, 0.0)],
    "tilt": [(10, 0.0), (28, -2.5), (56, -2.0), (75, 0.0)],
}
SIT_LOOK_UP = {
    "head": [(10, 0.0), (30, 14.0), (48, 20.0), (62, 18.0), (78, 0.0)],
    "nod": [(8, 0.0), (26, -15.0), (40, -19.0), (60, -17.0), (80, 1.0), (84, 0.0)],
    "tilt": [(10, 0.0), (32, 5.0), (60, 4.0), (82, 0.0)],
    "lean": [(9, 0.0), (30, -5.0), (60, -4.0), (82, 0.0)],
    # the left hand lifts a hair off its knee as he leans back in, so it does not sink into it
    ("L", "arm_down"): [(60, 0.0), (74, -2.5), (86, 0.0)],
}


def seat_fidget_pose(t, fidget):
    """The seat at share t of its loop with `fidget`'s tables added: a look turns the head
    (`head`, degrees to his left) with the chest following late and softly; the rest add to
    the seat's own numbers. The keyer puts the seat on the ground whatever the trunk's lean."""
    frame = t * IDLE_FRAMES
    pose = seat_pose(t)
    pose["L"], pose["R"] = dict(pose["L"]), dict(pose["R"])
    if "head" in fidget:
        def head(f):
            return keyed(fidget["head"], f)
        pose["look"] += head(frame)
        pose["twist"] += SEAT_LOOK_CHEST * trailing(head, frame, LOOK_CHEST_LATE, LOOK_CHEST_OVER)
    for part, rows in fidget.items():
        if part in ("head", "hand", "lift"):
            continue
        if isinstance(part, tuple):
            pose[part[0]][part[1]] += keyed(rows, frame)
        else:
            pose[part] = pose.get(part, 0.0) + keyed(rows, frame)
    return pose


def key_seat_fidget(fidget):
    """The keyer of a seated fidget."""

    def key(rig, rest, frame, t):
        f = t * IDLE_FRAMES
        key_seated(rig, rest, frame, seat_fidget_pose(t, fidget), True,
                   hold=keyed(fidget["hand"], f) if "hand" in fidget else 1.0,
                   lift=keyed(fidget["lift"], f) if "lift" in fidget else 0.0)

    return key


# ---- dying -----------------------------------------------------------------------------------
# The user, 2026-12-10: "then death". A dead Gnome used to stand there breathing (on other
# players' screens it was tipped over stiff, still breathing). `death` is one clip, played
# once and held on its last pose: his knees give and he drops onto his seat, falls onto his
# back, the head following the trunk down, and his legs slide out; the left arm falls wide,
# the right across his belly, the head rolls to his left. He ends lying behind where he
# stood. From the frame the seat lands the trunk lies as the ground lets it: its height is
# measured on the body's skin, frame by frame, so nothing of it is in the ground or over it.
DEATH_FRAMES = 36
DEATH_SEAT = 11               # the frame the seat lands
DEATH_FALLS_TO = 21           # the frame the back is down: to here he is falling, after it settling
LIE_AFT = 0.31                # metres the hips lie behind where they stood
LIE_SINK = -0.320             # a first height for the hips, lying; the ground decides it
LIE = {"shift": 0.02, "roll": 5.0, "lean": -80.0, "hips": 0.0, "turn": 6.0, "twist": -5.0,
       "chest": 4.0, "look": 40.0, "nod": 8.0, "tilt": 5.0}
LIE_FEET = {      # the left leg slid out long, the right knee still bent and fallen outward
    "L": {"track": 0.110, "fwd": 0.113, "out": 38.0, "pitch": -62.0, "aim": (4.0, 0.0, 10.0)},
    "R": {"track": 0.105, "fwd": 0.04, "out": 58.0, "pitch": -35.0, "aim": (9.0, 0.0, 6.0)},
}
LIE_ARMS = {      # the left arm wide on the ground, the right across the belly
    "L": {"arm_down": -26.0, "arm_in": 0.0, "swing": 30.0, "elbow": 22.0, "wrist": -8.0, "arm_turn": 10.0},
    "R": {"arm_down": 26.0, "arm_in": 0.0, "swing": -26.0, "elbow": 78.0, "wrist": 12.0, "arm_turn": 75.0},
}
DEATH_GO = {
    "rest": [(0, 0.0), (36, 1.0)],
    "aft": [(0, 0.0), (4, 0.25), (8, 0.80), (11, 1.0)],
    "sink": [(0, 0.0), (3, 0.06), (7, 0.50), (11, 1.0)],
    "shift": [(0, 0.0), (20, 1.0)],
    "roll": [(10, 0.0), (22, 1.0)],
    "lean": [(0, 0.0), (5, 0.04), (11, 0.30), (17, 0.75), (21, 1.0)],
    "turn": [(8, 0.0), (24, 1.0)],
    "twist": [(10, 0.0), (26, 1.0)],
    "chest": [(0, 0.0), (21, 0.6), (28, 1.0)],
    "look": [(18, 0.0), (26, 0.5), (34, 1.0)],
    "nod": [(0, 0.0), (24, 0.6), (32, 1.0)],
    "tilt": [(20, 0.0), (33, 1.0)],
    "foot L": [(9, 0.0), (15, 0.5), (24, 1.0)],
    "foot R": [(12, 0.0), (20, 0.6), (30, 1.0)],
    "aim L": [(0, 0.0), (6, 0.30), (11, 0.60), (20, 0.90), (27, 1.0)],
    "aim R": [(0, 0.0), (6, 0.25), (12, 0.50), (22, 0.80), (34, 1.0)],
    "arm L": [(0, 0.0), (8, 0.10), (18, 0.55), (25, 1.0)],
    "arm R": [(0, 0.0), (10, 0.10), (21, 0.60), (29, 1.0)],
}
DEATH_ADD = {
    # the blow throws the chest and the head back; the head then hangs behind the trunk as
    # it falls, chin to the chest, and goes down after the back does
    "chest": [(0, 0.0), (3, -10.0), (9, 2.0), (18, 10.0), (23, 0.0)],
    "nod": [(0, 0.0), (3, -12.0), (8, 4.0), (16, 24.0), (21, 12.0), (25, 0.0)],
    # the arms are left in the air as the trunk goes back, and fall after it, each its own way
    ("L", "swing"): [(0, 0.0), (4, 8.0), (11, -40.0), (18, -75.0), (22, -40.0), (25, 0.0)],
    ("R", "swing"): [(0, 0.0), (4, -6.0), (13, -34.0), (20, -60.0), (25, -25.0), (29, 0.0)],
    ("L", "arm_down"): [(0, 0.0), (6, -14.0), (14, -6.0), (25, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (5, -22.0), (12, -26.0), (21, -8.0), (29, 0.0)],
    ("L", "elbow"): [(0, 0.0), (6, 20.0), (16, 5.0), (25, 0.0)],
    ("R", "elbow"): [(0, 0.0), (12, -30.0), (20, -45.0), (26, -15.0), (30, 0.0)],
}


def lie_pose():
    """Lying dead, in key_pose's numbers: on his back, each foot's toes up and fallen
    outward. A foot's `fwd` is how far its heel has slid out from where it stood."""
    pose = dict(LIE, aft=LIE_AFT, sink=LIE_SINK)
    for side in ("L", "R"):
        foot = LIE_FEET[side]
        aim = foot["aim"]
        pose[side] = dict(LIE_ARMS[side], track=foot["track"], across=0.0, fwd=foot["fwd"], lift=0.0,
                          out=foot["out"], pitch=foot["pitch"], toes=0.0,
                          aim_x=aim[0], aim_y=aim[1], aim_z=aim[2])
    return pose


def on_heels(pose):
    """`pose` with each foot standing on its heel's back corner, however far its toes are
    up and turned out: the corner is on the ground where the foot's `fwd` and `across` put
    it, and the ankle goes where that leaves it."""
    for side, sign in (("L", 1.0), ("R", -1.0)):
        foot = pose[side]
        moved = rz(sign * foot["out"]) @ rx(foot["pitch"]) @ HEEL - rz(sign * IDLE_TOES_OUT) @ HEEL
        pose[side] = dict(foot, across=foot["across"] + moved.x, fwd=foot["fwd"] - moved.y,
                          lift=foot["lift"] + moved.z)
    return pose


def death_line(s):
    """Dying at frame s, before the ground has had its say; before 0, the stand."""
    stand = aimed(stand_pose(0.0), IDLE_KNEE_AIM)
    stand["tilt"] = 0.0
    return on_heels(staged(stand, lie_pose(), DEATH_GO, DEATH_ADD, s))


def key_death(rig, rest, frame, t):
    s = t * DEATH_FRAMES
    pose = following(death_line, -SIT_BEFORE, s, smooth((DEATH_FRAMES - s) / SIT_LOOSE))
    key_pose(rig, rest, frame, pose)
    # The trunk and the head on the ground: once the seat is down they lie on it, and
    # before that they are never in it.
    bpy.context.view_layer.update()
    low = rest.measure.lowest(rest.trunk) - rest.sole
    if s >= DEATH_SEAT or low < 0.0:
        rig.key_loc("torso", frame, (pose["shift"], pose["aft"], pose["sink"] - low))


# ---- dying on his feet: a limp collapse --------------------------------------------------------
# The user, 2026-12-15, on `death`: "The fall is too stiff. and the way he falls to his butt first
# makes it look like he has control." Then, of a keyed limp collapse: "lets look at that." Dying
# on his feet he does not sit: the knees go out from under him and he drops straight down onto
# them, the trunk already tipping, then pitches forward onto his chest with nothing to catch him.
# Then, on the first film: "the body isnt falling limp, its falling rigid. the arms should fall
# to the ground". So the chest and the head go over first, folding at the hips, the head hanging
# chin down; the arms are dead weight, hanging straight down whatever the trunk does and a moment
# behind it, folded by the ground as they meet it and never propping him up, then sliding out to
# lie on it (the left thrown out from his side, the right along it) and flopping once. The body
# bounces once and settles face down, the head turned to his left, the left knee drawn a little
# up and out. Dying in the seat still plays `death` (from the seat, back is the way down).
DEATH_FWD_FRAMES = 36
DEATH_FWD_DOWN = 17           # the frame the chest hits the ground: to here he is falling
DEATH_FWD_STILL = 28          # the frame the bounce is over: from here he lies still on the ground
DEATH_FWD_BOUNCE = [(DEATH_FWD_DOWN, 0.0), (20, 0.006), (24, 0.0), (DEATH_FWD_STILL, 0.0)]
PRONE_AFT = -0.16             # metres the hips lie ahead of where they stood
PRONE_SINK = -0.32            # a first height for the hips, lying, a little low: the ground decides it
PRONE = {"shift": 0.02, "roll": -5.0, "lean": 86.0, "hips": 0.0, "turn": -6.0, "twist": 8.0,
         "chest": -6.0, "look": 65.0, "nod": -25.0, "tilt": 8.0}
PRONE_FEET = {    # the legs out behind, the feet slack, pointing back along the ground with the toes in line
    # (user, 2026-12-15: "the toes are bent against the ground, you can relax those"); the left
    # knee a little up and out
    "L": {"track": 0.10, "fwd": -0.10, "lift": 0.06, "out": 30.0, "pitch": 90.0, "toes": 98.0, "aim": (3.0, 2.0, -10.0)},
    "R": {"track": 0.08, "fwd": -0.15, "lift": 0.05, "out": 8.0, "pitch": 95.0, "toes": 103.0, "aim": (0.5, 0.0, -10.0)},
}
PRONE_ARMS = {    # where the arms are dropped: the left thrown out from his side, bent, the right along his side
    # (face down a swing forward is into the ground: each is given a little more than lies on
    # it, and ground_arms swings it back until it does)
    "L": {"arm_down": 20.0, "arm_in": 0.0, "swing": -70.0, "elbow": 40.0, "wrist": 0.0, "arm_turn": -45.0},
    "R": {"arm_down": 12.0, "arm_in": 12.0, "swing": -70.0, "elbow": 12.0, "wrist": 0.0, "arm_turn": 45.0},
}
DEATH_FWD_GO = {
    "rest": [(0, 0.0), (36, 1.0)],
    # the knees go: falling, faster and faster, onto them by frame 9, then down with the trunk
    "sink": [(0, 0.0), (2, 0.04), (5, 0.22), (8, 0.48), (9, 0.55), (13, 0.74), (17, 1.0)],
    "aft": [(0, 0.0), (6, 0.12), (9, 0.30), (14, 0.75), (17, 1.0)],
    # the trunk tips as he drops and topples from his knees, falling faster all the way down
    # (the chest and head go first, folding over the hips: see the chest and nod in DEATH_FWD_ADD)
    "lean": [(0, 0.0), (3, -0.02), (7, 0.05), (9, 0.12), (12, 0.32), (15, 0.74), (17, 1.0)],
    "shift": [(4, 0.0), (20, 1.0)],
    "roll": [(8, 0.0), (20, 1.0)],
    "turn": [(8, 0.0), (20, 1.0)],
    "twist": [(10, 0.0), (22, 1.0)],
    "chest": [(0, 0.0), (17, 0.7), (24, 1.0)],
    "look": [(12, 0.0), (24, 0.6), (32, 1.0)],
    "nod": [(0, 0.0), (17, 0.5), (26, 1.0)],
    "tilt": [(14, 0.0), (30, 1.0)],
    "foot L": [(4, 0.0), (9, 0.35), (15, 0.85), (20, 1.0)],
    "foot R": [(5, 0.0), (10, 0.30), (16, 0.85), (22, 1.0)],
    "aim L": [(0, 0.0), (5, 0.40), (9, 0.70), (16, 1.0)],
    "aim R": [(0, 0.0), (5, 0.35), (10, 0.70), (17, 1.0)],
    "arm L": [(0, 0.0), (9, 0.10), (17, 0.70), (22, 1.0)],
    "arm R": [(0, 0.0), (10, 0.10), (18, 0.65), (24, 1.0)],
}
DEATH_FWD_ADD = {
    # The blow snaps the chest and head back; then nothing holds him up: the chest folds over
    # the hips ahead of the trunk and the head hangs off it, chin down, until the chest lands
    # and the head bobs on the impact.
    "chest": [(0, 0.0), (2, -8.0), (6, 6.0), (10, 20.0), (13, 18.0), (16, 5.0), (17, 0.0), (20, -4.0),
              (24, 1.5), (28, -0.5), (31, 0.0)],
    "nod": [(0, 0.0), (2, -10.0), (6, 10.0), (10, 18.0), (14, 8.0), (17, -6.0), (20, 5.0), (25, -1.0), (30, 0.0)],
    # the arms, flat on the ground, flop once, slowly, as they come to rest (user: "theres a
    # little twitch when he hits the ground. can we smooth it out a little?")
    ("L", "elbow"): [(18, 0.0), (23, -5.0), (29, 0.0)],
    ("R", "elbow"): [(19, 0.0), (22, 5.0), (26, -1.5), (30, 0.0)],
    ("L", "wrist"): [(19, 0.0), (24, 6.0), (30, 0.0)],
    ("R", "wrist"): [(20, 0.0), (25, -6.0), (31, 0.0)],
    ("L", "arm_down"): [(20, 0.0), (25, -2.0), (30, 0.0)],
    ("R", "arm_down"): [(21, 0.0), (24, -3.0), (28, 1.0), (31, 0.0)],
}
DEATH_FWD_ARMS_GO = 5         # frames the arms take to go limp: from here they hang where gravity has them
DEATH_FWD_ARMS_OUT = 22.0     # degrees the hanging arms swing out from his sides
DEATH_FWD_ARMS_LAG = 3.0      # frames the hanging arms run behind the trunk, as a weight on a string does
DEATH_FWD_ARMS_SETTLE = (14, 26)   # from just before the chest lands to here the arms slide out to lie where they end
ARM_SKIN = ("DEF-upper_arm", "DEF-forearm", "DEF-hand")


def prone_pose():
    """Lying dead face down, in key_pose's numbers."""
    pose = dict(PRONE, aft=PRONE_AFT, sink=PRONE_SINK)
    for side in ("L", "R"):
        foot = PRONE_FEET[side]
        aim = foot["aim"]
        pose[side] = dict(PRONE_ARMS[side], track=foot["track"], across=0.0, fwd=foot["fwd"],
                          lift=foot["lift"], out=foot["out"], pitch=foot["pitch"], toes=foot["toes"],
                          aim_x=aim[0], aim_y=aim[1], aim_z=aim[2])
    return pose


def death_fwd_trunk(s):
    """The forward collapse at frame s with the arms as the tables have them, before they hang."""
    stand = aimed(stand_pose(0.0), IDLE_KNEE_AIM)
    stand["tilt"] = 0.0
    return stand, staged(stand, prone_pose(), DEATH_FWD_GO, DEATH_FWD_ADD, s)


def death_fwd_line(s):
    """The forward collapse at frame s, before the ground has had its say; before 0, the stand.
    The arms are dead weight: they go limp and hang straight down from the shoulders whatever
    the trunk does (a swing forward of the trunk by as far as the chest has tipped), a moment
    behind it, so they trail as he drops and swing under him as he pitches; the ground folds
    them as they meet it (key_death_fwd), and once the chest is down they slide out to lie on
    the ground where they end."""
    stand, pose = death_fwd_trunk(s)
    _, was = death_fwd_trunk(s - DEATH_FWD_ARMS_LAG)
    tipped = (was["lean"] + was["chest"]) - (stand["lean"] + stand["chest"])
    limp = smooth(s / DEATH_FWD_ARMS_GO)
    first, last = DEATH_FWD_ARMS_SETTLE
    settle = smooth((s - first) / (last - first))
    lying = prone_pose()
    for side in ("L", "R"):
        hang = dict(stand[side])
        hang["swing"] -= tipped * limp
        hang["arm_down"] -= DEATH_FWD_ARMS_OUT * limp   # pushed out off the thighs as they come up under them
        hang["elbow"] = lerp(hang["elbow"], 12.0, limp)
        hang["wrist"] = lerp(hang["wrist"], 0.0, limp)
        pose[side].update({part: lerp(hang[part], lying[side][part], settle)
                           + (along(DEATH_FWD_ADD[(side, part)], s) if (side, part) in DEATH_FWD_ADD else 0.0)
                           for part in ARM_PARTS})
    return pose


def key_one_arm(rig, frame, side, f):
    """Key one arm as key_pose does."""
    sign = 1.0 if side == "L" else -1.0
    carry = rz(-sign * f["arm_in"]) @ rx(f["swing"]) @ rz(-sign * f.get("arm_turn", 10.0))
    key_arm(rig, side, frame, ry(sign * f["arm_down"]), carry, f["elbow"], f["wrist"],
            sign * f.get("hand_roll", 0.0), sign * f.get("hand_tilt", 0.0))


def ground_arms(rig, rest, frame, pose, least=None):
    """Keep each arm's skin out of the ground: an arm that would go into it is swung back (up
    off the ground, lying face down) until it lies on it. Found by stepping out of the ground,
    then halving the step. `least` gives a swing each side is swung back to at least. Returns
    the swing each arm is keyed at."""
    least = least or {}
    swings = {}
    for side in ("L", "R"):
        f = dict(pose[side])

        def low_at(swing):
            f["swing"] = swing
            key_one_arm(rig, frame, side, f)
            bpy.context.view_layer.update()
            return rest.measure.lowest(ARM_SKIN, side) - rest.sole

        inside = max(pose[side]["swing"], least.get(side, -1e9))
        if low_at(inside) >= 0.0:
            swings[side] = inside
            continue
        outside = inside
        for _ in range(36):
            outside += 5.0
            if low_at(outside) >= 0.0:
                break
        for _ in range(16):
            mid = 0.5 * (inside + outside)
            if low_at(mid) < 0.0:
                inside = mid
            else:
                outside = mid
        low_at(outside)
        swings[side] = outside
    return swings


def key_death_fwd_body(rig, rest, frame, s):
    """Key the forward collapse at frame s on `frame`, all but the arms' meeting the ground;
    returns the pose."""
    pose = following(death_fwd_line, -SIT_BEFORE, s, smooth((DEATH_FWD_FRAMES - s) / SIT_LOOSE))
    key_pose(rig, rest, frame, pose)
    # the feet on the ground as they tip onto their toes
    ground_feet(rig, rest, frame, pose)
    # Nothing but the arms decides how high he is: on the way down nothing else goes into the
    # ground (the knees, as he drops onto them), and from the impact the trunk lies on it,
    # bouncing once. Raising the trunk with the feet held moves the legs too, so the lift is
    # measured again. The arms take what the ground leaves them (ground_arms): they never prop
    # him up.
    sink = pose["sink"]
    for _ in range(4):
        bpy.context.view_layer.update()
        low = rest.measure.lowest(rest.trunk + LEGS) - rest.sole
        if s >= DEATH_FWD_DOWN:
            low = min(low, rest.measure.lowest(rest.trunk) - rest.sole - along(DEATH_FWD_BOUNCE, s))
        if s < DEATH_FWD_DOWN and low >= 0.0 or abs(low) < 0.0005:
            break
        sink -= low
        rig.key_loc("torso", frame, (pose["shift"], pose["aft"], sink))
    return pose


def key_death_fwd(rig, rest, frame, t):
    s = t * DEATH_FWD_FRAMES
    # An arm falling onto the ground is keyed on it at each frame, but between two frames it
    # would dip in as it swings down onto it: each frame keys it at least as far back as half
    # a frame either side needs.
    least = {}
    for near in (s - 0.5, s + 0.5):
        if 0.0 <= near <= DEATH_FWD_FRAMES:
            for side, swing in ground_arms(rig, rest, frame, key_death_fwd_body(rig, rest, frame, near)).items():
                least[side] = max(least.get(side, -1e9), swing)
    ground_arms(rig, rest, frame, key_death_fwd_body(rig, rest, frame, s), least)


# ---- laid over the body: a swing ------------------------------------------------------------
# These clips are not played whole. The game lays their upper body over whatever the legs are
# doing (a swing on the run is the run with this on top): the chest and the head as a change
# from the stand, the arms as they are. So each is keyed on the stand held still, moves
# nothing below the chest, and ends where it began. A table gives, frame by frame, what is
# added to the stand's own number for one part of the pose.
OVER_BEFORE = 4               # frames before a clip the arms' following is run in from
OVER_LOOSE = 5                # frames at the end of a clip over which the following is let go
# Each leg, for the game's feet on slopes (scripts/race_foot_ik.gd): the thigh's root (turned to
# bend the leg), the shin (the knee is its head), the foot (the ankle is its head; turned to lie
# on the ground) and the toe tip (the front of the foot).
LEG_BONES = {
    "L": {"thigh": "DEF-thigh.L", "shin": "DEF-shin.L", "foot": "DEF-foot.L", "tip": TIP_BONE + "L"},
    "R": {"thigh": "DEF-thigh.R", "shin": "DEF-shin.R", "foot": "DEF-foot.R", "tip": TIP_BONE + "R"},
}
OVER_BONES = {                # what the game lays over, by the model's own bone names
    # the frame the arms and breasts ride
    "chest": "DEF-spine.003",
    # turned by as much as the clip turns them from the stand
    "trunk": ["DEF-spine.001", "DEF-spine.002", "DEF-spine.003",
              "DEF-spine.004", "DEF-spine.005", "DEF-spine.006"],
    # carried with the chest, each where the body's own clip has it on the chest
    "carried": ["DEF-breast.L", "DEF-breast.R"],
    # carried with the chest, where this clip has them on its chest
    "riders": ["DEF-shoulder.L", "DEF-shoulder.R", "DEF-upper_arm.L", "DEF-upper_arm.R"],
    # turned as this clip turns them
    "limbs": ["DEF-upper_arm.L.001", "DEF-forearm.L", "DEF-forearm.L.001", "DEF-hand.L",
              "DEF-upper_arm.R.001", "DEF-forearm.R", "DEF-forearm.R.001", "DEF-hand.R"],
}

# The main hand's swing, the right: a chop. The hand goes up beside the head as the chest
# winds back to his right, comes down and across to his left hip as the chest follows it
# round, and is brought back to his side. The head stays on what he is hitting (the rig's
# head keeps its own facing when the chest turns under it, so `look` here is the little it
# goes with the chest, not a turn against it); the left arm goes forward as the right goes
# back, and is thrown back and out for balance as the blow lands (the user, 2026-12-12, on
# what would give the swing character).
SWING_R_FRAMES = 21
SWING_R_STRIKE = 9            # the frame the blow lands
SWING_R = {
    "twist": [(0, 0.0), (5, -20.0), (9, 16.0), (12, 25.0), (16, 9.0), (21, 0.0)],
    "chest": [(0, 0.0), (5, -7.0), (10, 10.0), (14, 6.0), (21, 0.0)],
    "look": [(0, 0.0), (5, -4.0), (10, 3.0), (13, 5.0), (17, 2.0), (21, 0.0)],
    "nod": [(0, 0.0), (5, -4.0), (10, 7.0), (15, 3.0), (21, 0.0)],
    "tilt": [(0, 0.0), (6, -3.0), (11, 4.0), (21, 0.0)],
    ("R", "swing"): [(0, 0.0), (3, -52.0), (6, -124.0), (8, -104.0), (10, -74.0), (13, -50.0), (16, -26.0), (19, -8.0), (21, 0.0)],
    ("R", "elbow"): [(0, 0.0), (4, 62.0), (6, 92.0), (8, 48.0), (10, -6.0), (13, -6.0), (17, 6.0), (21, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (5, -22.0), (9, -14.0), (13, -12.0), (17, -6.0), (21, 0.0)],
    ("R", "arm_in"): [(0, 0.0), (6, -10.0), (10, 6.0), (13, 12.0), (16, 6.0), (21, 0.0)],
    ("R", "arm_turn"): [(0, 0.0), (6, -6.0), (10, 4.0), (14, 8.0), (21, 0.0)],
    ("R", "wrist"): [(0, 0.0), (6, -16.0), (10, 14.0), (14, 4.0), (21, 0.0)],
    ("L", "swing"): [(0, 0.0), (4, -12.0), (7, -14.0), (10, 30.0), (12, 42.0), (16, 20.0), (21, 0.0)],
    ("L", "elbow"): [(0, 0.0), (5, 10.0), (8, 12.0), (11, 4.0), (15, 16.0), (21, 0.0)],
    ("L", "arm_down"): [(0, 0.0), (6, -8.0), (11, -22.0), (15, -10.0), (21, 0.0)],
    ("L", "arm_in"): [(0, 0.0), (11, -8.0), (16, -3.0), (21, 0.0)],
}

# The off hand's swing, the left, is not the right's mirror: a thrust. The hand is drawn
# back beside the ribs as the chest turns its shoulder away, is driven straight out in front
# of him with the shoulder behind it, and comes home. It is shorter than the main hand's. The
# right arm is drawn in as a guard, then thrown back and out as the blow lands.
SWING_L_FRAMES = 18
SWING_L_STRIKE = 8
SWING_L = {
    "twist": [(0, 0.0), (4, 13.0), (8, -14.0), (10, -20.0), (14, -7.0), (18, 0.0)],
    "chest": [(0, 0.0), (4, -3.0), (8, 7.0), (12, 4.0), (18, 0.0)],
    "look": [(0, 0.0), (4, 3.0), (8, -3.0), (11, -4.0), (15, -1.0), (18, 0.0)],
    "nod": [(0, 0.0), (5, -2.0), (9, 5.0), (18, 0.0)],
    "tilt": [(0, 0.0), (5, 3.0), (10, -3.0), (18, 0.0)],
    ("L", "swing"): [(0, 0.0), (2, 12.0), (5, 34.0), (7, -10.0), (9, -72.0), (11, -66.0), (14, -28.0), (18, 0.0)],
    ("L", "elbow"): [(0, 0.0), (3, 48.0), (5, 78.0), (7, 60.0), (9, -8.0), (11, -2.0), (14, 22.0), (18, 0.0)],
    ("L", "arm_down"): [(0, 0.0), (5, -6.0), (9, -16.0), (13, -8.0), (18, 0.0)],
    ("L", "arm_in"): [(0, 0.0), (5, -4.0), (9, 12.0), (13, 6.0), (18, 0.0)],
    ("L", "wrist"): [(0, 0.0), (5, 18.0), (9, -10.0), (13, -2.0), (18, 0.0)],
    ("R", "swing"): [(0, 0.0), (4, -18.0), (7, -14.0), (9, 28.0), (11, 38.0), (14, 18.0), (18, 0.0)],
    ("R", "elbow"): [(0, 0.0), (4, 30.0), (7, 26.0), (10, 8.0), (13, 14.0), (18, 0.0)],
    ("R", "arm_turn"): [(0, 0.0), (6, 6.0), (10, 4.0), (18, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (5, -4.0), (10, -20.0), (14, -8.0), (18, 0.0)],
    ("R", "arm_in"): [(0, 0.0), (10, -7.0), (18, 0.0)],
}

# The main hand's other swings, picked at random with the chop (the user, 2026-12-12: "more
# than one swing", so auto-attack does not look like one blow over and over). The hack: the
# hand drawn back and out to his right at shoulder height as the chest winds round, then swept
# across in front of him to his left, the chest following it round. The left arm comes in and
# is thrown back as it lands.
SWING_R_HACK_FRAMES = 22
SWING_R_HACK_STRIKE = 10
SWING_R_HACK = {
    "twist": [(0, 0.0), (5, -26.0), (10, 18.0), (13, 30.0), (17, 10.0), (22, 0.0)],
    "chest": [(0, 0.0), (5, -3.0), (10, 6.0), (14, 4.0), (22, 0.0)],
    "look": [(0, 0.0), (5, -6.0), (10, 4.0), (13, 6.0), (18, 2.0), (22, 0.0)],
    "nod": [(0, 0.0), (5, -2.0), (10, 5.0), (15, 2.0), (22, 0.0)],
    "tilt": [(0, 0.0), (5, 5.0), (10, -5.0), (14, -3.0), (22, 0.0)],
    ("R", "swing"): [(0, 0.0), (3, 10.0), (5, 18.0), (8, -20.0), (10, -50.0), (13, -68.0), (17, -30.0), (22, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (3, -35.0), (5, -58.0), (8, -55.0), (10, -48.0), (13, -38.0), (17, -14.0), (22, 0.0)],
    ("R", "arm_in"): [(0, 0.0), (5, -14.0), (8, 0.0), (10, 14.0), (13, 26.0), (17, 10.0), (22, 0.0)],
    ("R", "elbow"): [(0, 0.0), (3, 50.0), (5, 80.0), (8, 40.0), (10, 12.0), (13, 24.0), (17, 12.0), (22, 0.0)],
    ("R", "wrist"): [(0, 0.0), (5, -20.0), (10, 12.0), (14, 6.0), (22, 0.0)],
    ("R", "arm_turn"): [(0, 0.0), (5, -8.0), (10, 6.0), (22, 0.0)],
    ("L", "swing"): [(0, 0.0), (4, -20.0), (7, -24.0), (10, 22.0), (13, 36.0), (17, 14.0), (22, 0.0)],
    ("L", "elbow"): [(0, 0.0), (5, 22.0), (9, 10.0), (13, 6.0), (17, 14.0), (22, 0.0)],
    ("L", "arm_down"): [(0, 0.0), (5, -6.0), (10, -18.0), (13, -24.0), (18, -8.0), (22, 0.0)],
    ("L", "arm_in"): [(0, 0.0), (12, -10.0), (22, 0.0)],
}

# The overhead, now and then: both hands go up high over his head as he crouches and hops in,
# and come down together as he lands, the chest curling hard over the blow; the left lets go
# and is thrown back as the weight carries him over his feet.
SWING_R_OVER_FRAMES = 27
SWING_R_OVER_STRIKE = 13
SWING_R_OVER = {
    "twist": [(0, 0.0), (6, -10.0), (13, 10.0), (16, 14.0), (21, 4.0), (27, 0.0)],
    "chest": [(0, 0.0), (4, -6.0), (8, -14.0), (13, 16.0), (16, 18.0), (21, 6.0), (27, 0.0)],
    "nod": [(0, 0.0), (5, -8.0), (9, -10.0), (13, 10.0), (17, 8.0), (22, 2.0), (27, 0.0)],
    "look": [(0, 0.0), (6, -3.0), (13, 2.0), (18, 3.0), (27, 0.0)],
    "tilt": [(0, 0.0), (8, -3.0), (14, 3.0), (27, 0.0)],
    ("R", "swing"): [(0, 0.0), (3, -60.0), (6, -140.0), (9, -168.0), (11, -120.0), (13, -60.0), (15, -28.0),
                     (18, -14.0), (22, -4.0), (27, 0.0)],
    ("R", "elbow"): [(0, 0.0), (3, 60.0), (6, 100.0), (9, 112.0), (11, 60.0), (13, 0.0), (16, 6.0), (21, 10.0), (27, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (6, -14.0), (9, -20.0), (13, -10.0), (18, -4.0), (27, 0.0)],
    ("R", "arm_in"): [(0, 0.0), (6, -4.0), (13, 8.0), (17, 10.0), (22, 4.0), (27, 0.0)],
    ("R", "wrist"): [(0, 0.0), (6, -22.0), (9, -28.0), (13, 16.0), (17, 6.0), (27, 0.0)],
    ("L", "swing"): [(0, 0.0), (3, -40.0), (6, -90.0), (9, -100.0), (12, -30.0), (14, 24.0), (17, 40.0), (21, 16.0),
                     (27, 0.0)],
    ("L", "elbow"): [(0, 0.0), (4, 40.0), (8, 60.0), (12, 20.0), (15, 8.0), (19, 16.0), (27, 0.0)],
    ("L", "arm_down"): [(0, 0.0), (6, -10.0), (10, -14.0), (14, -20.0), (18, -12.0), (27, 0.0)],
    ("L", "arm_in"): [(0, 0.0), (8, 6.0), (15, -8.0), (27, 0.0)],
}

# The off hand's other swing: a hooked uppercut. The fist drops back beside the hip as he sinks
# into his knees, then comes up in front of him, elbow bent, as he rises through it, the chest
# turning his left shoulder in behind it. The right arm is thrown back as it lands.
SWING_L_HOOK_FRAMES = 18
SWING_L_HOOK_STRIKE = 8
SWING_L_HOOK = {
    "twist": [(0, 0.0), (4, 10.0), (8, -18.0), (11, -22.0), (14, -8.0), (18, 0.0)],
    "chest": [(0, 0.0), (4, 6.0), (8, -4.0), (12, -2.0), (18, 0.0)],
    "nod": [(0, 0.0), (4, 4.0), (8, -4.0), (12, -2.0), (18, 0.0)],
    "look": [(0, 0.0), (4, 3.0), (8, -3.0), (12, -4.0), (18, 0.0)],
    "tilt": [(0, 0.0), (4, -4.0), (9, 5.0), (18, 0.0)],
    ("L", "swing"): [(0, 0.0), (2, 10.0), (4, 22.0), (6, -20.0), (8, -70.0), (10, -78.0), (13, -36.0), (18, 0.0)],
    ("L", "elbow"): [(0, 0.0), (2, 40.0), (4, 80.0), (6, 96.0), (8, 92.0), (10, 84.0), (13, 40.0), (18, 0.0)],
    ("L", "arm_down"): [(0, 0.0), (4, 4.0), (8, -12.0), (11, -14.0), (15, -4.0), (18, 0.0)],
    ("L", "arm_in"): [(0, 0.0), (4, -4.0), (8, 10.0), (11, 14.0), (15, 4.0), (18, 0.0)],
    ("L", "wrist"): [(0, 0.0), (4, 10.0), (8, -14.0), (12, -4.0), (18, 0.0)],
    ("R", "swing"): [(0, 0.0), (3, -14.0), (6, -10.0), (8, 26.0), (10, 40.0), (13, 20.0), (18, 0.0)],
    ("R", "elbow"): [(0, 0.0), (3, 24.0), (7, 20.0), (10, 6.0), (13, 12.0), (18, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (5, -4.0), (9, -16.0), (12, -22.0), (15, -8.0), (18, 0.0)],
    ("R", "arm_in"): [(0, 0.0), (10, -8.0), (18, 0.0)],
}


# The hand that does not strike keeps its guard (the user, 2026-12-15: "What the character
# attacks they always drop their other hand, that is a lapse in guard. their arms can come down
# a little bit to portray weight balance/distribution but dont completely drop the arm and keep
# the hand up"). It is keyed from the combat stance's guard, not the stand's hanging arm, and
# dips a little at the blow and comes back; the big throw back for balance is gone. The striking
# arm and the chest are the swing's own, as before. (The two-handed overhead has no free hand.)
def guard_dip(frames, strike):
    """The free arm's tables: come forward a touch as the blow winds up, give a little down
    and back as it lands, and come home, each part turning on its own frame."""
    k, n = strike, frames
    return {
        "swing": [(0, 0.0), (k - 4, -8.0), (k, 6.0), (k + 3, 11.0), (k + 7, 4.0), (n, 0.0)],
        "elbow": [(0, 0.0), (k - 3, 5.0), (k + 1, -6.0), (k + 4, -10.0), (k + 8, -2.0), (n, 0.0)],
        "arm_down": [(0, 0.0), (k - 5, -4.0), (k + 1, 5.0), (k + 5, 7.0), (k + 9, 2.0), (n, 0.0)],
        "arm_in": [(0, 0.0), (k - 2, -3.0), (k + 2, -7.0), (k + 6, -6.0), (n, 0.0)],
    }


# Over the stand's trunk (not the stance's, turned to lead with the left) the guard is carried a
# little further forward and the elbow a little more open, so the rear fist clears the face.
GUARD_HOLD = {"L": {}, "R": {"swing": -12.0, "elbow": -18.0, "arm_in": -4.0}}


def guarded(tables, free, frames, strike):
    """A swing's tables with the arm on side `free` holding its guard (`guard_dip`), and the
    pose to lay them on: the stand with that arm where the combat stance holds it."""
    kept = {part: rows for part, rows in tables.items() if not (isinstance(part, tuple) and part[0] == free)}
    kept.update({(free, part): rows for part, rows in guard_dip(frames, strike).items()})
    base = stand_pose(0.0)
    base[free] = dict(base[free], **{part: combat_pose(0.0)[free][part] + GUARD_HOLD[free].get(part, 0.0)
                                      for part in ("swing", "elbow", "arm_down", "arm_in", "arm_turn", "wrist")})
    return kept, base


def key_guarded(tables, free, frames, strike):
    """The keyer of a swing whose other hand keeps its guard."""
    kept, base = guarded(tables, free, frames, strike)
    return key_over(kept, frames, base)


def over_pose(adds, base=None):
    """The stand held still with `adds` added to it: a number for a part of the trunk, or
    for (side, part) of an arm. `base` is the pose to add to (the stand's first, unless a clip
    is laid over another stand: the combat stance's)."""
    stand = base if base is not None else stand_pose(0.0)
    pose = dict(stand, tilt=0.0)
    for side in ("L", "R"):
        pose[side] = dict(stand[side], arm_turn=stand[side].get("arm_turn", 10.0),
                          hand_roll=stand[side].get("hand_roll", 0.0), hand_tilt=stand[side].get("hand_tilt", 0.0),
                          shoulder=stand[side].get("shoulder", 0.0))
    for part, value in adds.items():
        if isinstance(part, tuple):
            pose[part[0]][part[1]] += value
        else:
            pose[part] += value
    return pose


def over_line(tables, base=None):
    """The stand held still with `tables` added to it: a pose for each frame. Before a
    table's first row and after its last it adds what that row says (nothing, for a clip
    that begins and ends in the stand)."""
    def line(s):
        return over_pose({part: along(rows, s) for part, rows in tables.items()}, base)

    return line


def key_over(tables, frames, base=None, exact=()):
    """The keyer of a one-shot laid over the body: `tables` over the stand (or `base`), the
    forearms and hands following late, and let go of as it ends so that it ends in that pose
    exactly. An arm named in `exact` ("L", "R") takes its tables as they are, with no follow:
    a hand placed with care (the bow string drawn to the jaw) goes where it is put."""
    line = over_line(tables, base)

    def key(rig, rest, frame, t):
        s = t * frames
        pose = following(line, -OVER_BEFORE, s, smooth((frames - s) / OVER_LOOSE))
        if exact:
            placed = line(s)
            for side in exact:
                pose[side] = placed[side]
        key_pose(rig, rest, frame, pose)

    return key


# ---- laid over the body: a hit taken -------------------------------------------------------
# The user, 2026-12-12, the hit reaction: he flinches when he is struck. Laid over whatever the
# legs are doing, as a swing is. The chest is knocked back and turned, the head snaps back and
# comes forward past where it was, the arms are jerked out late and each its own way, and
# everything settles back into the stand. Two light ones, struck from his left and from his
# right, picked at random so a run of blows is not one jerk over and over; and a hard one for a
# blow that takes a big bite out of him: knocked further, the arms flung, and the head shaken
# as he gathers himself.
HIT_FRAMES = 22
# The head goes back at once and comes up again slowly (the user, 2026-12-13: "Have the head
# go back at the current speed, but recover slower"): no spring forward past the stand, the
# chest easing back under it; the arms jerk out once and ease home with it (the user, "The arms do
# a weird shake. please smoooth that out": no swing back and forth on the way, and a steady glide home rather than an ease that crawls
# to a stop, so no piece holds still). Then: "slow the
# twitch a little": the first four frames of each stretched by half.
HIT = {                       # struck from his left: turned to his right
    "chest": [(0, 0.0), (3, -9.0), (7, -5.0), (11, -2.5), (15, -0.5), (19, 0.4), (22, 0.0)],
    "twist": [(0, 0.0), (3, -7.0), (8, -3.0), (13, -1.0), (18, 0.3), (22, 0.0)],
    "nod": [(0, 0.0), (3, -12.0), (7, -9.0), (11, -5.0), (15, -2.0), (19, 0.5), (22, 0.0)],
    "tilt": [(0, 0.0), (3, 6.0), (9, 3.0), (14, 1.0), (19, -0.3), (22, 0.0)],
    "look": [(0, 0.0), (4.5, 6.0), (10, 3.0), (15, 1.0), (22, 0.0)],
    ("L", "arm_down"): [(0, 0.0), (3, -14.0), (7, -10.5), (11, -7.5), (15, -4.6), (19, -2.0), (22, 0.0)],
    ("L", "elbow"): [(0, 0.0), (3, 18.0), (7, 13.0), (11, 9.0), (15, 5.5), (19, 2.4), (22, 0.0)],
    ("L", "swing"): [(0, 0.0), (4.5, 8.0), (9, 6.0), (13, 4.2), (17, 2.4), (19, 1.4), (22, 0.0)],
    ("R", "swing"): [(0, 0.0), (6, -10.0), (10, -7.5), (13, -5.6), (17, -3.0), (19, -1.8), (22, 0.0)],
    ("R", "elbow"): [(0, 0.0), (4.5, 25.0), (9, 18.0), (13, 12.0), (17, 6.5), (19, 4.0), (22, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (3, -6.0), (7, -4.8), (11, -3.4), (15, -2.2), (19, -1.0), (22, 0.0)],
}
HIT_B = {                     # struck from his right: turned to his left, the right arm the one flung
    "chest": [(0, 0.0), (3, -8.0), (7, -4.5), (11, -2.0), (15, -0.5), (19, 0.4), (22, 0.0)],
    "twist": [(0, 0.0), (3, 8.0), (8, 3.5), (13, 1.0), (18, -0.3), (22, 0.0)],
    "nod": [(0, 0.0), (3, -10.0), (7, -7.5), (11, -4.0), (15, -1.5), (19, 0.5), (22, 0.0)],
    "tilt": [(0, 0.0), (3, -7.0), (9, -3.5), (14, -1.0), (19, 0.3), (22, 0.0)],
    "look": [(0, 0.0), (4.5, -5.0), (10, -2.5), (15, -0.8), (22, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (3, -16.0), (7, -12.0), (11, -8.5), (15, -5.2), (19, -2.2), (22, 0.0)],
    ("R", "elbow"): [(0, 0.0), (3, 14.0), (8, 10.0), (12, 7.0), (16, 4.0), (19, 2.0), (22, 0.0)],
    ("R", "swing"): [(0, 0.0), (4.5, 10.0), (9, 7.5), (13, 5.2), (17, 3.0), (19, 1.8), (22, 0.0)],
    ("L", "swing"): [(0, 0.0), (6, -12.0), (10, -9.0), (14, -6.0), (18, -3.0), (20, -1.6), (22, 0.0)],
    ("L", "elbow"): [(0, 0.0), (3, 10.0), (6, 30.0), (10, 22.0), (14, 14.0), (18, 6.5), (22, 0.0)],
    ("L", "arm_down"): [(0, 0.0), (3, -6.0), (7, -4.6), (11, -3.4), (15, -2.2), (19, -1.0), (22, 0.0)],
    ("L", "arm_in"): [(0, 0.0), (6, 6.0), (10, 4.5), (14, 3.0), (18, 1.5), (22, 0.0)],
}
HIT_HARD_FRAMES = 30
HIT_HARD = {
    "chest": [(0, 0.0), (4.5, -16.0), (9, -10.0), (14, -5.0), (19, -1.5), (24, 0.5), (30, 0.0)],
    "twist": [(0, 0.0), (4.5, -14.0), (10, -6.0), (15, -2.0), (21, 0.5), (30, 0.0)],
    "nod": [(0, 0.0), (4.5, -20.0), (9, -16.0), (14, -10.0), (19, -4.0), (24, -0.5), (27, 0.5), (30, 0.0)],
    "tilt": [(0, 0.0), (4.5, 10.0), (10, 5.0), (16, 1.5), (22, -0.5), (30, 0.0)],
    "look": [(0, 0.0), (4.5, 7.0), (10, 3.0), (15, 6.0), (19, -5.0), (23, 2.0), (27, -0.5), (30, 0.0)],
    ("L", "arm_down"): [(0, 0.0), (3, -12.0), (6, -30.0), (10, -24.0), (14, -18.0), (18, -12.5), (22, -7.5), (27, -2.5),
                        (30, 0.0)],
    ("L", "swing"): [(0, 0.0), (4.5, 12.0), (7, 20.0), (11, 16.0), (15, 12.0), (19, 8.0), (23, 4.5), (27, 1.8), (30, 0.0)],
    ("L", "elbow"): [(0, 0.0), (4.5, 18.0), (7, 30.0), (11, 24.0), (15, 18.0), (19, 12.0), (23, 6.5), (27, 2.5), (30, 0.0)],
    ("R", "swing"): [(0, 0.0), (4.5, -12.0), (7, -25.0), (11, -20.0), (15, -15.0), (19, -10.0), (23, -5.5), (27, -2.0), (30, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (6, -18.0), (10, -14.5), (14, -11.0), (18, -7.5), (22, -4.5), (27, -1.8), (30, 0.0)],
    ("R", "elbow"): [(0, 0.0), (4.5, 20.0), (8, 40.0), (12, 32.0), (16, 24.0), (20, 16.0), (24, 8.5), (27, 3.5), (30, 0.0)],
    ("R", "wrist"): [(0, 0.0), (6, -18.0), (10, -14.0), (15, -9.0), (20, -5.0), (25, -2.0), (30, 0.0)],
}


# Fighting (the combat stance) he flinches the other way: the hands come up to protect him (the
# user, 2026-12-14: "when he gets hit while in combat stance he puts his hands down. Actual
# instinct would be to cover the face or the body with the hands", and "Just a flinch reaction
# to try to protect yourself"). Laid over the combat stance: a quick twitch of the fists in
# toward the face, or the elbows in to the ribs with a crunch over them, and back up into the
# stance; the hard one both, the chin tucked behind the forearms.
HIT_GUARD_FRAMES = 22
HIT_GUARD = {                 # the face: the lead forearm up across it, the rear fist to the chin
    "chest": [(0, 0.0), (3, -5.0), (6, 3.0), (10, 2.0), (15, 0.6), (19, -0.3), (22, 0.0)],
    "twist": [(0, 0.0), (3, -5.0), (8, -2.5), (13, -1.0), (18, 0.3), (22, 0.0)],
    "nod": [(0, 0.0), (3, -7.0), (6, 1.0), (10, 1.5), (14, 0.8), (18, -0.3), (22, 0.0)],
    "look": [(0, 0.0), (3, 4.0), (8, 2.0), (13, 0.8), (22, 0.0)],
    ("L", "swing"): [(0, 0.0), (2.5, -15.0), (5, -24.0), (9, -18.5), (13, -12.0), (17, -5.5), (22, 0.0)],
    ("L", "elbow"): [(0, 0.0), (3, 16.0), (5, 23.0), (9, 18.5), (13, 12.5), (17, 6.0), (22, 0.0)],
    ("L", "arm_in"): [(0, 0.0), (3, 5.0), (6, 7.5), (10, 6.0), (14, 3.8), (18, 1.7), (22, 0.0)],
    ("R", "swing"): [(0, 0.0), (3, -5.0), (6, -9.0), (10, -7.0), (14, -4.5), (18, -2.0), (22, 0.0)],
    ("R", "elbow"): [(0, 0.0), (2.5, -6.0), (5, -10.0), (9, -7.5), (13, -5.0), (17, -2.5), (22, 0.0)],
    ("R", "arm_in"): [(0, 0.0), (4, -3.0), (8, -2.5), (12, -1.7), (16, -0.8), (22, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (3.5, -10.0), (6.5, -15.0), (10, -11.5), (14, -7.5), (18, -3.5), (22, 0.0)],
}
HIT_GUARD_B = {               # the body: the elbows in to the ribs, a crunch over them
    "chest": [(0, 0.0), (3, 7.0), (6, 10.0), (10, 7.0), (14, 4.0), (18, 1.5), (22, 0.0)],
    "twist": [(0, 0.0), (3, 5.0), (8, 2.5), (13, 1.0), (18, -0.3), (22, 0.0)],
    "nod": [(0, 0.0), (3, 6.0), (6, 9.0), (10, 6.0), (14, 3.0), (18, 1.0), (22, 0.0)],
    "look": [(0, 0.0), (3, -3.0), (8, -1.5), (13, -0.6), (22, 0.0)],
    ("L", "swing"): [(0, 0.0), (3.5, 8.0), (7, 12.0), (11, 9.0), (15, 5.5), (19, 2.5), (22, 0.0)],
    ("L", "elbow"): [(0, 0.0), (3, 11.0), (6, 16.0), (10, 12.0), (14, 7.5), (18, 3.0), (22, 0.0)],
    ("L", "arm_in"): [(0, 0.0), (2.5, -3.0), (4, -4.0), (8, -3.0), (12, -2.0), (16, -1.0), (22, 0.0)],
    ("R", "swing"): [(0, 0.0), (2.5, 3.0), (5, 5.0), (9, 3.8), (13, 2.5), (17, 1.2), (22, 0.0)],
    ("R", "elbow"): [(0, 0.0), (3, 4.0), (6, 6.0), (10, 4.5), (14, 2.8), (18, 1.2), (22, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (3.5, -11.0), (8, -18.0), (12, -13.5), (16, -8.5), (19, -4.5), (22, 0.0)],
    ("R", "arm_in"): [(0, 0.0), (3, 4.0), (7, 7.0), (11, 5.0), (15, 2.5), (22, 0.0)],
}
HIT_GUARD_HARD_FRAMES = 30
HIT_GUARD_HARD = {            # both: the forearms up over the face, the chin tucked, a hunch
    "chest": [(0, 0.0), (3, -9.0), (7, 4.0), (11, 5.0), (16, 3.0), (21, 1.2), (26, 0.3), (30, 0.0)],
    "twist": [(0, 0.0), (3, -9.0), (8, -4.0), (14, -1.5), (20, 0.4), (30, 0.0)],
    "nod": [(0, 0.0), (3, -10.0), (7, 1.5), (11, 2.5), (16, 1.6), (21, 0.7), (26, 0.2), (30, 0.0)],
    "tilt": [(0, 0.0), (3, 5.0), (9, 2.0), (16, 0.6), (30, 0.0)],
    "look": [(0, 0.0), (3, 5.0), (9, 2.0), (16, 0.8), (30, 0.0)],
    ("L", "swing"): [(0, 0.0), (2.5, -15.0), (5, -25.0), (10, -21.0), (15, -15.5), (20, -9.5), (25, -4.2), (30, 0.0)],
    ("L", "elbow"): [(0, 0.0), (3, 15.0), (5, 22.0), (10, 19.0), (15, 14.5), (20, 9.0), (25, 4.3), (30, 0.0)],
    ("L", "arm_in"): [(0, 0.0), (3, 4.0), (6, 6.0), (11, 5.2), (16, 3.7), (21, 2.1), (26, 0.8), (30, 0.0)],
    ("R", "swing"): [(0, 0.0), (3, -6.0), (6, -12.0), (10, -10.0), (14, -8.0), (18, -5.5), (22, -3.2), (26, -1.3),
                     (30, 0.0)],
    ("R", "elbow"): [(0, 0.0), (2.5, -7.0), (5, -12.0), (9, -10.0), (13, -8.0), (17, -5.8), (21, -3.6), (25, -1.6),
                     (30, 0.0)],
    ("R", "arm_in"): [(0, 0.0), (4, -3.5), (9, -3.0), (14, -2.2), (19, -1.4), (24, -0.6), (30, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (4, -11.0), (9, -20.0), (13, -16.5), (17, -12.5), (21, -8.5), (25, -4.5), (28, -1.8),
                        (30, 0.0)],
}


# ---- laid over the body: a bow shot -----------------------------------------------------------
# The user, 2026-12-12, the bow shot. Laid over whatever the legs are doing, as a swing is. He
# turns his left side to what he shoots (the chest well round to his right, the head staying on
# the target; standing, `shoot_stance` turns his hips and feet sideways under it: the user,
# 2026-12-14, "Typical stance for archery is more sideways"), raises the bow arm straight out in
# front of him, brings the string hand up to it and draws it back to his cheek, the elbow out
# level; holds a moment; lets go (SHOOT_RELEASE: the game sends the arrow then), the string hand
# easing back a little beside his face (never round behind his head: the user, the same day) and
# dropping, the bow arm kicking up a little; and comes back to the stand.
SHOOT_FRAMES = 26
SHOOT_RELEASE = 12
SHOOT = {
    "twist": [(0, 0.0), (3, -10.0), (5, -20.0), (8, -42.0), (11.5, -55.0), (14, -52.0), (19, -25.0), (23, -8.0), (26, 0.0)],
    "chest": [(0, 0.0), (5, -3.0), (10, -5.0), (13, -3.0), (18, -1.0), (26, 0.0)],
    "look": [(0, 0.0), (4, 3.0), (8, 5.0), (12, 5.5), (15, 4.0), (20, 1.5), (26, 0.0)],
    "nod": [(0, 0.0), (5, 2.0), (10, 3.5), (12, 3.5), (14, 1.0), (19, 0.5), (26, 0.0)],
    "tilt": [(0, 0.0), (6, -3.0), (11, -5.0), (13, -4.5), (19, -1.5), (26, 0.0)],
    # the bow arm: straight out in front, kicked up a little by the release
    ("L", "swing"): [(0, 0.0), (3, -40.0), (6, -76.0), (9, -82.0), (11.5, -84.0), (13.5, -90.0), (16, -78.0),
                     (20, -40.0), (23, -12.0), (26, 0.0)],
    ("L", "elbow"): [(0, 0.0), (3, 20.0), (6, 6.0), (9, 2.0), (12, 0.0), (14, 4.0), (18, 14.0), (22, 8.0), (26, 0.0)],
    ("L", "arm_in"): [(0, 0.0), (4, -21.0), (8, -45.0), (12, -53.0), (15, -45.0), (20, -19.0), (26, 0.0)],
    ("L", "arm_down"): [(0, 0.0), (5, 5.0), (9, 8.0), (12, 9.0), (16, 6.0), (21, 2.0), (26, 0.0)],
    # the string hand: up onto the line of the arrow as far toward the bow as it reaches, then
    # straight back along it to beside his ear, the elbow out level behind it (the user,
    # 2026-12-14: "have the right hand come straight back from the bow, not behind the head",
    # then "pull the string further back"); let go, it springs back about 6 cm in the first
    # instant ("the hand should move back faster for an instant"), out beside his ear, stops,
    # and drops down his side. Solved a frame
    # at a time from the stand's pose (the arm's turns at about +/-90 are the stand's own pose
    # again, and the elbow lifts out from there with no jump), the return solved back from the
    # stand and met at 15.75; keyed exactly (no follow), so the hand is where it was solved.
    ("R", "swing"): [(0, 0.0), (0.5, 5.1), (1, 3.0), (2, -9.8), (3, -22.9), (4, -27.9), (5, -28.6),
                     (6, -28.0), (7, -36.7), (8, -52.6), (9, -59.5), (10, -74.1), (11, -89.1),
                     (11.5, -103.9), (12, -122.9), (12.75, -120.9), (13.5, -119.5),
                     (14.25, -129.3), (15, -136.0), (15.75, -72.6), (16.5, -18.9), (18, -9.8),
                     (19.5, -5.6), (21, -2.3), (22.5, -0.0), (24, -3.6), (25, -6.2), (25.5, -5.8),
                     (26, 0.0)],
    ("R", "elbow"): [(0, 0.0), (0.5, 0.2), (1, 12.0), (2, 28.0), (3, 32.6), (4, 34.7), (5, 28.5),
                     (6, 38.9), (7, 33.2), (8, 44.6), (9, 46.1), (10, 37.9), (11, 46.1),
                     (11.5, 51.1), (12, 59.6), (12.75, 71.6), (13.5, 78.0), (14.25, 81.9),
                     (15, 82.7), (15.75, 66.9), (16.5, 56.6), (18, 47.0), (19.5, 33.0), (21, 20.9),
                     (22.5, 10.4), (24, 2.9), (25, 0.0), (25.5, 0.2), (26, 0.0)],
    ("R", "arm_turn"): [(0, 0.0), (0.5, 86.7), (1, 91.5), (2, 71.5), (3, 75.8), (4, 87.9),
                        (5, 96.7), (6, 99.6), (7, 109.5), (8, 123.2), (9, 124.3), (10, 102.5),
                        (11, 102.8), (11.5, 81.2), (12, 73.9), (12.75, 83.6), (13.5, 76.1),
                        (14.25, 85.0), (15, 82.8), (15.75, 66.0), (16.5, 84.0), (18, 88.7),
                        (19.5, 86.6), (21, 87.9), (22.5, 91.0), (24, 89.8), (25, 89.1),
                        (25.5, 89.1), (26, 0.0)],
    ("R", "arm_in"): [(0, 0.0), (0.5, -95.0), (1, -91.4), (2, -41.7), (3, -9.6), (4, 6.1),
                      (5, 14.7), (6, 13.7), (7, 4.2), (8, -11.3), (9, -14.8), (10, -1.0),
                      (11, -5.9), (11.5, -12.0), (12, -24.3), (12.75, -56.1), (13.5, -65.2),
                      (14.25, -61.8), (15, -44.1), (15.75, -50.4), (16.5, -29.9), (18, -55.6),
                      (19.5, -67.3), (21, -78.3), (22.5, -85.8), (24, -90.2), (25, -92.9),
                      (25.5, -94.9), (26, 0.0)],
    ("R", "arm_down"): [(0, 0.0), (0.5, -6.4), (1, -5.7), (2, -2.2), (3, -12.9), (4, -31.1),
                        (5, -49.2), (6, -48.4), (7, -44.1), (8, -37.2), (9, -33.8), (10, -15.7),
                        (11, -7.0), (11.5, 8.2), (12, 19.5), (12.75, 11.2), (13.5, 15.4),
                        (14.25, 19.8), (15, 31.0), (15.75, 27.5), (16.5, -5.9), (18, -1.8),
                        (19.5, -0.6), (21, -1.3), (22.5, -3.5), (24, 0.1), (25, 2.9), (25.5, 3.1),
                        (26, 0.0)],
    ("R", "wrist"): [(0, 0.0), (6, -10.0), (11, -14.0), (13.5, 12.0), (17, 4.0), (26, 0.0)],
}


# Standing, the legs turn sideways under the shot: from the combat stance the hips pivot round
# to his right and the feet with them, turning on the spot, the left side to the target; held
# through the draw with the weight settling back a little, and turned back as the shot ends.
SHOOT_STANCE_TURN = -38.0     # degrees the hips come round (the stance has them at -10)
SHOOT_STANCE_TOES = {"L": -30.0, "R": 36.0}       # degrees each foot pivots, the toes to his right


def shoot_stance_pose(s):
    """The combat stance's first pose with the legs turned sideways for a bow shot at frame s."""
    w = along([(0, 0.0), (4, 0.75), (6, 0.95), (11, 1.0), (14, 0.98), (19, 0.6), (23, 0.18), (26, 0.0)], s)
    settle = along([(0, 0.0), (5, 0.006), (11, 0.012), (14, 0.004), (20, 0.003), (26, 0.0)], s)
    pose = combat_pose(0.0)
    pose["turn"] += SHOOT_STANCE_TURN * w
    pose["sink"] -= 0.01 * w + 0.004 * math.sin(math.pi * min(1.0, s / SHOOT_FRAMES))
    pose["aft"] = settle
    pose["lean"] -= 3.0 * w
    for side in ("L", "R"):
        pose[side]["out"] += SHOOT_STANCE_TOES[side] * w
    return pose


def key_shoot_stance(rig, rest, frame, t):
    key_pose(rig, rest, frame, shoot_stance_pose(t * SHOOT_FRAMES))


# ---- laid over the body: a cast -------------------------------------------------------------
# While a spell's bar runs he holds his hands up in front of his chest and works them: each
# hand goes round a small circle of its own, the left higher and further forward than the
# right and the two going round opposite ways, the chest curled a little over them and the
# head down to watch. A loop, one circle long. When the spell goes off (`cast_release`) the
# hands are pushed out in front of him, the right leading, and come home to his sides. The
# release begins in the loop's first pose; the game takes it over from wherever the loop has
# got to, the loop playing on round its circle as it gives way.
CAST_FRAMES = 36              # one circle of the hands: 1.2 seconds
CAST_ARMS = {                 # where each arm is held, added to the stand's
    "L": {"swing": -34.0, "elbow": 46.0, "arm_down": -19.0, "arm_in": 4.0, "arm_turn": 12.0, "wrist": 8.0},
    "R": {"swing": -27.0, "elbow": 54.0, "arm_down": -17.0, "arm_in": 2.0, "arm_turn": 16.0, "wrist": -6.0},
}
# each hand's circle: degrees across, which way round, and how far round it starts (radians)
CAST_CIRCLE = {"L": (14.0, 1.0, 0.0), "R": (13.0, -1.0, 2.4)}
CAST_CHEST = 5.0              # degrees the chest curls in over the hands
CAST_NOD = 7.0                # and the head comes down to them
# The release, from the user's notes. 2026-12-15, "Casters hands when they shoot the spell look
# too rigid": the elbows never quite lock, and the arms come down, swing a little past where they
# hang and settle, the right ahead of the left. The same day, "when the character throws the
# spell have the thumbs come together and point the fingers in opposite directions": the fan,
# the palms ahead and each hand's fingers spread out to its own side; then "lower his hands for
# the cast": pushed at chest height, below his chin. A gnome's arms cannot bring his thumbs
# together there (the forearms would pass 6 cm through his chest), so the hands stay apart.
# 2026-12-16, "move the hands a little closer together, and slow down when the hands push
# forward. make it look like a controlled push and not a spazz attack" (the push took 2 frames,
# the palms flipping in them, and the spell kicked the forearms back and flicked the wrists);
# then, the same day, "closer hands, less time spent on the beginning sequence, to have more
# time for the spell fire sequence. the hands snap into place, have the hands gradually move
# into position": he no longer gathers his hands at his chest first. The push starts at once
# and takes 16 frames, easing in and out, the palms turning out and the fingers fanning as it
# goes and the shoulders rolling forward, so the wrists end about 10 cm either side of his
# middle (15 before, 18 before that); each hand is swung 10 degrees within its palm as it goes
# (`hand_tilt`), the fingers pointing that much more up with the palms still ahead ("rotate the
# hands 10 degrees to make them point more up, and keep the palms facing forward"); he holds
# the push a moment, the hands still drifting on and the chest leaning back; and lowers his
# arms over 10 frames with no kick or flick, the wrists letting go a little ahead of the arms.
# In the push each part runs on a clock of its own, eased in and out
# (`smooth(u + warp * u * (1 - u))`, sampled every two frames): the arm's swing inward, the
# shoulder's roll, the elbow and the forearm's turn run ahead, so the hands come in without
# grazing his chest and the fingers turn out before they can point straight up (the hands stay
# below his nose), and the wrist runs behind. On the way home the rows are eased at 0.2, 0.5 and
# 0.8 of the move, and each part of the arm turns back at its own frame, so no piece of it stops
# still. The game brings the hands up into a cast gradually and takes the push over from the
# loop's circling as that plays on (RaceAnimator's CAST_RISE and CAST_HANDOVER).
CAST_RELEASE_FRAMES = 37
# The release: each table's rows after its first, which is where the cast's loop begins.
CAST_RELEASE = {
    "chest": [(5, 4.0), (10, 0.5), (16, -3.0), (22, -4.5), (29, 0.5), (37, 0.0)],
    "twist": [(6, 1.8), (16, 1.0), (22, 0.5), (30, -1.0), (37, 0.0)],
    "look": [(7, 0.3), (18, -0.6), (28, 0.4), (37, 0.0)],
    "nod": [(6, 6.5), (11, 3.5), (17, 0.5), (22, -0.5), (30, 1.0), (37, 0.0)],
    "tilt": [(8, -0.8), (19, -1.5), (29, 0.8), (37, 0.0)],
    ("R", "swing"): [(2, -20.0), (4, -25.0), (6, -32.0), (8, -40.0), (10, -48.5), (12, -56.0), (14, -62.5), (16, -66.5), (18, -67.0), (20, -67.5), (22.3, -60.0), (25.75, -31.0), (29.2, -1.6), (31.5, 6.0), (37, 0.0)],
    ("R", "elbow"): [(2, 49.0), (4, 43.0), (6, 36.0), (8, 29.5), (10, 23.5), (12, 19.5), (14, 16.5), (16, 15.0), (18.25, 13.5), (20.5, 12.5), (22.9, 20.0), (26.5, 23.0), (30.1, 14.0), (32.5, 5.0), (37, 0.0)],
    ("R", "arm_down"): [(2, -26.5), (4, -25.5), (6, -25.0), (8, -24.0), (10, -23.0), (12, -22.0), (14, -21.0), (16, -20.5), (18.25, -19.5), (20.5, -18.5), (22.3, -16.5), (25, -7.8), (27.7, 0.8), (29.5, 3.0), (37, 0.0)],
    ("R", "arm_in"): [(2, 5.5), (4, 13.0), (6, 21.0), (8, 27.5), (10, 32.5), (12, 35.5), (14, 37.0), (16, 38.0), (18.75, 37.0), (21.5, 36.0), (23.8, 32.0), (27.25, 16.5), (30.7, 1.1), (33, -3.0), (37, 0.0)],
    ("R", "arm_turn"): [(2, 5.5), (4, -3.8), (6, -14.0), (8, -23.5), (10, -31.0), (12, -36.5), (14, -39.5), (16, -41.0), (18.25, -41.5), (20.5, -42.0), (22.7, -37.5), (26, -21.0), (29.3, -4.4), (31.5, 0.0), (37, 0.0)],
    ("R", "wrist"): [(2, -20.5), (4, -26.0), (6, -36.0), (8, -50.0), (10, -66.0), (12, -83.5), (14, -99.0), (16, -109.0), (18.25, -108.5), (20.5, -108.0), (22.8, -86.0), (26.25, -40.0), (29.7, -6.8), (32, 2.0), (37, 0.0)],
    ("R", "hand_roll"): [(2, 3.8), (4, 12.0), (6, 21.5), (8, 30.5), (10, 37.0), (12, 41.5), (14, 44.5), (16, 46.0), (18.25, 47.0), (20.5, 48.0), (22.7, 38.5), (26, 18.0), (29.3, 3.8), (31.5, 0.0), (37, 0.0)],
    ("R", "hand_tilt"): [(2, -0.6), (4, -2.0), (6, -3.7), (8, -5.6), (10, -7.2), (12, -8.5), (14, -9.5), (16, -10.0), (18.25, -10.0), (20.5, -10.0), (22.7, -8.0), (26, -3.8), (29.3, -0.8), (31.5, 0.0), (37, 0.0)],
    ("R", "shoulder"): [(2, 1.5), (4, 4.8), (6, 8.5), (8, 12.0), (10, 14.5), (12, 16.5), (14, 17.5), (16, 18.0), (19, 19.0), (22, 19.5), (23.9, 17.5), (26.75, 9.8), (29.6, 2.0), (31.5, 0.0), (37, 0.0)],
    ("L", "swing"): [(2.12, -35.0), (4.25, -38.5), (6.38, -43.0), (8.5, -48.0), (10.62, -53.5), (12.75, -59.0), (14.88, -63.0), (17, -65.5), (19, -66.0), (21, -66.5), (23.4, -59.0), (27, -30.0), (30.6, -1.5), (33, 6.0), (37, 0.0)],
    ("L", "elbow"): [(2.12, 52.5), (4.25, 46.5), (6.38, 39.0), (8.5, 32.0), (10.62, 25.5), (12.75, 21.0), (14.88, 18.0), (17, 16.5), (19.5, 15.0), (22, 14.0), (24.4, 21.5), (28, 24.0), (31.6, 15.0), (34, 6.0), (37, 0.0)],
    ("L", "arm_down"): [(2.12, -5.6), (4.25, -7.1), (6.38, -9.2), (8.5, -12.0), (10.62, -14.5), (12.75, -17.0), (14.88, -19.0), (17, -20.0), (19.5, -19.0), (22, -18.0), (23.8, -16.0), (26.5, -7.5), (29.2, 0.8), (31, 3.0), (37, 0.0)],
    ("L", "arm_in"): [(2.12, 7.3), (4.25, 14.0), (6.38, 21.5), (8.5, 28.0), (10.62, 33.0), (12.75, 35.5), (14.88, 37.5), (17, 38.0), (20, 37.0), (23, 36.0), (25.3, 32.0), (28.75, 16.5), (32.2, 1.1), (34.5, -3.0), (37, 0.0)],
    ("L", "arm_turn"): [(2.12, 13.0), (4.25, 2.3), (6.38, -10.0), (8.5, -21.0), (10.62, -30.0), (12.75, -36.0), (14.88, -39.5), (17, -41.5), (19.5, -42.0), (22, -42.5), (24.2, -38.0), (27.5, -21.0), (30.8, -4.4), (33, 0.0), (37, 0.0)],
    ("L", "wrist"): [(2.12, 18.0), (4.25, 9.5), (6.38, -4.9), (8.5, -24.5), (10.62, -48.0), (12.75, -73.0), (14.88, -95.5), (17, -110.0), (19.5, -109.5), (22, -109.0), (24.3, -86.5), (27.75, -39.5), (31.2, -6.0), (33.5, 3.0), (37, 0.0)],
    ("L", "hand_roll"): [(2.12, 3.7), (4.25, 12.0), (6.38, 21.0), (8.5, 29.5), (10.62, 36.0), (12.75, 40.5), (14.88, 43.0), (17, 44.5), (19.5, 45.5), (22, 46.5), (24.2, 37.0), (27.5, 17.5), (30.8, 3.7), (33, 0.0), (37, 0.0)],
    ("L", "hand_tilt"): [(2.12, -0.6), (4.25, -2.0), (6.38, -3.7), (8.5, -5.6), (10.62, -7.2), (12.75, -8.5), (14.88, -9.5), (17, -10.0), (19.5, -10.0), (22, -10.0), (24.2, -8.0), (27.5, -3.8), (30.8, -0.8), (33, 0.0), (37, 0.0)],
    ("L", "shoulder"): [(2.12, 1.9), (4.25, 6.1), (6.38, 11.0), (8.5, 15.0), (10.62, 18.5), (12.75, 21.0), (14.88, 22.5), (17, 23.0), (20.25, 24.0), (23.5, 24.5), (25.4, 22.0), (28.25, 12.0), (31.1, 2.5), (33, 0.0), (37, 0.0)],
}


def cast_adds(t):
    """What the cast adds to the stand at share t of its loop."""
    turn = 2.0 * math.pi * t
    adds = {
        "chest": CAST_CHEST + 1.5 * math.sin(turn + 0.6),
        "twist": 3.0 * math.sin(turn + 1.3),
        "look": 1.0 * math.sin(turn + 1.0),
        "nod": CAST_NOD + 1.5 * math.sin(turn + 2.2),
        "tilt": 1.5 * math.sin(turn + 3.0),
    }
    for side in ("L", "R"):
        across, way, start = CAST_CIRCLE[side]
        at = way * turn + start
        arm = CAST_ARMS[side]
        adds[(side, "swing")] = arm["swing"] + across * math.sin(at)
        adds[(side, "arm_down")] = arm["arm_down"] + across * math.cos(at)
        adds[(side, "elbow")] = arm["elbow"] + 0.8 * across * math.sin(at + 1.0)
        adds[(side, "arm_in")] = arm["arm_in"]
        adds[(side, "arm_turn")] = arm["arm_turn"] + 0.5 * across * math.cos(at + 0.5)
        adds[(side, "wrist")] = arm["wrist"] + across * math.sin(at + 2.0)
        adds[(side, "hand_roll")] = 0.0
        adds[(side, "hand_tilt")] = 0.0
        adds[(side, "shoulder")] = 0.0
    return adds


def key_cast(rig, rest, frame, t):
    key_pose(rig, rest, frame, over_pose(cast_adds(t)))


def clear_arms(rig, rest, frame, pose):
    """Keep the arms out of the body: an arm that goes into it is drawn out (less `arm_in`)
    only as far as that frame needs. The release's arms pass close in front of his chest, where
    one can graze it; this lets them come as close as the body allows. Found by stepping out,
    then halving the step."""
    for side in ("L", "R"):
        f = dict(pose[side])

        def clear_at(back):
            f["arm_in"] = pose[side]["arm_in"] - back
            key_one_arm(rig, frame, side, f)
            bpy.context.view_layer.update()
            return rest.measure.arm_clip(side)[0] <= 0.0

        if clear_at(0.0):
            continue
        inside, outside = 0.0, 0.0
        for _ in range(30):
            outside += 3.0
            if clear_at(outside):
                break
        for _ in range(10):
            mid = 0.5 * (inside + outside)
            if clear_at(mid):
                outside = mid
            else:
                inside = mid
        clear_at(outside)


def key_cast_release(rig, rest, frame, t):
    s = t * CAST_RELEASE_FRAMES
    pose = CAST_RELEASE_LINE(s)
    key_pose(rig, rest, frame, pose)
    clear_arms(rig, rest, frame, pose)


def cast_release_tables():
    """The release's tables: each begins where the cast's loop does."""
    first = cast_adds(0.0)
    assert set(first) == set(CAST_RELEASE), "the release must bring home every part the cast moves"
    return {part: [(0, first[part])] + rows for part, rows in CAST_RELEASE.items()}


CAST_RELEASE_LINE = over_line(cast_release_tables())


# ---- the list -------------------------------------------------------------------------------
# name -> frames in one pass of the clip, frames between keys, whether it loops (its last key
# then equals its first), where the knees aim and the per-frame keyer. A clip that moves the
# body over the ground also has its gait, and `from_speed`: the game plays the clip with the
# highest `from_speed` the body's speed has reached (metres a second). The run takes over
# from the walk at 2 m/s, where each is as far from its own pace as the other: the walk at
# twice its rate (4.7 steps a second), the run at four fifths of its own (1.5).
#
# A clip that does not loop is a one-shot: the game plays it once over the movement (the
# wind-up, the jump and the landing), and `kind` says which of the build's checks it gets.
# A one-shot `of_gait` is that gait's own jump: it begins in the gait's pose at frame
# `leaves_at` of the gait and ends in its pose at frame `lands_at`, and the game plays it,
# in place of `jump`, for a jump out of that gait. A one-shot with `from_idle` and `to_idle`
# is something he does while standing: it is those two loops' length, the first exactly for
# its first `edge` frames and the second for its last, and the game plays it between them now
# and then. With two different stands it is a shift of weight; with the same one, a look.
# A loop `turned_of` a gait is that gait run `turned` degrees to the left of the way he faces
# (to his right, less than 0): the game plays the one whose way is nearest the way the body
# moves, at the gait's own pace, and backward for a body going the other way.
# A loop that `turns` is a turn on the spot: the game plays it while a standing body is
# turned that way, at the rate that brings the body `turns` degrees round (to his left;
# less than 0, to his right) in one loop. `lifts` is the share of the loop at which each
# foot leaves the ground; it is down again 1 - TURN_PLANTED of the loop later.
# A one-shot that `closes` a turn ends it: it begins in the turn's pose at share `at` of its
# loop, steps the feet home, and ends in the first pose of `stand`. The game plays the one
# whose `at` is nearest where the turning stopped, then that stand.
# A clip `over` a stand is never played whole: the game lays its upper body (OVER_BONES) over
# the clip the body is playing, as a change from that stand's first pose. `strike` is the
# frame its blow lands. One that begins in another such clip's first pose says so (`from`).
# ---- riding -----------------------------------------------------------------------------------
# The user, 2026-12-14, the riding pose: he sits astride a mount. The mount is drawn under the
# body by the game (the flying mounts of player flight: the rider's feet are the mount's origin),
# so the clip sits him on a saddle whose top is RIDE_SEAT under the soles' ground: the hips down
# onto it, the knees out over it and bent, the feet hanging in the stirrups at its sides, the
# trunk leaning a little forward and the hands forward and low on the reins, one a little ahead
# of the other. `ride` is sitting still; `ride_move`, carried along, leans further in with the
# hands lower. Each loop breathes and sways with the mount, so nothing holds still. The saddle's
# numbers are placeholders until a mount model is fitted to them (the notes carry them).
RIDE_SEAT = -0.06             # metres the saddle's top is under the soles' ground (the mount's origin)
RIDE_WIDTH = 0.42             # metres across the saddle where the knees grip it (his legs are short)
RIDE_FRAMES = IDLE_FRAMES     # one breath a loop, as the stand
RIDE_SINK = -0.40             # the hips down onto the saddle
RIDE_AFT = 0.02
RIDE_FEET = {
    "L": {"track": 0.27, "across": 0.0, "fwd": 0.030, "lift": -0.22, "out": 12.0, "pitch": 8.0, "toes": 0.0},
    "R": {"track": 0.27, "across": 0.0, "fwd": 0.045, "lift": -0.22, "out": 14.0, "pitch": 10.0, "toes": 0.0},
}
RIDE_AIMS = {"L": (3.0, 2.5, 0.8), "R": (3.1, 2.5, 0.7)}      # the knees out over the saddle
RIDE_ARMS = {      # on the reins: low and forward in front of him, not a mirror of each other
    "L": {"arm_down": 34.0, "arm_in": 2.0, "swing": -34.0, "elbow": 58.0, "wrist": 12.0, "arm_turn": 21.0},
    "R": {"arm_down": 36.0, "arm_in": 0.0, "swing": -28.0, "elbow": 64.0, "wrist": 8.0, "arm_turn": 25.0},
}
RIDE_MOVE = {"lean": 9.0, "nod": -7.0, "swing": -6.0, "elbow": -10.0, "sink": 0.02}   # carried along


def ride_pose(t, go=0.0):
    """Astride the saddle at share t of the loop; `go` 1 when carried along (leaning in)."""
    turn = 2.0 * math.pi * t
    breath = math.sin(turn)
    after = math.sin(turn - 0.5)
    sway = math.sin(turn + 1.0)               # side to side once a loop
    bob = math.sin(2.0 * turn)                # up and down twice
    look = math.sin(turn + 4.0) + 0.3 * math.sin(2.0 * turn + 1.0)
    pose = {
        "shift": 0.006 * sway, "aft": RIDE_AFT, "sink": RIDE_SINK + 0.004 * bob + RIDE_MOVE["sink"] * go,
        "roll": 1.6 * sway, "lean": 8.0 + RIDE_MOVE["lean"] * go + 0.8 * bob,
        "hips": 0.0, "turn": 0.0, "twist": 1.0 * math.sin(turn + 2.5),
        "chest": 2.0 - IDLE_CHEST * breath,
        "look": IDLE_LOOK * look / 1.3 * (1.0 - 0.5 * go),
        "nod": -5.0 + RIDE_MOVE["nod"] * go + 1.0 * after,
    }
    for side, sign in (("L", 1.0), ("R", -1.0)):
        aim = RIDE_AIMS[side]
        arm = RIDE_ARMS[side]
        pose[side] = dict(arm, **RIDE_FEET[side], aim_x=aim[0], aim_y=aim[1], aim_z=aim[2])
        # the hands give with the mount's sway, each its own way
        pose[side]["swing"] = arm["swing"] + RIDE_MOVE["swing"] * go + 1.5 * math.sin(turn + (0.3 if side == "L" else 1.9))
        pose[side]["elbow"] = arm["elbow"] + RIDE_MOVE["elbow"] * go + 2.0 * math.sin(turn + (1.2 if side == "L" else 2.8))
        pose[side]["arm_down"] = arm["arm_down"] + 1.0 * sign * sway
    return pose


def key_ride(rig, rest, frame, t):
    key_pose(rig, rest, frame, ride_pose(t))


def key_ride_move(rig, rest, frame, t):
    key_pose(rig, rest, frame, ride_pose(t, 1.0))


CLIPS = {
    "idle": {"frames": IDLE_FRAMES, "step": 2, "loop": True, "knee_aim": IDLE_KNEE_AIM,
             "key": key_idle, "kind": "idle"},
    "ride": {"frames": RIDE_FRAMES, "step": 2, "loop": True, "knee_aim": IDLE_KNEE_AIM,
             "key": key_ride, "kind": "ride", "ride": "still"},
    "ride_move": {"frames": RIDE_FRAMES, "step": 2, "loop": True, "knee_aim": IDLE_KNEE_AIM,
                  "key": key_ride_move, "kind": "ride", "ride": "moving"},
    "combat": {"frames": IDLE_FRAMES, "step": 2, "loop": True, "knee_aim": IDLE_KNEE_AIM,
               "key": key_combat, "kind": "idle", "combat": True},
    "cast_stance": {"frames": IDLE_FRAMES, "step": 2, "loop": True, "knee_aim": IDLE_KNEE_AIM,
                    "key": key_cast_stance, "kind": "idle", "casting": True},
    "crouch": {"frames": IDLE_FRAMES, "step": 2, "loop": True, "knee_aim": IDLE_KNEE_AIM,
               "key": key_crouch, "kind": "idle", "crouched": True},
    "crouch_run": {"frames": CROUCH_RUN.frames, "step": 1, "loop": True, "knee_aim": CROUCH_KNEE_AIM,
                   "key": key_gait(CROUCH_RUN), "gait": CROUCH_RUN, "from_speed": 0.0, "crouched": True},
    # set aside for the Sneak skill: the game plays neither until it is built
    "swim": {"frames": SWIM_FRAMES, "step": 1, "loop": True, "knee_aim": IDLE_KNEE_AIM,
             "key": key_swim, "kind": "swim"},
    "swim_back": {"frames": BACK_FRAMES, "step": 1, "loop": True, "knee_aim": IDLE_KNEE_AIM,
                  "key": key_back, "kind": "swim"},
    "swim_tread": {"frames": TREAD_FRAMES, "step": 1, "loop": True, "knee_aim": IDLE_KNEE_AIM,
                   "key": key_tread, "kind": "swim"},
    "sneak": {"frames": IDLE_FRAMES, "step": 2, "loop": True, "knee_aim": IDLE_KNEE_AIM,
              "key": key_sneak, "kind": "idle", "sneak": True},
    "sneak_run": {"frames": SNEAK_RUN.frames, "step": 1, "loop": True, "knee_aim": SNEAK_KNEE_AIM,
                  "key": key_gait(SNEAK_RUN), "gait": SNEAK_RUN, "from_speed": 0.0, "sneak": True},
    "idle_r": {"frames": IDLE_FRAMES, "step": 2, "loop": True, "knee_aim": IDLE_KNEE_AIM,
               "key": key_idle_r, "kind": "idle"},
    "idle_shift_r": {"frames": IDLE_FRAMES, "step": 2, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                     "key": key_idle_shift(False), "kind": "stand",
                     "from_idle": "idle", "to_idle": "idle_r", "edge": SHIFT_EDGE},
    "idle_shift_l": {"frames": IDLE_FRAMES, "step": 2, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                     "key": key_idle_shift(True), "kind": "stand",
                     "from_idle": "idle_r", "to_idle": "idle", "edge": SHIFT_EDGE},
    "idle_look_long": {"frames": IDLE_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                       "key": key_idle_look(LOOK_LONG, False), "kind": "stand",
                       "from_idle": "idle", "to_idle": "idle", "edge": LOOK_EDGE},
    "idle_look_twice": {"frames": IDLE_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                        "key": key_idle_look(LOOK_TWICE, False), "kind": "stand",
                        "from_idle": "idle", "to_idle": "idle", "edge": LOOK_EDGE},
    "idle_r_look_long": {"frames": IDLE_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                         "key": key_idle_look(LOOK_LONG, True), "kind": "stand",
                         "from_idle": "idle_r", "to_idle": "idle_r", "edge": LOOK_EDGE},
    "idle_r_look_twice": {"frames": IDLE_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                          "key": key_idle_look(LOOK_TWICE, True), "kind": "stand",
                          "from_idle": "idle_r", "to_idle": "idle_r", "edge": LOOK_EDGE},
    "walk": {"frames": WALK.frames, "step": 1, "loop": True, "knee_aim": KNEE_AIM,
             "key": key_gait(WALK), "gait": WALK, "from_speed": 0.0},
    "run": {"frames": RUN.frames, "step": 1, "loop": True, "knee_aim": KNEE_AIM,
            "key": key_gait(RUN), "gait": RUN, "from_speed": 2.0},
    "run_left": {"frames": RUN.frames, "step": 1, "loop": True, "knee_aim": KNEE_AIM,
                 "key": key_gait(RUN, 90.0), "kind": "turned", "turned_of": "run", "turned": 90.0},
    "run_right": {"frames": RUN.frames, "step": 1, "loop": True, "knee_aim": KNEE_AIM,
                  "key": key_gait(RUN, -90.0), "kind": "turned", "turned_of": "run", "turned": -90.0},
    "run_fwd_left": {"frames": RUN.frames, "step": 1, "loop": True, "knee_aim": KNEE_AIM,
                     "key": key_gait(RUN, 45.0), "kind": "turned", "turned_of": "run", "turned": 45.0},
    "run_fwd_right": {"frames": RUN.frames, "step": 1, "loop": True, "knee_aim": KNEE_AIM,
                      "key": key_gait(RUN, -45.0), "kind": "turned", "turned_of": "run", "turned": -45.0},
    "turn_left": {"frames": TURN_FRAMES, "step": 1, "loop": True, "knee_aim": IDLE_KNEE_AIM,
                  "key": key_turn(False), "kind": "turn", "turns": TURN_PER_LOOP,
                  "lifts": {"L": 0.0, "R": 0.5}},
    "turn_right": {"frames": TURN_FRAMES, "step": 1, "loop": True, "knee_aim": IDLE_KNEE_AIM,
                   "key": key_turn(True), "kind": "turn", "turns": -TURN_PER_LOOP,
                   "lifts": {"R": 0.0, "L": 0.5}},
    "sit_down": {"frames": SIT_DOWN_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                 "key": key_sit_down, "kind": "sit", "seated": (beat_frame(SIT_DOWN_SEATED, SIT_DOWN_BEATS, SIT_DOWN_FRAMES), SIT_DOWN_FRAMES),
                 "planted": [(beat_frame(SIT_DOWN_HAND[-1][0], SIT_DOWN_BEATS, SIT_DOWN_FRAMES), SIT_DOWN_FRAMES)]},
    "sit_idle": {"frames": IDLE_FRAMES, "step": 2, "loop": True, "knee_aim": IDLE_KNEE_AIM,
                 "key": key_sit_idle, "kind": "seat", "seated": (0, IDLE_FRAMES), "planted": [(0, IDLE_FRAMES)]},
    "stand_up": {"frames": STAND_UP_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                 "key": key_stand_up, "kind": "sit", "seated": (0, beat_frame(STAND_UP_SEATED, STAND_UP_BEATS, STAND_UP_FRAMES)),
                 "planted": [(0, beat_frame(STAND_UP_HAND[1][0], STAND_UP_BEATS, STAND_UP_FRAMES))]},
    "sit_look_round": {"frames": IDLE_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                       "key": key_seat_fidget(SIT_LOOK_ROUND), "kind": "seat", "seated": (0, IDLE_FRAMES),
                       "planted": [(0, IDLE_FRAMES)],
                       "from_idle": "sit_idle", "to_idle": "sit_idle", "edge": LOOK_EDGE},
    "sit_look_up": {"frames": IDLE_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                    "key": key_seat_fidget(SIT_LOOK_UP), "kind": "seat", "seated": (0, IDLE_FRAMES),
                    "planted": [(0, IDLE_FRAMES)],
                    "from_idle": "sit_idle", "to_idle": "sit_idle", "edge": LOOK_EDGE},
    "death": {"frames": DEATH_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
              "key": key_death, "kind": "death", "seated": (DEATH_SEAT, DEATH_FALLS_TO)},
    "death_fwd": {"frames": DEATH_FWD_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                  "key": key_death_fwd, "kind": "death", "seated": (DEATH_FWD_DOWN, DEATH_FWD_STILL),
                  "on_feet": True},
    "swing_r": {"frames": SWING_R_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                "key": key_guarded(SWING_R, "L", SWING_R_FRAMES, SWING_R_STRIKE), "guard": "L", "kind": "over", "over": "idle",
                "strike": SWING_R_STRIKE, "hand": "main", "share": 0.45},
    "swing_r_hack": {"frames": SWING_R_HACK_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                     "key": key_guarded(SWING_R_HACK, "L", SWING_R_HACK_FRAMES, SWING_R_HACK_STRIKE), "guard": "L", "kind": "over", "over": "idle",
                     "strike": SWING_R_HACK_STRIKE, "hand": "main", "share": 0.40},
    "swing_r_over": {"frames": SWING_R_OVER_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                     "key": key_over(SWING_R_OVER, SWING_R_OVER_FRAMES), "kind": "over", "over": "idle",
                     "strike": SWING_R_OVER_STRIKE, "hand": "main", "share": 0.15},
    "swing_l": {"frames": SWING_L_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                "key": key_guarded(SWING_L, "R", SWING_L_FRAMES, SWING_L_STRIKE), "guard": "R", "kind": "over", "over": "idle",
                "strike": SWING_L_STRIKE, "hand": "off", "share": 0.6},
    "swing_l_hook": {"frames": SWING_L_HOOK_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                     "key": key_guarded(SWING_L_HOOK, "R", SWING_L_HOOK_FRAMES, SWING_L_HOOK_STRIKE), "guard": "R", "kind": "over", "over": "idle",
                     "strike": SWING_L_HOOK_STRIKE, "hand": "off", "share": 0.4},
    "step_r": {"frames": SWING_R_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
        "key": key_step(SWING_R_FRAMES, "chop"), "kind": "step", "step_for": "swing_r", "step_kind": "chop"},
    "step_r_hack": {"frames": SWING_R_HACK_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
        "key": key_step(SWING_R_HACK_FRAMES, "hack"), "kind": "step", "step_for": "swing_r_hack", "step_kind": "hack"},
    "step_r_over": {"frames": SWING_R_OVER_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
        "key": key_step(SWING_R_OVER_FRAMES, "over"), "kind": "step", "step_for": "swing_r_over", "step_kind": "over"},
    "step_l": {"frames": SWING_L_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
        "key": key_step(SWING_L_FRAMES, "thrust"), "kind": "step", "step_for": "swing_l", "step_kind": "thrust"},
    "step_l_hook": {"frames": SWING_L_HOOK_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
        "key": key_step(SWING_L_HOOK_FRAMES, "hook"), "kind": "step", "step_for": "swing_l_hook", "step_kind": "hook"},
    "hit": {"frames": HIT_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
            "key": key_over(HIT, HIT_FRAMES), "kind": "over", "over": "idle", "hit": "light"},
    "hit_b": {"frames": HIT_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
              "key": key_over(HIT_B, HIT_FRAMES), "kind": "over", "over": "idle", "hit": "light"},
    "hit_hard": {"frames": HIT_HARD_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                 "key": key_over(HIT_HARD, HIT_HARD_FRAMES), "kind": "over", "over": "idle", "hit": "hard"},
    "hit_guard": {"frames": HIT_GUARD_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                  "key": key_over(HIT_GUARD, HIT_GUARD_FRAMES, combat_pose(0.0)), "kind": "over",
                  "over": "combat", "hit": "guard_light"},
    "hit_guard_b": {"frames": HIT_GUARD_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                    "key": key_over(HIT_GUARD_B, HIT_GUARD_FRAMES, combat_pose(0.0)), "kind": "over",
                    "over": "combat", "hit": "guard_light"},
    "hit_guard_hard": {"frames": HIT_GUARD_HARD_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                       "key": key_over(HIT_GUARD_HARD, HIT_GUARD_HARD_FRAMES, combat_pose(0.0)), "kind": "over",
                       "over": "combat", "hit": "guard_hard"},
    "shoot": {"frames": SHOOT_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
              "key": key_over(SHOOT, SHOOT_FRAMES, exact=("R",)), "kind": "over", "over": "idle", "strike": SHOOT_RELEASE},
    "shoot_stance": {"frames": SHOOT_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                     "key": key_shoot_stance, "kind": "land", "step_for": "shoot"},
    "cast": {"frames": CAST_FRAMES, "step": 1, "loop": True, "knee_aim": IDLE_KNEE_AIM,
             "key": key_cast, "kind": "over", "over": "idle"},
    "cast_release": {"frames": CAST_RELEASE_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
                     "key": key_cast_release, "kind": "over",
                     "over": "idle", "from": "cast"},
    "windup": {"frames": WINDUP_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
               "key": key_windup, "kind": "land"},
    "jump": {"frames": JUMP_FRAMES, "step": 1, "loop": False, "knee_aim": KNEE_AIM,
             "key": key_jump, "kind": "air"},
    "fall": {"frames": FALL_FRAMES, "step": 2, "loop": True, "knee_aim": KNEE_AIM,
             "key": key_fall, "kind": "air"},
    "land": {"frames": LAND_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
             "key": key_land, "kind": "land"},
    "run_jump_l": {"frames": RUN_JUMP_FRAMES, "step": 1, "loop": False, "knee_aim": KNEE_AIM,
                   "key": key_run_jump(False), "kind": "air", "of_gait": "run",
                   "leaves_at": LEAP_FROM_FRAME, "lands_at": 0},
    "run_jump_r": {"frames": RUN_JUMP_FRAMES, "step": 1, "loop": False, "knee_aim": KNEE_AIM,
                   "key": key_run_jump(True), "kind": "air", "of_gait": "run",
                   "leaves_at": LEAP_FROM_FRAME - RUN.frames // 2, "lands_at": RUN.frames // 2},
}

for _close in range(TURN_CLOSES):
    for _turn, _mirrored, _stand in (("turn_left", False, "idle"), ("turn_right", True, "idle_r")):
        CLIPS["%s_close_%d" % (_turn, _close)] = {
            "frames": CLOSE_FRAMES, "step": 1, "loop": False, "knee_aim": IDLE_KNEE_AIM,
            "key": key_turn_close(_close / TURN_CLOSES, _mirrored), "kind": "close",
            "closes": _turn, "at": _close / TURN_CLOSES, "stand": _stand}


def build(rig):
    """Key every clip onto the rig, each in its own action on its own NLA track. Returns the
    rest measurements."""
    rest = setup(rig)
    for name, clip in CLIPS.items():
        action = rig.begin_clip(name)
        key_modes(rig, clip["knee_aim"], clip.get("turned", 0.0), rest)
        frames = clip["frames"]
        for frame in range(0, frames + 1, clip["step"]):
            clip["key"](rig, rest, frame, frame / frames)
        rig.end_clip(name, action)
    return rest
