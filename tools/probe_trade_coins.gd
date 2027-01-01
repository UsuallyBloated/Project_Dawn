extends SceneTree
# Headless probe for the coin fields of the trade window (2026-12-31): a field
# dragged for a second sends a handful of offers and not one a drawn frame, and
# the amount it is let go at is the last one sent. An answer that comes late, or
# a change of the other side's, does not put the field back; a refusal does.
# Exits 1 on any miss. Run:
#   godot --headless --path . -s tools/probe_trade_coins.gd

const TIERS := ["platinum", "gold", "silver", "copper"]

var _fails := 0
var _window
var _sent: Array = []

func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(60.0).timeout.connect(func() -> void:
		print("FAIL  the probe did not finish")
		quit(1))

func _wait(secs: float) -> void:
	var t := create_timer(secs)
	await t.timeout

# The server's word on my side: these coins and nothing else.
func _server_says(coins: Array) -> void:
	_window._on_offer_update(true, PackedStringArray(), PackedInt32Array(), coins[0], coins[1], coins[2], coins[3])

func _shown() -> Array:
	return TIERS.map(func(tier: String) -> int: return int(_window._coin_fields[tier].value))

func _run() -> void:
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(hud)
	_window = load("res://scenes/trade_window.tscn").instantiate()
	hud.add_child(_window)
	await process_frame
	_window.send_coins = func(p: int, g: int, s: int, c: int) -> void: _sent.append([p, g, s, c])
	_window.send_accept = func() -> void: _sent.append("accept")
	_window._on_trade_opened(7, "Orm")
	await process_frame
	var copper: SpinBox = _window._coin_fields["copper"]

	# One change goes at once.
	copper.value = 1
	_check(_sent == [[0, 0, 0, 1]], "the first change is sent at once: %s" % [_sent])
	_server_says([0, 0, 0, 1])
	await _wait(0.3)
	_check(_sent.size() == 1, "and only once: %s" % [_sent])

	# A second of dragging: another amount in every frame, the server answering
	# each offer a tick or two after it was sent. A drag goes on from what the
	# field shows, so no answer may move it.
	_sent.clear()
	var answered := 0
	var amount := 1
	var put_back := 0
	var second := create_timer(1.0)
	while second.time_left > 0.0:
		amount += 1
		copper.value = amount
		await process_frame
		if _sent.size() > answered and _sent[-1] != [0, 0, 0, amount] and amount % 3 == 0:
			_server_says(_sent[answered])
			answered += 1
			if int(copper.value) != amount:
				put_back += 1
	_check(answered > 1 and put_back == 0,
		"%d answers came while it was dragged, and %d put the field back" % [answered, put_back])
	_check(int(copper.value) == amount, "let go at %d, the field stands at %d" % [amount, int(copper.value)])
	await _wait(0.4)
	_check(_sent.size() <= 8, "a second of dragging over %d amounts is %d offers" % [amount, _sent.size()])
	_check(_sent[-1] == [0, 0, 0, amount], "the last amount is sent: %s of %d" % [_sent[-1], amount])
	for coins in _sent.slice(answered):
		_server_says(coins)
	_check(_shown() == [0, 0, 0, amount], "and shown: %s" % [_shown()])

	# The same amount again is no edit.
	_sent.clear()
	_window._coins_changed()
	await _wait(0.3)
	_check(_sent.is_empty(), "an unchanged amount is not sent: %s" % [_sent])

	# On a slow connection the server's word is behind the field: the answer to an
	# offer before the last one, or the other side's change with my coins as they were.
	copper.value = 10
	await _wait(0.3)
	copper.value = 20
	_server_says([0, 0, 0, 10])
	_check(_shown() == [0, 0, 0, 20], "an older word of the server's leaves the field: %s" % [_shown()])
	_window._coins_changed()
	await _wait(0.3)
	_check(str(_sent) == str([[0, 0, 0, 10], [0, 0, 0, 20]]), "and nothing is sent twice for it: %s" % [_sent])
	_server_says([0, 0, 0, 20])
	await _wait(0.9)
	_check(_shown() == [0, 0, 0, 20], "the amount answered stands: %s" % [_shown()])
	_server_says([0, 0, 0, 15])
	_check(_shown() == [0, 0, 0, 15], "with none unanswered the server's word is shown at once: %s" % [_shown()])

	# One it refuses goes back, once its answer has had the time to come.
	_sent.clear()
	copper.value = 900000
	_server_says([0, 0, 0, 15])
	await _wait(1.2)
	_check(_shown() == [0, 0, 0, 15], "a refused amount goes back: %s" % [_shown()])
	copper.value = 900000
	_check(_sent.size() == 2, "and can be tried again: %s" % [_sent])

	# An Accept takes the amount just typed along, and leaves nothing to undo it.
	await _wait(0.3)
	_sent.clear()
	_window._coin_fields["silver"].value = 2
	_window._coin_fields["silver"].value = 3
	_check(_sent.size() == 1, "the second change waits its turn: %s" % [_sent])
	_window._accept()
	_check(str(_sent.slice(1)) == str([[0, 0, 3, 900000], "accept"]), "it goes before the Accept: %s" % [_sent])
	await _wait(0.4)
	_check(_sent.size() == 3, "and nothing after it: %s" % [_sent])

	# A window that closes takes its unsent amount with it.
	_window._coin_fields["gold"].value = 5
	_window._coin_fields["gold"].value = 6
	_sent.clear()
	_window.visible = false
	await _wait(0.4)
	_check(_sent.is_empty(), "nothing is sent from a closed window: %s" % [_sent])
	_window._on_trade_opened(8, "Una")
	await _wait(1.2)
	_check(_shown() == [0, 0, 0, 0] and _sent.is_empty(), "and the next trade begins with no coins: %s" % [_shown()])

	# A number typed and never entered is taken by its field when the window goes:
	# after the trade, so it is nobody's offer, and it does not stand there in the next.
	copper.get_line_edit().text = "500"
	_window._on_trade_closed(false, "")
	copper.apply()
	await _wait(0.3)
	_check(_sent.is_empty(), "what was only typed is not offered after the trade: %s" % [_sent])
	_window._on_trade_opened(9, "Dip")
	copper.get_line_edit().text = "700"
	_window._on_trade_closed(false, "")
	_window._on_trade_opened(9, "Dip")
	copper.apply()
	_check(copper.get_line_edit().text == "0" and _sent.is_empty(),
		"nor in the one opened in its place: \"%s\", %s" % [copper.get_line_edit().text, _sent])

	print("")
	print("%d failed" % _fails if _fails > 0 else "all passed")
	quit(1 if _fails > 0 else 0)
