extends Node3D
# Inside a shop: a lit room far from the island, seen through a fixed camera like grandad's cabin, with things on show.
# Point at one and it lifts; click it for its card. The shop's layout comes from a definition (see main.gd's SHOPS).

var origin := Vector3.ZERO
var entry := Vector3.ZERO
var door := Vector3.ZERO
var bounds := Rect2()
var walls: Array = []
var camera_size := 6.3
var camera_offset := Vector3(2.1, 4.55, 6.6)
var camera_aim := Vector3(0, .74, 0)
var ambience := Environment.new()
var items: Array[Node3D] = []
var spots: Array = []
var lifts: Array = []
var spins: Array = []
var ids: Array = []
var hovered := -1
var clock := 0.0
var greeting := ""

func setup(def: Dictionary, at: Vector3) -> void:
	origin = at
	position = at
	entry = def.entry
	door = def.door
	bounds = def.bounds
	walls = def.get("walls", [])
	camera_size = def.get("camera_size", 6.3)
	camera_offset = def.get("camera_offset", camera_offset)
	camera_aim = def.get("camera_aim", camera_aim)
	greeting = def.get("greeting", "")
	var wood := StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo = true
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	var parts: Array[Node3D] = [(def.room as PackedScene).instantiate()]
	for d in def.get("decor", []):
		var thing: Node3D = (d[0] as PackedScene).instantiate()
		thing.position = d[1]
		thing.scale = Vector3.ONE * float(d[2])
		thing.rotation.y = float(d[3]) if d.size() > 3 else 0.0
		parts.append(thing)
	for d in def.items:
		var holder := Node3D.new()
		var thing: Node3D = (d.scene as PackedScene).instantiate()
		holder.add_child(thing)
		holder.position = d.at
		holder.scale = Vector3.ONE * float(d.get("scale", 1.0))
		holder.rotation.y = float(d.get("turn", 0.0))
		if d.has("basis"): holder.basis = d.basis
		items.append(holder)
		spots.append(d.at)
		lifts.append(float(d.get("lift", .07)))
		spins.append(bool(d.get("spin", false)))
		ids.append(d.id)
		parts.append(holder)
	if def.has("keeper"):
		var keeper: Node3D = (def.keeper as PackedScene).instantiate()
		keeper.position = def.keeper_at
		keeper.rotation.y = def.get("keeper_turn", 0.0)
		keeper.scale = Vector3.ONE * .72
		parts.append(keeper)
	for part in parts:
		add_child(part)
		for mesh in part.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = wood
			mesh.layers = 2
	ambience.background_mode = Environment.BG_COLOR
	ambience.background_color = Color("#233638")
	ambience.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambience.ambient_light_color = Color("#fff0d2")
	ambience.ambient_light_energy = .95
	for light in def.get("lights", [[Vector3(-1.1, 2.3, .1), Color("#ffd89a"), 1.5, 4.5], [Vector3(2.0, 2.2, -1.0), Color("#ffb863"), 1.2, 4.0], [Vector3(-2.6, 2.0, 1.5), Color("#dde8e1"), .7, 4.0]]):
		var lamp := OmniLight3D.new()
		add_child(lamp)
		lamp.position = light[0]
		lamp.light_color = light[1]
		lamp.light_energy = light[2]
		lamp.omni_range = light[3]
		lamp.light_cull_mask = 2
	hide()

func _process(dt: float) -> void:
	if not visible: return
	clock += dt
	for i in items.size():
		var lift: float = (float(lifts[i]) + .015 * sin(clock * 3.0)) if i == hovered else 0.0
		items[i].position.y = lerpf(items[i].position.y, float(spots[i].y) + lift, 1 - exp(-dt * 12))
		if spins[i]:
			items[i].rotation.y = items[i].rotation.y + dt * 1.2 if i == hovered else lerp_angle(items[i].rotation.y, 0.0, 1 - exp(-dt * 6))

# The item under the pointer, or -1.
func item_at(camera: Camera3D, screen: Vector2) -> int:
	var best := -1
	var best_distance := 70.0
	for i in items.size():
		var centre: Vector3 = origin + spots[i] + Vector3(0, .15, 0)
		var d := camera.unproject_position(centre).distance_to(screen)
		if d < best_distance:
			best_distance = d
			best = i
	return best

func walkable(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	if not bounds.has_point(q): return false
	for rect: Rect2 in walls:
		if rect.has_point(q): return false
	return true

func at_door(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(Vector2(door.x, door.z)) < .75

func place_camera(camera: Camera3D) -> void:
	camera.environment = ambience
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = camera_size
	camera.position = origin + camera_offset
	camera.look_at(origin + camera_aim)
