class_name ArmorTactics
extends RefCounted
## O jeito de lutar de cada classe de armadura viva (pedido do dono, 21/12). Vida, força e
## intervalo são os da espécie; o que muda é a arma, os golpes (ArmorArts), a distância e o que ela
## procura:
## - guerreiro: espada e broquel; com os outros cerca o herói e entram juntos, como os cavaleiros
##   de Lothric, e corre atrás de quem foge (ArmorPress, ArmorBand);
## - assassino: duas adagas, sem escudo; voltas curtas e agachadas em redor do herói que sempre
##   acabam em bote, pelas costas se der, e havendo mais de um se revezam sem folga (ArmorStalk);
## - arqueiro: besta, de longe, andando de lado; foge correndo de quem chega perto (ArmorSkirmish);
## - mago: cajado; o orbe lento que dá para ver chegar, andando de lado entre um e outro, e a cura
##   da companheira mais ferida, uma conjuração parada que o golpe interrompe (os diáconos de Dark
##   Souls 3).
## Todas só acordam por quem veem à frente ou sentem chegar perto, e só atiram em quem veem: a
## masmorra tem paredes e andares.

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
## De tão perto (m) ela sente o herói chegar por qualquer lado, pelas costas também: só com o cone
## dava para contorná-la e dar o primeiro golpe (dono, 01/01). Com ele em disparada (8,2 m/s) sobra
## tempo de ela se virar antes de a espada alcançar.
const PRESENCE: float = 8.0
## Presence radius (m) for dungeon guards kneeling toward a statue or tomb (cone faces dead end).
const KNEEL_PRESENCE: float = 13.5

## Sem ver o herói por LOSE_SECONDS (STOREY_SECONDS se ele mudou de andar), larga a caça e volta ao
## posto, como em Dark Souls 3. Um golpe acorda quem do bando estiver a ALARM_RANGE e o
## vir (CreatureRoam.hears). Números do Claude, o dono não escolheu.
const LOSE_SECONDS: float = 5.0
const STOREY_SECONDS: float = 1.0
const ALARM_RANGE: float = 14.0

## A cura do mago: de que parte da vida para baixo, a que distância, quanto devolve (parte do
## máximo), em quanto tempo de conjuração e de quanto em quanto tempo. Cada companheira só é
## remendada uma vez por luta (was_mended): com duas magas no mesmo salão a cura igualava o golpe do
## herói, e a luta não acabava. Números do Claude.
const MEND_BELOW: float = 0.65
const MEND_RANGE: float = 14.0
const MEND_SHARE: float = 0.25
const MEND_SECONDS: float = 1.6
const MEND_EVERY: float = 9.0
const MEND_CLIP: StringName = &"Mend"
## Golpe do mago ao recuar de quem chega perto (ArmorShotArts.MAGE); antes de existir no
## repertório, solta o orbe correndo no mesmo ritmo.
const PARTING_ORB: StringName = &"parting_orb"
## O mesmo com o cajado, para quem fica do outro lado dela.
const PARTING_STAFF: StringName = &"parting_staff"
## De quem está a menos que isto (m) ela foge, por este tempo de cada vez; colado nela, o cajado.
const MAGE_KEEP: float = 9.0
const FLEE_SECONDS: float = 0.8
const CORNERED: float = 2.6
const FLEE_CAST_COOLDOWN: float = 1.7
const FLEE_ORB_SHARE: float = 0.7

var role: String = WARRIOR
## Quanto de desnível ela ainda vê e persegue.
var storey: float = STOREY
## De quão longe ela vê o herói; 0, a distância da classe ou da espécie (sight).
var far_sight: float = 0.0
## De quão perto ela sente o herói chegar por qualquer lado.
var presence: float = PRESENCE
## Vem sem o "!" de quem viu o herói.
var is_silent: bool = false
## Em que pose ela espera (LivingArmorModel.REST_CLIPS).
var rest_pose: String = ""
## Espera a vez dela (HallGuards): nem a vista, nem os passos, nem o chamado das outras a acordam.
## Só o golpe do herói.
var is_waiting: bool = false
## O peso dela no passo; quem não é armadura arranca e para na hora.
var drive: ArmorDrive
## Quão forte ela é, conforme o lugar que guarda; null, o da espécie.
var rank: ArmorRank
## O aço dela contra o golpe do herói; null para quem luta de longe.
var guard: ArmorGuard
## O posto dela num salão de dois pisos; null nos outros.
var post: ArmorPost
## Com quem ela divide o herói, a sua vez de entrar e quando entrou, no relógio dela (ArmorBand).
var band: ArmorBand
var entered: int = 0
var entered_at: float = -INF
## Uma maga já a remendou nesta luta.
var was_mended: bool = false

## Quanto da espera por quem ela não vê já correu (0 a 1).
var _lost_share: float = 0.0
var _channel: float = 0.0
var _mend_wait: float = 0.0
## O relógio dela da última vez que pensou: no meio de um golpe (CreatureArtist) ela não pensa.
var _thought_at: float = 0.0
var _patient: Creature
## A vida da maga ao começar a cura: caiu, foi golpeada, e a cura se perde.
var _health: float = 0.0
## A caça da classe dela, guardada aqui: um Callable não segura o objeto dele.
var _press: ArmorPress
var _stalk: ArmorStalk
var _skirmish: ArmorSkirmish


static func of_role(asked: String, pose: String = "") -> ArmorTactics:
	var script: GDScript = load(OWN_BY_ROLE[asked]) if OWN_BY_ROLE.has(asked) else ArmorTactics
	var tactics: ArmorTactics = script.new()

	tactics.role = asked
	tactics.rest_pose = pose

	if not OWN_BY_ROLE.has(asked):
		tactics.drive = ArmorDrive.of_role(asked)

	return tactics


## A caça da classe, ou a da espécie quando ela não tem uma própria.
func hunt_of(creature: Creature, usual: Callable) -> Callable:
	match role:
		WARRIOR:
			guard = ArmorGuard.of(creature, true)
			_press = ArmorPress.new(creature)

			return _press.hunt
		ASSASSIN:
			guard = ArmorGuard.of(creature, false)
			_stalk = ArmorStalk.new()

			return _stalk.hunt.bind(creature)
		ARCHER, MAGE:
			_skirmish = ArmorSkirmish.of_role(role)

			return (_skirmish.hunt if role == ARCHER else _cast).bind(creature)

	return usual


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


## Sem atacar nem se proteger, ela anda em volta do herói e o estuda: é a hora de bater nela.
func is_studying(creature: Creature) -> bool:
	if creature._artist.is_busy() or creature.is_stunned():
		return false

	return guard.is_open() if guard != null else _skirmish != null and _skirmish.is_facing_him()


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


## O que acorda a armadura dormindo: o herói a PRESENCE dela, de qualquer lado, ou mais longe no
## cone de visão à frente; nunca com parede ou outro andar no meio.
static func in_sight(creature: Creature) -> bool:
	var to_prey: Vector3
	var reach: float = PRESENCE if creature.tactics == null else creature.tactics.presence

	if creature.tactics != null and creature.tactics.is_waiting:
		return false

	if not sees(creature):
		return _hears_steps(creature)

	to_prey = creature._flat(creature.prey.global_position - creature.global_position)

	if to_prey.length() <= reach:
		return true

	return creature.global_basis.z.dot(to_prey.normalized()) >= VIEW_COS


## Atrás de uma coluna ou de um móvel ela não o vê, mas ouve os passos dele no salão que guarda.
static func _hears_steps(creature: Creature) -> bool:
	if creature.prey == null or not creature.is_inside_tree() or not creature.pen.has_area():
		return false

	var spot: Vector3 = creature.prey.global_position
	var apart: Vector3 = spot - creature.global_position
	var limit: float = STOREY if creature.tactics == null else creature.tactics.storey
	var reach: float = PRESENCE if creature.tactics == null else creature.tactics.presence

	return (
		creature.pen.grow(HallsDressing.WALL_GAP).has_point(Vector2(spot.x, spot.z))
		and absf(apart.y) <= limit
		and creature._flat(apart).length() <= reach
	)


## Correu o tempo sem ver a presa: a caça acaba, e a cura dela também.
func has_lost(delta: float, creature: Creature) -> bool:
	var rise: float = absf(creature.prey.global_position.y - creature.global_position.y)

	if sees(creature):
		_lost_share = 0.0

		if post != null:
			post.end_search()

		return false

	if role == ARCHER and post != null and rise <= storey and post.advances(creature):
		_lost_share = 0.0

	_lost_share += delta / (STOREY_SECONDS if rise > storey else LOSE_SECONDS)

	if _lost_share < 1.0:
		return false

	if post != null:
		post.end_search()

	_lost_share = 0.0
	was_mended = false
	stop_mending()

	return true


## A frente do corpo do herói: a do modelo, que vira com o passo e a mira.
static func front_of(prey: Node3D) -> Vector3:
	var model: Node3D = prey.get_node_or_null(^"CharacterModel") as Node3D

	return (model if model != null else prey).global_basis.z


## Cura quem precisa; de quem chega perto foge correndo e lança magia para atrasá-lo, até ter de o
## encarar; senão solta o orbe em quem vê, e entre um e outro não para (ArmorSkirmish).
func _cast(delta: float, creature: Creature) -> void:
	var distance: float = (
		creature._flat(creature.prey.global_position - creature.global_position).length()
	)

	_mend_wait = maxf(_mend_wait - (creature._seconds - _thought_at), 0.0)
	_thought_at = creature._seconds

	if _channel > 0.0:
		_go_on_mending(delta, creature)

		return

	if _skirmish.faces_him(delta, creature):
		return

	if _mend_wait <= 0.0 and _find_patient(creature):
		_channel = MEND_SECONDS
		_health = creature.vitals.value(Vitals.Pool.HEALTH)
		creature._body._play_once(MEND_CLIP)
		ArmorSpells.glow_on(creature, MEND_SECONDS)

		return

	if distance < MAGE_KEEP or _skirmish.is_fleeing():
		_flee_cast(delta, creature, distance)

		return

	if ArmorSkirmish.shoots(delta, creature):
		return

	_skirmish.move(delta, creature)


## Herói perto: colado nela, o cajado; senão pede &"parting_orb" (quando existir no repertório), ou
## corre para onde há mais chão lançando orbes para atrasá-lo.
func _flee_cast(delta: float, creature: Creature, distance: float) -> void:
	var is_ready: bool = creature._cooldown <= 0.0

	if is_ready and distance < CORNERED and creature._artist.opens(delta):
		return

	if is_ready and _cast_parting(creature, distance):
		return

	if not _skirmish.is_fleeing():
		_skirmish.flee(creature, FLEE_SECONDS)

	_skirmish.move(delta, creature)

	if is_ready and not creature._artist._moves.has(PARTING_ORB) and sees(creature):
		_cast_flee_orb(creature)


func _cast_parting(creature: Creature, distance: float) -> bool:
	var artist: CreatureArtist = creature._artist

	if not artist._moves.has(PARTING_ORB) or not sees(creature):
		return false

	var reach: Vector2 = artist._moves[PARTING_ORB].get("range", Vector2(0.0, MAGE_KEEP))

	if distance < reach.x or distance > reach.y or not ArmorBand.of(creature).lets_shoot(creature):
		return false

	# As costas para ele primeiro: a mão que solta é a do lado por onde ele fica.
	if not _skirmish.is_fleeing():
		_skirmish.flee(creature, FLEE_SECONDS)

	artist._chain = 0
	artist._begin(PARTING_ORB if _skirmish.shoulder(creature) > 0.0 else PARTING_STAFF)

	return true


## O passo dela no meio de um golpe que sai andando (roams).
func roam(delta: float, creature: Creature) -> void:
	_skirmish.keep_fleeing()
	_skirmish.move(delta, creature)


func _cast_flee_orb(creature: Creature) -> void:
	var energy: float = CreatureArcher.ARROW_ENERGY * FLEE_ORB_SHARE * creature._artist.share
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
	_patient.tactics.was_mended = true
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
		and member.tactics != null
		and not member.tactics.was_mended
		and not member.vitals.is_dead()
		and member.vitals.share(Vitals.Pool.HEALTH) < MEND_BELOW
		and member.global_position.distance_to(mage.global_position) <= MEND_RANGE
	)
