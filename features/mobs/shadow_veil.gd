class_name ShadowVeil
extends Node3D
## O véu da assassina viva (o dono, 31/12: "os assassinos deveriam poder ter furtividade, pra
## atacar mais sorrateiramente"). cover(): num sopro de fumaça escura o corpo some, e sobra um vulto
## de contorno tênue, sem luz, cristal, barra nem sombra, que a trava de mira não pega e que larga
## fiapos no chão por onde passa. tear(): o véu se rasga e ela está ali, com o clarão frio de quando
## acordou; golpe do herói e morte também o rasgam. Quando some e quando volta é da caça dela
## (ArmorStalk). Referências: a Lâmina Negra de Elden Ring e o BossVeil. Números do Claude.

signal torn

const NODE_NAME: StringName = &"ShadowVeil"
const LOOK: Shader = preload("res://art/shaders/shadow_veil.gdshader")
const SMOKE: Shader = preload("res://art/shaders/shadow_smoke.gdshader")
const NOISE: Texture2D = preload("res://art/vfx/knight_power_noise.tres")
const VANISH_SOUND: AudioStream = preload("res://art/audio/creature_vanish.tres")
const TEAR_SOUND: AudioStream = preload("res://art/audio/blows/glint.tres")
## Em quanto tempo o corpo some na fumaça, o vulto se forma, e o véu se rasga.
const COVER_SECONDS: float = 0.2
const FORM_SECONDS: float = 0.35
const TEAR_SECONDS: float = 0.06
## Já no quadro em que o véu se rasga ela aparece esta parte.
const TORN_SEEN: float = 0.45
## O novelo da troca: quantos, quanto dura, tamanho (m) e até onde se abre.
const PUFFS: int = 20
const PUFF_SECONDS: float = 0.75
const PUFF_SIZE: Vector2 = Vector2(0.55, 1.15)
const PUFF_SPEED: Vector2 = Vector2(0.5, 1.7)
## Os fiapos do passo dela, só andando mais que TRAIL_SPEED (m/s).
const TRAIL: int = 16
const TRAIL_SECONDS: float = 0.95
const TRAIL_SIZE: Vector2 = Vector2(0.28, 0.5)
const TRAIL_ALPHA: float = 0.42
const TRAIL_SPEED: float = 0.6
const VOLUME_DB: float = -9.0
const HEARING: float = 28.0

static var _look: ShaderMaterial
static var _smoke: QuadMesh

## O corpo já sumiu (ou está sumindo).
var _is_covering: bool = false
## Quanto do corpo (0) já foi para o véu (1), e quanto do vulto se formou.
var _share: float = 0.0
var _formed: float = 0.0
var _creature: Creature
var _bodies: Array[MeshInstance3D] = []
## O que se apaga junto (a sombra, o brilho dos olhos) -> se estava à vista.
var _put_out: Dictionary[Node3D, bool] = {}
var _health: float = 0.0
var _was_at: Vector3 = Vector3.INF
var _puff: CPUParticles3D
var _trail: CPUParticles3D
var _sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


## O véu de creature: um só por corpo, feito na primeira vez.
static func of(creature: Creature) -> ShadowVeil:
	var veil: ShadowVeil = creature._body.get_node_or_null(NodePath(NODE_NAME)) as ShadowVeil

	if veil == null:
		veil = ShadowVeil.new()
		veil.name = NODE_NAME
		veil._creature = creature
		creature._body.add_child(veil)

	return veil


## Compila os shaders na carga da fase: sem isto a primeira a sumir engasgava.
static func warm(host: Node3D) -> void:
	var sample: ShadowVeil = ShadowVeil.new()
	var sheet: MeshInstance3D = MeshInstance3D.new()

	sheet.mesh = BoxMesh.new()
	sheet.material_override = _look_of_all()
	sample.add_child(sheet)
	sample._puff = sample._smoke_of(4, PUFF_SECONDS, PUFF_SIZE, 1.0)
	EffectPrewarm.keep(sample, host)
	sample._puff.emitting = true


func is_covering() -> bool:
	return _is_covering


## Some.
func cover() -> void:
	if _is_covering or _creature == null or _creature.vitals.is_dead():
		return

	_is_covering = true
	_health = _creature.vitals.value(Vitals.Pool.HEALTH)
	_gather()
	_blow(VANISH_SOUND, 0.8)
	_put_out_lights()
	_creature._body.remove_from_group(TargetLock.GROUP)
	_creature._body.mark(false)
	_creature._body._bar_seconds = 0.0
	set_process(true)


## Aparece de uma vez.
func tear() -> void:
	if not _is_covering:
		return

	_is_covering = false
	_share = minf(_share, 1.0 - TORN_SEEN)
	_dress(false)
	_show()
	_blow(TEAR_SOUND, 1.15)
	_trail.emitting = false

	for part in _put_out:
		if is_instance_valid(part):
			part.visible = _put_out[part]

	_put_out.clear()

	if not _creature.vitals.is_dead():
		_creature._body.add_to_group(TargetLock.GROUP)
		_wake_soul(true)

	torn.emit()


func _ready() -> void:
	_puff = _smoke_of(PUFFS, PUFF_SECONDS, PUFF_SIZE, 1.0)
	_puff.one_shot = true
	_puff.explosiveness = 0.95
	_puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_puff.emission_box_extents = Vector3(0.28, 0.75, 0.28)
	_puff.position = Vector3.UP * 0.95
	_puff.direction = Vector3(0.0, 0.35, 0.0)
	_puff.spread = 180.0
	_puff.initial_velocity_min = PUFF_SPEED.x
	_puff.initial_velocity_max = PUFF_SPEED.y
	_puff.damping_min = 1.6
	_puff.damping_max = 2.6
	_trail = _smoke_of(TRAIL, TRAIL_SECONDS, TRAIL_SIZE, TRAIL_ALPHA)
	_trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = 0.22
	_trail.position = Vector3.UP * 0.14
	_trail.direction = Vector3.UP
	_trail.spread = 40.0
	_trail.initial_velocity_min = 0.08
	_trail.initial_velocity_max = 0.35
	_sound.bus = CreatureVoice.BUS
	_sound.max_distance = HEARING
	_sound.position = Vector3.UP
	add_child(_sound)
	set_process(false)

	if _creature != null:
		_creature.vitals.changed.connect(_on_vitals_changed)
		_creature.vitals.died.connect(tear)


func _process(delta: float) -> void:
	var here: Vector3 = global_position
	var speed: float = here.distance_to(_was_at) / delta if _was_at.is_finite() else 0.0

	_was_at = here

	if _is_covering:
		_trail.emitting = speed > TRAIL_SPEED
		_share = move_toward(_share, 1.0, delta / COVER_SECONDS)

		if _share >= 1.0:
			_dress(true)
			_formed = move_toward(_formed, 1.0, delta / FORM_SECONDS)
	else:
		_formed = 0.0
		_share = move_toward(_share, 0.0, delta / TEAR_SECONDS)

		if _share <= 0.0:
			_was_at = Vector3.INF
			set_process(false)

	_show()


## O corpo que se desfaz, ou o vulto que se forma no lugar dele.
func _show() -> void:
	for part in _bodies.filter(is_instance_valid):
		part.transparency = 0.0 if part.material_override == _look_of_all() else _share
		part.set_instance_shader_parameter(&"formed", _formed)


func _dress(is_veiled: bool) -> void:
	for part in _bodies.filter(is_instance_valid):
		part.material_override = _look_of_all() if is_veiled else null


## A casca e as armas viram vulto; a sombra delas some.
func _gather() -> void:
	_bodies.clear()

	for part: MeshInstance3D in _creature._body._model.find_children(
		"*", "MeshInstance3D", true, false
	):
		if part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			_put_out[part] = part.visible
			part.visible = false
		elif part.material_override == null and _is_solid(part):
			_bodies.append(part)


static func _is_solid(part: MeshInstance3D) -> bool:
	var look: BaseMaterial3D = null

	if part.mesh != null and part.mesh.get_surface_count() > 0:
		look = part.get_active_material(0) as BaseMaterial3D

	return look != null and look.blend_mode == BaseMaterial3D.BLEND_MODE_MIX


func _put_out_lights() -> void:
	var crystal: Node3D = _creature._body._crystal

	if crystal != null:
		_put_out[crystal] = crystal.visible
		crystal.visible = false

	_wake_soul(false)


## A luz e a névoa de dentro (ArmorSoul) apagam com ela e acendem no bote.
func _wake_soul(is_up: bool) -> void:
	var model: LivingArmorModel = _creature._body._model as LivingArmorModel

	if model != null:
		model.dim(not is_up)


func _blow(stream: AudioStream, pitch: float) -> void:
	_puff.restart()
	var cue := "vanish" if stream == VANISH_SOUND else "reveal"
	_sound.stream = KeepSounds.pick(_creature, cue, stream)
	_sound.pitch_scale = pitch
	_sound.volume_db = VOLUME_DB
	_sound.play()


## Um golpe do herói acha quem está sumida.
func _on_vitals_changed() -> void:
	var health: float = _creature.vitals.value(Vitals.Pool.HEALTH)

	if _is_covering and health < _health - 0.01:
		tear()

	_health = health


func _smoke_of(amount: int, seconds: float, size: Vector2, alpha: float) -> CPUParticles3D:
	var smoke: CPUParticles3D = CPUParticles3D.new()
	var fading: Gradient = Gradient.new()
	var grown: Curve = Curve.new()

	fading.offsets = PackedFloat32Array([0.0, 0.12, 0.55, 1.0])
	fading.colors = PackedColorArray(
		[Color(1, 1, 1, 0), Color(1, 1, 1, alpha), Color(1, 1, 1, alpha * 0.7), Color(1, 1, 1, 0)]
	)
	grown.add_point(Vector2(0.0, 0.45))
	grown.add_point(Vector2(1.0, 1.0))
	smoke.mesh = _smoke_look()
	smoke.amount = amount
	smoke.lifetime = seconds
	smoke.lifetime_randomness = 0.3
	smoke.emitting = false
	smoke.local_coords = false
	smoke.gravity = Vector3.UP * 0.35
	smoke.angle_max = 360.0
	smoke.scale_amount_min = size.x
	smoke.scale_amount_max = size.y
	smoke.scale_amount_curve = grown
	smoke.color_ramp = fading
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)

	return smoke


static func _look_of_all() -> ShaderMaterial:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = LOOK
		_look.set_shader_parameter(&"noise_texture", NOISE)

	return _look


static func _smoke_look() -> QuadMesh:
	if _smoke == null:
		_smoke = QuadMesh.new()
		_smoke.material = ShaderMaterial.new()
		(_smoke.material as ShaderMaterial).shader = SMOKE
		(_smoke.material as ShaderMaterial).set_shader_parameter(&"noise_texture", NOISE)

	return _smoke
