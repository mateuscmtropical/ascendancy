class_name SpellCaster
extends Node
## Põe o corpo do jogador nos gestos das magias de carga (tools_src/build_combat_animations.py,
## CAST_CLIPS): a carga leva da guarda à pose armada, um laço a segura tremendo, e soltar dispara
## o gesto, que chega ao golpe no instante em que a magia sai (o silêncio da explosão, a varrida
## do corte, o empurrão da bola de fogo). O jogador não anda lançando (PlayerController planta os
## pés e vira para a mira), então o corpo todo entra no clipe; se ainda desliza ou cai, só o tronco
## (UpperBodyOverlay).
## Ouve os sinais das magias; não lê teclado. Repassa às magias miradas o ponto da mira (aim_at),
## que o controlador do jogador tira da câmera.

enum Phase { IDLE, CHARGE, RELEASE }

const CHARGE_BLEND_SECONDS: float = 0.2
## O gesto de soltar não pode amolecer na entrada: parte da pose armada, que já é a dele.
const RELEASE_BLEND_SECONDS: float = 0.06
const HOLD_BLEND_SECONDS: float = 0.15
## Abaixo disto o corpo conta como parado e planta os pés.
const STILL_SPEED: float = 0.2
const RELEASE_FACE_SECONDS: float = 0.45
## Clipes de cada magia e quanto duram a carga e o gesto de soltar.
const EXPLOSION_GESTURE: Dictionary[StringName, Variant] = {
	&"charge": &"combat/Cast_Explosion_Charge",
	&"hold": &"combat/Cast_Explosion_Hold",
	&"release": &"combat/Cast_Explosion_Release",
	&"charge_seconds": 2.5,
	&"release_seconds": 1.15,
}
const CLEAVE_GESTURE: Dictionary[StringName, Variant] = {
	&"charge": &"combat/Cast_Cleave_Charge",
	&"hold": &"combat/Cast_Cleave_Hold",
	&"release": &"combat/Cast_Cleave_Release",
	&"charge_seconds": 1.5,
	&"release_seconds": 0.95,
}
## Primeira versão da bola de fogo: o gesto da explosão (as mãos erguidas seguram a bola por cima
## da cabeça e o empurrão dos dois braços a arremessa), com a carga mais curta da bola.
const FIREBALL_GESTURE: Dictionary[StringName, Variant] = {
	&"charge": &"combat/Cast_Explosion_Charge",
	&"hold": &"combat/Cast_Explosion_Hold",
	&"release": &"combat/Cast_Explosion_Release",
	&"charge_seconds": FireballSpell.FULL_CHARGE_SECONDS,
	&"release_seconds": 1.15,
}

@export var body: CharacterBody3D
@export var model: CharacterModel
@export var explosion_spell: ExplosionSpell
@export var cleave_spell: CleaveSpell
@export var fireball_spell: FireballSpell

var _phase: Phase = Phase.IDLE
var _gesture: Dictionary[StringName, Variant] = EXPLOSION_GESTURE
var _seconds: float = 0.0
## O que o corpo tocava antes de entrar no gesto, para onde ele volta.
var _resume_animation: StringName
var _is_on_upper_body: bool = false
## Clipe que o tronco toca andando (passa da carga para o segurar sem parar o passo).
var _upper_body_clip: StringName


func _ready() -> void:
	set_physics_process(false)
	_listen_to(explosion_spell, EXPLOSION_GESTURE)
	_listen_to(cleave_spell, CLEAVE_GESTURE)
	_listen_to(fireball_spell, FIREBALL_GESTURE)


func _physics_process(delta: float) -> void:
	_seconds += delta

	if _phase == Phase.RELEASE and _seconds >= _gesture.release_seconds:
		_leave_gesture()

		return

	_keep_in_gesture(HOLD_BLEND_SECONDS)


func is_casting() -> bool:
	return _phase != Phase.IDLE


## Ponto do mundo para onde as magias miradas (corte, bola de fogo) vão.
func aim_at(point: Vector3) -> void:
	cleave_spell.aim_at(point)
	fireball_spell.aim_at(point)


func _listen_to(spell: Node, gesture: Dictionary[StringName, Variant]) -> void:
	spell.charge_started.connect(_on_charge_started.bind(gesture))
	spell.released.connect(_on_released.bind(gesture))
	spell.fizzled.connect(_on_fizzled.bind(gesture))


func _on_charge_started(gesture: Dictionary[StringName, Variant]) -> void:
	if is_casting():
		_leave_gesture()

	_gesture = gesture
	_phase = Phase.CHARGE
	_seconds = 0.0
	set_physics_process(true)
	_keep_in_gesture(CHARGE_BLEND_SECONDS)


func _on_released(_energy: float, gesture: Dictionary[StringName, Variant]) -> void:
	if _gesture != gesture or _phase != Phase.CHARGE:
		return

	if _is_on_upper_body:
		_is_on_upper_body = false
		model.stop_upper_body()

	_phase = Phase.RELEASE
	_seconds = 0.0
	model.show_expression(FaceAnimator.Mood.EFFORT, RELEASE_FACE_SECONDS)
	_keep_in_gesture(RELEASE_BLEND_SECONDS)


func _on_fizzled(gesture: Dictionary[StringName, Variant]) -> void:
	if _gesture == gesture and _phase == Phase.CHARGE:
		_leave_gesture()


## Clipe em que o gesto está agora: a carga, o laço que segura a pose armada ou o soltar.
func _clip_now() -> StringName:
	if _phase == Phase.RELEASE:
		return _gesture.release

	return _gesture.charge if _seconds < _gesture.charge_seconds else _gesture.hold


func _clip_seconds_now() -> float:
	var is_holding: bool = _phase == Phase.CHARGE and _seconds >= _gesture.charge_seconds

	return _seconds - _gesture.charge_seconds if is_holding else _seconds


## Parado, o corpo todo fica no clipe do gesto (quem anda e para volta para ele do ponto em que
## o gesto está); andando, o controlador já pôs o passo no corpo e o gesto fica só no tronco.
func _keep_in_gesture(blend_seconds: float) -> void:
	var clip: StringName = _clip_now()
	var ground_speed: float = Vector2(body.velocity.x, body.velocity.z).length()
	var is_still: bool = ground_speed < STILL_SPEED and body.is_on_floor()

	if is_still and model.current_animation() != clip:
		_take_body(clip, blend_seconds)

		return

	if not is_still and (not _is_on_upper_body or _upper_body_clip != clip):
		_is_on_upper_body = true
		_upper_body_clip = clip
		model.play_upper_body(clip, 1.0, blend_seconds, _clip_seconds_now())


func _take_body(clip: StringName, blend_seconds: float) -> void:
	if not _owns_body():
		_resume_animation = model.current_animation()

	if _is_on_upper_body:
		_is_on_upper_body = false
		model.stop_upper_body()

	model.play_animation(clip, 1.0, blend_seconds, _clip_seconds_now())


func _owns_body() -> bool:
	var animation: StringName = model.current_animation()
	var clips: Array[StringName] = [_gesture.charge, _gesture.hold, _gesture.release]

	return animation in clips


func _leave_gesture() -> void:
	if _is_on_upper_body:
		model.stop_upper_body()

	if _owns_body():
		model.play_animation(_resume_animation)

	_is_on_upper_body = false
	_phase = Phase.IDLE
	set_physics_process(false)
