extends Control

var title_font := preload("res://assets/type/LiberationSerif-BoldItalic.ttf")
var sans := preload("res://assets/type/LiberationSans-Regular.ttf")
const Catalog = preload("res://fish_catalog.gd")
const Harbor = preload("res://harbor.gd")
var can_consume:=false
var title_open:=true
var selected:=0
var slots: Array=[]
var quantities: Array=[]
var active_slot:=-1
var rows: Array[Rect2]=[]
var item_view:=preload("res://item_view.gd").new()
var portraits: Array[Texture2D]=[]
const ITEMS=Catalog.KEYS+["bread","water_flask","rod","cooler"]
var counts: Array = []
var hold: Array = []
# The open shop: its name and rows of [what, price or state], picked with the number keys or a click.
var shop_title:=""
var shop_rows: Array=[]
var shop_rects: Array[Rect2]=[]
var bait:=-1
var has_bait:=false
var room:=12
var cooler_kind:=0
# Small key cues: E when it does something here, Q to set the carried cooler down.
var e_cue:=false
# The card for a bait or cooler you clicked in the tackle shop: title, lines, button and the last word from the keeper.
var card:={}
var card_button:=Rect2()
var coins_text:=""
var q_cue:=false
var rod_kind:=0
# On a touch screen the key cues give way to the touch buttons.
var touch_mode:=false
var toast:=""
const ROD_LOOKS=[preload("res://assets/portraits/rod.png"),preload("res://assets/portraits/rod_greenheart.png"),preload("res://assets/portraits/rod_splitcane.png"),preload("res://assets/portraits/rod_brass.png")]
const COOLER_LOOKS=[preload("res://assets/portraits/cooler.png"),preload("res://assets/portraits/cooler_tin.png"),preload("res://assets/portraits/cooler_ice.png")]
var load:=0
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
	for i in Catalog.COUNT: rows.append(Rect2())

func _process(dt:float) -> void:
	item_view.hidden=counts.size()>selected and counts[selected]==0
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
		var item:=Catalog.BREAD+i
		draw_texture_rect(portraits[item],Rect2(27,y,30,16),false)
		var fraction:=clampf((hunger if i==0 else thirst)/100.0,0,1)
		panel(Rect2(64,y+5,94,6),Color("#47605f"),3)
		if fraction>0:
			panel(Rect2(64,y+5,94*fraction,6),GOLD if i==0 else Color("#81c6d2"),3)
	journal_rect = Rect2(size.x-118,20,98,45)
	panel(journal_rect,navy)
	fish_stamp(journal_rect.position+Vector2(27,23),.72,GOLD)
	ink("%d / %d" % [counts.filter(func(n): return n>0).size(),Catalog.COUNT],journal_rect.position+Vector2(46,29),16,PAPER)
	ink("J",journal_rect.position+Vector2(5,13),11,GOLD)
	draw_hotbar()
	# A short banner for something you should know about, like a giant breaking your line.
	if toast!="" and not shop:
		var w:=sans.get_string_size(toast,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+40
		panel(Rect2((size.x-w)*.5,18,w,34),navy,9)
		draw_string(sans,Vector2((size.x-w)*.5,41),toast,HORIZONTAL_ALIGNMENT_CENTER,w,17,PAPER)
	if reel.active: draw_reel()
	if show_book and not shop: draw_items()
	if not card.is_empty():
		draw_card()
	if shop:
		draw_shop()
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
		for islet in Harbor.ISLETS:
			var q:Vector2=center+Vector2(islet[1])*Harbor.SCALE.x*1.85
			draw_circle(q,float(islet[2])*3.15,Color("#91aa7d"))
			ink(islet[0],q+Vector2(-62 if q.x>base.x+230 else -30,-12),12,INK)
		draw_circle(center+player_pos*1.85,5,Color("#ad5439"))
		ink("●  You      •  Landing pier",base+Vector2(17,239),14,INK)

# The shop card sits low on the right, over the counter, so the rods on the back wall and the baits stay clickable.
func card_rect() -> Rect2:
	return Rect2(size.x-404,size.y-350,380,258)

func draw_card() -> void:
	var r:=card_rect()
	panel(r,Color("#f5e5bf"),12)
	ink(card.title,r.position+Vector2(22,40),28,INK,title_font)
	var lines: Array=card.lines
	for i in lines.size():
		ink(lines[i],r.position+Vector2(22,72+i*24),16 if i>0 else 18,INK)
	card_button=Rect2()
	if card.button!="":
		card_button=Rect2(r.position+Vector2(20,r.size.y-82),Vector2(r.size.x-40,40))
		panel(card_button,INK,8)
		centered(card.button,card_button.get_center(),card_button.get_center().y+6,17,PAPER,sans)
	else:
		ink(card.owned,r.position+Vector2(22,r.size.y-56),17,INK)
	var foot:String=card.note if card.note!="" else coins_text
	ink(foot,r.position+Vector2(22,r.size.y-18),14,INK)
	if not touch_mode: draw_string(sans,r.position+Vector2(0,r.size.y-18),"E  Close",HORIZONTAL_ALIGNMENT_RIGHT,r.size.x-22,14,INK)

func draw_shop() -> void:
	var r:=Rect2((size.x-420)/2,92,420,118+shop_rows.size()*40)
	panel(r,Color("#f5e5bf"),12)
	ink(shop_title,r.position+Vector2(22,38),28,INK,title_font)
	ink(shop_note,r.position+Vector2(22,63),15,INK)
	shop_rects.clear()
	for i in shop_rows.size():
		var y:=102+i*40
		shop_rects.append(Rect2(r.position+Vector2(14,y-26),Vector2(r.size.x-28,36)))
		panel(Rect2(r.position+Vector2(22,y-20),Vector2(26,26)),INK,5)
		ink(str(i+1),r.position+Vector2(31,y),15,PAPER)
		ink(shop_rows[i][0],r.position+Vector2(62,y),16,INK)
		draw_string(sans,r.position+Vector2(0,y),shop_rows[i][1],HORIZONTAL_ALIGNMENT_RIGHT,r.size.x-22,15,INK)
	if not touch_mode: ink("E  Leave",r.position+Vector2(22,r.size.y-16),14,INK)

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
	# A giant gets a gold nameplate, and a warning while it runs faster than the reel can follow.
	if reel.giant: panel(nameplate.grow(2),GOLD,10)
	panel(nameplate,Color("#173b40f2"),9)
	centered(NAMES[reel.species],center,center.y+123,20,GOLD if reel.giant else PAPER,title_font)
	if reel.giant and reel.surging:
		var warn:=Rect2(center+Vector2(-62,-136),Vector2(124,28))
		panel(warn,Color("#b8463cf0"),8)
		centered("It's running!",warn.get_center(),warn.get_center().y+6,16,PAPER,sans)

func slot_rect(i:int) -> Rect2:
	var width:=minf(55,(size.x-36)/10.)
	return Rect2((size.x-10*width)*.5+i*width,size.y-67,width-3,50)

func slot_at(pos:Vector2) -> int:
	for i in 10:
		if slot_rect(i).has_point(pos): return i
	return -1

func keycap(center: Vector2, key: String) -> void:
	var r:=Rect2(center-Vector2(13,12),Vector2(26,24))
	panel(r,GOLD,6)
	panel(r.grow(-2),INK,5)
	draw_string(sans,r.position+Vector2(0,17),key,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,14,PAPER)

func draw_hotbar() -> void:
	if e_cue and not shop and not touch_mode:
		var last:=slot_rect(9)
		keycap(Vector2(last.end.x+22,last.get_center().y),"E")
	for i in slots.size():
		var r:=slot_rect(i)
		panel(r,GOLD if i==active_slot else Color("#4d6662"),7)
		panel(r.grow(-2),Color("#284d4b") if i==active_slot else Color("#193c3f"),5)
		ink(str((i+1)%10),r.position+Vector2(5,13),11,GOLD)
		var id:int=slots[i]
		if id<0: continue
		draw_texture_rect(COOLER_LOOKS[cooler_kind] if id==Catalog.COOLER else ROD_LOOKS[rod_kind] if id==Catalog.ROD else portraits[id],Rect2(r.position+Vector2(3,10),Vector2(r.size.x-6,28)),false)
		# The rod and the cooler are single tools, so they show no count.
		if id<Catalog.ROD: ink(str(quantities[id]),r.end-Vector2(14,5),13,PAPER)
		# The cooler shows how full it is.
		if id==Catalog.COOLER: draw_string(sans,r.position+Vector2(0,r.size.y-4),"%d/%d" % [load,room],HORIZONTAL_ALIGNMENT_RIGHT,r.size.x-4,11,GOLD if load>=room else PAPER)
		if q_cue and id==Catalog.COOLER and not shop and not touch_mode: keycap(Vector2(r.get_center().x,r.position.y-18),"Q")
	if can_consume and not touch_mode and not show_book and not chart and not shop and active_slot>=0 and slots[active_slot] in [Catalog.BREAD,Catalog.WATER]:
		var tip:=slot_rect(active_slot).get_center()-Vector2(36,55)
		panel(Rect2(tip,Vector2(72,24)),INK,6)
		draw_string(sans,tip+Vector2(0,17),"F  Eat" if slots[active_slot]==Catalog.BREAD else "G  Drink",HORIZONTAL_ALIGNMENT_CENTER,72,14,PAPER)
	# With the rod in hand and a bait bought, a small tip says what's on the hook and how to change it.
	if has_bait and can_consume and not touch_mode and not show_book and not chart and not shop and active_slot>=0 and slots[active_slot]==Catalog.ROD:
		var label:String="B  "+(Catalog.BAITS[bait] if bait>=0 else "No bait")
		var width:=sans.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+22
		var tip:=slot_rect(active_slot).get_center()-Vector2(width*.5,55)
		panel(Rect2(tip,Vector2(width,24)),INK,6)
		draw_string(sans,tip+Vector2(0,17),label,HORIZONTAL_ALIGNMENT_CENTER,width,14,PAPER)


func draw_items() -> void:
	var origin:=Vector2((size.x-690)*.5,(size.y-444)*.5)
	panel(Rect2(origin,Vector2(690,444)),Color("#f6e8c9"),15)
	ink("Catch journal",origin+Vector2(24,40),29,INK,title_font)
	ink("Esc  Close",origin+Vector2(459,36),14,INK)
	var line:=Color("#cdbfa1")
	draw_line(origin+Vector2(22,52),origin+Vector2(666,52),line,1)
	# Two columns of eleven; a fish not yet caught shows only its shape.
	for i in Catalog.COUNT:
		var r:=Rect2(origin+Vector2(18+(i/11)*174,62+(i%11)*31.5),Vector2(171,30))
		rows[i]=r
		if selected==i: panel(r,Color("#d7dec4"),5)
		var known:bool=counts[i]>0
		draw_texture_rect(portraits[i],Rect2(r.position+Vector2(2,4),Vector2(50,25)),false,Color.WHITE if known else Color(0.09,0.24,0.26,.45))
		ink(NAMES[i] if known else "?",r.position+Vector2(56,15),12,INK)
		ink(str(counts[i]) if known else "",r.position+Vector2(56,29),11,Color("#6c7c6c"))
	draw_line(origin+Vector2(371,65),origin+Vector2(371,411),line,1)
	var right:=origin+Vector2(387,90)
	panel(Rect2(right,Vector2(280,160)),Color("#d8dfcc"),9)
	draw_texture_rect(item_view.get_texture(),Rect2(right,Vector2(280,160)),false)
	var name_text:String=NAMES[selected] if counts[selected]>0 else "Not caught yet"
	ink(name_text,right+Vector2(4,193),25,INK,title_font)
	var desc:String="%s   ·   %d coins" % [Catalog.GRADES[Catalog.RANK[selected]],Catalog.PRICE[selected]]
	ink(desc,right+Vector2(4,218),16,INK)
	ink("%d caught in this bay" % counts[selected],right+Vector2(4,250),16,INK)

func _input(event: InputEvent) -> void:
	if title_open: return
	if reel.active: return
	if not card.is_empty() and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		if card_button.has_point(event.position):
			get_parent().get_parent().card_pressed()
			get_viewport().set_input_as_handled()
			return
		if card_rect().has_point(event.position):
			get_viewport().set_input_as_handled()
			return
	if shop:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
			var p:Vector2=event.position
			for i in shop_rects.size():
				if shop_rects[i].has_point(p):
					get_parent().get_parent().trade(i+1)
					get_viewport().set_input_as_handled()
		return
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
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var p:Vector2=event.position
		if journal_rect.has_point(p):
			show_book=not show_book
			chart=false
		elif show_book:
			for i in Catalog.COUNT:
				if rows[i].has_point(p): selected=i

		queue_redraw()
