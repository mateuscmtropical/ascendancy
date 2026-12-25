extends SceneTree
## Procura onde cabem as aldeias dos slimes grandes (Almosteads): longe de toda cidade e posto,
## chão manso e seco, fora da estrada mas perto o bastante para ser achado. Só escreve a lista; quem
## escolhe é gente.
##
## Uso: godot --headless --path . -s tools_src/plan_almosteads.gd


func _initialize() -> void:
	(load("res://tools_src/almostead_planner.gd") as GDScript).new().plan()
	quit()
