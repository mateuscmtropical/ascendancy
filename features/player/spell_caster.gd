class_name SpellCaster
extends Node
## Põe o corpo do jogador nos gestos das magias de carga (tools_src/build_combat_animations.py,
## CAST_CLIPS): a carga leva da guarda à pose armada, um laço a segura tremendo, e soltar dispara
## o gesto, que chega ao golpe no instante em que a magia sai (o silêncio da explosão, a varrida
## do corte, o empurrão da bola de fogo). O jogador não anda lançando (PlayerController planta os
## pés e vira para a mira), então o corpo todo entra no clipe; se ainda desliza ou cai, só o tronco
## (UpperBodyOverlay).
## Por cima dos clipes, a força do corpo (CastTension: ombros e tremor crescendo com a carga, o
## coice no golpe) e o coice da câmera (PlayerCamera.kick), os dois do tamanho da carga.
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
## O empurrão das mãos no gesto da explosão (Cast_Explosion_Release).
const PUSH_SECONDS: float = 0.28
## Coice da carga mais fraca; a cheia dá 1.
const WEAKEST_KICK: float = 0.25
## Coice do último círculo fechando.
const COMPLETE_KICK: float = 0.6
## A explosão cheia e o corte riscado seguram o mundo um instante (alguns quadros quase parado).
## Vale para o jogo todo (Engine.time_scale): a física só anda mais devagar, não briga com nada.
const HIT_STOP_SECONDS: float = 0.08
const HIT_STOP_TIME_SCALE: float = 0.05
## Clipes de cada magia, quanto duram a carga e o gesto de soltar e em que instante do gesto o
## golpe sai (o coice).
const EXPLOSION_GESTURE: Dictionary[StringName, Variant] = {
	&"charge": &"combat/Cast_Explosion_Charge",
	&"hold": &"combat/Cast_Explosion_Hold",
	&"release": &"combat/Cast_Explosion_Release",
	&"charge_seconds": 2.5,
	&"release_seconds": 1.15,
	&"strike_seconds": PUSH_SECONDS,
}
const CLEAVE_GESTURE: Dictionary[StringName, Variant] = {
	&"charge": &"combat/Cast_Cleave_Charge",
	&"hold": &"combat/Cast_Cleave_Hold",
	&"release": &"combat/Cast_Cleave_Release",
	&"charge_seconds": 1.5,
	&"release_seconds": 0.95,
	&"strike_seconds": CleaveSpell.SWEEP_SECONDS,
}
## A bola de fogo tem gesto próprio: guarda firme, uma mão espalmada à frente, a outra chega e as
## duas empurram como contra uma parede; soltar empurra de novo e a bola sai no fim do empurrão.
const FIREBALL_GESTURE: Dictionary[StringName, Variant] = {
	&"charge": &"combat/Cast_Fireball_Charge",
	&"hold": &"combat/Cast_Fireball_Hold",
	&"release": &"combat/Cast_Fireball_Release",
	&"charge_seconds": FireballSpell.FULL_CHARGE_SECONDS,
	&"release_seconds": 0.9,
	&"strike_seconds": FireballSpell.THROW_SECONDS,
}

@export var body: CharacterBody3D
@export var model: CharacterModel
@export var explosion_spell: ExplosionSpell
@export var cleave_spell: CleaveSpell
@export var fireball_spell: FireballSpell
@export var camera: PlayerCamera

var _phase: Phase = Phase.IDLE
var _gesture: Dictionary[StringName, Variant] = EXPLOSION_GESTURE
var _spell: Node
## Carga da magia no último quadro antes de soltar (depois de soltar ela já zerou).
var _charge: float = 0.0
var _has_struck: bool = false
## Escala de tempo de antes da parada; NAN = o mundo não está parado.
var _time_scale_before_stop: float = NAN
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
	explosion_spell.charge_started.connect(_frame_explosion)
	explosion_spell.released.connect(_leave_explosion_frame.unbind(1))
	explosion_spell.fizzled.connect(_leave_explosion_frame)
	explosion_spell.aim_locked.connect(_kick_camera.bind(WEAKEST_KICK))
	explosion_spell.all_circles_closed.connect(_kick_camera.bind(COMPLETE_KICK))
	explosion_spell.blasted.connect(_on_explosion_blasted)
	cleave_spell.slashed.connect(_on_cleave_slashed)


func _physics_process(delta: float) -> void:
	_seconds += delta

	if _phase == Phase.RELEASE and _seconds >= _gesture.release_seconds:
		_leave_gesture()

		return

	if _phase == Phase.CHARGE:
		_charge = _spell.charge_ratio()
		model.cast_tension().charge = _charge
	elif not _has_struck and _seconds >= _gesture.strike_seconds:
		_strike()

	_keep_in_gesture(HOLD_BLEND_SECONDS)


func _exit_tree() -> void:
	if not is_nan(_time_scale_before_stop):
		Engine.time_scale = _time_scale_before_stop
		_time_scale_before_stop = NAN


func is_casting() -> bool:
	return _phase != Phase.IDLE


## O ponto da tela por onde a mira passa, em alturas de tela a partir do meio: o do risco do corte.
func aim_offset() -> Vector2:
	return cleave_spell.stroke.middle() if _gesture == CLEAVE_GESTURE else Vector2.ZERO


## O mouse andou motion: enquanto a mira da explosão está solta, para cima e para baixo quem anda é
## o alvo dela. Devolve o que sobra para a câmera.
func take_mouse(motion: Vector2) -> Vector2:
	if not explosion_spell.can_move_target():
		return motion

	explosion_spell.push_target(-motion.y)

	return Vector2(motion.x, 0.0)


## Ponto do mundo para onde as magias miradas (corte, bola de fogo) vão. Devolve para onde o corpo
## vira: ele, ou o alvo da explosão que já travou.
func aim_at(point: Vector3) -> Vector3:
	cleave_spell.aim_at(point)

	if camera != null and cleave_spell.is_charging and cleave_spell.stroke.is_drawn():
		cleave_spell.sight = camera.sight_of(cleave_spell.stroke.ends())

	fireball_spell.aim_at(point)

	if _gesture == EXPLOSION_GESTURE and explosion_spell.locked_target.is_finite():
		return explosion_spell.locked_target

	return point


func _listen_to(spell: Node, gesture: Dictionary[StringName, Variant]) -> void:
	spell.charge_started.connect(_on_charge_started.bind(spell, gesture))
	spell.released.connect(_on_released.bind(gesture))
	spell.fizzled.connect(_on_fizzled.bind(gesture))


func _on_charge_started(spell: Node, gesture: Dictionary[StringName, Variant]) -> void:
	if is_casting():
		_leave_gesture()

	_spell = spell
	_charge = 0.0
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
	_has_struck = false
	model.show_expression(FaceAnimator.Mood.EFFORT, RELEASE_FACE_SECONDS)
	_keep_in_gesture(RELEASE_BLEND_SECONDS)


func _on_fizzled(gesture: Dictionary[StringName, Variant]) -> void:
	if _gesture == gesture and _phase == Phase.CHARGE:
		_leave_gesture()


## O golpe sai: o tronco leva o coice e a câmera abre, do tamanho da carga.
func _strike() -> void:
	var strength: float = lerpf(WEAKEST_KICK, 1.0, _charge)
	var tension: CastTension = model.cast_tension()

	_has_struck = true
	tension.charge = 0.0
	tension.recoil(strength)

	if camera != null:
		camera.kick(strength)


func _frame_explosion() -> void:
	if camera != null:
		camera.frame_cast()


func _leave_explosion_frame() -> void:
	if camera != null:
		camera.leave_cast_frame()


## A mira travou ou a carga encheu: quem joga sente, mesmo com o alvo atrás das árvores.
func _kick_camera(strength: float) -> void:
	if camera != null:
		camera.kick(strength)


func _on_explosion_blasted(impact: Impact) -> void:
	if impact.energy >= ExplosionSpell.MAX_BOOM_ENERGY:
		_stop_the_world(HIT_STOP_SECONDS)


## O mundo fica parado enquanto o quadro de impacto do corte cobre a tela: a lâmina corre depois.
func _on_cleave_slashed(blade: Impact) -> void:
	if cleave_spell.is_decisive(blade.energy):
		_stop_the_world(ImpactFrame.A_SECONDS + ImpactFrame.B_SECONDS)


func _stop_the_world(seconds: float) -> void:
	if not is_nan(_time_scale_before_stop):
		return

	_time_scale_before_stop = Engine.time_scale
	Engine.time_scale = HIT_STOP_TIME_SCALE
	await get_tree().create_timer(seconds, true, false, true).timeout

	if not is_nan(_time_scale_before_stop):
		Engine.time_scale = _time_scale_before_stop
		_time_scale_before_stop = NAN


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
	model.cast_tension().charge = 0.0
	set_physics_process(false)
