class_name DungeonLift
extends Node3D
## O elevador no meio da masmorra: um estrado de tábuas que ocupa o poço inteiro e para em todos os
## andares ligados a ele. A alavanca do estrado o leva à parada seguinte (sobe até a última e volta
## descendo, como o elevador de Stormveil); a que fica ao lado do poço, em cada andar, o chama. Se
## desce em cima do herói que entrou no poço, para e volta para a parada de onde saiu.
## Números do Claude, o dono não escolheu. "Restore world" o devolve à parada em que nasceu.

signal arrived(stop: int)

const SPEED: float = 3.2
const EASE_SECONDS: float = 0.8
const THICK: float = 0.4
## Folga entre o estrado e as paredes do poço.
const GAP: float = 0.06
const LEVER_REACH: float = 1.7
const PLAYER_LAYER: int = 1 << 1
## A camada de ar debaixo do estrado em que o herói conta como embaixo dele.
const UNDER: float = 0.25
const RIDE_PROMPT: String = "Pull the lever"
const CALL_PROMPT: String = "Call the lift"
const ARM_HEIGHT: float = 0.62
const ARM_LEAN: float = 38.0

## Alturas das paradas, de baixo para cima, neste nó.
var stops: PackedFloat32Array
var at_stop: int = 0
var ride_lever: DungeonSwitch
var call_levers: Array[DungeonSwitch] = []

var _platform: AnimatableBody3D = AnimatableBody3D.new()
var _first_stop: int = 0
var _heading: int = 1
var _left_stop: int = 0
var _motion: Tween
## O que há logo abaixo do estrado.
var _under: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


## width: o lado do poço; heights: as paradas; call_spot: onde fica a alavanca de chamar, no piso
## de cada parada; first: em qual ele espera.
static func make(
	kit: DungeonKit, width: float, heights: PackedFloat32Array, call_spot: Vector3, first: int
) -> DungeonLift:
	var lift: DungeonLift = DungeonLift.new()

	lift.name = "Lift"
	lift.stops = heights
	lift._first_stop = first
	lift.at_stop = first
	lift._build_platform(kit, width)
	lift.ride_lever = lift._add_lever(kit, RIDE_PROMPT, lift._platform, Vector3.ZERO)
	lift.ride_lever.used.connect(lift._ride_on)

	for stop in heights.size():
		var lever: DungeonSwitch = lift._add_lever(
			kit, CALL_PROMPT, lift, call_spot + Vector3.UP * heights[stop]
		)

		lever.used.connect(lift.go_to.bind(stop))
		lift.call_levers.append(lever)

	lift.add_to_group(Destruction.RESTORABLE_GROUP)

	return lift


func is_moving() -> bool:
	return _motion != null and _motion.is_running()


## O piso do estrado agora, neste nó.
func height() -> float:
	return _platform.position.y


func go_to(stop: int) -> void:
	var far: float = absf(stops[stop] - height())

	if is_moving():
		return

	_levers().map(func(lever: DungeonSwitch) -> void: lever.is_used = true)
	_left_stop = at_stop
	at_stop = stop
	_motion = create_tween()
	_motion.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	(
		_motion
		. tween_property(_platform, "position:y", stops[stop], far / SPEED + EASE_SECONDS)
		. set_trans(Tween.TRANS_SINE)
		. set_ease(Tween.EASE_IN_OUT)
	)
	_motion.finished.connect(_arrive)
	if is_inside_tree():
		Destruction.play_sound_at(
			HallGate.CHAIN, _platform.global_position, 140.0, self
		).pitch_scale = 0.75


func restore() -> void:
	if _motion != null:
		_motion.kill()

	at_stop = _first_stop
	_heading = 1
	_platform.position.y = stops[at_stop]
	_rearm()


func _physics_process(_delta: float) -> void:
	if not is_moving() or stops[at_stop] >= height():
		return

	_under.transform = _platform.global_transform.translated(Vector3.DOWN * (THICK + UNDER * 0.5))

	if get_world_3d().direct_space_state.intersect_shape(_under, 1).is_empty():
		return

	_motion.kill()
	go_to(_left_stop)


func _ride_on() -> void:
	if at_stop + _heading < 0 or at_stop + _heading >= stops.size():
		_heading = -_heading

	go_to(at_stop + _heading)


func _arrive() -> void:
	_rearm()
	if is_inside_tree():
		Destruction.play_sound_at(
			Destruction.KNOCK_WOOD, _platform.global_position, 120.0, self
		).pitch_scale = 0.7
	arrived.emit(at_stop)


func _rearm() -> void:
	_levers().map(func(lever: DungeonSwitch) -> void: lever.reset())


func _levers() -> Array:
	return call_levers + [ride_lever]


func _build_platform(kit: DungeonKit, width: float) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	var side: float = width - GAP * 2.0
	var plank: Mesh = kit.mesh_of("keep_plank")
	var share: float = side / width

	box.size = Vector3(side, THICK, side)
	_under.shape = BoxShape3D.new()
	(_under.shape as BoxShape3D).size = Vector3(side, UNDER, side)
	_under.collision_mask = PLAYER_LAYER
	_platform.name = "Platform"
	_platform.position.y = stops[at_stop]
	DungeonGate.add_solids(_platform, [[box, Transform3D(Basis(), Vector3.DOWN * THICK * 0.5)]])

	for quarter in 4:
		@warning_ignore("integer_division")
		var aside: Vector3 = Vector3(quarter % 2 - 0.5, 0.0, quarter / 2 - 0.5) * side * 0.5
		var boards: MeshInstance3D = MeshInstance3D.new()

		boards.mesh = plank
		boards.transform = Transform3D(Basis.from_scale(Vector3(share, 1.0, share)), aside)
		_platform.add_child(boards)

	add_child(_platform)


func _add_lever(kit: DungeonKit, prompt: String, parent: Node3D, spot: Vector3) -> DungeonSwitch:
	var lever: DungeonSwitch = DungeonSwitch.make(prompt, LEVER_REACH, 2.2)
	var base: MeshInstance3D = MeshInstance3D.new()
	var arm: MeshInstance3D = MeshInstance3D.new()

	base.mesh = kit.mesh_of("lever")
	arm.mesh = kit.mesh_of("lever_arm")
	arm.position.y = ARM_HEIGHT
	arm.rotation_degrees.x = -ARM_LEAN
	lever.position = spot
	lever.add_child(base)
	lever.add_child(arm)
	parent.add_child(lever)

	return lever
