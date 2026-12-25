class_name SpireLights
extends Node3D
## As janelas da Agulha: ao anoitecer acendem uma por uma, da porta para cima, e apagam na ordem
## contrária de manhã. A última, o Pavio, só queima depois que alguém leva a chama até lá
## (SpireFlame). Quem sobe com a chama acende as janelas por que passa, de dia ou de noite.
## Números do Claude.

const GLASS: ShaderMaterial = preload("res://art/materials/spire_glass.tres")
const LIT: StringName = &"lit_share"
## As janelas vão até aqui na ordem; o Pavio é 1.
const WINDOWS: float = 0.985
const WICK: float = 1.05
## O Pavio pega quando a noite já está quase fechada.
const WICK_FROM: float = 0.9
const WICK_AT: Vector3 = Vector3(0.0, 92.0, 0.0)
const COLOR: Color = Color(1.0, 0.68, 0.32)
const ENERGY: float = 9.0
const REACH: float = 46.0
## Quanto a luz das janelas anda por segundo.
const PACE: float = 0.16

var is_wick_lit: bool = false

var _day_night: DayNightCycle
var _carried: float = 0.0
var _festive: float = 0.0
var _shown: float = 0.0
var _light: OmniLight3D = OmniLight3D.new()


func _init(day_night: DayNightCycle) -> void:
	name = "SpireLights"
	_day_night = day_night
	_light.position = WICK_AT
	_light.light_color = COLOR
	_light.omni_range = REACH
	_light.light_energy = 0.0
	_light.visible = false
	add_child(_light)
	GLASS.set_shader_parameter(LIT, 0.0)


func _process(delta: float) -> void:
	var night: float = 0.0 if _day_night == null else _day_night.lamp_amount()

	_festive = maxf(_festive - delta, 0.0)
	_shown = move_toward(_shown, wanted(night), PACE * delta * (3.0 if _carried > 0.0 else 1.0))
	show_share(_shown)


## Até que ponto da ordem as janelas devem estar acesas com `night` de noite.
func wanted(night: float) -> float:
	var windows: float = maxf(smoothstep(0.05, 0.95, night), _carried) * WINDOWS

	return WICK if is_wick_lit and (night > WICK_FROM or _festive > 0.0) else windows


func show_share(share: float) -> void:
	var glow: float = smoothstep(0.99, 1.04, share)

	_shown = share
	GLASS.set_shader_parameter(LIT, share)
	_light.visible = glow > 0.0
	_light.light_energy = ENERGY * glow


func carry_to(share: float) -> void:
	_carried = share


## O Pavio pega agora, seja que hora for, e fica aceso pelo menos `seconds`.
func celebrate(seconds: float) -> void:
	is_wick_lit = true
	_carried = 0.0
	_festive = seconds
