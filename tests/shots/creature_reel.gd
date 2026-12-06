extends Node3D
## Palco das criaturas do andar 1 (art/creatures/<espécie>/<espécie>.glb): chão com riscas de 1 m,
## poste de 1,8 m para a escala e uma seta no chão apontando +Z (a frente do bicho).
## --species=boar|wolf|slime|goblin (padrão boar).
## --view=Side|Front|Quarter|Back|Top (padrão Quarter), --distance=<m> (padrão 3.2).
## Print: --clip=<Idle|Walk|...> --seconds=<s> congela o clipe no instante pedido.
## Vídeo: --record toca todos os clipes em fila, cada um de lado e de três quartos, com o nome
## e o tempo na tela, e fecha sozinho (ferramenta de gravação).
## Imprime "SHOT clip <nome> length=<s> loop=<modo>" para cada clipe do arquivo.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const CLIP_ORDER: Array[String] = ["Idle", "Walk", "Run", "Attack", "Hit", "Death", "Shoot"]
const RECORD_VIEWS: Array[String] = ["Side", "Quarter"]
const DIRECTION_BY_VIEW: Dictionary[String, Vector3] = {
	"Side": Vector3(1.0, 0.12, 0.0),
	"Front": Vector3(0.0, 0.12, 1.0),
	"Quarter": Vector3(0.75, 0.3, 0.8),
	"Back": Vector3(-0.6, 0.3, -0.8),
	"Top": Vector3(0.0, 1.0, 0.02),
}
const LOOK_HEIGHT: float = 0.45
const DEFAULT_DISTANCE: float = 3.2
const SHORTEST_TAKE_SECONDS: float = 2.4
const HOLD_SECONDS: float = 0.7

var _arguments: Dictionary[String, String] = {}
var _player: AnimationPlayer
var _take_clips: Array[String] = []
var _take_index: int = -1
var _take_seconds_left: float = 0.0
var _take_seconds: float = 0.0

@onready var _camera: Camera3D = $Camera
@onready var _label: Label = $Overlay/Label


func _ready() -> void:
	var species: String
	var creature: Node3D

	DisplayServer.window_set_position(OFFSCREEN_POSITION)

	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.get_slice("=", 1)

	species = _arguments.get("--species", "boar")
	creature = (
		(load("res://art/creatures/%s/%s.glb" % [species, species]) as PackedScene).instantiate()
	)
	add_child(creature)
	_player = creature.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_place_camera(_arguments.get("--view", "Quarter"))
	_print_clips()

	if _arguments.has("--record"):
		$ShotCapture.free()
		_take_clips = CLIP_ORDER.filter(_player.has_animation)

		return

	set_process(false)
	_label.text = "%s  %s" % [species, _arguments.get("--clip", "rest pose")]

	if _arguments.has("--clip"):
		_player.play(_arguments["--clip"])
		_player.seek(_arguments.get("--seconds", "0").to_float(), true)
		_player.pause()


func _process(delta: float) -> void:
	_take_seconds_left -= delta
	_take_seconds += delta

	if _take_seconds_left <= 0.0:
		_start_next_take()

		return

	_label.text = (
		"%s  %s  %.2f s" % [_arguments.get("--species", "boar"), _clip_of_take(), _take_seconds]
	)


func _clip_of_take() -> String:
	return _take_clips[_take_index / RECORD_VIEWS.size()]


func _start_next_take() -> void:
	var clip: Animation

	_take_index += 1

	if _take_index >= _take_clips.size() * RECORD_VIEWS.size():
		get_tree().quit()
		set_process(false)

		return

	clip = _player.get_animation(_clip_of_take())
	_take_seconds = 0.0
	_take_seconds_left = clip.length + HOLD_SECONDS

	if clip.loop_mode != Animation.LOOP_NONE:
		_take_seconds_left = clip.length * ceilf(SHORTEST_TAKE_SECONDS / clip.length)

	_place_camera(RECORD_VIEWS[_take_index % RECORD_VIEWS.size()])
	_player.stop()
	_player.play(_clip_of_take())


func _place_camera(view_name: String) -> void:
	var distance: float = _arguments.get("--distance", str(DEFAULT_DISTANCE)).to_float()
	var target: Vector3 = Vector3.UP * LOOK_HEIGHT

	_camera.position = target + DIRECTION_BY_VIEW[view_name].normalized() * distance
	_camera.look_at(target)


func _print_clips() -> void:
	for clip_name in _player.get_animation_list():
		var clip: Animation = _player.get_animation(clip_name)

		print("SHOT clip ", clip_name, " length=", clip.length, " loop=", clip.loop_mode)
