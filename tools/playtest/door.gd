extends SceneTree
# Close looks at the tackle shop door, shut, swinging and open, from the street and from a slant.
# Run: xvfb-run godot --path . -s res://tools/playtest/door.gd -- OUT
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
	game.walker.position = Vector3(60, 1.7, -66)
	await frames(5)
	game.set_physics_process(false)
	game.set_process(false)
	game.hud.hide()
	var mid := Vector3(game.tackle_door.position.x + game.DOOR_MID, 2.8, -73.0)
	var k := 0
	for eye in [Vector3(0, .3, 4.5), Vector3(2.6, .5, 3.2), Vector3(-1.8, .2, 2.4), Vector3(0, 0, 14)]:
		for angle in [0.0, .7, 1.5]:
			game.tackle_door.rotation.y = angle
			game.camera.global_position = mid + eye
			game.camera.look_at(mid + Vector3(0, -.2, -.5))
			await frames(4)
			root.get_texture().get_image().save_png("%s/door_%d.png" % [out, k])
			k += 1
	quit()
