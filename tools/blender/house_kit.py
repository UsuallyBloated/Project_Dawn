# The town's houses, outside and in, from one set of numbers: the tall
# townhouse in its row, and the fisher's cottage on its piles. The walls and
# roofs are town_kit.py's, the rooms interior_kit.py's, what stands in them
# room_kit.py's.
#
# A townhouse is a stack of storeys, each with a room to the street, a room
# behind, and between them the stairs, one flight over another against one
# side wall, with a landing beside them. The hearths stand one over another
# too, in the front rooms or the back ones, against the other side wall, with
# the chimney over them. The top storey is a garret open to the rafters.

import math
import random

from mathutils import Matrix, Vector

import furniture_kit as fk
import interior_kit as ik
import room_kit
import town_kit as k
from interior_kit import Window, let_in, openings
from town_kit import Opening, frame, side_frames

WALL = 0.35
# The heights of the storeys' walls, one over another, and the top one's.
STOREYS = (0.0, 3.1, 5.9, 8.7)
TOP = 2.6
# The street door's middle and width, as a part of the front.
DOOR_W = 1.14
HEARTH_W = 1.9      # a hearth's width (furniture_kit.hearth)
LOOK_NAMES = ("lime", "ochre", "rose", "compact", "green", "oak", "plain")
DOOR_STYLES = ("door_red", "door_green", "door_compact", "door_plain")


def townhouse(b, m, name, w=6.0, d=9.5, floors=3, jetty=0.45, ground="plaster", upper="plaster", roof="slate", trim="timber", shop=None,
              seed=0, left=False, right=False, back_from=99.0, back_door=False):
    """A tall narrow house, its gable to the street (front, -y): a stone or
    plaster ground floor, each floor above jettied out over the street, a
    timber frame on the plaster, a steep roof, a chimney. `shop` is a trade
    (room_kit.SHOPS). `left` and `right` say that no neighbour stands there,
    `back_from` how high the ground behind it rises (windows above that)."""
    rng = random.Random(seed)
    look = rng.choice(LOOK_NAMES)
    inside = ik.Inside(b, m, name, look, seed)
    hand = rng.choice((-1, 1))              # the side the stairs are on: -1 left
    fires_front = rng.random() < 0.5 and not shop
    door_u = w * (0.27 if rng.random() < 0.6 else 0.73)
    # A door to a room with a hearth in it is on the stairs' side, the hearths
    # being on the other: in a narrow house nobody would get past them.
    clear_u = w * (0.27 if hand < 0 else 0.73)
    if fires_front:
        door_u = clear_u
    shut = "paint_compact" if rng.random() < 0.6 else "paint_red" if rng.random() < 0.5 else "paint_green"
    levels = STOREYS[:floors] + (STOREYS[floors - 1] + TOP,)
    feet = [k.SILL] + [z + 0.02 for z in STOREYS[1:floors]]
    x0, x1 = WALL + ik.LINING, w - WALL - ik.LINING
    y1 = d - WALL - ik.LINING

    # The stairs: every flight in one well, its head and its foot on the
    # landing. The well is as deep as the longest flight.
    flights = [(ik.stair_model("dog_leg", feet[i + 1] - feet[i], inside.look["stair"], "open" if i else "closed", more=int(i < floors - 2))[1])
               for i in range(floors - 1)]
    well_long, well_wide = max(f.length for f in flights), flights[0].width
    hall_deep = well_wide + 0.04
    inner = y1 - (WALL + ik.LINING)
    front_deep = (inner - hall_deep - 2 * ik.PART) * (0.54 if shop else rng.uniform(0.48, 0.54))
    hall_y = WALL + ik.LINING + front_deep + ik.PART
    if hand < 0:
        stair_x, stair_yaw, stair_y = x0 + well_long, 90.0, hall_y + 0.02
        well = (x0, stair_y, x0 + well_long, stair_y + well_wide)
        way_mid = (x0 + well_long + x1) / 2
    else:
        stair_x, stair_yaw, stair_y = x1 - well_long, -90.0, hall_y + 0.02 + well_wide
        well = (x1 - well_long, stair_y - well_wide, x1, stair_y)
        way_mid = (x0 + x1 - well_long) / 2

    # Which rooms the house has.
    if shop:
        plan = [("shop_" + shop, "kitchen")]
    else:
        plan = [("hall", "kitchen")]
    ups = [("parlour" if rng.random() < 0.45 else "bedroom", rng.choice(("bedroom", "children", "study")))]
    ups.append(("bedroom", rng.choice(("weaver", "workshop", "study", "children"))))
    plan += ups[:floors - 2]
    stack_side = "right" if hand < 0 else "left"
    stack_x = x1 if hand < 0 else x0

    off = 0.0
    for f in range(floors):
        z0, z1, foot = levels[f], levels[f + 1], feet[f]
        prev = off
        if f:
            off += jetty
        fy0 = -off
        y0 = fy0 + WALL + ik.LINING
        last = f == floors - 1
        rect = (0.0, fy0, w, d)
        # The windows and doors of this storey.
        wins = []
        if f == 0:
            wins.append(Window("front", door_u, DOOR_W, 0.0, 2.36, "door", style=rng.choice(DOOR_STYLES), hand=-1 if door_u < w / 2 else 1))
            # Between the door's case and the corner.
            lo, hi = (door_u + DOOR_W / 2 + 0.3, x1 - 0.25) if door_u < w / 2 else (x0 + 0.25, door_u - DOOR_W / 2 - 0.3)
            wide = min(hi - lo, w * 0.42) if shop else 1.05
            wins.append(Window("front", (lo + hi) / 2, wide, 0.62 if shop else 0.92, 2.4 if shop else 2.25, shutters=None if shop else shut))
        else:
            for u in ((w * 0.29, w * 0.71) if w > 5.0 else (w * 0.5,)):
                wins.append(Window("front", u, 1.0, 0.82, 2.12, shutters=shut if rng.random() < 0.45 else None))
        mid_back = (hall_y + hall_deep + y1) / 2
        for free, side in ((left, "left"), (right, "right")):
            if free:
                stack = side == stack_side and not last
                if not (stack and fires_front):
                    wins.append(Window(side, (y0 + hall_y) / 2, 0.85, 0.92, 2.15))
                if not (stack and not fires_front):
                    wins.append(Window(side, mid_back, 0.85, 0.92, 2.15))
        if z0 + 0.8 > back_from:
            if f == 0 and back_door:
                wins.append(Window("back", clear_u, DOOR_W, 0.0, 2.36, "door", style="door_plain", hand=-1 if clear_u < w / 2 else 1))
            else:
                wins.append(Window("back", w * 0.5, 1.0, 0.92, 2.15))
        with b.flags(camera=True):
            if f:
                # (Its ends short of the next house's, half a metre off.)
                k.jetty_beam(b, m @ frame((0, -prev, 0), (1, 0, 0), (0, -1, 0)), w, z0, jetty, past=0.09)
            mat = upper if f else ground
            ops = openings(rect, wins)
            k.storey(b, m, 0.0, fy0, w, d, z0, z1, WALL, mat, ops, trim, plinth=0.5 if mat.startswith("plaster") and not f else None)
            if f and upper.startswith("plaster"):
                for i, (fm, length) in enumerate(side_frames(*rect)):
                    k.half_timber(b, m @ fm, length - WALL, z0, z1, ops[i], trim)

        # The floor under it.
        if f == 0:
            inside.slab(WALL - 0.15, WALL - 0.15, w - WALL + 0.15, d - WALL + 0.15, foot, thick=foot + 0.3)
        else:
            inside.slab(0.1, fy0 + 0.1, w - 0.1, d - 0.1, foot, well)
            inside.well(well, foot - ik.SLAB, foot, ("right",) if hand < 0 else ("left",))
        ceiling = z1 if last else feet[f + 1] - ik.SLAB
        if not last:
            _storey(inside, f, plan[f], (x0, y0, x1, y1), foot, ceiling, hall_y, hall_deep, well, way_mid, wins, z0, shop,
                    ("hearth", stack_side, stack_x, fires_front))
            flight = inside.stair("dog_leg", feet[f + 1] - foot, stair_x, stair_y, foot, stair_yaw, "open" if f else "closed",
                                  more=int(f < floors - 2))
            assert max(abs(p - q) for p, q in zip(flight.hole, well)) < 0.4
        else:
            gable = Window("front", w / 2, 0.8, 0.85, 1.75)
            pitch = 52 + rng.uniform(-3, 4)
            _garret(inside, (x0, y0, x1, y1), foot, z1, pitch, well, wins, gable, z0, (stack_side, _stack_y(y0, hall_y, hall_deep, y1, fires_front)), flight)

    # The roof's ridge runs back from the street: it is built in a frame
    # turned so its x runs along the house's depth.
    rm = m @ frame((0, 0, 0), (0, 1, 0), (-1, 0, 0))
    top = levels[floors]
    ridge = k.gable_roof(b, rm, -off, d, -w, 0, top, pitch, roof, trim, overhang=0.35, gable_over=0.45, over_room=WALL + ik.LINING)
    with b.flags(camera=True):
        for i, ops in ((0, [Opening(w / 2, gable.width, gable.sill, gable.head)]), (2, [])):
            k.gable_wall(b, m @ side_frames(0.0, -off, w, d)[i][0], w, top, pitch, upper, WALL, ops, trim)
    k.chimney(b, m, stack_x + (-0.33 if hand < 0 else 0.33), _stack_y(-off + WALL + ik.LINING, hall_y, hall_deep, y1, fires_front),
              top + 0.55, ridge + 1.1)
    return ridge


def _stack_y(y0, hall_y, hall_deep, y1, front):
    """Where the hearths' middle is: a house's front rooms grow toward the
    street as it goes up, so in front it keeps to the ground floor's middle.
    The doorway to the landing is on the same side of the house, so a hearth
    keeps far enough from it for a body to come in and turn."""
    half, clear = HEARTH_W / 2, 1.1
    if front:
        near, far = hall_y - ik.PART, WALL + ik.LINING
        return max(far + half + 0.03, min((far + near) / 2, near - clear - half))
    near, far = hall_y + hall_deep + ik.PART, y1
    return min(far - half - 0.03, max((far + near) / 2, near + clear + half))


def _storey(inside, f, kinds, rect, z, top, hall_y, hall_deep, well, way_mid, wins, z0, shop, fires):
    """A storey under the garret: the front room, the landing by the stairs,
    the back room."""
    x0, y0, x1, y1 = rect
    front = ik.Room(inside, kinds[0], x0, y0, x1, hall_y - ik.PART, z, top)
    land = ik.Room(inside, "landing", x0, hall_y, x1, hall_y + hall_deep, z, top)
    back = ik.Room(inside, kinds[1], x0, hall_y + hall_deep + ik.PART, x1, y1, z, top, floor="flagstone" if kinds[1] == "kitchen" else "floor_oak")
    rooms = [front, land, back]
    for (at, a, c) in ((hall_y - ik.PART / 2, front, land), (hall_y + hall_deep + ik.PART / 2, land, back)):
        private = f > 0 and inside.rng.random() < 0.7
        for lo, hi in inside.partition("x", at, x0, x1, z, top, [way_mid], door="door_plain" if private else None):
            # (A door's leaf swings into one of the two: both keep clear of it.)
            a.gap("back", lo, hi, clear=1.2 if private else 0.95)
            c.gap("front", lo, hi, clear=1.2 if private else 0.95)
    let_in(rooms, wins, z0)
    # The stairs: a cupboard on the ground floor, a well with a flight up it
    # and the last one's head above.
    land.stood.append(ik.Stood("stair", 0, 0, 0, None, well, 3.0))
    if f:
        land.holes.append(well)
    land.wells.append(well)
    edge = well[2] + 0.45 if well[0] - x0 < 0.1 else well[0] - 0.45
    land.posts += [(edge, well[1] + 0.52), (edge, well[3] - 0.52)]
    kind, side, sx, in_front = fires
    r = front if in_front else back
    sy = _stack_y(y0, hall_y, hall_deep, y1, in_front)
    name = fk.hearth(round(top - z, 2))
    w, d, _ = ik.size_of(name)
    s = r.stand(name, sx - 0.004 if side == "right" else sx + 0.004, sy, r.YAW[side], side)
    a, c = r.spot_at(side, sy - 0.7, 0.66), r.spot_at(side, sy + 0.7, 1.6)
    r.reach.append(((min(a[0], c[0]), a[1], max(a[0], c[0]), c[1]), s))
    for r in rooms:
        room_kit.fill(r)
        r.finish(joists=r is not land)
        r.spot("%s %d" % (r.kind, f))


def _garret(inside, rect, z, eave, pitch, well, wins, gable, z0, stack, flight):
    """The top storey, open to the rafters, the last flight coming up into it
    behind a balustrade."""
    x0, y0, x1, y1 = rect
    tan = math.tan(math.radians(pitch))
    r = ik.Room(inside, "garret", x0, y0, x1, y1, z, eave)
    r.open_to_roof("y", eave - 0.08 + (WALL + ik.LINING) * tan, tan)
    let_in([r], wins, z0)
    let_in([r], [gable], eave)
    r.breast(*stack)
    ik.rail_round(r, flight, ("back",))
    room_kit.fill(r)
    r.curtains("curtains_linen")
    r.light("lantern", r.mid[0], (y0 + well[1]) / 2)
    r.light("lantern", r.mid[0], (well[3] + y1) / 2)
    r.finish()
    r.spot("garret front")
    r.inside.spot("garret head", *flight.head, z)


def fisher_cottage(b, m, name, w=6.5, d=5.0, deck_z=2.2, water=0.0, bed=-2.5, seed=0):
    """A fisher's cottage on piles over the river mouth: tarred boards, a
    shingle roof with a store leant against one side, a deck round it, a
    ladder to the water, a net hung out to dry; inside, one room open to the
    rafters with a stove."""
    # The piles and the deck.
    px = [-1.2, w * 0.33, w * 0.66, w + 1.2]
    py = [-2.0, d * 0.5, d + 0.6]
    with b.deco():
        for x in px:
            for y in py:
                b.cylinder(m @ Matrix.Translation((x, y, 0)), 0.17, 0.15, bed, deck_z - 0.25, 6, "timber", phase=x * 3.1)
        b.box(m, -1.5, w + 1.5, -2.3, d + 0.9, deck_z - 0.25, deck_z - 0.08, "timber")
    with b.flags(standable=True):
        b.box(m, -1.5, w + 1.5, -2.3, d + 0.9, deck_z - 0.08, deck_z, "deck")
    # The rail at the deck's front, and the ladder down to the water.
    fr = frame((-1.45, -2.25, 0), (1, 0, 0), (0, -1, 0))
    for x in [0.0, 2.0, 4.2, 6.4, w + 2.9]:
        b.box(m @ fr, x, x + 0.1, -0.1, 0.0, deck_z, deck_z + 0.97, "timber")
    # The rail stands a centimetre proud of the posts, its top over theirs.
    b.box(m @ fr, -0.012, w + 3.012, -0.12, 0.012, deck_z + 0.9, deck_z + 1.0, "timber")
    lx = w * 0.55
    with b.deco():
        for s in (0, 0.55):
            b.beam(m, (lx + s, -2.45, water - 0.5), (lx + s, -2.32, deck_z + 0.9), 0.08, 0.08)
        for i in range(7):
            z = water + 0.1 + i * (deck_z - water) / 6.5
            b.box(m, lx, lx + 0.55, -2.44, -2.38, z, z + 0.05, "timber")
    # The cottage.
    thick, pitch, eave, rect = 0.15, 42, deck_z + 2.6, (0.0, 0.0, w, d)
    wins = [Window("front", w * 0.3, 1.1, 0.0, 2.3, "door", style="door_plain"), Window("front", w * 0.74, 0.9, 0.95, 1.95, shutters="paint_red"),
            Window("back", w * 0.42, 1.2, 0.95, 1.9), Window("left", d * 0.5, 0.8, 0.95, 1.9)]
    ops = openings(rect, wins)
    # (Its inside first: the walls' second shadows go with it.)
    inside = ik.Inside(b, m, name, "boards", seed)
    with b.flags(camera=True):
        k.storey(b, m, 0, 0, w, d, deck_z, eave, thick, "boards_tarred", ops, "timber")
        for i in (1, 3):
            k.gable_wall(b, m @ side_frames(*rect)[i][0], d, eave, pitch, "boards_tarred", thick, (), "timber")
    q, tan = thick + ik.LINING, math.tan(math.radians(pitch))
    ridge = k.gable_roof(b, m, 0, w, 0, d, eave, pitch, "shingle", "timber", overhang=0.4, gable_over=0.3, over_room=q)
    r = ik.Room(inside, "cottage", q, q, w - q, d - q, deck_z + k.SILL, eave)
    r.open_to_roof("x", eave - 0.08 + q * tan, tan)
    let_in([r], wins, deck_z, thick)
    inside.slab(0.08, 0.08, w - 0.08, d - 0.08, deck_z + k.SILL, thick=0.3)
    # The stove in the corner by the store, its pipe up through the roof.
    sx, sy = w - q - 0.5, d - q - 0.62
    r.stand("stove", sx, sy, 0.0)
    r.keep.append((sx - 0.5, sy - 0.9, sx + 0.4, sy - 0.3))
    room_kit.furnish([r])
    # The store leant against its east side.
    b.box(m, w, w + 1.8, 0.6, d - 0.4, deck_z, deck_z + 2.0, "boards_grey")
    b.hull([m @ Vector((w - 0.1, y, z)) for y in (0.3, d - 0.1) for z in (deck_z + 2.4, deck_z + 2.55)]
           + [m @ Vector((w + 2.1, y, z)) for y in (0.3, d - 0.1) for z in (deck_z + 1.75, deck_z + 1.9)], "timber", roof="shingle")
    with b.deco():
        with b.indoors():
            b.cylinder(m @ Matrix.Translation((sx, sy + 0.1, 0)), 0.09, 0.09, deck_z + k.SILL + 2.55, ridge + 0.5, 6, "iron")
        b.cylinder(m @ Matrix.Translation((sx, sy + 0.1, 0)), 0.17, 0.05, ridge + 0.5, ridge + 0.68, 6, "iron")
        # A net drying on two poles.
        for x in (-1.2, 1.4):
            b.cylinder(m @ Matrix.Translation((x, -1.9, 0)), 0.06, 0.05, deck_z, deck_z + 2.4, 5, "timber")
    return inside
