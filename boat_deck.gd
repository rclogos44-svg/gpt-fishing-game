extends Node3D

signal changed(message: String)
const Catalog=preload("res://fish_catalog.gd")
const GULL_DELAY:=75.0
# Where the cooler sits on the skiff's floor.
const COOLER_SPOT:=Vector3(-.91,.225,-.42)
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
var opening:=false
var close_delay:=0.0

func setup(factory: Callable, bird: Node3D) -> void:
	spawn_model=factory
	gull=bird
	cooler=spawn_model.call(preload("res://assets/cooler.glb"))
	add_child(cooler)
	cooler.position=COOLER_SPOT
	lid=spawn_model.call(preload("res://assets/cooler_lid.glb"))
	cooler.add_child(lid)
	lid.position=Vector3(0,.375,-.24)

func slot(i: int) -> Vector3:
	return Vector3(-.64+.29*(i%3),.29+.071*floori(i/6.0),.10+.27*(floori(i/3.0)%2))

func add_fish(id: int, age: float, origin: Vector3, animate: bool) -> void:
	var model: Node3D=spawn_model.call(Catalog.MODELS[id])
	add_child(model)
	model.scale=Vector3.ONE*.52
	var end:=slot(models.size())
	model.position=end
	model.rotation=Vector3(PI/2,-.34+models.size()%3*.29,0)
	models.append(model)
	records.append({"species":id,"age":age})
	if animate:
		var from:=to_local(origin)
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
			add_fish(int(entry.species),maxf(0,entry.get("age",0.0)),Vector3.ZERO,false)

func summary() -> Array:
	var total:=[0,0,0,0,0,0,0,0]
	for record in records: total[int(record.species)]+=1
	return total

func remove_slot(i: int) -> Node3D:
	var item:=models[i]
	if item.has_meta("landing"):
		var landing:Tween=item.get_meta("landing")
		landing.kill()
	models.remove_at(i)
	records.remove_at(i)
	for j in range(i,models.size()): models[j].position=slot(j)
	return item

func take_fish(index: int) -> int:
	if index<0 or index>=models.size(): return -1
	var species:=int(records[index].species)
	var model:=remove_slot(index)
	if raid_target==model: raid_target=null
	model.queue_free()
	return species

func fish_under_pointer(camera:Camera3D, pointer:Vector2) -> int:
	var nearest:=-1
	var closest:=INF
	for i in models.size():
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

func settle_fish(id:int, start:Vector3) -> void:
	close_delay=.65
	var model:Node3D=spawn_model.call(Catalog.MODELS[id])
	cooler.add_child(model)
	model.scale=Vector3.ONE*.41
	model.global_position=start
	var tween:=model.create_tween()
	tween.tween_property(model,"position",Vector3(0,.16,0),.24)
	tween.parallel().tween_property(model,"rotation:x",PI/2,.24)
	tween.tween_callback(model.queue_free)

func advance(dt: float) -> void:
	close_delay=maxf(0,close_delay-dt)
	lid.rotation.x=move_toward(lid.rotation.x,-1.84 if opening or close_delay>0 else 0.0,dt*6)
	for record in records: record.age+=dt
	if not is_instance_valid(raid_target) and not is_instance_valid(carried):
		if records.is_empty() or records[0].age<GULL_DELAY: return
		raid_target=models[0]
		approach=to_global(Vector3(-6,5,2))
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
