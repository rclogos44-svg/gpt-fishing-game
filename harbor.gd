extends RefCounted

const SCALE := Vector3(2.5,1.9,2.5)
const CENTERS := [Vector2(-12,-9),Vector2(10,-13),Vector2(17,6)]
const RADII := [Vector2(7.8,4.9),Vector2(5.45,4.8),Vector2(4.9,4.1)]
const HEIGHTS := [1.55,2.85,1.25]
const ENDS := [0.0,-6.1,12.2]
const NAMES := ["Bellwater Wharf","Lantern Point","Pine Key","Brindlemouth"]
# The mainland town, built in world units: its street and jetty are in TOWN_SURFACE, in the same model units as SURFACE.
const TOWN := 3
const TOWN_DOCK := Vector3(59,1.7,-40.6)
# The water you can sail: the islands' bay and on north-east to the town quay.
const SEA := Rect2(-59,-66,160,126)
# The town jetty's stem and its T-head, where a boat can tie up anywhere along the side.
const JETTY := [Rect2(55,-64,8,19),Rect2(45,-45,28,5)]
const BOATYARD := Vector3(46,1.7,-71.6)
const BENCH := Vector3(59,1.7,-68.9)
const TACKLE := Vector3(72,1.7,-71.9)
const TOWN_SURFACE = preload("res://assets/town_walk.json")
# The outer isles and the camps (tools/isles.py): ground, obstacles and the places that do something.
const ISLES_SURFACE = preload("res://assets/isles_walk.json")
# Isles without a pier, for the chart and the sailing prompt: name, centre (model units), radius, what's there.
const ISLETS := [["Gull Rock",Vector2(-18,15.2),2.4,"Reef fish bite round the rock"],["Chapel Isle",Vector2(29.6,-5.6),3.0,"A spring runs at the landing"]]
# Where each boat lies along the jetty while it is not the one you sail, bow to the quay.
const MOORINGS := [Vector3(53.4,0,-49.5),Vector3(53.4,0,-56.5),Vector3(64.6,0,-53)]
const HOME := Vector3(-27.25,2.945,-17.55)
const MARKET := Vector3(-35.1,2.945,-16.55)
const LIMITS := Rect2(-59,-48,123,108)
const SURFACE = preload("res://assets/coast_walk.json")
const BODY_RADIUS := .29
static var cells := {}

static func index_surface() -> void:
	for face in SURFACE.data.faces+TOWN_SURFACE.data.faces+ISLES_SURFACE.data.faces:
		var tri:=PackedVector3Array()
		for v in face: tri.append(Vector3(v[0],v[1],v[2]))
		var lo:=tri[0].min(tri[1]).min(tri[2])
		var hi:=tri[0].max(tri[1]).max(tri[2])
		for x in range(floori(lo.x),floori(hi.x)+1):
			for z in range(floori(lo.z),floori(hi.z)+1):
				var key:=Vector2i(x,z)
				if not cells.has(key): cells[key]=[]
				cells[key].append(tri)

static func terrain(q: Vector2) -> float:
	if cells.is_empty(): index_surface()
	var height:=-100.0
	for tri in cells.get(Vector2i(floori(q.x),floori(q.y)),[]):
		var a:=Vector2(tri[0].x,tri[0].z)
		var u:=Vector2(tri[1].x,tri[1].z)-a
		var v:=Vector2(tri[2].x,tri[2].z)-a
		var area:=u.cross(v)
		if absf(area)<.000001: continue
		var t:=(q-a).cross(v)/area
		var w:=u.cross(q-a)/area
		if minf(t,w)>=-.0001 and t+w<=1.0001:
			height=maxf(height,tri[0].y+t*(tri[1].y-tri[0].y)+w*(tri[2].y-tri[0].y))
	return height*SCALE.y

static func blocked(q: Vector2, feet_height := 0.0) -> bool:
	var r:=BODY_RADIUS/SCALE.x
	for ob in SURFACE.data.obstacles+TOWN_SURFACE.data.obstacles+ISLES_SURFACE.data.obstacles:
		if ob[5]*SCALE.y<feet_height+.06: continue
		var delta:=(q-Vector2(ob[0],ob[1])).abs()
		if ob[4]:
			if delta.length()<ob[2]+r: return true
		else:
			var edge:=(delta-Vector2(ob[2],ob[3])).max(Vector2.ZERO)
			if edge.length_squared()<r*r: return true
	return false

static func coordinates(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)/SCALE.x

static func dock(i: int) -> Vector3:
	if i==TOWN: return TOWN_DOCK
	return Vector3(CENTERS[i].x*SCALE.x,.64*SCALE.y,ENDS[i]*SCALE.z)

static func berth(i: int) -> Vector3:
	if i==TOWN: return Vector3(TOWN_DOCK.x,0,TOWN_DOCK.z+2.6)
	return dock(i)+Vector3(0,-.64*SCALE.y,1.9)

static func water(p: Vector3, clearance := 0.0) -> bool:
	var q := coordinates(p)
	if not SEA.has_point(Vector2(p.x,p.z)): return false
	# The rocky shoulders at each end of the town quay.
	if p.z<-58 and (p.x<36 or p.x>96): return false
	if terrain(q)>=.025: return false
	for i in CENTERS.size():
		var center:Vector2=CENTERS[i]
		var pier:=Rect2(center.x-.64,center.y+RADII[i].y*.47,1.28,ENDS[i]-(center.y+RADII[i].y*.47)+.10)
		if pier.grow(clearance/SCALE.x).has_point(q): return false
	if clearance>0:
		for j in 8:
			if terrain(q+Vector2.from_angle(TAU*j/8)*clearance/SCALE.x)>=.025: return false
	return true

static func ground(p: Vector3, i: int) -> float:
	var q := coordinates(p)
	if i==TOWN:
		var street:=terrain(q)
		if street<.055 or blocked(q,street): return -1
		return street
	var center: Vector2 = CENTERS[i]
	var radii: Vector2 = RADII[i]
	var beach:=terrain(q)
	if absf(q.x-center.x)<.64 and q.y>=center.y+radii.y*.45 and q.y<=ENDS[i]+.06:
		var grade := clampf((center.y+radii.y*1.30-q.y)/(radii.y*.43),0,1)
		var crown:=clampf((q.y-center.y-radii.y*.48)/(radii.y*.34),0,1)
		beach=maxf(beach,lerpf(.64,HEIGHTS[i]+.12*crown,grade)*SCALE.y)
	if blocked(q,beach): return -1
	return beach if beach>=.055 else -1

# Where you step onto the town jetty from a boat lying alongside it, or null when the boat is too far off.
static func town_landing(p: Vector3) -> Variant:
	var at:=Vector2(p.x,p.z)
	var best:=Vector2.INF
	for rect in JETTY:
		var edge:Vector2=at.clamp(rect.position,rect.end)
		if at.distance_to(edge)<at.distance_to(best): best=edge
	if at.distance_to(best)>3.6: return null
	# A step in from the edge, clear of bollards and lamps.
	for shift in [0.0,.6,-.6,1.2,-1.2,1.8,-1.8]:
		for rect in JETTY:
			var inner:Rect2=rect.grow(-.75)
			var side: Vector2 = Vector2(best.y-at.y,at.x-best.x).normalized()*float(shift) if at.distance_to(best)>.01 else Vector2(float(shift),0)
			var q:Vector2=(best+side).clamp(inner.position,inner.end)
			if q.distance_to(best)>1.6: continue
			var y:=ground(Vector3(q.x,0,q.y),TOWN)
			if y>=0: return Vector3(q.x,y,q.y)
	return null

# Which pierless isle the boat is close to (within about 16 m), or -1.
static func islet_near(p: Vector3) -> int:
	for i in ISLETS.size():
		var c: Vector2 = ISLETS[i][1]*SCALE.x
		if Vector2(p.x,p.z).distance_to(c)<16.0: return i
	return -1

static func nearest_dock(p: Vector3) -> int:
	var nearest := 0
	for i in NAMES.size():
		if p.distance_squared_to(berth(i))<p.distance_squared_to(berth(nearest)): nearest=i
	return nearest
