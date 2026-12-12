extends Control
# Touch controls for phones and tablets. Shown only once the screen is touched, so a mouse and keyboard see nothing.
# - A thumbstick bottom left walks and sails (it presses the ui_ arrows, like the keyboard).
# - One finger on the world: a tap is a click (cast, pick up, open), a drag turns the camera like right-drag.
#   Where a press means something at once (a fish to drag, the hotbar, reeling, the bench, a shop), it is a mouse
#   press straight away, so dragging fish into the cooler, holding to reel and scaling all work by finger.
# - Buttons bottom right do what the keys do, labelled by what they do here: E's action, set the cooler down, bait,
#   eat or drink, and close or leave. A map button sits by the journal.
# Touch to mouse emulation is off in the project, so every touch comes here first.

const PAPER := Color("#fff2cf")
const INK := Color("#173e42")
const GOLD := Color("#efbb6b")
const STICK_RADIUS := 78.0
const KNOB_RADIUS := 34.0
const LOOK_START := 14.0
var sans := preload("res://assets/type/LiberationSans-Regular.ttf")
var game: Node
var hud: Control
var shown := false
# The thumbstick: the finger on it, where it went down, and where the knob is now.
var stick_finger := -1
var stick_base := Vector2.ZERO
var stick_knob := Vector2.ZERO
# The finger used as the mouse: `direct` sends mouse events as it goes; otherwise it waits to see if it is a tap or a look.
var pointer_finger := -1
var pointer_start := Vector2.ZERO
var pointer_at := Vector2.ZERO
var direct := false
var looking := false
# A second finger on the world turns the camera too.
var look_finger := -1
var buttons: Array = []
var pressed_button := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_dt: float) -> void:
	if not shown: return
	buttons = layout()
	queue_redraw()

# The buttons that make sense right now: [id, label, rect].
func layout() -> Array:
	var out: Array = []
	if hud.title_open: return out
	var right := size.x - 24.0
	var bottom := size.y - 96.0
	var main := ""
	var key := ""
	if game.cleaning.active:
		main = "Finish"
		key = "e"
	elif hud.show_book or hud.chart:
		main = "Close"
		key = "esc"
	elif not hud.card.is_empty():
		main = "Close"
		key = "e"
	elif hud.shop:
		main = "Leave"
		key = "e"
	elif hud.e_cue:
		main = action_label()
		key = "e"
	var y := bottom
	if main != "":
		var w := maxf(110.0, sans.get_string_size(main, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 40)
		var r := Rect2(right - w, y - 64, w, 64)
		# A shop card sits bottom right, so its Close button goes just above it.
		if not hud.card.is_empty():
			var card: Rect2 = hud.card_rect()
			r = Rect2(card.end.x - w, card.position.y - 76, w, 64)
		out.append([key, main, r])
		y -= 76
	var playing: bool = not game.cleaning.active and not hud.shop and not hud.show_book and not hud.chart and hud.card.is_empty()
	if playing and hud.q_cue:
		out.append(["q", "Set down", Rect2(right - 130, y - 52, 130, 52)])
		y -= 62
	if playing and hud.can_consume and hud.active_slot >= 0 and hud.active_slot < hud.slots.size():
		var item: int = hud.slots[hud.active_slot]
		if item == game.BREAD:
			out.append(["f", "Eat", Rect2(right - 130, y - 52, 130, 52)])
			y -= 62
		elif item == game.WATER:
			out.append(["g", "Drink", Rect2(right - 130, y - 52, 130, 52)])
			y -= 62
		elif item == game.ROD and hud.has_bait:
			var label: String = "Bait: " + (game.Catalog.BAITS[game.bait] if game.bait >= 0 else "none")
			var w := maxf(130.0, sans.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 32)
			out.append(["b", label, Rect2(right - w, y - 52, w, 52)])
			y -= 62
	if not game.cleaning.active and not hud.shop:
		var j: Rect2 = hud.journal_rect
		out.append(["m", "Map", Rect2(j.position.x - 86, j.position.y, 74, j.size.y)])
	return out

# What E does here, from the status line the game keeps (like "E  Board"), or just "Use".
func action_label() -> String:
	var detail: String = hud.detail
	if detail.begins_with("E  "):
		return detail.substr(3).split("   ")[0]
	return "Use"

func stick_zone() -> Rect2:
	return Rect2(0, size.y * .42, minf(size.x * .3, 360.0), size.y * .58 - 70)

func button_at(p: Vector2) -> String:
	for b in buttons:
		if (b[2] as Rect2).grow(8).has_point(p): return b[0]
	return ""

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if not shown:
			shown = true
			hud.touch_mode = true
			buttons = layout()
		get_viewport().set_input_as_handled()
		if event.pressed: touch_down(event.index, event.position)
		else: touch_up(event.index, event.position)
	elif event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		touch_move(event.index, event.position, event.relative)

func touch_down(finger: int, p: Vector2) -> void:
	var b := button_at(p) if not hud.title_open else ""
	if b != "":
		pressed_button = b
		send_key(b)
		return
	if stick_finger < 0 and not hud.title_open and stick_zone().has_point(p) and not game.cleaning.active and hud.card.is_empty() and not hud.shop and not hud.show_book:
		stick_finger = finger
		stick_base = p
		stick_knob = p
		return
	if pointer_finger < 0:
		pointer_finger = finger
		pointer_start = p
		pointer_at = p
		looking = false
		direct = acts_at_once(p)
		if direct: mouse_button(p, true)
		return
	if look_finger < 0 and not direct:
		look_finger = finger

func touch_move(finger: int, p: Vector2, relative: Vector2) -> void:
	if finger == stick_finger:
		stick_knob = stick_base + (p - stick_base).limit_length(STICK_RADIUS)
		push_stick()
	elif finger == pointer_finger:
		var step := p - pointer_at
		pointer_at = p
		if direct:
			mouse_motion(p, step)
		else:
			if not looking and p.distance_to(pointer_start) > LOOK_START: looking = true
			if looking: look(step)
	elif finger == look_finger:
		look(relative)

func touch_up(finger: int, p: Vector2) -> void:
	if finger == stick_finger:
		stick_finger = -1
		stick_knob = stick_base
		push_stick()
	elif finger == pointer_finger:
		pointer_finger = -1
		if direct:
			mouse_button(p, false)
		elif not looking:
			# A tap: a click where the finger went down.
			mouse_button(pointer_start, true)
			mouse_button(pointer_start, false)
		direct = false
		looking = false
	elif finger == look_finger:
		look_finger = -1
	pressed_button = ""

# Whether a press here should reach the game as a mouse press right away rather than wait for tap-or-look.
func acts_at_once(p: Vector2) -> bool:
	if hud.title_open or game.cleaning.active or hud.shop or hud.show_book or hud.chart or not hud.card.is_empty(): return true
	if game.inside or game.cooler_open or game.dragging: return true
	if game.phase != game.Phase.SAIL: return true
	if hud.slot_at(p) >= 0 or hud.journal_rect.has_point(p): return true
	if game.handling():
		if game.deck.fish_under_pointer(game.camera, p, game.can_reach) >= 0: return true
		if game.over_cooler(p): return true
		var id: int = game.equipped()
		if id >= 0 and id < game.KINDS and is_instance_valid(game.held) and game.held.visible and game.camera.unproject_position(game.held.global_position).distance_to(p) < 40: return true
	return false

func look(step: Vector2) -> void:
	if game.inside or hud.shop or hud.show_book or hud.chart: return
	game.view_yaw = wrapf(game.view_yaw - step.x * .006, -PI, PI)
	game.view_pitch = clampf(game.view_pitch - step.y * .004, -.48, .22)

func push_stick() -> void:
	var v := (stick_knob - stick_base) / STICK_RADIUS
	if v.length() < .12: v = Vector2.ZERO
	for pair in [["ui_right", v.x], ["ui_left", -v.x], ["ui_down", v.y], ["ui_up", -v.y]]:
		if pair[1] > 0: Input.action_press(pair[0], pair[1])
		else: Input.action_release(pair[0])

func send_key(id: String) -> void:
	var code: Key = {"e": KEY_E, "q": KEY_Q, "b": KEY_B, "f": KEY_F, "g": KEY_G, "m": KEY_M, "esc": KEY_ESCAPE}[id]
	for down in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = down
		Input.parse_input_event(k)

# Events fed back through Input are in window pixels, and the viewport scales them again: undo the stretch first.
func to_window(p: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * p

func mouse_button(p: Vector2, down: bool) -> void:
	p = to_window(p)
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = down
	m.position = p
	m.global_position = p
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(m)

func mouse_motion(p: Vector2, step: Vector2) -> void:
	p = to_window(p)
	step = get_viewport().get_final_transform().basis_xform(step)
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	m.relative = step
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(m)

func panel(rect: Rect2, color: Color, radius := 12) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)

func _draw() -> void:
	if not shown: return
	# Played upright, the bay barely fits: ask for the phone to be turned.
	if size.y > size.x:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#143338e6"))
		draw_string(sans, Vector2(0, size.y * .5), "Turn your phone sideways to play", HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, PAPER)
		return
	if hud.title_open: return
	var stick_on: bool = not game.cleaning.active and hud.card.is_empty() and not hud.shop and not hud.show_book
	if stick_on:
		var zone := stick_zone()
		var base := stick_base if stick_finger >= 0 else Vector2(zone.position.x + 130, zone.end.y - 110)
		var knob := stick_knob if stick_finger >= 0 else base
		draw_circle(base, STICK_RADIUS, Color("#173b4088"), true, -1, true)
		draw_arc(base, STICK_RADIUS, 0, TAU, 64, Color("#efbb6b99"), 2, true)
		draw_circle(knob, KNOB_RADIUS, Color("#fff2cfcc"), true, -1, true)
		draw_arc(knob, KNOB_RADIUS, 0, TAU, 48, GOLD, 2, true)
	for b in buttons:
		var r: Rect2 = b[2]
		var on: bool = pressed_button == b[0]
		panel(r, GOLD, 12)
		panel(r.grow(-3), Color("#284d4b") if on else INK, 10)
		var px := 22 if r.size.y >= 60 else 18
		draw_string(sans, Vector2(r.position.x, r.get_center().y + px * .36), b[1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, PAPER)
