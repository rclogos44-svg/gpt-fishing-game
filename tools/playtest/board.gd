extends SceneTree
# Lays every catch on the fish house board in turn and saves a picture of each, for a look.
# Run: xvfb-run godot --path . -s res://tools/playtest/board.gd -- OUT [ids...]
var game: Node
var out := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "/tmp/board"
	DirAccess.make_dir_recursive_absolute(out)
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/journal.cfg")
	game = load("res://Cove.tscn").instantiate()
	root.add_child(game)
	run.call_deferred(args.slice(1))

func frames(n: int) -> void:
	for i in n: await process_frame

func run(ids: Array) -> void:
	await frames(5)
	game.hud.title_open = false
	game.day_minutes = 660.0
	game.island = 3
	game.set_ashore(true, game.Harbor.BENCH)
	var c = game.cleaning
	c.begin()
	var list: Array = range(game.Catalog.COUNT) if ids.is_empty() else ids.map(func(v): return int(v))
	for id in list:
		c.lay(id, false)
		await frames(8)
		root.get_texture().get_image().save_png("%s/%02d_%s.png" % [out, id, game.Catalog.KEYS[id]])
		if c.stage == c.Stage.SCALE:
			# Scrape the left half to show both coats.
			for gx in c.MASK_W / 2:
				for gy in c.MASK_H: c.mask.set_pixel(gx, gy, Color.BLACK)
			c.mask_tex.update(c.mask)
			await frames(4)
			root.get_texture().get_image().save_png("%s/%02d_%s_half.png" % [out, id, game.Catalog.KEYS[id]])
	quit()
