extends RefCounted

const NAMES = ["Silver sprat","Copper wrasse","Lantern bass","Blue mackerel","Coral bream","Reef grouper","Velvet moonfin","Gilded sunscale"]
const GRADES = ["Common","Uncommon","Rare","Legendary"]
const RANK = [0,1,2,0,1,2,2,3]
const PRICE = [5,12,30,7,16,38,46,95]
const MODELS = [preload("res://assets/sprat.glb"),preload("res://assets/wrasse.glb"),preload("res://assets/bass.glb"),preload("res://assets/mackerel.glb"),preload("res://assets/bream.glb"),preload("res://assets/grouper.glb"),preload("res://assets/moonfin.glb"),preload("res://assets/sunscale.glb")]
const COLORS = ["8fbdb6","cf8a67","a2b284","7ebfc9","d99b83","74a195","bab0d6","e6b259"]

static func roll(at: Vector3, night: bool, school: int) -> int:
	var weights := PackedFloat32Array([26,12,5,25,11,4,2,1])
	if night:
		weights[6] *= 4
		weights[2] *= 2
	if at.length()>31:
		weights[5] *= 2
		weights[7] *= 2.5
	if school>=0: weights[school] *= 3
	var total := 0.0
	for value in weights: total+=value
	var needle := randf()*total
	for i in weights.size():
		needle-=weights[i]
		if needle<=0: return i
	return weights.size()-1
