class_name Creature
extends Node3D
## Bicho de luta do primeiro andar (javali, slime, slime forte, lobo, goblin comum, goblin 2,
## bandido): passeia perto de casa, caça o jogador do jeito da espécie, avisa antes de golpear
## (tempo de erguer o escudo ou sair da frente), apanha pelo grupo world_impact como todo o resto,
## morre e some. Um bicho atacado chama o bando inteiro. Números em CreatureStats; porquês em
## docs/combate_andar1.md e, do bandido (broquel, CreatureBlows), docs/combate_bandidos.md.

signal died(creature: Creature)

enum Species { BOAR, SLIME, SLIME_BRUTE, WOLF, GOBLIN_RAGGED, GOBLIN, BANDIT }
enum Mood { WANDER, HUNT, FLEE, GO_HOME }

## O javali foge com esta parte da vida, por este tempo.
const FLEE_SHARE: float = 0.2
const FLEE_SECONDS: float = 6.0
## O golpe que quebra o javali (vida em FLEE_SHARE) o atordoa por isto antes da fuga, mesmo logo
## depois de outro atordoamento: ele leva, cambaleia e só então sai correndo (pedido do dono).
const BREAK_STUN_SECONDS: float = 1.1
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
const ARROW_ENERGY: float = 20.0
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
## Recuperado do atordoamento, por este tempo o golpe não o atordoa de novo: sente o tranco, mas
## não se trava o bando inteiro golpe atrás de golpe (o corte pega vários de uma vez).
const STUN_GUARD_SECONDS: float = 1.2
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
## Atordoado (CreatureStats.STUN_BY_SPECIES): parado, sem atacar nem fugir, até acabar.
var _stun: float = 0.0
## Depois de se recuperar, um tempo sem se atordoar de novo (STUN_GUARD_SECONDS).
var _stun_guard: float = 0.0
var _flee_seconds: float = 0.0
var _seconds: float = 0.0
var _circle_angle: float = 0.0
## O sorteio do bicho (volta do bando, passeio): cada um tem o seu, sem tocar no aleatório global.
## Nasce sorteado; uma luta de balanceamento fixa a semente (seed_random) e fica reproduzível.
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
## Lobo com a vez do bote fechando no jogador (depois o aviso e a assentada seguram a vez).
var _is_closing: bool = false
## Quanto andou neste quadro (o corpo escolhe parado, andando ou correndo).
var _ground_speed: float = 0.0
var _last_striker: Node
var _was_burned: bool = false
var _blows: CreatureBlows = CreatureBlows.new()
var _body: CreatureBody = CreatureBody.new()
var _voice: CreatureVoice = CreatureVoice.new()
var _hunt_by_species: Dictionary[Species, Callable] = {
	Species.BOAR: _hunt_close,
	Species.SLIME: _hunt_close,
	Species.SLIME_BRUTE: _hunt_close,
	Species.WOLF: _hunt_in_pack,
	Species.GOBLIN_RAGGED: _hunt_close,
	Species.GOBLIN: _hunt_close,
	Species.BANDIT: _hunt_in_pack,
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
	_circle_angle = _random.randf() * TAU
	vitals.max_by_pool = {Vitals.Pool.HEALTH: CreatureStats.HEALTH_BY_SPECIES[species]}
	vitals.died.connect(_die)
	add_child(vitals)
	_body.build(species, is_archer)
	add_child(_body)
	_voice.species = species
	add_child(_voice)
	add_to_group(Destruction.WORLD_IMPACT_GROUP)


## Fixa a semente do sorteio do bicho (antes de entrar na árvore, que o _ready já sorteia).
func seed_random(value: int) -> void:
	_random.seed = value


func _physics_process(delta: float) -> void:
	var act: Callable = _act_by_mood[_mood]

	_seconds += delta
	_cooldown = maxf(_cooldown - delta, 0.0)
	_stun = maxf(_stun - delta, 0.0)
	_stun_guard = maxf(_stun_guard - delta, 0.0)

	if _stun <= 0.0:
		act.call(delta)

	_body.follow(
		delta,
		vitals.share(Vitals.Pool.HEALTH),
		_ground_speed,
		CreatureStats.SPEED_BY_SPECIES[species].x
	)
	_ground_speed = 0.0
	_keep_apart()
	_stick_to_ground()


## No aviso do golpe (recuando antes de morder ou bater).
func is_winding_up() -> bool:
	return _windup > 0.0


## Parado logo depois do golpe: a abertura para revidar.
func is_recovering() -> bool:
	return _recover > 0.0


## Lobo com a vez do bote do bando: fechando no jogador, no aviso ou assentando da mordida.
func has_lunge_turn() -> bool:
	var is_busy: bool = _is_closing or _windup > 0.0 or _recover > 0.0

	return is_busy and _mood == Mood.HUNT and not vitals.is_dead()


func mood() -> Mood:
	return _mood


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var author: Node = BlowAuthor.of(context)
	var energy: float = impact.energy_at(CreatureShape.point_toward(self, impact))
	var damage: float = Vitals.damage_from_energy(energy)
	var push: Vector3 = Vector3(impact.direction.x, 0.0, impact.direction.z).normalized()
	var is_blocked: bool = CreatureBlows.is_guarded(self, impact)

	if author is Creature or damage <= 0.0 or vitals.is_dead():
		return

	damage = _blows.damage_through(self, impact, damage, is_blocked)

	if damage <= 0.0:
		return

	_last_striker = author
	_was_burned = context is Fireball or context is ExplosionSpell
	_body.show_hit(is_blocked)

	if not is_blocked:
		global_position += push * minf(damage * KNOCKBACK_PER_DAMAGE, KNOCKBACK_MAX)

	vitals.take_damage(damage)
	_alert_group()
	var is_breaking: bool = (
		species == Species.BOAR
		and _mood != Mood.FLEE
		and vitals.share(Vitals.Pool.HEALTH) <= FLEE_SHARE
	)

	_stagger(is_blocked, BREAK_STUN_SECONDS if is_breaking else 0.0)

	if is_breaking:
		_mood = Mood.FLEE
		_flee_seconds = FLEE_SECONDS
		_windup = 0.0


## Atordoado: o aviso em curso é perdido (o golpe não sai) e a vez do bote do bando é largada.
func is_stunned() -> bool:
	return _stun > 0.0


## forced: atordoa por isto mesmo dentro da imunidade (o golpe que quebra o javali).
func _stagger(is_blocked: bool, forced: float = 0.0) -> void:
	var stun: float = maxf(CreatureStats.STUN_BY_SPECIES[species], forced)
	var is_guarded: bool = forced <= 0.0 and (_stun > 0.0 or _stun_guard > 0.0)

	if is_blocked or stun <= 0.0 or is_guarded or vitals.is_dead():
		return

	_stun = stun
	_stun_guard = stun + STUN_GUARD_SECONDS
	_windup = 0.0
	_is_closing = false
	_body.stagger()


## Este e o bando todo saem atrás do jogador (quem estiver fugindo continua fugindo).
func alert() -> void:
	if _mood == Mood.WANDER or _mood == Mood.GO_HOME:
		_mood = Mood.HUNT


func _alert_group() -> void:
	alert()

	for member in group:
		if is_instance_valid(member) and not member.vitals.is_dead():
			member.alert()


func _wander(delta: float) -> void:
	var aggro: float = CreatureStats.AGGRO_BY_SPECIES[species]
	var flat_to_target: Vector3 = _flat(_wander_target - global_position)

	if aggro > 0.0 and _distance_to_prey() <= aggro:
		_alert_group()

		return

	if flat_to_target.length() > 0.3:
		_move_along(flat_to_target, CreatureStats.SPEED_BY_SPECIES[species].x, delta)

		return

	_wander_pause -= delta

	if _wander_pause <= 0.0:
		_wander_pause = _random.randf_range(WANDER_PAUSE.x, WANDER_PAUSE.y)
		_wander_target = (
			home
			+ (
				Vector3(_random.randf_range(-1.0, 1.0), 0.0, _random.randf_range(-1.0, 1.0))
				* WANDER_RADIUS
			)
		)


func _hunt(delta: float) -> void:
	var hunt: Callable = _hunt_by_species[species]

	var is_too_far: bool = _flat(global_position - home).length() > LEASH_DISTANCE

	# Dentro dos muros da vila não se luta: o bicho desiste e volta.
	if prey == null or is_too_far or PlayerCombat.is_at_peace(prey):
		_mood = Mood.GO_HOME
		_windup = 0.0

		return

	# Caçado, o jogador está em luta: a corrida gasta estamina (PlayerCombat.is_fighting).
	if prey.has_node(^"PlayerCombat"):
		(prey.get_node(^"PlayerCombat") as PlayerCombat).feel_fight()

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
	_move_along(away, CreatureStats.SPEED_BY_SPECIES[species].y * FLEE_SPEED_SHARE, delta)

	if _flee_seconds <= 0.0:
		_mood = Mood.HUNT


func _go_home(delta: float) -> void:
	var to_home: Vector3 = _flat(home - global_position)

	if to_home.length() <= HOME_REACHED:
		_mood = Mood.WANDER
		_wander_target = home
		vitals.refill()

		return

	_move_along(to_home, CreatureStats.SPEED_BY_SPECIES[species].y, delta)


## Vai direto e golpeia ao chegar (javali, slime aos pulos, slime forte e goblins de perto).
func _hunt_close(delta: float) -> void:
	var to_prey: Vector3 = _flat(prey.global_position - global_position)

	if to_prey.length() > CreatureStats.REACH_BY_SPECIES[species]:
		_move_along(to_prey, CreatureStats.SPEED_BY_SPECIES[species].y, delta)

		return

	_face(to_prey, delta)

	if _cooldown <= 0.0:
		_windup = CreatureStats.WINDUP_BY_SPECIES[species]
		_body.wind_up(_windup)
		_voice.sound(CreatureVoice.Phase.WINDUP)


## Lobo e bandido: rodeiam o jogador; um do bando por vez fecha, golpeia e assenta, só então o
## próximo sai da roda (juntos, 3-4 batiam quase no mesmo instante, sem abertura para revidar).
func _hunt_in_pack(delta: float) -> void:
	var to_prey: Vector3 = _flat(prey.global_position - global_position)
	var around: Vector3
	var to_spot: Vector3

	if _cooldown <= 0.0 and (_is_closing or _is_lunger()):
		_is_closing = true
		_hunt_close(delta)

		return

	_circle_angle += CIRCLE_TURNS_PER_SECOND * TAU * delta
	around = Vector3(sin(_circle_angle), 0.0, cos(_circle_angle)) * CIRCLE_RADIUS
	to_spot = _flat(prey.global_position + around - global_position)
	_move_along(to_spot, CreatureStats.SPEED_BY_SPECIES[species].y * CIRCLE_SPEED_SHARE, delta)
	_face(to_prey, delta)


## Arqueiro: se afasta de quem chega perto, chega até o alcance e atira.
func _hunt_from_afar(delta: float) -> void:
	var to_prey: Vector3 = _flat(prey.global_position - global_position)
	var distance: float = to_prey.length()

	if distance < ARCHER_CORNERED:
		_hunt_close(delta)

		return

	if distance < ARCHER_KEEP:
		_move_along(-to_prey, CreatureStats.SPEED_BY_SPECIES[species].x * 2.0, delta)
		_face(to_prey, delta)

		return

	if distance > ARROW_RANGE:
		_move_along(to_prey, CreatureStats.SPEED_BY_SPECIES[species].y, delta)

		return

	_face(to_prey, delta)

	if _cooldown <= 0.0:
		_shoot()


## Nenhum outro do bando está com a vez do bote (os bichos pensam um de cada vez: o primeiro
## pronto pega a vez e os outros já a veem).
func _is_lunger() -> bool:
	for member in group:
		if member != self and is_instance_valid(member) and member.has_lunge_turn():
			return false

	return true


func _wind_up(delta: float) -> void:
	_windup -= delta

	if _windup > 0.0:
		return

	_strike()


func _strike() -> void:
	var forward: Vector3 = global_basis.z
	var reach: float = CreatureStats.REACH_BY_SPECIES[species]
	var energy: float = CreatureStats.ENERGY_BY_SPECIES[species]
	var point: Vector3 = global_position + forward * reach * 0.7 + Vector3.UP * 0.9
	var impact: Impact = Impact.new(point, forward, STRIKE_RADIUS, energy)

	_cooldown = CreatureStats.COOLDOWN_BY_SPECIES[species]
	_recover = CreatureStats.RECOVER_BY_SPECIES[species]
	_is_closing = false
	global_position += forward * 0.4
	_voice.sound(CreatureVoice.Phase.STRIKE)
	Destruction.strike(impact, self)


func _shoot() -> void:
	var from: Vector3 = global_position + Vector3.UP * ARROW_HEIGHT + global_basis.z * 0.5

	_cooldown = ARROW_COOLDOWN
	_body.shoot()
	_voice.sound(CreatureVoice.Phase.BOWSTRING)
	CreatureArrow.loose(self, from, prey.global_position + Vector3.UP * ARROW_HEIGHT, ARROW_ENERGY)


func _move_along(direction: Vector3, speed: float, delta: float) -> void:
	var step: Vector3 = direction.normalized() * speed * delta
	var ahead: Vector3 = global_position + direction.normalized() * 1.0

	_face(direction, delta)

	if is_water.is_valid() and is_water.call(ahead.x, ahead.z):
		_wander_target = global_position

		return

	step = CreatureShape.slide_past_walls(self, step)

	if step.is_zero_approx():
		_wander_target = global_position

		return

	global_position += step
	_ground_speed = step.length() / delta


func _face(direction: Vector3, delta: float) -> void:
	var yaw: float = atan2(direction.x, direction.z)

	if direction.length_squared() < 0.0001:
		return

	rotation.y = lerp_angle(rotation.y, yaw, minf(TURN_RATE * delta, 1.0))


func _keep_apart() -> void:
	global_position += CreatureShape.push_apart(self, group, prey)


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
	var xp: float = CreatureStats.XP_BY_SPECIES[species]

	if _last_striker is PlayerController:
		get_tree().call_group(PlayerCombat.XP_GROUP, &"earn_xp", xp)
		get_tree().call_group(Inventory.GROUP, &"pick_up_loot", species, _random.randi(), _was_burned)
		get_tree().call_group(QuestLog.GROUP, &"count_kill", species)

	set_physics_process(false)
	remove_from_group(Destruction.WORLD_IMPACT_GROUP)
	died.emit(self)
	_body.vanish(queue_free)


func _distance_to_prey() -> float:
	return _flat(prey.global_position - global_position).length() if prey != null else INF


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
