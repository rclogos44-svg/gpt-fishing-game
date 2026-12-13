extends SceneTree
# Free-camera stills of the home island (the world alone, no game), for a quick look at the models.
# Run: xvfb-run godot --path . -s res://tools/playtest/island_views.gd -- OUT [hour] [views...]
const VIEWS := [
	["overview", Vector3(0, 150, 150), Vector3(0, 0, -5)],
	["wharf", Vector3(4, 14, 72), Vector3(4, 2, 34)],
	["wharf_west", Vector3(-38, 7, 52), Vector3(-34, 2, 31)],
	["wharf_east", Vector3(40, 9, 58), Vector3(40, 2, 32)],
	["street", Vector3(-12, 3.4, 47), Vector3(10, 2, 36)],
	["beach", Vector3(-100, 12, 30), Vector3(-70, 1, 5)],
	["woods", Vector3(-6, 10, 10), Vector3(2, 5, -20)],
	["cliffs", Vector3(30, 10, -95), Vector3(10, 4, -55)],
	["cave", Vector3(20, 3, -76), Vector3(14, 2, -58)],
	["point", Vector3(100, 10, 5), Vector3(72, 1, -18)],
	["creek", Vector3(-30, 8, 32), Vector3(-30, 1, 12)],
	["pond", Vector3(6, 17, -22), Vector3(-6, 10.5, -32)],
	["pond_down", Vector3(-6, 14, -40), Vector3(-9, 6, -18)],
	["bridge", Vector3(-4, 7.5, -8.5), Vector3(-9, 5.2, -14)],
	["lane", Vector3(-1, 4, 44), Vector3(-1, 3, 28)],
	["signs", Vector3(-14, 4.5, 45), Vector3(-6, 3, 36)],
	["signs_east", Vector3(26, 4.5, 45), Vector3(34, 3, 36)],
	["jetty_arch", Vector3(-1, 4, 56), Vector3(-1, 3, 44)],
	["post_bridge", Vector3(-1, 7, -9), Vector3(-5, 6, -13)],
	["slip_west", Vector3(44, 4.5, 33), Vector3(48, 0, 44)],
	["slip_side", Vector3(60, 5, 36), Vector3(50, 0, 46)],
	["slip_sea", Vector3(51, 4, 70), Vector3(51, 0, 42)],
	["behind_lane", Vector3(-1, 4.5, 20), Vector3(-1, 2.5, 36)],
	["fish_house", Vector3(-11, 3.6, 46), Vector3(-11, 2.6, 36)],
	["shack_yard", Vector3(-39, 4.5, 39), Vector3(-44, 2, 32)],
	["shack_yard_side", Vector3(-50, 4, 37), Vector3(-44, 2, 32)],
	["boat_doors", Vector3(36, 3.2, 44), Vector3(36, 3, 35)],
]
var world: Node3D
var cam := Camera3D.new()

func _initialize() -> void:
	world = load("res://world.gd").new()
	root.add_child(world)
	root.add_child(cam)
	cam.environment = world.environment
	cam.fov = 50
	cam.far = 1600
	cam.near = .1
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/island"
	DirAccess.make_dir_recursive_absolute(out)
	world.update_light(float(args[1]) * 60.0 if args.size() > 1 else 630.0)
	var only := args.slice(2)
	for view in VIEWS:
		if only.size() > 0 and not only.has(view[0]): continue
		cam.global_position = view[1]
		cam.look_at(view[2])
		await frames(8)
		root.get_texture().get_image().save_png("%s/%s.png" % [out, view[0]])
	quit()
