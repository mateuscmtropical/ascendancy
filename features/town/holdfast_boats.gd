class_name HoldfastBoats
extends Node3D
## Os barcos a vela da lagoa de Holdfast: dois dão voltas entre as ilhotas, devagar, com quem
## governa sentado à popa, e um espera no píer. A origem é o pé da árvore. Números do Claude.

## A volta, em x e z a partir da árvore; os barcos andam nela sempre no mesmo sentido.
const ROUND: Array[Vector2] = [
	Vector2(138.0, -62.0),
	Vector2(158.0, -45.0),
	Vector2(184.0, -40.0),
	Vector2(201.0, -47.0),
	Vector2(199.0, -65.0),
	Vector2(182.0, -79.0),
	Vector2(179.0, -98.0),
	Vector2(168.0, -99.0),
	Vector2(162.0, -83.0),
	Vector2(143.0, -77.0),
]
const SAILING: Array[float] = [0.12, 0.58]
const MOORED: Vector3 = Vector3(137.6, -73.6, 96.0)
const PACE: float = 1.25
const BOB: float = 0.07
const HEEL: float = 0.075
const SEEN_TO: float = 520.0
const LOOK_AHEAD: float = 3.0

var boats: Array[AnimatableBody3D] = []
var water: float

var _round: Curve3D = Curve3D.new()
var _run: Array[float] = []
var _clock: float = 0.0
var _viewer: Node3D


func _init(models: String, level: float, viewer: Node3D) -> void:
	name = "Boats"
	water = level
	_viewer = viewer

	for index in ROUND.size() + 1:
		var here: Vector2 = ROUND[index % ROUND.size()]
		var before: Vector2 = ROUND[posmod(index - 1, ROUND.size())]
		var after: Vector2 = ROUND[(index + 1) % ROUND.size()]
		var lean: Vector2 = (after - before) / 6.0

		_round.add_point(
			Vector3(here.x, 0.0, here.y),
			Vector3(-lean.x, 0.0, -lean.y),
			Vector3(lean.x, 0.0, lean.y)
		)

	for index in SAILING.size():
		var boat: AnimatableBody3D = AnimatableBody3D.new()
		var built: Node3D = BuiltPiece.raise(models, "sailboat", true, SEEN_TO)
		var helm: BeatWalker = WestfoldFolk.new_farmer(
			WestfoldFolk.MAN if index == 0 else WestfoldFolk.WOMAN, index * 3 + 2
		)

		boat.name = "Boat%d" % index
		boat.sync_to_physics = false
		DrownedLink.harden(boat, built)
		boat.add_child(built)
		helm.idle_animation = &"ual1/Sitting_Idle"
		helm.position = Vector3(0.0, 0.0, 1.7)
		helm.rotation.y = PI
		boat.add_child(helm)
		boats.append(boat)
		_run.append(SAILING[index] * _round.get_baked_length())
		add_child(boat)
		_sail(index)

	var idle: Node3D = BuiltPiece.raise(models, "sailboat", true, SEEN_TO)

	idle.position = Vector3(MOORED.x, water, MOORED.y)
	idle.rotation_degrees.y = MOORED.z
	add_child(idle)


func _physics_process(delta: float) -> void:
	if _viewer == null or _viewer.global_position.distance_to(boats[0].global_position) > SEEN_TO:
		return

	_clock += delta

	for index in boats.size():
		_run[index] = fposmod(_run[index] + PACE * delta, _round.get_baked_length())
		_sail(index)


## A proa (+y do Blender, -z aqui) no rumo; o vento inclina.
func _sail(index: int) -> void:
	var long: float = _round.get_baked_length()
	var here: Vector3 = _round.sample_baked(_run[index], true)
	var ahead: Vector3 = _round.sample_baked(fposmod(_run[index] + LOOK_AHEAD, long), true)
	var beat: float = _clock * 0.9 + index * 2.0

	here.y = water + sin(beat) * BOB
	boats[index].transform = Transform3D(
		(
			Basis.looking_at((ahead - here) * Vector3(1.0, 0.0, 1.0))
			* Basis(Vector3.BACK, HEEL + sin(beat * 0.7) * 0.03)
			* Basis(Vector3.RIGHT, sin(beat * 1.1) * 0.018)
		),
		here
	)
