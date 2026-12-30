extends SceneTree
## Escreve world/floors/floor1_roadside.json (tools_src/roadside_planner.gd). Depois de
## tools_src/plan_waysides.gd: as cercas abrem diante dos lugares da beira da estrada.
##
## Uso: godot --headless --path . -s tools_src/plan_roadside.gd


func _initialize() -> void:
	(load("res://tools_src/roadside_planner.gd") as GDScript).new().plan()
	quit()
