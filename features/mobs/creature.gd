class_name Creature
extends Node3D
## Bicho de luta do primeiro andar (javali, slime, lobo, goblin): passeia perto de casa, caça o
## jogador do jeito da espécie, avisa antes de golpear (tempo de erguer o escudo ou sair da frente),
## apanha pelo grupo world_impact como todo o resto, morre e some. Um bicho atacado chama o bando
## inteiro. Corpo de protótipo na cor da espécie até os modelos chegarem. Números e porquês:
## docs/combate_andar1.md.

signal died(creature: Creature)

enum Species { BOAR, SLIME, WOLF, GOBLIN }
enum Mood { WANDER, HUNT, FLEE, GO_HOME }

const HEALTH_BY_SPECIES: Dictionary[Species, float] = {
	Species.BOAR: 120.0,
	Species.SLIME: 60.0,
	Species.WOLF: 130.0,
	Species.GOBLIN: 170.0,
}
const ENERGY_BY_SPECIES: Dictionary[Species, float] = {
	Species.BOAR: 25.0,
	Species.SLIME: 12.0,
	Species.WOLF: 24.0,
	Species.GOBLIN: 30.0,
}
## Até onde o golpe chega, medido do centro do bicho.
const REACH_BY_SPECIES: Dictionary[Species, float] = {
	Species.BOAR: 1.7,
	Species.SLIME: 1.3,
	Species.WOLF: 1.9,
	Species.GOBLIN: 1.9,
}
## Passeio e caça, em m/s.
const SPEED_BY_SPECIES: Dictionary[Species, Vector2] = {
	Species.BOAR: Vector2(1.0, 6.5),
	Species.SLIME: Vector2(1.5, 3.0),
	Species.WOLF: Vector2(1.4, 7.5),
	Species.GOBLIN: Vector2(1.3, 5.0),
}
## Distância em que vê o jogador e vem; 0 = só quando apanha (o javali).
const AGGRO_BY_SPECIES: Dictionary[Species, float] = {
	Species.BOAR: 0.0,
	Species.SLIME: 10.0,
	Species.WOLF: 22.0,
	Species.GOBLIN: 18.0,
}
const XP_BY_SPECIES: Dictionary[Species, float] = {
	Species.BOAR: 10.0,
	Species.SLIME: 6.0,
	Species.WOLF: 25.0,
	Species.GOBLIN: 45.0,
}
const COOLDOWN_BY_SPECIES: Dictionary[Species, float] = {
	Species.BOAR: 2.2,
	Species.SLIME: 1.6,
	Species.WOLF: 2.4,
	Species.GOBLIN: 1.8,
}
## O aviso: o bicho recua e treme este tempo antes do golpe sair.
const WINDUP_BY_SPECIES: Dictionary[Species, float] = {
	Species.BOAR: 0.5,
	Species.SLIME: 0.45,
	Species.WOLF: 0.4,
	Species.GOBLIN: 0.55,
}
## Depois do golpe fica parado este tempo (o javali freia mal, o lobo assenta da mordida): a
## abertura para revidar de quem segurou no escudo ou saiu rolando.
const RECOVER_BY_SPECIES: Dictionary[Species, float] = {
	Species.BOAR: 0.9,
	Species.SLIME: 0.5,
	Species.WOLF: 0.8,
	Species.GOBLIN: 0.6,
}
## Raio e comprimento da cápsula; os de quatro patas deitam a cápsula.
const BODY_BY_SPECIES: Dictionary[Species, Vector2] = {
	Species.BOAR: Vector2(0.42, 1.4),
	Species.SLIME: Vector2(0.45, 0.9),
	Species.WOLF: Vector2(0.35, 1.5),
	Species.GOBLIN: Vector2(0.3, 1.2),
}

## Os de quatro patas: a cápsula do corpo deita ao longo da frente.
const LYING_SPECIES: Array[Species] = [Species.BOAR, Species.WOLF]
## O javali foge com esta parte da vida, por este tempo.
const FLEE_SHARE: float = 0.2
const FLEE_SECONDS: float = 6.0
## Ferido, foge mancando: mais devagar que o trote do jogador, que o alcança. Acabada a fuga, volta
## a investir sem ter sarado (só sara em casa, quando desiste da caça).
const FLEE_SPEED_SHARE: float = 0.6
## Longe assim de casa, desiste e volta (e se cura ao chegar).
const LEASH_DISTANCE: float = 45.0
const HOME_REACHED: float = 2.0
const WANDER_RADIUS: float = 8.0
const WANDER_PAUSE: Vector2 = Vector2(2.0, 6.0)
const TURN_RATE: float = 10.0
## Lobos rodeiam a esta distância, um de cada vez avança.
const CIRCLE_RADIUS: float = 6.0
const CIRCLE_TURNS_PER_SECOND: float = 0.08
const CIRCLE_SPEED_SHARE: float = 0.55
## Arqueiro: atira de até ARROW_RANGE e se afasta se o jogador chega mais perto que ARCHER_KEEP.
const ARROW_ENERGY: float = 15.0
const ARROW_RANGE: float = 25.0
const ARCHER_KEEP: float = 12.0
## Encurralado (o jogador colado), o arqueiro para de recuar e briga de perto: recuando sempre, ele
## sai do alcance de todo corte e a luta nunca acabava.
const ARCHER_CORNERED: float = 2.5
const ARROW_COOLDOWN: float = 2.6
const ARROW_HEIGHT: float = 1.0
## Golpe do bicho: esfera deste raio à frente dele.
const STRIKE_RADIUS: float = 1.1
## Empurrão de quem apanha, por ponto de dano, até o máximo.
const KNOCKBACK_PER_DAMAGE: float = 0.02
const KNOCKBACK_MAX: float = 1.2
const SLIME_HOP_HEIGHT: float = 0.25
const SLIME_HOPS_PER_SECOND: float = 2.5
@export var species: Species = Species.SLIME
@export var is_archer: bool = false

## (x, z) -> altura do chão; NAN fora dos pedaços carregados (fica na altura que estava).
var ground: Callable
var is_water: Callable
var prey: Node3D
## O bando (inclusive ele): um atacado chama todos; lobos avançam um de cada vez.
var group: Array[Creature] = []
var home: Vector3
var vitals: Vitals = Vitals.new()

var _mood: Mood = Mood.WANDER
var _wander_target: Vector3
var _wander_pause: float = 0.0
var _cooldown: float = 0.0
var _windup: float = 0.0
var _recover: float = 0.0
var _flee_seconds: float = 0.0
var _seconds: float = 0.0
var _circle_angle: float = 0.0
## Quanto andou neste quadro (o corpo escolhe parado, andando ou correndo).
var _ground_speed: float = 0.0
var _last_striker: Node
## O último golpe que acertou (o corte inteiro, para os trechos dele) e o dano que ele já deu.
var _blow: Impact
var _blow_damage: float = 0.0
var _body: CreatureBody = CreatureBody.new()
var _hunt_by_species: Dictionary[Species, Callable] = {
	Species.BOAR: _hunt_close,
	Species.SLIME: _hunt_close,
	Species.WOLF: _hunt_in_pack,
	Species.GOBLIN: _hunt_close,
}
var _act_by_mood: Dictionary[Mood, Callable] = {
	Mood.WANDER: _wander,
	Mood.HUNT: _hunt,
	Mood.FLEE: _flee,
	Mood.GO_HOME: _go_home,
}


func _ready() -> void:
	home = global_position
	_wander_target = home
	_circle_angle = randf() * TAU
	vitals.max_by_pool = {Vitals.Pool.HEALTH: HEALTH_BY_SPECIES[species]}
	vitals.died.connect(_die)
	add_child(vitals)
	_body.build(species, is_archer)
	add_child(_body)
	add_to_group(Destruction.WORLD_IMPACT_GROUP)


func _physics_process(delta: float) -> void:
	var act: Callable = _act_by_mood[_mood]

	_seconds += delta
	_cooldown = maxf(_cooldown - delta, 0.0)
	act.call(delta)
	_body.follow(
		delta, vitals.share(Vitals.Pool.HEALTH), _ground_speed, SPEED_BY_SPECIES[species].x
	)
	_ground_speed = 0.0
	_stick_to_ground()


## No aviso do golpe (recuando antes de morder ou bater).
func is_winding_up() -> bool:
	return _windup > 0.0


## Parado logo depois do golpe: a abertura para revidar.
func is_recovering() -> bool:
	return _recover > 0.0


func mood() -> Mood:
	return _mood


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var author: Node = BlowAuthor.of(context)
	var energy: float = impact.energy_at(body_point_toward(impact))
	var damage: float = Vitals.damage_from_energy(energy)
	var push: Vector3 = Vector3(impact.direction.x, 0.0, impact.direction.z).normalized()

	if author is Creature or damage <= 0.0 or vitals.is_dead():
		return

	damage = _beyond_same_blow(impact, damage)

	if damage <= 0.0:
		return

	_last_striker = author
	_body.show_hit()
	global_position += push * minf(damage * KNOCKBACK_PER_DAMAGE, KNOCKBACK_MAX)
	vitals.take_damage(damage)
	_alert_group()

	if species == Species.BOAR and vitals.share(Vitals.Pool.HEALTH) <= FLEE_SHARE:
		_start_fleeing()


## O corte chega em trechos (CleaveSpell), cada um com o golpe inteiro em Impact.whole: do mesmo
## golpe o bicho leva só o dano do trecho mais forte, não a soma dos trechos que o alcançam.
func _beyond_same_blow(impact: Impact, damage: float) -> float:
	var blow: Impact = impact.whole if impact.whole != null else impact
	var taken: float = _blow_damage if blow == _blow else 0.0

	_blow = blow
	_blow_damage = maxf(taken, damage)

	return damage - taken


## Ponto do corpo (a cápsula de BODY_BY_SPECIES: deitada ao longo da frente nos de quatro patas, em
## pé nos outros) mais perto da linha do golpe: é ali que a energia dele chega.
func body_point_toward(impact: Impact) -> Vector3:
	var size: Vector2 = BODY_BY_SPECIES[species]
	var is_lying: bool = species in LYING_SPECIES
	var axis: Vector3 = global_basis.z if is_lying else Vector3.UP
	var center: Vector3 = global_position + Vector3.UP * (size.x if is_lying else size.y * 0.5)
	var half_axis: float = maxf(size.y * 0.5 - size.x, 0.0)
	var impact_end: Vector3 = impact.origin + impact.direction * impact.length
	var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
		center - axis * half_axis, center + axis * half_axis, impact.origin, impact_end
	)

	return closest[0] + (closest[1] - closest[0]).limit_length(size.x)


## Este e o bando todo saem atrás do jogador (quem estiver fugindo continua fugindo).
func alert() -> void:
	if _mood == Mood.WANDER or _mood == Mood.GO_HOME:
		_mood = Mood.HUNT


func _alert_group() -> void:
	alert()

	for member in group:
		if is_instance_valid(member) and not member.vitals.is_dead():
			member.alert()


func _start_fleeing() -> void:
	_mood = Mood.FLEE
	_flee_seconds = FLEE_SECONDS
	_windup = 0.0


func _wander(delta: float) -> void:
	var aggro: float = AGGRO_BY_SPECIES[species]
	var flat_to_target: Vector3 = _flat(_wander_target - global_position)

	if aggro > 0.0 and _distance_to_prey() <= aggro:
		_alert_group()

		return

	if flat_to_target.length() > 0.3:
		_move_along(flat_to_target, SPEED_BY_SPECIES[species].x, delta)

		return

	_wander_pause -= delta

	if _wander_pause <= 0.0:
		_wander_pause = randf_range(WANDER_PAUSE.x, WANDER_PAUSE.y)
		_wander_target = (
			home + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * WANDER_RADIUS
		)


func _hunt(delta: float) -> void:
	var hunt: Callable = _hunt_by_species[species]

	if prey == null or _flat(global_position - home).length() > LEASH_DISTANCE:
		_mood = Mood.GO_HOME
		_windup = 0.0

		return

	if _windup > 0.0:
		_wind_up(delta)

		return

	if _recover > 0.0:
		_recover -= delta

		return

	if is_archer:
		_hunt_from_afar(delta)

		return

	hunt.call(delta)


func _flee(delta: float) -> void:
	var away: Vector3 = (
		_flat(global_position - prey.global_position) if prey != null else Vector3.FORWARD
	)

	_flee_seconds -= delta
	_move_along(away, SPEED_BY_SPECIES[species].y * FLEE_SPEED_SHARE, delta)

	if _flee_seconds <= 0.0:
		_mood = Mood.HUNT


func _go_home(delta: float) -> void:
	var to_home: Vector3 = _flat(home - global_position)

	if to_home.length() <= HOME_REACHED:
		_mood = Mood.WANDER
		_wander_target = home
		vitals.refill()

		return

	_move_along(to_home, SPEED_BY_SPECIES[species].y, delta)


## Vai direto e golpeia ao chegar (javali na carga, slime aos pulos, goblin de clava).
func _hunt_close(delta: float) -> void:
	var to_prey: Vector3 = _flat(prey.global_position - global_position)

	if to_prey.length() > REACH_BY_SPECIES[species]:
		_move_along(to_prey, SPEED_BY_SPECIES[species].y, delta)

		return

	_face(to_prey, delta)

	if _cooldown <= 0.0:
		_windup = WINDUP_BY_SPECIES[species]
		_body.wind_up(_windup)


## Lobo: rodeia o jogador; só um do bando por vez fecha e morde.
func _hunt_in_pack(delta: float) -> void:
	var to_prey: Vector3 = _flat(prey.global_position - global_position)
	var around: Vector3
	var to_spot: Vector3

	if _cooldown <= 0.0 and _is_lunger():
		_hunt_close(delta)

		return

	_circle_angle += CIRCLE_TURNS_PER_SECOND * TAU * delta
	around = Vector3(sin(_circle_angle), 0.0, cos(_circle_angle)) * CIRCLE_RADIUS
	to_spot = _flat(prey.global_position + around - global_position)
	_move_along(to_spot, SPEED_BY_SPECIES[species].y * CIRCLE_SPEED_SHARE, delta)
	_face(to_prey, delta)


## Arqueiro: se afasta de quem chega perto, chega até o alcance e atira.
func _hunt_from_afar(delta: float) -> void:
	var to_prey: Vector3 = _flat(prey.global_position - global_position)
	var distance: float = to_prey.length()

	if distance < ARCHER_CORNERED:
		_hunt_close(delta)

		return

	if distance < ARCHER_KEEP:
		_move_along(-to_prey, SPEED_BY_SPECIES[species].x * 2.0, delta)
		_face(to_prey, delta)

		return

	if distance > ARROW_RANGE:
		_move_along(to_prey, SPEED_BY_SPECIES[species].y, delta)

		return

	_face(to_prey, delta)

	if _cooldown <= 0.0:
		_shoot()


## Nenhum outro do bando está no aviso do golpe (os bichos pensam um de cada vez: o primeiro
## pronto começa o aviso e os outros já o veem).
func _is_lunger() -> bool:
	for member in group:
		if member != self and is_instance_valid(member) and member.is_winding_up():
			return false

	return true


func _wind_up(delta: float) -> void:
	_windup -= delta

	if _windup > 0.0:
		return

	_strike()


func _strike() -> void:
	var forward: Vector3 = global_basis.z
	var reach: float = REACH_BY_SPECIES[species]
	var point: Vector3 = global_position + forward * reach * 0.7 + Vector3.UP * 0.9
	var impact: Impact = Impact.new(point, forward, STRIKE_RADIUS, ENERGY_BY_SPECIES[species])

	_cooldown = COOLDOWN_BY_SPECIES[species]
	_recover = RECOVER_BY_SPECIES[species]
	global_position += forward * 0.4
	get_tree().call_group(Destruction.WORLD_IMPACT_GROUP, &"take_world_impact", impact, self)


func _shoot() -> void:
	var arrow: CreatureArrow = CreatureArrow.new()

	_cooldown = ARROW_COOLDOWN
	_body.shoot()
	arrow.shooter = self
	arrow.energy = ARROW_ENERGY
	arrow.target = prey.global_position + Vector3.UP * ARROW_HEIGHT
	arrow.position = global_position + Vector3.UP * ARROW_HEIGHT + global_basis.z * 0.5
	get_parent().add_child(arrow)


func _move_along(direction: Vector3, speed: float, delta: float) -> void:
	var step: Vector3 = direction.normalized() * speed * delta
	var ahead: Vector3 = global_position + direction.normalized() * 1.0

	_face(direction, delta)

	if is_water.is_valid() and is_water.call(ahead.x, ahead.z):
		_wander_target = global_position

		return

	global_position += step
	_ground_speed = speed


func _face(direction: Vector3, delta: float) -> void:
	var yaw: float = atan2(direction.x, direction.z)

	if direction.length_squared() < 0.0001:
		return

	rotation.y = lerp_angle(rotation.y, yaw, minf(TURN_RATE * delta, 1.0))


func _stick_to_ground() -> void:
	var height: float = (
		ground.call(global_position.x, global_position.z) if ground.is_valid() else NAN
	)
	var is_hopping: bool = species == Species.SLIME and _mood == Mood.HUNT
	var hop: float = absf(sin(_seconds * SLIME_HOPS_PER_SECOND * PI)) * SLIME_HOP_HEIGHT

	if is_nan(height):
		return

	global_position.y = height + (hop if is_hopping else 0.0)


func _die() -> void:
	if _last_striker is PlayerController:
		get_tree().call_group(PlayerCombat.XP_GROUP, &"earn_xp", XP_BY_SPECIES[species])

	set_physics_process(false)
	remove_from_group(Destruction.WORLD_IMPACT_GROUP)
	died.emit(self)
	_body.fall(queue_free)


func _distance_to_prey() -> float:
	return _flat(prey.global_position - global_position).length() if prey != null else INF


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
