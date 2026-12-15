extends RefCounted
# Every fish in the waters round the home island: names, models, how rare, what they sell for, how they fight, how big
# they grow, where they live and which lures bring them. Also the lures and colours for the rig.

const KEYS = ["sprat","wrasse","bass","mackerel","bream","grouper","moonfin","sunscale","ray","conger","catshark","gurnard","dory","cod","monkfish","sea_snake","octopus","blue_shark","hammerhead","sunfish","tuna","giant_squid","minnow","perch","brown_trout","rainbow_trout","carp","golden_orfe","pike", "opal_goby","glow_hatchet","ember_moray","crown_bass"]
const NAMES = ["Silver sprat","Copper wrasse","Lantern bass","Blue mackerel","Coral bream","Reef grouper","Velvet moonfin","Gilded sunscale","Thornback ray","Conger eel","Spotted catshark","Red gurnard","John dory","Harbour cod","Monkfish","Banded sea snake","Common octopus","Blue shark","Hammerhead shark","Ocean sunfish","Giant bluefin tuna","Giant squid","Stone minnow","Striped perch","Brown trout","Rainbow trout","Common carp","Golden orfe","Northern pike", "Opal goby","Glow hatchet","Ember moray","Crown bass"]
const GRADES = ["Common","Uncommon","Rare","Legendary","Giant"]
const RANK = [0,1,2,0,1,2,2,3, 1,1,1,0,2,0,2,2,2,3,3,3, 4,4, 0,0,1,2,1,2,3, 1,2,2,3]
const PRICE = [5,12,30,7,16,38,46,95, 34,28,22,14,40,18,52,60,48,120,210,160, 420,650, 4,9,20,34,26,40,90, 21,42,53,135]
# How hard each one fights, 0 to 1 and past it for the giants: the harder the fight, the narrower the reel bar.
const FIGHT = [0.0,.2,.45,.1,.25,.6,.55,.8, .45,.5,.4,.15,.5,.3,.65,.7,.6,.85,1.0,.9, 1.3,1.38, 0.0,.15,.35,.45,.5,.35,.75, .26,.5,.68,.94]
# How big each one is shown (the model's scale): the starter fish stay small, the big ones are big.
const SIZE = [.5,.62,.78,.6,.66,1.05,.85,.9, .95,1.15,.9,.66,.8,.95,1.15,1.0,.95,1.75,2.0,1.8, 2.3,2.5, .45,.6,.75,.78,1.0,.75,1.3, .58,.74,1.,1.18]
# A usual one's weight in kilograms; each catch is a little bigger or smaller.
const KG = [.1,.8,3.0,.6,1.2,9.0,4.0,6.0, 5.0,12.0,2.5,1.0,2.0,6.0,14.0,1.5,4.0,60.0,150.0,400.0, 300.0,250.0, .05,.5,1.5,2.0,6.0,1.5,8.0, .4,1.3,5.7,9.6]
const COUNT := 33
const CAVE_FISH := [29,30,31,32]
# Built standing on edge so it lies flat on its side like the rest; it swims turned flat.
const FLAT = [8]
const MODELS = [preload("res://assets/sprat.glb"),preload("res://assets/wrasse.glb"),preload("res://assets/bass.glb"),preload("res://assets/mackerel.glb"),preload("res://assets/bream.glb"),preload("res://assets/grouper.glb"),preload("res://assets/moonfin.glb"),preload("res://assets/sunscale.glb"),
	preload("res://assets/ray.glb"),preload("res://assets/conger.glb"),preload("res://assets/catshark.glb"),preload("res://assets/gurnard.glb"),preload("res://assets/dory.glb"),preload("res://assets/cod.glb"),preload("res://assets/monkfish.glb"),preload("res://assets/sea_snake.glb"),preload("res://assets/octopus.glb"),preload("res://assets/blue_shark.glb"),preload("res://assets/hammerhead.glb"),preload("res://assets/sunfish.glb"),
	preload("res://assets/tuna.glb"),preload("res://assets/giant_squid.glb"),
	preload("res://assets/minnow.glb"),preload("res://assets/perch.glb"),preload("res://assets/brown_trout.glb"),preload("res://assets/rainbow_trout.glb"),preload("res://assets/carp.glb"),preload("res://assets/golden_orfe.glb"),preload("res://assets/pike.glb"), preload("res://assets/opal_goby.glb"), preload("res://assets/glow_hatchet.glb"), preload("res://assets/ember_moray.glb"), preload("res://assets/crown_bass.glb")]
# Scaled fish sell for more, and a filleted one more again (all its portions together).
const SCALED_PRICE := 1.35
const FILLET_PRICE := 1.9
# Fish with scales to take off; the rest (skin, rubbery or shark hide) go straight to the knife.
const SCALY = [0,1,2,3,4,5,6,7,11,12,13,22,23,24,25,26,27,28, 29,30,32]
const COOLER_ROOM := 16

# Where each fish lives: how often it bites in each kind of water (missing means hardly ever).
const WATERS = [
	{"harbour":1.5,"beach":1.0,"rocks":.6,"deep":.5},
	{"rocks":2.0,"cliffs":1.2,"harbour":.4},
	{"harbour":1.0,"rocks":1.0,"beach":1.2},
	{"harbour":1.2,"beach":1.0,"deep":1.0,"cliffs":.8},
	{"rocks":1.2,"beach":.8,"harbour":.6},
	{"rocks":1.0,"cliffs":1.0,"cave":.8},
	{"cave":1.6,"deep":.5,"cliffs":.4},
	{"rocks":.5,"deep":.5,"cave":.5},
	{"beach":2.0,"harbour":.6},
	{"cave":2.0,"cliffs":1.0,"harbour":.5},
	{"beach":.8,"deep":1.0,"cliffs":.6},
	{"beach":1.0,"rocks":1.0,"harbour":.7},
	{"harbour":.8,"rocks":.8},
	{"harbour":1.5,"cliffs":1.0,"deep":.6},
	{"deep":1.0,"cave":.6,"beach":.3},
	{"rocks":.6,"cave":.6,"deep":.4},
	{"rocks":1.6,"cave":.8,"harbour":.4},
	{"deep":1.0},
	{"deep":.55},
	{"deep":.6},
	{"deep":.3},
	{"deep":.3},
	# Fresh water: the creek and the pond. The last three live only in the pond.
	{"creek":2.0,"pond":1.5},
	{"creek":.8,"pond":1.6},
	{"creek":1.5,"pond":.6},
	{"creek":1.0,"pond":.8},
	{"pond":1.5},
	{"pond":1.2}, # Golden orfe
	{"pond":1.0},
	{"cave":1.35},{"cave":1.2},{"cave":1.1},{"cave":1.0},
]
const FRESH = ["creek", "pond"]
# How common each one is, before where you fish and what's on the line.
const BASE = [26,12,5,25,11,4,2,1, 4,3,5,10,2.5,9,2,1.65,2,.8,.35,.5, .4,.4, 24,14,7,3,6,2.5,1.2, 7,3.5,2.4,.68]
const HINTS = [
	"Swims in shoals in the harbour. Likes anything shiny.",
	"Hides among the rocks on the point. Try a fly or a soft crab.",
	"Feeds off the beach and round the harbour, most at night.",
	"Common all round the island. A spinner or a fly does it.",
	"Grazes round the rocks. Likes a soft crab.",
	"Lurks deep by the rocks and cliffs. A heavy jig reaches it.",
	"Glows in the dark of the sea cave at night.",
	"A golden fish few have seen. Luck and a rocky shore.",
	"Lies flat on the sand off the beach. A soft crab tempts it.",
	"Lives in the sea cave. Comes out at night for a jig.",
	"Prowls the sandy bottom and the deep. Try a jig.",
	"Walks the sea bed off the beach and the point.",
	"Stalks small fish in the harbour and by the rocks.",
	"A harbour fish that likes the cliffs too. Jig or crab.",
	"Waits on the bottom far out. Only a jig gets down to it.",
	"Slips between the rocks and into the cave. Rare.",
	"Hunts in the rock pools and the cave, most at night.",
	"Out in open water, well away from the shore.",
	"Far out in the deep. Very rare, and very strong.",
	"Basks in open water far from land.",
	"A giant of the open sea, by day.",
	"Rises from the deep only at night.",
	"Darts in little shoals in the creek and the pond.",
	"Lurks by the reeds. Stripes down its sides, red fins.",
	"Holds in the creek's quick water. A fly fools it.",
	"A bright stripe in the creek, and now and then the pond.",
	"Only in the pond. Grubs on the bottom: try a soft crab.",
	"A gold flash in the pond. Rare, and fond of a fly.",
	"The pond's big hunter. A heavy jig, and luck.",
	"Nests beneath the cave arch. Try a soft crab.",
	"Follows the cave lights. Try a glimmer fly.",
	"Hides in the sea cave. Use a copper or lead jig.",
	"King of the cave pool. Try the brass diver.",
]

# The lures: the first is Grandad's, the next three are sold at the lure shop, and the last four are never sold:
# islanders give them for favours, once you're a high enough level. Each lure's type brings its own fish
# (LIKES, by fish: missing means it hardly works), and its Grip widens the reel bar.
const LURES = ["Grandad's spinner","Feather fly","Soft crab","Lead jig","Pearl spoon","Glimmer fly","Copper jig","Brass diver"]
const LURE_KEYS = ["lure_spinner","lure_fly","lure_crab","lure_jig","lure_pearl","lure_glimmer","lure_copper","lure_brass"]
# -1: not sold, only given for a favour.
const LURE_PRICE = [0,30,80,160,-1,-1,-1,-1]
const SHOP_LURES := 4
const GRIP = [1.0,1.05,1.1,1.15,1.22,1.28,1.34,1.42]
const LURE_NOTES = ["Brings sprat, mackerel and bass; minnow and perch in fresh water.","Brings mackerel, bream, wrasse and gurnard; trout and orfe in fresh water.","Brings wrasse, bream, rays, gurnard and octopus; carp in the pond.","Sinks deep: conger, grouper, cod, catshark, monkfish, sharks; pike in the pond.",
	"Flashes pearl: bream, wrasse, john dory, sunscale; golden orfe in the pond.","Shimmers in the dark: lantern bass, moonfin, gurnard; rainbow trout.","Heavy and bright: conger, grouper, monkfish, sea snake; pike.","Dives deepest: sharks, sunfish, tuna, giant squid, moonfin."]
const LIKES = [
	{0:2.0,3:2.0,2:1.6,13:.6,12:.6,7:.8, 22:1.8,23:1.6,24:1.0,25:1.0,28:.6, 29:1.3},
	{3:1.8,0:1.2,4:1.6,1:1.6,11:1.4,2:.8,6:.8, 22:1.4,24:2.0,25:2.0,27:1.8, 30:1.2,29:2.4},
	{1:1.6,4:1.6,8:2.0,11:1.6,16:2.0,12:1.2,13:1.0,15:1.0,7:1.0, 23:1.2,26:2.0,22:.6, 29:2.8,30:1.3},
	{9:2.0,5:2.0,13:1.6,10:1.8,14:2.0,15:1.2,17:2.0,18:2.0,19:1.6,20:2.0,21:2.0,6:1.2, 28:2.0,23:1.0,26:.8, 31:2.2,32:1.4},
	{4:2.2,1:2.0,12:2.4,7:2.0,3:1.0,2:1.2, 27:2.6,25:1.4,23:1.2, 30:1.6},
	{2:2.6,6:2.6,11:2.0,7:1.6,3:1.2, 25:2.6,24:1.6,27:1.4, 30:2.8},
	{9:2.6,5:2.6,14:2.6,15:2.2,10:2.0,13:1.6,16:1.6, 28:2.6,26:1.2, 31:2.7,32:1.8},
	{17:2.6,18:2.4,19:2.4,20:2.6,21:2.6,6:2.0,14:1.4, 28:1.6, 31:1.5,32:2.6},
]
# Permanent rewards from Pip and the lighthouse keeper. Equip one at a time.
const CHARMS = ["Four-leaf clover", "Gold Coin", "Tide Knot"]
const CHARM_LUCK = [2.0, 1.0, 1.0]
const CHARM_NOTES = ["Double luck", "+25% fish sale value", "+20% reel grip"]
const CHARM_LEVEL := 5

# Colours and finishes for the second slot: each adds Luck, which brings the rarer fish more often.
const COLOURS = ["Plain","Silver","Red","Glow"]
const COLOUR_PRICE = [0,25,70,180]
const LUCK = [1.0,1.2,1.35,1.6]
const COLOUR_TINT = ["c9c9c0","e6ecef","d8463c","acf4d5"]

static func roll(waters: String, night: bool, lure: int, colour: int, charm_luck := 1.0) -> int:
	var weights := PackedFloat32Array()
	weights.resize(COUNT)
	var likes: Dictionary = LIKES[clampi(lure, 0, LIKES.size() - 1)]
	var luck: float = LUCK[clampi(colour, 0, LUCK.size() - 1)] * charm_luck
	for i in COUNT:
		var w: float = BASE[i] * float(WATERS[i].get(waters, .04)) * float(likes.get(i, .3))
		# Sea fish never in fresh water, freshwater fish never in the sea.
		if (waters in FRESH) != (i >= 22 and i <= 28): w = 0.0
		if i in CAVE_FISH and waters != "cave": w = 0.0
		if not WATERS[i].has(waters) and waters in FRESH: w = 0.0
		if night and i in [2, 6, 9, 16]: w *= 2.5
		if i == 20 and night: w *= .2
		if i == 21 and not night: w = 0.0
		if i in [20, 21] and waters != "deep": w = 0.0
		w *= pow(luck, mini(RANK[i], 3))
		weights[i] = w
	var total := 0.0
	for value in weights: total += value
	var needle := randf() * total
	for i in weights.size():
		needle -= weights[i]
		if weights[i] > 0 and needle <= 0: return i
	return 0

# How big this one is next to a usual one: most are near 1, now and then a big one.
static func size_roll() -> float:
	var f := randf_range(.78, 1.18)
	if randf() < .12: f = randf_range(1.2, 1.55)
	return f

static func preferred_lure(id: int) -> String:
	var best := 0.
	var names := PackedStringArray()
	for j in LIKES.size():
		var score := float(LIKES[j].get(id,.3))
		if score > best:
			names.clear()
			best = score
		if score == best: names.append(LURES[j])
	return " / ".join(names)

static func catch_size(id: int, kg: float) -> float:
	return SIZE[id] * (pow(kg/KG[id],1./3.) if kg > 0 else 1.)

static func weight_text(kg: float) -> String:
	if kg <= 0: return "—"
	if kg < 1.0: return "%d g" % roundi(kg * 1000)
	if kg < 20.0: return "%.1f kg" % kg
	return "%d kg" % roundi(kg)

# Cooking: each fish makes one dish, named by how fine a fish it is.
const DISH_STYLE = ["Fried","Grilled","Baked","Roast","Feast of"]
static func dish_name(fish: int) -> String:
	var style: String = DISH_STYLE[mini(RANK[fish], 4)]
	return style + " " + NAMES[fish].to_lower()
