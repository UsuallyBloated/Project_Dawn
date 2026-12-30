# Builds Coldrun, the harbour town, outside and in, with the building kits
# (town_kit.py, harbour_kit.py, house_kit.py, hall_kit.py, wall_kit.py) on the
# zone's real ground, and exports it for the game into assets/models/town/:
#   <part>.glb, <part>.solids.json   each part of the town as seen from outside,
#                                    and every solid of it, its insides' too
#   insides_<part>.glb               the rooms of its buildings, a mesh each
#   indoors.glb                      the furniture and the stairs, drawn once each
#   doors.glb                        the doors' leaves, drawn once each
#   coldrun.json                     what the game's ZoneTown and ZoneDoors read
#   insides.json                     what stands in the rooms (ZoneInsides)
#
#   blender --background --factory-startup --python tools/blender/build_coldrun.py -- [--blend <file>]
#   blender --background --factory-startup --python tools/blender/build_coldrun.py -- --render <out_dir> [shots]
#   blender --background --factory-startup --python tools/blender/build_coldrun.py -- --zfight-only [--all]
#   blender --background --factory-startup --python tools/blender/build_coldrun.py -- --rooms 1/6
#
# Before exporting, every face is checked for flush faces (zfight.py: two
# faces of different pieces in one plane, facing the same way and
# overlapping, or a face laid exactly on the ground). A hit fails the build
# and nothing is written; --zfight-only reports and writes nothing (--all
# prints every hit). The rooms are checked apart, being most of the work:
# --rooms 1/10 checks the first tenth of the buildings with everything that
# stands in them, walks a body to each room, and writes nothing;
# tools/blender/check_rooms.sh runs the ten side by side.
#
# The town is built in map coordinates (x east, y north: the map's z; z up),
# which the glTF exporter turns into the game's world (x, up, -north): the
# exported meshes need no transform. The ground is read from
# scenes/world.tscn (the TerrainMesh's heights, the same triangles the game
# and the server stand on), so run tools/author_terrain.gd first whenever the
# terrain changes, and this after it. Then tools/export_obstacles.gd, since
# the town's solids are part of the zone's obstacle data.
#
# The plan and the story: docs/design/harbour_town_plan.md. The levels of the
# terraces are LOCKSTEP by hand with data/terrain_features.toml ([[terrace]]).

import json
import math
import os
import random
import re
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import town_kit as k  # noqa: E402
import hall_kit  # noqa: E402
import harbour_kit as h  # noqa: E402
import house_kit  # noqa: E402
import interior_kit as ik  # noqa: E402
import open_air  # noqa: E402
import poke_check  # noqa: E402
import walk_check  # noqa: E402
import wall_kit  # noqa: E402
import zfight  # noqa: E402
from town_kit import Builder, at, frame  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_DIR = os.path.join(k.REPO, "assets", "models", "town")
SCENE = os.path.join(k.REPO, "scenes", "world.tscn")

# --- The town's numbers (map coordinates) ---------------------------------------------

QUAY_Z = 2.5        # the waterfront and the quay
MARKET_Z = 8.0      # the market
UPPER_Z = 15.0      # the upper town
BASIN_Z = -4.0      # the dredged basin in front of the quay
WEST_X = -905.0     # the west wall's outer face
EAST_X = -735.0     # the east wall's outer face
NORTH_Y = -650.0    # the north wall's outer face
WALL_T = 2.2
IN_W = WEST_X + WALL_T
IN_E = EAST_X - WALL_T
IN_N = NORTH_Y - WALL_T
QUAY_FACE = -811.0  # the quay's face over the basin
FRONT = -800.0      # where the quay meets the waterfront's own ground
BANK1 = -760.0      # the face of the market's retaining wall (its top at -750)
BANK2 = -710.0      # the face of the upper town's retaining wall (its top at -700)
AXIS_X = -822.0     # the town's main stairs and the market's middle
ARRIVAL = (-822.0, -739.0, MARKET_Z)

# The six people of the town (map x, y, the level they stand on, and the map
# direction they face). The NPC nodes in scenes/world.tscn and the server's
# npcs.toml stand here (tools/check_town_lockstep.gd holds the three together).
# Thalia and Brom stand behind their counters, where the rooms' own numbers put
# them (`keeps`).
SOUTH, EAST = (0.0, -1.0), (1.0, 0.0)
SERVICE = {
    "Hadrik": (-892.5, -769.5, QUAY_Z + 0.1, SOUTH),
    "Elara": (-844.0, -734.6, MARKET_Z, SOUTH),
    "Sister Maelis": (-815.5, -695.0, UPPER_Z, SOUTH),
    "Aldric the Guard": (-744.5, -683.0, UPPER_Z, EAST),
}
# Stairs up the two banks: [x of the west side, width].
STAIRS_1 = [(-878.0, 4.0), (AXIS_X - 3.0, 6.0), (-784.0, 4.0)]
STAIRS_2 = [(-866.0, 4.0), (AXIS_X - 3.0, 6.0), (-792.0, 4.0)]
GATES = {
    "the Shore Gate": (WEST_X, -782.0, QUAY_Z),
    "the Water Gate": (EAST_X, -782.0, QUAY_Z),
    "the Charter Gate": (EAST_X, -676.0, UPPER_Z),
    "the Keep postern": (-884.0, NORTH_Y, UPPER_Z),
}
KEEP_AT = (-830.0, -520.0)


# --- The ground -------------------------------------------------------------------------

class Ground:
    """The TerrainMesh's heights from scenes/world.tscn, sampled on the same
    triangles as TerrainMesh.height_at (scripts/terrain_mesh.gd)."""

    def __init__(self, path):
        text = open(path, encoding="utf-8").read()
        node = text.index('[node name="TerrainMesh"')
        body = text[node:text.index("\n[node", node + 10)]
        self.grid = int(re.search(r"grid_size = (\d+)", body).group(1))
        self.cell = float(re.search(r"cell_size = ([0-9.]+)", body).group(1))
        nums = re.search(r"heights = PackedFloat32Array\(([^)]*)\)", body).group(1)
        self.h = [float(v) for v in nums.split(",")]
        assert len(self.h) == (self.grid + 1) ** 2

    def world(self, x, z):
        extent = self.grid * self.cell
        lx, lz = x + extent / 2, z + extent / 2
        if not (0 <= lx <= extent and 0 <= lz <= extent):
            return -60.0
        fx, fz = lx / self.cell, lz / self.cell
        cx, cz = min(int(fx), self.grid - 1), min(int(fz), self.grid - 1)
        u, v = fx - cx, fz - cz
        row = self.grid + 1
        i = cz * row + cx
        if u + v <= 1.0:
            h00 = self.h[i]
            return h00 + u * (self.h[i + 1] - h00) + v * (self.h[i + row] - h00)
        h11 = self.h[i + row + 1]
        return h11 + (1 - u) * (self.h[i + row] - h11) + (1 - v) * (self.h[i + 1] - h11)

    def at(self, x, y):
        """The ground at a map point (map y is the map's north)."""
        return self.world(x, -y)


GROUND = None


def g(x, y):
    return GROUND.at(x, y)


# --- Parts --------------------------------------------------------------------------------

PARTS = {}
# Trees for the game to plant from its scenery models: (model, x, y, level).
TREES = []
# How far each part is drawn (metres): the town is the bay's landmark.
RANGES = {"walls": 2200.0, "keep": 2600.0, "waterfront": 1600.0, "market": 1600.0, "upper": 1600.0,
          "harbour": 1600.0, "paving": 260.0, "props": 220.0, "stilts": 900.0, "shipyard": 900.0,
          "sawmill": 900.0}


def part(name):
    if name not in PARTS:
        PARTS[name] = Builder(name, 1000 + len(PARTS))
    return PARTS[name]


# --- The town -------------------------------------------------------------------------------

def build_ground_works():
    b = part("walls")
    p = part("paving")
    # The quay along the whole waterfront, steps down its face for boats.
    quay_w0, quay_w1 = WEST_X - 3.0, EAST_X + 3.0
    h.quay(b, frame((quay_w0, QUAY_FACE, 0), (1, 0, 0), (0, 1, 0)), quay_w1 - quay_w0, FRONT - QUAY_FACE,
           QUAY_Z, BASIN_Z, steps_at=(40.0, 120.0))
    h.paving(p, Matrix.Identity(4), quay_w0, quay_w1, QUAY_FACE + 0.6, FRONT, QUAY_Z, "flags")
    # The two banks: a retaining wall and its fill, cut for the stairs.
    for (face, z_lo, z_hi, stairs) in ((BANK1, QUAY_Z, MARKET_Z, STAIRS_1), (BANK2, MARKET_Z, UPPER_Z, STAIRS_2)):
        x = IN_W
        gaps = []
        for sx, sw in sorted(stairs):
            h.retaining(b, frame((x, face, 0), (1, 0, 0), (0, 1, 0)), sx - x, z_lo, z_hi, 10.0)
            h.paving(p, Matrix.Identity(4), x, sx, face + 0.45, face + 10.0, z_hi)
            h.stair(b, at(sx, face), sw, z_lo, z_hi, 10.0)
            gaps.append((sx - IN_W, sx + sw - IN_W))
            x = sx + sw
        h.retaining(b, frame((x, face, 0), (1, 0, 0), (0, 1, 0)), IN_E - x, z_lo, z_hi, 10.0)
        h.paving(p, Matrix.Identity(4), x, IN_E, face + 0.45, face + 10.0, z_hi)
        h.parapet(b, frame((IN_W, face, 0), (1, 0, 0), (0, 1, 0)), IN_E - IN_W, z_hi, gaps=gaps)
    # The terraces' own paving.
    h.paving(p, Matrix.Identity(4), IN_W, IN_E, FRONT, BANK1, QUAY_Z)
    h.paving(p, Matrix.Identity(4), IN_W, IN_E, BANK1 + 10.0, BANK2, MARKET_Z)
    h.paving(p, Matrix.Identity(4), IN_W, IN_E, BANK2 + 10.0, IN_N, UPPER_Z)


def build_walls():
    """The town wall: every tower and gate is climbed inside, and one walks
    from each to the next along the top."""
    b = part("walls")
    middle = wall_kit.MIDDLE
    small, charter, postern = 3.6, 4.2, 3.0         # the gates' ways
    # The west and east walls: a tower at the sea end, one on each bank (in
    # its slope, so they hide the step in the wall), one at the corner.
    y1, y2, corner = BANK1 + 5.0, BANK2 + 5.0, NORTH_Y - middle
    for side, face in ((-1, WEST_X), (1, EAST_X)):
        x, out = face - side * middle, (side, 0, 0)
        for kind, y, base in (("sea", FRONT, QUAY_Z), ("bank1", y1, QUAY_Z), ("bank2", y2, MARKET_Z), ("corner", corner, UPPER_Z)):
            wall_kit.town_tower(b, at(x, y, base), "tower_%s_%s" % (kind, "west" if side < 0 else "east"), kind, side, seed=side)
        gate = GATES["the Shore Gate" if side < 0 else "the Water Gate"][1]
        wall_kit.wall_between(b, (x, FRONT, "tower"), (x, gate, small), QUAY_Z, out)
        wall_kit.wall_between(b, (x, gate, small), (x, y1, "tower"), QUAY_Z, out, hoarding=(4.0, 11.0))
        wall_kit.wall_between(b, (x, y1, "tower"), (x, y2, "tower"), MARKET_Z, out, hoarding=(12.0, 26.0) if side > 0 else None)
        if side > 0:
            gate = GATES["the Charter Gate"][1]
            wall_kit.wall_between(b, (x, y2, "tower"), (x, gate, charter), UPPER_Z, out)
            wall_kit.wall_between(b, (x, gate, charter), (x, corner, "tower"), UPPER_Z, out)
        else:
            wall_kit.wall_between(b, (x, y2, "tower"), (x, corner, "tower"), UPPER_Z, out)
    # The north wall, with the postern to the Keep and a tower behind the chapel.
    post = GATES["the Keep postern"][0]
    wall_kit.town_tower(b, at(AXIS_X, corner, UPPER_Z), "tower_axis", "axis", -1)
    ends = [(WEST_X + middle, "tower"), (post, postern), (AXIS_X, "tower"), (EAST_X - middle, "tower")]
    for (xa, a), (xc, c) in zip(ends, ends[1:]):
        wall_kit.wall_between(b, (xa, corner, a), (xc, corner, c), UPPER_Z, (0, 1, 0), hoarding=(24.0, 48.0) if xa == AXIS_X else None)
    # The gates: their frames look out of the town.
    for name, yaw, way in (("the Shore Gate", -90, small), ("the Water Gate", 90, small), ("the Charter Gate", 90, charter), ("the Keep postern", 180, postern)):
        x, y, z = GATES[name]
        wall_kit.gatehouse(b, at(x, y, z, yaw), name.replace("the ", "").replace(" ", "_").lower(), way, {small: 3.8, charter: 4.6, postern: 3.2}[way],
                           chamber=way == charter, upper="plaster_rose" if way == postern else "plaster_ochre", seed=len(name))


def keeps(who, inside, facing=SOUTH):
    """`who` serves in that inside, behind its counter."""
    x, y = inside.keeper
    p = inside.m @ Vector((x, y, inside.rooms[0].z))
    SERVICE[who] = (round(p.x, 2), round(p.y, 2), round(p.z, 2), facing)


# The narrowest plot a house stands on: less, and nobody gets by the stairs.
NARROWEST = 5.3


def townhouse_row(part_name, x0, x1, front_y, z, seed, depth=9.5, skip=(), shops=(), back_from=99.0, ends=(True, True)):
    """Tall jettied houses along a street, side by side from x0 to x1, their
    fronts at front_y facing -y (south). `shops` are the trades of some of
    them, by their place in the row; `back_from` is how high the ground behind
    them rises over the street (0: it does not, and each has a back door);
    `ends` says whether the row's two ends stand clear of what is next."""
    b = part(part_name)
    rng = random.Random(seed)
    grounds = ["ashlar", "plaster_ochre", "plaster", "plaster_rose", "ashlar_old"]
    uppers = ["plaster", "plaster_ochre", "plaster_rose", "plaster"]
    roofs = ["slate", "slate_green", "tile_red", "slate", "shingle"]
    x = x0
    row = []
    while x < x1 - NARROWEST:
        w = min(rng.choice([5.6, 6.0, 6.4, 7.0]), x1 - x)
        rest = x1 - x
        if rest - w - 0.2 < NARROWEST:
            # The last plot: all of what is left, or two alike, or a wide one
            # and an alley.
            w = rest if rest < 7.6 else (rest - 0.2) / 2 if rest > 2 * NARROWEST + 0.2 else 7.2
        if any(a - 0.2 < x + w and x < c + 0.2 for a, c in skip):
            x += 0.5
            continue
        floors = rng.choice([3, 3, 4])
        row.append((x, w, at(x + 0.15, front_y + rng.uniform(-0.3, 0.2), z, rng.uniform(-1.0, 1.0)), floors, rng.choice(grounds), rng.choice(uppers),
                    rng.choice(roofs)))
        x += w + 0.2
    for i, (x, w, m, floors, ground, upper, roof) in enumerate(row):
        # A side nobody stands against has windows in it.
        left = ends[0] if i == 0 else x - (row[i - 1][0] + row[i - 1][1]) > 2.5
        right = ends[1] if i == len(row) - 1 else row[i + 1][0] - (x + w) > 2.5
        house_kit.townhouse(b, m, "%s_%d_%d" % (part_name, seed, i), w - 0.3, depth, floors, 0.45, ground, upper, roof,
                            shop=dict(shops).get(i), seed=seed * 31 + i, left=left, right=right, back_from=back_from, back_door=back_from <= 0.0)


def build_waterfront():
    b = part("waterfront")
    # The bank behind the row rises to the market's level and its parapet.
    bank = MARKET_Z - QUAY_Z + 1.2
    hall_kit.smithy(b, at(-900.5, -771.8, QUAY_Z), "smithy", 16.0, 11.0)
    keeps("Thalia Mourne", hall_kit.counting_house(b, at(-858.0, -770.6, QUAY_Z), "counting_house", 18.0, 10.0))
    townhouse_row("waterfront", -872.4, -858.2, -769.8, QUAY_Z, 3, shops=((0, "chandler"),), back_from=bank, ends=(True, False))
    townhouse_row("waterfront", -838.6, -825.2, -769.9, QUAY_Z, 5, shops=((1, "apothecary"),), back_from=bank, ends=(False, True))
    townhouse_row("waterfront", -818.8, -806.4, -769.9, QUAY_Z, 7, shops=((0, "baker"),), back_from=bank, ends=(True, False))
    hall_kit.fish_hall(b, at(-804.0, -772.0, QUAY_Z), "fish_hall", 17.0, 10.0)
    house_kit.townhouse(b, at(-779.6, -771.0, QUAY_Z), "harbourmasters", 8.0, 10.5, 4, 0.4, "ashlar", "plaster_ochre", "slate_green", seed=71,
                        left=True, back_from=bank)
    townhouse_row("waterfront", -771.0, -752.0, -769.8, QUAY_Z, 9, back_from=bank, ends=(False, True))
    # Lamps along the quay, cargo on it.
    rng = random.Random(11)
    pr = part("props")
    for x in range(-896, -740, 18):
        h.lamp_post(pr, at(x + 4.0, -797.5, QUAY_Z), piece="lamp_post_quay")
    for (x, y) in ((-880, -792), (-812, -790), (-770, -793), (-748, -788)):
        h.cargo(pr, at(x, y, QUAY_Z), rng, 6, 1.6)
    for x in range(-900, -738, 7):
        k.bollard(pr, at(x + 0.5, -809.8, QUAY_Z))
    h.net_frame(pr, at(-760.0, -785.0, QUAY_Z), 4.0)
    h.net_frame(pr, at(-752.0, -786.5, QUAY_Z, 12), 3.5)


def build_harbour():
    b = part("harbour")
    for (x, length, wid) in ((-872.0, 34.0, 4.2), (-830.0, 42.0, 5.0), (-790.0, 32.0, 4.2)):
        k.pier(b, at(x, QUAY_FACE), length, wid, QUAY_Z - 0.2, BASIN_Z)
    k.treadwheel_crane(b, at(-830.0, QUAY_FACE + 5.0, QUAY_Z))
    # The middle pier's east side is The Abstention's berth (place_abstention.py).
    rng = random.Random(23)
    for (x, y, yaw) in ((-866.5, -822, 2), (-866.3, -835, -4), (-836.5, -828, 3), (-836.4, -843, -2),
                        (-784.5, -826, 6), (-795.4, -838, -5), (-850.0, -818, 85)):
        k.rowboat(b, at(x, y, 0.0, yaw), 5.4, 1.7, -0.12)
    h.cargo(b, at(-829.0, -830.0, QUAY_Z - 0.2), rng, 5, 1.2)
    # The mole from the sea tower out round the basin, the light on its head.
    h.mole(b, [(-907.5, -806.0), (-911.0, -846.0), (-899.0, -872.0), (-872.0, -886.0), (-847.0, -889.5)], 6.0,
           2.4, -4.5)
    wall_kit.light_tower(b, at(-850.0, -889.5, 2.4), "light_tower")


def build_market():
    b = part("market")
    bank = UPPER_Z - MARKET_Z + 1.2
    hall_kit.inn(b, at(-900.0, -724.0, MARKET_Z), "inn", 15.0, 12.0)
    townhouse_row("market", -883.6, -867.0, -720.0, MARKET_Z, 13, shops=((1, "baker"),), back_from=bank, ends=(False, True))
    townhouse_row("market", -861.6, -839.5, -720.0, MARKET_Z, 15, shops=((1, "draper"), (2, "potter")), back_from=bank, ends=(True, False))
    house_kit.townhouse(b, at(-838.0, -720.3, MARKET_Z), "broms_shop", 6.4, 9.5, 3, 0.45, "ashlar", "plaster_ochre", "tile_red", shop="general", seed=91,
                        right=True, back_from=bank)
    keeps("Brom", b.insides[-1])
    townhouse_row("market", -818.6, -792.6, -720.0, MARKET_Z, 17, shops=((0, "apothecary"), (2, "draper")), back_from=bank)
    townhouse_row("market", -787.6, -738.0, -720.0, MARKET_Z, 19, shops=((1, "potter"), (4, "chandler")), back_from=bank)
    # The square: the cross, the well, Elara's stall, a notice board, lamps.
    h.market_cross(b, at(AXIS_X, -733.0, MARKET_Z))
    h.well(b, at(-806.0, -738.0, MARKET_Z))
    # Elara's stall: she stands behind its counter (SERVICE).
    h.stall(b, at(-846.0, -736.2, MARKET_Z), 4.0, 2.4, "paint_red")
    h.stall(b, at(-862.0, -738.0, MARKET_Z), 4.0, 2.4, "paint_green")
    h.stall(b, at(-797.0, -742.0, MARKET_Z), 3.6, 2.2, "paint_compact")
    pr = part("props")
    for (x, y) in ((-838, -745), (-806, -745), (-872, -738), (-772, -738)):
        h.lamp_post(pr, at(x, y, MARKET_Z))
    rng = random.Random(29)
    for (x, y) in ((-864, -746), (-776, -746)):
        h.cargo(pr, at(x, y, MARKET_Z), rng, 4, 1.2)
    h.banner_pole(pr, at(-813.0, -732.0, MARKET_Z), 7.5)


def build_upper():
    b = part("upper")
    hall_kit.chapel(b, at(AXIS_X - 4.5, -690.0, UPPER_Z), "chapel", 9.0, 17.0)
    # The chapel's yard: a low wall with its gate on the stair's line, stones.
    zy = UPPER_Z
    h.yard_wall(b, [(AXIS_X - 12.0, -690.0, zy), (AXIS_X - 12.0, -698.5, zy), (AXIS_X - 2.0, -698.5, zy)])
    h.yard_wall(b, [(AXIS_X + 2.0, -698.5, zy), (AXIS_X + 12.0, -698.5, zy), (AXIS_X + 12.0, -690.0, zy)])
    rng = random.Random(31)
    for i in range(6):
        x = AXIS_X - 10.5 + (i % 3) * 2.2
        y = -692.5 - (i // 3) * 2.6
        h.gravestone(b, at(x, y, zy, rng.uniform(-8, 8)), rng.uniform(0.8, 1.1))
    hall_kit.watch_house(b, at(-760.0, -690.0, UPPER_Z), "watch_house", 10.0, 8.0)
    # Nothing stands behind these: they have back doors to the lane.
    townhouse_row("upper", -900.0, -868.0, -667.0, UPPER_Z, 41, depth=9.0, skip=[(-889.0, -879.0)], back_from=0.0)
    townhouse_row("upper", -864.0, -832.0, -667.0, UPPER_Z, 43, depth=9.0, back_from=0.0)
    townhouse_row("upper", -811.0, -770.0, -667.0, UPPER_Z, 47, depth=9.0, back_from=0.0)
    townhouse_row("upper", -862.0, -836.0, -690.0, UPPER_Z, 53, depth=8.5, back_from=0.0)
    townhouse_row("upper", -790.0, -770.0, -690.0, UPPER_Z, 59, depth=8.5, back_from=0.0)
    pr = part("props")
    for (x, y) in ((-850, -703), (-794, -703), (-760, -676)):
        h.lamp_post(pr, at(x, y, UPPER_Z))
    # The upper town's gardens, where a second row of houses might stand:
    # trees the game plants from its own scenery models (TREES), low walls.
    for (x0, x1) in ((-900.0, -868.0), (-806.0, -794.0)):
        h.yard_wall(b, [(x0, -690.5, UPPER_Z), (x1, -690.5, UPPER_Z)], 0.9)
        for i, x in enumerate(range(int(x0) + 4, int(x1) - 2, 7)):
            TREES.append(("broadleaf", x + (i % 2) * 1.5, -684.0 - (i % 3) * 2.0, UPPER_Z))
    TREES.append(("broadleaf", AXIS_X - 9.0, -694.0, UPPER_Z))
    TREES.append(("broadleaf", -760.0, -742.0, MARKET_Z))


def build_keep():
    b = part("keep")
    x0, y0 = KEEP_AT
    top = g(x0, y0)
    wall_kit.keep(b, at(x0, y0, top), "keep", ground=lambda x, y: g(x0 + x, y0 + y) - top)


def build_stilts():
    b = part("stilts")
    # The Stilts: fisher cottages on piles over the basin's east end, off the
    # quay's end, and the plank walk out to them (a deck at the pier's height,
    # stood on, a body swimming under it).
    homes = [(-752.0, -826.0, -6), (-737.0, -838.0, 8), (-754.0, -852.0, -12), (-733.0, -862.0, 4)]
    for i, (x, y, yaw) in enumerate(homes):
        bed = min(g(x, y), -0.5) - 0.5
        house_kit.fisher_cottage(b, at(x, y, 0.0, yaw), "cottage_%d" % i, 6.0 + (i % 2) * 0.6, 4.8, 2.4, 0.0, bed, seed=i + 3)
    # (Clear of the first one's store, whose eave is lower than a head.)
    walk = [(-738.0, -810.5), (-742.2, -822.0), (-742.6, -834.0), (-746.0, -846.0), (-741.0, -857.0)]
    with b.flags(standable=True):
        for i, ((ax, ay), (cx, cy)) in enumerate(zip(walk, walk[1:])):
            # Each plank a hair higher than the last, so where they overlap at
            # a joint no two tops share a plane.
            zt = 2.3 + 0.012 * (i % 2)
            a, c = Vector((ax, ay, zt)), Vector((cx, cy, zt))
            d = (c - a).normalized()
            n = Vector((-d.y, d.x, 0)) * 0.75
            b.hull([a + n, a - n, c + n, c - n, a + n - Vector((0, 0, 0.12)), a - n - Vector((0, 0, 0.12)),
                    c + n - Vector((0, 0, 0.12)), c - n - Vector((0, 0, 0.12))], "deck")
        # The planks across to the first cottage and to the two east of the
        # walk, a hair higher than it (no two tops in one plane) and under the
        # decks.
        for (ax, ay), (cx, cy) in (((-742.2, -827.6), (-745.6, -827.2)), ((-743.0, -836.0), (-737.0, -836.5)), ((-741.6, -856.2), (-733.0, -858.6))):
            a, c = Vector((ax, ay, 2.34)), Vector((cx, cy, 2.34))
            d = (c - a).normalized()
            n = Vector((-d.y, d.x, 0)) * 0.6
            lo = Vector((0, 0, 0.12))
            b.hull([a + n, a - n, c + n, c - n, a + n - lo, a - n - lo, c + n - lo, c - n - lo], "deck")
    with b.deco():
        for (ax, ay), (cx, cy) in zip(walk, walk[1:]):
            for t in (0.0, 0.5):
                x, y = ax + (cx - ax) * t, ay + (cy - ay) * t
                b.cylinder(Matrix.Translation((x, y, 0)), 0.12, 0.11, min(g(x, y), 0.0) - 0.8, 2.2, 6, "timber")


def build_shipyard():
    b = part("shipyard")
    x, y = -952.0, -808.0
    z = g(x, y)
    m = at(x, y, max(z, 0.2), 200)

    def bed(u, v):
        p = m @ Vector((u, v, 0))
        return g(p.x, p.y) - p.z

    h.ship_on_stocks(b, m, 22.0, 6.0, bed)
    # The slipway: timber ways down into the water.
    with b.deco():
        for sx in (-1.6, 1.6):
            b.beam(at(x, y, 0, 200), (sx, -14.0, max(z, 0.2) - 0.6), (sx, 13.0, max(z, 0.2) + 0.25), 0.35, 0.3)
    # The yard's shed and its timber stacks.
    sx, sy = -944.0, -786.0
    sz = g(sx, sy)
    hall_kit.yard_shed(b, at(sx, sy, sz), "yard_shed", 10.0, 6.0)
    rng = random.Random(41)
    for i in range(6):
        px, py = -965.0 + i * 1.4, -786.0
        b.cylinder(at(px, py, g(px, py) + 0.35) @ Matrix.Rotation(math.radians(90), 4, "X"), 0.32, 0.3, -4.0, 4.0,
                   8, "timber")


def build_sawmill():
    b = part("sawmill")
    x, y = -652.0, -797.0
    hall_kit.sawmill(b, at(x, y, g(x + 6, y + 4)), "sawmill", 12.0, 8.0)


# What lies about the waterfront: the art agent's models, each with where it
# stands and the box that stops a body (width, depth, height).
LYING_ABOUT = (
    ("lobster_pots", at(-793.0, -794.0, QUAY_Z, 8), (1.46, 0.7, 0.8)),
    ("lobster_pots", at(-789.6, -795.4, QUAY_Z, -24), (1.46, 0.7, 0.8)),
    ("lobster_pots", at(-741.6, -794.0, QUAY_Z, 82), (1.46, 0.7, 0.8)),
    ("hand_cart", at(-866.0, -788.0, QUAY_Z, 35), (1.5, 1.0, 0.8)),
    ("hand_cart", at(-852.0, -744.5, MARKET_Z, -25), (1.5, 1.0, 0.8)),
    ("folded_canvas", at(-757.0, -782.2, QUAY_Z, 15), (0.74, 0.54, 0.34)),
)
# An old boat's ribs on the sand above the shipyard: where, and the turn.
OLD_RIBS = (-980.0, -757.0, 24)


def build_lying_about():
    b = part("lying_about")
    for (piece, m, (w, d, z)) in LYING_ABOUT:
        with b.drawn_as(piece, m):
            b.box(m, -w / 2, w / 2, -d / 2, d / 2, 0.0, z, "boards_grey")
    (x, y, yaw) = OLD_RIBS
    m = at(x, y, g(x, y), yaw)
    with b.drawn_as("boat_ribs", m):
        b.box(m, -0.7, 0.7, -1.8, 1.8, -0.1, 0.5, "boards_grey")


def build():
    build_ground_works()
    build_walls()
    build_waterfront()
    build_harbour()
    build_market()
    build_upper()
    build_keep()
    build_stilts()
    build_shipyard()
    build_sawmill()
    build_lying_about()


# --- Export -------------------------------------------------------------------------------------

def world_point(v):
    """A map point (x, north, up) in the game's world (x, up, -north)."""
    return [round(v.x, 4), round(v.z, 4), round(-v.y, 4)]


def world_axes(m):
    """A placement as the game reads it (zone_town.gd): its three axes and its
    place. A side frame's axes may be left-handed, which would draw a model
    inside out: its x is turned round."""
    if m.determinant() < 0:
        m = m @ Matrix.Diagonal((-1.0, 1.0, 1.0, 1.0))
    r = m.to_3x3()
    out = []
    for v in (r.col[0], r.col[2], -r.col[1], m.translation):
        out += world_point(v)
    return out


# Endings Godot's importer reads as orders (resource_importer_scene.cpp): a mesh
# so named comes in as something else, or not at all.
GODOT_ORDERS = ("noimp", "col", "convcol", "colonly", "convcolonly", "rigid", "navmesh", "occ", "occonly", "vehicle", "wheel", "loop", "cycle", "alpha",
                "vcol")


def write_glb(name, builders):
    """One file with a mesh for each Builder, named after it."""
    for b in builders:
        assert re.split(r"[-_$]", b.name)[-1] not in GODOT_ORDERS, "Godot would not read %s as a mesh" % b.name
    bpy.ops.object.select_all(action="DESELECT")
    for b in builders:
        # A part of the town and a building in it may have one name (the
        # sawmill): the one written before gives it up, or Blender would call
        # this one "sawmill.001" and the game not find it.
        for old in (bpy.data.objects.get(b.name), bpy.data.meshes.get(b.name)):
            if old is not None:
                old.name = b.name + ".written"
        ob = b.object()
        assert ob.name == b.name, "%s is written as %s" % (b.name, ob.name)
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
    # The materials go out by name only (no pictures): the game puts its own
    # painted texture on each surface by that name (zone_town.gd material_for).
    # "PLACEHOLDER" writes no materials, names included.
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT_DIR, name + ".glb"), export_format="GLB", use_selection=True,
                              export_materials="EXPORT", export_image_format="NONE",
                              export_texcoords=True, export_normals=True,
                              export_apply=False, export_yup=True, export_extras=False,
                              export_animations=False)


def shade_of(i):
    """What the sun and the lamps meet in a building, its floors, walls and
    roof as plain boxes: drawn into their shadows and never seen. (Its painted
    walls and roof cast the sun's as well.)"""
    b = Builder(i.name + "__shade", 1)
    slot = b._mat_index("limewash")
    for faces in i.b.covers:
        for corners, _, _ in faces:
            f = b.bm.faces.new([b.bm.verts.new(c) for c in corners])
            f.material_index = slot
            b.triangles += len(corners) - 2
    return b


def written_solid(s):
    solid = {"corners": [world_point(c) for c in s.corners], "standable": s.standable, "camera": s.camera}
    if s.door:
        solid["door"] = True
    if s.opaque:
        solid["opaque"] = True
    return solid


def written_door(d):
    return {"at": world_point(d["at"]),
            "leaves": [dict(l, hinge=world_point(l["hinge"]), size=[round(v, 4) for v in l["size"]], yaw=round(l["yaw"], 5), turn=round(l["turn"], 5))
                       for l in d["leaves"]]}


_LOOKED_FOR = {}


def looked_for(key):
    """The points of a model by which it is seen from afar (open_air.py)."""
    if key not in _LOOKED_FOR:
        _LOOKED_FOR[key] = open_air.middles(ik.MODELS[key]) if key in ik.MODELS else [Vector((0, 0, ik.ASTRA[key][2] * f)) for f in (0.5, 0.98)]
    return _LOOKED_FOR[key]


def written_inside(i, part_name, sky):
    rooms_open, pieces_open = open_air.look(sky, i, looked_for)
    corners = [c for s in i.b.solids for c in s.corners] + [p for _, p in i.spots]
    lo, hi = (Vector([f(c[a] for c in corners) for a in range(3)]) for f in (min, max))
    return {
        # "lined": it has walls and floors of its own drawn; an open hall's are
        # the building's.
        # "open": some of it is seen from the open air, and so drawn from afar;
        # of the pieces, the ones with a 1 behind them.
        "name": i.name, "part": part_name, "lined": i.b.triangles > 0, "open": rooms_open, "from": world_point(Vector((lo.x, hi.y, lo.z))), "to": world_point(Vector((hi.x, lo.y, hi.z))),
        "pieces": [[key, world_axes(m)] + ([1] if n in pieces_open else []) for n, (key, m) in enumerate(i.pieces)],
        "lamps": [[l["kind"], world_point(l["pos"])] for l in i.lamps],
        "spots": [[what, world_point(p)] for what, p in i.spots],
        "rooms": [written_room(i, r) for r in i.rooms],
    }


def written_room(i, r):
    """A room's space as the game asks whether a body stands in it
    (scripts/zone/lamp_walls.gd): the middle of its floor, half its width and
    half its depth as they lie on the ground (x, z), how high it is, and a 1
    behind that for a tower's round one."""
    x, y = r.mid
    turn = i.m.to_3x3()
    wide, deep = turn @ Vector(((r.x1 - r.x0) / 2, 0, 0)), turn @ Vector((0, (r.y1 - r.y0) / 2, 0))
    top = r.peak if getattr(r, "roof", None) else r.top
    return [world_point(i.m @ Vector((x, y, r.z)))] + [[round(v.x, 4), round(-v.y, 4)] for v in (wide, deep)] + [round(top - r.z, 3)] + ([1] if isinstance(r, wall_kit.RoundRoom) else [])


def export():
    os.makedirs(OUT_DIR, exist_ok=True)
    parts, insides, doors = [], [], []
    sky = open_air.Sky(PARTS.values(), g)
    for name, b in PARTS.items():
        solids = [written_solid(s) for s in b.solids + [s for i in b.insides for s in i.b.solids]]
        doors += [written_door(d) for d in b.doors + [d for i in b.insides for d in i.b.doors]]
        triangles = b.triangles
        # A part all of whose pieces have models of their own (drawn_as) is
        # solids alone: no mesh to write.
        if triangles:
            write_glb(name, [b])
        rooms = sum(i.b.triangles for i in b.insides)
        if b.insides:
            insides += [written_inside(i, name, sky) for i in b.insides]
            write_glb("insides_" + name, [s for i in b.insides for s in (i.b, shade_of(i)) if s.triangles])
        with open(os.path.join(OUT_DIR, name + ".solids.json"), "w", encoding="utf-8", newline="\n") as f:
            json.dump({"part": name, "solids": solids}, f, separators=(",", ":"))
        parts.append({"name": name, "range": RANGES.get(name, 1200.0), "triangles": triangles,
                      "solids": len(solids)})
        print("part %-11s %6d triangles, rooms %6d, %5d solids" % (name, triangles, rooms, len(solids)))
    write_glb("indoors", list(ik.MODELS.values()))
    leaves = []
    for name, (style, w, tall, pair) in sorted(k.LEAVES.items()):
        leaf = Builder(name, 1)
        k.door_leaf(leaf, style, w, tall, pair)
        leaves.append(leaf)
    write_glb("doors", leaves)
    with open(os.path.join(OUT_DIR, "insides.json"), "w", encoding="utf-8", newline="\n") as f:
        f.write('{"insides": [\n' + ",\n".join(json.dumps(i, separators=(",", ":")) for i in insides) + "\n]}\n")

    def spot(p):
        x, y, z, facing = p
        return {"pos": [x, z, -y], "facing": [facing[0], 0.0, -facing[1]]}

    manifest = {
        "name": "Coldrun",
        "parts": parts,
        "lights": [dict(l, pos=world_point(Vector(l["pos"]))) for l in h.LIGHTS],
        "smoke": [dict(s, pos=world_point(Vector(s["pos"]))) for s in h.SMOKE],
        "arrival": [ARRIVAL[0], ARRIVAL[2], -ARRIVAL[1]],
        "service": {n: spot(p) for n, p in SERVICE.items()},
        "gates": {n: [p[0], p[2], -p[1]] for n, p in GATES.items()},
        "walls": {"west": WEST_X, "east": EAST_X, "north": -NORTH_Y, "quay_face": -QUAY_FACE},
        "levels": {"quay": QUAY_Z, "market": MARKET_Z, "upper": UPPER_Z, "basin": BASIN_Z},
        "pieces": [[piece, world_axes(m)] for b in PARTS.values() for (piece, m) in b.models],
        "doors": doors,
        "trees": [{"model": t[0], "pos": [t[1], t[3], -t[2]]} for t in TREES],
    }
    with open(os.path.join(OUT_DIR, "coldrun.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(manifest, f, indent=1)
    in_the_open = [(i["name"], i["open"], sum(len(p) > 2 for p in i["pieces"])) for i in insides]
    print("Seen from the open air: " + ", ".join("%s%s %d" % (n, " (rooms)" if rooms else "", c) for n, rooms, c in in_the_open if rooms or c))
    print("Coldrun: %d parts, %d triangles, %d solids, %d lights; %d buildings with rooms, %d things in them from %d models, %d doors" % (
        len(parts), sum(p["triangles"] for p in parts), sum(p["solids"] for p in parts), len(h.LIGHTS), len(insides),
        sum(len(i["pieces"]) for i in insides), len(ik.MODELS), len(doors)))


def check_rooms(share):
    """Checks a share ("2/6") of the buildings: a body walks from the street
    to every room and back (walk_check.py), and nothing drawn in them lies
    flush with anything else in them or with the outside of the town about
    them. Writes nothing."""
    nth, of = (int(n) for n in share.split("/"))
    all_ = [(b, i) for b in PARTS.values() for i in b.insides]
    # The large ones first and one to each share in turn, so they take alike.
    all_.sort(key=lambda bi: -len(bi[1].pieces))
    bad = 0
    for b, i in all_[nth - 1::of]:
        corners = [c for s in i.b.solids for c in s.corners]
        lo, hi = (Vector([f(c[a] for c in corners) for a in range(3)]) for f in (min, max))
        checker = zfight.Checker()
        near = []       # what is drawn about it, but for what is its own inside

        def by(faces):
            return all(max(c[a] for cs, _, _ in faces for c in cs) > lo[a] - 0.6 and min(c[a] for cs, _, _ in faces for c in cs) < hi[a] + 0.6 for a in range(3))

        for other in PARTS.values():
            for n, (faces, convex, maker, _) in enumerate(other.pieces):
                if by(faces):
                    if n not in other.indoor:
                        near.append((maker, faces))
                    if other is b:
                        checker.add("outside " + maker, faces, convex, None)
            near += [("%s of %s" % (maker, o.name), faces) for o in other.insides if o is not i for faces, _, maker, _ in o.b.pieces if by(faces)]
        checker.add_inside(i, ik.MODELS)
        # (What is all outside is the whole town's check to find.)
        hits = [t for t in checker.run() if not (t[3].piece.part.startswith("outside") and t[4].piece.part.startswith("outside"))]
        missed = walked(i, lo, hi)
        through = poke_check.pokes(i, near)
        bad += len(hits) + len(missed) + len(through)
        print("%s rooms of %s: %d faces, %d flush, %d of %d spots walked to, %d things through a wall" % (
            "FAIL" if hits or missed or through else "ok  ", i.name, len(checker.faces), len(hits), len(i.spots) - len(missed), len(i.spots), len(through)))
        zfight.report(hits, 12, False)
        for kind, what, at_, much in through[:12]:
            print("  POKE %s comes %.0f cm2 into the %s at (%.2f, %.2f, %.2f)" % (what, much * 1e4, kind, at_.x, at_.y, at_.z))
        for what in missed:
            print("  nobody comes to " + what)
    return bad == 0


def walked(i, lo, hi):
    """The spots of an inside a body does not come to from out of doors, or
    does not come out from again. What it stands among is every solid of the
    town about it; every door stands open."""
    if not i.spots:
        return []
    room = 3.2      # (an outside stair, too)
    lo, hi = lo - Vector((room, room, 0)), hi + Vector((room, room, 0))
    solids = [s for b in PARTS.values() for s in b.solids + [s for o in b.insides for s in o.b.solids]
              if min(c.x for c in s.corners) < hi.x and max(c.x for c in s.corners) > lo.x
              and min(c.y for c in s.corners) < hi.y and max(c.y for c in s.corners) > lo.y]
    walk = walk_check.Solids(solids, ground=min(g(x, y) for x in (lo.x, hi.x) for y in (lo.y, hi.y)))
    bounds = (lo.x, lo.y, hi.x, hi.y)
    out = walk.flood(i.spots[0][1], bounds)
    # Out of doors: at the edge of the ground looked at.
    grid = walk_check.GRID
    edge = [(a * grid, c * grid, h / 100) for (a, c, h) in out
            if min(a * grid - lo.x, hi.x - a * grid, c * grid - lo.y, hi.y - c * grid) < 0.3]
    if not edge:
        return [i.spots[0][0] + " (nobody comes out of doors from there)"]
    street = min(edge, key=lambda p: p[2])
    back = walk.flood(street, bounds)
    missed = []
    for what, p in i.spots:
        if not walk_check.reached(out, p.x, p.y, p.z):
            missed.append("%s from %s" % (what, i.spots[0][0]))
        elif not walk_check.reached(back, p.x, p.y, p.z):
            missed.append("%s from the street" % what)
    return missed


def main():
    global GROUND
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    GROUND = Ground(SCENE)
    k.glow_material("fire", (1.0, 0.5, 0.15), 30.0)
    build()
    if "--rooms" in ARGS:
        sys.exit(0 if check_rooms(ARGS[ARGS.index("--rooms") + 1]) else 1)
    checker = zfight.Checker(ground=g)
    for name, b in PARTS.items():
        for faces, convex, maker, loose in b.pieces:
            checker.add("%s %s" % (name, maker), faces, convex, (name, loose) if loose is not None else None)
        for i in b.insides:
            checker.add_inside(i)
    hits = checker.run()
    stacked = checker.stacked()
    print("Stacked objects: %d" % len(stacked))
    for c, depth, pa, pb in stacked[:100000 if "--all" in ARGS else 40]:
        print("  STACKED %s piece %d inside %s piece %d by %.2f m at map (%.2f, %.2f, %.2f)" % (
            pa.part, pa.index, pb.part, pb.index, depth, c.x, c.y, c.z))
    print("Flush faces: %d faces of %d pieces checked, %d hit(s)" % (len(checker.faces), len(checker.pieces),
                                                                      len(hits)))
    zfight.report(hits, 100000 if "--all" in ARGS else 40, "--verbose" in ARGS)
    if "--zfight-only" in ARGS:
        return
    if hits or stacked:
        print("Flush faces or stacked objects found: nothing exported (zfight.py).")
        sys.exit(1)
    export()
    if "--blend" in ARGS:
        bpy.ops.wm.save_as_mainfile(filepath=ARGS[ARGS.index("--blend") + 1])


if __name__ == "__main__":
    main()
