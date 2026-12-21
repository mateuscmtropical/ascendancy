class_name DungeonGate
extends Node3D
## O atalho da masmorra: a grade de ferro que fecha o caminho curto e a alavanca que a ergue, do
## lado de dentro (quem chega pela frente só a vê; quem deu a volta abre e ela fica aberta). Outro
## jeito (style): a rampa de toras em pé na beira de um degrau, que se empurra e cai de rampa.

signal opened

const RISE_SECONDS: float = 3.2
const LEVER_SWING: float = 0.9
const LEVER_LEAN: float = 38.0
const ARM_HEIGHT: float = 0.62
const REACH: float = 1.7
const PROMPT: String = "Pull the lever"
## Como cada jeito se move: a propriedade que anda e de onde ela parte.
const MOTIONS: Dictionary[StringName, String] = {
	&"rise": "position:y",
	&"topple": "rotation_degrees:x",
}
const STARTS: Dictionary[StringName, float] = {&"rise": 0.0, &"topple": -90.0}

var lever: DungeonSwitch

var _bars: AnimatableBody3D = AnimatableBody3D.new()
var _arm: MeshInstance3D = MeshInstance3D.new()
var _rise: float = 0.0
var _motion: StringName = &"rise"


## style: piece (a peça que fecha), motion (rise ou topple), turn (giro em graus), prompt, e
## lever = false para usar sem alavanca (a própria peça se empurra). rise: metros ou o ângulo final.
static func make(
	kit: DungeonKit, gate_spot: Vector3, lever_spot: Vector3, rise: float, style: Dictionary = {}
) -> DungeonGate:
	var gate: DungeonGate = DungeonGate.new()

	gate.name = "Gate"
	gate.position = gate_spot
	gate.rotation_degrees.y = style.get("turn", 0.0)
	gate._rise = rise
	gate._motion = style.get("motion", &"rise")
	gate._build(kit, gate.to_local_offset(lever_spot - gate_spot), style)

	return gate


## Um vetor do lugar no espaço da porta (que pode estar girada).
func to_local_offset(offset: Vector3) -> Vector3:
	return offset.rotated(Vector3.UP, -rotation.y)


func is_open() -> bool:
	return lever.is_used


## Quanto a grade já subiu, em metros (a rampa: o ângulo em que está, em graus).
func lift() -> float:
	return _bars.get_indexed(MOTIONS[_motion])


func _build(kit: DungeonKit, lever_spot: Vector3, style: Dictionary) -> void:
	var bars_look: MeshInstance3D = MeshInstance3D.new()
	var piece: String = style.get("piece", "portcullis")

	bars_look.mesh = kit.mesh_of(piece)
	_bars.name = "Bars"
	_bars.add_child(bars_look)
	add_solids(_bars, kit.shapes_of(piece))
	_bars.set_indexed(MOTIONS[_motion], STARTS[_motion])
	add_child(_bars)
	lever = DungeonSwitch.make(style.get("prompt", PROMPT), REACH, 2.2)
	lever.name = "Lever"
	lever.position = lever_spot
	lever.used.connect(_open)
	lever.add_child(_arm)
	add_child(lever)

	if style.get("lever", true):
		_add_handle(kit)


func _add_handle(kit: DungeonKit) -> void:
	var base: MeshInstance3D = MeshInstance3D.new()

	base.mesh = kit.mesh_of("lever")
	_arm.mesh = kit.mesh_of("lever_arm")
	_arm.position.y = ARM_HEIGHT
	_arm.rotation_degrees.x = -LEVER_LEAN
	lever.add_child(base)


## Dá a um corpo as formas de uma peça do kit.
static func add_solids(body: CollisionObject3D, solids: Array) -> void:
	for solid: Array in solids:
		var holder: int = body.create_shape_owner(body)

		body.shape_owner_set_transform(holder, solid[1])
		body.shape_owner_add_shape(holder, solid[0])


func _open() -> void:
	var motion: Tween = create_tween()

	motion.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	motion.tween_property(_arm, "rotation_degrees:x", LEVER_LEAN, LEVER_SWING)
	motion.tween_property(_bars, MOTIONS[_motion], _rise, RISE_SECONDS).set_trans(Tween.TRANS_QUAD)
	opened.emit()
