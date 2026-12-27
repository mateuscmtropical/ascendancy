class_name BoltTrap
extends Node3D
## A armadilha de virotes: uma pedra que cede no chão e, na parede em frente, três bocas de ferro.
## Pisou, a pedra afunda com um estalo e CLICK_SECONDS depois saem três virotes pelo corredor, um de
## cada boca; dá tempo de sair da linha ou de atrair uma armadura para ela. Rearma com a pedra
## livre. Este nó fica na pedra; as bocas, reach metros atrás dele (-z), atirando para +z.
## Referência: a entrada da Fortaleza de Sen (Dark Souls). Números do Claude, o dono não escolheu.

signal sprung

const PLATE: String = "trap_plate"
const MOUTH: String = "trap_bolt_mouth"
const BOLT: String = "trap_bolt"
const PLATE_SIZE: Vector3 = Vector3(1.5, 0.6, 1.1)
const SINK: float = 0.05
const CLICK_SECONDS: float = 0.5
const REARM_SECONDS: float = 3.0
const SPEED: float = 24.0
const RANGE: float = 26.0
const HEIGHT: float = 1.15
const ACROSS: Array[float] = [-0.58, 0.0, 0.58]
const ENERGY: float = 15.0
const RADIUS: float = 0.3
const MUZZLE: float = 0.5
const CLICK: AudioStream = preload("res://art/audio/debris_stone.tres")
const LOOSED: AudioStream = preload("res://art/audio/swing_punch.tres")

var _reach: float = 8.0
var _plate: MeshInstance3D = MeshInstance3D.new()
var _feel: Area3D = Area3D.new()
var _bolt_mesh: Mesh
var _flying: Array[MeshInstance3D] = []
var _clock: float = 0.0
var _is_down: bool = false
var _has_loosed: bool = false


static func make(kit: DungeonKit, reach: float) -> BoltTrap:
	var trap: BoltTrap = BoltTrap.new()

	trap.name = "BoltTrap"
	trap._reach = reach
	trap._build(kit)

	return trap


func is_armed() -> bool:
	return not _is_down


func _build(kit: DungeonKit) -> void:
	var mouth: MeshInstance3D = MeshInstance3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	_plate.mesh = DungeonKeep.chilled(kit.mesh_of(PLATE))
	_bolt_mesh = kit.mesh_of(BOLT)
	mouth.mesh = DungeonKeep.chilled(kit.mesh_of(MOUTH))
	mouth.position.z = -_reach
	box.size = PLATE_SIZE
	_feel.collision_layer = 0
	_feel.collision_mask = Destruction.PLAYER_LAYER
	DungeonGate.add_solids(_feel, [[box, Transform3D(Basis(), Vector3.UP * PLATE_SIZE.y * 0.5)]])

	for part: Node3D in [_plate, _feel, mouth]:
		add_child(part)


func _physics_process(delta: float) -> void:
	_flying = _flying.filter(_fly.bind(delta))

	if not _is_down:
		if _feel.has_overlapping_bodies():
			_press()

		return

	_clock += delta

	if not _has_loosed and _clock >= CLICK_SECONDS:
		_has_loosed = true
		ACROSS.map(_loose)
	elif _clock >= REARM_SECONDS and not _feel.has_overlapping_bodies():
		_is_down = false
		_plate.position.y = 0.0


func _press() -> void:
	_is_down = true
	_has_loosed = false
	_clock = 0.0
	_plate.position.y = -SINK
	Destruction.play_sound_at(CLICK, global_position, 200.0, self).pitch_scale = 1.5
	sprung.emit()


func _loose(across: float) -> void:
	var bolt: MeshInstance3D = MeshInstance3D.new()

	bolt.mesh = _bolt_mesh
	bolt.position = Vector3(across, HEIGHT, -_reach + MUZZLE)
	add_child(bolt)
	_flying.append(bolt)
	Destruction.play_sound_at(LOOSED, bolt.global_position, 400.0, self).pitch_scale = 1.7


## Um passo do virote; falso quando ele acaba.
func _fly(bolt: MeshInstance3D, delta: float) -> bool:
	var from: Vector3 = bolt.global_position
	var step: Vector3 = global_basis.z.normalized() * SPEED * delta
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + step, Destruction.PLAYER_LAYER | Destruction.WORLD_LAYER
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)

	if hit.is_empty() and bolt.position.z < RANGE - _reach:
		bolt.global_position += step
		_graze(bolt.global_position)

		return true

	if not hit.is_empty():
		Destruction.strike(
			Impact.new(hit["position"], global_basis.z.normalized(), RADIUS, ENERGY), self
		)

	bolt.queue_free()

	return false


## As armaduras não têm corpo sólido para o raio: o virote que passa por uma a acerta.
func _graze(spot: Vector3) -> void:
	for node in get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		var foe: Creature = node as Creature

		if (
			foe != null
			and not foe.vitals.is_dead()
			and (foe.global_position + Vector3.UP * HEIGHT).distance_to(spot) < RADIUS + 0.35
		):
			foe.take_world_impact(
				Impact.new(spot, global_basis.z.normalized(), RADIUS, ENERGY), self
			)
