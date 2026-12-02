class_name BlastWind
extends Node
## Vento de uma explosão: a cada quadro conta aos shaders das plantas (blast_wind.gdshaderinc) o
## centro, o alcance e a idade da onda de choque; grama, flores, moitas e copas deitam para fora
## quando ela passa e balançam até parar. O nó some quando tudo se acalma.
# ponytail: um vento por vez (o da última explosão); virar uma lista no shader se duas explosões ao
# mesmo tempo um dia se notarem.

const SOURCE_NAME: StringName = &"blast_wind"
const TIMING_NAME: StringName = &"blast_wind_timing"
## Depois de a onda chegar ao alcance, o balanço ainda leva isto para sumir (s).
const CALM_SECONDS: float = 6.5

var _center: Vector3
var _reach: float
var _seconds: float
var _strength: float
var _age: float = 0.0


func _init(center: Vector3, reach: float, seconds: float, strength: float) -> void:
	_center = center
	_reach = reach
	_seconds = seconds
	_strength = strength


func _process(delta: float) -> void:
	_age += delta

	if _age > _seconds + CALM_SECONDS:
		queue_free()

	_send(_reach)


func _exit_tree() -> void:
	_send(0.0)


func _send(reach: float) -> void:
	RenderingServer.global_shader_parameter_set(
		SOURCE_NAME, Vector4(_center.x, _center.y, _center.z, reach)
	)
	RenderingServer.global_shader_parameter_set(
		TIMING_NAME, Vector4(_age, _seconds, _strength, 0.0)
	)
