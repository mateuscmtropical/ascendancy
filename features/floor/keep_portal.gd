class_name KeepPortal
extends Node3D
## A porta de luz que se abre no salão do trono quando Aldric cai (o dono, 31/12: "ao derrotar o
## boss, além do sinal de luz que ele emite, deveria ter um portal que ao entrar leva o personagem
## pra entrada da dungeon"). Só o que se vê e se ouve: quando ela abre, quando fecha e quem a
## atravessa é o KeepHalls que diz.
##
## Espera a festa do prêmio (BossTriumph) acabar: então o selo se desenha no chão, as brasas correm
## para o meio, um risco de luz desce, e ele se rasga numa porta de aro de ouro com a claridade de
## fora no fundo. Treze pedras do salão giram em volta, uma por cavaleiro que ele deixou ir. A porta
## vira devagar para quem a olha: de lado ela seria um fio. Números do Claude.

const VEIL: Shader = preload("res://art/shaders/portal_veil.gdshader")
const RIM: Shader = preload("res://art/shaders/portal_rim.gdshader")
const AURA: Shader = preload("res://art/shaders/portal_aura.gdshader")
const NOISE: Texture2D = preload("res://art/vfx/knight_power_noise.tres")
const STONE: Mesh = preload("res://art/vfx/debris/rock_chunk.tres")
const STONE_SKIN: Texture2D = preload("res://art/wilds/T_Boulder.png")
const OPEN_SOUND: AudioStream = preload("res://art/audio/portal_open.wav")
const HUM_SOUND: AudioStream = preload("res://art/audio/portal_hum.wav")
const CROSS_SOUND: AudioStream = preload("res://art/audio/portal_cross.wav")
const GOLD: Color = Color(1.0, 0.7, 0.3)
## Metade da largura e da altura do vão, a fundura da lente e a altura do meio dela.
const GAP: Vector3 = Vector3(1.12, 1.6, 0.09)
const MIDDLE: float = 1.74
## O aro, em partes do vão: de dentro e de fora.
const RIM_SPAN: Vector2 = Vector2(0.95, 1.09)
const AURA_REACH: Vector2 = Vector2(2.1, 1.95)
## O selo no chão: mais largo que o alcance de quem entra (KeepHalls.PORTAL_RADIUS).
const SEAL_METRES: float = 2.2
const SEAL_ENERGY: float = 1.5
## Segundos desde a queda dele: a festa acaba, o selo se desenha, a porta rasga.
const AFTER_TRIUMPH: float = 5.6
const DRAW_SECONDS: float = 1.5
const TEAR_SECONDS: float = 0.24
const WIDEN_SECONDS: float = 0.5
const CLOSE_SECONDS: float = 0.32
const LIGHT: float = 3.6
const LIGHT_REACH: float = 11.0
const FLASH: float = 15.0
const TURN_SPEED: float = 1.6
const STONES: int = 13
const STONE_METRES: Vector2 = Vector2(0.07, 0.2)
const STONE_RING: float = 1.34
const STONE_SPIN: float = 0.22
const MOTES: int = 46
const PULLED: int = 54
const PULL_RING: float = 2.4
const PULL_SECONDS: float = 0.7
const HUM_DB: float = -7.0
const VOICE_DB: float = 2.0
const VOICE_METRES: float = 9.0

## Para quem ela se vira.
var hero: Node3D
## Ela está ali, ainda que só o selo se desenhando.
var is_standing: bool = false
## A porta está aberta: quem entrar nela atravessa.
var is_open: bool = false

var _door: Node3D = Node3D.new()
var _seal: Node3D = seal_of(SEAL_METRES)
var _veil: MeshInstance3D
var _rim: MeshInstance3D
var _aura: MeshInstance3D
var _stones: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _light: OmniLight3D = OmniLight3D.new()
var _motes: CPUParticles3D
var _pulled: CPUParticles3D
var _hum: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _run: Tween
var _is_seen: bool = true
var _seconds: float = 0.0
var _flare: float = 0.0
var _wide: Vector2 = Vector2.ZERO


## Um aceso, para desenhar na carga da masmorra.
static func warm(host: Node3D) -> void:
	var sample: KeepPortal

	if host.has_node(^"PortalSample"):
		return

	sample = KeepPortal.new()
	EffectPrewarm.keep(sample, host)
	sample.name = "PortalSample"
	sample._stand_open()
	sample._pulled.emitting = true
	sample._hum.stop()


func _ready() -> void:
	name = "Portal"
	visible = false
	set_process(false)
	add_child(_seal)
	add_child(_door)
	_door.position.y = MIDDLE
	_hang_door()
	_scatter_stones()
	_light.light_color = GOLD
	_light.omni_range = LIGHT_REACH
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_door.add_child(_light)
	_motes = _rising()
	_pulled = _gathering()
	_hum.stream = HUM_SOUND
	_hum.bus = Destruction.SOUND_BUS
	_hum.volume_db = HUM_DB
	_hum.unit_size = VOICE_METRES * 0.5
	_door.add_child(_hum)
	_open_to(Vector2.ZERO)


func _process(delta: float) -> void:
	_seconds += delta
	_flare = move_toward(_flare, 0.0, delta * 2.2)

	for part: MeshInstance3D in [_veil, _rim, _aura]:
		part.set_instance_shader_parameter(&"flare", _flare)

	_place_stones()
	_face_hero(delta)


## Abre em spot. is_new: ele acabou de cair, e ela espera a festa; senão já está aberta.
func open(spot: Vector3, is_new: bool) -> void:
	global_position = spot
	is_standing = true
	is_open = false
	_vanish_unless_seen()
	_face_hero(INF)

	if _run != null:
		_run.kill()

	if not is_new:
		_stand_open()

		return

	_open_to(Vector2.ZERO)
	_draw_seal(0.0)
	_light.light_energy = 0.0
	_run = create_tween()
	_run.tween_interval(AFTER_TRIUMPH)
	_run.tween_callback(_begin_seal)
	_run.tween_method(_draw_seal, 0.0, 1.0, DRAW_SECONDS)
	_run.tween_callback(_tear)
	_run.tween_method(_open_to, Vector2(0.03, 0.0), Vector2(0.05, 1.06), TEAR_SECONDS)
	(
		_run
		. tween_method(_open_to, Vector2(0.05, 1.06), Vector2.ONE, WIDEN_SECONDS)
		. set_trans(Tween.TRANS_BACK)
		. set_ease(Tween.EASE_OUT)
	)
	_run.tween_callback(func() -> void: is_open = true)


## O chefe voltou ao trono: ela se fecha num risco e some.
func close() -> void:
	if not is_standing:
		return

	is_standing = false
	is_open = false
	_motes.emitting = false
	_pulled.emitting = false
	_hum.stop()

	if _run != null:
		_run.kill()

	_run = create_tween()
	_run.tween_method(_open_to, _wide, Vector2(0.02, 1.1), CLOSE_SECONDS).set_ease(Tween.EASE_IN)
	_run.parallel().tween_property(_light, "light_energy", 0.0, CLOSE_SECONDS)
	_run.parallel().tween_method(_draw_seal, 1.0, 0.0, CLOSE_SECONDS)
	_run.tween_callback(_vanish_unless_seen)


## Alguém entrou nela: ela se acende, com o som de quem passa.
func swallow() -> void:
	if not is_standing:
		return

	_flare = 0.35
	_flash_light()
	_play(CROSS_SOUND)


## O que restava de quem entrou chegou ao fundo dela (LightPassage): o clarão.
func drink() -> void:
	if not is_standing:
		return

	_flare = 1.0
	_flash_light()
	ShotBloom.burst(self, mouth(), _door.global_basis.z, GOLD, 1.5)
	get_tree().call_group(Destruction.SHAKE_GROUP, &"shake", 0.2)


## O meio do vão, no mundo.
func mouth() -> Vector3:
	return global_position + Vector3.UP * MIDDLE


## O selo que se desenha no chão: aqui e onde a porta deixa quem a atravessa (LightPassage).
static func seal_of(metres: float) -> Node3D:
	var seal: Node3D = Node3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	var ink: ShaderMaterial = MagicCircles.material_of(MagicCircles.Kind.SEAL).duplicate()

	ink.set_shader_parameter(&"energy", SEAL_ENERGY)
	ink.set_shader_parameter(&"ground_bias", 0.12)
	seal.position.y = 0.05
	seal.scale = Vector3.ONE * metres

	for index in MagicCircleStack.LAYER_LIFTS.size():
		var layer: MeshInstance3D = _part(plane, ink, seal)

		layer.position.y = MagicCircleStack.LAYER_LIFTS[index] * 0.2
		layer.set_instance_shader_parameter(&"layer", float(index))

	return seal


## share: quanto dele já se desenhou.
static func draw_seal(share: float, seal: Node3D) -> void:
	for layer: MeshInstance3D in seal.get_children():
		layer.set_instance_shader_parameter(&"progress", share)
		layer.set_instance_shader_parameter(&"fade", minf(share * 4.0, 1.0))


## O salão do trono está à vista.
func show_while(is_seen: bool) -> void:
	_is_seen = is_seen
	_vanish_unless_seen()


func _stand_open() -> void:
	is_open = true
	_draw_seal(1.0)
	_open_to(Vector2.ONE)
	_light.light_energy = LIGHT
	_motes.emitting = true
	_hum.play()


func _vanish_unless_seen() -> void:
	visible = is_standing and _is_seen
	set_process(visible)


func _begin_seal() -> void:
	_pulled.emitting = true
	_play(OPEN_SOUND)


## O risco desce: o clarão, a onda no chão, a poeira e o tremor.
func _tear() -> void:
	_pulled.emitting = false
	_motes.emitting = true
	_flare = 1.0
	_flash_light()
	_hum.play()
	ShotBloom.burst(self, _door.global_position, _door.global_basis.z, GOLD, 1.7)
	FallDust.burst(self, global_position, 1.5)
	get_tree().call_group(Destruction.SHAKE_GROUP, &"shake", 0.35)


func _flash_light() -> void:
	create_tween().tween_property(_light, "light_energy", LIGHT, 0.7).from(FLASH)


## O vão aberto desta parte da largura e da altura dele.
func _open_to(share: Vector2) -> void:
	_wide = share
	_door.visible = share.y > 0.001
	_veil.scale = Vector3(GAP.x * maxf(share.x, 0.01), GAP.y * maxf(share.y, 0.01), GAP.z)
	# O aro nasce deitado (TorusMesh): o z dele é a altura da porta.
	_rim.scale = Vector3(GAP.x * maxf(share.x, 0.03), GAP.x, GAP.y * maxf(share.y, 0.01))
	_aura.scale = Vector3(
		GAP.x * AURA_REACH.x * maxf(share.x, 0.05), GAP.y * AURA_REACH.y * maxf(share.y, 0.01), 1.0
	)


func _draw_seal(share: float) -> void:
	draw_seal(share, _seal)


func _face_hero(delta: float) -> void:
	if hero == null or not is_inside_tree():
		return

	var way: Vector3 = hero.global_position - global_position
	var most: float = PI if delta == INF else TURN_SPEED * delta

	# Quem está em cima do selo já vai entrar: ela não gira na cara dele.
	if Vector2(way.x, way.z).length() < SEAL_METRES * 0.5:
		return

	_door.global_rotation.y = rotate_toward(
		_door.global_rotation.y, _nearest_side(atan2(way.x, way.z)), most
	)


## Os dois lados dela são iguais: vira para o que estiver mais perto.
func _nearest_side(yaw: float) -> float:
	var back: float = yaw + PI
	var now: float = _door.global_rotation.y

	return yaw if absf(angle_difference(now, yaw)) <= absf(angle_difference(now, back)) else back


func _hang_door() -> void:
	var lens: SphereMesh = SphereMesh.new()
	var ring: TorusMesh = TorusMesh.new()
	var fire: ShaderMaterial = _look(AURA)

	lens.radial_segments = 48
	lens.rings = 20
	lens.radius = 1.0
	lens.height = 2.0
	ring.inner_radius = RIM_SPAN.x
	ring.outer_radius = RIM_SPAN.y
	ring.rings = 72
	ring.ring_segments = 10
	fire.set_shader_parameter(&"reach", AURA_REACH)
	fire.render_priority = 1
	_veil = _part(lens, _look(VEIL), _door)
	_rim = _part(ring, _look(RIM), _door)
	_rim.rotation.x = PI * 0.5
	_aura = _part(QuadMesh.new(), fire, _door)
	(_aura.mesh as QuadMesh).size = Vector2.ONE * 2.0


static func _part(mesh: Mesh, look: Material, on: Node3D) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()

	part.mesh = mesh
	part.material_override = look
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.extra_cull_margin = 0.5
	on.add_child(part)

	return part


static func _look(shader: Shader) -> ShaderMaterial:
	var look: ShaderMaterial = ShaderMaterial.new()

	look.shader = shader
	look.set_shader_parameter(&"noise_texture", NOISE)

	return look


func _scatter_stones() -> void:
	var look: StandardMaterial3D = StandardMaterial3D.new()

	look.albedo_texture = STONE_SKIN
	look.albedo_color = Color(0.62, 0.6, 0.62)
	look.roughness = 0.95
	_stones.multimesh = MultiMesh.new()
	_stones.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_stones.multimesh.mesh = STONE
	_stones.multimesh.instance_count = STONES
	_stones.material_override = look
	_stones.custom_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
	_door.add_child(_stones)


## As pedras dão a volta por fora do aro, cada uma rodando em si.
func _place_stones() -> void:
	for index in STONES:
		var own: float = fposmod(index * 0.618, 1.0)
		var turn: float = TAU * index / STONES + _seconds * STONE_SPIN
		var ring: float = STONE_RING + 0.1 * sin(_seconds * 0.9 + own * TAU) + own * 0.12
		var at: Vector3 = Vector3(
			cos(turn) * GAP.x * ring * _wide.x,
			sin(turn) * GAP.y * (ring - 0.08) * _wide.y,
			0.16 * sin(turn * 2.0 + own * TAU)
		)
		var tumbled: Basis = Basis(
			Vector3(own, 1.0 - own, 0.4).normalized(), _seconds * (0.5 + own) + own * TAU
		)

		_stones.multimesh.set_instance_transform(
			index,
			Transform3D(
				tumbled.scaled(Vector3.ONE * lerpf(STONE_METRES.x, STONE_METRES.y, own * own)), at
			)
		)


## Fagulhas que sobem do selo.
func _rising() -> CPUParticles3D:
	var motes: CPUParticles3D = _loose_motes(MOTES, 2.6, 0.075)

	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	motes.emission_ring_axis = Vector3.UP
	motes.emission_ring_radius = SEAL_METRES * 0.95
	motes.emission_ring_inner_radius = SEAL_METRES * 0.4
	motes.emission_ring_height = 0.1
	motes.direction = Vector3.UP
	motes.spread = 12.0
	motes.initial_velocity_min = 0.5
	motes.initial_velocity_max = 1.5
	motes.gravity = Vector3.UP * 0.12

	return motes


## As que correm para o meio antes de ela rasgar.
func _gathering() -> CPUParticles3D:
	var grains: CPUParticles3D = _loose_motes(PULLED, PULL_SECONDS, 0.11)

	grains.position.y = MIDDLE
	grains.local_coords = true
	grains.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	grains.emission_sphere_radius = PULL_RING
	grains.initial_velocity_min = 0.0
	grains.initial_velocity_max = 0.0
	grains.gravity = Vector3.ZERO
	grains.radial_accel_min = -2.0 * PULL_RING / PULL_SECONDS ** 2.0
	grains.radial_accel_max = grains.radial_accel_min * 0.85

	return grains


func _loose_motes(amount: int, seconds: float, metres: float) -> CPUParticles3D:
	var motes: CPUParticles3D = ShotBloom.motes(GOLD, amount, seconds, metres)

	motes.one_shot = false
	motes.explosiveness = 0.0
	motes.emitting = false
	add_child(motes)

	return motes


func _play(sound: AudioStream) -> void:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	voice.stream = sound
	voice.bus = Destruction.SOUND_BUS
	voice.volume_db = VOICE_DB
	voice.unit_size = VOICE_METRES
	voice.finished.connect(voice.queue_free)
	_door.add_child(voice)
	voice.play()
