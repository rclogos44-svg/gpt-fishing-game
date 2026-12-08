extends Node3D

const SKIFF = preload("res://assets/marigold_skiff.glb")
const ANGLER = preload("res://assets/angler.glb")
const LAND = preload("res://assets/bellwater_headlands.glb")
const FISH = [preload("res://assets/sprat.glb"),preload("res://assets/wrasse.glb"),preload("res://assets/bass.glb")]
const HUD = preload("res://hud.gd")
const SPECIES = ["Silver sprat","Copper wrasse","Lantern bass"]
const SHOALS = [Vector3(-2.6,0,3.7),Vector3(-7,0,-3.5),Vector3(7.6,0,-5.1)]
enum Phase { SAIL, CAST, WAIT, BITE, REEL, LANDED }
var phase := Phase.SAIL
var boat := Node3D.new()
var angler := Node3D.new()
var camera := Camera3D.new()
var frame := Vector3.ZERO
var camera_distance := 1.0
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
var counts := [0,0,0]
var logbook := ConfigFile.new()
var clock := 0.0
var timer := 0.0
var target := 0
var progress := 0.0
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
	add_child(painted(LAND))
	var mirrored: Node3D = painted(LAND)
	add_child(mirrored)
	mirrored.scale.y = -1
	for child in mirrored.find_children("*","MeshInstance3D",true,false):
		child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(340,340)
	mesh_node(self,floor_mesh,paint("347780")).position.y = -18
	paint("347780").shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ocean := PlaneMesh.new()
	ocean.size = Vector2(320,320)
	ocean.subdivide_width = 120
	ocean.subdivide_depth = 120
	tide.shader = preload("res://assets/tide.gdshader")
	var surface := mesh_node(self,ocean,tide)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-46,-39,0)
	sun.light_color = Color("#fff0d8")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 52
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://assets/sky.gdshader")
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e0ebf3")
	env.ambient_light_energy = .75
	add_child(camera)
	camera.environment = env
	camera.fov = 46
	camera.far = 185
	add_child(boat)
	boat.add_child(painted(SKIFF))
	boat.add_child(angler)
	angler.add_child(painted(ANGLER))
	boat.position = Vector3(.4,0,5.2)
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
	for i in 3:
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
		gulls.append(bird)
	var canvas := CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(hud)
	logbook.load("user://journal.cfg")
	for i in 3:
		counts[i] = logbook.get_value("catch",SPECIES[i],0)
	hud.counts = counts

func update_camera(dt: float) -> void:
	frame = frame.lerp(boat.position,1-exp(-dt*4.0))
	var offset := Vector3(0,5.4,9.6)*camera_distance
	camera.position = frame+offset
	camera.look_at(frame+Vector3(0,1.63,-3.9))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: camera_distance = maxf(.76,camera_distance-.08)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: camera_distance = minf(1.32,camera_distance+.08)
	if event is InputEventKey and event.keycode==KEY_SPACE and event.pressed and not event.echo:
		taps = true

func update_wildlife() -> void:
	for i in swimmers.size():
		var group := floori(i/5.0)
		var j := i%5
		var a := clock*(.35+.04*group)+j*.67
		var rx := 1.37+.15*j
		var rz := .70+.14*j
		var fish := swimmers[i]
		fish.position = SHOALS[group]+Vector3(rx*cos(a),-.16-.10*sin(2*a)-.048*j,rz*sin(a))
		fish.rotation = Vector3(.08*sin(3*a),atan2(-rz*cos(a),-rx*sin(a))+.08*sin(clock*7+j),.035*sin(a))
	for i in gulls.size():
		var a := clock*.10+i*2.2
		var bird := gulls[i]
		bird.position = Vector3(cos(a)*(7+i),4.6+i*.46+sin(2*a)*.55,-12+sin(a)*5)
		bird.rotation.y = -a
		for j in 2:
			bird.get_child(j+1).rotation.z = (-1 if j==0 else 1)*(.13+.32*sin(clock*3.6+i))

func status(action: String, detail: String) -> void:
	if hud.action!=action or hud.detail!=detail or phase==Phase.REEL:
		hud.action = action
		hud.detail = detail
		hud.queue_redraw()

func finish(message: String) -> void:
	phase = Phase.SAIL
	note = message
	timer = 3.0
	float_body.hide()
	line_mesh.hide()
	hud.tension = -1
	if is_instance_valid(prize): prize.queue_free()
	prize = null

func navigate(dt: float) -> void:
	var axis := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	axis += Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	axis = axis.limit_length()
	speed = move_toward(speed,axis.length(),dt*(1.7 if axis.length()>0 else 1.2))
	if axis.length()>.02:
		boat.rotation.y = lerp_angle(boat.rotation.y,atan2(-axis.y,axis.x),1-exp(-dt*5.8))
	var direction := Vector3(cos(boat.rotation.y),0,-sin(boat.rotation.y))
	var p := boat.position+direction*dt*4.0*speed
	var inlet := Vector2((p.x+12)/9.15,(p.z+9)/6.3).length()
	var point := Vector2((p.x-10)/6.95,(p.z+13)/6.4).length()
	if minf(inlet,point)>1 and not Rect2(-13.8,-7,3.6,8.8).has_point(Vector2(p.x,p.z)):
		boat.position.x = clampf(p.x,-17,18)
		boat.position.z = clampf(p.z,-14,13)
	for i in 3:
		if boat.position.distance_to(SHOALS[i])<boat.position.distance_to(SHOALS[target]): target=i

func _physics_process(dt: float) -> void:
	clock += dt
	timer -= dt
	var tap := taps or Input.is_action_just_pressed("ui_select")
	taps = false
	var holding := Input.is_action_pressed("ui_select")
	boat.position.y = .045*sin(clock*1.8)
	boat.rotation.z = .021*sin(clock*1.5)
	boat.rotation.x = .032*sin(clock*1.9+.3)
	angler.rotation.x = .025*sin(clock*1.9)-(.07 if phase==Phase.REEL else 0.0)
	tip = Vector3(1.70,2.04,1.02)
	var bend := .14
	if phase==Phase.CAST:
		tip.y += .68*sin(PI*clampf(timer/.55,0,1))
	elif phase==Phase.REEL:
		tip.y -= tension*.48
		bend += tension*.29
	draw_cord(rod,Vector3(.05,1.04,.36),tip,Vector3(0,bend,0),.019)
	update_wildlife()
	if phase!=Phase.SAIL: speed = move_toward(speed,0,dt*2)
	match phase:
		Phase.SAIL:
			navigate(dt)
			var close := boat.position.distance_to(SHOALS[target])<5.5
			if timer>0: status(note,"Sail with WASD or the arrow keys")
			elif close: status("Cast into the school","Space to cast   ·   WASD to sail")
			else: status("Look for schooling fish","WASD or arrow keys to sail")
			if tap and close:
				phase = Phase.CAST
				timer = .55
				cast_from = boat.to_global(tip)
				cast_at = SHOALS[target]+Vector3(.3*cos(clock),.02,.34*sin(clock))
				float_body.position = cast_from
				float_body.show()
				line_mesh.show()
		Phase.CAST:
			status("Casting…","Watch where the float lands")
			var t := clampf(1-timer/.55,0,1)
			float_body.position = cast_from.lerp(cast_at,t)+Vector3.UP*sin(t*PI)*1.25
			if timer<=0:
				phase = Phase.WAIT
				sound(SPLASH,-6)
				timer = randf_range(1.35,2.5)
		Phase.WAIT:
			status("Watch the float","Wait for the fish to pull it under")
			float_body.position.y = .025+.065*sin(clock*4)
			if tap: finish("Too soon — try another cast")
			elif timer<=0:
				phase = Phase.BITE
				sound(NIBBLE,-9)
				timer=1.65
		Phase.BITE:
			status("A bite!","Press Space to set the hook")
			float_body.position.y = -.09+.055*sin(clock*17)
			if tap:
				phase=Phase.REEL
				progress=0
				tension=.12
				prize=painted(FISH[target],true)
				add_child(prize)
			elif timer<=0: finish("The fish slipped away")
		Phase.REEL:
			tension = maxf(0,tension+dt*((.52+.13*target+.14*sin(clock*3)) if holding else -.90))
			progress = clampf(progress+dt*(.36 if holding else -.055),0,1)
			if holding and clock>next_tick:
				sound(CLICK,-16)
				next_tick=clock+.19
			hud.tension = minf(tension,1)
			status("Ease the line!" if tension>.73 else "Reel it in","Hold Space to reel   ·   Release to ease")
			float_body.position = cast_at.lerp(boat.to_global(Vector3(.4,.12,1.3)),progress)+Vector3(sin(clock*5)*.17,0,cos(clock*4)*.10)
			prize.position = float_body.position+Vector3(0,-.09,0)
			prize.rotation.y = clock*.9
			if tension>=1: finish("Line snapped — ease off sooner")
			elif progress>=1:
				counts[target]+=1
				logbook.set_value("catch",SPECIES[target],counts[target])
				logbook.save("user://journal.cfg")
				phase = Phase.LANDED
				sound(CHIME,-9)
				timer = 2.6
				hud.tension = -1
				float_body.hide()
				line_mesh.hide()
		Phase.LANDED:
			status("Landed a "+SPECIES[target]+"!","Recorded in your catch journal")
			prize.position = boat.to_global(Vector3(.4,1.25+.18*sin(clock*3),.67))
			prize.rotation.y = .4*sin(clock*2)
			if timer<=0 or tap: finish("Catch recorded")
	if phase in [Phase.CAST,Phase.WAIT,Phase.BITE,Phase.REEL]:
		draw_cord(line_mesh,boat.to_global(tip),float_body.position+Vector3.UP*.17,Vector3.DOWN*(.03 if phase==Phase.REEL else .24),.010)
	elif phase==Phase.SAIL:
		line_mesh.show()
		draw_cord(line_mesh,boat.to_global(tip),boat.to_global(tip+Vector3(.02,-.46,.02)),Vector3.RIGHT*.018,.009)
	tide.set_shader_parameter("boat_xz",Vector2(boat.position.x,boat.position.z))
	tide.set_shader_parameter("heading",Vector2(cos(boat.rotation.y),-sin(boat.rotation.y)))
	tide.set_shader_parameter("speed",speed)
	tide.set_shader_parameter("float_active",float(float_body.visible))
	tide.set_shader_parameter("float_xz",Vector2(float_body.position.x,float_body.position.z))
	update_camera(dt)
