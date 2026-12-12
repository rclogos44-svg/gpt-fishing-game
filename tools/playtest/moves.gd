extends SceneTree
# Side views of the walker: the walk, the run and a jump, for a look at the poses.
# Run: xvfb-run godot --path . -s res://tools/playtest/moves.gd -- OUT
var game: Node

func _initialize() -> void:
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/journal.cfg")
	game = load("res://Cove.tscn").instantiate()
	root.add_child(game)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func pose(phase: float, walk: float, run: float, air: float, crouch: float, free: float) -> void:
	for k in ["walk_phase", "walk_amount", "run_amount", "jump_air", "crouch", "arms_free"]:
		game.gait.set_shader_parameter(k, {"walk_phase": phase, "walk_amount": walk, "run_amount": run, "jump_air": air, "crouch": crouch, "arms_free": free}[k])
	game.walker.get_child(0).position.y = (game.gait_drop(phase, walk, run) + game.run_bounce(phase, walk * run)) * (1.0 - air) + game.crouch_drop(crouch)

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
	game.active_slot = -1
	game.cooler_place = game.Stow.GROUND
	await frames(5)
	game.set_physics_process(false)
	game.set_process(false)
	game.hud.hide()
	game.rod.hide()
	game.line_mesh.hide()
	game.camera.global_position = game.walker.position + Vector3(0, .75, 3.2)
	game.camera.look_at(game.walker.position + Vector3(0, .55, 0))
	var n := 0
	for k in 6:
		pose(k / 6.0, 1, 0, 0, 0, 1)
		await frames(3)
		root.get_texture().get_image().save_png("%s/m_%02d.png" % [out, n]); n += 1
	for k in 6:
		pose(k / 6.0, 1, 1, 0, 0, 1)
		await frames(3)
		root.get_texture().get_image().save_png("%s/m_%02d.png" % [out, n]); n += 1
	for v in [[0, 0, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1], [0, 0, 0, 0]]:
		pose(0, 0, 0, v[2], v[3], 1)
		if v == [0, 0, 0, 0] and n > 12: pose(.3, 1, 0, 0, 0, 0)
		await frames(3)
		root.get_texture().get_image().save_png("%s/m_%02d.png" % [out, n]); n += 1
	quit()
