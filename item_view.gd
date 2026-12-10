extends SubViewport

const Catalog=preload("res://fish_catalog.gd")
var pivot:=Node3D.new()
var displayed:Node3D
var selected:=-1
# A fish not caught yet turns as a dark shape.
var hidden:=false
var shown_hidden:=false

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
	if selected==id and shown_hidden==hidden: return
	selected=id
	shown_hidden=hidden
	if is_instance_valid(displayed):
		pivot.remove_child(displayed)
		displayed.queue_free()
	displayed=Catalog.MODELS[id].instantiate()
	pivot.add_child(displayed)
	var material:Material
	if hidden:
		var shade:=StandardMaterial3D.new()
		shade.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		shade.albedo_color=Color("#5d6f69")
		material=shade
	else:
		material=ShaderMaterial.new()
		material.shader=preload("res://assets/paint.gdshader")
	var box:=AABB()
	var meshes:=displayed.find_children("*","MeshInstance3D",true,false)
	for i in meshes.size():
		meshes[i].material_override=material
		box=meshes[i].get_aabb() if i==0 else box.merge(meshes[i].get_aabb())
	# Fit every fish, from a sprat to a hammerhead, to the same width; tall ones to the height.
	var s:=minf(1.55/maxf(box.size.x,box.size.z),.95/maxf(.01,box.size.y))
	displayed.scale=Vector3.ONE*s
	displayed.position=-box.get_center()*s

func preview(open:bool,id:int,dt:float) -> void:
	render_target_update_mode=SubViewport.UPDATE_ALWAYS if open else SubViewport.UPDATE_DISABLED
	if open:
		select(id)
		pivot.rotation.y+=dt*.55
