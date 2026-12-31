class_name ArmorTactics
extends RefCounted
## O jeito de lutar de cada classe de armadura viva (pedido do dono, 21/12). Vida, força e
## intervalo são os da espécie; o que muda é a arma, os golpes (ArmorArts), a distância e o que ela
## procura:
## - guerreiro: espada e broquel, vai para o combate com o bando (PackHunt), como os
##   cavaleiros de Lothric;
## - assassino: adaga, sem escudo; anda agachado em volta do herói até as costas dele e só então
##   corre e golpeia, e depois recua (os ladrões de Dark Souls, a Lâmina Negra de Elden Ring);
## - arqueiro: besta, de longe, e recua de quem chega perto (CreatureArcher, o do goblin);
## - mago: cajado; o orbe lento que dá para ver chegar e a cura da companheira mais ferida, uma
##   conjuração parada que o golpe interrompe (os diáconos de Dark Souls 3).
## Todas só acordam e só atiram em quem veem: a masmorra tem paredes e andares.

const WARRIOR: String = "warrior"
const ASSASSIN: String = "assassin"
const ARCHER: String = "archer"
const MAGE: String = "mage"

## De quão longe a classe percebe o herói, quando não é a distância da espécie: os de longe veem
## como o goblin arqueiro. Número do Claude, o dono não escolheu.
const SIGHT_BY_ROLE: Dictionary[String, float] = {ARCHER: 18.0, MAGE: 18.0}
## Os bichos de Westfold e o Shelltick têm a tática num arquivo próprio.
const OWN_BY_ROLE: Dictionary[String, String] = {
	"thresher": "res://features/westfold/thresher_tactics.gd",
	"linkmite": "res://features/westfold/linkmite_tactics.gd",
	"shelltick": "res://features/mobs/shelltick_tactics.gd",
	"lockjaw": "res://features/mobs/lockjaw_tactics.gd",
	"delvemaw": "res://features/mobs/delve_tactics.gd",
	"hoarskull": "res://features/mobs/hoar_tactics.gd",
	"murkcap": "res://features/mobs/cap_tactics.gd",
}
const SHIELDED: Array[String] = ["", WARRIOR]
## Outro andar: mais que isto de diferença de altura não se vê nem se persegue.
const STOREY: float = 2.4
const EYE_HEIGHT: float = 1.6
const CHEST_HEIGHT: float = 1.1
## Meio ângulo do cone de visão à frente da armadura dormindo (60° para cada lado = 120°).
const VIEW_COS: float = 0.5

## Sem ver o herói por LOSE_SECONDS (STOREY_SECONDS se ele mudou de andar), larga a caça e volta ao
## posto, como em Dark Souls 3. Um golpe acorda quem do bando estiver a ALARM_RANGE. Números do
## Claude, o dono não escolheu.
const LOSE_SECONDS: float = 5.0
const STOREY_SECONDS: float = 1.0
const ALARM_RANGE: float = 14.0

## O assassino: raio e velocidade da volta agachada; o quanto as costas do herói contam como costas
## (cosseno); o máximo que espera por elas; e o recuo depois do golpe. Números do Claude.
const STALK_RADIUS: float = 4.5
const STALK_SPEED: float = 2.6
const BACK_COS: float = -0.35
const PATIENCE_SECONDS: float = 5.0
const RETREAT_SECONDS: float = 1.2

## O mago: a distância que ele guarda; o orbe (energia e intervalo da flecha do goblin); e a cura:
## de que parte da vida para baixo, a que distância, quanto devolve (parte do máximo), em quanto
## tempo de conjuração e de quanto em quanto tempo. Números do Claude.
const MAGE_KEEP: float = 9.0
const MAGE_RANGE: float = 20.0
const MEND_BELOW: float = 0.65
const MEND_RANGE: float = 14.0
const MEND_SHARE: float = 0.25
const MEND_SECONDS: float = 1.6
const MEND_EVERY: float = 9.0
const MEND_CLIP: StringName = &"Mend"
## Golpe do mago ao recuar de quem chega perto (ArmorShotArts.MAGE); antes de existir no
## repertório, solta o orbe correndo no mesmo ritmo.
const PARTING_ORB: StringName = &"parting_orb"
const FLEE_CAST_COOLDOWN: float = 1.7
const FLEE_ORB_SHARE: float = 0.7

var role: String = WARRIOR
## Quanto de desnível ela ainda vê e persegue.
var storey: float = STOREY
## De quão longe ela vê o herói; 0, a distância da classe ou da espécie (sight).
var far_sight: float = 0.0
## Vem sem o "!" de quem viu o herói.
var is_silent: bool = false
## Em que pose ela espera (LivingArmorModel.REST_CLIPS).
var rest_pose: String = ""

## Quanto da espera por quem ela não vê já correu (0 a 1).
var _lost_share: float = 0.0
var _patience: float = PATIENCE_SECONDS
var _retreat: float = 0.0
var _is_dashing: bool = false
var _channel: float = 0.0
var _mend_wait: float = 0.0
## O relógio dela da última vez que pensou: no meio de um golpe (CreatureArtist) ela não pensa.
var _thought_at: float = 0.0
var _patient: Creature
## A vida da maga ao começar a cura: caiu, foi golpeada, e a cura se perde.
var _health: float = 0.0
var _hunts: Dictionary[String, Callable] = {
	ASSASSIN: _stalk,
	MAGE: _cast,
}


static func of_role(asked: String, pose: String = "") -> ArmorTactics:
	var script: GDScript = load(OWN_BY_ROLE[asked]) if OWN_BY_ROLE.has(asked) else ArmorTactics
	var tactics: ArmorTactics = script.new()

	tactics.role = asked
	tactics.rest_pose = pose

	return tactics


## A caça da classe, ou a da espécie quando ela não tem uma própria.
func hunt_of(creature: Creature, usual: Callable) -> Callable:
	return _hunts[role].bind(creature) if _hunts.has(role) else usual


## Quanto o golpe que entra dói mais agora.
func wound_scale() -> float:
	return 1.0


func sight(species: Creature.Species) -> float:
	if far_sight > 0.0:
		return far_sight

	return SIGHT_BY_ROLE.get(role, CreatureStats.AGGRO_BY_SPECIES[species])


func has_shield() -> bool:
	return role in SHIELDED


func is_mending() -> bool:
	return _channel > 0.0


## Do olho dela ao peito da presa, no mesmo andar e sem parede no meio.
static func sees(creature: Creature) -> bool:
	var ray: PhysicsRayQueryParameters3D

	if creature.prey == null or not creature.is_inside_tree():
		return false

	var limit: float = STOREY if creature.tactics == null else creature.tactics.storey

	if absf(creature.prey.global_position.y - creature.global_position.y) > limit:
		return false

	ray = PhysicsRayQueryParameters3D.create(
		creature.global_position + Vector3.UP * EYE_HEIGHT,
		creature.prey.global_position + Vector3.UP * CHEST_HEIGHT,
		Destruction.WORLD_LAYER
	)

	return creature.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Na linha de visão à frente da armadura: sem parede nem outro andar, e dentro do cone de visão.
static func in_sight(creature: Creature) -> bool:
	var to_prey: Vector3

	if not sees(creature):
		return false

	to_prey = creature._flat(creature.prey.global_position - creature.global_position)

	if to_prey.length_squared() < 0.0001:
		return true

	return creature.global_basis.z.dot(to_prey.normalized()) >= VIEW_COS


## Correu o tempo sem ver a presa: a caça acaba, e a cura dela também.
func has_lost(delta: float, creature: Creature) -> bool:
	var rise: float = absf(creature.prey.global_position.y - creature.global_position.y)

	if sees(creature):
		_lost_share = 0.0

		return false

	_lost_share += delta / (STOREY_SECONDS if rise > STOREY else LOSE_SECONDS)

	if _lost_share < 1.0:
		return false

	_lost_share = 0.0
	stop_mending()

	return true


## A frente do corpo do herói: a do modelo, que vira com o passo e a mira.
static func front_of(prey: Node3D) -> Vector3:
	var model: Node3D = prey.get_node_or_null(^"CharacterModel") as Node3D

	return (model if model != null else prey).global_basis.z


## Agachado, dá a volta até as costas do herói; de costas (ou cansado de esperar), corre e golpeia.
func _stalk(delta: float, creature: Creature) -> void:
	var to_prey: Vector3 = creature._flat(creature.prey.global_position - creature.global_position)
	var is_behind: bool = front_of(creature.prey).dot(-to_prey.normalized()) < BACK_COS
	var around: Vector3
	var way: Vector3

	if creature._cooldown > 0.0 and _is_dashing:
		_is_dashing = false
		_retreat = RETREAT_SECONDS
		_patience = PATIENCE_SECONDS

	if _retreat > 0.0:
		_retreat -= delta
		creature._move_along(-to_prey, STALK_SPEED, delta, false)
		creature._face(to_prey, delta)

		return

	_patience -= delta
	_is_dashing = _is_dashing or is_behind or _patience <= 0.0

	if _is_dashing and creature._cooldown <= 0.0:
		creature._is_closing = true
		creature._hunt_close(delta)

		return

	# Pelo lado mais curto até as costas.
	around = -front_of(creature.prey) * STALK_RADIUS
	around = around.rotated(Vector3.UP, clampf(_angle_to_back(creature), -0.9, 0.9))
	way = creature._flat(creature.prey.global_position + around - creature.global_position)
	creature._is_wary = true
	creature._move_along(way, minf(STALK_SPEED, way.length() / delta), delta, false)
	creature._face(StrideTurn.facing(to_prey, way), delta)


## Do rumo das costas do herói ao rumo em que ela está, com sinal.
static func _angle_to_back(creature: Creature) -> float:
	var back: Vector3 = -front_of(creature.prey)
	var from_prey: Vector3 = creature._flat(
		creature.global_position - creature.prey.global_position
	)

	return back.signed_angle_to(from_prey, Vector3.UP)


## Cura quem precisa; se o herói chega perto foge correndo e lança magia para atrasá-lo;
## senão guarda a distância e solta o orbe em quem vê.
func _cast(delta: float, creature: Creature) -> void:
	var to_prey: Vector3 = creature._flat(creature.prey.global_position - creature.global_position)
	var distance: float = to_prey.length()

	_mend_wait = maxf(_mend_wait - (creature._seconds - _thought_at), 0.0)
	_thought_at = creature._seconds

	if _channel > 0.0:
		_go_on_mending(delta, creature)

		return

	if _mend_wait <= 0.0 and _find_patient(creature):
		_channel = MEND_SECONDS
		_health = creature.vitals.value(Vitals.Pool.HEALTH)
		creature._body._play_once(MEND_CLIP)
		ArmorSpells.glow_on(creature, MEND_SECONDS)

		return

	if distance < MAGE_KEEP:
		_flee_cast(delta, creature, to_prey, distance)

		return

	if creature._cooldown <= 0.0 and creature._artist.opens(delta):
		return

	if distance > MAGE_RANGE or not sees(creature):
		creature._move_along(to_prey, CreatureStats.SPEED_BY_SPECIES[creature.species].y, delta)
	else:
		creature._face(to_prey, delta)


## Herói perto: pede &"parting_orb" (quando existir no repertório) ou corre para longe lançando
## orbes para atrasá-lo.
func _flee_cast(delta: float, creature: Creature, to_prey: Vector3, distance: float) -> void:
	if creature._cooldown <= 0.0 and _cast_parting(creature, distance):
		return

	_flee_from(delta, creature, to_prey)

	if (
		creature._cooldown <= 0.0
		and not creature._artist._moves.has(PARTING_ORB)
		and sees(creature)
	):
		_cast_flee_orb(creature)


func _cast_parting(creature: Creature, distance: float) -> bool:
	var artist: CreatureArtist = creature._artist

	if not artist._moves.has(PARTING_ORB) or not sees(creature):
		return false

	var reach: Vector2 = artist._moves[PARTING_ORB].get("range", Vector2(0.0, MAGE_KEEP))

	if distance < reach.x or distance > reach.y:
		return false

	artist._chain = 0
	artist._begin(PARTING_ORB)

	return true


## Corre para longe do herói; se bater de frente numa parede ou canto, contorna de lado.
func _flee_from(delta: float, creature: Creature, to_prey: Vector3) -> void:
	var run: float = CreatureStats.SPEED_BY_SPECIES[creature.species].y
	var away: Vector3 = -to_prey if to_prey.length_squared() > 0.0001 else -creature.global_basis.z

	creature._move_along(away, run, delta)

	if creature._ground_speed >= run * 0.25:
		return

	var side: Vector3 = away.cross(Vector3.UP).normalized() * creature._strafe_side

	creature._move_along(side, run, delta)

	if creature._ground_speed < run * 0.25:
		creature._strafe_side = -creature._strafe_side
		creature._move_along(-side, run, delta)


func _cast_flee_orb(creature: Creature) -> void:
	var energy: float = CreatureArcher.ARROW_ENERGY * FLEE_ORB_SHARE
	var chest: Vector3 = CreatureArcher.aim_at(creature)
	var flat_aim: Vector3 = creature._flat(chest - creature.global_position).normalized()
	var from: Vector3 = (
		creature.global_position + Vector3.UP * ArmorSpells.HAND_HEIGHT + flat_aim * 0.5
	)
	var worn: LivingArmorModel = creature._body._model as LivingArmorModel

	if worn != null and worn.strikes != null:
		worn.strikes.loosed(from, chest)

	ArmorSpells.loose(creature, energy, chest, from)
	creature._voice.sound(CreatureVoice.Phase.STRIKE)
	creature._cooldown = FLEE_CAST_COOLDOWN


func _go_on_mending(delta: float, creature: Creature) -> void:
	var is_struck: bool = creature.vitals.value(Vitals.Pool.HEALTH) < _health

	if is_struck or not _is_in_need(_patient, creature):
		stop_mending()

		return

	creature._face(creature._flat(_patient.global_position - creature.global_position), delta)
	_channel -= delta

	if _channel > 0.0:
		return

	_patient.vitals.restore(
		Vitals.Pool.HEALTH, _patient.vitals.maximum(Vitals.Pool.HEALTH) * MEND_SHARE
	)
	ArmorSpells.glow_on(_patient, 0.8)
	stop_mending()


## O golpe do herói corta a conjuração, e a espera corre como se ela tivesse saído.
func stop_mending() -> void:
	if _channel > 0.0 or _patient != null:
		_mend_wait = MEND_EVERY

	_channel = 0.0
	_patient = null


## A companheira viva mais ferida do bando, ao alcance.
func _find_patient(creature: Creature) -> bool:
	var least: float = 1.0

	_patient = null

	# Roda a cada quadro: sem lista nova.
	for member in creature.group:
		if _is_in_need(member, creature) and member.vitals.share(Vitals.Pool.HEALTH) < least:
			least = member.vitals.share(Vitals.Pool.HEALTH)
			_patient = member

	return _patient != null


static func _is_in_need(member: Variant, mage: Creature) -> bool:
	return (
		is_instance_valid(member)
		and member != mage
		and not member.vitals.is_dead()
		and member.vitals.share(Vitals.Pool.HEALTH) < MEND_BELOW
		and member.global_position.distance_to(mage.global_position) <= MEND_RANGE
	)
