extends SceneTree
## Escreve world/floors/floor1_waysides.json (tools_src/wayside_planner.gd, que só se lê depois de
## os autoloads existirem).
##
## Uso: godot --headless --path . -s tools_src/plan_waysides.gd


func _initialize() -> void:
	(load("res://tools_src/wayside_planner.gd") as GDScript).new().plan()
	quit()
