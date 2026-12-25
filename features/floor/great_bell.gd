class_name GreatBell
extends Node3D
## O sino do templo afogado: um golpe do herói o faz tocar, e a badalada atordoa tudo o que o ouve
## de perto, até a armadura viva que o guarda. Balança até parar; só então toca de novo. Referência:
## os sinos e gongos dos santuários do Zelda e os inimigos que o som derruba no Elden Ring e no
## Bloodborne. Números do Claude.

signal rung

const FRAME: String = "great_bell"
const BELL: String = "bell_hung"
## O eixo em que ele balança, e o meio do bronze.
const PIVOT: Vector3 = Vector3(0.0, 4.4, 0.0)
const MIDDLE: Vector3 = Vector3(0.0, 2.2, 0.0)
const BODY_RADIUS: float = 1.7
const LOW: float = 1.1
const HIGH: float = 4.0
const LEAST_ENERGY: float = 8.0
const DAZE_REACH: float = 15.0
const DAZE_HEIGHT: float = 6.0
const DAZE_SECONDS: float = 3.4
## Quanto ele abre, em graus, de quanto em quanto tempo vai e volta, e quando para.
const SWING: float = 15.0
const SWING_SECONDS: float = 1.9
const REST_SECONDS: float = 12.0
const WAVES: int = 3
const WAVE_EVERY: float = 0.45
const WAVE_COLOR: Color = Color(0.3, 0.75, 0.85)
const SHAKE_ENERGY: float = 260.0
const TOLL: AudioStream = preload("res://art/audio/temple_bell.wav")

var _bell: MeshInstance3D = MeshInstance3D.new()
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _clock: float = REST_SECONDS
var _axis: Vector3 = Vector3.RIGHT


static func make(kit: DungeonKit) -> GreatBell:
	var bell: GreatBell = GreatBell.new()
	var frame: MeshInstance3D = MeshInstance3D.new()
	var solid: StaticBody3D = StaticBody3D.new()

	bell.name = "GreatBell"
	frame.mesh = kit.mesh_of(FRAME)
	bell._bell.mesh = kit.mesh_of(BELL)
	bell._bell.position = PIVOT
	DungeonGate.add_solids(solid, kit.shapes_of(FRAME))
	bell.add_child(frame)
	bell.add_child(bell._bell)
	bell.add_child(solid)

	return bell


func _ready() -> void:
	_voice.stream = TOLL
	_voice.bus = Destruction.SOUND_BUS
	_voice.unit_size = 16.0
	_voice.max_distance = 160.0
	_voice.position = MIDDLE
	add_child(_voice)
	add_to_group(Destruction.WORLD_IMPACT_GROUP)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_clock += delta

	var left: float = clampf(1.0 - _clock / REST_SECONDS, 0.0, 1.0)
	var lean: float = SWING * left * left * sin(TAU * _clock / SWING_SECONDS)

	_bell.basis = Basis(_axis, deg_to_rad(lean))

	if _clock >= REST_SECONDS:
		_bell.basis = Basis.IDENTITY
		set_physics_process(false)


func is_ringing() -> bool:
	return _clock < REST_SECONDS


func take_world_impact(impact: Impact, context: Node3D) -> void:
	var nearest: Vector3 = to_local(impact.nearest_point_to(to_global(MIDDLE)))
	# O bronze é alto: conta a distância ao eixo dele, não ao meio.
	var height: float = clampf(nearest.y, LOW, HIGH)
	var gap: float = nearest.distance_to(Vector3(0.0, height, 0.0))

	if is_ringing() or impact.energy < LEAST_ENERGY:
		return

	if BlowAuthor.of(context) is PlayerController and gap <= impact.radius + BODY_RADIUS:
		ring(impact.direction)


## Toca, e balança no rumo de way.
func ring(way: Vector3) -> void:
	var flat: Vector3 = global_basis.inverse() * (way * Vector3(1, 0, 1))

	_axis = Vector3.UP.cross(flat).normalized() if flat.length() > 0.1 else Vector3.RIGHT
	# Quem empurra o pé do sino o leva para lá: o giro é ao contrário de quem tomba.
	_axis = -_axis
	_clock = 0.0
	set_physics_process(true)
	_voice.play()
	Destruction.shake_cameras(to_global(MIDDLE), SHAKE_ENERGY, self)
	_daze()
	rung.emit()
	_spread_waves()


func _daze() -> void:
	for node in get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		var creature: Creature = node as Creature

		if creature == null or creature is Boss or creature.vitals.is_dead():
			continue

		var offset: Vector3 = creature.global_position - global_position

		if absf(offset.y) <= DAZE_HEIGHT and Vector2(offset.x, offset.z).length() <= DAZE_REACH:
			creature.alert()
			creature._stagger(false, DAZE_SECONDS)


## Só a vista do som correndo pelo chão.
func _spread_waves() -> void:
	for index in WAVES:
		WaveRing.spread(get_parent(), global_position, null, null).tint(WAVE_COLOR)
		await get_tree().create_timer(WAVE_EVERY, true, true).timeout

		if not is_inside_tree():
			return
