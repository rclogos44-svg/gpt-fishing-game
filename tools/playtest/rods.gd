extends SceneTree
# Rods and giants, for a look: the rod rack in the tackle shop and a rod's card, then the reel on a giant tuna with a
# rod too light for it (the line snaps) and a giant squid on the brass rod.
# Run: xvfb-run godot --path . -s res://tools/playtest/rods.gd -- OUT
var game: Node
var out := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "/tmp/rods"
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
	game.day_minutes = 660.0
	game.island = 3
	game.set_ashore(true, game.Harbor.dock(3))
	game.money = 5000
	game.walker.position = game.Harbor.TACKLE + Vector3(1.6, 0, .9)
	game.frame = game.walker.position
	await frames(10)
	game.interact()
	await frames(60)
	var rack: Vector2 = game.camera.unproject_position(game.TackleRoom.ORIGIN + game.TackleRoom.SPOTS[5] + game.TackleRoom.ROD_LIE * Vector3(0, 1.1, 0))
	game.mouse_at = rack
	await frames(20)
	shot("rack")
	game.pick_display(rack)
	await frames(20)
	shot("rod_card")
	game.card_pressed()
	await frames(10)
	shot("rod_bought")
	var top: Vector2 = game.camera.unproject_position(game.TackleRoom.ORIGIN + game.TackleRoom.SPOTS[7] + game.TackleRoom.ROD_LIE * Vector3(0, 1.1, 0))
	game.pick_display(top)
	await frames(10)
	shot("rod_locked")
	print("picked ", game.card_item, " rod ", game.rod_kind, " coins ", game.money)
	quit()
