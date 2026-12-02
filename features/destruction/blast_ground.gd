class_name BlastGround
extends Node3D
## Pedaço quadrado de chão que explosão e fogo deformam e queimam: uma malha plana com a altura de
## cada vértice numa textura (cratera) e uma máscara de queimado (grama -> terra -> carvão) com a
## brasa acesa no segundo canal, desenhadas por art/shaders/blast_ground.gdshader. A colisão é um
## HeightMapShape3D de 1 m por célula na camada do mundo, refeito a cada cratera. Por baixo da
## cratera pode haver um relevo fixo (base_heights), para o quadrado casar com o chão em volta.
## Os pontos da API são do mundo; a altura (y) deles é ignorada.

signal healed

enum HealState { CLEAN, WAITING, HEALING }

const GROUND_SHADER: Shader = preload("res://art/shaders/blast_ground.gdshader")
const GRASS_TEXTURE: Texture2D = preload("res://art/town/textures/T_Lawn_BaseColor.png")
const SOIL_TEXTURE: Texture2D = preload("res://art/town/textures/T_FarmSoil_BaseColor.png")
## Máscara de queimado: a partir daqui é terra exposta (não pega fogo) e aqui é carvão.
const SOIL_BURN: float = 0.5
const CHARCOAL_BURN: float = 1.0
## A borda levantada da cratera vai até este múltiplo do raio.
const RIM_REACH: float = 1.6
## A máscara muda toda hora enquanto o fogo anda: sobe para a GPU no máximo a cada tanto.
const MASK_UPLOAD_SECONDS: float = 0.1
## Quanto tempo a cratera leva para subir e o queimado para sumir depois da espera.
const HEAL_SECONDS: float = 8.0
const HEAL_STEP_SECONDS: float = 0.05
const HEAL_COLLISION_SECONDS: float = 0.25
const MASK_CHANNELS: int = 2
const BURN_CHANNEL: int = 0
const HEAT_CHANNEL: int = 1
const CULL_HEIGHT: float = 16.0
## Fatia que é o estrago inteiro (dig_crater e scorch).
const WHOLE: Vector2i = Vector2i(0, 1)

## Lado do quadrado, em metros inteiros (a colisão tem uma célula por metro).
@export var size: float = 48.0
@export var vertices_per_meter: int = 4
@export var regrow_seconds: float = Destruction.REGROW_SECONDS
@export var heal_seconds: float = HEAL_SECONDS
## Tufos de grama de verdade por cima (GrassCover), que afundam e queimam com o chão.
@export var has_grass: bool = true

## Quem fica de fora do queimado (a conjuradora) e a folga em volta dela, em metros; sem alvo,
## nada é protegido. A forma da cratera não muda.
var keep_clear_of: Node3D
var keep_clear_radius: float = 0.0
## Relevo fixo por baixo da cratera, dado antes de entrar na cena; sem ele, chão plano.
var relief: GroundRelief
## Material da superfície: quem dá outro shader (com os uniforms de blast_ground.gdshader) o põe
## aqui antes de entrar na cena e passa os uniforms extras dele.
var surface_material: ShaderMaterial = ShaderMaterial.new()

var _samples_per_side: int
var _grass: GrassCover = GrassCover.new()
var _heights: PackedFloat32Array
var _mask: PackedByteArray
var _height_texture: ImageTexture
var _mask_texture: ImageTexture
var _collision_shape: HeightMapShape3D
var _is_mask_dirty: bool = false
var _seconds_since_upload: float = 0.0
var _heal_state: HealState = HealState.CLEAN
var _seconds_until_heal: float = 0.0
var _heal_elapsed: float = 0.0
var _seconds_since_heal_step: float = 0.0
var _seconds_since_collision_sync: float = 0.0
var _damaged_area: Rect2i = Rect2i()
var _heal_start_heights: PackedFloat32Array = PackedFloat32Array()
var _heal_start_mask: PackedByteArray = PackedByteArray()
var _heal_handlers: Dictionary[HealState, Callable] = {
	HealState.CLEAN: _tick_clean,
	HealState.WAITING: _tick_wait,
	HealState.HEALING: _tick_heal,
}


func _ready() -> void:
	add_to_group(Destruction.RESTORABLE_GROUP)
	_samples_per_side = roundi(size) * vertices_per_meter + 1
	_heights.resize(_samples_per_side * _samples_per_side)
	_mask.resize(_samples_per_side * _samples_per_side * MASK_CHANNELS)
	_height_texture = ImageTexture.create_from_image(_height_image())
	_mask_texture = ImageTexture.create_from_image(_mask_image())

	if relief == null:
		relief = GroundRelief.new(PackedFloat32Array([0.0, 0.0, 0.0, 0.0]), size, 2)

	_add_mesh()
	_add_collision()

	if has_grass:
		_grass.name = "Grass"
		add_child(_grass)
		_grass.cover(size, _height_texture, _mask_texture, _samples_per_side)

	set_process(false)


func _process(delta: float) -> void:
	if _is_mask_dirty:
		_upload_mask_if_due(delta)

	_heal_handlers[_heal_state].call(delta)


## Cava uma bacia de raio radius e fundura depth, com a borda levantada em volta, e deixa terra
## revolvida (chamuscada no meio) na máscara. Com slice (faixa x de y), só aquela faixa de
## fileiras: a mesma cratera em vários quadros; a última faixa sobe a cratera à GPU e à colisão.
func dig_crater(
	world_center: Vector3, radius: float, depth: float, slice: Vector2i = WHOLE
) -> void:
	var center: Vector2 = _sample_position(world_center)
	var area: Rect2i = _slice_of(_sample_area(center, radius * RIM_REACH), slice)
	var clear: Vector3 = _clear_circle()
	var scale: float = 1.0 / (radius * vertices_per_meter)

	for offset in area.size.x * area.size.y:
		var sample: Vector2i = _sample_in_area(area, offset)
		var along: float = Vector2(sample).distance_to(center) * scale

		if along >= RIM_REACH:
			continue

		var index: int = _sample_index(sample)
		var rough: float = CraterProfile.roughness(sample, vertices_per_meter)

		_heights[index] += depth * CraterProfile.height_share(along, rough)

		if not _is_clear(sample, clear):
			_write_mask(index, BURN_CHANNEL, CraterProfile.burn(along), false)

	_mark_mask_dirty()
	_record_damage(area)

	if slice.x == slice.y - 1:
		_height_texture.update(_height_image())
		_sync_collision()


## Queima o chão em volta do ponto até amount (0 grama, 0,5 terra, 1 carvão), mais fraco na borda;
## nunca desfaz o que já estava mais queimado. slice como em dig_crater.
func scorch(world_center: Vector3, radius: float, amount: float, slice: Vector2i = WHOLE) -> void:
	_paint(world_center, radius, BURN_CHANNEL, amount, false, slice)


## Acende (amount > 0) ou apaga (amount < 0) a brasa do chão em volta do ponto.
func heat(world_center: Vector3, radius: float, amount: float) -> void:
	_paint(world_center, radius, HEAT_CHANNEL, amount, true)


## Quanto o ponto está queimado, 0 a 1 (0 também fora do chão).
func burn_at(world_point: Vector3) -> float:
	var sample: Vector2i = Vector2i(_sample_position(world_point).round())

	if not _has_sample(sample):
		return 0.0

	return _mask[_sample_index(sample) * MASK_CHANNELS + BURN_CHANNEL] / 255.0


## Altura do chão (y do mundo) embaixo do ponto.
func height_at(world_point: Vector3) -> float:
	var position_in_samples: Vector2 = _sample_position(world_point)
	var limit: float = _samples_per_side - 1.001
	var clamped: Vector2 = position_in_samples.clamp(Vector2.ZERO, Vector2(limit, limit))
	var corner: Vector2i = Vector2i(clamped.floor())
	var blend: Vector2 = clamped - Vector2(corner)
	var index: int = _sample_index(corner)
	var near: float = lerpf(_heights[index], _heights[index + 1], blend.x)
	var far_index: int = index + _samples_per_side
	var far: float = lerpf(_heights[far_index], _heights[far_index + 1], blend.x)
	var base: float = relief.height_at(clamped / vertices_per_meter)

	return global_position.y + lerpf(near, far, blend.y) + base


## O ponto cai dentro do quadrado?
func covers(world_point: Vector3) -> bool:
	return _has_sample(Vector2i(_sample_position(world_point).round()))


## Copia o estrago (cratera, queimado, brasa) de outro chão da mesma grade (mesmo
## vertices_per_meter, cantos em metros inteiros) na parte que os dois cobrem.
func adopt_damage(other: BlastGround) -> void:
	var other_corner: Vector3 = other.to_global(Vector3(-other.size, 0.0, -other.size) / 2.0)
	var offset: Vector2i = Vector2i(_sample_position(other_corner).round())
	var source: Rect2i = Rect2i(Vector2i.ZERO, Vector2i.ONE * other._samples_per_side)
	var everywhere: Rect2i = Rect2i(Vector2i.ZERO, Vector2i.ONE * _samples_per_side)
	var heights: Image = _height_image()
	var mask: Image = _mask_image()

	heights.blit_rect(other._height_image(), source, offset)
	mask.blit_rect(other._mask_image(), source, offset)
	_heights = heights.get_data().to_float32_array()
	_mask = mask.get_data()
	_height_texture.update(heights)
	_sync_collision()
	_mark_mask_dirty()
	_record_damage(Rect2i(offset, source.size).intersection(everywhere))


func is_damaged() -> bool:
	return _heal_state != HealState.CLEAN


## Devolve o chão liso e limpo na hora, com a colisão sincronizada.
func restore() -> void:
	if _heal_state == HealState.CLEAN and not _is_mask_dirty:
		return

	_finish_heal()


func _add_mesh() -> void:
	var mesh: PlaneMesh = PlaneMesh.new()
	var material: ShaderMaterial = surface_material
	var instance: MeshInstance3D = MeshInstance3D.new()
	var half: float = size / 2.0
	var span: Vector2 = relief.span()

	if material.shader == null:
		material.shader = GROUND_SHADER

	material.set_shader_parameter(&"height_texture", _height_texture)
	material.set_shader_parameter(&"mask_texture", _mask_texture)
	material.set_shader_parameter(&"grass_texture", GRASS_TEXTURE)
	material.set_shader_parameter(&"soil_texture", SOIL_TEXTURE)
	material.set_shader_parameter(&"sample_count", float(_samples_per_side))
	material.set_shader_parameter(&"meters_per_sample", 1.0 / vertices_per_meter)
	material.set_shader_parameter(&"base_height_texture", relief.texture())
	material.set_shader_parameter(&"base_sample_count", float(relief.samples_per_side))
	mesh.size = Vector2(size, size)
	mesh.subdivide_width = _samples_per_side - 2
	mesh.subdivide_depth = _samples_per_side - 2
	mesh.material = material
	instance.name = "Surface"
	instance.mesh = mesh
	instance.custom_aabb = AABB(
		Vector3(-half, span.x - CULL_HEIGHT / 2.0, -half),
		Vector3(size, span.y - span.x + CULL_HEIGHT, size)
	)
	add_child(instance)


func _add_collision() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var cells_per_side: int = roundi(size) + 1

	_collision_shape = HeightMapShape3D.new()
	_collision_shape.map_width = cells_per_side
	_collision_shape.map_depth = cells_per_side
	shape_node.shape = _collision_shape
	body.name = "Body"
	body.collision_layer = Destruction.WORLD_LAYER
	body.collision_mask = 0
	body.add_child(shape_node)
	add_child(body)
	_sync_collision()


@warning_ignore("integer_division")
func _sync_collision() -> void:
	var cells_per_side: int = _collision_shape.map_width
	var cell_heights: PackedFloat32Array = relief.cell_heights(cells_per_side).duplicate()

	for cell_index in cell_heights.size():
		var cell: Vector2i = Vector2i(cell_index % cells_per_side, cell_index / cells_per_side)

		cell_heights[cell_index] += _heights[_sample_index(cell * vertices_per_meter)]

	_collision_shape.map_data = cell_heights


func _paint(
	world_center: Vector3,
	radius: float,
	channel: int,
	amount: float,
	is_added: bool,
	slice: Vector2i = WHOLE
) -> void:
	var center: Vector2 = _sample_position(world_center)
	var area: Rect2i = _slice_of(_sample_area(center, radius), slice)
	var clear: Vector3 = _clear_circle() if channel == BURN_CHANNEL else Vector3.ZERO
	var scale: float = 1.0 / (radius * vertices_per_meter)

	for offset in area.size.x * area.size.y:
		var sample: Vector2i = _sample_in_area(area, offset)
		var along: float = Vector2(sample).distance_to(center) * scale

		if along >= 1.0 or _is_clear(sample, clear):
			continue

		var strength: float = amount * (1.0 - smoothstep(0.55, 1.0, along))
		_write_mask(_sample_index(sample), channel, strength, is_added)

	_mark_mask_dirty()
	_record_damage(area)


## Centro (x, y, em amostras) e raio (z, em amostras) da folga em volta de keep_clear_of; raio 0
## quando não há ninguém a proteger.
func _clear_circle() -> Vector3:
	var center: Vector2

	if not is_instance_valid(keep_clear_of) or keep_clear_radius <= 0.0:
		return Vector3.ZERO

	center = _sample_position(keep_clear_of.global_position)

	return Vector3(center.x, center.y, keep_clear_radius * vertices_per_meter)


func _is_clear(sample: Vector2i, clear: Vector3) -> bool:
	return clear.z > 0.0 and Vector2(sample).distance_to(Vector2(clear.x, clear.y)) < clear.z


## Soma amount ao canal (is_added) ou só sobe o canal até amount.
func _write_mask(index: int, channel: int, amount: float, is_added: bool) -> void:
	var byte_index: int = index * MASK_CHANNELS + channel
	var added: int = clampi(_mask[byte_index] + roundi(amount * 255.0), 0, 255)

	_mask[byte_index] = (
		added if is_added else maxi(_mask[byte_index], clampi(roundi(amount * 255.0), 0, 255))
	)


func _mark_mask_dirty() -> void:
	if _is_mask_dirty:
		return

	_is_mask_dirty = true
	set_process(true)


## Posição do ponto do mundo na grade de amostras (fração de amostra, pode cair fora).
func _sample_position(world_point: Vector3) -> Vector2:
	var local: Vector3 = to_local(world_point)

	return (Vector2(local.x, local.z) + Vector2(size, size) / 2.0) * vertices_per_meter


## Amostras a até reach metros do centro, sem a fileira da borda (que fica na altura zero para
## emendar com o chão em volta).
func _sample_area(center: Vector2, reach: float) -> Rect2i:
	var reach_in_samples: Vector2 = Vector2(reach, reach) * vertices_per_meter
	var first: Vector2i = Vector2i((center - reach_in_samples).floor())
	var last: Vector2i = Vector2i((center + reach_in_samples).ceil())
	var inside: Rect2i = Rect2i(1, 1, _samples_per_side - 2, _samples_per_side - 2)

	return Rect2i(first, last - first + Vector2i.ONE).intersection(inside)


## A faixa slice.x de slice.y faixas iguais de fileiras de area.
@warning_ignore("integer_division")
func _slice_of(area: Rect2i, slice: Vector2i) -> Rect2i:
	var first: int = area.size.y * slice.x / slice.y
	var last: int = area.size.y * (slice.x + 1) / slice.y

	return Rect2i(area.position.x, area.position.y + first, area.size.x, last - first)


@warning_ignore("integer_division")
func _sample_in_area(area: Rect2i, offset: int) -> Vector2i:
	return area.position + Vector2i(offset % area.size.x, offset / area.size.x)


func _sample_index(sample: Vector2i) -> int:
	return sample.y * _samples_per_side + sample.x


func _has_sample(sample: Vector2i) -> bool:
	return Rect2i(0, 0, _samples_per_side, _samples_per_side).has_point(sample)


func _height_image() -> Image:
	return Image.create_from_data(
		_samples_per_side, _samples_per_side, false, Image.FORMAT_RF, _heights.to_byte_array()
	)


func _mask_image() -> Image:
	return Image.create_from_data(
		_samples_per_side, _samples_per_side, false, Image.FORMAT_RG8, _mask
	)


func _upload_mask_if_due(delta: float) -> void:
	_seconds_since_upload += delta

	if _seconds_since_upload < MASK_UPLOAD_SECONDS:
		return

	_mask_texture.update(_mask_image())
	_seconds_since_upload = 0.0
	_is_mask_dirty = false


func _record_damage(area: Rect2i) -> void:
	if area.size.x <= 0 or area.size.y <= 0:
		return

	if _damaged_area.size == Vector2i.ZERO:
		_damaged_area = area
	else:
		_damaged_area = _damaged_area.merge(area)

	_heal_state = HealState.WAITING
	_seconds_until_heal = regrow_seconds
	_heal_start_heights.clear()
	_heal_start_mask.clear()
	set_process(true)


func _tick_clean(_delta: float) -> void:
	if not _is_mask_dirty:
		set_process(false)


func _tick_wait(delta: float) -> void:
	_seconds_until_heal -= delta

	if _seconds_until_heal <= 0.0:
		_begin_heal()


func _begin_heal() -> void:
	if heal_seconds <= 0.0 or _damaged_area.size == Vector2i.ZERO:
		_finish_heal()

		return

	_heal_state = HealState.HEALING
	_heal_elapsed = 0.0
	_seconds_since_heal_step = 0.0
	_seconds_since_collision_sync = 0.0
	_heal_start_heights = _heights.duplicate()
	_heal_start_mask = _mask.duplicate()
	_is_mask_dirty = false


func _tick_heal(delta: float) -> void:
	var progress: float
	var remaining: float

	_heal_elapsed += delta
	_seconds_since_heal_step += delta
	_seconds_since_collision_sync += delta

	if _heal_elapsed >= heal_seconds:
		_finish_heal()

		return

	if _seconds_since_heal_step < HEAL_STEP_SECONDS:
		return

	_seconds_since_heal_step = 0.0
	progress = clampf(_heal_elapsed / heal_seconds, 0.0, 1.0)
	remaining = 1.0 - smoothstep(0.0, 1.0, progress)
	_apply_heal_step(remaining)


func _apply_heal_step(remaining: float) -> void:
	for offset in _damaged_area.size.x * _damaged_area.size.y:
		var sample: Vector2i = _sample_in_area(_damaged_area, offset)
		var index: int = _sample_index(sample)
		var byte_index: int = index * MASK_CHANNELS

		_heights[index] = _heal_start_heights[index] * remaining
		_mask[byte_index + BURN_CHANNEL] = roundi(
			_heal_start_mask[byte_index + BURN_CHANNEL] * remaining
		)
		_mask[byte_index + HEAT_CHANNEL] = roundi(
			_heal_start_mask[byte_index + HEAT_CHANNEL] * remaining
		)

	_height_texture.update(_height_image())
	_mask_texture.update(_mask_image())

	if _seconds_since_collision_sync >= HEAL_COLLISION_SECONDS:
		_seconds_since_collision_sync = 0.0
		_sync_collision()


func _finish_heal() -> void:
	_heights.fill(0.0)
	_mask.fill(0)
	_damaged_area = Rect2i()
	_heal_start_heights.clear()
	_heal_start_mask.clear()
	_heal_state = HealState.CLEAN
	_is_mask_dirty = false
	_seconds_since_upload = 0.0
	_height_texture.update(_height_image())
	_mask_texture.update(_mask_image())
	_sync_collision()
	set_process(false)
	healed.emit()
