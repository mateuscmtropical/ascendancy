extends GutTest
## A passada do bicho de luta segue a velocidade no chão (CreatureStride): andando mais devagar
## que o clipe, o clipe toca mais devagar (antes tocava sempre a 1 e o pé patinava); o golpe e a
## morte tocam no ritmo deles.

const STEP: float = 1.0 / 60.0
const WOLF_SPEEDS: Vector2 = Vector2(1.4, 7.5)


func test_a_clip_plays_at_the_ratio_of_ground_speed_to_its_own() -> void:
	var half_walk: float = CreatureStride.playback_speed("wolf", &"Walk", 0.7 * 1.2, 1.2)

	assert_almost_eq(half_walk, 0.5, 0.001, "lobo 20% maior a 0,84 m/s: passada de 1,68 m/s")
	assert_almost_eq(
		CreatureStride.playback_speed("goblin_ragged", &"Run", 5.2, 1.0),
		1.0,
		0.001,
		"na velocidade do gerador, o clipe como foi gravado"
	)


func test_the_pace_stays_in_its_range_and_unknown_clips_keep_their_own() -> void:
	var crawl: float = CreatureStride.playback_speed("boar", &"Walk", 0.12, 1.0)
	var rush: float = CreatureStride.playback_speed("boar", &"Walk", 9.0, 1.0)

	assert_eq(crawl, CreatureStride.SCALE_RANGE.x, "quase parado não congela")
	assert_eq(rush, CreatureStride.SCALE_RANGE.y)
	assert_eq(CreatureStride.playback_speed("slime_blob", &"Run", 1.0, 1.0), 1.0, "pulo do slime")
	assert_eq(CreatureStride.playback_speed("wolf", &"Idle", 0.0, 1.0), 1.0)


func test_a_slow_wolf_walks_its_clip_slower_and_its_bite_plays_at_its_own_pace() -> void:
	var body: CreatureBody = _wolf_body()
	var player: AnimationPlayer = body.find_child("AnimationPlayer", true, false)

	if player == null:
		pending("sem o modelo do lobo")
		return

	body.follow(STEP, 1.0, WOLF_SPEEDS.x * 0.6, WOLF_SPEEDS.x)

	assert_eq(player.current_animation, &"Walk")
	assert_almost_eq(player.speed_scale, 0.6, 0.01, "a 60% do passeio, o passo a 60%")

	body.follow(STEP, 1.0, WOLF_SPEEDS.y * 0.6, WOLF_SPEEDS.x)

	assert_eq(player.current_animation, &"Run")
	assert_almost_eq(player.speed_scale, 0.6, 0.01, "a fuga ferida corre a 60%")

	body.wind_up(0.5)

	assert_eq(player.speed_scale, 1.0, "o aviso do golpe segue o tempo do jogo")


func _wolf_body() -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(Creature.Species.WOLF, false)
	add_child_autofree(body)

	return body
