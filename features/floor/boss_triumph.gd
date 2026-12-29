class_name BossTriumph
extends Node3D
## O que acontece quando um chefe cai (pedido do dono, 28/12: "deveria subir um fecho de luz pro céu
## por alguns segundos, e o drop com um som de conquista, junto do som de derrotar um boss").
## Em ordem: o tempo quase para no último golpe; o som da queda, com as vozes escuras; o facho
## sobe até o céu e as vozes abrem; o prêmio aparece nele, girando, com o som de conquista e o
## brilho da raridade; e cada coisa voa para o herói com um tinido, cada um mais agudo que o
## anterior. O que se pesquisou: o clangor, o facho e a cor do lendário de Diablo III; a faixa e a
## pausa de Elden Ring depois do chefe; uma coisa de cada vez, para cada uma ser ouvida. Só desenho
## e som: o prêmio já está na bolsa quando isto começa. Tempos e tamanhos são números do Claude,
## dono não escolheu.

## O facho subiu.
signal lit
## O prêmio apareceu: a barra e o canto da tela já podem dizer o nome dele.
signal prized
signal over

const BEAM: Shader = preload("res://art/shaders/boss_beam.gdshader")
const HALO: Shader = preload("res://art/shaders/boss_halo.gdshader")
const RIM: Shader = preload("res://art/shaders/boss_rim.gdshader")
const FALLEN_SOUND: AudioStream = preload("res://art/audio/boss/boss_fallen.wav")
const PRIZE_SOUND: AudioStream = preload("res://art/audio/boss/boss_prize.wav")
const TAKEN_SOUND: AudioStream = preload("res://art/audio/boss/boss_prize_taken.wav")
const BUS: StringName = &"Effects"
const GOLD: Color = Color(1.0, 0.72, 0.32)
## Segundos desde a queda: o facho sobe, o prêmio aparece, voa, o facho começa a afinar, acabou.
const BEAM_AFTER: float = 0.75
const PRIZE_AFTER: float = 2.1
const TAKE_AFTER: float = 5.2
const FADE_AFTER: float = 6.2
const LIFE_SECONDS: float = 8.4
## O último golpe em câmera lenta, em segundos de verdade e quanto o tempo anda.
const SLOW_SECONDS: float = 0.55
const SLOW_SCALE: float = 0.3
const BEAM_SIZE: Vector2 = Vector2(8.0, 220.0)
const RISE_SECONDS: float = 0.42
const HALO_RADIUS: float = 7.0
const WAVE_SECONDS: float = 0.9
const LIGHT_RANGE: float = 17.0
const LIGHT_ENERGY: float = 5.0
const FLASH_ENERGY: float = 13.0
const LIGHT_HEIGHT: float = 2.4
## O prêmio: até onde sobe (por cima do corpo do chefe e da cabeça do herói), quanto fica do lado de
## cá do facho, para se recortar na luz em vez de sumir nela, o maior lado dele, e as outras coisas
## em volta.
const PRIZE_HEIGHT: float = 2.9
const PRIZE_NEAR: float = 1.2
const PRIZE_METRES: float = 1.9
## Quanto sobra do facho enquanto o prêmio está à vista.
const BEAM_BEHIND: float = 0.6
const PRIZE_TURN: float = 1.5
const PRIZE_TILT: float = 0.32
const APPEAR_SECONDS: float = 0.55
const RING_METRES: float = 1.05
const MOST_AROUND: int = 6
const FLIGHT_SECONDS: float = 0.5
const FLIGHT_GAP: float = 0.13
const CHEST: float = 1.1
const PITCH_STEP: float = 1.1224620483
const RARITY_COLORS: Dictionary[int, Color] = {
	1: Color(0.86, 0.88, 0.92),
	2: Color(0.35, 0.95, 0.55),
	3: Color(0.32, 0.62, 1.0),
	4: Color(0.72, 0.38, 1.0),
	5: Color(1.0, 0.58, 0.18),
}

static var _noise: NoiseTexture2D

var hero: Node3D
## O que ele deu, o mais importante primeiro.
var prizes: Array[StringName] = []

var _beam: ShaderMaterial = ShaderMaterial.new()
var _halo: ShaderMaterial = ShaderMaterial.new()
var _light: OmniLight3D = OmniLight3D.new()
## O que voa para o herói: o prêmio e, depois dele, as luzes das outras coisas.
var _things: Array[Node3D] = []
var _seconds: float = 0.0
var _slowed: bool = false
var _is_sample: bool = false
var _script: Array[Array] = []


## A festa no lugar at, para o herói who, com o que o chefe deu.
static func raise(world: Node, at: Vector3, who: Node3D, given: Array) -> BossTriumph:
	var triumph: BossTriumph = BossTriumph.new()

	triumph.hero = who
	triumph.prizes.assign(given)
	triumph.top_level = true
	triumph.position = at
	world.add_child(triumph)

	return triumph


## Desenhado uma vez na carga (EffectPrewarm): sem isto a vitória engasgava. Um só por herói, que
## o mundo tem oito chefes.
static func warm(host: Node3D) -> void:
	var sample: BossTriumph = BossTriumph.new()

	if host.has_node(^"TriumphSample"):
		sample.free()

		return

	sample.name = "TriumphSample"
	sample._is_sample = true
	EffectPrewarm.keep(sample, host)


static func color_of(item: StringName) -> Color:
	return RARITY_COLORS.get(ItemCatalog.info(item).get("rarity", 1), GOLD)


func _ready() -> void:
	_build()

	if _is_sample:
		set_process(false)

		return

	_script = [
		[BEAM_AFTER, _light_up],
		[PRIZE_AFTER, _show_prize],
		[TAKE_AFTER, _take],
		[FADE_AFTER, _burn_out],
		[LIFE_SECONDS, _end],
	]
	_play(FALLEN_SOUND, 0.0)


func _process(delta: float) -> void:
	_seconds += delta

	# A parada do próprio golpe (HitStop) primeiro; a câmera lenta vem dela.
	if not _slowed and not HitStop.is_stopped():
		_slowed = true
		HitStop.stop(get_tree(), SLOW_SECONDS, 0.0, SLOW_SCALE)

	for index in _things.size():
		if is_instance_valid(_things[index]):
			_spin(_things[index], index, delta)

	while not _script.is_empty() and _seconds >= _script[0][0]:
		(_script.pop_front()[1] as Callable).call()


func _build() -> void:
	var sheet: MeshInstance3D = MeshInstance3D.new()
	var box: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	var volume: BoxMesh = BoxMesh.new()

	quad.size = BEAM_SIZE
	_beam.shader = BEAM
	_beam.set_shader_parameter(&"noise", _streaks())
	_beam.set_shader_parameter(&"height", BEAM_SIZE.y)
	_beam.set_shader_parameter(&"half_width", BEAM_SIZE.x * 0.5)
	sheet.mesh = quad
	sheet.position.y = BEAM_SIZE.y * 0.5
	sheet.extra_cull_margin = BEAM_SIZE.x
	_dress(sheet, _beam)
	volume.size = Vector3(HALO_RADIUS * 2.0, 2.4, HALO_RADIUS * 2.0)
	_halo.shader = HALO
	_halo.set_shader_parameter(&"radius", HALO_RADIUS)
	box.mesh = volume
	_dress(box, _halo)
	_light.light_color = GOLD
	_light.omni_range = LIGHT_RANGE
	_light.light_energy = 0.0
	_light.position.y = LIGHT_HEIGHT
	add_child(_light)


func _dress(part: MeshInstance3D, look: Material) -> void:
	part.material_override = look
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)


## O facho sai do chão de uma vez, com o clarão, a onda e as fagulhas.
func _light_up() -> void:
	var run: Tween = create_tween().set_parallel()

	run.tween_method(_set_beam.bind(&"rise"), 0.0, 1.0, RISE_SECONDS).set_ease(Tween.EASE_IN)
	run.tween_method(_set_beam.bind(&"strength"), 1.9, 1.0, 1.1)
	run.tween_method(_set_halo.bind(&"strength"), 2.2, 1.0, 1.1)
	run.tween_method(_set_halo.bind(&"wave"), 0.02, 1.0, WAVE_SECONDS).set_ease(Tween.EASE_OUT)
	run.tween_property(_light, "light_energy", LIGHT_ENERGY, 0.9).from(FLASH_ENERGY)
	add_child(_climbing_sparks())
	add_child(_drifting_motes())
	ShotBloom.burst(self, global_position + Vector3.UP * 0.5, Vector3.UP, GOLD, 1.6)
	get_tree().call_group(Destruction.SHAKE_GROUP, &"shake", 0.45)
	lit.emit()


func _show_prize() -> void:
	var around: Array = prizes.slice(1, 1 + MOST_AROUND)

	prized.emit()

	if prizes.is_empty():
		return

	_play(PRIZE_SOUND, 1.0)
	create_tween().tween_method(_set_beam.bind(&"strength"), 1.0, BEAM_BEHIND, APPEAR_SECONDS)
	_things.append(_prize_of(prizes[0]))
	_things.append_array(around.map(_spark_of))
	ShotBloom.burst(
		self,
		global_position + Vector3.UP * PRIZE_HEIGHT + _nearer() * PRIZE_NEAR,
		Vector3.UP,
		color_of(prizes[0]),
		1.3,
		ShotBloom.Kind.MAGIC
	)

	for thing in _things:
		thing.scale = Vector3.ONE * 0.01
		add_child(thing)
		thing.create_tween().tween_property(thing, "scale", Vector3.ONE, APPEAR_SECONDS).set_trans(
			Tween.TRANS_BACK
		)


## O prêmio gira no meio do facho; as outras coisas, em volta dele.
func _spin(thing: Node3D, index: int, delta: float) -> void:
	var angle: float = TAU * index / maxf(_things.size() - 1, 1.0) + _seconds * 0.9
	var bob: float = 0.07 * sin(_seconds * 2.1 + index)

	if thing.has_meta(&"flying"):
		return

	thing.rotate_y(PRIZE_TURN * delta)
	thing.position = Vector3.UP * (PRIZE_HEIGHT + bob) + _nearer() * PRIZE_NEAR

	if index > 0:
		thing.position += Vector3(cos(angle), 0.35 * sin(angle * 2.0), sin(angle)) * RING_METRES


## Do facho para o lado de quem olha.
func _nearer() -> Vector3:
	var lens: Camera3D = get_viewport().get_camera_3d()

	if lens == null:
		return Vector3.ZERO

	return ((lens.global_position - global_position) * Vector3(1.0, 0.0, 1.0)).normalized()


## Uma coisa de cada vez vai para o herói.
func _take() -> void:
	for index in _things.size():
		var run: Tween = _things[index].create_tween()

		run.tween_interval(FLIGHT_GAP * index)
		run.tween_callback(_fly.bind(_things[index], index))


func _fly(thing: Node3D, index: int) -> void:
	var from: Vector3 = thing.global_position
	var run: Tween = thing.create_tween().set_parallel()

	thing.set_meta(&"flying", true)
	(
		run
		. tween_method(_carry.bind(thing, from), 0.0, 1.0, FLIGHT_SECONDS)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN)
	)
	run.tween_property(thing, "scale", Vector3.ONE * 0.12, FLIGHT_SECONDS).set_ease(Tween.EASE_IN)
	run.chain().tween_callback(_arrive.bind(thing, index))


func _carry(share: float, thing: Node3D, from: Vector3) -> void:
	var goal: Vector3 = from

	if is_instance_valid(hero):
		goal = hero.global_position + Vector3.UP * CHEST

	thing.global_position = from.lerp(goal, share) + Vector3.UP * sin(share * PI) * 0.9


func _arrive(thing: Node3D, index: int) -> void:
	var item: StringName = prizes[index]

	_play(TAKEN_SOUND, -4.0, pow(PITCH_STEP, minf(index, MOST_AROUND)))
	ShotBloom.burst(self, thing.global_position, Vector3.UP, color_of(item), 0.6)
	thing.queue_free()


func _burn_out() -> void:
	var run: Tween = create_tween().set_parallel()
	var seconds: float = LIFE_SECONDS - FADE_AFTER - 0.1
	var left: float = 1.0 if prizes.is_empty() else BEAM_BEHIND

	_things.clear()
	run.tween_method(_set_beam.bind(&"thin"), 0.0, 1.0, seconds * 0.8).set_trans(Tween.TRANS_SINE)
	run.tween_method(_set_beam.bind(&"strength"), left, 0.0, seconds).set_ease(Tween.EASE_IN)
	run.tween_method(_set_halo.bind(&"strength"), 1.0, 0.0, seconds)
	run.tween_property(_light, "light_energy", 0.0, seconds)

	for emitter: CPUParticles3D in find_children("*", "CPUParticles3D", false, false):
		emitter.emitting = false


func _end() -> void:
	over.emit()
	queue_free()


func _set_beam(value: float, what: StringName) -> void:
	_beam.set_shader_parameter(what, value)


func _set_halo(value: float, what: StringName) -> void:
	_halo.set_shader_parameter(what, value)


func _play(sound: AudioStream, volume_db: float, pitch: float = 1.0) -> void:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()

	player.stream = sound
	player.bus = BUS
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.autoplay = true
	player.finished.connect(player.queue_free)
	add_child(player)


## O modelo do prêmio, em pé e do tamanho que se vê de longe, com a beira acesa na cor da raridade.
func _prize_of(item: StringName) -> Node3D:
	var holder: Node3D = Node3D.new()
	var path: String = ItemCatalog.info(item).get("model", "")
	var tint: Color = color_of(item)

	holder.add_child(ShotBloom.flare(tint, 2.3, 0.75))

	if path.is_empty():
		return holder

	var model: Node3D = (load(path) as PackedScene).instantiate()
	var box: AABB = _box_of(model)
	var rim: ShaderMaterial = ShaderMaterial.new()
	var lean: Basis = Basis(Vector3.FORWARD, PRIZE_TILT)
	var long: int = box.size.max_axis_index()

	if long == Vector3.AXIS_X:
		lean *= Basis(Vector3.BACK, PI * 0.5)
	elif long == Vector3.AXIS_Z:
		lean *= Basis(Vector3.RIGHT, -PI * 0.5)

	rim.shader = RIM
	rim.set_shader_parameter(&"color", tint)
	rim.set_shader_parameter(&"strength", 1.0)
	rim.set_shader_parameter(&"sharpness", 2.2)
	rim.set_shader_parameter(&"fill", 0.05)

	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.material_overlay = rim

	model.transform = Transform3D(lean, Vector3.ZERO).scaled_local(
		Vector3.ONE * PRIZE_METRES / maxf(box.size[long], 0.01)
	)
	model.position = -(model.transform * box.get_center())
	holder.add_child(model)

	return holder


func _spark_of(item: StringName) -> Node3D:
	var holder: Node3D = Node3D.new()

	holder.add_child(ShotBloom.flare(color_of(item), 0.85, 0.6))

	return holder


static func _box_of(model: Node3D) -> AABB:
	var whole: AABB = AABB()

	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var place: Transform3D = part.transform
		var above: Node = part.get_parent()

		while above != model and above is Node3D:
			place = (above as Node3D).transform * place
			above = above.get_parent()

		whole = (
			place * part.get_aabb()
			if whole.size == Vector3.ZERO
			else whole.merge(place * part.get_aabb())
		)

	return whole


## Riscos de luz que sobem depressa rente ao facho.
func _climbing_sparks() -> CPUParticles3D:
	var sparks: CPUParticles3D = HitSparks._emitter(
		64, 1.3, ShotBloom._glowing(&"streak", GOLD, ShotBloom.STREAK_GLOW, false)
	)

	sparks.mesh = HitSparks._streak()
	sparks.particle_flag_align_y = true
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	sparks.emission_ring_axis = Vector3.UP
	sparks.emission_ring_radius = 1.7
	sparks.emission_ring_inner_radius = 0.4
	sparks.emission_ring_height = 0.3
	sparks.direction = Vector3.UP
	sparks.spread = 3.0
	sparks.initial_velocity_min = 5.0
	sparks.initial_velocity_max = 15.0
	sparks.gravity = Vector3.UP * 4.0
	sparks.scale_amount_min = 0.6
	sparks.scale_amount_max = 1.8
	sparks.scale_amount_curve = HitSparks._fading(1.0, 0.0)
	sparks.color_ramp = HitSparks._thinning()
	sparks.one_shot = false
	sparks.explosiveness = 0.0
	sparks.lifetime_randomness = 0.5

	return sparks


## Poeira de luz que fica no ar em volta e sobe devagar.
func _drifting_motes() -> CPUParticles3D:
	var motes: CPUParticles3D = ShotBloom.motes(GOLD, 120, 3.4, 0.1)

	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	motes.emission_ring_axis = Vector3.UP
	motes.emission_ring_radius = 5.5
	motes.emission_ring_inner_radius = 0.6
	motes.emission_ring_height = 1.2
	motes.position.y = 0.7
	motes.direction = Vector3.UP
	motes.spread = 25.0
	motes.initial_velocity_min = 0.3
	motes.initial_velocity_max = 1.6
	motes.gravity = Vector3.UP * 0.35
	motes.one_shot = false
	motes.explosiveness = 0.0
	motes.lifetime_randomness = 0.4
	motes.preprocess = 0.6

	return motes


static func _streaks() -> NoiseTexture2D:
	if _noise == null:
		var grain: FastNoiseLite = FastNoiseLite.new()

		grain.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		grain.frequency = 0.018
		grain.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.noise = grain

	return _noise
