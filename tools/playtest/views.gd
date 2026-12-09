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
	# Start as a player does, so the mouse is looking around and no cursor hint shows.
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
	print("controls: %d/%d checks passed, %d/4 control views saved" % [passed, checks, saved])
	quit()

# Ashore: the cooler comes along, goes down when the rod comes out, takes shore catches, and goes back on board.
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
	# Land a fish from the shore: it comes to hand, not onto the skiff.
	var on_deck: int = game.deck.records.size()
	game.target = 2
	game.prize = game.painted(game.FISH[2], true)
	game.add_child(game.prize)
	game.phase = game.Phase.REEL
	game.land_catch()
	check(game.deck.records.size() == on_deck and game.pocket[2] == 1, "a shore catch should not go on the skiff")
	await key(KEY_SPACE)
	await frames(3)
	check(game.phase == game.Phase.SAIL and game.equipped() == 2 and not game.rod.visible, "after landing ashore the fish should be in hand")
	var stored: int = game.hold[2]
	var target: Rect2 = game.deck.cooler_target(game.camera)
	check(target.has_area(), "the cooler on the ground should be on screen")
	await button(MOUSE_BUTTON_LEFT, true)
	var to_cooler: Vector2 = target.get_center() - game.pointer
	for i in 4: await move(to_cooler / 4.0)
	await shot("shore_drag")
	await button(MOUSE_BUTTON_LEFT, false)
	check(game.hold[2] == stored + 1 and game.pocket[2] == 0, "dragging a shore catch into the ground cooler should store it")
	await key(KEY_E)
	check(game.cooler_place == game.Stow.CARRIED and game.equipped() == game.COOLER, "E beside the cooler should pick it up")
	# Leave it on the ground again, then board: it goes back on the skiff.
	await key(KEY_1 + game.slots.find(game.ROD))
	await frames(3)
	game.walker.position = game.Harbor.dock(0)
	await key(KEY_E)
	await frames(5)
	check(not game.walking and game.cooler_place == game.Stow.BOAT and cooler.get_parent() == game.deck and cooler.position == game.deck.COOLER_SPOT, "boarding should bring the cooler back onto the skiff")
	await settle()

# Scripted input for the mouse look and the things that still need a pointer.
var checks := 0
var passed := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if ok: passed += 1
	else: print("FAIL controls: ", what)

func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await frames(3)

func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		await send(e)

func button(index: MouseButton, down: bool, at := Vector2(576, 360)) -> void:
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

func move(by: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = by
	e.screen_relative = by
	e.position = Vector2(576, 360)
	await send(e)

# The game ignores movement for a moment after the pointer locks.
func settle() -> void:
	await create_timer(.3).timeout

func captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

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
	check(not game.hud.title_open and captured(), "Play should start with the mouse looking around")
	# As a browser does: the lock has just taken hold and its first report is a jump.
	game.look_locked = false
	await move(Vector2(300, 300))
	check(game.view_yaw == 0.0, "a jump as the lock takes hold should not turn the view")
	await settle()
	var yaw: float = game.view_yaw
	await move(Vector2(100, 0))
	check(absf(angle_difference(yaw, game.view_yaw) + .6) < .02, "moving the mouse right should turn the view right (turned %.3f)" % angle_difference(yaw, game.view_yaw))
	var pitch: float = game.view_pitch
	await move(Vector2(0, -40))
	check(game.view_pitch > pitch, "moving the mouse up should raise the view")
	await key(KEY_J)
	check(game.hud.show_book and not captured(), "the journal should free the cursor")
	yaw = game.view_yaw
	await move(Vector2(80, 0))
	check(game.view_yaw == yaw, "the view should hold still while the journal is open")
	await key(KEY_J)
	check(not game.hud.show_book and captured(), "closing the journal should go back to looking around")
	await settle()
	await key(KEY_J)
	game.hud.show_book = false
	await frames(3)
	check(captured(), "the journal closing on its own should go back to looking around")
	await key(KEY_M)
	check(game.hud.chart and captured(), "the chart should keep the mouse looking around")
	await key(KEY_M)
	await key(KEY_ESCAPE)
	check(not captured() and game.look_paused, "Esc should free the cursor")
	yaw = game.view_yaw
	await move(Vector2(80, 0))
	check(game.view_yaw == yaw, "a free cursor should not turn the view")
	await frames(40)
	check(game.hud.look_hint, "a free cursor should show the look hint")
	await key(KEY_W)
	check(not captured(), "a key should not take the cursor back after Esc")
	await click()
	check(captured() and game.phase == game.Phase.SAIL, "a click should go back to looking around without casting")
	await settle()
	await frames(40)
	check(not game.hud.look_hint, "the look hint should go away")
	# The first click takes the rod out; the next casts toward where the camera faces.
	game.view_yaw = 0.0
	game.view_pitch = 0.0
	game.active_slot = -1
	game.refresh_slots()
	await frames(20)
	await click()
	check(game.equipped() == game.ROD and game.phase == game.Phase.SAIL and game.rod.visible, "a click with the rod away should take it out without casting")
	await click()
	await frames(2)
	var reach := Vector2(game.cast_at.x - game.boat.position.x, game.cast_at.z - game.boat.position.z)
	check(game.phase in [game.Phase.CAST, game.Phase.WAIT, game.Phase.BITE] and reach.length() <= 8.01 and reach.normalized().dot(Vector2(0, -1)) > .7, "a click should cast ahead of the camera (phase %d, %s)" % [game.phase, reach])
	game.finish("")
	await frames(5)
	# A click picks up a loose fish from the deck, the longest-waiting first, before any cast.
	game.active_slot = game.slots.find(game.ROD)
	game.refresh_slots()
	game.deck.add_fish(0, 30.0, game.boat.position, false)
	game.deck.add_fish(4, 0.0, game.boat.position, false)
	await frames(5)
	await click()
	check(game.pocket[0] == 1 and game.equipped() == 0 and game.deck.records.size() == 1 and game.phase == game.Phase.SAIL, "a click should pick up the fish that has waited longest on the deck")
	await shot("deck_pickup")
	# Drag it into the cooler with the cursor hidden.
	await frames(10)
	var target: Rect2 = game.deck.cooler_target(game.camera)
	check(target.has_area(), "the cooler should be on screen behind the skiff")
	await button(MOUSE_BUTTON_LEFT, true)
	check(game.press_item == 0, "pressing while holding a fish should take hold of it")
	var to_cooler: Vector2 = target.get_center() - game.pointer
	for i in 4: await move(to_cooler / 4.0)
	check(game.dragging and game.hud.over_cooler, "dragging should carry the fish over the cooler")
	await button(MOUSE_BUTTON_LEFT, false)
	check(game.hold[0] == 1 and game.pocket[0] == 0, "letting go over the cooler should store the fish")
	check(captured(), "the mouse should still look around after the drag")
	await click()
	check(game.pocket[4] == 1 and game.deck.records.is_empty(), "the next click should pick up the other fish")
	game.pocket[4] = 0
	game.refresh_slots()
	check(not game.rod.visible, "the rod should be put away while a fish is in hand")
	# A click while holding a fish, without dragging, takes the rod back out.
	game.pocket[1] = 1
	game.refresh_slots()
	game.active_slot = game.slots.find(1)
	game.refresh_slots()
	await frames(10)
	await click()
	await frames(2)
	check(game.equipped() == game.ROD and game.pocket[1] == 1, "a click while holding a fish should take the rod out")
	await key(KEY_2)
	check(game.equipped() != game.ROD and not game.rod.visible, "a number key should put the rod away")
	# Right click eats the bread in hand.
	game.food = 2
	game.hunger = 40.0
	game.refresh_slots()
	game.active_slot = game.slots.find(8)
	game.refresh_slots()
	await click(MOUSE_BUTTON_RIGHT)
	check(game.food == 1, "right click with bread should eat it")
	await frames(200)
	await shore()
	# The cabin keeps its fixed view.
	game.island = 0
	game.set_ashore(true, game.Harbor.HOME)
	game.enter_home(game.Cabin.ENTRY)
	await frames(5)
	yaw = game.view_yaw
	await move(Vector2(120, 30))
	check(game.view_yaw == yaw, "the cabin view should not turn")
	game.leave_home()
	await frames(5)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
