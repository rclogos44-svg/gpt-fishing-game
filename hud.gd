extends Control

var title_font := preload("res://assets/type/LiberationSerif-BoldItalic.ttf")
var sans := preload("res://assets/type/LiberationSans-Regular.ttf")
var counts := [0,0,0]
var action := ""
var detail := ""
var tension := -1.0
var progress := 0.0
var show_book := false
var journal_rect := Rect2()
const NAMES = ["Silver sprat","Copper wrasse","Lantern bass"]
const PAPER := Color("#fff2cf")
const INK := Color("#173e42")
const GOLD := Color("#efbb6b")

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS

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
	ink("Bellwater Cove",Vector2(87,58),27,PAPER,title_font)
	journal_rect = Rect2(size.x-206,20,186,45)
	panel(journal_rect,navy)
	fish_stamp(journal_rect.position+Vector2(27,23),.72,GOLD)
	ink("Journal   %d / 3" % (counts.filter(func(n): return n>0).size()),journal_rect.position+Vector2(50,29),16,PAPER)
	var w := maxf(350,sans.get_string_size(action,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+114)
	var h := 87.0 if tension<0 else 100.0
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
		panel(Rect2(origin+Vector2(76,70),Vector2(w-96,5)),Color("#466566"),2)
		panel(Rect2(origin+Vector2(76,70),Vector2((w-96)*tension,5)),Color("#ea8966") if tension>.73 else GOLD,2)
	if show_book:
		var r := Rect2(size.x-278,75,258,171)
		panel(r,Color("#f5e5bf"),10)
		ink("Catch journal",r.position+Vector2(18,31),24,INK,title_font)
		for i in 3:
			var p := r.position+Vector2(36,64+i*39)
			fish_stamp(p,.77,[Color("#65a39e"),Color("#d48965"),Color("#87a263")][i])
			ink(NAMES[i],p+Vector2(29,5),16,INK)
			ink(str(counts[i]),p+Vector2(183,5),16,INK)

func _input(event: InputEvent) -> void:
	var toggle: bool = event is InputEventKey and event.keycode==KEY_J and event.pressed and not event.echo
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		toggle = journal_rect.has_point(get_local_mouse_position())
	if toggle:
		show_book = not show_book
		queue_redraw()
