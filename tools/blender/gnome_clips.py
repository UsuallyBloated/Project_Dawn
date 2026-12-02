# The gnome's animation clips: what each one is, in numbers, and how one frame of it is keyed.
#
# The clips are built by code on the gnome's own Rigify rig (never by hand in a .blend), so a
# clip is retuned by changing a number here and rebuilding. `build_gnome_anims.py` builds them
# and exports the game's file; `preview_gnome_anims.py` renders one to look at.
#
# The body faces -Y, its left is +X, up is +Z; lengths are metres on a body 0.98 m tall whose
# leg, hip to ankle, is 0.32 m. Angles are degrees. In a pitch, more than 0 is toes down.
#
# The run was tuned with the user over ten passes on 2026-12-01 and 12-02 (feet under the
# hips, the head nodding as each foot lands, a real arm swing, a longer stride, the push off
# the toes, the front leg kicked out and landing on its heel, the knees tracking straight
# ahead). The numbers below are that run.

import math

import bpy
from mathutils import Vector

from rigify_keys import hermite, keyed, lerp, rx, ry, rz, smooth

FPS = 30

# ---- the rig's own measurements, taken on the rest pose -------------------------------------


class Rest:
    """What the clips need to know about the body as it stands at rest."""

    def __init__(self, rig):
        self.ankle_x = abs(rig.world("DEF-foot.L").x)              # how wide the rest pose stands
        self.leg = ((rig.world("DEF-thigh.L") - rig.world("DEF-shin.L")).length
                    + (rig.world("DEF-shin.L") - rig.world("DEF-foot.L")).length)
        self.toe_joint = rig.world("DEF-foot.L") - rig.world("DEF-toe.L")   # joint -> ankle
        self.head_top = rig.world("DEF-spine.006", True).z


def setup(rig):
    """Rest pose, the limbs driven the way the clips key them, and the rest measurements."""
    rig.reset_pose()
    for side in ("L", "R"):
        rig.bones["upper_arm_parent." + side]["IK_FK"] = 1.0     # arms by rotation
        rig.bones["thigh_parent." + side]["IK_FK"] = 0.0         # legs by a foot target
        rig.bones["thigh_parent." + side]["pole_vector"] = True  # knees aim at a target of their own
        rig.bones["thigh_parent." + side]["pole_parent"] = 0     # which stays put in the world
    bpy.context.view_layer.update()
    return Rest(rig)


def key_modes(rig, knee_aim):
    """Key the limb switches into the clip, and aim each knee: `knee_aim` is how far off the
    centre line, how far ahead and how high the point each knee points at is. Without an aim
    of its own a knee follows the pelvis as it turns, and the leg bows in and out."""
    for side, sign in (("L", 1.0), ("R", -1.0)):
        rig.key_prop("upper_arm_parent." + side, "IK_FK", 1.0)
        rig.key_prop("thigh_parent." + side, "IK_FK", 0.0)
        rig.key_prop("thigh_parent." + side, "pole_vector", True)
        rig.key_prop("thigh_parent." + side, "pole_parent", 0)
        rig.key_at("thigh_ik_target." + side, 0,
                   (sign * knee_aim[0], -knee_aim[1], knee_aim[2]))


# ---- the foot, measured on the rest pose (+Y is backward) -----------------------------------
# The joint between the toes and the foot is the head of the toe bone; the toes' front edge is
# the front of their mesh, at the sole. A heel lift hinged anywhere else lifts the toes.
JOINT_TO_ANKLE = Vector((0.0, 0.039, 0.062))   # from that joint back and up to the ankle
EDGE_TO_JOINT = Vector((0.0, 0.100, 0.033))    # from the toes' front edge back and up to the joint
HEEL = Vector((0.0, -0.036, 0.094))            # from the heel's back corner, at the sole, to the ankle

# ---- the run --------------------------------------------------------------------------------
RUN_FRAMES = 16               # one cycle: a left step and a right step
STANCE = 0.34                 # share of the cycle a foot is on the ground (under half: a run)
REACH_FRONT, REACH_BACK = 0.20, -0.23    # where the planted foot is as it lands and as it leaves
# The leading leg kicks out before it lands: late in the swing the foot goes further forward
# than its landing spot, and up, then is drawn back and down onto that spot.
REACH_OUT = 0.09              # metres past where the swing would otherwise have the foot
REACH_FROM = 0.55             # share of the swing at which the kick begins
KICK_LIFT = 0.022             # metres the foot rises with the kick: the leg swings out, not down
LAND_SPEED = 0.68             # share of the ground's speed the foot has taken up as it lands
SWING_LIFT = 0.11
SWING_PEAK = 0.6              # under 1: the foot is highest early, behind the body
KICK_BACK = 68.0              # toes down at the top of the swing behind
HIP_TURN = 11.0               # the pelvis turns the leading hip forward
LEAN = 13.0                   # the trunk leans into the run
BOB_MID, BOB = -0.027, 0.022  # the body's height: its middle, and how far either side
BOB_LATE = 0.02               # share of a cycle the top of the rise comes after mid-flight,
                              # which has the body higher as the foot lands than as it leaves
RUN_KNEE_AIM = (0.060, 5.0, 0.22)        # far enough ahead that the knees point straight forward
# Landing: on the heel, toes up, then a roll flat.
HEEL_LAND = 24.0              # degrees the toes are up as the heel touches
HEEL_ROLL = 0.28              # share of the time on the ground the foot takes to roll flat
TOES_UP_BY = 0.93             # share of the swing by which the toes are up for the landing
# The push, in shares of the time a foot is on the ground.
HEEL_OFF = 0.36               # the heel starts to lift; the toes stay flat on the ground
BEND_FULL = 0.95              # the joint between the toes and the foot has bent all it will
TOE_BEND = 58.0               # how far that joint bends
TIP_FROM, TIP_UP = 0.78, 20.0 # the last of the push tips the toes up onto their front edge
BEND_GONE = 0.2               # share of the swing over which the toes straighten again
# How far an ankle is from the body's centre line. The rest pose stands wide (0.129 m, the
# legs splayed out from hips 0.065 m off centre); a run lands its feet under the hips.
TRACK = 0.055                 # planted
TRACK_SWING = 0.066           # a little wider in the air, to pass the planted leg
SWAY = 0.009                  # the body shifts over the planted foot
# The head and chest give a little as each foot lands, the head a moment after the chest.
HEAD_NOD = 4.5                # degrees, chin down
CHEST_GIVE = 1.5
HEAD_LAG, CHEST_LAG = 0.24, 0.14         # shares of a step (half a cycle) after the footfall
# The arms. Swing is the upper arm about the shoulder in the chest's own frame (the chest
# leans about 15 forward, so 30 back here is 45 back to the eye); more than 0 is back. The
# arms are short and the head is big: a forward swing past about 35 with a tight elbow puts
# the hand in the face, so the forward hand stops at the chest, under the chin.
ARM_BACK, ARM_FRONT = 30.0, -35.0
ELBOW_BACK, ELBOW_FRONT = 48.0, 80.0     # the bend: loose behind, tight in front
ELBOW_LAG = 0.06              # share of a cycle the elbow runs behind the shoulder
WRIST_LAG = 0.07              # and the hand behind the forearm
WRIST_MAX = 14.0
ARM_DOWN = 34.0               # from the A-pose rest (44 out from straight down) to hanging
ELBOW_OUT = 6.0               # the elbow flares clear of the ribs and hip on the back swing
ARM_IN = 4.0                  # the whole arm turns toward the centre line in front
TWIST_BACK, TWIST_FRONT = 4.0, 14.0      # the forearm points in across the chest in front

# Metres a second the ground passes under the planted foot when the clip plays at its own
# rate. The game plays the clip faster or slower by the body's real speed over this.
RUN_GROUND_SPEED = (REACH_FRONT - REACH_BACK) / STANCE * FPS / RUN_FRAMES


def heel_shift(pitch):
    """Where the ankle goes, (forward, up), when the foot stands on its heel's back corner
    with the toes up."""
    moved = rx(pitch) @ HEEL - HEEL
    return -moved.y, moved.z


def push_shift(bend, tip):
    """Where the ankle goes, (forward, up), when the toes tip up by `tip` about their front
    edge and the foot folds a further `bend` at the joint behind them."""
    moved = (rx(tip) @ EDGE_TO_JOINT - EDGE_TO_JOINT
             + rx(tip + bend) @ JOINT_TO_ANKLE - JOINT_TO_ANKLE)
    return -moved.y, moved.z


def stance_state(s):
    """(forward, lift, foot pitch, toes' pitch) of the ankle at share s of the time on the
    ground. Lands on the heel, rolls flat, then pushes: the heel comes up about the toe joint
    while the toes lie flat, and at the end the toes tip up onto their front edge."""
    fwd = lerp(REACH_FRONT, REACH_BACK, s)
    if s < HEEL_ROLL:
        pitch = -HEEL_LAND * 0.5 * (1.0 + math.cos(math.pi * s / HEEL_ROLL))
        df, dz = heel_shift(pitch)
        return fwd + df, dz, pitch, pitch
    bend = TOE_BEND * smooth((s - HEEL_OFF) / (BEND_FULL - HEEL_OFF))
    tip = TIP_UP * max(0.0, (s - TIP_FROM) / (1.0 - TIP_FROM)) ** 1.6
    df, dz = push_shift(bend, tip)
    return fwd + df, dz, tip + bend, tip


def foot_state(phi):
    """(forward, lift, pitch, toes' pitch, track) of an ankle at phase phi of the run."""
    phi %= 1.0
    if phi < STANCE:
        fwd, lift, pitch, toes = stance_state(phi / STANCE)
        return fwd, lift, pitch, toes, TRACK
    s = (phi - STANCE) / (1.0 - STANCE)
    f0, z0, p0, t0 = stance_state(1.0)
    f1, z1, p1, _ = stance_state(0.0)
    # The ankle leaves the ground at the speed it had on it, so it goes on backward for a
    # moment after the push. How hard it is drawn back before it lands is set, not read off
    # the way the foot rolls flat: it decides how far the kick goes, and the two should not
    # move each other.
    eps = 1e-4
    per_swing = (1.0 - STANCE) / STANCE
    m0 = (f0 - stance_state(1.0 - eps)[0]) / eps * per_swing
    m1 = LAND_SPEED * (REACH_BACK - REACH_FRONT) * per_swing
    late = max(0.0, (s - REACH_FROM) / (1.0 - REACH_FROM))
    kick = math.sin(math.pi * late) ** 2
    fwd = hermite(f0, m0, f1, m1, s) + REACH_OUT * kick
    lift = lerp(z0, z1, s) + SWING_LIFT * math.sin(math.pi * s ** SWING_PEAK) + KICK_LIFT * kick
    pitch = keyed([(0.0, p0), (0.25, KICK_BACK), (0.62, 10.0), (TOES_UP_BY, p1), (1.0, p1)], s)
    track = TRACK + (TRACK_SWING - TRACK) * math.sin(math.pi * s) ** 2
    # the toes stay folded back for a moment after they leave, then fall in line with the foot
    bend = (p0 - t0) * (1.0 - smooth(s / BEND_GONE))
    return fwd, lift, pitch, pitch - bend, track


def impact(phi, lag):
    """A pulse on every footfall (two a cycle): 1.0 at `lag` of a step after the foot lands,
    sharp at the dip and flat on the way back (about -0.55 at its lowest). Smooth and looping."""
    a = 2.0 * math.pi * ((2.0 * phi) % 1.0 - lag)
    return (math.cos(a) + 0.3 * math.cos(2.0 * a)) / 1.3


def arm_state(ph):
    """(back share, swing, bend) of an arm whose own-side foot is at phase ph. The arm is all
    the way back as that foot lands in front."""
    back = 0.5 + 0.5 * math.cos(2.0 * math.pi * ph)
    late = 0.5 + 0.5 * math.cos(2.0 * math.pi * (ph - ELBOW_LAG))
    return back, lerp(ARM_FRONT, ARM_BACK, back), lerp(ELBOW_FRONT, ELBOW_BACK, late)


def key_arm(rig, side, sign, frame, down, carry, bend, wrist):
    """Key one arm from an A-pose rest. Built in order: bring the arm down (`down`), bend the
    elbow, then `carry` the whole arm (the swing from the shoulder and its turns)."""
    upper = carry @ down
    fore = carry @ rx(-bend) @ down
    hand = carry @ rx(-bend + wrist) @ down
    rig.key_rot("upper_arm_fk." + side, frame, upper)
    rig.key_rot("forearm_fk." + side, frame, fore, upper)
    rig.key_rot("hand_fk." + side, frame, hand, fore)


def key_run(rig, rest, frame, phi):
    c = math.cos(2.0 * math.pi * phi)                 # +1 when the left foot lands in front
    # the body: crouched a little, leaning in, highest a little after the middle of each
    # flight (a flight runs from STANCE to half the cycle)
    bob = BOB_MID + BOB * math.cos(4.0 * math.pi * (phi - 0.25 - 0.5 * STANCE - BOB_LATE))
    sway = SWAY * math.sin(2.0 * math.pi * phi)
    rig.key_loc("torso", frame, (sway, 0.0, bob))
    rig.key_rot("torso", frame, rx(LEAN))
    rig.key_rot("hips", frame, rz(-HIP_TURN * c))     # the hip of the leading leg goes forward
    # shoulders counter the hips; the chest gives a little on each footfall
    rig.key_rot("chest", frame, rz(11.0 * c) @ rx(2.0 + CHEST_GIVE * impact(phi, CHEST_LAG)))
    # eyes stay on the road; the head nods as the foot lands, a moment after the chest
    rig.key_rot("head", frame, rz(-5.0 * c) @ rx(-9.0 + HEAD_NOD * impact(phi, HEAD_LAG)))

    for side, sign, ph in (("L", 1.0, phi), ("R", -1.0, phi + 0.5)):
        fwd, lift, pitch, toes, track = foot_state(ph)
        rig.key_loc("foot_ik." + side, frame, (sign * (track - rest.ankle_x), -fwd, lift))
        rig.key_rot("foot_ik." + side, frame, rx(pitch))
        rig.key_rot("toe_ik." + side, frame, rx(toes), rx(pitch))
        # arms: opposite the legs
        back, swing, bend = arm_state(ph)
        _, swing_was, bend_was = arm_state(ph - WRIST_LAG)
        # the hand points where the forearm pointed a moment ago
        wrist = max(-WRIST_MAX, min(WRIST_MAX, (swing_was - bend_was) - (swing - bend)))
        down = ry(sign * (ARM_DOWN - ELBOW_OUT * back))
        carry = (rz(-sign * ARM_IN * (1.0 - back)) @ rx(swing)
                 @ rz(-sign * lerp(TWIST_FRONT, TWIST_BACK, back)))
        key_arm(rig, side, sign, frame, down, carry, bend, wrist)


# ---- the idle -------------------------------------------------------------------------------
# Standing and breathing: one breath a loop, the weight drifting onto one foot and back onto
# the other, the head wandering a little. A first version, 2026-12-02; not yet tuned with the
# user as the run was.
IDLE_FRAMES = 96              # 3.2 seconds
IDLE_TRACK = 0.095            # each ankle this far off the centre line (the rest pose: 0.129)
IDLE_TOES_OUT = 8.0
IDLE_DROP = -0.005            # the body sits this much under its rest height: knees not locked
IDLE_BREATH = 0.003           # and rises this much on the in-breath
IDLE_SHIFT = 0.008            # metres the body drifts over one foot, then the other
IDLE_CHEST = 1.6              # degrees the chest opens on the in-breath
IDLE_LOOK = 3.0               # degrees the head wanders to either side
IDLE_ARM_DOWN = 36.0
IDLE_ELBOW = 20.0
IDLE_KNEE_AIM = (0.45, 5.0, 0.22)        # the knees point a little out, with the toes


def key_idle(rig, rest, frame, t):
    turn = 2.0 * math.pi * t
    breath = math.sin(turn)                           # +1 at the top of the in-breath
    after = math.sin(turn - 0.5)                      # what follows the chest: head, arms
    shift = math.sin(turn + 2.2)                      # +1 with the weight over the left foot
    look = math.sin(turn + 4.0) + 0.3 * math.sin(2.0 * turn + 1.0)

    rig.key_loc("torso", frame, (IDLE_SHIFT * shift, 0.0, IDLE_DROP + IDLE_BREATH * breath))
    # the trunk leans back toward the middle as the hips drift out from under it
    rig.key_rot("torso", frame, ry(-1.2 * shift) @ rx(1.5))
    # the hip over the planted foot rides a little higher
    rig.key_rot("hips", frame, ry(-1.5 * shift))
    rig.key_rot("chest", frame, rx(-1.0 - IDLE_CHEST * breath))
    rig.key_rot("head", frame, rz(IDLE_LOOK * look / 1.3) @ rx(0.5 + 1.0 * after))

    for side, sign in (("L", 1.0), ("R", -1.0)):
        out = rz(sign * IDLE_TOES_OUT)
        rig.key_loc("foot_ik." + side, frame, (sign * (IDLE_TRACK - rest.ankle_x), 0.0, 0.0))
        rig.key_rot("foot_ik." + side, frame, out)
        rig.key_rot("toe_ik." + side, frame, out, out)
        # arms hanging, the shoulders lifting them a hair on the in-breath
        down = ry(sign * (IDLE_ARM_DOWN - 1.0 * breath))
        carry = rz(-sign * 3.0) @ rx(4.0 + 1.2 * after) @ rz(-sign * 10.0)
        key_arm(rig, side, sign, frame, down, carry, IDLE_ELBOW + 1.5 * after, 5.0)


# ---- the list -------------------------------------------------------------------------------
# name -> frames in one pass of the clip, frames between keys, whether it loops (its last key
# then equals its first), where the knees aim, the per-frame keyer, and for a clip that moves
# the body over the ground, how fast.
CLIPS = {
    "idle": {"frames": IDLE_FRAMES, "step": 2, "loop": True, "knee_aim": IDLE_KNEE_AIM,
             "key": key_idle},
    "run": {"frames": RUN_FRAMES, "step": 1, "loop": True, "knee_aim": RUN_KNEE_AIM,
            "key": key_run, "ground_speed": RUN_GROUND_SPEED},
}


def build(rig):
    """Key every clip onto the rig, each in its own action on its own NLA track. Returns the
    rest measurements."""
    rest = setup(rig)
    for name, clip in CLIPS.items():
        action = rig.begin_clip(name)
        key_modes(rig, clip["knee_aim"])
        frames = clip["frames"]
        for frame in range(0, frames + 1, clip["step"]):
            clip["key"](rig, rest, frame, frame / frames)
        rig.end_clip(name, action)
    return rest
