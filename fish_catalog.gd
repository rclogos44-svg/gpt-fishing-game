extends RefCounted

const KEYS = ["sprat","wrasse","bass","mackerel","bream","grouper","moonfin","sunscale","ray","conger","catshark","gurnard","dory","cod","monkfish","sea_snake","octopus","blue_shark","hammerhead","sunfish","tuna","giant_squid"]
const NAMES = ["Silver sprat","Copper wrasse","Lantern bass","Blue mackerel","Coral bream","Reef grouper","Velvet moonfin","Gilded sunscale","Thornback ray","Conger eel","Spotted catshark","Red gurnard","John dory","Harbour cod","Monkfish","Banded sea snake","Common octopus","Blue shark","Hammerhead shark","Ocean sunfish","Giant bluefin tuna","Giant squid"]
const GRADES = ["Common","Uncommon","Rare","Legendary","Giant"]
const RANK = [0,1,2,0,1,2,2,3, 1,1,1,0,2,0,2,2,2,3,3,3, 4,4]
const PRICE = [5,12,30,7,16,38,46,95, 34,28,22,14,40,18,52,60,48,120,210,160, 420,650]
# How hard each one fights, 0 to 1: bigger and rarer fish leave a narrower bar to keep on them.
# The giants go past 1: their bar is a sliver, and only a strong rod widens it enough.
const FIGHT = [0.0,.2,.45,.1,.25,.6,.55,.8, .45,.5,.4,.15,.5,.3,.65,.7,.6,.85,1.0,.9, 1.3,1.38]
# Built standing on edge so it lies flat on its side like the rest; it swims turned flat.
const FLAT = [8]
const MODELS = [preload("res://assets/sprat.glb"),preload("res://assets/wrasse.glb"),preload("res://assets/bass.glb"),preload("res://assets/mackerel.glb"),preload("res://assets/bream.glb"),preload("res://assets/grouper.glb"),preload("res://assets/moonfin.glb"),preload("res://assets/sunscale.glb"),
	preload("res://assets/ray.glb"),preload("res://assets/conger.glb"),preload("res://assets/catshark.glb"),preload("res://assets/gurnard.glb"),preload("res://assets/dory.glb"),preload("res://assets/cod.glb"),preload("res://assets/monkfish.glb"),preload("res://assets/sea_snake.glb"),preload("res://assets/octopus.glb"),preload("res://assets/blue_shark.glb"),preload("res://assets/hammerhead.glb"),preload("res://assets/sunfish.glb"),
	preload("res://assets/tuna.glb"),preload("res://assets/giant_squid.glb")]
const COUNT := 22
# Hotbar items after the fish.
const BREAD := COUNT
const WATER := COUNT+1
const ROD := COUNT+2
const COOLER := COUNT+3
# Scaled fish sell for more, and a filleted one more again (all its portions together).
const SCALED_PRICE := 1.35
const FILLET_PRICE := 1.9
# Fish with scales to take off; the rest (skin, rubbery or shark hide) go straight to the knife.
const SCALY = [0,1,2,3,4,5,6,7,11,12,13]

# Three baits, bought once and kept: each raises the odds of the rarer fish. Grades are multiplied by luck^grade.
const BAITS = ["Ragworm","Squid strip","Glow spinner"]
const BAIT_PRICE = [40,150,400]
const BAIT_LUCK = [1.35,1.75,2.3]
const COOLERS = ["Pine cooler","Tin-lined cooler","Ice chest"]
const COOLER_PRICE = [0,90,260]
const COOLER_ROOM = [12,24,40]
const BOATS = ["Marigold","Puffin","Kittiwake"]
const BOAT_PRICE = [0,320,850]
const BOAT_SPEED = [1.0,1.3,1.65]
# Rods, bought in order: each widens the reel bar, and only the strongest hold the giants.
const RODS = ["Grandad's rod","Greenheart rod","Split-cane rod","Brass deep-sea rod"]
const ROD_KEYS = ["rod","rod_greenheart","rod_splitcane","rod_brass"]
const ROD_PRICE = [0,200,900,2500]
const ROD_WIDTH = [1.0,1.15,1.3,1.5]
# The blank's colour, as the rod is drawn in your hands.
const ROD_COLOR = ["69432c","3d5a3c","c99a52","b8892f"]
# The giants (20, 21) bite any rod: on a light one their bar is a sliver, and each better rod widens it.

static func roll(at: Vector3, night: bool, school: int, bait := -1) -> int:
	var weights := PackedFloat32Array([26,12,5,25,11,4,2,1, 4,3,5,10,2.5,9,2,1.5,2,.8,.35,.5, 0,0])
	if night:
		weights[6] *= 4
		weights[2] *= 2
		weights[9] *= 2.5
		weights[16] *= 2
	var out := Vector2(at.x,at.z).length()
	# Open water away from the islands holds the big fish.
	if out>31:
		weights[5] *= 2
		weights[7] *= 2.5
		for i in [17,18,19]: weights[i] *= 2.5
		weights[15] *= 1.5
		# The giants live only far out: the tuna by day, the squid rising from the deep at night.
		weights[20] = .15 if night else .6
		weights[21] = .5 if night else 0.0
	else:
		for i in [17,18,19]: weights[i] *= .3
	# The rocky mainland shore by the town.
	if at.z<-40:
		weights[11] *= 2
		weights[13] *= 2
		weights[9] *= 1.5
	# The outer isles: the reef round Gull Rock holds reef fish; the weed beds by Chapel Isle hold dory and gurnard;
	# at night the lighthouse beam over Lantern Point draws the night fish in.
	var spot := Vector2(at.x,at.z)
	if spot.distance_to(Vector2(-45,38))<16:
		weights[5] *= 3
		weights[1] *= 2
		weights[4] *= 2
		weights[16] *= 2.5
		weights[6] *= 1.5
	if spot.distance_to(Vector2(74,-14))<16:
		weights[12] *= 2.5
		weights[11] *= 1.8
	if night and spot.distance_to(Vector2(25,-31.75))<18:
		weights[9] *= 2
		weights[2] *= 2
		weights[6] *= 1.5
	if school>=0: weights[school] *= 3
	if bait>=0:
		for i in weights.size(): weights[i] *= pow(BAIT_LUCK[bait],mini(RANK[i],3))
	var total := 0.0
	for value in weights: total+=value
	var needle := randf()*total
	for i in weights.size():
		needle-=weights[i]
		if needle<=0: return i
	return weights.size()-1
