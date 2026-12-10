extends RefCounted

const TURN_RATE := 2.30
var active := false
var species := 0
var rank := 0
var fish_angle := 0.0
var arc_angle := 0.0
var half_width := 0.85
var speed := 0.0
var progress := 0.0
var on_target := false
var elapsed := 0.0
var missed := 0.0
var swim_phase := 0.0
var direction := 1.0
var fish_clockwise := true

# fight runs from 0 (a sprat) to 1 (a hammerhead): the harder the fight, the narrower the bar.
func begin(id: int, rarity: int, fight := -1.0) -> void:
	species = id
	rank = rarity
	active = true
	elapsed = 0.0
	missed = 0.0
	speed = 0.0
	progress = 0.16
	fish_angle = randf_range(-PI, PI)
	arc_angle = fish_angle
	half_width = deg_to_rad(53.0 - 5.0 * rank) if fight<0 else deg_to_rad(56.0 - 34.0 * fight)
	swim_phase = randf_range(0.0, TAU)
	direction = 1.0 if randf() > .5 else -1.0
	on_target = true

func advance(dt: float, clockwise: bool) -> void:
	elapsed += dt
	var rhythm := elapsed * (.68 + .075 * (species % 8)) + swim_phase
	var swim_rate := direction * (.55 + .08 * rank + sin(rhythm) * (.89 + .17 * rank) + .16 * sin(2.3 * rhythm))
	fish_clockwise = swim_rate >= 0.0
	fish_angle = wrapf(fish_angle + swim_rate * dt, -PI, PI)
	speed = move_toward(speed, TURN_RATE if clockwise else -TURN_RATE, 13.0 * dt)
	arc_angle = wrapf(arc_angle + speed * dt, -PI, PI)
	on_target = absf(angle_difference(arc_angle, fish_angle)) <= half_width
	if on_target:
		missed = 0.0
		progress = minf(1.0, progress + dt * (.15 - .013 * rank))
	else:
		missed += dt
		if missed > .5 and elapsed > 2.5:
			progress = maxf(0.0, progress - dt * (.085 + .006 * rank))

func escaped() -> bool:
	return progress <= 0.0 and missed > 2.0
