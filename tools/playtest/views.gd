extends SceneTree
# Renders the harbor from fixed views (times of day, camera heights, near an island, the cabin) and saves a PNG of each.
# Run through tools/playtest/run.sh. Prints only problems and a one-line summary.

const VIEWS := [
	# name, clock minutes, boat position, view yaw, equipped slot, camera pitch, zoom
	["day", 540.0, Vector3(-20, 0, 30), PI, 1, 0.0, 1.0],
	["dusk", 1044.0, Vector3(-20, 0, 30), PI, 0, 0.0, 1.0],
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
	game.hud.title_open = false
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
	print("views: %d/%d saved to %s" % [saved, VIEWS.size() + 3, out])
	quit()
