class_name TidewakeSpray
extends Node3D
## Nasce só com a lança na mão direita. Na troca de corpo ou arma, sai com a malha.

const SURF: Color = IronSurge.SURF
const DEEP: Color = IronSurge.DEEP
const RUSH: AudioStream = preload("res://art/audio/tide_rush.wav")
const DRAW: AudioStream = preload("res://art/audio/tide_draw.wav")
const BREAK: AudioStream = preload("res://art/audio/tide_break.wav")

var _fighter: UnarmedFighter
var _model: CharacterModel
var _mount: Node
var _wake: BladeTrail = BladeTrail.new()
var _light: OmniLight3D = OmniLight3D.new()
var _audio: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _turns: int = 0


static func mount(weapon: Node3D, model: CharacterModel) -> void:
	var fighter: UnarmedFighter = model.get_parent().get_node_or_null(^"UnarmedFighter")
	var tip: Node3D = weapon.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)
	var base: Node3D = weapon.find_child(WeaponHands.BLADE_BASE_MARKER, true, false)
	if fighter == null or tip == null or base == null:
		return

	var spray: TidewakeSpray = TidewakeSpray.new()
	spray._fighter = fighter
	spray._model = model
	spray._mount = weapon.get_parent()
	spray._wake.follow(base, tip)
	tip.add_child(spray)


func _ready() -> void:
	add_child(_wake)
	add_child(_audio)
	add_child(_light)
	_wake.color = Color(0.24, 1.25, 1.18, 0.55)
	_wake.aged_color = DEEP
	_wake.is_soft_inside = true
	_wake.taper = 0.72
	_wake.inner_share = 0.06
	_wake.life_seconds = 0.23
	_wake.echoes = [Vector3(1.05, 1.086, 0.81), Vector3(0.52, 0.54, 0.58)]
	_audio.bus = &"Effects"
	_audio.max_distance = 30.0
	_light.light_color = Color("70f9de")
	_light.omni_range = 1.85
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_fighter.move_started.connect(_prime)
	_fighter.move_finished.connect(_end)
	_fighter.strike_reached.connect(_strike)
	_fighter.swing_started.connect(_swish)
	set_process(false)


func _live() -> bool:
	return (
		is_inside_tree() and not _mount.is_queued_for_deletion() and TidewakeMove.applies(_fighter)
	)


func _prime(move: FighterMoves.Move) -> void:
	_end()
	if not _live():
		return

	set_process(true)
	if TidewakeMove.raises_iron(move):
		_play(DRAW, -8.0, 1.0)


func _process(_delta: float) -> void:
	if not _live():
		_end()
		return

	var move: FighterMoves.Move = _fighter.current_move()
	var phase: float = _fighter.move_seconds() / FighterMoves.STRIKE_SECONDS_BY_MOVE[move]
	var strong: bool = TidewakeMove.raises_iron(move)
	var light: float = smoothstep(0.04, 0.94, phase) * (1.0 - smoothstep(1.04, 1.36, phase))
	_light.light_energy = light * (1.84 if strong else 0.59)

	if not strong or phase > 1.02 or HitFreeze.is_held(_fighter.get_parent()):
		_wake.stop_cut()
	elif phase > 0.17 and not _wake.is_cutting_now() and not _fighter.is_plunging():
		_wake.start_cut()


func _end() -> void:
	_wake.stop_cut()
	_light.light_energy = 0.0
	if _audio.stream == DRAW:
		_audio.stop()
	set_process(false)


func _swish(_attack: UnarmedFighter.Attack) -> void:
	if _live() and not TidewakeMove.raises_iron(_fighter.current_move()):
		_turns += 1
		_play(RUSH, -8.0, 0.90 + 0.09 * (_turns % 3))


func _strike(move: FighterMoves.Move) -> void:
	if not _live() or not TidewakeMove.raises_iron(move):
		return

	var body: Node3D = _fighter.get_parent()
	var player: PlayerController = body as PlayerController
	var forward: Vector3 = _model.global_basis.z
	if player != null and not player.lock_facing.is_zero_approx():
		forward = player.lock_facing

	forward = forward.slide(Vector3.UP).normalized()
	var impact: Impact = _fighter.impact_of(move, body.global_position, forward)
	var point: Vector3 = impact.origin
	point.y = body.global_position.y
	var surge: IronSurge = IronSurge.new()
	body.add_child(surge)
	surge.burst(point, forward, move == FighterMoves.Move.SLASH_PLUNGE)
	_play(BREAK, -3.0, 0.94 if move == FighterMoves.Move.SLASH_PLUNGE else 1.0)


func _play(sound: AudioStream, db: float, pitch: float) -> void:
	_audio.stream = sound
	_audio.volume_db = db
	_audio.pitch_scale = pitch
	_audio.play()
