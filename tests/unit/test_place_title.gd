extends GutTest
## O nome de um lugar (PlaceTitle): a passagem pelo escuro, e a espera de um lugar que ainda vai ser
## montado, com o nome e a linha que cresce no lugar de uma tela preta e parada.

signal built

const PLACE: String = "The Forsworn Keep"
const WORDS: String = "Thirteen lie buried here."
const LIMIT: float = 4.0

var _title: PlaceTitle
## O show_progress que a obra recebeu.
var _show: Callable


func before_each() -> void:
	_title = PlaceTitle.new()
	add_child(_title)


func after_each() -> void:
	_title.free()


func test_the_body_moves_in_the_dark() -> void:
	var seen: Array[float] = []

	_title.pass_through(PLACE, func() -> void: seen.append(_title.darkness()))
	assert_eq(_title.darkness(), 0.0)
	await wait_until(func() -> bool: return not seen.is_empty(), LIMIT)
	assert_eq(seen, [1.0] as Array[float])
	assert_true(await wait_until(_is_clear, LIMIT))
	assert_eq(_title.words(), PLACE)
	assert_false(_title.is_waiting())


func test_the_name_is_read_while_the_place_is_built() -> void:
	_title.pass_through_when_ready(PLACE, WORDS, _build)
	assert_true(await wait_until(_title.is_waiting, LIMIT))
	await wait_seconds(PlaceTitle.NAME_IN_SECONDS + 0.2)
	assert_eq(_title.darkness(), 1.0)
	assert_eq(_title.words(), PLACE)
	assert_eq(_title._waiting_words.text, WORDS)
	assert_almost_eq(_title._waiting_words.modulate.a, PlaceTitle.WORDS_STRENGTH, 0.01)
	assert_eq(_ember("strength"), 1.0, "sobre brasas")
	assert_gt(_ember("seconds"), 0.0)

	built.emit()
	assert_false(_title.is_waiting())
	assert_true(await wait_until(_is_clear, LIMIT))
	assert_eq(_title.words(), PLACE, "onde se chegou")
	assert_eq(_title._waiting_words.modulate.a, 0.0, "a espera acabou")
	assert_false(_title._embers.visible, "e as brasas com ela")
	assert_true(await wait_until(func() -> bool: return _title.words().is_empty(), LIMIT))


## A linha corre até onde a obra está, e nunca encolhe.
func test_the_line_grows_with_the_works() -> void:
	_title.pass_through_when_ready(PLACE, WORDS, _build)
	await wait_until(_title.is_waiting, LIMIT)
	_show.call(0.5)
	assert_lt(_title._line.scale.x, 0.5, "sem saltar")
	await wait_seconds(1.5)
	assert_almost_eq(_title._line.scale.x, 0.5, 0.01)
	_show.call(0.2)
	await wait_seconds(0.5)
	assert_almost_eq(_title._line.scale.x, 0.5, 0.01)
	built.emit()
	await wait_seconds(PlaceTitle.DARK_SECONDS + 0.1)
	assert_almost_eq(_title._line.scale.x, 1.0, 0.01, "inteira ao chegar")


## Um quadro de dois segundos, com a placa ocupada, não faz as brasas pularem para longe.
func test_the_embers_never_leap_over_a_slow_frame() -> void:
	_title._embers.show()
	_title._process(2.0)
	assert_eq(_ember("seconds"), PlaceTitle.LONGEST_STEP)


## Quem volta a passar por uma porta no meio do nome de outra não fica com os dois.
func test_a_new_name_takes_the_place_of_the_old_one() -> void:
	_title.show_name("Crypt")
	await wait_seconds(0.3)
	_title.pass_through_when_ready(PLACE, WORDS, _build)
	await wait_until(_title.is_waiting, LIMIT)
	assert_eq(_title._name.text, PLACE)
	built.emit()
	assert_true(await wait_until(_is_clear, LIMIT))


## As medidas são para 1080 de altura: cabe também numa tela 4:3.
func test_the_words_of_the_wait_fit_under_the_line() -> void:
	var words_width: float = (
		PlaceTitle
		. FONT
		. get_string_size(KeepDoor.LEGEND, HORIZONTAL_ALIGNMENT_CENTER, -1.0, PlaceTitle.WORDS_SIZE)
		. x
	)

	assert_gt(_title._line.position.y, _title._name.position.y)
	assert_gt(_title._waiting_words.position.y, _title._line.position.y)
	assert_lt(words_width, PlaceTitle.REFERENCE_HEIGHT * 4.0 / 3.0 * 0.9)


func _build(show_progress: Callable) -> void:
	_show = show_progress
	await built


func _ember(parameter: String) -> float:
	return (_title._embers.material as ShaderMaterial).get_shader_parameter(parameter)


func _is_clear() -> bool:
	return _title.darkness() == 0.0
