extends Node3D
const Catalog = preload("res://fish_catalog.gd")

const ORIGIN := Vector3(400,100,400)
const ENTRY := Vector3(.32,.04,1.60)
const BED := Rect2(-2.02,-1.56,1.26,2.14)
const TABLE := Rect2(.395,-1.71,.89,.66)
# Grandad's plans on an easel by the back wall: E there to build the shack up.
const PLANS := Rect2(-.47,-1.74,.54,.44)
# The hatch to the basement, once it's dug (in the free corner by the foot of the bed).
const TRAPDOOR := Rect2(-1.84,.85,.78,.66)
const ARMCHAIR := Rect2(.9,.5,.66,.86)
# Things the plans add, by build key: [model, where, turn].
const DECOR := {
	"plants": [preload("res://assets/shack_plants.glb"), Vector3.ZERO, 0.0],
	"bunting": [preload("res://assets/shack_bunting.glb"), Vector3.ZERO, 0.0],
	"chart": [preload("res://assets/shack_chart.glb"), Vector3(-2.37,1.3,1.25), 0.0],
	"armchair": [preload("res://assets/shack_armchair.glb"), Vector3(1.22,0,.78), .55],
	"basement": [preload("res://assets/shack_trapdoor.glb"), Vector3(-1.45,.0,1.18), 0.0],
}
# The basement: a stone room under the shack (drawn far off, like the shops), its ladder and its aquarium.
const CELLAR := Vector3(0,0,40)
# Walkable landing, separate from the position used while gripping the rungs.
const LADDER := Vector3(-3.0,.04,1.15)
const RUNG_FOOT := Vector3(-3.50,.04,1.15)
const CELLAR_BOUNDS := Rect2(-4.3,-2.6,8.6,4.35)
const CELLAR_BLOCKS := [Rect2(-4.6,.75,.85,.8), Rect2(3.1,.45,1.4,1.7)]
# Tank sizes: [model, x0, x1, base, top, z0, z1] (as tools/shack_things.py TANKS), fish room and the biggest fish (Catalog.SIZE) it takes.
const TANKS := [
	[],
	[preload("res://assets/tank_small.glb"), -1.3, 1.3, .62, 1.72, -2.75, -1.75],
	[preload("res://assets/tank_big.glb"), -2.6, 2.6, .5, 2.05, -2.8, -1.45],
	[preload("res://assets/tank_huge.glb"), -4.3, 4.3, .22, 2.55, -2.8, -.95],
]
const TANK_ROOM := [0, 6, 14, 30]
const TANK_BIGGEST := [0.0, .9, 1.3, 99.0]
# Fish in the tank are shown smaller than life so the big ones fit.
const TANK_SCALE := .4
var ambience := Environment.new()
var cellar_air := Environment.new()
var room: Node3D
var cellar := Node3D.new()
var decor := {}
var opening := MeshInstance3D.new()
var tank_node: Node3D
var water: MeshInstance3D
var glass: MeshInstance3D
var swimmers: Array = []
var stage := 0
var clock := 0.0
var wood := StandardMaterial3D.new()

func _ready() -> void:
	position=ORIGIN
	room=preload("res://assets/fishers_room.glb").instantiate()
	add_child(room)
	var easel: Node3D=preload("res://assets/shack_plans.glb").instantiate()
	room.add_child(easel)
	easel.position=Vector3(PLANS.get_center().x,0,PLANS.get_center().y)
	for key in DECOR:
		var d: Array=DECOR[key]
		var thing: Node3D=(d[0] as PackedScene).instantiate()
		room.add_child(thing)
		thing.position=d[1]
		thing.rotation.y=d[2]
		thing.hide()
		decor[key]=thing
	wood.vertex_color_use_as_albedo=true
	wood.cull_mode=BaseMaterial3D.CULL_DISABLED
	for part in room.find_children("*","MeshInstance3D",true,false):
		part.material_override=wood
		part.layers=2
	# A shallow shadow under the hinged lid hides the continuous cabin floor.
	var recess:=BoxMesh.new()
	recess.size=Vector3(TRAPDOOR.size.x,.012,TRAPDOOR.size.y)
	opening.mesh=recess
	opening.position=DECOR["basement"][1]+Vector3.UP*.006
	opening.layers=2
	var dark:=StandardMaterial3D.new()
	dark.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color=Color("#211e20")
	opening.material_override=dark
	opening.hide()
	room.add_child(opening)
	add_child(cellar)
	cellar.position=CELLAR
	cellar.hide()
	var stone: Node3D=preload("res://assets/basement_room.glb").instantiate()
	cellar.add_child(stone)
	for part in stone.find_children("*","MeshInstance3D",true,false):
		part.material_override=wood
		part.layers=2
	cellar_air.background_mode=Environment.BG_COLOR
	cellar_air.background_color=Color("#1c2a2e")
	cellar_air.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cellar_air.ambient_light_color=Color("#e6eef0")
	cellar_air.ambient_light_energy=.9
	for x in [-3.9,3.9]:
		var lamp:=OmniLight3D.new()
		cellar.add_child(lamp)
		lamp.position=Vector3(x,2.0,-2.4)
		lamp.light_color=Color("#ffb863")
		lamp.light_energy=1.6
		lamp.omni_range=5.5
		lamp.light_cull_mask=2
	var glow:=OmniLight3D.new()
	cellar.add_child(glow)
	glow.position=Vector3(0,1.6,-.2)
	glow.light_color=Color("#9fe0ea")
	glow.light_energy=1.3
	glow.omni_range=7.0
	glow.light_cull_mask=2
	water=MeshInstance3D.new()
	water.mesh=BoxMesh.new()
	var blue:=StandardMaterial3D.new()
	blue.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	blue.albedo_color=Color(.32,.68,.78,.26)
	blue.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	blue.cull_mode=BaseMaterial3D.CULL_DISABLED
	water.material_override=blue
	water.layers=2
	cellar.add_child(water)
	glass=MeshInstance3D.new()
	glass.mesh=QuadMesh.new()
	var shine:=StandardMaterial3D.new()
	shine.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	shine.albedo_color=Color(.85,.97,1.0,.1)
	shine.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.cull_mode=BaseMaterial3D.CULL_DISABLED
	glass.material_override=shine
	glass.layers=2
	cellar.add_child(glass)
	ambience.background_mode=Environment.BG_COLOR
	ambience.background_color=Color("#233638")
	ambience.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	ambience.ambient_light_color=Color("#fff0d2")
	ambience.ambient_light_energy=.95
	var lantern:=OmniLight3D.new()
	add_child(lantern)
	lantern.position=Vector3(.79,1.09,-1.33)
	lantern.light_color=Color("#ffb863")
	lantern.light_energy=2.1
	lantern.omni_range=5.8
	lantern.light_cull_mask=2
	var window:=OmniLight3D.new()
	add_child(window)
	window.position=Vector3(-.9,2.3,-.9)
	window.light_color=Color("#dde8e1")
	window.light_energy=.72
	window.omni_range=5.2
	window.light_cull_mask=2

func _process(dt: float) -> void:
	if not visible or not cellar.visible: return
	clock+=dt
	if stage==0: return
	var t: Array=TANKS[stage]
	for i in swimmers.size():
		var fish: Node3D=swimmers[i]
		var reach: float=fish.get_meta("reach")
		var seed:=float(i*7919%997)/997.0
		var speed:=(.18+.12*fmod(seed*3.7,1.0))/maxf(reach,.6)
		var a:=clock*speed+seed*TAU
		var cx:float=(t[1]+t[2])*.5
		var hw:float=maxf((t[2]-t[1])*.5-reach,.05)
		var hy:float=maxf((t[4]-t[3])*.5-fish.get_meta("tall"),.02)
		var hz:float=maxf((t[6]-t[5])*.5-maxf(fish.get_meta("wide"),reach*.9),.02)
		var x:float=cx+hw*sin(a)
		var y:float=(t[3]+t[4])*.5+(hy*(.8*fmod(seed*5.3,1.0)-.4))+hy*.25*sin(clock*.4+seed*9)
		var z:float=(t[5]+t[6])*.5+hz*.7*sin(a*1.7+seed*4)
		var vx:float=hw*cos(a)
		var vz:float=hz*.7*1.7*cos(a*1.7+seed*4)
		fish.position=Vector3(x,y,z)
		var heading:=atan2(-vz,vx)
		fish.rotation=Vector3(0,lerp_angle(fish.rotation.y,heading,1-exp(-dt*3)),.04*sin(clock*1.3+i))

# Show what the plans have built: decorations upstairs, and the tank (0 none, 1 small, 2 big, 3 huge) with its fish.
func show_builds(built: Dictionary) -> void:
	opening.visible=built.has("basement")
	for key in decor: decor[key].visible=built.has(key)

func fill_tank(new_stage: int, kinds: Array, world: Node) -> void:
	stage=new_stage
	if tank_node: tank_node.queue_free()
	tank_node=null
	for fish in swimmers: fish.queue_free()
	swimmers.clear()
	water.visible=stage>0
	glass.visible=stage>0
	if stage==0: return
	var t: Array=TANKS[stage]
	tank_node=(t[0] as PackedScene).instantiate()
	cellar.add_child(tank_node)
	for part in tank_node.find_children("*","MeshInstance3D",true,false):
		part.material_override=wood
		part.layers=2
	var size:=Vector3(t[2]-t[1]-.06,t[4]-t[3]-.08,t[6]-t[5]-.06)
	(water.mesh as BoxMesh).size=size
	water.position=Vector3((t[1]+t[2])*.5,(t[3]+t[4])*.5,(t[5]+t[6])*.5)
	(glass.mesh as QuadMesh).size=Vector2(size.x,size.y)
	glass.position=Vector3(water.position.x,water.position.y,t[6]+.01)
	for k in kinds:
		var fish: Node3D=world.painted(Catalog.MODELS[k],true)
		cellar.add_child(fish)
		var scale:float=Catalog.SIZE[k]*TANK_SCALE
		fish.scale=Vector3.ONE*scale
		if k in Catalog.FLAT: fish.get_child(0).rotation.x=PI/2
		var parts:=fish.find_children("*","MeshInstance3D",true,false)
		var box:=(parts[0] as MeshInstance3D).get_aabb()
		for part in parts:
			part.layers=1|2
			box=box.merge((part as MeshInstance3D).get_aabb())
		if k in Catalog.FLAT: box=AABB(Vector3(box.position.x,box.position.z,box.position.y),Vector3(box.size.x,box.size.z,box.size.y))
		fish.set_meta("reach",maxf(absf(box.position.x),absf(box.end.x))*scale+.05)
		fish.set_meta("tall",maxf(absf(box.position.y),absf(box.end.y))*scale+.03)
		fish.set_meta("wide",maxf(absf(box.position.z),absf(box.end.z))*scale+.03)
		swimmers.append(fish)

func hatch_angle(angle: float) -> void:
	var lid: Node3D=decor["basement"]
	lid.rotation.z=angle
	lid.position=DECOR["basement"][1]+Vector3(cos(angle)-1,sin(angle),0)*TRAPDOOR.size.x*.5

func downstairs(on: bool) -> void:
	room.visible=not on
	cellar.visible=on

static func walkable(p: Vector3) -> bool:
	var floor_point:=Vector2(p.x,p.z)
	for rect:Rect2 in [BED,TABLE,PLANS]:
		var nearest:=floor_point.clamp(rect.position,rect.end)
		if nearest.distance_squared_to(floor_point)<.29*.29: return false
	return Rect2(-2.10,-1.58,4.20,3.36).has_point(floor_point)

# Upstairs with the armchair in: it's in the way too.
static func walkable_with(p: Vector3, chair: bool) -> bool:
	if chair:
		var floor_point:=Vector2(p.x,p.z)
		var nearest:=floor_point.clamp(ARMCHAIR.position,ARMCHAIR.end)
		if nearest.distance_squared_to(floor_point)<.29*.29: return false
	return walkable(p)

# In the basement (p relative to the cellar): stay in the room, off the ladder and barrels, out of the tank.
static func cellar_walkable(p: Vector3, tank_stage: int) -> bool:
	var floor_point:=Vector2(p.x,p.z)
	for rect:Rect2 in CELLAR_BLOCKS:
		var nearest:=floor_point.clamp(rect.position,rect.end)
		if nearest.distance_squared_to(floor_point)<.29*.29: return false
	if tank_stage>0:
		var t: Array=TANKS[tank_stage]
		var edge:=floor_point.clamp(Vector2(t[1],t[5]),Vector2(t[2],t[6]))
		if floor_point.distance_squared_to(edge)<.38*.38: return false
	return CELLAR_BOUNDS.has_point(floor_point)

static func at_tank(p: Vector3, tank_stage: int) -> bool:
	if tank_stage==0: return false
	var t: Array=TANKS[tank_stage]
	return p.z<t[6]+1.0 and p.x>t[1]-.4 and p.x<t[2]+.4

static func at_ladder(p: Vector3) -> bool:
	return Vector2(p.x-LADDER.x,p.z-LADDER.z).length()<.75

static func beside_plans(p: Vector3) -> bool:
	return PLANS.grow(.45).has_point(Vector2(p.x,p.z))

static func on_trapdoor(p: Vector3) -> bool:
	return TRAPDOOR.grow(.3).has_point(Vector2(p.x,p.z))

static func beside_bed(p: Vector3) -> bool:
	return BED.grow(.8).has_point(Vector2(p.x,p.z))


