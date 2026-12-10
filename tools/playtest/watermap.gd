extends SceneTree
# Prints which 2 m cells the boat can sail (".") from (-60,-70) to (100,60), and walls ("#"), "B" berths.
func _initialize() -> void:
	var H = load("res://harbor.gd")
	for z in range(-70, 62, 2):
		var row := ""
		for x in range(-60, 102, 2):
			var p := Vector3(x, 0, z)
			var c := "." if H.water(p, 1.15) else "#"
			for i in 4:
				if H.berth(i).distance_to(p) < 1.5: c = "B"
			row += c
		print(row)
	quit()
