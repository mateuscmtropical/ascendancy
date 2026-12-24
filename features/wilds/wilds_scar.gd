class_name WildsScar
extends Node3D
## Um chão de cratera no mundo gerado, no lugar do chão dos pedaços dentro de rect: o BlastGround
## (com o relevo e a cor dos pedaços por baixo, para a emenda não aparecer), o fogo dele
## (FireGrid; a magia acende pelo WildsScars, que espera a cratera ficar pronta) e as plantas dos
## pedaços em cima, que afundam e queimam com ele (WildsScarFlora, uma por pedaço); a grama alta
## (WildsGrass) lê o estrago dele direto das texturas. Quem cria, junta e solta é o WildsScars.

signal healed(scar: WildsScar)

const SURFACE_SHADER: Shader = preload("res://art/shaders/wilds_scar.gdshader")
const GROUND_MATERIAL: ShaderMaterial = preload("res://art/materials/wilds_ground.tres")
## Duas grades, uma múltipla da outra (dois chões vizinhos juntam o estrago, adopt_damage): a fina
## até FINE_SIDE metros de lado e a larga nas crateras enormes, com a célula do fogo maior também. O
## trabalho por explosão fica o mesmo.
# ponytail: golpe pequeno dentro de uma cratera enorme sai nessa grade larga; pôr um chão fino por
# cima do largo se isso aparecer.
const VERTICES_PER_METER: float = 2.0
const WIDE_VERTICES_PER_METER: float = 0.5
const FIRE_CELL: float = 1.0
const WIDE_FIRE_CELL: float = 4.0
const FINE_SIDE: float = 128.0
const CELL: float = WildsChunk.CELL
## Área de estrago que não se sabe onde fica: as plantas do chão inteiro são acertadas.
const EVERYWHERE: Rect2 = Rect2(-1.0e7, -1.0e7, 2.0e7, 2.0e7)

var rect: Rect2
var ground: WildsScarGround = WildsScarGround.new()
var fire: FireGrid = FireGrid.new()
## O fire e o miúdo do chão largo: quem acende pede a ele (for_radius).
var fires: WildsScarFires = WildsScarFires.new(self)
## Último estrago (Time.get_ticks_msec): quando faltar lugar, sai o chão quieto há mais tempo.
var last_damage_msec: int = 0
## Clareira das cenas fixas (null sem ela): dentro da pegada o chão não aparece nem pega fogo.
var town: WildsClearing
## A explosão que já está pronta para este chão, enquanto nada mais mexe nele (null sem nenhuma).
var draft: WildsScarDraft
## O chão que essa explosão deixou, enquanto ele ainda é só o que ela fez (null fora disso): as
## plantas contadas para ele entram prontas (WildsScarFlora.settle_as_foreseen).
var shown: WildsForeseenGround

var _flora_by_chunk: Dictionary[Vector2i, WildsScarFlora] = {}
## As plantas que ainda estão como um chão juntado aqui as deixou, até o pedaço delas ser pego.
var _inherited_by_chunk: Dictionary[Vector2i, Array] = {}
## Cor do chão a cada CELL metros do canto de rect: a transparência diz onde é água e areia molhada.
var _colors: PackedColorArray = PackedColorArray()
var _is_flora_dirty: bool = false
## Onde (x e z do mundo) o chão mexeu desde o último acerto das plantas.
var _flora_dirty_area: Rect2 = EVERYWHERE
## As células que acenderam e ainda esperam a thread, e a leva de plantas queimadas que ela procura
## agora (null sem nenhuma). A leva sai no quadro em que as células acendem e o quadro seguinte
## esconde as plantas dela: o mesmo quadro de quando a procura era da thread principal.
var _lit_points: PackedVector3Array = PackedVector3Array()
var _burnt: WildsBurntPlants
var _burn_thread: SteadyThread = SteadyThread.new()
## Caixas de plantas que o fogo alcançou em cada pedaço ainda sem conta, ou com a explosão prevista
## por entrar: são vistas quando isso acabar.
var _late_bins: Dictionary[Vector2i, Dictionary] = {}
## O fogo já queimou o chão depois da explosão prevista: shown não vale para plantas novas.
var _is_shown_burnt: bool = false


## Chão de cratera em area (cantos na grade de 2 m dos pedaços, quadrado) com o relevo e a cor
## dos pedaços carregados; null se falta algum pedaço embaixo (o escondido pela cidade de town não
## falta: nunca é carregado).
static func create(
	area: Rect2, views: Dictionary[Vector2i, WildsChunkView], town: WildsClearing = null
) -> WildsScar:
	var per_side: int = roundi(area.size.x / CELL) + 1
	var first: Vector2i = WildsChunk.coords_of(area.position.x, area.position.y)
	var last: Vector2i = WildsChunk.coords_of(area.end.x, area.end.y)
	var chunks: Array[WildsChunk] = _chunks_between(first, last, views, town)
	var corner: Vector2 = (area.position - Vector2(first) * WildsChunk.SIZE) / CELL
	var heights: PackedFloat32Array = PackedFloat32Array()
	var colors: PackedColorArray = PackedColorArray()
	var columns: int = last.x - first.x + 1
	var base_colors: Image
	var scar: WildsScar

	if chunks.is_empty():
		return null

	# Uma fatia de linha de cada pedaço por vez: numa cratera cheia são 33 mil amostras.
	for strip in per_side * columns:
		@warning_ignore("integer_division")
		var row: int = roundi(corner.y) + strip / columns
		var column: int = strip % columns
		@warning_ignore("integer_division")
		var chunk: WildsChunk = chunks[row / WildsChunk.CELLS_PER_SIDE * columns + column]
		var line: int = row % WildsChunk.CELLS_PER_SIDE * WildsChunk.SAMPLES_PER_SIDE
		var start: int = roundi(corner.x) - column * WildsChunk.CELLS_PER_SIDE
		var from: int = line + maxi(start, 0)
		var to: int = line + mini(start + per_side, WildsChunk.CELLS_PER_SIDE)

		heights.append_array(chunk.heights.slice(from, to))
		colors.append_array(chunk.colors.slice(from, to))

	base_colors = Image.create_from_data(
		per_side, per_side, false, Image.FORMAT_RGBAF, colors.to_byte_array()
	)
	base_colors.convert(Image.FORMAT_RGBA8)
	scar = WildsScar.new()
	scar._colors = colors
	scar._lay_out(area, heights, base_colors)

	return scar


## Chão de cratera de uma célula só, para aquecer shaders e partículas na carga da fase.
static func for_prewarm() -> WildsScar:
	var scar: WildsScar = WildsScar.new()
	var colors: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)

	FireLook.for_cell_size(WIDE_FIRE_CELL)
	# A primeira árvore a pegar fogo gerava o ruído das labaredas no quadro do golpe (30 ms).
	FireLook.for_cell_size(WildsTreeFire.LOOK_CELL)
	scar._lay_out(Rect2(0.0, 0.0, CELL, CELL), PackedFloat32Array([0.0, 0.0, 0.0, 0.0]), colors)

	return scar


func _ready() -> void:
	add_child(ground)
	add_fire(fire)
	ground.healed.connect(_on_ground_healed)
	set_process(false)


## A thread que conta as plantas de um pedaço escreve nelas até acabar, e nada mais as segura
## depois que o chão sai: quem sai espera por ela, e pela que procura as queimadas.
func _exit_tree() -> void:
	_forget_burnt()

	for coords in _flora_by_chunk:
		_flora_by_chunk[coords].finish()


func _process(_delta: float) -> void:
	if _burnt != null and not _burn_thread.is_busy():
		_hide_burnt()

	if _burnt == null:
		_look_for_burnt()

	set_process(_burnt != null or not _lit_points.is_empty() or not _late_bins.is_empty())


## Vive um instante enterrado sob focus, em parent (EffectPrewarm): o primeiro estrondo não compila
## o shader do chão de cratera nem o do fogo.
static func prewarm_under(focus: Node3D, parent: Node) -> void:
	var warm: WildsScar = for_prewarm()

	parent.add_child(warm)
	warm.global_position = focus.global_position + Vector3.DOWN * EffectPrewarm.DEPTH
	warm.get_tree().create_timer(EffectPrewarm.SECONDS).timeout.connect(warm.queue_free)


## O chão quieto há mais tempo entre scars, tirando opened.
static func quietest_of(scars: Array[WildsScar], opened: WildsScar) -> WildsScar:
	var quietest: WildsScar = null

	for scar in scars:
		if scar == opened:
			continue

		if quietest == null or scar.last_damage_msec < quietest.last_damage_msec:
			quietest = scar

	return quietest


## O queimado e o fogo não chegam a radius de caster.
func keep_clear(caster: Node3D, radius: float) -> void:
	ground.keep_clear_of = caster
	ground.keep_clear_radius = radius
	fires.keep_clear(caster, radius)


## Não aparece nem pega fogo na pegada das cenas fixas da clareira (WildsTownEdge).
func stay_out_of(clearing: WildsClearing) -> void:
	town = clearing
	ground.surface_material.set_shader_parameter(
		&"town_rects", WildsTownEdge.shader_rects(clearing)
	)
	ground.surface_material.set_shader_parameter(
		&"town_rect_count", WildsTownEdge.shader_rect_count(clearing)
	)


## Toma conta das plantas do pedaço que caem dentro do chão (pedaço que acabou de entrar); quem
## chama acerta a altura delas depois (conform_chunk_flora).
func track_flora(view: WildsChunkView) -> void:
	var seen: WildsForeseenGround = _ground_to_foresee()

	# O queimado de fora do que a explosão reescreve é o de agora (o fogo dos chões juntados anda).
	if seen != null:
		seen = seen.seen_over(ground.mask().duplicate())

	_give_back(view.chunk.coords)
	forget_flora(view.chunk.coords)
	_flora_by_chunk[view.chunk.coords] = WildsScarFlora.track_on_thread(view.content(), rect, seen)


## O pedaço saiu da cena: as plantas dele vão junto.
func forget_flora(coords: Vector2i) -> void:
	if _flora_by_chunk.has(coords):
		_flora_by_chunk[coords].finish()

	_flora_by_chunk.erase(coords)
	_inherited_by_chunk.erase(coords)


## A conta das plantas do pedaço já acabou (ou ele não tem plantas aqui)?
func is_flora_ready(coords: Vector2i) -> bool:
	return not _flora_by_chunk.has(coords) or _flora_by_chunk[coords].is_ready()


## As plantas do pedaço vieram contadas (a conta já acabou) para o chão que a explosão prevista
## deixou?
func has_foreseen_flora(coords: Vector2i) -> bool:
	var flora: WildsScarFlora = _flora_by_chunk.get(coords)

	return flora != null and flora.is_ready() and flora.foresaw(_ground_shown())


## Põe essas plantas onde a explosão as deixa, grupo por grupo; devolve quantas ficam para pôr uma
## a uma (settle_chunk_flora), 0 se nenhuma.
func settle_foreseen_flora(coords: Vector2i) -> int:
	return _flora_by_chunk[coords].settle_as_foreseen(ground)


## A parte part.x de part.y das plantas que settle_foreseen_flora deixou para pôr uma a uma.
func settle_chunk_flora(coords: Vector2i, part: Vector2i) -> void:
	if is_inside_tree() and _flora_by_chunk.has(coords):
		_flora_by_chunk[coords].settle_part(part)


## A explosão prevista aparece agora: o chão passa a ser só o que ela deixa. Outro estrago que
## chegou na frente (forget_draft) já a tornou inútil.
func show_draft() -> void:
	if draft == null:
		return

	ground.show_blast(draft)
	shown = draft.ground_after()
	_is_shown_burnt = false


## Outro estrago vai mexer no chão: ele já não é só o que a explosão prevista fez.
func forget_draft() -> void:
	draft = null
	shown = null


func flora_of(coords: Vector2i) -> WildsScarFlora:
	return _flora_by_chunk.get(coords)


## Marca as plantas para acertar com o chão; devolve se não estavam marcadas (quem chama põe o
## acerto na fila uma vez só).
func mark_flora_dirty(area: Rect2 = EVERYWHERE) -> bool:
	var was_dirty: bool = _is_flora_dirty

	last_damage_msec = Time.get_ticks_msec()
	_flora_dirty_area = _flora_dirty_area.merge(area) if was_dirty else area
	_is_flora_dirty = true

	return not was_dirty


## Onde o chão mexeu desde o último acerto (vale até take_dirty_flora).
func dirty_flora_area() -> Rect2:
	return _flora_dirty_area


## Pedaços com plantas em cima deste chão; tira a marca de acerto (cada um vai ser acertado).
func take_dirty_flora() -> Array[Vector2i]:
	var chunks: Array[Vector2i] = []

	_is_flora_dirty = false
	chunks.assign(_flora_by_chunk.keys())

	return chunks


## Quantas plantas do pedaço este chão leva (0 se nenhuma).
func plant_count_of(coords: Vector2i) -> int:
	return _flora_by_chunk[coords].plant_count() if _flora_by_chunk.has(coords) else 0


## Põe as plantas de um pedaço (a parte part.x de part.y) que ficam em area na altura do chão e
## esconde as queimadas.
func conform_chunk_flora(
	coords: Vector2i, part: Vector2i = Vector2i(0, 1), area: Rect2 = EVERYWHERE
) -> void:
	if is_inside_tree() and _flora_by_chunk.has(coords):
		_flora_by_chunk[coords].conform_part(ground, part, area)


## Devolve as plantas como eram (o chão vai sair).
func restore_flora() -> void:
	_forget_burnt()

	for coords in _flora_by_chunk:
		_flora_by_chunk[coords].restore()

	_inherited_by_chunk.keys().map(_give_back)


## As plantas de old, que este chão cobre todo, voltam ao lugar quando o pedaço delas for pego
## (track_flora), um por vez: todas de uma vez eram metade do tranco da troca.
func inherit_flora(old: WildsScar) -> void:
	old._forget_burnt()

	for coords in old._flora_by_chunk:
		_inherited_by_chunk.get_or_add(coords, []).append(old._flora_by_chunk[coords])

	for coords in old._inherited_by_chunk:
		_inherited_by_chunk.get_or_add(coords, []).append_array(old._inherited_by_chunk[coords])


func add_fire(grid: FireGrid) -> void:
	grid.ground = ground
	grid.has_fuel_at = _is_dry_at
	grid.tinder_at = WheatFire.straw_at.bind(rect, town)
	add_child(grid)
	grid.cells_ignited.connect(_burn_flora)


func _lay_out(area: Rect2, heights: PackedFloat32Array, colors: Image) -> void:
	var lowest: float = Array(heights).min()
	var per_side: int = colors.get_width()
	var center: Vector2 = area.get_center()
	var material: ShaderMaterial = ground.surface_material
	var is_fine: bool = area.size.x <= FINE_SIDE

	for sample in heights.size():
		heights[sample] -= lowest

	rect = area
	name = "Scar_%d_%d" % [roundi(center.x), roundi(center.y)]
	position = Vector3(center.x, lowest, center.y)
	ground.world_corner = area.position
	ground.size = area.size.x
	ground.vertices_per_meter = VERTICES_PER_METER if is_fine else WIDE_VERTICES_PER_METER
	fire.cell_size = FIRE_CELL if is_fine else WIDE_FIRE_CELL
	ground.has_grass = false
	ground.relief = GroundRelief.new(heights, CELL, per_side)
	material.shader = SURFACE_SHADER
	material.set_shader_parameter(&"base_color_texture", ImageTexture.create_from_image(colors))
	material.set_shader_parameter(
		&"detail_noise", GROUND_MATERIAL.get_shader_parameter(&"detail_noise")
	)


## O chão em que as plantas de um pedaço novo vão ficar, se já se sabe: o da explosão que vem ou
## o da que acabou de vir (com fogo depois dela, o chão já é outro).
func _ground_to_foresee() -> WildsForeseenGround:
	if draft != null:
		return draft.ground_after()

	return null if _is_shown_burnt else _ground_shown()


## shown, enquanto o chão ainda é o que a explosão prevista cavou: sarando ele muda, e uma bola de
## fogo cava direto nele, sem passar por WildsScars.
func _ground_shown() -> WildsForeseenGround:
	if shown != null and (ground.is_healing() or not ground.is_dug_as(shown)):
		shown = null

	return shown


## Células de fogo acenderam em world_points: as plantas em volta somem onde o chão queimou. A
## thread já começa a procurar, com o queimado que o fogo acabou de pintar; se ainda está na leva de
## antes, estas células vão na próxima.
func _burn_flora(world_points: PackedVector3Array) -> void:
	_is_shown_burnt = true
	get_tree().call_group(WheatFire.GROUP, &"run_through", world_points)
	_lit_points.append_array(world_points)
	set_process(true)

	if _burnt == null:
		_look_for_burnt()


## Entrega à thread as células que acenderam e as caixas que já podem ser vistas.
func _look_for_burnt() -> void:
	var waiting: Dictionary[Vector2i, bool] = _take_ready_bins()
	var settled: Dictionary[Vector2i, WildsScarFlora] = {}

	if _lit_points.is_empty() and waiting.is_empty():
		return

	for coords in _flora_by_chunk:
		if _flora_by_chunk[coords].is_settled():
			settled[coords] = _flora_by_chunk[coords]

	_burnt = WildsBurntPlants.new(
		ground, rect.position, _lit_points, fire.cell_size, waiting, settled
	)
	_burn_thread.start(_burnt.find)
	_lit_points = PackedVector3Array()


## Esconde as plantas que a thread achou. O pedaço que saiu desde então já não tem o que esconder.
func _hide_burnt() -> void:
	var burnt: WildsBurntPlants = _burnt

	_burnt = null
	_burn_thread.wait()
	burnt.drop_copies()

	for coords in burnt.found:
		if burnt.is_about(coords, flora_of(coords)):
			flora_of(coords).hide(burnt.found[coords])

	for coords in burnt.left:
		if _flora_by_chunk.has(coords):
			_late_bins.get_or_add(coords, {}).merge(burnt.left[coords])


## Tira de _late_bins as caixas dos pedaços em que o fogo já pode mexer.
func _take_ready_bins() -> Dictionary[Vector2i, bool]:
	var ready: Dictionary[Vector2i, bool] = {}

	for coords: Vector2i in _late_bins.keys():
		var flora: WildsScarFlora = flora_of(coords)

		if flora == null or flora.is_settled():
			ready.merge(_late_bins[coords])
			_late_bins.erase(coords)

	return ready


## Devolve as plantas herdadas do pedaço (inherit_flora) ao lugar delas.
func _give_back(coords: Vector2i) -> void:
	for flora: WildsScarFlora in _inherited_by_chunk.get(coords, []):
		flora.restore()

	_inherited_by_chunk.erase(coords)


## Larga o que o fogo alcançou, depois da thread que procura nele.
func _forget_burnt() -> void:
	_burn_thread.stop()
	_burnt = null
	_lit_points.clear()
	_late_bins.clear()


## Água e areia molhada da margem não pegam fogo, nem a pegada das cenas fixas. Quem pergunta é a
## thread do fogo (FireCells): só lê o que não muda com o chão na cena.
func _is_dry_at(world_point: Vector3) -> bool:
	var spot: Vector2 = Vector2(world_point.x, world_point.z)
	var per_side: int = roundi(rect.size.x / CELL) + 1
	var sample: Vector2i = Vector2i(((spot - rect.position) / CELL).round())

	if _colors.is_empty() or not Rect2i(0, 0, per_side, per_side).has_point(sample):
		return false

	return (
		_colors[sample.y * per_side + sample.x].a < WildsChunk.WET_SHORE
		and not WildsTownEdge.contains(town, spot)
	)


func _on_ground_healed() -> void:
	healed.emit(self)


## Os pedaços de first a last, linha por linha; vazio se falta algum.
static func _chunks_between(
	first: Vector2i,
	last: Vector2i,
	views: Dictionary[Vector2i, WildsChunkView],
	town: WildsClearing
) -> Array[WildsChunk]:
	var span: Vector2i = last - first + Vector2i.ONE
	var chunks: Array[WildsChunk] = []

	for offset in span.x * span.y:
		@warning_ignore("integer_division")
		var step: Vector2i = Vector2i(offset % span.x, offset / span.x)
		var chunk: WildsChunk = (
			views[first + step].chunk
			if views.has(first + step)
			else WildsTownEdge.hidden_chunk(town, first + step)
		)

		if chunk == null:
			return []

		chunks.append(chunk)

	return chunks
