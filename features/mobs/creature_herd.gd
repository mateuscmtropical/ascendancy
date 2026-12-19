class_name CreatureHerd
extends RefCounted
## Os bichos de rebanho (vaca, cavalo, porco, zebra) são Creature como o javali e o lobo: mesma
## vida, barra, nome, golpe, morte, saque, XP, lugares e teto de vivos (pedido do dono, 19/12: "tudo
## deve ser tratado igual, cada um só tem comportamentos diferentes"). Aqui fica só o comportamento:
## não caçam; pastam devagar, viram antes de andar, e quem apanha foge com o rebanho todo, como no
## Zelda Breath of the Wild e no Red Dead Redemption 2. Números do Claude, dono não escolheu.

const SPECIES: Array[Creature.Species] = [
	Creature.Species.COW,
	Creature.Species.HORSE,
	Creature.Species.PIG,
	Creature.Species.ZEBRA,
]
const GRAZE_SECONDS: Vector2 = Vector2(4.0, 11.0)
const ROAM_RADIUS: float = 9.0
const ARRIVAL_DISTANCE: float = 0.3
## Vira no lugar até o alvo ficar a menos disso da frente (radianos), aí começa a andar.
const START_WALK_ANGLE: float = 0.35
const TURN_RATE: float = 1.8
## Chamado, espera entre chamados (s) e batidas de casco por metro. A zebra não tem gravação.
const SOUNDS_BY_SPECIES: Dictionary[Creature.Species, Array] = {
	Creature.Species.COW:
	[preload("res://art/audio/creatures/cow_moo.tres"), Vector2(25.0, 60.0), 2.2],
	Creature.Species.PIG:
	[preload("res://art/audio/creatures/pig_grunt.tres"), Vector2(6.0, 18.0), 4.0],
	Creature.Species.HORSE:
	[preload("res://art/audio/creatures/horse_calls.tres"), Vector2(30.0, 75.0), 2.5],
}
const HOOVES: AudioStream = preload("res://art/audio/creatures/hoof_dirt.tres")
const HOOF_VOLUME_DB: float = -18.0


static func has(species: Creature.Species) -> bool:
	return species in SPECIES


## Pasta parado e, de vez em quando, caminha até outro ponto perto de casa (ou do cercado dele).
static func graze(delta: float, creature: Creature) -> void:
	var to_target: Vector3 = creature._flat(creature._wander_target - creature.global_position)
	var forward: Vector3 = creature.global_basis.z

	if to_target.length() > ARRIVAL_DISTANCE:
		_turn(to_target, delta, creature)

		if forward.angle_to(to_target) < START_WALK_ANGLE:
			creature._move_along(
				to_target, CreatureStats.SPEED_BY_SPECIES[creature.species].x, delta, false
			)

		return

	creature._wander_pause -= delta

	if creature._wander_pause <= 0.0:
		creature._wander_pause = creature._random.randf_range(GRAZE_SECONDS.x, GRAZE_SECONDS.y)
		creature._wander_target = _next_spot(creature)


## Dentro do cercado (pen, se há um); o ponto sem mudança é onde já está.
static func keep_in_pen(spot: Vector3, pen: Rect2) -> Vector3:
	if not pen.has_area():
		return spot

	return Vector3(
		clampf(spot.x, pen.position.x, pen.end.x), spot.y, clampf(spot.z, pen.position.y, pen.end.y)
	)


## O chamado e os cascos; nada para a espécie sem gravação.
static func give_voice(creature: Creature) -> void:
	var settings: Array = SOUNDS_BY_SPECIES.get(creature.species, [])
	var sounds: AnimalSounds = AnimalSounds.new()

	if settings.is_empty():
		sounds.free()

		return

	sounds.calls = settings[0]
	sounds.call_gap_seconds = settings[1]
	sounds.steps_per_meter = settings[2]
	sounds.steps = HOOVES
	sounds.steps_volume_db = HOOF_VOLUME_DB
	sounds.position = Vector3.UP * CreatureStats.BELLY_BY_SPECIES[creature.species]
	creature.add_child(sounds)


static func _turn(toward: Vector3, delta: float, creature: Creature) -> void:
	creature.rotation.y = rotate_toward(
		creature.rotation.y, atan2(toward.x, toward.z), TURN_RATE * delta
	)


static func _next_spot(creature: Creature) -> Vector3:
	var away: Vector2 = Vector2.from_angle(creature._random.randf() * TAU) * ROAM_RADIUS
	var reach: float = sqrt(creature._random.randf())

	return keep_in_pen(creature.home + Vector3(away.x, 0.0, away.y) * reach, creature.pen)
