extends SceneTree
# Hotbar pictures of the three coolers, rendered in the game's own paint with a real depth buffer
# (so the inside of a cooler never shows through its lid). Run: xvfb-run godot --path . -s res://tools/cooler_portraits.gd
var view := SubViewport.new()

func _initialize() -> void:
	view.size=Vector2i(480,240)
	view.own_world_3d=true
	view.transparent_bg=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var lens:=Camera3D.new()
	view.add_child(lens)
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	run.call_deferred(lens)

func run(lens: Camera3D) -> void:
	lens.look_at_from_position(Vector3(.55,1.25,3.2),Vector3.ZERO)
	var material:=ShaderMaterial.new()
	material.shader=preload("res://assets/paint.gdshader")
	material.set_shader_parameter("daylight",1.0)
	for name in ["cooler","cooler_tin","cooler_ice"]:
		var body: Node3D=load("res://assets/%s.glb" % name).instantiate()
		var lid: Node3D=load("res://assets/%s_lid.glb" % name).instantiate()
		body.add_child(lid)
		lid.position=Vector3(0,.375,-.24)
		view.add_child(body)
		var box:=AABB()
		var meshes:=body.find_children("*","MeshInstance3D",true,false)
		for i in meshes.size():
			meshes[i].material_override=material
			var b:AABB=meshes[i].global_transform*meshes[i].get_aabb()
			box=b if i==0 else box.merge(b)
		body.position=-box.get_center()
		lens.size=maxf(box.size.x,box.size.z)*.8
		for i in 6: await process_frame
		var image:=view.get_texture().get_image()
		image.resize(160,80,Image.INTERPOLATE_LANCZOS)
		image.save_png("res://assets/portraits/%s.png" % name)
		body.queue_free()
		await process_frame
	quit()
