class_name DungeonLift
extends Node3D
## O atalho da mina: o elevador de gaiola num poço. Começa em cima, preso pelo freio; a alavanca do
## patamar de cima solta o freio (só se chega a ela por dentro) e a gaiola desce. Solta, ela mora
## embaixo: sobe com quem para nela um instante e, quando ele desce dela lá em cima, volta sozinha,
## como os elevadores de Dark Souls (de cima, o caminho de volta são as galerias).

signal released

const TRAVEL_SECONDS: float = 4.0
## Segundos parado na gaiola até ela partir.
const BOARD_SECONDS: float = 0.8
const PROMPT: String = "Release the brake"
const REACH: float = 1.7
const PLAYER_LAYER: int = 2
## A área que conta quem está na gaiola: metade da largura e a altura.
const DECK_HALF: float = 1.2
const DECK_HEIGHT: float = 2.0

var lever: DungeonSwitch
var platform: AnimatableBody3D = AnimatableBody3D.new()

var _low: float = 0.0
var _high: float = 0.0
var _riders: int = 0
var _still: float = 0.0
var _is_moving: bool = false
## Quem chegou ainda não desceu da gaiola: ela só parte de novo depois que ele sair.
var _is_waiting_off: bool = false


## spot: o pé do poço; high: a altura do patamar de cima; lever_spot: a alavanca, no lugar.
static func make(kit: DungeonKit, spot: Vector3, high: float, lever_spot: Vector3) -> DungeonLift:
	var lift: DungeonLift = DungeonLift.new()

	lift.name = "Lift"
	lift.position = spot
	lift._high = high
	lift._build(kit, lever_spot - spot)

	return lift


func is_released() -> bool:
	return lever.is_used


## A altura da gaiola sobre o pé do poço.
func height() -> float:
	return platform.position.y


func _build(kit: DungeonKit, lever_spot: Vector3) -> void:
	var cage: MeshInstance3D = MeshInstance3D.new()
	var riders: Area3D = Area3D.new()
	var room: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	cage.mesh = kit.mesh_of("lift")
	platform.name = "Cage"
	platform.position.y = _high
	platform.add_child(cage)
	DungeonGate.add_solids(platform, kit.shapes_of("lift"))
	box.size = Vector3(DECK_HALF * 2.0, DECK_HEIGHT, DECK_HALF * 2.0)
	room.shape = box
	room.position.y = DECK_HEIGHT * 0.5
	riders.collision_layer = 0
	riders.collision_mask = PLAYER_LAYER
	riders.add_child(room)
	riders.body_entered.connect(func(_body: Node3D) -> void: _riders += 1)
	riders.body_exited.connect(func(_body: Node3D) -> void: _riders = maxi(_riders - 1, 0))
	platform.add_child(riders)
	add_child(platform)
	lever = DungeonSwitch.make(PROMPT, REACH, 2.2)
	lever.name = "Lever"
	lever.position = lever_spot
	lever.used.connect(func() -> void: released.emit())
	_add_handle(kit)
	add_child(lever)


func _add_handle(kit: DungeonKit) -> void:
	var base: MeshInstance3D = MeshInstance3D.new()

	base.mesh = kit.mesh_of("lever")
	lever.add_child(base)


func _physics_process(delta: float) -> void:
	if not is_released() or _is_moving:
		return

	_is_waiting_off = _is_waiting_off and _riders > 0

	if _is_waiting_off:
		return

	var is_up: bool = height() > _low + 0.5

	_still = _still + delta if is_up or _riders > 0 else 0.0

	if _still >= BOARD_SECONDS:
		_travel()


func _travel() -> void:
	var motion: Tween = create_tween()
	var goal: float = _low if is_equal_approx(height(), _high) else _high

	_is_moving = true
	_still = 0.0
	motion.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	motion.tween_property(platform, "position:y", goal, TRAVEL_SECONDS).set_trans(Tween.TRANS_SINE)
	motion.tween_callback(_arrive)


func _arrive() -> void:
	_is_moving = false
	_is_waiting_off = true
