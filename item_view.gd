extends SubViewport

const Catalog=preload("res://fish_catalog.gd")
const GOODS=[preload("res://assets/bread.glb"),preload("res://assets/water_flask.glb")]
var pivot:=Node3D.new()
var displayed:Node3D
var selected:=-1

func _ready() -> void:
	size=Vector2i(360,208)
	own_world_3d=true
	transparent_bg=true
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(pivot)
	var lens:=Camera3D.new()
	add_child(lens)
	lens.position=Vector3(.22,.45,3.2)
	lens.look_at(Vector3.ZERO)
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	lens.size=1.1

func select(id: int) -> void:
	if selected==id: return
	selected=id
	if is_instance_valid(displayed):
		pivot.remove_child(displayed)
		displayed.queue_free()
	var scene:PackedScene=Catalog.MODELS[id] if id<8 else GOODS[id-8]
	displayed=scene.instantiate()
	pivot.add_child(displayed)
	var material:=ShaderMaterial.new()
	material.shader=preload("res://assets/paint.gdshader")
	for mesh in displayed.find_children("*","MeshInstance3D",true,false):
		mesh.material_override=material
	displayed.scale=Vector3.ONE*([.92, .94,.87,.77,.89,.76,.68,.83,2.55,1.83][id] as float)
	displayed.position=Vector3(.11,0,0) if id<8 else Vector3(0,-.30,0)

func preview(open:bool,id:int,dt:float) -> void:
	render_target_update_mode=SubViewport.UPDATE_ALWAYS if open else SubViewport.UPDATE_DISABLED
	if open:
		select(id)
		pivot.rotation.y+=dt*.55
