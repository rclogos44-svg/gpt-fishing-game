extends SceneTree
# Renders walker views around the town from given spots: name, feet, yaw, pitch, distance.
# Run: xvfb-run godot --path . -s res://tools/playtest/look.gd -- OUT
var game: Node
var out := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "/tmp/look"
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/journal.cfg")
	game = load("res://Cove.tscn").instantiate()
	root.add_child(game)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func run() -> void:
	await frames(5)
	game.hud.title_open = false
	game.day_minutes = 660.0
	game.island = 3
	game.set_ashore(true, game.Harbor.dock(3))
	var views := [
		["square_a", Vector3(66, 1.7, -84), 0.0, 0.0, 1.0],
		["square_b", Vector3(62, 1.7, -97), 2.4, -.15, 1.0],
		["square_c", Vector3(70, 1.7, -90), -2.2, 0.1, 1.32],
		["paving", Vector3(64, 1.7, -88), 0.5, 0.35, .8],
		["sign", Vector3(59, 1.7, -66), 0.0, -.25, .8],
		["kerb", Vector3(59, 1.7, -62), 0.0, 0.1, 1.0],
		["steps", Vector3(52.5, 1.7, -64.6), 1.2, 0.0, 1.0],
		["shoulder_e", Vector3(94, 1.7, -66), -1.0, 0.0, 1.32],
		["shoulder_w", Vector3(38, 1.7, -66), 1.0, 0.0, 1.32],
		["wall_cam", Vector3(48, 1.7, -68.8), 3.14, 0.1, 1.32],
	]
	for view in views:
		game.walker.position = view[1]
		game.walker.position.y = game.Harbor.ground(view[1], 3)
		game.frame = game.walker.position
		game.view_yaw = view[2]
		game.view_pitch = view[3]
		game.camera_distance = view[4]
		game.camera_pull = 1.0
		await frames(30)
		root.get_texture().get_image().save_png("%s/%s.png" % [out, view[0]])
	# Into the tackle shop.
	game.walker.position = game.Harbor.TACKLE + Vector3(1.6, 0, .9)
	game.walker.rotation.y = -2.6
	game.frame = game.walker.position
	game.view_yaw = .7
	game.view_pitch = .15
	game.camera_distance = .8
	game.money = 500
	await frames(20)
	Engine.time_scale = 0.08
	game.interact()
	var t0 := Time.get_ticks_msec()
	for k in 8:
		await frames(4)
		shot("door_%d" % k)
		print("door frame ", k, " at ", Time.get_ticks_msec() - t0, " ms, door ", game.tackle_door.rotation.y)
	Engine.time_scale = 1.0
	await frames(40)
	shot("shop_inside")
	print("in shop ", game.in_tackle, " feet ", game.walker.position - game.TackleRoom.ORIGIN)
	var at: Vector2 = game.camera.unproject_position(game.TackleRoom.ORIGIN + game.TackleRoom.SPOTS[2] + Vector3(0, .12, 0))
	game.mouse_at = at
	game.pick_display(at)
	await frames(30)
	shot("shop_card")
	game.card_pressed()
	await frames(20)
	shot("shop_bought")
	print("spinner owned ", game.baits_owned[2], " bait ", game.bait, " coins ", game.money)
	game.card_item = -1
	game.walker.position = game.TackleRoom.ORIGIN + game.TackleRoom.DOOR + Vector3(0, 0, -.3)
	await frames(5)
	game.interact()
	await frames(20)
	shot("leaving")
	await frames(40)
	shot("left")
	print("outside ", not game.in_tackle, " feet ", game.walker.position)
	game.walker.position = game.BUYER + Vector3(0, 0, 1.6)
	game.frame = game.walker.position
	game.interact()
	await frames(20)
	shot("buyer")
	print("shop ", game.shop)
	quit()

func shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
