extends SceneTree
## Mede o lado leste do andar 1 para o traçado dos Arcos Longos (plan_arches.py): chão, água e
## metros até a borda da estrada, de 10 em 10 m, x de 1500 a 4900 e z de -4000 a 4900.
## Uso: godot --headless --render-thread safe --path . -s tools_src/survey_arches.gd -- <saída.raw>

const WEST: float = 1500.0
const NORTH: float = -4000.0
const CELL: float = 10.0
const COLUMNS: int = 341
const ROWS: int = 891


func _initialize() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	var file: FileAccess = FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)

	for index in ROWS * COLUMNS:
		var x: float = WEST + index % COLUMNS * CELL
		@warning_ignore("integer_division")
		var z: float = NORTH + index / COLUMNS * CELL

		file.store_float(terrain.height_at(x, z))
		file.store_float(terrain.water_level_at(x, z))
		file.store_float(terrain.clearing.trails.edge_at(x, z))

	file.close()
	quit()
