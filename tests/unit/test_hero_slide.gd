extends GutTest
## O slide em corrida do herói (PlayerSlide): entra baixo com ual2/Slide_Start, desliza com
## ual2/Slide_Loop desligando Footwork para os pés não ficarem atrás, sai com ual2/Slide_Exit e
## devolve o corpo ao PlayerController.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")


func _spawn_player() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	await wait_physics_frames(3)

	return player


func test_slide_plays_start_loop_exit_releases_footwork_and_settles() -> void:
	var player: PlayerController = await _spawn_player()
	var slide: PlayerSlide = player.get_node(^"PlayerDodge/PlayerSlide")
	var model: CharacterModel = player.get_node(^"CharacterModel")
	var start_pos: Vector3 = player.global_position

	assert_false(slide.is_sliding())
	slide.start(Vector3.RIGHT)

	assert_true(slide.is_sliding())
	assert_eq(slide.current_phase(), PlayerSlide.Phase.START)
	assert_eq(model.current_animation(), PlayerSlide.START_CLIP)
	assert_false(HeroFeet.of(model).is_held(), "solta Footwork no slide")
	assert_false(HeroFeet.of(model).active, "Footwork desliga imediatamente no slide")

	await wait_seconds(PlayerSlide.START_SECONDS + 0.05)

	assert_true(slide.is_sliding())
	assert_eq(slide.current_phase(), PlayerSlide.Phase.LOOP)
	assert_eq(model.current_animation(), PlayerSlide.LOOP_CLIP)
	assert_gt(player.global_position.distance_to(start_pos), 1.5, "avançou deslizando")

	await wait_seconds(PlayerSlide.MAX_LOOP_SECONDS + PlayerSlide.EXIT_SECONDS + 0.2)

	assert_false(slide.is_sliding(), "encerra o slide e devolve o controle")
	assert_eq(slide.current_phase(), PlayerSlide.Phase.NONE)
