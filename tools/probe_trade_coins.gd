extends SceneTree
# Headless probe for the coin fields of the trade window (2026-12-31): a field
# dragged for a second sends a handful of offers and not one a drawn frame, and
# the amount it is let go at is the last one sent. An offer the server answers
# while the field still moves does not put the field back; one it refuses does.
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
	# each offer a tick or two after it was sent.
	_sent.clear()
	var answered := 0
	var amount := 1
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 1000:
		amount += 1
		copper.value = amount
		await process_frame
		if _sent.size() > answered and Time.get_ticks_msec() % 3 == 0:
			_server_says(_sent[answered])
			answered += 1
	_check(int(copper.value) == amount, "let go at %d, the field stands at %d" % [amount, int(copper.value)])
	await _wait(0.4)
	_check(_sent.size() <= 8, "a second of dragging over %d amounts is %d offers" % [amount, _sent.size()])
	_check(_sent[-1] == [0, 0, 0, amount], "the last amount is sent: %s of %d" % [_sent[-1], amount])
	for coins in _sent.slice(answered):
		_server_says(coins)
	_check(_shown() == [0, 0, 0, amount], "and shown: %s" % [_shown()])

	# The same amount again is no edit, and one the server refuses goes back.
	_sent.clear()
	_window._coins_changed()
	await _wait(0.3)
	_check(_sent.is_empty(), "an unchanged amount is not sent: %s" % [_sent])
	copper.value = 900000
	_server_says([0, 0, 0, amount])
	_check(_shown() == [0, 0, 0, amount], "a refused amount goes back: %s" % [_shown()])
	await _wait(0.3)
	copper.value = 900000
	_check(_sent.size() == 2, "and can be tried again: %s" % [_sent])

	# An Accept takes the amount just typed along, and leaves nothing to undo it.
	await _wait(0.3)
	_sent.clear()
	_window._coin_fields["silver"].value = 2
	_window._coin_fields["silver"].value = 3
	_check(_sent.size() == 1, "the second change waits its turn: %s" % [_sent])
	_window._accept()
	_check(_sent.size() == 2 and _sent[-1][2] == 3, "it goes before the Accept: %s" % [_sent])
	await _wait(0.4)
	_check(_sent.size() == 2, "and nothing after it: %s" % [_sent])

	# A window that closes takes its unsent amount with it.
	_window._coin_fields["gold"].value = 5
	_window._coin_fields["gold"].value = 6
	_sent.clear()
	_window.visible = false
	await _wait(0.4)
	_check(_sent.is_empty(), "nothing is sent from a closed window: %s" % [_sent])

	print("")
	print("%d failed" % _fails if _fails > 0 else "all passed")
	quit(1 if _fails > 0 else 0)
