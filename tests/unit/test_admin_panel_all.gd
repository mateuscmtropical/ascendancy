extends GutTest
## Os botões do admin que mexem em todos os atributos de uma vez (o dono, 21/12: "um botão pra eu
## maximizar ou minimizar todos os meus atributos").

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _panel: AdminPanel


func before_each() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()

	add_child_autofree(player)
	_panel = player.get_node("AdminPanel")


func test_max_and_min_set_every_attribute_at_once() -> void:
	_panel.set_all_attributes(HeroAttributes.MAX_LEVEL)

	for row: String in HeroAttributes.NAME_BY_STAT.values():
		assert_eq(_panel.value_of(row), HeroAttributes.MAX_LEVEL, row)

	_panel.set_all_attributes(1)

	for row: String in HeroAttributes.NAME_BY_STAT.values():
		assert_eq(_panel.value_of(row), 1, row)
