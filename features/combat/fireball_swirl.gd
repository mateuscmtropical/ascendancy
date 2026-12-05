class_name FireballSwirl
extends MeshInstance3D
## O vórtice que a bola de fogo (Fireball) suga enquanto carrega: fitas espirais curvas, cada uma
## num plano inclinado, que vêm de fora para dentro girando, com traços de energia correndo por
## elas até a bola (art/shaders/fireball_swirl.gdshader). Com a carga, mais fitas acendem, o giro e
## o fluxo aceleram, a cor esquenta com a da bola e o vórtice abre junto com ela. Uma malha só,
## feita uma vez e dividida por todas as bolas: um desenho, nada de partícula. Para de girar (e de
## mandar fases à placa) quando a bola sai voando.

## Braços da espiral, pedaços de cada braço e onde ele termina (raio, na escala do vórtice).
const ARM_COUNT: int = 20
const SEGMENTS: int = 40
const INNER_SHARE: float = 0.06
## Voltas de cada braço de fora até o miolo, inclinação máxima do plano dele e quanto as pontas de
## fora saem do plano (o vórtice vira um funil, não um disco).
const TURNS: Vector2 = Vector2(0.8, 1.3)
const MAX_TILT: float = 0.95
const MAX_LIFT: float = 0.3
## Largura da fita, na escala do vórtice.
const WIDTH: Vector2 = Vector2(0.03, 0.065)
## O mesmo vórtice em toda bola.
const MESH_SEED: int = 31
## Raio do vórtice pelo raio da bola: na faísca da palma já puxa de meio metro em volta.
const REACH_SHARE: float = 2.2
const REACH_BASE: float = 0.45
## Traços por segundo correndo para dentro e giro (rad/s), da carga vazia à cheia.
const FLOW_SPEED: Vector2 = Vector2(0.7, 2.6)
const SPIN_SPEED: Vector2 = Vector2(0.9, 3.4)
const CULL_BOX: AABB = AABB(Vector3(-1.2, -1.2, -1.2), Vector3(2.4, 2.4, 2.4))

static var _shared_mesh: ArrayMesh

var _charge: float = 0.0
var _flow_phase: float = 0.0
var _spin_phase: float = 0.0


func _ready() -> void:
	mesh = shared_mesh()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## As fases somam a velocidade de agora: trocar a velocidade no meio não faz a fita pular.
func _process(delta: float) -> void:
	_flow_phase = fmod(_flow_phase + flow_speed_for(_charge) * delta, 1.0)
	_spin_phase = fmod(_spin_phase + spin_speed_for(_charge) * delta, TAU)
	set_instance_shader_parameter(&"flow_phase", _flow_phase)
	set_instance_shader_parameter(&"spin_phase", _spin_phase)


## Raio do vórtice (m) em volta de uma bola desse raio.
static func reach_for(ball_radius: float) -> float:
	return ball_radius * REACH_SHARE + REACH_BASE


static func flow_speed_for(charge_ratio: float) -> float:
	return lerpf(FLOW_SPEED.x, FLOW_SPEED.y, clampf(charge_ratio, 0.0, 1.0))


static func spin_speed_for(charge_ratio: float) -> float:
	return lerpf(SPIN_SPEED.x, SPIN_SPEED.y, clampf(charge_ratio, 0.0, 1.0))


## A malha dos braços, feita na primeira bola (EffectPrewarm a faz na carga da fase).
static func shared_mesh() -> ArrayMesh:
	if _shared_mesh == null:
		_shared_mesh = _build_mesh()

	return _shared_mesh


## Carga (0 a 1), raio da bola e o calor dela (Fireball.heat_shift_for).
func set_charge(charge_ratio: float, ball_radius: float, heat_shift: float) -> void:
	var reach: float = reach_for(ball_radius)

	_charge = clampf(charge_ratio, 0.0, 1.0)
	scale = Vector3.ONE * reach
	set_instance_shader_parameter(&"charge", _charge)
	set_instance_shader_parameter(&"core_share", ball_radius / reach)
	set_instance_shader_parameter(&"heat_shift", heat_shift)


## A bola saiu da mão: o vórtice some e para.
func stop() -> void:
	visible = false
	set_process(false)


## Cada vértice é um ponto da linha do meio de um braço, com a direção da curva na normal; o shader
## abre a fita para os lados (UV.x) de frente para a câmera.
static func _build_mesh() -> ArrayMesh:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var arms: Array[Dictionary] = []
	var per_arm: int = (SEGMENTS + 1) * 2
	var points: PackedVector3Array = PackedVector3Array()
	var directions: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var arm_data: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	var arrays: Array = []
	var built: ArrayMesh = ArrayMesh.new()

	random.seed = MESH_SEED

	for arm_index in ARM_COUNT:
		arms.append(_random_arm(random, arm_index))

	for vertex in ARM_COUNT * per_arm:
		@warning_ignore("integer_division")
		var arm: Dictionary = arms[vertex / per_arm]
		@warning_ignore("integer_division")
		var along: float = float(vertex % per_arm / 2) / SEGMENTS
		var point: Vector3 = _arm_point(arm, along)

		points.append(point)
		directions.append((_arm_point(arm, along + 0.01) - point).normalized())
		uvs.append(Vector2(vertex % 2, along))
		arm_data.append(Vector2(arm.seed, arm.width))

	for quad in ARM_COUNT * SEGMENTS:
		@warning_ignore("integer_division")
		var first: int = quad / SEGMENTS * per_arm + quad % SEGMENTS * 2

		indices.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])

	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = directions
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = arm_data
	arrays[Mesh.ARRAY_INDEX] = indices
	built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	built.custom_aabb = CULL_BOX

	return built


## Um braço: plano inclinado para um lado qualquer, ângulo de partida, voltas, funil e largura.
## O sorteio (0 a 1) diz com que carga ele acende: os braços se espalham em volta já na carga baixa.
static func _random_arm(random: RandomNumberGenerator, arm_index: int) -> Dictionary:
	var tilt_axis: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, random.randf() * TAU)
	var reveal: float = (arm_index + random.randf() * 0.8) / ARM_COUNT

	return {
		"plane": Basis(tilt_axis, random.randf_range(-MAX_TILT, MAX_TILT)),
		"start": TAU * arm_index / ARM_COUNT + random.randf_range(-0.3, 0.3),
		"turns": random.randf_range(TURNS.x, TURNS.y),
		"lift": random.randf_range(-MAX_LIFT, MAX_LIFT),
		"width": random.randf_range(WIDTH.x, WIDTH.y),
		"seed": reveal,
	}


## Ponto do braço a along (0 fora, 1 no miolo): espiral logarítmica, que aperta perto da bola.
static func _arm_point(arm: Dictionary, along: float) -> Vector3:
	var radius: float = pow(INNER_SHARE, along)
	var angle: float = arm.start + arm.turns * TAU * along
	var flat: Vector3 = Vector3(cos(angle) * radius, arm.lift * radius, sin(angle) * radius)

	return arm.plane * flat
