extends RefCounted

const SCALE := Vector3(2.5,1.9,2.5)
const CENTERS := [Vector2(-12,-9),Vector2(10,-13),Vector2(17,6)]
const RADII := [Vector2(7.8,4.9),Vector2(5.45,4.8),Vector2(4.9,4.1)]
const HEIGHTS := [1.55,2.85,1.25]
const ENDS := [0.0,-6.1,12.2]
const NAMES := ["Bellwater Wharf","Lantern Point","Pine Key"]
const HOME := Vector3(-27.25,2.945,-17.55)
const MARKET := Vector3(-35.1,2.945,-16.55)
const LIMITS := Rect2(-59,-48,123,108)
const BUILDINGS := [Rect2(-15.22,-9.81,2.44,2.0),Rect2(-11.95,-9.3,2.10,1.79),Rect2(-9.2,-9.76,1.8,1.51),Rect2(9,-13.7,2,2),Rect2(7.7,-13.53,1.5,1.3),Rect2(-15.03,-7.47,2.02,.46)]

static func coordinates(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)/SCALE.x

static func dock(i: int) -> Vector3:
	return Vector3(CENTERS[i].x*SCALE.x,.64*SCALE.y,ENDS[i]*SCALE.z)

static func berth(i: int) -> Vector3:
	return dock(i)+Vector3(0,-.64*SCALE.y,1.9)

static func water(p: Vector3, clearance := 0.0) -> bool:
	var q := coordinates(p)
	for i in CENTERS.size():
		if ((q-Vector2(CENTERS[i]))/(Vector2(RADII[i])*1.07+Vector2.ONE*clearance/SCALE.x)).length()<1:
			return false
		var dx := absf(q.x-CENTERS[i].x)
		if dx<.70+clearance/SCALE.x and q.y>CENTERS[i].y and q.y<ENDS[i]+clearance/SCALE.z:
			return false
	return LIMITS.has_point(Vector2(p.x,p.z))

static func ground(p: Vector3, i: int) -> float:
	var q := coordinates(p)
	var center: Vector2 = CENTERS[i]
	var radii: Vector2 = RADII[i]
	if absf(q.x-center.x)<.62 and q.y>=center.y+radii.y*.45 and q.y<=ENDS[i]+.06:
		var grade := clampf((center.y+radii.y*1.30-q.y)/(radii.y*.43),0,1)
		var crown:=clampf((q.y-center.y-radii.y*.48)/(radii.y*.34),0,1)
		return lerpf(.64,HEIGHTS[i]+.12*crown,grade)*SCALE.y
	if ((q-center)/radii).length()>.70: return -1
	for building in BUILDINGS:
		if building.has_point(q): return -1
	return HEIGHTS[i]*SCALE.y

static func nearest_dock(p: Vector3) -> int:
	var nearest := 0
	for i in CENTERS.size():
		if p.distance_squared_to(berth(i))<p.distance_squared_to(berth(nearest)): nearest=i
	return nearest
