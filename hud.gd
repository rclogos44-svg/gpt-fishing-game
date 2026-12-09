extends Control

var title_font := preload("res://assets/type/LiberationSerif-BoldItalic.ttf")
var sans := preload("res://assets/type/LiberationSans-Regular.ttf")
const Catalog = preload("res://fish_catalog.gd")
const Harbor = preload("res://harbor.gd")
var can_consume:=false
var look_hint:=false
var title_open:=true
var selected:=0
var slots: Array=[]
var quantities: Array=[]
var active_slot:=-1
var drag_item:=-1
var drop_target:=Rect2()
var over_cooler:=false
var rows: Array[Rect2]=[]
var item_view:=preload("res://item_view.gd").new()
var portraits: Array[Texture2D]=[]
const ITEMS=["sprat","wrasse","bass","mackerel","bream","grouper","moonfin","sunscale","bread","water_flask","rod","cooler"]
var counts := [0,0,0,0,0,0,0,0]
var hold := [0,0,0,0,0,0,0,0]
var hunger:=90.0
var thirst:=90.0
var money:=12
var food:=1
var water:=1
var shop:=false
var cargo_value:=0
var shop_note:=""
var time_text:=""
var chart:=false
var player_pos:=Vector2.ZERO
var action := ""
var detail := ""
const Reel = preload("res://circle_reel.gd")
var reel: Reel
var show_book := false
var journal_rect := Rect2()
const NAMES = Catalog.NAMES
const PAPER := Color("#fff2cf")
const INK := Color("#173e42")
const GOLD := Color("#efbb6b")

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(item_view)
	for item in ITEMS: portraits.append(load("res://assets/portraits/"+item+".png"))
	for i in 10: rows.append(Rect2())

func _process(dt:float) -> void:
	item_view.preview(show_book and not shop,selected,dt)

func panel(rect: Rect2, color: Color, radius := 12) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	draw_style_box(style,rect)

func ink(text: String, at: Vector2, px: int, color: Color, font: Font = null) -> void:
	draw_string(sans if font==null else font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func fish_stamp(at: Vector2, s: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for v in [Vector2(-11,0),Vector2(-18,-7),Vector2(-17,7),Vector2(-10,2),Vector2(-4,6),Vector2(4,6),Vector2(13,1),Vector2(9,-3),Vector2(3,-6),Vector2(-4,-5)]:
		pts.append(at+v*s)
	draw_colored_polygon(pts,color)
	draw_circle(at+Vector2(6,-1)*s,1.3*s,INK)

func play_button() -> Rect2:
	return Rect2(size*.5+Vector2(-80,20),Vector2(160,48))

func _draw() -> void:
	if title_open:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#143338b8"))
		draw_string(title_font,Vector2(0,size.y*.5-10),"Bellwater Cove",HORIZONTAL_ALIGNMENT_CENTER,size.x,60,PAPER)
		var play:=play_button()
		panel(play,PAPER,8)
		draw_string(sans,play.position+Vector2(0,31),"Play",HORIZONTAL_ALIGNMENT_CENTER,play.size.x,22,INK)
		return
	var navy := Color("#173b40ef")
	panel(Rect2(20,18,151,64),navy,12)
	draw_arc(Vector2(54,50),21,0,TAU,48,GOLD,1.5,true)
	for i in 8:
		var u := Vector2.from_angle(i*PI/4)
		draw_line(Vector2(54,50)+u*17,Vector2(54,50)+u*20,GOLD,1,true)
	draw_colored_polygon(PackedVector2Array([Vector2(61,35),Vector2(57,54),Vector2(49,48)]),GOLD)
	draw_colored_polygon(PackedVector2Array([Vector2(47,65),Vector2(49,48),Vector2(57,54)]),PAPER)
	ink(time_text,Vector2(87,48),23,PAPER,title_font)
	draw_circle(Vector2(93,63),5,GOLD)
	ink(str(money),Vector2(105,68),14,PAPER)
	panel(Rect2(20,87,151,48),navy,9)
	for i in 2:
		var y:=92+i*20
		var item:=8+i
		draw_texture_rect(portraits[item],Rect2(27,y,30,16),false)
		var fraction:=clampf((hunger if i==0 else thirst)/100.0,0,1)
		panel(Rect2(64,y+5,94,6),Color("#47605f"),3)
		if fraction>0:
			panel(Rect2(64,y+5,94*fraction,6),GOLD if i==0 else Color("#81c6d2"),3)
	journal_rect = Rect2(size.x-118,20,98,45)
	panel(journal_rect,navy)
	fish_stamp(journal_rect.position+Vector2(27,23),.72,GOLD)
	ink("%d / 8" % (counts.filter(func(n): return n>0).size()),journal_rect.position+Vector2(50,29),16,PAPER)
	ink("J",journal_rect.position+Vector2(5,13),11,GOLD)
	draw_hotbar()
	if reel.active: draw_reel()
	if show_book and not shop: draw_items()
	if shop:
		var r:=Rect2((size.x-362)/2,92,362,232)
		panel(r,Color("#f5e5bf"),12)
		ink("Dale’s fish market",r.position+Vector2(22,38),28,INK,title_font)
		ink(shop_note,r.position+Vector2(22,63),15,INK)
		for i in 3:
			var y:=102+i*42
			panel(Rect2(r.position+Vector2(22,y-20),Vector2(26,26)),INK,5)
			ink(str(i+1),r.position+Vector2(31,y),15,PAPER)
			ink(["Sell cooler fish","Buy bread","Buy drinking water"][i],r.position+Vector2(62,y),16,INK)
			ink(["+%d coins" % cargo_value,"4 coins","3 coins"][i],r.position+Vector2(264,y),15,INK)
		ink("E  Leave market",r.position+Vector2(22,218),14,INK)
	elif chart:
		var base:=Vector2(size.x-330,78)
		panel(Rect2(base,Vector2(308,256)),Color("#c9dfce"),10)
		ink("Harbor chart",base+Vector2(18,30),23,INK,title_font)
		var center:=base+Vector2(150,124)
		for i in Harbor.CENTERS.size():
			var p:Vector2=center+Vector2(Harbor.CENTERS[i])*Harbor.SCALE.x*1.85
			draw_circle(p,Harbor.RADII[i].y*3.15,Color("#91aa7d"))
			ink(Harbor.NAMES[i],p+Vector2(-36,-16),13,INK)
			var pier:=Harbor.dock(i)
			draw_circle(center+Vector2(pier.x,pier.z)*1.85,3.4,INK)
		draw_circle(center+player_pos*1.85,5,Color("#ad5439"))
		ink("●  You      •  Landing pier",base+Vector2(17,239),14,INK)

func centered(label:String, center:Vector2, baseline:float, px:int, color:Color, font:Font) -> void:
	var width:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	ink(label,Vector2(center.x-width*.5,baseline),px,color,font)

func draw_reel() -> void:
	var center:=Vector2(size.x-138,clampf(size.y*.63,198,size.y-194))
	var brass:=Color("#bf9259")
	var mint:=Color("#acf4d5")
	var track:=Color("#2d5355")
	var radius:=75.0
	draw_circle(center,94,Color("#203b3df5"),true,-1,true)
	draw_arc(center,93,0,TAU,112,brass,1.5,true)
	draw_arc(center,radius,0,TAU,128,track,14,true)
	var first:=reel.arc_angle-reel.half_width
	var last:=reel.arc_angle+reel.half_width
	draw_arc(center,radius,first,last,44,GOLD,13,true)
	draw_arc(center,radius,first+.016,last-.016,44,Color("#4e9789"),8,true)
	for a in [first,last]:
		var u:=Vector2.from_angle(a)
		draw_line(center+u*(radius-10),center+u*(radius+10),PAPER,3,true)
	draw_arc(center,54,0,TAU,96,track,3,true)
	draw_arc(center,54,-PI/2,-PI/2+TAU*reel.progress,96,mint,4,true)
	draw_texture_rect(portraits[reel.species],Rect2(center+Vector2(-36,-34),Vector2(72,36)),false)
	centered("%d%%" % roundi(100*reel.progress),center,center.y+25,27,PAPER,title_font)
	# The marker follows the tangent of the fish's path and flips when it turns.
	var marker:=center+Vector2.from_angle(reel.fish_angle)*radius
	draw_circle(marker,15,INK,true,-1,true)
	draw_circle(marker,13.5,mint if reel.on_target else Color("#f5c3a1"),true,-1,true)
	draw_set_transform(marker,reel.fish_angle+(PI/2 if reel.fish_clockwise else -PI/2),Vector2.ONE)
	fish_stamp(Vector2.ZERO,.64,INK)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var nameplate:=Rect2(center+Vector2(-114,101),Vector2(228,31))
	panel(nameplate,Color("#173b40f2"),9)
	centered(NAMES[reel.species],center,center.y+123,20,PAPER,title_font)

func slot_rect(i:int) -> Rect2:
	var width:=minf(55,(size.x-36)/10.)
	return Rect2((size.x-10*width)*.5+i*width,size.y-67,width-3,50)

func slot_at(pos:Vector2) -> int:
	for i in 10:
		if slot_rect(i).has_point(pos): return i
	return -1

func draw_hotbar() -> void:
	for i in slots.size():
		var r:=slot_rect(i)
		panel(r,GOLD if i==active_slot else Color("#4d6662"),7)
		panel(r.grow(-2),Color("#284d4b") if i==active_slot else Color("#193c3f"),5)
		ink(str((i+1)%10),r.position+Vector2(5,13),11,GOLD)
		var id:int=slots[i]
		if id<0: continue
		draw_texture_rect(portraits[id],Rect2(r.position+Vector2(3,10),Vector2(r.size.x-6,28)),false)
		# The rod and the cooler are single tools, so they show no count.
		if id<10: ink(str(quantities[id]),r.end-Vector2(14,5),13,PAPER)
	if can_consume and not show_book and not chart and not shop and active_slot>=0 and slots[active_slot] in [8,9]:
		var tip:=slot_rect(active_slot).get_center()-Vector2(36,55)
		panel(Rect2(tip,Vector2(72,24)),INK,6)
		draw_string(sans,tip+Vector2(0,17),"F  Eat" if slots[active_slot]==8 else "G  Drink",HORIZONTAL_ALIGNMENT_CENTER,72,14,PAPER)
	if look_hint and not shop:
		var hint:=Rect2(size*.5-Vector2(82,13),Vector2(164,26))
		panel(hint,INK,6)
		draw_string(sans,hint.position+Vector2(0,18),"Click to look around",HORIZONTAL_ALIGNMENT_CENTER,hint.size.x,14,PAPER)
	if drag_item>=0:
		if drop_target.has_area():
			draw_rect(drop_target,GOLD if over_cooler else Color("#f9e4bd"),false,2)


func draw_items() -> void:
	var origin:=Vector2((size.x-690)*.5,(size.y-444)*.5)
	panel(Rect2(origin,Vector2(690,444)),Color("#f6e8c9"),15)
	ink("Catch journal",origin+Vector2(24,40),29,INK,title_font)
	ink("Esc  Close",origin+Vector2(459,36),14,INK)
	var line:=Color("#cdbfa1")
	draw_line(origin+Vector2(22,52),origin+Vector2(666,52),line,1)
	ink("Species",origin+Vector2(30,78),15,INK)
	ink("Caught",origin+Vector2(245,78),14,INK)
	for i in 8:
		var r:=Rect2(origin+Vector2(20,86+i*32),Vector2(338,31))
		rows[i]=r
		if selected==i: panel(r,Color("#d7dec4"),5)
		draw_texture_rect(portraits[i],Rect2(r.position+Vector2(4,1),Vector2(54,28)),false)
		ink(NAMES[i],r.position+Vector2(63,21),16,INK)
		ink(str(counts[i]),r.position+Vector2(247,21),15,INK)
	draw_line(origin+Vector2(371,65),origin+Vector2(371,411),line,1)
	var right:=origin+Vector2(387,90)
	panel(Rect2(right,Vector2(280,160)),Color("#d8dfcc"),9)
	draw_texture_rect(item_view.get_texture(),Rect2(right,Vector2(280,160)),false)
	var name_text:String=NAMES[selected] if selected<8 else ["Bread","Spring water"][selected-8]
	ink(name_text,right+Vector2(4,193),25,INK,title_font)
	var desc:String=("%s   ·   %d coins" % [Catalog.GRADES[Catalog.RANK[selected]],Catalog.PRICE[selected]]) if selected<8 else ["Restores 45 hunger","Restores 50 thirst"][selected-8]
	ink(desc,right+Vector2(4,218),16,INK)
	ink("%d caught in this bay" % counts[selected],right+Vector2(4,250),16,INK)

func _input(event: InputEvent) -> void:
	if title_open: return
	if shop or reel.active: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_M:
				chart=not chart
				show_book=false
			KEY_J:
				show_book=not show_book
				chart=false
			KEY_ESCAPE:
				chart=false
				show_book=false
		queue_redraw()
	# While the mouse looks around, the cursor is hidden and clicks belong to the game.
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		var p:=get_local_mouse_position()
		if journal_rect.has_point(p):
			show_book=not show_book
			chart=false
		elif show_book:
			for i in 8:
				if rows[i].has_point(p): selected=i
		queue_redraw()
