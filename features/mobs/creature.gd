class_name Creature
extends Node3D
## Bicho de luta do primeiro andar (javali, slime, slime forte, lobo, goblin comum, goblin 2,
## bandido): passeia perto de casa, caça o jogador do jeito da espécie, avisa antes de golpear
## (tempo de erguer o escudo ou sair da frente), apanha pelo grupo world_impact como todo o resto,
## morre e some. Um bicho atacado chama o bando inteiro. Números em CreatureStats; porquês em
## docs/combate_andar1.md e, do bandido (broquel, CreatureBlows), docs/combate_bandidos.md.

signal died(creature: Creature)

enum Species { BOAR, SLIME, SLIME_BRUTE, WOLF, GOBLIN_RAGGED, GOBLIN, BANDIT }
enum Mood { WANDER, NOTICE, HUNT, FLEE, GO_HOME }

## Viu o jogador: vira para ele e se assusta por isto antes de sair correndo (no Zelda o "!", no
## Elden Ring o inimigo se vira e saca): o tempo de escolher entre bater primeiro ou fugir.
const NOTICE_SECONDS: float = 0.6
## O javali foge com esta parte da vida, por este tempo.
const FLEE_SHARE: float = 0.2
const FLEE_SECONDS: float = 6.0
## O golpe que quebra o javali (vida em FLEE_SHARE) o atordoa por isto antes da fuga, mesmo logo
## depois de outro atordoamento: ele leva, cambaleia e só então sai correndo (pedido do dono).
const BREAK_STUN_SECONDS: float = 1.1
## Bola de fogo ou explosão que estoura a menos disto e não fere: quem passeava se assusta.
const BLAST_SCARE_RANGE: float = 15.0
## Longe assim de casa, desiste e volta (e se cura ao chegar).
const LEASH_DISTANCE: float = 45.0
const TURN_RATE: float = 10.0
## Lobos rodeiam a esta distância, um de cada vez avança.
const CIRCLE_RADIUS: float = 6.0
const CIRCLE_TURNS_PER_SECOND: float = 0.08
const CIRCLE_SPEED_SHARE: float = 0.55
## Golpe pesado: às vezes, no lugar do golpe da espécie, um aviso longo e bem lido, com o mesmo
## dano (dificuldade é decisão do dono). Entre um golpe e outro o bicho dá passos de lado e o
## intervalo varia: antes cada espécie repetia o mesmo golpe parado, no mesmo ritmo (relatório de
## 2026-12-09, F10; o soldado do Elden Ring tem vários golpes e circula).
const HEAVY_CHANCE: float = 0.35
const HEAVY_WINDUP: float = 0.8
const HEAVY_ENERGY_SHARE: float = 1.0
const COOLDOWN_SPREAD: float = 0.3
const STRAFE_SPEED_SHARE: float = 0.8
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
## Tamanho deste bicho sobre o da espécie (corpo, cápsula de acerto e alcance do golpe); quem
## põe os bichos no mundo sorteia (CreatureRings.SIZE_SPREAD).
var size: float = 1.0
## Luta variada: a pausa do susto antes da perseguição, o golpe pesado, o passo de lado e o ritmo
## que muda (relatório de 2026-12-09, F10 e F18). Cada um deles sozinho tira uma luta das faixas
## de tests/unit/test_creature_balance.gd, e dificuldade é decisão do dono: desligada até ele
## decidir. Sem ela o "!" do susto aparece do mesmo jeito, com o bicho já correndo.
var is_varied: bool = false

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
var _notice_seconds: float = 0.0
var _is_heavy: bool = false
var _strafe_side: float = 1.0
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
## Rodeando a presa à espera da vez (neste quadro): o corpo anda em guarda.
var _is_wary: bool = false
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
	Mood.WANDER: CreatureRoam.wander.bind(self),
	Mood.NOTICE: _notice,
	Mood.HUNT: _hunt,
	Mood.FLEE: CreatureRoam.flee.bind(self),
	Mood.GO_HOME: CreatureRoam.go_home.bind(self),
}


func _ready() -> void:
	home = global_position
	_wander_target = home
	_circle_angle = _random.randf() * TAU
	vitals.max_by_pool = {Vitals.Pool.HEALTH: CreatureStats.HEALTH_BY_SPECIES[species]}
	vitals.died.connect(_die)
	add_child(vitals)
	_body.build(species, is_archer)
	_body.scale = Vector3.ONE * size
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
		CreatureStats.SPEED_BY_SPECIES[species].x,
		_is_wary
	)
	_ground_speed = 0.0
	_is_wary = false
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


## A cápsula do corpo (raio, altura) neste tamanho.
func body_size() -> Vector2:
	return CreatureStats.BODY_BY_SPECIES[species] * size


func mood() -> Mood:
	return _mood


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var author: Node = BlowAuthor.of(context)
	var energy: float = impact.energy_at(CreatureShape.point_toward(self, impact))
	var damage: float = CreatureBlows.damage_of(impact, energy, context)
	var push: Vector3 = Vector3(impact.direction.x, 0.0, impact.direction.z).normalized()
	var is_blocked: bool = CreatureBlows.is_guarded(self, impact)

	if author is Creature or vitals.is_dead():
		return

	if damage <= 0.0:
		_scare(impact, context)

		return

	damage = _blows.damage_through(self, impact, damage, is_blocked)

	if damage <= 0.0:
		return

	_last_striker = author
	BlowFeel.landed(context)
	_was_burned = context is Fireball or GroundBlast.radius_of(impact, context) > 0.0
	_body.show_hit(is_blocked, BlowMark.of(self, impact, context))
	HitSparks.burst(get_parent(), CreatureShape.point_toward(self, impact), push, is_blocked)
	if not is_blocked:
		global_position += _body.slid(push * minf(damage * KNOCKBACK_PER_DAMAGE, KNOCKBACK_MAX))

	vitals.take_damage(damage)
	_alert_group()
	var is_breaking: bool = (
		species == Species.BOAR
		and _mood != Mood.FLEE
		and vitals.share(Vitals.Pool.HEALTH) <= FLEE_SHARE
	)

	_stagger(is_blocked, _blows.forced_stun(species, _seconds, is_breaking, is_blocked))

	if is_breaking:
		_mood = Mood.FLEE
		_flee_seconds = FLEE_SECONDS
		_windup = 0.0


## O estrondo de fogo que não feriu: quem passeava encara o jogador e sai atrás dele; o javali,
## que não briga sem apanhar, foge e depois volta para casa.
func _scare(impact: Impact, context: Node3D) -> void:
	var is_blast: bool = context is Fireball or GroundBlast.radius_of(impact, context) > 0.0
	var is_near: bool = _flat(impact.origin - global_position).length() <= BLAST_SCARE_RANGE

	if not is_blast or not is_near or _mood != Mood.WANDER:
		return

	if CreatureStats.AGGRO_BY_SPECIES[species] > 0.0:
		CreatureRoam.notice(self)

		return

	_mood = Mood.FLEE
	_flee_seconds = FLEE_SECONDS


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
	if _mood in [Mood.WANDER, Mood.NOTICE, Mood.GO_HOME]:
		_mood = Mood.HUNT


func _alert_group() -> void:
	alert()

	for member in group:
		if is_instance_valid(member) and not member.vitals.is_dead():
			member.alert()


## O susto de quem viu o jogador: encara e, passado NOTICE_SECONDS, sai com o bando atrás dele.
func _notice(delta: float) -> void:
	_notice_seconds -= delta

	if prey != null:
		_face(_flat(prey.global_position - global_position), delta)

	if _notice_seconds <= 0.0:
		_alert_group()


func _hunt(delta: float) -> void:
	var hunt: Callable = _hunt_by_species[species]

	var is_too_far: bool = _flat(global_position - home).length() > LEASH_DISTANCE

	# Dentro dos muros da vila não se luta: o bicho desiste e volta. Over a fallen player too: it
	# leaves the body instead of standing by it.
	if (
		prey == null
		or is_too_far
		or PlayerCombat.is_at_peace(prey)
		or PlayerCombat.is_fallen(prey)
	):
		_mood = Mood.GO_HOME
		_windup = 0.0

		return

	# Caçado, o jogador está em combate (PlayerCombat.is_fighting).
	PlayerCombat.feel_hunted(prey, self)

	if _windup > 0.0:
		_wind_up(delta)

		return

	if _recover > 0.0:
		_recover -= delta

		return

	if is_archer:
		CreatureArcher.hunt(self, delta)

		return

	hunt.call(delta)


## Vai direto e golpeia ao chegar (javali, slime aos pulos, slime forte e goblins de perto).
func _hunt_close(delta: float) -> void:
	var to_prey: Vector3 = _flat(prey.global_position - global_position)

	if to_prey.length() > CreatureStats.REACH_BY_SPECIES[species] * size:
		_move_along(to_prey, CreatureStats.SPEED_BY_SPECIES[species].y, delta)

		return

	_face(to_prey, delta)

	if _cooldown > 0.0:
		if is_varied:
			_strafe(to_prey, delta)

		return

	_wind_up_blow()


## O aviso de um golpe: o da espécie ou, às vezes, o pesado (o clipe Attack mais lento).
func _wind_up_blow() -> void:
	var species_windup: float = CreatureStats.WINDUP_BY_SPECIES[species]

	_is_heavy = is_varied and _random.randf() < HEAVY_CHANCE
	_windup = HEAVY_WINDUP if _is_heavy else species_windup
	_body.wind_up(_windup, species_windup / _windup)
	_voice.sound(CreatureVoice.Phase.WINDUP)


## Esperando o próximo golpe: passos de lado em volta do jogador, de frente para ele.
func _strafe(to_prey: Vector3, delta: float) -> void:
	var side: Vector3 = to_prey.cross(Vector3.UP).normalized() * _strafe_side
	var speed: float = CreatureStats.SPEED_BY_SPECIES[species].x * STRAFE_SPEED_SHARE

	_move_along(side, speed, delta, false)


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

	_is_wary = true
	_circle_angle += CIRCLE_TURNS_PER_SECOND * TAU * delta
	around = Vector3(sin(_circle_angle), 0.0, cos(_circle_angle)) * CIRCLE_RADIUS
	to_spot = _flat(prey.global_position + around - global_position)
	_move_along(to_spot, CreatureStats.SPEED_BY_SPECIES[species].y * CIRCLE_SPEED_SHARE, delta)
	_face(to_prey, delta)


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
	var reach: float = CreatureStats.REACH_BY_SPECIES[species] * size
	var energy: float = (
		CreatureStats.ENERGY_BY_SPECIES[species] * (HEAVY_ENERGY_SHARE if _is_heavy else 1.0)
	)
	var point: Vector3 = global_position + forward * reach * 0.7 + Vector3.UP * 0.9
	var impact: Impact = Impact.new(point, forward, STRIKE_RADIUS, energy)

	_cooldown = CreatureStats.COOLDOWN_BY_SPECIES[species]

	if is_varied:
		_cooldown *= _random.randf_range(1.0 - COOLDOWN_SPREAD, 1.0 + COOLDOWN_SPREAD)
		_strafe_side = -1.0 if _random.randf() < 0.5 else 1.0

	_recover = CreatureStats.RECOVER_BY_SPECIES[species]
	_is_closing = false
	global_position += forward * 0.4
	_voice.sound(CreatureVoice.Phase.STRIKE)
	Destruction.strike(impact, self)


## is_facing: vira para onde anda (de lado em volta do jogador, não).
func _move_along(direction: Vector3, speed: float, delta: float, is_facing: bool = true) -> void:
	var step: Vector3 = direction.normalized() * speed * delta
	var ahead: Vector3 = global_position + direction.normalized() * 1.0

	if is_facing:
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
		get_tree().call_group(
			Inventory.GROUP, &"pick_up_loot", species, _random.randi(), _was_burned
		)
		get_tree().call_group(QuestLog.GROUP, &"count_kill", species)

	set_physics_process(false)
	remove_from_group(Destruction.WORLD_IMPACT_GROUP)
	died.emit(self)
	_body.die(_random.randi(), queue_free, _was_burned)


func _distance_to_prey() -> float:
	return _flat(prey.global_position - global_position).length() if prey != null else INF


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
