extends GutTest
## O GUT pula calado um arquivo de teste que não compila: a suíte dizia que tudo passou com os 19
## testes de crateras (test_wilds_scars.gd) de fora, por causa de uma constante que mudou de lugar.

const TEST_FOLDER: String = "res://tests/unit/"


func test_every_test_file_compiles() -> void:
	for file_name in DirAccess.get_files_at(TEST_FOLDER):
		if file_name.get_extension() != "gd":
			continue

		var script: GDScript = load(TEST_FOLDER + file_name) as GDScript

		assert_true(script != null and script.can_instantiate(), file_name)

	# Avisos de recursos que os testes carregam (uid velho em glTF) não são daqui.
	for error in get_errors():
		error.handled = true
