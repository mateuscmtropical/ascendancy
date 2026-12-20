extends GutTest
## O ícone de um item não pode segurar o quadro de quem pede (o saque de uma explosão pede vários).

const ITEMS: Array[StringName] = [&"wood", &"stone", &"hide"]
const MOST_FRAMES: int = 600

var _icons: ItemIcons


func before_each() -> void:
	_icons = ItemIcons.new()
	add_child_autofree(_icons)


func test_the_icon_comes_at_once_and_its_model_later() -> void:
	var icon: Texture2D = _icons.icon_for(&"wood")

	assert_not_null(icon)
	assert_true(_icons.is_busy(), "o modelo fica para a thread")
	await _wait_until_ready()
	assert_eq(_pictures(), 1, "o modelo chegou")
	assert_same(_icons.icon_for(&"wood"), icon, "a mesma textura, agora com o modelo")
	assert_false(_icons.is_busy(), "ícone pronto não é feito de novo")


func test_one_picture_per_frame_and_all_of_them_in_the_end() -> void:
	var most_at_once: int = 0
	var before: int = 0

	ITEMS.map(_icons.icon_for)

	for _frame in MOST_FRAMES:
		await get_tree().process_frame
		most_at_once = maxi(most_at_once, _pictures() - before)
		before = _pictures()

		if not _icons.is_busy():
			break

	assert_eq(_pictures(), ITEMS.size())
	assert_eq(most_at_once, 1)


func _wait_until_ready() -> void:
	for _frame in MOST_FRAMES:
		if not _icons.is_busy():
			return

		await get_tree().process_frame


func _pictures() -> int:
	return _icons.find_children("*", "Camera3D", true, false).size()
