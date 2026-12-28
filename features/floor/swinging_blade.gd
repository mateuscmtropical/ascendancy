class_name SwingingBlade
extends Node3D
## O pêndulo do castelo de Aldric: uma lâmina em meia-lua que varre o corredor de parede a parede,
## no compasso, sem parar. Passa-se pelo lado de onde ela acabou de sair. Corta o herói que ela
## pega, e quem estiver colado nele, uma vez por passada; o assobio sobe quando ela passa no meio.
## Referência: os pêndulos da Fortaleza de Sen (Dark Souls). Números do Claude, o dono não escolheu.

const FRAME: String = "trap_blade_frame"
const BLADE: String = "trap_blade"
const PIVOT: float = 2.95
## Quanto ela abre para cada lado (rad): no fim da passada sobra um corpo e meio do outro lado.
const SWING: float = 0.66
const PERIOD: float = 2.6
const EDGE: Vector3 = Vector3(0.0, -2.05, 0.0)
const EDGE_SIZE: Vector3 = Vector3(1.2, 0.95, 0.2)
const ENERGY: float = 26.0
const RADIUS: float = 0.45
const REST_SECONDS: float = 0.9
const SOUND: AudioStream = preload("res://art/audio/swing_kick.tres")
const HEARD_FROM: float = 16.0

var _arm: Node3D = Node3D.new()
var _edge: Area3D = Area3D.new()
var _clock: float = 0.0
var _rest: float = 0.0
var _side: float = 0.0
var _whistle: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


## late: em que ponto do compasso ela começa (0 a 1), para duas seguidas não baterem juntas.
static func make(kit: DungeonKit, late: float = 0.0) -> SwingingBlade:
	var trap: SwingingBlade = SwingingBlade.new()

	trap.name = "SwingingBlade"
	trap._clock = late * PERIOD
	trap._build(kit)

	return trap


## Para que lado e quanto ela pende agora (rad).
func lean() -> float:
	return sin(_clock * TAU / PERIOD) * SWING


func _build(kit: DungeonKit) -> void:
	var frame: MeshInstance3D = MeshInstance3D.new()
	var look: MeshInstance3D = MeshInstance3D.new()
	var solid: StaticBody3D = StaticBody3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	frame.mesh = DungeonKeep.chilled(kit.mesh_of(FRAME))
	look.mesh = kit.mesh_of(BLADE)
	DungeonGate.add_solids(solid, kit.shapes_of(FRAME))
	box.size = EDGE_SIZE
	_edge.collision_layer = 0
	_edge.collision_mask = Destruction.PLAYER_LAYER
	_edge.position = EDGE
	DungeonGate.add_solids(_edge, [[box, Transform3D.IDENTITY]])
	_arm.position.y = PIVOT
	_arm.add_child(look)
	_arm.add_child(_edge)
	_whistle.stream = SOUND
	_whistle.bus = Destruction.SOUND_BUS
	_whistle.max_distance = HEARD_FROM
	_whistle.pitch_scale = 0.6
	_whistle.position = EDGE
	_arm.add_child(_whistle)

	for part: Node3D in [frame, solid, _arm]:
		add_child(part)


func _physics_process(delta: float) -> void:
	var side: float

	_clock = fmod(_clock + delta, PERIOD)
	_rest = maxf(_rest - delta, 0.0)
	_arm.rotation.z = lean()
	side = signf(_arm.rotation.z)

	if side != _side:
		_side = side
		_whistle.play()

	if _rest <= 0.0 and _edge.has_overlapping_bodies():
		_cut()


func _cut() -> void:
	var way: float = cos(_clock * TAU / PERIOD)

	_rest = REST_SECONDS
	Destruction.strike(
		Impact.new(_edge.global_position, global_basis.x * signf(way), RADIUS, ENERGY), self
	)
