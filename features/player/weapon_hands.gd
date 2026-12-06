class_name WeaponHands
extends Node
## As armas do jogador nas mãos e o que muda com elas. Uma tecla saca e guarda a espada curta
## (direita) com o broquel (esquerda), presos nos ossos das mãos pelo marcador de pegada de cada
## glb (art/weapons, tools_src/build_starter_weapons.py). Armado, o botão do soco corta (três
## cortes em sequência no UnarmedFighter) e o do chute, segurado, ergue o escudo; a guarda vira a
## da espada (clipes do KayKit, melee/). No ar o corte vira o mergulho, que acerta o chão no pouso.
## O corte deixa rastro na lâmina e, quando acerta alguma coisa, o mundo para um instante e a câmera
## treme; o mergulho treme sempre. O controlador do jogador passa os eventos e pergunta a animação.

const WEAPON_PATH: String = "res://art/weapons/%s.glb"
const MAIN_WEAPON: String = "espada_curta"
const OFF_WEAPON: String = "broquel"
const MAIN_BONE: StringName = &"hand_r"
const OFF_BONE: StringName = &"hand_l"
## Eixos da arma no quadro do osso da mão: os do osso handslot do KayKit na pose T, de onde vêm os
## clipes melee/ (tools_src/build_melee_animations.py, que leva a mão por esse osso). A lâmina
## (+Y da arma) sai do punho para a frente e o broquel (+Z) fica de frente para fora; como a mão
## segue o handslot, a arma gira igual à do KayKit em todo quadro e nunca troca de pegada.
const MAIN_GRIP_BASIS: Basis = Basis(
	Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0)
)
const MAIN_GRIP_OFFSET: Vector3 = Vector3(-0.02, 0.08, 0.0)
const OFF_GRIP_BASIS: Basis = Basis(
	Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0)
)
## O broquel fica um tanto à frente da pegada (-X do osso é a frente dele): colado na mão, o punho e
## o bracelete atravessavam a tábua ao lado da bossa.
const OFF_GRIP_OFFSET: Vector3 = Vector3(-0.025, 0.08, 0.0)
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
## Animações que mudam com a espada na mão.
const ARMED_ANIMATION_BY_ANIMATION: Dictionary[StringName, StringName] = {
	&"combat/Fight_Idle": &"melee/Sword_Idle",
}
## Escudo erguido à frente do peito, espada de lado e joelhos dobrados. Andando, só o tronco segura
## a guarda (as pernas seguem no passo), devagar.
const BLOCK_ANIMATION: StringName = &"melee/Blocking"
const BLOCK_BLEND_SECONDS: float = 0.1
const BLOCK_SPEED_SCALE: float = 0.4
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

var _model: CharacterModel
var _fighter: UnarmedFighter
var _camera: PlayerCamera
var _body: Node3D
var _is_armed: bool = false
var _held: Array[Node3D] = []
var _trail: BladeTrail = BladeTrail.new()


func _init() -> void:
	name = &"WeaponHands"


## Liga as mãos ao corpo, ao lutador e à câmera. Ligar antes de quem quebra o cenário no acerto:
## a conferência do acerto vê as peças antes de elas caírem.
func setup(model: CharacterModel, fighter: UnarmedFighter, camera: PlayerCamera) -> void:
	_model = model
	_fighter = fighter
	_camera = camera
	_body = get_parent() as Node3D
	_fighter.strike_reached.connect(_on_strike_reached)
	add_child(_trail)


func is_armed() -> bool:
	return _is_armed


func set_armed(should_arm: bool) -> void:
	if should_arm == _is_armed:
		return

	_is_armed = should_arm
	_fighter.cancel()
	_fighter.set_blocking(false)
	_model.stop_upper_body()

	if should_arm:
		_draw_weapons()
	else:
		_sheathe_weapons()


## Quanto da velocidade do passo os pés levam: nada num golpe que prende os pés, pouco de escudo.
func ground_speed_scale() -> float:
	if _fighter.holds_feet():
		return 0.0

	return BLOCK_SPEED_SCALE if _fighter.is_blocking() else 1.0


## A animação do corpo para a postura, trocada pela da espada quando armado.
func animation_for(animation: StringName) -> StringName:
	if not _is_armed:
		return animation

	return ARMED_ANIMATION_BY_ANIMATION.get(animation, animation)


## Lê um evento de teclado ou mouse; can_attack diz se o corpo pode golpear agora (no chão) e
## can_plunge se pode mergulhar (no ar, a pé).
func take_input(event: InputEvent, can_attack: bool, can_plunge: bool = false) -> void:
	var attacks: Dictionary[StringName, UnarmedFighter.Attack] = (
		ARMED_ATTACK_BY_ACTION if _is_armed else ATTACK_BY_ACTION
	)

	if event.is_echo():
		return

	if event.is_action_pressed(TOGGLE_ACTION):
		set_armed(not _is_armed)

	if event.is_action_released(BLOCK_ACTION):
		_block(false)

	if _is_armed and can_plunge and event.is_action_pressed(&"attack_punch"):
		_fighter.request_plunge()

	if not can_attack:
		return

	if _is_armed and event.is_action_pressed(BLOCK_ACTION):
		_block(true)

	for action in attacks:
		if event.is_action_pressed(action):
			_fighter.request_attack(attacks[action])


func _process(_delta: float) -> void:
	if _is_armed and _is_blade_cutting():
		_trail.start_cut()
	else:
		_trail.stop_cut()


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

	if should_block:
		_model.play_upper_body(BLOCK_ANIMATION, 1.0, BLOCK_BLEND_SECONDS)
	else:
		_model.stop_upper_body()


func _draw_weapons() -> void:
	var sword: Node3D = _hold(MAIN_WEAPON, MAIN_BONE, MAIN_GRIP_BASIS, MAIN_GRIP_OFFSET)

	_hold(OFF_WEAPON, OFF_BONE, OFF_GRIP_BASIS, OFF_GRIP_OFFSET)
	_trail.follow(
		sword.find_child(BLADE_BASE_MARKER, true, false),
		sword.find_child(BLADE_TIP_MARKER, true, false)
	)


func _sheathe_weapons() -> void:
	# Trocar de corpo leva o esqueleto e as armas junto: aí não há o que soltar.
	for attachment in _held.filter(is_instance_valid):
		attachment.queue_free()

	_held.clear()
	_trail.follow(null, null)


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
