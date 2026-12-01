class_name GrassFireRing
extends MultiMeshInstance3D
## Capim pegando fogo em volta da explosão (só visual, sem dano): labaredas desenhadas
## (art/shaders/grass_flame.gdshader) em ROWS anéis entre inner e outer metros do alvo. O fogo corre
## do pé da explosão para fora em RUN_SECONDS (cada labareda acende quando ele chega nela), queima
## ~8 s e apaga deixando um fio de fumaça. Quem chama dá o alcance (ExplosionSpell para antes de
## quem conjura) e o lugar dele: nenhuma labareda nasce a menos de clearance metros dali. Cada
## labareda assenta no chão por um raio na camada do mundo; sem chão embaixo ela não nasce. As
## alturas sobem e descem em CLUSTERS touceiras por anel (fogo alto aqui, brasa baixa ali) e as
## larguras variam, para o anel ler como capim queimando e não como uma cerca de cones iguais.

const ROWS: int = 3
const FLAMES: int = 360
## Largura e altura de uma labareda da carga cheia, em metros; a fraca encolhe até WEAK_SIZE.
const FLAME_SIZE: Vector2 = Vector2(2.4, 4.8)
const WEAK_SIZE: float = 0.35
## Folga entre labaredas vizinhas no anel, em larguras.
const SPACING: float = 0.85
const CLUSTERS: float = 7.0
## Altura de uma labareda no fundo e no alto de uma touceira (em alturas de FLAME_SIZE).
const CLUSTER_HEIGHT: Vector2 = Vector2(0.35, 1.3)
const WIDTH_SPREAD: Vector2 = Vector2(0.7, 1.35)
const RUN_SECONDS: float = 1.5
const BURN_SECONDS: Vector2 = Vector2(6.5, 9.5)
const SMOKE_SECONDS: float = 2.5
const PROBE_HEIGHT: float = 40.0
const LAYOUT_SEED: int = 20261202
const SHADER: Shader = preload("res://art/shaders/grass_flame.gdshader")
const FLAME_NOISE: Texture2D = preload("res://art/vfx/flipbooks/tongue_noise.tres")

## Onde cada labareda acesa ficou, no mundo (sem chão ou perto demais de quem conjura: não nasce
## e fica fora da lista).
var flame_spots: PackedVector3Array = PackedVector3Array()

var _elapsed: float = 0.0


func _init() -> void:
	var quad: QuadMesh = QuadMesh.new()
	var material: ShaderMaterial = ShaderMaterial.new()
	var flames: MultiMesh = MultiMesh.new()

	material.shader = SHADER
	material.set_shader_parameter(&"flame_noise", FLAME_NOISE)
	quad.center_offset = Vector3.UP * 0.5
	quad.material = material
	flames.transform_format = MultiMesh.TRANSFORM_3D
	flames.use_custom_data = true
	flames.mesh = quad
	flames.instance_count = FLAMES
	flames.visible_instance_count = 0
	multimesh = flames
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	_elapsed += delta
	set_instance_shader_parameter(&"elapsed", _elapsed)

	if _elapsed > RUN_SECONDS + BURN_SECONDS.y + SMOKE_SECONDS:
		visible = false
		set_process(false)


## Onde cada labareda fica (sem o chão): (ângulo em radianos, distância do alvo em metros), da
## mais perto para a mais longe dentro de cada anel, count delas repartidas em ROWS anéis.
static func layout_for(inner: float, outer: float, count: int) -> PackedVector2Array:
	var table: PackedVector2Array = PackedVector2Array()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var per_row: int = maxi(floori(float(count) / ROWS), 1)

	random.seed = LAYOUT_SEED

	for index in per_row * ROWS:
		var row: int = floori(float(index) / per_row)
		var row_share: float = (row + random.randf_range(0.1, 0.9)) / ROWS
		var around: float = (index % per_row + random.randf_range(-0.4, 0.4)) / per_row * TAU

		table.append(Vector2(around, lerpf(inner, outer, row_share)))

	return table


## Quantas labaredas o anel de fora pede para ficar fechado com labaredas de width metros.
static func flame_count_for(outer: float, width: float) -> int:
	var per_row: int = ceili(TAU * outer / (width * SPACING))

	return clampi(per_row * ROWS, ROWS, FLAMES)


## Segundo em que o fogo, correndo do alvo para fora, chega a distance metros.
static func ignite_seconds_for(distance: float, outer: float) -> float:
	return RUN_SECONDS * clampf(distance / maxf(outer, 0.01), 0.0, 1.0)


## Acende o anel em volta de center (no chão) entre inner e outer metros; strength (0 a 1) dá o
## tamanho das labaredas; nada nasce a menos de clearance metros de keep_clear_of.
func burn(
	center: Vector3, span: Vector2, strength: float, keep_clear_of: Vector3, clearance: float
) -> void:
	var size: Vector2 = FLAME_SIZE * lerpf(WEAK_SIZE, 1.0, clampf(strength, 0.0, 1.0))
	var count: int = flame_count_for(span.y, size.x)
	var table: PackedVector2Array = layout_for(span.x, span.y, count)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	if span.y <= 0.0:
		return

	random.seed = LAYOUT_SEED + 1
	flame_spots.clear()
	global_position = center
	multimesh.visible_instance_count = table.size()

	for index in table.size():
		var spot: Vector2 = table[index]
		var flat: Vector3 = Vector3(cos(spot.x), 0.0, sin(spot.x)) * spot.y
		var ground: Vector3 = _ground_under(space, center + flat)
		var is_clear: bool = (
			ground.is_finite() and _flat_distance(ground, keep_clear_of) >= clearance
		)
		var scale: Vector3 = flame_scale_for(spot.x, size, random)
		var offset: Vector3 = ground - center if is_clear else Vector3.ZERO

		if is_clear:
			flame_spots.append(ground)

		multimesh.set_instance_transform(
			index, Transform3D(Basis.from_scale(scale * float(is_clear)), offset)
		)
		multimesh.set_instance_custom_data(
			index,
			Color(
				ignite_seconds_for(spot.y, span.y) + random.randf_range(0.0, 0.25),
				random.randf_range(BURN_SECONDS.x, BURN_SECONDS.y),
				random.randf(),
				0.0
			)
		)

	custom_aabb = AABB(
		Vector3(-span.y - size.x, -PROBE_HEIGHT, -span.y - size.x),
		Vector3(span.y * 2.0 + size.x * 2.0, PROBE_HEIGHT * 2.0, span.y * 2.0 + size.x * 2.0)
	)
	_elapsed = 0.0
	set_instance_shader_parameter(&"elapsed", 0.0)
	visible = true
	set_process(true)


## Tamanho (largura, altura) de uma labareda no ângulo around (radianos) do anel: alta no meio de
## uma touceira, baixa entre elas, com um sorteio por cima.
static func flame_scale_for(around: float, size: Vector2, random: RandomNumberGenerator) -> Vector3:
	var cluster: float = 0.5 + 0.5 * sin(around * CLUSTERS + random.randf_range(-0.6, 0.6))
	var height: float = lerpf(CLUSTER_HEIGHT.x, CLUSTER_HEIGHT.y, cluster * cluster)
	var width: float = random.randf_range(WIDTH_SPREAD.x, WIDTH_SPREAD.y)

	return Vector3(size.x * width, size.y * height * random.randf_range(0.85, 1.15), 1.0)


## Chão embaixo de spot pela camada do mundo; sem chão, um ponto infinito.
func _ground_under(space: PhysicsDirectSpaceState3D, spot: Vector3) -> Vector3:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		spot + Vector3.UP * PROBE_HEIGHT,
		spot + Vector3.DOWN * PROBE_HEIGHT,
		Destruction.WORLD_LAYER
	)
	var hit: Dictionary = space.intersect_ray(query)

	return hit.get("position", Vector3.INF)


static func _flat_distance(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()
