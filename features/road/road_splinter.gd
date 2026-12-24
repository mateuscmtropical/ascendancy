class_name RoadSplinter
extends RoadMeeting
## A lasca da corrente: a corrente range lá em cima, um risco de luz desce e crava na terra ao lado
## da estrada, com uma coluna de luz que se vê de longe. Quem chega primeiro leva chain iron; os
## Linkmites sentem o cheiro do ferro e também vêm. Números do Claude, dono não escolheu.

const ITEM: StringName = &"chain_iron"
const COUNT: int = 2
const PROMPT: String = "Pull out the splinter"
const REACH: float = 2.2
const FALL_SECONDS: float = 2.4
const FALL_FROM: Vector3 = Vector3(-90.0, 260.0, 60.0)
const BEAM_HEIGHT: float = 190.0
## Largura do clarão inteiro; o fio aceso no meio é um décimo dela (road_beam.gdshader).
const BEAM_WIDTH: float = 3.4
const TRODDEN: float = 3.6
const LIGHT: Color = Color(1.0, 0.72, 0.38)
const LIGHT_ENERGY: float = 4.0
const LIGHT_REACH: float = 14.0
const MITES: int = 3
const MITES_AFTER: float = 40.0
const MITES_FROM: float = 26.0
const BEAM_SHADER: Shader = preload("res://art/shaders/road_beam.gdshader")
## O sino da igreja, bem grave: ferro enorme que range.
const GROAN: AudioStream = preload("res://art/audio/church_bell.wav")
const GROAN_PITCH: float = 0.36

var pull: DungeonSwitch
var has_landed: bool = false

var _splinter: Node3D
var _beam: MeshInstance3D = MeshInstance3D.new()
var _lamp: OmniLight3D = OmniLight3D.new()
var _waited: float = 0.0
var _have_mites_come: bool = false


func _build(outcome: StringName) -> void:
	_set_down("splinter_pit", met.spot, _heading())
	add_child(TroddenGround.new(ground.at(met.spot), TRODDEN))

	if outcome == RoadCalendar.TAKEN:
		return

	_splinter = _set_down("splinter", met.spot, _heading())
	_make_beam()
	_lamp.light_color = LIGHT
	_lamp.light_energy = LIGHT_ENERGY
	_lamp.omni_range = LIGHT_REACH
	_lamp.position = ground.at(met.spot) + Vector3.UP * 1.3
	add_child(_lamp)
	_fall()


func _fall() -> void:
	var landed: Vector3 = _splinter.position
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	voice.stream = GROAN
	voice.pitch_scale = GROAN_PITCH
	voice.unit_size = 60.0
	voice.max_distance = 600.0
	voice.position = landed + Vector3.UP * 20.0
	add_child(voice)
	voice.play()
	_splinter.position = landed + FALL_FROM
	(
		create_tween()
		. tween_property(_splinter, "position", landed, FALL_SECONDS)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN)
		. finished
		. connect(_land)
	)


func _land() -> void:
	has_landed = true
	pull = DungeonSwitch.make(PROMPT, REACH, 2.3)
	pull.position = _splinter.position
	pull.used.connect(_take)
	add_child(pull)


func _physics_process(delta: float) -> void:
	if not has_landed or _have_mites_come:
		return

	_waited += delta

	if _waited > MITES_AFTER and _hero_away() < MITES_FROM * 3.0:
		_have_mites_come = true
		_send_mites()


func _send_mites() -> void:
	for index in MITES:
		var out: Vector2 = Vector2.from_angle(TAU * index / MITES + met.stretch)
		var mite: Creature = _add_foe(Creature.Species.LINKMITE, met.spot + out * MITES_FROM, -out)

		mite.home = ground.at(met.spot + out * 4.0)
		mite.prey = listener


func _take() -> void:
	var bag: Inventory = listener.get_node_or_null(^"Inventory") as Inventory

	if bag == null or not bag.can_take(ITEM, COUNT):
		pull.reset()

		return

	bag.pick_up(ITEM, COUNT)
	_splinter.queue_free()
	create_tween().tween_property(_lamp, "light_energy", 0.0, 1.2)
	create_tween().tween_method(_set_beam, 1.0, 0.0, 1.2)
	_decide(RoadCalendar.TAKEN)


func _set_beam(strength: float) -> void:
	(_beam.material_override as ShaderMaterial).set_shader_parameter("strength", strength)


func _make_beam() -> void:
	var column: QuadMesh = QuadMesh.new()
	var light: ShaderMaterial = ShaderMaterial.new()

	column.size = Vector2(BEAM_WIDTH, BEAM_HEIGHT)
	light.shader = BEAM_SHADER
	light.set_shader_parameter("tint", LIGHT)
	_beam.mesh = column
	_beam.material_override = light
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# O shader gira a folha para a câmera: a caixa tem de caber em qualquer rumo.
	_beam.custom_aabb = AABB(
		Vector3(-BEAM_WIDTH, -BEAM_HEIGHT * 0.5, -BEAM_WIDTH),
		Vector3(BEAM_WIDTH * 2.0, BEAM_HEIGHT, BEAM_WIDTH * 2.0)
	)
	_beam.position = ground.at(met.spot) + Vector3.UP * BEAM_HEIGHT * 0.5
	add_child(_beam)
