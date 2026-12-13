extends Node3D

const ORIGIN := Vector3(400,100,400)
const ENTRY := Vector3(.32,.04,1.60)
const BED := Rect2(-2.02,-1.56,1.26,2.14)
const TABLE := Rect2(.395,-1.71,.89,.66)
# Grandad's wood stove against the right-hand wall: cook your catch on it.
const STOVE := Rect2(1.48,-.12,.62,.62)
var ambience := Environment.new()

func _ready() -> void:
	position=ORIGIN
	var room: Node3D=preload("res://assets/fishers_room.glb").instantiate()
	add_child(room)
	var stove: Node3D=preload("res://assets/shack_stove.glb").instantiate()
	room.add_child(stove)
	stove.position=Vector3(STOVE.get_center().x,0,STOVE.get_center().y)
	var wood := StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo=true
	wood.cull_mode=BaseMaterial3D.CULL_DISABLED
	for part in room.find_children("*","MeshInstance3D",true,false):
		part.material_override=wood
		part.layers=2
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

static func walkable(p: Vector3) -> bool:
	var floor_point:=Vector2(p.x,p.z)
	for rect:Rect2 in [BED,TABLE,STOVE]:
		var nearest:=floor_point.clamp(rect.position,rect.end)
		if nearest.distance_squared_to(floor_point)<.29*.29: return false
	return Rect2(-2.10,-1.58,4.20,3.36).has_point(floor_point)

static func beside_bed(p: Vector3) -> bool:
	return BED.grow(.8).has_point(Vector2(p.x,p.z))

static func beside_stove(p: Vector3) -> bool:
	return STOVE.grow(.62).has_point(Vector2(p.x,p.z))
