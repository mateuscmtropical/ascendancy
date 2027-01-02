class_name LightPassage
extends Node3D
## A magia que leva o herói da porta de luz (KeepPortal) ao degrau do portão. O dono, 01/01: "o
## portal eu curti, só achei que faltou efeitos tanto pra entrar no portal quanto na hora que o
## personagem aparece teleportado, parece que ele só deu spawn, e não que teve uma magia que levou
## ele ali".
##
## Na ida, a luz da porta se fecha sobre ele enquanto ele entra, o corpo se desfaz em fios que ela
## bebe, e o clarão enche a tela. Na volta, no degrau: o mesmo selo se queima no chão, um facho
## desce do céu, os fios descem por ele e refazem o corpo no ar, a luz se apaga dos pés à cabeça,
## e ele cai de pé, com a onda e a poeira. Quem enche a tela e muda o herói de lugar é o KeepDoor.
## Referências: os fios de luz da graça de Elden Ring, o facho e a runa queimada no chão da Bifrost,
## o corpo que se junta em luz dos teleportes de Genshin. Números do Claude.

## Emitido ao fim da chegada no degrau, depois do clarão, do pouso e de a luz se apagar.
signal arrived

enum Step { NONE, LEAVING, AWAY, COMING, FALLING }

const BEAM: Shader = preload("res://art/shaders/boss_beam.gdshader")
const ARRIVE_SOUND: AudioStream = preload("res://art/audio/portal_arrive.wav")
const GOLD: Color = Color(1.0, 0.7, 0.3)
## A tela, no meio do caminho.
const GLARE: Color = Color(1.0, 0.95, 0.82)
## Segundos desde que ele entra: coberto de luz; bebido pela porta; e quando a tela começa a encher.
const COVER_SECONDS: float = 0.34
const DRINK_SECONDS: float = 0.62
const FILL_AFTER: float = 0.5
## A que distância do meio da porta ele para, e o quanto a câmera chega perto.
const BEFORE_THE_DOOR: float = 0.5
const CLOSER: float = 1.3
const TURN_SPEED: float = 4.0
## Segundos desde que ele chega: o selo, o facho, os fios descem, ele está inteiro, e cai.
const SEAL_SECONDS: float = 0.5
const BEAM_AFTER: float = 0.12
const BEAM_SECONDS: float = 0.26
const THREADS_AFTER: float = 0.5
const THREADS_SECONDS: float = 0.62
const HANG_SECONDS: float = 0.14
const BURN_SECONDS: float = 0.75
const FADE_SECONDS: float = 1.1
## O quanto o selo gira para a fechadura dele ficar em pé para quem o vê das costas do herói.
const SEAL_TURN: float = PI / 2.0
## De que altura ele cai, e de onde descem os fios (m acima do chão).
const HOVER: float = 0.7
const SKY: float = 7.5
const BEAM_SIZE: Vector2 = Vector2(6.0, 90.0)
const LIGHT: float = 4.2
const FLASH: float = 15.0
const LIGHT_REACH: float = 12.0
const LIGHT_HEIGHT: float = 1.9
const GATHERED: int = 90
const SHED: int = 70
const SHAKE: float = 0.3
const VOICE_DB: float = 1.0
const VOICE_METRES: float = 9.0
const CHEST: Vector3 = Vector3(0.0, 1.15, 0.0)

var step: Step = Step.NONE

var _hero: PlayerController
var _portal: KeepPortal
var _body: BodyOfLight = BodyOfLight.new()
var _seal: Node3D
var _beam: ShaderMaterial = ShaderMaterial.new()
var _pillar: MeshInstance3D = MeshInstance3D.new()
var _light: OmniLight3D = OmniLight3D.new()
var _run: Tween
var _seconds_falling: float = 0.0


## Um aceso, para desenhar na carga da masmorra.
static func warm(host: Node3D) -> void:
	var sample: LightPassage
	var figure: MeshInstance3D = MeshInstance3D.new()
	var threads: MeshInstance3D = MeshInstance3D.new()

	if host.has_node(^"PassageSample"):
		return

	sample = LightPassage.new()
	EffectPrewarm.keep(sample, host)
	# Solto do pai ele ficava na origem do mundo, longe da vista de quem carrega.
	sample.top_level = false
	sample.transform = Transform3D(
		Basis.from_scale(Vector3.ONE * EffectPrewarm.SCALE), Vector3.DOWN * EffectPrewarm.DEPTH
	)
	sample.name = "PassageSample"
	sample._show_place(true)
	figure.mesh = SphereMesh.new()
	figure.material_overlay = sample._body._skin
	threads.mesh = figure.mesh
	threads.material_override = LightThreads.ink()
	sample.add_child(figure)
	sample.add_child(threads)


func _ready() -> void:
	name = "LightPassage"
	top_level = true
	# O facho se vira para a câmera pelos eixos do mundo, e o nó guardaria o giro do portão.
	global_transform = Transform3D.IDENTITY
	_seal = KeepPortal.seal_of(KeepPortal.SEAL_METRES)
	_raise_pillar()
	_light.light_color = GOLD
	_light.omni_range = LIGHT_REACH
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.position.y = LIGHT_HEIGHT

	for part: Node3D in [_seal, _pillar, _light, _body]:
		add_child(part)

	_show_place(false)
	set_physics_process(false)


func _exit_tree() -> void:
	if step != Step.NONE:
		_let_go()


func _physics_process(delta: float) -> void:
	if step == Step.LEAVING:
		_camera().look_toward(_portal.mouth(), -0.2, 0.05, TURN_SPEED * delta)

		return

	_seconds_falling += delta

	if step == Step.FALLING and (_hero.is_on_floor() or _seconds_falling > 1.0):
		_land()


## Ele entrou na porta.
func depart(hero: PlayerController, portal: KeepPortal) -> void:
	var from: Vector3 = hero.global_position
	var ahead: Vector3 = (portal.mouth() - from) * Vector3(1.0, 0.0, 1.0)
	var before: Vector3 = ahead - ahead.normalized() * BEFORE_THE_DOOR

	_hero = hero
	_portal = portal
	step = Step.LEAVING
	global_position = from
	_hold_hero()
	_body.wear(_combat().model)
	portal.swallow()
	set_physics_process(true)
	_physics_tween().tween_property(_camera(), "pull_in", CLOSER, COVER_SECONDS + DRINK_SECONDS)
	_run = _physics_tween()
	_run.tween_method(_cover_from_the_door, 0.0, 1.0, COVER_SECONDS)
	(
		_run
		. parallel()
		. tween_property(hero, "global_position", from + before, COVER_SECONDS * 1.2)
		. set_ease(Tween.EASE_OUT)
	)
	_run.tween_callback(_come_apart)
	_run.tween_method(_draw_into_the_door, 0.0, 1.0, DRINK_SECONDS).set_ease(Tween.EASE_IN)
	_run.parallel().tween_callback(portal.drink).set_delay(DRINK_SECONDS * 0.45)
	_run.tween_callback(func() -> void: step = Step.AWAY)


## O KeepDoor já o pôs no degrau, com a tela cheia de luz.
func arrive(spot: Vector3) -> void:
	var sky: Vector3 = spot + Vector3.UP * SKY

	if _run != null:
		_run.kill()

	step = Step.COMING
	global_position = spot
	_hero.global_position = spot + Vector3.UP * HOVER
	_hero.reset_physics_interpolation()
	_camera().pull_in = 0.0
	_combat().model.play_animation(
		PlayerController.ANIMATION_BY_STANCE[PlayerController.Stance.AIRBORNE]
	)
	_show_place(true)
	_seal.rotation.y = _combat().model.global_rotation.y + SEAL_TURN
	_play(ARRIVE_SOUND)
	_run = _physics_tween()
	_run.tween_method(KeepPortal.draw_seal.bind(_seal), 0.0, 1.0, SEAL_SECONDS)
	_run.parallel().tween_callback(_strike_down).set_delay(BEAM_AFTER)
	_run.parallel().tween_callback(_come_apart).set_delay(THREADS_AFTER - 0.05)
	(
		_run
		. parallel()
		. tween_method(_body.draw_threads.bind(sky), 1.0, 0.0, THREADS_SECONDS)
		. set_delay(THREADS_AFTER)
		. set_ease(Tween.EASE_OUT)
	)
	_run.tween_callback(_come_together)
	_run.tween_interval(HANG_SECONDS)
	_run.tween_callback(_drop)


func is_running() -> bool:
	return step != Step.NONE


func _hold_hero() -> void:
	_combat().let_go_of_the_fight()
	_combat().dodge.cut_short()
	_hero.velocity = Vector3.ZERO
	_hero.is_input_enabled = false
	_hero.set_physics_process(false)


func _cover_from_the_door(share: float) -> void:
	_body.cover(share, _portal.mouth())


func _come_apart() -> void:
	_body.come_apart()
	_body.draw_threads(0.0 if step == Step.LEAVING else 1.0, _mouth())

	if step == Step.LEAVING:
		_shed(_hero.global_position + CHEST, GATHERED, 1.6)


func _draw_into_the_door(share: float) -> void:
	_body.draw_threads(share, _portal.mouth())


func _mouth() -> Vector3:
	return _portal.mouth() if step == Step.LEAVING else global_position + Vector3.UP * SKY


## O facho bate no selo.
func _strike_down() -> void:
	var fall: Tween = _physics_tween().set_parallel()

	fall.tween_method(_set_beam.bind(&"rise"), 0.0, 1.0, BEAM_SECONDS).set_ease(Tween.EASE_IN)
	fall.tween_method(_set_beam.bind(&"strength"), 1.7, 1.0, 0.7)
	fall.tween_property(_light, "light_energy", LIGHT, 0.8).from(FLASH)
	get_tree().call_group(Destruction.SHAKE_GROUP, &"shake", SHAKE)


## Inteiro outra vez, ainda todo luz, que se apaga dos pés à cabeça.
func _come_together() -> void:
	var burn: Tween = _physics_tween()

	_body.cover(1.0, _body.head())
	_body.come_together()
	_shed(_hero.global_position + CHEST, SHED, 2.4)
	ShotBloom.burst(self, _hero.global_position + CHEST, Vector3.UP, GOLD, 1.2)
	burn.tween_method(_burn_off, 1.0, 0.0, BURN_SECONDS)
	create_tween().tween_property(_light, "light_energy", LIGHT, 0.5).from(FLASH * 0.7)


func _burn_off(share: float) -> void:
	_body.cover(share, _body.head())


func _drop() -> void:
	step = Step.FALLING
	_seconds_falling = 0.0
	_hero.is_input_enabled = true
	_hero.set_physics_process(true)
	_hero.replay_stance()


## Os pés no chão: a onda e a poeira, e o lugar se apaga.
func _land() -> void:
	var fade: Tween = _physics_tween().set_parallel()

	set_physics_process(false)
	FallDust.burst(self, global_position, 1.5)
	ShotBloom.burst(self, global_position + Vector3.UP * 0.12, Vector3.UP, GOLD, 1.5)
	get_tree().call_group(Destruction.SHAKE_GROUP, &"shake", SHAKE * 0.6)
	fade.tween_method(_set_beam.bind(&"thin"), 0.0, 1.0, FADE_SECONDS * 0.7)
	fade.tween_method(_set_beam.bind(&"strength"), 1.0, 0.0, FADE_SECONDS)
	fade.tween_method(KeepPortal.draw_seal.bind(_seal), 1.0, 0.0, FADE_SECONDS).set_delay(0.5)
	fade.tween_property(_light, "light_energy", 0.0, FADE_SECONDS)
	fade.chain().tween_callback(_finish_arrival)


func _finish_arrival() -> void:
	_let_go()
	arrived.emit()


func _let_go() -> void:
	step = Step.NONE
	set_physics_process(false)
	_show_place(false)
	_body.give_back()

	if _run != null:
		_run.kill()

	if is_instance_valid(_hero):
		_hero.is_input_enabled = true
		_hero.set_physics_process(true)


func _show_place(is_shown: bool) -> void:
	for part: Node3D in [_seal, _pillar, _light]:
		part.visible = is_shown

	KeepPortal.draw_seal(0.0, _seal)
	_light.light_energy = 0.0

	for what: StringName in [&"rise", &"strength", &"thin"]:
		_set_beam(0.0, what)


## Fagulhas que saem do corpo para todo lado e ficam no ar.
func _shed(from: Vector3, amount: int, speed: float) -> void:
	var grains: CPUParticles3D = ShotBloom.motes(GOLD, amount, 1.5, 0.085)

	grains.one_shot = true
	grains.explosiveness = 0.85
	grains.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	grains.emission_box_extents = Vector3(0.28, 0.75, 0.28)
	grains.direction = Vector3.UP
	grains.spread = 180.0
	grains.initial_velocity_min = speed * 0.15
	grains.initial_velocity_max = speed
	grains.damping_min = speed * 0.6
	grains.damping_max = speed * 0.9
	grains.gravity = Vector3.UP * 0.5
	grains.top_level = true
	grains.position = from
	grains.emitting = true
	add_child(grains)
	grains.finished.connect(grains.queue_free)


func _raise_pillar() -> void:
	var sheet: QuadMesh = QuadMesh.new()

	sheet.size = BEAM_SIZE
	_beam.shader = BEAM
	_beam.set_shader_parameter(&"noise", BodyOfLight.NOISE)
	_beam.set_shader_parameter(&"height", BEAM_SIZE.y)
	_beam.set_shader_parameter(&"half_width", BEAM_SIZE.x * 0.5)
	_pillar.mesh = sheet
	_pillar.material_override = _beam
	_pillar.position.y = BEAM_SIZE.y * 0.5
	_pillar.extra_cull_margin = BEAM_SIZE.x
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _set_beam(value: float, what: StringName) -> void:
	_beam.set_shader_parameter(what, value)


func _play(sound: AudioStream) -> void:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	voice.stream = sound
	voice.bus = Destruction.SOUND_BUS
	voice.volume_db = VOICE_DB
	voice.unit_size = VOICE_METRES
	voice.position = CHEST
	voice.finished.connect(voice.queue_free)
	add_child(voice)
	voice.play()


func _physics_tween() -> Tween:
	var tween: Tween = create_tween()

	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	return tween


func _combat() -> PlayerCombat:
	return _hero.get_node(^"PlayerCombat") as PlayerCombat


func _camera() -> PlayerCamera:
	return _combat().camera
