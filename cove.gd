extends Node3D

const SKIFF = preload("res://assets/marigold_skiff.glb")
const ANGLER = preload("res://assets/angler.glb")
const LAND = preload("res://assets/bellwater_headlands.glb")
const ISLES = preload("res://assets/isles.glb")
const Catalog = preload("res://fish_catalog.gd")
const Harbor = preload("res://harbor.gd")
const HUD = preload("res://hud.gd")
const FISH = Catalog.MODELS
# Hotbar items after the fish: the bread, the water, the rod and the cooler.
const KINDS := Catalog.COUNT
const BREAD := Catalog.BREAD
const WATER := Catalog.WATER
const ROD := Catalog.ROD
const COOLER := Catalog.COOLER
const Cleaning = preload("res://cleaning.gd")
const BOAT_MODELS = [preload("res://assets/marigold_skiff.glb"),preload("res://assets/puffin.glb"),preload("res://assets/kittiwake.glb")]
# The cooler rides on the skiff, goes with you ashore, and is set down beside you when the rod comes out.
enum Stow { BOAT, CARRIED, GROUND }
const SPECIES = Catalog.NAMES
const SHOALS = [Vector3(-17,0,3),Vector3(-8,0,-14),Vector3(18,0,-15),Vector3(32,0,6),Vector3(-44,0,17),Vector3(4,0,36),Vector3(52,0,-25),Vector3(-45,0,-38)]
enum Phase { SAIL, CAST, WAIT, BITE, REEL, LANDED }
var phase := Phase.SAIL
var boat := Node3D.new()
var angler := Node3D.new()
var camera := Camera3D.new()
var frame := Vector3.ZERO
var view_yaw := 0.0
var view_pitch := 0.0
# Holding right click and moving turns the camera; a right click that hardly moves eats or drinks instead.
var look_pending := false
var look_distance := 0.0
# Where the mouse last was.
var mouse_at := Vector2.ZERO
var camera_distance := 1.0
const STEP_UP := .65
var step_lift := 0.0
# The walk cycle: legs swing from the hip and bend at the knee, the body dips onto each foot (see paint.gdshader).
# The phase moves with the ground covered, one full cycle (two steps) per GAIT_CYCLE metres, so feet don't skate.
# Walking covers about 1.05 m a cycle; running, with its longer stride and a moment in the air, about 1.9 m.
const GAIT_CYCLE := 1.05
const RUN_CYCLE := 1.9
const WALK_SPEED := 2.2
const RUN_SPEED := 3.9
var strolling := false
# Shift (or the thumbstick pushed to its edge) runs; the gait blends from the walk into the run.
var running := false
var run_amount := 0.0
# Jumping: height above the ground under you, rising speed, the ground's height there, and a short crouch on landing.
const JUMP_SPEED := 4.3
const GRAVITY := 15.0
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
var camera_pull := 1.0
var tide := ShaderMaterial.new()
var hud := HUD.new()
var float_body := Node3D.new()
var rod: MeshInstance3D
var line_mesh: MeshInstance3D
var tip := Vector3.ZERO
var cast_from := Vector3.ZERO
var cast_at := Vector3.ZERO
var prize: Node3D
var swimmers: Array[Node3D] = []
var gulls: Array[Node3D] = []
var counts: Array = []
var hold: Array = []
# Cleaned fish in the cooler: scaled whole fish, and filleted fish (each one a set of portions).
var scaled: Array = []
var fillets: Array = []
# Bought once and kept: baits (one may be on the hook, or none), cooler and boat upgrades.
var baits_owned := [false,false,false]
var bait := -1
var coolers_owned := [true,false,false]
var cooler_kind := 0
var boats_owned := [true,false,false]
var boat_kind := 0
# Rods: Grandad's to start, then each one bought in turn. The one in use widens the reel bar.
var rods_owned := [true,false,false,false]
var rod_kind := 0
var hull: Node3D
var moored: Array[Node3D] = []
# Which shop is open: "" for none, or market, boatyard, tackle or fishhouse.
var shop := ""
var cleaning := Cleaning.new()
var walker := Node3D.new()
var walking := false
var cooler_place := Stow.BOAT
# Open to take fish out; the camera leans in over it while it is open.
var cooler_open := false
var cooler_focus := 0.0
var island := 0
var trading: bool:
	get: return shop!=""
var money := 12
var food := 0
var bottles := 0
var day_minutes := 525.0
var autosave := 0.0
var ui_tick := 0.0
var reel := preload("res://circle_reel.gd").new()
var touch := preload("res://touch.gd").new()
var aimed := false
var aim_point := Vector3.ZERO
var sunlight := DirectionalLight3D.new()
const Cabin = preload("res://cabin.gd")
var cabin := Cabin.new()
var inside := false
# The tackle shop's room. Inside it `inside` is true as well, so the rod and the boat stay out of reach.
const TackleRoom = preload("res://tackle_room.gd")
var tackle_room := TackleRoom.new()
var in_tackle := false
var tackle_door: Node3D
var through_door := false
var turn_from := 0.0
var toast_time := 0.0
var card_item := -1
# The fish buyer at the fish house, under the canopy beside the bench.
const BUYER := Vector3(62.3,1.7,-71.0)
var deck:=preload("res://boat_deck.gd").new()
var companion:=Node3D.new()
var cat_awake:Node3D
var cat_asleep:Node3D
var pocket: Array=[]
var slots: Array=[-1,-1,-1,-1,-1,-1,-1,-1,-1,-1]
var active_slot:=-1
var held:Node3D
var shown_item:=-1
# The fish under the left button: from your hand, from its hotbar slot, or a loose one off the deck or the ground.
enum Grip { HAND, SLOT, LOOSE }
var press_item:=-1
var press_from:=Grip.HAND
var press_model:Node3D
var press_at:=Vector2.ZERO
var dragging:=false
var eating_prop:Node3D
var use_time:=0.0
var eating:=false
var sleep_time:=0.0
var bedside:=Vector3.ZERO
var seated_paint: ShaderMaterial
var meal_actor:Node3D
var outdoor_environment: Environment
var sky_mat := ShaderMaterial.new()
var gait := ShaderMaterial.new()
var lamps: Array[MeshInstance3D] = []
# Townsfolk in the square: [node, radius, speed, angle] for those strolling round the fountain.
var strollers: Array = []
# The lighthouse beam turning over the bay at night, and Grandad's fire on Pine Key.
var beam_pivot := Node3D.new()
var campfire: MeshInstance3D
var stroll_paint := ShaderMaterial.new()
const SQUARE_CENTER := Vector3(66,1.7,-93)
var market_message := ""
var logbook := ConfigFile.new()
var clock := 0.0
var timer := 0.0
var target := 0
var tension := 0.0
var speed := 0.0
var note := ""
var taps := false
var mat_cache := {}
var audio := AudioStreamPlayer.new()
var next_tick := 0.0
const SPLASH = preload("res://assets/audio/splash.wav")
const NIBBLE = preload("res://assets/audio/bite.wav")
const CLICK = preload("res://assets/audio/reel.wav")
const CHIME = preload("res://assets/audio/land.wav")
# Outdoors the camera sees the far headlands, and far enough to keep the sea floor under the water until it settles.
const OUTDOOR_FAR := 1600.0
const INDOOR_FAR := 185.0
# The tackle shop door: from its hinge to the middle of the doorway (the hinge sits in from the side, see town_bay.py).
const DOOR_MID := .43

func sound(sample: AudioStream, volume: float) -> void:
	audio.stream = sample
	audio.volume_db = volume
	audio.play()

func paint(color: String) -> StandardMaterial3D:
	if not mat_cache.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		mat_cache[color] = mat
	return mat_cache[color]

func sea_ring(inner: float, outer: float) -> ArrayMesh:
	var corners := PackedVector3Array()
	for half in [inner,outer]:
		for c in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			corners.append(Vector3(c.x,0,c.y)*half)
	var faces := PackedInt32Array()
	for i in 4:
		var j := (i+1)%4
		faces.append_array([i,j,j+4,i,j+4,i+4])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_INDEX] = faces
	var ring := ArrayMesh.new()
	ring.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return ring

func mesh_node(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	return node

func bead(parent: Node3D, pos: Vector3, size3: Vector3, color: String) -> MeshInstance3D:
	var geo := SphereMesh.new()
	geo.radius = 1
	geo.height = 2
	geo.radial_segments = 10
	geo.rings = 5
	var node := mesh_node(parent,geo,paint(color))
	node.position = pos
	node.scale = size3
	return node

func cord(parent: Node3D, color: String) -> MeshInstance3D:
	var node := mesh_node(parent,ImmediateMesh.new(),paint(color))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func draw_cord(node: MeshInstance3D, a: Vector3, b: Vector3, bow: Vector3, width: float) -> void:
	var mesh: ImmediateMesh = node.mesh
	mesh.clear_surfaces()
	var side := (b-a).cross(camera.global_position-node.to_global((a+b)*.5)).normalized()*width
	# The rod is in boat space. Give it thickness from every camera angle.
	if node==rod: side = Vector3.RIGHT*width
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 13:
		var t := i/12.0
		var p := a.lerp(b,t)+bow*(4*t*(1-t))
		mesh.surface_add_vertex(p-side)
		mesh.surface_add_vertex(p+side)
	mesh.surface_end()

func painted(scene: PackedScene, swimming := false) -> Node3D:
	var root: Node3D = scene.instantiate()
	var nodes := root.find_children("*","MeshInstance3D",true,false)
	if root is MeshInstance3D: nodes.append(root)
	var key := "fish_paint" if swimming else "boat_paint"
	if not mat_cache.has(key):
		var material := ShaderMaterial.new()
		material.shader = preload("res://assets/paint.gdshader")
		material.set_shader_parameter("swimming",swimming)
		mat_cache[key] = material
	for item in nodes:
		item.material_override = mat_cache[key]
	return root

func _ready() -> void:
	add_child(audio)
	add_child(cabin)
	cabin.hide()
	add_child(tackle_room)
	tackle_room.hide()
	var coast := painted(LAND)
	add_child(coast)
	coast.scale = Harbor.SCALE
	camera_solid(coast)
	var mirrored: Node3D = painted(LAND)
	add_child(mirrored)
	mirrored.scale = Harbor.SCALE*Vector3(1,-1,1)
	for child in mirrored.find_children("*","MeshInstance3D",true,false):
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The water lets this floor show through; it must reach past every sight line until the far water settles, or the sea seams where it ends.
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(3200,3200)
	mesh_node(self,floor_mesh,paint("347780")).position.y = -18
	paint("347780").shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ocean := PlaneMesh.new()
	ocean.size = Vector2(320,320)
	ocean.subdivide_width = 120
	ocean.subdivide_depth = 120
	tide.shader = preload("res://assets/tide.gdshader")
	var surface := mesh_node(self,ocean,tide)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Calm open water from under the detailed sea out to the horizon, so the far headlands stand in the sea.
	mesh_node(self,sea_ring(150,2000),tide).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sun := sunlight
	add_child(sun)
	sun.rotation_degrees = Vector3(-46,-39,0)
	sun.light_color = Color("#fff0d8")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 52
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	sky_mat.shader = preload("res://assets/sky.gdshader")
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e0ebf3")
	env.ambient_light_energy = .75
	add_child(camera)
	outdoor_environment=env
	camera.environment = env
	camera.fov = 46
	camera.far = OUTDOOR_FAR
	# A slightly farther near plane keeps depth precise across the 1.6 km view (web GPUs often have 16-bit depth).
	camera.near = .1
	add_child(boat)
	hull=painted(SKIFF)
	boat.add_child(hull)
	build_town()
	boat.add_child(angler)
	angler.add_child(painted(ANGLER))
	angler.scale = Vector3.ONE*.70
	angler.position.y = .19
	add_child(walker)
	walker.add_child(painted(preload("res://assets/walker.glb")))
	gait=mat_cache["boat_paint"].duplicate()
	for part in walker.find_children("*","MeshInstance3D",true,false):
		part.material_override=gait
	walker.scale = Vector3.ONE*.72
	walker.hide()
	var vendor := painted(preload("res://assets/fishmonger.glb"))
	add_child(vendor)
	vendor.position = Vector3(-35.0,2.95,-18.55)
	vendor.scale = Vector3.ONE*.76
	# The lettering sits on the front face of the hanging plank.
	for i in 4:
		var wares:=painted(preload("res://assets/bread.glb") if i<2 else preload("res://assets/water_flask.glb"))
		add_child(wares)
		wares.position=Vector3(-36.35+i*.60,4.05 if i<2 else 3.92,-17.84)
		wares.rotation.y=.13*i
	var lettering:=Label3D.new()
	lettering.text="MERCHANT"
	lettering.font=preload("res://assets/type/LiberationSerif-BoldItalic.ttf")
	lettering.font_size=90
	lettering.pixel_size=.0082
	lettering.outline_size=0
	lettering.modulate=Color("#ffe2a0")
	lettering.position=Vector3(-14.05*2.5,3.109*1.9,-6.979*2.5)
	add_child(lettering)
	# Fixed harbor lamps remain visible across the water after dusk.
	for p in [Vector3(-35,5.23,-17.7),Vector3(-27.24,5.42,-18.86),Vector3(-31.53,2.54,-.3),Vector3(25,2.54,-15.25),Vector3(42.5,2.54,30.50)]:
		var lamp:=bead(self,p,Vector3(.095,.14,.095),"ffd68d")
		lamps.append(lamp)
	var beacon:=bead(self,Vector3(25,(2.84+4.91)*1.9,-12.7*2.5),Vector3(1.33,.51,1.33),"ffd68d")
	lamps.append(beacon)
	build_isles()
	var glass:=paint("ffd68d")
	glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	boat.position = Harbor.berth(0)+Vector3(1.0,0,.6)
	boat.rotation.y = -.30
	frame = boat.position
	update_camera(1)
	rod = cord(boat,"69432c")
	line_mesh = cord(self,"f4e3b7")
	for color in ["69432c","f4e3b7"]:
		paint(color).cull_mode = BaseMaterial3D.CULL_DISABLED
		paint(color).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(float_body)
	bead(float_body,Vector3(0,.045,0),Vector3(.09,.12,.09),"f8ddac")
	bead(float_body,Vector3(0,.14,0),Vector3(.084,.085,.084),"e55e3e")
	bead(float_body,Vector3(0,.26,0),Vector3(.023,.095,.023),"f6be59")
	float_body.hide()
	for i in SHOALS.size():
		for j in 5:
			var fish: Node3D = painted(FISH[i],true)
			add_child(fish)
			var s := .53+j*.068+i*.035
			fish.scale = Vector3.ONE*s
			swimmers.append(fish)
	for i in 7:
		var bird := Node3D.new()
		add_child(bird)
		bead(bird,Vector3.ZERO,Vector3(.17,.09,.30),"f8ecd1")
		for side in [-1,1]:
			var wing := Node3D.new()
			bird.add_child(wing)
			bead(wing,Vector3(side*.28,.07,.035),Vector3(.37,.045,.12),"f6e8ce")
			var end := bead(wing,Vector3(side*.60,.11,.13),Vector3(.17,.032,.085),"535e63")
			end.rotation.y = -side*.40
		bird.scale = Vector3.ONE*.49
		gulls.append(bird)
	boat.add_child(deck)
	deck.setup(painted,gulls[0])
	deck.changed.connect(deck_changed)
	boat.add_child(companion)
	cat_awake=painted(preload("res://assets/cat_tabby.glb"))
	cat_asleep=painted(preload("res://assets/cat_curled.glb"))
	companion.add_child(cat_awake)
	companion.add_child(cat_asleep)
	seated_paint=mat_cache["boat_paint"].duplicate()
	for part in angler.find_children("*","MeshInstance3D",true,false): part.material_override=seated_paint
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud.reel=reel
	canvas.add_child(hud)
	add_child(cleaning)
	cleaning.setup(self,canvas)
	# Touch controls go on top of everything; they stay hidden until the screen is touched.
	touch.game=self
	touch.hud=hud
	canvas.add_child(touch)
	logbook.load("user://journal.cfg")
	for record in [counts,hold,pocket,scaled,fillets]: record.resize(KINDS)
	for i in SPECIES.size():
		pocket[i]=maxi(0,logbook.get_value("pocket",SPECIES[i],0))
		counts[i] = logbook.get_value("catch",SPECIES[i],0)
		hold[i] = logbook.get_value("hold",SPECIES[i],0)
		scaled[i] = logbook.get_value("scaled",SPECIES[i],0)
		fillets[i] = logbook.get_value("fillets",SPECIES[i],0)
	var gear:Dictionary=logbook.get_value("harbor","gear",{})
	for key in ["baits_owned","coolers_owned","boats_owned","rods_owned"]:
		var saved:Array=gear.get(key,[])
		if saved.size()==get(key).size(): set(key,saved.duplicate())
	rods_owned[0]=true
	set_rod(clampi(gear.get("rod",0),0,Catalog.RODS.size()-1))
	bait=clampi(gear.get("bait",-1),-1,2)
	if bait>=0 and not baits_owned[bait]: bait=-1
	set_cooler(clampi(gear.get("cooler",0),0,2))
	set_boat(clampi(gear.get("boat",0),0,2))
	deck.restore(logbook.get_value("harbor","loose_fish",[]))
	money = logbook.get_value("harbor","coins",12)
	# No more hunger or thirst: bread and water are gone from the satchel.
	food = 0
	bottles = 0
	day_minutes = logbook.get_value("harbor","time",525.0)
	var saved_boat: Vector3 = logbook.get_value("harbor","boat",boat.position)
	if Harbor.water(saved_boat,.7): boat.position=saved_boat
	boat.rotation.y=logbook.get_value("harbor","heading",boat.rotation.y)
	island=clampi(logbook.get_value("harbor","island",0),0,Harbor.NAMES.size()-1)
	var feet: Vector3=logbook.get_value("harbor","feet",Harbor.dock(island))
	if logbook.get_value("harbor","ashore",false) and Harbor.ground(feet,island)>=0:
		set_ashore(true,feet)
		if island==0 and logbook.get_value("harbor","indoors",false):
			var location: Vector3=logbook.get_value("harbor","room_position",Cabin.ENTRY)
			enter_home(location if Cabin.walkable(location) else Cabin.ENTRY)
	var saved_slots:Array=logbook.get_value("harbor","slots",[])
	# Older saves had fewer fish (8, then 20), so the bread, water, rod and cooler came right after them.
	var old_kinds:int=logbook.get_value("harbor","item_kinds",8)
	if saved_slots.size()==10:
		for i in 10:
			var id:=int(saved_slots[i])
			if id>=old_kinds: id+=KINDS-old_kinds
			if id>=0 and id<=COOLER and not slots.has(id) and item_counts()[id]>0: slots[i]=id
	active_slot=clampi(logbook.get_value("harbor","equipped",-1),-1,9)
	refresh_slots()
	frame=actor().position
	hud.counts = counts
	hud.hold = hold
	update_world(0)

func actor() -> Node3D:
	return walker if walking else boat

func save_game() -> void:
	for i in counts.size():
		logbook.set_value("catch",SPECIES[i],counts[i])
		logbook.set_value("hold",SPECIES[i],hold[i])
		logbook.set_value("pocket",SPECIES[i],pocket[i])
		logbook.set_value("scaled",SPECIES[i],scaled[i])
		logbook.set_value("fillets",SPECIES[i],fillets[i])
	var state := {"coins":money,"time":day_minutes,"boat":boat.position,"slots":slots,"equipped":active_slot,"loose_fish":deck.records,"heading":boat.rotation.y,"ashore":walking,"island":island,"feet":(Harbor.TACKLE if in_tackle else Harbor.HOME) if inside else walker.position,"indoors":inside and not in_tackle,"room_position":(bedside if sleep_time>0 else walker.position)-Cabin.ORIGIN if inside else Cabin.ENTRY,"item_kinds":KINDS,"gear":{"baits_owned":baits_owned,"bait":bait,"coolers_owned":coolers_owned,"cooler":cooler_kind,"boats_owned":boats_owned,"boat":boat_kind,"rods_owned":rods_owned,"rod":rod_kind}}
	for key in state: logbook.set_value("harbor",key,state[key])
	logbook.save("user://journal.cfg")

func update_world(dt: float) -> void:
	if toast_time>0:
		toast_time-=dt
		if toast_time<=0:
			hud.toast=""
			hud.queue_redraw()
	day_minutes=fmod(day_minutes+dt*2.4,1440.0)
	autosave+=dt
	if autosave>=10:
		save_game()
		autosave=0
	ui_tick-=dt
	if ui_tick>0: return
	ui_tick=.20
	var daylight := smoothstep(-.28,.27,sin((day_minutes-360)*TAU/1440))
	var dusk := (1.0-absf(2.0*daylight-1.0))
	for mat in [sky_mat,tide,gait,stroll_paint,seated_paint,mat_cache["boat_paint"],mat_cache["fish_paint"]]:
		mat.set_shader_parameter("daylight",daylight)
		mat.set_shader_parameter("dusk",dusk)
	for lamp in lamps: lamp.visible=daylight<.48
	beam_pivot.visible=daylight<.4
	sunlight.light_energy=.15+.85*daylight
	outdoor_environment.ambient_light_energy=.34+.41*daylight
	hud.player_pos=Vector2(Harbor.TACKLE.x,Harbor.TACKLE.z) if in_tackle else Vector2(Harbor.HOME.x,Harbor.HOME.z) if inside else Vector2(actor().position.x,actor().position.z)
	if inside: gait.set_shader_parameter("daylight",1.0)
	hud.time_text="%02d:%02d" % [int(day_minutes)/60,int(day_minutes)%60]
	hud.money=money
	hud.can_consume=phase==Phase.SAIL and sleep_time<=0 and use_time<=0
	hud.shop=trading
	hud.shop_note=market_message
	hud.cargo_value=cargo_value()
	hud.shop_title=shop_title()
	hud.shop_rows=shop_rows()
	hud.bait=bait
	hud.has_bait=baits_owned.has(true)
	hud.room=Catalog.COOLER_ROOM[cooler_kind]
	hud.cooler_kind=cooler_kind
	hud.e_cue=e_ready()
	hud.card=card_text()
	hud.coins_text="%d coins" % money
	hud.q_cue=walking and not inside and cooler_place==Stow.CARRIED and phase==Phase.SAIL and not cleaning.active
	hud.load=cooler_load()
	deck.fill(hold,scaled,fillets)
	refresh_slots()
	hud.queue_redraw()

func cargo_value() -> int:
	var value := 0
	for i in hold.size(): value+=roundi((hold[i]+scaled[i]*Catalog.SCALED_PRICE+fillets[i]*Catalog.FILLET_PRICE)*Catalog.PRICE[i])
	return value

# Every fish in the cooler takes a place, whole, scaled or filleted.
func cooler_load() -> int:
	var total:=0
	for i in KINDS: total+=hold[i]+scaled[i]+fillets[i]
	return total

func cooler_full() -> bool:
	return cooler_load()>=Catalog.COOLER_ROOM[cooler_kind]

func refresh_slots() -> void:
	var qty:=item_counts()
	for i in slots.size():
		var id:int=slots[i]
		if id>=0 and qty[id]<=0:
			slots[i]=-1
			if active_slot==i: active_slot=-1
	# The rod and the cooler always find room first.
	for id in [ROD,COOLER,BREAD,WATER]+range(KINDS):
		if qty[id]>0 and not slots.has(id) and slots.has(-1):
			slots[slots.find(-1)]=id
	hud.slots=slots
	hud.quantities=qty
	hud.active_slot=active_slot
	hud.queue_redraw()

func item_counts() -> Array:
	var qty:=pocket.duplicate()
	qty.append_array([food,bottles,1,int(cooler_place==Stow.CARRIED)])
	return qty

# A new kind of fish needs a free slot, and one more stays free for the cooler while it rides on the skiff.
func room_for(id:int) -> bool:
	return slots.has(id) or slots.count(-1)>=(1 if cooler_place==Stow.CARRIED else 2)

func equipped() -> int:
	return int(slots[active_slot]) if active_slot>=0 else -1

func near_skiff() -> bool:
	return not inside and (not walking or walker.position.distance_to(boat.position)<4.8)

func near_cooler() -> bool:
	if inside: return false
	if cooler_place==Stow.BOAT: return not walking
	if cooler_place==Stow.GROUND: return walking and walker.position.distance_to(deck.cooler.global_position)<4.8
	return false

func handling() -> bool:
	return not cleaning.active and phase in [Phase.SAIL,Phase.LANDED] and not trading and not hud.show_book and not hud.chart and sleep_time<=0 and use_time<=0

# A loose fish on the skiff is in reach from on board or beside it; one on the ground, from a few steps away.
func can_reach(index:int) -> bool:
	if inside or index<0 or index>=deck.records.size(): return false
	if deck.on_ground(index): return walking and walker.position.distance_to(deck.records[index].at)<4.8
	return near_skiff()

# Fish go in the cooler when it is beside you or in your arms.
func can_store() -> bool:
	return (cooler_place==Stow.CARRIED or near_cooler()) and not cooler_full()

func store(id:int, from:Vector3) -> void:
	if cooler_full():
		note="Your cooler is full"
		timer=1.5
		return
	hold[id]+=1
	deck.settle_fish(id,from)
	refresh_slots()
	deck_changed("Put a "+SPECIES[id]+" in the cooler")

# A click on a loose fish puts it straight in the cooler; only with the cooler far away does it come to hand.
func stow_loose(index:int) -> bool:
	if not handling() or not can_reach(index): return false
	var id:=int(deck.records[index].species)
	var from:=deck.models[index].global_position
	if can_store():
		deck.take_fish(index)
		store(id,from)
		return true
	if not room_for(id):
		note="Your hands are full"
		return false
	deck.take_fish(index)
	pocket[id]+=1
	refresh_slots()
	active_slot=slots.find(id)
	refresh_slots()
	note="Holding "+SPECIES[id]
	if phase==Phase.SAIL: timer=1.5
	save_game()
	return true

# One fish of a kind comes out of the open cooler into your hand.
func take_out(id:int) -> void:
	if id<0 or hold[id]<=0: return
	if not room_for(id):
		note="Your hands are full"
		timer=1.5
		return
	hold[id]-=1
	pocket[id]+=1
	refresh_slots()
	active_slot=slots.find(id)
	refresh_slots()
	deck.fill(hold)
	deck_changed("Took a "+SPECIES[id]+" out")

func sync_hand() -> void:
	var id:=equipped()
	var parent:Node3D=walker if walking else angler
	var free_hands:=phase in [Phase.SAIL,Phase.LANDED] and sleep_time<=0 and use_time<=0
	var visible_item:=id>=0 and id<ROD and free_hands
	if visible_item:
		if shown_item!=id or not is_instance_valid(held):
			if is_instance_valid(held): held.queue_free()
			var scene:PackedScene=FISH[id] if id<KINDS else preload("res://assets/bread.glb") if id==BREAD else preload("res://assets/water_flask.glb")
			held=painted(scene)
			parent.add_child(held)
			shown_item=id
		if held.get_parent()!=parent: held.reparent(parent,false)
		held.scale=Vector3.ONE*(.71 if id<KINDS else 1.0)
		held.position=Vector3(.05,1.06,.50)
		held.rotation=Vector3(.10,-.16,.08) if id<KINDS else Vector3.ZERO
		held.visible=true
		if dragging and press_from!=Grip.LOOSE: held.global_position=drag_point(mouse_at)
	elif is_instance_valid(held): held.hide()
	# The rod is out only while it is in hand, and through a cast until the fish is landed or lost.
	# It is laid aside while the camera leans over the open cooler.
	var rod_out:=not inside and use_time<=0 and sleep_time<=0 and cooler_focus<.3 and (id==ROD or phase in [Phase.CAST,Phase.WAIT,Phase.BITE,Phase.REEL])
	rod.visible=rod_out
	if not rod_out: line_mesh.hide()
	sync_cooler(id==COOLER and free_hands)

func sync_cooler(in_hand: bool) -> void:
	if cooler_place!=Stow.CARRIED: return
	var cooler:=deck.cooler
	if cooler.get_parent()!=walker: cooler.reparent(walker,false)
	# Carried in front in both hands, at its real size whatever the walker's scale.
	cooler.scale=Vector3.ONE/walker.scale.x
	cooler.position=Vector3(0,.60,.78)
	cooler.rotation=Vector3.ZERO
	cooler.visible=in_hand

# How far a spot on the ground is from the camera's view: 0 when it is in the open part of the screen.
func out_of_view(p:Vector3) -> float:
	if camera.is_position_behind(p): return 3.0
	var at:=camera.unproject_position(p)
	var room:=Rect2(Vector2(50,60),get_viewport().get_visible_rect().size-Vector2(100,150))
	return clampf(at.distance_to(at.clamp(room.position,room.end))/120.0,0,2)

# How much nearer the camera than you a spot is: there it sits low on the screen, behind you or off the bottom.
func toward_camera(p:Vector3) -> float:
	var eye:=Vector2(camera.global_position.x,camera.global_position.z)
	return clampf((eye.distance_to(Vector2(walker.position.x,walker.position.z))-eye.distance_to(Vector2(p.x,p.z)))/.6+.4,0,1.5)

# 1 when a spot just past you would be hidden behind your body on screen.
func behind_you(p:Vector3) -> float:
	var feet:=camera.unproject_position(walker.position)
	var head:=camera.unproject_position(walker.position+Vector3(0,1.45,0))
	var at:=camera.unproject_position(p)
	var gap:=at.distance_to(Geometry2D.get_closest_point_to_segment(at,feet,head))
	return 1.0 if gap<feet.distance_to(head)*.3+18 and p.distance_to(camera.global_position)>walker.position.distance_to(camera.global_position) else 0.0

# Set down beside you on level ground, where the camera sees it, sunk a little into the higher side rather than left hanging over the lower one.
func set_cooler_down() -> void:
	var facing:=walker.rotation.y
	var forward:=Vector3(sin(facing),0,cos(facing))
	var spot:=walker.position
	var best:=INF
	for k in 12:
		var direction:=forward.rotated(Vector3.UP,k*TAU/12)
		var p:Vector3=walker.position+direction*.9
		var lowest:=INF
		var highest:=-INF
		for corner in [Vector3(-.36,0,-.25),Vector3(.36,0,-.25),Vector3(-.36,0,.26),Vector3(.36,0,.26),Vector3.ZERO]:
			var y:=Harbor.ground(p+corner.rotated(Vector3.UP,facing),island)
			lowest=minf(lowest,y if y>=0 else -INF)
			highest=maxf(highest,y)
		if lowest<0 or highest-lowest>=.14 or absf(lowest-walker.position.y)>=.45: continue
		# Beside you rather than in your path, and never between you and the camera.
		var score:=.4*absf(direction.dot(forward))+out_of_view(Vector3(p.x,lowest+.2,p.z))+toward_camera(p)+behind_you(p)
		if score<best:
			best=score
			spot=Vector3(p.x,lowest,p.z)
	var cooler:=deck.cooler
	cooler.reparent(self,false)
	cooler.scale=Vector3.ONE
	cooler.rotation=Vector3(0,facing,0)
	cooler.global_position=spot
	cooler.visible=true
	cooler_place=Stow.GROUND
	refresh_slots()

func pick_up_cooler() -> void:
	cooler_open=false
	cooler_place=Stow.CARRIED
	refresh_slots()
	active_slot=slots.find(COOLER)
	refresh_slots()
	sync_hand()

func stow_cooler() -> void:
	cooler_open=false
	var cooler:=deck.cooler
	cooler.reparent(deck,false)
	cooler.scale=Vector3.ONE
	cooler.position=deck.COOLER_SPOT
	cooler.rotation=Vector3.ZERO
	cooler.visible=true
	cooler_place=Stow.BOAT
	refresh_slots()

func cancel_drag() -> void:
	if press_from==Grip.LOOSE and dragging and is_instance_valid(press_model): deck.put_back(press_model)
	press_item=-1
	press_model=null
	dragging=false
	deck.grabbed=null

func grip(id:int, from:Grip, model:Node3D, pos:Vector2) -> void:
	press_item=id
	press_from=from
	press_model=model
	press_at=pos
	deck.grabbed=model

func over_cooler(pos:Vector2) -> bool:
	return near_cooler() and deck.cooler_target(camera).has_point(pos)

# A dragged fish rides under the pointer at the depth of the cooler's rim, or of where it lay when the cooler is away.
func drag_point(pos:Vector2) -> Vector3:
	var anchor:=deck.cooler.to_global(Vector3(0,.55,0))
	if not near_cooler() and press_from==Grip.LOOSE and is_instance_valid(press_model):
		var rest:=deck.rest_place(press_model)
		anchor=rest if press_model.top_level else deck.to_global(rest)
	# Held a little nearer than the cooler, so the fish shows over it rather than sinking into it.
	return camera.project_position(pos,maxf(.5,-camera.to_local(anchor).z-.5))

func drop_fish(pos:Vector2) -> bool:
	var id:=press_item
	var from:=press_from
	var model:=press_model
	var over:=dragging and handling() and over_cooler(pos)
	var at:=drag_point(pos)
	# A fish let go over the cooler drops in from where it is, so it doesn't slide back first.
	if over: dragging=false
	cancel_drag()
	if not over: return false
	if from==Grip.LOOSE:
		var index:=deck.models.find(model)
		if index<0: return false
		deck.take_fish(index)
	elif pocket[id]>0: pocket[id]-=1
	else: return false
	store(id,at)
	return true

# A click on a fish, without dragging it, puts it in the cooler.
func click_item() -> void:
	var id:=press_item
	var from:=press_from
	var model:=press_model
	cancel_drag()
	if from==Grip.LOOSE:
		stow_loose(deck.models.find(model))
	elif from==Grip.HAND and can_store() and pocket[id]>0 and is_instance_valid(held):
		pocket[id]-=1
		store(id,held.global_position)

func drag_motion(pos:Vector2) -> void:
	if press_item<0: return
	var lost:=not handling()
	if press_from==Grip.LOOSE: lost=lost or not is_instance_valid(press_model)
	else: lost=lost or equipped()!=press_item or not near_cooler()
	if lost:
		cancel_drag()
		return
	if not dragging and pos.distance_to(press_at)<5: return
	dragging=true
	if press_from==Grip.LOOSE: press_model.global_position=drag_point(pos)

func handle_pointer(event:InputEventMouseButton) -> bool:
	if event.button_index!=MOUSE_BUTTON_LEFT: return false
	if not event.pressed:
		if press_item<0: return false
		if dragging: drop_fish(event.position)
		else: click_item()
		return true
	if not handling(): return false
	var pos:=event.position
	var id:=equipped()
	var slot:=hud.slot_at(pos)
	if slot>=0:
		active_slot=slot
		id=equipped()
		refresh_slots()
		if id>=0 and id<KINDS and near_cooler(): grip(id,Grip.SLOT,null,pos)
		return true
	var index:=deck.fish_under_pointer(camera,pos,can_reach)
	if index>=0:
		grip(int(deck.records[index].species),Grip.LOOSE,deck.models[index],pos)
		return true
	if id>=0 and id<KINDS and is_instance_valid(held) and held.visible and camera.unproject_position(held.global_position).distance_to(pos)<23:
		grip(id,Grip.HAND,null,pos)
		return true
	if over_cooler(pos):
		# Click the cooler to open it. Open, a click takes out the fish nearest the pointer, or shuts it when it is empty.
		var kind:=deck.content_under_pointer(camera,pos) if cooler_open else -1
		if kind>=0: take_out(kind)
		else: cooler_open=not cooler_open
		return true
	if cooler_open:
		# Any other click just shuts the cooler.
		cooler_open=false
		return true
	return false

func deck_changed(message: String) -> void:
	note=message
	timer=2.5 if phase==Phase.SAIL else timer
	ui_tick=0
	save_game()

# Bread and water are gone (no hunger or thirst any more), so there is nothing to eat or drink.
func supply(_eat: bool) -> void:
	pass

# The rows of the open shop: what each number key (or a click on the row) does, and its price or result.
func shop_rows() -> Array:
	var rows:=[]
	match shop:
		"market":
			rows=[["Sell cooler fish","+%d coins" % cargo_value()]]
		"fishhouse":
			rows=[["Clean a fish","Scale and fillet"],["Sell cooler fish","+%d coins" % cargo_value()]]
		"buyer":
			rows=[["Sell your fish and fillets","+%d coins" % cargo_value()]]
		"boatyard":
			for k in Catalog.BOATS.size():
				var label:String=Catalog.BOATS[k]
				if boat_kind==k: rows.append([label,"Yours, at the jetty"])
				elif boats_owned[k]: rows.append(["Take out the "+label,"Owned"])
				else: rows.append([label+"  ·  %d%% faster" % roundi((Catalog.BOAT_SPEED[k]-1)*100),"%d coins" % Catalog.BOAT_PRICE[k]])
		"tackle":
			for k in Catalog.BAITS.size():
				var label:String=Catalog.BAITS[k]
				if baits_owned[k]: rows.append([label,"On the hook" if bait==k else "Owned"])
				else: rows.append([label+"  ·  more rare fish","%d coins" % Catalog.BAIT_PRICE[k]])
			for k in range(1,Catalog.COOLERS.size()):
				var label:String=Catalog.COOLERS[k]+"  ·  %d fish" % Catalog.COOLER_ROOM[k]
				if cooler_kind==k: rows.append([label,"In use"])
				elif coolers_owned[k]: rows.append([label,"Owned"])
				else: rows.append([label,"%d coins" % Catalog.COOLER_PRICE[k]])
			for k in range(1,Catalog.RODS.size()):
				var label:String=Catalog.RODS[k]+"  ·  bar ×%.2f" % Catalog.ROD_WIDTH[k]
				if rod_kind==k: rows.append([label,"In use"])
				elif rods_owned[k]: rows.append([label,"Owned"])
				else: rows.append([label,"%d coins" % Catalog.ROD_PRICE[k]])
	return rows

func shop_title() -> String:
	return {"market":"Dale’s fish market","fishhouse":"Brindlemouth fish house","buyer":"The fish buyer","boatyard":"Brindlemouth boatyard","tackle":"Tackle & bait"}.get(shop,"")

func open_shop(which:String, greeting:String) -> void:
	shop=which
	hud.show_book=false
	hud.chart=false
	market_message=greeting
	ui_tick=0

func pay(cost:int) -> bool:
	if money<cost:
		market_message="You need %d coins." % cost
		return false
	money-=cost
	return true

func sell_catch() -> void:
	var value:=cargo_value()
	if value==0:
		market_message="Your cooler is empty."
		return
	money+=value
	for record in [hold,scaled,fillets]: record.fill(0)
	market_message="Sold your catch for %d coins." % value

# The bench needs your cooler beside it, and something in it to clean.
func start_cleaning() -> void:
	if not (cooler_place==Stow.CARRIED or (cooler_place==Stow.GROUND and deck.cooler.global_position.distance_to(Harbor.BENCH)<4.8)):
		market_message="Bring your cooler to the bench."
		return
	if cleaning.cooler_kinds().is_empty():
		market_message="Nothing in your cooler to clean."
		return
	shop=""
	cancel_drag()
	cleaning.begin()

# Buying, or putting on, bait `row` (0-2), a cooler (3 the tin-lined, 4 the ice chest), or a rod (5 to 7).
const ROD_ROW := 5
func tackle_deal(row: int) -> void:
	if row>=0 and row<Catalog.BAITS.size():
		if not baits_owned[row]:
			if not pay(Catalog.BAIT_PRICE[row]): return
			baits_owned[row]=true
			bait=row
			market_message="%s on the hook. It never runs out." % Catalog.BAITS[row]
		else:
			bait=-1 if bait==row else row
			market_message=("%s on the hook." % Catalog.BAITS[row]) if bait==row else "No bait: the common fish bite more."
	elif row>=ROD_ROW:
		var k:=row-ROD_ROW+1
		if k>=Catalog.RODS.size() or rod_kind==k: return
		if not rods_owned[k]:
			if not rods_owned[k-1]:
				market_message="Get the %s first." % Catalog.RODS[k-1]
				return
			if not pay(Catalog.ROD_PRICE[k]): return
			rods_owned[k]=true
			market_message="The %s is yours. Your reel bar is wider." % Catalog.RODS[k]
		else: market_message="Fishing with the %s." % Catalog.RODS[k]
		set_rod(k)
	elif row>=Catalog.BAITS.size() and row<Catalog.BAITS.size()+Catalog.COOLERS.size()-1:
		var k:=row-Catalog.BAITS.size()+1
		if cooler_kind==k: return
		if not coolers_owned[k]:
			if not pay(Catalog.COOLER_PRICE[k]): return
			coolers_owned[k]=true
		if cooler_load()>Catalog.COOLER_ROOM[k]:
			market_message="Your catch won't fit in it."
			return
		set_cooler(k)
		market_message="Your fish are packed in the %s." % Catalog.COOLERS[k].to_lower()
	ui_tick=0

func trade(choice: int) -> void:
	if not trading: return
	var row:=choice-1
	match shop:
		"market":
			match choice:
				1: sell_catch()
		"fishhouse":
			match choice:
				1: start_cleaning()
				2: sell_catch()
		"boatyard":
			if row<0 or row>=Catalog.BOATS.size() or row==boat_kind: return
			if not boats_owned[row]:
				if not pay(Catalog.BOAT_PRICE[row]): return
				boats_owned[row]=true
				market_message="The %s is yours. She's tied up at the jetty." % Catalog.BOATS[row]
			else: market_message="The %s is waiting at the jetty." % Catalog.BOATS[row]
			set_boat(row)
		"tackle": tackle_deal(row)
		"buyer":
			if choice==1: sell_catch()
	ui_tick=0
	save_game()

# The next bait you own goes on the hook, then none (for the common fish), then round again.
func cycle_bait() -> void:
	if not baits_owned.has(true): return
	var k:=bait
	for i in 4:
		k=k+1 if k<2 else -1
		if k<0 or baits_owned[k]: break
	bait=k
	note=("%s on the hook" % Catalog.BAITS[k]) if k>=0 else "No bait"
	timer=1.5
	ui_tick=0

func toast(message: String, seconds := 4.5) -> void:
	hud.toast=message
	toast_time=seconds
	hud.queue_redraw()

func set_rod(k:int) -> void:
	rod_kind=k if rods_owned[k] else 0
	if is_instance_valid(rod):
		var blank:=paint(Catalog.ROD_COLOR[rod_kind])
		blank.cull_mode=BaseMaterial3D.CULL_DISABLED
		blank.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		rod.material_override=blank
	hud.rod_kind=rod_kind

func set_cooler(k:int) -> void:
	cooler_kind=k if coolers_owned[k] else 0
	deck.restyle(["cooler","cooler_tin","cooler_ice"][cooler_kind])

func set_boat(k:int) -> void:
	boat_kind=k if boats_owned[k] else 0
	if is_instance_valid(hull): hull.queue_free()
	hull=painted(BOAT_MODELS[boat_kind])
	boat.add_child(hull)
	boat.move_child(hull,0)
	# The other boats you own, and those still for sale, lie along the jetty.
	for k2 in moored.size(): moored[k2].visible=k2!=boat_kind
	# The boat you take out waits off the end of the jetty head, clear of the moored ones, bow to open sea.
	if island==Harbor.TOWN and is_node_ready():
		boat.position=Harbor.berth(Harbor.TOWN)
		boat.rotation.y=-PI/2

# The outer isles and the old isles' camps (tools/isles.py), the lighthouse beam and the camp fire.
func build_isles() -> void:
	var isles:=painted(ISLES)
	add_child(isles)
	isles.scale=Harbor.SCALE
	camera_solid(isles)
	var mirrored:=painted(ISLES)
	add_child(mirrored)
	mirrored.scale=Harbor.SCALE*Vector3(1,-1,1)
	var places: Dictionary=Harbor.ISLES_SURFACE.data.places
	var lamp: Array=places.lantern
	add_child(beam_pivot)
	beam_pivot.position=Vector3(lamp[0],lamp[1],lamp[2])
	var light:=ShaderMaterial.new()
	light.shader=preload("res://assets/beam.gdshader")
	for side in [1.0,-1.0]:
		var cone:=CylinderMesh.new()
		cone.top_radius=2.2
		cone.bottom_radius=.3
		cone.height=32.0
		cone.radial_segments=12
		cone.cap_top=false
		cone.cap_bottom=false
		var ray:=MeshInstance3D.new()
		ray.mesh=cone
		ray.material_override=light
		ray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray.rotation.z=-PI/2*side
		ray.position.x=16.0*side
		beam_pivot.add_child(ray)
	beam_pivot.hide()
	var fire: Array=places.fire
	campfire=bead(self,Vector3(fire[0],fire[1]+.16,fire[2]),Vector3(.14,.22,.14),"ff9a3c")
	campfire.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func animate_isles(dt: float) -> void:
	beam_pivot.rotation.y=fmod(beam_pivot.rotation.y+dt*.55,TAU)
	var flicker:=1.0+.18*sin(clock*17.0)+.12*sin(clock*29.0+1.3)
	campfire.scale=Vector3(.14,.22*flicker,.14)

func near_fire() -> bool:
	var at: Array=Harbor.ISLES_SURFACE.data.places.fire
	return walking and not inside and island==2 and Vector2(walker.position.x-at[0],walker.position.z-at[2]).length()<1.9

func is_night() -> bool:
	return day_minutes<360 or day_minutes>1120

# Sit by Grandad's fire and the hours pass: to nightfall (when the giant squid rise) or back to morning.
func rest_by_fire() -> void:
	var night:=is_night()
	day_minutes=360.0+5.0 if night else 1120.0+10.0
	note="You sit by the fire until "+("morning" if night else "nightfall")
	timer=2.5
	ui_tick=0

func build_town() -> void:
	var town:=painted(preload("res://assets/brindlemouth.glb"))
	add_child(town)
	camera_solid(town)
	for k in BOAT_MODELS.size():
		var spare:=painted(BOAT_MODELS[k])
		add_child(spare)
		spare.position=Harbor.MOORINGS[k]
		spare.rotation.y=PI/2
		moored.append(spare)
	var serif:=preload("res://assets/type/LiberationSerif-BoldItalic.ttf")
	for sign in [["BOATYARD",Vector3(46,5.82,-72.55),70,"#ffe2a0"],["FISH HOUSE",Vector3(59,4.2,-70.03),50,"#ffe2a0"],["Tackle & Bait",Vector3(72,4.55,-72.6),62,"#ffe2a0"],["The Gull & Anchor",Vector3(79.25,4.55,-72.6),46,"#ffe2a0"]]:
		var label:=Label3D.new()
		label.text=sign[0]
		label.font=serif
		label.font_size=sign[2]
		label.pixel_size=.0082
		label.outline_size=0
		label.modulate=Color(sign[3])
		label.position=sign[1]
		add_child(label)
	# The fountain's spray: two tiers of falling drops in the square.
	for at in Harbor.TOWN_SURFACE.data.get("fountain",[]):
		var spray:=CPUParticles3D.new()
		add_child(spray)
		spray.position=Vector3(at[0],at[1],at[2])
		spray.amount=160
		spray.lifetime=1.1
		spray.direction=Vector3.UP
		spray.spread=28
		spray.initial_velocity_min=1.6
		spray.initial_velocity_max=2.1
		spray.gravity=Vector3(0,-6,0)
		var drop:=SphereMesh.new()
		drop.radius=.025
		drop.height=.05
		drop.radial_segments=4
		drop.rings=2
		var wet:=StandardMaterial3D.new()
		wet.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		wet.albedo_color=Color("#dff1f2")
		drop.material=wet
		spray.mesh=drop
	for at in Harbor.TOWN_SURFACE.data.lamps:
		lamps.append(bead(self,Vector3(at[0],at[1],at[2]),Vector3(.12,.16,.12),"ffd68d"))
	for at in Harbor.TOWN_SURFACE.data.lights:
		lamps.append(bead(self,Vector3(at[0],at[1],at[2]),Vector3(.28,.3,.28),"ffd68d"))
	add_townsfolk()
	var hinge: Array=Harbor.TOWN_SURFACE.data.tackle_door
	tackle_door=painted(preload("res://assets/tackle_door.glb"))
	add_child(tackle_door)
	tackle_door.position=Vector3(hinge[0],hinge[1],hinge[2])

func add_townsfolk() -> void:
	stroll_paint=mat_cache["boat_paint"].duplicate()
	stroll_paint.set_shader_parameter("walking",true)
	var folk := {}
	for name in ["fisherman","stall_lady","baker","child","lady","gentleman"]:
		folk[name]=load("res://assets/folk_%s.glb" % name)
	# Keepers behind the booth counters, facing the fountain (the puppet booth's puppeteer stays hidden).
	for keeper in [["stall_lady",1.05],["baker",2.05],["fisherman",4.23],["stall_lady",5.23]]:
		var a: float=keeper[1]
		stand(folk[keeper[0]],SQUARE_CENTER+Vector3(sin(a),0,cos(a))*7.75,SQUARE_CENTER)
	# A child waving at the fountain, and a fisherman by the lane's mouth having a look at the sky.
	stand(folk["child"],SQUARE_CENTER+Vector3(-2.6,0,1.9),SQUARE_CENTER+Vector3(0,0,6),.58)
	stand(folk["fisherman"],SQUARE_CENTER+Vector3(2.4,0,9.6),SQUARE_CENTER+Vector3(-3,0,4))
	# The fish buyer in a striped apron and a boater, at the fish house.
	stand(folk["baker"],BUYER,BUYER+Vector3(0,0,4))
	# People strolling round the fountain at their own pace, between the basin and the booths.
	for walker_kind in [["lady",4.4,.16,0.0],["gentleman",4.9,-.13,2.2],["lady",5.2,.11,4.1]]:
		var person:=stand(folk[walker_kind[0]],SQUARE_CENTER,SQUARE_CENTER)
		for part in person.find_children("*","MeshInstance3D",true,false):
			part.material_override=stroll_paint
		strollers.append([person,walker_kind[1],walker_kind[2],walker_kind[3]])
	animate_townsfolk(0.0)

func stand(scene: PackedScene, at: Vector3, facing: Vector3, size := .72) -> Node3D:
	var person:=painted(scene)
	add_child(person)
	person.position=at
	person.scale=Vector3.ONE*size
	person.rotation.y=atan2(facing.x-at.x,facing.z-at.z)
	return person

func animate_townsfolk(dt: float) -> void:
	for s in strollers:
		s[3]=fposmod(s[3]+s[2]*dt,TAU)
		var person: Node3D=s[0]
		person.position=SQUARE_CENTER+Vector3(sin(s[3]),0,cos(s[3]))*s[1]
		# Facing along the circle, the way they're walking.
		person.rotation.y=s[3]+(PI/2 if s[2]>0 else -PI/2)

func set_ashore(value: bool, feet: Vector3) -> void:
	walking=value
	walker.position=feet
	airborne=false
	jump_h=0.0
	land_crouch=0.0
	walker.visible=value
	angler.visible=not value
	rod.reparent(actor(),false)
	speed=0
	shop=""
	cancel_drag()
	cooler_open=false
	if value and cooler_place==Stow.BOAT:
		# Stepping off, you take the cooler with you.
		cooler_place=Stow.CARRIED
		refresh_slots()
		active_slot=slots.find(COOLER)
	elif not value and cooler_place!=Stow.BOAT:
		# Boarding, it goes back in its place on the skiff, wherever you left it.
		stow_cooler()
	refresh_slots()

func enter_home(local_feet: Vector3) -> void:
	inside=true
	note=""
	walker.position=Cabin.ORIGIN+local_feet
	walker.rotation.y=PI
	rod.hide()
	line_mesh.hide()
	camera.environment=cabin.ambience
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.far=INDOOR_FAR
	cabin.show()
	camera.size=5.45
	camera.position=Cabin.ORIGIN+Vector3(2.1,4.55,6.60)
	camera.look_at(Cabin.ORIGIN+Vector3(0,.74,0))
	gait.set_shader_parameter("daylight",1.0)

# E at the tackle shop: the door swings in, you walk through it, and you're inside.
func enter_tackle() -> void:
	through_door=true
	cancel_drag()
	var hinge:=tackle_door.position
	var mouth:=Vector3(hinge.x+DOOR_MID,1.7,-72.35)
	var lobby:=Vector3(hinge.x+DOOR_MID,1.7,-73.75)
	# First round to the front of the door (never through the bay windows either side), then turn to it, walk up
	# as it swings in, and on through. Every turn goes the short way round.
	var front:=Vector3(mouth.x,1.7,-71.55)
	var go:=create_tween()
	var lead:=Vector2(front.x-walker.position.x,front.z-walker.position.z)
	if lead.length()>.15:
		var toward:=atan2(lead.x,lead.y)
		go.tween_property(walker,"rotation:y",walker.rotation.y+wrapf(toward-walker.rotation.y,-PI,PI),.1)
		go.parallel().tween_property(walker,"position",front,clampf(lead.length()/3.3,.12,.6))
	go.tween_callback(func(): turn_from=walker.rotation.y)
	go.tween_method(func(t: float): walker.rotation.y=lerp_angle(turn_from,PI,t),0.0,1.0,.1)
	go.parallel().tween_property(tackle_door,"rotation:y",1.5,.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	go.parallel().tween_property(walker,"position",mouth,.3)
	go.tween_property(walker,"position",lobby,.32)
	go.tween_callback(arrive_in_tackle)
	go.tween_property(tackle_door,"rotation:y",0.0,.3)

func arrive_in_tackle() -> void:
	in_tackle=true
	inside=true
	card_item=-1
	note=""
	if cooler_place==Stow.CARRIED: deck.cooler.hide()
	walker.position=TackleRoom.ORIGIN+TackleRoom.DOOR
	walker.rotation.y=PI
	rod.hide()
	line_mesh.hide()
	camera.environment=tackle_room.ambience
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.far=INDOOR_FAR
	tackle_room.show()
	camera.size=6.3
	camera.position=TackleRoom.ORIGIN+Vector3(2.1,4.55,6.60)
	camera.look_at(TackleRoom.ORIGIN+Vector3(0,.74,0))
	gait.set_shader_parameter("daylight",1.0)
	market_message="Bait that lasts, bigger coolers, and rods for the big ones."
	var step_in:=create_tween()
	step_in.tween_property(walker,"position",TackleRoom.ORIGIN+TackleRoom.ENTRY,.3)
	step_in.tween_callback(func(): through_door=false)
	ui_tick=0

func leave_tackle() -> void:
	through_door=true
	card_item=-1
	var out:=create_tween()
	out.tween_property(walker,"rotation:y",walker.rotation.y+wrapf(0.0-walker.rotation.y,-PI,PI),.1)
	out.parallel().tween_property(walker,"position",TackleRoom.ORIGIN+TackleRoom.DOOR+Vector3(0,0,.2),.22)
	out.tween_callback(step_out_of_tackle)

func step_out_of_tackle() -> void:
	in_tackle=false
	inside=false
	tackle_room.hide()
	if cooler_place==Stow.CARRIED: deck.cooler.show()
	rod.show()
	camera.environment=outdoor_environment
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.far=OUTDOOR_FAR
	var hinge:=tackle_door.position
	walker.position=Vector3(hinge.x+DOOR_MID,1.7,-73.75)
	walker.rotation.y=0.0
	frame=Vector3(walker.position.x,1.7,-71.6)
	camera_pull=1.0
	update_camera(1.0)
	var go:=create_tween()
	go.tween_property(tackle_door,"rotation:y",1.5,.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	go.parallel().tween_property(walker,"position",Vector3(hinge.x+DOOR_MID,1.7,-71.5),.5).set_delay(.08)
	go.tween_property(tackle_door,"rotation:y",0.0,.3)
	go.parallel().tween_callback(func(): through_door=false)
	ui_tick=0

# Clicking a bait or a cooler in the shop shows its card; the card's button buys it or puts it to use.
func pick_display(screen: Vector2) -> void:
	var item:=tackle_room.item_at(camera,screen)
	if item>=0:
		card_item=item
		market_message=""
	ui_tick=0

func card_pressed() -> void:
	if card_item<0: return
	tackle_deal(card_item)
	ui_tick=0

func card_text() -> Dictionary:
	if card_item<0: return {}
	var lines:=[]
	var button:=""
	var title:=""
	if card_item<Catalog.BAITS.size():
		var k:=card_item
		title=Catalog.BAITS[k]
		lines=["Luck  ×%.2f" % Catalog.BAIT_LUCK[k],["Rare fish bite a little more often.","Rare fish bite much more often.","The rarest fish come looking for it."][k],"Never runs out: buy it once, keep it for good.","Take it off to fish for the common ones (B swaps)."]
		if not baits_owned[k]: button="Buy  ·  %d coins" % Catalog.BAIT_PRICE[k]
		elif bait==k: button="Take it off the hook"
		else: button="Put it on the hook"
	elif card_item>=ROD_ROW:
		var k:=card_item-ROD_ROW+1
		title=Catalog.RODS[k]
		lines=["Reel bar  ×%.2f wider" % Catalog.ROD_WIDTH[k],["","Greenheart wood: a little more give.","Split cane: big fish are easier to keep on.","The strongest rod in Brindlemouth."][k],"Every rod widens the bar on the giants far out.","Yours now: %s." % Catalog.RODS[rod_kind]]
		if rod_kind==k: button=""
		elif rods_owned[k]: button="Fish with this rod"
		elif not rods_owned[k-1]: button=""
		else: button="Buy  ·  %d coins" % Catalog.ROD_PRICE[k]
		var owned:String="In use" if rod_kind==k else "Buy the %s first" % Catalog.RODS[k-1]
		return {"title":title,"lines":lines,"button":button,"note":market_message,"owned":owned if button=="" else ""}
	else:
		var k:=card_item-Catalog.BAITS.size()+1
		title=Catalog.COOLERS[k]
		lines=["Holds %d fish" % Catalog.COOLER_ROOM[k],"Yours holds %d now." % Catalog.COOLER_ROOM[cooler_kind],["","Tin-lined: the ice keeps longer at sea.","Packed with ice, for the big trips."][k],"Your catch moves over when you switch."]
		if cooler_kind==k: button=""
		elif coolers_owned[k]: button="Use this cooler"
		else: button="Buy  ·  %d coins" % Catalog.COOLER_PRICE[k]
	return {"title":title,"lines":lines,"button":button,"note":market_message,"owned":"In use" if button=="" else ""}

func leave_home() -> void:
	inside=false
	note=""
	walker.position=Harbor.HOME
	walker.rotation.y=0
	rod.show()
	camera.environment=outdoor_environment
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.far=OUTDOOR_FAR
	cabin.hide()
	frame=walker.position
	update_camera(1.0)

func interact() -> void:
	if phase!=Phase.SAIL or sleep_time>0 or use_time>0 or through_door or airborne: return
	if in_tackle:
		if card_item>=0: card_item=-1
		elif TackleRoom.at_door(walker.position-TackleRoom.ORIGIN): leave_tackle()
	elif inside:
		var local_feet:=walker.position-Cabin.ORIGIN
		if local_feet.z>1.04:
			leave_home()
		elif Cabin.beside_bed(local_feet):
			bedside=walker.position
			sleep_time=4.0
			note=""
	elif trading:
		shop=""
	elif near_fire():
		rest_by_fire()
	elif not walking:
		var landing:Variant=Harbor.town_landing(boat.position)
		if landing is Vector3:
			# The town jetty takes a boat anywhere along its side; she stays where she lies.
			island=Harbor.TOWN
			set_ashore(true,landing)
		else:
			island=Harbor.nearest_dock(boat.position)
			if island==Harbor.TOWN or boat.position.distance_to(Harbor.berth(island))>4.5: return
			boat.position=Harbor.berth(island)
			boat.rotation.y=0
			set_ashore(true,Harbor.dock(island))
	elif cooler_place==Stow.GROUND and walker.position.distance_to(deck.cooler.global_position)<1.9:
		# Beside both the cooler and the boat, E picks up the cooler; the next E boards.
		pick_up_cooler()
	elif can_board():
		set_ashore(false,walker.position)
	elif island==0 and walker.position.distance_to(Harbor.MARKET)<3.2:
		open_shop("market","Fresh fish wanted, paid in coin.")
	elif island==Harbor.TOWN and walker.position.distance_to(Harbor.BOATYARD)<3.0:
		open_shop("boatyard","Sound boats, built on this quay.")
	elif island==Harbor.TOWN and walker.position.distance_to(Harbor.TACKLE)<3.0:
		enter_tackle()
	elif island==Harbor.TOWN and walker.position.distance_to(BUYER)<2.4:
		open_shop("buyer","Fresh fish and good fillets, paid in coin.")
	elif island==Harbor.TOWN and walker.position.distance_to(Harbor.BENCH)<2.6:
		open_shop("fishhouse","Scale it, fillet it, and it sells for more.")
	elif island==0 and walker.position.distance_to(Harbor.HOME)<2.5:
		enter_home(Cabin.ENTRY)
	ui_tick=0
	save_game()

func can_board() -> bool:
	if not walking or inside: return false
	if walker.position.distance_to(Harbor.dock(island))<2.7: return true
	return island==Harbor.TOWN and Vector2(walker.position.x-boat.position.x,walker.position.z-boat.position.z).length()<3.6

# Whether E does something right now, for the small [E] cue by the hotbar.
func e_ready() -> bool:
	if phase!=Phase.SAIL or sleep_time>0 or use_time>0 or cleaning.active or hud.show_book or through_door or airborne: return false
	if in_tackle: return card_item>=0 or TackleRoom.at_door(walker.position-TackleRoom.ORIGIN)
	if inside:
		var local_feet:=walker.position-Cabin.ORIGIN
		return local_feet.z>1.04 or Cabin.beside_bed(local_feet)
	if trading: return false
	if near_fire(): return true
	if not walking:
		if Harbor.town_landing(boat.position) is Vector3: return true
		var near:=Harbor.nearest_dock(boat.position)
		return near!=Harbor.TOWN and boat.position.distance_to(Harbor.berth(near))<=4.5
	if cooler_place==Stow.GROUND and walker.position.distance_to(deck.cooler.global_position)<1.9: return true
	if can_board(): return true
	if island==0: return walker.position.distance_to(Harbor.MARKET)<3.2 or walker.position.distance_to(Harbor.HOME)<2.5
	if island==Harbor.TOWN: return walker.position.distance_to(Harbor.BOATYARD)<3.0 or walker.position.distance_to(Harbor.TACKLE)<3.0 or walker.position.distance_to(Harbor.BENCH)<2.6 or walker.position.distance_to(BUYER)<2.4
	return false

# The land and buildings, as solid shapes the camera bumps into (nothing else collides with them).
func camera_solid(model: Node3D) -> void:
	var body:=StaticBody3D.new()
	body.collision_layer=2
	body.collision_mask=0
	add_child(body)
	for item in model.find_children("*","MeshInstance3D",true,false):
		var mesh: Mesh=item.mesh
		var faces:=mesh.get_faces()
		var shift: Transform3D=item.global_transform
		for i in faces.size(): faces[i]=shift*faces[i]
		var shape:=ConcavePolygonShape3D.new()
		shape.backface_collision=true
		shape.set_faces(faces)
		var holder:=CollisionShape3D.new()
		holder.shape=shape
		body.add_child(holder)

var camera_probe := SphereShape3D.new()
# Pulls the camera in front of anything solid between the player's head and where the camera wants to be,
# snapping in at once and easing back out, so it never sits inside a wall or a hill.
func keep_camera_clear(pivot: Vector3, eye: Vector3, dt: float) -> Vector3:
	var space:=get_world_3d().direct_space_state
	camera_probe.radius=.24
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=camera_probe
	query.collision_mask=2
	query.transform=Transform3D(Basis(),pivot)
	query.motion=eye-pivot
	var fraction:=1.0
	if space:
		fraction=space.cast_motion(query)[0]
		# Starting already touching something (pressed against a wall) tells us nothing: keep the full view.
		if fraction<=0.0: fraction=1.0
	camera_pull=fraction if fraction<camera_pull else move_toward(camera_pull,fraction,dt*1.6)
	return pivot.lerp(eye,camera_pull)

func update_camera(dt: float) -> void:
	if inside or cleaning.active: return
	# Going through the shop door the camera holds still on the doorstep and lets you walk in.
	if not through_door: frame = frame.lerp(actor().position,1-exp(-dt*4.0))
	var offset := (Vector3(0,6.1,7.7) if walking else Vector3(0,5.7,10.5))*camera_distance
	var eye := frame+offset.rotated(Vector3.RIGHT,view_pitch).rotated(Vector3.UP,view_yaw)
	var aim := frame+Vector3(0,1.63,-3.9).rotated(Vector3.UP,view_yaw)
	# With the cooler open the camera leans in over its front, opposite the lid, close enough to pick out each fish.
	cooler_focus=move_toward(cooler_focus,1.0 if cooler_open else 0.0,dt*3.0)
	if cooler_focus>0:
		var lean:=smoothstep(0.0,1.0,cooler_focus)
		var box:=deck.cooler.global_position
		var front:=deck.cooler.global_basis.z
		front=Vector3(front.x,0,front.z).normalized()
		eye=eye.lerp(box+Vector3(0,1.5,0)+front*.62,lean)
		aim=aim.lerp(box+Vector3(0,.15,0),lean)
	# In the town square the camera stays inside the ring of houses.
	if walking and island==Harbor.TOWN:
		var square:=Vector2(66,-93)
		var feet:=Vector2(walker.position.x,walker.position.z)
		var e2:=Vector2(eye.x,eye.z)
		# Only where houses stand: the lane coming in from the south is open.
		var lane:=absf(e2.x-square.x)<2.2 and e2.y>square.y
		if feet.distance_to(square)<12.5 and e2.distance_to(square)>11.0 and not lane:
			e2=square+(e2-square).limit_length(11.0)
			eye=Vector3(e2.x,eye.y,e2.y)
	if through_door:
		eye=(frame+Vector3(0,1.15,0)).lerp(eye,camera_pull)
	elif cooler_focus<.5:
		eye=keep_camera_clear(actor().position+Vector3(0,1.15,0),eye,dt)
	camera.position = eye
	camera.look_at(aim)

func _input(event: InputEvent) -> void:
	if event is InputEventMouse: mouse_at=event.position
	if cleaning.active:
		cleaning.handle(event)
		return
	if hud.title_open:
		var enter:bool=event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER]
		var click:bool=event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and hud.play_button().has_point(event.position)
		if enter or click:
			hud.title_open=false
			hud.queue_redraw()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
		var food_in_hand:=handling() and equipped() in [BREAD,WATER]
		if event.pressed:
			look_pending=not (inside or dragging or trading or hud.show_book or hud.chart)
			look_distance=0.0
			# The cabin keeps a fixed view, so there a right click eats or drinks at once.
			if inside and food_in_hand: supply(equipped()==BREAD)
		else:
			if look_pending and look_distance<5.0 and food_in_hand: supply(equipped()==BREAD)
			look_pending=false
		return
	if event is InputEventMouseMotion and look_pending:
		if not (event.button_mask & MOUSE_BUTTON_MASK_RIGHT) or inside or trading or hud.show_book or hud.chart:
			look_pending=false
		else:
			look_distance+=event.relative.length()
			if look_distance>=5.0:
				view_yaw=wrapf(view_yaw-event.relative.x*.006,-PI,PI)
				view_pitch=clampf(view_pitch-event.relative.y*.004,-.48,.22)
			return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E:
				if not hud.show_book and not dragging: interact()
			KEY_R:
				# The loose fish that has waited longest goes in the cooler.
				for i in deck.records.size():
					if can_reach(i):
						stow_loose(i)
						break
			KEY_Q:
				# Ashore, Q sets the cooler down beside you.
				if walking and not inside and cooler_place==Stow.CARRIED and handling() and not dragging: set_cooler_down()
			KEY_B:
				if equipped()==ROD and phase==Phase.SAIL: cycle_bait()
			KEY_F: supply(true)
			KEY_G: supply(false)
			KEY_0,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9:
				if trading:
					if event.keycode>=KEY_1 and event.keycode<=KEY_9: trade(event.keycode-KEY_1+1)
				elif not hud.show_book and phase in [Phase.SAIL,Phase.LANDED]:
					cancel_drag()
					active_slot=posmod(event.keycode-KEY_1,10)
					refresh_slots()
			KEY_ESCAPE:
				cancel_drag()
				shop=""
				card_item=-1
				cooler_open=false
				ui_tick=0
	if event is InputEventMouseMotion:
		drag_motion(event.position)
	if event is InputEventMouseButton and handle_pointer(event): return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and in_tackle and not through_door and hud.slot_at(event.position)<0:
		pick_display(event.position)
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT and phase==Phase.BITE:
			taps=true
		if event.button_index==MOUSE_BUTTON_LEFT and phase==Phase.SAIL and not trading and not inside and not hud.show_book and not hud.chart and not hud.journal_rect.has_point(event.position) and hud.slot_at(event.position)<0:
			# A click on the water within reach casts there; with the rod away, the click takes it out first.
			var at: Variant=Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position))
			if at is Vector3 and Vector2(actor().position.x-at.x,actor().position.z-at.z).length()<=8 and Harbor.water(at) and clear_of_boats(at):
				aim_point=at
				aimed=true
				taps=true
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: camera_distance = maxf(.76,camera_distance-.08)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: camera_distance = minf(1.32,camera_distance+.08)
	if event is InputEventKey and event.keycode==KEY_SPACE and event.pressed and not event.echo:
		# Ashore, Space jumps (a click on the water casts); afloat it casts and strikes as before.
		if walking and phase==Phase.SAIL:
			if can_jump(): jump()
		else: taps = true

func animate_routines(dt: float) -> void:
	var rest:=sleep_time>0
	if rest:
		sleep_time=maxf(0,sleep_time-dt)
		var pose:=smoothstep(0,.72,4-sleep_time)*smoothstep(0,.58,sleep_time)
		walker.position=bedside.lerp(Cabin.ORIGIN+Vector3(-1.41,.76,.12),pose)
		walker.rotation=Vector3(-PI*.5*pose,0,0)
		if sleep_time<=0:
			day_minutes=420
			walker.position=bedside
			walker.rotation=Vector3.ZERO
			note="Rested until morning"
			timer=2.5
			save_game()
	var curled:=rest or (not walking and fmod(clock,45)>28) or (inside and sleep_time==0)
	var parent: Node3D=self if inside else boat
	if companion.get_parent()!=parent: companion.reparent(parent,false)
	companion.position=Cabin.ORIGIN+Vector3(-1.64,.70,.25) if inside else Vector3(1.20,.65,-.13)
	companion.rotation.y=-.85 if inside else -.55+.15*sin(clock*.57)*(0.0 if curled else 1.0)
	companion.scale=Vector3(1,1+.021*sin(clock*(2.8 if curled else 1.9)),1)*(.84 if inside else .77)
	cat_asleep.visible=curled
	cat_awake.visible=not curled
	if use_time>0:
		use_time=maxf(0,use_time-dt)
		var t:=2.35-use_time
		var reach:=smoothstep(0,.48,t)*smoothstep(0,.46,use_time)
		var chew:=(.5+.5*cos((t-.55)*TAU/.64)) if eating else 1.
		var lift:=reach*(.75+.25*chew)
		var mat:=gait if walking else seated_paint
		mat.set_shader_parameter("meal_lift",lift)
		mat.set_shader_parameter("sip",0.0 if eating else reach)
		if eating:
			eating_prop.position=Vector3(.04,1.05+.34*lift,.47-.20*lift)
			eating_prop.scale=Vector3(1.-.38*smoothstep(.63,.74,t)-.25*smoothstep(1.27,1.39,t),1.,1.)
			eating_prop.rotation.z=-.20*reach
		else:
			var angle:=1.90*reach
			eating_prop.rotation.x=-angle
			var mouth:=Vector3(.04,1.43,.30)
			var neck:=Vector3(0,.41,0).rotated(Vector3.RIGHT,-angle)
			eating_prop.position=Vector3(.045,.98,.46).lerp(mouth-neck,reach)
		rod.hide()
		line_mesh.hide()
		if use_time<=0:
			eating_prop.queue_free()
			rod.visible=not inside
			mat.set_shader_parameter("meal_lift",0)
			mat.set_shader_parameter("sip",0)

func update_wildlife() -> void:
	for k in moored.size():
		moored[k].position.y=.04*sin(clock*1.6+k*1.9)
		moored[k].rotation.z=.018*sin(clock*1.3+k)
	# Each fish keeps to its own loose loop round its home water, spread out and at its own depth, which drifts slowly.
	for i in swimmers.size():
		var group := floori(i/5.0)
		var j := i%5
		var seed := float(i*7919%997)/997.0
		var spread := Vector3(cos(seed*TAU),0,sin(seed*TAU))*(2.5+6.0*fmod(seed*3.7,1.0))
		var a := clock*(.18+.09*fmod(seed*5.3,1.0))*(1.0 if j%2==0 else -1.0)+seed*TAU
		var rx := 1.6+2.2*fmod(seed*2.9,1.0)
		var rz := 1.0+1.8*fmod(seed*4.1,1.0)
		var depth := -1.0-2.2*fmod(seed*6.7,1.0)-.45*sin(clock*.21+seed*9.0)
		var fish := swimmers[i]
		fish.position = SHOALS[group]+spread+Vector3(rx*cos(a),depth,rz*sin(a))
		var heading := atan2(-rz*cos(a),-rx*sin(a))+(0.0 if j%2==0 else PI)
		fish.rotation = Vector3(.08*sin(3*a),heading+.08*sin(clock*7+j),.035*sin(a))
	for i in gulls.size():
		var a := clock*.10+i*2.2
		var bird := gulls[i]
		bird.position = Vector3(cos(a)*(7+i),4.6+i*.46+sin(2*a)*.55,-12+sin(a)*5)
		bird.rotation.y = -a
		for j in 2:
			bird.get_child(j+1).rotation.z = (-1 if j==0 else 1)*(.13+.32*sin(clock*3.6+i))

func status(action: String, detail: String) -> void:
	if hud.action!=action or hud.detail!=detail:
		hud.action = action
		hud.detail = detail
		hud.queue_redraw()

func land_catch() -> void:
	counts[target]+=1
	# On board the fish lands on the deck; ashore it drops on the ground beside you, near the cooler.
	if walking: deck.add_fish(target,0,prize.global_position,true,shore_spot(),randf_range(-PI,PI))
	else: deck.add_fish(target,0,prize.global_position,true)
	prize.hide()
	save_game()
	phase = Phase.LANDED
	sound(CHIME,-9)
	timer = 1.6
	reel.active = false
	float_body.hide()
	line_mesh.hide()

# A level patch of ground within a step or two, as near the cooler as it can be without touching it or another fish.
func shore_spot() -> Vector3:
	var best:=walker.position
	var best_score:=INF
	var cooler_at:=deck.cooler.global_position
	for ring in [.8,1.1,1.4,1.7]:
		for k in 16:
			var p:Vector3=walker.position+Vector3(cos(k*TAU/16),0,sin(k*TAU/16))*ring
			var y:=Harbor.ground(p,island)
			if y<0 or absf(y-walker.position.y)>.4: continue
			var level:=true
			for d in [Vector3(.22,0,0),Vector3(-.22,0,0),Vector3(0,0,.22),Vector3(0,0,-.22)]:
				var h:=Harbor.ground(p+d,island)
				if h<0 or absf(h-y)>.1: level=false
			var spot:=Vector3(p.x,y,p.z)
			if not level or (cooler_place==Stow.GROUND and spot.distance_to(cooler_at)<.75): continue
			var crowded:=false
			for record in deck.records:
				if record.has("at") and Vector3(record.at).distance_to(spot)<.55: crowded=true
			if crowded: continue
			var score:float=(spot.distance_to(cooler_at) if cooler_place==Stow.GROUND else ring)+2.0*out_of_view(spot)+1.5*toward_camera(spot)+1.5*behind_you(spot)
			if score<best_score:
				best_score=score
				best=spot
	return best+Vector3(0,.07,0)

func finish(message: String) -> void:
	phase = Phase.SAIL
	note = message
	timer = 3.0
	float_body.hide()
	line_mesh.hide()
	reel.active = false
	if is_instance_valid(prize): prize.queue_free()
	prize = null

func movement() -> Vector2:
	if hud.show_book or dragging: return Vector2.ZERO
	var axis := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	axis += Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	return axis.limit_length().rotated(0.0 if inside else -view_yaw)

func navigate(dt: float) -> void:
	if dragging: return
	var axis := movement()
	var cruise := axis.length()
	speed = move_toward(speed,cruise,dt*(1.7 if axis.length()>0 else 1.2))
	if axis.length()>.02:
		boat.rotation.y = lerp_angle(boat.rotation.y,atan2(-axis.y,axis.x),1-exp(-dt*5.8))
	var direction := Vector3(cos(boat.rotation.y),0,-sin(boat.rotation.y))
	var p: Vector3 = boat.position+direction*dt*4.0*speed*float(Catalog.BOAT_SPEED[boat_kind])
	if Harbor.water(p,1.15) and not near_moored(p): boat.position=p
	elif not (Harbor.water(boat.position,1.15) and not near_moored(boat.position)) and Harbor.water(p):
		# Already wedged against the jetty or another boat: let it sail free rather than stick.
		boat.position=p

# The boats lying along the jetty are solid: keep the hull clear of each one's length.
func near_moored(p: Vector3) -> bool:
	for spare in moored:
		if not spare.visible: continue
		var q:=Geometry3D.get_closest_point_to_segment(p,spare.position+Vector3(0,0,-2.8),spare.position+Vector3(0,0,2.2))
		if Vector2(p.x-q.x,p.z-q.z).length()<2.4: return true
	return false

func walk(dt: float) -> void:
	if through_door:
		strolling=true
		return
	strolling=false
	if trading or sleep_time>0: return
	var axis := movement()
	if axis.length()<.05: return
	strolling=true
	if inside: axis=axis.rotated(-atan2(2.1,6.60))
	running=(Input.is_key_pressed(KEY_SHIFT) or (touch.shown and axis.length()>.97)) and not inside
	var pace:=lerpf(WALK_SPEED,RUN_SPEED,run_amount) if not airborne else (RUN_SPEED if running else WALK_SPEED)
	var step := axis*dt*pace
	var full:=Vector3(step.x,0,step.y)
	if inside:
		for delta in [Vector3(step.x,0,0),Vector3(0,0,step.y)]:
			var p: Vector3=walker.position+delta
			if TackleRoom.walkable(p-TackleRoom.ORIGIN) if in_tackle else Cabin.walkable(p-Cabin.ORIGIN): walker.position=p
	elif not stride(full):
		# Blocked straight ahead: slide along whatever is in the way.
		stride(Vector3(step.x,0,0))
		stride(Vector3(0,0,step.y))
	walker.rotation.y=lerp_angle(walker.rotation.y,atan2(axis.x,axis.y),1-exp(-dt*10))

# One step over the ground. Curbs, steps and slopes are taken in stride: the feet follow the ground's
# height, and the body eases up or down onto it so a curb is a little hop, not a snag.
func stride(delta: Vector3) -> bool:
	if delta.length()<.0001: return false
	var p: Vector3=walker.position+delta
	var y := Harbor.ground(p,island)
	if y<0:
		# A thin seam between two walkable pieces (a kerb edge, a plank join): look just past it.
		var past: Vector3=p+delta.normalized()*.22
		var beyond := Harbor.ground(past,island)
		if beyond<0 or absf(beyond-walker.position.y)>STEP_UP: return false
		y=beyond
	if y-walker.position.y>STEP_UP: return false
	if airborne:
		# In the air you keep your height: land on anything you clear, and fall to anything lower.
		ground_y=y
		jump_h=walker.position.y-y
		if jump_h<=0: touch_down()
		walker.position=Vector3(p.x,ground_y+jump_h,p.z)
		return true
	step_lift=clampf(step_lift+walker.position.y-y,-.8,.8)
	walker.position=Vector3(p.x,y,p.z)
	return true

func can_jump() -> bool:
	return walking and not inside and not airborne and phase==Phase.SAIL and not trading and not through_door and not dragging and not cleaning.active and sleep_time<=0 and use_time<=0 and not hud.show_book

func jump() -> void:
	airborne=true
	jump_v=JUMP_SPEED
	jump_h=0.0
	ground_y=walker.position.y
	land_crouch=0.0

func touch_down() -> void:
	airborne=false
	jump_h=0.0
	jump_v=0.0
	walker.position.y=ground_y
	land_crouch=1.0

# Rising and falling through a jump, whether or not you are moving.
func fly(dt: float) -> void:
	if not airborne: return
	jump_v-=GRAVITY*dt
	jump_h+=jump_v*dt
	if jump_h<=0: touch_down()
	else: walker.position.y=ground_y+jump_h

func ease_steps(dt: float) -> void:
	step_lift=move_toward(step_lift*exp(-dt*12),0.0,dt*.4)

func animate_gait(dt: float) -> void:
	var feet:=Vector2(walker.position.x,walker.position.z)
	var moved:=feet.distance_to(last_feet)
	last_feet=feet
	if moved>1.5 or not walking: moved=0.0
	var going:=strolling and moved>.0004 and not airborne
	walk_amount=move_toward(walk_amount,1.0 if going else 0.0,dt*(8.0 if going else 5.0))
	run_amount=move_toward(run_amount,1.0 if running and going else 0.0,dt*4.0)
	if not airborne: walk_phase=fmod(walk_phase+moved/lerpf(GAIT_CYCLE,RUN_CYCLE,run_amount),1.0)
	air_pose=move_toward(air_pose,1.0 if airborne and jump_h>.05 else 0.0,dt*9.0)
	land_crouch=move_toward(land_crouch,0.0,dt*6.0)
	var crouch:=sin(PI*land_crouch)*.8 if land_crouch>0 else 0.0
	# The hands come free when they hold nothing: no rod out, no fish, no cooler.
	var free:=walking and not inside and held==null and cooler_place!=Stow.CARRIED and not rod.visible
	arms_free=move_toward(arms_free,1.0 if free else 0.0,dt*6.0)
	gait.set_shader_parameter("arms_free",arms_free)
	gait.set_shader_parameter("walk_phase",walk_phase)
	gait.set_shader_parameter("walk_amount",walk_amount)
	gait.set_shader_parameter("run_amount",run_amount)
	gait.set_shader_parameter("jump_air",air_pose)
	gait.set_shader_parameter("crouch",crouch)
	walker.get_child(0).position.y=step_lift+gait_drop(walk_phase,walk_amount,run_amount)*(1.0-air_pose)+crouch_drop(crouch)+run_bounce(walk_phase,walk_amount*run_amount)*(1.0-air_pose)

# Hip swing and knee bend (radians) at a point in the cycle, for the leg whose heel strikes at 0. Same as the shader.
static func gait_angles(p: float, run := 0.0) -> Vector2:
	var a:=p-.1-roundf(p-.1)
	var b:=p-.72-roundf(p-.72)
	var walk:=Vector2(.46*cos(TAU*p),.25*exp(-pow(a/.08,2))+1.05*exp(-pow(b/.14,2)))
	var c:=p-.12-roundf(p-.12)
	var d:=p-.62-roundf(p-.62)
	var jog:=Vector2(.62*cos(TAU*p)+.12,.5*exp(-pow(c/.07,2))+1.75*exp(-pow(d/.17,2)))
	return walk.lerp(jog,run)

# The lowest point of a boot, in model units, with the leg posed at these hip and knee angles.
static func boot_low(g: Vector2) -> float:
	var knee:=Vector2(.77,0)+Vector2(-.38,.02).rotated(-g.x)
	var ankle:=knee+Vector2(-.29,-.02).rotated(g.y-g.x)
	var pitch:=g.y-g.x
	return ankle.x-.09*cos(pitch)-.17*absf(sin(pitch))

static func foot_low(p: float, amount: float, run := 0.0) -> float:
	return boot_low(gait_angles(p,run)*amount)

# How far the body sinks so the planted foot stays on the ground (the dip after each heel strike).
static func gait_drop(p: float, amount: float, run := 0.0) -> float:
	if amount<.001: return 0.0
	return foot_low(0.25,0.0)-minf(foot_low(p,amount,run),foot_low(fmod(p+.5,1.0),amount,run))

# Crouched on landing, the body sinks so the bent legs keep their boots on the ground.
static func crouch_drop(crouch: float) -> float:
	if crouch<.001: return 0.0
	return boot_low(Vector2.ZERO)-boot_low(Vector2(.45,.95)*crouch)

# Running, the body rises off the ground between steps: highest mid-stride, down again at each footfall.
static func run_bounce(p: float, amount: float) -> float:
	return amount*.07*maxf(0.0,sin(TAU*2.0*(p-.12)))

func cast_spot() -> Variant:
	if aimed:
		aimed=false
		return aim_point
	var base:=actor().position
	var yaw:=walker.rotation.y-PI/2 if walking else boat.rotation.y
	for angle in [0,.6,-.6,1.25,-1.25,PI,2.4,-2.4]:
		for distance in [5.5,7.5,3.2]:
			var spot:=Vector3(base.x+cos(yaw+angle)*distance,.02,base.z-sin(yaw+angle)*distance)
			if Harbor.water(spot) and clear_of_boats(spot): return spot
	return null

# The float must land in open water, never in your own boat or one tied up at the jetty.
func clear_of_boats(spot: Vector3) -> bool:
	var local:=boat.to_local(Vector3(spot.x,boat.position.y,spot.z))
	var bow:float=2.34*[1.0,1.18,1.32][boat_kind]
	if local.x>-2.6 and local.x<bow+.45 and absf(local.z)<1.45: return false
	return not near_moored(spot)

func idle_prompt() -> void:
	if use_time>0:
		status("Eating bread" if eating else "Drinking water","")
	elif in_tackle:
		if through_door: status("Tackle & Bait","")
		elif TackleRoom.at_door(walker.position-TackleRoom.ORIGIN): status("At the door","E  Leave")
		else: status("Tackle & Bait","Click a bait, a cooler or a rod to look at it")
	elif inside:
		var p:=walker.position-Cabin.ORIGIN
		if sleep_time>0: status("Sleeping until morning…","")
		elif timer>0 and not note.is_empty(): status(note,"WASD to walk")
		elif p.z>1.04: status("At the door","E  Leave")
		elif Cabin.beside_bed(p): status("Rest by the lantern","E  Sleep")
		else: status("Inside your shack","Bed  ·  Door")
	elif timer>0 and not note.is_empty() and not note.begins_with("Holding "): status(note,"WASD to move   ·   J for your journal")
	elif trading: status(shop_title(),"E  Leave")
	elif near_cooler() and equipped() in range(KINDS):
		status("Holding "+SPECIES[equipped()],"Drag fish to cooler")
	elif not walking and not deck.records.is_empty():
		status("Loose catch on deck","Click a fish to put it in the cooler")
	elif walking:
		if walker.position.distance_to(Harbor.dock(island))<2.7: status("Your skiff","E  Board")
		elif island==0 and walker.position.distance_to(Harbor.MARKET)<3.2: status("Dale’s fish market","E  Trade")
		elif island==0 and walker.position.distance_to(Harbor.HOME)<2.5: status("At your door","E  Enter")
		elif island==Harbor.TOWN and walker.position.distance_to(Harbor.BOATYARD)<3.0: status("Brindlemouth boatyard","E  Browse")
		elif island==Harbor.TOWN and walker.position.distance_to(Harbor.TACKLE)<3.0: status("Tackle & Bait","E  Go in")
		elif island==Harbor.TOWN and walker.position.distance_to(BUYER)<2.4: status("Fish buyer","E  Sell fish and fillets")
		elif island==Harbor.TOWN and walker.position.distance_to(Harbor.BENCH)<2.6: status("Fish house","E  Clean and sell")
		elif near_fire(): status("Grandad's fire ring","E  Sit until "+("morning" if is_night() else "nightfall"))
		elif equipped()==ROD: status(Harbor.NAMES[island],"Click the water to cast")
		else: status(Harbor.NAMES[island],"Space  Jump   ·   Shift  Run")
	else:
		var near:=Harbor.nearest_dock(boat.position)
		var spot:=Harbor.islet_near(boat.position)
		if boat.position.distance_to(Harbor.berth(near))<4.5: status(Harbor.NAMES[near],"E  Dock   ·   Space  Cast")
		elif spot>=0: status(Harbor.ISLETS[spot][0],"Space  Cast   ·   "+Harbor.ISLETS[spot][3])
		else:
			var v:=Harbor.berth(0)-boat.position
			var bearing:=["N","NE","E","SE","S","SW","W","NW"][posmod(roundi(atan2(v.x,-v.z)/(PI/4)),8)] as String
			status("Open water","Space  Cast   ·   Wharf %s, %d m" % [bearing,v.length()])

func _physics_process(dt: float) -> void:
	tackle_room.hovered=tackle_room.item_at(camera,mouse_at) if in_tackle and not through_door else -1
	if card_item>=0: tackle_room.hovered=card_item
	if hud.title_open: return
	if cleaning.active:
		clock += dt
		update_world(dt)
		cleaning.advance(dt)
		strolling=false
		return
	if sleep_time>0: strolling=false
	clock += dt
	update_world(dt)
	timer -= dt
	var tap := taps or (Input.is_action_just_pressed("ui_select") and not (walking and phase==Phase.SAIL))
	taps = false
	var holding := Input.is_action_pressed("ui_select") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	boat.position.y = .045*sin(clock*1.8)
	boat.rotation.z = .021*sin(clock*1.5)
	boat.rotation.x = .032*sin(clock*1.9+.3)
	angler.rotation.x = .025*sin(clock*1.9)-(.07 if phase==Phase.REEL else 0.0)
	tip = Vector3(1.48,1.85,.90) if not walking else Vector3(1.70,2.18,.98)
	var bend := .14
	seated_paint.set_shader_parameter("cast_lift",0)
	gait.set_shader_parameter("cast_lift",0)
	angler.rotation.z=0
	if phase==Phase.CAST:
		var wind:=sin(PI*clampf((.86-timer)/.39,0,1))
		tip+=Vector3(-1.93*wind,.94*wind,-.38*wind)
		angler.rotation.z=-.19*wind
		seated_paint.set_shader_parameter("cast_lift",wind)
		gait.set_shader_parameter("cast_lift",wind)
	elif phase==Phase.REEL:
		tip.y -= tension*.48
		bend += tension*.29
	draw_cord(rod,Vector3(.04,.92,.26) if not walking else Vector3(.05,1.06,.36),tip,Vector3(0,bend,0),.019)
	update_wildlife()
	deck.advance(dt)
	animate_routines(dt)
	animate_townsfolk(dt)
	animate_gait(dt)
	animate_isles(dt)
	if phase!=Phase.SAIL: speed = move_toward(speed,0,dt*2)
	match phase:
		Phase.SAIL:
			if walking:
				walk(dt)
				fly(dt)
				ease_steps(dt)
			else: navigate(dt)
			idle_prompt()
			if tap and not trading and not inside and use_time<=0 and not dragging and not hud.show_book and not hud.chart and equipped()!=ROD:
				# The first press takes the rod out (ashore, that sets the cooler down); the next one casts.
				aimed=false
				active_slot=slots.find(ROD)
				refresh_slots()
			elif tap and not trading and not inside and use_time<=0 and not dragging and not hud.show_book and not hud.chart and not airborne:
				var point: Variant=cast_spot()
				if point!=null:
					phase=Phase.CAST
					strolling=false
					timer=.86
					cast_from=actor().to_global(tip)
					cast_at=point
					var school:=-1
					for i in SHOALS.size():
						if Vector2(cast_at.x-SHOALS[i].x,cast_at.z-SHOALS[i].z).length()<7.0: school=i
					target=Catalog.roll(cast_at,day_minutes<360 or day_minutes>1120,school,bait)
					float_body.position=cast_from
					float_body.show()
					line_mesh.show()
				else:
					note="Move closer to the shore"
					timer=2
		Phase.CAST:
			status("Casting…","Casting…")
			var t := clampf((.56-timer)/.56,0,1)
			if t==0: cast_from=actor().to_global(tip)
			float_body.position = cast_from.lerp(cast_at,t)+Vector3.UP*sin(t*PI)*2.05
			if timer<=0:
				phase = Phase.WAIT
				sound(SPLASH,-6)
				timer = randf_range(1.35,2.5)
		Phase.WAIT:
			status("Watch the float","Watch the float")
			float_body.position.y = .025+.065*sin(clock*4)
			if timer<=0:
				phase = Phase.BITE
				sound(NIBBLE,-9)
				timer=3.5
		Phase.BITE:
			status("A bite!","Bite!  Space or click")
			float_body.position.y = -.09+.055*sin(clock*17)
			if tap or holding:
				phase=Phase.REEL
				reel.begin(target,Catalog.RANK[target],Catalog.FIGHT[target],Catalog.ROD_WIDTH[rod_kind])
				tension=.30
				hud.show_book=false
				hud.chart=false
				prize=painted(FISH[target],true)
				add_child(prize)
				if target in Catalog.FLAT: prize.get_child(0).rotation.x=PI/2
			elif timer<=0: finish("The fish slipped away")
		Phase.REEL:
			reel.advance(dt,holding)
			tension=lerpf(tension,.45 if reel.on_target else .81,1.-exp(-dt*3.))
			if reel.on_target and clock>next_tick:
				sound(CLICK,-20)
				next_tick=clock+.32
			hud.queue_redraw()
			var landing:=actor().to_global(Vector3(.4,.12,1.3))
			var sway:=Vector3(cos(reel.fish_angle)*.72,0,sin(reel.fish_angle)*.38)
			float_body.position=cast_at.lerp(landing,reel.progress)+sway*(1.-reel.progress)
			prize.position=float_body.position+Vector3(0,-.13,0)
			prize.rotation.y=lerp_angle(prize.rotation.y,PI+sin(reel.fish_angle)*.66,1.-exp(-dt*4.))
			if reel.escaped(): finish("The fish slipped the hook")
			elif reel.progress>=1.0: land_catch()
		Phase.LANDED:
			status("Landed a "+SPECIES[target]+"!",Catalog.GRADES[Catalog.RANK[target]])
			prize.position = actor().to_global(Vector3(.4,1.25+.18*sin(clock*3),.67))
			prize.rotation.y = .4*sin(clock*2)
			if timer<=0 or tap:
				finish("Catch recorded")
	if phase in [Phase.CAST,Phase.WAIT,Phase.BITE,Phase.REEL]:
		draw_cord(line_mesh,actor().to_global(tip),float_body.position+Vector3.UP*.17,Vector3.DOWN*(.03 if phase==Phase.REEL else .24),.010)
	elif phase==Phase.SAIL and not inside and use_time<=0:
		line_mesh.show()
		draw_cord(line_mesh,actor().to_global(tip),actor().to_global(tip+Vector3(.02,-.46,.02)),Vector3.RIGHT*.018,.009)
	sync_hand()
	if dragging: drag_motion(mouse_at)
	# The cooler shuts once it is out of reach, and its lid opens while a fish is held over it.
	if cooler_open and not (handling() and near_cooler() and movement().length()<.1): cooler_open=false
	deck.opening=cooler_open or (dragging and over_cooler(mouse_at))
	tide.set_shader_parameter("boat_xz",Vector2(boat.position.x,boat.position.z))
	tide.set_shader_parameter("heading",Vector2(cos(boat.rotation.y),-sin(boat.rotation.y)))
	tide.set_shader_parameter("speed",speed)
	tide.set_shader_parameter("float_active",float(float_body.visible))
	tide.set_shader_parameter("float_xz",Vector2(float_body.position.x,float_body.position.z))
	update_camera(dt)
