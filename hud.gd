extends Control

var title_font := preload("res://assets/type/LiberationSerif-BoldItalic.ttf")
var sans := preload("res://assets/type/LiberationSans-Regular.ttf")
const Catalog = preload("res://fish_catalog.gd")
const Harbor = preload("res://harbor.gd")
signal pack_requested(id: int)
signal consume_requested(eat: bool)
var inventory:=false
var selected:=0
var at_boat:=false
var loose:=[0,0,0,0,0,0,0,0]
var bag_rect:=Rect2()
var action_rect:=Rect2()
var rows: Array[Rect2]=[]
var item_view:=preload("res://item_view.gd").new()
var portraits: Array[Texture2D]=[]
const ITEMS=["sprat","wrasse","bass","mackerel","bream","grouper","moonfin","sunscale","bread","water_flask"]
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
var tension := -1.0
var progress := 0.0
var stamina := 1.0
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
	item_view.preview((inventory or show_book) and not shop,selected,dt)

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

func _draw() -> void:
	var navy := Color("#173b40ef")
	panel(Rect2(20,18,255,64),navy,12)
	draw_arc(Vector2(54,50),21,0,TAU,48,GOLD,1.5,true)
	for i in 8:
		var u := Vector2.from_angle(i*PI/4)
		draw_line(Vector2(54,50)+u*17,Vector2(54,50)+u*20,GOLD,1,true)
	draw_colored_polygon(PackedVector2Array([Vector2(61,35),Vector2(57,54),Vector2(49,48)]),GOLD)
	draw_colored_polygon(PackedVector2Array([Vector2(47,65),Vector2(49,48),Vector2(57,54)]),PAPER)
	ink("Bellwater Cove",Vector2(87,50),27,PAPER,title_font)
	ink(time_text+"    ·    "+str(money)+" coins",Vector2(88,70),14,GOLD)
	panel(Rect2(20,88,255,81),navy)
	for i in 2:
		var y:=110+i*23
		ink("Hunger" if i==0 else "Thirst",Vector2(33,y),14,PAPER)
		panel(Rect2(91,y-9,84,6),Color("#47605f"),3)
		panel(Rect2(91,y-9,84*(hunger if i==0 else thirst)/100.0,6),GOLD if i==0 else Color("#81c6d2"),3)
		ink(("F  Eat ×%d" % food) if i==0 else ("G  Drink ×%d" % water),Vector2(184,y),14,PAPER)
	ink("I  Inventory    J  Journal    M  Chart",Vector2(33,156),13,Color("#b9cbbd"))
	journal_rect = Rect2(size.x-206,20,186,45)
	panel(journal_rect,navy)
	fish_stamp(journal_rect.position+Vector2(27,23),.72,GOLD)
	ink("Journal   %d / 8" % (counts.filter(func(n): return n>0).size()),journal_rect.position+Vector2(50,29),16,PAPER)
	bag_rect=Rect2(size.x-324,20,110,45)
	panel(bag_rect,navy)
	ink("Inventory",bag_rect.position+Vector2(21,29),16,PAPER)
	var w := maxf(350,sans.get_string_size(action,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+114)
	w = maxf(w,sans.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+105)
	var h := 87.0 if tension<0 else 119.0
	var card := Rect2((size.x-w)*.5,size.y-h-18,w,h)
	panel(card,navy,15)
	var origin := card.position
	draw_circle(origin+Vector2(39,40),22,Color("#315557"))
	draw_line(origin+Vector2(38,22),origin+Vector2(41,38),GOLD,2,true)
	draw_circle(origin+Vector2(41,40),6,Color("#e48762"))
	draw_arc(origin+Vector2(40,44),9,.17*PI,.84*PI,16,PAPER,2,true)
	ink(action,origin+Vector2(76,35),20,PAPER,title_font)
	ink(detail,origin+Vector2(76,60),14,Color("#cbd9c9"))
	if tension>=0:
		for i in 2:
			var y:=77+i*19
			ink("Tension" if i==0 else "Fish stamina",origin+Vector2(76,y+3),12,PAPER)
			var length:=w-188
			panel(Rect2(origin+Vector2(155,y-4),Vector2(length,6)),Color("#466566"),3)
			var portion:=tension if i==0 else stamina
			var color:=Color("#ea8966") if i==0 and tension>.73 else GOLD if i==0 else Color("#87c3bf")
			panel(Rect2(origin+Vector2(155,y-4),Vector2(length*portion,6)),color,3)
	if (show_book or inventory) and not shop: draw_items()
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

func draw_items() -> void:
	var origin:=Vector2((size.x-690)*.5,(size.y-444)*.5)
	panel(Rect2(origin,Vector2(690,444)),Color("#f6e8c9"),15)
	ink("Boat inventory" if inventory else "Catch journal",origin+Vector2(24,40),29,INK,title_font)
	ink("I / J to switch    ·    Esc to close",origin+Vector2(459,36),14,INK)
	var line:=Color("#cdbfa1")
	draw_line(origin+Vector2(22,52),origin+Vector2(666,52),line,1)
	ink("Species",origin+Vector2(30,78),15,INK)
	ink("Deck     Cooler" if inventory else "Caught",origin+Vector2(245,78),14,INK)
	for i in 8:
		var r:=Rect2(origin+Vector2(20,86+i*32),Vector2(338,31))
		rows[i]=r
		if selected==i: panel(r,Color("#d7dec4"),5)
		draw_texture_rect(portraits[i],Rect2(r.position+Vector2(4,1),Vector2(54,28)),false)
		ink(NAMES[i],r.position+Vector2(63,21),16,INK)
		if inventory:
			ink(str(loose[i]),r.position+Vector2(237,21),15,INK)
			ink(str(hold[i]),r.position+Vector2(296,21),15,INK)
		else: ink(str(counts[i]),r.position+Vector2(247,21),15,INK)
	draw_line(origin+Vector2(371,65),origin+Vector2(371,411),line,1)
	var right:=origin+Vector2(387,90)
	panel(Rect2(right,Vector2(280,160)),Color("#d8dfcc"),9)
	draw_texture_rect(item_view.get_texture(),Rect2(right,Vector2(280,160)),false)
	var name_text:String=NAMES[selected] if selected<8 else ["Bread","Spring water"][selected-8]
	ink(name_text,right+Vector2(4,193),25,INK,title_font)
	var desc:String=("%s   ·   %d coins" % [Catalog.GRADES[Catalog.RANK[selected]],Catalog.PRICE[selected]]) if selected<8 else ["Restores 45 hunger","Restores 50 thirst"][selected-8]
	ink(desc,right+Vector2(4,218),16,INK)
	action_rect=Rect2()
	if inventory:
		var enabled:bool=(at_boat and loose[selected]>0) if selected<8 else (food>0 if selected==8 else water>0)
		var button_text:String=("Pack one in cooler" if at_boat else "Pack aboard your skiff") if selected<8 else ("Eat bread" if selected==8 else "Drink water")
		var rect:=Rect2(right+Vector2(0,238),Vector2(278,38))
		if enabled: action_rect=rect
		panel(rect,INK if enabled else Color("#b9bba5"),7)
		ink(button_text,rect.position+Vector2(16,25),16,PAPER if enabled else INK)
		for i in 2:
			var r:=Rect2(origin+Vector2(20+i*169,365),Vector2(160,53))
			rows[8+i]=r
			panel(r,Color("#d7dec4") if selected==8+i else Color("#ebdaba"),7)
			draw_texture_rect(portraits[8+i],Rect2(r.position+Vector2(4,8),Vector2(64,36)),false)
			ink(("Bread ×%d" % food) if i==0 else ("Water ×%d" % water),r.position+Vector2(70,32),15,INK)
	else:
		ink("%d caught in this bay" % counts[selected],right+Vector2(4,250),16,INK)
		ink("Select a species to inspect its model.",origin+Vector2(26,397),15,INK)

func open_panel(bag:bool) -> void:
	if bag:
		inventory=not inventory
		show_book=false
	else:
		show_book=not show_book
		inventory=false
		selected=mini(7,selected)
	chart=false
	queue_redraw()

func _input(event: InputEvent) -> void:
	if shop: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_M:
				chart=not chart
				inventory=false
				show_book=false
			KEY_I: open_panel(true)
			KEY_J: open_panel(false)
			KEY_ESCAPE:
				inventory=false
				chart=false
				show_book=false
		queue_redraw()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var p:=get_local_mouse_position()
		if journal_rect.has_point(p): open_panel(false)
		elif bag_rect.has_point(p): open_panel(true)
		elif show_book or inventory:
			for i in (10 if inventory else 8):
				if rows[i].has_point(p): selected=i
			if action_rect.has_point(p) and inventory:
				if selected<8: pack_requested.emit(selected)
				else: consume_requested.emit(selected==8)
			queue_redraw()
