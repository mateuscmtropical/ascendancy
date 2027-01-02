class_name ArcaneSnare
extends Node3D
## O laço de luz que o orbe solto na fuga da maga (ArmorSpells.binds) fecha nos pés do herói,
## enquanto ele anda mais devagar: um selo no chão que vai com ele, duas algemas girando nas canelas
## e as fagulhas que elas soltam; no fim elas se quebram para fora. O dono, 31/12: "enquanto correm
## lançar magias pra tentar nos atrasar". Só desenho e som; quem o segura é
## PlayerController.slow. Números do Claude, o dono não escolheu.

const NODE: StringName = &"ArcaneSnare"
const TINT: Color = Color(0.32, 0.6, 1.0)
const SEAL_METRES: float = 0.95
const SEAL_ENERGY: float = 2.0
const SEAL_HEIGHT: float = 0.04
## Cada algema: o raio e a altura do chão (m), quanto pende (rad) e a quanto gira (rad/s).
const BANDS: Array[Vector4] = [Vector4(0.44, 0.2, 0.14, 4.6), Vector4(0.36, 0.5, -0.19, -5.8)]
const BAND_TALL: float = 0.22
## Elas vêm de fora e se fecham; no fim se abrem e somem. Em segundos, e em vezes o raio.
const SHUTS_SECONDS: float = 0.18
const SHUTS_FROM: float = 2.8
const BREAKS_SECONDS: float = 0.3
const BREAKS_TO: float = 1.8
const GRAINS: int = 18
const GRAIN_SECONDS: float = 0.7
const GRAIN_METRES: float = 0.075
## A força de que sai a altura do som (Destruction.play_sound_at).
const LOUDNESS: float = 30.0
const SOUND: AudioStream = preload("res://art/audio/arcane_bind.wav")
const BAND_SHADER: Shader = preload("res://art/shaders/arcane_band.gdshader")

static var _band: CylinderMesh
static var _ink: ShaderMaterial

var _left: float = 0.0
var _is_broken: bool = false
var _bands: Array[MeshInstance3D] = []
var _seal: Node3D = Node3D.new()
var _grains: CPUParticles3D


## Fecha o laço nos pés de hero por seconds; já preso, só dura mais.
static func bind(hero: Node3D, seconds: float, sound: AudioStream = SOUND) -> ArcaneSnare:
	var snare: ArcaneSnare = hero.get_node_or_null(NodePath(NODE)) as ArcaneSnare

	if snare == null or snare._is_broken:
		snare = ArcaneSnare.new()
		snare.name = NODE
		hero.add_child(snare)
		Destruction.play_sound_at(sound, hero.global_position, LOUDNESS, hero)

	snare._left = maxf(snare._left, seconds)

	return snare


## Um inteiro, para desenhar na carga da fase (EffectPrewarm).
static func sample() -> ArcaneSnare:
	var snare: ArcaneSnare = ArcaneSnare.new()

	snare._left = INF

	return snare


func _ready() -> void:
	var shut: Tween = create_tween().set_parallel(true)

	_lay_seal()
	_hang_bands()
	_grains = ShotBloom.motes(TINT, GRAINS, GRAIN_SECONDS, GRAIN_METRES)
	_grains.one_shot = false
	_grains.explosiveness = 0.0
	_grains.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_grains.emission_ring_axis = Vector3.UP
	_grains.emission_ring_radius = BANDS[0].x
	_grains.emission_ring_inner_radius = BANDS[1].x
	_grains.emission_ring_height = BANDS[1].y
	_grains.direction = Vector3.UP
	_grains.spread = 30.0
	_grains.initial_velocity_min = 0.2
	_grains.initial_velocity_max = 0.9
	_grains.gravity = Vector3.ZERO
	_grains.position.y = BANDS[1].y * 0.5
	add_child(_grains)
	_shape(SHUTS_FROM, 0.0)
	shut.tween_method(_shut, 0.0, 1.0, SHUTS_SECONDS)


func _process(delta: float) -> void:
	_left -= delta

	for index in _bands.size():
		_bands[index].rotate_object_local(Vector3.UP, BANDS[index].w * delta)

	if _left <= 0.0 and not _is_broken:
		_break()


func _shut(share: float) -> void:
	var eased: float = 1.0 - pow(1.0 - share, 3.0)

	_shape(lerpf(SHUTS_FROM, 1.0, eased), eased)


## As algemas com wide vezes o raio delas, e o laço todo com esta parte da luz.
func _shape(wide: float, light: float) -> void:
	for index in _bands.size():
		var band: Vector4 = BANDS[index]
		var turned: Basis = _bands[index].basis.orthonormalized()

		_bands[index].basis = turned.scaled_local(Vector3(band.x * wide, BAND_TALL, band.x * wide))
		_bands[index].set_instance_shader_parameter(&"shown", light)

	for layer: MeshInstance3D in _seal.get_children():
		layer.set_instance_shader_parameter(&"progress", light)
		layer.set_instance_shader_parameter(&"fade", light)


func _break() -> void:
	var run: Tween = create_tween()

	_is_broken = true
	_grains.emitting = false
	run.tween_method(
		func(share: float) -> void: _shape(lerpf(1.0, BREAKS_TO, share), 1.0 - share),
		0.0,
		1.0,
		BREAKS_SECONDS
	)
	run.tween_interval(GRAIN_SECONDS)
	run.tween_callback(queue_free)


func _lay_seal() -> void:
	var plane: PlaneMesh = PlaneMesh.new()

	if _ink == null:
		_ink = MagicCircles.material_of(MagicCircles.Kind.GRAVITY).duplicate()
		_ink.set_shader_parameter(&"energy", SEAL_ENERGY)
		_ink.set_shader_parameter(&"ground_bias", 0.1)
		_ink.set_shader_parameter(&"line_color", TINT)
		_ink.set_shader_parameter(&"halo_color", TINT.darkened(0.4))
		_ink.set_shader_parameter(&"hot_color", TINT.lerp(Color.WHITE, 0.6))

	plane.material = _ink
	_seal.position.y = SEAL_HEIGHT
	_seal.scale = Vector3.ONE * SEAL_METRES
	add_child(_seal)

	for index in MagicCircleStack.LAYER_LIFTS.size():
		var layer: MeshInstance3D = _part(plane, _seal)

		layer.position.y = MagicCircleStack.LAYER_LIFTS[index] * 0.2
		layer.set_instance_shader_parameter(&"layer", float(index))


func _hang_bands() -> void:
	if _band == null:
		var look: ShaderMaterial = ShaderMaterial.new()

		look.shader = BAND_SHADER
		look.set_shader_parameter(&"tint", TINT)
		_band = CylinderMesh.new()
		_band.top_radius = 1.0
		_band.bottom_radius = 1.0
		_band.height = 1.0
		_band.radial_segments = 32
		_band.rings = 1
		_band.cap_top = false
		_band.cap_bottom = false
		_band.material = look

	for band: Vector4 in BANDS:
		var part: MeshInstance3D = _part(_band, self)

		part.position.y = band.y
		part.rotation.x = band.z
		_bands.append(part)


func _part(mesh: Mesh, on: Node3D) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()

	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(part)

	return part
