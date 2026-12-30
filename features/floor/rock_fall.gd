class_name RockFall
extends Node3D
## Uma pedra que solta do teto: poeira escorre, o anel no chão cresce (WarnRing) e ela cai e se
## parte. O chefe que bate no chão até o teto ceder solta várias, em volta de onde o herói está e
## para onde ele vai. Números do Claude.

const RADIUS: float = 1.7
const ENERGY: float = 40.0
const DROP_HEIGHT: float = 11.0
const DROP_SECONDS: float = 0.45
const CRASH: AudioStream = preload("res://art/audio/break_stone.tres")

## Quem a soltou: o golpe é dele, então não fere os bichos dele.
var author: Creature

var _rock: MeshInstance3D = MeshInstance3D.new()


## Cai em spot daqui a seconds.
static func drop(
	world: Node, mesh: Mesh, spot: Vector3, seconds: float, thrower: Creature
) -> RockFall:
	var fall: RockFall = RockFall.new()

	fall.author = thrower
	fall._rock.mesh = mesh
	fall._rock.position.y = DROP_HEIGHT
	fall._rock.visible = false
	fall.add_child(fall._rock)
	fall.top_level = true
	fall.position = spot
	world.add_child(fall)
	fall._start(seconds)

	return fall


func _start(seconds: float) -> void:
	var motion: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	WarnRing.lay(get_parent(), global_position, RADIUS, seconds)
	motion.tween_interval(maxf(seconds - DROP_SECONDS, 0.0))
	motion.tween_callback(_rock.set_visible.bind(true))
	(
		motion
		. tween_property(_rock, "position:y", 0.2, DROP_SECONDS)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN)
	)
	motion.parallel().tween_property(_rock, "rotation", Vector3(2.0, 1.0, 1.4), DROP_SECONDS)
	motion.tween_callback(_crash)


func _crash() -> void:
	var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	_rock.visible = false
	FallDust.burst(get_parent(), global_position, 1.6)
	Destruction.strike(
		Impact.new(global_position + Vector3.UP * 0.9, Vector3.UP, RADIUS, ENERGY),
		author if is_instance_valid(author) else self
	)
	sound.stream = CRASH
	sound.bus = Destruction.SOUND_BUS
	sound.volume_db = -4.0
	sound.finished.connect(queue_free)
	add_child(sound)
	sound.play()
