extends SceneTree
# Side view of the walker at eight points of the walk cycle, for a look at the legs.
# Run: xvfb-run godot --path . -s res://tools/playtest/gait.gd -- OUT
var game: Node

func _initialize() -> void:
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/journal.cfg")
	game = load("res://Cove.tscn").instantiate()
	root.add_child(game)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	await frames(5)
	game.hud.title_open = false
	game.day_minutes = 660.0
	game.island = 3
	game.set_ashore(true, game.Harbor.dock(3))
	game.walker.position = Vector3(60, 1.7, -67)
	game.walker.rotation.y = PI / 2
	await frames(5)
	game.set_physics_process(false)
	game.set_process(false)
	game.hud.hide()
	game.camera.global_position = game.walker.position + Vector3(0, .75, 3.2)
	game.camera.look_at(game.walker.position + Vector3(0, .55, 0))
	for k in 8:
		var p := k / 8.0
		game.gait.set_shader_parameter("walk_phase", p)
		game.gait.set_shader_parameter("walk_amount", 1.0)
		game.walker.get_child(0).position.y = game.gait_drop(p, 1.0)
		await frames(4)
		root.get_texture().get_image().save_png("%s/gait_%d.png" % [out, k])
	quit()
