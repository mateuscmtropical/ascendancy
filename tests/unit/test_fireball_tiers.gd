extends GutTest
## O arremesso e o estouro da bola de fogo mudam com a carga (fraca, média, cheia) e, cheia a
## carga, toca um aviso uma vez só.

const BALL_SCENE: PackedScene = preload("res://features/combat/fireball.tscn")
const SMALL_SECONDS: float = 0.4
const MEDIUM_SECONDS: float = 1.0

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func after_each() -> void:
	for node in get_tree().root.get_children():
		if node is Fireball or node is AudioStreamPlayer3D:
			node.free()


## Este arquivo pré-carrega a cena do projétil antes de instanciar a magia. A primeira carga
## deve criar uma bola real inclusive quando nenhum outro teste aqueceu o cache de recursos.
func test_the_first_charge_holds_a_projectile_when_its_scene_loaded_first() -> void:
	var spell: FireballSpell = _spell()

	spell.begin_charge()

	var ball: Fireball = spell.get("_held_ball") as Fireball

	assert_not_null(ball, "a primeira carga também tem um projétil")
	if ball != null:
		assert_true(ball.is_inside_tree())
	spell.cancel()


func test_the_tier_follows_the_charge() -> void:
	assert_eq(FireballSounds.tier_for(0.0), FireballSounds.Tier.SMALL)
	assert_eq(FireballSounds.tier_for(0.2), FireballSounds.Tier.SMALL)
	assert_eq(FireballSounds.tier_for(0.5), FireballSounds.Tier.MEDIUM)
	assert_eq(FireballSounds.tier_for(0.9), FireballSounds.Tier.MEDIUM)
	assert_eq(FireballSounds.tier_for(1.0), FireballSounds.Tier.FULL)


func test_each_tier_has_its_own_throw_and_burst_and_they_grow() -> void:
	for set_by_tier: Dictionary in [FireballSounds.THROW_BY_TIER, FireballSounds.BURST_BY_TIER]:
		var lengths: Array[float] = _lengths(set_by_tier)

		assert_eq(set_by_tier.values().size(), 3)
		assert_ne(set_by_tier[FireballSounds.Tier.SMALL], set_by_tier[FireballSounds.Tier.FULL])
		assert_lt(lengths[0], lengths[1], "a fraca é mais curta que a média")
		assert_lt(lengths[1], lengths[2], "a média é mais curta que a cheia")


func test_the_throw_sound_is_picked_by_the_charge() -> void:
	for seconds in [SMALL_SECONDS, MEDIUM_SECONDS, FireballSpell.FULL_CHARGE_SECONDS]:
		var spell: FireballSpell = _spell()
		var expected: AudioStream = FireballSounds.throw_for(
			seconds / FireballSpell.FULL_CHARGE_SECONDS
		)

		_clear_sounds()
		spell.begin_charge()
		spell.charge_seconds = seconds
		spell.release()
		await wait_seconds(FireballSpell.THROW_SECONDS + 0.1)

		assert_not_null(
			_sound_with(expected), "o arremesso de %.1f s toca o da faixa dele" % seconds
		)
		spell.queue_free()


func test_the_burst_sound_is_picked_by_the_charge() -> void:
	for seconds in [SMALL_SECONDS, MEDIUM_SECONDS, FireballSpell.FULL_CHARGE_SECONDS]:
		var ball: Fireball = BALL_SCENE.instantiate()
		var ratio: float = seconds / FireballSpell.FULL_CHARGE_SECONDS

		_clear_sounds()
		_stage.add_child(ball)
		ball.launch(Vector3.FORWARD, FireballSpell.energy_for(seconds), null)
		ball.explode(Vector3.ZERO, Vector3.UP, null)

		assert_not_null(
			_sound_with(FireballSounds.burst_for(ratio)), "o estouro de %.1f s" % seconds
		)


func test_reaching_full_charge_cues_once_per_charge() -> void:
	var spell: FireballSpell = _spell()
	var cues: Array[int] = []

	spell.fully_charged.connect(func() -> void: cues.append(1))
	spell.begin_charge()
	spell.charge_seconds = FireballSpell.FULL_CHARGE_SECONDS - 0.05
	await wait_physics_frames(2)

	assert_eq(cues.size(), 0, "ainda não encheu")
	assert_false(spell.has_cued_full)

	await wait_physics_frames(6)

	assert_eq(cues.size(), 1, "tocou ao encher")
	assert_true(spell.get("_cue_player").playing, "o sino toca")

	await wait_seconds(0.3)

	assert_eq(cues.size(), 1, "segurar mais não repete")

	spell.cancel()
	spell.begin_charge()
	spell.charge_seconds = FireballSpell.FULL_CHARGE_SECONDS
	await wait_physics_frames(2)

	assert_eq(cues.size(), 2, "uma carga nova avisa de novo")


func test_a_charge_that_never_fills_never_cues() -> void:
	var spell: FireballSpell = _spell()
	var cues: Array[int] = []

	spell.fully_charged.connect(func() -> void: cues.append(1))
	spell.begin_charge()
	spell.charge_seconds = FireballSpell.FULL_CHARGE_SECONDS * 0.5
	await wait_physics_frames(4)

	assert_eq(cues.size(), 0)


## O comprimento do primeiro som de cada faixa, da fraca à cheia.
func _lengths(set_by_tier: Dictionary) -> Array[float]:
	var lengths: Array[float] = []

	for tier in FireballSounds.Tier.values():
		lengths.append((set_by_tier[tier] as AudioStreamRandomizer).get_stream(0).get_length())

	return lengths


func _spell() -> FireballSpell:
	var body: Node3D = Node3D.new()
	var spell: FireballSpell = FireballSpell.new()

	_stage.add_child(body)
	spell.aim_from = body
	_stage.add_child(spell)

	return spell


func _clear_sounds() -> void:
	for node in get_tree().root.get_children():
		if node is AudioStreamPlayer3D:
			node.free()


## O som solto na raiz (Destruction.play_sound_at) que toca essa faixa.
func _sound_with(stream: AudioStream) -> AudioStreamPlayer3D:
	for node in get_tree().root.get_children():
		if node is AudioStreamPlayer3D and node.stream == stream:
			return node

	return null
