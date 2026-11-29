class_name GrassCover
extends MultiMeshInstance3D
## Grama de verdade sobre um BlastGround: tufos de folhas finas
## (art/shaders/grass_blades.gdshader) numa grade com sorteio, uns poucos com flor. A altura e o
## queimado vêm das texturas do chão, então a grama afunda na cratera, seca e some onde o chão
## queima e volta quando ele sara, sem script por quadro. Fica perto da câmera: depois de FADE_TO
## metros sobra o gramado pintado do chão.

const SHADER: Shader = preload("res://art/shaders/grass_blades.gdshader")
const BLADES_PER_TUFT: int = 6
const SEGMENTS_PER_BLADE: int = 3
const VERTICES_PER_BLADE: int = SEGMENTS_PER_BLADE * 2 + 1
const BLADE_WIDTH: float = 0.055
const BLADE_HEIGHT: float = 0.5
const TUFT_SPREAD: float = 0.13
const BLADE_LEAN: float = 0.12
const HEAD_SIZE: float = 0.07
const PETALS: int = 6
const FLOWER_SHARE: float = 0.05
const FLOATS_PER_INSTANCE: int = 16
const FADE_FROM: float = 45.0
const FADE_TO: float = 65.0
const SEED: int = 7331
## Folga em cima e embaixo da caixa de corte (cratera e borda levantada).
const CULL_HEIGHT: float = 16.0

## Metros entre dois tufos.
@export var spacing: float = 0.3
## Faixa (m) em que os tufos rareiam até sumir no círculo inscrito no quadrado: a mancha fica
## redonda e sem borda marcada no chão em volta. 0 cobre o quadrado até a borda.
@export var edge_fade: float = 0.0
## Tom multiplicado nas folhas (a relva do bioma em volta).
@export var tint: Color = Color.WHITE


## Cobre um quadrado de size metros (centrado no nó) cujas amostras de chão estão nas texturas,
## sample_count por lado.
func cover(
	size: float, height_texture: Texture2D, mask_texture: Texture2D, sample_count: int
) -> void:
	var material: ShaderMaterial = ShaderMaterial.new()
	var tufts: MultiMesh = MultiMesh.new()
	var half: float = size / 2.0
	var buffer: PackedFloat32Array

	material.shader = SHADER
	material.set_shader_parameter(&"height_texture", height_texture)
	material.set_shader_parameter(&"mask_texture", mask_texture)
	material.set_shader_parameter(&"fade_from", FADE_FROM)
	material.set_shader_parameter(&"fade_to", FADE_TO)
	material.set_shader_parameter(&"blade_tint", tint)
	material.set_shader_parameter(&"sample_count", float(sample_count))
	buffer = _tuft_buffer(size, sample_count)
	tufts.transform_format = MultiMesh.TRANSFORM_3D
	tufts.use_custom_data = true
	tufts.mesh = _tuft_mesh()
	tufts.instance_count = buffer.size() / FLOATS_PER_INSTANCE
	tufts.buffer = buffer
	multimesh = tufts
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-half, -CULL_HEIGHT / 2.0, -half), Vector3(size, CULL_HEIGHT, size))


## Pousa os tufos sobre o relevo fixo do chão (GroundRelief) e alarga a caixa de corte com ele.
func lay_on(relief: GroundRelief) -> void:
	var span: Vector2 = relief.span()
	var material: ShaderMaterial = material_override

	material.set_shader_parameter(&"base_height_texture", relief.texture())
	material.set_shader_parameter(&"base_sample_count", float(relief.samples_per_side))
	custom_aabb.position.y += span.x
	custom_aabb.size.y += span.y - span.x


## Um tufo por célula da grade, puxado ao acaso dentro dela (perto da borda, com edge_fade, só
## alguns). Cada instância leva a posição no chão e, nos dados extras, a amostra de chão de baixo
## dela, o sorteio e se tem flor.
func _tuft_buffer(size: float, sample_count: int) -> PackedFloat32Array:
	var buffer: PackedFloat32Array = PackedFloat32Array()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var per_side: int = int(floorf(size / spacing))
	var half: float = size / 2.0
	var meters_per_sample: float = size / float(sample_count - 1)
	var count: int = 0

	random.seed = SEED
	buffer.resize(per_side * per_side * FLOATS_PER_INSTANCE)

	for index in per_side * per_side:
		var cell: Vector2 = Vector2(index % per_side, index / per_side)
		var jitter: Vector2 = Vector2(random.randf(), random.randf())
		var spot: Vector2 = (cell + jitter) * spacing - Vector2(half, half)
		var sample_uv: Vector2 = (
			((spot + Vector2(half, half)) / meters_per_sample + Vector2(0.5, 0.5)) / sample_count
		)
		var has_flower: float = 1.0 if random.randf() < FLOWER_SHARE else 0.0
		var offset: int = count * FLOATS_PER_INSTANCE

		if edge_fade > 0.0 and random.randf() > _edge_share(spot, half):
			continue

		count += 1
		buffer[offset + 0] = 1.0
		buffer[offset + 3] = spot.x
		buffer[offset + 5] = 1.0
		buffer[offset + 10] = 1.0
		buffer[offset + 11] = spot.y
		buffer[offset + 12] = sample_uv.x
		buffer[offset + 13] = sample_uv.y
		buffer[offset + 14] = random.randf()
		buffer[offset + 15] = has_flower

	buffer.resize(count * FLOATS_PER_INSTANCE)

	return buffer


## Chance de um tufo em spot (centro do quadrado em 0) nascer: 1 por dentro, caindo a 0 na faixa
## edge_fade antes do círculo inscrito.
func _edge_share(spot: Vector2, half: float) -> float:
	var from_edge: float = half - spot.length()

	return smoothstep(0.0, edge_fade, from_edge)


## Folhas afinando até a ponta, cada uma tombada para um lado, e a flor no alto (COLOR.r = 1).
## UV.y vai de 0 no pé a 1 na ponta.
func _tuft_mesh() -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var blade_vertices: int = BLADES_PER_TUFT * VERTICES_PER_BLADE
	var bases: Array[Vector3] = []
	var leans: Array[Vector3] = []
	var heights: PackedFloat32Array = PackedFloat32Array()

	random.seed = SEED
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	for blade in BLADES_PER_TUFT:
		var around: float = random.randf() * TAU

		bases.append(Vector3(cos(around), 0.0, sin(around)) * random.randf() * TUFT_SPREAD)
		leans.append(
			Vector3(cos(around), 0.0, sin(around)) * BLADE_LEAN * random.randf_range(0.4, 1.0)
		)
		heights.append(BLADE_HEIGHT * random.randf_range(0.6, 1.0))

	for index in blade_vertices:
		_add_blade_vertex(surface, index, bases, leans, heights)

	for index in BLADES_PER_TUFT * SEGMENTS_PER_BLADE:
		_add_blade_segment(surface, index)

	_add_flower_head(surface, blade_vertices)
	surface.generate_normals()

	return surface.commit()


func _add_blade_vertex(
	surface: SurfaceTool,
	index: int,
	bases: Array[Vector3],
	leans: Array[Vector3],
	heights: PackedFloat32Array
) -> void:
	var blade: int = index / VERTICES_PER_BLADE
	var step: int = index % VERTICES_PER_BLADE
	var level: float = minf(float(step / 2) / SEGMENTS_PER_BLADE, 1.0)
	var side: float = 0.0 if step == VERTICES_PER_BLADE - 1 else float(step % 2) * 2.0 - 1.0
	var facing: Vector3 = leans[blade].normalized().cross(Vector3.UP)
	var width: float = BLADE_WIDTH * (1.0 - level * 0.85) * 0.5
	var point: Vector3 = (
		bases[blade]
		+ Vector3.UP * heights[blade] * level
		+ leans[blade] * level * level
		+ facing * side * width
	)

	surface.set_color(Color.BLACK)
	surface.set_uv(Vector2(side * 0.5 + 0.5, level))
	surface.add_vertex(point)


## Cada trecho da folha é um quadrado (dois triângulos); o último fecha na ponta.
func _add_blade_segment(surface: SurfaceTool, index: int) -> void:
	var blade: int = index / SEGMENTS_PER_BLADE
	var segment: int = index % SEGMENTS_PER_BLADE
	var first: int = blade * VERTICES_PER_BLADE + segment * 2

	surface.add_index(first)
	surface.add_index(first + 1)
	surface.add_index(first + 2)

	if segment < SEGMENTS_PER_BLADE - 1:
		surface.add_index(first + 1)
		surface.add_index(first + 3)
		surface.add_index(first + 2)


## Flor: um disco de pétalas quase deitado no alto do tufo, aberto num leque em volta do miolo
## (COLOR.r = 1 na flor inteira, COLOR.g = 1 no miolo).
func _add_flower_head(surface: SurfaceTool, first: int) -> void:
	var top: float = BLADE_HEIGHT * 1.02

	surface.set_color(Color(1.0, 1.0, 0.0))
	surface.set_uv(Vector2(0.5, 1.0))
	surface.add_vertex(Vector3(0.0, top + HEAD_SIZE * 0.25, 0.0))

	for petal in PETALS:
		var around: float = TAU * petal / PETALS

		surface.set_color(Color.RED)
		surface.set_uv(Vector2(0.5, 1.0))
		surface.add_vertex(Vector3(cos(around) * HEAD_SIZE, top, sin(around) * HEAD_SIZE))

	for petal in PETALS:
		surface.add_index(first)
		surface.add_index(first + 1 + petal)
		surface.add_index(first + 1 + (petal + 1) % PETALS)
