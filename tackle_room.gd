extends Node3D
# Inside the tackle shop in Brindlemouth: a lit room far from the bay, like the cabin, with the baits in a glass case
# and the bigger coolers on a plinth. Point at one to see it lift; click it for its card.

const ORIGIN := Vector3(520,100,400)
const ENTRY := Vector3(2.35,0,1.45)
const DOOR := Vector3(2.35,0,2.0)
# What's on show, in the order the shop's deals count them: the three baits, the tin-lined cooler and the ice chest,
# then the three rods standing in the rack on the back wall.
const SPOTS := [Vector3(-1.9,.712,.05),Vector3(-1.1,.712,.05),Vector3(-.3,.712,.05),Vector3(-2.62,.12,1.35),Vector3(-1.98,.12,1.35),
	Vector3(.95,1.45,-2.12),Vector3(.95,1.75,-2.12),Vector3(.95,2.05,-2.12)]
# A rod lies across its pegs on the back wall, butt to the left, reel out from the wall; a touch shorter to fit.
const ROD_LIE := Basis(Vector3(0,-.92,0),Vector3(.92,0,0),Vector3(0,0,.92))
const FIRST_ROD := 5
var ambience := Environment.new()
var items: Array[Node3D] = []
var hovered := -1
var clock := 0.0

func _ready() -> void:
	position=ORIGIN
	var wood := StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo=true
	wood.cull_mode=BaseMaterial3D.CULL_DISABLED
	var parts: Array[Node3D]=[preload("res://assets/tackle_room.glb").instantiate()]
	for scene in [preload("res://assets/bait_ragworm.glb"),preload("res://assets/bait_squid.glb"),preload("res://assets/bait_spinner.glb"),preload("res://assets/cooler_tin.glb"),preload("res://assets/cooler_ice.glb"),
			preload("res://assets/rod_greenheart.glb"),preload("res://assets/rod_splitcane.glb"),preload("res://assets/rod_brass.glb")]:
		var item: Node3D=scene.instantiate()
		var holder:=Node3D.new()
		holder.add_child(item)
		items.append(holder)
		parts.append(holder)
	for i in items.size():
		items[i].position=SPOTS[i]
		if i>=FIRST_ROD:
			items[i].basis=ROD_LIE
		elif i>=3:
			items[i].scale=Vector3.ONE*.78
			items[i].rotation.y=.35
		else:
			items[i].scale=Vector3.ONE*1.25
	var keeper: Node3D=preload("res://assets/folk_gentleman.glb").instantiate()
	keeper.position=Vector3(2.1,0,-1.75)
	keeper.scale=Vector3.ONE*.72
	parts.append(keeper)
	for part in parts:
		add_child(part)
		for mesh in part.find_children("*","MeshInstance3D",true,false):
			mesh.material_override=wood
			mesh.layers=2
	ambience.background_mode=Environment.BG_COLOR
	ambience.background_color=Color("#233638")
	ambience.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	ambience.ambient_light_color=Color("#fff0d2")
	ambience.ambient_light_energy=.95
	for light in [[Vector3(-1.1,2.3,.1),Color("#ffd89a"),1.5,4.5],[Vector3(2.0,2.2,-1.0),Color("#ffb863"),1.2,4.0],[Vector3(-2.6,2.0,1.5),Color("#dde8e1"),.7,4.0]]:
		var lamp:=OmniLight3D.new()
		add_child(lamp)
		lamp.position=light[0]
		lamp.light_color=light[1]
		lamp.light_energy=light[2]
		lamp.omni_range=light[3]
		lamp.light_cull_mask=2

func _process(dt: float) -> void:
	if not visible: return
	clock+=dt
	for i in items.size():
		var lift:=(.07 if i<FIRST_ROD else .04)+.015*sin(clock*3.0) if i==hovered else 0.0
		items[i].position.y=lerpf(items[i].position.y,SPOTS[i].y+lift,1-exp(-dt*12))
		if i<3: items[i].rotation.y=items[i].rotation.y+dt*1.2 if i==hovered else lerp_angle(items[i].rotation.y,0.0,1-exp(-dt*6))

# The item under the pointer, or -1.
func item_at(camera: Camera3D, screen: Vector2) -> int:
	var best:=-1
	var best_distance:=64.0
	for i in items.size():
		var d:float
		if i>=FIRST_ROD:
			# A rod is long and thin: anywhere along it counts.
			var low:=camera.unproject_position(ORIGIN+SPOTS[i]+ROD_LIE*Vector3(0,.2,0))
			var high:=camera.unproject_position(ORIGIN+SPOTS[i]+ROD_LIE*Vector3(0,2.2,0))
			d=Geometry2D.get_closest_point_to_segment(screen,low,high).distance_to(screen)*1.6
		else:
			var centre:Vector3=ORIGIN+SPOTS[i]+Vector3(0,.12 if i<3 else .25,0)
			d=camera.unproject_position(centre).distance_to(screen)
		if d<best_distance:
			best_distance=d
			best=i
	return best

static func walkable(p: Vector3) -> bool:
	var q:=Vector2(p.x,p.z)
	if not Rect2(-2.95,-1.95,5.95,3.95).has_point(q): return false
	# The counter and the space behind it, the bait case and the cooler plinth.
	for rect:Rect2 in [Rect2(1.05,-2.4,2.2,1.75),Rect2(-2.45,-.5,2.7,1.1),Rect2(-3.2,.7,1.75,1.3),Rect2(1.05,-2.4,1.4,.5)]:
		if rect.has_point(q): return false
	return true

static func at_door(p: Vector3) -> bool:
	return p.z>1.5 and p.x>1.5
