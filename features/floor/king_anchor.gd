class_name KingAnchor
extends Node3D
## A âncora em que o rei goblin se senta: a ponta da Corrente que segura o andar, fincada no salão
## dele, com o trono entre as unhas. Na segunda fase ele a puxa e ela range; quando ele cai, ela se
## solta do chão, sobe aos trancos e fica pendurada, e a ilha do Grande Lago acorda (quem a escuta
## é o BossLedger, não esta cena). "Restaurar mundo" a finca de novo. Referências: o elevador da
## âncora de Sekiro (peso que range), o sino de Elden Ring que muda o mundo longe dali. Números do
## Claude.

signal released

const GROUP: StringName = &"king_anchor"
## O que aparece na tela quando ela para: a pista para voltar ao Grande Lago.
const NEWS: String = "The anchor is loose. Far away, the lake stirs"
const LINK_STEP: float = 1.02
## Elos dela até dentro do teto.
const LINKS_UP: int = 14
## Onde a corrente começa em cima dela, na escala da peça.
const SHACKLE: float = 9.9
## Espera depois da queda dele (o facho e o prêmio primeiro, BossTriumph), e cada tranco: [metros
## até ali, segundos dele, espera depois].
const AFTER_FALL: float = 5.6
const JERKS: Array[Vector3] = [
	Vector3(0.35, 0.16, 0.9), Vector3(0.9, 0.2, 0.75), Vector3(2.0, 0.55, 0.0)
]
const TILT: float = 0.045
const SWAY_SECONDS: float = 5.0
const GROAN: AudioStream = preload("res://art/audio/creatures/mula_chains.tres")
const TOLL: AudioStream = preload("res://art/audio/church_bell.wav")
const RUMBLE: AudioStream = preload("res://art/audio/knight/knight_slam.tres")
const DUST_RING: float = 3.0
const DUST_HEIGHT: float = 2.4
const LOUD: float = 220.0

var is_loose: bool = false

var _anchor: Node3D = Node3D.new()
var _solid: StaticBody3D = StaticBody3D.new()
var _motion: Tween
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


static func make(kit: DungeonKit) -> KingAnchor:
	var made: KingAnchor = KingAnchor.new()
	var body: MeshInstance3D = MeshInstance3D.new()
	var pit: MeshInstance3D = MeshInstance3D.new()

	made.name = "KingAnchor"
	body.mesh = kit.mesh_of("king_anchor")
	pit.mesh = kit.mesh_of("anchor_pit")
	DungeonGate.add_solids(made._solid, kit.shapes_of("king_anchor"))
	made._anchor.name = "Anchor"
	made.add_child(made._anchor)
	made._anchor.add_child(body)
	made._anchor.add_child(made._solid)
	made._anchor.add_child(_chain_up(kit.mesh_of("chain_link")))
	made.add_child(pit)
	made._voice.bus = Destruction.SOUND_BUS
	made._voice.unit_size = 16.0
	made._voice.volume_db = 4.0
	made._voice.position = Vector3.UP * 4.0
	made.add_child(made._voice)

	return made


func _ready() -> void:
	add_to_group(GROUP)


## O chefe voltou a esperar no trono: ela está fincada.
func hold() -> void:
	_still()
	is_loose = false
	_anchor.position = Vector3.ZERO
	_anchor.rotation = Vector3.ZERO


## Já estava solta quando se chegou.
func show_loose() -> void:
	_still()
	is_loose = true
	_anchor.position = Vector3.UP * JERKS[-1].x
	_anchor.rotation = Vector3.ZERO


## Ele a puxou (a segunda fase): range, sacode e não sai.
func groan() -> void:
	if is_loose:
		return

	_still()
	_say(GROAN, 0.7)
	_shake(LOUD * 0.4)
	_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	for turn: float in [TILT, -TILT * 0.7, TILT * 0.4, 0.0]:
		_motion.tween_property(_anchor, ^"rotation:z", turn, 0.22).set_trans(Tween.TRANS_SINE)


## Ele caiu: a corrente a arranca.
func release() -> void:
	if is_loose:
		return

	_still()
	is_loose = true
	_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.tween_interval(AFTER_FALL)

	for index in JERKS.size():
		var jerk: Vector3 = JERKS[index]
		var side: float = TILT * (1.0 if index % 2 == 0 else -1.0)

		_motion.tween_callback(_strain.bind(index))
		(
			_motion
			. tween_property(_anchor, ^"position:y", jerk.x, jerk.y)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_OUT)
		)
		_motion.parallel().tween_property(_anchor, ^"rotation:z", side, jerk.y)
		_motion.tween_interval(jerk.z)

	_motion.tween_callback(_ring_free)
	_motion.tween_property(_anchor, ^"rotation:z", TILT * 0.5, SWAY_SECONDS * 0.4).set_trans(
		Tween.TRANS_SINE
	)
	_motion.tween_property(_anchor, ^"rotation:z", 0.0, SWAY_SECONDS * 0.6).set_trans(
		Tween.TRANS_SINE
	)


func _strain(index: int) -> void:
	_say(GROAN if index < JERKS.size() - 1 else RUMBLE, 0.62)
	_shake(LOUD * (0.5 + 0.25 * index))

	for step in 5:
		var turn: float = TAU * (step + 0.3 * index) / 5.0
		var away: Vector3 = Vector3(cos(turn), 0.0, sin(turn) * 0.5) * DUST_RING

		FallDust.burst(get_parent(), to_global(away), DUST_HEIGHT)


## Um dobre fundo, que se ouve do lado de fora.
func _ring_free() -> void:
	_say(TOLL, 0.42)
	released.emit()


func _say(sound: AudioStream, pitch: float) -> void:
	_voice.stream = sound
	_voice.pitch_scale = pitch
	_voice.play()


func _shake(energy: float) -> void:
	if is_inside_tree():
		Destruction.shake_cameras(global_position, energy, self)


func _still() -> void:
	if _motion != null:
		_motion.kill()

	_motion = null


static func _chain_up(link: Mesh) -> MultiMeshInstance3D:
	var chain: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var row: MultiMesh = MultiMesh.new()

	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = link
	row.instance_count = LINKS_UP

	for index in LINKS_UP:
		var stood: Basis = Basis(Vector3.UP, PI * 0.5 * (index % 2)) * Basis(Vector3.RIGHT, PI / 2)

		row.set_instance_transform(
			index, Transform3D(stood, Vector3.UP * (SHACKLE + (index + 0.5) * LINK_STEP))
		)

	chain.multimesh = row
	chain.name = "Chain"

	return chain
