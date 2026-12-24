extends SceneTree
## O que o pintor do mapa do andar (tools_src/paint_world_map.py) precisa saber do mundo
## (tools_src/world_map_reader.gd, que só se lê depois de os autoloads existirem).
## Uso: godot --headless --path . -s tools_src/world_map_data.gd -- --out=<pasta>


func _initialize() -> void:
	(load("res://tools_src/world_map_reader.gd") as GDScript).new().read()
	quit()
