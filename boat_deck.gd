extends Node3D

signal changed(message: String)
const Catalog=preload("res://fish_catalog.gd")
const GULL_DELAY:=75.0
var records: Array = []
var models: Array[Node3D] = []
var spawn_model: Callable
var raid_target: Node3D
var carried: Node3D
var raid_time:=0.0
var approach:=Vector3.ZERO
var gull: Node3D
var cooler: Node3D

func setup(factory: Callable, bird: Node3D) -> void:
	spawn_model=factory
	gull=bird
	cooler=spawn_model.call(preload("res://assets/cooler.glb"))
	add_child(cooler)
	cooler.position=Vector3(-.91,.225,-.42)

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

func pack_one(hold: Array, species := -1) -> void:
	if records.is_empty(): return
	var index:=0
	if species>=0:
		index=records.find_custom(func(item): return item.species==species)
		if index<0: return
	var id:=int(records[index].species)
	hold[id]+=1
	var item:=remove_slot(index)
	if raid_target==item: raid_target=null
	var tween:=item.create_tween()
	tween.tween_property(item,"position",cooler.position+Vector3.UP*.66,.20)
	tween.tween_property(item,"scale",Vector3.ONE*.01,.13)
	tween.tween_callback(item.queue_free)
	changed.emit("Packed "+Catalog.NAMES[id]+" in the cooler")

func advance(dt: float) -> void:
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
