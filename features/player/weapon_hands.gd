class_name WeaponHands
extends Node
## As armas do jogador nas mãos e o que muda com elas. Uma tecla saca e guarda a espada curta
## (direita) com o broquel (esquerda), presos nos ossos das mãos pelo marcador de pegada de cada
## glb (art/weapons, tools_src/build_starter_weapons.py). Armado, o botão do soco corta (três
## cortes em sequência no UnarmedFighter) e o do chute, segurado, ergue o escudo; a guarda, o
## descanso e o passo viram os da espada (clipes melee/, tools_src/sword_moves.py). No ar o corte
## vira o mergulho, que acerta o chão no pouso.
## O corte deixa rastro na lâmina e, quando acerta alguma coisa, o mundo para um instante e a câmera
## treme; o mergulho treme sempre. O controlador do jogador passa os eventos e pergunta a animação.
## Só o que está equipado no Inventory irmão aparece no corpo e se saca: sem espada equipada a tecla
## não a saca, e sem arma nenhuma não saca nada. Equipar ou tirar uma arma reconstrói o corpo.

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
## Guardadas, as armas ficam à vista: a espada pende na cintura, do lado esquerdo (de onde a mão
## direita saca), e o broquel vai nas costas. No quadro do corpo (+X a esquerda, +Y para cima,
## +Z a frente): onde fica a pegada a partir do osso, para onde apontam a lâmina e o chato dela e
## para onde o broquel olha.
const SHEATH_BONE: StringName = &"pelvis"
const SHEATH_GRIP_OFFSET: Vector3 = Vector3(0.17, 0.02, 0.06)
const SHEATH_BLADE_DIRECTION: Vector3 = Vector3(0.15, -0.75, -0.64)
const SHEATH_FLAT_DIRECTION: Vector3 = Vector3(1.0, 0.0, 0.0)
const BACK_BONE: StringName = &"spine_03"
const BACK_GRIP_OFFSET: Vector3 = Vector3(0.0, 0.0, -0.17)
const BACK_FACE_DIRECTION: Vector3 = Vector3(0.0, 0.0, -1.0)
const GRIP_MARKER: String = "grip_main"
const BLADE_BASE_MARKER: String = "blade_base"
const BLADE_TIP_MARKER: String = "blade_tip"
const TOGGLE_ACTION: StringName = &"toggle_weapon"
const BLOCK_ACTION: StringName = &"attack_kick"
const ATTACK_BY_ACTION: Dictionary[StringName, UnarmedFighter.Attack] = {
	&"attack_punch": UnarmedFighter.Attack.PUNCH,
	&"attack_kick": UnarmedFighter.Attack.KICK,
}
const ARMED_ATTACK_BY_ACTION: Dictionary[StringName, UnarmedFighter.Attack] = {
	&"attack_punch": UnarmedFighter.Attack.SLASH,
}
## Os clipes de cada pegada ficam em WeaponPoses; estes nomes seguem aqui para quem já os usa.
const BLOCK_ANIMATION: StringName = WeaponPoses.BLOCK_ANIMATION
const DRAW_ANIMATION: StringName = &"melee/Draw"
const SHEATHE_ANIMATION: StringName = &"melee/Sheathe"
const SWITCH_SECONDS_BY_ANIMATION: Dictionary[StringName, float] = {
	DRAW_ANIMATION: WeaponPoses.DRAW_GRAB_SECONDS,
	SHEATHE_ANIMATION: WeaponPoses.SHEATHE_GRAB_SECONDS,
}
## A mão entra no gesto de sacar ou guardar sem tranco (0,08 s cortava o braço para o cabo).
const SWITCH_BLEND_SECONDS: float = 0.18
## Trocar de pegada (uma mão <-> duas, pegar ou largar o escudo): a postura nova entra devagar,
## no mesmo ponto do passo, para a mão ir ao cabo em vez de pular para ele.
const HOLD_BLEND_SECONDS: float = 0.28
const BLOCK_BLEND_SECONDS: float = 0.1
## Quanto o escudo erguido freia o passo: o broquel é leve e não freia (pedido do dono); um escudo
## grande, quando houver, é que pesa.
const BLOCK_SPEED_SCALE: float = 1.0
## Cortando andando com arma pesada o corpo segue, mais devagar (o corte prende os pés antes);
## com arma comum o passo não muda.
const SLASH_WALK_SPEED_SCALE: float = 0.55
## A fita do rastro corre deste tempo antes do acerto até este depois (tempo do clipe).
const TRAIL_LEAD_SECONDS: float = 0.16
const TRAIL_TAIL_SECONDS: float = 0.08
## Corte que acerta: a parada começa um pouco depois do contato (o golpe chega, então o tempo para)
## e é curta, de golpe leve; o tremor é pequeno (golpe comum: 2–3 camadas, ver skill game-feel).
const HIT_STOP_SECONDS: float = 0.07
const HIT_STOP_DELAY_SECONDS: float = 0.03
const HIT_SHAKE: float = 0.22
## O mergulho bate no chão com o peso do corpo: tremor de golpe pesado.
const PLUNGE_SHAKE: float = 0.5

## Sem Inventory irmão (corpo solto, em testes), as armas de sempre.
const DEFAULT_WEAPON_BY_SLOT: Dictionary[ItemCatalog.Slot, String] = {
	ItemCatalog.Slot.MAIN_HAND: MAIN_WEAPON,
	ItemCatalog.Slot.OFF_HAND: OFF_WEAPON,
}

var _model: CharacterModel
var _inventory: Inventory
var _fighter: UnarmedFighter
var _camera: PlayerCamera
var _body: Node3D
var _is_armed: bool = false
## Sacando ou guardando pela tecla: o estado que vem quando a mão chega no cabo, e quanto falta
## para isso e para o clipe acabar (tempos do clipe melee/Draw ou melee/Sheathe).
var _switching_to_armed: bool = false
var _switch_seconds_left: float = -1.0
var _switch_clip_seconds_left: float = -1.0
var _held: Array[Node3D] = []
## A última animação de postura pedida e a que foi mostrada no lugar dela.
var _asked_animation: StringName = &""
var _shown_animation: StringName = &""
var _trail: BladeTrail = BladeTrail.new()
var _is_two_handed: bool = false


func _init() -> void:
	name = &"WeaponHands"


## Liga as mãos ao corpo, ao lutador e à câmera. Ligar antes de quem quebra o cenário no acerto:
## a conferência do acerto vê as peças antes de elas caírem.
func setup(model: CharacterModel, fighter: UnarmedFighter, camera: PlayerCamera) -> void:
	_model = model
	_fighter = fighter
	_camera = camera
	_body = get_parent() as Node3D
	_inventory = _body.get_node_or_null("Inventory") as Inventory

	if _inventory != null:
		_inventory.equipment_changed.connect(_on_equipment_changed)

	_fighter.strike_reached.connect(_on_strike_reached)
	add_child(_trail)


func is_armed() -> bool:
	return _is_armed


func set_armed(should_arm: bool) -> void:
	if should_arm == _is_armed or (should_arm and not _has_sword()):
		return

	_is_armed = should_arm
	_fighter.cancel()
	_fighter.set_blocking(false)
	_model.stop_upper_body()

	_place_weapons()


## A tecla: a mão vai até o cabo na cintura (ou a espada volta à bainha) e a troca acontece no
## quadro em que a mão pega o cabo; o resto do clipe leva a arma à guarda (ou o braço ao lado).
func toggle_drawn() -> void:
	var should_arm: bool = not _is_armed
	var clips: Dictionary[WeaponPoses.Hold, StringName] = (
		WeaponPoses.DRAW_BY_HOLD if should_arm else WeaponPoses.SHEATHE_BY_HOLD
	)
	var clip: StringName = clips[hold()]

	if is_switching() or (should_arm and not _has_sword()):
		return

	_fighter.cancel()
	_fighter.set_blocking(false)
	_switching_to_armed = should_arm
	_switch_seconds_left = (
		WeaponPoses.DRAW_GRAB_SECONDS if should_arm else WeaponPoses.SHEATHE_GRAB_SECONDS
	)
	_switch_clip_seconds_left = _model.animation_length(clip)
	_model.play_upper_body(clip, 1.0, SWITCH_BLEND_SECONDS)


## No meio de sacar ou guardar: golpe e escudo esperam.
func is_switching() -> bool:
	return _switch_clip_seconds_left > 0.0


## Quanto da velocidade do passo os pés levam: nada num golpe que prende os pés.
func ground_speed_scale() -> float:
	var is_slashing: bool = (
		_fighter.is_attacking() and _fighter.current_attack() == UnarmedFighter.Attack.SLASH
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

	if _fighter.is_blocking() and WeaponPoses.BLOCK_CLIP_BY_ANIMATION.has(animation):
		return WeaponPoses.BLOCK_CLIP_BY_ANIMATION[animation]

	return WeaponPoses.stance_clip(hold(), animation)


## A pegada de agora: com escudo, uma mão só ou as duas no cabo.
func hold() -> WeaponPoses.Hold:
	return WeaponPoses.hold_of(_has_shield(), _is_two_handed)


## Quem parou de andar assenta no descanso (o das armas, se armado), já no meio do respiro.
func rest_on(animation: StringName, blend_seconds: float, from_seconds: float) -> void:
	_model.settle_into(animation_for(animation), blend_seconds, from_seconds)


## Quem pousou toca o pouso e segue no descanso, os dois na pegada de agora.
func land_on(landing: StringName, rest: StringName) -> void:
	_model.play_animation_then(clip_for(landing), animation_for(rest))


## Lê um evento de teclado ou mouse; can_attack diz se o corpo pode golpear agora (no chão) e
## can_plunge se pode mergulhar (no ar, a pé).
func take_input(event: InputEvent, can_attack: bool, can_plunge: bool = false) -> void:
	var attacks: Dictionary[StringName, UnarmedFighter.Attack] = (
		ARMED_ATTACK_BY_ACTION if _is_armed else ATTACK_BY_ACTION
	)

	if event.is_echo() or PlayerCombat.is_at_peace(get_parent()):
		return

	if event.is_action_pressed(TOGGLE_ACTION):
		toggle_drawn()

	if is_switching():
		return

	if event.is_action_released(BLOCK_ACTION):
		_block(false)

	if _is_armed and can_plunge and event.is_action_pressed(&"attack_punch"):
		_fighter.request_plunge()

	if not can_attack:
		return

	if _is_armed and _has_shield() and event.is_action_pressed(BLOCK_ACTION):
		_block(true)

	# Sem escudo o botão do escudo troca a pegada: uma mão ou as duas no cabo.
	if _is_armed and not _has_shield() and event.is_action_pressed(BLOCK_ACTION):
		_set_two_handed(not _is_two_handed)

	for action in attacks:
		if event.is_action_pressed(action):
			_fighter.request_attack(attacks[action])


func _process(delta: float) -> void:
	_advance_switch(delta)

	# Entrando nos muros da vila (lojas incluídas) a espada volta à bainha.
	if _is_armed and not is_switching() and PlayerCombat.is_at_peace(get_parent()):
		toggle_drawn()

	# No começo e depois de trocar de corpo (o esqueleto vai embora com as armas) elas voltam ao
	# lugar do estado atual: nas mãos ou guardadas.
	if (_held.is_empty() and _has_weapon()) or not _held.all(is_instance_valid):
		_place_weapons()

	if _is_armed and _is_blade_cutting():
		_trail.start_cut()
	else:
		_trail.stop_cut()


func _advance_switch(delta: float) -> void:
	var was_before_grab: bool = _switch_seconds_left > 0.0

	if not is_switching():
		return

	_switch_seconds_left -= delta
	_switch_clip_seconds_left -= delta

	if was_before_grab and _switch_seconds_left <= 0.0:
		_is_armed = _switching_to_armed
		_place_weapons()

	if not is_switching():
		_model.stop_upper_body()


func _is_blade_cutting() -> bool:
	var move: UnarmedFighter.Move = _fighter.current_move()
	var strike_seconds: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move]
	var from_strike: float = _fighter.move_seconds() - strike_seconds
	var is_slashing: bool = (
		_fighter.is_attacking() and _fighter.current_attack() == UnarmedFighter.Attack.SLASH
	)

	return is_slashing and from_strike >= -TRAIL_LEAD_SECONDS and from_strike <= TRAIL_TAIL_SECONDS


func _block(should_block: bool) -> void:
	if should_block == _fighter.is_blocking():
		return

	_fighter.set_blocking(should_block)
	_swap_step_under_shield()

	if should_block:
		_model.play_upper_body(BLOCK_ANIMATION, 1.0, BLOCK_BLEND_SECONDS)
	else:
		_model.stop_upper_body()


## O escudo subiu ou desceu no meio do passo: a postura não mudou, então ninguém pediria as pernas
## novas. Só troca se o corpo ainda mostra o passo que estas mãos deram por último.
func _swap_step_under_shield() -> void:
	var is_in_step: bool = WeaponPoses.BLOCK_CLIP_BY_ANIMATION.has(_asked_animation)

	if not is_in_step or _model.current_animation() != _shown_animation:
		return

	_model.play_animation(animation_for(_asked_animation))


func _place_weapons() -> void:
	# Trocar de corpo leva o esqueleto e as armas junto: aí não há o que soltar.
	for attachment in _held.filter(is_instance_valid):
		attachment.queue_free()

	_held.clear()
	_trail.follow(null, null)

	var main_weapon: String = _weapon_in(ItemCatalog.Slot.MAIN_HAND)
	var off_weapon: String = _weapon_in(ItemCatalog.Slot.OFF_HAND)
	var sword: Node3D

	# Guardou a espada ou pegou escudo: volta à pegada de uma mão. Toda troca de arma passa por
	# aqui, então a postura e os golpes da pegada nova entram em toda troca.
	_is_two_handed = _is_two_handed and _is_armed and off_weapon == ""
	_refresh_hold()

	if not _is_armed:
		if main_weapon != "":
			_stow(
				main_weapon,
				SHEATH_BONE,
				_facing(SHEATH_BLADE_DIRECTION, SHEATH_FLAT_DIRECTION),
				SHEATH_GRIP_OFFSET
			)

		if off_weapon != "":
			_stow(off_weapon, BACK_BONE, _facing(Vector3.UP, BACK_FACE_DIRECTION), BACK_GRIP_OFFSET)

		return

	if off_weapon != "":
		_hold(off_weapon, OFF_BONE, OFF_GRIP_BASIS, OFF_GRIP_OFFSET)

	if main_weapon == "":
		return

	sword = _hold(main_weapon, MAIN_BONE, MAIN_GRIP_BASIS, MAIN_GRIP_OFFSET)
	_trail.follow(
		sword.find_child(BLADE_BASE_MARKER, true, false),
		sword.find_child(BLADE_TIP_MARKER, true, false)
	)


func is_two_handed() -> bool:
	return _is_two_handed


func _set_two_handed(should_hold: bool) -> void:
	_is_two_handed = should_hold
	_refresh_hold()


## A pegada mudou (sacou, guardou, pegou ou largou o escudo, trocou de uma mão para duas): os
## golpes passam a ser os dela e, se o corpo mostra uma postura (não um golpe), a postura também,
## entrando devagar no mesmo ponto do passo.
func _refresh_hold() -> void:
	var shown: StringName = _model.current_animation() if _model else &""
	# Postura ainda não pedida (corpo recém-nascido): a que o corpo toca é a pedida.
	var asked: StringName = _asked_animation if _asked_animation != &"" else shown
	var is_showing_stance: bool = shown != &"" and [_shown_animation, asked].has(shown)
	var held_now: WeaponPoses.Hold = hold()
	var from_seconds: float

	_fighter.is_two_handed = _is_armed and held_now == WeaponPoses.Hold.TWO_HAND
	_fighter.grip_power = WeaponPoses.TWO_HAND_POWER if _fighter.is_two_handed else 1.0
	_fighter.clip_by_move.assign(WeaponPoses.MOVE_CLIPS_BY_HOLD[held_now] if _is_armed else {})

	if not is_showing_stance or clip_for(asked) == shown:
		return

	from_seconds = _model.animation_phase() * _model.animation_length(clip_for(asked))
	_model.play_animation(animation_for(asked), 1.0, HOLD_BLEND_SECONDS, from_seconds)


## O nome do glb da arma equipada no lugar, ou vazio se não há.
func _weapon_in(slot: ItemCatalog.Slot) -> String:
	if _inventory == null:
		return DEFAULT_WEAPON_BY_SLOT[slot]

	return String(_inventory.equipped_in(slot))


func _has_weapon() -> bool:
	return _weapon_in(ItemCatalog.Slot.MAIN_HAND) != "" or _has_shield()


## Sacar pede a espada: só o broquel na mão faria o corte sem lâmina.
func _has_sword() -> bool:
	return _weapon_in(ItemCatalog.Slot.MAIN_HAND) != ""


func _has_shield() -> bool:
	return _weapon_in(ItemCatalog.Slot.OFF_HAND) != ""


## Equipou ou tirou uma arma: sem a espada, o herói guarda a mão; senão as peças vão ao lugar certo.
func _on_equipment_changed() -> void:
	if not _has_shield():
		_block(false)

	if _is_armed and not _has_sword():
		set_armed(false)
	else:
		_place_weapons()


## Eixos da arma no quadro do corpo: +Y para `up` e +Z o mais perto de `face` em ângulo reto.
func _facing(up: Vector3, face: Vector3) -> Basis:
	var y: Vector3 = up.normalized()
	var z: Vector3 = (face - y * y.dot(face)).normalized()

	return Basis(y.cross(z), y, z)


## Guarda a arma no osso: a pegada a `offset` do osso e os eixos `basis`, ambos no quadro do corpo
## parado (o osso de descanso leva ao quadro dele; daí a arma segue o osso que a animação mexe).
func _stow(weapon_name: String, bone: StringName, basis: Basis, offset: Vector3) -> void:
	var skeleton: Skeleton3D = _model.skeleton()
	var rest: Transform3D = skeleton.get_bone_global_rest(skeleton.find_bone(bone))
	var to_body: Transform3D = _model.global_transform.affine_inverse() * skeleton.global_transform
	var weapon: Node3D = _hold(weapon_name, bone, Basis.IDENTITY, Vector3.ZERO)
	var grip: Vector3 = weapon.find_child(GRIP_MARKER, true, false).position
	var at: Vector3 = to_body * rest.origin + offset

	weapon.transform = (
		rest.affine_inverse() * to_body.affine_inverse() * Transform3D(basis, at - basis * grip)
	)


## Prende a arma no osso pela pegada: o marcador de pegada cai no ponto da mão.
func _hold(weapon_name: String, bone: StringName, grip_basis: Basis, offset: Vector3) -> Node3D:
	var attachment: BoneAttachment3D = BoneAttachment3D.new()
	var weapon: Node3D = (load(WEAPON_PATH % weapon_name) as PackedScene).instantiate()
	var grip: Node3D = weapon.find_child(GRIP_MARKER, true, false)

	attachment.bone_name = bone
	_model.skeleton().add_child(attachment)
	weapon.basis = grip_basis
	weapon.position = offset - weapon.basis * grip.position
	attachment.add_child(weapon)
	_held.append(attachment)

	return weapon


## Só o corte que encontra alguma coisa para o mundo e treme a câmera: golpe no ar não.
func _on_strike_reached(move: UnarmedFighter.Move) -> void:
	var impact: Impact
	var is_slash: bool = _fighter.current_attack() == UnarmedFighter.Attack.SLASH

	if not _is_armed or not is_slash:
		return

	impact = _fighter.impact_of(move, _body.global_position, _model.global_basis.z)

	if move == UnarmedFighter.Move.SLASH_PLUNGE:
		_shake_on_hit(PLUNGE_SHAKE)

		return

	if Destruction.find_pieces_in_reach(impact, _body.get_world_3d()).is_empty():
		return

	_shake_on_hit(HIT_SHAKE)


func _shake_on_hit(shake: float) -> void:
	HitStop.stop(get_tree(), HIT_STOP_SECONDS, HIT_STOP_DELAY_SECONDS)

	if _camera != null:
		_camera.shake(shake)
