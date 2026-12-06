extends GutTest
## Os avisos na tela mostram a tecla ligada à ação: a mula dizia "E" depois que interagir foi
## para o F (o E ficou com o inventário).

const MULA_SCENE: PackedScene = preload("res://features/mobs/mula_sem_cabeca.tscn")
const PASSAGE_SCENE: PackedScene = preload("res://features/hub/crypt_monument.tscn")


func test_the_key_name_follows_the_input_map() -> void:
	var key: InputEventKey = InputMap.action_get_events(&"interact")[0]
	var expected: String = OS.get_keycode_string(key.physical_keycode)

	assert_eq(InputHints.key_of(&"interact"), expected)
	assert_eq(InputHints.key_of(&"no_such_action"), "?")


func test_the_mula_prompt_names_the_interact_key() -> void:
	var mula: MulaSemCabeca = MULA_SCENE.instantiate()
	var prompt: Label3D

	add_child_autofree(mula)
	prompt = mula.get_node("MountReach/Prompt")

	assert_string_starts_with(prompt.text, InputHints.key_of(&"interact") + ":")
	assert_string_starts_with(InputHints.key_of(&"interact"), "F")


func test_the_pedestal_prompt_names_the_interact_key() -> void:
	var passage: Node3D = PASSAGE_SCENE.instantiate()
	var prompt: Label3D

	add_child_autofree(passage)
	prompt = passage.get_node("Prompt")

	assert_eq(prompt.text, "F: empurrar o pedestal")
