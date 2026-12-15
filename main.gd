extends Node3D
# Bellwater Cove: a calm fishing game on a home island. Walk the wharf, sail round the island, fish with your rig
# (lure, colour and charm), and fill the fish journal. Caught fish go straight into the cooler you carry; sell them at
# the fish house, whole or scaled and filleted at the bench. Shops on the wharf: lures, boats, pets and clothing.

const Map = preload("res://island_map.gd")
const Catalog = preload("res://fish_catalog.gd")
const World = preload("res://world.gd")
const HUD = preload("res://hud.gd")
const ShopRoom = preload("res://shop_room.gd")
const Cabin = preload("res://cabin.gd")
const Cleaning = preload("res://cleaning.gd")
const BOAT_MODELS = [preload("res://assets/marigold_skiff.glb"), preload("res://assets/puffin.glb"), preload("res://assets/kittiwake.glb")]
const BOATS = ["Marigold", "Puffin", "Kittiwake"]
const BOAT_PRICE = [0, 320, 850]
const BOAT_SPEED = [1.0, 1.3, 1.65]
const BOAT_NOTES = ["Grandad's old skiff. Slow and steady.", "A little motor launch, 30% faster.", "A fast wheelhouse boat, 65% faster."]
const SPLASH = preload("res://assets/audio/splash.wav")
const NIBBLE = preload("res://assets/audio/bite.wav")
const CLICK = preload("res://assets/audio/reel.wav")
const CHIME = preload("res://assets/audio/land.wav")
const SAVE_PATH := "user://island.cfg"
const OUTDOOR_FAR := 1600.0
const INDOOR_FAR := 185.0
# The hotbar: the cooler, the rod and the map are slots; the backpack is a button at the end.
# Hotbar: rod, map, backpack. With the rod put away your hands are empty (Slot.NONE).
enum Slot { NONE, ROD, MAP, BACKPACK }
enum Phase { SAIL, CAST, WAIT, BITE, REEL, LANDED }

# Walking: the walk cycle follows the ground covered (see paint.gdshader), Shift or the touch Sprint button toggles running, Space jumps.
const GAIT_CYCLE := 1.05
const RUN_CYCLE := 1.9
const WALK_SPEED := 2.2
const RUN_SPEED := 5.8  # Rece asked for a faster sprint (was 3.9)
const STEP_UP := .65
const JUMP_SPEED := 4.3
const GRAVITY := 15.0
# The camera, close behind you on foot and a little farther back in a boat.
const WALK_VIEW := Vector3(0, 3.3, 4.7)
const WALK_AIM := Vector3(0, 1.0, -2.6)
const BOAT_VIEW := Vector3(0, 4.6, 7.8)
const BOAT_AIM := Vector3(0, 1.3, -3.4)
const CAST_REACH := 9.5

var world := World.new()
var hud := HUD.new()
var reel := preload("res://circle_reel.gd").new()
var touch := preload("res://touch.gd").new()
var cleaning := Cleaning.new()
var cabin := Cabin.new()
var shops := {}
var camera := Camera3D.new()
var audio := AudioStreamPlayer.new()
var boat := Node3D.new()
var hull: Node3D
var angler := Node3D.new()
var walker := Node3D.new()
var gait := ShaderMaterial.new()
var seated_paint: ShaderMaterial
var rod: MeshInstance3D
var spool := Node3D.new()
var music := AudioStreamPlayer.new()
var music_on := true
var release_catch := false
var land_at := Vector3.ZERO
var line_mesh: MeshInstance3D
var float_body := Node3D.new()
var carried_cooler: Node3D
const COOLERS := [
	{"title": "Starter cooler", "room": Catalog.COOLER_ROOM, "price": 0, "model": preload("res://assets/cooler.glb")},
	{"title": "Tin cooler", "room": 32, "price": 150, "model": preload("res://assets/cooler_tin.glb")},
	{"title": "Ice chest", "room": 64, "price": 400, "model": preload("res://assets/cooler_ice.glb")},
]
var cooler_tier := 0
var boat_cooler: Node3D
var prize: Node3D
var mat_cache: Dictionary

# Where you are and what you're doing.
var phase := Phase.SAIL
var walking := true
var on_deck := false
var sea_swim := false
enum Transfer { NONE, OVERBOARD, ABOARD, ASHORE }
var transfer := Transfer.NONE
var transfer_start := Vector3.ZERO
var transfer_end := Vector3.ZERO
var transfer_time := 0.
var transfer_duration := 0.
var view_blend := 0.
var deck_pos := Vector2.ZERO
var swim := 0.
var depth := 0.
var stroke := 0.
var water_motion := preload("res://water_motion.gd").new()
var heel := 0.
var pitch := 0.
var stern_speed := 0.
var inside := ""
var through_door := false
var doorway_fade := ColorRect.new()
var launching := false
var active_slot := Slot.ROD
var frame := Vector3.ZERO
var view_yaw := 0.0
var view_pitch := -.05
var camera_distance := 1.0
var camera_pull := 1.0
var camera_probe := SphereShape3D.new()
var look_pending := false
var look_distance := 0.0
var mouse_at := Vector2.ZERO
var speed := 0.0
var clock := 0.0
var timer := 0.0
var note := ""
var taps := false
var aimed := false
var aim_point := Vector3.ZERO
var tip := Vector3.ZERO
var cast_from := Vector3.ZERO
var cast_at := Vector3.ZERO
var target := 0
var target_size := 1.0
var tension := 0.0
var next_tick := 0.0
var land_time := 0.0
var land_from := Vector3.ZERO
var sleep_time := 0.0
var bedside := Vector3.ZERO
var card_item := ""
var card_shop := ""
var ui_tick := 0.0
var autosave := 0.0
var toast_time := 0.0

# The walk and the jump.
var strolling := false
var running := false
# Sprint, toggled by Shift or the touch Sprint button: stays on until tapped again.
var sprint_on := false
var run_amount := 0.0
var jump_h := 0.0
var jump_v := 0.0
var airborne := false
var ground_y := 0.0
var land_crouch := 0.0
var air_pose := 0.0
var arms_free := 0.0
var walk_phase := 0.0
var walk_amount := 0.0
var last_feet := Vector2.ZERO
var step_lift := 0.0
var turn_from := 0.0

# What you have: coins, the catch in your cooler (whole, scaled and filleted, by kind), the journal, gear and boats.
var money := 20
var day_minutes := 540.0
var hold: Array = []
var catches: Array = []
var tank_weights: Array = []
var in_hand: Dictionary = {}
var hand_model: Node3D
var favorites: Array[bool] = []
var scaled: Array = []
var fillets: Array = []
var counts: Array = []
var biggest: Array = []
var biggest_lure: Array = []
var lures_owned := [true, false, false, false, false, false, false, false]
var colours_owned := [true, false, false, false]
var lure := 0
var colour := 0
var charm := -1
var charms_owned := [false, false, false]
# Each supper needs fresh catches after accepting it. Completed portions are
# packed separately so they cannot be given to another villager by mistake.
const SUPPERS := [[2, 25, 12], [6, 28, 17]]
const GROUNDS := [["Harbour at night", "Creek or pond", "Harbour or rocks"], ["Sea cave at night", "Hilltop pond", "Open water"]]
var supper := -1
var portions := [0, 0, 0] # 0 wanted, 1 landed, 2 cooked and packed
var keeper_mark: Label3D
# Cooking, levels and favours: dishes you've cooked (fish indices), experience, and how far each islander's favour has got.
var dishes: Array = []
var xp := 0
var favours := [0, 0, 0, 0, 0]
var stove_pick := 0
var grill_fish := -1
var grill := preload("res://grill.gd").new()
var favour_marks: Array = []
const DISH_ROOM := 8
# The XP each level needs, from level 1. XP comes from what fills the game, not from repeating the same catch.
const LEVEL_XP := [0, 100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200]
const XP_NEW_FISH := 40
const XP_RECORD := 10
const XP_FAVOUR := 60
const XP_DISH := 5
const XP_BUILD := 30
const XP_TANK := 15
# Building up the shack from grandad's plans (the easel by the back wall): coins, and some need a level.
const BUILDS := [
	{"key": "basement", "name": "Basement aquarium", "cost": 250, "level": 2, "note": "Dig a stone basement with a fish tank for 6 fish."},
	{"key": "plants", "name": "Potted plants", "cost": 60, "level": 1, "note": "A fern, geraniums on the sill and ivy."},
	{"key": "bunting", "name": "Bunting and lights", "cost": 90, "level": 1, "note": "Painted flags and warm lights on the beams."},
	{"key": "chart", "name": "Sea chart", "cost": 120, "level": 2, "note": "A framed chart and a ship in a bottle."},
	{"key": "armchair", "name": "Armchair", "cost": 180, "level": 3, "note": "A deep old chair, a footstool and some tea."},
	{"key": "tank_big", "name": "Bigger tank", "cost": 600, "level": 3, "needs": "basement", "note": "A long tank: 14 fish, and bigger ones fit."},
	{"key": "tank_huge", "name": "Shark tank", "cost": 1500, "level": 5, "needs": "tank_big", "note": "A huge wall of glass: 30 fish, sharks and all."},
]
var built := {}
var tank_fish: Array = []
var build_pick := 0
var tank_pick := 0
var downstairs := false
# The islanders who ask favours: who they are in the world's folk list, the level their favour needs, the fish they
# want once you've fed them, and what they give for it (the better lures, and at level 5 a charm).
const FOLK := [
	{"who": 1, "name": "Old Tom", "level": 1, "wants": 11, "gift": "lure:4",
		"hello": "Been fishing this jetty sixty years.", "hungry": "I'd not say no to something hot from a pan.",
		"ask": "Bring me a red gurnard, would you? They walk the sand off the beach.", "after": "That pearl spoon was my best. Look after it."},
	{"who": 5, "name": "Bea the baker", "location": "Between Pet Shop and Boat Shop", "level": 2, "wants": 23, "gift": "lure:5",
		"hello": "Bread's still warm, love.", "hungry": "I bake all day and never cook fish. Have you got some?",
		"ask": "I'd love a striped perch from the pond or the creek.", "after": "The glimmer fly shines best after dark."},
	{"who": 2, "name": "Mrs Marlow", "level": 3, "wants": 2, "gift": "lure:6",
		"hello": "Lovely evening for a walk along the wharf.", "hungry": "My husband used to cook me fish on Fridays.",
		"ask": "Could you catch me a lantern bass? They come in close at night.", "after": "That copper jig goes down where the big ones sulk."},
	{"who": 3, "name": "Mr Penrose", "level": 4, "wants": 12, "gift": "lure:7",
		"hello": "Good day. Fine boats in the harbour today.", "hungry": "A gentleman never refuses a good supper.",
		"ask": "Find me a john dory. They hunt round the harbour and the rocks.", "after": "The brass diver reaches the sharks. Mind your fingers."},
	{"who": 4, "name": "Pip", "level": 5, "wants": 27, "gift": "charm:0",
		"hello": "I'm looking for crabs!", "hungry": "I'm starving. Is that fish?",
		"ask": "Can you catch me a golden orfe? It's the gold one in the pond.", "after": "The clover's lucky. I found it by the creek."},
]
var boats_owned := [true, false, false]
var boat_kind := 0
var logbook := ConfigFile.new()

# What's on show in each shop: room, where you come in, the walls, and the things you can click.
var SHOPS := {}

func shop_defs() -> void:
	var rod_lie := Basis(Vector3(0, -.92, 0), Vector3(.92, 0, 0), Vector3(0, 0, .92))
	SHOPS["lures"] = {
		"room": preload("res://assets/tackle_room.glb"), "entry": Vector3(2.35, 0, 1.45), "door": Vector3(2.35, 0, 2.0),
		"bounds": Rect2(-2.95, -1.95, 5.95, 3.95),
		"walls": [Rect2(1.05, -2.4, 2.2, 1.75), Rect2(-2.45, -.5, 2.7, 1.1), Rect2(-3.2, .7, 1.75, 1.3)],
		"items": [
			{"id": "lure:0", "scene": preload("res://assets/lure_spinner.glb"), "at": Vector3(-2.05, .712, .05), "scale": 1.3, "spin": true},
			{"id": "lure:1", "scene": preload("res://assets/lure_fly.glb"), "at": Vector3(-1.4, .712, .05), "scale": 1.3, "spin": true},
			{"id": "lure:2", "scene": preload("res://assets/lure_crab.glb"), "at": Vector3(-.78, .712, .05), "scale": 1.3, "spin": true},
			{"id": "lure:3", "scene": preload("res://assets/lure_jig.glb"), "at": Vector3(-.15, .712, .05), "scale": 1.3, "spin": true},
			{"id": "colour:1", "scene": preload("res://assets/colour_silver.glb"), "at": Vector3(-2.75, .12, 1.3), "scale": 1.5},
			{"id": "colour:2", "scene": preload("res://assets/colour_red.glb"), "at": Vector3(-2.3, .12, 1.4), "scale": 1.5},
			{"id": "colour:3", "scene": preload("res://assets/colour_glow.glb"), "at": Vector3(-1.85, .12, 1.3), "scale": 1.5},
		],
		"decor": [[preload("res://assets/cooler_tin.glb"), Vector3(-2.9, 0, -1.4), .8, .4]],
		"keeper": preload("res://assets/folk_gentleman.glb"), "keeper_at": Vector3(2.1, 0, -1.75),
		"greeting": "Lures and paints. Hand-tied ones come later.",
	}
	var boat_items := []
	for k in 3:
		boat_items.append({"id": "boat:%d" % k, "scene": BOAT_MODELS[k], "at": Vector3(-3.6 + 3.6 * k, .62, -.3), "scale": .58, "turn": PI / 2, "lift": .12})
	SHOPS["boats"] = {
		"room": preload("res://assets/boat_room.glb"), "entry": Vector3(4.9, 0, 2.2), "door": Vector3(4.9, 0, 2.75),
		"bounds": Rect2(-5.9, -3.1, 11.8, 6.0),
		"walls": [Rect2(-4.4, -1.8, 1.6, 2.9), Rect2(-.8, -1.8, 1.6, 2.9), Rect2(2.8, -1.8, 1.6, 2.9), Rect2(3.5, -2.9, 2.6, 1.4), Rect2(-6.0, -.1, 1.0, 2.0)],
		"items": boat_items,
		"keeper": preload("res://assets/folk_fisherman.glb"), "keeper_at": Vector3(4.6, 0, -2.75),
		"camera_size": 9.6, "camera_offset": Vector3(3.2, 6.6, 9.6), "camera_aim": Vector3(0, .8, 0),
		"lights": [[Vector3(-3.6, 3.0, 0), Color("#ffd89a"), 1.5, 6.0], [Vector3(3.6, 3.0, 0), Color("#ffd89a"), 1.5, 6.0], [Vector3(0, 3.0, 1.5), Color("#ffb863"), 1.0, 6.0]],
		"greeting": "Sound boats. Buy one and we'll launch it for you.",
	}
	SHOPS["pets"] = {
		"room": preload("res://assets/pet_room.glb"), "entry": Vector3(2.35, 0, 1.45), "door": Vector3(2.35, 0, 2.0),
		"bounds": Rect2(-3.3, -2.3, 6.6, 4.4),
		"walls": [Rect2(1.2, -2.4, 2.2, 1.6), Rect2(-1.4, -2.2, 1.6, .9), Rect2(-3.1, -1.3, 1.0, .9), Rect2(.7, .6, .6, .6)],
		"items": [
			{"id": "pet:dog", "scene": preload("res://assets/pet_dog.glb"), "at": Vector3(-2.2, .16, .55), "scale": 1.5, "turn": .6},
			{"id": "pet:cat", "scene": preload("res://assets/cat_tabby.glb"), "at": Vector3(-.2, 0, .95), "scale": .75, "turn": .4},
			{"id": "pet:rabbit", "scene": preload("res://assets/pet_rabbit.glb"), "at": Vector3(-.6, .86, -1.7), "scale": 1.5, "turn": .3},
			{"id": "pet:parrot", "scene": preload("res://assets/pet_parrot.glb"), "at": Vector3(1.0, 1.52, .9), "scale": 1.5, "turn": .4},
			{"id": "pet:goldfish", "scene": preload("res://assets/pet_goldfish.glb"), "at": Vector3(2.7, 1.02, -1.1), "scale": 1.4},
		],
		"keeper": preload("res://assets/folk_lady.glb"), "keeper_at": Vector3(2.1, 0, -1.85),
		"greeting": "Pets are coming soon. Have a look round!",
	}
	SHOPS["clothes"] = {
		"room": preload("res://assets/clothes_room.glb"), "entry": Vector3(2.35, 0, 1.45), "door": Vector3(2.35, 0, 2.0),
		"bounds": Rect2(-3.3, -2.3, 6.6, 4.4),
		"walls": [Rect2(1.2, -2.4, 2.2, 1.6), Rect2(-2.65, .1, 3.7, .5), Rect2(.3, .95, 1.4, .5), Rect2(-3.4, -2.4, 3.2, .45)],
		"items": [
			{"id": "clothes:coat_oilskin", "scene": preload("res://assets/coat_oilskin.glb"), "at": Vector3(-2.0, .45, .35), "lift": .05},
			{"id": "clothes:jumper_knit", "scene": preload("res://assets/jumper_knit.glb"), "at": Vector3(-1.0, .55, .35), "lift": .05},
			{"id": "clothes:boots_wader", "scene": preload("res://assets/boots_wader.glb"), "at": Vector3(.3, 0, .35), "turn": .3},
			{"id": "clothes:hat_straw", "scene": preload("res://assets/hat_straw.glb"), "at": Vector3(.65, .31, 1.2), "spin": true},
			{"id": "clothes:hat_cap", "scene": preload("res://assets/hat_cap.glb"), "at": Vector3(1.05, .42, 1.2), "spin": true},
			{"id": "clothes:hat_beanie", "scene": preload("res://assets/hat_beanie.glb"), "at": Vector3(1.42, .44, 1.2), "spin": true},
		],
		"keeper": preload("res://assets/folk_stall_lady.glb"), "keeper_at": Vector3(2.1, 0, -1.85),
		"greeting": "New clothes are coming soon. Have a look round!",
	}

const PETS := {"dog": ["Dog", 400, "A loyal pup to walk the wharf with you."], "cat": ["Tabby cat", 250, "Naps in the shack and keeps you company."], "rabbit": ["Rabbit", 150, "A soft bunny for a hutch by the shack."], "parrot": ["Parrot", 300, "Chatters from your shoulder."], "goldfish": ["Goldfish", 60, "A little friend in a bowl."]}
const CLOTHES := {"coat_oilskin": ["Oilskin coat", 120, "Keeps the rain and spray off."], "jumper_knit": ["Fisher's jumper", 90, "A warm cable-knit jumper."], "boots_wader": ["Waders", 70, "For wading out from the beach."], "hat_straw": ["Straw hat", 40, "Shade for long sunny days."], "hat_cap": ["Sailor's cap", 30, "A smart blue cap."], "hat_beanie": ["Wool beanie", 30, "Snug on a cold morning."]}

func _ready() -> void:
	Map.load_map()
	shop_defs()
	add_child(audio)
	add_child(music)
	music.stream = preload("res://assets/audio/shore.ogg")
	music.volume_db = -48
	add_child(world)
	mat_cache = world.mat_cache
	add_child(cabin)
	cabin.hide()
	var k := 0
	for name in SHOPS:
		var room := ShopRoom.new()
		add_child(room)
		room.setup(SHOPS[name], Vector3(520 + k * 140, 100, 400))
		shops[name] = room
		k += 1
	add_child(camera)
	camera.environment = world.environment
	camera.fov = 50
	camera.far = OUTDOOR_FAR
	camera.near = .1
	# Your boat and you sitting in it; you on foot.
	add_child(boat)
	add_child(water_motion)
	boat.add_child(angler)
	angler.add_child(world.painted(preload("res://assets/angler.glb")))
	angler.scale = Vector3.ONE * .70
	angler.position.y = .19
	seated_paint = mat_cache["boat_paint"].duplicate()
	for part in angler.find_children("*", "MeshInstance3D", true, false): part.material_override = seated_paint
	add_child(walker)
	walker.add_child(world.painted(preload("res://assets/walker.glb")))
	gait = mat_cache["boat_paint"].duplicate()
	for part in walker.find_children("*", "MeshInstance3D", true, false): part.material_override = gait
	walker.scale = Vector3.ONE * .72
	carried_cooler = world.painted(preload("res://assets/cooler.glb"))
	walker.get_child(0).add_child(carried_cooler)
	carried_cooler.scale = Vector3.ONE / .72
	carried_cooler.position = Vector3(0, .60, .78)
	rod = cord(walker, "69432c")
	var enamel := StandardMaterial3D.new()
	enamel.vertex_color_use_as_albedo = true
	enamel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	enamel.cull_mode = BaseMaterial3D.CULL_DISABLED
	rod.material_override = enamel
	rod.add_child(spool)
	world.bead(spool, Vector3(0, -.06, 0), Vector3(.023, .085, .025), "423330")
	world.bead(spool, Vector3(0, -.135, 0), Vector3(.077, .103, .103), "264148")
	for sign_x in [-1, 1]:
		world.bead(spool, Vector3(sign_x*.057, -.135, 0), Vector3(.022, .091, .091), "e9aa51")
		world.bead(spool, Vector3(sign_x*.079, -.135, 0), Vector3(.013, .048, .048), "80402e")
	world.bead(spool, Vector3(.11, -.17, 0), Vector3(.047, .022, .022), "362c2a")
	line_mesh = cord(self, "f4e3b7")
	world.paint("f4e3b7").cull_mode = BaseMaterial3D.CULL_DISABLED
	world.paint("f4e3b7").shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(float_body)
	world.bead(float_body, Vector3(0, .045, 0), Vector3(.09, .12, .09), "f8ddac")
	world.bead(float_body, Vector3(0, .14, 0), Vector3(.084, .085, .084), "e55e3e")
	world.bead(float_body, Vector3(0, .26, 0), Vector3(.023, .095, .023), "f6be59")
	float_body.hide()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud.reel = reel
	hud.game = self
	canvas.add_child(hud)
	grill.game = self
	add_child(grill)
	add_child(cleaning)
	cleaning.setup(self, canvas, Map.spot("board"), Map.spot("bench").y)
	touch.game = self
	touch.hud = hud
	canvas.add_child(touch)
	canvas.add_child(doorway_fade)
	doorway_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	doorway_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	doorway_fade.color = Color("#152426")
	doorway_fade.modulate.a = 0.0
	for record in [hold, scaled, fillets, counts, biggest, biggest_lure]: record.resize(Catalog.COUNT)
	for i in Catalog.COUNT:
		hold[i] = 0
		scaled[i] = 0
		fillets[i] = 0
		counts[i] = 0
		biggest[i] = 0.0
		biggest_lure[i] = -1
	load_game()
	add_favour_marks()
	hud.counts = counts
	frame = actor().position
	update_camera(1.0)
	refresh_hud()
	camera.position = Vector3(17, 6, 75)
	camera.look_at(Vector3(-7, 5.0, 36))
	world.update_light(465)

func cord(parent: Node3D, color: String) -> MeshInstance3D:
	var node := world.mesh_node(parent, ImmediateMesh.new(), world.paint(color))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

# Cork handle, ferrules, lacquered bamboo and silk wraps follow the same curve as the line tip.
const ROD_STOPS = [-.155,-.135,.105,.13,.19,.21,.36,.49,.51,.66,.78,.8,.94,.97,1.]
const ROD_WIDTH = [.045,.045,.039,.039,.031,.03,.026,.024,.024,.021,.019,.019,.015,.014,.012]
const ROD_FINISH = ["34393a","d99d59","ffcd74","244349","ffcd74","a95632","af5832","ffd47a","ab532c","bd6837","ffe298","c57c3e","e34c26","fff0ba"]
func draw_rod(hand: Vector3, bow: Vector3) -> void:
	if not rod.visible: return
	var axis := (tip - hand + bow*3.2).normalized()
	spool.position = hand.lerp(tip,.15) + bow*.51
	spool.basis = Basis.looking_at(axis, Vector3.UP)
	var side := spool.basis.x
	var mesh: ImmediateMesh = rod.mesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	for i in ROD_STOPS.size():
		var t: float = ROD_STOPS[i]
		var center := hand.lerp(tip,t) + bow*(4*t*(1-t))
		var up := side.cross(tip-hand+bow*(4-8*t)).normalized()
		var ring := PackedVector3Array()
		for j in 6:
			var a := TAU*j/6.
			ring.append(center + (side*cos(a)+up*sin(a))*ROD_WIDTH[i])
		if i > 0:
			var finish_color := Color(ROD_FINISH[i-1])
			for j in 6:
				var k := (j+1)%6
				mesh.surface_set_color(finish_color.darkened(.16 + .15*sin(TAU*j/6.)))
				for point in [previous[j],ring[j],ring[k],previous[j],ring[k],previous[k]]:
					mesh.surface_add_vertex(point)
		previous = ring
	mesh.surface_end()

func draw_cord(node: MeshInstance3D, a: Vector3, b: Vector3, bow: Vector3, width: float) -> void:
	var mesh: ImmediateMesh = node.mesh
	mesh.clear_surfaces()
	var side := (b - a).cross(camera.global_position - node.to_global((a + b) * .5)).normalized() * width
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 13:
		var t := i / 12.0
		var p := a.lerp(b, t) + bow * (4 * t * (1 - t))
		mesh.surface_add_vertex(p - side)
		mesh.surface_add_vertex(p + side)
	mesh.surface_end()

func sound(sample: AudioStream, volume: float) -> void:
	audio.stream = sample
	audio.volume_db = volume - (2 if sample == NIBBLE else 6)
	audio.pitch_scale = .86 if sample == CLICK else .94
	audio.play()

func actor() -> Node3D:
	return walker if walking or on_deck else boat

# ---------------------------------------------------------------- saving
func load_game() -> void:
	logbook.load(SAVE_PATH)
	favorites.resize(Catalog.COUNT)
	for i in Catalog.COUNT:
		var key: String = Catalog.KEYS[i]
		favorites[i] = logbook.get_value("favorites", key, false)
		hold[i] = maxi(0, logbook.get_value("cooler", key, 0))
		scaled[i] = maxi(0, logbook.get_value("scaled", key, 0))
		fillets[i] = maxi(0, logbook.get_value("fillets", key, 0))
		counts[i] = maxi(0, logbook.get_value("journal", key, 0))
		biggest[i] = float(logbook.get_value("biggest", key, 0.0))
		biggest_lure[i] = int(logbook.get_value("biggest_lure", key, -1))
	put_away()
	catches = logbook.get_value("island","catches",[]).duplicate(true)
	sync_catches()
	set_cooler(clampi(logbook.get_value("island", "cooler_tier", 0), 0, COOLERS.size()-1))
	money = logbook.get_value("island", "coins", 20)
	music_on = logbook.get_value("island", "music", true)
	day_minutes = logbook.get_value("island", "time", 540.0)
	for key in ["lures_owned", "colours_owned", "boats_owned"]:
		var saved: Array = logbook.get_value("island", key, [])
		var have: Array = get(key)
		# Older saves have fewer lures: keep what they had and leave the new ones unowned.
		for i in mini(saved.size(), have.size()): have[i] = bool(saved[i])
	lures_owned[0] = true
	colours_owned[0] = true
	boats_owned[0] = true
	lure = clampi(logbook.get_value("island", "lure", 0), 0, Catalog.LURES.size() - 1)
	if not lures_owned[lure]: lure = 0
	colour = clampi(logbook.get_value("island", "colour", 0), 0, Catalog.COLOURS.size() - 1)
	if not colours_owned[colour]: colour = 0
	set_boat(clampi(logbook.get_value("island", "boat_kind", 0), 0, 2))
	if not boats_owned[boat_kind]: set_boat(0)
	boat.position = Map.spot("boat_berth")
	boat.rotation.y = PI / 2
	var saved_boat: Vector3 = logbook.get_value("island", "boat", boat.position)
	if Map.water(saved_boat.x, saved_boat.z, .8): boat.position = Vector3(saved_boat.x, 0, saved_boat.z)
	boat.rotation.y = logbook.get_value("island", "heading", boat.rotation.y)
	var feet: Vector3 = logbook.get_value("island", "feet", Map.spot("start"))
	var afloat: bool = logbook.get_value("island", "afloat", false)
	if afloat:
		set_walking(false, feet)
	elif logbook.get_value("island","swimming",false) and sea_footing(feet) > -2.:
		set_walking(true,Vector3(feet.x,sea_footing(feet),feet.z))
		sea_swim = true
		walker.rotation.y = logbook.get_value("island","facing", PI)
	else:
		if Map.ground(feet.x, feet.z) < 0: feet = Map.spot("start")
		set_walking(true, Vector3(feet.x, Map.ground(feet.x, feet.z), feet.z))
		walker.rotation.y = logbook.get_value("island", "facing", PI)
	active_slot = clampi(logbook.get_value("island", "slot", Slot.ROD), 0, 1)
	# Saves from before levels: count the journal so far.
	var known := 0
	for n in counts: known += 1 if n > 0 else 0
	xp = maxi(int(logbook.get_value("island", "xp", known * XP_NEW_FISH)), 0)
	dishes = (logbook.get_value("island", "dishes", []) as Array).filter(func(k): return k is int and k >= 0 and k < Catalog.COUNT)
	var saved_favours: Array = logbook.get_value("island", "favours", [])
	for i in mini(saved_favours.size(), favours.size()): favours[i] = clampi(int(saved_favours[i]), 0, 2)
	var saved_charms: Array = logbook.get_value("island", "charms_owned", [])
	for i in mini(saved_charms.size(), charms_owned.size()): charms_owned[i] = bool(saved_charms[i])
	supper = clampi(logbook.get_value("island", "supper", -1), -1, SUPPERS.size()-1)
	if supper >= 0 and charms_owned[supper+1]: supper = -1
	var packed: Array = logbook.get_value("island", "portions", [])
	for i in portions.size():
		portions[i] = clampi(int(packed[i]),0,2) if supper >= 0 and i < packed.size() else 0
	charm = clampi(logbook.get_value("island", "charm", -1), -1, Catalog.CHARMS.size() - 1)
	if charm >= 0 and not charms_owned[charm]: charm = -1
	built = {}
	for key in logbook.get_value("island", "built", []):
		for b in BUILDS:
			if b.key == key: built[key] = true
	tank_fish = (logbook.get_value("island", "tank", []) as Array).filter(func(k): return k is int and k >= 0 and k < Catalog.COUNT)
	tank_weights = logbook.get_value("island","tank_weights",[]).duplicate()
	tank_fish.resize(mini(tank_fish.size(), Cabin.TANK_ROOM[tank_stage()]))
	while tank_weights.size() < tank_fish.size(): tank_weights.append(0.)
	refresh_shack()
	view_yaw = 0.0

func save_game() -> void:
	# A catch being cleaned is temporarily on the board. Commit only after
	# the bench has returned it or created the fillet.
	if cleaning.active and cleaning.species >= 0: return
	sync_catches()
	for i in Catalog.COUNT:
		var key: String = Catalog.KEYS[i]
		logbook.set_value("favorites", key, favorites[i])
		logbook.set_value("cooler", key, hold[i])
		logbook.set_value("scaled", key, scaled[i])
		logbook.set_value("fillets", key, fillets[i])
		logbook.set_value("journal", key, counts[i])
		logbook.set_value("biggest", key, biggest[i])
		logbook.set_value("biggest_lure", key, biggest_lure[i])
	var feet := walker.position
	if inside != "": feet = Map.spot(inside + "_door")
	var state := {"music": music_on, "coins": money, "cooler_tier": cooler_tier, "time": day_minutes, "lures_owned": lures_owned, "colours_owned": colours_owned, "boats_owned": boats_owned,
		"lure": lure, "colour": colour, "boat_kind": boat_kind, "boat": boat.position, "heading": boat.rotation.y, "feet": feet,
		"facing": walker.rotation.y, "afloat": not walking or transfer != Transfer.NONE, "swimming": sea_swim, "slot": active_slot if active_slot < 2 else Slot.ROD,
		"xp": xp, "dishes": dishes, "favours": favours, "charms_owned": charms_owned, "charm": charm,
		"supper": supper, "portions": portions, "built": built.keys(), "tank": tank_fish, "tank_weights": tank_weights, "catches": catches}
	for key in state: logbook.set_value("island", key, state[key])
	logbook.save(SAVE_PATH)

# ---------------------------------------------------------------- the catch and the cooler
func cooler_capacity() -> int:
	return COOLERS[cooler_tier].room

func set_cooler(tier: int) -> void:
	if is_instance_valid(boat_cooler):
		if tier == cooler_tier: return
		boat_cooler.queue_free()
	cooler_tier = tier
	boat_cooler = world.painted(COOLERS[tier].model)
	boat.add_child(boat_cooler)
	boat_cooler.position = Vector3(-.91, .225, -.42 + .025*tier)
	boat_cooler.scale = Vector3(1.+.09*tier, 1.+.16*tier, 1.+.06*tier)
	boat_cooler.visible = not walking or sea_swim

func cooler_load() -> int:
	var total := 0
	for i in Catalog.COUNT: total += hold[i] + scaled[i] + fillets[i]
	return total

func cooler_full() -> bool:
	return cooler_load() >= cooler_capacity()

# Preserve per-catch records alongside the three counters used by the bench,
# quests and older saves. Zero kg denotes an unweighed legacy catch.
func sync_catches() -> void:
	var remaining := [hold.duplicate(),scaled.duplicate(),fillets.duplicate()]
	var kept := []
	for f in catches:
		if remaining[f.form][f.id] <= 0: continue
		remaining[f.form][f.id] -= 1
		kept.append(f)
	for i in Catalog.COUNT:
		for form in 3:
			for n in remaining[form][i]:
				kept.append({"id":i,"kg":0.,"form":form,"star":favorites[i]})
	catches = kept

func add_catch(f: Dictionary, form: int) -> void:
	f.form = form
	catches.append(f)
	[hold,scaled,fillets][form][f.id] += 1

func remove_catch(f: Dictionary) -> void:
	if is_same(f,in_hand): put_away()
	for i in catches.size():
		if is_same(catches[i],f):
			catches.remove_at(i)
			[hold,scaled,fillets][f.form][f.id] -= 1
			return

func pull_fish(id: int, form: int) -> Dictionary:
	sync_catches()
	for f in catches:
		if f.id == id and f.form == form:
			remove_catch(f)
			return f
	return {}

func carrying() -> bool:
	return not in_hand.is_empty()

func put_away() -> void:
	if is_instance_valid(hand_model): hand_model.queue_free()
	hand_model = null
	in_hand = {}

func show_catch(index: int) -> void:
	if index >= catches.size() or phase != Phase.SAIL or through_door or launching: return
	var f: Dictionary = catches[index]
	var stow := is_same(f,in_hand)
	put_away()
	hud.panel = ""
	if stow: return
	if depth > .55:
		toast("Reach shallower water first")
		return
	active_slot = Slot.NONE
	in_hand = f
	hand_model = world.painted(Catalog.MODELS[f.id],true)
	var size := Catalog.catch_size(f.id,f.kg)
	var standing := walking or on_deck
	var parent := walker.get_child(0) if standing else angler
	parent.add_child(hand_model)
	hand_model.scale = Vector3.ONE * size * .88
	hand_model.position = Vector3(.05,1.17 if standing else 1.12,.39+.17*size)
	if f.id in Catalog.FLAT: hand_model.get_child(0).rotation.x = PI/2
	toast("%s  ·  %s" % [Catalog.NAMES[f.id],Catalog.weight_text(f.kg)],1.8)
	sync_hands()

func star_catch(index: int) -> void:
	if index >= catches.size(): return
	var f: Dictionary = catches[index]
	f.star = not f.star
	if not f.star: favorites[f.id] = false
	save_game()
	refresh_hud()

func toggle_favorite(i: int) -> void:
	sync_catches()
	favorites[i] = not favorites[i]
	for f in catches:
		if f.id == i: f.star = favorites[i]
	save_game()
	refresh_hud()
	toast("%s  ·  %s" % [Catalog.NAMES[i], "Protected from sale" if favorites[i] else "Available to sell"], 1.8)

# The buyer displays and purchases only the stacks in this quote.
func sale_quote() -> Dictionary:
	var quote := {"ids": [], "whole": 0, "scaled": 0, "fillets": 0, "count": 0, "value": 0, "kept": 0}
	sync_catches()
	var costs := {}
	for f in catches:
		if f.star or favorites[f.id]:
			quote.kept += 1
			continue
		quote.ids.append(f)
		quote[["whole","scaled","fillets"][f.form]] += 1
		quote.count += 1
		costs[f.id] = costs.get(f.id,0.) + [1.,Catalog.SCALED_PRICE,Catalog.FILLET_PRICE][f.form]*Catalog.PRICE[f.id]
	for cost in costs.values(): quote.value += roundi(cost)
	if charm == 1: quote.value = roundi(quote.value * 1.25)
	return quote

func grip() -> float:
	return Catalog.GRIP[lure] * (1.2 if charm == 2 else 1.)

func luck() -> float:
	return Catalog.LUCK[colour] * charm_luck()

func charm_luck() -> float:
	return Catalog.CHARM_LUCK[charm] if charm >= 0 else 1.0

# ---------------------------------------------------------------- levels, cooking and favours
func level() -> int:
	var n := 1
	for i in range(1, LEVEL_XP.size()):
		if xp >= LEVEL_XP[i]: n = i + 1
	return n

func next_level_xp() -> int:
	var n := level()
	return LEVEL_XP[n] if n < LEVEL_XP.size() else -1

# Derive the next useful step from the save, including favours started out of order.
func next_goal() -> Array:
	if supper >= 0:
		var progress := "%s  %d/3" % [Catalog.CHARMS[supper+1], portions.count(2)]
		for i in 3:
			var k: int = SUPPERS[supper][i]
			if portions[i] == 1 and in_cooler(k): return [progress, "Grill " + Catalog.NAMES[k].to_lower()]
		if portions.count(2) == 3: return [progress, "Return to Lantern Isle"]
		for i in 3:
			if portions[i] != 2:
				return ["Catch " + Catalog.NAMES[SUPPERS[supper][i]].to_lower(), GROUNDS[supper][i] + "  ·  %d/3" % portions.count(2)]
	if actor().position.distance_to(Map.LIGHT) < 17 and not charms_owned[2]:
		return ["Lantern Isle", "Meet Finn by the tower" if walking else "Dock at the south pier"]
	for i in FOLK.size():
		var f: Dictionary = FOLK[i]
		if favours[i] == 1 and in_cooler(f.wants):
			return ["Visit " + f.name, f.get("location", "Bring the " + Catalog.NAMES[f.wants].to_lower())]
	if cooler_full():
		if cooler_tier + 1 < COOLERS.size(): return ["Cooler full", "Sell or upgrade at Fish House"]
		if sale_quote().count == 0: return ["Cooler full", "Unstar a fish to sell it"]
		return ["Sell your catch", "Fish House on the wharf"]
	for i in FOLK.size():
		if favours[i] == 1:
			var waters := ["Sandy beach", "Pond or creek", "Harbour at night", "Harbour or rocky point", "Hilltop pond"]
			return ["Catch a " + Catalog.NAMES[FOLK[i].wants].to_lower(), waters[i]]
	for i in FOLK.size():
		var f: Dictionary = FOLK[i]
		if favours[i] != 0 or level() < f.level: continue
		if not dishes.is_empty(): return ["Feed " + f.name, f.get("location", "By the jetty" if i == 0 else "Look for the gold !")]
		if cooler_load() > 0: return ["Cook a fish", "Grill beside your shack"]
		return ["Catch your first fish" if counts.max() == 0 else "Catch a fish for " + f.name, "Cast from the jetty or boat"]
	if level() < FOLK.size():
		return ["Reach level %d" % (level()+1), "Find new fish or beat records"]
	if not built.has("basement"):
		if money < BUILDS[0].cost: return ["Save for an aquarium", "%d / %d coins" % [money, BUILDS[0].cost]]
		return ["Build an aquarium", "Use the plans in your shack"]
	if tank_fish.is_empty():
		if not tank_ready().is_empty(): return ["Stock your aquarium", "Visit your basement"]
		return ["Catch a small tank fish", "Keep it whole"]
	if not charms_owned[2]: return ["Sail to Lantern Isle", "Southeast of the jetty"]
	if counts.has(0): return ["Find a new species", "%d / %d in your journal" % [Catalog.COUNT-counts.count(0), Catalog.COUNT]]
	for plan in BUILDS:
		if build_blocked(plan) == "":
			return [plan.name, "Shack plans  ·  %d coins" % plan.cost]
	if next_level_xp() > 0: return ["Reach level %d" % (level()+1), "Beat your fishing records"]
	return []

func gain_xp(amount: int, why := "") -> void:
	var before := level()
	xp += amount
	var now := level()
	if now > before:
		var news := "Level %d!" % now
		for f in FOLK:
			if f.level == now: news += "  %s has a favour for you." % f.name
		toast(news, 4.5)
	elif why != "": toast(why, 3.0)

func cookable() -> Array:
	var out: Array = []
	for i in Catalog.COUNT:
		if hold[i] + scaled[i] + fillets[i] > 0: out.append(i)
	return out

func packing_for_keeper(k: int) -> bool:
	if supper < 0: return false
	var index: int = SUPPERS[supper].find(k)
	return index >= 0 and portions[index] == 1

func grill_action(second: bool) -> void:
	var fish := cookable()
	if fish.is_empty() or grill_fish >= 0: return
	if second:
		stove_pick = (stove_pick + 1) % fish.size()
		return
	if dishes.size() >= DISH_ROOM and not packing_for_keeper(fish[stove_pick % fish.size()]):
		toast("Give a dish away to make room.")
		return
	grill_fish = fish[stove_pick % fish.size()]
	grill.begin(cleaning.board_mesh(grill_fish))
	hud.queue_redraw()

func end_grill(served: bool) -> void:
	if grill_fish < 0: return
	if served and grill.ready_to_serve():
		cook(grill_fish)
		var remaining := cookable()
		if not remaining.is_empty(): stove_pick %= remaining.size()
		save_game()
	grill_fish = -1
	grill.close()
	card_item = ""
	ui_tick = 0
	refresh_hud()

func cook(fish: int) -> void:
	if dishes.size() >= DISH_ROOM and not packing_for_keeper(fish):
		toast("Your basket's full: give some dishes away first.")
		return
	if not in_cooler(fish): return
	take_from_cooler(fish)
	sound(CHIME, -14)
	gain_xp(XP_DISH)
	if packing_for_keeper(fish):
		portions[SUPPERS[supper].find(fish)] = 2
		toast("Packed for Finn  ·  %s  ·  %d/3" % [Catalog.NAMES[fish], portions.count(2)])
	else:
		dishes.append(fish)
		toast("Cooked: %s" % Catalog.dish_name(fish))

func in_cooler(fish: int) -> bool:
	return hold[fish] + scaled[fish] + fillets[fish] > 0

func take_from_cooler(fish: int) -> void:
	pull_fish(fish,0 if hold[fish] > 0 else (1 if scaled[fish] > 0 else 2))

# ---------------------------------------------------------------- building up the shack and the aquarium
func tank_stage() -> int:
	if built.has("tank_huge"): return 3
	if built.has("tank_big"): return 2
	if built.has("basement"): return 1
	return 0

func refresh_shack() -> void:
	cabin.show_builds(built)
	cabin.fill_tank(tank_stage(), tank_fish, world, tank_weights)

# Why a plan can't be built yet, or "" if it can (coins aside).
func build_blocked(b: Dictionary) -> String:
	if built.has(b.key): return "Built"
	if level() < b.level: return "Needs level %d" % b.level
	if b.has("needs") and not built.has(b.needs):
		for other in BUILDS:
			if other.key == b.needs: return "First: %s" % other.name
	return ""

func build(b: Dictionary) -> void:
	if build_blocked(b) != "": return
	if not pay(b.cost): return
	built[b.key] = true
	sound(CHIME, -8)
	refresh_shack()
	gain_xp(XP_BUILD)
	var news := {"basement": "Basement dug! Go down the hatch by the bed.", "tank_big": "The bigger tank is in, down in the basement.",
		"tank_huge": "The shark tank is in! Room for anything now."}
	toast(news.get(b.key, "Built: %s" % b.name), 4.5)

# Whole fish in your cooler that fit the tank (cleaned fish can't swim).
func tank_ready() -> Array:
	var out: Array = []
	sync_catches()
	for f in catches:
		if f.form == 0 and Catalog.SIZE[f.id] <= Cabin.TANK_BIGGEST[tank_stage()]:
			if is_same(f,in_hand): out.push_front(f)
			else: out.append(f)
	return out

func too_big_for_tank() -> Array:
	var out: Array = []
	for i in Catalog.COUNT:
		if hold[i] > 0 and Catalog.SIZE[i] > Cabin.TANK_BIGGEST[tank_stage()]: out.append(i)
	return out

func put_in_tank(record: Dictionary) -> void:
	var fish: int = record.id
	if tank_fish.size() >= Cabin.TANK_ROOM[tank_stage()] or hold[fish] <= 0: return
	remove_catch(record)
	tank_weights.append(record.kg)
	var new_kind := not tank_fish.has(fish)
	tank_fish.append(fish)
	cabin.fill_tank(tank_stage(), tank_fish, world, tank_weights)
	sound(SPLASH, -12)
	if new_kind: gain_xp(XP_TANK, "The %s swims off into the tank" % Catalog.NAMES[fish].to_lower())
	else: toast("The %s swims off into the tank" % Catalog.NAMES[fish].to_lower())

const HATCH_STEP := Vector3(-.72, .04, 1.18)
const CLIMB_HEIGHT := 1.36

func switch_floor(below: bool) -> void:
	downstairs = below
	card_item = ""
	cabin.downstairs(below)
	camera.environment = cabin.cellar_air if below else cabin.ambience
	camera.size = 8.4 if below else 5.45
	var base := Cabin.ORIGIN + Cabin.CELLAR if below else Cabin.ORIGIN
	camera.position = base + (Vector3(2.6, 5.8, 8.8) if below else Vector3(2.1, 4.55, 6.60))
	camera.look_at(base + (Vector3(0, .9, -.5) if below else Vector3(0, .74, 0)))
	walker.rotation.y = -PI * .5
	if below: climb(CLIMB_HEIGHT)
	else: walker.position = base + HATCH_STEP

func climb(height: float) -> void:
	# Follow the lean of the ladder. Each .34 m of travel changes the leading hand.
	walker.position = Cabin.ORIGIN + Cabin.CELLAR + Cabin.RUNG_FOOT + Vector3(-.098, 1, 0) * height
	gait.set_shader_parameter("climbing", smoothstep(0., .24, height))
	gait.set_shader_parameter("rung", sin(PI * height / .34))

func go_down() -> void:
	through_door = true
	var go := create_tween().set_trans(Tween.TRANS_SINE)
	go.tween_property(walker, "position", Cabin.ORIGIN + HATCH_STEP, .29)
	go.parallel().tween_property(walker, "rotation:y", lerp_angle(walker.rotation.y, -PI*.5, 1.), .29)
	go.tween_method(cabin.hatch_angle, 0., 1.38, .33)
	go.parallel().tween_property(doorway_fade, "modulate:a", 1., .21).set_delay(.34)
	go.tween_callback(switch_floor.bind(true))
	go.tween_method(climb, CLIMB_HEIGHT, 0., .82)
	go.parallel().tween_property(doorway_fade, "modulate:a", 0., .21)
	go.tween_property(walker, "rotation:y", PI*.5, .24)
	go.parallel().tween_property(walker, "position", Cabin.ORIGIN + Cabin.CELLAR + Cabin.LADDER, .28).set_delay(.13)
	go.tween_callback(func(): through_door = false)

func go_up() -> void:
	through_door = true
	var go := create_tween().set_trans(Tween.TRANS_SINE)
	go.tween_property(walker, "position", Cabin.ORIGIN + Cabin.CELLAR + Cabin.RUNG_FOOT, .36)
	go.parallel().tween_property(walker, "rotation:y", lerp_angle(walker.rotation.y, -PI*.5, 1.), .24)
	go.tween_method(climb, 0., CLIMB_HEIGHT, .82)
	go.parallel().tween_property(doorway_fade, "modulate:a", 1., .21).set_delay(.61)
	go.tween_callback(climb.bind(0.))
	go.tween_callback(switch_floor.bind(false))
	go.tween_property(doorway_fade, "modulate:a", 0., .21)
	go.parallel().tween_method(cabin.hatch_angle, 1.38, 0., .35).set_delay(.1)
	go.tween_property(walker, "rotation:y", 0., .22)
	go.tween_callback(func(): through_door = false)

func gift_name(gift: String) -> String:
	var parts := gift.split(":")
	return Catalog.LURES[int(parts[1])] if parts[0] == "lure" else Catalog.CHARMS[int(parts[1])]

# Somebody near you to talk to: an index into FOLK, or -1.
func folk_near() -> int:
	if not walking or inside != "": return -1
	for i in FOLK.size():
		var person: Node3D = world.folk[FOLK[i].who][0]
		if walker.position.distance_to(person.position) < 2.3: return i
	return -1

# A gold "!" floats over anyone with something for you: hungry and ready for a favour, or waiting on a fish you have.
func add_favour_marks() -> void:
	for f in FOLK + [{"who": 6}]:
		var mark := Label3D.new()
		mark.text = "!"
		mark.font_size = 96
		mark.pixel_size = .006
		mark.modulate = Color("#e9b949")
		mark.outline_modulate = Color("#173b40")
		mark.outline_size = 18
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mark.no_depth_test = false
		world.folk[f.who][0].add_child(mark)
		mark.position = Vector3(0, 2.75, 0)
		if f.who == 6: keeper_mark = mark
		else: favour_marks.append(mark)

func update_favour_marks() -> void:
	keeper_mark.visible = inside == "" and not charms_owned[2] and (supper < 0 or portions.count(2) == 3)
	for i in favour_marks.size():
		var f: Dictionary = FOLK[i]
		var ready: bool = level() >= f.level and (favours[i] == 0 or (favours[i] == 1 and in_cooler(f.wants)))
		favour_marks[i].visible = ready and inside == ""


func toast(message: String, seconds := 3.5) -> void:
	hud.toast = message
	toast_time = seconds
	hud.queue_redraw()

func set_boat(k: int) -> void:
	boat_kind = k
	if is_instance_valid(hull): hull.queue_free()
	hull = world.painted(BOAT_MODELS[k])
	boat.add_child(hull)
	boat.move_child(hull, 0)

func pay(cost: int) -> bool:
	if money < cost:
		toast("Not enough coins: %d more needed" % (cost - money))
		return false
	money -= cost
	return true

# ---------------------------------------------------------------- walking, boarding and doors
func set_walking(value: bool, feet: Vector3) -> void:
	put_away()
	on_deck = false
	sea_swim = false
	transfer = Transfer.NONE
	depth = 0
	swim = 0
	step_lift = 0
	walking = value
	walker.position = feet
	airborne = false
	jump_h = 0.0
	land_crouch = 0.0
	walker.visible = value
	angler.visible = not value
	rod.reparent(actor(), false)
	speed = 0
	if value: walker.rotation.x = 0

func near_jetty_board() -> bool:
	if not walking or inside != "": return false
	if boat.position.distance_to(Map.LIGHT_BERTH) < 1.5: return walker.position.distance_to(Map.LIGHT_BOARD) < 2.6
	return walker.position.distance_to(Map.spot("jetty_board")) < 3.0 and boat.position.distance_to(Map.spot("boat_berth")) < 1.5

func near_berth() -> bool:
	return not walking and boat.position.distance_to(Map.spot("boat_berth")) < 6.0

# What E does where you stand: [label, action] or [].
func e_action() -> Array:
	if phase != Phase.SAIL or sleep_time > 0 or cleaning.active or hud.panel != "" or through_door or airborne or launching: return []
	if card_item != "": return ["Close", "close_card"]
	if inside == "shack":
		var local := walker.position - Cabin.ORIGIN
		if downstairs:
			local -= Cabin.CELLAR
			if Cabin.at_ladder(local): return ["Climb up", "up"]
			if Cabin.at_tank(local, tank_stage()): return ["Aquarium", "tank"]
			return []
		if built.has("basement") and Cabin.on_trapdoor(local): return ["Go down", "down"]
		if local.z > 1.04: return ["Leave", "leave"]
		if Cabin.beside_plans(local): return ["Shack plans", "plans"]
		if Cabin.beside_bed(local): return ["Sleep", "sleep"]
		return []
	if inside != "":
		if shops[inside].at_door(walker.position - shops[inside].origin): return ["Leave", "leave"]
		return []
	if on_deck: return ["Steer", "helm"]
	if not walking:
		if boat.position.distance_to(Map.LIGHT_BERTH) < 5.: return ["Dock", "light_dock"]
		if near_berth(): return ["Dock", "dock"]
		return ["Walk deck", "deck"]
	if sea_swim:
		if close_to_hull(): return ["Climb aboard","climb"]
		return []
	if walker.position.distance_to(Map.KEEPER) < 2.35: return ["Talk to Finn", "keeper"]
	if near_jetty_board(): return ["Board", "board"]
	if close_to_hull(): return ["Jump aboard","climb"]
	for name in ["shack", "lures", "clothes", "pets", "boats"]:
		if walker.position.distance_to(Map.spot(name + "_door")) < 1.6: return ["Go in", "enter:" + name]
	if walker.position.distance_to(world.grill_spot()) < 1.6: return ["Cook", "stove"]
	if walker.position.distance_to(Map.spot("bench")) < 1.7: return ["Clean fish", "bench"]
	if walker.position.distance_to(Map.spot("buyer_front")) < 1.8: return ["Fish buyer", "buyer"]
	var who := folk_near()
	if who >= 0: return ["Talk to " + FOLK[who].name, "folk:%d" % who]
	return []

func leave_helm() -> void:
	put_away()
	on_deck = true
	speed = 0.
	deck_pos = Vector2(-.45,.22)
	walker.rotation.y = boat.rotation.y + PI/2
	walker.position = boat.to_global(Vector3(deck_pos.x,.24,deck_pos.y))
	angler.hide()
	walker.show()
	rod.reparent(walker,false)
	ui_tick = 0

func interact() -> void:
	var act := e_action()
	if act.is_empty(): return
	var what: String = act[1]
	match what:
		"close_card":
			card_item = ""
		"leave":
			if inside == "shack": leave_shack()
			else: leave_shop()
		"sleep":
			bedside = walker.position
			sleep_time = 4.0
		"deck": leave_helm()
		"climb": jump_aboard()
		"helm":
			set_walking(false,walker.position)
		"light_dock":
			boat.position = Map.LIGHT_BERTH
			boat.rotation.y = -PI / 2
			set_walking(true, Map.LIGHT_BOARD)
			walker.rotation.y = PI
			active_slot = Slot.ROD
		"keeper":
			card_item = "keeper"
			card_shop = ""
		"dock":
			boat.position = Map.spot("boat_berth")
			boat.rotation.y = PI / 2
			set_walking(true, Map.spot("jetty_board"))
			walker.rotation.y = PI
			active_slot = Slot.ROD
		"board":
			set_walking(false, walker.position)
		"bench":
			if cooler_load() == 0: toast("Your cooler is empty. Go and catch something!")
			else:
				hud.panel = ""
				put_away()
				cleaning.begin()
		"buyer":
			card_item = "buyer"
			card_shop = ""
		"stove":
			card_item = "stove"
			card_shop = ""
			stove_pick = 0
		"plans":
			card_item = "plans"
			card_shop = ""
			build_pick = 0
			for i in BUILDS.size():
				if not built.has(BUILDS[i].key):
					build_pick = i
					break
		"tank":
			card_item = "tank"
			card_shop = ""
			tank_pick = 0
		"down":
			go_down()
		"up":
			go_up()
		_:
			if what.begins_with("folk:"):
				card_item = what
				card_shop = ""
			elif what.begins_with("enter:"): enter(what.substr(6))
	ui_tick = 0
	save_game()

# E at a door: walk up to it, it swings in, you step through, and you're inside.
func enter(name: String) -> void:
	through_door = true
	phase = Phase.SAIL
	var door: Node3D = world.doors[name]
	var hinge: Vector3 = door.position
	var mid := hinge.x + .48
	var front := Vector3(mid, Map.ground(mid, hinge.z + 1.0), hinge.z + 1.0)
	var mouth := Vector3(mid, front.y, hinge.z + .05)
	var lobby := Vector3(mid, hinge.y, hinge.z - .45)
	var go := create_tween()
	var lead := Vector2(front.x - walker.position.x, front.z - walker.position.z)
	if lead.length() > .15:
		var toward := atan2(lead.x, lead.y)
		go.tween_property(walker, "rotation:y", walker.rotation.y + wrapf(toward - walker.rotation.y, -PI, PI), .1)
		go.parallel().tween_property(walker, "position", front, clampf(lead.length() / 3.3, .12, .6))
	go.tween_callback(func(): turn_from = walker.rotation.y)
	go.tween_method(func(t: float): walker.rotation.y = lerp_angle(turn_from, PI, t), 0.0, 1.0, .1)
	go.parallel().tween_property(door, "rotation:y", 1.42, .3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	go.parallel().tween_property(walker, "position", mouth, .3)
	go.tween_property(walker, "position", lobby, .3)
	go.parallel().tween_property(doorway_fade, "modulate:a", 1., .21).set_delay(.09)
	go.tween_callback(arrive.bind(name))
	go.tween_property(doorway_fade, "modulate:a", 0., .23)
	go.parallel().tween_property(door, "rotation:y", 0.0, .3)

func arrive(name: String) -> void:
	inside = name
	card_item = ""
	rod.hide()
	line_mesh.hide()
	camera.far = INDOOR_FAR
	gait.set_shader_parameter("daylight", 1.0)
	if name == "shack":
		downstairs = false
		cabin.downstairs(false)
		walker.position = Cabin.ORIGIN + Cabin.ENTRY + Vector3(0, 0, .3)
		walker.rotation.y = PI
		camera.environment = cabin.ambience
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		cabin.show()
		camera.size = 5.45
		camera.position = Cabin.ORIGIN + Vector3(2.1, 4.55, 6.60)
		camera.look_at(Cabin.ORIGIN + Vector3(0, .74, 0))
		var step := create_tween()
		step.tween_property(walker, "position", Cabin.ORIGIN + Cabin.ENTRY, .3)
		step.tween_callback(func(): through_door = false)
	else:
		var room: Node3D = shops[name]
		room.show()
		room.place_camera(camera)
		walker.position = room.origin + room.door
		walker.rotation.y = PI
		toast(room.greeting, 4.0)
		var step := create_tween()
		step.tween_property(walker, "position", room.origin + room.entry, .3)
		step.tween_callback(func(): through_door = false)
	ui_tick = 0

func leave_shop() -> void:
	through_door = true
	card_item = ""
	var room: Node3D = shops[inside]
	var out := create_tween()
	out.tween_property(walker, "rotation:y", walker.rotation.y + wrapf(0.0 - walker.rotation.y, -PI, PI), .1)
	out.parallel().tween_property(walker, "position", room.origin + room.door + Vector3(0, 0, .2), .22)
	out.parallel().tween_property(doorway_fade, "modulate:a", 1., .22)
	out.tween_callback(step_outside)

func leave_shack() -> void:
	through_door = true
	var out := create_tween()
	out.tween_property(doorway_fade, "modulate:a", 1., .2)
	out.tween_callback(step_outside)

func step_outside() -> void:
	var name := inside
	if name == "shack": cabin.hide()
	else: shops[name].hide()
	inside = ""
	rod.show()
	camera.environment = world.environment
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.far = OUTDOOR_FAR
	var door: Node3D = world.doors[name]
	var hinge: Vector3 = door.position
	var mid := hinge.x + .48
	walker.position = Vector3(mid, hinge.y, hinge.z - .45)
	walker.rotation.y = 0.0
	var front := Vector3(mid, Map.ground(mid, hinge.z + 1.1), hinge.z + 1.1)
	frame = front
	view_yaw = 0.0
	camera_pull = 1.0
	update_camera(1.0)
	var go := create_tween()
	door.rotation.y = 1.42
	go.tween_property(doorway_fade, "modulate:a", 0., .23)
	go.parallel().tween_property(walker, "position", front, .5).set_delay(.08)
	go.tween_property(door, "rotation:y", 0.0, .3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	go.tween_callback(func(): through_door = false)
	ui_tick = 0

# ---------------------------------------------------------------- shop cards
func pick_display(screen: Vector2) -> void:
	var room: Node3D = shops[inside]
	var i: int = room.item_at(camera, screen)
	if i >= 0:
		card_item = room.ids[i]
		card_shop = inside
	ui_tick = 0

func card_text() -> Dictionary:
	if card_item == "": return {}
	var parts := card_item.split(":")
	var kind: String = parts[0]
	var title := ""
	var lines: Array = []
	var button := ""
	var button2 := ""
	var owned := ""
	match kind:
		"keeper":
			title = "Finn the keeper"
			if charms_owned[2]:
				lines = ["The light’s burning bright tonight.", "Thanks for keeping me fed out here."]
				owned = "Both lighthouse charms earned"
			else:
				var q := 1 if charms_owned[1] else 0
				title = "Finn  ·  " + Catalog.CHARMS[q+1]
				lines = ["Catch fresh fish, then grill all three." if supper < 0 else "My night watch supper"]
				for i in 3:
					var k: int = SUPPERS[q][i]
					var step: String = GROUNDS[q][i]
					if portions[i] == 2: step = "Packed"
					elif portions[i] == 1 and in_cooler(k): step = "Ready to grill"
					lines.append("%s  ·  %s" % [Catalog.NAMES[k], step])
				if supper < 0: button = "Accept quest"
				elif portions.count(2) == 3: button = "Deliver supper"
				else: owned = "%d / 3 packed for Finn" % portions.count(2)
		"stove":
			title = "Grandad's grill"
			var fish := cookable()
			if fish.is_empty():
				lines = ["Nothing to cook.", "Catch a fish and bring it home in your cooler.", "Dishes  %d / %d" % [dishes.size(), DISH_ROOM]]
			else:
				var k: int = fish[stove_pick % fish.size()]
				lines = ["%s  →  %s" % [Catalog.NAMES[k], Catalog.dish_name(k)], "Dishes  %d / %d" % [dishes.size(), DISH_ROOM], "Islanders love a hot dish, and ask favours after."]
				if packing_for_keeper(k): lines[2] = "This dish will be packed for Finn."
				button = "Cook it"
				if fish.size() > 1: button2 = "Another fish"
		"plans":
			var b: Dictionary = BUILDS[build_pick]
			title = b.name
			var done := 0
			for other in BUILDS: done += 1 if built.has(other.key) else 0
			lines = [b.note, "%d coins" % b.cost if not built.has(b.key) else "Already built", "Shack plans %d of %d  ·  %d built" % [build_pick + 1, BUILDS.size(), done]]
			var blocked := build_blocked(b)
			if blocked == "": button = "Build it  ·  %d coins" % b.cost
			else: owned = blocked
			button2 = "Next plan"
		"tank":
			var room: int = Cabin.TANK_ROOM[tank_stage()]
			title = "Your aquarium"
			var fit := tank_ready()
			var kinds := {}
			for k in tank_fish: kinds[k] = true
			var count_line := "%d / %d fish  ·  %d kinds" % [tank_fish.size(), room, kinds.size()]
			if tank_fish.size() >= room:
				lines = ["The tank is full.", count_line, "Build a bigger tank from the shack plans." if tank_stage() < 3 else "What a sight!"]
			elif fit.is_empty():
				var big := too_big_for_tank()
				if not big.is_empty(): lines = ["The %s is too big for this tank." % Catalog.NAMES[big[0]].to_lower(), count_line, "A bigger tank from the plans will fit it."]
				else: lines = ["Bring a whole fish home in your cooler.", count_line, "Cleaned fish can't swim!"]
			else:
				var f: Dictionary = fit[tank_pick % fit.size()]
				lines = ["%s  ·  %s" % [Catalog.NAMES[f.id],Catalog.weight_text(f.kg)], count_line, "It swims here for good. New kinds earn xp."]
				button = "Put it in"
				if fit.size() > 1: button2 = "Another fish"
		"folk":
			var i := int(parts[1])
			var f: Dictionary = FOLK[i]
			title = f.name
			if level() < f.level:
				lines = [f.hello, "Come back at level %d:" % f.level, "I might have a favour to ask."]
				owned = "Level %d  ·  %d / %d xp" % [level(), xp, LEVEL_XP[level()] if level() < LEVEL_XP.size() else xp]
			elif favours[i] == 0:
				lines = [f.hello, f.hungry]
				if dishes.is_empty():
					lines.append("Cook a fish on the grill by your shack.")
					owned = "No dishes yet"
				else: button = "Give %s" % Catalog.dish_name(dishes[0])
			elif favours[i] == 1:
				lines = ["That was lovely, thank you.", f.ask, "I'll give you my %s." % gift_name(f.gift)]
				if in_cooler(f.wants): button = "Hand over the %s" % Catalog.NAMES[f.wants].to_lower()
				else: owned = "No %s in your cooler yet" % Catalog.NAMES[f.wants].to_lower()
			else:
				lines = [f.hello, f.after]
				if not dishes.is_empty(): button = "Give %s" % Catalog.dish_name(dishes[0])
		"cooler":
			var next := int(parts[1])
			var upgrade: Dictionary = COOLERS[next]
			title = upgrade.title
			lines = ["Capacity  ·  %d → %d fish" % [cooler_capacity(), upgrade.room],
				"All your fish and favorites carry over.", "Fits every boat you own."]
			button = "Upgrade  ·  %d coins" % upgrade.price
			button2 = "Back"
		"buyer":
			var sale := sale_quote()
			title = "Fish buyer"
			if cooler_tier + 1 < COOLERS.size(): button2 = "Coolers"
			if sale.count == 0 and sale.kept > 0:
				lines = ["All your fish are favorites.", "Tap a starred fish in your backpack to make it available for sale."]
			elif sale.count == 0:
				lines = ["Your cooler is empty.", "Bring me fish, whole or cleaned.", "Scaled fish fetch more, fillets most."]
			else:
				lines = ["For sale  ·  %d fish" % sale.count, "Whole %d   ·   Scaled %d   ·   Fillets %d" % [sale.whole, sale.scaled, sale.fillets]]
				lines.append("%d starred fish will stay in your cooler." % sale.kept if sale.kept else "Star fish in your backpack to keep them.")
				button = "Sell %d fish  ·  %d coins" % [sale.count, sale.value]
		"lure":
			var k := int(parts[1])
			title = Catalog.LURES[k]
			lines = ["Grip  ×%.2f" % Catalog.GRIP[k], Catalog.LURE_NOTES[k], "Yours for good once bought."]
			if not lures_owned[k]: button = "Buy  ·  %d coins" % Catalog.LURE_PRICE[k]
			elif lure == k: owned = "On your line"
			else: button = "Put it on your line"
		"colour":
			var k := int(parts[1])
			title = Catalog.COLOURS[k] + " paint"
			lines = ["Luck  ×%.2f" % Catalog.LUCK[k], "Paints your lure: rarer fish bite more often.", "Yours for good once bought."]
			if not colours_owned[k]: button = "Buy  ·  %d coins" % Catalog.COLOUR_PRICE[k]
			elif colour == k: owned = "On your lure"
			else: button = "Paint your lure"
		"boat":
			var k := int(parts[1])
			title = BOATS[k]
			lines = [BOAT_NOTES[k], "Speed  ×%.2f" % BOAT_SPEED[k]]
			if not boats_owned[k]:
				lines.append("We tow it down the slipway for you.")
				button = "Buy  ·  %d coins" % BOAT_PRICE[k]
			elif boat_kind == k: owned = "Your boat"
			else:
				lines.append("We'll bring it round to the jetty.")
				button = "Sail this one"
		"pet":
			var info: Array = PETS[parts[1]]
			title = info[0]
			lines = [info[2], "%d coins" % info[1], "Coming soon."]
			owned = "Not for sale yet"
		"clothes":
			var info: Array = CLOTHES[parts[1]]
			title = info[0]
			lines = [info[2], "%d coins" % info[1], "Coming soon."]
			owned = "Not for sale yet"
	var note := "%d coins" % money
	if kind == "keeper": note = Catalog.CHARM_NOTES[2 if charms_owned[1] else 1] if not charms_owned[2] else "Lantern Isle"
	if kind in ["stove", "folk", "tank"]: note = "Level %d" % level()
	return {"title": title, "lines": lines, "button": button, "button2": button2, "owned": owned, "note": note}

func card_pressed(second := false) -> void:
	var parts := card_item.split(":")
	match parts[0]:
		"keeper":
			if charms_owned[2] or walker.position.distance_to(Map.KEEPER) >= 2.35: return
			if supper < 0:
				supper = 1 if charms_owned[1] else 0
				portions.fill(0)
				toast("Finn’s supper  ·  See your backpack for the list")
			elif portions.count(2) == 3:
				charm = supper + 1
				charms_owned[charm] = true
				supper = -1
				portions.fill(0)
				gain_xp(100)
				sound(CHIME,-10)
				toast("%s equipped  ·  %s" % [Catalog.CHARMS[charm],Catalog.CHARM_NOTES[charm]],5.)
			else: return
			card_item = ""
		"plans":
			if second: build_pick = (build_pick + 1) % BUILDS.size()
			else: build(BUILDS[build_pick])
		"tank":
			var fit := tank_ready()
			if fit.is_empty(): return
			if second: tank_pick = (tank_pick + 1) % fit.size()
			else:
				put_in_tank(fit[tank_pick % fit.size()])
				var left := tank_ready()
				if not left.is_empty(): tank_pick = tank_pick % left.size()
		"stove":
			grill_action(second)
		"folk":
			var i := int(parts[1])
			var f: Dictionary = FOLK[i]
			if level() < f.level: return
			if favours[i] == 0 and not dishes.is_empty():
				var dish: int = dishes.pop_front()
				favours[i] = 1
				sound(CHIME, -14)
				toast("%s enjoyed the %s" % [f.name, Catalog.dish_name(dish).to_lower()])
			elif favours[i] == 1 and in_cooler(f.wants):
				take_from_cooler(f.wants)
				favours[i] = 2
				var gift: String = f.gift
				var g := gift.split(":")
				if g[0] == "lure":
					lures_owned[int(g[1])] = true
					lure = int(g[1])
				else:
					charms_owned[int(g[1])] = true
					charm = int(g[1])
				sound(CHIME, -8)
				gain_xp(XP_FAVOUR)
				toast("%s gave you the %s! It's on your line." % [f.name, gift_name(gift)], 4.5)
			elif favours[i] == 2 and not dishes.is_empty():
				var dish: int = dishes.pop_front()
				var thanks: int = Catalog.PRICE[dish] * 2
				money += thanks
				sound(CHIME, -14)
				toast("%s gave you %d coins for the %s" % [f.name, thanks, Catalog.dish_name(dish).to_lower()])
		"cooler":
			var next := int(parts[1])
			if second:
				card_item = "buyer"
			elif next == cooler_tier + 1 and next < COOLERS.size() and pay(COOLERS[next].price):
				set_cooler(next)
				card_item = ""
				sound(CHIME, -12)
				toast("%s equipped  ·  Room for %d fish" % [COOLERS[next].title, cooler_capacity()])
			ui_tick = 0
			save_game()
			refresh_hud()
			return
		"buyer":
			if second:
				if cooler_tier + 1 < COOLERS.size():
					card_item = "cooler:%d" % (cooler_tier+1)
					refresh_hud()
				return
			var sale := sale_quote()
			if sale.count == 0: return
			money += sale.value
			for f in sale.ids: remove_catch(f)
			card_item = ""
			sound(CHIME, -12)
			toast("Sold %d fish for %d coins" % [sale.count, sale.value])
		"lure":
			var k := int(parts[1])
			if not lures_owned[k]:
				if not pay(Catalog.LURE_PRICE[k]): return
				lures_owned[k] = true
				toast("Bought the %s" % Catalog.LURES[k])
			lure = k
		"colour":
			var k := int(parts[1])
			if not colours_owned[k]:
				if not pay(Catalog.COLOUR_PRICE[k]): return
				colours_owned[k] = true
				toast("Bought %s paint" % Catalog.COLOURS[k].to_lower())
			colour = k
		"boat":
			var k := int(parts[1])
			if not boats_owned[k]:
				if not pay(BOAT_PRICE[k]): return
				boats_owned[k] = true
				card_item = ""
				save_game()
				launch_boat(k)
				return
			set_boat(k)
			boat.position = Map.spot("boat_berth")
			boat.rotation.y = PI / 2
			toast("The %s is waiting at the jetty" % BOATS[k])
	ui_tick = 0
	save_game()

# ---------------------------------------------------------------- the boat launch
# You leave the boat shop and watch: the truck backs your new boat down the slipway on its trailer, the boat floats
# off, the truck pulls away, and you're aboard.
func ramp_height(x: float, z: float) -> float:
	var h := Map.deck_at(x,z)
	return (h if h > -50 else Map.terrain(x,z)) + .03

func launch_boat(k: int) -> void:
	launching = true
	through_door = true
	var fade := create_tween()
	fade.tween_property(doorway_fade,"modulate:a",1.,.22)
	fade.tween_callback(show_launch.bind(k))

func axle(vehicle: Node3D, x: float, y: float, z: float, radius: float) -> Array:
	var pair := []
	for side in [-1,1]:
		var wheel := world.painted(preload("res://assets/tow_wheel.glb"))
		vehicle.add_child(wheel)
		wheel.position = Vector3(side*x,y,z)
		wheel.scale = Vector3.ONE*(radius/.48)
		if side < 0: wheel.rotation.y = PI
		pair.append(wheel)
	return pair

func show_launch(k: int) -> void:
	hud.hide()
	touch.hide()
	hud.toast = ""
	var room: Node3D = shops["boats"]
	room.hide()
	inside = ""
	camera.environment = world.environment
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.far = OUTDOOR_FAR
	walker.hide()
	var top := Map.spot("slip_top")
	var water := Map.spot("slip_water")
	var truck := world.painted(preload("res://assets/truck.glb"))
	var trailer := world.painted(preload("res://assets/trailer.glb"))
	var cargo := world.painted(BOAT_MODELS[k])
	add_child(truck)
	add_child(trailer)
	var wheels := axle(truck,.81,.38,1.10,.48) + axle(truck,.81,.38,-1.15,.48)
	var rollers := axle(trailer,.72,.30,-.5,.37)
	trailer.add_child(cargo)
	cargo.name = "LaunchHull"
	cargo.position = Vector3(0, .87, -.6)
	cargo.rotation.y = PI / 2
	boat.hide()
	var start_z := top.z - 9.
	var stop_z := top.z + 8.9
	var face_yard := Basis(Vector3.UP, PI)
	var set_rig := func(z: float) -> void:
		# Fit the truck to the two tyre contact patches. Keep the trailer
		# coupler pinned to the tow ball while its axle crosses the crest.
		for wheel in wheels: wheel.rotation.x = -signf(wheel.position.x)*(z-start_z)/.48
		for wheel in rollers: wheel.rotation.x = -signf(wheel.position.x)*(z-start_z)/.37
		var front := ramp_height(top.x,z-1.1)
		var rear := ramp_height(top.x,z+1.15)
		truck.basis = Basis(Vector3.RIGHT,atan2(front-rear,2.25))*face_yard
		truck.position = Vector3(top.x,lerpf(front,rear,1.1/2.25)+.096,z)
		var ball := truck.to_global(Vector3(0,.5,-2.27))
		var axle := ramp_height(top.x,ball.z+3.35)+.52
		trailer.basis = Basis(Vector3.RIGHT,asin(clampf((ball.y-axle)/3.35,-1.,1.)))*face_yard
		trailer.position = ball - trailer.basis * Vector3(0,.45,2.85)
	var follow := func(z: float) -> void:
		camera.position = Vector3(top.x+12.4,6.6,z+5.6)
		camera.look_at(Vector3(top.x,.92,z))
	set_rig.call(start_z)
	follow.call(start_z+3.)
	var go := create_tween()
	go.tween_property(doorway_fade,"modulate:a",0.,.32)
	go.tween_method(set_rig,start_z,stop_z,4.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	go.parallel().tween_method(follow,start_z+3.,stop_z+3.,4.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	go.tween_callback(func():
		sound(SPLASH,-10)
		cargo.reparent(self,true))
	# Tween from the released hull's exact world pose, bow still pointing seaward.
	go.tween_property(cargo,"global_transform",Transform3D(Basis(Vector3.UP,-PI/2),water),2.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	go.parallel().tween_method(follow,stop_z+3.,water.z-1.,2.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	go.parallel().tween_method(set_rig,stop_z,start_z,3.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(.32)
	go.parallel().tween_property(doorway_fade,"modulate:a",1.,.32).set_delay(3.6)
	go.tween_callback(func():
		cargo.queue_free()
		truck.queue_free()
		trailer.queue_free()
		set_boat(k)
		boat.show()
		boat.position = Vector3(water.x, 0, water.z)
		boat.rotation.y = -PI / 2
		set_walking(false, walker.position)
		launching = false
		hud.show()
		touch.show()
		through_door = false
		view_yaw = 0.0
		frame = boat.position
		update_camera(1.)
		toast("Your %s is in the water. Off you go!" % BOATS[k], 4.0)
		save_game())
	go.tween_property(doorway_fade,"modulate:a",0.,.32)

# ---------------------------------------------------------------- camera
func keep_camera_clear(pivot: Vector3, eye: Vector3, dt: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	camera_probe.radius = .24
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = camera_probe
	query.collision_mask = 2
	query.transform = Transform3D(Basis(), pivot)
	query.motion = eye - pivot
	var fraction := 1.0
	if space:
		fraction = space.cast_motion(query)[0]
		if fraction <= 0.0: fraction = 1.0
	camera_pull = fraction if fraction < camera_pull else move_toward(camera_pull, fraction, dt * 1.6)
	return pivot.lerp(eye, camera_pull)

func update_camera(dt: float) -> void:
	if inside != "" or cleaning.active or launching: return
	if not through_door: frame = frame.lerp(actor().position, 1 - exp(-dt * 5.0))
	# The whole rig turns about your head, so tilting the view never drops you to the bottom of the screen
	# (behind the hotbar) or lifts the camera high overhead: you stay about two thirds of the way down.
	var head := Vector3(0, 1.35, 0)
	view_blend = move_toward(view_blend, 1. if not walking or sea_swim else 0., dt*2.5)
	var offset := (WALK_VIEW.lerp(BOAT_VIEW,view_blend) - head) * camera_distance
	var ahead := WALK_AIM.lerp(BOAT_AIM,view_blend) - head
	var eye := frame + head + offset.rotated(Vector3.RIGHT, view_pitch).rotated(Vector3.UP, view_yaw)
	var aim := frame + head + ahead.rotated(Vector3.RIGHT, view_pitch).rotated(Vector3.UP, view_yaw)
	if through_door: eye = (frame + Vector3(0, 1.15, 0)).lerp(eye, camera_pull)
	else: eye = keep_camera_clear(actor().position + Vector3(0, 1.15, 0), eye, dt)
	eye.y = maxf(eye.y, .6)
	# On the water the cliff height is the ground ABOVE the cavern.
	# The camera probe already keeps the lens off its walls and ceiling.
	if inside == "" and ((walking and not sea_swim) or not Map.in_cave(eye.x,eye.z,1.0)):
		eye.y = maxf(eye.y, Map.terrain(eye.x, eye.z) + .45)
	camera.position = eye
	camera.look_at(aim)

# ---------------------------------------------------------------- input
func _input(event: InputEvent) -> void:
	if event is InputEventMouse: mouse_at = event.position
	if cleaning.active:
		cleaning.handle(event)
		return
	if hud.title_open:
		var enter_key: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and hud.play_button().has_point(event.position)
		if enter_key or click:
			hud.title_open = false
			update_camera(1.0)
			world.update_light(day_minutes)
			music.play()
			music.stream_paused = not music_on
			create_tween().tween_property(music, "volume_db", -14.0, 3.0)
			hud.queue_redraw()
			get_viewport().set_input_as_handled()
		return
	if launching or through_door or transfer != Transfer.NONE: return
	if grill_fish >= 0:
		grill.handle(event)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		look_pending = event.pressed and inside == "" and hud.panel == ""
		look_distance = 0.0
		return
	if event is InputEventMouseMotion and look_pending:
		if not (event.button_mask & MOUSE_BUTTON_MASK_RIGHT): look_pending = false
		else:
			look_distance += event.relative.length()
			if look_distance >= 4.0:
				view_yaw = wrapf(view_yaw - event.relative.x * .006, -PI, PI)
				view_pitch = clampf(view_pitch - event.relative.y * .004, -.3, .25)
			return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				var action := e_action()
				if not action.is_empty() and action[1] in ["dock","light_dock","deck"]: leave_helm()
			KEY_E:
				if hud.panel == "": interact()
			KEY_SHIFT:
				# Sprint toggles: tap Shift (or the touch Sprint button) once to run, again to walk.
				sprint_on = not sprint_on
				if walking and inside == "": toast("Sprint on" if sprint_on else "Sprint off", 1.2)
			KEY_1: pick_slot(Slot.ROD)
			KEY_2, KEY_M: pick_slot(Slot.MAP)
			KEY_3, KEY_B, KEY_TAB, KEY_I: pick_slot(Slot.BACKPACK)
			KEY_J:
				if phase == Phase.SAIL: hud.panel = "" if hud.panel == "journal" else "journal"
			KEY_ESCAPE:
				hud.panel = ""
				card_item = ""
		ui_tick = 0
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var slot: int = hud.slot_at(event.position)
		if slot >= 0:
			pick_slot(slot)
			get_viewport().set_input_as_handled()
			return
		if hud.panel != "":
			hud.click(event.position)
			get_viewport().set_input_as_handled()
			return
		if card_item != "":
			if hud.card_button.has_point(event.position): card_pressed()
			elif hud.card_button2.has_point(event.position): card_pressed(true)
			elif not hud.card_rect().has_point(event.position) and inside != "" and inside != "shack": pick_display(event.position)
			get_viewport().set_input_as_handled()
			return
		if inside != "" and inside != "shack" and not through_door:
			pick_display(event.position)
			return
		if phase == Phase.BITE: taps = true
		elif phase == Phase.LANDED: taps = true
		elif phase == Phase.SAIL and inside == "":
			if depth > .55: return
			if active_slot != Slot.ROD:
				pick_slot(Slot.ROD)
				return
			var at: Variant = aim_at(event.position)
			if at is Vector3 and Vector2(actor().position.x - at.x, actor().position.z - at.z).length() <= CAST_REACH and Map.castable(at.x, at.z) and clear_of_boat(at) and Map.clear_line(actor().position,at):
				aim_point = at
				aimed = true
				taps = true
			else:
				aimed = false
				taps = false
				toast("Aim at open water",1.3)
	if event is InputEventMouseButton and event.pressed and inside == "" and hud.panel == "":
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: camera_distance = maxf(.7, camera_distance - .08)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: camera_distance = minf(1.45, camera_distance + .08)
	if event is InputEventKey and event.keycode == KEY_SPACE and event.pressed and not event.echo:
		if phase == Phase.SAIL and hud.panel == "" and (walking or on_deck):
			if airborne or card_item != "" or sleep_time > 0: return
			if on_deck: jump_off()
			elif inside == "" and (close_to_hull() or near_jetty_board()): jump_aboard()
			elif can_jump(): jump()
		elif phase != Phase.SAIL or not walking:
			if not walking and phase == Phase.SAIL and active_slot != Slot.ROD: pick_slot(Slot.ROD)
			else: taps = true

func pick_slot(slot: int) -> void:
	if phase != Phase.SAIL or cleaning.active: return
	match slot:
		Slot.MAP:
			hud.panel = "" if hud.panel == "map" else "map"
		Slot.BACKPACK:
			hud.panel = "" if hud.panel in ["backpack", "journal"] else "backpack"
		4:
			hud.panel = "" if hud.panel == "journal" else "journal"
		Slot.ROD:
			put_away()
			# The rod slot toggles: tap it again to put the rod away and walk empty-handed.
			active_slot = Slot.NONE if active_slot == Slot.ROD else Slot.ROD
			hud.panel = ""
	ui_tick = 0

# ---------------------------------------------------------------- moving
func movement() -> Vector2:
	if hud.panel != "" or launching: return Vector2.ZERO
	var axis := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	axis += Vector2(int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A)), int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W)))
	return axis.limit_length().rotated(0.0 if inside != "" else -view_yaw)

# The swimmer's feet sit below sea level. Keep this separate from Map.ground,
# where a negative height means an impassable patch of land.
func sea_footing(p: Vector3) -> float:
	if absf(p.x)>118. or absf(p.z)>96.: return -100.
	for d in Map.decks:
		if p.x>d[0]-.26 and p.x<d[2]+.26 and p.z>d[1]-.26 and p.z<d[3]+.26: return -100.
	if Map.in_cave(p.x,p.z,-.58,1.65): return -.86
	if Map.in_cave(p.x,p.z,.4) or Map.deck_at(p.x,p.z)>-50: return -100.
	var h := Map.terrain(p.x,p.z)
	if h > .06 or Map.fresh_level(p.x,p.z) > .3 or Map.blocked(p.x,p.z,h): return -100.
	return maxf(-.86,h)

func hull_distance(p: Vector3) -> float:
	var q := (p-boat.position).rotated(Vector3.UP,-boat.rotation.y)
	var bow: float = [2.34,2.76,3.09][boat_kind]
	var end := clampf(q.x,-1.56,bow-.94)
	return Vector2(q.x-end,q.z).length()

func close_to_hull() -> bool:
	if not walking or inside != "" or absf(walker.position.y)>2.15: return false
	# Board over a side rail, clear of the motor, cabin and bowsprit.
	var local := (walker.position-boat.position).rotated(Vector3.UP,-boat.rotation.y)
	return absf(local.x)<1.88 and absf(local.z)>.85 and hull_distance(walker.position)<2.38

func begin_transfer(kind: Transfer, destination: Vector3) -> void:
	put_away()
	transfer = kind
	transfer_start = walker.position
	transfer_end = destination
	transfer_time = 0.
	transfer_duration = clampf(.53+.065*destination.distance_to(transfer_start),.6,.9)
	airborne = true
	strolling = false
	taps = false
	aimed = false
	step_lift = 0.
	land_crouch = 0.
	walker.rotation.y = atan2(destination.x-transfer_start.x,destination.z-transfer_start.z)
	ui_tick = 0.

func jump_aboard() -> void:
	# Aim at the open footwell beside the middle bench, clear of the cooler.
	var local := boat.to_local(walker.position)
	deck_pos = Vector2(-.32, .32 if local.z >= 0 else -.32)
	begin_transfer(Transfer.ABOARD,boat.to_global(Vector3(deck_pos.x,.24,deck_pos.y)))

func jump_off() -> void:
	var axis := movement().rotated(boat.rotation.y)
	var side := 1. if deck_pos.y >= 0 else -1.
	if absf(axis.y) > .15: side = signf(axis.y)
	# A deliberate jump towards a close pier lands on its planks. At rest,
	# look for open water on the nearest side, then try the other rail.
	for rail in [side,-side]:
		var across := Vector3.BACK.rotated(Vector3.UP,boat.rotation.y)*float(rail)
		var along := Vector3.RIGHT.rotated(Vector3.UP,boat.rotation.y)
		var start := boat.position + along*deck_pos.x
		if rail == side and absf(axis.y) > .15:
			for reach in [1.6,2.1,2.6,3.1]:
				var step: Vector3 = start + across*reach
				var y := Map.deck_at(step.x,step.z)
				var edge := step-across*.28
				if y < -50 and not Map.in_cave(step.x,step.z,1.):
					y = Map.ground(step.x,step.z)
					if y > 1.65 or Map.ground(edge.x,edge.z) < 0.: continue
				elif Map.deck_at(edge.x,edge.z) < .1: continue
				if y > .1 and not Map.blocked(step.x,step.z,y):
					step.y = y
					begin_transfer(Transfer.ASHORE,step)
					return
		for reach in [2.15,1.78,1.42]:
			var p: Vector3 = start + across*reach + along*axis.x*.48
			var floor_y := sea_footing(p)
			if floor_y > -2. and floor_y < -.25 and Map.clear_line(walker.position,p):
				p.y = floor_y
				begin_transfer(Transfer.OVERBOARD,p)
				return
	toast("Move the boat into open water")

func advance_transfer(dt: float) -> void:
	transfer_time += dt
	var t := minf(1.,transfer_time/transfer_duration)
	var boarding := transfer == Transfer.ABOARD
	if boarding: transfer_end = boat.to_global(Vector3(deck_pos.x,.24,deck_pos.y))
	var rise := (boarding and sea_swim) or transfer == Transfer.ASHORE
	var travel := smoothstep(.24,1.,t) if rise else smoothstep(0.,.94,t)
	walker.position = transfer_start.lerp(transfer_end,travel)
	# Lift past the gunwale before crossing it. Gravity accelerates the descent.
	var arc := 4.*t*(1.-t)
	jump_h = arc*(1.51 if rise else 1.26)
	walker.position.y = lerpf(transfer_start.y,transfer_end.y,t)+jump_h
	if t < 1.: return
	var splash := transfer == Transfer.OVERBOARD
	var at := transfer_end
	set_walking(not boarding,at)
	if boarding:
		on_deck = true
		angler.hide()
		walker.show()
		rod.reparent(walker,false)
		land_crouch = .85
	elif splash:
		sea_swim = true
		water_motion.burst(Vector3(at.x,0,at.z),1.55,24)
		water_motion.wet = true
		sound(SPLASH,-8)
	else:
		land_crouch = 1.
	ui_tick = 0.
	save_game()

func deck_walk(dt: float) -> void:
	var axis := movement() if phase == Phase.SAIL else Vector2.ZERO
	var before := deck_pos
	var local := axis.rotated(boat.rotation.y)
	deck_pos += local*dt*1.32
	# Keep clear of the transom, cooler, Puffin rigging and Kittiwake cabin.
	deck_pos.x = clampf(deck_pos.x,-1.42,[1.26,.39,1.21][boat_kind])
	var width := lerpf(.47,.27,smoothstep(.55,1.3,deck_pos.x))
	deck_pos.y = clampf(deck_pos.y,-width,width)
	if deck_pos.x < -.38 and deck_pos.y < .09:
		if before.x >= -.38: deck_pos.x = -.38
		else: deck_pos.y = .09
	strolling = before.distance_to(deck_pos) > .001
	running = false
	if axis.length() > .05:
		walker.rotation.y = lerp_angle(walker.rotation.y, atan2(axis.x,axis.y),1.-exp(-dt*13.))
	var seat := minf(absf(deck_pos.x-.12),minf(absf(deck_pos.x+1.34),absf(deck_pos.x-1.20)))
	var height := lerpf(.65,.24,smoothstep(.21,.43,seat))
	walker.position = boat.to_global(Vector3(deck_pos.x,height,deck_pos.y))

func update_depth(dt: float) -> void:
	var p := walker.position
	depth = 0.
	if sea_swim and not airborne:
		depth = maxf(0.,-p.y)
	elif walking and inside == "" and not airborne and not Map.on_bridge(p.x,p.z):
		var level := Map.fresh_level(p.x,p.z)
		depth = maxf(0.,level-p.y)
	if carrying() and (depth > .55 or sleep_time > 0 or through_door or launching): put_away()
	swim = move_toward(swim,smoothstep(.54,.85,depth),dt*5.)
	stroke = fmod(stroke+dt*(5.9 if strolling else 2.3),TAU)
	gait.set_shader_parameter("swim_blend",swim)
	gait.set_shader_parameter("stroke",stroke)

func navigate(dt: float) -> void:
	var axis := movement()
	speed = move_toward(speed, axis.length(), dt * (1.7 if axis.length() > 0 else 1.2))
	if axis.length() > .02:
		boat.rotation.y = lerp_angle(boat.rotation.y, atan2(-axis.y, axis.x), 1 - exp(-dt * 5.8))
	var direction := Vector3(cos(boat.rotation.y), 0, -sin(boat.rotation.y))
	var p: Vector3 = boat.position + direction * dt * 4.0 * speed * float(BOAT_SPEED[boat_kind])
	if Map.water(p.x, p.z, 1.15): boat.position = Vector3(p.x, boat.position.y, p.z)
	elif not Map.water(boat.position.x, boat.position.z, 1.15) and Map.water(p.x, p.z): boat.position = Vector3(p.x, boat.position.y, p.z)
	else: speed = move_toward(speed, 0.0, dt * 4.0)

func walk(dt: float) -> void:
	if through_door:
		strolling = true
		return
	strolling = false
	if sleep_time > 0 or card_item != "": return
	var axis := movement()
	if axis.length() < .05: return
	strolling = true
	if inside != "": axis = axis.rotated(-atan2(2.6, 9.3) if downstairs else -atan2(2.1, 6.60))
	running = sprint_on and inside == ""
	var pace := lerpf(WALK_SPEED, RUN_SPEED, run_amount) if not airborne else (RUN_SPEED if running else WALK_SPEED)
	if depth > .03:
		pace = lerpf(pace,1.62 if running else 1.12,smoothstep(0.,.46,depth))
		running = false
	var step := axis * dt * pace
	if inside != "":
		for delta in [Vector3(step.x, 0, 0), Vector3(0, 0, step.y)]:
			var p: Vector3 = walker.position + delta
			var ok: bool
			if inside != "shack": ok = shops[inside].walkable(p - shops[inside].origin)
			elif downstairs: ok = Cabin.cellar_walkable(p - Cabin.ORIGIN - Cabin.CELLAR, tank_stage())
			else: ok = Cabin.walkable_with(p - Cabin.ORIGIN, built.has("armchair"))
			if ok: walker.position = p
	elif not stride(Vector3(step.x, 0, step.y)):
		stride(Vector3(step.x, 0, 0))
		stride(Vector3(0, 0, step.y))
	walker.rotation.y = lerp_angle(walker.rotation.y, atan2(axis.x, axis.y), 1 - exp(-dt * 10))

func stride(delta: Vector3) -> bool:
	if delta.length() < .0001: return false
	var p: Vector3 = walker.position + delta
	# The grill by the shack is solid.
	var hearth := world.grill_spot()
	if Vector2(p.x - hearth.x, p.z - hearth.z).length() < .75 and Vector2(p.x - hearth.x, p.z - hearth.z).length() < Vector2(walker.position.x - hearth.x, walker.position.z - hearth.z).length(): return false
	if sea_swim or (not airborne and walker.position.y < .5 and Map.deck_at(walker.position.x,walker.position.z)<-50):
		var sea_y := sea_footing(p)
		if sea_y > -2.:
			if hull_distance(p) < 1.15: return false
			sea_swim = true
			walker.position = Vector3(p.x,sea_y,p.z)
			return true
		if sea_swim:
			if Map.deck_at(p.x,p.z)>-50 or Map.in_cave(p.x,p.z,1.): return false
			var bank := Map.ground(p.x,p.z)
			if bank < 0 or bank-walker.position.y>STEP_UP: return false
			sea_swim = false
			walker.position = Vector3(p.x,bank,p.z)
			return true
	var y := Map.ground(p.x, p.z)
	if y < 0:
		var past: Vector3 = p + delta.normalized() * .22
		var beyond := Map.ground(past.x, past.z)
		if beyond < 0 or absf(beyond - walker.position.y) > STEP_UP: return false
		y = beyond
	if airborne:
		if y - (walker.position.y) > STEP_UP: return false
		ground_y = y
		jump_h = walker.position.y - y
		# Only land on the way down: just after take-off you're still level with the ground.
		if jump_h <= 0 and jump_v <= 0: touch_down()
		jump_h = maxf(jump_h, 0.0)
		walker.position = Vector3(p.x, ground_y + jump_h, p.z)
		return true
	if y - walker.position.y > STEP_UP: return false
	step_lift = clampf(step_lift + walker.position.y - y, -.8, .8)
	walker.position = Vector3(p.x, y, p.z)
	return true

func can_jump() -> bool:
	return walking and not sea_swim and depth < .55 and inside == "" and not airborne and phase == Phase.SAIL and not through_door and not cleaning.active and sleep_time <= 0 and hud.panel == "" and card_item == ""

func jump() -> void:
	airborne = true
	jump_v = JUMP_SPEED
	jump_h = 0.0
	ground_y = walker.position.y
	land_crouch = 0.0

func touch_down() -> void:
	airborne = false
	jump_h = 0.0
	jump_v = 0.0
	walker.position.y = ground_y
	land_crouch = 1.0

func fly(dt: float) -> void:
	if not airborne: return
	jump_v -= GRAVITY * dt
	jump_h += jump_v * dt
	var below := Map.ground(walker.position.x, walker.position.z)
	if below >= 0: ground_y = below
	if walker.position.y - ground_y + jump_v * dt <= 0 and jump_v < 0: touch_down()
	else: walker.position.y = ground_y + maxf(0.0, jump_h)

func ease_steps(dt: float) -> void:
	step_lift = move_toward(step_lift * exp(-dt * 12), 0.0, dt * .4)

func animate_gait(dt: float) -> void:
	var feet := Vector2(walker.position.x, walker.position.z)
	var moved := feet.distance_to(last_feet)
	last_feet = feet
	if moved > 1.5 or not (walking or on_deck): moved = 0.0
	if depth > .03 and not water_motion.wet: sound(SPLASH,-17)
	water_motion.trail(walker.position+Vector3.UP*depth,walker.basis.z.normalized(),moved,depth>.55,depth)
	var going := strolling and moved > .0004 and not airborne
	walk_amount = move_toward(walk_amount, 1.0 if going else 0.0, dt * (8.0 if going else 5.0))
	run_amount = move_toward(run_amount, 1.0 if running and going else 0.0, dt * 4.0)
	if not airborne: walk_phase = fmod(walk_phase + moved / lerpf(GAIT_CYCLE, RUN_CYCLE, run_amount), 1.0)
	air_pose = move_toward(air_pose, 1.0 if airborne and jump_h > .05 else 0.0, dt * 9.0)
	land_crouch = move_toward(land_crouch, 0.0, dt * 6.0)
	var crouch := sin(PI * land_crouch) * .8 if land_crouch > 0 else 0.0
	var free := (walking or on_deck) and (inside != "" or not rod.visible) and not carrying()
	arms_free = move_toward(arms_free, 1.0 if free else 0.0, dt * 6.0)
	gait.set_shader_parameter("arms_free", arms_free)
	gait.set_shader_parameter("walk_phase", walk_phase)
	gait.set_shader_parameter("walk_amount", walk_amount)
	gait.set_shader_parameter("run_amount", run_amount)
	gait.set_shader_parameter("jump_air", air_pose)
	gait.set_shader_parameter("crouch", crouch)
	walker.get_child(0).position.y = .044 * swim * sin(stroke) + step_lift + gait_drop(walk_phase, walk_amount, run_amount) * (1.0 - air_pose) + crouch_drop(crouch) + run_bounce(walk_phase, walk_amount * run_amount) * (1.0 - air_pose)

static func gait_angles(p: float, run := 0.0) -> Vector2:
	var a := p - .1 - roundf(p - .1)
	var b := p - .72 - roundf(p - .72)
	var walk_g := Vector2(.46 * cos(TAU * p), .25 * exp(-pow(a / .08, 2)) + 1.05 * exp(-pow(b / .14, 2)))
	var c := p - .12 - roundf(p - .12)
	var d := p - .62 - roundf(p - .62)
	var jog := Vector2(.62 * cos(TAU * p) + .12, .5 * exp(-pow(c / .07, 2)) + 1.75 * exp(-pow(d / .17, 2)))
	return walk_g.lerp(jog, run)

static func boot_low(g: Vector2) -> float:
	var knee := Vector2(.77, 0) + Vector2(-.38, .02).rotated(-g.x)
	var ankle := knee + Vector2(-.29, -.02).rotated(g.y - g.x)
	var pitch := g.y - g.x
	return ankle.x - .09 * cos(pitch) - .17 * absf(sin(pitch))

static func foot_low(p: float, amount: float, run := 0.0) -> float:
	return boot_low(gait_angles(p, run) * amount)

static func gait_drop(p: float, amount: float, run := 0.0) -> float:
	if amount < .001: return 0.0
	return foot_low(0.25, 0.0) - minf(foot_low(p, amount, run), foot_low(fmod(p + .5, 1.0), amount, run))

static func crouch_drop(crouch: float) -> float:
	if crouch < .001: return 0.0
	return boot_low(Vector2.ZERO) - boot_low(Vector2(.45, .95) * crouch)

static func run_bounce(p: float, amount: float) -> float:
	return amount * .07 * maxf(0.0, sin(TAU * 2.0 * (p - .12)))

# ---------------------------------------------------------------- fishing
func cast_spot() -> Variant:
	if aimed:
		aimed = false
		return aim_point
	var base := actor().position
	var yaw := walker.rotation.y - PI / 2 if walking or on_deck else boat.rotation.y
	for angle in [0, .5, -.5, 1.1, -1.1, 1.7, -1.7, PI, 2.4, -2.4]:
		for distance in [6.0, 8.0, 4.0, 2.8]:
			var spot := Vector3(base.x + cos(yaw + angle) * distance, .02, base.z - sin(yaw + angle) * distance)
			if Map.castable(spot.x, spot.z) and clear_of_boat(spot) and Map.clear_line(base,spot): return spot
	return null

# Where a click lands: the first water or ground along the ray from the camera (the creek and the pond sit high
# above the sea, so a flat plane at sea level would miss them).
func aim_at(screen: Vector2) -> Variant:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var t := 0.0
	while t < 90.0:
		var p := from + dir * t
		if p.y <= Map.surface(p.x, p.z):
			if Map.deck_at(p.x,p.z) > -50 or Map.on_bridge(p.x,p.z): return null
			return Vector3(p.x, 0, p.z)
		t += .2 if t < 30.0 else .5
	return null

func clear_of_boat(spot: Vector3) -> bool:
	var local := boat.to_local(Vector3(spot.x, boat.position.y, spot.z))
	var bow: float = 2.34 * [1.0, 1.18, 1.32][boat_kind]
	return not (local.x > -2.6 and local.x < bow + .45 and absf(local.z) < 1.45)

func start_cast(point: Vector3) -> void:
	if depth > .55 or not Map.castable(point.x,point.z) or not Map.clear_line(actor().position,point): return
	phase = Phase.CAST
	strolling = false
	timer = .86
	cast_from = actor().to_global(tip)
	cast_at = Vector3(point.x, 0.02, point.z)
	var kind := Map.waters(cast_at)
	if kind in ["creek","pond"]: cast_at.y = Map.surface(point.x,point.z) + .02
	var night := day_minutes < 360 or day_minutes > 1140
	target = Catalog.roll(Map.waters(cast_at), night, lure, colour, charm_luck())
	target_size = Catalog.size_roll()
	float_body.position = cast_from
	float_body.show()
	line_mesh.show()
	if walking or on_deck:
		var v := Vector2(cast_at.x - walker.position.x, cast_at.z - walker.position.z)
		walker.rotation.y = atan2(v.x, v.y)

func land_catch() -> void:
	reel.active = false
	float_body.hide()
	line_mesh.hide()
	phase = Phase.LANDED
	land_time = 0.0
	sound(CHIME, -9)
	var kg: float = Catalog.KG[target] * pow(target_size, 3)
	var first: bool = counts[target] == 0
	counts[target] += 1
	var record: bool = kg > biggest[target]
	if first: gain_xp(XP_NEW_FISH)
	elif record: gain_xp(XP_RECORD)
	if record:
		biggest[target] = kg
		biggest_lure[target] = lure
	release_catch = cooler_full()
	if release_catch:
		toast("Cooler full  ·  The %s swam away." % Catalog.NAMES[target], 4.0)
	else:
		add_catch({"id":target,"kg":kg,"star":favorites[target]},0)
		if supper >= 0:
			var index: int = SUPPERS[supper].find(target)
			if index >= 0 and portions[index] == 0: portions[index] = 1
		var line := "%s  ·  %s" % [Catalog.NAMES[target], Catalog.weight_text(kg)]
		if first: line = "New in your journal!  " + line
		elif record and counts[target] > 1: line += "  ·  Your biggest!"
		toast(line, 4.0)
	land_at = cast_at
	if walking and not release_catch:
		land_at = walker.position
		for angle in [0., PI, PI*.5, -PI*.5]:
			var p := walker.position + Vector3.RIGHT.rotated(Vector3.UP, walker.rotation.y + angle)*.83
			p.y = Map.ground(p.x, p.z)
			if p.y > 0 and absf(p.y-walker.position.y) < .45:
				land_at = p
				break
		land_at.y += .105
	land_from = prize.global_position
	water_motion.burst(land_from+Vector3.UP*.25,.87,10)
	save_game()

func finish(message: String) -> void:
	phase = Phase.SAIL
	if message != "": toast(message, 2.5)
	float_body.hide()
	line_mesh.hide()
	reel.active = false
	if is_instance_valid(prize): prize.queue_free()
	prize = null

func animate_landed(dt: float) -> void:
	land_time += dt
	var t := clampf(land_time / .86, 0, 1)
	if not walking and not release_catch:
		land_at = boat.to_global(Vector3(-.61, .34, .23))
	# Clear the pier vertically before swinging a catch across the planks.
	var at := land_from.lerp(land_at,t) + Vector3.UP * (7.2*t*(1-t))
	if not release_catch and walking and Map.deck_at(land_at.x,land_at.z) > -50:
		at = land_from.lerp(land_at,smoothstep(.36,1.,t))
		at.y = lerpf(land_from.y,land_at.y,smoothstep(0.,.42,t)) + 1.15*sin(PI*t)
	prize.rotation.y += dt * (2.6 if t < 1 else .5)
	if release_catch:
		prize.position = at
		if t >= 1:
			sound(SPLASH, -10)
			finish("")
		return
	var hop := clampf((land_time-.86)/.46,0,1)
	var into := smoothstep(1.32, 1.8, land_time)
	var cooler_at := walker.to_global(Vector3(0, 1.35, -.45)) if walking else boat_cooler.global_position + Vector3.UP*.35
	at.y += .2*absf(sin(hop*TAU))*(1-hop)
	prize.position = at.lerp(cooler_at,into) + Vector3.UP*.38*sin(PI*into)
	if target not in Catalog.FLAT: prize.rotation.x = smoothstep(.5,1.,t)*1.45 - .5*sin(hop*TAU)
	prize.scale = Vector3.ONE * Catalog.SIZE[target] * target_size * (1.0 - .95 * into)
	if land_time >= 1.8: finish("")

# ---------------------------------------------------------------- the frame
func _physics_process(dt: float) -> void:
	if inside != "" and inside != "shack":
		shops[inside].hovered = shops[inside].item_at(camera, mouse_at) if not through_door else -1
		if card_item != "" and card_shop == inside: shops[inside].hovered = shops[inside].ids.find(card_item)
	if hud.title_open:
		world.animate(dt)
		return
	clock += dt
	update_world(dt)
	if grill_fish >= 0:
		grill.advance(dt)
		hud.queue_redraw()
		return
	world.animate(dt)
	if cleaning.active:
		cleaning.advance(dt)
		strolling = false
		walker.hide()
		rod.hide()
		line_mesh.hide()
		return
	timer -= dt
	var tap := taps
	taps = false
	var holding := (Input.is_action_pressed("ui_select") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) and hud.panel == ""
	var old_boat := boat.position
	var heading_before := boat.rotation.y
	var bow := boat.global_basis.x
	var swell_phase := boat.position.x*.85+boat.position.z*.76+clock*.95
	boat.position.y = .028*sin(swell_phase)+.018*sin(boat.position.z*1.18-clock*1.28)
	boat.rotation.z = pitch + .021*cos(swell_phase)*(.85*bow.x+.76*bow.z)
	boat.rotation.x = heel + .021*sin(clock*1.9+.3)
	if transfer != Transfer.NONE: advance_transfer(dt)
	elif on_deck: deck_walk(dt)
	update_depth(dt)
	angler.rotation.x = .025 * sin(clock * 1.9) - (.07 if phase == Phase.REEL else 0.0)
	tip = Vector3(.85, 2.18, 1.52) if walking or on_deck else Vector3(1.48, 1.85, .90)
	var bend := .14
	seated_paint.set_shader_parameter("cast_lift", 0)
	gait.set_shader_parameter("cast_lift", 0)
	if phase == Phase.CAST:
		var wind := sin(PI * clampf((.86 - timer) / .39, 0, 1))
		tip += Vector3(-.4 * wind, .94 * wind, -1.5 * wind) if walking or on_deck else Vector3(-1.93 * wind, .94 * wind, -.38 * wind)
		seated_paint.set_shader_parameter("cast_lift", wind)
		gait.set_shader_parameter("cast_lift", wind)
	elif phase == Phase.REEL:
		tip.y -= tension * .48
		bend += tension * .29
	var hand := Vector3(.05, 1.06, .36) if walking or on_deck else Vector3(.04, .92, .26)
	draw_rod(hand, Vector3(0, bend, 0))
	animate_gait(dt)
	animate_sleep(dt)
	if phase != Phase.SAIL: speed = move_toward(speed, 0, dt * 2)
	var free := hud.panel == "" and card_item == "" and inside == "" and not through_door and not launching
	match phase:
		Phase.SAIL:
			if transfer == Transfer.NONE:
				if walking:
					walk(dt)
					fly(dt)
					ease_steps(dt)
				elif not launching and not on_deck: navigate(dt)
			if tap and free and active_slot == Slot.ROD and not airborne and depth < .55:
				var point: Variant = cast_spot()
				if point != null: start_cast(point)
				else: toast("Move closer to the water", 2.0)
		Phase.CAST:
			var t := clampf((.56 - timer) / .56, 0, 1)
			if t == 0: cast_from = actor().to_global(tip)
			float_body.position = cast_from.lerp(cast_at, t) + Vector3.UP * sin(t * PI) * 2.05
			if timer <= 0:
				phase = Phase.WAIT
				water_motion.burst(cast_at,1.,14)
				sound(SPLASH, -6)
				timer = randf_range(1.4, 3.2)
		Phase.WAIT:
			float_body.position.y = cast_at.y + .005 + .065 * sin(clock * 4)
			if movement().length() > .3: finish("Reeled in")
			elif timer <= 0:
				phase = Phase.BITE
				water_motion.burst(cast_at,.57,5)
				sound(NIBBLE, -9)
				timer = 3.5
		Phase.BITE:
			float_body.position.y = cast_at.y - .11 + .055 * sin(clock * 17)
			if tap or holding:
				phase = Phase.REEL
				var widen: float = grip() / pow(target_size, .8)
				reel.begin(target, Catalog.RANK[target], Catalog.FIGHT[target], widen)
				tension = .30
				hud.panel = ""
				prize = world.painted(Catalog.MODELS[target], true)
				add_child(prize)
				prize.scale = Vector3.ONE * Catalog.SIZE[target] * target_size
				if target in Catalog.FLAT: prize.get_child(0).rotation.x = PI / 2
			elif timer <= 0: finish("The fish slipped away")
		Phase.REEL:
			reel.advance(dt, holding)
			tension = lerpf(tension, .45 if reel.on_target else .81, 1. - exp(-dt * 3.))
			if reel.on_target and clock > next_tick:
				sound(CLICK, -20)
				next_tick = clock + .32
			hud.queue_redraw()
			# Keep a clear patch of water for the final lift. Stop short of
			# pilings and banks, even when the fish darts sideways.
			var landing := cast_at
			for step in range(1,17):
				var q := cast_at.lerp(actor().position,step*.05)
				if not Map.castable(q.x,q.z) or not clear_of_boat(q): break
				landing = q
			var sway := Vector3(cos(reel.fish_angle) * .72, 0, sin(reel.fish_angle) * .38)
			var center := cast_at.lerp(landing,reel.progress)
			var dart := center + sway * (1.-reel.progress)
			float_body.position = dart if Map.castable(dart.x,dart.z) and clear_of_boat(dart) and Map.clear_line(actor().position,dart) else center
			float_body.position.y = Map.surface(float_body.position.x,float_body.position.z)+.02
			prize.position = float_body.position + Vector3(0, -.25, 0)
			prize.rotation.y = lerp_angle(prize.rotation.y, PI + sin(reel.fish_angle) * .66, 1. - exp(-dt * 4.))
			if reel.escaped(): finish("The fish slipped the hook")
			elif reel.progress >= 1.0: land_catch()
		Phase.LANDED:
			animate_landed(dt)
	if phase in [Phase.CAST, Phase.WAIT, Phase.BITE, Phase.REEL]:
		var slack := Vector3.DOWN * (.03 if phase == Phase.REEL else .24)
		if walking and Map.deck_at(walker.position.x,walker.position.z) > -50:
			slack = Vector3.UP*.42
		draw_cord(line_mesh, actor().to_global(tip), float_body.position + Vector3.UP * .17, slack, .010)
	elif phase == Phase.SAIL and inside == "" and rod.visible:
		line_mesh.show()
		draw_cord(line_mesh, actor().to_global(tip), actor().to_global(tip + Vector3(.02, -.46, .02)), Vector3.RIGHT * .018, .009)
	sync_hands()
	var travel := Vector2(boat.position.x-old_boat.x,boat.position.z-old_boat.z).length()
	var underway := travel > .001 and travel < .5 and not launching
	var rush := minf(1.,travel/(dt*5.)) if underway else 0.
	var turn := wrapf(boat.rotation.y-heading_before,-PI,PI)/dt
	heel = lerpf(heel,clampf(turn*.022*rush,-.11,.11),1.-exp(-dt*5.))
	pitch = lerpf(pitch,.044*rush + .055*(rush-stern_speed),1.-exp(-dt*4.))
	stern_speed = lerpf(stern_speed,rush,1.-exp(-dt*3.))
	if underway: water_motion.wake(boat,travel,rush)
	water_motion.advance(dt,world.tide)
	world.tide.set_shader_parameter("boat_xz", Vector2(boat.position.x, boat.position.z))
	world.tide.set_shader_parameter("heading", Vector2(cos(boat.rotation.y), -sin(boat.rotation.y)))
	world.tide.set_shader_parameter("speed", stern_speed)
	world.tide.set_shader_parameter("float_active", float(phase in [Phase.WAIT,Phase.BITE,Phase.REEL]))
	world.tide.set_shader_parameter("float_xz", Vector2(float_body.position.x, float_body.position.z))
	update_camera(dt)

# Swimming and showing a catch both need free hands.
func sync_hands() -> void:
	var fishing := phase in [Phase.CAST, Phase.WAIT, Phase.BITE, Phase.REEL, Phase.LANDED]
	var rod_out := inside == "" and not through_door and sleep_time <= 0 and not launching and (fishing or (active_slot == Slot.ROD and phase == Phase.SAIL))
	rod_out = rod_out and transfer == Transfer.NONE and depth < .55 and not carrying()
	rod.visible = rod_out
	walker.visible = (walking or on_deck) and not launching
	if not rod_out: line_mesh.hide()
	carried_cooler.visible = false
	boat_cooler.visible = not walking or sea_swim

func animate_sleep(dt: float) -> void:
	if sleep_time <= 0: return
	sleep_time = maxf(0, sleep_time - dt)
	var pose := smoothstep(0, .72, 4 - sleep_time) * smoothstep(0, .58, sleep_time)
	walker.position = bedside.lerp(Cabin.ORIGIN + Vector3(-1.41, .76, .12), pose)
	walker.rotation = Vector3(-PI * .5 * pose, walker.rotation.y if pose < .01 else 0.0, 0)
	if sleep_time <= 0:
		day_minutes = 420
		walker.position = bedside
		walker.rotation = Vector3.ZERO
		toast("Rested until morning")
		save_game()

func update_world(dt: float) -> void:
	if toast_time > 0:
		toast_time -= dt
		if toast_time <= 0:
			hud.toast = ""
			hud.queue_redraw()
	day_minutes = fmod(day_minutes + dt * 2.4, 1440.0)
	autosave += dt
	if autosave >= 10 and not cleaning.active:
		save_game()
		autosave = 0
	ui_tick -= dt
	if ui_tick > 0: return
	ui_tick = .2
	world.update_light(day_minutes)
	seated_paint.set_shader_parameter("daylight", world.daylight)
	seated_paint.set_shader_parameter("dusk", world.dusk)
	gait.set_shader_parameter("daylight", 1.0 if inside != "" else world.daylight)
	gait.set_shader_parameter("dusk", 0.0 if inside != "" else world.dusk)
	refresh_hud()

func refresh_hud() -> void:
	hud.quest = next_goal()
	hud.time_text = "%02d:%02d" % [int(day_minutes) / 60, int(day_minutes) % 60]
	hud.money = money
	hud.active_slot = active_slot
	hud.load = cooler_load()
	var act := e_action()
	hud.e_label = act[0] if not act.is_empty() else ""
	hud.card = card_text()
	update_favour_marks()
	hud.player_pos = Vector2(actor().position.x, actor().position.z) if inside == "" else Vector2(Map.spot(inside + "_door").x, Map.spot(inside + "_door").z)
	hud.player_heading = (walker.rotation.y if walking or on_deck else boat.rotation.y + PI / 2)
	hud.where = "" if inside != "" else ""
	hud.queue_redraw()
