class_name WildsScarFires
extends RefCounted
## Os fogos de um chão de cratera (WildsScar): o dele e, no chão largo, o miúdo da bola de fogo.
## Na célula larga o rastro dela acendia só umas poucas chamas, longe umas das outras.

## Frente de raio até isto (metros) queima em células de WildsScar.FIRE_CELL em qualquer chão.
const SMALL_RADIUS: float = 12.0

## O fogo miúdo do chão largo; null até o primeiro.
var small: FireGrid

var _scar: WildsScar
## Quem queima com as células (null até follow) e quem é avisado quando um dos fogos morre.
var _breakables: WildsBreakables
var _on_died: Callable


func _init(scar: WildsScar) -> void:
	_scar = scar


func all() -> Array[FireGrid]:
	return [_scar.fire] if small == null else [_scar.fire, small]


## O fogo que acende uma frente de raio radius (metros). O chão já tem de estar na cena.
func for_radius(radius: float) -> FireGrid:
	if _scar.fire.cell_size == WildsScar.FIRE_CELL or radius > SMALL_RADIUS:
		return _scar.fire

	if small == null:
		small = FireGrid.new()
		small.cell_size = WildsScar.FIRE_CELL
		small.keep_clear_of = _scar.fire.keep_clear_of
		small.keep_clear_radius = _scar.fire.keep_clear_radius
		_scar.add_fire(small)
		_connect(small)

	return small


## As plantas de breakables queimam com as células, e on_died é chamado quando um dos fogos morre.
func follow(breakables: WildsBreakables, on_died: Callable) -> void:
	_breakables = breakables
	_on_died = on_died
	all().map(_connect)


func keep_clear(caster: Node3D, radius: float) -> void:
	for grid in all():
		grid.keep_clear_of = caster
		grid.keep_clear_radius = radius


func burning_cell_count() -> int:
	return _scar.fire.burning_cell_count() + (small.burning_cell_count() if small != null else 0)


func restore() -> void:
	for grid in all():
		grid.restore()


## O fogo de old, que este chão substitui, segue aqui em células do mesmo tamanho.
func adopt(old: WildsScarFires) -> void:
	for grid in old.all():
		if grid.burning_cell_count() == 0:
			continue

		if grid.cell_size == _scar.fire.cell_size:
			_scar.fire.adopt_fire(grid)
		else:
			for_radius(grid.cell_size).adopt_fire(grid)


func _connect(grid: FireGrid) -> void:
	if not _on_died.is_valid():
		return

	grid.fire_died.connect(_on_died)
	grid.cells_ignited.connect(WildsFloraFire.burn_cells.bind(_breakables, grid.cell_size))
