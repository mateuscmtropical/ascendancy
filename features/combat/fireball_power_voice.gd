class_name FireballPowerVoice
extends Node3D
## What the ears hear of the level of the charge (FireballLevels), over the crackle of
## FireballSpell: each level struck adds a note and weight to the chord of the one before, and
## under it a low power that is not there in the first level and fills the chest in the last. The
## first full charge of the hero still rings the bell of FireballSounds. All made in code
## (tools_src/compose_fireball_levels.py).

const LEVEL_SOUNDS: Array[AudioStream] = [
	preload("res://art/audio/fireball_level_1.wav"),
	preload("res://art/audio/fireball_level_2.wav"),
	preload("res://art/audio/fireball_level_3.wav"),
	preload("res://art/audio/fireball_level_4.wav"),
	preload("res://art/audio/fireball_level_5.wav"),
]
const POWER: AudioStream = preload("res://art/audio/fireball_power.wav")
const OVER_THROW: AudioStream = preload("res://art/audio/fireball_over_throw.wav")
const OVER_BURST: AudioStream = preload("res://art/audio/fireball_over_burst.wav")
const LEVEL_DB: float = -3.0
## The power with no charge and with that of the last level, and how much its pitch climbs.
const POWER_DB: Vector2 = Vector2(-34.0, -5.0)
const POWER_PITCH: Vector2 = Vector2(0.94, 1.12)
const FADE_SECONDS: float = 0.25
const SILENT_DB: float = -60.0
const UNIT_SIZE: float = 6.0
## The layer over the throw and the burst of the levels past CLASSIC: just past it and on the last.
const OVER_DB: Vector2 = Vector2(-7.0, 1.0)

var _level_player: AudioStreamPlayer3D = _player()
var _power_player: AudioStreamPlayer3D = _player()
var _fade: Tween


func _ready() -> void:
	_power_player.stream = POWER
	add_child(_level_player)
	add_child(_power_player)


func start() -> void:
	if _fade != null:
		_fade.kill()

	follow(0.0)
	_power_player.play()


## share: how much of the way to the top of the last level the charge has gone (0 to 1).
func follow(share: float) -> void:
	_power_player.volume_db = lerpf(POWER_DB.x, POWER_DB.y, sqrt(share))
	_power_player.pitch_scale = lerpf(POWER_PITCH.x, POWER_PITCH.y, share)


func reach(level: int) -> void:
	_level_player.stream = LEVEL_SOUNDS[mini(level, LEVEL_SOUNDS.size()) - 1]
	_level_player.volume_db = LEVEL_DB
	_level_player.play()


func stop() -> void:
	_fade = create_tween()
	_fade.tween_property(_power_player, ^"volume_db", SILENT_DB, FADE_SECONDS)
	_fade.tween_callback(_power_player.stop)


## The weight over the throw or the burst of a ball past the old full charge; nothing below it.
static func add_weight(sound: AudioStream, over: float, player: AudioStreamPlayer3D) -> void:
	if over <= 0.0:
		return

	var layer: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	layer.stream = sound
	layer.bus = player.bus
	layer.unit_size = player.unit_size
	layer.attenuation_filter_db = 0.0
	layer.volume_db = lerpf(OVER_DB.x, OVER_DB.y, over)
	layer.finished.connect(layer.queue_free)
	player.get_parent().add_child(layer)
	layer.global_position = player.global_position
	layer.play()


static func _player() -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	player.bus = &"Effects"
	player.unit_size = UNIT_SIZE

	return player
