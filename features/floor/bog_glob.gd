class_name BogGlob
extends Node3D
## Uma bola de lodo que o Mire cospe: voa em arco, com o anel (WarnRing) já no chão onde vai cair,
## e se espalha. Números do Claude.

const RADIUS: float = 1.9
const ENERGY: float = 28.0
const HEIGHT: float = 4.2
const SPLASH: AudioStream = preload("res://art/audio/creatures/creature_slime_strike.tres")

var author: Creature

var _glob: MeshInstance3D = MeshInstance3D.new()
var _from: Vector3
var _to: Vector3
var _seconds: float = 1.0
var _clock: float = 0.0


static func spit(
	world: Node, mesh: Mesh, from: Vector3, to: Vector3, seconds: float, boss: Creature
) -> void:
	var glob: BogGlob = BogGlob.new()

	glob.author = boss
	glob._glob.mesh = mesh
	glob.add_child(glob._glob)
	glob._from = from
	glob._to = to
	glob._seconds = seconds
	glob.top_level = true
	glob.position = from
	world.add_child(glob)
	WarnRing.lay(world, to, RADIUS, seconds)


func _physics_process(delta: float) -> void:
	var share: float

	_clock += delta
	share = minf(_clock / _seconds, 1.0)
	global_position = _from.lerp(_to, share) + Vector3.UP * sin(share * PI) * HEIGHT
	_glob.scale = Vector3.ONE * (1.0 + 0.16 * sin(_clock * 19.0))
	_glob.rotation = Vector3(_clock * 4.0, _clock * 2.0, 0.0)

	if share >= 1.0:
		_burst()


func _burst() -> void:
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	set_physics_process(false)
	_glob.visible = false
	FallDust.burst(get_parent(), global_position, 1.6)
	Destruction.strike(
		Impact.new(global_position + Vector3.UP * 0.9, Vector3.UP, RADIUS, ENERGY),
		author if is_instance_valid(author) else self
	)
	sound.stream = SPLASH
	sound.bus = Destruction.SOUND_BUS
	sound.volume_db = 2.0
	sound.pitch_scale = 0.7
	sound.finished.connect(queue_free)
	add_child(sound)
	sound.play()
