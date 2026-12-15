extends SceneTree
# The full playtest: renders fixed views of the home island and scripts the controls, as a player would:
# walking and jumping, the hotbar (cooler, rod, map, backpack), the rig, casting and landing a fish into the cooler,
# the journal, every shop and the shack, cleaning at the bench, selling, buying a boat (and its launch), boarding and
# docking, and touch. Run through tools/playtest/run.sh. Prints only problems and a one-line summary per part.

var game: Node
var out := ""
var saved := 0
var shots := 0
var checks := 0
var passed := 0
var mouse := Vector2(576, 360)
var only: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "/tmp/island-play"
	only = args.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/island.cfg")
	game = load("res://Island.tscn").instantiate()
	root.add_child(game)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func shot(name: String) -> void:
	shots += 1
	if root.get_texture().get_image().save_png("%s/%s.png" % [out, name]) == OK: saved += 1
	else: print("FAIL could not save ", name)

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
	mouse = at
	var e := InputEventMouseButton.new()
	e.button_index = index
	e.pressed = down
	e.position = at
	e.global_position = at
	e.button_mask = (MOUSE_BUTTON_MASK_LEFT if index == MOUSE_BUTTON_LEFT else MOUSE_BUTTON_MASK_RIGHT) if down else 0
	await send(e)

func click(at := Vector2(576, 360)) -> void:
	await button(MOUSE_BUTTON_LEFT, true, at)
	await button(MOUSE_BUTTON_LEFT, false, at)

func screen(at: Vector3) -> Vector2:
	return game.camera.unproject_position(at)

func place(spot: Vector3, facing: float, yaw := 0.0, pitch := -.05) -> void:
	if not game.walking: game.set_walking(true, spot)
	game.walker.position = Vector3(spot.x, game.Map.ground(spot.x, spot.z), spot.z)
	game.walker.rotation.y = facing
	game.view_yaw = yaw
	game.view_pitch = pitch
	game.frame = game.walker.position
	game.update_camera(1.0)
	await frames(4)

func hold_key(action: String, seconds: float) -> void:
	Input.action_press(action)
	await wait(seconds)
	Input.action_release(action)
	await frames(2)

func run() -> void:
	await frames(5)
	await shot("title")
	await key(KEY_ENTER)
	check(game.next_goal()[0] == "Catch your first fish", "guide should start with fishing")
	check(not game.hud.title_open, "Play should close the title")
	for part in ["views", "walking", "hotbar", "fishing", "shops", "shack", "bench", "boat", "touch", "bea", "favorites", "lighthouse", "coolers", "cavern", "waterplay", "catch_slots", "overboard"]:
		if only.size() > 0 and not only.has(part): continue
		await call(part)
	# Let the mixer release active streams before shutting the test tree down.
	for player in game.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
	await frames(5)
	print("play: %d/%d checks passed, %d/%d pictures saved to %s" % [passed, checks, saved, shots, out])
	quit()

# ---------------------------------------------------------------- fixed views
func views() -> void:
	# name, clock minutes, where you stand, facing, camera yaw, pitch, zoom
	var list := [
		["start", 540.0, game.Map.spot("start"), PI, 0.0, -.05, 1.0],
		["wharf_dusk", 1050.0, game.Map.spot("start") + Vector3(-12, 0, 2), PI * .5, -PI * .5, -.1, 1.3],
		["wharf_night", 1350.0, game.Map.spot("start") + Vector3(8, 0, 2), PI, 0.0, -.1, 1.3],
		["jetty", 600.0, game.Map.spot("jetty_board"), 0.0, PI, -.1, 1.3],
		["beach", 600.0, game.Map.spot("beach"), -PI * .5, PI * .5 + .7, -.12, 1.0],
		["lookout", 700.0, game.Map.spot("lookout"), PI * .5, -PI * .5, -.2, 1.2],
		["woods", 620.0, game.Map.spot("bridge_0"), PI, 0.0, -.05, 1.0],
		["slipway", 600.0, game.Map.spot("slip_top"), 0.0, PI, -.15, 1.3],
	]
	for v in list:
		game.day_minutes = v[1]
		game.ui_tick = 0
		await place(v[2], v[3], v[4], v[5])
		game.camera_distance = v[6]
		await frames(30)
		await shot(v[0])
	game.camera_distance = 1.0
	# Afloat: into the sea cave and round the rocky point.
	for v in [["cave", 640.0, "cave_mouth", 0.0], ["point", 660.0, "point", PI * .5]]:
		game.day_minutes = v[1]
		game.ui_tick = 0
		var at: Vector3 = game.Map.spot(v[2])
		game.set_walking(false, game.walker.position)
		game.boat.position = Vector3(at.x, 0, at.z)
		game.boat.rotation.y = v[3]
		game.view_yaw = v[3] - PI * .5
		game.frame = game.boat.position
		await frames(30)
		await shot(v[0])
	game.set_walking(true, game.Map.spot("start"))
	game.boat.position = game.Map.spot("boat_berth")
	game.boat.rotation.y = PI / 2
	game.day_minutes = 600.0

# ---------------------------------------------------------------- walking and jumping
func walking() -> void:
	await place(game.Map.spot("start"), PI, 0.0)
	var from: Vector3 = game.walker.position
	await hold_key("ui_up", 1.0)
	check(game.walker.position.distance_to(from) > .8, "holding forward should walk (moved %.2f)" % game.walker.position.distance_to(from))
	await place(game.Map.spot("start"), PI, 0.0)
	Engine.time_scale = .15
	await key(KEY_SPACE)
	var up: bool = game.airborne
	await frames(3)
	await shot("jump")
	Engine.time_scale = 1.0
	check(up, "Space on foot should jump")
	await wait(1.2)
	check(not game.airborne, "a jump should come back down")
	# Running and jumping together.
	await place(game.Map.spot("start") + Vector3(-6, 0, 0), PI * .5, -PI * .5)
	Input.action_press("ui_left")
	Input.action_press("ui_up")
	await key(KEY_SHIFT)
	check(game.sprint_on, "tapping Shift should turn sprint on and keep it on")
	await wait(.6)
	Engine.time_scale = .2
	await key(KEY_SPACE)
	var running_jump: bool = game.airborne and game.running
	await frames(2)
	await shot("run_jump")
	Engine.time_scale = 1.0
	await key(KEY_SHIFT)
	check(not game.sprint_on, "tapping Shift again should turn sprint off")
	Input.action_release("ui_left")
	Input.action_release("ui_up")
	check(running_jump, "Space while running should jump")
	await wait(1.0)
	# Off the wharf and into the sea is not allowed.
	await place(game.Map.spot("start") + Vector3(0, 0, 4.5), 0.0, PI)
	await hold_key("ui_up", 2.0)
	check(game.walker.position.y > 1.0, "you shouldn't walk off the wharf into the sea")

# ---------------------------------------------------------------- hotbar and panels
func hotbar() -> void:
	await place(game.Map.spot("start"), PI)
	if game.active_slot != game.Slot.ROD: await key(KEY_1)
	check(game.active_slot == game.Slot.ROD and game.rod.visible and not game.carried_cooler.visible, "slot 1 should take the rod out")
	await key(KEY_1)
	check(game.active_slot == game.Slot.NONE and not game.rod.visible, "slot 1 again should put the rod away")
	await frames(10)
	await shot("empty_hands")
	await click(game.hud.slot_rect(0).get_center())
	check(game.active_slot == game.Slot.ROD and game.rod.visible, "clicking the rod slot should take the rod out again")
	await key(KEY_2)
	check(game.hud.panel == "map", "slot 2 should open the map")
	await frames(5)
	await shot("map")
	await key(KEY_2)
	check(game.hud.panel == "", "slot 2 again should close the map")
	await click(game.hud.slot_rect(2).get_center())
	check(game.hud.panel == "backpack", "clicking the bag should open the backpack")
	await frames(5)
	await shot("backpack")
	# The charm slot is there but locked at the start.
	check(game.charm == -1, "no charm at the start")
	await click(find_hit("music").get_center())
	check(game.music.stream_paused, "Music off should pause the shore theme")
	await click(find_hit("music").get_center())
	check(not game.music.stream_paused, "Music on should resume the theme")
	var journal := find_hit("journal")
	check(journal != Rect2(), "the backpack should have a journal button")
	await click(journal.get_center())
	check(game.hud.panel == "journal", "the journal button should open the journal")
	await frames(10)
	await shot("journal")
	await key(KEY_ESCAPE)
	check(game.hud.panel == "", "Esc should close the journal")
	check(not game.carried_cooler.visible, "the cooler is never carried in your hands")

func find_hit(what: String) -> Rect2:
	for hit in game.hud.hits:
		if hit[1] == what: return hit[0]
	return Rect2()

# ---------------------------------------------------------------- fishing
func fishing() -> void:
	game.day_minutes = 600.0
	var end: Vector3 = game.Map.spot("jetty_board") + Vector3(-.4, 0, 3.0)
	await place(end, 0.0, PI, -.12)
	if game.active_slot != game.Slot.ROD: await key(KEY_1)
	var load_before: int = game.cooler_load()
	Engine.time_scale = .2
	await click(screen(end + Vector3(-4.5, -1.8, 2.0)))
	check(game.phase == game.Phase.CAST, "a click on the water should cast")
	await frames(4)
	await shot("casting")
	Engine.time_scale = 1.0
	await wait(1.0)
	check(game.phase == game.Phase.WAIT, "the float should settle")
	await frames(4)
	await shot("float")
	if game.phase == game.Phase.WAIT: game.timer = 0.0
	await frames(4)
	check(game.phase == game.Phase.BITE, "a fish should bite")
	await click()
	check(game.phase == game.Phase.REEL and game.reel.active, "a click on a bite should start the reel")
	var grip_band: float = game.reel.half_width
	await frames(20)
	await shot("reel")
	for i in 3:
		game.reel.progress = 1.0
		game.reel.arc_angle = game.reel.fish_angle
		game.reel.missed = 0.0
		await process_frame
	check(game.phase == game.Phase.LANDED, "a full reel should land the fish")
	await wait(.5)
	check(game.rod.visible, "the rod should stay in hand while the fish is landed")
	await shot("landed")
	check(not game.release_catch and game.land_at.y > 0 and game.land_at.distance_to(game.walker.position) < 1., "fish should land on the jetty")
	await wait(.5)
	await shot("deck")
	await wait(2.0)
	check(game.phase == game.Phase.SAIL, "the landed fish should go into the cooler")
	check(game.rod.visible, "the rod should still be in hand after a catch")
	check(game.cooler_load() == load_before + 1, "the catch should be in the cooler")
	check(game.counts.reduce(func(a, b): return a + b, 0) >= 1, "the catch should be in the journal")
	# A better lure widens the green band.
	game.lures_owned[3] = true
	game.lure = 3
	game.reel.begin(game.target, 0, game.Catalog.FIGHT[game.target], game.grip() / pow(game.target_size, .8))
	check(game.reel.half_width > grip_band, "the lead jig's Grip should widen the band")
	game.reel.active = false
	game.lure = 0
	game.lures_owned[3] = false
	# Fresh water: the pond and the creek give only freshwater fish, and the pond has three of its own.
	var pond: Array = game.Map.pond
	await place(Vector3(pond[0] - pond[2] - 1.4, 0, pond[1]), PI * .5, -PI * .5, -.1)
	await frames(10)
	await shot("pond")
	await click(screen(Vector3(pond[0] - 1.0, pond[3], pond[1] + .5)))
	check(game.phase == game.Phase.CAST and game.Map.waters(game.cast_at) == "pond", "a click on the pond should cast into it")
	await wait(1.3)
	await shot("pond_float")
	game.finish("")
	var pond_kinds := {}
	var creek_kinds := {}
	# Use a reproducible sample large enough to include rare pike.
	seed(22189)
	for i in 2400:
		pond_kinds[game.Catalog.roll("pond", false, i % 4, 0)] = true
		creek_kinds[game.Catalog.roll("creek", false, i % 4, 0)] = true
	check(pond_kinds.keys().all(func(k): return k >= 22) and creek_kinds.keys().all(func(k): return k >= 22), "fresh water should give only freshwater fish")
	check(pond_kinds.has(26) and pond_kinds.has(28) and not creek_kinds.has(26) and not creek_kinds.has(27) and not creek_kinds.has(28), "carp, orfe and pike only in the pond (pond %s, creek %s)" % [pond_kinds.keys(), creek_kinds.keys()])
	# The creek runs out of the pond on the hilltop and only ever downhill to the sea.
	var c: PackedVector2Array = game.Map.creek
	check(Vector2(pond[0], pond[1]).distance_to(c[0]) < float(pond[2]) + .5, "the creek should start at the pond")
	var downhill := true
	# A swimming hole dips below the stream. Check every water section, not the bed.
	var sections: PackedVector3Array = game.Map.sections
	for k in range(1, sections.size()):
		if sections[k].y > sections[k-1].y: downhill = false
	check(sections.size()>60 and sections[-1].y<0. and is_equal_approx(sections[0].y,pond[3]),"water ribbon joins pond to sea")
	check(downhill and game.Map.terrain(c[c.size() - 1].x, c[c.size() - 1].y) < 0, "the creek should run downhill all the way to the sea")
	# The footbridge: walk across it and stay on the deck, above the water.
	var b: Array = game.Map.bridges[0]
	var across := Vector3(b[3], 0, b[4])
	await place(Vector3(b[0], 0, b[2]) - across * 4.6, atan2(across.x, across.z), atan2(across.x, across.z) + PI)
	var lowest := 99.0
	Input.action_press("ui_up")
	for i in 12:
		await wait(.25)
		if Vector2(game.walker.position.x - b[0], game.walker.position.z - b[2]).length() < 1.0: lowest = minf(lowest, game.walker.position.y)
	Input.action_release("ui_up")
	await shot("bridge_cross")
	check(lowest < 90 and lowest > float(b[1]), "walking over the footbridge should keep you on its deck (lowest %.2f)" % lowest)
	# Many more casts, sped up, to see what comes from each water.
	var seen := {}
	for w in ["harbour", "beach", "rocks", "cliffs", "cave", "creek", "deep"]:
		for i in 60: seen[game.Catalog.roll(w, false, 0, 0)] = true
	check(seen.size() >= 6, "the plain spinner should find several kinds round the island (%d)" % seen.size())
	await key(KEY_3)
	await frames(4)
	await shot("backpack_fish")
	await key(KEY_ESCAPE)

# ---------------------------------------------------------------- shops
func enter_shop(name: String) -> bool:
	var door: Vector3 = game.Map.spot(name + "_door")
	await place(door, PI, 0.0)
	if name == "lures": await shot("door_closed")
	var act: Array = game.e_action()
	check(not act.is_empty() and act[1] == "enter:" + name, "E by the %s door should go in (got %s)" % [name, act])
	await key(KEY_E)
	if name == "lures" or name == "shack":
		await wait(.13)
		await shot(name + "_enter")
	await wait(1.3)
	check(game.doorway_fade.modulate.a == 0 and game.world.doors[name].rotation.y == 0, "door should close after entering " + name)
	check(game.inside == name and not game.through_door, "you should be inside the %s" % name)
	return game.inside == name

func leave() -> void:
	var name: String = game.inside
	if name == "shack":
		game.walker.position = game.Cabin.ORIGIN + game.Cabin.ENTRY + Vector3(0, 0, .1)
	else:
		var room: Node3D = game.shops[name]
		game.walker.position = room.origin + room.entry
	await frames(3)
	var act: Array = game.e_action()
	check(not act.is_empty() and act[1] == "leave", "E by the door inside the %s should leave" % name)
	await key(KEY_E)
	await wait(1.3)
	check(game.doorway_fade.modulate.a == 0 and game.world.doors[name].rotation.y == 0, "door should close after leaving " + name)
	check(game.inside == "" and not game.through_door, "you should be back outside the %s" % name)

func click_item(id: String) -> void:
	var room: Node3D = game.shops[game.inside]
	var i: int = room.ids.find(id)
	await click(screen(room.items[i].global_position + Vector3(0, .05, 0)))
	check(game.card_item == id, "clicking %s should open its card (got '%s')" % [id, game.card_item])

func shops() -> void:
	game.money = 400
	if await enter_shop("lures"):
		await frames(20)
		await shot("shop_lures")
		await click_item("lure:1")
		await frames(4)
		await shot("shop_lures_card")
		await click(game.hud.card_button.get_center())
		check(game.lures_owned[1] and game.lure == 1, "buying the feather fly should put it on your line")
		await key(KEY_E)
		check(game.card_item == "", "E should close the card")
		await click_item("colour:1")
		await click(game.hud.card_button.get_center())
		check(game.colours_owned[1] and game.colour == 1, "buying silver paint should paint the lure")
		await key(KEY_E)
		await leave()
	for name in ["pets", "clothes"]:
		if await enter_shop(name):
			await frames(20)
			await shot("shop_" + name)
			var room: Node3D = game.shops[name]
			await click_item(room.ids[0])
			await frames(3)
			await shot("shop_%s_card" % name)
			await key(KEY_E)
			await leave()
	if await enter_shop("boats"):
		await frames(20)
		await shot("shop_boats")
		await leave()
	# The backpack switches lures you own.
	await key(KEY_3)
	await click(find_hit("lure:0").get_center())
	check(game.lure == 0, "clicking the spinner in the backpack should put it on")
	await click(find_hit("lure:1").get_center())
	check(game.lure == 1, "clicking the fly in the backpack should put it on")
	await frames(3)
	await shot("backpack_rig")
	await key(KEY_ESCAPE)

func shack() -> void:
	if await enter_shop("shack"):
		await frames(15)
		await shot("shack")
		game.walker.position = game.Cabin.ORIGIN + Vector3(-.9, .04, .9)
		await frames(3)
		var act: Array = game.e_action()
		check(not act.is_empty() and act[1] == "sleep", "E by the bed should sleep")
		game.card_item = ""
		await build_shack()
		await leave()
		# The grill in the yard by the shack: cook a fish from the cooler into a dish.
		game.hold[3] += 1
		game.hold[11] += 1
		var grill: Vector3 = game.world.grill_spot()
		var front := Vector3(sin(game.world.GRILL_TURN), 0, cos(game.world.GRILL_TURN))
		await place(grill + front * 1.15, game.world.GRILL_TURN + PI, game.world.GRILL_TURN, -.3)
		var act2: Array = game.e_action()
		check(not act2.is_empty() and act2[1] == "stove", "E by the grill outside should cook (got %s)" % [act2])
		await shot("grill")
		game.walker.position = grill + front * .85
		check(not game.stride(-front * .2) and game.stride(front * .2), "you shouldn't walk into the grill, but can walk away")
		await place(grill + front * 1.15, game.world.GRILL_TURN + PI, game.world.GRILL_TURN, -.3)
		await key(KEY_E)
		await frames(4)
		await shot("grill_card")
		var dishes_before: int = game.dishes.size()
		var fish_before: int = game.cooler_load()
		var picked: int = game.cookable()[game.stove_pick]
		if picked == 11: await click(game.hud.card_button2.get_center())
		await click(game.hud.card_button.get_center())
		check(game.grill_fish >= 0, "Cook should light the grill")
		var g = game.grill
		await wait(.55)
		await shot("grill_first")
		var grip: Vector2 = g.screen(g.rest)
		await button(MOUSE_BUTTON_LEFT,true,grip)
		var before_lift: Vector2 = g.times
		var slide := InputEventMouseMotion.new()
		slide.position = grip + Vector2(51,-85)
		slide.button_mask = MOUSE_BUTTON_MASK_LEFT
		await send(slide)
		check(g.held and g.tip.x>g.rest.x and g.tip.z<g.rest.z, "spatula should follow both mouse axes")
		check(g.times == before_lift, "lifted fish should stop cooking")
		await button(MOUSE_BUTTON_LEFT,false,slide.position)
		await wait(.12)
		await shot("grill_flip")
		await wait(g.FLIP_TIME)
		check(g.flips == 1 and g.times.x == before_lift.x and g.times.y > 0, "early flip should retain first side time")
		await wait(g.SIDE_TIME)
		await key(KEY_ENTER)
		check(g.serving == 0 and game.cooler_load() == fish_before, "a single flip cannot serve")
		await key(KEY_SPACE)
		await wait(g.FLIP_TIME)
		check(g.flips == 2 and not g.ready_to_serve(), "two flips alone should not serve uncooked fish")
		await wait(g.SIDE_TIME)
		check(g.ready_to_serve() and g.times == Vector2.ONE*g.SIDE_TIME, "both sides should finish after two flips")
		await key(KEY_SPACE)
		await wait(g.FLIP_TIME)
		check(g.flips == 3 and g.ready_to_serve(), "extra flips should preserve both timers")
		await shot("grill_serve")
		var tap := InputEventScreenTouch.new()
		tap.position = g.screen(g.rest)
		tap.pressed = true
		await send(tap)
		var drag := InputEventScreenDrag.new()
		drag.position = g.screen(g.PLATE)
		drag.relative = drag.position-tap.position
		await send(drag)
		check(g.held and g.over_plate(), "touch should lift the fish onto the plate")
		tap.pressed = false
		tap.position = drag.position
		await send(tap)
		await wait(.57)
		await shot("grill_plate")
		await wait(.45)
		check(game.camera.current and game.grill_fish == -1, "serving should restore the outdoor view")
		game.touch.shown = false
		game.hud.touch_mode = false
		check(game.next_goal()[0] == "Feed Old Tom", "guide should notice the prepared dish")
		check(game.dishes.size() == dishes_before + 1 and game.cooler_load() == fish_before - 1, "Cook it should turn a fish into a dish")
		game.card_item = ""
		game.hud.panel = "backpack"
		await frames(4)
		await shot("backpack_cooked")
		game.hud.panel = ""
		# Old Tom on the jetty: a dish first, then his favour (a red gurnard) for the pearl spoon.
		var tom: Node3D = game.world.folk[game.FOLK[0].who][0]
		await place(tom.position + Vector3(0, 0, -1.4), 0.0, PI, -.12)
		await frames(3)
		act = game.e_action()
		check(not act.is_empty() and act[1] == "folk:0", "E by Old Tom should talk to him (got %s)" % [act])
		await key(KEY_E)
		await frames(4)
		await shot("folk_tom")
		await click(game.hud.card_button.get_center())
		check(game.next_goal()[0] == "Visit Old Tom", "guide should notice a requested fish already in the cooler")
		check(game.favours[0] == 1, "giving Old Tom a dish should start his favour")
		await frames(3)
		await shot("folk_tom_ask")
		var xp_before: int = game.xp
		await click(game.hud.card_button.get_center())
		check(game.favours[0] == 2 and game.lures_owned[4] and game.lure == 4 and game.xp > xp_before, "handing Old Tom a red gurnard should give the pearl spoon and xp")
		game.card_item = ""
		# Pip's favour needs level 5: at a low level she only chats.
		game.xp = 0
		var pip: Node3D = game.world.folk[game.FOLK[4].who][0]
		await place(pip.position + Vector3(1.2, 0, 0), -PI * .5, PI * .5, -.12)
		await frames(3)
		await key(KEY_E)
		await frames(3)
		check(game.card_item == "folk:4" and game.hud.card.button == "", "Pip's favour should wait for level 5")
		game.card_item = ""
		game.xp = game.LEVEL_XP[4]
		check(game.level() == 5, "enough xp should reach level 5")
		game.hud.panel = "backpack"
		await frames(4)
		await shot("backpack_favours")
		game.hud.panel = ""

# Grandad's plans: dig the basement, put fish in the tank, decorate, then the shark tank.
func build_shack() -> void:
	var xp_was: int = game.xp
	game.money = 4000
	game.xp = game.LEVEL_XP[1]
	game.walker.position = game.Cabin.ORIGIN + Vector3(-.2, .04, -.95)
	await frames(3)
	var act: Array = game.e_action()
	check(not act.is_empty() and act[1] == "plans", "E by the easel should open the shack plans (got %s)" % [act])
	await key(KEY_E)
	await frames(4)
	await shot("plans")
	check(game.card_item == "plans" and game.BUILDS[game.build_pick].key == "basement", "the plans should start at the basement")
	await click(game.hud.card_button.get_center())
	check(game.built.has("basement") and game.money == 4000 - game.BUILDS[0].cost, "Build it should dig the basement for its coins")
	game.card_item = ""
	# Down the hatch.
	game.walker.position = game.Cabin.ORIGIN + Vector3(game.Cabin.TRAPDOOR.get_center().x, .04, game.Cabin.TRAPDOOR.get_center().y)
	await frames(3)
	act = game.e_action()
	check(not act.is_empty() and act[1] == "down", "E on the hatch should go down (got %s)" % [act])
	await key(KEY_E)
	await wait(.44)
	check(not game.cabin.floor_insert.visible and game.cabin.decor["basement"].rotation.z > 1., "open hatch should reveal the shaft")
	await shot("hatch_open")
	await wait(.56)
	await shot("ladder_climb")
	await wait(1.23)
	check(game.downstairs and not game.through_door, "you should be in the basement")
	var landed: Vector3 = game.walker.position
	check(game.Cabin.cellar_walkable(landed - game.Cabin.ORIGIN - game.Cabin.CELLAR, 1), "the ladder must lead to clear floor")
	check(game.Cabin.cellar_walkable(Vector3(2.2, 0, -2), 1), "you can walk alongside the starter tank")
	await shot("aquarium_landing")
	await hold_key("ui_right", .4)
	check(game.walker.position.x > landed.x + .6, "keyboard movement should work from the landing")
	var start_z: float = game.walker.position.z
	var tap := InputEventScreenTouch.new()
	tap.position = game.touch.stick_zone().get_center()
	tap.pressed = true
	await send(tap)
	var drag := InputEventScreenDrag.new()
	drag.relative = Vector2(0, -75)
	drag.position = tap.position + drag.relative
	await send(drag)
	await wait(.24)
	tap.pressed = false
	await send(tap)
	check(game.walker.position.z < start_z - .5, "the touch stick should move toward the aquarium")
	game.touch.shown = false
	game.hud.touch_mode = false
	for k in [0, 1, 2, 3, 6, 18]: game.hold[k] += 1
	game.walker.position = game.Cabin.ORIGIN + game.Cabin.CELLAR + Vector3(.3, .04, -1.0)
	await frames(3)
	act = game.e_action()
	check(not act.is_empty() and act[1] == "tank", "E at the tank should open the aquarium (got %s)" % [act])
	check(not game.Cabin.cellar_walkable(Vector3(0, 0, -1.9), 1), "you shouldn't walk into the tank")
	await key(KEY_E)
	await frames(4)
	await shot("tank_card")
	for i in 5:
		if game.hud.card.button != "": await click(game.hud.card_button.get_center())
		await frames(2)
	check(game.tank_fish.size() == 5 and game.hold[18] == 1, "five fish should go in the small tank and the hammerhead should stay out (%s)" % [game.tank_fish])
	await frames(3)
	await shot("tank_full_card")
	game.card_item = ""
	await wait(1.0)
	await shot("basement_small")
	# Up again, build everything else.
	game.walker.position = game.Cabin.ORIGIN + game.Cabin.CELLAR + game.Cabin.LADDER + Vector3(.3, 0, 0)
	await frames(3)
	act = game.e_action()
	check(not act.is_empty() and act[1] == "up", "E by the ladder should climb up (got %s)" % [act])
	await key(KEY_E)
	await wait(2.1)
	check(not game.downstairs and game.inside == "shack", "you should be back up in the shack")
	check(game.Cabin.walkable(game.walker.position - game.Cabin.ORIGIN) and not game.through_door, "return to clear floor upstairs with controls unlocked")
	game.xp = game.LEVEL_XP[4]
	game.walker.position = game.Cabin.ORIGIN + Vector3(-.2, .04, -.95)
	await frames(3)
	await key(KEY_E)
	await frames(3)
	for i in game.BUILDS.size():
		if game.hud.card.button != "": await click(game.hud.card_button.get_center())
		await frames(2)
		await click(game.hud.card_button2.get_center())
		await frames(2)
	check(game.built.size() == game.BUILDS.size(), "every plan should be buildable at level 5 (%s)" % [game.built.keys()])
	game.card_item = ""
	game.walker.position = game.Cabin.ORIGIN + Vector3(.2, .04, .2)
	await frames(6)
	await shot("shack_built")
	check(not game.Cabin.walkable_with(Vector3(1.22, 0, .8), true), "the armchair should be in the way")
	check(game.Cabin.walkable_with(game.Cabin.ENTRY, true), "the doorway should stay clear with the armchair in")
	game.walker.position = game.Cabin.ORIGIN + Vector3(game.Cabin.TRAPDOOR.get_center().x, .04, game.Cabin.TRAPDOOR.get_center().y)
	await frames(2)
	await key(KEY_E)
	await wait(2.1)
	for k in [17, 20, 8, 16, 5, 14, 10]: game.hold[k] += 1
	game.walker.position = game.Cabin.ORIGIN + game.Cabin.CELLAR + Vector3(-1.0, .04, -.3)
	await frames(3)
	await key(KEY_E)
	await frames(3)
	for i in 10:
		if game.hud.card.button != "": await click(game.hud.card_button.get_center())
		await frames(2)
	check(game.tank_fish.has(18) and game.tank_fish.has(17) and game.tank_fish.size() >= 12, "the sharks should fit the shark tank (%s)" % [game.tank_fish])
	game.card_item = ""
	game.hold[11] = maxi(game.hold[11], 1)
	game.walker.position = game.Cabin.ORIGIN + game.Cabin.CELLAR + Vector3(.6, .04, 1.2)
	await wait(1.5)
	await shot("basement_shark_tank")
	game.walker.position = game.Cabin.ORIGIN + game.Cabin.CELLAR + game.Cabin.LADDER
	await frames(2)
	await key(KEY_E)
	await wait(2.1)
	game.xp = xp_was

# ---------------------------------------------------------------- the fish house
func bench() -> void:
	game.hold[0] += 1
	game.hold[3] += 2
	await place(game.Map.spot("bench"), PI)
	var act: Array = game.e_action()
	check(not act.is_empty() and act[1] == "bench", "E at the bench should clean fish")
	await key(KEY_E)
	await frames(10)
	check(game.cleaning.active, "the bench should open")
	await frames(20)
	await shot("bench")
	game.cleaning.board_fish = game.pull_fish(3,0)
	game.cleaning.lay(3, false)
	game.cleaning.stage = game.cleaning.Stage.SCALE
	await frames(10)
	await shot("bench_fish")
	var scales: int = game.cleaning.scales_left
	var spot: Vector2 = screen(game.cleaning.scale_world[scales / 2])
	await click(spot)
	check(game.cleaning.scales_left < scales and game.cleaning.next_tick > 0 and game.cleaning.next_scrape > 0, "scaling should trigger both sound layers")
	game.cleaning.start_cutting()
	var cut: Array = game.cleaning.cut_ends(game.cleaning.current_cut)
	game.cleaning.pointer = cut[0].lerp(cut[1], .45)
	game.cleaning.slice(cut[0])
	game.cleaning.slice(game.cleaning.pointer)
	game.cleaning.dragging = true
	await frames(4)
	await shot("bench_cut")
	game.cleaning.dragging = false
	await key(KEY_E)
	await frames(10)
	check(not game.cleaning.active, "E should finish at the bench")
	await place(game.Map.spot("buyer_front"), PI)
	act = game.e_action()
	check(not act.is_empty() and act[1] == "buyer", "E at the counter should sell")
	await key(KEY_E)
	await frames(4)
	await shot("buyer")
	var before: int = game.money
	await click(game.hud.card_button.get_center())
	check(game.money > before and game.cooler_load() == 0, "Sell all should empty the cooler for coins")

# ---------------------------------------------------------------- boats
func boat() -> void:
	game.money = 1000
	if await enter_shop("boats"):
		await click_item("boat:1")
		await click(game.hud.card_button.get_center())
		check(game.launching, "buying a boat should start the launch")
		await wait(2.0)
		await shot("launch_tow")
		await wait(2.65)
		var cargo: Node3D = game.find_child("LaunchHull",true,false)
		var last := cargo.global_position
		var smooth := true
		for tick in 54:
			await frames(1)
			if tick == 12: await shot("launch_float")
			if cargo.global_position.distance_to(last) > .35 or cargo.global_basis.x.z < .92: smooth = false
			last = cargo.global_position
		check(smooth and cargo.get_parent() == game, "release the hull without jumping or reversing")

		await shot("launch_release")
		var t := 0.0
		while game.launching and t < 20.0:
			await wait(.5)
			t += .5
		check(not game.launching and game.boats_owned[1] and game.boat_kind == 1, "the launch should finish with the new boat")
		check(not game.walking, "you should be aboard your new boat")
		await frames(10)
		await shot("new_boat")
	# Sail a little and come back to the jetty.
	if game.walking:
		await place(game.Map.spot("jetty_board"), 0.0, PI)
		game.boat.position = game.Map.spot("boat_berth")
		await key(KEY_E)
	check(not game.walking, "E at the jetty should board")
	var from: Vector3 = game.boat.position
	await hold_key("ui_up", 1.5)
	check(game.boat.position.distance_to(from) > 1.0, "forward should sail")
	await frames(10)
	await shot("sailing")
	var before: int = game.cooler_load()
	for full in [false,true]:
		if full: game.hold[0] += game.Catalog.COOLER_ROOM - game.cooler_load()
		game.target = 3
		game.target_size = 1.
		game.cast_at = game.boat.to_global(Vector3(0,0,5))
		game.prize = game.world.painted(game.Catalog.MODELS[3],true)
		game.add_child(game.prize)
		game.prize.position = game.boat.to_global(Vector3(0,0,2))
		game.land_catch()
		await wait(1.)
		if full:
			check(game.phase == game.Phase.SAIL and game.cooler_load() == game.Catalog.COOLER_ROOM and game.land_at == game.cast_at, "full cooler releases into water")
		else:
			check(game.phase == game.Phase.LANDED and game.boat.to_local(game.land_at).length() < 1., "fish should land aboard")
			await shot("aboard")
			await wait(1.)
			check(game.cooler_load() == before + 1, "boat catch should be stored once")
	game.hold[0] -= game.Catalog.COOLER_ROOM - before - 1
	game.boat.position = game.Map.spot("boat_berth") + Vector3(0, 0, 2)
	await frames(3)
	await key(KEY_E)
	check(game.walking, "E by the berth should dock")

# ---------------------------------------------------------------- touch
func touch() -> void:
	await place(game.Map.spot("start"), PI)
	# Painted signs name the shops and the ways off the lane.
	var named: Array = game.Map.signs.map(func(t): return t[0])
	for want in ["Your Shack", "Lures & Tackle", "Fish House", "Clothing", "Pet Shop", "Boat Shop", "Woods & Pond", "Sandy Beach", "Rocky Point", "Pond", "Jetty", "Slipway"]:
		check(want in named, "a painted sign should say " + want)
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.position = Vector2(900, 200)
	t.pressed = true
	await send(t)
	t.pressed = false
	await send(t)
	check(game.touch.shown and game.hud.touch_mode, "a touch should show the touch controls")
	await frames(5)
	await shot("touch")
	# The Sprint button toggles running with the stick only part way out.
	var sprint_rect := Rect2()
	for b in game.touch.buttons:
		if b[0] == "sprint": sprint_rect = b[2]
	check(sprint_rect.size.x > 0, "the touch controls should have a Sprint button")
	if sprint_rect.size.x > 0:
		t.position = sprint_rect.get_center()
		t.pressed = true
		await send(t)
		t.pressed = false
		await send(t)
		check(game.sprint_on, "tapping Sprint should turn sprinting on")
		await place(game.Map.spot("start") + Vector3(-6, 0, 0), PI * .5, -PI * .5)
		Input.action_press("ui_left", .6)
		await wait(.8)
		check(game.running and game.run_amount > .5, "with Sprint on, a half-pushed stick should run")
		await shot("touch_sprint")
		Input.action_release("ui_left")
		for b in game.touch.buttons:
			if b[0] == "sprint": t.position = b[2].get_center()
		t.pressed = true
		await send(t)
		t.pressed = false
		await send(t)
		check(not game.sprint_on, "tapping Sprint again should turn it off")
		# With Sprint off, the stick pushed all the way still walks.
		Input.action_press("ui_left", 1.0)
		await wait(.6)
		check(not game.running and game.run_amount < .1, "with Sprint off, a fully pushed stick should walk")
		Input.action_release("ui_left")

func bea() -> void:
	game.xp = game.LEVEL_XP[1]
	game.favours[0] = 2
	game.dishes = [3]
	game.hold[23] = 1
	game.hud.panel = ""
	game.card_item = ""
	var baker: Node3D = game.world.folk[game.FOLK[1].who][0]
	var at := baker.position
	check(game.Map.ground(at.x, at.z) > 0, "Bea must stand on accessible ground")
	await place(Vector3(26, 0, 41), PI)
	for i in 15:
		check(game.stride(Vector3(0, 0, -.2)), "walk from the wharf to Bea")
	game.ui_tick = 0
	await frames(15)
	check(game.favour_marks[1].visible and game.next_goal()[1].contains("Boat Shop"), "show Bea's location and gold marker")
	await shot("bea")
	await key(KEY_E)
	check(game.card_item == "folk:1", "E near Bea should open her card")
	await click(game.hud.card_button.get_center())
	check(game.favours[1] == 1 and game.next_goal()[1].contains("Boat Shop"), "Bea should accept a meal and show the return location")
	await click(game.hud.card_button.get_center())
	check(game.favours[1] == 2 and game.lures_owned[5], "Bea should trade a striped perch for the Glimmer fly")

func favorites() -> void:
	game.card_item = ""
	game.hud.panel = ""
	game.hold.fill(0)
	game.scaled.fill(0)
	game.fillets.fill(0)
	game.favorites.fill(false)
	game.dishes.clear()
	await place(game.Map.spot("buyer_front"), PI)
	for i in 13: game.hold[i] = 1
	game.counts[12] = 1
	game.scaled[12] = 1
	game.fillets[12] = 1
	await key(KEY_B)
	await click(find_hit("more_fish").get_center())
	await click(find_hit("mark:12").get_center())
	check(game.catches[12].star and game.sale_quote().kept == 1, "star just one catch on the second page")
	await key(KEY_J)
	await click(find_hit("fish:12").get_center())
	await click(find_hit("star:12").get_center())
	check(game.favorites[12], "journal protects all catches of a species")
	await shot("favorite_fish")
	await key(KEY_ESCAPE)
	game.favorites[12] = false
	game.load_game()
	check(game.favorites[12], "restore favorite from save")
	game.hold[12] += 1
	await key(KEY_E)
	var before: int = game.money
	var expected := 0
	for i in 12: expected += game.Catalog.PRICE[i]
	check(game.sale_quote().value == expected and game.sale_quote().kept == 4, "quote excludes all forms and new catches of favorites")
	await shot("favorite_sale")
	await click(game.hud.card_button.get_center())
	check(game.money == before + expected and game.cooler_load() == 4, "pay only for unstarred fish")
	await key(KEY_E)
	check(game.hud.card_button.size == Vector2.ZERO, "all-starred cooler has no sale button")
	game.card_pressed()
	check(game.money == before + expected and game.hold[12] == 2 and game.scaled[12] == 1 and game.fillets[12] == 1, "buyer cannot sell favorites")
	await key(KEY_J)
	await click(find_hit("fish:12").get_center())
	await shot("favorite_journal")
	await click(find_hit("star:12").get_center())
	await key(KEY_J)
	check(not game.favorites[12], "unstar from journal")
	await click(game.hud.card_button.get_center())
	check(game.cooler_load() == 0 and game.money > before + expected, "unstarred fish can be sold again")

func lighthouse() -> void:
	game.hud.panel = ""
	game.card_item = ""
	game.favorites.fill(false)
	game.hold.fill(0)
	game.fillets.fill(0)
	game.scaled.fill(0)
	game.dishes.clear()
	game.set_walking(false, game.walker.position)
	game.boat.position = game.Map.LIGHT_BERTH + Vector3(0,0,3)
	game.frame = game.boat.position
	game.view_yaw = 0
	game.view_pitch = .22
	game.toast_time = 0.01
	game.day_minutes = 990
	await wait(.5)
	await shot("lantern_arrival")
	check(not game.Map.water(84,65) and game.Map.water(86.85,76.6,1.15),"tower island solid, berth clear")
	await key(KEY_E)
	check(game.walking and game.near_jetty_board(),"dock on Lantern Isle")
	game.hud.panel = "map"
	await wait(.3)
	await shot("lantern_map")
	game.hud.panel = ""
	game.sprint_on = false
	await hold_key("ui_up", 3.65)
	check(game.walker.position.z < game.Map.LIGHT.z+5.0,"walk from pier onto island")
	check(game.walker.position.distance_to(game.Map.KEEPER)<2.35,"reach Finn on foot without teleporting")
	for q in 2:
		await key(KEY_E)
		check(game.card_item == "keeper","talk to the keeper")
		await wait(.3)
		await shot("finn_%d" % q)
		await click(game.hud.card_button.get_center())
		check(game.supper == q, "accept supper %d" % q)
		game.card_item = "keeper"
		game.card_pressed()
		check(not game.charms_owned[q+1], "no early reward")
		game.card_item = ""
		var first: int = game.SUPPERS[q][0]
		game.hold[first] = 1
		game.cook(first)
		check(game.portions.count(2) == 0,"old fish don't count")
		for k in game.SUPPERS[q]:
			game.target = k
			game.target_size = 1.
			game.cast_at = game.Map.LIGHT_BERTH
			game.prize = game.world.painted(game.Catalog.MODELS[k],true)
			game.add_child(game.prize)
			game.prize.position = game.cast_at
			game.land_catch()
			await wait(2.)
			check(game.packing_for_keeper(k),"requested catch should be ready to grill")
			game.cook(k)
		game.save_game()
		game.portions.fill(0)
		game.load_game()
		check(game.portions.count(2) == 3 and game.supper == q,"packed supper persists")
		await key(KEY_E)
		await wait(.25)
		await click(game.hud.card_button.get_center())
		check(game.charm == q+1 and game.charms_owned[q+1] and game.supper == -1,"earn charm once")
		game.hud.panel = "backpack"
		await wait(.3)
		await shot("charm_%d" % q)
		if q == 0:
			game.hold[0] = 4
			check(game.sale_quote().value == 25,"coin sale bonus")
			game.hold[0] = 0
		else:
			check(game.grip() > game.Catalog.GRIP[game.lure],"knot improves grip")
			await click(find_hit("charm").get_center())
			check(game.charm == -1,"unequip charm")
		game.hud.panel = ""
		await frames(3)
	await place(game.Map.LIGHT_BOARD,PI)
	await key(KEY_E)
	check(not game.walking,"board again after loading on Lantern Isle")

func coolers() -> void:
	game.card_item = ""
	game.hud.panel = ""
	game.hold.fill(0)
	game.scaled.fill(0)
	game.fillets.fill(0)
	game.dishes.clear()
	game.favorites.fill(false)
	game.money = 149
	await place(game.Map.spot("buyer_front"), PI)
	await key(KEY_E)
	await wait(.3)
	check(game.cooler_capacity() == 16 and game.hud.card_button2.has_area(), "offer coolers with an empty starter cooler")
	await click(game.hud.card_button2.get_center())
	await shot("cooler_offer")
	await click(game.hud.card_button.get_center())
	check(game.money == 149 and game.cooler_capacity() == 16, "no purchase without enough coins")
	await click(game.hud.card_button2.get_center())
	game.money = 550
	game.hold[0] = 14
	game.scaled[1] = 1
	game.fillets[2] = 1
	game.favorites[0] = true
	await wait(.3)
	await shot("cooler_counter")
	check(game.cooler_full(), "16 mixed fish fill the starter cooler")
	await click(game.hud.card_button2.get_center())
	await click(game.hud.card_button.get_center())
	check(game.money == 400 and game.cooler_capacity() == 32 and not game.cooler_full(), "tin upgrade opens 16 slots")
	check(game.cooler_load() == 16 and game.sale_quote().kept == 14, "upgrade keeps fish and favorites")
	game.hold[0] += 16
	check(game.cooler_full(), "tin cooler fills at 32")
	await key(KEY_E)
	await wait(.3)
	await click(game.hud.card_button2.get_center())
	await click(game.hud.card_button.get_center())
	check(game.money == 0 and game.cooler_capacity() == 64, "ice chest costs another 400")
	game.set_cooler(0)
	game.load_game()
	check(game.cooler_capacity() == 64 and game.cooler_load() == 32 and game.favorites[0], "restore ice chest, contents and favorites")
	await key(KEY_E)
	await wait(.3)
	check(not game.hud.card_button2.has_area(), "no more upgrades at maximum capacity")
	await key(KEY_E)
	game.hold.fill(1)
	game.hold[0] += game.cooler_capacity() - game.cooler_load()
	game.dishes = [0,1,2,3,4,5,6,7]
	check(game.cooler_full() and game.cooler_load() == 64, "ice chest fills at 64")
	game.hud.cooler_page = 0
	await key(KEY_B)
	check(game.hud.cooler_pages == 6,"64 catches and 8 dishes take six pages")
	for i in 5:
		await click(find_hit("more_fish").get_center())
		check(game.hud.cooler_page == i+1, "reach backpack page %d" % (i+2))
	await shot("cooler_last_page")
	await click(find_hit("more_fish").get_center())
	check(game.hud.cooler_page == 0, "page control wraps to first page")

func cavern() -> void:
	game.hud.panel = ""
	game.card_item = ""
	game.hold.fill(0)
	game.scaled.fill(0)
	game.fillets.fill(0)
	game.day_minutes = 630
	game.toast_time = .01
	game.active_slot = game.Slot.ROD
	game.set_walking(false,game.walker.position)
	var mouth: Vector3 = game.Map.spot("cave_mouth")
	var pool: Vector3 = game.Map.spot("cave_pool")
	var inward := (pool-mouth).normalized()
	var across := inward.cross(Vector3.UP)
	var yaw := atan2(-inward.x,-inward.z)
	game.camera_distance = 1.
	game.view_pitch = -.05
	for boat_id in [1,2,0]:
		game.set_boat(boat_id)
		game.boat.position = mouth-inward*9.
		game.boat.rotation.y = yaw+PI*.5
		game.view_yaw = yaw
		game.frame = game.boat.position
		game.speed = 0
		await wait(.4)
		if boat_id == 1:
			await shot("cave_approach")
			game.day_minutes = 60
			await wait(.4)
			await shot("cave_night")
			check(game.world.cavern_paint.get_shader_parameter("daylight")==game.world.island_paint.get_shader_parameter("daylight"),"cave follows cliff lighting")
			game.day_minutes = 630
		Input.action_press("ui_up")
		var clear := true
		var limit := 290
		while (pool-game.boat.position).dot(inward) > 1.8 and limit > 0:
			await frames(1)
			if game.camera.position.y > 6.0: clear = false
			limit -= 1
		Input.action_release("ui_up")
		await wait(1.)
		check(game.boat.position.distance_to(pool)<3. and clear,"sail boat %d through the mouth with camera below the roof" % boat_id)
		if boat_id == 1: await shot("cave_pool")
	for s in [-1,1]:
		var p: Vector3 = pool + across*8.*s
		check(game.Map.water(p.x,p.z,1.15) and game.Map.castable(p.x,p.z),"both sides of the pool are open")
		p = pool + across*13.*s
		check(not game.Map.water(p.x,p.z,1.15),"boat stays inside cavern walls")
	game.view_pitch = .19
	game.view_yaw += PI*.5
	await wait(.65)
	await shot("cave_turn")
	game.view_yaw += PI*.5
	await wait(.65)
	await shot("cave_exit")
	var aim := pool + across*5.
	check(game.Map.waters(aim) == "cave" and game.Map.surface(aim.x,aim.z) == 0,"cast at sea level below the hill")
	await click(screen(aim))
	check(game.phase == game.Phase.CAST and game.Map.waters(game.cast_at)=="cave","click to cast in the chamber")
	game.finish("")
	var found := {}
	var leaked := false
	for i in 1200:
		found[game.Catalog.roll("cave",false,i%8,3)] = true
		for zone in ["deep","pond","creek","rocks","cliffs","harbour","beach"]:
			if game.Catalog.roll(zone,false,i%8,3) in game.Catalog.CAVE_FISH: leaked = true
	check(not leaked,"cave species stay in cave water")
	for k in game.Catalog.CAVE_FISH:
		check(found.has(k) and game.cleaning.board_mesh(k)!=null and game.hud.portraits[k]!=null,"cave fish %d has a bite, mesh and portrait" % k)
		game.target = k
		game.target_size = 1.
		game.cast_at = aim
		game.prize = game.world.painted(game.Catalog.MODELS[k],true)
		game.add_child(game.prize)
		game.prize.position = aim
		game.land_catch()
		await wait(2.)
		check(game.hold[k]==1,"land new fish %d"%k)
	game.hud.panel="journal"
	game.hud.selected=32
	await wait(.35)
	await shot("cave_journal")
	game.hud.panel=""
	game.save_game()
	game.load_game()
	check(game.boat.position.distance_to(pool)<3. and game.hold[32]==1,"restore cave location and new catches")
	game.boat.rotation.y = yaw-PI*.5
	game.view_yaw = yaw+PI
	await hold_key("ui_up",7.6)
	check((game.boat.position-mouth).dot(inward)<-4., "sail back out to sea")

func waterplay() -> void:
	game.finish("")
	game.day_minutes = 660
	game.hud.panel = ""
	game.card_item = ""
	game.sprint_on = false
	game.camera_distance = .79
	game.active_slot = game.Slot.ROD
	await place(Vector3(-50,0,28),PI)
	check(game.walker.position.y > 0., "lower bridge approach is clear")
	await shot("bridge_clear")
	await place(Vector3(-12,0,-33),PI*.5)
	await hold_key("ui_right",1.1)
	check(game.depth > .08 and game.depth < .75,"pond shallows %.2f" % game.depth)
	await shot("wading")
	await hold_key("ui_right",2.8)
	check(game.swim > .85 and not game.rod.visible and not game.can_jump(),"swimming in pond %.2f" % game.depth)
	await shot("pond_swimming")
	await hold_key("ui_left",4.5)
	check(game.depth == 0 and game.rod.visible,"walk back onto pond bank")
	await place(Vector3(-25,0,11),0)
	await wait(.38)
	check(game.swim>.85,"creek pool has swimming depth %.2f" % game.depth)
	await shot("creek_swimming")
	for i in 11:
		var point := Vector3(-23.,0,9.5).lerp(Vector3(-27.,0,12.),i/10.)
		var y: float = game.Map.ground(point.x,point.z)
		check(y > 0 and game.Map.waters(point)=="creek","continuous swimming hole even below sea level")
	await place(Vector3(-16,0,5),0)
	check(game.depth > .02 and game.depth < .55,"shallow creek supports wading %.2f" % game.depth)
	check(not game.Map.clear_line(Vector3(-5,0,56),Vector3(4,0,56)),"cannot cast across jetty")
	check(not game.Map.clear_line(Vector3(83,0,79),Vector3(85,0,72)),"cannot cast across lighthouse pier")
	check(game.Map.clear_line(Vector3(-1,1.8,56),Vector3(-6,0,56)),"cast off edge")
	await place(Vector3(-1,0,57),0)
	await click(screen(Vector3(-1,1.8,59)))
	check(game.phase == game.Phase.SAIL,"clicking planks must not redirect cast")
	game.set_walking(false,game.walker.position)
	game.boat.position = game.Map.spot("boat_berth")
	await key(KEY_R)
	check(game.on_deck,"leave helm next to dock")
	await key(KEY_E)
	check(game.e_action()[1]=="dock","dock is available after returning to helm")
	for id in 3:
		game.set_boat(id)
		game.boat.position = Vector3(8,0,74)
		game.boat.rotation.y = 0
		game.frame = game.boat.position
		game.view_yaw = 0
		game.speed = .8
		await key(KEY_E)
		check(game.on_deck and not game.angler.visible and game.speed == 0,"leave helm %d" % id)
		await hold_key("ui_right",1.6)
		check(game.deck_pos.x > .3 and game.deck_pos.x < 1.4 and absf(game.boat.position.x-8)<.2,"walk forward, stop inside rail %d" % id)
		await shot("deck%d" % id)
		await hold_key("ui_left",1.4)
		await hold_key("ui_up",.7)
		check(game.deck_pos.y >= .085,"cooler stays clear %d" % id)
		await click(screen(game.boat.position + Vector3(0,0,-4)))
		check(game.phase == game.Phase.CAST and game.rod.get_parent()==game.walker,"cast on deck")
		await wait(.88)
		check(game.phase == game.Phase.WAIT,"deck cast reaches water")
		if id==0: await shot("splash")
		game.finish("")
		await key(KEY_E)
		check(not game.on_deck and game.angler.visible and game.rod.get_parent()==game.boat,"return to helm")
		await hold_key("ui_up",.65)
		check(game.boat.position.z < 73.5,"drive again")
		if id==2: await shot("boat_wake")

func catch_slots() -> void:
	game.finish("")
	game.hud.panel = ""
	game.card_item = ""
	game.day_minutes = 600
	game.hold.fill(0)
	game.scaled.fill(0)
	game.fillets.fill(0)
	game.favorites.fill(false)
	game.catches.clear()
	await place(game.Map.spot("jetty_board"),0)
	for kg in [.42,2.47]:
		game.add_catch({"id":3,"kg":kg,"star":false},0)
	game.save_game()
	game.load_game()
	check(game.catches.size()==2 and is_equal_approx(game.catches[1].kg,2.47),"individual weights restored")
	game.hud.cooler_page = 0
	await key(KEY_B)
	await shot("two_fish")
	await click(find_hit("hold:0").get_center())
	check(game.carrying(),"select fish from bag")
	if not game.carrying(): return
	var small: float=game.hand_model.scale.x
	await key(KEY_B)
	await click(find_hit("hold:1").get_center())
	check(game.hand_model.scale.x > small and game.cooler_load()==2,"larger fish in hand with reserved slot")
	await wait(.6)
	await shot("held_fish")
	await key(KEY_1)
	check(not game.carrying() and game.rod.visible,"put fish away")
	game.star_catch(1)
	check(game.sale_quote().kept == 1 and game.sale_quote().count == 1,"protect only one duplicate")
	game.built["basement"] = true
	game.tank_fish.clear()
	game.tank_weights.clear()
	for i in 2: game.put_in_tank(game.tank_ready()[0])
	game.save_game()
	game.load_game()
	check(game.cabin.swimmers.size()==2 and game.cabin.swimmers[1].scale.x>game.cabin.swimmers[0].scale.x,"weight changes aquarium size after reload")
	check(game.Catalog.preferred_lure(27)=="Pearl spoon","journal uses lure affinity")
	game.add_catch({"id":3,"kg":1.4,"star":true},0)
	var fish: Dictionary = game.pull_fish(3,0)
	game.add_catch(fish,1)
	game.save_game()
	game.load_game()
	check(game.catches[0].form==1 and game.catches[0].star and is_equal_approx(game.catches[0].kg,1.4),"cleaning preserves catch identity")

func overboard() -> void:
	game.finish("")
	game.card_item = ""
	game.hud.panel = ""
	game.active_slot = game.Slot.ROD
	game.view_yaw = 0
	game.view_pitch = -.1
	game.day_minutes = 630
	game.camera_distance = .85
	game.touch.shown = false
	game.hud.touch_mode = false
	for id in 3:
		game.set_boat(id)
		game.boat.position = Vector3(8,0,74)
		game.boat.rotation.y = 0
		game.frame = game.boat.position
		game.set_walking(false,game.walker.position)
		await key(KEY_E)
		await wait(.3)
		check(game.touch.layout().any(func(b):return b[1]=="Jump off"),"touch jump is available")
		if id==0: await shot("jump_prompt")
		if id==1:
			game.touch.send_key("space")
			await frames(3)
		else: await key(KEY_SPACE)
		await wait(.19)
		check(game.airborne and game.phase==game.Phase.SAIL and not game.rod.visible,"jump clears rail %d" % id)
		if id==0: await shot("jump_rail")
		await key(KEY_E)
		await wait(.41)
		if id==0: await shot("jump_splash")
		await wait(.4)
		check(game.sea_swim and game.swim>.9 and not game.airborne and game.e_action()[1]=="climb","water entry beside boat %d" % id)
		if id==0:
			await shot("jump_swim")
			game.save_game()
			game.load_game()
			await wait(.3)
			check(game.sea_swim and game.close_to_hull(),"restore swimmer with boat")
		await hold_key("ui_down",1.35)
		check(game.e_action().is_empty(),"cannot climb from far away")
		await hold_key("ui_up",3.)
		check(game.hull_distance(game.walker.position)>=1.14 and game.close_to_hull(),"hull blocks swimming %d" % id)
		await key(KEY_SPACE if id==1 else KEY_E)
		await wait(.24)
		if id==0: await shot("jump_back")
		await wait(.8)
		check(game.on_deck and not game.walking and not game.sea_swim and game.rod.get_parent()==game.walker,"back on deck %d" % id)
		await key(KEY_E)
		await hold_key("ui_right",.45)
		check(game.boat.position.x>8.2 and game.angler.visible,"drive after climbing back")
	for lighthouse in [false,true]:
		var dock: Vector3 = game.Map.LIGHT_BOARD if lighthouse else game.Map.spot("jetty_board")
		game.boat.position = game.Map.LIGHT_BERTH if lighthouse else game.Map.spot("boat_berth")
		game.boat.rotation.y = -PI/2 if lighthouse else PI/2
		await place(dock,PI/2)
		await key(KEY_SPACE)
		await wait(1.)
		check(game.on_deck,"jump from jetty to deck")
		Input.action_press("ui_left")
		await key(KEY_SPACE)
		Input.action_release("ui_left")
		await wait(1.)
		check(game.walking and not game.sea_swim and game.near_jetty_board(),"jump back to pier")
	game.boat.position = game.Map.spot("cave_pool")
	game.frame = game.boat.position
	game.set_walking(false,game.walker.position)
	await key(KEY_E)
	await key(KEY_SPACE)
	await wait(1.)
	check(game.sea_swim and game.camera.position.y<6,"swim inside cave")
	await key(KEY_E)
	await wait(1.)
	check(game.on_deck,"return from cave swim")
	game.set_walking(false,game.walker.position)
	game.boat.position = Vector3(8,0,74)
	game.boat.rotation.y = .8
	await key(KEY_E)
	await key(KEY_SPACE)
	await wait(1.)
	check(game.sea_swim and game.close_to_hull(),"rotated boat leaves swimmer in boarding range")
	await key(KEY_M)
	await shot("jump_map")
	await key(KEY_M)
	await key(KEY_E)
	await wait(1.)
	check(game.on_deck,"board rotated boat")
