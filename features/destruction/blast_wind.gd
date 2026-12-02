class_name BlastWind
extends Node
## Vento de uma explosão: a cada quadro conta aos shaders das plantas (blast_wind.gdshaderinc) o
## centro, o alcance e a idade da onda de choque; grama, flores, moitas e copas deitam para fora
## quando ela passa e balançam até parar. Quem ouve sente a onda passar (PASS_SOUND) no instante em
## que ela chega nele. O nó some quando tudo se acalma.
# ponytail: um vento por vez (o da última explosão); virar uma lista no shader se duas explosões ao
# mesmo tempo um dia se notarem.

const SOURCE_NAME: StringName = &"blast_wind"
const TIMING_NAME: StringName = &"blast_wind_timing"
## Depois de a onda chegar ao alcance, o balanço ainda leva isto para sumir (s).
const CALM_SECONDS: float = 6.5
const PASS_SOUND: AudioStream = preload("res://art/audio/storm/shock_pass.wav")
const PASS_DB: float = 2.0

var _center: Vector3
var _reach: float
var _seconds: float
var _strength: float
var _age: float = 0.0
var _has_passed: bool = false


func _init(center: Vector3, reach: float, seconds: float, strength: float) -> void:
	_center = center
	_reach = reach
	_seconds = seconds
	_strength = strength


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()

	_age += delta

	if camera != null and not _has_passed:
		_pass_by(_center.distance_to(camera.global_position))

	if _age > _seconds + CALM_SECONDS:
		queue_free()

	_send(_reach)


func _exit_tree() -> void:
	_send(0.0)


## Segundo em que a frente da onda chega a distance metros (a conta de blast_wind.gdshaderinc).
static func arrival_for(distance: float, reach: float, seconds: float) -> float:
	return seconds * (1.0 - sqrt(1.0 - clampf(distance / reach, 0.0, 1.0)))


func _pass_by(distance: float) -> void:
	var player: AudioStreamPlayer

	if distance >= _reach or _age < arrival_for(distance, _reach, _seconds):
		return

	_has_passed = true
	player = AudioStreamPlayer.new()
	player.stream = PASS_SOUND
	player.volume_db = PASS_DB + linear_to_db(_strength * (1.0 - distance / _reach))
	player.bus = ExplosionHearing.boom_bus()
	add_child(player)
	player.play()


func _send(reach: float) -> void:
	RenderingServer.global_shader_parameter_set(
		SOURCE_NAME, Vector4(_center.x, _center.y, _center.z, reach)
	)
	RenderingServer.global_shader_parameter_set(
		TIMING_NAME, Vector4(_age, _seconds, _strength, 0.0)
	)
