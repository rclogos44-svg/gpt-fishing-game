extends Node3D

const SHOALS = [Vector3(-8,0,3), Vector3(4,0,-4), Vector3(11,0,5)]
const SPECIES = ["Silver sprat", "Copper wrasse", "Lantern bass"]
const ISLANDS = [Vector3(-13,0,-6), Vector3(13,0,-8)]
enum Phase { SAIL, WAIT, BITE, REEL }
var phase := Phase.SAIL
var boat := Node3D.new()
var markers: Array[Node3D] = []
var glints := MultiMeshInstance3D.new()
var bobber: MeshInstance3D
var status := Label.new()
var journal := Label.new()
var clock := 0.0
var timer := 0.0
var target := 0
var progress := 0.0
var tension := 0.0
var message := ""
var counts := [0,0,0]
var logbook := ConfigFile.new()
var materials := {}

func shape(parent: Node3D, mesh: PrimitiveMesh, pos: Vector3, tint: String) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	if not materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		materials[tint] = mat
	obj.material_override = materials[tint]
	obj.mesh = mesh
	parent.add_child(obj)
	obj.position = pos
	return obj

func box(parent: Node3D, pos: Vector3, size: Vector3, tint: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return shape(parent, mesh, pos, tint)

func taper(parent: Node3D, pos: Vector3, bottom: float, top: float, h: float, tint: String, sides := 9) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = h
	mesh.radial_segments = sides
	mesh.rings = 0
	return shape(parent, mesh, pos, tint)

func _ready() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 26
	camera.position = Vector3(0,26,19)
	camera.look_at(Vector3.ZERO)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-58,-32,0)
	sun.light_color = Color("ffebb9")
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e5f3fa")
	env.ambient_light_energy = 0.75
	camera.environment = env
	box(self, Vector3(0,-0.35,0), Vector3(100,0.45,100), "298d96")
	var rng := RandomNumberGenerator.new()
	rng.seed = 621
	glints.multimesh = MultiMesh.new()
	glints.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var fleck := BoxMesh.new()
	fleck.size = Vector3(0.48,0.013,0.055)
	glints.multimesh.mesh = fleck
	glints.multimesh.instance_count = 290
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("69bebb")
	glints.material_override = mat
	add_child(glints)
	for i in 290:
		glints.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(rng.randf_range(-24,24),-0.11,rng.randf_range(-19,17))))
	for loc in ISLANDS:
		taper(self,loc,4.9,4.45,0.22,"91cabb")
		taper(self,loc+Vector3.UP*0.44,4.45,3.7,1.2,"ad876b")
		taper(self,loc+Vector3.UP,3.78,3.5,0.32,"9cae65")
		for i in 7:
			var p: Vector3 = loc + Vector3(cos(i*0.8)*2.9,2.1,sin(i*0.8)*2.8)
			taper(self,p,0.68,0,2.25,"376d58",6)
			taper(self,p+Vector3.UP*0.64,0.53,0,1.85,"508564",6)
	var light: Vector3 = ISLANDS[1]+Vector3.UP*1.2
	for i in 4:
		taper(self,light+Vector3.UP*(0.5+i),1.0-i*0.1,0.9-i*0.1,1.0,["fff0cd","b64f42"][i%2])
	taper(self,light+Vector3.UP*4.4,0.65,0.65,0.8,"ffc768")
	taper(self,light+Vector3.UP*5.1,1,0,0.7,"334a51")
	for i in 3:
		var p: Vector3 = ISLANDS[0]+Vector3(-1.8+i*1.65,1.9,0)
		box(self,p,Vector3(1.35,1.45,1.65),"ffe2ae")
		var roof := taper(self,p+Vector3.UP*1.03,1.22,0,0.8,"b64f42",4)
		roof.rotation.y = PI/4
		box(self,p+Vector3(0,0,0.84),Vector3(0.45,0.63,0.05),"385769")
	for i in 11:
		box(self,Vector3(-12,0.23,-3+i*0.33),Vector3(1.55,0.22,0.30),"b68760")
	add_child(boat)
	boat.position = Vector3(-6,0,6)
	var hull := taper(boat,Vector3.UP*0.19,0.61,0.84,0.58,"9d4438",8)
	hull.scale.z = 2
	var deck := taper(boat,Vector3.UP*0.52,0.82,0.82,0.12,"f5d6a0",8)
	deck.scale.z = 2
	box(boat,Vector3(0,0.96,-0.28),Vector3(1.1,0.83,1.12),"ffdfa6")
	box(boat,Vector3(0,1.02,0.292),Vector3(0.86,0.39,0.03),"2e5462")
	box(boat,Vector3(0,1.44,-0.28),Vector3(1.36,0.17,1.39),"32696a")
	taper(boat,Vector3(0.31,1.71,-0.53),0.13,0.13,0.48,"4e4744")
	for p in SHOALS:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.89
		ring.outer_radius = 0.98
		ring.rings = 32
		ring.ring_segments = 4
		markers.append(shape(self,ring,p,"ceeed9"))
	bobber = taper(self,Vector3.ZERO,0.13,0.1,0.38,"ff8157")
	bobber.hide()
	var ui := CanvasLayer.new()
	add_child(ui)
	var panel := PanelContainer.new()
	ui.add_child(panel)
	panel.position = Vector2(20,16)
	var rows := VBoxContainer.new()
	panel.add_child(rows)
	var title := Label.new()
	title.text = "Bellwater Cove"
	title.add_theme_font_size_override("font_size",26)
	rows.add_child(title)
	rows.add_child(journal)
	ui.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	status.offset_top = -57
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_constant_override("outline_size",7)
	logbook.load("user://journal.cfg")
	for i in 3:
		counts[i] = logbook.get_value("catch",SPECIES[i],0)
	update_log()

func update_log() -> void:
	journal.text = "%s  %d   ·   %s  %d   ·   %s  %d" % [SPECIES[0],counts[0],SPECIES[1],counts[1],SPECIES[2],counts[2]]

func finish(note: String) -> void:
	phase = Phase.SAIL
	message = note
	timer = 2.2
	bobber.hide()

func _physics_process(dt: float) -> void:
	clock += dt
	timer -= dt
	glints.position.x = sin(clock*0.4)*0.3
	for i in markers.size():
		var radius := 0.65+fmod(clock*0.5+i*0.34,0.7)
		markers[i].scale = Vector3(radius,0.35,radius)
	boat.position.y = sin(clock*2.2)*0.045
	var tap := Input.is_action_just_pressed("ui_select")
	match phase:
		Phase.SAIL:
			var axis := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
			var motion := Vector3(axis.x,0,axis.y)
			var next := boat.position+motion*dt*4.8
			if motion.length()>0.05:
				boat.rotation.y = lerp_angle(boat.rotation.y,atan2(-axis.x,-axis.y),minf(1,dt*6))
				if next.distance_to(ISLANDS[0])>5.2 and next.distance_to(ISLANDS[1])>5.2 and not Rect2(-13.5,-4,3,5.2).has_point(Vector2(next.x,next.z)):
					boat.position.x = clampf(next.x,-16,16)
					boat.position.z = clampf(next.z,-9,10)
			for i in 3:
				if boat.position.distance_to(SHOALS[i])<boat.position.distance_to(SHOALS[target]):
					target = i
			var close := boat.position.distance_to(SHOALS[target])<4.6
			status.text = "Space  ·  Cast into the ripple" if close else "Arrow keys  ·  Sail toward a ripple"
			if timer>0: status.text = message
			if tap and close:
				phase = Phase.WAIT
				timer = 1.4+randf()
				bobber.position = SHOALS[target]
				bobber.show()
		Phase.WAIT:
			status.text = "Watch the float…"
			if tap: finish("Too early! Give the fish time.")
			elif timer<=0:
				phase = Phase.BITE
				timer = 1.3
		Phase.BITE:
			status.text = "Bite!  Press Space to hook"
			bobber.position.y = -0.12
			if tap:
				phase = Phase.REEL
				progress = 0
				tension = 0.1
			elif timer<=0: finish("It slipped away")
		Phase.REEL:
			var pulling := Input.is_action_pressed("ui_select")
			tension = maxf(0,tension+dt*(0.60 if pulling else -0.93))
			progress = maxf(0,progress+dt*(0.41 if pulling else -0.05))
			status.text = "Hold Space to reel • Release to ease   |   Catch %d%%   ·   Tension %d%%" % [progress*100,tension*100]
			if tension>=1: finish("Line snapped! Ease off sooner.")
			elif progress>=1:
				counts[target] += 1
				logbook.set_value("catch",SPECIES[target],counts[target])
				logbook.save("user://journal.cfg")
				update_log()
				finish("Landed a %s!" % SPECIES[target])
