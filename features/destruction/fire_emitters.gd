class_name FireEmitters
extends Node
## Os emissores de chama, fumaça e faísca de um FireGrid: um número fixo, cada um numa célula acesa.

const MAX_EMITTERS: int = 24
## O primeiro emissor nasce na carga da fase e queima um instante enterrado, para os shaders de
## chama e fumaça já estarem compilados quando o primeiro fogo pegar.
const PREWARM_DEPTH: float = 6.0
const PREWARM_SECONDS: float = 0.5
## Quantos emissores fill_ahead faz por quadro.
const FILLED_PER_FRAME: int = 2

var _cell_size: float
var _look: FireLook
var _by_cell: Dictionary[int, Node3D] = {}
var _free: Array[Node3D] = []


func _init(cell_size: float) -> void:
	_cell_size = cell_size
	_look = FireLook.for_cell_size(cell_size)


func _ready() -> void:
	set_process(false)


func _process(_delta: float) -> void:
	var missing: int = MAX_EMITTERS - _free.size() - _by_cell.size()

	for _emitter in mini(missing, FILLED_PER_FRAME):
		_free.append(_make_emitter())

	set_process(missing > FILLED_PER_FRAME)


func prewarm(ground_center: Vector3) -> void:
	var emitter: Node3D = _make_emitter()

	emitter.global_position = ground_center + Vector3.DOWN * PREWARM_DEPTH
	_set_emitting(emitter, true)
	await get_tree().create_timer(PREWARM_SECONDS).timeout
	_set_emitting(emitter, false)
	_free.append(emitter)


## Faz desde já os emissores que faltam, uns poucos por quadro: o fogo de uma explosão acende no
## primeiro quadro tantas células quantos emissores há, e fazer todos ali era um soluço.
func fill_ahead() -> void:
	set_process(true)


## Emissor livre ou, se acabaram, o da célula acesa há mais tempo (a primeira do dicionário).
func serve(cell_index: int, center: Vector3) -> void:
	var emitter: Node3D

	if _free.is_empty() and _by_cell.size() < MAX_EMITTERS:
		_free.append(_make_emitter())

	if _free.is_empty():
		emitter = _take_oldest()
	else:
		emitter = _free.pop_back()
		_set_emitting(emitter, true)

	emitter.global_position = center
	_by_cell[cell_index] = emitter


## A célula apagou.
func release(cell_index: int) -> void:
	if not _by_cell.has(cell_index):
		return

	_set_emitting(_by_cell[cell_index], false)
	_free.append(_by_cell[cell_index])
	_by_cell.erase(cell_index)


func release_all() -> void:
	for cell_index: int in _by_cell.keys():
		release(cell_index)


## O emissor da célula acesa há mais tempo, que segue ligado.
func _take_oldest() -> Node3D:
	var oldest_cell: int = -1
	var emitter: Node3D

	# keys() faria a lista das 24 a cada célula que acende.
	for cell in _by_cell:
		oldest_cell = cell

		break

	emitter = _by_cell[oldest_cell]
	_by_cell.erase(oldest_cell)

	return emitter


func _set_emitting(emitter: Node3D, is_emitting: bool) -> void:
	(emitter.get_child(0) as GPUParticles3D).emitting = is_emitting
	(emitter.get_child(1) as GPUParticles3D).emitting = is_emitting
	(emitter.get_child(2) as GPUParticles3D).emitting = is_emitting


func _make_emitter() -> Node3D:
	var emitter: Node3D = Node3D.new()

	emitter.add_child(_make_particles(_look.flame_process, _look.flame_mesh, 10, 0.9))
	emitter.add_child(_make_particles(_look.smoke_process, _look.smoke_mesh, 6, 3.2))
	emitter.add_child(_make_particles(_look.spark_process, _look.spark_mesh, 5, 1.8))
	add_child(emitter)

	return emitter


func _make_particles(
	process: ParticleProcessMaterial, mesh: QuadMesh, amount: int, lifetime: float
) -> GPUParticles3D:
	var particles: GPUParticles3D = GPUParticles3D.new()

	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.amount = amount
	particles.lifetime = lifetime
	particles.emitting = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(
		Vector3(-4.0, -2.0, -4.0) * _cell_size, Vector3(8.0, 12.0, 8.0) * _cell_size
	)

	return particles
