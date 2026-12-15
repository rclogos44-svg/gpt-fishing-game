extends Control
# Everything drawn over the island: the title, the clock and coins, the hotbar (cooler, rod, map, backpack),
# the E cue, short toasts, the reel, the shop card, and three panels: map, backpack (cooler, rig, lures) and journal.

const Catalog = preload("res://fish_catalog.gd")
const Map = preload("res://island_map.gd")
const Reel = preload("res://circle_reel.gd")
const NAMES = Catalog.NAMES
const PAPER := Color("#fff2cf")
const INK := Color("#173e42")
const GOLD := Color("#efbb6b")
const NAVY := Color("#173b40ef")
const SHEET := Color("#f6e8c9")
const LINE := Color("#cdbfa1")
const MUTED := Color("#6c7c6c")
const SLOT_NAMES = ["Cooler", "Rod", "Map", "Backpack"]
const PLACES = [["Your shack", "shack_door"], ["Wharf", "jetty_board"], ["Fish house", "buyer"], ["Sandy beach", "beach"], ["Rocky point", "point"], ["Sea cave", "cave_mouth"], ["Lookout", "lookout"], ["Boat shop", "boats_door"], ["Pond", "pond"]]

var title_font := preload("res://assets/type/LiberationSerif-BoldItalic.ttf")
var sans := preload("res://assets/type/LiberationSans-Regular.ttf")
var game: Node
var reel: Reel
var title_open := true
var quest: Array = []
var touch_mode := false
var portraits: Array[Texture2D] = []
var item_view := preload("res://item_view.gd").new()
var rod_look := preload("res://assets/portraits/rod.png")
var island_map: ImageTexture

# Kept fresh by the game.
var counts: Array = []
var load := 0
var money := 0
var time_text := ""
var active_slot := 1
var player_pos := Vector2.ZERO
var player_heading := 0.0
var where := ""
var e_label := ""
var toast := ""
var card := {}
var card_button := Rect2()
var card_button2 := Rect2()

# "" or "map", "backpack", "journal".
var panel := ""
var selected := 0
var cooler_page := 0
var cooler_pages := 1
# Clickable bits of the open panel: [rect, what].
var hits: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(item_view)
	for key in Catalog.KEYS: portraits.append(load("res://assets/portraits/" + key + ".png"))
	island_map = ImageTexture.create_from_image(paint_map())

func _process(dt: float) -> void:
	item_view.hidden = counts.size() > selected and counts[selected] == 0
	item_view.preview(panel == "journal", selected, dt)

# ---------------------------------------------------------------- drawing helpers
func box(rect: Rect2, color: Color, radius := 12) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	if rect.size.y >= 40 and (color == NAVY or rect.size.x >= 320):
		style.shadow_size = 6
		style.shadow_offset = Vector2(0, 4)
		style.shadow_color = Color("#09243338")
	style.set_corner_radius_all(radius)
	draw_style_box(style, rect)

func ink(text: String, at: Vector2, px: int, color: Color, font: Font = null) -> void:
	draw_string(sans if font == null else font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func centered(label: String, center: Vector2, baseline: float, px: int, color: Color, font: Font) -> void:
	draw_string(font, Vector2(center.x - 400, baseline), label, HORIZONTAL_ALIGNMENT_CENTER, 800, px, color)

func fish_stamp(at: Vector2, s: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for v in [Vector2(-11, 0), Vector2(-18, -7), Vector2(-17, 7), Vector2(-10, 2), Vector2(-4, 6), Vector2(4, 6), Vector2(13, 1), Vector2(9, -3), Vector2(3, -6), Vector2(-4, -5)]:
		pts.append(at + v * s)
	draw_colored_polygon(pts, color)
	draw_circle(at + Vector2(6, -1) * s, 1.3 * s, INK)

func keycap(center: Vector2, key: String) -> void:
	var r := Rect2(center - Vector2(13, 12), Vector2(26, 24))
	box(r, GOLD, 6)
	box(r.grow(-2), INK, 5)
	draw_string(sans, r.position + Vector2(0, 17), key, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, PAPER)

func button(rect: Rect2, label: String, what: String, on := true) -> void:
	box(rect, INK if on else Color("#9aa69a"), 8)
	centered(label, rect.get_center(), rect.get_center().y + 6, 16, PAPER, sans)
	if on: hits.append([rect, what])

# A small picture of each lure, drawn in its colour.
func lure_icon(k: int, at: Vector2, s: float, tint: Color) -> void:
	var dark := Color("#3b3b36")
	# The favour lures share the shop lures' shapes: spoon like the spinner, fly, jig, and the brass diver's long jig.
	match [0, 1, 2, 3, 0, 1, 3, 3][k]:
		0:
			draw_line(at + Vector2(-14, 0) * s, at + Vector2(12, 0) * s, dark, 1.5 * s, true)
			draw_set_transform(at + Vector2(-2, 0) * s, -.5, Vector2(1, .5))
			draw_circle(Vector2.ZERO, 8 * s, tint, true, -1, true)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			draw_circle(at + Vector2(8, 0) * s, 2.6 * s, Color("#b88a3a"))
			draw_arc(at + Vector2(14, 4) * s, 4 * s, -PI * .5, PI * .9, 12, dark, 1.5 * s, true)
		1:
			for i in 4:
				var a := -.9 + i * .5
				draw_colored_polygon(PackedVector2Array([at + Vector2(-2, 0) * s, at + (Vector2(-16, 0).rotated(a * .5)) * s + Vector2(0, -3 * s), at + (Vector2(-15, 0).rotated(a * .5)) * s + Vector2(0, 3 * s)]), tint.darkened(.12 * i))
			draw_circle(at + Vector2(2, 0) * s, 4 * s, Color("#5b3a26"))
			draw_arc(at + Vector2(9, 3) * s, 4 * s, -PI * .5, PI * .9, 12, dark, 1.5 * s, true)
		2:
			for side in [-1, 1]:
				for i in 3:
					draw_line(at + Vector2(-4 + i * 4, 0) * s, at + Vector2(-8 + i * 6, side * 11) * s, tint.darkened(.25), 1.6 * s, true)
				draw_line(at + Vector2(6, side * 3) * s, at + Vector2(13, side * 8) * s, tint.darkened(.25), 2.2 * s, true)
			draw_set_transform(at, 0, Vector2(1, .75))
			draw_circle(Vector2.ZERO, 8 * s, tint, true, -1, true)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		3:
			draw_circle(at + Vector2(8, 0) * s, 6 * s, Color("#7d8288"))
			draw_circle(at + Vector2(10, -1.5) * s, 1.5 * s, INK)
			for i in 5:
				draw_line(at + Vector2(3, 0) * s, at + Vector2(-16, -6 + i * 3) * s, tint, 2 * s, true)

func lure_tint(k: int) -> Color:
	return [Color("#c8ccd0"), Color("#e7d28f"), Color("#d27b4f"), Color("#e58a3a"), Color("#f1ece0"), Color("#9fe6c8"), Color("#c77a3f"), Color("#d9b04f")][k]

# A four-leaf clover, for the charm.
func clover(at: Vector2, s: float) -> void:
	for i in 4:
		var u := Vector2.from_angle(i * PI / 2 + PI / 4)
		draw_circle(at + u * 7 * s, 6.5 * s, Color("#5f9a4a"), true, -1, true)
	draw_line(at, at + Vector2(5, 12) * s, Color("#4c7a3a"), 2 * s, true)
	draw_circle(at, 2.5 * s, Color("#7fb860"), true, -1, true)

# ---------------------------------------------------------------- the frame
func play_button() -> Rect2:
	return Rect2(size * .5 + Vector2(-88, -4), Vector2(176, 52))

func _draw() -> void:
	hits.clear()
	if title_open:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#102c392b"))
		var c := size*.5 - Vector2(0,44)
		var px := mini(84, int(size.x*.119))
		var crest := c - Vector2(0,px+14)
		for side in [-1,1]:
			draw_line(crest + Vector2(side*42,0),crest + Vector2(side*139,0),PAPER,2,true)
			draw_circle(crest + Vector2(side*34,0),3,GOLD,true,-1,true)
		fish_stamp(crest + Vector2(3,0),1.45,GOLD)
		draw_string_outline(title_font,Vector2(0,c.y+7),"Bellwater Cove",HORIZONTAL_ALIGNMENT_CENTER,size.x,px,8,Color("#12353bd0"))
		draw_string(title_font,Vector2(0,c.y+3),"Bellwater Cove",HORIZONTAL_ALIGNMENT_CENTER,size.x,px,PAPER)
		var play := play_button()
		box(play.grow(3),INK,28)
		box(play,GOLD,26)
		box(play.grow(-3),PAPER,24)
		centered("Play",play.get_center(),play.get_center().y+8,26,INK,title_font)
		return
	if game.cleaning.active: return
	if game.grill_fish >= 0:
		draw_grill()
		return
	draw_clock()
	if panel == "" and card.is_empty() and not reel.active and not quest.is_empty():
		draw_goal()
	draw_hotbar()
	if toast != "":
		var w := sans.get_string_size(toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 40
		box(Rect2((size.x - w) * .5, 18, w, 34), NAVY, 9)
		draw_string(sans, Vector2((size.x - w) * .5, 41), toast, HORIZONTAL_ALIGNMENT_CENTER, w, 17, PAPER)
	if reel.active: draw_reel()
	match panel:
		"map": draw_map()
		"backpack": draw_backpack()
		"journal": draw_journal()
	if panel == "" and not card.is_empty(): draw_card()

func draw_goal() -> void:
	var w := 156.
	for line in quest:
		w = maxf(w, sans.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x + 50.)
	box(Rect2(20,120,w,55),NAVY,10)
	draw_line(Vector2(35,137),Vector2(35,157),GOLD,2,true)
	draw_colored_polygon(PackedVector2Array([Vector2(35,137),Vector2(49,141),Vector2(35,147)]),GOLD)
	ink(quest[0],Vector2(57,143),15,PAPER)
	ink(quest[1],Vector2(57,162),13,GOLD)

func draw_clock() -> void:
	box(Rect2(20, 18, 151, 64), NAVY, 12)
	draw_arc(Vector2(54, 50), 21, 0, TAU, 48, GOLD, 1.5, true)
	for i in 8:
		var u := Vector2.from_angle(i * PI / 4)
		draw_line(Vector2(54, 50) + u * 17, Vector2(54, 50) + u * 20, GOLD, 1, true)
	draw_colored_polygon(PackedVector2Array([Vector2(61, 35), Vector2(57, 54), Vector2(49, 48)]), GOLD)
	draw_colored_polygon(PackedVector2Array([Vector2(47, 65), Vector2(49, 48), Vector2(57, 54)]), PAPER)
	ink(time_text, Vector2(87, 48), 23, PAPER, title_font)
	draw_circle(Vector2(93, 63), 5, GOLD)
	ink(str(money), Vector2(105, 68), 14, PAPER)
	var j := journal_rect()
	box(j, NAVY)
	fish_stamp(j.position + Vector2(27, 23), .72, GOLD)
	ink("%d / %d" % [caught_kinds(), Catalog.COUNT], j.position + Vector2(46, 29), 16, PAPER)
	if not touch_mode: ink("J", j.position + Vector2(5, 13), 11, GOLD)
	# Your level, with a thin bar to the next one.
	var lv := Rect2(20, 88, 151, 26)
	box(lv, NAVY, 8)
	ink("Level %d" % game.level(), lv.position + Vector2(12, 18), 14, GOLD)
	var goal: int = game.next_level_xp()
	var from: int = game.LEVEL_XP[game.level() - 1]
	var fill := 1.0 if goal < 0 else clampf(float(game.xp - from) / float(goal - from), 0, 1)
	box(Rect2(lv.position + Vector2(72, 10), Vector2(68, 6)), Color("#2d5355"), 3)
	if fill > 0: box(Rect2(lv.position + Vector2(72, 10), Vector2(68 * fill, 6)), GOLD, 3)

func journal_rect() -> Rect2:
	return Rect2(size.x - 118, 20, 98, 45)

func caught_kinds() -> int:
	return counts.filter(func(n): return n > 0).size()

# ---------------------------------------------------------------- hotbar
# Three slots: rod (1), map (2) and backpack (3). slot_at answers with the game's Slot value (ROD 1, MAP 2,
# BACKPACK 3) or 4 for the journal badge.
func slot_rect(i: int) -> Rect2:
	var width := 68.0
	return Rect2((size.x - 3 * width) * .5 + i * width, size.y - 74, width - 6, 58)

func slot_at(pos: Vector2) -> int:
	if title_open: return -1
	for i in 3:
		if slot_rect(i).has_point(pos): return i + 1
	if journal_rect().has_point(pos): return 4
	return -1

func draw_hotbar() -> void:
	for i in 3:
		var r := slot_rect(i)
		var on: bool = (i == 0 and active_slot == 1) or (i == 1 and panel == "map") or (i == 2 and panel in ["backpack", "journal"])
		box(r.grow(1),NAVY,11)
		box(r, GOLD if on else Color("#53706b"), 10)
		box(r.grow(-2), Color("#325859") if on else Color("#193c3f"), 8)
		if not touch_mode: ink(str(i + 1), r.position + Vector2(5, 13), 11, GOLD)
		var c := r.get_center() - Vector2(0, 4)
		match i:
			0:
				draw_texture_rect(rod_look, Rect2(r.position + Vector2(5, 9), Vector2(r.size.x - 10, 30)), false)
				draw_string(sans, r.position + Vector2(0, r.size.y - 5), "Rod", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, PAPER)
			1:
				var page := Rect2(c - Vector2(16, 12), Vector2(32, 24))
				draw_rect(page, Color("#c9dfce"))
				draw_circle(c + Vector2(-2, 1), 8, Color("#91aa7d"))
				draw_line(page.position, page.position + Vector2(0, 24), INK, 1.5)
				draw_circle(c + Vector2(5, -3), 2.2, Color("#ad5439"))
				draw_string(sans, r.position + Vector2(0, r.size.y - 5), "Map", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, PAPER)
			2:
				box(Rect2(c - Vector2(13, 10), Vector2(26, 24)), Color("#9b6b3d"), 6)
				box(Rect2(c - Vector2(13, 10), Vector2(26, 9)), Color("#7d532d"), 5)
				draw_arc(c - Vector2(0, 11), 6, PI, TAU, 12, Color("#7d532d"), 2.5, true)
				draw_rect(Rect2(c + Vector2(-3, -3), Vector2(6, 4)), GOLD)
				# The bag shows how full the cooler is, since your catch goes there.
				var full: bool = load >= game.cooler_capacity()
				draw_string(sans, r.position + Vector2(0, r.size.y - 5), "%d/%d" % [load, game.cooler_capacity()], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, GOLD if full else PAPER)
	# What the rod has on it, just above the hotbar.
	if active_slot == 1 and game.transfer == game.Transfer.NONE and game.depth < .55 and panel == "" and card.is_empty() and not reel.active:
		var label := "%s  ·  %s" % [Catalog.LURES[game.lure], Catalog.COLOURS[game.colour]]
		if not touch_mode: label = "B  " + label
		var w := sans.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 22
		var tip := Vector2(size.x * .5 - w * .5, slot_rect(0).position.y - 30)
		box(Rect2(tip, Vector2(w, 22)), NAVY, 6)
		draw_string(sans, tip + Vector2(0, 16), label, HORIZONTAL_ALIGNMENT_CENTER, w, 13, PAPER)
	if e_label != "" and not touch_mode:
		if e_label == "Steer":
			ink("Space  Jump off",Vector2(slot_rect(0).position.x-135,slot_rect(0).get_center().y+6),16,PAPER)
		if e_label == "Dock":
			var first := slot_rect(0)
			keycap(Vector2(first.position.x-111,first.get_center().y),"R")
			ink("Walk deck",Vector2(first.position.x-92,first.get_center().y+6),16,PAPER)
		var last := slot_rect(2)
		keycap(Vector2(last.end.x + 26, last.get_center().y), "E")
		ink(e_label, Vector2(last.end.x + 46, last.get_center().y + 6), 16, PAPER)

# ---------------------------------------------------------------- reel (unchanged)
func draw_reel() -> void:
	var center := Vector2(size.x - 138, clampf(size.y * .63, 198, size.y - 194))
	var brass := Color("#bf9259")
	var mint := Color("#acf4d5")
	var track := Color("#2d5355")
	var radius := 75.0
	draw_circle(center, 94, Color("#203b3df5"), true, -1, true)
	draw_arc(center, 93, 0, TAU, 112, brass, 1.5, true)
	draw_arc(center, radius, 0, TAU, 128, track, 14, true)
	var first := reel.arc_angle - reel.half_width
	var last := reel.arc_angle + reel.half_width
	draw_arc(center, radius, first, last, 44, GOLD, 13, true)
	draw_arc(center, radius, first + .016, last - .016, 44, Color("#4e9789"), 8, true)
	for a in [first, last]:
		var u := Vector2.from_angle(a)
		draw_line(center + u * (radius - 10), center + u * (radius + 10), PAPER, 3, true)
	draw_arc(center, 54, 0, TAU, 96, track, 3, true)
	draw_arc(center, 54, -PI / 2, -PI / 2 + TAU * reel.progress, 96, mint, 4, true)
	draw_texture_rect(portraits[reel.species], Rect2(center + Vector2(-36, -34), Vector2(72, 36)), false)
	centered("%d%%" % roundi(100 * reel.progress), center, center.y + 25, 27, PAPER, title_font)
	var marker := center + Vector2.from_angle(reel.fish_angle) * radius
	draw_circle(marker, 15, INK, true, -1, true)
	draw_circle(marker, 13.5, mint if reel.on_target else Color("#f5c3a1"), true, -1, true)
	draw_set_transform(marker, reel.fish_angle + (PI / 2 if reel.fish_clockwise else -PI / 2), Vector2.ONE)
	fish_stamp(Vector2.ZERO, .64, INK)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var nameplate := Rect2(center + Vector2(-114, 101), Vector2(228, 31))
	if reel.giant: box(nameplate.grow(2), GOLD, 10)
	box(nameplate, Color("#173b40f2"), 9)
	centered(NAMES[reel.species], center, center.y + 123, 20, GOLD if reel.giant else PAPER, title_font)
	if reel.giant and reel.surging:
		var warn := Rect2(center + Vector2(-62, -136), Vector2(124, 28))
		box(warn, Color("#b8463cf0"), 8)
		centered("It's running!", warn.get_center(), warn.get_center().y + 6, 16, PAPER, sans)

# ---------------------------------------------------------------- shop card
func card_rect() -> Rect2:
	return Rect2(size.x - 404, size.y - 350, 380, 258)

func grill_cancel() -> Rect2:
	return Rect2(size.x-130,22,106,46)

func draw_grill() -> void:
	var g = game.grill
	var o := Vector2(size.x*.5-236,22)
	box(Rect2(o,Vector2(472,68)),NAVY,15)
	for i in 2:
		var x := o.x+20+i*164
		var active: bool = g.flips%2 == i and not g.held and g.air<=0 and g.serving<=0
		var amount: float = g.times[i]/g.SIDE_TIME
		ink("Side " + ("A" if i == 0 else "B"),Vector2(x,o.y+27),16,GOLD if active else PAPER)
		var label := "Done" if amount >= 1. else "%.1f s" % (g.SIDE_TIME-g.times[i])
		ink(label,Vector2(x+87,o.y+27),14,PAPER)
		box(Rect2(x,o.y+40,136,8),Color("#53706b"),4)
		if amount > .01: box(Rect2(x,o.y+40,136*amount,8),Color("#8ae1b2") if amount>=1. else GOLD,4)
	var badge := o+Vector2(401,34)
	centered("Flips",badge,o.y+27,15,PAPER,sans)
	centered("%d / 2" % g.flips if g.flips < 2 else str(g.flips),badge,o.y+52,22,GOLD if g.flips<2 else Color("#8ae1b2"),title_font)
	box(grill_cancel(),NAVY,12)
	centered("Cancel",grill_cancel().get_center(),grill_cancel().position.y+29,17,PAPER,sans)
	var hint := "Lift the fish and flick up to flip"
	if g.ready_to_serve(): hint = "Drag to the plate or flip again"
	elif g.held: hint = "Flick up to flip   ·   Release to set down"
	elif g.times[g.flips%2]>=g.SIDE_TIME: hint = "Flip to cook the other side"
	if not touch_mode and not g.held:
		hint += "    ·    Enter to serve" if g.ready_to_serve() else "    ·    Scroll to rotate"
	if g.hint_time>0: hint = g.hint
	if g.serving>0: hint = "Served!"
	var w := sans.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+42.
	box(Rect2((size.x-w)*.5,size.y-70,w,46),NAVY,14)
	centered(hint,size*.5,size.y-41,18,PAPER,sans)

func draw_card() -> void:
	var r := card_rect()
	box(r, Color("#f5e5bf"), 12)
	ink(card.title, r.position + Vector2(22, 40), 28, INK, title_font)
	# Long lines wrap to the card's width, so a chatty islander never runs off the edge.
	var rows: Array = []
	for i in card.lines.size():
		var px := 16 if i > 0 else 18
		for row in split_rows(card.lines[i], r.size.x - 44, px): rows.append([row, px])
	for i in mini(rows.size(), 5):
		ink(rows[i][0], r.position + Vector2(22, 72 + i * 22), rows[i][1], INK)
	card_button = Rect2()
	card_button2 = Rect2()
	var wide := r.size.x - 40
	if card.get("button2", "") != "":
		card_button2 = Rect2(r.position + Vector2(20 + wide * .62 + 6, r.size.y - 82), Vector2(wide * .38 - 6, 40))
		box(card_button2, Color("#6f7f74"), 8)
		centered(card.button2, card_button2.get_center(), card_button2.get_center().y + 6, 15, PAPER, sans)
		wide = wide * .62
	if card.button != "":
		card_button = Rect2(r.position + Vector2(20, r.size.y - 82), Vector2(wide, 40))
		box(card_button, INK, 8)
		centered(card.button, card_button.get_center(), card_button.get_center().y + 6, 17 if card_button2.size.x == 0 else 15, PAPER, sans)
	else:
		ink(card.owned, r.position + Vector2(22, r.size.y - 56), 17, INK)
	ink(card.note, r.position + Vector2(22, r.size.y - 18), 14, INK)
	if not touch_mode: draw_string(sans, r.position + Vector2(0, r.size.y - 18), "E  Close", HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 22, 14, INK)

# ---------------------------------------------------------------- panels
func sheet(w: float, h: float, title: String) -> Vector2:
	var origin := Vector2((size.x - w) * .5, maxf(92, (size.y - 90 - h) * .5))
	box(Rect2(origin, Vector2(w, h)), SHEET, 15)
	ink(title, origin + Vector2(24, 40), 29, INK, title_font)
	var close := Rect2(origin + Vector2(w - 92, 16), Vector2(74, 30))
	box(close, INK, 7)
	centered("Close", close.get_center(), close.get_center().y + 5, 14, PAPER, sans)
	hits.append([close, "close"])
	draw_line(origin + Vector2(22, 54), origin + Vector2(w - 22, 54), LINE, 1)
	return origin

# The island as a painted chart, made once from the same height grid you walk on.
func paint_map() -> Image:
	Map.load_map()
	var img := Image.create(Map.nx, Map.nz, false, Image.FORMAT_RGBA8)
	for j in Map.nz:
		for i in Map.nx:
			var h: float = Map.heights[j * Map.nx + i]
			var c: Color
			if h < -.4: c = Color("#7fb3bd").lerp(Color("#4f8b9a"), clampf(-h / 8.0, 0, 1))
			elif h < .9: c = Color("#e8d6a2")
			elif h < 5.5: c = Color("#9cba82").lerp(Color("#7fa06b"), clampf((h - .9) / 4.6, 0, 1))
			else: c = Color("#6f8c5f").lerp(Color("#a89f8c"), clampf((h - 5.5) / 6.0, 0, 1))
			img.set_pixel(i, j, c)
	return img

func map_point(world: Vector2, rect: Rect2) -> Vector2:
	return rect.position + Vector2((world.x - Map.x0) / (Map.nx * Map.cell), (world.y - Map.z0) / (Map.nz * Map.cell)) * rect.size

func draw_map() -> void:
	var w := minf(size.x - 60, 640.0)
	var h := w * Map.nz / Map.nx + 110
	var origin := sheet(w, h, "Your island")
	var rect := Rect2(origin + Vector2(22, 66), Vector2(w - 44, h - 110))
	draw_texture_rect(island_map, rect, false)
	draw_rect(rect, LINE, false, 1)
	if Map.creek.size() > 1:
		var pts := PackedVector2Array()
		for p in Map.creek: pts.append(map_point(p, rect))
		draw_polyline(pts, Color("#5f9fb0"), 2.5, true)
	var pond_at := map_point(Vector2(float(Map.pond[0]), float(Map.pond[1])), rect)
	draw_circle(pond_at, float(Map.pond[2]) * rect.size.x / (Map.nx * Map.cell), Color("#5f9fb0"))
	for name in ["shack", "lures", "clothes", "pets", "boats"]:
		var d: Vector3 = Map.spot(name + "_door")
		draw_rect(Rect2(map_point(Vector2(d.x, d.z), rect) - Vector2(4, 7), Vector2(8, 6)), Color("#8a5a3c"))
	for place in PLACES:
		var p: Vector3 = Map.spot(place[1])
		var q := map_point(Vector2(p.x, p.z), rect)
		draw_circle(q, 3, INK)
		ink(place[0], q + Vector2(6, -4), 13, INK)
	var light := map_point(Vector2(Map.LIGHT.x,Map.LIGHT.z),rect)
	draw_circle(light,18,Color("#a6b66d"))
	draw_circle(light,14,Color("#839d52"))
	draw_rect(Rect2(light-Vector2(4,11),Vector2(8,19)),PAPER)
	draw_rect(Rect2(light-Vector2(4,4),Vector2(8,6)),Color("#b34a32"))
	draw_rect(Rect2(light-Vector2(6,13),Vector2(12,4)),INK)
	draw_circle(light-Vector2(0,16),3,GOLD)
	ink("Lantern Isle",light-Vector2(91,2),13,PAPER)
	if game.walking:
		var boat_at := map_point(Vector2(game.boat.position.x,game.boat.position.z),rect)
		draw_circle(boat_at,10,INK)
		draw_colored_polygon(PackedVector2Array([boat_at+Vector2(-7,0),boat_at+Vector2(7,0),boat_at+Vector2(4,5),boat_at+Vector2(-4,5)]),GOLD)
		draw_rect(Rect2(boat_at-Vector2(3,4),Vector2(6,4)),PAPER)
	var me := map_point(player_pos, rect)
	var ahead := Vector2(sin(player_heading), cos(player_heading))
	draw_colored_polygon(PackedVector2Array([me + ahead * 10, me + ahead.rotated(2.4) * 7, me + ahead.rotated(-2.4) * 7]), Color("#ad5439"))
	draw_circle(me, 3, PAPER)
	ink("▲ You     Lantern Isle  ·  Dock at the south pier to meet Finn", origin + Vector2(24, h - 16), 14, INK)

# A cooked fish: a warm tile, a plate, the fish browned with dark grill marks and a lemon slice.
func cooked_tile(r: Rect2, kind: int, n: int) -> void:
	box(r, Color("#f0c98a"), 7)
	var plate := r.position + Vector2(r.size.x * .5, 23)
	draw_set_transform(plate, 0, Vector2(1, .42))
	draw_circle(Vector2.ZERO, 34, Color("#fbf6ea"))
	draw_circle(Vector2.ZERO, 34, Color("#c9b48a"), false, 1.5)
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(portraits[kind], Rect2(r.position + Vector2(7, 8), Vector2(60, 30)), false, Color(3.0, 1.9, .95))
	for j in 3:
		var x := r.position.x + 24 + j * 11
		draw_line(Vector2(x, r.position.y + 15), Vector2(x + 7, r.position.y + 31), Color("#4a2a17"), 2.2)
	draw_circle(r.position + Vector2(62, 33), 5, Color("#f3d34a"))
	draw_circle(r.position + Vector2(62, 33), 3, Color("#fbe98a"))
	draw_string(sans, r.position + Vector2(0, 52), Catalog.DISH_STYLE[Catalog.RANK[kind]] + " " + NAMES[kind].split(" ")[-1].to_lower(), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, INK)
	draw_string(sans, r.position + Vector2(0, 66), "×%d  cooked" % n, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, Color("#7a4a26"))

func star(at: Vector2, marked: bool) -> void:
	var pts := PackedVector2Array()
	for j in 10:
		pts.append(at + Vector2.from_angle(-PI*.5 + j*PI/5.) * (8.5 if j%2 == 0 else 4.2))
	draw_circle(at,11,INK if marked else PAPER,true,-1,true)
	draw_colored_polygon(pts,GOLD if marked else Color("#a49980"))

func draw_backpack() -> void:
	var w := 720.0
	var h := 520.0
	var origin := sheet(w, h, "Backpack")
	var toggle := Rect2(origin + Vector2(502,16),Vector2(114,30))
	box(toggle, INK if game.music_on else LINE, 7)
	centered("Music on" if game.music_on else "Music off",toggle.get_center(),toggle.position.y+20,14,PAPER if game.music_on else INK,sans)
	hits.append([toggle,"music"])
	var goal: int = game.next_level_xp()
	ink("Level %d   ·   %d%s xp" % [game.level(), game.xp, (" / %d" % goal) if goal > 0 else ""], origin + Vector2(190, 40), 15, MUTED)
	# Left: the cooler's fish.
	ink("Cooler  %d / %d" % [load, game.cooler_capacity()], origin + Vector2(24, 84), 18, INK)
	game.sync_catches()
	var fish: Array = game.catches
	if fish.is_empty() and game.dishes.is_empty():
		ink("Empty. Catch something!", origin + Vector2(24, 116), 15, MUTED)
	# Cooked fish sit in the bag beside the raw ones: browned, with grill marks, on a plate.
	var cooked := {}
	for d in game.dishes: cooked[d] = cooked.get(d, 0) + 1
	var tiles: Array = []
	for i in fish.size(): tiles.append(["raw", [fish[i].id,i]])
	for d in cooked: tiles.append(["dish", [d, cooked[d]]])
	cooler_pages = maxi(1, ceili(tiles.size()/12.))
	cooler_page = mini(cooler_page,cooler_pages-1)
	if cooler_pages > 1:
		button(Rect2(origin+Vector2(205,60),Vector2(120,32)), "Page %d / %d  ›" % [cooler_page+1,cooler_pages], "more_fish")
	elif not fish.is_empty():
		ink("Tap fish to hold",origin+Vector2(209,83),14,MUTED)
	var shown_tiles := mini(tiles.size()-cooler_page*12, 12)
	for k in shown_tiles:
		var r := Rect2(origin + Vector2(20 + (k % 4) * 78, 98 + (k / 4) * 74), Vector2(74, 70))
		var t: Array = tiles[cooler_page*12+k]
		var f: Array = t[1]
		if t[0] == "raw":
			var record: Dictionary = fish[f[1]]
			var marked: bool = record.star or game.favorites[f[0]]
			if is_same(record,game.in_hand): box(r.grow(2),INK,8)
			box(r, Color("#f3d49a") if marked else Color("#e9dcbb"), 7)
			hits.append([Rect2(r.position+Vector2(46,0),Vector2(28,29)),"mark:%d" % f[1]])
			if record.form != 2: hits.append([r,"hold:%d" % f[1]])
			draw_texture_rect(portraits[f[0]], Rect2(r.position + Vector2(4, 6), Vector2(60, 30)), false)
			var label: String = NAMES[f[0]].split(" ")[-1]
			if record.form == 1: label += " • S"
			if record.form == 2: label += " fillet"
			draw_string(sans, r.position+Vector2(0,49),label,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,11,INK)
			star(r.position+Vector2(61,12),marked)
			draw_string(sans, r.position+Vector2(0,65),Catalog.weight_text(record.kg),HORIZONTAL_ALIGNMENT_CENTER,r.size.x,13,INK)
		else:
			cooked_tile(r, f[0], f[1])
	var y := 98.0 + maxf(1.0, ceilf(shown_tiles / 4.0)) * 74.0 + 14.0
	ink("Dishes  %d / %d" % [game.dishes.size(), game.DISH_ROOM], origin + Vector2(24, y), 16, INK)
	if game.dishes.is_empty(): ink("Cook fish on the grill by your shack.", origin + Vector2(24, y + 20), 13, MUTED)
	else: ink("Cooked fish are the warm tiles. Islanders love them.", origin + Vector2(24, y + 20), 13, MUTED)
	y += 64.0
	ink("Favours" if game.supper < 0 else "Finn  ·  " + Catalog.CHARMS[game.supper+1], origin + Vector2(24, y), 16, INK)
	var shown := 0
	if game.supper >= 0:
		for i in 3:
			var k: int = game.SUPPERS[game.supper][i]
			var status: String = game.GROUNDS[game.supper][i]
			if game.portions[i] == 2: status = "Packed"
			elif game.portions[i] == 1 and game.in_cooler(k): status = "Ready to grill"
			ink("%s  ·  %s" % [NAMES[k],status],origin + Vector2(24,y+20+i*18),13,INK)
		shown = 3
	for i in game.FOLK.size():
		if shown >= 3: break
		var f: Dictionary = game.FOLK[i]
		var state: int = game.favours[i]
		var text := ""
		if game.level() < f.level: continue
		if state == 0: text = "%s is hungry: bring a dish." % f.name
		elif state == 1: text = "%s wants a %s." % [f.name, Catalog.NAMES[f.wants].to_lower()]
		else: continue
		ink(text, origin + Vector2(24, y + 20 + shown * 18), 13, INK if state == 1 else MUTED)
		shown += 1
		if shown >= 3: break
	if shown == 0: ink("Level up to meet someone new.", origin + Vector2(24, y + 20), 13, MUTED)
	draw_line(origin + Vector2(345, 66), origin + Vector2(345, h - 40), LINE, 1)
	# Right: the rig, then what you own.
	var right := origin + Vector2(365, 60)
	ink("Your rig", right + Vector2(0, 24), 18, INK)
	var labels := ["Lure", "Colour", "Charm"]
	for s in 3:
		var r := Rect2(right + Vector2(s * 112, 36), Vector2(104, 92))
		box(r, Color("#e9dcbb") if s < 2 else Color("#ddd4bd"), 8)
		ink(labels[s], r.position + Vector2(8, 17), 12, MUTED)
		match s:
			0:
				lure_icon(game.lure, r.get_center() + Vector2(0, -4), 1.25, lure_tint(game.lure).lerp(Color(Catalog.COLOUR_TINT[game.colour]), .5 if game.colour > 0 else 0.0))
				draw_string(sans, r.position + Vector2(0, 84), Catalog.LURES[game.lure].replace("Grandad's ", ""), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, INK)
			1:
				draw_circle(r.get_center() + Vector2(0, -4), 15, Color(Catalog.COLOUR_TINT[game.colour]), true, -1, true)
				draw_arc(r.get_center() + Vector2(0, -4), 15, 0, TAU, 32, INK, 1, true)
				draw_string(sans, r.position + Vector2(0, 84), Catalog.COLOURS[game.colour], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, INK)
			2:
				if game.charm >= 0:
					var c := r.get_center() + Vector2(0,-4)
					if game.charm == 0: clover(c,1.)
					elif game.charm == 1:
						draw_circle(c,19,Color("#96562b"))
						draw_circle(c,17,GOLD)
						draw_arc(c,13,0,TAU,36,Color("#ba742e"),2,true)
						draw_colored_polygon(PackedVector2Array([c+Vector2(0,-11),c+Vector2(7,0),c+Vector2(0,11),c+Vector2(-7,0)]),PAPER)
					else:
						for a in [0.,PI/2]:
							var rope := PackedVector2Array()
							for j in 49:
								var t := TAU*j/48
								rope.append(c+Vector2(sin(t)*18,sin(2*t)*8).rotated(a+.45))
							draw_polyline(rope,INK,6,true)
							draw_polyline(rope,Color("#61b8ac"),3,true)
					draw_string(sans, r.position + Vector2(0, 84), Catalog.CHARMS[game.charm].replace("Four-leaf ", ""), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, INK)
				else:
					draw_arc(r.get_center() + Vector2(0, -2), 9, PI, TAU, 16, MUTED, 3, true)
					box(Rect2(r.get_center() + Vector2(-12, -2), Vector2(24, 18)), MUTED, 4)
					draw_string(sans, r.position + Vector2(0, 84), "Tap to equip" if game.charms_owned.has(true) else "Lantern Isle", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, MUTED)
		if s == 2 and game.charms_owned.has(true):
			hits.append([r,"charm"])
			ink("›",r.position+Vector2(87,49),20,INK)
	ink("Grip ×%.2f      Luck ×%.2f" % [game.grip(), game.luck()], right + Vector2(0, 152), 16, INK)
	ink(Catalog.CHARM_NOTES[game.charm] + "   ·   Tap charm to switch" if game.charm >= 0 else "Grip widens the reel's green band. Luck brings rarer fish.", right + Vector2(0, 172), 12, MUTED)
	ink("Lures", right + Vector2(0, 200), 14, INK)
	for k in Catalog.LURES.size():
		var r := Rect2(right + Vector2((k % 4) * 82, 208 + (k / 4) * 50), Vector2(76, 46))
		var owned: bool = game.lures_owned[k]
		box(r, GOLD if game.lure == k else (Color("#e9dcbb") if owned else Color("#ddd4bd")), 7)
		lure_icon(k, r.get_center() + Vector2(0, -6), .85, lure_tint(k) if owned else Color("#a9a99c"))
		draw_string(sans, r.position + Vector2(0, 42), ("Grip ×%.2f" % Catalog.GRIP[k]) if owned else ("Lure shop" if k < Catalog.SHOP_LURES else "A favour"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, INK if owned else MUTED)
		if owned: hits.append([r, "lure:%d" % k])
	ink("Colours", right + Vector2(0, 330), 14, INK)
	for k in 4:
		var r := Rect2(right + Vector2(k * 82, 338), Vector2(76, 50))
		var owned: bool = game.colours_owned[k]
		box(r, GOLD if game.colour == k else (Color("#e9dcbb") if owned else Color("#ddd4bd")), 7)
		draw_circle(r.get_center() + Vector2(0, -6), 10, Color(Catalog.COLOUR_TINT[k]) if owned else Color("#c2c0b4"), true, -1, true)
		draw_arc(r.get_center() + Vector2(0, -6), 10, 0, TAU, 24, INK, 1, true)
		draw_string(sans, r.position + Vector2(0, 45), (Catalog.COLOURS[k] + " ×%.2f" % Catalog.LUCK[k]) if owned else "Lure shop", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, INK if owned else MUTED)
		if owned: hits.append([r, "colour:%d" % k])
	button(Rect2(right + Vector2(0, 404), Vector2(320, 40)), "Fish journal  ·  %d / %d" % [caught_kinds(), Catalog.COUNT], "journal")

func draw_journal() -> void:
	var w := 860.0
	var h := 452.0
	var origin := sheet(w, h, "Fish journal")
	var back := Rect2(origin + Vector2(w - 196, 16), Vector2(94, 30))
	button(back, "Backpack", "backpack")
	for i in Catalog.COUNT:
		# Eleven rows per column leave the right-hand preview clear.
		var r := Rect2(origin + Vector2(18 + (i / 11) * 174, 62 + (i % 11) * 34.5), Vector2(171, 33))
		if selected == i: box(r, Color("#d7dec4"), 5)
		var known: bool = counts[i] > 0
		draw_texture_rect(portraits[i], Rect2(r.position + Vector2(2, 4), Vector2(50, 25)), false, Color.WHITE if known else Color(0.09, 0.24, 0.26, .45))
		ink(NAMES[i] if known else "?", r.position + Vector2(56, 15), 12, INK)
		ink(("%d caught" % counts[i]) if known else "", r.position + Vector2(56, 29), 11, MUTED)
		if game.favorites[i]: star(r.position+Vector2(12,12),true)
		hits.append([r, "fish:%d" % i])
	draw_line(origin + Vector2(541, 65), origin + Vector2(541, h - 20), LINE, 1)
	var right := origin + Vector2(557, 66)
	box(Rect2(right, Vector2(280, 150)), Color("#d8dfcc"), 9)
	draw_texture_rect(item_view.get_texture(), Rect2(right, Vector2(280, 150)), false)
	var known: bool = counts[selected] > 0
	ink(NAMES[selected] if known else "Not caught yet", right + Vector2(4, 180), 24, INK, title_font)
	ink("%s   ·   %d coins" % [Catalog.GRADES[Catalog.RANK[selected]], Catalog.PRICE[selected]], right + Vector2(4, 204), 15, INK)
	if known:
		ink("Caught %d" % counts[selected], right + Vector2(4, 230), 15, INK)
		var kg: float = game.biggest[selected]
		var by: int = game.biggest_lure[selected]
		ink("Biggest %s%s" % [Catalog.weight_text(kg), (" on the " + Catalog.LURES[by].replace("Grandad's ", "").to_lower()) if by >= 0 else ""], right + Vector2(4, 252), 15, INK)
	if known or game.favorites[selected]:
		var marked: bool = game.favorites[selected]
		var fav := Rect2(right+Vector2(0,330),Vector2(280,38))
		button(fav, "Unstar species" if marked else "Star species", "star:%d" % selected)
		star(fav.position+Vector2(24,19),marked)
	ink("Prefers  ·  " + Catalog.preferred_lure(selected), right + Vector2(4, 275), 14, INK)
	wrap_text(Catalog.HINTS[selected], right + Vector2(4, 296), 272, 13)

func split_rows(text: String, width: float, px: int) -> Array:
	var rows: Array = []
	var line := ""
	for word in text.split(" "):
		var next := word if line == "" else line + " " + word
		if line != "" and sans.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			rows.append(line)
			line = word
		else: line = next
	if line != "": rows.append(line)
	return rows

func wrap_text(text: String, at: Vector2, width: float, px: int) -> void:
	var line := ""
	var y := at.y
	for word in text.split(" "):
		var next := word if line == "" else line + " " + word
		if sans.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			ink(line, Vector2(at.x, y), px, MUTED)
			y += px + 5
			line = word
		else: line = next
	if line != "": ink(line, Vector2(at.x, y), px, MUTED)

# A click while a panel is open. Returns whether something was hit.
func click(pos: Vector2) -> bool:
	for hit in hits:
		if not (hit[0] as Rect2).has_point(pos): continue
		var what: String = hit[1]
		if what == "close": panel = ""
		elif what == "journal": panel = "journal"
		elif what == "more_fish": cooler_page = (cooler_page + 1) % cooler_pages
		elif what.begins_with("hold:"): game.show_catch(int(what.substr(5)))
		elif what.begins_with("mark:"): game.star_catch(int(what.substr(5)))
		elif what.begins_with("star:"): game.toggle_favorite(int(what.substr(5)))
		elif what == "music":
			game.music_on = not game.music_on
			game.music.stream_paused = not game.music_on
			game.save_game()
		elif what == "backpack": panel = "backpack"
		elif what.begins_with("fish:"): selected = int(what.substr(5))
		elif what.begins_with("lure:"):
			game.lure = int(what.substr(5))
			game.save_game()
		elif what == "charm":
			for step in range(1, Catalog.CHARMS.size()+2):
				var slot: int = (game.charm+1+step) % (Catalog.CHARMS.size()+1) - 1
				if slot == -1 or game.charms_owned[slot]:
					game.charm = slot
					break
			game.save_game()
		elif what.begins_with("colour:"):
			game.colour = int(what.substr(7))
			game.save_game()
		queue_redraw()
		return true
	return false
