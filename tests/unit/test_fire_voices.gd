extends GutTest
## O estalo dos fogos da masmorra fechada (FireVoices): acabada a luta, os salões e o portão eram
## mudos por baixo da música, com vinte fogos acesos à vista.

const APART: float = 6.0
const FIRES: int = 7
const TICK: float = 1.0 / 30.0
## Da planta de cada salão, de quantos em quantos metros se escuta, e a que altura.
const STRIDE: float = 4.0
const EARS: float = 1.7

var _camera: Camera3D


func before_each() -> void:
	_camera = add_child_autofree(Camera3D.new())
	_camera.make_current()


func test_the_nearest_fires_crackle_and_hand_the_voice_on_without_a_cut() -> void:
	var voices: FireVoices = _row()
	var loudest_leap: float = 0.0
	var before: Dictionary = {}

	_run(voices, 2.0)
	assert_eq(_sorted(voices.sounding()), [0, 1, 2])
	assert_eq(_playing(voices), FireVoices.COUNT)

	for _tick in 30 * 12:
		_camera.position.x = minf(_camera.position.x + 0.1, APART * (FIRES - 1))
		voices._process(TICK)
		loudest_leap = maxf(loudest_leap, _leap(voices, before))

	assert_eq(_sorted(voices.sounding()), [4, 5, 6], "it follows who listens")
	assert_lt(loudest_leap, 0.1, "no voice comes or goes at once")


func test_from_far_away_none_is_heard() -> void:
	var voices: FireVoices = _row()

	_camera.position = Vector3.LEFT * (FireVoices.REACH + 1.0)
	_run(voices, 2.0)

	assert_eq(voices.sounding(), [])
	assert_eq(_playing(voices), 0)


## Escondido, o salão para de rodar, e a voz seguiria soando no mesmo lugar para sempre.
func test_a_hidden_hall_is_silent_and_speaks_again_when_seen() -> void:
	var voices: FireVoices = _row()

	_run(voices, 2.0)
	(voices.get_parent() as Node3D).hide()
	assert_eq(_playing(voices), 0)

	(voices.get_parent() as Node3D).show()
	_run(voices, 1.0)
	assert_eq(_playing(voices), FireVoices.COUNT)


func test_the_torch_is_softer_than_the_brazier() -> void:
	var flames: HallFlames = HallFlames.kindle(
		[
			["hall_brazier", Transform3D()],
			["hall_torch", Transform3D()],
			["hall_candles", Transform3D()]
		]
	)

	add_child_autofree(flames)
	assert_eq(flames.voices.fires.size(), 2, "the candle has no voice")
	assert_gt(flames.voices._loudness_of(0), flames.voices._loudness_of(1) + 5.0)


## Em todo cômodo, de quase todo lugar onde se pisa, algum fogo se ouve.
func test_in_every_hall_some_fire_is_heard() -> void:
	for title: String in HallsPlan.ROOMS:
		var pieces: Array = HallsDressing.pieces_of(title) + HallsDressing.fixtures_of(title)
		var flames: HallFlames = HallFlames.kindle(pieces)
		var spots: Array = _spots_of(title)
		var heard: Array

		add_child_autofree(flames)
		heard = spots.filter(
			func(spot: Vector3) -> bool: return flames.voices.nearest(spot).size() > 0
		)
		gut.p(
			(
				"%s: %d fogos, %d de %d"
				% [title, flames.voices.fires.size(), heard.size(), spots.size()]
			)
		)
		assert_gt(float(heard.size()) / spots.size(), 0.8, title)


func _row() -> FireVoices:
	var hall: Node3D = add_child_autofree(Node3D.new())
	var voices: FireVoices = FireVoices.new(
		range(FIRES).map(
			func(index: int) -> Array: return [Vector3.RIGHT * APART * index, FireVoices.FULL]
		)
	)

	voices.set_process(false)
	hall.add_child(voices)

	return voices


func _run(voices: FireVoices, seconds: float) -> void:
	for _tick in int(seconds / TICK):
		voices._process(TICK)


## A maior mudança de volume (0 a 1) de um fogo desde o passo de antes.
func _leap(voices: FireVoices, before: Dictionary) -> float:
	var now: Dictionary = {}
	var leap: float = 0.0

	for index in voices._seats.size():
		if voices._seats[index] != FireVoices.NONE:
			now[voices._seats[index]] = db_to_linear(voices._voices[index].volume_db)

	if not before.is_empty():
		for fire: int in range(FIRES):
			leap = maxf(leap, absf(now.get(fire, 0.0) - before.get(fire, 0.0)))

	before.clear()
	before.merge(now)

	return leap


func _spots_of(title: String) -> Array:
	var spots: Array = []

	for slab: Array in HallsPlan.floors_of(title):
		var area: Rect2 = slab[0]

		for column in ceili(area.size.x / STRIDE):
			for line in ceili(area.size.y / STRIDE):
				var spot: Vector2 = area.position + Vector2(column + 0.5, line + 0.5) * STRIDE

				if area.has_point(spot):
					spots.append(Vector3(spot.x, slab[1] + EARS, spot.y))

	return spots


static func _playing(voices: FireVoices) -> int:
	return (
		voices._voices.filter(func(voice: AudioStreamPlayer3D) -> bool: return voice.playing).size()
	)


static func _sorted(listed: Array) -> Array:
	var sorted: Array = listed.duplicate()

	sorted.sort()

	return sorted
