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
## que o controlador do jogador tira da câmera, e ao corte o jeito de ver o risco da câmera (view).

enum Phase { IDLE, CHARGE, RELEASE }

const CHARGE_BLEND_SECONDS: float = 0.2
## O gesto de soltar não pode amolecer na entrada: parte da pose armada, que já é a dele.
const RELEASE_BLEND_SECONDS: float = 0.06
const HOLD_BLEND_SECONDS: float = 0.15
## A magia inicial sai em um décimo de segundo: o corpo entra no gesto quase de uma vez.
const FLICK_BLEND_SECONDS: float = 0.05
## Abaixo disto o corpo conta como parado e planta os pés.
const STILL_SPEED: float = 0.2
const RELEASE_FACE_SECONDS: float = 0.45
## O empurrão das mãos no gesto da explosão (Cast_Explosion_Release): a magia sai delas aqui; o
## corpo segura a pose pelo silêncio e só leva o coice com o estrondo (strike_seconds).
const PUSH_SECONDS: float = 0.28
## Coice da carga mais fraca; a cheia dá 1.
const WEAKEST_KICK: float = 0.25
## Coice do último círculo fechando.
const COMPLETE_KICK: float = 0.6
## Clipes de cada magia, quanto duram a carga e o gesto de soltar e em que instante do gesto o
## golpe sai (o coice).
const EXPLOSION_GESTURE: Dictionary[StringName, Variant] = {
	&"charge": &"combat/Cast_Explosion_Charge",
	&"hold": &"combat/Cast_Explosion_Hold",
	&"release": &"combat/Cast_Explosion_Release",
	&"charge_seconds": 2.5,
	&"release_seconds": 1.45,
	&"strike_seconds": ExplosionSpell.HUSH_SECONDS,
}
## O dragão carrega como a explosão, mas sai do portal logo: o mesmo empurrão sem segurar a pose, e
## o coice quando ele aparece.
const DRAGON_GESTURE: Dictionary[StringName, Variant] = {
	&"charge": EXPLOSION_GESTURE.charge,
	&"hold": EXPLOSION_GESTURE.hold,
	&"release": &"combat/Cast_Dragon_Release",
	&"charge_seconds": EXPLOSION_GESTURE.charge_seconds,
	&"release_seconds": 1.15,
	&"strike_seconds": DragonClock.EXIT_FROM,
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
@export var dragon_spell: DragonSpell
@export var camera: PlayerCamera
@export var drone: AimDrone
@export var dodge: PlayerDodge
@export var stagger: PlayerStagger

var _phase: Phase = Phase.IDLE
var _gesture: Dictionary[StringName, Variant] = EXPLOSION_GESTURE
var _spell: Node
## Carga da magia no último quadro antes de soltar (depois de soltar ela já zerou).
var _charge: float = 0.0
var _has_struck: bool = false
var _seconds: float = 0.0
## O que o corpo tocava antes de entrar no gesto, para onde ele volta.
var _resume_animation: StringName
var _is_on_upper_body: bool = false
## Clipe que o tronco toca andando (passa da carga para o segurar sem parar o passo).
var _upper_body_clip: StringName
## O inimigo à frente para quem a magia inicial vira sem trava (turn_to).
var _foe: Node3D


func _ready() -> void:
	set_physics_process(false)
	_listen_to(explosion_spell, EXPLOSION_GESTURE)
	_listen_to(cleave_spell, CLEAVE_GESTURE)
	_listen_to(fireball_spell, FIREBALL_GESTURE)
	_listen_to(dragon_spell, DRAGON_GESTURE)
	explosion_spell.aim_locked.connect(_kick_camera.bind(WEAKEST_KICK))
	explosion_spell.all_circles_closed.connect(_kick_camera.bind(COMPLETE_KICK))
	explosion_spell.blasted.connect(_on_area_blasted)
	dragon_spell.blasted.connect(_on_area_blasted)
	cleave_spell.slashed.connect(_on_cleave_slashed)

	dodge.rolled.connect(give_body_up)
	stagger.staggered.connect(give_body_up.unbind(1))

	if camera != null:
		cleave_spell.view = camera.sight_of


func _physics_process(delta: float) -> void:
	if HitFreeze.is_held(model.get_parent()):
		return
	_seconds += delta

	if _phase == Phase.RELEASE and _seconds >= _gesture.release_seconds:
		_leave_gesture()

		return

	if _phase == Phase.CHARGE:
		_charge = _spell.charge_ratio()
		model.cast_tension().charge = minf(_charge, 1.0)
	elif not _has_struck and _seconds >= _gesture.strike_seconds:
		_strike()

	_keep_in_gesture(HOLD_BLEND_SECONDS)


func _exit_tree() -> void:
	HitStop.release()


func is_casting() -> bool:
	return _phase != Phase.IDLE


## Lançando magia de carga os pés ficam plantados; nas iniciais (flick) o corpo segue andando.
func plants_feet() -> bool:
	return is_casting() and not _is_flick()


## O gesto de uma magia inicial (QuickCast): sem carga, direto ao soltar, do corpo todo parado e só
## do tronco andando ou no ar.
func flick(
	spell: QuickSpell, clip: StringName, strike_seconds: float, gesture_seconds: float
) -> void:
	_enter_quick(spell, clip, Phase.RELEASE, strike_seconds, gesture_seconds)


## A mão de uma magia inicial armada, com a magia nela, até soltar (flick) ou desistir.
func hold(spell: QuickSpell, clip: StringName) -> void:
	_enter_quick(spell, clip, Phase.CHARGE, 0.0, 0.0)


func _enter_quick(
	spell: QuickSpell, clip: StringName, phase: Phase, strike_seconds: float, seconds: float
) -> void:
	var gesture: Dictionary[StringName, Variant] = {
		&"charge": clip,
		&"hold": clip,
		&"release": clip,
		&"charge_seconds": 0.0,
		&"release_seconds": seconds,
		&"strike_seconds": strike_seconds,
		&"kick": spell.power.kick,
	}

	var before: StringName = _resume_animation if _owns_body() else &""

	_spell = spell
	_gesture = gesture
	_phase = phase
	_seconds = 0.0
	_has_struck = false
	_upper_body_clip = &""
	set_physics_process(true)
	_keep_in_gesture(FLICK_BLEND_SECONDS)

	# Uma magia atrás da outra: o corpo volta à pose de antes da primeira.
	if not before.is_empty():
		_resume_animation = before


## A magia de antes já saiu da mão: outra pode vir em cima do resto do gesto.
func can_chain() -> bool:
	return _phase == Phase.IDLE or (_phase == Phase.RELEASE and _has_struck)


## Outro golpe já tem o corpo: o gesto acaba sem levar o corpo de volta à pose de antes.
func hand_over() -> void:
	_drop_upper_body()
	_phase = Phase.IDLE
	set_physics_process(false)


## Lançando uma magia inicial agora (ou com ela na mão), e o corpo ainda vira para a mira (até a
## hora de encadear).
func is_flicking() -> bool:
	if not _is_flick() or not is_casting():
		return false

	return _phase == Phase.CHARGE or _seconds < (_spell as QuickSpell).gesture().chain_seconds


## Quanto do passo sobra lançando a magia inicial de agora (o arco puxado anda devagar).
func pace() -> float:
	return (_spell as QuickSpell).walk_pace if is_flicking() else 1.0


## Sem trava, a magia inicial de agora vai atrás deste (o inimigo à frente do corpo); null, da mira.
func turn_to(foe: Node3D) -> void:
	_foe = foe


## A mão ganhou força (um nível da carga): a câmera e o tronco sentem.
func jolt(strength: float) -> void:
	model.cast_tension().recoil(strength)
	_kick_camera(strength)


func _is_flick() -> bool:
	return is_instance_valid(_spell) and _spell is QuickSpell


## A rolagem, o empurrão, a queda, a montaria ou o teletransporte levou o corpo: o gesto de soltar
## acaba ali. A magia já saiu e segue sozinha.
func give_body_up() -> void:
	if _phase == Phase.RELEASE or (_phase == Phase.CHARGE and _is_flick()):
		_leave_gesture()


## O ponto da tela por onde a mira passa, em alturas de tela a partir do meio: o do risco do corte.
func aim_offset() -> Vector2:
	return cleave_spell.stroke.middle() if _gesture == CLEAVE_GESTURE else Vector2.ZERO


## O mouse andou motion: enquanto a mira da magia de área está solta, quem anda é o alvo dela.
## Devolve o que sobra para a câmera.
func take_mouse(motion: Vector2) -> Vector2:
	var area: AreaSpell = _spell as AreaSpell

	if drone == null or area == null or not area.can_move_target():
		return motion

	drone.drag(motion)

	return Vector2.ZERO


## Ponto do mundo para onde as magias miradas (corte, bola de fogo) vão: o do meio da tela, ou o do
## alvo travado (TargetLock irmã), e aí elas curvam de leve atrás dele. Devolve para onde o corpo
## vira: o ponto, ou o alvo da magia de área.
func aim_at(screen_point: Vector3) -> Vector3:
	var lock: TargetLock = get_parent().get_node_or_null(^"TargetLock") as TargetLock
	var locked: Vector3 = lock.aim_point() if lock != null else Vector3.INF
	var point: Vector3 = locked if locked.is_finite() else screen_point
	var target: Node3D = lock.target() if locked.is_finite() else null

	cleave_spell.aim_at(point)
	cleave_spell.aim_body = target
	fireball_spell.aim_at(point)
	fireball_spell.aim_body = target

	if _is_flick():
		if target == null and is_instance_valid(_foe) and _foe.is_in_group(TargetLock.GROUP):
			target = _foe
			point = _foe.global_position + Vector3.UP * SpellTouch.AIM_HEIGHT

		(_spell as QuickSpell).aim_at(point)
		(_spell as QuickSpell).aim_body = target

	return (_spell as AreaSpell).target_now() if _spell is AreaSpell else point


func _listen_to(spell: Node, gesture: Dictionary[StringName, Variant]) -> void:
	spell.charge_started.connect(_on_charge_started.bind(spell, gesture))
	spell.released.connect(_on_released.bind(gesture))
	spell.fizzled.connect(_on_fizzled.bind(gesture))


func _on_charge_started(spell: Node, gesture: Dictionary[StringName, Variant]) -> void:
	if is_casting():
		_leave_gesture()

	if spell == fireball_spell and camera != null:
		camera.holds_aim = true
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

	# Solta no meio da rolagem ou do empurrão, a magia sai sem o gesto.
	if _is_body_taken():
		_leave_gesture()

		return

	_drop_upper_body()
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
	var strength: float = _gesture.get(&"kick", lerpf(WEAKEST_KICK, 1.0, minf(_charge, 1.0)))
	var tension: CastTension = model.cast_tension()

	_has_struck = true
	tension.charge = 0.0
	tension.recoil(strength)

	if camera != null:
		camera.kick(strength)


## A mira travou ou a carga encheu: quem joga sente, mesmo com o alvo atrás das árvores.
func _kick_camera(strength: float) -> void:
	if camera != null:
		camera.kick(strength)


func _on_area_blasted(impact: Impact) -> void:
	if impact.energy >= ExplosionSpell.MAX_BOOM_ENERGY:
		_hold_cast()


## A pose segura o corte decisivo enquanto o quadro de impacto segue.
func _on_cleave_slashed(blade: Impact) -> void:
	if cleave_spell.is_decisive(blade.energy):
		_hold_cast()


func _hold_cast() -> void:
	var player: PlayerController = model.get_parent() as PlayerController
	if player != null:
		var freeze: HitFreeze = player._fighter.freeze
		HitFreeze.hold(
			player, model._animation_player, freeze.attacker_freeze_ms[HitFreeze.Tier.HEAVY]
		)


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

	if _is_body_taken():
		_drop_upper_body()

		return

	if is_still and model.current_animation() != clip:
		_take_body(clip, blend_seconds)

		return

	if not is_still and (not _is_on_upper_body or _upper_body_clip != clip):
		_is_on_upper_body = true
		_upper_body_clip = clip
		model.play_upper_body(clip, 1.0, blend_seconds, _clip_seconds_now())


## Rolando ou empurrado, o corpo é de quem o levou: a carga espera ele voltar.
func _is_body_taken() -> bool:
	return dodge.is_rolling() or stagger.is_staggered()


func _take_body(clip: StringName, blend_seconds: float) -> void:
	if not _owns_body():
		_resume_animation = model.current_animation()

	_drop_upper_body()
	model.play_animation(clip, 1.0, blend_seconds, _clip_seconds_now())


func _owns_body() -> bool:
	var animation: StringName = model.current_animation()
	var clips: Array[StringName] = [_gesture.charge, _gesture.hold, _gesture.release]

	return animation in clips


func _drop_upper_body() -> void:
	if _is_on_upper_body:
		model.stop_upper_body()

	_is_on_upper_body = false


func _leave_gesture() -> void:
	if _spell == fireball_spell and camera != null:
		camera.holds_aim = false
	if _owns_body():
		model.play_animation(_resume_animation, 1.0, model.stance_blend)

	_drop_upper_body()
	_phase = Phase.IDLE
	model.cast_tension().charge = 0.0
	set_physics_process(false)
