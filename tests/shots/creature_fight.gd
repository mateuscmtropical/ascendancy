class_name CreatureFight
extends Node3D
## Luta de balanceamento contra um bando de uma espécie, num chão plano: um piloto simples joga pelo
## jogador (vai até o bicho mais perto e corta com a espada) com uma das táticas de Tactic, e no fim
## emite finished com o placar e o imprime numa linha. A luta acaba no primeiro tombo do jogador,
## com o bando inteiro morto ou em MAX_SECONDS. Argumentos:
## --creature=<nome de SPECIES_BY_NAME>,
## --tactic=sword|guard|magic, --pack=N (padrão: o bando maior da espécie),
## --groups=N (bandos separados, cada um vindo de um lado; padrão 1), --seed=N (outra luta com os
## mesmos números; padrão FIGHT_SEED), --right=<item> e --left=<item> (o que vai em cada mão; com
## uma arma na esquerda o piloto bate com o botão dela).
## Rode com --fixed-fps 60: o passo fixo, sem relógio de parede, e as sementes de FIGHT_SEED dão
## o mesmo placar em toda corrida. Grava com
## --write-movie; sem vídeo, roda headless e só imprime (tools_src/creature_balance.sh roda todas).
## Os testes de balanceamento (tests/unit/test_creature_balance.gd) rodam esta cena num processo
## à parte, com --fixed-fps 60.

signal finished(summary: FightSummary)

## SWORD: só espada, nem escudo nem esquiva. GUARD: espada, escudo no aviso do golpe que vale o
## escudo (BLOCK_WORTH_ENERGY) e esquiva quando cansa ou quando o bicho investe. MAGIC: GUARD e,
## de longe, bola de fogo cheia no bando.
enum Tactic { SWORD, GUARD, MAGIC }

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const CREATURE_ARGUMENT: String = "--creature="
const TACTIC_ARGUMENT: String = "--tactic="
const PACK_ARGUMENT: String = "--pack="
const GROUPS_ARGUMENT: String = "--groups="
const SEED_ARGUMENT: String = "--seed="
const HAND_ARGUMENTS: Dictionary[String, ItemCatalog.Slot] = {
	"--right=": ItemCatalog.Slot.MAIN_HAND,
	"--left=": ItemCatalog.Slot.OFF_HAND,
}
const SPECIES_BY_NAME: Dictionary[String, Creature.Species] = {
	"boar": Creature.Species.BOAR,
	"slime": Creature.Species.SLIME,
	"slime_brute": Creature.Species.SLIME_BRUTE,
	"wolf": Creature.Species.WOLF,
	"goblin_ragged": Creature.Species.GOBLIN_RAGGED,
	"goblin": Creature.Species.GOBLIN,
	"bandit": Creature.Species.BANDIT,
	"pig": Creature.Species.PIG,
	"cow": Creature.Species.COW,
	"horse": Creature.Species.HORSE,
	"zebra": Creature.Species.ZEBRA,
	"living_armor": Creature.Species.LIVING_ARMOR,
	"lockjaw": Creature.Species.LOCKJAW,
	"gloamwing": Creature.Species.GLOAMWING,
	"brinebell": Creature.Species.BRINEBELL,
	"delvemaw": Creature.Species.DELVEMAW,
	"hoarskull": Creature.Species.HOARSKULL,
	"murkcap": Creature.Species.MURKCAP,
}
const TACTIC_BY_NAME: Dictionary[String, Tactic] = {
	"sword": Tactic.SWORD,
	"guard": Tactic.GUARD,
	"magic": Tactic.MAGIC,
}
## Linha com o placar em JSON, para quem roda a luta em outro processo (test_creature_balance).
const DATA_PREFIX: String = "LUTA_DATA "
const ARCHERS: int = 2
## Bicho que não ataca (fazenda) não tem alcance próprio: o piloto corta daqui (mais 0,6 m).
const TAME_REACH: float = 1.2
## Semente do sorteio de cada bicho (mais o número dele): a mesma luta sai igual em toda corrida.
const FIGHT_SEED: int = 1100
const GROUP_DISTANCE: float = 14.0
const GROUP_SPREAD: float = 3.0
## Bandos a mais chegam deste ângulo a mais um do outro, em volta do jogador.
const GROUP_ANGLE: float = PI / 3.0
const MAX_SECONDS: float = 90.0
const SLASH_EVERY_SECONDS: float = 0.4
## Ergue o escudo contra quem avisa o golpe a menos disto.
const THREAT_DISTANCE: float = 3.5
## Golpe mais fraco que isto não vale o escudo (cobra estamina e para o corte): o piloto troca e
## segue cortando, como quem joga contra um bando de slimes.
const BLOCK_WORTH_ENERGY: float = 20.0
const SPRINT_DISTANCE: float = 8.0
## Estamina que o piloto com escudo guarda: abaixo da reserva só corta na abertura do bicho; abaixo
## de BLOCK_STAMINA o escudo cederia e ele rola em vez de segurar.
const STAMINA_RESERVE: float = 40.0
const BLOCK_STAMINA: float = 12.0
## O corpo vira para onde anda: virado mais que isto para longe do bicho, o piloto dá um passo
## na direção dele antes de cortar ou erguer o escudo (cosseno de ~25°).
const FACING_COSINE: float = 0.9
## Bola de fogo: de quanto longe o piloto para e carrega, e a carga inteira antes de soltar (solta
## antes se um bicho chega a THREAT_DISTANCE).
const FIREBALL_RANGE: Vector2 = Vector2(6.0, 24.0)
const FIREBALL_SLICE: int = 2
## Mira no chão sob o bicho: da altura do pivô da câmera até o pé.
const AIM_HEIGHT: float = PlayerCamera.PIVOT_HEIGHT
const GROUND_STRETCH: float = 4.0
const END_HOLD_SECONDS: float = 2.0
const SLASH_ACTION: StringName = &"attack_punch"
const SHIELD_ACTION: StringName = &"attack_kick"
const HELD_ACTIONS: Array[StringName] = [&"move_forward", &"sprint", SHIELD_ACTION, SLASH_ACTION]

@export var species: Creature.Species = Creature.Species.SLIME
@export var tactic: Tactic = Tactic.GUARD
## Tamanho do bando; 0 = o maior da espécie (CreatureRings.GROUP_BY_SPECIES).
@export var pack_size: int = 0
## Quantos bandos, cada um do tamanho de pack_size e vindo de um lado (puxar dois bandos).
@export var groups: int = 1
## Semente dos bichos (FIGHT_SEED por padrão): outra semente é outra luta com os mesmos números.
@export var fight_seed: int = FIGHT_SEED
## The items put in the hands before the fight; a hand not here keeps what the hero starts with.
@export var gear: Dictionary[ItemCatalog.Slot, StringName] = {}
## Linha de comando: lê os argumentos, imprime o placar e fecha o jogo no fim.
@export var is_standalone: bool = true

var _creatures: Array[Creature] = []
var _seconds: float = 0.0
var _slash_wait: float = 0.0
var _charge_seconds: float = -1.0
var _strike_action: StringName = SLASH_ACTION
var _summary: FightSummary = FightSummary.new()
var _is_over: bool = false

@onready var _player: PlayerController = $Player
@onready var _model: Node3D = $Player/CharacterModel
@onready var _vitals: Vitals = $Player/Vitals
@onready var _combat: PlayerCombat = $Player/PlayerCombat
@onready var _dodge: PlayerDodge = $Player/PlayerDodge
@onready var _wheel: SpellWheel = $Player/SpellWheel
@onready var _camera_yaw: Node3D = $Player/CameraYaw
@onready var _camera_pitch: Node3D = $Player/CameraYaw/CameraPitch
@onready var _caption: Label = $Interface/Caption


func _ready() -> void:
	($Ground as Node3D).scale = Vector3.ONE * GROUND_STRETCH

	if is_standalone:
		DisplayServer.window_set_position(OFFSCREEN_POSITION)
		_read_arguments()

	_player.make_camera_current()
	_take_gear()
	_combat.hurt.connect(_on_player_hurt)
	_vitals.died.connect(_on_player_fell)
	_press(&"toggle_weapon", true)
	_press(&"toggle_weapon", false)
	for group_index in groups:
		_spawn_group(group_index)

	_summary.species = species
	_summary.tactic = tactic
	_summary.total = _creatures.size()


func _physics_process(delta: float) -> void:
	var target: Creature = _nearest_alive()

	_seconds += delta
	_summary.seconds = _seconds
	_slash_wait = maxf(_slash_wait - delta, 0.0)
	_caption.text = _summary.line()

	if _is_over:
		return

	if target == null or _seconds >= MAX_SECONDS:
		_finish()

		return

	_fight(target, delta)


## Placar até aqui (o mesmo que finished entrega no fim).
func summary() -> FightSummary:
	return _summary


func _fight(target: Creature, delta: float) -> void:
	var to_target: Vector3 = target.global_position - _player.global_position
	var distance: float = Vector2(to_target.x, to_target.z).length()
	var reach: float = CreatureStats.REACH_BY_SPECIES.get(species, TAME_REACH) + 0.6
	var is_guarding: bool = tactic != Tactic.SWORD
	var threat: Creature = _threat()

	_look_at(target.global_position)

	if _charge_seconds >= 0.0:
		_keep_charging(delta)

		return

	if tactic == Tactic.MAGIC and _can_throw_fireball(distance):
		_begin_fireball()

		return

	if is_guarding and threat != null:
		_meet(threat)

		return

	if is_guarding and _is_short_of_breath() and not target.is_recovering():
		_catch_breath(target)

		return

	_lower_shield()

	_walk(distance > reach or not _is_facing(to_target), distance > SPRINT_DISTANCE)

	if distance <= reach and _is_facing(to_target) and _slash_wait <= 0.0:
		_slash_wait = SLASH_EVERY_SECONDS
		_press(_strike_action, true)
		_press(_strike_action, false)


## Câmera virada para o pé do bicho: o meio da tela (a mira das magias) cai nele.
func _look_at(point: Vector3) -> void:
	var to_point: Vector3 = point - _camera_yaw.global_position
	var flat_distance: float = Vector2(to_point.x, to_point.z).length()

	_camera_yaw.global_rotation.y = atan2(-to_point.x, -to_point.z)
	_camera_pitch.rotation.x = -atan2(AIM_HEIGHT, maxf(flat_distance, 0.1))


## O bicho perto que avisa um golpe que vale o escudo.
func _threat() -> Creature:
	if CreatureStats.ENERGY_BY_SPECIES.get(species, 0.0) < BLOCK_WORTH_ENERGY:
		return null

	for creature in _creatures:
		var is_close: bool = (
			creature.global_position.distance_to(_player.global_position) < THREAT_DISTANCE
		)

		if creature.is_winding_up() and is_close:
			return creature

	return null


## Contra o golpe avisado: escudo se a estamina paga; senão rola para o lado.
func _meet(threat: Creature) -> void:
	var to_threat: Vector3 = threat.global_position - _player.global_position
	var side: Vector3 = Vector3.UP.cross(to_threat).normalized()

	if _vitals.value(Vitals.Pool.STAMINA) > BLOCK_STAMINA:
		_face_and_raise_shield(threat)

		return

	_lower_shield()
	_dodge.start(side)


## Recupera a estamina: recua de bicho mais lento que o trote; do mais rápido não dá para fugir, e
## ele espera de escudo erguido.
func _catch_breath(target: Creature) -> void:
	var away: Vector3 = _player.global_position - target.global_position
	var trot: float = PlayerController.SPEED_BY_STANCE[PlayerController.Stance.RUN]

	if CreatureStats.SPEED_BY_SPECIES[species].y >= trot:
		_face_and_raise_shield(target)

		return

	_lower_shield()
	_camera_yaw.global_rotation.y = atan2(-away.x, -away.z)
	_walk(true, false)


## Abaixo da reserva o piloto não corta (só na abertura do bicho): guarda estamina para segurar o
## próximo golpe.
func _is_short_of_breath() -> bool:
	return _vitals.is_tired() or _vitals.value(Vitals.Pool.STAMINA) < STAMINA_RESERVE


func _can_throw_fireball(distance: float) -> bool:
	var has_mana: bool = _wheel.can_afford(_wheel.spells[FIREBALL_SLICE])

	return has_mana and distance >= FIREBALL_RANGE.x and distance <= FIREBALL_RANGE.y


## Abre a roda, aponta a fatia da bola de fogo e clica: a carga começa.
func _begin_fireball() -> void:
	var slice: Vector2 = Vector2.UP.rotated(TAU * FIREBALL_SLICE / _wheel.spells.size())

	_walk(false, false)
	_lower_shield()
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS)
	_wheel.point(slice * SpellWheel.AIM_REACH)
	_wheel.press_cast()
	_charge_seconds = 0.0 if _wheel.charging_spell != null else -1.0


## Até onde este herói carrega (FireballLevels).
func _full_charge() -> float:
	return (_wheel.spells[FIREBALL_SLICE] as FireballSpell).top_seconds()


func _keep_charging(delta: float) -> void:
	var is_close: bool = _nearest_distance() < THREAT_DISTANCE

	_charge_seconds += delta

	if _charge_seconds < _full_charge() and not is_close:
		return

	_look_at(_pack_center())
	_wheel.release_cast()
	_charge_seconds = -1.0


func _is_facing(direction: Vector3) -> bool:
	var forward: Vector3 = _model.global_basis.z
	var flat_forward: Vector2 = Vector2(forward.x, forward.z).normalized()

	return flat_forward.dot(Vector2(direction.x, direction.z).normalized()) >= FACING_COSINE


## Erguido virado para quem vai golpear (o lobo morde pelo flanco); senão um passo para ele primeiro
## (o escudo só segura de frente).
func _face_and_raise_shield(threat: Creature) -> void:
	var to_threat: Vector3 = threat.global_position - _player.global_position

	_look_at(threat.global_position)
	_walk(not _is_facing(to_threat), false)

	if not Input.is_action_pressed(SHIELD_ACTION):
		_press(SHIELD_ACTION, true)


func _lower_shield() -> void:
	if Input.is_action_pressed(SHIELD_ACTION):
		_press(SHIELD_ACTION, false)


func _walk(is_going: bool, is_sprinting: bool) -> void:
	var held: Dictionary[StringName, bool] = {
		&"move_forward": is_going,
		&"sprint": is_going and is_sprinting,
	}

	for action in held:
		var toggle: Callable = Input.action_press if held[action] else Input.action_release

		toggle.call(action)


func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)


func _read_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(CREATURE_ARGUMENT):
			species = SPECIES_BY_NAME[argument.trim_prefix(CREATURE_ARGUMENT)]

		if argument.begins_with(TACTIC_ARGUMENT):
			tactic = TACTIC_BY_NAME[argument.trim_prefix(TACTIC_ARGUMENT)]

		if argument.begins_with(PACK_ARGUMENT):
			pack_size = int(argument.trim_prefix(PACK_ARGUMENT))

		if argument.begins_with(GROUPS_ARGUMENT):
			groups = int(argument.trim_prefix(GROUPS_ARGUMENT))

		if argument.begins_with(SEED_ARGUMENT):
			fight_seed = int(argument.trim_prefix(SEED_ARGUMENT))

		if HAND_ARGUMENTS.has(argument.get_slice("=", 0) + "="):
			gear[HAND_ARGUMENTS[argument.get_slice("=", 0) + "="]] = argument.get_slice("=", 1)


## With a weapon in the left hand the shield button strikes (WeaponHands).
func _take_gear() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var left: StringName = gear.get(ItemCatalog.Slot.OFF_HAND, &"")

	for slot in gear:
		inventory.add_item(gear[slot], 1)
		inventory.equip(gear[slot], slot)

	if ItemCatalog.slot_of(left) == ItemCatalog.Slot.MAIN_HAND:
		_strike_action = SHIELD_ACTION


func _spawn_group(group_index: int) -> void:
	var size: int = pack_size if pack_size > 0 else CreatureRings.GROUP_BY_SPECIES[species].y
	var side: float = GROUP_ANGLE * group_index
	var pack: Array[Creature] = []
	var center: Vector3 = Vector3(0.0, 0.0, -GROUP_DISTANCE).rotated(Vector3.UP, side)

	for index in size:
		var creature: Creature = Creature.new()
		var angle: float = TAU * index / size

		creature.species = species
		creature.is_archer = species == Creature.Species.GOBLIN and index < ARCHERS
		creature.prey = _player
		creature.position = center + Vector3(sin(angle), 0.0, cos(angle)) * GROUP_SPREAD
		creature.group = pack
		creature.seed_random(fight_seed + _creatures.size())
		pack.append(creature)
		creature.died.connect(_on_creature_died)
		_creatures.append(creature)
		add_child(creature)


func _nearest_alive() -> Creature:
	var nearest: Creature = null
	var nearest_distance: float = INF

	for creature in _creatures:
		var distance: float = creature.global_position.distance_to(_player.global_position)

		if distance < nearest_distance:
			nearest = creature
			nearest_distance = distance

	return nearest


func _nearest_distance() -> float:
	var nearest: Creature = _nearest_alive()

	return nearest.global_position.distance_to(_player.global_position) if nearest else INF


func _pack_center() -> Vector3:
	var center: Vector3 = Vector3.ZERO

	for creature in _creatures:
		center += creature.global_position / _creatures.size()

	return center


func _on_creature_died(creature: Creature) -> void:
	_summary.kills += 1
	_summary.last_kill_seconds = _seconds
	_creatures.erase(creature)


func _on_player_hurt(damage: float, _from_point: Vector3) -> void:
	_summary.health_lost += damage
	_summary.health_lost_share = _summary.health_lost / _vitals.maximum(Vitals.Pool.HEALTH)


func _on_player_fell() -> void:
	_summary.has_player_died = true
	_finish()


func _finish() -> void:
	_is_over = true
	_summary.is_over = true
	_release_everything()
	finished.emit(_summary)

	if not is_standalone:
		return

	print(DATA_PREFIX, JSON.stringify(_summary.to_data()))
	print("LUTA ", _summary.line())
	await get_tree().create_timer(END_HOLD_SECONDS).timeout
	get_tree().quit()


## Nada fica apertado depois da luta (o Input é global: o próximo teste começaria andando).
func _release_everything() -> void:
	if _wheel.charging_spell != null:
		_wheel.cancel_cast()

	for action in HELD_ACTIONS:
		Input.action_release(action)
