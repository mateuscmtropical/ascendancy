class_name GooVent
extends Node3D
## Um ralo da cisterna do Mire por onde o limo da poça de baixo sobe em jato, de tempos em tempos:
## borbulha, com o anel crescendo no chão (WarnRing), e estoura para cima. Passa-se entre um jato e
## outro, ou por fora do anel. Os bichos de limo não sentem. Referência: os gêiseres e os jatos de
## veneno dos pântanos do Dark Souls. Números do Claude.

signal burst

const REST_SECONDS: float = 2.7
const BUBBLE_SECONDS: float = 1.1
const JET_SECONDS: float = 1.1
const CYCLE: float = REST_SECONDS + BUBBLE_SECONDS + JET_SECONDS
const RADIUS: float = 1.25
const JET_HEIGHT: float = 3.4
const ENERGY: float = 24.0
## O jato sobe em RISE segundos e murcha nos últimos SINK.
const RISE: float = 0.12
const SINK: float = 0.35
const SEEN: float = 45.0
## O limo clareia o ralo enquanto incha e, no jato, o corredor: no escuro, é o que avisa de longe.
const SHINE_COLOR: Color = Color(0.45, 1.0, 0.35)
const SHINE_RANGE: float = 6.5
const SHINE_BUBBLE: float = 0.9
const SHINE_JET: float = 2.6
const DROP_PUSH: Vector3 = Vector3(0.0, 4.0, 0.0)
const GRATE: String = "goo_grate"
const JET: String = "goo_jet"
const DROP: String = "goo_drop"
const GLOB: String = "bog_glob"
const GURGLE: AudioStream = preload("res://art/audio/goo_vent.wav")

var prey: Node3D

var _clock: float = 0.0
var _has_hit: bool = false
var _drop: Mesh
var _jet: MeshInstance3D = MeshInstance3D.new()
var _glob: MeshInstance3D = MeshInstance3D.new()
var _shine: OmniLight3D = OmniLight3D.new()
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


## phase: em que parte da roda (0 a 1) ele começa, para os vizinhos não estourarem juntos.
static func make(kit: DungeonKit, phase: float) -> GooVent:
	var vent: GooVent = GooVent.new()
	var grate: MeshInstance3D = MeshInstance3D.new()

	vent.name = "GooVent"
	vent._clock = phase * CYCLE
	grate.mesh = kit.mesh_of(GRATE)
	vent._jet.mesh = kit.mesh_of(JET)
	vent._glob.mesh = kit.mesh_of(GLOB)
	vent._drop = kit.mesh_of(DROP)
	vent.add_child(grate)
	vent.add_child(vent._jet)
	vent.add_child(vent._glob)

	return vent


func _ready() -> void:
	_jet.visible = false
	_glob.visible = false
	_shine.visible = false
	_shine.light_color = SHINE_COLOR
	_shine.omni_range = SHINE_RANGE
	_shine.position.y = 1.2
	add_child(_shine)
	_voice.stream = GURGLE
	_voice.bus = Destruction.SOUND_BUS
	_voice.unit_size = 6.0
	_voice.max_distance = 40.0
	_voice.position.y = 0.5
	add_child(_voice)


func _physics_process(delta: float) -> void:
	var before: float = _clock

	_clock = fmod(_clock + delta, CYCLE)

	if not is_instance_valid(prey) or global_position.distance_to(prey.global_position) > SEEN:
		_jet.visible = false
		_glob.visible = false
		_shine.visible = false

		return

	if before < REST_SECONDS and _clock >= REST_SECONDS:
		WarnRing.lay(self, global_position, RADIUS, BUBBLE_SECONDS)
		_voice.play()
	elif before < REST_SECONDS + BUBBLE_SECONDS and _clock >= REST_SECONDS + BUBBLE_SECONDS:
		_has_hit = false
		StaveBurst.fling(get_parent(), _drop, global_position + Vector3.UP, DROP_PUSH, 1.0)
		burst.emit()

	_show_glob()
	_show_jet()
	_shed_light()

	if is_bursting() and not _has_hit:
		_try_hit()


func is_bursting() -> bool:
	return _clock >= REST_SECONDS + BUBBLE_SECONDS


## O limo que incha no ralo antes do jato.
func _show_glob() -> void:
	var share: float = (_clock - REST_SECONDS) / BUBBLE_SECONDS
	var swell: float = lerpf(0.4, 1.35, share) * (1.0 + 0.14 * sin(_clock * 31.0))

	_glob.visible = share > 0.0 and share < 1.0
	_glob.scale = Vector3(swell, swell * 0.7, swell)


func _show_jet() -> void:
	var seconds: float = _clock - REST_SECONDS - BUBBLE_SECONDS
	var tall: float = minf(seconds / RISE, (JET_SECONDS - seconds) / SINK)

	_jet.visible = tall > 0.0
	tall = clampf(tall, 0.02, 1.0) * (1.0 + 0.05 * sin(_clock * 43.0))
	_jet.scale = Vector3(1.0 + 0.08 * sin(_clock * 27.0), tall, 1.0 + 0.08 * cos(_clock * 33.0))
	_jet.rotation.y = _clock * 5.0


func _shed_light() -> void:
	_shine.visible = _glob.visible or _jet.visible

	if _glob.visible:
		_shine.light_energy = SHINE_BUBBLE * (_clock - REST_SECONDS) / BUBBLE_SECONDS
	else:
		_shine.light_energy = SHINE_JET * minf(_jet.scale.y, 1.0)


func _try_hit() -> void:
	var offset: Vector3 = prey.global_position - global_position

	if offset.y < -1.0 or offset.y > JET_HEIGHT or PlayerCombat.is_fallen(prey):
		return

	if Vector2(offset.x, offset.z).length() > RADIUS:
		return

	_has_hit = true
	Destruction.strike(
		Impact.new(
			prey.global_position + Vector3.UP * BossStrike.STRIKE_HEIGHT,
			Vector3.UP,
			BossStrike.HIT_RADIUS,
			ENERGY
		),
		self
	)
