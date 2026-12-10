extends Node3D
# The fish house bench in Brindlemouth: pick a fish from your cooler, scrape its scales off with the knife,
# then cut it into portions along the dotted white lines. Scaled and filleted fish sell for more.

const Catalog=preload("res://fish_catalog.gd")
const Harbor=preload("res://harbor.gd")
const SCRAPE=preload("res://assets/audio/scrape.wav")
const SLICE=preload("res://assets/audio/slice.wav")
const CHIME=preload("res://assets/audio/land.wav")
enum Stage { PICK, SCALE, CUT, DONE }
const BOARD:=Vector3(59.0,2.745,-70.4)
const MASK_W:=192
const MASK_H:=72
# Portions done at 85% of the scales, and a cut once the knife has run along most of its line: room for error.
const SCALED_AT:=.85
const CUT_AT:=.72
const CUT_BINS:=24

var game: Node
var active:=false
var stage:=Stage.PICK
var species:=-1
var from_scaled:=false
var holder:=Node3D.new()
var pieces: Array[Node3D]=[]
var knife: Node3D
var flecks:=CPUParticles3D.new()
var sound:=AudioStreamPlayer.new()
var overlay:=Control.new()
var mask:Image
var mask_tex:ImageTexture
# Where the body is (not its thin fins and tail): the scales grow only there.
var body_tex:ImageTexture
var inside:=PackedByteArray()
var inside_total:=1
var cleared:=0
var box_min:=Vector2.ZERO
var box_size:=Vector2.ONE
# Per column of the mask, the top and bottom of the body there, in the fish's own units.
var column_top:=PackedFloat32Array()
var column_bottom:=PackedFloat32Array()
var cuts:=PackedFloat32Array()
var cut_done: Array[bool]=[]
var current_cut:=0
var covered: Array[bool]=[]
var dragging:=false
var last_t:=-1.0
var last_local:=Vector2.INF
var pointer:=Vector2.ZERO
var stroke_speed:=0.0
var next_scrape:=0.0
var clock:=0.0
var done_time:=0.0
var message:=""
var pick_rects: Array[Rect2]=[]
var pick_ids: Array[int]=[]
var lift:=0.0

func _ready() -> void:
	add_child(holder)
	holder.position=BOARD
	knife=preload("res://assets/knife.glb").instantiate()
	add_child(knife)
	knife.hide()
	add_child(sound)
	add_child(flecks)
	flecks.emitting=false
	flecks.amount=90
	flecks.lifetime=.55
	flecks.local_coords=false
	flecks.explosiveness=0
	flecks.direction=Vector3(0,1,0)
	flecks.spread=55
	flecks.initial_velocity_min=.7
	flecks.initial_velocity_max=1.6
	flecks.gravity=Vector3(0,-6.5,0)
	flecks.angular_velocity_min=-400
	flecks.angular_velocity_max=400
	flecks.scale_amount_min=.6
	flecks.scale_amount_max=1.3
	var chip:=QuadMesh.new()
	chip.size=Vector2(.011,.009)
	var shine:=StandardMaterial3D.new()
	shine.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.cull_mode=BaseMaterial3D.CULL_DISABLED
	shine.vertex_color_use_as_albedo=true
	shine.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	chip.material=shine
	flecks.mesh=chip
	var tint:=Gradient.new()
	tint.set_color(0,Color("#f3f6f2"))
	tint.set_color(1,Color("#b9c7c4"))
	flecks.color_initial_ramp=tint
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(draw_overlay)
	hide()

func setup(owner_game: Node, canvas: CanvasLayer) -> void:
	game=owner_game
	canvas.add_child(overlay)
	for part in knife.find_children("*","MeshInstance3D",true,false): part.material_override=game.mat_cache["boat_paint"]

func cooler_kinds() -> Array[int]:
	var kinds: Array[int]=[]
	for i in Catalog.COUNT:
		if game.hold[i]>0 or game.scaled[i]>0: kinds.append(i)
	return kinds

func begin() -> void:
	active=true
	show()
	overlay.show()
	stage=Stage.PICK
	message="Pick a fish from your cooler"
	clear_board()
	place_camera()
	overlay.queue_redraw()

func finish() -> void:
	# A fish left on the board goes back in the cooler as it is: whole, or scaled if the scales are off.
	if species>=0 and stage in [Stage.SCALE,Stage.CUT]:
		if stage==Stage.CUT or from_scaled: game.scaled[species]+=1
		else: game.hold[species]+=1
	species=-1
	clear_board()
	active=false
	hide()
	overlay.hide()
	game.ui_tick=0
	game.save_game()

func clear_board() -> void:
	for piece in pieces: piece.queue_free()
	pieces.clear()
	knife.hide()
	flecks.emitting=false
	dragging=false

func place_camera() -> void:
	var cam:Camera3D=game.camera
	cam.position=BOARD+Vector3(0,1.32,.86)
	cam.look_at(BOARD+Vector3(0,0,-.02))

# Lay one fish on the board, flank up, back away from you, as big as the board allows.
func lay(id: int, scales_off: bool) -> void:
	clear_board()
	species=id
	from_scaled=scales_off
	board_shape=board_mesh(id)
	var arrays:=board_shape.surface_get_arrays(0)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var box:=AABB(points[0],Vector3.ZERO)
	for p in points: box=box.expand(p)
	box_min=Vector2(box.position.x,box.position.y)-Vector2(.02,.02)
	box_size=Vector2(box.size.x,box.size.y)+Vector2(.04,.04)
	# The body's outline, drawn from its side: every triangle of the skin (fins lie flat on the middle plane and are
	# left out), filled into the mask's grid. Each column then knows the top and bottom of the body there.
	inside.resize(MASK_W*MASK_H)
	inside.fill(0)
	var order:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
	if order.is_empty():
		order.resize(points.size())
		for i in points.size(): order[i]=i
	for t in range(0,order.size()-2,3):
		var a:=points[order[t]]
		var b:=points[order[t+1]]
		var c3:=points[order[t+2]]
		if maxf(absf(a.z),maxf(absf(b.z),absf(c3.z)))<.025: continue
		var pa:=grid(a)
		var pb:=grid(b)
		var pc:=grid(c3)
		var lo:=pa.min(pb).min(pc).floor()
		var hi:=pa.max(pb).max(pc).ceil()
		for gx in range(maxi(0,int(lo.x)),mini(MASK_W-1,int(hi.x))+1):
			for gy in range(maxi(0,int(lo.y)),mini(MASK_H-1,int(hi.y))+1):
				if Geometry2D.point_is_inside_triangle(Vector2(gx+.5,gy+.5),pa,pb,pc): inside[gy*MASK_W+gx]=1
	column_top.resize(MASK_W)
	column_bottom.resize(MASK_W)
	column_top.fill(-INF)
	column_bottom.fill(INF)
	inside_total=0
	for gx in MASK_W:
		for gy in MASK_H:
			if inside[gy*MASK_W+gx]==0: continue
			inside_total+=1
			var y:=box_min.y+(gy+.5)/MASK_H*box_size.y
			column_top[gx]=maxf(column_top[gx],y)
			column_bottom[gx]=minf(column_bottom[gx],y)
	inside_total=maxi(1,inside_total)
	mask=Image.create(MASK_W,MASK_H,false,Image.FORMAT_L8)
	mask.fill(Color.WHITE if not scales_off else Color.BLACK)
	mask_tex=ImageTexture.create_from_image(mask)
	var body:=Image.create(MASK_W,MASK_H,false,Image.FORMAT_L8)
	for gx in MASK_W:
		for gy in MASK_H: body.set_pixel(gx,gy,Color.WHITE if inside[gy*MASK_W+gx]==1 else Color.BLACK)
	body_tex=ImageTexture.create_from_image(body)
	cleared=0
	var s:=minf(1.42/box.size.x,.5/maxf(.01,box.size.y))
	holder.scale=Vector3.ONE*s
	holder.rotation=Vector3(-PI/2,0,0)
	# Centred on the board both ways; lying down, the fish's own height runs away from you (its back to the far side).
	holder.position=BOARD+Vector3(-(box.position.x+box.size.x*.5)*s,maxf(absf(box.position.z),box.end.z)*s+.004,(box.position.y+box.size.y*.5)*s)
	# The knife works on the upper flank, as high above the board again as the middle of the fish.
	lift=holder.position.y+maxf(absf(box.position.z),box.end.z)*s*.8
	add_piece(-100.0,100.0)
	if scales_off or not id in Catalog.SCALY: start_cutting()
	else:
		stage=Stage.SCALE
		message="Drag the knife over the fish to scrape off the scales"
	knife.show()

# Some catches don't lie on their side like a fish. The octopus swims with its arms spread wide, so on the board it
# lies on its belly seen from above, head towards the head end and arms gathered back behind it, flat on the wood.
# Its mesh is turned that way once, here, for the board only (columns: where its own x, y and z go).
const BOARD_POSE := {16: Basis(Vector3(-1,0,0),Vector3(0,0,.6),Vector3(0,.42,0))}
var board_shape: Mesh
var posed := {}

func board_mesh(id: int) -> Mesh:
	var model:Node3D=Catalog.MODELS[id].instantiate()
	var shape:Mesh=(model.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh
	model.free()
	if not BOARD_POSE.has(id): return shape
	if posed.has(id): return posed[id]
	var turn:Basis=BOARD_POSE[id]
	var bend:=turn.inverse().transposed()
	var arrays:=shape.surface_get_arrays(0)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	for i in points.size(): points[i]=turn*points[i]
	for i in normals.size(): normals[i]=(bend*normals[i]).normalized()
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	var turned:=ArrayMesh.new()
	turned.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	posed[id]=turned
	return turned

func grid(p: Vector3) -> Vector2:
	return Vector2((p.x-box_min.x)/box_size.x*MASK_W,(p.y-box_min.y)/box_size.y*MASK_H)

func add_piece(lo: float, hi: float) -> Node3D:
	var piece:=MeshInstance3D.new()
	piece.mesh=board_shape
	holder.add_child(piece)
	var material:=ShaderMaterial.new()
	material.shader=preload("res://assets/clean.gdshader")
	material.set_shader_parameter("coat_mask",mask_tex)
	material.set_shader_parameter("body_mask",body_tex)
	material.set_shader_parameter("box_min",box_min)
	material.set_shader_parameter("box_size",box_size)
	material.set_shader_parameter("scaly",species in Catalog.SCALY)
	material.set_shader_parameter("clip_lo",lo)
	material.set_shader_parameter("clip_hi",hi)
	material.set_shader_parameter("flesh",Color("#f0b49a") if species in [8,9,10,15,17,18] else Color("#f4dfcf"))
	piece.material_override=material
	piece.set_meta("lo",lo)
	pieces.append(piece)
	return piece

# Where the cuts go, in the fish's own length: behind the head, before the tail, and between the portions.
func start_cutting() -> void:
	stage=Stage.CUT
	var first:=0
	var last:=MASK_W-1
	while first<MASK_W-1 and column_top[first]==-INF: first+=1
	while last>0 and column_top[last]==-INF: last-=1
	var x0:=box_min.x+first/float(MASK_W)*box_size.x
	var x1:=box_min.x+(last+1)/float(MASK_W)*box_size.x
	var length:=x1-x0
	var head:=x1-.27*length
	var tail:=x0+.2*length
	var portions:=3 if Catalog.PRICE[species]>=35 else 2
	cuts=PackedFloat32Array([head])
	for k in range(1,portions): cuts.append(lerpf(head,tail,k/float(portions)))
	cuts.append(tail)
	cut_done.clear()
	for c in cuts: cut_done.append(false)
	current_cut=0
	covered.resize(CUT_BINS)
	covered.fill(false)
	for piece in pieces: piece.queue_free()
	pieces.clear()
	var bounds:=[-100.0]
	var ascending:=Array(cuts)
	ascending.sort()
	bounds.append_array(ascending)
	bounds.append(100.0)
	for k in bounds.size()-1: add_piece(bounds[k],bounds[k+1])
	message="Cut along the dotted lines"

func column_at(x: float) -> int:
	return clampi(int((x-box_min.x)/box_size.x*MASK_W),0,MASK_W-1)

# The ends of a cut line on screen, just past the top and bottom of the body.
func cut_ends(k: int) -> Array:
	var x:=cuts[k]
	var c:=column_at(x)
	var spread:=3
	var top:=-INF
	var bottom:=INF
	for j in range(c-spread,c+spread+1):
		var jj:=clampi(j,0,MASK_W-1)
		if column_top[jj]!=-INF:
			top=maxf(top,column_top[jj])
			bottom=minf(bottom,column_bottom[jj])
	if top==-INF: return [Vector2.ZERO,Vector2.ZERO]
	var piece:=piece_for(x)
	var cam:Camera3D=game.camera
	var a:=cam.unproject_position(piece.to_global(Vector3(x,top+.05,.0)))
	var b:=cam.unproject_position(piece.to_global(Vector3(x,bottom-.05,.0)))
	return [a,b]

func piece_for(x: float) -> Node3D:
	# The piece on the head side of the cut decides where its line shows (it moves when earlier cuts open).
	var best:Node3D=pieces[0]
	for piece in pieces:
		if float(piece.get_meta("lo"))<=x+.0001: best=piece
	return best

func pointer_on_fish(pos: Vector2) -> Variant:
	if pieces.is_empty(): return null
	var cam:Camera3D=game.camera
	var hit:Variant=Plane(Vector3.UP,lift).intersects_ray(cam.project_ray_origin(pos),cam.project_ray_normal(pos))
	return hit

func handle(event: InputEvent) -> void:
	if event is InputEventMouse: pointer=event.position
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_E]:
		finish()
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			if stage==Stage.PICK:
				for i in pick_rects.size():
					if pick_rects[i].has_point(event.position):
						var id:=pick_ids[i]
						var whole:bool=game.hold[id]>0
						if whole: game.hold[id]-=1
						else: game.scaled[id]-=1
						lay(id,not whole)
						game.ui_tick=0
						break
			else:
				dragging=true
				last_local=Vector2.INF
				last_t=-1.0
		else:
			dragging=false
			flecks.emitting=false
			if stage==Stage.CUT and not cut_done.is_empty() and not cut_done[current_cut]: covered.fill(false)
	if event is InputEventMouseMotion and dragging:
		var hit:Variant=pointer_on_fish(event.position)
		if hit is Vector3:
			if stage==Stage.SCALE: scrape(hit,event.relative.length())
			elif stage==Stage.CUT: slice(event.position)
	overlay.queue_redraw()

func scrape(hit: Vector3, moved: float) -> void:
	var local:Vector3=pieces[0].to_local(hit)
	var at:=Vector2(local.x,local.y)
	stroke_speed=lerpf(stroke_speed,moved,.5)
	if last_local==Vector2.INF: last_local=at
	# The blade is a strip across the fish, wide enough that a few passes clear it.
	var reach:=Vector2(.05,.16)*maxf(1.0,box_size.x/1.6)
	var steps:=maxi(1,int(at.distance_to(last_local)/.015))
	var changed:=false
	for k in steps+1:
		var p:=last_local.lerp(at,k/float(steps))
		var c0:=int((p.x-reach.x-box_min.x)/box_size.x*MASK_W)
		var c1:=int((p.x+reach.x-box_min.x)/box_size.x*MASK_W)
		var r0:=int((p.y-reach.y-box_min.y)/box_size.y*MASK_H)
		var r1:=int((p.y+reach.y-box_min.y)/box_size.y*MASK_H)
		for c in range(maxi(0,c0),mini(MASK_W-1,c1)+1):
			for r in range(maxi(0,r0),mini(MASK_H-1,r1)+1):
				var dx:=(box_min.x+(c+.5)/MASK_W*box_size.x-p.x)/reach.x
				var dy:=(box_min.y+(r+.5)/MASK_H*box_size.y-p.y)/reach.y
				if dx*dx+dy*dy>1.0: continue
				if mask.get_pixel(c,r).r>.5:
					mask.set_pixel(c,r,Color.BLACK)
					changed=true
					if inside[r*MASK_W+c]==1: cleared+=1
	last_local=at
	if changed:
		mask_tex.update(mask)
		flecks.global_position=hit+Vector3(0,.02,0)
		flecks.emitting=true
		if clock>=next_scrape:
			sound.stream=SCRAPE
			sound.pitch_scale=randf_range(.88,1.18)+clampf(stroke_speed/60.0,0,.3)
			sound.volume_db=-12+clampf(stroke_speed/8.0,0,6)
			sound.play()
			next_scrape=clock+.075
	else: flecks.emitting=false
	if float(cleared)/inside_total>=SCALED_AT:
		# The last few patches flick off on their own.
		mask.fill(Color.BLACK)
		mask_tex.update(mask)
		cleared=inside_total
		flecks.emitting=false
		dragging=false
		sound.stream=CHIME
		sound.pitch_scale=1.15
		sound.volume_db=-10
		sound.play()
		start_cutting()
		message="Scaled! Now cut along the dotted lines"

func slice(pos: Vector2) -> void:
	var ends:=cut_ends(current_cut)
	var a:Vector2=ends[0]
	var b:Vector2=ends[1]
	var along:=b-a
	if along.length()<4: return
	var t:=clampf((pos-a).dot(along)/along.length_squared(),-.1,1.1)
	var nearest:=a+along*clampf(t,0,1)
	if pos.distance_to(nearest)>30:
		last_t=-1.0
		return
	# Fill in everything the knife ran over since the last move, so a quick stroke counts as much as a slow one.
	var from_t:=last_t if last_t>=0 else t
	for j in range(clampi(int(minf(from_t,t)*CUT_BINS),0,CUT_BINS-1),clampi(int(maxf(from_t,t)*CUT_BINS),0,CUT_BINS-1)+1):
		covered[j]=true
	last_t=clampf(t,0,1)
	if covered.count(true)>=CUT_AT*CUT_BINS:
		cut_done[current_cut]=true
		sound.stream=SLICE
		sound.pitch_scale=randf_range(.95,1.08)
		sound.volume_db=-6
		sound.play()
		spread_pieces()
		covered.fill(false)
		if cut_done.has(false):
			current_cut=cut_done.find(false)
		else:
			stage=Stage.DONE
			done_time=1.5
			dragging=false
			var portions:=cuts.size()-1
			message="%d fillets of %s" % [portions,Catalog.NAMES[species].to_lower()]

# Opened cuts push the pieces apart a little, the way a cut fish falls open on the board.
func spread_pieces() -> void:
	var gap:=.05/holder.scale.x
	for piece in pieces:
		var lo:float=piece.get_meta("lo")
		var offset:=0.0
		for k in cuts.size():
			if cut_done[k] and cuts[k]<=lo+.0001: offset+=gap
		var tween:=piece.create_tween()
		tween.tween_property(piece,"position:x",offset-gap*cut_done.count(true)*.5,.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func advance(dt: float) -> void:
	clock+=dt
	place_camera()
	if stage==Stage.PICK:
		knife.hide()
	else:
		var hit:Variant=pointer_on_fish(pointer)
		if hit is Vector3:
			knife.show()
			# Scraping, the blade lies tilted across the fish, its middle under the pointer, and rocks with each stroke.
			# Cutting, it stands on its edge along the line, and dips into the fish while the button is held.
			var turn:Basis
			if stage==Stage.SCALE:
				var rock:=.18*sin(clock*38) if dragging and flecks.emitting else 0.0
				turn=Basis(Vector3.UP,PI/2+.35)*Basis(Vector3.RIGHT,-1.05+rock)
			else:
				turn=Basis(Vector3.UP,PI/2)*Basis(Vector3.FORWARD,.12)
			var size:=1.35 if stage==Stage.SCALE else 1.0
			knife.global_basis=turn.scaled(Vector3.ONE*size)
			var depth:=-.02 if dragging and stage==Stage.CUT else .025
			# Scraping, the middle of the blade is under the pointer; cutting, its point is.
			knife.global_position=hit+Vector3(0,depth,0)-turn.x*(.2 if stage==Stage.SCALE else .3)*size
	if stage==Stage.DONE:
		done_time-=dt
		# Head and tail slide off the board to the scrap bucket; the portions stay.
		if pieces.size()>2:
			for piece in [pieces[0],pieces[pieces.size()-1]]:
				if piece.visible:
					piece.scale=piece.scale.lerp(Vector3.ONE*.2,dt*4)
					if piece.scale.x<.25: piece.hide()
		if done_time<=0:
			game.fillets[species]+=1
			species=-1
			clear_board()
			game.ui_tick=0
			game.save_game()
			stage=Stage.PICK
			message="Pick another fish, or E to finish"
	overlay.queue_redraw()

func panel(rect: Rect2, color: Color, radius := 12) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	overlay.draw_style_box(style,rect)

func draw_overlay() -> void:
	if not active: return
	var hud:Control=game.hud
	var font:Font=hud.sans
	var serif:Font=hud.title_font
	var size:=overlay.size
	var ink:=Color("#173e42")
	var paper:=Color("#fff2cf")
	var gold:=Color("#efbb6b")
	# A short line of what to do, at the top.
	var w:=font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+40
	panel(Rect2(Vector2((size.x-w)*.5,18),Vector2(w,34)),Color("#173b40ef"),9)
	overlay.draw_string(font,Vector2((size.x-w)*.5,41),message,HORIZONTAL_ALIGNMENT_CENTER,w,17,paper)
	overlay.draw_string(font,Vector2(size.x-150,size.y-20),"E  Finish",HORIZONTAL_ALIGNMENT_RIGHT,130,14,paper)
	pick_rects.clear()
	pick_ids.clear()
	if stage==Stage.PICK:
		var kinds:=cooler_kinds()
		if kinds.is_empty():
			message="Nothing left in your cooler to clean"
			return
		var cell:=Vector2(92,70)
		var per_row:=mini(kinds.size(),8)
		var origin:=Vector2((size.x-per_row*cell.x)*.5,size.y-90-ceili(kinds.size()/8.0)*cell.y)
		for i in kinds.size():
			var id:=kinds[i]
			var r:=Rect2(origin+Vector2((i%8)*cell.x,(i/8)*cell.y),cell-Vector2(6,6))
			pick_rects.append(r)
			pick_ids.append(id)
			var over:=r.has_point(pointer)
			panel(r,Color("#284d4b") if over else Color("#193c3f"),7)
			overlay.draw_texture_rect(hud.portraits[id],Rect2(r.position+Vector2(4,6),Vector2(r.size.x-8,40)),false)
			var label:=str(game.hold[id]) if game.hold[id]>0 else "scaled"
			overlay.draw_string(font,r.position+Vector2(0,r.size.y-6),label,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,12,gold if game.hold[id]==0 else paper)
	elif stage==Stage.SCALE:
		var bar:=Rect2(Vector2(size.x*.5-110,size.y-48),Vector2(220,10))
		panel(bar.grow(4),Color("#173b40ef"),7)
		var fraction:=clampf(float(cleared)/inside_total/SCALED_AT,0,1)
		panel(Rect2(bar.position,Vector2(bar.size.x*fraction,bar.size.y)),Color("#acf4d5"),4)
	elif stage==Stage.CUT:
		# Every cut still to make is a dotted white line; the next one is brighter, and fills in as the knife runs along it.
		for k in cuts.size():
			if cut_done[k]: continue
			var ends:=cut_ends(k)
			var a:Vector2=ends[0]
			var b:Vector2=ends[1]
			var now:=k==current_cut
			var color:=Color(1,1,1,(.75+.25*sin(clock*6)) if now else .45)
			overlay.draw_dashed_line(a,b,color,3.0 if now else 2.0,9.0,true)
			if now:
				for j in CUT_BINS:
					if covered[j]: overlay.draw_line(a.lerp(b,j/float(CUT_BINS)),a.lerp(b,(j+1)/float(CUT_BINS)),Color("#c4553f"),3.0,true)
