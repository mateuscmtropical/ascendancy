class_name WeaponHands
extends Node
## As armas do jogador nas mãos (pelo marcador de pegada de cada glb, art/weapons) e o que muda
## com elas. Uma tecla saca e guarda; armado, o soco corta (três cortes no UnarmedFighter) e o
## chute, segurado, ergue o escudo; postura e passo viram os da espada (clipes melee/). No ar o
## corte vira o mergulho. O corte deixa rastro e, se acerta, o mundo para um instante e a câmera
## treme. Só o equipado no Inventory irmão aparece e se saca; equipar reconstrói o corpo.
## Como no Elden Ring: só com o escudo a direita soca; E + clique esquerdo ou direito põe a espada
## ou o escudo nas duas mãos (a outra arma é guardada) e aí o soco bate com o escudo.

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
const ARMED_ATTACK_BY_ACTION: Dictionary[StringName, UnarmedFighter.Attack] = {
	&"attack_punch": UnarmedFighter.Attack.SLASH,
}
## Só o escudo na mão: a direita soca.
const FIST_ATTACK_BY_ACTION: Dictionary[StringName, UnarmedFighter.Attack] = {
	&"attack_punch": UnarmedFighter.Attack.PUNCH,
}
## O escudo nas duas mãos: o botão do golpe bate com ele.
const BASH_ATTACK_BY_ACTION: Dictionary[StringName, UnarmedFighter.Attack] = {
	&"attack_punch": UnarmedFighter.Attack.BASH,
}
## Os clipes de cada pegada ficam em WeaponPoses; estes nomes seguem aqui para quem já os usa.
const BLOCK_ANIMATION: StringName = WeaponPoses.BLOCK_ANIMATION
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
## At the hand-over a weapon keeps the place and turn it had and slides into its new grip over this
## time: the buckler's boards turned 45 degrees in one frame (the hand reaches it from below).
const SETTLE_SECONDS: float = 0.15
## Drawing and sheathing standing, the knees bend into the reach, deepest at the grab, and straighten as the gesture
## settles (blind review of 2026-12-13: legs frozen, only the arms worked; Elden Ring's equip and unequip bend the
## knees and turn the trunk). BodyAccents.knee_dip at the deepest, and the walking speed (m/s) at which none is left.
## Número do Claude, o dono não escolheu.
const SWITCH_DIP: float = 0.8
const SWITCH_DIP_FADE_SPEED: float = 1.5
## the weapons that hang in a scabbard (WeaponMounts.scabbard)
const SCABBARD_WEAPONS: Array[String] = ["espada_curta", "espada_longa", "adaga"]
## the legs the sheathed sword swings away from (SheathSwing)
const SWING_BONES: Array[StringName] = [&"thigh_l", &"calf_l", &"foot_l"]

## Sem Inventory irmão (corpo solto, em testes), as armas de sempre.
const DEFAULT_WEAPON_BY_SLOT: Dictionary[ItemCatalog.Slot, String] = {
	ItemCatalog.Slot.MAIN_HAND: MAIN_WEAPON,
	ItemCatalog.Slot.OFF_HAND: OFF_WEAPON,
}

## E + clique trocou a pegada: o E que soltar depois não abre a mochila (InventoryScreen zera).
static var grip_combo_used: bool = false

var _model: CharacterModel
var _inventory: Inventory
var _fighter: UnarmedFighter
var _body: Node3D
var _is_armed: bool = false
## Sacando ou guardando pela tecla: o estado que vem quando a mão chega no cabo, e quanto falta
## para isso e para o clipe acabar (tempos do clipe melee/Draw ou melee/Sheathe).
var _switching_to_armed: bool = false
## Golpe apertado no meio do saque: sai quando a mão pega o cabo.
var _attack_after_draw: StringName = &""
var _switch_seconds_left: float = -1.0
var _switch_clip_seconds_left: float = -1.0
var _switch_clip_seconds: float = 1.0
var _switch_grab_seconds: float = 0.0
var _held: Array[Node3D] = []
## A última animação de postura pedida e a que foi mostrada no lugar dela.
var _asked_animation: StringName = &""
var _shown_animation: StringName = &""
var _trail: BladeTrail = BladeTrail.new()
## The power that comes off the blade in use, for the swords that have it (null for the others).
var _energy: BladeEnergy
var _sheath_swing: SheathSwing = SheathSwing.new()
var _is_two_handed: bool = false
var _is_shield_two_handed: bool = false
var _is_guard_shown: bool = false
## A pegada que vale a partir do instante da troca: [espada nas duas mãos, escudo nas duas mãos].
var _grip_after_switch: Array[bool] = [false, false]
## Weapons sliding into their new place: [weapon, local transform it started from, grip transform].
var _settling: Array[Array] = []
var _settle_progress: float = 1.0
## One empty attachment per bone a weapon can hang from: where that bone was after the modifiers
## (the overlay of draw and sheathe) in the last frame; the skeleton's own pose comes before them.
var _anchors: Dictionary[StringName, BoneAttachment3D] = {}


func _init() -> void:
	name = &"WeaponHands"


## Liga as mãos ao corpo e ao lutador.
func setup(model: CharacterModel, fighter: UnarmedFighter) -> void:
	_model = model
	_fighter = fighter
	_body = get_parent() as Node3D
	_inventory = _body.get_node_or_null("Inventory") as Inventory

	if _inventory != null:
		_inventory.equipment_changed.connect(_on_equipment_changed)

	add_child(_trail)


func is_armed() -> bool:
	return _is_armed


func set_armed(should_arm: bool) -> void:
	if should_arm == _is_armed or (should_arm and not _has_weapon()):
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

	if is_switching() or (should_arm and not _has_weapon()):
		return

	_grip_after_switch = [_is_two_handed, _is_shield_two_handed]
	_start_switch(clip, should_arm, WeaponPoses.GRAB_SECONDS_BY_ARMING[should_arm])


## O gesto de trocar uma arma de lugar: ela muda no instante da pegada e o resto do clipe segue.
func _start_switch(clip: StringName, should_arm: bool, grab_seconds: float) -> void:
	_fighter.cancel()
	_fighter.set_blocking(false)
	_attack_after_draw = &""
	_switching_to_armed = should_arm
	_switch_seconds_left = grab_seconds
	_switch_clip_seconds_left = _model.animation_length(clip)
	_switch_clip_seconds = maxf(_switch_clip_seconds_left, 0.001)
	_switch_grab_seconds = grab_seconds
	_model.play_upper_body(clip, 1.0, SWITCH_BLEND_SECONDS, 0.0, true)


## No meio de sacar ou guardar: golpe e escudo esperam.
func is_switching() -> bool:
	return _switch_clip_seconds_left > 0.0


## A lâmina no começo do corte de agora e neste instante (BladeTrail.sweep); vazio fora de um corte.
func blade_sweep() -> PackedVector3Array:
	return _trail.sweep()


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

	var steps: Dictionary = ShieldPoses.BLOCK_STEPS_BY_TWO_HAND[_is_shield_two_handed]

	if _fighter.is_blocking() and steps.has(animation):
		return steps[animation]

	return WeaponPoses.stance_clip(hold(), animation, _weapon_in(ItemCatalog.Slot.MAIN_HAND))


## A pegada de agora: espada e escudo, uma das duas sozinha ou uma delas nas duas mãos.
func hold() -> WeaponPoses.Hold:
	return WeaponPoses.hold_of(_has_sword(), _has_shield(), _is_two_handed, _is_shield_two_handed)


## Quem parou de andar assenta no descanso (o das armas, se armado), já no meio do respiro.
func rest_on(animation: StringName, blend_seconds: float, from_seconds: float) -> void:
	_model.settle_into(animation_for(animation), blend_seconds, from_seconds)


## Quem pousou toca o pouso e segue no descanso, os dois na pegada de agora.
func land_on(landing: StringName, rest: StringName) -> void:
	_model.play_animation_then(clip_for(landing), animation_for(rest), WeaponPoses.LANDING_SPEED)


## Lê um evento de teclado ou mouse; can_attack diz se o corpo pode golpear agora (no chão) e
## can_plunge se pode mergulhar (no ar, a pé).
func take_input(event: InputEvent, can_attack: bool, can_plunge: bool = false) -> void:
	var attacks: Dictionary[StringName, UnarmedFighter.Attack] = _attacks()

	if event.is_action(&"attack_punch"):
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

	# Sem escudo o botão do escudo troca a pegada: uma mão ou as duas no cabo.
	if _is_armed and not _has_shield() and event.is_action_pressed(BLOCK_ACTION):
		_set_grip(not _is_two_handed, false)

	for action in attacks:
		if event.is_action_pressed(action):
			_fighter.request_attack(attacks[action])
			_show_guard()


func _process(delta: float) -> void:
	_advance_switch(delta)
	_advance_settle(delta)

	_sheath_swing.advance(_anchor, delta, is_switching() or _settle_progress < 1.0)
	_model.body_accents().left_arm_out = _sheath_swing.arm_out(
		&"" if is_switching() else _model.current_animation(), delta
	)

	# Entrando nos muros da vila (lojas incluídas) a espada volta à bainha.
	if _is_armed and not is_switching() and PlayerCombat.is_at_peace(get_parent()):
		toggle_drawn()

	# No começo e depois de trocar de corpo (o esqueleto vai embora com as armas) elas voltam ao
	# lugar do estado atual: nas mãos ou guardadas.
	if (_held.is_empty() and _has_weapon()) or not _held.all(is_instance_valid):
		_place_weapons()

	_show_guard()

	if _is_armed and BladeTrail.is_cutting(_fighter):
		_trail.start_cut()
	else:
		_trail.stop_cut()

	if is_instance_valid(_energy):
		_energy.power = BladeEnergy.power_of(_is_sword_in_hand(), _trail.is_cutting_now())


func _advance_switch(delta: float) -> void:
	var was_before_grab: bool = _switch_seconds_left > 0.0

	if not is_switching():
		_model.gesture_dip = 0.0
		return

	_switch_seconds_left -= delta
	_switch_clip_seconds_left -= delta

	# Within half a frame: the countdown and the clip take the same steps, but their sum lands a hair above the
	# grab second and the hand-over fell a frame late, the hand already pulling away (sword 4.4 cm off, measured).
	if was_before_grab and _switch_seconds_left <= 0.5 * delta:
		_is_armed = _switching_to_armed
		_take_grip()
		_attack_after_draw_if_asked()

	if not is_switching():
		_model.stop_upper_body()

	_model.gesture_dip = (
		switch_dip(
			_switch_clip_seconds - _switch_clip_seconds_left,
			_switch_grab_seconds,
			_switch_clip_seconds
		)
		* clampf(1.0 - _ground_speed() / SWITCH_DIP_FADE_SPEED, 0.0, 1.0)
	)


## The knees' bend (BodyAccents.knee_dip) `elapsed` seconds into a draw or a sheathe of `length` seconds whose hand
## takes the weapon at `grab`: down into the reach, deepest at the grab, back up by the end.
static func switch_dip(elapsed: float, grab: float, length: float) -> float:
	if elapsed >= length or elapsed <= 0.0:
		return 0.0

	if elapsed < grab:
		return SWITCH_DIP * smoothstep(0.0, grab, elapsed)

	return SWITCH_DIP * (1.0 - smoothstep(grab, length, elapsed))


func _ground_speed() -> float:
	var mover: CharacterBody3D = _body as CharacterBody3D

	return Vector2(mover.velocity.x, mover.velocity.z).length() if mover != null else 0.0


## Um golpe apertado durante o saque não se perde (em Elden Ring o botão fica guardado até o golpe
## poder sair): espera a mão pegar o cabo e sai dali, cortando o resto do clipe do saque.
func _keep_attack_for_the_draw(event: InputEvent) -> void:
	if not _switching_to_armed or Input.is_action_pressed(GRIP_KEY_ACTION):
		return

	for action in ARMED_ATTACK_BY_ACTION:
		if event.is_action_pressed(action):
			_attack_after_draw = action

	_attack_after_draw_if_asked()


func _attack_after_draw_if_asked() -> void:
	if _attack_after_draw == &"" or not _is_armed or _switch_seconds_left > 0.0:
		return

	_switch_clip_seconds_left = 0.0
	_model.stop_upper_body()
	_fighter.request_attack(ARMED_ATTACK_BY_ACTION[_attack_after_draw])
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

	# Toda troca de arma passa aqui: guardada, a pegada de duas mãos cai; postura e golpes juntos.
	_is_two_handed = _is_two_handed and _is_armed and _allows_two_hands(main_weapon)
	_is_shield_two_handed = (
		_is_shield_two_handed and _is_armed and off_weapon != "" and not _is_two_handed
	)
	_refresh_hold()

	# made ahead of the first hand-over, so they already follow their bones when it comes
	for bone in (
		[MAIN_BONE, OFF_BONE, WeaponMounts.SHEATH_BONE, WeaponMounts.BACK_BONE] + SWING_BONES
	):
		_anchor(bone)

	sword = WeaponMounts.mount_both(
		_model, _held, off_weapon, _is_shield_in_hand(), main_weapon, _is_sword_in_hand()
	)

	_energy = BladeEnergy.of(sword)
	_hang_scabbard(main_weapon, sword if sword != null and not _is_sword_in_hand() else null)

	if sword != null and _is_sword_in_hand():
		_trail.follow(
			sword.find_child(BLADE_BASE_MARKER, true, false),
			sword.find_child(BLADE_TIP_MARKER, true, false)
		)


## The scabbard on the belt for a sword, whether it is in the hand or in the scabbard; the swing moves both.
func _hang_scabbard(main_weapon: String, sheathed: Node3D) -> void:
	var scabbard: BoneAttachment3D

	if not SCABBARD_WEAPONS.has(main_weapon):
		_sheath_swing.follow(null if WeaponMounts.BACK_WEAPONS.has(main_weapon) else sheathed)
		return

	scabbard = WeaponMounts.scabbard(_model, main_weapon)
	_held.append(scabbard)
	_sheath_swing.follow(
		WeaponMounts.weapon_of(scabbard),
		WeaponMounts.SCABBARD_MARKERS[GRIP_MARKER],
		WeaponMounts.SCABBARD_MARKERS[BLADE_TIP_MARKER]
	)

	if sheathed != null:
		_sheath_swing.carry(sheathed)


func is_two_handed() -> bool:
	return _is_two_handed


## Com as duas armas de fora, a que muda de lugar (o escudo vai às costas ou a espada à cintura, ou
## voltam) faz o gesto e troca no instante da pegada, como ao sacar; sem isso a troca é na hora.
func _set_grip(wants_two_hands: bool, is_shield_two_handed: bool) -> void:
	var main_weapon: String = _weapon_in(ItemCatalog.Slot.MAIN_HAND)
	var is_two_handed: bool = wants_two_hands and _allows_two_hands(main_weapon)
	var clip: StringName = WeaponPoses.grip_clip(
		_has_sword() and is_shield_two_handed != _is_shield_two_handed,
		is_shield_two_handed,
		_has_shield() and is_two_handed != _is_two_handed,
		is_two_handed
	)

	_block(false)
	_grip_after_switch = [is_two_handed, is_shield_two_handed]

	if _is_armed and clip != &"":
		_start_switch(clip, true, WeaponPoses.GRAB_SECONDS_BY_GRIP_CLIP[clip])
	else:
		_take_grip()


func _take_grip() -> void:
	var before: Dictionary[String, Transform3D] = {}

	for attachment in _held.filter(_is_weapon):
		var weapon: Node3D = WeaponMounts.weapon_of(attachment)
		before[weapon.scene_file_path] = weapon.global_transform

	_is_two_handed = _grip_after_switch[0]
	_is_shield_two_handed = _grip_after_switch[1]
	_place_weapons()
	_settling.clear()
	_settle_progress = 0.0

	for attachment in _held.filter(_is_weapon):
		_start_settle(attachment as BoneAttachment3D, before)


## A weapon's attachment, not the scabbard's (which never changes place).
func _is_weapon(attachment: Node3D) -> bool:
	return (
		is_instance_valid(attachment)
		and not WeaponMounts.weapon_of(attachment).has_meta(WeaponMounts.SCABBARD_META)
	)


## The weapon starts where it was (read on the bone's pose now, before the attachment follows it).
func _start_settle(attachment: BoneAttachment3D, before: Dictionary[String, Transform3D]) -> void:
	var weapon: Node3D = WeaponMounts.weapon_of(attachment)
	var bone: Transform3D = _anchor(attachment.bone_name).global_transform

	if not before.has(weapon.scene_file_path):
		return

	var start: Transform3D = bone.affine_inverse() * before[weapon.scene_file_path]

	_settling.append([weapon, start, _nearest_look(weapon, start)])
	weapon.transform = start


## The grip transform, or for the buckler (round, its boards the same either way up) the same turned
## half round its face if that is nearer: settling the long way, it spun 135 degrees on the back.
func _nearest_look(weapon: Node3D, start: Transform3D) -> Transform3D:
	var grip: Vector3 = weapon.find_child(GRIP_MARKER, true, false).position
	var half_turn: Transform3D = (
		Transform3D(Basis.IDENTITY, grip)
		* Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO)
		* Transform3D(Basis.IDENTITY, -grip)
	)
	var turned: Transform3D = weapon.transform * half_turn
	var start_turn: Quaternion = start.basis.get_rotation_quaternion()
	var is_buckler: bool = weapon.find_child(BLADE_TIP_MARKER, true, false) == null
	var is_nearer: bool = (
		start_turn.angle_to(turned.basis.get_rotation_quaternion())
		< start_turn.angle_to(weapon.transform.basis.get_rotation_quaternion())
	)

	return turned if is_buckler and is_nearer else weapon.transform


func _anchor(bone: StringName) -> BoneAttachment3D:
	if not is_instance_valid(_anchors.get(bone)):
		_anchors[bone] = BoneAttachment3D.new()
		_anchors[bone].bone_name = bone
		_model.skeleton().add_child(_anchors[bone])

	return _anchors[bone]


func _advance_settle(delta: float) -> void:
	if _settle_progress >= 1.0:
		return

	_settle_progress = minf(_settle_progress + delta / SETTLE_SECONDS, 1.0)

	for entry in _settling.filter(func(item: Array) -> bool: return is_instance_valid(item[0])):
		var weapon: Node3D = entry[0]
		weapon.transform = (entry[1] as Transform3D).interpolate_with(
			entry[2], smoothstep(0.0, 1.0, _settle_progress)
		)


## E + clique (Elden Ring no PC): troca a pegada e saca, se guardada; o clique não golpeia.
func _take_grip_combo(event: InputEvent) -> bool:
	var is_main: bool = event.is_action_pressed(&"attack_punch")
	var is_off: bool = event.is_action_pressed(BLOCK_ACTION)

	if not Input.is_action_pressed(GRIP_KEY_ACTION) or not (is_main or is_off):
		return false

	grip_combo_used = true

	if (is_main and not _has_sword()) or (is_off and not _has_shield()):
		return true

	_set_grip(is_main and not _is_two_handed, is_off and not _is_shield_two_handed)

	if not _is_armed:
		toggle_drawn()

	return true


## Os golpes de cada botão na pegada de agora.
func _attacks() -> Dictionary[StringName, UnarmedFighter.Attack]:
	if not _is_armed:
		return ATTACK_BY_ACTION

	if _is_shield_two_handed:
		return BASH_ATTACK_BY_ACTION

	return ARMED_ATTACK_BY_ACTION if _has_sword() else FIST_ATTACK_BY_ACTION


func _is_sword_in_hand() -> bool:
	return _is_armed and _has_sword() and not _is_shield_two_handed


func _is_shield_in_hand() -> bool:
	return _is_armed and _has_shield() and not _is_two_handed


## A pegada mudou (sacou, guardou, pegou ou largou o escudo, trocou de uma mão para duas): os
## golpes passam a ser os dela e, se o corpo mostra uma postura (não um golpe), a postura também,
## entrando devagar no mesmo ponto do passo.
func _refresh_hold() -> void:
	var shown: StringName = _model.current_animation() if _model else &""
	# Postura ainda não pedida (corpo recém-nascido): a que o corpo toca é a pedida.
	var asked: StringName = _asked_animation if _asked_animation != &"" else shown
	var is_showing_stance: bool = shown != &"" and [_shown_animation, asked].has(shown)
	var held_now: WeaponPoses.Hold = hold()
	var main_weapon: String = _weapon_in(ItemCatalog.Slot.MAIN_HAND)
	var from_seconds: float

	_fighter.is_two_handed = _is_armed and held_now == WeaponPoses.Hold.TWO_HAND
	_fighter.grip_power = WeaponPoses.TWO_HAND_POWER if _fighter.is_two_handed else 1.0
	_fighter.clip_by_move.assign(WeaponPoses.move_clips(held_now, main_weapon) if _is_armed else {})

	if not is_showing_stance or clip_for(asked) == shown:
		return

	from_seconds = _model.animation_phase() * _model.animation_length(clip_for(asked))
	_model.play_animation(animation_for(asked), 1.0, HOLD_BLEND_SECONDS, from_seconds)


## Duas mãos só numa arma de verdade e que tenha cabo para a segunda mão (a adaga não tem).
func _allows_two_hands(main_weapon: String) -> bool:
	return main_weapon != "" and ItemCatalog.allows_two_hands(StringName(main_weapon))


## O nome do glb da arma equipada no lugar, ou vazio se não há.
func _weapon_in(slot: ItemCatalog.Slot) -> String:
	if _inventory == null:
		return DEFAULT_WEAPON_BY_SLOT[slot]

	# O nome do modelo, não o do item: a arma de um chefe (BossPrizes) pode usar o da arma comum.
	return ItemCatalog.info(_inventory.equipped_in(slot)).get("model", "").get_file().get_basename()


func _has_weapon() -> bool:
	return _weapon_in(ItemCatalog.Slot.MAIN_HAND) != "" or _has_shield()


func _has_sword() -> bool:
	return _weapon_in(ItemCatalog.Slot.MAIN_HAND) != ""


func _has_shield() -> bool:
	return _weapon_in(ItemCatalog.Slot.OFF_HAND) != ""


## Equipou ou tirou uma arma: sem arma nenhuma, o herói guarda a mão; senão as peças vão ao lugar.
func _on_equipment_changed() -> void:
	# Como no Elden Ring, trocar o equipamento volta à pegada de uma mão.
	_grip_after_switch = [false, false]
	if not _has_shield():
		_block(false)

	if _is_armed and not _has_weapon():
		set_armed(false)
	else:
		_take_grip()
