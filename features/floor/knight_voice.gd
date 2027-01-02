class_name KnightVoice
extends CreatureVoice
## O som do Cavaleiro renegado (Boss): a armadura a cada passo, o corte de cada arma, o saque, o
## aço quando o golpe do herói não entra, o baque no chão, o brado do berserk e a queda. Gravações
## CC0 do repo, misturadas em tools_src/compose_keep_foley.py. No lugar do grito de bandido a
## cada golpe (dono, 21/12: "efeito sonoro é estranho e pouco"), só o fôlego do começo do golpe.
## Correndo ou vindo do trono, cada pé soa quando toca o chão (KnightWake). Dono, 28/12: os sons
## dele seguem os da luta que ele mandou. Volumes e passada são números do Claude.

const SET_PATH: String = "res://art/audio/keep/knight_%s.tres"
## Metros andados entre um passo e outro, no tamanho dele, e o quadro que anda mais que JUMP não é
## passo (ele foi posto noutro lugar).
const STRIDE: float = 1.3
const JUMP: float = 1.0
## The fire of the blade in his hands, heard by who is near him: how loud (dB) where it burns whole
## and how far (m) that is (owner, 01/01: fire on the great sword).
const BURNING: AudioStream = preload("res://art/audio/keep/burning.tres")
const BURNING_DB: float = -14.0
const BURNING_RAGE_DB: float = 3.0
const BURNING_RAGE_PITCH: float = 0.82
const BURNING_SIZE: float = 2.5
## Som -> volume (dB) sobre o das vozes.
const VOLUMES: Dictionary[StringName, float] = {
	&"rise": 1.0,
	&"step": -8.0,
	&"stride": -6.0,
	&"march": -1.0,
	&"rush": -1.0,
	&"effort": -4.0,
	&"hurt": -3.0,
	&"cut_daggers": 4.0,
	&"cut_sword": 3.0,
	&"crackle": -2.0,
	&"blaze": 1.0,
	&"draw_daggers": -2.0,
	&"draw_sword": 1.0,
	&"plant": 6.0,
	&"call": 2.0,
	&"rip": 4.0,
	&"catch": 5.0,
	&"ward": 0.0,
	&"slam": 2.0,
	&"roar": 6.0,
	&"fall": 3.0,
}
## O grito e a queda são da arena inteira.
const FAR_SOUNDS: Array[StringName] = [
	&"rise", &"roar", &"fall", &"slam", &"plant", &"call", &"rip", &"catch", &"march"
]
const FAR_UNIT_SIZE: float = 14.0

var _cue_players: Dictionary[StringName, AudioStreamPlayer3D] = {}
var _model: KnightModel
var _burning: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _walked: float = 0.0
var _last_place: Vector3 = Vector3.INF


func _ready() -> void:
	super()
	_burning.stream = BURNING
	_burning.bus = BUS
	_burning.unit_size = BURNING_SIZE
	_burning.max_distance = HEARING_DISTANCE
	add_child(_burning)
	_find_model.call_deferred()


func _process(_delta: float) -> void:
	var moved: float = (
		Vector2(global_position.x - _last_place.x, global_position.z - _last_place.z).length()
	)

	_last_place = global_position
	_walked += moved if moved < JUMP else 0.0
	_burn(0.0 if _model == null else _model.arms().burning())

	if _model != null and _model.wake().is_heard_treading():
		_walked = 0.0
	elif _walked >= STRIDE:
		_walked = 0.0
		cue(&"step")


## O aviso é o esforço dele; o acerto já soa pela lâmina.
func sound(phase: Phase) -> void:
	sounded.emit(phase)

	if phase == Phase.WINDUP:
		cue(&"effort")


## Um som de VOLUMES; &"cut" é o corte da arma que está nas mãos, com o poder que ela tem.
func cue(what: StringName) -> void:
	var named: StringName = what

	if what == &"cut":
		named = &"cut_sword" if _model == null else StringName("cut_%s" % _model.arms().in_hand)
		_cue_power()
	elif what == &"roar" and _model != null and _model.is_kindled():
		cue(&"blaze")
		cue(&"crackle")

	if VOLUMES.has(named) and is_inside_tree():
		_player_of(named).play()


## The fire and the lightning there are on the weapon in his hands.
func _cue_power() -> void:
	var power: Vector2 = Vector2.ZERO

	if _model != null:
		power = KnightPower.of(_model.arms().in_hand, _model.is_kindled())

	if power.x > 0.0:
		cue(&"blaze")

	if power.y > 0.0:
		cue(&"crackle")


func _burn(share: float) -> void:
	var is_raging: bool = _model != null and _model.is_kindled()
	var base_db: float = BURNING_DB + (BURNING_RAGE_DB if is_raging else 0.0)

	_burning.pitch_scale = BURNING_RAGE_PITCH if is_raging else 1.0
	_burning.volume_db = base_db + linear_to_db(maxf(share, 0.001))

	if _burning.playing != (share > 0.0):
		_burning.playing = share > 0.0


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
		_model.drew.connect(_cue_draw)
		_model.cued.connect(cue)
		_model.wake().trod.connect(_cue_tread)
		_model.wake().leapt.connect(cue.bind(&"rush"))


func _cue_tread() -> void:
	cue(&"march" if _model.wake().is_marching() else &"stride")


## The weapon that came to his hands, and its power as it takes.
func _cue_draw(weapon: StringName) -> void:
	cue(StringName("draw_%s" % weapon))
	_cue_power()
