extends RefCounted
# The home island's ground, decks and blockers (built by tools/home_island.py), for walking, sailing and casting.
# Heights come from the same grid of triangles as the island model, so feet and boats agree with what you see.

const DATA = preload("res://assets/home_island_map.json")
const LIGHT := Vector3(84, 0, 65)
const LIGHT_BOARD := LIGHT + Vector3(0, 1.27, 11.6)
const LIGHT_BERTH := LIGHT + Vector3(2.85, 0, 11.6)
const KEEPER := LIGHT + Vector3(1.45, 1.25, 2.55)
const BODY_RADIUS := .29
# Steeper than this (rise over run) and the ground is a cliff: you can't walk up or down it.
const MAX_SLOPE := 1.15

static var cell := 1.5
static var x0 := 0.0
static var z0 := 0.0
static var nx := 0
static var nz := 0
static var heights := PackedFloat32Array()
static var decks: Array = []
static var ramps: Array = []
static var blockers: Array = []
static var block_cells := {}
static var spots: Dictionary = {}
static var doors: Dictionary = {}
static var creek: PackedVector2Array = PackedVector2Array()
static var bridges: Array = []
static var lamps: Array = []
static var cave: Dictionary = {}
# The pond: [x, z, radius, water level].
static var pond: Array = []
# Painted words on the signs: [text, x, y, z, facing, font px, colour].
static var signs: Array = []
static var coast := PackedFloat32Array()
static var center := Vector2.ZERO
static var loaded := false

static func load_map() -> void:
	if loaded: return
	loaded = true
	var d: Dictionary = DATA.data
	cell = d.cell
	x0 = d.x0
	z0 = d.z0
	nx = int(d.nx)
	nz = int(d.nz)
	heights.resize(nx * nz)
	var raw: Array = d.h
	for i in raw.size(): heights[i] = float(raw[i]) * .01
	decks = d.decks
	ramps = d.ramps
	blockers = d.blockers
	spots = d.spots
	doors = d.doors
	lamps = d.lamps
	cave = d.cave
	for p in d.creek: creek.append(Vector2(p[0], p[1]))
	bridges = d.bridges
	pond = d.pond
	signs = d.get("signs", [])
	for r in d.coast: coast.append(float(r))
	center = Vector2(d.center[0], d.center[1])
	decks.append([LIGHT.x-1.08,LIGHT.z+6,LIGHT.x+1.08,LIGHT.z+12.95,1.27])
	blockers.append([LIGHT.x-1,LIGHT.z-1.6,2.52,2.52,true,15])
	blockers.append([LIGHT.x-1,LIGHT.z+1.05,.83,.67,false,2])
	blockers.append([KEEPER.x,KEEPER.z,.36,.36,true,3])
	for tree in [Vector2(-5,1),Vector2(-4,-3.7),Vector2(4.9,-2.7),Vector2(5.6,-.9),Vector2(2,-5.3)]:
		blockers.append([LIGHT.x+tree.x,LIGHT.z+tree.y,.36,.36,true,5])
	# Blockers in a coarse grid so each step checks only the few nearby.
	for k in blockers.size():
		var b: Array = blockers[k]
		var r: float = maxf(b[2], b[3]) + 1.0
		for gx in range(floori((b[0] - r) / 4.0), floori((b[0] + r) / 4.0) + 1):
			for gz in range(floori((b[1] - r) / 4.0), floori((b[1] + r) / 4.0) + 1):
				var key := Vector2i(gx, gz)
				if not block_cells.has(key): block_cells[key] = []
				block_cells[key].append(k)

static func spot(name: String) -> Vector3:
	load_map()
	var p: Array = spots.get(name, [0, 0, 0])
	return Vector3(p[0], p[1], p[2])

# The bare ground's height (the island model's triangles), or the sea bed under water.
static func terrain(x: float, z: float) -> float:
	load_map()
	var radius := Vector2(x - LIGHT.x, z - LIGHT.z).length()
	if radius < 14.: return 1.25 - maxf(0.,radius-7.45)*1.38
	var fi := (x - x0) / cell
	var fj := (z - z0) / cell
	var i := clampi(floori(fi), 0, nx - 2)
	var j := clampi(floori(fj), 0, nz - 2)
	var u := fi - i
	var v := fj - j
	var h00 := heights[j * nx + i]
	var h10 := heights[j * nx + i + 1]
	var h01 := heights[(j + 1) * nx + i]
	var h11 := heights[(j + 1) * nx + i + 1]
	if u >= v: return h00 + (h10 - h00) * u + (h11 - h10) * v
	return h00 + (h11 - h01) * u + (h01 - h00) * v

static func deck_at(x: float, z: float) -> float:
	var best := -100.0
	for d in decks:
		if x >= d[0] and x <= d[2] and z >= d[1] and z <= d[3]: best = maxf(best, d[4])
	for r in ramps:
		if x >= r[0] and x <= r[2] and z >= r[1] and z <= r[3]:
			best = maxf(best, lerpf(r[4], r[5], (z - r[1]) / (r[3] - r[1])))
	return best

static func in_cave(x: float, z: float, grow := 0.0, ledge := 0.0) -> bool:
	if cave.is_empty(): return false
	var at := Vector2(cave.at[0], cave.at[1])
	var out := Vector2(cave.out[0], cave.out[1])
	var along := Vector2(-out.y, out.x)
	var rel := Vector2(x, z) - at
	var u := rel.dot(along)
	var v := -rel.dot(out)
	# Overlap the throat and the lagoon so a hull can clear the bend.
	var passage := absf(u) < float(cave.half) + grow and v > float(cave.entry)-.8 and v < float(cave.center)
	return passage or Vector2(u, v-float(cave.center)).length() < float(cave.radius)+grow-ledge

# How far a point is from the creek's middle line.
static func creek_distance(x: float, z: float) -> float:
	var best := INF
	var p := Vector2(x, z)
	for k in creek.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, creek[k], creek[k + 1])))
	return best

# A footbridge deck: [x, deck height at the banks, z, crossing direction x, z]. The deck arches over the water
# between the banks (3 m each way from the middle) and slopes down to the ground over the next 1.2 m.
static func bridge_local(x: float, z: float, b: Array) -> Vector2:
	var rel := Vector2(x - float(b[0]), z - float(b[2]))
	var across := Vector2(float(b[3]), float(b[4]))
	return Vector2(rel.dot(across), rel.dot(Vector2(-across.y, across.x)))

static func on_bridge(x: float, z: float) -> bool:
	for b in bridges:
		var q := bridge_local(x, z, b)
		if absf(q.x) < 4.2 and absf(q.y) < .75: return true
	return false

static func blocked(x: float, z: float, feet := 0.0) -> bool:
	load_map()
	var key := Vector2i(floori(x / 4.0), floori(z / 4.0))
	for k in block_cells.get(key, []):
		var b: Array = blockers[k]
		if b[5] < feet + .06: continue
		var delta := Vector2(absf(x - b[0]), absf(z - b[1]))
		if b[4]:
			if delta.length() < float(b[2]) + BODY_RADIUS * .5: return true
		else:
			var edge := (delta - Vector2(b[2], b[3])).max(Vector2.ZERO)
			if edge.length_squared() < BODY_RADIUS * BODY_RADIUS: return true
	return false

# Where your feet go at (x, z), or -1 where you can't stand: in the sea, in the creek, against a wall or a tree,
# or on a cliff face.
static func ground(x: float, z: float) -> float:
	var deck := deck_at(x, z)
	if Vector2(x-LIGHT.x,z-LIGHT.z).length() < 10 and deck < 0:
		if Vector2(x-LIGHT.x,z-LIGHT.z).length() > 7.24 or blocked(x,z,1.25): return -1
		return 1.25
	var h := terrain(x, z)
	if deck > h - .05 and deck > -50:
		if blocked(x, z, deck): return -1
		return deck if deck > .05 else -1.0
	if h < .06: return -1
	if h < 8.8 and in_cave(x, z, 1.0): return -1
	if creek_distance(x, z) < 1.75 and not on_bridge(x, z): return -1
	if in_pond(x, z, .9): return -1
	# Too steep to stand on.
	var dx := terrain(x + .35, z) - terrain(x - .35, z)
	var dz := terrain(x, z + .35) - terrain(x, z - .35)
	if Vector2(dx, dz).length() / .7 > MAX_SLOPE: return -1
	if blocked(x, z, h): return -1
	if on_bridge(x, z):
		return bridge_height(x, z)
	return h

static func bridge_height(x: float, z: float) -> float:
	for b in bridges:
		var q := bridge_local(x, z, b)
		if absf(q.x) < 4.2 and absf(q.y) < .75:
			var t := absf(q.x) / 3.0
			if t <= 1.0: return float(b[1]) + .25 * (1 - t * t)
			return maxf(terrain(x, z), lerpf(float(b[1]), terrain(x, z) + .06, minf(1.0, (t - 1.0) / .4)))
	return terrain(x, z)

static func in_pond(x: float, z: float, grow := 0.0) -> bool:
	return Vector2(x - float(pond[0]), z - float(pond[1])).length() < float(pond[2]) + grow

# The height of the water you'd see at (x, z): the sea, the pond, or the creek's bed; else the ground.
static func surface(x: float, z: float) -> float:
	if in_pond(x, z, .3): return float(pond[3])
	var h := terrain(x, z)
	if h < 0.0 or in_cave(x, z): return 0.0
	if creek_distance(x, z) < 1.3: return h + .3
	return h

# Open sea a boat can float in, with this much room round it.
static func water(x: float, z: float, clearance := 0.0) -> bool:
	if absf(x) > 118 or absf(z) > 96: return false
	if deck_at(x, z) > -50 and terrain(x, z) > -3.0:
		return false
	for d in decks:
		if x > d[0] - clearance and x < d[2] + clearance and z > d[1] - clearance and z < d[3] + clearance: return false
	# Allow a boat-width of steering room in the arch. The stone shelves
	# extend farther into the pool than the straight sides of the passage.
	if in_cave(x, z, -maxf(1.2,clearance+.15), 1.65): return true
	if in_cave(x, z, 1.): return false
	if terrain(x, z) > -.45: return false
	if clearance > 0:
		for k in 8:
			var a := TAU * k / 8.0
			if terrain(x + cos(a) * clearance, z + sin(a) * clearance) > -.3 and not in_cave(x + cos(a) * clearance, z + sin(a) * clearance, -.4): return false
	return true

# Water a float can land in: the sea, the creek or the pond.
static func castable(x: float, z: float) -> bool:
	if deck_at(x, z) > -50: return false
	if in_cave(x, z, -.4, 1.2): return true
	if terrain(x, z) < -.1: return true
	if in_pond(x, z, .3): return true
	return creek_distance(x, z) < 1.3

# Bearing-based inland distance (positive on land), from the coastline the model was built round.
static func inland(x: float, z: float) -> float:
	load_map()
	var rel := Vector2(x, z) - center
	var deg := fposmod(rad_to_deg(atan2(rel.y, rel.x)), 360.0)
	var k := deg / 2.0
	var i := floori(k) % coast.size()
	var r := lerpf(coast[i], coast[(i + 1) % coast.size()], k - floor(k))
	return r - rel.length()

static func bearing(x: float, z: float) -> float:
	load_map()
	var rel := Vector2(x, z) - center
	return fposmod(rad_to_deg(atan2(rel.y, rel.x)), 360.0)

# Which kind of water a cast lands in, for which fish come: harbour, beach, rocks, cliffs, cave, creek or deep.
static func waters(p: Vector3) -> String:
	if in_cave(p.x, p.z, 1.5): return "cave"
	if in_pond(p.x, p.z, 1.0): return "pond"
	if terrain(p.x, p.z) > -.1 and creek_distance(p.x, p.z) < 2.0: return "creek"
	var off := -inland(p.x, p.z)
	if off > 34: return "deep"
	var b := bearing(p.x, p.z)
	if b > 52 and b < 128: return "harbour"
	if b >= 128 and b < 232: return "beach"
	if b >= 232 and b < 308: return "cliffs"
	return "rocks"

static func waters_name(kind: String) -> String:
	return {"harbour": "The harbour", "beach": "Off the beach", "rocks": "The rocky point", "cliffs": "Under the cliffs", "cave": "The sea cave", "creek": "The creek", "pond": "The pond", "deep": "Open water"}.get(kind, "")
