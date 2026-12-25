# What stands in each kind of room, on top of interior_kit.py's arranger: a
# function a room, that takes the Room (its walls, gaps and stairs already
# known) and stands its things in the order they matter, so a small room keeps
# the bed and loses the washstand. Whatever does not fit is left out, and no
# way through a room is ever blocked (Room.joined).
#
# A hearth is not stood here: a house has one stack, and the building's own code
# says where it runs up through the floors (the hearth is in the room by then
# when it has one).

import interior_kit as ik


def _hearth(r):
    return next((s for s in r.stood if s.name.startswith("hearth") or s.name == "oven"), None)


def _before(r, s, out=1.1):
    """The point `out` in front of a wall piece."""
    mid = (s.rect[0] + s.rect[2]) / 2 if s.side in ("front", "back") else (s.rect[1] + s.rect[3]) / 2
    return r.spot_at(s.side, mid, out)


def _walls(r, *names, chance=0.8):
    """A picture or two."""
    for n in names:
        if r.some(chance):
            r.hang(n)


def _wood(r):
    """Logs by the fire."""
    h = _hearth(r)
    if h:
        r.beside(h, "firewood") or r.beside(h, "basket_empty")


# --- Downstairs --------------------------------------------------------------------------

def hall(r):
    """The room a house lives in: the table, the fire, the good dresser."""
    h = _hearth(r)
    r.wall("dresser", corner=0.3)
    big = r.wide * r.deep > 15.0
    t = r.middle("table_long" if big else "table_plain", r.pick("bench", "chair"), 2 if not big else 4) or r.middle("table_plain", "stool", 2) \
        or r.middle("table_games", "stool", 2)
    if h:
        p = _before(r, h)
        r.wall("settle", near=p) if r.some(0.5) else r.wall("armchair", near=p)
        r.rug("rug_small", *p)
        _wood(r)
    r.wall("chest", window=1.0)
    if r.some(0.6):
        r.wall("cupboard", corner=0.6)
    _walls(r, r.pick("tapestry_ship", "tapestry_deer", "tapestry_moon"), r.pick("picture_sampler", "picture_clock", "picture_chart"))
    r.curtains()
    if t:
        r.light("lantern", t.x, t.y)
    else:
        r.light()


def kitchen(r):
    h = _hearth(r)
    if not h:
        r.wall("oven", corner=0.6) or r.wall("stove", corner=1.0)
    _wood(r)
    r.wall(r.pick("shelves_pots", "shelves_bread"), corner=0.7)
    r.middle("table_plain", "stool", r.pick(2, 3)) or r.wall("table_plain", window=0.8)
    r.wall("cupboard", corner=0.5)
    r.wall("casks", corner=0.4)
    r.wall("sack_grain", corner=1.0, loose=20)
    r.wall("bin", corner=0.5)
    r.hang("wall_shelf")
    r.light("herbs", r.mid[0], r.y1 - 0.5 if r.some(0.5) else r.y0 + 0.5)
    r.light()
    r.curtains("curtains_linen")


def store(r):
    r.wall(r.pick("shelves_pots", "shelves_tackle", "shelves_bottles"), corner=0.6)
    for n in ("barrel_ale", "crate_plain", "sack_grain", "barrel_grey", "crate_strapped", "sack_open", "basket_empty"):
        if r.some(0.75):
            r.wall(n, corner=1.0, loose=14)
    if r.some(0.5):
        r.wall("casks")
    r.light()


def _shop(goods, counter="counter", window=(), floor=(), wall="picture_notice"):
    """A shop: the counter across its back with the keeper's room behind it,
    the goods on the wall there, more of them about the floor."""
    def fill(r):
        back = "back"
        shelf = r.wall("shelves_" + goods[0], sides=(back,), corner=0.2) or r.wall("shelves_" + goods[0], corner=0.4)
        if shelf and r.some(0.8):
            r.beside(shelf, "shelves_" + goods[-1])
        c = _counter(r, counter)
        if not c:
            r.wall(counter, corner=0.5)
        for n in window:
            r.wall(n, window=1.0, sides=("front",))
        for n in floor:
            r.wall(n, corner=0.8, loose=12)
        r.hang(wall, sides=("left", "right"))
        r.light("lantern", r.mid[0], (r.y0 + r.mid[1]) / 2)
        r.light("lantern", r.mid[0], r.y1 - 0.8)
    return fill


def _counter(r, name):
    """A counter across the room, two steps off its back wall, with a way
    round one end. The keeper stands behind it."""
    w, d, _ = ik.size_of(name)
    out = 1.35 + d
    y = r.y1 - out
    for x in (r.x0 + w / 2 + 0.02, r.x1 - w / 2 - 0.02):
        # Its front to the street; its frame has its back at y = 0.
        rect = (x - w / 2, y, x + w / 2, y + d)
        if r.free(rect, 1.1) and r.joined(rect, 1.1):
            s = r.stand(name, x, y + d, 0.0, "back", rect)
            r.inside.keeper = (x, y + d + 0.5)
            _keep_free(r, *r.inside.keeper)
            return s
    return None


SHOPS = {
    "chandler": _shop(("tackle", "candles"), "counter", ("crate_plain",), ("barrel_grey", "coil_round", "crate_strapped", "barrel_ale")),
    "draper": _shop(("cloth", "cloth"), "counter_long", ("bench",), ("chest", "trunk"), "tapestry_deer"),
    "baker": _shop(("bread", "bread"), "counter", ("bench",), ("bin", "sack_grain", "sack_open", "basket_empty"), "picture_clock"),
    "apothecary": _shop(("bottles", "bottles"), "counter", ("table_side",), ("cupboard", "chest"), "picture_sampler"),
    "potter": _shop(("pots", "pots"), "counter", ("bench",), ("crate_plain", "basket_empty", "crate_plain"), "picture_notice"),
    "general": _shop(("tackle", "bottles"), "counter_long", ("bench",), ("barrel_ale", "crate_compact", "sack_grain", "basket_empty", "barrel_grey"),
                     "picture_map"),
}


# --- Upstairs ----------------------------------------------------------------------------------

def bedroom(r):
    bed = None
    if min(r.wide, r.deep) > 2.7:
        bed = r.wall("bed_double_" + r.pick("red", "blue", "ochre"), corner=0.35)
    bed = bed or r.wall("bed_" + r.pick("red", "blue", "ochre"), corner=1.0) or r.wall("cot", corner=1.0)
    if bed:
        r.beside(bed, "table_side")
        if r.some(0.6):
            r.beside(bed, "table_side")
        r.rug("rug_small", *_before(r, bed, 2.2 if r.deep > 3.6 else 1.2))
    r.wall("wardrobe", corner=0.6) or r.wall("trunk", window=0.6)
    r.wall("chest", window=0.8)
    if _hearth(r):
        r.wall("armchair", near=_before(r, _hearth(r)))
    r.wall("washstand", corner=0.4)
    if r.some(0.5):
        r.wall("chair", corner=0.4, loose=12)
    _walls(r, r.pick("picture_sampler", "picture_chart", "tapestry_moon"), chance=0.7)
    r.curtains()
    r.light()


def children(r):
    """Two small beds, a cradle now and then, a chest of things."""
    a = r.wall("bed_" + r.pick("red", "ochre"), corner=1.0)
    r.wall("bed_blue", corner=1.0) or r.wall("cot", corner=1.0)
    if a:
        r.beside(a, "table_side")
    r.wall("trunk", window=0.8)
    if r.some(0.5):
        r.wall("cradle", corner=0.3)
    r.rug("rug_small")
    _walls(r, "picture_sampler")
    r.curtains()
    r.light()


def parlour(r):
    """The upstairs room of people who are doing well."""
    h = _hearth(r)
    p = _before(r, h) if h else r.mid
    r.rug("rug_large" if min(r.wide, r.deep) > 3.0 else "rug_small", *p)
    r.wall("armchair", near=p)
    r.wall("armchair", near=p)
    r.wall("bookshelf", corner=0.7)
    r.middle("table_games", "chair", 2) or r.wall("table_side", window=0.5)
    r.wall("cupboard", corner=0.4)
    if h:
        _wood(r)
    _walls(r, r.pick("tapestry_ship", "tapestry_moon"), r.pick("picture_map", "picture_chart", "picture_clock"))
    r.curtains()
    r.light()


def study(r):
    d = r.wall("desk", window=1.0) or r.wall("desk", corner=0.3)
    if d:
        r.before(d, "chair")
    r.wall("bookshelf", corner=0.8)
    r.wall("bookshelf", corner=0.4)
    r.wall("chest", window=0.4)
    r.wall("armchair", corner=0.6)
    r.rug("rug_small")
    _walls(r, "picture_map", r.pick("picture_chart", "picture_clock"))
    r.curtains()
    r.light()


def weaver(r):
    r.wall("loom", window=0.3, corner=0.2)
    r.middle("spinning")
    r.wall("shelves_cloth", corner=0.7)
    r.wall("stool", near=r.mid)
    r.wall("chest", window=0.5)
    r.wall("basket_empty", corner=0.8, loose=20)
    _walls(r, "tapestry_deer", chance=0.6)
    r.light()


def workshop(r):
    b = r.wall("workbench", window=1.0)
    r.wall("shelves_tackle", corner=0.7)
    if r.some(0.6):
        r.wall("workbench", corner=0.3)
    for n in ("crate_plain", "barrel_grey", "stool", "basket_empty"):
        r.wall(n, corner=0.7, loose=15)
    r.hang("anvil_tools", near=(b.x, b.y) if b else None)
    r.light()


def garret(r):
    """Under the rafters: a lodger's cot, trunks, and what the house has no
    other place for."""
    r.wall("cot", corner=0.8)
    if r.some(0.7):
        r.wall("cot", corner=0.4)
    r.wall("trunk", corner=0.3)
    for n in ("crate_plain", "trunk", "basket_empty", "crate_strapped", "chest", "barrel_grey"):
        if r.some(0.6):
            r.wall(n, corner=0.8, loose=16)
    if r.some(0.5):
        r.middle("spinning")
    r.wall("stool", window=0.6)


def landing(r):
    """Beside the stairs: little, and out of the way."""
    if r.wide * r.deep > 5.5 and r.some(0.7):
        r.wall(r.pick("chest", "table_side", "trunk"), corner=0.4)
    r.hang(r.pick("picture_chart", "picture_map", "picture_sampler", "picture_clock"))
    r.light()


# --- The Compact's counting house -------------------------------------------------------

def _keep_free(r, x, y, half=0.55):
    """Ground nothing is stood on: where somebody of the town stands."""
    r.keep.append((x - half, y - half, x + half, y + half))


def _seats(r, name, places):
    """Stands a row of seats or tables where a room of this kind always has
    them, leaving out what does not fit."""
    out = []
    for (x, y, yaw) in places:
        rect = r._ground(name, x, y, yaw)
        if r.free(rect, ik.tall_of(name)) and r.joined(rect, ik.tall_of(name)):
            out.append(r.stand(name, x, y, yaw, None, rect))
    return out


def bank(r):
    """The public hall: the counter from the partition across to the stairs,
    the ledgers and the keeper behind it, benches on this side."""
    back = r.y1 - 2.0
    for i in range(3):
        x = r.x1 - 1.23 - 2.4 * i
        r.stand("counter_long", x, back, 0.0, "back", (x - 1.2, back - 0.62, x + 1.2, back))
    r.inside.keeper = (r.x1 - 2.3, back + 0.8)
    _keep_free(r, *r.inside.keeper)
    for x in (r.x1 - 3.6, r.x1 - 4.8, r.x1 - 6.0):
        r.wall("bookshelf", sides=("back",), near=(x, r.y1))
    r.wall("chest", sides=("back",), corner=1.0)
    h = _hearth(r)
    if h:
        _wood(r)
        r.rug("rug_large", *_before(r, h, 2.2))
        r.wall("armchair", near=_before(r, h), sides=("front", "right"))
    for _ in range(2):
        r.wall("bench", sides=("front",), window=1.0)
    r.wall("desk", sides=("left",))
    r.hang("picture_banner_compact", sides=("back",))
    r.hang("picture_banner_compact", sides=("back",))
    r.hang("picture_clock", sides=("back", "right"))
    r.hang("tapestry_ship", sides=("left",))
    r.light("wheel_light", r.x0 + r.wide * 0.36, r.y0 + 1.7)
    r.light("wheel_light", r.x0 + r.wide * 0.74, r.y0 + 1.7)
    r.light("lantern", r.x1 - 2.4, r.y1 - 1.0)


def office(r):
    """Two desks by the windows, the papers round them."""
    for _ in range(2):
        d = r.wall("desk", window=1.0) or r.wall("desk", corner=0.2)
        if d:
            r.before(d, "chair")
    r.wall("bookshelf", corner=0.6)
    r.wall("bookshelf", corner=0.4)
    r.middle("table_plain", "chair", 2)
    r.wall("chest", corner=0.5)
    r.wall("cupboard", corner=0.3)
    _walls(r, "picture_chart", "picture_notice", "picture_clock", chance=0.9)
    r.curtains("curtains_blue")
    r.light()


def strongroom(r):
    """No window, one door, and what everybody else has left here."""
    for n in ("chest", "chest", "trunk", "chest", "crate_strapped", "chest", "trunk", "crate_compact"):
        r.wall(n, corner=0.3)
    r.middle("table_plain", "stool", 1)
    r.wall("bookshelf", corner=0.4)
    r.wall("rack_weapons", corner=0.2)
    r.light("lantern", r.mid[0] - 1.2, r.mid[1])
    r.light("lantern", r.mid[0] + 1.2, r.mid[1])


def council(r):
    """Where the seven dockmasters sit."""
    r.rug("rug_large")
    r.middle("table_high", "chair", 7)
    h = _hearth(r)
    if h:
        _wood(r)
    r.wall("bookshelf", corner=0.8)
    r.wall("cupboard", corner=0.5)
    r.hang("picture_map", sides=("back", "left"))
    r.hang("picture_banner_compact")
    r.hang("tapestry_ship")
    r.curtains("curtains_blue")
    r.light("wheel_light")


def records(r):
    for _ in range(5):
        r.wall("bookshelf", corner=0.3)
    t = r.middle("table_plain", "stool", 2)
    r.wall("trunk", corner=0.6)
    r.wall("chest", corner=0.5)
    r.wall("crate_plain", corner=0.8, loose=10)
    r.light("lantern", *((t.x, t.y) if t else r.mid))


# --- The inn ------------------------------------------------------------------------------

def common(r):
    """The inn's common room: tables down it, the fire, somewhere to throw a
    dart."""
    h = _hearth(r)
    if h:
        _wood(r)
        r.rug("rug_large", *_before(r, h, 2.0))
        r.wall("settle", near=_before(r, h), sides=("front", "back"))
        r.wall("armchair", near=_before(r, h))
    for (i, n) in enumerate(("table_long", "table_games", "table_long", "table_long", "table_games")):
        r.middle(n, "bench" if n == "table_long" else "stool", 2 if n == "table_long" else 4)
    r.wall("bench", sides=("front",), window=1.0)
    r.wall("bench", sides=("right",), window=0.5)
    r.hang("picture_dart", sides=("right", "left"))
    r.hang("tapestry_deer")
    r.hang("picture_notice")
    r.curtains("curtains_red")
    for f in (0.24, 0.74):
        r.light("wheel_light", r.x0 + r.wide * f, r.mid[1])


def bar(r):
    """The bar beside the common room, open to it."""
    y = r.y0 + 1.5
    for i in range(2):
        x = r.x1 - 1.23 - 2.4 * i
        r.stand("counter_long", x, y + 0.31, 0.0, "back", (x - 1.2, y - 0.31, x + 1.2, y + 0.31))
        for dx in (-0.6, 0.6):
            _seats(r, "stool", [(x + dx, y - 0.62, 0.0)])
    r.inside.keeper = (r.x1 - 2.4, y + 1.0)
    _keep_free(r, *r.inside.keeper)
    r.wall("casks", sides=("back",))
    r.wall("shelves_bottles", sides=("back",))
    r.wall("casks", sides=("right", "back"))
    r.wall("barrel_ale", corner=1.0, sides=("back", "right"))
    r.hang("wall_shelf", sides=("back", "right"))
    r.light("lantern", r.x1 - 1.4, y)
    r.light("lantern", r.x1 - 3.6, y)


def larder(r):
    for n in ("shelves_bread", "sack_grain", "barrel_ale", "sack_open", "bin", "barrel_fish"):
        r.wall(n, corner=0.8, loose=8)
    r.light()


def guest(r):
    """A room let by the night."""
    b = (r.wall("bed_double_" + r.pick("red", "blue", "ochre"), corner=0.5) if r.some(0.5) else None) or r.wall("bed_" + r.pick("red", "blue", "ochre"), corner=0.8)
    if b:
        r.beside(b, "table_side")
        r.rug("rug_small", *_before(r, b, 1.3))
    if r.wide * r.deep > 14.0:
        r.wall("bed_" + r.pick("red", "ochre"), corner=0.8)
        r.middle("table_games", "stool", 2)
    r.wall("chest", window=0.6)
    r.wall("washstand", corner=0.5)
    r.wall("chair", corner=0.4, loose=14)
    _walls(r, r.pick("picture_sampler", "picture_chart", "tapestry_moon", "picture_clock"), chance=0.8)
    r.curtains()
    r.light()


def dorm(r):
    """Beds in rows under the roof, for those who pay least."""
    for i in range(6):
        c = r.wall("cot", corner=0.2 if i % 2 else 0.5)
        if c and r.some(0.6):
            r.beside(c, r.pick("trunk", "table_side"))
    r.wall("bench", window=0.6)
    r.wall("washstand", corner=0.4)
    r.middle("table_games", "stool", 3)
    r.hang("wall_shelf")
    r.curtains("curtains_linen")


def loft(r):
    """Under the roof, what the house keeps."""
    for n in ("crate_plain", "trunk", "crate_compact", "barrel_grey", "chest", "sack_grain", "crate_strapped", "bookshelf", "trunk", "basket_empty",
              "folded_canvas", "coil_round"):
        if r.some(0.8):
            r.wall(n, corner=0.7, loose=14)
    r.middle("crate_strapped")
    r.curtains("curtains_linen")


def passage(r):
    if r.some(0.8):
        r.hang(r.pick("picture_chart", "picture_map", "picture_sampler"))
    if r.some(0.8):
        r.hang(r.pick("tapestry_ship", "tapestry_moon", "picture_clock"))
    n = max(1, round(r.wide / 5.0))
    for i in range(n):
        r.light("lantern", r.x0 + r.wide * (i + 0.5) / n, r.mid[1])


def stairwell(r):
    r.hang(r.pick("tapestry_ship", "picture_map", "tapestry_deer"), sides=("left", "right"))
    r.light()


# --- The rest of the town -----------------------------------------------------------------

def cottage(r):
    """One room over the water: the stove, the beds, the nets."""
    r.wall("bed_" + r.pick("blue", "ochre", "red"), corner=1.0)
    r.wall("cot", corner=0.8)
    r.middle("table_plain", "stool", 3) or r.wall("table_plain", window=0.6)
    r.wall("shelves_tackle", corner=0.4)
    r.wall("chest", window=0.8)
    r.wall("barrel_fish", corner=0.8)
    r.wall("lobster_pots", corner=0.4, loose=8)
    r.wall("coil_round", corner=0.6)
    r.hang("wall_shelf")
    r.curtains("curtains_blue")
    r.light()


def nave(r):
    """Sister Maelis' chapel: pews either side of the way, the altar on its
    step, the font by the door."""
    x, w = r.mid[0], 2.3
    altar = r.y1 - 1.35
    r.stand("altar", x, altar, 0.0)
    for s in (-1, 1):
        r.stand("candle_stand", x + s * 1.75, altar + 0.05, 0.0)
        r.hang("tapestry_moon" if s < 0 else "tapestry_ship", sides=("back",), near=(x + s * 2.6, r.y1))
    r.stand("lectern", x - 2.35, altar - 1.7, 24.0)
    r.stand("font", x + 2.55, r.y0 + 1.25, 0.0)
    r.stand("candle_stand", x - 3.2, r.y0 + 0.5, 0.0)
    y = r.y0 + 3.4
    while y < altar - 3.2:
        for s in (-1, 1):
            r.stand("pew", x + s * (0.72 + w / 2), y, 180.0)
        y += 1.45
    for (yy, side) in ((r.y0 + 4.4, "left"), (r.y0 + 4.4, "right"), (r.y0 + 10.0, "left"), (r.y0 + 10.0, "right")):
        r.hang("sconce", sides=(side,), near=r.spot_at(side, yy, 0.0))
    for f in (0.3, 0.68):
        r.light("wheel_light", x, r.y0 + r.deep * f)


def guardroom(r):
    h = _hearth(r)
    r.wall("rack_weapons", corner=0.5)
    r.middle("table_long", "bench", 2)
    if h:
        _wood(r)
    r.wall("desk", window=0.8)
    r.wall("chest", corner=0.4)
    r.wall("barrel_water", corner=0.8)
    r.wall("bench", corner=0.2)
    r.hang("picture_banner_watch")
    r.hang("picture_notice")
    r.light()


def cell(r):
    """The lock-up."""
    r.wall("cot", corner=1.0)
    r.wall("stool", corner=0.6)
    r.hang("sconce", near=(r.mid[0], r.y0))


def barracks(r):
    for i in range(6):
        c = r.wall("cot", corner=0.2)
        if c:
            r.beside(c, "trunk")
    r.wall("rack_weapons", corner=0.4)
    r.wall("rack_weapons", corner=0.2)
    r.middle("table_games", "stool", 4)
    if _hearth(r):
        _wood(r)
    r.hang("picture_banner_watch")
    r.hang("picture_dart")
    r.curtains("curtains_linen")
    for f in ((0.28, 0.72) if r.wide > 6 else (0.5,)):
        r.light("lantern", r.x0 + r.wide * f, r.mid[1])


def mill(r):
    """The saw floor: the bench under the blade, boards and logs about it."""
    r.middle("sawbench", turn=0.0)
    r.wall("workbench", window=1.0)
    r.wall("workbench", corner=0.3)
    r.wall("shelves_tackle", corner=0.6)
    for n in ("crate_plain", "barrel_grey", "firewood", "bin", "stool", "coil_round", "firewood"):
        r.wall(n, corner=0.6, loose=10)
    r.hang("anvil_tools")
    for f in (0.28, 0.72):
        r.light("lantern", r.x0 + r.wide * f, r.mid[1])


def forge(r):
    """Hadrik's: what is not the fire and the anvil."""
    r.wall("workbench", sides=("left", "back"), corner=0.3)
    r.wall("workbench", sides=("back", "right"), corner=0.3)
    r.wall("shelves_tackle", sides=("right", "back"), corner=0.4)
    r.wall("rack_weapons", sides=("right", "left"))
    for n in ("barrel_water", "firewood", "crate_strapped", "bin", "barrel_grey", "crate_plain"):
        r.wall(n, sides=("left", "back", "right"), corner=0.5, loose=8)
    r.hang("anvil_tools", sides=("left", "right"))
    r.hang("anvil_tools", sides=("back", "right"))
    for f in (0.3, 0.72):
        r.light("lantern", r.x0 + r.wide * f, r.y0 + 2.6)


def yard_shed(r):
    """The shipyard's: benches, tar, rope, sailcloth."""
    r.wall("workbench", corner=0.3)
    r.wall("workbench", corner=0.3)
    r.wall("shelves_tackle", corner=0.5)
    for n in ("barrel_grey", "barrel_grey", "crate_strapped", "folded_canvas", "coil_round", "crate_plain", "coil_round", "barrel_water"):
        r.wall(n, corner=0.6, loose=10)
    r.hang("anvil_tools")
    r.light()


def armoury(r):
    for _ in range(3):
        r.wall("rack_weapons", corner=0.2)
    for n in ("chest", "crate_compact", "barrel_grey", "trunk", "bench"):
        r.wall(n, corner=0.5)
    r.light()


def great_hall(r):
    """The keep's hall."""
    if _hearth(r):
        _wood(r)
    t = r.middle("table_high", "chair", 6)
    r.middle("table_long", "bench", 2)
    r.middle("table_long", "bench", 2)
    r.wall("great_chair", near=(t.x, t.y) if t else None)
    r.rug("rug_large")
    r.wall("rack_weapons", corner=0.3)
    r.wall("chest", corner=0.5)
    r.hang("picture_banner_watch")
    r.hang("picture_banner_watch")
    r.hang("tapestry_deer")
    r.light("wheel_light", r.mid[0], r.mid[1])


def chamber(r):
    """The room of somebody with a keep of their own."""
    b = r.wall("bed_poster", corner=0.2)
    if b:
        r.beside(b, "table_side")
        r.rug("rug_large", *_before(r, b, 2.6))
    r.wall("wardrobe", corner=0.5)
    d = r.wall("desk", window=1.0)
    if d:
        r.before(d, "chair")
    r.wall("bookshelf", corner=0.4)
    r.wall("chest", corner=0.4)
    r.wall("armchair", near=r.mid)
    if _hearth(r):
        _wood(r)
    r.hang("tapestry_moon")
    r.hang("picture_map")
    r.light("wheel_light")


ROOMS = {"hall": hall, "kitchen": kitchen, "store": store, "bedroom": bedroom, "children": children, "parlour": parlour, "study": study,
         "weaver": weaver, "workshop": workshop, "garret": garret, "landing": landing}
ROOMS.update({"shop_" + n: f for n, f in SHOPS.items()})
ROOMS.update({f.__name__: f for f in (bank, office, strongroom, council, records, common, bar, larder, guest, dorm, loft, passage, stairwell, cottage, nave,
                                      guardroom, cell, barracks, mill, forge, yard_shed, armoury, great_hall, chamber)})


def fill(r):
    """Stands a room's things in it by its kind."""
    ROOMS[r.kind](r)


def furnish(rooms, bare=("landing", "passage", "stairwell")):
    """Stands every room's things in it, draws the room round them, and names
    the spot a body must come to in it. `bare` kinds show no joists."""
    for r in rooms:
        fill(r)
        r.finish(joists=r.kind not in bare)
        if r.kind != "stairwell":
            r.spot()
