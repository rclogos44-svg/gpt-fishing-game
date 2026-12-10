extends SceneTree
# Quick look at one place: renders a few views of the town. Run: xvfb-run godot --path . -s res://tools/playtest/quick.gd -- OUT
var game: Node
var out := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "/tmp/quick"
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/journal.cfg")
	game = load("res://Cove.tscn").instantiate()
	root.add_child(game)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])

func run() -> void:
	await frames(5)
	game.hud.title_open = false
	for view in [["town_sea", Vector3(60, 0, -24), 0.0, 0.0, 1.32], ["town_berth", game.Harbor.berth(3), 0.3, 0.0, 1.0], ["town_wide", Vector3(40, 0, -36), -0.5, -0.2, 1.32]]:
		game.day_minutes = 600.0
		game.boat.position = view[1]
		game.boat.rotation.y = 0.0
		game.view_yaw = view[2]
		game.view_pitch = view[3]
		game.camera_distance = view[4]
		game.frame = game.boat.position
		game.ui_tick = 0
		await frames(40)
		shot(view[0])
	game.island = 3
	game.set_ashore(true, game.Harbor.dock(3))
	for view in [["walk_jetty", Vector3(59, 1.7, -50), 0.0], ["walk_street", Vector3(50, 1.7, -67), 0.4], ["walk_bench", game.Harbor.BENCH, 0.0], ["walk_tackle", Vector3(72, 1.7, -68), -0.3]]:
		game.walker.position = view[1]
		game.walker.position.y = game.Harbor.ground(view[1], 3)
		game.frame = game.walker.position
		game.view_yaw = view[2]
		game.view_pitch = 0.0
		await frames(30)
		shot(view[0])
	print("ground at bench ", game.Harbor.ground(game.Harbor.BENCH, 3), " dock ", game.Harbor.ground(game.Harbor.dock(3), 3))
	game.walker.position = game.Harbor.BENCH
	game.hold[2] = 1
	game.hold[17] = 1
	game.hold[13] = 1
	game.start_cleaning()
	await frames(10)
	shot("clean_pick")
	var c = game.cleaning
	await click(c.pick_rects[0].get_center())
	await frames(10)
	shot("clean_scale0")
	# Scrape back and forth across the fish.
	var a: Vector2 = game.camera.unproject_position(c.BOARD + Vector3(-.75, .05, -.1))
	var b: Vector2 = game.camera.unproject_position(c.BOARD + Vector3(.75, .05, -.1))
	await press(true, a)
	for row in 6:
		for i in 12:
			var t := float(i) / 11.0
			var p: Vector2 = a.lerp(b, t if row % 2 == 0 else 1.0 - t) + Vector2(0, (row - 2.5) * 30)
			await move(p)
			if row == 1 and i == 6: shot("clean_scale1")
	await press(false, b)
	print("scaled ", c.cleared, "/", c.inside_total, " stage ", c.stage)
	await frames(5)
	shot("clean_cut0")
	for k in 6:
		if c.stage != c.Stage.CUT: break
		var ends: Array = c.cut_ends(c.current_cut)
		await press(true, ends[0])
		for i in 10: await move(ends[0].lerp(ends[1], (i + 1) / 10.0))
		if k == 0: shot("clean_cut1")
		await press(false, ends[1])
		await frames(4)
		if c.stage == c.Stage.DONE:
			shot("clean_portions")
			break
	shot("clean_cut_done")
	await frames(120)
	print("fillets ", game.fillets[2], " stage ", c.stage)
	shot("clean_after")
	quit()

func press(down: bool, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	await frames(2)

var last := Vector2.ZERO
func move(to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = to
	e.global_position = to
	e.relative = to - last
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	last = to
	Input.parse_input_event(e)
	await frames(2)

func click(at: Vector2) -> void:
	await press(true, at)
	await press(false, at)
