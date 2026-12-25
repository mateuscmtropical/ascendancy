class_name IceSpike
extends Node3D
## Um dente de gelo que sobe do chão: o anel (WarnRing) enche, ele rompe, fere quem está em cima,
## fica um pouco e afunda. O sopro da Frostmane puxa uma fila deles até o herói. Números do Claude.

const RADIUS: float = 1.25
const ENERGY: float = 40.0
const BURIED: float = -2.6
const RISE_SECONDS: float = 0.1
const STAY_SECONDS: float = 1.3
const SINK_SECONDS: float = 0.8
const CRACK: AudioStream = preload("res://art/audio/break_stone.tres")

var author: Creature
var energy: float = ENERGY

var _ice: MeshInstance3D = MeshInstance3D.new()


## Uma fila do chefe até o herói dele, passando um pouco dele. spikes, como em BossHazards: quantos
## em y, o primeiro em z segundos e os outros de w em w. blow: a força de cada um.
static func line(
	world: Node, mesh: Mesh, spikes: Vector4, boss: Creature, blow: float = ENERGY
) -> void:
	var from: Vector3 = boss.global_position
	var offset: Vector3 = (boss.prey.global_position - from) * Vector3(1, 0, 1)
	var way: Vector3 = offset.normalized()
	var reach: float = maxf(offset.length() + 3.0, 9.0)
	var side: Vector3 = way.cross(Vector3.UP)

	for index in int(spikes.y):
		var sway: float = 0.45 if index % 2 == 0 else -0.45
		var spot: Vector3 = from + way * lerpf(2.6, reach, (index + 1.0) / spikes.y) + side * sway
		var height: float = boss.ground.call(spot.x, spot.z) if boss.ground.is_valid() else from.y

		if not is_nan(height):
			spot.y = height
			_rise(world, mesh, spot, spikes.z + spikes.w * index, boss).energy = blow


static func _rise(
	world: Node, mesh: Mesh, spot: Vector3, seconds: float, boss: Creature
) -> IceSpike:
	var spike: IceSpike = IceSpike.new()

	spike.author = boss
	spike._ice.mesh = mesh
	spike._ice.position.y = BURIED
	spike._ice.rotation.y = spot.x * 7.0
	spike._ice.visible = false
	spike.add_child(spike._ice)
	spike.top_level = true
	spike.position = spot
	world.add_child(spike)
	spike._start(seconds)

	return spike


func _start(seconds: float) -> void:
	var motion: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	WarnRing.lay(get_parent(), global_position, RADIUS, seconds)
	motion.tween_interval(seconds - RISE_SECONDS * 0.5)
	motion.tween_callback(_ice.set_visible.bind(true))
	motion.tween_property(_ice, "position:y", 0.0, RISE_SECONDS).set_ease(Tween.EASE_OUT)
	motion.parallel().tween_callback(_break_out).set_delay(RISE_SECONDS * 0.5)
	motion.tween_interval(STAY_SECONDS)
	motion.tween_property(_ice, "position:y", BURIED, SINK_SECONDS).set_trans(Tween.TRANS_QUAD)
	motion.tween_callback(queue_free)


func _break_out() -> void:
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	FallDust.burst(get_parent(), global_position, 1.2)
	Destruction.strike(
		Impact.new(global_position + Vector3.UP * 0.9, Vector3.UP, RADIUS, energy),
		author if is_instance_valid(author) else self
	)
	sound.stream = CRACK
	sound.bus = Destruction.SOUND_BUS
	sound.volume_db = -7.0
	sound.pitch_scale = 1.7
	add_child(sound)
	sound.play()
