class_name StaveBurst
extends MultiMeshInstance3D
## Os cacos do que se desfez (as aduelas de um barril, o gelo que caiu do teto): voam em roda,
## quicam uma vez, param e somem. Só a vista.

const STAVES: int = 11
const LIFE_SECONDS: float = 2.2
const FADE_SECONDS: float = 0.4
const GRAVITY: float = 16.0
const OUT_SPEED: Vector2 = Vector2(1.6, 4.2)
const UP_SPEED: Vector2 = Vector2(2.2, 5.0)
const SPIN: float = 9.0
const BOUNCE: float = 0.32
const RING: float = 0.3
## A grossura de uma aduela no chão.
const REST_HEIGHT: float = 0.04

var _speeds: Array[Vector3] = []
var _spins: Array[Vector3] = []
var _spots: Array[Transform3D] = []
var _floor: float = 0.0
var _clock: float = 0.0


## spot: o meio do que se desfez, height acima do chão; push: a velocidade que ele levava.
static func fling(
	world: Node, stave: Mesh, spot: Vector3, push: Vector3, height: float = RollingBarrel.RADIUS
) -> StaveBurst:
	var burst: StaveBurst = StaveBurst.new()

	burst.multimesh = MultiMesh.new()
	burst.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	burst.multimesh.mesh = stave
	burst.multimesh.instance_count = STAVES
	burst.top_level = true
	burst.position = spot
	burst._floor = REST_HEIGHT - height
	burst._scatter(push)
	world.add_child(burst)

	return burst


func _process(delta: float) -> void:
	_clock += delta

	if _clock >= LIFE_SECONDS:
		queue_free()

		return

	for index in STAVES:
		_move(index, delta)


func _scatter(push: Vector3) -> void:
	for index in STAVES:
		var angle: float = TAU * index / STAVES + randf_range(-0.2, 0.2)
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var speed: float = randf_range(OUT_SPEED.x, OUT_SPEED.y)

		_spots.append(Transform3D(Basis(Vector3.UP, randf() * TAU), out * RING))
		_speeds.append(out * speed + push + Vector3.UP * randf_range(UP_SPEED.x, UP_SPEED.y))
		_spins.append(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * SPIN)
		multimesh.set_instance_transform(index, _spots[index])


func _move(index: int, delta: float) -> void:
	var spot: Transform3D = _spots[index]
	var fade: float = clampf((LIFE_SECONDS - _clock) / FADE_SECONDS, 0.01, 1.0)

	_speeds[index].y -= GRAVITY * delta
	spot.origin += _speeds[index] * delta

	if spot.origin.y <= _floor and _speeds[index].y < 0.0:
		spot.origin.y = _floor
		_speeds[index] *= Vector3(0.5, -BOUNCE, 0.5)
		_spins[index] *= 0.45

		# Quase parada, deita no chão.
		if _speeds[index].y < 0.7:
			_speeds[index] = Vector3.ZERO
			_spins[index] = Vector3.ZERO
			spot.basis = Basis(Vector3.UP, spot.basis.get_euler().y)

	if _spins[index] != Vector3.ZERO:
		spot.basis = Basis.from_euler(_spins[index] * delta) * spot.basis

	_spots[index] = spot
	multimesh.set_instance_transform(
		index, Transform3D(spot.basis.scaled(Vector3.ONE * fade), spot.origin)
	)
