extends SceneTree
# The giants' fight, for a look: a giant tuna on Grandad's rod (the line snaps), then a giant squid on the brass rod
# at night, mid-fight and during one of its runs. Run: xvfb-run godot --path . -s res://tools/playtest/giants.gd -- OUT
var game: Node
var out := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "/tmp/giants"
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/journal.cfg")
	game = load("res://Cove.tscn").instantiate()
	root.add_child(game)
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])

func hook(kind: int) -> void:
	game.active_slot = game.slots.find(game.ROD)
	game.cast_at = game.boat.to_global(Vector3(0, 0, 4.5))
	game.float_body.position = game.cast_at
	game.float_body.show()
	game.target = kind
	game.phase = game.Phase.BITE
	game.timer = 3.0
	Input.action_press("ui_select")
	await frames(3)
	Input.action_release("ui_select")

func run() -> void:
	await frames(5)
	game.hud.title_open = false
	game.day_minutes = 660.0
	game.boat.position = Vector3(4, 0, 36)
	game.frame = game.boat.position
	await frames(20)
	await hook(20)
	await frames(4)
	shot("tuna_weak_rod")
	print("tuna reel half width ", rad_to_deg(game.reel.half_width), " giant ", game.reel.giant)
	var t0 := Time.get_ticks_msec()
	while game.phase == game.Phase.REEL and Time.get_ticks_msec() - t0 < 20000: await frames(1)
	await frames(6)
	shot("tuna_snapped")
	print("after: phase ", game.phase, " note ", game.note)
	game.rods_owned = [true, true, true, true]
	game.set_rod(3)
	game.day_minutes = 1380.0
	await frames(10)
	await hook(21)
	await frames(6)
	shot("squid_brass")
	print("squid half width ", rad_to_deg(game.reel.half_width))
	game.reel.surging = true
	game.reel.surge_clock = 5.0
	await frames(3)
	shot("squid_running")
	quit()
