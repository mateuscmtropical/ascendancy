class_name ArcaneBurst
extends Node3D
## O estouro da magia da armadura maga (ArmorSpells), no padrão das magias do herói (Fireball): uma
## bola de luz, esfera de verdade, que abre do ponto em que bateu, branca por um instante, ferve e
## se rasga em línguas acesas; a frente que se abre no ar; a onda que corre o chão ou a parede com a
## poeira; o clarão no salão; as lascas da pedra, os fios de luz que sobem dela e a mancha que fica
## acesa e esfria. A estrela, os raios e as brasas são do ShotBloom. Só desenho e tremor. O dono,
## 31/12: "a magia do Mago está faltando efeito de explosão, impacto". Números do Claude.
##
## No corpo do herói a bola abre antes dele, do lado de quem atirou: a câmera fica às costas dele, e
## o estouro aparece em volta da silhueta sem a esconder.

const LIFE_SECONDS: float = 2.4
## A bola: raio (m) no tamanho 1, quanto dura, em quanto abre e por quanto fica branca.
const BALL_METRES: float = 0.95
const BALL_SECONDS: float = 0.62
const OPEN_SECONDS: float = 0.12
const WHITE_SECONDS: float = 0.08
const WHITE_HEAT: float = 0.7
## Abre desta parte do raio; enquanto se rasga, incha até isto e sobe isto (raios).
const STARTS_AT: float = 0.2
const SWELLS_TO: float = 1.22
const RISES: float = 0.45
## O meio dela fica fora da superfície esta parte do raio; no corpo dele, isto (m) antes.
const LIFT: float = 0.35
const BEFORE_BODY: float = 0.45
## A frente no ar, virada para a câmera, e a onda no chão ou na parede: alcance (m) e segundos.
const FRONT_METRES: Vector2 = Vector2(0.9, 3.5)
const FRONT_SECONDS: float = 0.32
const WAVE_METRES: float = 2.7
const WAVE_SECONDS: float = 0.46
const OVER_STONE: float = 0.04
## Estourou no ar ou no corpo: o chão até isto (m) abaixo também leva a onda, e a poeira.
const GROUND_BELOW: float = 2.2
const DUST_HEIGHT: float = 0.5
const IS_FLOOR: float = 0.7
## O clarão que ele joga no salão: energia, alcance (m), e em quanto se apaga.
const FLASH: float = 11.0
const FLASH_REACH: float = 10.0
const FLASH_SECONDS: float = 0.45
## O que fica dela no ar e sobe, sem pesar: fios de luz e fagulhas. Eram novelos de fumaça, e no
## filme liam como pedras lilases caídas no chão.
const WISPS: int = 10
const WISP_METRES: Vector2 = Vector2(0.9, 1.9)
const WISP_SECONDS: float = 0.9
const RISING: int = 26
const RISING_SECONDS: float = 1.2
const RISING_METRES: float = 0.11
const LEFT_AFTER: float = 0.2
const CHIPS: int = 14
const CHIP_METRES: Vector2 = Vector2(0.05, 0.15)
const CHIP_SPEED: Vector2 = Vector2(3.0, 8.0)
const MARK_METRES: float = 1.1
## A energia de onde sai o tremor da câmera (Destruction.shake_cameras).
const SHAKE: float = 95.0
const TINT: Color = Color(0.3, 0.6, 1.0)
## Da brasa laranja da mancha comum para a fria: quanto de vermelho, verde e azul.
const COLD: Vector3 = Vector3(0.16, 0.5, 1.0)

const BALL_SHADER: Shader = preload("res://art/shaders/arcane_ball.gdshader")
const WAVE_SHADER: Shader = preload("res://art/shaders/blast_ring.gdshader")
const FRONT_SHADER: Shader = preload("res://art/shaders/arcane_front.gdshader")
const WISP_SHADER: Shader = preload("res://art/shaders/arcane_wisp.gdshader")
const RAMP: Texture2D = preload("res://art/vfx/flipbooks/arcane_ramp.tres")
const NOISE: Texture2D = preload("res://art/vfx/knight_power_noise.tres")
const CHIP: Mesh = preload("res://art/vfx/debris/rock_chunk.tres")
const STONE: Texture2D = preload("res://art/wilds/T_Boulder.png")

## As malhas e os materiais, um de cada para todos os estouros.
static var _kept: Dictionary[StringName, Resource] = {}

var _way: Vector3 = Vector3.FORWARD
## Para fora do que ela atingiu; zero, o corpo de alguém ou o ar.
var _normal: Vector3 = Vector3.ZERO
var _size: float = 1.0
var _is_sample: bool = false
var _ball: MeshInstance3D
var _front: MeshInstance3D
var _wave: MeshInstance3D
var _flash: OmniLight3D = OmniLight3D.new()


## Abre em at. way: para onde a magia ia; normal: para fora da pedra em que bateu, ou zero.
static func open(
	world: Node, at: Vector3, way: Vector3, normal: Vector3, size: float = 1.0
) -> ArcaneBurst:
	var burst: ArcaneBurst = ArcaneBurst.new()

	burst.top_level = true
	burst.position = at
	burst._way = way.normalized()
	burst._normal = normal
	burst._size = size
	world.add_child(burst)

	return burst


## Um com todas as camadas acesas, para desenhar na carga da fase (EffectPrewarm).
static func sample() -> ArcaneBurst:
	var burst: ArcaneBurst = ArcaneBurst.new()

	burst._is_sample = true
	burst._normal = Vector3.UP

	return burst


func _ready() -> void:
	var stone: Vector3 = _normal
	var spot: Vector3 = Vector3.ZERO

	_ball = _layer(_ball_mesh())
	_front = _layer(_front_mesh())
	_wave = _layer(_wave_mesh())
	_front.set_instance_shader_parameter(&"start", randf())
	_shape_ball(0.0)
	_shape_front(0.0)
	_light_up()

	if _is_sample:
		_shape_wave(0.5)
		_shape_front(0.5)
		_leave_light()
		add_child(_chips())

		return

	if stone.is_zero_approx():
		spot = _ground_below()
		stone = Vector3.UP
	else:
		add_child(_chips())
		_mark_stone()

	_play(spot, stone)


func _play(spot: Vector3, stone: Vector3) -> void:
	var run: Tween = create_tween().set_parallel(true)

	run.tween_method(_shape_ball, 0.0, 1.0, BALL_SECONDS)
	run.tween_method(_shape_front, 0.0, 1.0, FRONT_SECONDS)
	run.tween_callback(_ball.hide).set_delay(BALL_SECONDS)
	run.tween_callback(_front.hide).set_delay(FRONT_SECONDS)
	run.tween_property(_flash, "light_energy", 0.0, FLASH_SECONDS).set_ease(Tween.EASE_OUT)
	run.tween_callback(_flash.hide).set_delay(FLASH_SECONDS)
	run.tween_callback(_leave_light).set_delay(LEFT_AFTER)
	run.tween_callback(queue_free).set_delay(LIFE_SECONDS)
	Destruction.shake_cameras(global_position, SHAKE * _size, self)
	_wave.visible = spot.is_finite()

	if not _wave.visible:
		return

	_wave.transform = Transform3D(Basis(Quaternion(Vector3.UP, stone)), spot + stone * OVER_STONE)
	_shape_wave(0.0)
	run.tween_method(_shape_wave, 0.0, 1.0, WAVE_SECONDS)
	run.tween_callback(_wave.hide).set_delay(WAVE_SECONDS)

	if stone.y > IS_FLOOR:
		FallDust.burst(get_parent(), to_global(spot), DUST_HEIGHT * _size)


## O chão logo abaixo, daqui; infinito, sem chão perto.
func _ground_below() -> Vector3:
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(
			global_position, global_position + Vector3.DOWN * GROUND_BELOW, Destruction.WORLD_LAYER
		)
	)

	return to_local(hit["position"]) if not hit.is_empty() else Vector3.INF


## A luz fica antes da pedra e acima da bola: de dentro dela não clarearia o chão nem a parede.
func _light_up() -> void:
	_flash.light_color = TINT.lightened(0.25)
	_flash.light_energy = FLASH * _size
	_flash.omni_range = FLASH_REACH * _size
	_flash.omni_attenuation = 1.2
	_flash.shadow_enabled = false
	_flash.position = _ball.position + (_normal + Vector3.UP) * BALL_METRES * _size
	add_child(_flash)


## A bola em age (0 a 1 da vida dela): abre de uma vez, ferve, e então incha e sobe se rasgando.
func _shape_ball(age: float) -> void:
	var seconds: float = age * BALL_SECONDS
	var opened: float = 1.0 - pow(1.0 - clampf(seconds / OPEN_SECONDS, 0.0, 1.0), 3.0)
	var breaking: float = smoothstep(OPEN_SECONDS / BALL_SECONDS, 1.0, age)
	var radius: float = (
		BALL_METRES * _size * lerpf(STARTS_AT, 1.0, opened) * lerpf(1.0, SWELLS_TO, breaking)
	)
	var out: Vector3 = -_way if _normal.is_zero_approx() else _normal

	_ball.position = out * radius * LIFT + Vector3.UP * radius * RISES * breaking

	if _normal.is_zero_approx():
		_ball.position += out * BEFORE_BODY * _size

	_ball.scale = Vector3.ONE * radius
	_ball.set_instance_shader_parameter(&"age", age)
	_ball.set_instance_shader_parameter(
		&"heat_boost", WHITE_HEAT * (1.0 - smoothstep(0.0, WHITE_SECONDS, seconds))
	)


func _shape_front(share: float) -> void:
	var opened: float = 1.0 - pow(1.0 - share, 3.0)

	_front.scale = Vector3.ONE * lerpf(FRONT_METRES.x, FRONT_METRES.y, opened) * _size
	_front.position = _ball.position
	_front.set_instance_shader_parameter(&"age", share)


func _shape_wave(share: float) -> void:
	var opened: float = 1.0 - pow(1.0 - share, 3.0)

	_wave.scale = Vector3.ONE * maxf(WAVE_METRES * _size * opened, 0.01)
	_wave.set_instance_shader_parameter(&"fade", 1.0 - smoothstep(0.3, 1.0, share))


## A pedra fica queimada, com a brasa fria.
func _mark_stone() -> void:
	var mark: ScorchMark = ScorchMark.place(
		get_tree().root, global_position, _normal, MARK_METRES * _size
	)

	mark.texture_emission = _cold_ember()


func _layer(mesh: Mesh) -> MeshInstance3D:
	var layer: MeshInstance3D = MeshInstance3D.new()

	layer.mesh = mesh
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.extra_cull_margin = 1.0
	add_child(layer)

	return layer


## Nascem dentro da bola quando ela se rasga.
func _leave_light() -> void:
	var wisps: CPUParticles3D = HitSparks._emitter(WISPS, WISP_SECONDS, _wisp_look())
	var rising: CPUParticles3D = ShotBloom.motes(TINT, RISING, RISING_SECONDS, RISING_METRES)

	wisps.mesh = ShotBloom._quad()
	# Só a semente de cada um (arcane_wisp): o fio fica de pé.
	wisps.angle_min = -180.0
	wisps.angle_max = 180.0
	wisps.scale_amount_min = WISP_METRES.x * _size
	wisps.scale_amount_max = WISP_METRES.y * _size
	wisps.explosiveness = 0.75

	for left: CPUParticles3D in [wisps, rising]:
		left.position = _ball.position
		left.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		left.emission_sphere_radius = BALL_METRES * _size * 0.75
		left.direction = Vector3.UP
		left.spread = 24.0
		left.initial_velocity_min = 0.6
		left.initial_velocity_max = 2.4
		left.damping_min = 0.6
		left.damping_max = 1.4
		left.gravity = Vector3.UP * 1.1
		left.lifetime_randomness = 0.4
		add_child(left)


func _chips() -> CPUParticles3D:
	var chips: CPUParticles3D = HitSparks._emitter(roundi(CHIPS * _size), 0.9, _chip_look())

	chips.mesh = CHIP
	chips.particle_flag_rotate_y = true
	chips.position = _normal * 0.1
	chips.direction = (_normal + Vector3.UP * 0.4).normalized()
	chips.spread = 52.0
	chips.initial_velocity_min = CHIP_SPEED.x
	chips.initial_velocity_max = CHIP_SPEED.y * _size
	chips.gravity = Vector3.DOWN * 13.0
	chips.angle_min = -180.0
	chips.angle_max = 180.0
	chips.angular_velocity_min = -500.0
	chips.angular_velocity_max = 500.0
	chips.scale_amount_min = CHIP_METRES.x
	chips.scale_amount_max = CHIP_METRES.y
	chips.scale_amount_curve = _vanishing()

	return chips


static func _ball_mesh() -> SphereMesh:
	if not _kept.has(&"ball"):
		var ball: SphereMesh = SphereMesh.new()
		var look: ShaderMaterial = ShaderMaterial.new()

		look.shader = BALL_SHADER
		look.render_priority = 1
		look.set_shader_parameter(&"fire_ramp", RAMP)
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 40
		ball.rings = 20
		ball.material = look
		_kept[&"ball"] = ball

	return _kept[&"ball"]


static func _front_mesh() -> QuadMesh:
	if not _kept.has(&"front"):
		_kept[&"front"] = _shaded(QuadMesh.new(), FRONT_SHADER, {&"tint": TINT})

	return _kept[&"front"]


static func _wave_mesh() -> PlaneMesh:
	if not _kept.has(&"wave"):
		_kept[&"wave"] = _shaded(
			PlaneMesh.new(),
			WAVE_SHADER,
			{
				&"noise_texture": NOISE,
				&"ring_color": Color(0.36, 0.66, 1.0),
				&"energy": 3.4,
				&"front_width": 0.09,
				&"trail_length": 0.5,
				&"trail_strength": 0.42,
				&"raggedness": 0.5,
				&"depth_fade_distance": 0.35,
				&"edge_on_fade": 1.0,
			}
		)

	return _kept[&"wave"]


static func _shaded(sheet: PrimitiveMesh, shader: Shader, values: Dictionary) -> PrimitiveMesh:
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = shader

	for called: StringName in values:
		look.set_shader_parameter(called, values[called])

	sheet.material = look

	return sheet


static func _wisp_look() -> ShaderMaterial:
	if not _kept.has(&"wisp"):
		var look: ShaderMaterial = ShaderMaterial.new()

		look.shader = WISP_SHADER
		look.set_shader_parameter(&"noise_texture", NOISE)
		_kept[&"wisp"] = look

	return _kept[&"wisp"]


static func _chip_look() -> StandardMaterial3D:
	if not _kept.has(&"chip"):
		var look: StandardMaterial3D = StandardMaterial3D.new()

		look.albedo_texture = STONE
		look.albedo_color = Color(0.5, 0.5, 0.58)
		look.roughness = 1.0
		_kept[&"chip"] = look

	return _kept[&"chip"]


## Inteira quase até o fim, e some de uma vez.
static func _vanishing() -> Curve:
	if not _kept.has(&"vanishing"):
		var curve: Curve = Curve.new()

		curve.add_point(Vector2(0.0, 1.0))
		curve.add_point(Vector2(0.8, 1.0))
		curve.add_point(Vector2(1.0, 0.0))
		_kept[&"vanishing"] = curve

	return _kept[&"vanishing"]


## A brasa da mancha comum (ScorchMark), na cor fria: a mesma imagem, pintada uma vez.
static func _cold_ember() -> ImageTexture:
	if not _kept.has(&"ember"):
		var warm_one: Image = ScorchMark._emission_texture.get_image()
		var bytes: PackedByteArray = warm_one.get_data()

		for index in range(0, bytes.size(), 4):
			var heat: float = bytes[index]

			bytes[index] = roundi(heat * COLD.x)
			bytes[index + 1] = roundi(heat * COLD.y)
			bytes[index + 2] = roundi(heat * COLD.z)

		_kept[&"ember"] = ImageTexture.create_from_image(
			Image.create_from_data(
				warm_one.get_width(), warm_one.get_height(), false, warm_one.get_format(), bytes
			)
		)

	return _kept[&"ember"]
