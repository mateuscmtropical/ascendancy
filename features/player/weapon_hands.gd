class_name WeaponHands
extends Node
## As armas do jogador nas mãos (pelo marcador de pegada de cada glb, art/weapons) e o que muda
## com elas. Uma tecla saca e guarda; armado, o soco corta (três cortes no UnarmedFighter) e o
## chute, segurado, ergue o escudo; postura e passo viram os da espada (clipes melee/). No ar o
## corte vira o mergulho. O corte deixa rastro e, se acerta, o mundo para um instante e a câmera
## treme. Só o equipado no Inventory irmão aparece e se saca; equipar reconstrói o corpo.
## Como no Elden Ring: só com o escudo a direita soca; E + clique esquerdo ou direito põe a espada
## ou o escudo nas duas mãos (a outra arma é guardada) e aí o soco bate com o escudo.
## Uma arma em cada mão (P50, o power stance do Elden Ring): o botão do escudo bate com as duas
## juntas se são do mesmo tipo, ou só com a da esquerda; não há defesa.

const WEAPON_PATH: String = "res://art/weapons/%s.glb"
const MAIN_WEAPON: String = "espada_curta"
const OFF_WEAPON: String = "broquel"
const MAIN_BONE: StringName = &"hand_r"
const OFF_BONE: StringName = &"hand_l"
## Eixos da arma no quadro do osso da mão: a lâmina (+Y da arma) é o +Z do osso e a frente do
## broquel (+Z da arma) o -X dele. Os clipes melee/ viram a mão para a arma apontar aonde a pose
## manda (tools_src/sword_rig.py) e os do KayKit levam a mão pelo osso handslot, de mesmos eixos.
const MAIN_GRIP_BASIS: Basis = Basis(
	Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0)
)
const MAIN_GRIP_OFFSET: Vector3 = Vector3(-0.02, 0.08, 0.0)
const OFF_GRIP_BASIS: Basis = Basis(
	Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0)
)
const OFF_GRIP_OFFSET: Vector3 = Vector3(0.02, 0.08, 0.0)
const GRIP_MARKER: String = "grip_main"
const BLADE_BASE_MARKER: String = "blade_base"
const BLADE_TIP_MARKER: String = "blade_tip"
const TOGGLE_ACTION: StringName = &"toggle_weapon"
const BLOCK_ACTION: StringName = &"attack_kick"
const GRIP_KEY_ACTION: StringName = &"inventory"
const ATTACK_BY_ACTION: Dictionary[StringName, UnarmedFighter.Attack] = {
	&"attack_punch": UnarmedFighter.Attack.PUNCH,
	&"attack_kick": UnarmedFighter.Attack.KICK,
}
## With the weapons out, what each button does in each hold (with one in the left: _dual_attacks).
## The shield alone: the right hand punches. The shield in both hands: the blow is a bash with it.
const ARMED_ATTACKS_BY_HOLD: Dictionary[WeaponPoses.Hold, Dictionary] = {
	WeaponPoses.Hold.SHIELD: {&"attack_punch": UnarmedFighter.Attack.SLASH},
	WeaponPoses.Hold.FREE: {&"attack_punch": UnarmedFighter.Attack.SLASH},
	WeaponPoses.Hold.TWO_HAND: {&"attack_punch": UnarmedFighter.Attack.SLASH},
	WeaponPoses.Hold.SHIELD_ONLY: {&"attack_punch": UnarmedFighter.Attack.PUNCH},
	WeaponPoses.Hold.SHIELD_TWO_HAND: {&"attack_punch": UnarmedFighter.Attack.BASH},
}
## Os clipes de cada pegada ficam em WeaponPoses; estes nomes seguem aqui para quem já os usa.
const BLOCK_ANIMATION: StringName = WeaponPoses.BLOCK_ANIMATION
## Trocar de pegada (uma mão <-> duas, pegar ou largar o escudo): a postura nova entra devagar,
## no mesmo ponto do passo, para a mão ir ao cabo em vez de pular; sacar e guardar, em draw_blend.
const HOLD_BLEND_SECONDS: float = 0.28
const BLOCK_BLEND_SECONDS: float = 0.1
## Quanto o escudo erguido freia o passo: o broquel é leve e não freia (pedido do dono); um escudo
## grande, quando houver, é que pesa.
const BLOCK_SPEED_SCALE: float = 1.0
## Cortando andando com arma pesada o corpo segue, mais devagar (o corte prende os pés antes);
## com arma comum o passo não muda.
const SLASH_WALK_SPEED_SCALE: float = 0.55
## the weapons that hang in a scabbard (WeaponMounts.scabbard)
const SCABBARD_WEAPONS: Array[String] = [
	"espada_curta", "espada_longa", "adaga", "espada_do_brejo", "espada_do_capitao"
]

## E + clique trocou a pegada: o E que soltar depois não abre a mochila (InventoryScreen zera).
static var grip_combo_used: bool = false

var _model: CharacterModel
var _gear: HandGear = HandGear.new()
var _switch: SwitchGesture = SwitchGesture.new()
var _fighter: UnarmedFighter
var _body: Node3D
var _is_armed: bool = false
## Sacando ou guardando pela tecla: o estado que vem quando a mão chega no cabo.
var _switching_to_armed: bool = false
## Golpe apertado no meio do saque: sai quando a mão pega o cabo.
var _attack_after_draw: StringName = &""
## A última animação de postura pedida e a que foi mostrada no lugar dela.
var _asked_animation: StringName = &""
var _shown_animation: StringName = &""
var _is_two_handed: bool = false
var _is_shield_two_handed: bool = false
var _is_guard_shown: bool = false
## A pegada que vale a partir do instante da troca: [espada nas duas mãos, escudo nas duas mãos].
var _grip_after_switch: Array[bool] = [false, false]
var _carried: CarriedWeapons = CarriedWeapons.new()


func _init() -> void:
	name = &"WeaponHands"


## Liga as mãos ao corpo e ao lutador.
func setup(model: CharacterModel, fighter: UnarmedFighter) -> void:
	_model = model
	_fighter = fighter
	_fighter.arc_changed.connect(_cut)
	_fighter.move_finished.connect(_cut.bind(false))
	_fighter.move_started.connect(_cut.bind(false).unbind(1))
	_body = get_parent() as Node3D
	_gear.inventory = _body.get_node_or_null("Inventory") as Inventory

	if _gear.inventory != null:
		_gear.inventory.equipment_changed.connect(_on_equipment_changed)

	_switch.grabbed.connect(_on_weapon_grabbed)
	_carried.setup(model)
	add_child(_carried)


func is_armed() -> bool:
	return _is_armed


func set_armed(should_arm: bool) -> void:
	if should_arm == _is_armed or (should_arm and not _gear.has_any()):
		return

	_is_armed = should_arm
	_fighter.cancel()
	_fighter.set_blocking(false)
	_model.stop_upper_body()

	_place_weapons(_model.draw_blend)


## A tecla: a mão vai até o cabo na cintura (ou a espada volta à bainha) e a troca acontece no
## quadro em que a mão pega o cabo; o resto do clipe leva a arma à guarda (ou o braço ao lado).
func toggle_drawn() -> void:
	var should_arm: bool = not _is_armed
	var clips: Dictionary[WeaponPoses.Hold, StringName] = (
		WeaponPoses.DRAW_BY_HOLD if should_arm else WeaponPoses.SHEATHE_BY_HOLD
	)
	var clip: StringName = clips[hold()]

	if is_switching() or (should_arm and not _gear.has_any()):
		return

	_grip_after_switch = [_is_two_handed, _is_shield_two_handed]
	_start_switch(clip, should_arm, WeaponPoses.GRAB_SECONDS_BY_ARMING[should_arm])


## O gesto de trocar uma arma de lugar: ela muda no instante da pegada e o resto do clipe segue.
func _start_switch(clip: StringName, should_arm: bool, grab_seconds: float) -> void:
	_fighter.cancel()
	_fighter.set_blocking(false)
	_attack_after_draw = &""
	_switching_to_armed = should_arm
	grab_seconds = BackPoses.grab_seconds(clip, _gear, grab_seconds)
	_switch.start(_model, BackPoses.gesture(clip, _gear, _model.skeleton()), grab_seconds)


## No meio de sacar ou guardar: golpe e escudo esperam.
func is_switching() -> bool:
	return _switch.is_running()


## A lâmina no começo do corte de agora e neste instante (BladeTrail.sweep); vazio fora de um corte.
func blade_sweep() -> PackedVector3Array:
	return _carried.blade_sweep()


## Quanto da velocidade do passo os pés levam: nada num golpe que prende os pés.
func ground_speed_scale() -> float:
	var is_slashing: bool = (
		_fighter.is_attacking() and UnarmedFighter.BLADES_BY_ATTACK.has(_fighter.current_attack())
	)

	if _fighter.holds_feet():
		return 0.0

	if is_slashing and _fighter.wields_heavy_weapon():
		return SLASH_WALK_SPEED_SCALE

	return BLOCK_SPEED_SCALE if _fighter.is_blocking() else 1.0


## A animação do corpo para a postura, trocada pela da espada quando armado.
func animation_for(animation: StringName) -> StringName:
	_asked_animation = animation
	_shown_animation = clip_for(animation)

	return _shown_animation


## O clipe que a pegada de agora põe no lugar de `animation`, sem guardar o pedido (pulo, pouso).
func clip_for(animation: StringName) -> StringName:
	if not _is_armed:
		return animation

	var steps: Dictionary = ShieldPoses.BLOCK_STEPS_BY_TWO_HAND[_is_shield_two_handed]

	if _fighter.is_blocking() and steps.has(animation):
		return steps[animation]

	return WeaponPoses.stance_clip(hold(), animation, _gear.main_weapon())


## A pegada de agora: espada e escudo, uma das duas sozinha, uma delas nas duas mãos ou duas armas.
func hold() -> WeaponPoses.Hold:
	return WeaponPoses.hold_of(
		_gear.has_main(),
		_gear.has_shield(),
		_is_two_handed,
		_is_shield_two_handed,
		_gear.has_off_blade()
	)


## Quem parou de andar assenta no descanso (o das armas, se armado), já no meio do respiro.
func rest_on(animation: StringName, blend_seconds: float, from_seconds: float) -> void:
	_model.settle_into(animation_for(animation), blend_seconds, from_seconds)


## Quem pousou toca o pouso e segue no descanso, os dois na pegada de agora.
func land_on(clip: StringName, rest: StringName, blend: float) -> void:
	_model.play_animation_then(
		clip_for(clip), animation_for(rest), WeaponPoses.LAND_SPEED, blend, WeaponPoses.LAND_AT
	)


## Lê um evento de teclado ou mouse; can_attack diz se o corpo pode golpear agora (no chão) e
## can_plunge se pode mergulhar (no ar, a pé).
func take_input(event: InputEvent, can_attack: bool, can_plunge: bool = false) -> void:
	var attacks: Dictionary = _attacks()

	if (
		event.is_action(&"attack_punch")
		or (event.is_action(BLOCK_ACTION) and _gear.has_off_blade())
	):
		_fighter.is_slash_held = event.is_pressed()

	if event.is_echo() or PlayerCombat.is_at_peace(get_parent()):
		return

	if event.is_action_pressed(TOGGLE_ACTION):
		toggle_drawn()

	if is_switching():
		if can_attack:
			_keep_attack_for_the_draw(event)

		return

	if event.is_action_released(BLOCK_ACTION):
		_block(false)

	if _is_sword_in_hand() and can_plunge and event.is_action_pressed(&"attack_punch"):
		_fighter.request_plunge()

	if not can_attack or _take_grip_combo(event):
		return

	if _is_armed and _is_shield_in_hand() and event.is_action_pressed(BLOCK_ACTION):
		_block(true)

	# Sem nada na esquerda o botão do escudo troca a pegada: uma mão ou as duas no cabo.
	if _swaps_grip_with_the_shield_button() and event.is_action_pressed(BLOCK_ACTION):
		_set_grip(not _is_two_handed, false)

	for action: StringName in attacks:
		if event.is_action_pressed(action):
			_fighter.request_attack(attacks[action])
			_show_guard()


func _process(delta: float) -> void:
	if is_switching():
		if not HitFreeze.is_held(get_parent()):
			_switch.advance(delta, _ground_speed())
	else:
		_model.gesture_dip = 0.0

	_carried.advance(delta, is_switching())

	# Entrando nos muros da vila (lojas incluídas) a espada volta à bainha.
	if _is_armed and not is_switching() and PlayerCombat.is_at_peace(get_parent()):
		toggle_drawn()

	# No começo e depois de trocar de corpo (o esqueleto vai embora com as armas) elas voltam ao
	# lugar do estado atual: nas mãos ou guardadas.
	if _gear.has_any() and _carried.are_missing():
		_place_weapons()

	_show_guard()


## O rastro sai da lâmina que bate: a da direita, a da esquerda ou as duas.
func _cut(enabled: bool) -> void:
	_carried.cut(_fighter, _is_armed and enabled)


func _on_weapon_grabbed() -> void:
	var blend: float = _model.draw_blend if _switching_to_armed != _is_armed else HOLD_BLEND_SECONDS
	_is_armed = _switching_to_armed
	_take_grip(blend)
	_attack_after_draw_if_asked()


func _ground_speed() -> float:
	var mover: CharacterBody3D = _body as CharacterBody3D

	return Vector2(mover.velocity.x, mover.velocity.z).length() if mover != null else 0.0


## Um golpe apertado durante o saque não se perde (em Elden Ring o botão fica guardado até o golpe
## poder sair): espera a mão pegar o cabo e sai dali, cortando o resto do clipe do saque.
func _keep_attack_for_the_draw(event: InputEvent) -> void:
	if not _switching_to_armed or Input.is_action_pressed(GRIP_KEY_ACTION):
		return

	for action: StringName in _armed_attacks():
		if event.is_action_pressed(action):
			_attack_after_draw = action

	_attack_after_draw_if_asked()


func _attack_after_draw_if_asked() -> void:
	if _attack_after_draw == &"" or not _is_armed or _switch.is_reaching():
		return

	_switch.stop()

	if _armed_attacks().has(_attack_after_draw):
		_fighter.request_attack(_armed_attacks()[_attack_after_draw])

	_attack_after_draw = &""


func _block(should_block: bool) -> void:
	_fighter.set_blocking(should_block)
	_show_guard()


## Põe no corpo a guarda que o lutador tem agora: erguida, ou aberta por soltar o botão ou por um
## golpe (com o escudo erguido o golpe sai e abre a guarda; acabado ele, ela volta sozinha).
func _show_guard() -> void:
	if _fighter.is_blocking() == _is_guard_shown:
		return

	_is_guard_shown = _fighter.is_blocking()
	_swap_step_under_shield()

	if _is_guard_shown:
		_model.play_upper_body(
			ShieldPoses.BLOCK_BY_TWO_HAND[_is_shield_two_handed], 1.0, BLOCK_BLEND_SECONDS
		)
	else:
		_model.stop_upper_body()


## O escudo subiu ou desceu no meio do passo: a postura não mudou, então ninguém pediria as pernas
## novas. Só troca se o corpo ainda mostra o passo que estas mãos deram por último.
func _swap_step_under_shield() -> void:
	var is_in_step: bool = WeaponPoses.BLOCK_CLIP_BY_ANIMATION.has(_asked_animation)

	if not is_in_step or _model.current_animation() != _shown_animation:
		return

	_model.play_animation(animation_for(_asked_animation), 1.0, _model.stance_blend)


func _place_weapons(blend_seconds: float = HOLD_BLEND_SECONDS) -> void:
	# Toda troca de arma passa aqui: guardada, a pegada de duas mãos cai; postura e golpes juntos.
	_is_two_handed = _is_two_handed and _is_armed and _gear.allows_two_hands()
	_is_shield_two_handed = (
		_is_shield_two_handed and _is_armed and _gear.has_shield() and not _is_two_handed
	)
	_refresh_hold(blend_seconds)
	_carried.place(
		_gear.main_weapon(),
		_is_sword_in_hand(),
		_gear.off_weapon(),
		_is_shield_in_hand() or _is_off_blade_in_hand(),
		_gear.has_shield()
	)
	_cut(BladeTrail.is_cutting(_fighter))


func is_two_handed() -> bool:
	return _is_two_handed


## Com as duas armas de fora, a que muda de lugar (o escudo vai às costas ou a espada à cintura, ou
## voltam) faz o gesto e troca no instante da pegada, como ao sacar; sem isso a troca é na hora.
func _set_grip(wants_two_hands: bool, is_shield_two_handed: bool) -> void:
	var is_two_handed: bool = wants_two_hands and _gear.allows_two_hands()
	var clip: StringName = WeaponPoses.grip_clip(
		_gear.has_main() and is_shield_two_handed != _is_shield_two_handed,
		is_shield_two_handed,
		_gear.off_weapon() != "" and is_two_handed != _is_two_handed,
		is_two_handed
	)

	_block(false)
	_grip_after_switch = [is_two_handed, is_shield_two_handed]

	if _is_armed and clip != &"":
		_start_switch(clip, true, WeaponPoses.GRAB_SECONDS_BY_GRIP_CLIP[clip])
	else:
		_take_grip()


func _take_grip(blend_seconds: float = HOLD_BLEND_SECONDS) -> void:
	_is_two_handed = _grip_after_switch[0]
	_is_shield_two_handed = _grip_after_switch[1]
	_carried.hand_over(_place_weapons.bind(blend_seconds))


## E + clique (Elden Ring no PC): troca a pegada e saca, se guardada; o clique não golpeia.
func _take_grip_combo(event: InputEvent) -> bool:
	var is_main: bool = event.is_action_pressed(&"attack_punch")
	var is_off: bool = event.is_action_pressed(BLOCK_ACTION)

	if not Input.is_action_pressed(GRIP_KEY_ACTION) or not (is_main or is_off):
		return false

	grip_combo_used = true

	if (is_main and not _gear.has_main()) or (is_off and not _gear.has_shield()):
		return true

	_set_grip(is_main and not _is_two_handed, is_off and not _is_shield_two_handed)

	if not _is_armed:
		toggle_drawn()

	return true


## Os golpes de cada botão na pegada de agora.
func _attacks() -> Dictionary:
	return _armed_attacks() if _is_armed else ATTACK_BY_ACTION


func _armed_attacks() -> Dictionary:
	return _dual_attacks() if hold() == WeaponPoses.Hold.DUAL else ARMED_ATTACKS_BY_HOLD[hold()]


## A weapon in the left hand: two of a kind strike together, of two kinds only the left strikes.
func _dual_attacks() -> Dictionary:
	return {
		&"attack_punch":
		UnarmedFighter.Attack.SLASH if _gear.has_main() else UnarmedFighter.Attack.PUNCH,
		BLOCK_ACTION:
		UnarmedFighter.Attack.TWIN if _gear.is_pair() else UnarmedFighter.Attack.OFF_SLASH,
	}


func _swaps_grip_with_the_shield_button() -> bool:
	return _is_armed and not _gear.has_shield() and not _is_off_blade_in_hand()


func _is_sword_in_hand() -> bool:
	return _is_armed and _gear.has_main() and not _is_shield_two_handed


func _is_shield_in_hand() -> bool:
	return _is_armed and _gear.has_shield() and not _is_two_handed


func _is_off_blade_in_hand() -> bool:
	return _is_armed and _gear.has_off_blade() and not _is_two_handed


## A pegada mudou (sacou, guardou, pegou ou largou o escudo, trocou de uma mão para duas): os
## golpes passam a ser os dela e, se o corpo mostra uma postura (não um golpe), a postura também,
## entrando devagar no mesmo ponto do passo.
func _refresh_hold(blend_seconds: float) -> void:
	var shown: StringName = _model.current_animation() if _model else &""
	# Postura ainda não pedida (corpo recém-nascido): a que o corpo toca é a pedida.
	var asked: StringName = _asked_animation if _asked_animation != &"" else shown
	var is_showing_stance: bool = shown != &"" and [_shown_animation, asked].has(shown)
	var held_now: WeaponPoses.Hold = hold()
	var main_weapon: String = _gear.main_weapon()
	var from_seconds: float

	_fighter.is_two_handed = _is_armed and held_now == WeaponPoses.Hold.TWO_HAND
	_fighter.grip_power = WeaponPoses.TWO_HAND_POWER if _fighter.is_two_handed else 1.0
	_fighter.clip_by_move.assign(WeaponPoses.move_clips(held_now, main_weapon) if _is_armed else {})

	if not is_showing_stance or clip_for(asked) == shown:
		return

	from_seconds = _model.animation_phase() * _model.animation_length(clip_for(asked))
	_model.play_animation(animation_for(asked), 1.0, blend_seconds, from_seconds)


## Equipou ou tirou uma arma: sem arma nenhuma, o herói guarda a mão; senão as peças vão ao lugar.
func _on_equipment_changed() -> void:
	# Como no Elden Ring, trocar o equipamento volta à pegada de uma mão.
	_grip_after_switch = [false, false]
	if not _gear.has_shield():
		_block(false)

	if _is_armed and not _gear.has_any():
		set_armed(false)
	else:
		_take_grip()
