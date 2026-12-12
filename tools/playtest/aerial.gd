extends SceneTree
# Free-camera stills of the world, for a look at models from anywhere (the game's own camera is paused).
# Run: xvfb-run godot --path . -s res://tools/playtest/aerial.gd -- OUT [hour]
var game: Node
var out := ""
const VIEWS := [
	["town_from_sea", Vector3(66, 14, -14), Vector3(66, 6, -80)],
	["quay_west_end", Vector3(24, 5, -50), Vector3(36, 0, -66)],
	["quay_east_end", Vector3(108, 5, -50), Vector3(96, 0, -66)],
	["jetty_steps", Vector3(46, 3, -52), Vector3(53, 0.5, -63)],
	["jetty_side", Vector3(40, 2, -44), Vector3(56, 1, -58)],
	["bay_overview", Vector3(10, 75, 60), Vector3(15, 0, -20)],
	["islands_low", Vector3(5, 18, 40), Vector3(5, 0, -10)],
	["lantern_point", Vector3(36, 12, -12), Vector3(25, 3, -32)],
	["pine_key", Vector3(58, 9, 30), Vector3(42, 1, 15)],
	["wharf", Vector3(-30, 10, 10), Vector3(-30, 2, -22)],
	["gull_rock", Vector3(-31, 7, 50), Vector3(-45, 2, 38)],
	["chapel_isle", Vector3(84, 6, 2), Vector3(74, 2, -13)],
	["pine_camp", Vector3(45, 5.5, 23), Vector3(41, 2.2, 16)],
	["town_terraces", Vector3(66, 22, -40), Vector3(66, 10, -115)],
	["night_bay", Vector3(5, 30, 45), Vector3(25, 5, -25)],
]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "/tmp/aerial"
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
	var args := OS.get_cmdline_user_args()
	game.day_minutes = float(args[1]) * 60.0 if args.size() > 1 else 630.0
	await frames(10)
	game.set_process(false)
	game.set_physics_process(false)
	game.hud.hide()
	var only := args.slice(2)
	for view in VIEWS:
		if only.size() > 0 and not only.has(view[0]): continue
		game.camera.far = 1600.0
		game.camera.global_position = view[1]
		game.camera.look_at(view[2])
		await frames(12)
		root.get_texture().get_image().save_png("%s/%s.png" % [out, view[0]])
	quit()
