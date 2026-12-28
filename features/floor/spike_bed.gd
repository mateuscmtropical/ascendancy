class_name SpikeBed
extends Node3D
## A grade de espetos no chão: descansa, mostra as pontas (o aviso), sobe de uma vez e recolhe, no
## compasso. Atravessa-se logo depois que ela recolhe, ou por cima, num pulo. Referência: as lanças
## de chão do Zelda. Números do Claude, o dono não escolheu.

enum Phase { DOWN, WARNING, UP }

const BED: String = "trap_spike_bed"
const SPIKES: String = "trap_spikes"
const SECONDS: Dictionary[Phase, float] = {Phase.DOWN: 2.0, Phase.WARNING: 0.6, Phase.UP: 0.9}
const RISE: Dictionary[Phase, float] = {Phase.DOWN: -1.05, Phase.WARNING: -0.82, Phase.UP: 0.0}
const SPEED: Dictionary[Phase, float] = {Phase.DOWN: 3.0, Phase.WARNING: 2.0, Phase.UP: 16.0}
const SIZE: Vector3 = Vector3(2.8, 0.9, 1.7)
const ENERGY: float = 22.0
const RADIUS: float = 0.5
const RATTLE: AudioStream = preload("res://art/audio/debris_stone.tres")
const HEARD_FROM: float = 18.0

var phase: Phase = Phase.DOWN

var _spikes: MeshInstance3D = MeshInstance3D.new()
var _above: Area3D = Area3D.new()
var _clock: float = 0.0
var _has_bitten: bool = false
var _sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


static func make(kit: DungeonKit, late: float = 0.0) -> SpikeBed:
	var trap: SpikeBed = SpikeBed.new()
	var bed: MeshInstance3D = MeshInstance3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	trap.name = "SpikeBed"
	trap._clock = late * SECONDS[Phase.DOWN]
	bed.mesh = DungeonKeep.chilled(kit.mesh_of(BED))
	trap._spikes.mesh = kit.mesh_of(SPIKES)
	trap._spikes.position.y = RISE[Phase.DOWN]
	box.size = SIZE
	trap._above.collision_layer = 0
	trap._above.collision_mask = Destruction.PLAYER_LAYER
	DungeonGate.add_solids(trap._above, [[box, Transform3D(Basis(), Vector3.UP * SIZE.y * 0.5)]])
	trap._sound.stream = RATTLE
	trap._sound.bus = Destruction.SOUND_BUS
	trap._sound.max_distance = HEARD_FROM

	for part: Node3D in [bed, trap._spikes, trap._above, trap._sound]:
		trap.add_child(part)

	return trap


func _physics_process(delta: float) -> void:
	_clock += delta
	_spikes.position.y = move_toward(_spikes.position.y, RISE[phase], SPEED[phase] * delta)
	_spikes.visible = _spikes.position.y > RISE[Phase.DOWN]

	if _clock >= SECONDS[phase]:
		_turn_to(((phase + 1) % Phase.size()) as Phase)

	if phase == Phase.UP and not _has_bitten:
		_above.get_overlapping_bodies().slice(0, 1).map(_bite)


func _turn_to(next: Phase) -> void:
	phase = next
	_clock = 0.0
	_has_bitten = false

	if next != Phase.DOWN:
		_sound.pitch_scale = 1.6 if next == Phase.WARNING else 0.9
		_sound.play()


func _bite(body: Node3D) -> void:
	_has_bitten = true
	Destruction.strike(
		Impact.new(body.global_position + Vector3.UP * 0.5, Vector3.UP, RADIUS, ENERGY), self
	)
