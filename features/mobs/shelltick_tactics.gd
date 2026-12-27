class_name ShelltickTactics
extends ArmorTactics
## O Shelltick, o carrapato de casco: espera grudado no teto; quem passa embaixo ouve o estalo, vê o
## anel no chão e tem meio segundo para sair. No chão ele anda devagar e salta. Se acerta, gruda nas
## costas e suga: rolar solta e o deixa atordoado. Cheio, cai sozinho, lento, com o saco à mostra,
## e o golpe dói três vezes mais; morto com o saco cheio, estoura, e o cheiro chama os lobos.
## Agarrado na Old Barrow e no gado (TickRiders). Referências: os bichos que se agarram em Dragon's
## Dogma 2, os sanguessugas de Blighttown (Dark Souls), a emboscada do teto de Resident Evil.
## Números do Claude.

enum Step { HANG, DROP, WALK, CROUCH, LEAP, LATCH, FULL }

const ROLE: String = "shelltick"
const BELOW: float = 2.4
const SIGHT: float = 12.0
const HILL: float = 5.0
## Até onde há teto para se grudar, e o mais baixo em que ele ainda espera.
const CEILING: Vector2 = Vector2(2.4, 16.0)
## Teto mais em pé que isto (normal.y) não o entorta: ele fica pendurado reto.
const STEEPEST: float = -0.45
const DROP_SECONDS: float = 0.6
const LANDS_ON: float = 1.0
const LEAP_FROM: Vector2 = Vector2(1.4, 4.2)
const CROUCH_SECONDS: float = 0.55
const LEAP_SECONDS: float = 0.4
const LEAP_SPEED: float = 9.0
const LEAP_EVERY: float = 4.0
const HOLDS: float = 0.95
## Sangue: por gole, de quanto em quanto tempo, e até encher. Nunca mata: para neste resto de vida.
const SIP: float = 0.018
const SIP_EVERY: float = 0.45
const FILLS_AFTER: float = 6.0
const SPARES: float = 0.08
const SHAKEN_SECONDS: float = 2.6
const FULL_SECONDS: float = 9.0
const FULL_PACE: float = 0.35
## O sangue que estoura à morte, até onde o cheiro vai e quem vem por ele.
const BURSTS_FROM: float = 0.4
const SCENT: float = 60.0
const SMELLS_BLOOD: Array[Creature.Species] = [Creature.Species.WOLF]

var step: Step = Step.HANG
## A altura do teto acima do chão dele; 0: não há teto, já está no chão.
var perch: float = -1.0
## Para onde a pedra do teto está virada, no corpo dele: as costas ficam coladas nela.
var hold: Vector3 = Vector3.DOWN
## Quanto de sangue ele tem (0 a 1).
var blood: float = 0.0

var _left: float = 0.0
var _wait: float = 1.0
var _way: Vector3 = Vector3.ZERO
var _usual: Callable
var _steps: Dictionary[Step, Callable] = {
	Step.HANG: _hang,
	Step.DROP: _drop,
	Step.WALK: _walk,
	Step.CROUCH: _crouch,
	Step.LEAP: _leap,
	Step.LATCH: _latch,
	Step.FULL: _full,
}


func _init() -> void:
	role = ROLE
	storey = HILL
	is_silent = true


func hunt_of(creature: Creature, usual: Callable) -> Callable:
	_usual = usual

	if not creature.died.is_connected(_burst):
		creature.died.connect(_burst)

	return _go.bind(creature)


func sight(_species: Creature.Species) -> float:
	return BELOW if step == Step.HANG else SIGHT


func has_shield() -> bool:
	return false


## Quanto do salto ou da queda já foi (0 a 1), para o corpo.
func progress() -> float:
	var whole: float = {Step.DROP: DROP_SECONDS, Step.LEAP: LEAP_SECONDS}.get(step, 1.0)

	return clampf(1.0 - _left / whole, 0.0, 1.0)


func is_on_back() -> bool:
	return step == Step.LATCH


## O golpe em quem está cheio dói mais.
func wound_scale() -> float:
	return 3.0 if step == Step.FULL else 1.0


## Mede o teto uma vez, do chão dele para cima, e para onde a pedra está virada ali.
func find_perch(creature: Creature) -> void:
	var foot: Vector3 = creature.global_position + Vector3.UP * 0.5
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		foot, foot + Vector3.UP * CEILING.y, Destruction.WORLD_LAYER
	)
	var hit: Dictionary = creature.get_world_3d().direct_space_state.intersect_ray(ray)

	perch = hit["position"].y - creature.global_position.y if not hit.is_empty() else 0.0

	if perch < CEILING.x:
		perch = 0.0
		step = Step.WALK
	elif hit["normal"].y < STEEPEST:
		hold = creature.global_basis.inverse() * hit["normal"]


func _go(delta: float, creature: Creature) -> void:
	_wait = maxf(_wait - delta, 0.0)
	_left = maxf(_left - delta, 0.0)
	_steps[step].call(delta, creature)


func _hang(_delta: float, creature: Creature) -> void:
	step = Step.DROP
	_left = DROP_SECONDS
	creature._voice.sound(CreatureVoice.Phase.WINDUP)
	WarnRing.lay(creature.get_parent(), creature.global_position, LANDS_ON, DROP_SECONDS)


func _drop(_delta: float, creature: Creature) -> void:
	if _left > 0.0:
		return

	FallDust.burst(creature.get_parent(), creature.global_position, 0.8)
	step = Step.WALK
	_wait = 1.2

	# O do gado caiu cheio: não tem onde pôr mais, foge.
	if blood >= 1.0:
		step = Step.FULL
		_left = FULL_SECONDS

		return

	if creature._distance_to_prey() < LANDS_ON:
		_hold_on(creature)


func _walk(delta: float, creature: Creature) -> void:
	var distance: float = creature._distance_to_prey()

	if _wait <= 0.0 and distance > LEAP_FROM.x and distance < LEAP_FROM.y:
		step = Step.CROUCH
		_left = CROUCH_SECONDS
		creature._voice.sound(CreatureVoice.Phase.WINDUP)
	else:
		_usual.call(delta)


func _crouch(delta: float, creature: Creature) -> void:
	var to_prey: Vector3 = creature._flat(creature.prey.global_position - creature.global_position)

	creature._face(to_prey, delta)

	if _left <= 0.0:
		step = Step.LEAP
		_left = LEAP_SECONDS
		_way = to_prey.normalized()


func _leap(delta: float, creature: Creature) -> void:
	creature._face(_way, delta)
	creature._move_along(_way, LEAP_SPEED, delta, false)

	if creature._distance_to_prey() < HOLDS and not _is_rolling(creature.prey):
		_hold_on(creature)
	elif _left <= 0.0:
		step = Step.WALK
		_wait = LEAP_EVERY
		creature._recover = 0.9


func _hold_on(creature: Creature) -> void:
	if _is_rolling(creature.prey) or PlayerCombat.is_fallen(creature.prey):
		return

	step = Step.LATCH
	_left = SIP_EVERY
	creature._voice.sound(CreatureVoice.Phase.STRIKE)


## Nas costas dele: vai junto, bebe de gole em gole, e a rolada o arranca.
func _latch(delta: float, creature: Creature) -> void:
	var hero: Node3D = creature.prey
	var model: Node3D = hero.get_node_or_null(^"CharacterModel") as Node3D
	var ahead: Vector3 = (model if model != null else hero).global_basis.z
	var combat: PlayerCombat = hero.get_node_or_null(^"PlayerCombat") as PlayerCombat

	creature.global_position = hero.global_position - ahead.normalized() * 0.28
	creature.global_rotation.y = atan2(ahead.x, ahead.z)
	blood = minf(blood + delta / FILLS_AFTER, 1.0)

	if _is_rolling(hero) or combat == null:
		_fall_off(creature, Step.WALK, -ahead)
		creature._stun = SHAKEN_SECONDS

		return

	if _left <= 0.0:
		_left = SIP_EVERY

		if combat.vitals.share(Vitals.Pool.HEALTH) > SPARES:
			combat.vitals.take_damage(combat.vitals.maximum(Vitals.Pool.HEALTH) * SIP)

	if blood >= 1.0 or PlayerCombat.is_fallen(hero):
		_fall_off(creature, Step.FULL, -ahead)
		_left = FULL_SECONDS


func _fall_off(creature: Creature, next: Step, away: Vector3) -> void:
	step = next
	_wait = LEAP_EVERY
	creature.global_position += away.normalized() * 0.9
	FallDust.burst(creature.get_parent(), creature.global_position, 0.6)


## Cheio: arrasta-se para longe, até digerir.
func _full(delta: float, creature: Creature) -> void:
	var away: Vector3 = creature._flat(creature.global_position - creature.prey.global_position)

	creature._move_along(
		away, CreatureStats.SPEED_BY_SPECIES[creature.species].y * FULL_PACE, delta
	)
	blood = clampf(_left / FULL_SECONDS, 0.0, 1.0)

	if _left <= 0.0:
		step = Step.WALK


## Morto com sangue no saco, ele estoura, e os lobos de perto vêm atrás do cheiro.
func _burst(creature: Creature) -> void:
	if blood < BURSTS_FROM:
		return

	FallDust.burst(creature.get_parent(), creature.global_position, 1.4)

	for node in creature.get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		var wolf: Creature = node as Creature

		if (
			wolf != null
			and wolf.species in SMELLS_BLOOD
			and wolf.global_position.distance_to(creature.global_position) < SCENT
		):
			wolf.alert()


static func _is_rolling(prey: Node3D) -> bool:
	var dodge: PlayerDodge = prey.get_node_or_null(^"PlayerDodge") as PlayerDodge

	return dodge != null and dodge.is_rolling()
