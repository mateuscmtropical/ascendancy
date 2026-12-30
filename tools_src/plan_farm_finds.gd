extends SceneTree
## Escreve a lista "finds" de world/floors/floor1_farms.json (tools_src/farm_find_planner.gd, que só
## se lê depois de os autoloads existirem). Rodar depois de plan_farms.gd e de plan_roadside.gd.
##
## Uso: godot --headless --path . -s tools_src/plan_farm_finds.gd

const PATH: String = "res://world/floors/floor1_farms.json"


## O chão tem de ser medido sem os achados de antes: a lista velha sai do arquivo primeiro.
func _initialize() -> void:
	var text: String = FileAccess.get_file_as_string(PATH)
	var cut: int = text.find(',"finds":')

	if cut > 0:
		FileAccess.open(PATH, FileAccess.WRITE).store_string(text.substr(0, cut) + "}\n")

	(load("res://tools_src/farm_find_planner.gd") as GDScript).new().plan()
	quit()
