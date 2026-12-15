extends GutTest
## O passo dos bichos acompanha o chão (relatório de 2026-12-09, A11: o goblin maltrapilho
## deslizava em pé): a tabela de CreatureStride bate com os clipes, e o goblin pequeno toca o passo
## mais depressa que o goblin inteiro andando na mesma velocidade.

const TOLERANCE_SHARE: float = 0.05


func test_the_stride_table_matches_the_clips() -> void:
	for path in CreatureStride.SPEED_BY_CLIP:
		await _check_model(path)


func test_the_small_goblin_steps_faster_than_the_big_one_at_the_same_speed() -> void:
	var ragged: CreatureBody = _body(Creature.Species.GOBLIN_RAGGED)
	var big: CreatureBody = _body(Creature.Species.GOBLIN)

	ragged.follow(0.016, 1.0, 1.4, 1.4)
	big.follow(0.016, 1.0, 1.4, 1.3)

	assert_eq(ragged._animation_player.current_animation, &"Walk")
	assert_gt(
		ragged._animation_player.speed_scale,
		big._animation_player.speed_scale * 1.2,
		"71% of the size takes more steps for the same ground"
	)


func test_a_blow_plays_at_its_own_pace_after_a_paced_walk() -> void:
	var ragged: CreatureBody = _body(Creature.Species.GOBLIN_RAGGED)

	ragged.follow(0.016, 1.0, 5.2, 1.4)
	ragged._play_once(CreatureBody.HIT_CLIP)

	assert_eq(ragged._animation_player.speed_scale, 1.0)


func _body(species: Creature.Species) -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(species, false)
	add_child_autofree(body)

	return body


func _check_model(path: String) -> void:
	var model: Node3D = (load(path) as PackedScene).instantiate()
	var player: AnimationPlayer

	add_child_autofree(model)
	player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer

	await wait_process_frames(1)

	for clip in CreatureStride.SPEED_BY_CLIP[path]:
		_check_clip(path, model, player, clip)


func _check_clip(path: String, model: Node3D, player: AnimationPlayer, clip: StringName) -> void:
	var measured: float = CreatureStride.measure(model, player, clip)
	var listed: float = CreatureStride.SPEED_BY_CLIP.get(path, {}).get(clip, 0.0)

	assert_almost_eq(listed, measured, measured * TOLERANCE_SHARE, "%s %s" % [path, clip])
