class_name DungeonGate
extends Node3D
## O atalho da masmorra: a grade de ferro que fecha o caminho curto e a alavanca que a ergue, do
## lado de dentro (quem chega pela frente só a vê; quem deu a volta abre e ela fica aberta). O
## "Restore world" (Destruction.restore_world) a fecha e rearma a alavanca.

signal opened

const RISE_SECONDS: float = 3.2
const LEVER_SWING: float = 0.9
const LEVER_LEAN: float = 38.0
const ARM_HEIGHT: float = 0.62
const REACH: float = 1.7
const PROMPT: String = "Pull the lever"

var lever: DungeonSwitch

var _bars: AnimatableBody3D = AnimatableBody3D.new()
var _arm: MeshInstance3D = MeshInstance3D.new()
var _rise: float = 0.0
var _motion: Tween


static func make(
	kit: DungeonKit, gate_spot: Vector3, lever_spot: Vector3, rise: float
) -> DungeonGate:
	var gate: DungeonGate = DungeonGate.new()

	gate.name = "Gate"
	gate.position = gate_spot
	gate._rise = rise
	gate._build(kit, lever_spot - gate_spot)
	gate.add_to_group(Destruction.RESTORABLE_GROUP)

	return gate


## Vira as barras para um corredor que não corre ao longo de z (graus).
func turn_bars(turn: float) -> void:
	_bars.rotation_degrees.y = turn


func is_open() -> bool:
	return lever.is_used


func restore() -> void:
	if _motion != null:
		_motion.kill()

	_bars.position.y = 0.0
	_arm.rotation_degrees.x = -LEVER_LEAN
	lever.reset()


## Quanto a grade já subiu, em metros.
func lift() -> float:
	return _bars.position.y


func _build(kit: DungeonKit, lever_spot: Vector3) -> void:
	var bars_look: MeshInstance3D = MeshInstance3D.new()
	var base: MeshInstance3D = MeshInstance3D.new()

	bars_look.mesh = kit.mesh_of("portcullis")
	_bars.name = "Bars"
	_bars.add_child(bars_look)
	add_solids(_bars, kit.shapes_of("portcullis"))
	add_child(_bars)
	lever = DungeonSwitch.make(PROMPT, REACH, 2.2)
	lever.name = "Lever"
	lever.position = lever_spot
	base.mesh = kit.mesh_of("lever")
	_arm.mesh = kit.mesh_of("lever_arm")
	_arm.position.y = ARM_HEIGHT
	_arm.rotation_degrees.x = -LEVER_LEAN
	lever.add_child(base)
	lever.add_child(_arm)
	lever.used.connect(_open)
	add_child(lever)


## Dá a um corpo as formas de uma peça do kit.
static func add_solids(body: CollisionObject3D, solids: Array) -> void:
	for solid: Array in solids:
		var holder: int = body.create_shape_owner(body)

		body.shape_owner_set_transform(holder, solid[1])
		body.shape_owner_add_shape(holder, solid[0])


func _open() -> void:
	_motion = create_tween()
	_motion.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.tween_property(_arm, "rotation_degrees:x", LEVER_LEAN, LEVER_SWING)
	_motion.tween_property(_bars, "position:y", _rise, RISE_SECONDS).set_trans(Tween.TRANS_QUAD)
	if is_inside_tree():
		var at: Vector3 = global_position
		Destruction.play_sound_at(HallGate.CHAIN, at, HallGate.LOUDNESS, self).pitch_scale = 0.8
		Destruction.play_sound_at(HallGate.GRIND, at, HallGate.LOUDNESS, self).pitch_scale = 0.55
	opened.emit()
