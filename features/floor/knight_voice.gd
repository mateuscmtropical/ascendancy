class_name KnightVoice
extends CreatureVoice
## O som do Cavaleiro renegado (Boss): a armadura a cada passo, o corte de cada arma, o saque, o
## aço quando o golpe do herói não entra, o baque no chão, o brado do berserk, o fôlego perdido e a
## queda. Gravações CC0 do repo, misturadas em tools_src/compose_knight_sounds.py. No lugar do
## grito de bandido a cada golpe (dono, 21/12: "efeito sonoro é estranho e pouco"), só o fôlego
## do começo do golpe. Correndo, cada pé soa quando toca o chão (KnightWake). Dono, 28/12: os sons
## dele seguem os da luta que ele mandou. Volumes e passada são números do Claude.

const SET_PATH: String = "res://art/audio/knight/knight_%s.tres"
## Metros andados entre um passo e outro, no tamanho dele, e o quadro que anda mais que JUMP não é
## passo (ele foi posto noutro lugar).
const STRIDE: float = 1.3
const JUMP: float = 1.0
## Som -> volume (dB) sobre o das vozes.
const VOLUMES: Dictionary[StringName, float] = {
	&"step": -8.0,
	&"stride": -6.0,
	&"rush": -1.0,
	&"effort": -7.0,
	&"cut_daggers": 0.0,
	&"cut_sword": 1.0,
	&"draw_daggers": -2.0,
	&"draw_sword": 1.0,
	&"ward": 0.0,
	&"slam": 2.0,
	&"roar": 6.0,
	&"winded": -3.0,
	&"fall": 3.0,
}
## O grito e a queda são da arena inteira.
const FAR_SOUNDS: Array[StringName] = [&"roar", &"fall", &"slam"]
const FAR_UNIT_SIZE: float = 14.0

var _cue_players: Dictionary[StringName, AudioStreamPlayer3D] = {}
var _model: KnightModel
var _walked: float = 0.0
var _last_place: Vector3 = Vector3.INF


func _ready() -> void:
	super()
	_find_model.call_deferred()


func _process(_delta: float) -> void:
	var moved: float = (
		Vector2(global_position.x - _last_place.x, global_position.z - _last_place.z).length()
	)

	_last_place = global_position
	_walked += moved if moved < JUMP else 0.0

	if _model != null and _model.wake().is_streaming():
		_walked = 0.0
	elif _walked >= STRIDE:
		_walked = 0.0
		cue(&"step")


## O aviso é o esforço dele; o acerto já soa pela lâmina.
func sound(phase: Phase) -> void:
	sounded.emit(phase)

	if phase == Phase.WINDUP:
		cue(&"effort")


## Um som de VOLUMES; &"cut" é o corte da arma que está nas mãos.
func cue(what: StringName) -> void:
	var named: StringName = what

	if what == &"cut":
		named = &"cut_sword" if _model == null else StringName("cut_%s" % _model.arms().in_hand)

	if VOLUMES.has(named) and is_inside_tree():
		_player_of(named).play()


func _player_of(what: StringName) -> AudioStreamPlayer3D:
	if not _cue_players.has(what):
		var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

		player.bus = BUS
		player.stream = load(SET_PATH % what) as AudioStream
		player.volume_db = VOLUME_DB + VOLUMES[what]
		player.max_distance = HEARING_DISTANCE
		player.unit_size = FAR_UNIT_SIZE if FAR_SOUNDS.has(what) else UNIT_SIZE
		player.max_polyphony = 3
		add_child(player)
		_cue_players[what] = player

	return _cue_players[what]


func _find_model() -> void:
	var found: Array[Node] = get_parent().find_children("*", "KnightModel", true, false)

	if not found.is_empty():
		_model = found[0]
		_model.drew.connect(func(weapon: StringName) -> void: cue(StringName("draw_%s" % weapon)))
		_model.wake().trod.connect(cue.bind(&"stride"))
		_model.wake().leapt.connect(cue.bind(&"rush"))
