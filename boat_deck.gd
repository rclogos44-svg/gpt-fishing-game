extends Node3D

signal changed(message: String)
const Catalog=preload("res://fish_catalog.gd")
const GULL_DELAY:=75.0
# Where the cooler sits on the skiff's floor.
const COOLER_SPOT:=Vector3(-.91,.225,-.42)
# Loose fish wait on the skiff's floor, or ashore on the ground where they were dropped ("at"), until they go in the cooler.
var records: Array = []
var models: Array[Node3D] = []
var spawn_model: Callable
var raid_target: Node3D
var carried: Node3D
var raid_time:=0.0
var approach:=Vector3.ZERO
var gull: Node3D
var cooler: Node3D
var lid: Node3D
# The lid opens while the cooler is open or a fish is held over it, and for a moment as one drops in.
var opening:=false
var close_delay:=0.0
# A loose fish being dragged: the gull leaves it alone.
var grabbed: Node3D
# One fish of each kind in the cooler lies inside it, to be seen and taken out when the lid is open.
var contents: Array[Node3D] = []
var shown: Array = []
var settling:=0

func setup(factory: Callable, bird: Node3D) -> void:
	spawn_model=factory
	gull=bird
	cooler=spawn_model.call(preload("res://assets/cooler.glb"))
	add_child(cooler)
	cooler.position=COOLER_SPOT
	lid=spawn_model.call(preload("res://assets/cooler_lid.glb"))
	cooler.add_child(lid)
	lid.position=Vector3(0,.375,-.24)
	add_ice()

# A bed of crushed ice in the bottom of the cooler, under the fish: one slab and a scatter of cubes, drawn together.
func add_ice() -> void:
	var ice:=StandardMaterial3D.new()
	ice.albedo_color=Color("#a8ccd3")
	ice.roughness=.3
	var chips:=StandardMaterial3D.new()
	chips.albedo_color=Color("#eef8f8")
	chips.roughness=.2
	var bed:=MeshInstance3D.new()
	var slab:=BoxMesh.new()
	slab.size=Vector3(.6,.04,.35)
	bed.mesh=slab
	bed.material_override=ice
	bed.position.y=.075
	bed.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cooler.add_child(bed)
	var cube:=BoxMesh.new()
	cube.size=Vector3(.07,.055,.065)
	var scatter:=MultiMesh.new()
	scatter.transform_format=MultiMesh.TRANSFORM_3D
	scatter.mesh=cube
	scatter.instance_count=34
	var dice:=RandomNumberGenerator.new()
	dice.seed=11
	for i in scatter.instance_count:
		var turn:=Basis.from_euler(Vector3(dice.randf_range(-.6,.6),dice.randf_range(0,PI),dice.randf_range(-.6,.6))).scaled(Vector3.ONE*dice.randf_range(.7,1.25))
		scatter.set_instance_transform(i,Transform3D(turn,Vector3(dice.randf_range(-.27,.27),.1+dice.randf_range(0,.03),dice.randf_range(-.15,.15))))
	var cubes:=MultiMeshInstance3D.new()
	cubes.multimesh=scatter
	cubes.material_override=chips
	cubes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cooler.add_child(cubes)

# Swap the cooler's and its lid's shapes for an upgrade, keeping the ice and whatever lies inside.
func restyle(model: String) -> void:
	for pair in [[cooler,model],[lid,model+"_lid"]]:
		var shape:Node3D=spawn_model.call(load("res://assets/%s.glb" % pair[1]))
		var source:MeshInstance3D=shape.find_children("*","MeshInstance3D",true,false)[0]
		var target:MeshInstance3D=(pair[0] as Node3D).get_child(0)
		target.mesh=source.mesh
		shape.free()

func slot(i: int) -> Vector3:
	return Vector3(-.64+.29*(i%3),.29+.071*floori(i/6.0),.10+.27*(floori(i/3.0)%2))

func on_ground(i: int) -> bool:
	return records[i].has("at")

# On the skiff a fish takes the next place on the floor; ashore it lies where it was dropped, turned to yaw.
func add_fish(id: int, age: float, origin: Vector3, animate: bool, at: Variant = null, yaw := 0.0) -> void:
	var model: Node3D=spawn_model.call(Catalog.MODELS[id])
	add_child(model)
	model.scale=Vector3.ONE*.52
	var record:={"species":id,"age":age}
	var end:Vector3
	if at is Vector3:
		record.at=at
		record.yaw=yaw
		model.top_level=true
		end=at
		model.rotation=Vector3(PI/2,yaw,0)
	else:
		end=slot(models.size()-records.filter(func(r): return r.has("at")).size())
		model.rotation=Vector3(PI/2,-.34+models.size()%3*.29,0)
	model.position=end
	models.append(model)
	records.append(record)
	if animate:
		var from:=origin if at is Vector3 else to_local(origin)
		var tween:=model.create_tween()
		model.set_meta("landing",tween)
		tween.tween_method(func(t: float):
			model.position=from.lerp(end,t)+Vector3.UP*sin(PI*t)*1.22
			model.rotation.x=lerpf(.1,PI*.5,t)+sin(PI*t)*1.35
			,0.,1.,.83)
		tween.tween_property(model,"position:y",end.y+.09,.10)
		tween.tween_property(model,"position:y",end.y,.15)

func restore(saved: Array) -> void:
	for entry in saved:
		if entry is Dictionary and int(entry.get("species",-1)) in range(Catalog.NAMES.size()):
			var at:Variant=entry.get("at")
			add_fish(int(entry.species),maxf(0,entry.get("age",0.0)),Vector3.ZERO,false,at if at is Vector3 else null,float(entry.get("yaw",0.0)))

func summary() -> Array:
	var total:=[]
	total.resize(Catalog.COUNT)
	total.fill(0)
	for record in records: total[int(record.species)]+=1
	return total

func remove_slot(i: int) -> Node3D:
	var item:=models[i]
	if item.has_meta("landing"):
		var landing:Tween=item.get_meta("landing")
		landing.kill()
	models.remove_at(i)
	records.remove_at(i)
	var k:=0
	for j in models.size():
		if on_ground(j): continue
		if j>=i: models[j].position=slot(k)
		k+=1
	return item

# Where a loose fish rests: its place on the floor, or its spot on the ground.
func rest_place(model: Node3D) -> Vector3:
	var i:=models.find(model)
	if i<0: return model.position
	if on_ground(i): return records[i].at
	var k:=0
	for j in i:
		if not on_ground(j): k+=1
	return slot(k)

# A fish let go away from the cooler slides back to where it lay.
func put_back(model: Node3D) -> void:
	var tween:=model.create_tween()
	tween.tween_property(model,"position",rest_place(model),.16)

func take_fish(index: int) -> int:
	if index<0 or index>=models.size(): return -1
	var species:=int(records[index].species)
	var model:=remove_slot(index)
	if raid_target==model: raid_target=null
	model.queue_free()
	return species

func fish_under_pointer(camera:Camera3D, pointer:Vector2, reach:Callable) -> int:
	var nearest:=-1
	var closest:=INF
	for i in models.size():
		if not reach.call(i): continue
		var pos:=models[i].global_position
		if camera.is_position_behind(pos): continue
		var center:=camera.unproject_position(pos)
		var radius:=maxf(14,camera.unproject_position(pos+camera.global_basis.x*.39).distance_to(center))
		var distance:=center.distance_to(pointer)
		if distance<=radius and distance<closest:
			nearest=i
			closest=distance
	return nearest

func cooler_target(camera:Camera3D) -> Rect2:
	if camera.is_position_behind(cooler.global_position): return Rect2()
	var rect:=Rect2(camera.unproject_position(cooler.global_position),Vector2.ZERO)
	for x in [-.39,.39]:
		for y in [.02,.42]:
			for z in [-.25,.25]:
				rect=rect.expand(camera.unproject_position(cooler.to_global(Vector3(x,y,z))))
	return rect.grow(5)

# A fish let go over the cooler, or clicked, arcs over the rim and down onto the others.
func settle_fish(id:int, start:Vector3) -> void:
	close_delay=.8
	settling+=1
	var model:Node3D=spawn_model.call(Catalog.MODELS[id])
	cooler.add_child(model)
	model.scale=Vector3.ONE*.34
	model.global_position=start
	var from:=model.position
	var end:=Vector3(0,.22,0)
	var hop:=clampf(.18+.1*from.length(),.2,.6)
	var tween:=model.create_tween()
	tween.tween_method(func(t:float):
		model.position=from.lerp(end,t)+Vector3.UP*sin(PI*t)*hop
		model.rotation.x=lerpf(model.rotation.x,PI/2,t)
		,0.,1.,clampf(.24+.06*from.length(),.28,.55))
	tween.tween_callback(func():
		model.queue_free()
		settling-=1)

static func extent(model: Node3D) -> AABB:
	var box:=AABB()
	var parts:=model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D: parts.append(model)
	for i in parts.size():
		var part:MeshInstance3D=parts[i]
		var b:AABB=model.global_transform.affine_inverse()*part.global_transform*part.get_aabb() if part.is_inside_tree() else part.get_aabb()
		box=b if i==0 else box.merge(b)
	return box

# Lay one fish of each kind in the cooler, two to a layer side by side, heads turned opposite ways like a real pile.
# Cleaned fish lie on top: a scaled one as itself, a filleted one as its pale portions.
func fill(hold: Array, scaled: Array = [], fillets: Array = []) -> void:
	var state:=[hold,scaled,fillets]
	if settling>0 or state==shown: return
	shown=state.duplicate(true)
	for model in contents: model.queue_free()
	contents.clear()
	for id in hold.size():
		var whole:int=hold[id]+(scaled[id] if scaled.size()>id else 0)
		if whole<=0 and fillets.size()>id and fillets[id]>0:
			add_portions(id,contents.size())
			continue
		if whole<=0: continue
		var k:=contents.size()
		var model:Node3D=spawn_model.call(Catalog.MODELS[id])
		cooler.add_child(model)
		var box:=extent(model)
		var row:=k%2
		var layer:=floori(k/4.0)
		var s:=minf(.27,.52/box.size.x)
		var yaw:=(PI if row==1 else 0.0)+(-.09 if floori(k/2.0)%2==0 else .11)+layer*.22
		var basis:=Basis.from_euler(Vector3(PI/2,yaw,0)).scaled(Vector3.ONE*s)
		var center:=Vector3(-.05+.1*(floori(k/2.0)%2),.18+.07*layer,-.075 if row==0 else .075)
		model.transform=Transform3D(basis,center-basis*box.get_center())
		model.set_meta("species",id if hold[id]>0 else -1)
		model.set_meta("center",center)
		contents.append(model)

func add_portions(id: int, k: int) -> void:
	var holder:=Node3D.new()
	cooler.add_child(holder)
	var flesh:=StandardMaterial3D.new()
	flesh.albedo_color=Color("#f0b49a") if id in [8,9,10,15,17,18] else Color("#f4dfcf")
	for j in 3:
		var slab:=MeshInstance3D.new()
		var shape:=BoxMesh.new()
		shape.size=Vector3(.15,.035,.09)
		slab.mesh=shape
		slab.material_override=flesh
		slab.position=Vector3(-.16+j*.16,0,0)
		slab.rotation.y=.08*(j-1)
		holder.add_child(slab)
	var center:=Vector3(-.05+.1*(floori(k/2.0)%2),.18+.07*floori(k/4.0),-.075 if k%2==0 else .075)
	holder.position=center
	holder.set_meta("species",-1)
	holder.set_meta("center",center)
	contents.append(holder)

# The fish in the open cooler nearest the pointer.
func content_under_pointer(camera:Camera3D, pointer:Vector2) -> int:
	var nearest:=-1
	var closest:=INF
	for model in contents:
		if model.get_meta("species")<0: continue
		var distance:=camera.unproject_position(cooler.to_global(model.get_meta("center"))).distance_to(pointer)
		if distance<closest:
			closest=distance
			nearest=model.get_meta("species")
	return nearest

func advance(dt: float) -> void:
	close_delay=maxf(0,close_delay-dt)
	lid.rotation.x=move_toward(lid.rotation.x,-1.84 if opening or close_delay>0 else 0.0,dt*8)
	for record in records: record.age+=dt
	# Taking hold of the fish a gull is diving for sends it away; the flock takes it back.
	if raid_target!=null and raid_target==grabbed: raid_target=null
	if not is_instance_valid(raid_target) and not is_instance_valid(carried):
		if records.is_empty() or records[0].age<GULL_DELAY or models[0]==grabbed: return
		raid_target=models[0]
		approach=raid_target.global_position+Vector3(-6,5,2)
		raid_time=0
	raid_time+=dt
	if is_instance_valid(raid_target):
		var end:=raid_target.global_position+Vector3.UP*.12
		gull.global_position=approach.lerp(end,smoothstep(0,1,raid_time/2.4))
		gull.rotation.y=atan2(approach.x-end.x,approach.z-end.z)
		if raid_time>=2.4:
			var idx:=models.find(raid_target)
			var id:=int(records[idx].species)
			carried=remove_slot(idx)
			carried.top_level=false
			carried.reparent(gull)
			carried.position=Vector3(0,-.19,-.1)
			raid_target=null
			approach=gull.global_position
			changed.emit("A gull took your "+Catalog.NAMES[id])
	else:
		var t:=clampf((raid_time-2.4)/3.,0,1)
		gull.global_position=approach+Vector3(6*t,4*t,-5*t)
		if t>=1:
			carried.queue_free()
			carried=null
