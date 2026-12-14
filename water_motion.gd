extends Node3D

# World-space impulses linger behind the boat through turns and after stopping.
const COUNT := 10
const DROPS := 48
var waves := PackedVector4Array()
var next := 0
var spray := MultiMesh.new()
var drops: Array[Vector3] = []
var velocities: Array[Vector3] = []
var ages := PackedFloat32Array()
var cursor := 0
var rng := RandomNumberGenerator.new()
var stride := 0.
var distance_run := 0.
var side := 1.
var wet := false

func _ready() -> void:
	waves.resize(COUNT)
	ages.resize(DROPS)
	drops.resize(DROPS)
	velocities.resize(DROPS)
	var bead := SphereMesh.new()
	bead.radial_segments = 5
	bead.rings = 2
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("b9f5eb")
	bead.material = paint
	spray.transform_format = MultiMesh.TRANSFORM_3D
	spray.mesh = bead
	spray.instance_count = DROPS
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = spray
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)

func burst(at: Vector3, strength: float, count: int, push := Vector3.ZERO) -> void:
	waves[next] = Vector4(at.x, at.z, 0, strength)
	next = (next + 1) % COUNT
	for i in count:
		var angle := TAU * (i + rng.randf()) / count
		drops[cursor] = at
		velocities[cursor] = push + Vector3(cos(angle), rng.randf_range(1.4,3.2), sin(angle)) * rng.randf_range(.65,1.15) * sqrt(strength)
		ages[cursor] = velocities[cursor].y / 5.
		cursor = (cursor + 1) % DROPS

func trail(at: Vector3, forward: Vector3, distance: float, swimming: bool, depth: float) -> void:
	if depth <= .03:
		wet = false
		stride = 0
		return
	if not wet: burst(at,.7,9)
	wet = true
	stride += distance
	if stride < (.54 if swimming else .43): return
	stride = 0
	side *= -1.
	var across := forward.cross(Vector3.UP) * side
	var hand := at + across * (.32 if swimming else .15)
	burst(hand, .62 if swimming else .41, 5, across*.32 - forward*.38)

func wake(boat: Node3D, distance: float, speed: float) -> void:
	distance_run += distance
	if distance_run < .68: return
	distance_run = 0.
	var fore := boat.global_basis.x
	for sign_z in [-1.,1.]:
		var out: Vector3 = boat.global_basis.z * sign_z
		var bow := boat.position + fore*.94 + out*.8
		bow.y = .025
		burst(bow,.34+.48*speed,4,out*1.15-fore*1.2)

func advance(dt: float, tide: ShaderMaterial) -> void:
	for i in COUNT:
		var wave := waves[i]
		if wave.w == 0: continue
		wave.z += dt
		if wave.z >= 1.65: wave.w = 0
		waves[i] = wave
	tide.set_shader_parameter("impulses", waves)
	for i in DROPS:
		if ages[i] <= 0: continue
		ages[i] -= dt
		velocities[i].y -= 10.*dt
		drops[i] += velocities[i]*dt
		var radius := .052 * smoothstep(0.,.12,ages[i])
		spray.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*radius),drops[i]))
