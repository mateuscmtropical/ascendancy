class_name SmokeBalls
extends MultiMeshInstance3D
## Fumaça desenhada do pé do cogumelo (MushroomCloud), no lugar da faixa contínua de poeira:
## BASE_BALLS bolas escuras de tamanhos diferentes que saem do pé e rolam para os lados e para
## trás (nunca na frente de quem olha: o vão VIEW_GAP fica virado para a câmera ativa em play(),
## para a bola de fogo ficar inteira à vista), com manchas de brasa enquanto quentes, e
## COLUMN_BALLS bolas de fuligem empilhadas do chão até debaixo do chapéu (a coluna escura). No
## fim elas encolhem e afundam (sem furos: furo mostrava o céu claro atrás em manchas brancas).
## Esferas baixas de polígonos num MultiMesh só, opacas, com o shader
## art/shaders/smoke_ball.gdshader. play() mede tudo pelo raio da bola de fogo e
## place_balls() põe cada uma no lugar a cada quadro: as BALLS linhas vão juntas para a placa, num
## envio só (uma chamada por bola e por dado eram 30 por quadro enquanto a nuvem dura).
## Tamanhos e alcances em raios da bola de fogo; tempos em segundos depois do estouro, no ritmo 1.

const BASE_BALLS: int = 9
const COLUMN_BALLS: int = 6
const BALLS: int = BASE_BALLS + COLUMN_BALLS
## Raio de cada bola do pé, distância final do eixo e quanto ela sobe rolando. O alcance mais o
## raio fica dentro de MAX_EXTENT: a fumaça do pé nunca passa da bola de fogo (que já cabe entre
## o alvo e quem conjura).
const BASE_SIZE: Vector2 = Vector2(0.05, 0.15)
const BASE_REACH: Vector2 = Vector2(0.42, 0.72)
const BASE_START_REACH: float = 0.25
const BASE_LIFT: Vector2 = Vector2(0.0, 0.08)
const MAX_EXTENT: float = 1.1
## Fatia da volta (em voltas) virada para a câmera onde não nasce bola do pé.
const VIEW_GAP: float = 0.3
## Depois de rolar, a fumaça do pé sobe devagar (raios por segundo).
const DRIFT_SPEED: float = 0.008
## A coluna afina para cima: raio da bola de baixo e da de cima; ela sobe do chão até a base do
## chapéu, mas no máximo COLUMN_HEIGHT raios (curta e grossa, com as bolas se encostando).
const COLUMN_SIZE: Vector2 = Vector2(0.2, 0.14)
const COLUMN_HEIGHT: float = 1.6
const COLUMN_WANDER: float = 0.16
const BASE_FROM_SECONDS: float = 1.4
const GROW_SECONDS: float = 1.2
const ROLL_SECONDS: float = 4.5
## A coluna de fuligem sobe quando a bola de fogo já esfriou (antes tapava a bola acesa).
const COLUMN_FROM_SECONDS: float = 4.5
const COOL_SECONDS: float = 7.0
const DISSOLVE_FROM_SECONDS: float = 9.0
const DISSOLVE_SECONDS: float = 6.0
## Escuridão (INSTANCE_CUSTOM.w): fumaça do pé e fuligem da coluna.
const BASE_DARKNESS: float = 0.6
const COLUMN_DARKNESS: float = 1.0
const COLUMN_HEAT_SHARE: float = 0.5
## Números de uma bola no MultiMesh: a transformação (12) e o dado a mais (4).
const ROW_FLOATS: int = WildsChunk.TRANSFORM_FLOATS + 4
const LAYOUT_SEED: int = 20261201
const SHADER: Shader = preload("res://art/shaders/smoke_ball.gdshader")
const PATCH_NOISE: Texture2D = preload("res://art/vfx/flipbooks/tongue_noise.tres")

## Uma linha por bola: (ângulo em volta do eixo em voltas, alcance, raio, subida), em raios.
var layout: PackedColorArray = SmokeBalls.layout_table()

## As linhas de todas as bolas como o MultiMesh as recebe, refeitas no lugar a cada quadro.
var _rows: PackedFloat32Array = PackedFloat32Array()
var _radius: float = 1.0
var _pace: float = 1.0


func _init() -> void:
	var sphere: SphereMesh = SphereMesh.new()
	var material: ShaderMaterial = ShaderMaterial.new()
	var balls: MultiMesh = MultiMesh.new()

	material.shader = SHADER
	material.set_shader_parameter(&"patch_noise", PATCH_NOISE)
	sphere.radial_segments = 24
	sphere.rings = 12
	sphere.material = material
	balls.transform_format = MultiMesh.TRANSFORM_3D
	balls.use_custom_data = true
	balls.mesh = sphere
	balls.instance_count = BALLS
	_rows.resize(BALLS * ROW_FLOATS)
	multimesh = balls
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## A tabela de sempre (semente fixa): bolas do pé espalhadas por igual no arco fora do vão da
## câmera (o vão fica em volta do ângulo 0, o +X local), com folga sorteada; as da coluna ficam
## no eixo.
static func layout_table() -> PackedColorArray:
	var table: PackedColorArray = PackedColorArray()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = LAYOUT_SEED

	for index in BALLS:
		var spread: float = (index + 0.5 + random.randf_range(-0.2, 0.2)) / BASE_BALLS
		var around: float = VIEW_GAP * 0.5 + spread * (1.0 - VIEW_GAP)
		var reach: float = random.randf_range(BASE_REACH.x, BASE_REACH.y)
		var size: float = random.randf_range(BASE_SIZE.x, BASE_SIZE.y)
		var lift: float = random.randf_range(BASE_LIFT.x, BASE_LIFT.y)

		table.append(Color(around, reach, size, lift))

	return table


## Centro de uma bola do pé (em raios da bola de fogo, a partir do pé) seconds depois do
## estouro: sai de perto do eixo e rola para fora freando.
static func base_center_of(row: Color, seconds: float) -> Vector3:
	var rolled: float = _roll_share(seconds)
	var around: float = row.r * TAU
	var outward: Vector3 = Vector3(cos(around), 0.0, sin(around))
	var reach: float = lerpf(BASE_START_REACH, row.g, rolled)

	var drift: float = maxf(seconds - BASE_FROM_SECONDS - ROLL_SECONDS, 0.0) * DRIFT_SPEED
	var sink: float = row.b * dissolve_at(seconds)

	return outward * reach + Vector3.UP * (row.b * 0.6 + row.a * rolled + drift - sink)


## Raio de uma bola do pé seconds depois do estouro (cresce ao sair e encolhe no fim), em raios
## da bola de fogo.
static func base_size_of(row: Color, seconds: float) -> float:
	var grown: float = clampf((seconds - BASE_FROM_SECONDS) / GROW_SECONDS, 0.0, 1.0)
	var shrunk: float = shrink_at(seconds)

	return row.b * lerpf(0.3, 1.0, sqrt(grown)) * shrunk * float(seconds >= BASE_FROM_SECONDS)


## Calor da fumaça (0 a 1): sai em brasa e esfria em COOL_SECONDS.
static func heat_at(seconds: float) -> float:
	return clampf(1.0 - (seconds - BASE_FROM_SECONDS) / COOL_SECONDS, 0.0, 1.0)


## Quanto já se desfez (0 a 1).
static func dissolve_at(seconds: float) -> float:
	return clampf((seconds - DISSOLVE_FROM_SECONDS) / DISSOLVE_SECONDS, 0.0, 1.0)


## Fração do tamanho que sobra enquanto se desfaz: encolhe devagar no começo e some no fim.
static func shrink_at(seconds: float) -> float:
	var dissolved: float = dissolve_at(seconds)

	return 1.0 - dissolved * dissolved


## Começa de novo para uma bola de fogo de raio radius, no ritmo pace (a fraca passa depressa).
func play(radius: float, pace: float) -> void:
	_radius = radius
	_pace = pace
	custom_aabb = AABB(
		Vector3(-radius * 1.5, -radius, -radius * 1.5),
		Vector3(radius * 3.0, radius * 8.0, radius * 3.0)
	)
	_face_view_gap_to_camera()
	place_balls(0.0, 0.0)
	visible = true


## Gira o anel para o vão ficar de frente para a câmera ativa (cosmético, cada máquina a sua).
func _face_view_gap_to_camera() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null

	if camera == null:
		return

	var to_camera: Vector3 = camera.global_position - global_position

	if Vector2(to_camera.x, to_camera.z).length() < 0.01:
		return

	global_basis = Basis(Vector3.UP, atan2(-to_camera.z, to_camera.x))


## Põe as bolas no lugar seconds depois do estouro; column_top é a altura (m) da base do chapéu.
func place_balls(seconds: float, column_top: float) -> void:
	var time: float = seconds / _pace

	for index in BASE_BALLS:
		_place_base_ball(index, time)

	for column_index in COLUMN_BALLS:
		_place_column_ball(column_index, time, column_top)

	multimesh.buffer = _rows


## As linhas que place_balls mandou por último (transformação e dado a mais de cada bola).
func ball_rows() -> PackedFloat32Array:
	return _rows


func _place_base_ball(index: int, time: float) -> void:
	var row: Color = layout[index]
	var size: float = base_size_of(row, time) * _radius
	var center: Vector3 = base_center_of(row, time) * _radius
	var outward: Vector3 = Vector3(cos(row.r * TAU), 0.0, sin(row.r * TAU))
	var rolled: float = (center.length() - BASE_START_REACH * _radius) / maxf(size, 0.01)
	var spin: Basis = Basis(outward.cross(Vector3.DOWN).normalized(), rolled)
	var heat: float = heat_at(time)

	_write_ball(
		index,
		Transform3D(spin.scaled(Vector3.ONE * size), center),
		Color(row.r * 7.0, heat, dissolve_at(time), BASE_DARKNESS)
	)


## A coluna sobe com o chapéu: as bolas se repartem do chão até column_top, afinando para cima.
func _place_column_ball(column_index: int, time: float, column_top: float) -> void:
	var index: int = BASE_BALLS + column_index
	var row: Color = layout[index]
	var size: float = column_size_of(column_index, time) * _radius
	var center: Vector3 = column_center_of(row, column_index, time, column_top, _radius)

	_write_ball(
		index,
		Transform3D(Basis.from_scale(Vector3.ONE * size), center),
		Color(row.r * 7.0, heat_at(time) * COLUMN_HEAT_SHARE, dissolve_at(time), COLUMN_DARKNESS)
	)


func _write_ball(index: int, placed: Transform3D, custom: Color) -> void:
	var offset: int = index * ROW_FLOATS + WildsChunk.TRANSFORM_FLOATS

	WildsChunkContent.write_transform(_rows, index * ROW_FLOATS, placed)
	_rows[offset] = custom.r
	_rows[offset + 1] = custom.g
	_rows[offset + 2] = custom.b
	_rows[offset + 3] = custom.a


## Raio de uma bola da coluna seconds depois do estouro, em raios da bola de fogo.
static func column_size_of(column_index: int, seconds: float) -> float:
	var share: float = (column_index + 0.5) / COLUMN_BALLS
	var grown: float = clampf((seconds - COLUMN_FROM_SECONDS) / GROW_SECONDS, 0.0, 1.0)

	return lerpf(COLUMN_SIZE.x, COLUMN_SIZE.y, share) * grown * shrink_at(seconds)


## Centro (m, a partir do pé) de uma bola da coluna, com a base do chapéu a column_top metros e a
## bola de fogo de raio radius.
static func column_center_of(
	row: Color, column_index: int, seconds: float, column_top: float, radius: float
) -> Vector3:
	var share: float = (column_index + 0.5) / COLUMN_BALLS
	var size: float = column_size_of(column_index, seconds) * radius
	var wander: Vector3 = Vector3(cos(row.r * TAU), 0.0, sin(row.r * TAU)) * COLUMN_WANDER * radius

	var top: float = minf(column_top, COLUMN_HEIGHT * radius)

	return wander + Vector3.UP * maxf(top * share, size * 0.6)


static func _roll_share(seconds: float) -> float:
	var share: float = clampf((seconds - BASE_FROM_SECONDS) / ROLL_SECONDS, 0.0, 1.0)

	return 1.0 - (1.0 - share) * (1.0 - share)
