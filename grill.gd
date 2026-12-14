extends Node3D
# A close-up of the cooking surface. Input and all landing positions use table-local coordinates.
const SIDE_TIME := 3.0
const FLIP_TIME := .58
const GRATE := Vector3(-1.19,.09,0)
const PLATE := Vector3(1.68,-.24,0)
const SIZZLE = preload("res://assets/audio/sizzle.wav")
var game: Node
var cam := Camera3D.new()
var tool: Node3D
var pivot := Node3D.new()
var fish := MeshInstance3D.new()
var table_paint: ShaderMaterial
var fish_paint: ShaderMaterial
var tool_paint: ShaderMaterial
var times := Vector2.ZERO
var flips := 0
var air := 0.
var serving := 0.
var held := false
var pressed := false
var tip := GRATE
var rest := GRATE
var takeoff := GRATE
var destination := GRATE
var grab_z := 0.
var offset := Vector3.ZERO
var thickness := 0.
var hint := ""
var hint_time := 0.
var yaw := -.24
var steam := CPUParticles3D.new()

func setup_steam() -> void:
	add_child(steam)
	steam.amount = 11
	steam.lifetime = .94
	steam.direction = Vector3.UP
	steam.spread = 17
	steam.gravity = Vector3(.19,.39,0)
	steam.initial_velocity_min = .28
	steam.initial_velocity_max = .55
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	steam.emission_box_extents = Vector3(.54,.015,.09)
	steam.scale_amount_min = .5
	steam.scale_amount_max = 1.15
	var puff := SphereMesh.new()
	puff.radius = .065
	puff.height = .19
	puff.radial_segments = 6
	puff.rings = 3
	var mist := StandardMaterial3D.new()
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist.vertex_color_use_as_albedo = true
	puff.material = mist
	steam.mesh = puff
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1,.95,.85,0),Color(1,.95,.85,.22),Color(1,.95,.85,0)])
	fade.offsets = PackedFloat32Array([0.,.25,1.])
	steam.color_ramp = fade
	steam.emitting = false

func paint(part: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/grill.gdshader")
	mat.set_shader_parameter("part",part)
	return mat

func model(scene: PackedScene, mat: Material) -> Node3D:
	var node: Node3D = scene.instantiate()
	add_child(node)
	for item in node.find_children("*","MeshInstance3D",true,false): item.material_override = mat
	return node

func _ready() -> void:
	position = Vector3(0,700,0)
	table_paint = paint(0)
	fish_paint = paint(1)
	tool_paint = paint(2)
	model(preload("res://assets/grill_table.glb"),table_paint)
	tool = model(preload("res://assets/grill_turner.glb"),tool_paint)
	add_child(pivot)
	pivot.add_child(fish)
	fish.material_override = fish_paint
	add_child(cam)
	cam.fov = 38
	setup_steam()
	cam.far = 16
	cam.position = Vector3(0,4.9,3.9)
	cam.look_at(global_position)
	hide()

func begin(mesh: Mesh) -> void:
	fish.mesh = mesh
	var bounds := mesh.get_aabb()
	var ratio := minf(1.85/bounds.size.x,1.08/bounds.size.y)
	fish.scale = Vector3.ONE*ratio
	fish.position = -bounds.get_center()*ratio
	thickness = bounds.size.z*ratio*.5
	fish_paint.set_shader_parameter("mesh_center",bounds.get_center())
	fish_paint.set_shader_parameter("mesh_size",bounds.size)
	times = Vector2.ZERO
	flips = 0
	air = 0.
	serving = 0.
	pressed = false
	held = false
	hint_time = 0.
	offset = Vector3.ZERO
	yaw = -.24
	rest = GRATE
	tip = GRATE + Vector3(.34,0,.66)
	show()
	cam.make_current()
	pose()
	game.sound(SIZZLE,-16)

func close() -> void:
	game.camera.make_current()
	steam.emitting = false
	hide()
	pressed = false
	held = false

func ready_to_serve() -> bool:
	return flips >= 2 and minf(times.x,times.y) >= SIDE_TIME

func screen(local: Vector3) -> Vector2:
	return cam.unproject_position(to_global(local))

func on_table(pixel: Vector2) -> Vector3:
	var origin := to_local(cam.project_ray_origin(pixel))
	var ray := cam.project_ray_normal(pixel)
	return origin + ray*((GRATE.y-origin.y)/ray.y)

func point(at: Vector3) -> void:
	tip = Vector3(clampf(at.x,-3.,3.),GRATE.y,clampf(at.z,-1.64,1.58))
	if pressed and not held and air <= 0. and absf(tip.x-rest.x)<.73 and absf(tip.z-rest.z)<.5:
		held = true
		grab_z = tip.z
		hint_time = 0.

func over_plate() -> bool:
	return Vector2(tip.x-PLATE.x,tip.z).length()<1.13

func on_grate(at: Vector3) -> Vector3:
	return Vector3(clampf(at.x,GRATE.x-.47,GRATE.x+.47),GRATE.y,clampf(at.z,-.48,.48))

func flip() -> void:
	if air>0. or serving>0.: return
	takeoff = tip+Vector3.UP*.28 if held else rest
	destination = on_grate(tip) if held else rest
	if not held: tip = rest
	pressed = false
	held = false
	offset = Vector3.ZERO
	air = FLIP_TIME
	hint_time = 0.

func serve() -> void:
	if air>0. or serving>0.: return
	if ready_to_serve():
		takeoff = tip+Vector3.UP*.28 if held else rest
		serving = .9
	else:
		hint = "Flip twice before serving" if flips < 2 else "Finish both sides first"
		hint_time = 1.5
	held = false
	pressed = false

func handle(event: InputEvent) -> void:
	if serving>0.: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E, KEY_ESCAPE: game.end_grill(false)
			KEY_SPACE: flip()
			KEY_ENTER, KEY_KP_ENTER: serve()
			KEY_Q: yaw -= .22
			KEY_R: yaw += .22
		return
	if event is InputEventMouseMotion:
		point(on_table(event.position)+offset)
	if not event is InputEventMouseButton: return
	if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		yaw += .18 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -.18
		return
	if event.button_index != MOUSE_BUTTON_LEFT: return
	var at := on_table(event.position)
	if event.pressed:
		if game.hud.grill_cancel().has_point(event.position):
			game.end_grill(false)
			return
		pressed = true
		offset = Vector3.ZERO
		# Touch can start on the wooden grip as well as on the fish.
		var along := (at-tip).rotated(Vector3.UP,-yaw)
		if absf(along.x)<.23 and along.z>.5 and along.z<1.65: offset = tip-at
		point(at+offset)
	elif pressed:
		point(at+offset)
		offset = Vector3.ZERO
		pressed = false
		if not held: return
		if over_plate(): serve()
		elif grab_z-tip.z > .37 and tip.x < .45: flip()
		else:
			rest = on_grate(tip)
			held = false

func advance(dt: float) -> void:
	hint_time = maxf(0.,hint_time-dt)
	if serving>0.:
		serving = maxf(0.,serving-dt)
		if serving<=0.:
			game.end_grill(true)
			return
	elif air>0.:
		air = maxf(0.,air-dt)
		if air<=0.:
			flips += 1
			rest = destination
			game.sound(SIZZLE,-13)
	elif not held:
		var side := flips%2
		var before := times[side]
		times[side] = minf(SIDE_TIME,before+dt)
		if before < SIDE_TIME and times[side] >= SIDE_TIME: game.sound(game.CHIME,-19)
	pose()

func pose() -> void:
	var bottom := rest
	var roll := 0.
	if air>0.:
		var t := 1.-air/FLIP_TIME
		roll = smoothstep(0.,1.,t)
		# Pull a far-edge toss back toward the grate as it rises.
		var arc := 4.*t*(1.-t)
		bottom = takeoff.lerp(destination,t)
		bottom.z = lerpf(bottom.z,maxf(-.18,bottom.z),arc)
		bottom.y += .62*arc
	elif serving>0.:
		var t := clampf((.9-serving)/.57,0.,1.)
		bottom = takeoff.lerp(PLATE,smoothstep(0.,1.,t))+Vector3.UP*(.32*sin(t*PI))
	elif held: bottom = tip + Vector3.UP*.28
	pivot.position = bottom + Vector3.UP*thickness
	pivot.rotation.x = -PI*.5 + (flips%2+roll)*PI
	steam.position = rest + Vector3.UP*(thickness*1.6)
	steam.emitting = not held and air<=0. and serving<=0.
	tool.position = tip+Vector3.UP*(.255 if held else .028)
	if serving>0.: tool.position.z += 1.7*smoothstep(0.,.56,.9-serving)
	tool.rotation = Vector3(-.19*sin(PI*air/FLIP_TIME),yaw,0)
	table_paint.set_shader_parameter("fish_pos",Vector2(bottom.x,bottom.z))
	table_paint.set_shader_parameter("lift",clampf(bottom.y,0.,1.))
	for mat in [tool_paint,table_paint]:
		mat.set_shader_parameter("tool_pos",Vector2(tool.position.x,tool.position.z))
	fish_paint.set_shader_parameter("heat",times/SIDE_TIME)
