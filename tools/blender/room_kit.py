# What stands in each kind of room, on top of interior_kit.py's arranger: a
# function a room, that takes the Room (its walls, gaps and stairs already
# known) and stands its things in the order they matter, so a small room keeps
# the bed and loses the washstand. Whatever does not fit is left out, and no
# way through a room is ever blocked (Room.joined).
#
# A hearth is not stood here: a house has one stack, and house_kit.py says
# where it runs up through the floors (`hearth`, a Stood, is in the room by
# then when it has one).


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
    import interior_kit as ik
    w, d, _ = ik.size_of(name)
    out = 1.35 + d
    y = r.y1 - out
    for x in (r.x0 + w / 2 + 0.02, r.x1 - w / 2 - 0.02):
        # Its front to the street; its frame has its back at y = 0.
        rect = (x - w / 2, y, x + w / 2, y + d)
        if r.free(rect, 1.1) and r.joined(rect, 1.1):
            s = r.stand(name, x, y + d, 0.0, "back", rect)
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
    r.middle("spinning_wheel")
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
        r.middle("spinning_wheel")
    r.wall("stool", window=0.6)


def landing(r):
    """Beside the stairs: little, and out of the way."""
    if r.wide * r.deep > 5.5 and r.some(0.7):
        r.wall(r.pick("chest", "table_side", "trunk"), corner=0.4)
    r.hang(r.pick("picture_chart", "picture_map", "picture_sampler", "picture_clock"))
    r.light()


ROOMS = {"hall": hall, "kitchen": kitchen, "store": store, "bedroom": bedroom, "children": children, "parlour": parlour, "study": study,
         "weaver": weaver, "workshop": workshop, "garret": garret, "landing": landing}
ROOMS.update({"shop_" + n: f for n, f in SHOPS.items()})


def fill(r):
    """Stands a room's things in it by its kind."""
    ROOMS[r.kind](r)
