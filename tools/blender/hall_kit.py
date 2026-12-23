# Coldrun's public buildings, outside and in, each from one set of numbers: the
# Compact's counting house, the smithy with its chandlery, the inn, the
# chapel, the Watch house, the fish hall, the sawmill, the shipyard's shed.
#
# Each is built in its own frame, its front to -y, from town_kit.py's walls
# and roofs; interior_kit.py makes its rooms and room_kit.py stands things in
# them. A building's floors are `foot` (a step over the street), then one
# height a storey; stairs stand between two walls, one flight over another,
# with a passage before them.

import math

from mathutils import Matrix, Vector

import furniture_kit as fk
import harbour_kit as h
import interior_kit as ik
import room_kit
import stair_kit as st
import town_kit as k
from interior_kit import LINING, SLAB, Room, Window, doors_between, let_in, openings, rail_round
from town_kit import Opening, frame, side_frames

DOOR = 1.14


def _walls(b, m, rect, z0, z1, thick, mats, ops, trim="timber", frame_mat=None, plinth=None):
    """k.storey with a material a side ("front, right, back, left")."""
    for i, (fm, length) in enumerate(side_frames(*rect)):
        k.wall(b, m @ fm, length - thick, z0, z1, thick, mats[i], ops[i], trim, plinth, frame_mat, meets=(0.0, thick))


def _timbered(b, m, rect, z0, z1, thick, ops, sides=(0, 1, 2, 3), studs=1.15):
    for i, (fm, length) in enumerate(side_frames(*rect)):
        if i in sides:
            k.half_timber(b, m @ fm, length - thick, z0, z1, ops[i], "timber", studs=studs)


def _hearth(room, side, u):
    """A hearth against a side of a room, its chimney's breast to the ceiling,
    with room to walk past it."""
    name = fk.hearth(round(room.top - room.z, 2))
    x, y = room.spot_at(side, u, -0.004)
    s = room.stand(name, x, y, room.YAW[side], side)
    a, c = room.spot_at(side, u - 0.7, 0.66), room.spot_at(side, u + 0.7, 1.6)
    room.reach.append(((min(a[0], c[0]), min(a[1], c[1]), max(a[0], c[0]), max(a[1], c[1])), s))
    return s


# --- The counting house ----------------------------------------------------------------

def counting_house(b, m, name, w=18.0, d=10.0, seed=0):
    """The Dockmasters' Compact's counting house on the quay: an arcade of
    dressed stone at the ground with the public hall behind it, a jettied
    timber floor of offices between two stone ends that step up over the
    roof, a loft with dormers, a lantern on the ridge and the Compact's seal
    over the middle arch."""
    inside = ik.Inside(b, m, name, "compact", seed)
    thick, over, arches, pitch, knee = 0.5, 0.35, 5, 46, 1.26
    span = w / arches
    foot, up, eave = k.SILL, 4.57, 7.6
    loft = eave + 0.02
    tan = math.tan(math.radians(pitch))
    # The ground: the arcade, and the hall's wall set behind it.
    ends = [Window("right", 4.7, 1.0, 1.2, 2.8), Window("left", 4.2, 1.0, 1.2, 2.8)]
    ops = openings((0, 0, w, d), ends)
    ops[0] = [Opening(span * (i + 0.5), span * 0.62, 0.0, 3.6, "arch", arch=True) for i in range(arches)]
    hall_front = [Window("front", 1.52, 1.0, 1.0, 2.7), Window("front", 5.4, 1.7, 1.0, 2.7), Window("front", 12.9, 1.4, 1.0, 2.7),
                  Window("front", 9.0, 1.7, 0.0, 2.75, "door", style="door_compact"), Window("front", 16.0, DOOR, 0.0, 2.5, "door", style="door_compact", hand=1)]
    with b.flags(camera=True):
        _walls(b, m, (0, 0, w, d), 0.0, 4.4, thick, ["ashlar"] * 4, ops, frame_mat="dressed")
        k.wall(b, m @ frame((0.5, 2.6, 0), (1, 0, 0), (0, -1, 0)), w - 1.0, 0.0, 4.4, 0.3, "plaster_ochre",
               openings((0.5, 2.6, w - 0.5, d), hall_front)[0], "timber")
        b.box(m, 0.1, w - 0.1, 0.1, 2.6, 4.0, 4.388, "deck")     # the arcade's ceiling, just under the wall's top
    with b.deco():
        b.box(m, -0.12, w + 0.12, -0.12, 0.1, 4.25, 4.55, "dressed")
        for i in range(arches + 1):
            x = min(max(span * i, 0.3), w - 0.3)
            b.box(m, x - 0.3, x + 0.3, -0.08, 0.0, 0.0, 4.25, "ashlar")
        for i in (1, arches - 1):
            b.models.append(("wall_banner", m @ frame((span * i, -0.08, 1.95), (1, 0, 0), (0, -1, 0))))
    # Its rooms: the stair hall, the public hall, an office, the strongroom.
    x0, x1, y0, y1, top = thick + LINING, w - thick - LINING, 2.9 + LINING, d - thick - LINING, up - SLAB
    inside.slab(0.3, 2.7, w - 0.3, d - 0.3, foot, thick=foot + 0.3)
    first = inside.stair("dog_leg", up - foot, x0, y1 - 3.725, foot, 0.0, "closed", more=1)
    yc, wide = first.hole[1], first.s.width
    px = x0 + wide + 0.06
    stairs = Room(inside, "landing", x0, y0, px - 0.06, y1, foot, top)
    hall = Room(inside, "bank", px + 0.06, y0, 11.30, y1, foot, top)
    office = Room(inside, "office", 11.42, y0, x1, 6.40, foot, top)
    strong = Room(inside, "strongroom", 11.42, 6.52, x1, y1, foot, top, floor="flagstone")
    ground = [stairs, hall, office, strong]
    doors_between(inside, "y", px, y0, y1, foot, top, [(4.25, 1.9)], [stairs], [hall])
    doors_between(inside, "y", 11.36, y0, y1, foot, top, [(5.68, 1.16, "door_plain"), (8.5, 1.1, "door_compact")], [hall], [office, strong], door="door_plain")
    inside.partition("x", 6.46, 11.42, x1, foot, top)
    let_in(ground, hall_front, 0.0, 0.3)
    let_in(ground, ends, 0.0, thick)
    stairs.stair_up(first)
    _hearth(hall, "right", 3.92)
    # The floor over it, jettied to the quay.
    z0, rect = 4.55, (0.0, -0.6, w, d)
    k.jetty_beam(b, m @ frame((-0.15, 0, 0), (1, 0, 0), (0, -1, 0)), w + 0.3, z0 + 0.02, 0.6)
    wins = [Window("front", 1.9, 1.2, 0.7, 2.4, shutters="paint_compact"), Window("front", 4.5, 1.2, 0.7, 2.4), Window("front", 7.42, 1.1, 0.7, 2.4),
            Window("front", 10.58, 1.1, 0.7, 2.4), Window("front", 13.4, 1.2, 0.7, 2.4), Window("front", 16.1, 1.2, 0.7, 2.4, shutters="paint_compact"),
            Window("left", 2.0, 1.0, 0.8, 2.4), Window("right", 2.0, 1.0, 0.8, 2.4), Window("left", 5.03, 0.7, 0.8, 2.4), Window("right", 5.03, 0.7, 0.8, 2.4)]
    ops = openings(rect, wins)
    with b.flags(camera=True):
        _walls(b, m, rect, z0, eave, over, ["plaster", "ashlar", "plaster", "ashlar"], ops)
    _timbered(b, m, rect, z0, eave, over, ops, (0, 2), 1.1)
    inside.slab(0.1, -0.5, w - 0.1, d - 0.1, up, first.hole)
    inside.well(first.hole, up - SLAB, up, ("front", "right"))
    a0, a1, c0, c1, top = over + LINING, w - over - LINING, -0.6 + over + LINING, d - over - LINING, loft - SLAB
    second = inside.stair("dog_leg", loft - up, x0, yc, up, 0.0, "open")
    front = [Room(inside, "office", a0, c0, 5.90, 4.21, up, top), Room(inside, "council", 6.02, c0, 11.30, 4.21, up, top),
             Room(inside, "study", 11.42, c0, a1, 4.21, up, top)]
    way = Room(inside, "passage", a0, 4.33, a1, 5.73, up, top)
    well = Room(inside, "stairwell", a0, 5.73, px - 0.06, c1, up, top)
    back = [Room(inside, "records", px + 0.06, 5.85, 7.90, c1, up, top), Room(inside, "parlour", 8.02, 5.85, 12.70, c1, up, top),
            Room(inside, "bedroom", 12.82, 5.85, a1, c1, up, top)]
    upper = front + [way, well] + back
    doors_between(inside, "x", 4.27, a0, a1, up, top, [3.1, 8.66, 14.5], front, [way], door="door_plain")
    doors_between(inside, "x", 5.79, px - 0.06, a1, up, top, [5.3, 10.3, 15.2], [way], back, door="door_plain")
    for x in (5.96, 11.36):
        inside.partition("y", x, c0, 4.21, up, top)
    for x in (px, 7.96, 12.76):
        inside.partition("y", x, 5.73, c1, up, top)
    way.open_to(well, "back")
    let_in(upper, wins, z0, over)
    well.holes.append(first.hole)
    well.wells.append(second.hole)
    way.landing(first.head)
    way.landing(second.foot)
    _hearth(front[1], "right", 3.2)
    _hearth(back[2], "right", 7.75)
    # The loft: knee walls under the slopes, a dormer to each room.
    inside.slab(0.1, -0.5, w - 0.1, d - 0.1, loft, second.hole)
    inside.well(second.hole, loft - SLAB, loft, ("front", "right"))
    ka, kb, low = -0.6 + knee, d - knee, eave - 0.08 + knee * tan
    lofts = [Room(inside, "loft", a0, ka, 11.30, kb, loft, eave), Room(inside, "dorm", 11.42, ka, a1, kb, loft, eave)]
    for r in lofts:
        r.open_to_roof("x", low, tan)
    doors_between(inside, "y", 11.36, ka, kb, loft, lofts[0].top, [4.7], [lofts[0]], [lofts[1]], door="door_plain", under=lofts[0])
    gables = [Window("left", 4.7, 1.0, 1.1, 2.3), Window("right", 4.7, 1.0, 1.1, 2.3)]
    let_in(lofts, gables, eave, over)
    dormers = [(4.6, 1.8), (13.4, 1.8)]
    for r, (x, dw) in zip(lofts, dormers):
        r.alcove(x, dw, -0.6, eave)
    rail_round(lofts[0], second, {"left": x0 - a0, "back": kb - second.hole[3]})
    lofts[1].breast("left", 3.2)
    lofts[1].breast("right", 7.75)
    ridge = k.gable_roof(b, m, 0, w, -0.6, d, eave, pitch, "slate", "timber", overhang=0.6, gable_over=-0.28, over_room=knee, floor=loft, dormers=dormers)
    with b.flags(camera=True):
        for (x, dw) in dormers:
            k.dormer(b, m, x, -0.6, eave, pitch, dw, "slate", room=True)
        for i in (1, 3):
            side = m @ side_frames(*rect)[i][0]
            k.gable_wall(b, side, d + 0.6, eave, pitch, "ashlar", over, openings(rect, gables)[i], "timber")
            k.crow_steps(b, side, d + 0.6, eave, pitch, "ashlar", over)
    with b.deco():
        _crown(b, m, m @ Matrix.Translation((w / 2, (d - 0.6) / 2, 0)), w, z0, ridge, tan)
    # (Each inside its breast in the loft, the first with its back in the
    # partition.)
    for (x, y, low) in ((11.81, 3.2, 3.0), (17.30, 7.75, 1.7)):
        k.chimney(b, m, x, y, eave + low, ridge + 1.0, 0.84)
        h.smoke(m, (x, y, ridge + 1.7), 1.0)
    room_kit.furnish(ground + upper + lofts)
    for r in lofts:
        r.light("lantern", r.mid[0] - r.wide * 0.25, r.mid[1])
        r.light("lantern", r.mid[0] + r.wide * 0.25, r.mid[1])
    return inside


def _crown(b, m, lm, w, z0, ridge, tan):
    """The counting house's lantern, its vane and the seal: trim."""
    # The lantern's foot follows the roof, a half of it to each slope, so none
    # of it hangs in the loft.
    ring = [(math.cos(math.pi / 8 + math.pi * i / 4), math.sin(math.pi / 8 + math.pi * i / 4)) for i in range(8)]
    for s in (-1, 1):
        half = [(x, y) for (x, y) in ring if y * s > 0] + [(ring[0][0], 0.0), (-ring[0][0], 0.0)]
        b.hull([lm @ Vector((x, y, z)) for (x, y) in half for z in (ridge - 0.12 - abs(y) * tan, ridge + 1.6)], "paint_compact")
    b.cylinder(lm, 1.35, 0.0, ridge + 1.6, ridge + 3.4, 8, "slate", phase=math.pi / 8)
    b.cylinder(lm, 0.05, 0.05, ridge + 3.2, ridge + 4.6, 4, "iron")
    # The weather vane: the Compact's ship.
    b.box(lm, -0.6, 0.6, -0.02, 0.02, ridge + 4.1, ridge + 4.35, "iron")
    b.prism(lm @ frame((0, 0, 0), (1, 0, 0), (0, -1, 0)), [(-0.1, ridge + 4.35), (0.1, ridge + 4.35), (0.0, ridge + 4.9)], -0.02, 0.02, "iron")
    # The seal, on the upper floor's middle bay: a painted roundel in a stone
    # ring, the seven docks round it in iron.
    seal = m @ Matrix.Translation((w / 2, -0.6, z0 + 1.55)) @ Matrix.Rotation(math.radians(90), 4, "X")
    b.cylinder(seal, 0.78, 0.78, -0.08, 0.08, 16, "dressed")
    b.cylinder(seal, 0.62, 0.62, 0.0, 0.14, 16, "paint_compact")
    for i in range(7):
        a = 2 * math.pi * i / 7 + math.pi / 2
        b.cylinder(seal @ Matrix.Translation((math.cos(a) * 0.45, math.sin(a) * 0.45, 0)), 0.07, 0.07, 0.1, 0.18, 6, "iron")


# --- The smithy ----------------------------------------------------------------------------

def smithy(b, m, name, w=16.0, d=11.0, seed=0):
    """Hadrik's forge and the chandlery: a stone ground floor open to the quay
    through two wide arches, the hearth and its hood against the back wall, a
    door of its own to the stairs and the smith's rooms over it under a slate
    roof. The chandlery is the lean-to on the east side: rope, chain, tar."""
    inside = ik.Inside(b, m, name, "oak", seed)
    thick, over, floor, up, z1 = 0.55, 0.35, 0.1, 4.27, 7.0
    rect = (0.0, 0.0, w, d)
    shop_door = Window("right", 3.4, DOOR, 0.0, 2.5, "door", style="door_plain", inner=True)
    wins = [Window("front", 14.35, DOOR, 0.0, 2.5, "door", style="door_red", hand=1), Window("left", 4.2, 0.9, 1.3, 2.6), shop_door]
    arches = [(4.0, 4.4), (9.6, 4.4)]
    ops = openings(rect, wins)
    ops[0] += [Opening(x, aw, 0.0, 3.5, "arch", arch=True) for x, aw in arches]
    with b.flags(camera=True):
        _walls(b, m, rect, 0.0, 4.2, thick, ["ashlar_old"] * 4, ops, frame_mat="dressed")
    x0, x1, y0, y1, top = thick + LINING, w - thick - LINING, thick + LINING, d - thick - LINING, up - SLAB
    flight = inside.stair("dog_leg", up - floor, x1 - 2.13, y1 - 3.52, floor, 0.0, "closed", hand=-1)
    px = flight.hole[0] - 0.06
    stone = {"wall": "ashlar", "panel": None}
    forge = Room(inside, "forge", x0, y0, px - 0.06, y1, floor, top, stone, "flagstone")
    stairs = Room(inside, "landing", px + 0.06, y0, x1, y1, floor, top)
    for (x, aw) in arches:
        forge.gap("front", x - aw / 2, x + aw / 2, 0.0, 3.5 - floor, "alcove", arch=True, clear=1.6)
    doors_between(inside, "y", px, y0, y1, floor, top, [2.2], [forge], [stairs], door="door_plain")
    let_in([forge, stairs], wins, 0.0, thick)
    inside.slab(0.3, 0.02, w - 0.3, d - 0.3, floor, thick=0.4)
    stairs.stair_up(flight)
    # The hearth and its hood, the anvil on its stump, the trough: seen from
    # the quay, so the building's own code draws them.
    hx, hy = 4.1, d - thick - 1.3
    with b.indoors():
        b.cbox(m, hx, hy, 0.0, 2.6, 2.4, 0.9, "ashlar")
        with b.deco():
            b.hull([m @ Vector(p) for p in ((hx - 1.4, hy - 1.3, 2.2), (hx + 1.4, hy - 1.3, 2.2), (hx - 1.4, hy + 1.24, 2.2), (hx + 1.4, hy + 1.24, 2.2),
                                            (hx - 0.6, hy + 0.6, top), (hx + 0.6, hy + 0.6, top), (hx - 0.6, hy + 1.24, top), (hx + 0.6, hy + 1.24, top))], "ashlar_old")
            b.cbox(m, 7.0, d * 0.5, 0.6 + floor, 0.85, 0.3, 0.28, "iron")
            b.cbox(m, 7.55, d * 0.5, 0.68 + floor, 0.3, 0.16, 0.14, "iron")
        h.fire(b, m, (hx, hy - 0.2, 0.9), 0.55, 0.7)
        b.cylinder(m @ Matrix.Translation((7.0, d * 0.5, 0)), 0.36, 0.34, 0.0, 0.6 + floor, 7, "timber")
        b.box(m, 5.75, 7.0, hy - 0.3, hy + 0.4, 0.0, 0.7, "timber")
        with b.deco():
            b.box(m, 5.83, 6.92, hy - 0.22, hy + 0.32, 0.62, 0.712, "iron")
    # Two lights in one: the forge's own, and what of it falls out on the quay.
    inside.lamp("forge", hx, hy - 0.6, 1.6)
    h.light(m, (hx, hy - 0.6, 1.6), h.FIRE_COLOR, 1.6, 12.0, flicker=True, night=False)
    forge.stood += [ik.Stood("forge", 0, 0, 0, None, (hx - 1.4, hy - 1.4, 7.05, y1), 3.0), ik.Stood("anvil", 0, 0, 0, None, (6.5, d * 0.5 - 0.5, 7.8, d * 0.5 + 0.5), 1.0)]
    forge.keep.append((7.4, 1.6, 8.7, 3.0))         # where Hadrik stands
    # The rooms over it.
    z0, upper = 4.25, (0.0, -0.4, w, d)
    k.jetty_beam(b, m @ frame((-0.15, 0, 0), (1, 0, 0), (0, -1, 0)), w + 0.3, z0, 0.4)
    wins = [Window("front", x, 1.1, 0.7, 2.2, shutters="paint_red") for x in (2.6, 6.7, 9.9, 13.6)] + [Window(s, 6.15, 0.9, 0.8, 2.1) for s in ("left", "right")] \
        + [Window("left", 2.4, 0.9, 0.8, 2.1), Window("right", 2.4, 0.9, 0.8, 2.1)]
    ops = openings(upper, wins)
    with b.flags(camera=True):
        _walls(b, m, upper, z0, z1, over, ["plaster"] * 4, ops)
    _timbered(b, m, upper, z0, z1, over, ops, (0, 1, 3), 1.3)
    inside.slab(0.1, -0.3, w - 0.1, d - 0.1, up, flight.hole)
    inside.slab(0.1, -0.3, w - 0.1, d - 0.1, 7.1, thick=0.14, floor=False)
    inside.well(flight.hole, up - SLAB, up, ("front", "left"))
    a0, a1, c0, c1, top = over + LINING, w - over - LINING, -0.4 + over + LINING, d - over - LINING, 6.94
    front = [Room(inside, "study", a0, c0, 4.74, 5.33, up, top), Room(inside, "parlour", 4.86, c0, 11.50, 5.33, up, top),
             Room(inside, "bedroom", 11.62, c0, a1, 5.33, up, top)]
    way = Room(inside, "passage", a0, 5.45, a1, 6.89, up, top)
    back = [Room(inside, "kitchen", a0, 7.01, 6.94, c1, up, top, floor="flagstone"), Room(inside, "bedroom", 7.06, 7.01, px - 0.06, c1, up, top)]
    well = Room(inside, "stairwell", px + 0.06, 6.89, a1, c1, up, top)
    rooms = front + [way] + back + [well]
    doors_between(inside, "x", 5.39, a0, a1, up, top, [2.6, 8.2, 13.0], front, [way], door="door_plain")
    doors_between(inside, "x", 6.95, a0, px + 0.06, up, top, [5.9, 10.2], [way], back, door="door_plain")
    for x in (4.80, 11.56):
        inside.partition("y", x, c0, 5.33, up, top)
    for x in (7.0, px):
        inside.partition("y", x, 6.89, c1, up, top)
    way.open_to(well, "back")
    let_in(rooms, wins, z0, over)
    well.holes.append(flight.hole)
    way.landing(flight.head)
    x_in, y_in = flight.hole[0], flight.hole[1]
    # The hole before the first flight is railed: no stair goes on up from here.
    half = (flight.hole[0] + flight.hole[2]) / 2
    rail = [(half, y_in - 0.038), (flight.hole[2] + 0.13, y_in - 0.038)] if flight.head[0] < half else [(half, y_in - 0.038), (x_in - 0.002, y_in - 0.038)]
    inside.balustrade(rail, up, posts=(False, False))
    way.stood.append(ik.Stood("rail", 0, 0, 0, None, (min(p[0] for p in rail), y_in - 0.1, max(p[0] for p in rail), y_in), 0.0))
    _hearth(back[0], "back", hx)
    ridge = k.gable_roof(b, m, 0, w, -0.4, d, z1, 44, "slate", "timber", overhang=0.5, gable_over=0.4)
    k.gable_end(b, m, 0, w, -0.4, d, z1, 44, "plaster", over, overhang=0.5)
    # The forge's chimney, broad, up through the roof behind the ridge.
    b.cbox(m, hx, d - 0.62, z1 + 0.05, 1.3, 0.9, ridge + 1.2 - z1, "ashlar_old", jitter=0.0)
    with b.deco():
        b.cbox(m, hx, d - 0.62, ridge + 1.25, 1.5, 1.1, 0.25, "dressed")
    h.smoke(m, (hx, d - 0.62, ridge + 1.7), 1.8)
    h.sign(b, m @ frame((6.8, 0, 0), (1, 0, 0), (0, -1, 0)), 3.0, 1.0, 0.7, "paint_red")
    h.wall_lantern(b, m @ frame((12.75, 0, 0), (1, 0, 0), (0, -1, 0)), 3.0, "wall_lantern_ship")
    room_kit.furnish([stairs] + rooms)
    room_kit.fill(forge)
    forge.finish()
    forge.spot()
    _chandlery(inside, b, m, w, d, shop_door)
    return inside


def _chandlery(inside, b, m, w, d, shop_door):
    """The smithy's lean-to: a shop to the quay, a store behind it."""
    # (Its floor a centimetre over the threshold of the smithy's own door.)
    thick, foot, wall_top = 0.18, k.SILL + 0.012, 2.72
    rect = (w, 1.0, w + 4.2, d - 0.5)
    wins = [Window("front", w + 3.2, DOOR, 0.0, 2.4, "door", style="door_green", hand=1), Window("front", w + 1.32, 1.5, 0.7, 2.25), Window("right", 3.6, 0.9, 1.0, 2.1),
            Window("right", 8.4, 0.8, 1.0, 2.0)]
    ops = openings(rect, wins)
    with b.flags(camera=True):
        for i, (fm, length) in enumerate(side_frames(*rect)):
            if i < 3:
                # (The two that meet the smithy's wall stop at it.)
                k.wall(b, m @ fm, length - (thick if i < 2 else 0.0), 0.0, wall_top if i != 1 else 2.6, thick, "boards_tarred", ops[i], "timber",
                       meets=(0.3 if i == 0 else 0.0, thick if i < 2 else 0.3))
        for y0, y1 in ((1.0, 1.0 + thick), (d - 0.5 - thick, d - 0.5)):
            b.prism(m @ frame((0, 0, 0), (1, 0, 0), (0, -1, 0)), [(w, wall_top), (w + 4.0, wall_top), (w, 3.96)], -y1, -y0, "boards_tarred")
    with b.deco():
        b.hull([m @ Vector((x, y, z + dz)) for (x, z) in ((w - 0.1, 4.0), (w + 4.6, 2.5)) for y in (0.6, d - 0.1) for dz in (0.0, 0.15)], "timber", roof="shingle")
        for i in range(2):
            # Coils of rope, three or four deep, under the shop's window.
            lying = [m @ k.at(w + 0.85 + i * 1.0, 0.45, 0.075 * j, 40 * j + 25 * i) @ Matrix.Scale(1.3 - 0.06 * j, 4) for j in range(3 + i % 2)]
            b.models += [("coil_round", c) for c in lying[1:]]
            with b.drawn_as("coil_round", lying[0]):
                b.cylinder(m @ Matrix.Translation((w + 0.85 + i * 1.0, 0.45, 0)), 0.45, 0.45, 0.0, 0.35, 9, "timber_new")
    k.barrel(b, m @ k.at(w + 4.62, 0.45, 0))
    x0, x1, y0, y1, top = w + LINING, w + 4.2 - thick - LINING, 1.0 + thick + LINING, d - 0.5 - thick - LINING, 2.55
    inside.slab(w - 0.05, 1.1, w + 4.1, d - 0.6, foot, thick=foot + 0.3)
    inside.slab(w - 0.05, 1.1, w + 4.1, d - 0.6, top + 0.06, thick=0.06, floor=False)
    look = {"wall": "boards_grey", "panel": None, "wood": "timber"}
    shop = Room(inside, "shop_chandler", x0, y0, x1, 6.54, foot, top, look)
    store = Room(inside, "store", x0, 6.66, x1, y1, foot, top, look)
    doors_between(inside, "x", 6.6, x0, x1, foot, top, [w + 3.3], [shop], [store], door="door_plain")
    let_in([shop, store], wins, 0.0, thick)
    shop.gap("left", shop_door.u - DOOR / 2, shop_door.u + DOOR / 2, 0.0, 2.5 - foot, "alcove", clear=1.2)
    room_kit.furnish([shop, store])


# --- The inn --------------------------------------------------------------------------------

def inn(b, m, name, w=15.0, d=12.0, name_mat="paint_green", seed=0):
    """The inn on the market: stone below and jettied timber above, its long
    front to the market, a double door into the common room, the bar beside
    the stairs, the kitchen behind; two floors of rooms and beds under the
    roof."""
    inside = ik.Inside(b, m, name, "green", seed)
    thick, over, pitch, knee, jetty = 0.5, 0.35, 50, 1.12, 0.5
    foot, ups, eave = k.SILL, (3.67, 6.47), 9.25
    loft, tan = eave + 0.02, math.tan(math.radians(pitch))
    fires = 3.6                              # where along the west wall the hearths stand
    rect = (0.0, 0.0, w, d)
    wins = [Window("front", w * 0.5, 1.7, 0.0, 2.65, "door", style="door_green"), Window("front", w * 0.16, 1.4, 0.9, 2.4, shutters=name_mat), Window("front", w * 0.32, 1.4, 0.9, 2.4),
            Window("front", w * 0.68, 1.4, 0.9, 2.4), Window("front", w * 0.84, 1.4, 0.9, 2.4, shutters=name_mat), Window("right", 3.4, 1.0, 1.0, 2.4),
            Window("left", 1.5, 1.0, 1.0, 2.4), Window("left", 9.0, 1.0, 1.0, 2.4), Window("right", 9.2, 1.0, 1.0, 2.4),
            Window("back", 3.4, DOOR, 0.0, 2.45, "door", style="door_plain")]
    ops = openings(rect, wins)
    with b.flags(camera=True):
        _walls(b, m, rect, 0.0, 3.6, thick, ["ashlar"] * 4, ops, frame_mat="dressed")
    x0, x1, y0, y1 = thick + LINING, w - thick - LINING, thick + LINING, d - thick - LINING
    sx, yc = 6.40, 6.46
    feet = (foot,) + ups + (loft,)
    flights = [inside.stair("dog_leg", feet[i + 1] - feet[i], sx, yc, feet[i], 0.0, "open" if i else "closed", more=int(i < 2)) for i in range(3)]
    left, right = sx - 0.06, flights[0].hole[2] + 0.06
    behind = flights[0].hole[3] + 0.08       # the partition at the stairs' back
    # The ground floor.
    top = ups[0] - SLAB
    inside.slab(0.3, 0.3, w - 0.3, d - 0.3, foot, thick=foot + 0.3)
    room = Room(inside, "common", x0, y0, x1, 6.34, foot, top)
    well = Room(inside, "stairwell", left + 0.06, 6.34, right - 0.06, behind - 0.06, foot, top)
    bar = Room(inside, "bar", right + 0.06, 6.34, x1, y1, foot, top)
    kitchen = Room(inside, "kitchen", x0, 6.46, left - 0.06, y1, foot, top, floor="flagstone")
    larder = Room(inside, "larder", left + 0.06, behind + 0.06, right - 0.06, y1, foot, top, floor="flagstone")
    ground = [room, bar, well, kitchen, larder]
    doors_between(inside, "x", 6.40, x0, left + 0.06, foot, top, [4.9], [room], [kitchen], door="door_plain")
    doors_between(inside, "y", left, 6.34, y1, foot, top, [behind + 0.8], [kitchen], [larder], door="door_plain")
    inside.partition("y", right, 6.34, y1, foot, top)
    inside.partition("x", behind, left + 0.06, right - 0.06, foot, top)
    room.open_to(well, "back")
    room.open_to(bar, "back")
    let_in(ground, wins, 0.0, thick)
    well.stood.append(ik.Stood("stair", 0, 0, 0, None, flights[0].hole, 3.0))
    well.wells.append(flights[0].hole)
    room.landing(flights[0].foot)
    _hearth(room, "left", fires)
    room_kit.furnish(ground)
    # Two floors of rooms.
    prev = 0.0
    for f in range(2):
        z, z0, off = ups[f], 3.65 + 2.8 * f, jetty * (f + 1)
        z1, top, last = z0 + 2.8, feet[f + 2] - SLAB, f == 1
        rect = (0.0, -off, w, d)
        k.jetty_beam(b, m @ frame((-0.15, -prev, 0), (1, 0, 0), (0, -1, 0)), w + 0.3, z0, jetty)
        prev = off
        wins = [Window("front", w * (0.12 + 0.19 * i), 1.1, 0.8, 2.2, shutters=name_mat if i % 2 == 0 else None) for i in range(5)]
        wins += [Window("left", 1.3, 0.9, 0.8, 2.1), Window("right", 3.0, 0.9, 0.8, 2.1), Window("left", 9.0, 0.9, 0.8, 2.1), Window("right", 9.0, 0.9, 0.8, 2.1),
                 Window("left", 5.74, 0.7, 0.8, 2.1), Window("right", 5.74, 0.7, 0.8, 2.1)]
        if last:
            wins += [Window("back", 3.3, 1.0, 0.8, 2.1), Window("back", 11.7, 1.0, 0.8, 2.1)]
        ops = openings(rect, wins)
        mat = "plaster_ochre" if last else "plaster"
        with b.flags(camera=True):
            _walls(b, m, rect, z0, z1, over, [mat] * 4, ops)
        _timbered(b, m, rect, z0, z1, over, ops)
        inside.slab(0.1, -off + 0.1, w - 0.1, d - 0.1, z, flights[f].hole)
        inside.well(flights[f].hole, z - SLAB, z, ("front",))
        a0, a1, c0, c1 = over + LINING, w - over - LINING, -off + over + LINING, d - over - LINING
        front = [Room(inside, "guest", a0, c0, 6.0, 4.92, z, top), Room(inside, "guest", 6.12, c0, 8.88, 4.92, z, top), Room(inside, "guest", 9.0, c0, a1, 4.92, z, top)]
        way = Room(inside, "passage", a0, 5.04, a1, 6.44, z, top)
        well = Room(inside, "stairwell", left + 0.06, 6.44, right - 0.06, behind - 0.06, z, top)
        back = [Room(inside, "guest", a0, 6.56, left - 0.06, c1, z, top), Room(inside, "guest", right + 0.06, 6.56, a1, c1, z, top)]
        linen = Room(inside, "store", left + 0.06, behind + 0.06, right - 0.06, c1, z, top)
        rooms = front + [way, well] + back + [linen]
        doors_between(inside, "x", 4.98, a0, a1, z, top, [3.2, 7.5, 11.8], front, [way], door="door_plain")
        doors_between(inside, "x", 6.50, a0, left + 0.06, z, top, [4.9], [way], [back[0]], door="door_plain")
        doors_between(inside, "x", 6.50, right - 0.06, a1, z, top, [10.2], [way], [back[1]], door="door_plain")
        for x in (6.06, 8.94):
            inside.partition("y", x, c0, 4.92, z, top)
        doors_between(inside, "y", left, 6.44, c1, z, top, [behind + 0.8], [back[0]], [linen], door="door_plain")
        inside.partition("y", right, 6.44, c1, z, top)
        inside.partition("x", behind, left + 0.06, right - 0.06, z, top)
        way.open_to(well, "back")
        let_in(rooms, wins, z0, over)
        well.holes.append(flights[f].hole)
        well.wells.append(flights[f + 1].hole)
        way.landing(flights[f].head)
        way.landing(flights[f + 1].foot)
        _hearth(front[0], "left", fires)
        room_kit.furnish(rooms)
    # The loft: a landing between two rooms of beds, each with its dormer.
    rect = (0.0, -2 * jetty, w, d)
    front_y = rect[1]
    inside.slab(0.1, front_y + 0.1, w - 0.1, d - 0.1, loft, flights[2].hole)
    inside.well(flights[2].hole, loft - SLAB, loft, ("front", "right", "back"))
    ka, kb, low = front_y + knee, d - knee, eave - 0.08 + knee * tan
    lofts = [Room(inside, "dorm", a0, ka, left - 0.06, kb, loft, eave), Room(inside, "landing", left + 0.06, ka, right - 0.06, kb, loft, eave),
             Room(inside, "dorm", right + 0.06, ka, a1, kb, loft, eave)]
    for r in lofts:
        r.open_to_roof("x", low, tan)
    for x, pair in ((left, lofts[:2]), (right, lofts[1:])):
        doors_between(inside, "y", x, ka, kb, loft, lofts[0].top, [4.2], [pair[0]], [pair[1]], door="door_plain", under=lofts[0])
    gables = [Window("left", 5.5, 1.0, 1.1, 2.3), Window("right", 5.5, 1.0, 1.1, 2.3)]
    let_in(lofts, gables, eave, over)
    dormers = [(3.4, 1.8), (11.6, 1.8)]
    for r, (x, dw) in zip((lofts[0], lofts[2]), dormers):
        r.alcove(x, dw, front_y, eave)
    rail_round(lofts[1], flights[2], ("left", "right"))
    lofts[0].breast("left", fires)
    room_kit.furnish(lofts)
    for r in (lofts[0], lofts[2]):
        r.light("lantern", r.mid[0], r.mid[1] - 1.6)
        r.light("lantern", r.mid[0], r.mid[1] + 1.9)
    ridge = k.gable_roof(b, m, 0, w, front_y, d, eave, pitch, "slate_green", "timber", overhang=0.5, gable_over=0.45, over_room=knee, floor=loft, dormers=dormers)
    ops = openings(rect, gables)
    with b.flags(camera=True):
        for (x, dw) in dormers:
            k.dormer(b, m, x, front_y, eave, pitch, dw, "slate_green", "plaster_ochre", room=True)
        for i in (1, 3):
            k.gable_wall(b, m @ side_frames(*rect)[i][0], d - front_y, eave, pitch, "plaster_ochre", over, ops[i], "timber")
    k.chimney(b, m, a0 + 0.33, fires, eave + 3.0, ridge + 1.2)
    h.smoke(m, (a0 + 0.33, fires, ridge + 1.8))
    h.sign(b, m @ frame((w * 0.5 - 1.75, 0, 0), (1, 0, 0), (0, -1, 0)), 2.58, 1.3, 0.9, "paint_compact")
    h.wall_lantern(b, m @ frame((w * 0.5 + 1.4, 0, 0), (1, 0, 0), (0, -1, 0)), 2.6)
    return inside


# --- The chapel ------------------------------------------------------------------------------

def chapel(b, m, name, w=9.0, d=17.0, seed=0):
    """Sister Maelis' chapel: lime-washed stone, a steep slate roof, buttresses
    down the sides, a bell-cote on the front gable with its bell, a round
    window over the arched door, a lantern by it. One tall room, open to the
    rafters."""
    inside = ik.Inside(b, m, name, "lime", seed)
    thick, eave, pitch, foot = 0.7, 6.0, 55, k.SILL
    tan = math.tan(math.radians(pitch))
    rect = (0.0, 0.0, w, d)
    wins = [Window("front", w * 0.5, 1.8, 0.0, 3.2, "door", arch=True, style="door_compact"), Window("back", w * 0.5, 1.6, 2.4, 5.0, arch=True)]
    wins += [Window(s, d * f, 1.0, 2.0, 4.8, arch=True) for s in ("left", "right") for f in (0.25, 0.5, 0.75)]
    ops = openings(rect, wins)
    with b.flags(camera=True):
        _walls(b, m, rect, 0.0, eave, thick, ["plaster"] * 4, ops, frame_mat="dressed", plinth=0.7)
    for y in (d * 0.12, d * 0.375, d * 0.625, d * 0.88):
        for x, s in ((0.0, -1), (w, 1)):
            b.hull([m @ Vector((x + s * dx, y + dy, z)) for (dx, z) in ((-0.1, -0.1), (1.0, -0.1), (-0.1, 4.6), (0.3, 4.6)) for dy in (-0.4, 0.4)], "ashlar_old")
    along = m @ frame((0, 0, 0), (0, 1, 0), (-1, 0, 0))
    ridge = k.gable_roof(b, along, 0, d, -w, 0, eave, pitch, "slate", "timber", overhang=0.4, gable_over=0.3, over_room=thick + LINING)
    with b.flags(camera=True):
        for i in (0, 2):
            k.gable_wall(b, m @ side_frames(*rect)[i][0], w, eave, pitch, "plaster", thick, (), "timber")
    q = thick + LINING
    nave = Room(inside, "nave", q, q, w - q, d - q, foot, eave, floor="flagstone")
    nave.open_to_roof("y", eave - 0.08 + q * tan, tan)
    let_in([nave], wins, 0.0, thick)
    inside.slab(0.4, 0.4, w - 0.4, d - 0.4, foot, thick=foot + 0.3)
    # The round window in the front gable, from both sides.
    for z_out, turn, build in ((-0.03, 90, b), (q + 0.03, -90, inside.b)):
        gm = m @ Matrix.Translation((w / 2, z_out, 8.0)) @ Matrix.Rotation(math.radians(turn), 4, "X")
        with build.deco():
            build.cylinder(gm, 1.05, 1.05, -0.06, 0.08, 14, "dressed")
            build.cylinder(gm, 0.82, 0.82, 0.04, 0.1, 14, "glass")
    # The bell-cote over the front gable.
    bm = m @ Matrix.Translation((w / 2, 0.36, 0))
    b.cbox(bm, 0, -0.005, ridge - 1.4, 2.4, 0.75, 1.6, "ashlar")     # proud of the gable's two faces
    for x in (-0.95, 0.95):
        b.cbox(bm, x, 0, ridge + 0.2, 0.5, 0.72, 2.0, "ashlar")
    with b.deco():
        b.hull([bm @ Vector((x, y, z)) for x in (-1.5, 1.5) for (y, z) in ((-0.75, ridge + 2.2), (0.75, ridge + 2.2), (0, ridge + 3.3))], "dressed", roof="slate")
        b.cylinder(bm, 0.42, 0.18, ridge + 0.7, ridge + 1.6, 8, "iron")
        b.cylinder(bm, 0.05, 0.05, ridge + 3.2, ridge + 4.6, 4, "iron")
        b.box(bm, -0.4, 0.4, -0.04, 0.04, ridge + 4.0, ridge + 4.12, "iron")
    h.wall_lantern(b, m @ frame((w * 0.5 + 1.8, 0, 0), (1, 0, 0), (0, -1, 0)), 2.4)
    room_kit.furnish([nave])
    return inside


# --- The Watch house -----------------------------------------------------------------------------

def watch_house(b, m, name, w=10.0, d=8.0, seed=0):
    """The Watch house by the Charter Gate: two storeys of old stone, the
    guardroom and the lock-up below, the Watch's beds above by a stair up the
    outside, the Greyveil banner, a rack of spears, a lantern."""
    inside = ik.Inside(b, m, name, "lime", seed)
    thick, foot, up, eave = 0.6, k.SILL, 3.62, 6.6
    rect = (0.0, 0.0, w, d)
    low = [Window("front", 3.0, 1.2, 0.0, 2.5, "door", style="door_green"), Window("front", 5.2, 0.9, 1.1, 2.4, shutters="paint_green"), Window("left", 4.0, 0.7, 1.2, 2.4),
           Window("right", 2.0, 0.6, 1.6, 2.4), Window("back", 7.9, 0.6, 1.6, 2.4)]
    high = [Window("front", x, 0.9, 0.9, 2.3, shutters="paint_green") for x in (3.0, 7.0)] + [Window("left", 4.0, 0.8, 0.9, 2.2), Window("back", 6.6, 0.8, 0.9, 2.2)]
    high += [Window("right", 4.0, DOOR, 0.0, 2.45, "door", style="door_green")]
    for (z0, z1, wins) in ((0.0, 3.6, low), (3.6, eave, high)):
        with b.flags(camera=True):
            _walls(b, m, rect, z0, z1, thick, ["ashlar_old"] * 4, openings(rect, wins), frame_mat="dressed")
    q = thick + LINING
    stone = {"wall": "ashlar_old", "panel": None}
    top = up + k.SILL - SLAB
    guard = Room(inside, "guardroom", q, q, 6.24, d - q, foot, top)
    cells = [Room(inside, "cell", 6.36, q, w - q, 3.94, foot, top, stone, "flagstone"), Room(inside, "cell", 6.36, 4.06, w - q, d - q, foot, top, stone, "flagstone")]
    doors_between(inside, "y", 6.30, q, d - q, foot, top, [(2.0, 1.12), (6.0, 1.12)], [guard], cells, door="door_plain")
    inside.partition("x", 4.0, 6.36, w - q, foot, top)
    let_in([guard] + cells, low, 0.0, thick)
    inside.slab(0.4, 0.4, w - 0.4, d - 0.4, foot, thick=foot + 0.3)
    _hearth(guard, "back", 2.6)
    floor = 3.6 + k.SILL
    beds = Room(inside, "barracks", q, q, w - q, d - q, floor, eave - 0.06)
    let_in([beds], high, 3.6, thick)
    inside.slab(0.3, 0.3, w - 0.3, d - 0.3, floor)
    inside.slab(0.3, 0.3, w - 0.3, d - 0.3, eave + 0.09, thick=0.15, floor=False)
    _hearth(beds, "back", 2.6)
    room_kit.furnish([guard] + cells + [beds])
    ridge = k.gable_roof(b, m, 0, w, 0, d, eave, 42, "slate", "timber", overhang=0.45, gable_over=0.35)
    k.gable_end(b, m, 0, w, 0, d, eave, 42, "ashlar_old", thick, overhang=0.45)
    k.chimney(b, m, 2.6, d - q - 0.33, eave + 0.1, ridge + 1.0)
    h.smoke(m, (2.6, d - q - 0.33, ridge + 1.6), 1.0)
    # The outside stair, up the east end from behind to a landing at the door.
    wide, end, off = 1.3, 4.0 + 0.72, w + 0.08
    st.stone_flight(b, m @ frame((off + wide, 0, 0), (-1, 0, 0), (0, -1, 0)) @ Matrix.Translation((0.0, -end - 21 * 0.24, 0.0)), 3.6, wide, left=True, mat="ashlar", floor=-0.4)
    b.box(m, off, off + wide, 4.0 - 0.9, end, -0.4, 3.6, "ashlar")
    b.box(m, w - 0.12, off + 0.05, 4.0 - 0.8, end - 0.1, 3.0, 3.56, "ashlar")    # in under the door's sill: floors lap
    b.box(m, off + wide, off + 0.28 + wide, 4.0 - 0.9, end, -0.4, 4.5, "ashlar")
    b.box(m, off, off + 0.28 + wide, 4.0 - 1.18, 4.0 - 0.9, -0.4, 4.5, "ashlar")
    h.banner_pole(b, m @ Matrix.Translation((-0.6, -0.8, 0)), 7.0, "banner_watch")
    with b.deco():
        for i in range(5):
            b.cylinder(m @ Matrix.Translation((7.3 + i * 0.3, -0.35, 0)), 0.03, 0.03, 0.0, 2.6, 4, "timber")
        b.box(m, 7.1, 8.8, -0.42, -0.3, 1.6, 1.7, "timber")
    h.wall_lantern(b, m @ frame((4.2, 0, 0), (1, 0, 0), (0, -1, 0)), 2.7)
    return inside


# --- Sheds and halls ---------------------------------------------------------------------------

def fish_hall(b, m, name, w=18.0, d=10.0, seed=0):
    """The fish hall: an open timber hall on stone pier bases, a long tiled
    roof with a louvre, gutting tables and barrels under it."""
    inside = ik.Inside(b, m, name, "boards", seed)
    xs = [w * i / 4 for i in range(5)]
    for x in xs:
        for y in (0.0, d):
            b.cbox(m, x, y, 0.0, 0.8, 0.8, 0.8, "ashlar")
            b.cbox(m, x, y, 0.8, 0.38, 0.38, 3.4, "timber")
    with b.deco():
        for y in (0.0, d):
            b.beam(m, (-0.2, y, 4.2), (w + 0.2, y, 4.2), 0.32, 0.36)
        for x in xs:
            b.beam(m, (x, -0.2, 4.2), (x, d + 0.2, 4.2), 0.3, 0.34)
            b.beam(m, (x, 0.4, 3.0), (x, 2.0, 4.1), 0.2, 0.2)
            b.beam(m, (x, d - 0.4, 3.0), (x, d - 2.0, 4.1), 0.2, 0.2)
    ridge = k.gable_roof(b, m, -0.4, w + 0.4, -0.4, d + 0.4, 4.4, 38, "tile_red", "timber", overhang=0.9, gable_over=0.7)
    # The louvre on the ridge.
    lm = m @ Matrix.Translation((w / 2, d / 2, 0))
    with b.deco():
        b.cbox(lm, 0, 0, ridge - 0.5, 2.4, 1.6, 1.4, "boards_grey")
        k.gable_roof(b, lm, -1.6, 1.6, -1.1, 1.1, ridge + 0.85, 40, "tile_red", "timber", overhang=0.3, gable_over=0.2, thick=0.14, ridge_cap=False)
    for i in range(4):
        x = w * (i + 0.5) / 4
        for y in (d * 0.3, d * 0.58):
            inside.put("table_fish", x, y, 0.06, 0.0 if (i + int(y)) % 2 else 180.0)
        inside.put("basket_herring" if i % 2 else "basket_empty", x + 1.35, d * 0.44, 0.06, 20.0 * i)
        inside.put("lantern", x, d * 0.44, 4.03)
    for i in range(6):
        k.barrel(b, m @ k.at(1.2 + i * 2.6, d - 1.0, 0), 0.95, "barrel_fish")
    return inside


def _barn(b, m, name, kind, rect, floor, eave, pitch, mat, roof, thick, wins, seed, over=0.5, end=0.4):
    """A one-room timber building open to its rafters, the ridge along x."""
    inside = ik.Inside(b, m, name, "boards", seed)
    x0, y0, x1, y1 = rect
    tan = math.tan(math.radians(pitch))
    gables = [w for w in wins if getattr(w, "gable", False)]
    walls = [w for w in wins if w not in gables]
    with b.flags(camera=True):
        _walls(b, m, rect, floor, eave, thick, [mat] * 4, openings(rect, walls))
        for i in (1, 3):
            k.gable_wall(b, m @ side_frames(*rect)[i][0], y1 - y0, eave, pitch, mat, thick, openings(rect, gables)[i], "timber")
    q = thick + LINING
    ridge = k.gable_roof(b, m, x0, x1, y0, y1, eave, pitch, roof, "timber", overhang=over, gable_over=end, over_room=q)
    r = Room(inside, kind, x0 + q, y0 + q, x1 - q, y1 - q, floor + k.SILL, eave)
    r.open_to_roof("x", eave - 0.08 + q * tan, tan)
    let_in([r], walls, floor, thick)
    let_in([r], gables, eave, thick)
    inside.slab(x0 + 0.08, y0 + 0.08, x1 - 0.08, y1 - 0.08, floor + k.SILL, thick=0.4)
    return inside, r, ridge


def sawmill(b, m, name, w=12.0, d=8.0, wheel_r=3.2, seed=0):
    """The sawmill on the river: a timber mill on a stone footing, its
    undershot wheel turning in the race on its south side (-y), the saw bench
    on its floor, stacked boards and logs about it."""
    b.box(m, -0.3, w + 0.3, -0.3, d + 0.3, -1.5, 1.2, "ashlar_old")
    wins = [Window("front", 8.4, 1.0, 1.0, 2.0), Window("front", 2.0, 1.0, 1.0, 2.0), Window("back", 4.8, 1.2, 1.0, 2.0), Window("left", 4.0, 1.0, 1.0, 2.0),
            Window("right", 4.4, 2.4, 0.0, 2.7, "door", style="door_plain")]
    inside, r, ridge = _barn(b, m, name, "mill", (0.0, 0.0, w, d), 1.2, 4.6, 40, "boards_grey", "shingle", 0.2, wins, seed)
    # Steps up to its doors, as wide as they are.
    st.stone_flight(b, m @ frame((w + 0.33, 0, 0), (0, 1, 0), (-1, 0, 0)) @ Matrix.Translation((3.0, -7 * 0.26, -0.1)), 1.3, 2.8, 0.26, mat="ashlar", floor=-1.2)
    # The wheel, on its axle out from the south wall, turning along it.
    wm = m @ Matrix.Translation((w * 0.45, -1.35, 1.6)) @ Matrix.Rotation(math.radians(-90), 4, "X")
    with b.deco():
        seg = 16
        for side in (-0.7, 0.7):
            for i in range(seg):
                a0, a1 = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
                p0 = (math.cos(a0) * wheel_r, math.sin(a0) * wheel_r, side)
                b.beam(wm, p0, (math.cos(a1) * wheel_r, math.sin(a1) * wheel_r, side), 0.16, 0.2)
                if i % 4 == 0:
                    b.beam(wm, (0, 0, side), p0, 0.12, 0.14)
        for i in range(seg):
            a = 2 * math.pi * (i + 0.5) / seg
            p = (math.cos(a) * (wheel_r - 0.2), math.sin(a) * (wheel_r - 0.2))
            b.hull([wm @ Vector((p[0] + math.cos(a) * dr, p[1] + math.sin(a) * dr, z)) for dr in (-0.4, 0.4) for z in (-0.72, 0.72)]
                   + [wm @ Vector((p[0] + math.cos(a) * dr - math.sin(a) * 0.06, p[1] + math.sin(a) * dr + math.cos(a) * 0.06, z)) for dr in (-0.4, 0.4) for z in (-0.72, 0.72)], "timber")
        b.cylinder(wm, 0.2, 0.2, -1.25, 1.4, 8, "iron")
        # What its far end lies on.
        for s in (-1, 1):
            b.beam(m, (w * 0.45 + s * 0.75, -2.42, -0.4), (w * 0.45 + s * 0.12, -2.42, 1.3), 0.17, 0.15)
        b.box(m, w * 0.45 - 0.34, w * 0.45 + 0.34, -2.53, -2.31, 1.24, 1.42, "timber")
    # Logs and boards.
    for i in range(7):
        y, z = d + 2.0 + (i % 3) * 0.7, (i // 3) * 0.6
        b.cylinder(m @ Matrix.Translation((0, y, 0.35 + z)) @ Matrix.Rotation(math.radians(90), 4, "Y"), 0.34, 0.3, -1.0 - 0.05 * i, 7.5 + b.rng.random(), 8, "timber", cx=0.0)
    for i in range(4):
        b.box(m, w + 1.0, w + 4.5, -1.6 + i * 0.05, 0.6, i * 0.25, i * 0.25 + 0.22, "timber_new")
    room_kit.furnish([r])
    return inside


def yard_shed(b, m, name, w=10.0, d=6.0, seed=0):
    """The shipyard's shed: tarred boards, wide doors to the slip."""
    wins = [Window("back", 5.0, 2.8, 0.0, 2.6, "door", style="door_plain"), Window("front", 3.0, 1.1, 1.0, 2.0), Window("front", 7.2, 1.1, 1.0, 2.0),
            Window("right", 3.0, 0.9, 1.0, 2.0)]
    inside, r, ridge = _barn(b, m, name, "yard_shed", (0.0, 0.0, w, d), 0.0, 3.0, 35, "boards_tarred", "shingle", 0.2, wins, seed)
    room_kit.furnish([r])
    return inside
