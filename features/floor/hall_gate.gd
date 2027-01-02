class_name HallGate
extends Node3D
## Uma grade de ferro da masmorra fechada (KeepHalls), sem alavanca: sobe sozinha, com a corrente
## rangendo, quando caem as armaduras que a guardavam ou quando o herói chega ao trono pelo outro
## lado. Fechada de novo só quando ele sai da masmorra. A da entrada do salão (HallSeals) começa no
## alto e cai atrás do herói.

const PIECE: String = "portcullis"
const RISE: float = 4.9
const RISE_SECONDS: float = 2.4
## O tranco antes de subir.
const JOLT: float = 0.12
const JOLT_SECONDS: float = 0.25
const CHAIN: AudioStream = preload("res://art/audio/creatures/mula_chains.tres")
const GRIND: AudioStream = preload("res://art/audio/break_stone.tres")
const CRASH: AudioStream = preload("res://art/audio/creatures/armor_fall.tres")
const LOUDNESS: float = 700.0
## A queda da que se fecha atrás dele, o tremor da batida e a altura da poeira que ela levanta.
const DROP_SECONDS: float = 0.42
const DROP_SHAKE: float = 0.4
const DROP_DUST: float = 2.2

var is_open: bool = false

var _bars: AnimatableBody3D = AnimatableBody3D.new()
var _look: MeshInstance3D = MeshInstance3D.new()
var _motion: Tween


static func make(kit: DungeonKit, spot: Vector3, turn: float) -> HallGate:
	var gate: HallGate = HallGate.new()

	gate.name = "HallGate"
	gate.position = spot
	gate.rotation_degrees.y = turn
	gate._look.mesh = DungeonKeep.chilled(kit.mesh_of(PIECE))
	gate._bars.name = "Bars"
	gate._bars.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	# Preso à física, o corpo guarda o lugar do mundo: os salões desciam e as grades ficavam no alto.
	gate._bars.sync_to_physics = false
	gate._bars.add_child(gate._look)
	DungeonGate.add_solids(gate._bars, kit.shapes_of(PIECE))
	gate.add_child(gate._bars)

	return gate


func _exit_tree() -> void:
	_stop()


func open() -> void:
	if is_open:
		return

	is_open = true
	_stop()
	# Não é da grade: o cômodo dela para quando sai de vista (HallRoom.show_while), e ela não.
	_motion = get_tree().create_tween()
	_motion.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.tween_property(_bars, "position:y", JOLT, JOLT_SECONDS)
	_motion.tween_interval(JOLT_SECONDS)
	(
		_motion
		. tween_property(_bars, "position:y", RISE, RISE_SECONDS)
		. set_trans(Tween.TRANS_SINE)
		. set_ease(Tween.EASE_IN_OUT)
	)
	Destruction.play_sound_at(CHAIN, global_position, LOUDNESS, self).pitch_scale = 0.8
	Destruction.play_sound_at(GRIND, global_position, LOUDNESS, self).pitch_scale = 0.55


## Volta fechada na hora: ninguém está ali para ver.
func shut() -> void:
	_stop()
	is_open = false
	_bars.position.y = 0.0


## Já no alto, na hora.
func lift() -> void:
	_stop()
	is_open = true
	_bars.position.y = RISE


## Cai de uma vez. O ferro que barra já está no chão quando o que se vê começa a cair: ninguém
## fica debaixo dela.
func slam() -> void:
	if not is_open:
		return

	is_open = false
	_stop()
	_bars.position.y = 0.0
	_look.position.y = RISE
	_motion = get_tree().create_tween()
	_motion.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	(
		_motion
		. tween_property(_look, "position:y", 0.0, DROP_SECONDS)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN)
	)
	_motion.tween_callback(_land)
	Destruction.play_sound_at(CHAIN, global_position, LOUDNESS, self).pitch_scale = 1.25


func height() -> float:
	return _bars.position.y


func _land() -> void:
	FallDust.burst(self, global_position, DROP_DUST, true)
	Destruction.shake_cameras(global_position, DROP_SHAKE, self)
	Destruction.play_sound_at(GRIND, global_position, LOUDNESS, self).pitch_scale = 0.5
	Destruction.play_sound_at(CRASH, global_position, LOUDNESS, self).pitch_scale = 0.62


func _stop() -> void:
	_look.position.y = 0.0

	if _motion != null:
		_motion.kill()
