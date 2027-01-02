extends GutTest
## A voz de luta dos bichos: cada espécie tem som de aviso e de golpe (e o goblin arqueiro, o da
## corda); tocam no momento certo do ataque e no barramento de efeitos.

const FLAT_GROUND: float = 0.0
const STEPS_PER_SECOND: int = 60
const CLOSE: Vector3 = Vector3(1.0, 0.0, 0.0)
## Entre o alcance máximo da esquiva da Hoarskull (2 m) e o mínimo da salva (3,6 m).
## Assim o teste de voz de golpe observa um ataque de contato ou de espinhos, não a corda da salva.
const HOAR_STRIKE_DISTANCE: Vector3 = Vector3(2.4, 0.0, 0.0)
## Esta semente começa perto, recua e usa a salva verdadeira dentro dos 4 s da prova.
const HOAR_RETREAT_SEED: int = 1371
## Dá para ele se chegar, escolher e abrir o golpe, qualquer que seja o sorteio.
const WATCH_SECONDS: float = 4.0

var _prey: Node3D
var _heard: Array[CreatureVoice.Phase] = []


func before_each() -> void:
	_prey = Node3D.new()
	_heard.clear()
	add_child_autofree(_prey)


func test_every_species_has_a_windup_and_a_strike_set_of_three() -> void:
	for species in _fighters():
		_assert_phase_set(species, CreatureVoice.Phase.WINDUP)
		_assert_phase_set(species, CreatureVoice.Phase.STRIKE)


func test_the_species_do_not_all_sound_the_same() -> void:
	var windup: CreatureVoice.Phase = CreatureVoice.Phase.WINDUP

	assert_ne(
		CreatureVoice.stream_for(Creature.Species.BOAR, windup),
		CreatureVoice.stream_for(Creature.Species.WOLF, windup)
	)
	assert_ne(
		CreatureVoice.stream_for(Creature.Species.SLIME, windup),
		CreatureVoice.stream_for(Creature.Species.SLIME_BRUTE, windup),
		"o slime forte tem voz mais grave"
	)


func test_a_close_creature_warns_and_then_strikes() -> void:
	for species in _fighters():
		var place: Vector3 = (
			HOAR_STRIKE_DISTANCE if species == Creature.Species.HOARSKULL else CLOSE
		)
		var creature: Creature = _spawn(species, place, false)

		_heard.clear()
		creature.alert()
		_step(creature, WATCH_SECONDS)

		assert_true(_heard.has(CreatureVoice.Phase.WINDUP), "aviso de %s" % species)
		assert_true(_heard.has(CreatureVoice.Phase.STRIKE), "golpe de %s" % species)
		assert_lt(
			_heard.find(CreatureVoice.Phase.WINDUP),
			_heard.find(CreatureVoice.Phase.STRIKE),
			"o aviso vem antes do golpe de %s" % species
		)


func test_hoarskull_warns_before_its_retreating_ice_volley() -> void:
	var creature: Creature = _spawn(Creature.Species.HOARSKULL, CLOSE, false, HOAR_RETREAT_SEED)

	creature.alert()
	for tick in ceili(WATCH_SECONDS * STEPS_PER_SECOND):
		creature._physics_process(1.0 / STEPS_PER_SECOND)
		if _heard.has(CreatureVoice.Phase.BOWSTRING):
			break

	assert_eq(creature._artist.current(), &"volley", "o som pertence à salva real de gelo")
	assert_true(_heard.has(CreatureVoice.Phase.WINDUP), "aviso da salva")
	assert_true(_heard.has(CreatureVoice.Phase.BOWSTRING), "som da soltura")
	assert_lt(_heard.find(CreatureVoice.Phase.WINDUP), _heard.find(CreatureVoice.Phase.BOWSTRING))


func test_the_archer_plays_the_bowstring() -> void:
	var archer: Creature = _spawn(Creature.Species.GOBLIN, Vector3(15.0, 0.0, 0.0), true)

	_step(archer, WATCH_SECONDS)

	assert_true(_heard.has(CreatureVoice.Phase.BOWSTRING))


func test_the_voices_play_on_the_effects_bus() -> void:
	var creature: Creature = _spawn(Creature.Species.WOLF, CLOSE, false)
	var voice: CreatureVoice = creature.get("_voice")

	for player in voice.get_children():
		assert_eq((player as AudioStreamPlayer3D).bus, CreatureVoice.BUS)


func test_monster_attacks_stand_out_without_raising_the_master_ceiling() -> void:
	var voice: CreatureVoice = CreatureVoice.new()
	var effects: int = AudioServer.get_bus_index(&"Effects")
	var limiter := AudioServer.get_bus_effect(effects, 0) as AudioEffectHardLimiter
	var master := AudioServer.get_bus_effect(0, 0) as AudioEffectHardLimiter

	add_child_autofree(voice)
	assert_true(AudioServer.is_bus_effect_enabled(effects, 0))
	assert_true(AudioServer.is_bus_effect_enabled(0, 0))
	assert_eq(master.ceiling_db, -1.0)
	assert_lte(limiter.ceiling_db, -3.0)
	assert_eq(limiter.pre_gain_db, 3.0)
	assert_eq(voice._players[CreatureVoice.Phase.WINDUP].volume_db, 1.0)
	assert_eq(voice._players[CreatureVoice.Phase.STRIKE].volume_db, 2.0)
	assert_eq(voice._players[CreatureVoice.Phase.BOWSTRING].volume_db, 3.0)


func _assert_phase_set(species: Creature.Species, phase: CreatureVoice.Phase) -> void:
	var sounds: AudioStreamRandomizer = CreatureVoice.stream_for(species, phase)

	assert_not_null(sounds, "%s fase %d" % [species, phase])
	assert_eq(sounds.streams_count, 3)


func _spawn(
	species: Creature.Species, spot: Vector3, is_archer: bool, fixed_seed: int = -1
) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.is_archer = is_archer
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	creature.position = spot
	creature.group = [creature]
	if fixed_seed >= 0:
		creature.seed_random(fixed_seed)
	add_child_autofree(creature)
	(creature.get("_voice") as CreatureVoice).sounded.connect(_heard.append)

	return creature


func _step(creature: Creature, seconds: float) -> void:
	for tick in ceili(seconds * STEPS_PER_SECOND):
		creature._physics_process(1.0 / STEPS_PER_SECOND)


## Os de rebanho não atacam: não têm grito de golpe.
func _fighters() -> Array:
	return Creature.Species.values().filter(
		func(species: Creature.Species) -> bool: return not CreatureHerd.has(species)
	)
