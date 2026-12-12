extends SceneTree
# Renders the harbor from fixed views (times of day, camera heights, near an island, the cabin) and saves a PNG of each.
# Run through tools/playtest/run.sh. Prints only problems and a one-line summary.

const VIEWS := [
	# name, clock minutes, boat position, view yaw, equipped slot, camera pitch, zoom
	["day", 540.0, Vector3(-20, 0, 30), PI, 0, 0.0, 1.0],
	["dusk", 1044.0, Vector3(-20, 0, 30), PI, 1, 0.0, 1.0],
	["night", 1380.0, Vector3(-20, 0, 30), PI, -1, 0.0, 1.0],
	["east", 600.0, Vector3(58, 0, -12), -PI/2, -1, 0.0, 1.0],
	["east_low", 600.0, Vector3(58, 0, -12), -PI/2, -1, 0.22, 0.76],
	["east_high", 600.0, Vector3(58, 0, -12), -PI/2, -1, -0.48, 1.32],
	["north", 960.0, Vector3(-10, 0, 45), 0.0, -1, 0.0, 1.0],
	["island", 1030.0, Vector3(-8, 0, 2), 0.35, -1, 0.0, 1.0],
	["town", 600.0, Vector3(60, 0, -24), 0.0, -1, -0.1, 1.32],
	["town_dusk", 1050.0, Vector3(46, 0, -36), -0.45, -1, 0.0, 1.32],
]
var game: Node
var out := ""
var saved := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "/tmp/bellwater-views"
	DirAccess.make_dir_recursive_absolute(out)
	# Start from a fresh save so every run renders the same harbor.
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/journal.cfg")
	game = load("res://Cove.tscn").instantiate()
	root.add_child(game)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func shot(name: String) -> void:
	if root.get_texture().get_image().save_png("%s/%s.png" % [out, name]) == OK: saved += 1
	else: print("FAIL could not save ", name)

func run() -> void:
	await frames(5)
	# Start as a player does.
	await key(KEY_ENTER)
	for view in VIEWS:
		game.day_minutes = view[1]
		game.boat.position = view[2]
		game.boat.rotation.y = view[3] + PI/2
		game.view_yaw = view[3]
		game.view_pitch = view[5]
		game.camera_distance = view[6]
		game.frame = game.boat.position
		game.active_slot = view[4]
		game.refresh_slots()
		game.ui_tick = 0
		await frames(40)
		await shot(view[0])
	game.hud.show_book = true
	game.hud.queue_redraw()
	await frames(30)
	await shot("journal")
	game.hud.show_book = false
	game.island = 0
	game.set_ashore(true, game.Harbor.HOME)
	game.enter_home(game.Cabin.ENTRY)
	await frames(30)
	await shot("cabin")
	game.leave_home()
	await frames(30)
	await shot("back_outside")
	# Up each pier ramp from the bottom, as a player walks in: nothing should stand on the planks.
	for i in [0, 1]:
		game.day_minutes = 600.0
		game.island = i
		game.set_ashore(true, game.Harbor.dock(i))
		game.walker.rotation.y = PI
		game.frame = game.walker.position
		game.view_yaw = 0.0
		game.view_pitch = 0.12
		game.camera_distance = .8
		await frames(30)
		await shot("ramp_%d" % i)
	game.camera_distance = 1.0
	print("views: %d/%d saved to %s" % [saved, VIEWS.size() + 5, out])
	saved = 0
	await controls()
	await isles()
	await touch_controls()
	print("controls: %d/%d checks passed, %d/%d control views saved" % [passed, checks, saved, CONTROL_VIEWS])
	quit()

# Ashore: the cooler comes along, goes down when the rod comes out, and shore catches land beside it.
func shore() -> void:
	game.boat.position = game.Harbor.berth(0)
	game.boat.rotation.y = 0.0
	game.view_yaw = 0.0
	game.view_pitch = 0.0
	game.frame = game.boat.position
	game.active_slot = game.slots.find(game.ROD)
	game.refresh_slots()
	await frames(5)
	await key(KEY_E)
	check(game.walking and game.cooler_place == game.Stow.CARRIED and game.equipped() == game.COOLER, "stepping ashore should put the cooler in hand")
	await frames(10)
	check(game.deck.cooler.visible and game.deck.cooler.get_parent() == game.walker and not game.rod.visible, "the cooler should be carried and the rod away")
	# Walk up the pier a little, then look along it.
	game.walker.position = game.Harbor.dock(0) + Vector3(0, 0, -3.2)
	game.walker.position.y = game.Harbor.ground(game.walker.position, 0)
	game.walker.rotation.y = PI
	game.frame = game.walker.position
	game.view_yaw = .5
	await frames(30)
	await shot("carry")
	check(game.hud.q_cue, "carrying the cooler ashore should show the Q cue")
	await key(KEY_1 + game.slots.find(game.ROD))
	await frames(3)
	check(game.cooler_place == game.Stow.CARRIED, "taking the rod out ashore should keep the cooler with you")
	await key(KEY_Q)
	await frames(3)
	var cooler: Node3D = game.deck.cooler
	var settled: float = game.Harbor.ground(cooler.global_position, 0)
	check(game.cooler_place == game.Stow.GROUND and cooler.get_parent() == game, "Q ashore should set the cooler down")
	check(cooler.global_position.distance_to(game.walker.position) < 1.4 and absf(cooler.global_position.y - settled) < .15, "the cooler should sit on the ground beside you (%.2f m away, %.2f m off the ground)" % [cooler.global_position.distance_to(game.walker.position), cooler.global_position.y - settled])
	check(game.rod.visible and not game.slots.has(game.COOLER), "the rod should be out and the cooler off the hotbar")
	await frames(30)
	await shot("shore_rod")
	# A shore catch drops on the ground beside you, not on the skiff and not into your hand.
	var on_deck: int = game.deck.records.size()
	game.camera_distance = .8
	await wait(.5)
	await land(2)
	var last: int = game.deck.records.size() - 1
	check(game.deck.records.size() == on_deck + 1 and game.deck.on_ground(last) and game.pocket[2] == 0, "a shore catch should land on the ground, not in hand")
	var spot: Vector3 = game.deck.records[last].at
	var below: float = game.Harbor.ground(spot, 0)
	check(game.out_of_view(spot) < .25 and game.behind_you(spot) == 0.0, "the fish should land where the camera sees it, not hidden behind you")
	check(spot.distance_to(game.walker.position) < 1.6 and below >= 0 and absf(spot.y - below - .07) < .05 and spot.distance_to(cooler.global_position) > .7, "the fish should lie on the ground near you, clear of the cooler (%.2f m away, %.2f m up)" % [spot.distance_to(game.walker.position), spot.y - below])
	check(game.prize == null and game.phase == game.Phase.SAIL, "the landing should finish with the fish on the ground")
	await shot("shore_fish")
	# A click on it puts it in the cooler.
	var stored: int = game.hold[2]
	await click(MOUSE_BUTTON_LEFT, screen(game.deck.models[last].global_position))
	check(game.hold[2] == stored + 1 and game.deck.records.size() == on_deck, "a click on a fish on the ground should put it in the cooler")
	# Drag the next one in: the lid opens over it, with no box drawn.
	await land(4)
	await wait(1.0)
	last = game.deck.records.size() - 1
	stored = game.hold[4]
	var target: Rect2 = game.deck.cooler_target(game.camera)
	check(target.has_area(), "the cooler on the ground should be on screen")
	await drag(screen(game.deck.models[last].global_position), target.get_center())
	await wait(.4)
	check(game.dragging and game.deck.opening and game.deck.lid.rotation.x < -1.5, "a fish held over the cooler on the ground should open its lid")
	await shot("shore_drag")
	await button(MOUSE_BUTTON_LEFT, false, target.get_center())
	check(game.hold[4] == stored + 1 and game.deck.records.size() == on_deck, "letting go over the ground cooler should store the fish")
	await wait(1.0)
	# Open it and take a fish out.
	await click(MOUSE_BUTTON_LEFT, target.get_center())
	check(game.cooler_open, "a click on the cooler on the ground should open it")
	await wait(.5)
	await shot("shore_open")
	var kind: int = await take_one()
	check(kind >= 0 and game.pocket[kind] == 1 and game.equipped() == kind, "a fish should come out of the ground cooler into your hand")
	await key(KEY_E)
	check(game.cooler_place == game.Stow.CARRIED and game.equipped() == game.COOLER and not game.cooler_open, "E beside the cooler should pick it up")
	# Leave it on the ground again, then board: it goes back on the skiff.
	await key(KEY_Q)
	await frames(3)
	game.walker.position = game.Harbor.dock(0)
	if game.walker.position.distance_to(cooler.global_position) < 1.9:
		# Beside both, E picks up the cooler first; the next E boards.
		await key(KEY_E)
		check(game.walking and game.cooler_place == game.Stow.CARRIED, "E beside both the cooler and the boat should pick up the cooler, not board")
	await key(KEY_E)
	await frames(5)
	check(not game.walking and game.cooler_place == game.Stow.BOAT and cooler.get_parent() == game.deck and cooler.position == game.deck.COOLER_SPOT, "boarding should bring the cooler back onto the skiff")
	game.camera_distance = 1.0
	game.pocket[kind] = 0
	game.refresh_slots()

# Land a fish as the reel does, then let the landing finish.
func land(kind: int) -> void:
	game.target = kind
	game.prize = game.painted(game.FISH[kind], true)
	game.add_child(game.prize)
	game.phase = game.Phase.REEL
	game.land_catch()
	await key(KEY_SPACE)
	await wait(1.2)

# Click the first fish lying in the open cooler; returns its kind.
func take_one() -> int:
	if game.deck.contents.is_empty(): return -1
	var model: Node3D = game.deck.contents[0]
	var kind: int = model.get_meta("species")
	var before: int = game.hold[kind]
	await click(MOUSE_BUTTON_LEFT, screen(game.deck.cooler.to_global(model.get_meta("center"))))
	return kind if game.hold[kind] == before - 1 else -1

# Scripted input for looking around and handling the fish.
const CONTROL_VIEWS := 24
var checks := 0
var passed := 0
var mouse := Vector2(576, 360)

func check(ok: bool, what: String) -> void:
	checks += 1
	if ok: passed += 1
	else: print("FAIL controls: ", what)

func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await frames(3)

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func screen(at: Vector3) -> Vector2:
	return game.camera.unproject_position(at)

func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		await send(e)

func button(index: MouseButton, down: bool, at := Vector2(576, 360)) -> void:
	mouse = at
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = down
	e.position = at
	e.global_position = at
	if down: e.button_mask = 1 << (index - 1)
	await send(e)

func click(index := MOUSE_BUTTON_LEFT, at := Vector2(576, 360)) -> void:
	await button(index, true, at)
	await button(index, false, at)

# Move the mouse to a point, with buttons held as given.
func move(to: Vector2, held := 0) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = to - mouse
	e.screen_relative = to - mouse
	e.position = to
	e.global_position = to
	e.button_mask = held
	mouse = to
	await send(e)

# Press at one point and move to another in steps, still holding the left button.
func drag(from: Vector2, to: Vector2) -> void:
	await button(MOUSE_BUTTON_LEFT, true, from)
	for i in 4: await move(from.lerp(to, (i + 1) / 4.0), MOUSE_BUTTON_MASK_LEFT)

func controls() -> void:
	game.set_ashore(false, game.walker.position)
	game.boat.position = Vector3(-20, 0, 30)
	game.boat.rotation.y = PI/2
	game.view_yaw = 0.0
	game.view_pitch = 0.0
	game.frame = game.boat.position
	game.hud.title_open = true
	await frames(3)
	await key(KEY_ENTER)
	check(not game.hud.title_open and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Play should start with the cursor showing")
	# Moving the mouse alone leaves the view; holding right click turns it.
	var yaw: float = game.view_yaw
	await move(Vector2(676, 360))
	check(game.view_yaw == yaw, "moving the mouse with no button held should not turn the view")
	await button(MOUSE_BUTTON_RIGHT, true, Vector2(576, 360))
	await move(Vector2(676, 360), MOUSE_BUTTON_MASK_RIGHT)
	check(absf(angle_difference(yaw, game.view_yaw) + .6) < .02, "dragging right with right click held should turn the view right (turned %.3f)" % angle_difference(yaw, game.view_yaw))
	var pitch: float = game.view_pitch
	await move(Vector2(676, 320), MOUSE_BUTTON_MASK_RIGHT)
	check(game.view_pitch > pitch, "dragging up with right click held should raise the view")
	await button(MOUSE_BUTTON_RIGHT, false, Vector2(676, 320))
	yaw = game.view_yaw
	await move(Vector2(776, 320))
	check(game.view_yaw == yaw, "letting go of right click should stop the turning")
	await key(KEY_J)
	await button(MOUSE_BUTTON_RIGHT, true)
	await move(Vector2(876, 320), MOUSE_BUTTON_MASK_RIGHT)
	await button(MOUSE_BUTTON_RIGHT, false)
	check(game.hud.show_book and game.view_yaw == yaw, "the view should hold still while the journal is open")
	await key(KEY_J)
	# The first click on the water takes the rod out; the next casts where you clicked.
	game.view_yaw = 0.0
	game.view_pitch = 0.0
	game.active_slot = -1
	game.refresh_slots()
	await frames(20)
	var aim: Vector3 = game.boat.position + Vector3(0, 0, -5.5)
	aim.y = 0.0
	await click(MOUSE_BUTTON_LEFT, screen(aim))
	check(game.equipped() == game.ROD and game.phase == game.Phase.SAIL and game.rod.visible, "a click with the rod away should take it out without casting")
	await click(MOUSE_BUTTON_LEFT, screen(aim))
	await frames(2)
	check(game.phase in [game.Phase.CAST, game.Phase.WAIT, game.Phase.BITE] and game.cast_at.distance_to(aim) < .3, "a click on the water should cast there (phase %d, %.2f m off)" % [game.phase, game.cast_at.distance_to(aim)])
	game.finish("")
	await frames(5)
	# A click on your own boat casts nothing: the float never lands inside it.
	await click(MOUSE_BUTTON_LEFT, screen(game.boat.to_global(Vector3(1.2, .3, 0))))
	await frames(2)
	check(game.phase == game.Phase.SAIL and not game.clear_of_boats(game.boat.to_global(Vector3(1.6, 0, .4))), "a click on your own boat should not cast into it")
	# A right click with the rod out drinks nothing.
	# No hunger or thirst any more: nothing to eat or drink in the satchel.
	check(game.food == 0 and game.bottles == 0 and not game.slots.has(game.BREAD) and not game.slots.has(game.WATER), "bread and water should be gone from the hotbar")
	# A click on a deck fish puts it straight in the cooler.
	game.deck.add_fish(0, 30.0, game.boat.position, false)
	game.deck.add_fish(4, 0.0, game.boat.position, false)
	await frames(5)
	await click(MOUSE_BUTTON_LEFT, screen(game.deck.models[0].global_position))
	check(game.hold[0] == 1 and game.pocket[0] == 0 and game.deck.records.size() == 1, "a click on a deck fish should put it in the cooler")
	await wait(.12)
	check(game.deck.lid.rotation.x < -.3, "the lid should open as the fish drops in")
	await wait(1.2)
	check(game.deck.lid.rotation.x == 0.0 and game.deck.contents.size() == 1, "the lid should shut again with the fish inside")
	# Drag the other one over the cooler: the lid opens and the fish follows the pointer.
	var target: Rect2 = game.deck.cooler_target(game.camera)
	check(target.has_area(), "the cooler should be on screen behind the skiff")
	var fish: Node3D = game.deck.models[0]
	await drag(screen(fish.global_position), target.get_center())
	await wait(.4)
	check(game.dragging and game.deck.opening and game.deck.lid.rotation.x < -1.5, "a fish held over the cooler should open its lid")
	check(screen(fish.global_position).distance_to(target.get_center()) < 4, "the fish should follow the pointer")
	await shot("deck_drag")
	await button(MOUSE_BUTTON_LEFT, false, target.get_center())
	check(game.hold[4] == 1 and game.deck.records.is_empty() and not game.dragging, "letting go over the cooler should store the fish")
	# Let go away from the cooler and the fish goes back where it lay.
	game.deck.add_fish(3, 0.0, game.boat.position, false)
	await frames(5)
	fish = game.deck.models[0]
	var home: Vector3 = fish.position
	var from: Vector2 = screen(fish.global_position)
	await drag(from, from + Vector2(-160, -40))
	await button(MOUSE_BUTTON_LEFT, false, from + Vector2(-160, -40))
	await wait(.4)
	check(game.deck.records.size() == 1 and game.hold[3] == 0 and fish.position.distance_to(home) < .01, "a fish let go away from the cooler should go back on the deck")
	await key(KEY_R)
	check(game.hold[3] == 1 and game.deck.records.is_empty(), "R should put the loose fish in the cooler")
	await wait(1.2)
	# Open the cooler and take a fish out, then shut it.
	game.hold[2] = 2
	game.ui_tick = 0
	await frames(3)
	check(game.deck.contents.size() == 4, "the cooler should show one fish of each kind inside (%d)" % game.deck.contents.size())
	target = game.deck.cooler_target(game.camera)
	await click(MOUSE_BUTTON_LEFT, target.get_center())
	check(game.cooler_open, "a click on the cooler should open it")
	game.camera_distance = .76
	await wait(.5)
	check(game.deck.lid.rotation.x < -1.5, "the open cooler's lid should be up")
	await shot("cooler_open")
	var kind: int = await take_one()
	check(kind >= 0 and game.pocket[kind] == 1 and game.equipped() == kind and game.cooler_open, "a click on a fish in the open cooler should take it out into your hand")
	await click(MOUSE_BUTTON_LEFT, Vector2(576, 120))
	check(not game.cooler_open and game.phase == game.Phase.SAIL, "a click elsewhere should shut the cooler without casting")
	game.camera_distance = 1.0
	await wait(.5)
	# The fish in hand goes back in with a click, or a drag.
	await click(MOUSE_BUTTON_LEFT, screen(game.held.global_position))
	check(game.pocket[kind] == 0 and game.hold[kind] >= 1, "a click on the fish in hand should put it in the cooler")
	await wait(1.0)
	target = game.deck.cooler_target(game.camera)
	await click(MOUSE_BUTTON_LEFT, target.get_center())
	kind = await take_one()
	await click(MOUSE_BUTTON_LEFT, Vector2(576, 120))
	await wait(.5)
	await drag(screen(game.held.global_position), target.get_center())
	await button(MOUSE_BUTTON_LEFT, false, target.get_center())
	check(kind >= 0 and game.pocket[kind] == 0, "dragging the fish in hand to the cooler should store it")
	# A number key puts the rod away.
	game.active_slot = game.slots.find(game.ROD)
	game.refresh_slots()
	await key(KEY_1 + posmod(game.slots.find(game.ROD) + 1, 10))
	check(game.equipped() != game.ROD and not game.rod.visible, "a number key should put the rod away")
	await frames(200)
	await shore()
	await town()
	# The cabin keeps its fixed view.
	game.island = 0
	game.set_ashore(true, game.Harbor.HOME)
	game.enter_home(game.Cabin.ENTRY)
	await frames(5)
	yaw = game.view_yaw
	await button(MOUSE_BUTTON_RIGHT, true)
	await move(Vector2(700, 390), MOUSE_BUTTON_MASK_RIGHT)
	await button(MOUSE_BUTTON_RIGHT, false)
	check(game.view_yaw == yaw, "the cabin view should not turn")
	game.leave_home()
	await frames(5)

# Brindlemouth: sail in, walk the jetty, buy bait, a cooler and a boat, then scale, fillet and sell a fish.
func town() -> void:
	game.set_ashore(false, game.walker.position)
	# The boat can sail from the wharf to every side of the town jetty: flood the sea from the wharf berth.
	var seen := {}
	var todo: Array = [Vector2i(roundi(game.Harbor.berth(0).x / 2.0), roundi(game.Harbor.berth(0).z / 2.0))]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if seen.has(c) or not game.Harbor.water(Vector3(c.x * 2, 0, c.y * 2), 1.15): continue
		seen[c] = true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: todo.append(c + d)
	var sides: Array = [Vector3(52.5, 0, -55), Vector3(65.5, 0, -60), Vector3(48, 0, -37.5), Vector3(70, 0, -47.5)]
	var missed := ""
	for side in sides:
		if not seen.has(Vector2i(roundi(side.x / 2.0), roundi(side.z / 2.0))): missed += " %.0f,%.0f" % [side.x, side.z]
	check(missed == "", "the boat should be able to sail from the wharf to each side of the town jetty (cut off at%s)" % missed)
	# Dock anywhere along the jetty: the [E] cue shows, and E puts you on the planks beside the boat.
	game.boat.position = Vector3(48, 0, -37.6)
	game.boat.rotation.y = 0.0
	game.view_yaw = 0.0
	game.view_pitch = 0.0
	game.frame = game.boat.position
	game.ui_tick = 0
	await frames(10)
	check(game.hud.e_cue, "beside the town jetty the [E] cue should show")
	await shot("town_cue")
	await key(KEY_E)
	check(game.walking and game.island == 3 and game.cooler_place == game.Stow.CARRIED and game.walker.position.distance_to(game.boat.position) < 3.6 and game.boat.position.x == 48.0, "E beside the jetty head should put you ashore there, boat left where it lies (walking %s island %d cooler %d gap %.2f boat x %.2f)" % [game.walking, game.island, game.cooler_place, game.walker.position.distance_to(game.boat.position), game.boat.position.x])
	await key(KEY_E)
	check(not game.walking, "E beside your boat on the jetty should board it")
	game.boat.position = Vector3(65.4, 0, -60)
	game.boat.rotation.y = PI / 2
	await frames(5)
	await key(KEY_E)
	check(game.walking and game.island == 3, "E beside the jetty's stem should put you ashore too")
	# Walk up the street, through the lane, into the square with W held.
	game.walker.position = Vector3(66, 1.7, -66)
	game.view_yaw = 0.0
	game.frame = game.walker.position
	var press := InputEventKey.new()
	press.keycode = KEY_W
	press.physical_keycode = KEY_W
	press.pressed = true
	Input.parse_input_event(press)
	await wait(9.0)
	var release: InputEventKey = press.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	await frames(3)
	check(game.walker.position.z < -82, "holding W from the street should walk through the lane into the square (stopped at z %.1f)" % game.walker.position.z)
	game.walker.position = Vector3(66, 1.7, -83)
	game.walker.rotation.y = PI
	game.view_yaw = 0.0
	game.frame = game.walker.position
	await frames(40)
	await shot("town_square")
	game.walker.position = Vector3(60, 1.7, -97)
	game.view_yaw = 2.4
	game.frame = game.walker.position
	await frames(40)
	await shot("town_square_back")
	# The way from the jetty head to each shop is clear and level.
	var square := Vector3(59, 1.7, -66)
	var routes: Array = [[game.Harbor.dock(3), square], [square, game.Harbor.BENCH], [square, game.Harbor.BOATYARD], [square, game.Harbor.TACKLE]]
	var blocked := ""
	for route in routes:
		for i in 41:
			var p: Vector3 = route[0].lerp(route[1], i / 40.0)
			if game.Harbor.ground(p, 3) < 0: blocked = "%.1f, %.1f" % [p.x, p.z]
	check(blocked == "", "the walk from the jetty to the shops should be clear (stopped at %s)" % blocked)
	game.walker.position = Vector3(59, 1.7, -50)
	game.walker.rotation.y = PI
	game.frame = game.walker.position
	await frames(30)
	await shot("town_jetty")
	# Curbs and slopes: holding W from the jetty steps up over the kerb onto the street without a snag.
	game.walker.position = Vector3(59, 1.7, -60)
	game.view_yaw = 0.0
	game.frame = game.walker.position
	var up := InputEventKey.new()
	up.keycode = KEY_W
	up.physical_keycode = KEY_W
	up.pressed = true
	Input.parse_input_event(up)
	for k in 120:
		await frames(1)
		if game.walker.position.z < -66.0: break
	var kerb_top: float = game.Harbor.ground(Vector3(59, 0, -64.2), 3)
	var let_go: InputEventKey = up.duplicate()
	let_go.pressed = false
	Input.parse_input_event(let_go)
	await frames(3)
	check(game.walker.position.z < -65.5, "holding W from the jetty should carry you over the kerb onto the street (stopped at z %.2f)" % game.walker.position.z)
	check(kerb_top > 1.75, "the kerb should be a step up the walker stands on, not something to walk through (top at %.2f)" % kerb_top)
	var top: float = game.Harbor.ground(Vector3(52.2, 0, -63.7), 3)
	var low: float = game.Harbor.ground(Vector3(52.2, 0, -62.2), 3)
	check(top > 0 and low > 0 and top - low > .5, "the granite steps should make a walkable slope down (%.2f to %.2f)" % [top, low])
	game.walker.position = Vector3(52.2, top, -63.7)
	check(game.stride(Vector3(0, 0, .3)) and game.walker.position.y < top, "walking down the steps should follow the slope")
	# The camera never ends up inside a building: backed against the boatyard, it pulls in front of the wall.
	game.walker.position = Vector3(46, 1.7, -69.5)
	game.view_yaw = PI
	game.view_pitch = 0.0
	game.camera_distance = 1.32
	game.frame = game.walker.position
	await frames(30)
	var head: Vector3 = game.walker.position + Vector3(0, 1.15, 0)
	var ray := PhysicsRayQueryParameters3D.create(head, game.camera.global_position, 2)
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
	check(hit.is_empty(), "nothing solid should stand between the walker and the camera (hit at %s)" % str(hit.get("position", "")))
	await shot("camera_wall")
	game.camera_distance = 1.0
	# Tackle shop: E opens the door and walks you in; click the baits and coolers on show, buy from their cards.
	game.money = 2000
	game.view_yaw = 0.0
	game.walker.position = game.Harbor.TACKLE
	game.frame = game.walker.position
	await frames(5)
	await key(KEY_E)
	await frames(2)
	check(game.through_door and game.tackle_door.rotation.y > .05, "E at the tackle shop should swing its door open and walk you in")
	await wait(1.6)
	check(game.in_tackle and not game.through_door, "after the walk in you should stand inside the tackle shop")
	await shot("tackle_inside")
	var room_at: Vector3 = game.TackleRoom.ORIGIN
	await click(MOUSE_BUTTON_LEFT, screen(room_at + game.TackleRoom.SPOTS[0] + Vector3(0, .12, 0)))
	check(game.card_item == 0 and game.hud.card.title == "Ragworm", "clicking the ragworm should show its card")
	await frames(3)
	await shot("tackle_card")
	await click(MOUSE_BUTTON_LEFT, game.hud.card_button.get_center())
	check(game.baits_owned[0] and game.bait == 0 and game.money == 2000 - 40, "buying ragworm should put it on the hook for 40 coins")
	await frames(2)
	await click(MOUSE_BUTTON_LEFT, game.hud.card_button.get_center())
	check(game.bait == -1 and game.baits_owned[0], "the card's button should take the bait on the hook off again")
	await click(MOUSE_BUTTON_LEFT, screen(room_at + game.TackleRoom.SPOTS[2] + Vector3(0, .12, 0)))
	await frames(2)
	await click(MOUSE_BUTTON_LEFT, game.hud.card_button.get_center())
	check(game.baits_owned[2] and game.bait == 2, "the glow spinner should go on the hook")
	await click(MOUSE_BUTTON_LEFT, screen(room_at + game.TackleRoom.SPOTS[3] + Vector3(0, .25, 0)))
	await frames(2)
	await click(MOUSE_BUTTON_LEFT, game.hud.card_button.get_center())
	check(game.cooler_kind == 1 and game.coolers_owned[1], "buying the tin-lined cooler should put the catch in it")
	# Rods lie on pegs on the back wall and are bought in order: the brass rod waits for the split-cane.
	var rod_at: Vector3 = room_at + game.TackleRoom.SPOTS[7] + game.TackleRoom.ROD_LIE * Vector3(0, 1.1, 0)
	await click(MOUSE_BUTTON_LEFT, screen(rod_at))
	await frames(2)
	check(game.card_item == 7 and game.hud.card.title == "Brass deep-sea rod" and game.hud.card_button == Rect2(), "the brass rod's card should show, with no Buy button before the split-cane rod")
	var coins: int = game.money
	game.card_pressed()
	check(not game.rods_owned[3] and game.money == coins, "the brass rod shouldn't sell before the rods below it")
	await click(MOUSE_BUTTON_LEFT, screen(room_at + game.TackleRoom.SPOTS[5] + game.TackleRoom.ROD_LIE * Vector3(0, 1.4, 0)))
	await frames(2)
	await shot("tackle_rod_card")
	await click(MOUSE_BUTTON_LEFT, game.hud.card_button.get_center())
	check(game.rods_owned[1] and game.rod_kind == 1 and game.money == coins - 200, "buying the greenheart rod should make it your rod for 200 coins")
	await key(KEY_E)
	check(game.card_item == -1, "E should close the card")
	game.walker.position = room_at + game.TackleRoom.DOOR + Vector3(0, 0, -.2)
	await frames(2)
	check(game.hud.e_cue, "at the shop door the [E] cue should show")
	await key(KEY_E)
	await wait(1.6)
	check(not game.in_tackle and not game.inside and game.walker.position.distance_to(game.Harbor.TACKLE) < 1.0 and not game.through_door, "E at the door should walk you back out onto the street")
	await shot("tackle_left")
	# The fish buyer at the fish house buys the catch.
	game.walker.position = game.BUYER + Vector3(0, 0, 1.6)
	await key(KEY_E)
	check(game.shop == "buyer", "E by the fish buyer should open his stall")
	await key(KEY_E)
	game.active_slot = game.slots.find(game.ROD)
	game.refresh_slots()
	await key(KEY_B)
	check(game.bait == -1, "B with the rod in hand should change the bait (to none after the last one)")
	await key(KEY_B)
	check(game.bait == 0, "B again should put the first bait back on")
	# A rare-fish check: the best bait should catch more rare and legendary fish than none.
	var rare := [0, 0]
	for b in 2:
		for i in 3000:
			if game.Catalog.RANK[game.Catalog.roll(Vector3(40, 0, 20), false, -1, 2 if b == 1 else -1)] >= 2: rare[b] += 1
	check(rare[1] > rare[0] * 1.6, "the glow spinner should raise the odds of rare fish (%d vs %d of 3000)" % [rare[1], rare[0]])
	var sprat: float = 0.0
	game.reel.begin(0, 0, game.Catalog.FIGHT[0])
	sprat = game.reel.half_width
	game.reel.begin(18, 3, game.Catalog.FIGHT[18])
	check(game.reel.half_width < sprat * .5, "a hammerhead's bar should be much narrower than a sprat's")
	var hammer: float = game.reel.half_width
	game.reel.begin(18, 3, game.Catalog.FIGHT[18], game.Catalog.ROD_WIDTH[3])
	check(absf(game.reel.half_width - hammer * 1.5) < .001, "the brass rod should widen the bar by half")
	game.reel.begin(21, 4, game.Catalog.FIGHT[21], game.Catalog.ROD_WIDTH[3])
	check(game.reel.giant and game.reel.half_width < hammer * .7, "a giant squid's bar should stay a sliver even on the brass rod")
	game.reel.active = false
	var giants := [0, 0]
	for i in 4000:
		var kind: int = game.Catalog.roll(Vector3(40, 0, 20), i % 2 == 1, -1, 2)
		if kind >= 20: giants[0 if kind == 20 else 1] += 1
		if game.Catalog.roll(Vector3(10, 0, 5), true, -1, 2) >= 20: giants.append(-1)
	check(not giants.has(-1), "no giants should bite close in")
	check(giants[0] > 10 and giants[1] > 10 and giants[1] < 400, "far out, both giants should bite now and then (tuna %d, squid %d of 4000)" % giants)
	# A giant stays on the line whatever the rod: a light rod only makes the fight harder.
	for strong in [false, true]:
		if strong:
			game.rods_owned = [true, true, true, false]
			game.set_rod(2)
		game.cast_at = game.actor().to_global(Vector3(0, 0, 4.5))
		game.float_body.position = game.cast_at
		game.float_body.show()
		game.target = 20
		game.phase = game.Phase.BITE
		game.timer = 3.0
		Input.action_press("ui_select")
		await frames(2)
		Input.action_release("ui_select")
		await wait(2.4)
		check(game.phase == game.Phase.REEL, "a giant tuna should stay on the line on any rod (strong rod: %s)" % strong)
		game.finish("")
	game.rods_owned = [true, true, false, false]
	game.set_rod(1)
	check(game.cooler_place == game.Stow.CARRIED, "the cooler should stay with you with the rod out")
	# Boatyard: the Puffin is bought and becomes your boat; the Marigold ties up at the jetty.
	game.walker.position = game.Harbor.BOATYARD
	await key(KEY_E)
	check(game.shop == "boatyard", "E at the boatyard should open it")
	await frames(10)
	await shot("boatyard_shop")
	var before: int = game.money
	await key(KEY_2)
	check(game.boat_kind == 1 and game.boats_owned[1] and game.money == before - 320 and game.moored[0].visible and not game.moored[1].visible, "buying the Puffin should make it your boat and moor the Marigold")
	await key(KEY_3)
	check(game.boat_kind == 2, "buying the Kittiwake should make it your boat")
	check(game.Harbor.water(game.boat.position, 1.15) and not game.near_moored(game.boat.position), "a new boat should wait in clear water, not jammed against the moored ones")
	var from: Vector3 = game.boat.position
	game.walking = false
	game.speed = 1.0
	for i in 20: game.navigate(1.0 / 30.0)
	game.walking = true
	check(game.boat.position.distance_to(from) > .5, "the new boat should sail away from its berth (moved %.2f)" % game.boat.position.distance_to(from))
	game.boat.position = from
	await key(KEY_2)
	check(game.boat_kind == 1, "taking the Puffin back out should work")
	await key(KEY_E)
	# The cooler holds only so many fish.
	game.hold.fill(0)
	game.hold[2] = 24
	check(not game.can_store(), "a full cooler should take no more fish")
	game.hold[2] = 1
	game.hold[13] = 1
	game.ui_tick = 0
	# Fish house: clean a bass, scale it with the knife, cut it on the lines, and sell it for more.
	game.walker.position = game.Harbor.BENCH
	await key(KEY_E)
	check(game.shop == "fishhouse", "E at the bench should open the fish house")
	await key(KEY_1)
	var c = game.cleaning
	check(c.active and c.stage == c.Stage.PICK, "clean a fish should bring up the bench")
	await frames(10)
	await shot("bench_pick")
	var bass: int = c.pick_ids.find(2)
	await click(MOUSE_BUTTON_LEFT, c.pick_rects[bass].get_center())
	check(c.stage == c.Stage.SCALE and c.species == 2 and game.hold[2] == 0, "picking the bass should lay it on the board, scales on")
	var a: Vector2 = screen(c.BOARD + Vector3(-.72, .05, -.12))
	var b: Vector2 = screen(c.BOARD + Vector3(.72, .05, -.12))
	await button(MOUSE_BUTTON_LEFT, true, a)
	for row in 6:
		for i in 12:
			var t := float(i) / 11.0
			await move(a.lerp(b, t if row % 2 == 0 else 1.0 - t) + Vector2(0, (row - 2.5) * 30), MOUSE_BUTTON_MASK_LEFT)
			if row == 2 and i == 6: await shot("bench_scaling")
	await button(MOUSE_BUTTON_LEFT, false, b)
	# A few stragglers may be left: they glow gold, and a quick stroke over each takes them off.
	if c.scales_left > 0:
		await wait(.3)
		check(c.glowing, "the scales still left should glow gold once most are off")
		await shot("bench_stragglers")
		for i in c.scale_spot.size():
			if c.scales_left == 0: break
			if c.scale_on[i] == 0: continue
			var at: Vector2 = screen(c.scale_world[i])
			await button(MOUSE_BUTTON_LEFT, true, at + Vector2(-14, 0))
			await move(at, MOUSE_BUTTON_MASK_LEFT)
			await move(at + Vector2(14, 0), MOUSE_BUTTON_MASK_LEFT)
			await button(MOUSE_BUTTON_LEFT, false, at + Vector2(14, 0))
	check(c.scales_left == 0 and c.cleared > 150, "scraping the whole fish should flick every scale off (%d left of %d)" % [c.scales_left, c.inside_total])
	await wait(1.0)
	check(c.stage == c.Stage.CUT, "once clean, the bench should move on to the cuts")
	await frames(5)
	await shot("bench_lines")
	var cuts: int = 0
	for k in 6:
		if c.stage != c.Stage.CUT: break
		var ends: Array = c.cut_ends(c.current_cut)
		# A sloppy stroke: a little off the line and not quite to the ends.
		await button(MOUSE_BUTTON_LEFT, true, ends[0].lerp(ends[1], .08) + Vector2(9, 0))
		for i in 8: await move(ends[0].lerp(ends[1], .08 + .84 * (i + 1) / 8.0) + Vector2(9 - 3 * i, 0), MOUSE_BUTTON_MASK_LEFT)
		await button(MOUSE_BUTTON_LEFT, false, ends[1])
		cuts += 1
		await frames(6)
		if c.stage == c.Stage.DONE: await shot("bench_portions")
	check(cut_count(c) == c.cuts.size() and cuts == c.cuts.size(), "one sloppy stroke along each dotted line should cut it (%d of %d)" % [cut_count(c), c.cuts.size()])
	await wait(2.0)
	check(game.fillets[2] == 1 and c.stage == c.Stage.PICK, "the portions should go in the cooler")
	await key(KEY_E)
	check(not c.active and game.handling(), "E should leave the bench")
	# The cooler holds the cod whole and the bass filleted; a filleted bass is worth more than a whole one.
	var expected: int = game.Catalog.PRICE[13] + roundi(game.Catalog.PRICE[2] * game.Catalog.FILLET_PRICE)
	game.walker.position = game.Harbor.BENCH
	await key(KEY_E)
	before = game.money
	await key(KEY_2)
	check(game.money - before == expected and expected - game.Catalog.PRICE[13] > game.Catalog.PRICE[2] and game.cooler_load() == 0, "the filleted bass should sell for more than a whole one (got %d, expected %d)" % [game.money - before, expected])
	await key(KEY_E)
	# The octopus lies flat on the board, arms gathered behind it, and cuts like the rest.
	game.hold[16] = 1
	game.walker.position = game.Harbor.BENCH
	game.start_cleaning()
	await frames(3)
	c.lay(16, false)
	game.hold[16] -= 1
	await frames(8)
	var rise: float = c.lift - c.BOARD.y
	check(c.stage == c.Stage.CUT and rise < .35, "the octopus should lie flat on the board, ready to cut (top %.2f above the board)" % rise)
	await shot("bench_octopus")
	for k in 6:
		if c.stage != c.Stage.CUT: break
		var ends: Array = c.cut_ends(c.current_cut)
		await button(MOUSE_BUTTON_LEFT, true, ends[0].lerp(ends[1], .05))
		for i in 8: await move(ends[0].lerp(ends[1], .05 + .9 * (i + 1) / 8.0), MOUSE_BUTTON_MASK_LEFT)
		await button(MOUSE_BUTTON_LEFT, false, ends[1])
		await frames(6)
	check(cut_count(c) == c.cuts.size(), "every dotted line on the octopus should cut (%d of %d)" % [cut_count(c), c.cuts.size()])
	await wait(2.0)
	check(game.fillets[16] == 1, "the octopus portions should go in the cooler")
	await key(KEY_E)
	game.fillets[16] = 0
	# Back aboard: the new boat sails from the town jetty.
	game.walker.position = game.Harbor.dock(3)
	await key(KEY_E)
	check(not game.walking and game.boat_kind == 1, "boarding at the town jetty should put you in your boat")
	game.view_yaw = .4
	game.frame = game.boat.position
	await frames(30)
	await shot("town_puffin")
	game.save_game()
	var saved := ConfigFile.new()
	saved.load("user://journal.cfg")
	var gear: Dictionary = saved.get_value("harbor", "gear", {})
	check(gear.get("boat", 0) == 1 and gear.get("cooler", 0) == 1 and gear.get("baits_owned", [])[2] and gear.get("rod", 0) == 1 and gear.get("rods_owned", [])[1], "the boat, cooler, baits and rod should be saved")
	# Back to the Marigold for the checks that follow.
	game.set_boat(0)
	game.set_cooler(0)
	game.bait = -1

# The outer isles and the camps: the rock and the islet stop a boat, the spring is scenery, Grandad's fire passes the time
# the reef holds reef fish, the walk cycle moves with the feet, and the shop door hangs inside its doorway.
func isles() -> void:
	var places: Dictionary = game.Harbor.ISLES_SURFACE.data.places
	check(not game.Harbor.water(Vector3(-45, 0, 38)) and not game.Harbor.water(Vector3(74, 0, -14)), "Gull Rock and Chapel Isle should be land, not water")
	var spring := Vector3(places.spring[0], 0, places.spring[1])
	check(game.Harbor.water(spring, 1.15), "the boat's place off the chapel spring should be open water")
	check(game.Harbor.islet_near(Vector3(-40, 0, 44)) == 0, "sailing by Gull Rock should name it")
	game.set_ashore(false, game.walker.position)
	game.boat.position = spring
	await frames(5)
	check(not game.e_ready(), "the chapel spring should offer nothing now there's no thirst")
	game.view_yaw = 2.6
	game.frame = game.boat.position
	await frames(30)
	await shot("isle_spring")
	# Pine Key: dock, walk to the fire, sit until nightfall and then until morning.
	game.boat.position = game.Harbor.berth(2)
	await frames(3)
	await key(KEY_E)
	check(game.walking and game.island == 2, "E at Pine Key's pier should put you ashore")
	var fire := Vector3(places.fire[0], 0, places.fire[2])
	var stand := fire + Vector3(.2, 0, 1.25)
	var y: float = game.Harbor.ground(stand, 2)
	check(y > 0, "there should be ground to stand on beside the fire ring")
	game.walker.position = Vector3(stand.x, y, stand.z)
	for i in game.hold.size(): game.hold[i] = 0
	game.day_minutes = 700.0
	await frames(5)
	check(game.e_ready() and game.near_fire(), "E should be ready at Grandad's fire")
	await key(KEY_E)
	check(game.is_night(), "sitting by the fire by day should pass the time to nightfall (%.0f)" % game.day_minutes)
	await wait(2.6)
	await key(KEY_E)
	check(not game.is_night(), "sitting by the fire at night should pass the time to morning (%.0f)" % game.day_minutes)
	game.view_yaw = 0.4
	game.frame = game.walker.position
	await frames(30)
	await shot("isle_fire")
	game.hold[3] = 0
	# The walk cycle follows the ground covered, and the body never rises off the planted foot.
	var from: Vector3 = game.walker.position
	var p0: float = game.walk_phase
	var down := InputEventKey.new()
	down.keycode = KEY_W
	down.physical_keycode = KEY_W
	down.pressed = true
	await send(down)
	await wait(.6)
	var went: float = from.distance_to(game.walker.position)
	check(game.walk_amount > .9 and absf(game.walk_phase - p0) > .01 and went > .5, "walking should move the legs (amount %.2f, phase %.2f to %.2f, walked %.1f m)" % [game.walk_amount, p0, game.walk_phase, went])
	var up := InputEventKey.new()
	up.keycode = KEY_W
	up.physical_keycode = KEY_W
	up.pressed = false
	await send(up)
	var lowest := 0.0
	var highest := -1.0
	for k in 40:
		var d: float = game.gait_drop(k / 40.0, 1.0)
		lowest = minf(lowest, d)
		highest = maxf(highest, d)
	check(lowest < -.01 and lowest > -.2 and highest < .05, "the body should dip onto each step, without bouncing up (%.3f to %.3f)" % [lowest, highest])
	await wait(.6)
	check(game.walk_amount < .05, "standing still should bring the legs back together (%.2f)" % game.walk_amount)
	# Shift runs: faster than walking, and the legs blend into the run.
	var shift := InputEventKey.new()
	shift.keycode = KEY_SHIFT
	shift.physical_keycode = KEY_SHIFT
	shift.pressed = true
	from = game.walker.position
	down.keycode = KEY_S
	down.physical_keycode = KEY_S
	await send(shift)
	await send(down)
	await wait(.8)
	var ran: float = from.distance_to(game.walker.position)
	check(game.run_amount > .9 and ran > went * 1.3, "Shift should run (run %.2f, ran %.1f m against %.1f m walking)" % [game.run_amount, ran, went])
	shift.pressed = false
	up.keycode = KEY_S
	up.physical_keycode = KEY_S
	await send(shift)
	await send(up)
	await wait(.6)
	# Space ashore jumps (it no longer casts) and comes back down to the ground.
	var ground_y: float = game.walker.position.y
	game.active_slot = game.slots.find(game.ROD)
	game.refresh_slots()
	var hop := InputEventKey.new()
	hop.keycode = KEY_SPACE
	hop.physical_keycode = KEY_SPACE
	hop.pressed = true
	Input.parse_input_event(hop)
	await frames(1)
	hop.pressed = false
	Input.parse_input_event(hop)
	check(game.airborne and game.walker.position.y > ground_y + .2 and game.phase == game.Phase.SAIL, "Space ashore should jump, not cast (height %.2f, phase %d)" % [game.walker.position.y - ground_y, game.phase])
	await key(KEY_SPACE)
	await wait(1.0)
	check(not game.airborne and absf(game.walker.position.y - ground_y) < .02, "a jump should land back on the ground (%.2f)" % (game.walker.position.y - ground_y))
	check(game.crouch_drop(.8) < 0 and game.run_bounce(.18, 1.0) > .03, "landing should crouch and running should lift between steps")
	check(game.tackle_door.position.x > game.Harbor.TACKLE.x - .5, "the shop door should hang inside its doorway, clear of the lobby wall")
	# The reef round Gull Rock holds more reef grouper than open water the same distance out.
	var reef := 0
	var open := 0
	for k in 6000:
		if game.Catalog.roll(Vector3(-45, 0, 44), false, -1) == 5: reef += 1
		if game.Catalog.roll(Vector3(-45, 0, -44), false, -1) == 5: open += 1
	check(reef > open * 1.8, "reef fish should bite more at Gull Rock (%d grouper vs %d)" % [reef, open])
	game.set_ashore(false, game.walker.position)

# Touch, as on a phone: the thumbstick walks and sails, a drag on the world looks, a tap casts, a held finger reels,
# the buttons do what the keys do, and the bench and the tackle shop work by finger.
func finger(index: int, down: bool, at: Vector2) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = down
	e.position = at
	await send(e)

func slide(index: int, from: Vector2, to: Vector2, steps := 8) -> void:
	for i in steps:
		var e := InputEventScreenDrag.new()
		e.index = index
		e.position = from.lerp(to, (i + 1.0) / steps)
		e.relative = (to - from) / steps
		await send(e)

func tap_button(id: String) -> bool:
	for b in game.touch.buttons:
		if b[0] == id:
			await finger(0, true, (b[2] as Rect2).get_center())
			await finger(0, false, (b[2] as Rect2).get_center())
			return true
	return false

func touch_controls() -> void:
	var t = game.touch
	game.finish("")
	game.set_ashore(false, game.boat.position)
	game.boat.position = game.Harbor.berth(0) + Vector3(2.0, 0, 3.0)
	game.view_yaw = 0.0
	await frames(4)
	await finger(5, true, Vector2(800, 200))
	await finger(5, false, Vector2(800, 200))
	check(t.shown, "the touch controls should appear once the screen is touched")
	# Thumbstick: hold it up and the boat sails.
	var from: Vector3 = game.boat.position
	var base: Vector2 = Vector2(t.stick_zone().position.x + 130, t.stick_zone().end.y - 110)
	await finger(0, true, base)
	await slide(0, base, base + Vector2(0, -70))
	await wait(1.2)
	check(game.boat.position.distance_to(from) > .6, "the thumbstick should sail the boat (moved %.2f)" % game.boat.position.distance_to(from))
	# A second finger dragging on the world turns the camera while the stick is held.
	var yaw: float = game.view_yaw
	await finger(1, true, Vector2(800, 250))
	await slide(1, Vector2(800, 250), Vector2(950, 250))
	await finger(1, false, Vector2(950, 250))
	await finger(0, false, base + Vector2(0, -70))
	check(absf(game.view_yaw - yaw) > .3 and game.phase == game.Phase.SAIL, "a drag on the world should turn the camera, not cast")
	check(not Input.is_action_pressed("ui_up"), "letting go of the stick should stop the boat")
	# A tap on the water with the rod in hand casts there; a held finger reels.
	game.active_slot = game.slots.find(game.ROD)
	game.refresh_slots()
	await frames(3)
	var water: Vector2 = screen(game.boat.to_global(Vector3(0, 0, 4.0)))
	await finger(0, true, water)
	await finger(0, false, water)
	await frames(2)
	await finger(0, true, water)
	await finger(0, false, water)
	await frames(4)
	check(game.phase in [game.Phase.CAST, game.Phase.WAIT, game.Phase.BITE], "a tap on the water should cast (phase %d)" % game.phase)
	game.target = 0
	game.phase = game.Phase.BITE
	game.timer = 3.0
	await finger(0, true, Vector2(700, 300))
	await wait(.6)
	check(game.phase == game.Phase.REEL and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), "a finger held down on a bite should hook and reel")
	await finger(0, false, Vector2(700, 300))
	game.finish("")
	# The E button names what it does and does it: dock at the home pier.
	game.boat.position = game.Harbor.berth(0)
	await frames(4)
	var e_label := ""
	for b in t.buttons: if b[0] == "e": e_label = b[1]
	check(e_label != "", "by the pier an action button should show (got '%s')" % e_label)
	await tap_button("e")
	await frames(4)
	check(game.walking, "the action button should dock and step ashore")
	await shot("touch_ashore")
	# Ashore with the cooler: the Set down button puts it down.
	if game.cooler_place != game.Stow.CARRIED:
		game.cooler_place = game.Stow.CARRIED
	game.active_slot = game.slots.find(game.COOLER)
	game.refresh_slots()
	await frames(4)
	check(await tap_button("q") and game.cooler_place == game.Stow.GROUND, "the Set down button should put the cooler down")
	# The journal opens with a tap, and the Close button shuts it.
	await finger(0, true, game.hud.journal_rect.get_center())
	await finger(0, false, game.hud.journal_rect.get_center())
	check(game.hud.show_book, "tapping the journal should open it")
	await frames(2)
	check(await tap_button("esc") and not game.hud.show_book, "the Close button should shut the journal")
	# The bench by finger: a drag across the fish scrapes scales off, and Finish leaves.
	game.island = 3
	game.set_ashore(true, game.Harbor.BENCH)
	game.cooler_place = game.Stow.CARRIED
	game.hold[2] = 1
	game.start_cleaning()
	await frames(3)
	var c = game.cleaning
	c.lay(2, false)
	game.hold[2] -= 1
	await frames(8)
	var left: int = c.scales_left
	var box := Rect2(screen(c.scale_world[0]), Vector2.ZERO)
	for w in c.scale_world: box = box.expand(screen(w))
	var a: Vector2 = box.position + box.size * Vector2(.15, .5)
	var z: Vector2 = box.position + box.size * Vector2(.85, .5)
	await finger(0, true, a)
	await slide(0, a, z, 10)
	await finger(0, false, z)
	check(c.scales_left < left - 10, "a finger dragged across the fish should flick scales off (%d of %d left)" % [c.scales_left, left])
	await shot("touch_bench")
	check(await tap_button("e") and not c.active, "the Finish button should leave the bench")
	game.hold[2] = 0
	game.scaled[2] = 0
	game.fillets[2] = 0
	# The tackle shop by finger: tap a rod for its card, buy from the card, close it.
	game.money = 3000
	game.walker.position = game.Harbor.TACKLE
	game.frame = game.walker.position
	await frames(4)
	check(await tap_button("e"), "at the tackle shop the action button should go in")
	await wait(1.6)
	var rod_spot: Vector2 = screen(game.TackleRoom.ORIGIN + game.TackleRoom.SPOTS[6] + game.TackleRoom.ROD_LIE * Vector3(0, 1.2, 0))
	await finger(0, true, rod_spot)
	await finger(0, false, rod_spot)
	check(game.card_item == 6, "tapping a rod in the shop should show its card (card %d)" % game.card_item)
	await frames(2)
	var owned_before: bool = game.rods_owned[2]
	await finger(0, true, game.hud.card_button.get_center())
	await finger(0, false, game.hud.card_button.get_center())
	check(game.rods_owned[2] or owned_before, "tapping Buy on the card should buy the rod")
	await shot("touch_shop")
	check(await tap_button("e") and game.card_item == -1, "the Close button should shut the card")
	game.walker.position = game.TackleRoom.ORIGIN + game.TackleRoom.DOOR + Vector3(0, 0, -.2)
	await frames(3)
	check(await tap_button("e"), "at the shop door the action button should lead out")
	await wait(1.6)
	check(not game.in_tackle, "you should be back on the street")

func cut_count(c) -> int:
	return c.cut_done.count(true)
