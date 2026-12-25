extends SceneTree
## Escreve world/floors/floor1_farms.json (tools_src/farm_planner.gd, que só se lê depois de os
## autoloads existirem). Depois dele, replanejar a beira das estradas (plan_roadside.gd)
## e os achados no meio da lavoura (plan_farm_finds.gd), que este apaga.
##
## Uso: godot --headless --path . -s tools_src/plan_farms.gd


## O chão tem de ser medido sem a roça de antes: ela é apagada, e quem já a leu roda de novo.
func _initialize() -> void:
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path("res://world/floors/floor1_farms.json")
	)
	(load("res://tools_src/farm_planner.gd") as GDScript).new().plan()
	quit()
