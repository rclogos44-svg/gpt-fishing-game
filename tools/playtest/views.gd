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
	await key(KEY_1 + game.slots.find(game.ROD))
	await frames(3)
	var cooler: Node3D = game.deck.cooler
	var settled: float = game.Harbor.ground(cooler.global_position, 0)
	check(game.cooler_place == game.Stow.GROUND and cooler.get_parent() == game, "taking the rod out ashore should set the cooler down")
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
	await key(KEY_1 + game.slots.find(game.ROD))
	await frames(3)
	game.walker.position = game.Harbor.dock(0)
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
const CONTROL_VIEWS := 7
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
	# A right click with the rod out drinks nothing.
	game.bottles = 2
	game.thirst = 40.0
	await click(MOUSE_BUTTON_RIGHT)
	check(game.bottles == 2, "a right click with the rod in hand should not drink")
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
	# A short right click eats the bread in hand.
	game.food = 2
	game.hunger = 40.0
	game.refresh_slots()
	game.active_slot = game.slots.find(8)
	game.refresh_slots()
	await click(MOUSE_BUTTON_RIGHT)
	check(game.food == 1, "a right click with bread should eat it")
	await frames(200)
	await shore()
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
