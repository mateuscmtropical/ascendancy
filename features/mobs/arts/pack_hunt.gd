class_name PackHunt
extends RefCounted
## A caça de quem anda em bando (lobo, bandido, armadura): rodeiam o herói e um de cada vez entra
## com a cadeia dele (CreatureArtist); depois do último acerto dela, um respiro, e vem o próximo. Os
## que esperam não ficam na mesma roda: trocam de lado, chegam perto para ameaçar e abrem de novo.
## Juntos, 3 ou 4 batiam quase no mesmo instante, sem abertura para revidar.

const TURNS_PER_SECOND: float = 0.08
## A que distância rodeiam, e a da ameaça.
const RADIUS: Vector2 = Vector2(4.6, 6.4)
const THREAT_RADIUS: float = 3.4
const THREAT_CHANCE: float = 0.3
const SWAP_CHANCE: float = 0.4
## O respiro do bando entre a cadeia de um e a do outro.
const BREATH: Vector2 = Vector2(0.25, 0.8)
const DANCE_SECONDS: Vector2 = Vector2(0.9, 2.4)
## O passo da roda muda de rumo aos poucos (por segundo), no ritmo em que o quadril vira.
const STEER: float = 9.0
## De quatro patas ninguém trota de costas: o corpo todo vai virado até isto (rad) do caminho, o
## quadril vira o resto e o pescoço traz os olhos para a presa.
const BEAST_ASIDE: float = 1.0

var _creature: Creature
var _angle: float = 0.0
var _side: float = 1.0
var _radius: float = RADIUS.y
var _dance_left: float = 0.0
## Há quanto tempo ninguém do bando tem a vez, e quanto este espera depois disso.
var _quiet: float = 0.0
var _breath: float = 0.0
var _velocity: Vector3 = Vector3.ZERO


func _init(creature: Creature) -> void:
	_creature = creature
	_angle = creature._random.randf() * TAU
	_breath = creature._random.randf_range(BREATH.x, BREATH.y)
	_dance_left = creature._random.randf_range(DANCE_SECONDS.x, DANCE_SECONDS.y)


func hunt(delta: float) -> void:
	var prey_at: Vector3 = _creature.prey.global_position
	var way: Vector3

	_quiet = _quiet + delta if _is_free() else 0.0

	if _creature._cooldown <= 0.0 and (_creature._is_closing or _quiet > _breath):
		_creature._is_closing = true
		_velocity = Vector3.ZERO
		_breath = _creature._random.randf_range(BREATH.x, BREATH.y)
		_creature._hunt_close(delta)

		return

	_dance(delta)
	_creature._is_wary = true
	_angle += TURNS_PER_SECOND * TAU * _side * delta
	way = prey_at + Vector3(sin(_angle), 0.0, cos(_angle)) * _radius - _creature.global_position
	way.y = 0.0

	if ArmorPost.is_on_other_floor(_creature):
		way = ArmorPost.way_to(_creature, prey_at)

	# No ponto da roda ele o acompanha, sem passar dele e voltar.
	_velocity = _velocity.lerp(
		way.limit_length(_speed(way.length()) * delta) / delta, 1.0 - exp(-STEER * delta)
	)

	if _is_running():
		_creature._move_along(_velocity, _velocity.length(), delta)

		return

	_creature._move_along(_velocity, _velocity.length(), delta, false)
	_creature._face(_front(_creature._flat(prey_at - _creature.global_position)), delta)


## A velocidade (m/s) até o lugar dele na roda, a gap metros.
func _speed(_gap: float) -> float:
	return CreatureStats.circle_speed(_creature.species)


## Correndo ele vira para onde vai; rodeando, encara a presa.
func _is_running() -> bool:
	return false


## Para onde o corpo olha na roda: a presa, com o passo de lado.
func _front(to_prey: Vector3) -> Vector3:
	var way: float = StrideTurn.angle_from(to_prey, _velocity)

	if not _creature.species in CreatureShape.LYING_SPECIES:
		return StrideTurn.facing(to_prey, _velocity)

	return to_prey.rotated(Vector3.UP, signf(way) * maxf(absf(way) - BEAST_ASIDE, 0.0))


## Nenhum outro do bando está com a vez (os bichos pensam um de cada vez: o primeiro pronto pega a
## vez e os outros já a veem).
func _is_free() -> bool:
	for member in _creature.group:
		if member != _creature and is_instance_valid(member) and member.has_lunge_turn():
			return false

	return true


func _dance(delta: float) -> void:
	_dance_left -= delta

	if _dance_left > 0.0:
		return

	_dance_left = _creature._random.randf_range(DANCE_SECONDS.x, DANCE_SECONDS.y)
	_side = -_side if _creature._random.randf() < SWAP_CHANCE else _side
	_radius = (
		THREAT_RADIUS
		if _creature._random.randf() < THREAT_CHANCE
		else _creature._random.randf_range(RADIUS.x, RADIUS.y)
	)
