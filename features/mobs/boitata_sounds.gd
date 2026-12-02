class_name BoitataSounds
extends AnimalSounds
## Sons do Boitatá: o chiado solto de tempos em tempos (mais seguido quando está em alerta), o
## rugido do aviso e da dor, o corpo arrastando no chão (laço que sobe com a velocidade) e o fogo
## da crista crepitando. Fica preso à cabeça; longe da câmera nada toca.

const HISS: AudioStream = preload("res://art/audio/creatures/boitata_hiss.tres")
const ROAR: AudioStream = preload("res://art/audio/creatures/boitata_roar.tres")
const SLITHER: AudioStream = preload("res://art/audio/creatures/boitata_slither_loop.wav")
const FIRE: AudioStream = preload("res://art/audio/fire_loop.wav")
const CALM_HISS_GAP_SECONDS: Vector2 = Vector2(9.0, 20.0)
const ALERT_HISS_GAP_SECONDS: Vector2 = Vector2(2.5, 5.0)
const ROAR_VOLUME_DB: float = 2.0
const ROAR_REACH: float = 120.0
const FIRE_VOLUME_DB: float = -14.0
## Velocidade do corpo (m/s) em que o arrastar chega ao volume e ao tom cheios.
const FULL_SLITHER_SPEED: float = 7.0
const SLITHER_VOLUME_DB: Vector2 = Vector2(-30.0, -7.0)
const SLITHER_PITCH: Vector2 = Vector2(0.8, 1.25)
const SLITHER_SILENT_SPEED: float = 0.15

var _roar_player: AudioStreamPlayer3D
var _slither_player: AudioStreamPlayer3D
var _fire_player: AudioStreamPlayer3D


func _init() -> void:
	calls = HISS
	call_gap_seconds = CALM_HISS_GAP_SECONDS
	calls_volume_db = -5.0
	voice_pitch = 0.9


func _ready() -> void:
	super._ready()
	_roar_player = _add_player(ROAR, ROAR_VOLUME_DB, CALL_BUS)
	_roar_player.max_distance = ROAR_REACH
	_roar_player.unit_size = 22.0
	_slither_player = _add_player(SLITHER, SLITHER_VOLUME_DB.x, STEP_BUS)
	_fire_player = _add_player(FIRE, FIRE_VOLUME_DB, STEP_BUS)


## Em alerta chia a toda hora; calmo, de longe em longe.
func set_alert(is_alert: bool) -> void:
	call_gap_seconds = ALERT_HISS_GAP_SECONDS if is_alert else CALM_HISS_GAP_SECONDS


func hiss() -> void:
	if is_heard():
		call_out()


func roar() -> void:
	if _is_within(ROAR_REACH):
		_roar_player.play()


## O arrastar segue a velocidade do corpo; parado ou longe, cala. O fogo só crepita perto.
func follow_speed(speed: float) -> void:
	var share: float = clampf(speed / FULL_SLITHER_SPEED, 0.0, 1.0)
	var is_near: bool = is_heard()
	var is_sliding: bool = is_near and speed > SLITHER_SILENT_SPEED

	if _slither_player.playing != is_sliding:
		_slither_player.playing = is_sliding

	if _fire_player.playing != is_near:
		_fire_player.playing = is_near

	_slither_player.volume_db = lerpf(SLITHER_VOLUME_DB.x, SLITHER_VOLUME_DB.y, sqrt(share))
	_slither_player.pitch_scale = lerpf(SLITHER_PITCH.x, SLITHER_PITCH.y, share) * voice_pitch


func _is_within(reach: float) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()

	return camera != null and camera.global_position.distance_to(global_position) < reach
