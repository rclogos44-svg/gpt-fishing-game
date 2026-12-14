extends Node3D
# The outdoor world: the home island, the sea round it, the sky, the sun and moonlight, lamps, shop doors and signs,
# gulls overhead, fish under the water and a few people about the wharf.

const Map = preload("res://island_map.gd")
const Catalog = preload("res://fish_catalog.gd")
const ISLAND = preload("res://assets/home_island.glb")
const DOOR = preload("res://assets/island_door.glb")
const OUTDOOR_FAR := 1600.0
const SHOP_NAMES := {"lures": "Lures & Tackle", "clothes": "Clothing", "pets": "Pet Shop", "boats": "Boat Shop"}

var mat_cache := {}
var tide := ShaderMaterial.new()
var sky_mat := ShaderMaterial.new()
var sunlight := DirectionalLight3D.new()
var environment := Environment.new()
var lamps: Array[MeshInstance3D] = []
var doors := {}
var beacon := Node3D.new()
var gulls: Array[Node3D] = []
# Where the grill stands, from the shack door, and which way its cooking side faces.
const GRILL_FROM_DOOR := Vector3(6.5, 0, -1.75)
const GRILL_TURN := 0.0
var grill: Node3D
var swimmers: Array[Node3D] = []
var swim_homes: Array[Vector3] = []
var folk: Array = []
var folk_paint := ShaderMaterial.new()
var cavern_paint: ShaderMaterial
var island_paint: ShaderMaterial
var cave_light := OmniLight3D.new()
var clock := 0.0
var daylight := 1.0
var dusk := 0.0

func paint(color: String) -> StandardMaterial3D:
	if not mat_cache.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(color)
		mat_cache[color] = mat
	return mat_cache[color]

func painted(scene: PackedScene, swimming := false) -> Node3D:
	var root: Node3D = scene.instantiate()
	var nodes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D: nodes.append(root)
	var key := "fish_paint" if swimming else "boat_paint"
	if not mat_cache.has(key):
		var material := ShaderMaterial.new()
		material.shader = preload("res://assets/paint.gdshader")
		material.set_shader_parameter("swimming", swimming)
		mat_cache[key] = material
	for item in nodes:
		item.material_override = mat_cache[key]
	return root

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
	var node := mesh_node(parent, geo, paint(color))
	node.position = pos
	node.scale = size3
	return node

func sea_ring(inner: float, outer: float) -> ArrayMesh:
	var corners := PackedVector3Array()
	for half in [inner, outer]:
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(Vector3(c.x, 0, c.y) * half)
	var faces := PackedInt32Array()
	for i in 4:
		var j := (i + 1) % 4
		faces.append_array([i, j, j + 4, i, j + 4, i + 4])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_INDEX] = faces
	var ring := ArrayMesh.new()
	ring.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return ring

# The sea bed's depth round the island as a small picture, for the water's shallows and surf.
func depth_texture() -> ImageTexture:
	Map.load_map()
	var img := Image.create(Map.nx, Map.nz, false, Image.FORMAT_L8)
	for j in Map.nz:
		for i in Map.nx:
			var h := Map.terrain(Map.x0 + Map.cell*i, Map.z0 + Map.cell*j)
			img.set_pixel(i, j, Color.from_hsv(0, 0, clampf(-h / 16.0, 0, 1)))
	return ImageTexture.create_from_image(img)

func _ready() -> void:
	Map.load_map()
	var island := painted(ISLAND)
	island_paint = mat_cache["boat_paint"].duplicate()
	island_paint.set_shader_parameter("windows", true)
	for part in island.find_children("*", "MeshInstance3D", true, false): part.material_override = island_paint
	add_child(island)
	camera_solid(island)
	var cave := painted(preload("res://assets/tide_cavern.glb"))
	add_child(cave)
	camera_solid(cave)
	cavern_paint = mat_cache["boat_paint"].duplicate()
	cavern_paint.set_shader_parameter("cavern",true)
	var mouth := Map.spot("cave_mouth")
	cavern_paint.set_shader_parameter("mouth",Vector4(mouth.x,mouth.z,Map.cave.out[0],Map.cave.out[1]))
	for part in cave.find_children("*","MeshInstance3D",true,false): part.material_override = cavern_paint
	var isle := painted(preload("res://assets/lantern_isle.glb"))
	add_child(isle)
	isle.position = Map.LIGHT
	camera_solid(isle)
	add_child(beacon)
	beacon.position = Map.LIGHT + Vector3(-1,12.3,-1.6)
	paint("fff2b6").shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1,1]:
		bead(beacon,Vector3(0,0,1.18*side),Vector3(.49,.59,.25),"fff2b6")
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(3200, 3200)
	mesh_node(self, floor_mesh, paint("347780")).position.y = -15
	paint("347780").shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ocean := PlaneMesh.new()
	ocean.size = Vector2(320, 320)
	ocean.subdivide_width = 120
	ocean.subdivide_depth = 120
	tide.shader = preload("res://assets/sea.gdshader")
	tide.set_shader_parameter("depth_map", depth_texture())
	tide.set_shader_parameter("cave_pool",Vector3(Map.spot("cave_pool").x,Map.spot("cave_pool").z,Map.cave.radius))
	tide.set_shader_parameter("depth_rect", Vector4(Map.x0, Map.z0, (Map.nx - 1) * Map.cell, (Map.nz - 1) * Map.cell))
	var inland := preload("res://assets/inland_water.glb").instantiate()
	add_child(inland)
	for part in inland.find_children("*", "MeshInstance3D", true, false):
		part.material_override = tide
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := mesh_node(self, ocean, tide)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_node(self, sea_ring(160, 2000), tide).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sunlight)
	sunlight.rotation_degrees = Vector3(-46, -39, 0)
	sunlight.light_color = Color("#fff0d8")
	sunlight.shadow_enabled = true
	sunlight.directional_shadow_max_distance = 52
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	sky_mat.shader = preload("res://assets/sky.gdshader")
	environment.sky.sky_material = sky_mat
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#e0ebf3")
	environment.ambient_light_energy = .75
	var glass := paint("ffd68d")
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for p in Map.lamps:
		lamps.append(bead(self, Vector3(p[0], p[1], p[2]), Vector3(.1, .15, .1), "ffd68d"))
	# Shop doors, each on its hinge, and the shop names on their boards.
	for name in Map.doors:
		var hinge: Array = Map.doors[name]
		var door := painted(DOOR)
		add_child(door)
		door.position = Vector3(hinge[0], hinge[1], hinge[2])
		doors[name] = door
	for name in SHOP_NAMES:
		sign_board(name, SHOP_NAMES[name])
	var fish_sign := Label3D.new()
	fish_sign.text = "FISH HOUSE"
	style_sign(fish_sign, 64)
	fish_sign.position = Map.spot("fishhouse_sign") + Vector3(0, 0, .03)
	add_child(fish_sign)
	add_name_tags()
	# A lantern glows in the back of the sea cave.
	add_child(cave_light)
	cave_light.position = Map.spot("cave_light")
	cave_light.light_color = Color("#ffc070")
	cave_light.light_energy = 1.6
	cave_light.omni_range = 7.0
	bead(self, Map.spot("cave_light"), Vector3(.06, .08, .06), "ffd68d")
	add_gulls()
	add_swimmers()
	add_folk()
	update_light(630)

# The words on the painted signs (hanging shop signs, fingerposts, the jetty arch), one Label3D per face.
func add_name_tags() -> void:
	for t in Map.signs:
		var label := Label3D.new()
		label.text = t[0]
		label.font = preload("res://assets/type/LiberationSerif-BoldItalic.ttf")
		label.font_size = int(t[5])
		label.pixel_size = .0042
		label.outline_size = 0
		label.modulate = Color(t[6])
		label.double_sided = false
		label.position = Vector3(t[1], t[2], t[3])
		label.rotation.y = float(t[4])
		add_child(label)

func style_sign(label: Label3D, px: int) -> void:
	label.font = preload("res://assets/type/LiberationSerif-BoldItalic.ttf")
	label.font_size = px
	label.pixel_size = .0072
	label.outline_size = 0
	label.modulate = Color("#fff2cf")
	label.double_sided = false

func sign_board(name: String, text: String) -> void:
	if not Map.spots.has(name + "_sign"): return
	var label := Label3D.new()
	label.text = text
	style_sign(label, 62 if text.length() < 12 else 52)
	label.position = Map.spot(name + "_sign")
	add_child(label)

# The land and buildings, as solid shapes the camera bumps into (nothing else collides with them).
func camera_solid(model: Node3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	add_child(body)
	for item in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = item.mesh
		var faces := mesh.get_faces()
		var shift: Transform3D = item.global_transform
		for i in faces.size(): faces[i] = shift * faces[i]
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		var holder := CollisionShape3D.new()
		holder.shape = shape
		body.add_child(holder)

func add_gulls() -> void:
	for i in 9:
		var bird := Node3D.new()
		add_child(bird)
		bead(bird, Vector3.ZERO, Vector3(.17, .09, .30), "f8ecd1")
		for side in [-1, 1]:
			var wing := Node3D.new()
			bird.add_child(wing)
			bead(wing, Vector3(side * .28, .07, .035), Vector3(.37, .045, .12), "f6e8ce")
			var end := bead(wing, Vector3(side * .60, .11, .13), Vector3(.17, .032, .085), "535e63")
			end.rotation.y = -side * .40
		bird.scale = Vector3.ONE * .55
		gulls.append(bird)

# Fish swimming alone in loose loops at their own depths, scattered round the island's waters.
static func grill_spot() -> Vector3:
	var p: Vector3 = Map.spot("shack_door") + GRILL_FROM_DOOR
	return Vector3(p.x, Map.ground(p.x, p.z), p.z)

func add_swimmers() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	var placed := 0
	var tries := 0
	while placed < 46 and tries < 4000:
		tries += 1
		var p := Vector3(dice.randf_range(-110, 110), 0, dice.randf_range(-90, 90))
		var depth := -Map.terrain(p.x, p.z)
		if depth < 2.2 or depth > 14 or -Map.inland(p.x, p.z) > 40: continue
		var kind := dice.randi_range(0, 13)
		var fish := painted(Catalog.MODELS[kind], true)
		add_child(fish)
		fish.scale = Vector3.ONE * Catalog.SIZE[kind] * dice.randf_range(.8, 1.1)
		if kind in Catalog.FLAT: fish.get_child(0).rotation.x = PI / 2
		swimmers.append(fish)
		swim_homes.append(p)
		placed += 1

	# The same models swim below the cave pool and appear on the line.
	for i in 8:
		var kind: int = Catalog.CAVE_FISH[i%4]
		var fish := painted(Catalog.MODELS[kind],true)
		add_child(fish)
		fish.scale = Vector3.ONE * Catalog.SIZE[kind]
		swimmers.append(fish)
		swim_homes.append(Map.spot("cave_pool")+Vector3(5.6,0,0).rotated(Vector3.UP,TAU*i/8))

func add_folk() -> void:
	folk_paint = mat_cache["boat_paint"].duplicate()
	folk_paint.set_shader_parameter("walking", true)
	var still_paint: ShaderMaterial = mat_cache["boat_paint"]
	# [model, where, facing, strolls between (x0, x1) along the boardwalk or stands]
	var people := [
		[preload("res://assets/fishmonger.glb"), Map.spot("buyer"), 0.0, null],
		[preload("res://assets/folk_fisherman.glb"), Vector3(-2.15, 1.8, 55.5), -PI * .5, null],
		[preload("res://assets/folk_lady.glb"), Vector3(-14, 1.8, 41.6), 0.0, Vector2(-26, 2)],
		[preload("res://assets/folk_gentleman.glb"), Vector3(14, 1.8, 43.2), 0.0, Vector2(4, 30)],
		[preload("res://assets/folk_child.glb"), Map.spot("beach") + Vector3(1.5, 0, 2.0), -1.2, null],
		[preload("res://assets/folk_baker.glb"), Vector3(26, Map.ground(26, 36.45), 36.45), -.18, null],
		[preload("res://assets/keeper.glb"), Map.KEEPER, -.35, null],
	]
	for p in people:
		var person: Node3D = (p[0] as PackedScene).instantiate()
		add_child(person)
		person.position = p[1]
		person.rotation.y = p[2]
		person.scale = Vector3.ONE * .72
		var walking: bool = p[3] != null
		for part in person.find_children("*", "MeshInstance3D", true, false):
			part.material_override = folk_paint if walking else still_paint
		folk.append([person, p[3], randf() * TAU])
	# Grandad's cat, asleep on the shack porch.
	var cat: Node3D = preload("res://assets/cat_curled.glb").instantiate()
	add_child(cat)
	cat.position = Map.spot("porch_cat")
	cat.rotation.y = .7
	cat.scale = Vector3.ONE * .8
	for part in cat.find_children("*", "MeshInstance3D", true, false): part.material_override = still_paint
	# Grandad's brick grill in the yard beside the shack: cook your catch on it.
	grill = preload("res://assets/shack_grill.glb").instantiate()
	add_child(grill)
	grill.position = grill_spot()
	grill.rotation.y = GRILL_TURN
	for part in grill.find_children("*", "MeshInstance3D", true, false): part.material_override = still_paint

func update_light(day_minutes: float) -> void:
	sky_mat.set_shader_parameter("sun_angle", (day_minutes - 360.0) * TAU / 1440.0)
	daylight = smoothstep(-.28, .27, sin((day_minutes - 360) * TAU / 1440))
	dusk = (1.0 - absf(2.0 * daylight - 1.0))
	for mat in [sky_mat, tide, folk_paint, island_paint, cavern_paint, mat_cache.get("boat_paint"), mat_cache.get("fish_paint")]:
		if mat == null: continue
		mat.set_shader_parameter("daylight", daylight)
		mat.set_shader_parameter("dusk", dusk)
	for lamp in lamps: lamp.visible = daylight < .48
	sunlight.light_energy = .15 + .85 * daylight
	environment.ambient_light_energy = .34 + .41 * daylight

func animate(dt: float) -> void:
	clock += dt
	beacon.rotation.y = clock*.84
	for i in swimmers.size():
		var seed := float(i * 7919 % 997) / 997.0
		var a := clock * (.16 + .08 * fmod(seed * 5.3, 1.0)) * (1.0 if i % 2 == 0 else -1.0) + seed * TAU
		var rx := 1.8 + 2.4 * fmod(seed * 2.9, 1.0)
		var rz := 1.2 + 1.8 * fmod(seed * 4.1, 1.0)
		var depth := -1.0 - 2.0 * fmod(seed * 6.7, 1.0) - .45 * sin(clock * .21 + seed * 9.0)
		var fish := swimmers[i]
		fish.position = swim_homes[i] + Vector3(rx * cos(a), depth, rz * sin(a))
		var heading := atan2(-rz * cos(a), -rx * sin(a)) + (0.0 if i % 2 == 0 else PI)
		fish.rotation = Vector3(.08 * sin(3 * a), heading + .08 * sin(clock * 7 + i), .035 * sin(a))
	for i in gulls.size():
		var a := clock * .09 + i * 2.2
		var bird := gulls[i]
		var home := Vector3(-10 + 18 * (i % 3), 0, 48 - 30 * (i % 2)) if i < 6 else Vector3(70, 0, -10)
		bird.position = home + Vector3(cos(a) * (8 + i), 6.5 + i * .5 + sin(2 * a) * .6, sin(a) * 6)
		bird.rotation.y = -a
		for j in 2:
			bird.get_child(j + 1).rotation.z = (-1 if j == 0 else 1) * (.13 + .32 * sin(clock * 3.6 + i))
	for f in folk:
		var person: Node3D = f[0]
		if f[1] == null: continue
		var span: Vector2 = f[1]
		f[2] += dt * 1.1 / maxf(1.0, span.y - span.x)
		var t := .5 - .5 * cos(f[2])
		var going := sin(f[2]) > 0
		person.position.x = lerpf(span.x, span.y, t)
		person.rotation.y = lerp_angle(person.rotation.y, PI / 2 if going else -PI / 2, 1 - exp(-dt * 6))
