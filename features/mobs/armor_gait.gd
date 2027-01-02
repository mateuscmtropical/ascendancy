class_name ArmorGait
extends RefCounted
## As pernas da armadura viva entre um golpe e outro: para a frente, de lado ou de costas, cada rumo
## tem o clipe dele (tools_src/armor_gaits.py), no ritmo do chão, e de um para o outro a passada
## continua no mesmo pé. Antes havia só o andar e a corrida para a frente, com o quadril torcido até
## o rumo: de lado e de costas ela andava dura (o dono, 31/12: "a movimentação ainda está bem
## travada"). Números do Claude, o dono não escolheu.

enum Way { AHEAD, LEFT, BACK, RIGHT }

## De cada clipe: a quantos m/s o chão passa sob o pé de apoio, no corpo do tamanho do herói, e que
## parte da volta esse pé fica no chão.
const STEPS: Dictionary[String, Dictionary] = {
	ArmorTactics.WARRIOR:
	{
		&"Walk": Vector2(1.25, 0.62),
		&"Run": Vector2(4.8, 0.29),
		&"Side_L": Vector2(1.9, 0.56),
		&"Side_R": Vector2(1.9, 0.56),
		&"Back": Vector2(1.5, 0.6),
	},
	ArmorTactics.ASSASSIN:
	{
		&"Walk": Vector2(1.25, 0.6),
		&"Prowl": Vector2(2.4, 0.42),
		&"Run": Vector2(4.8, 0.28),
		&"Side_L": Vector2(2.8, 0.42),
		&"Side_R": Vector2(2.8, 0.42),
		&"Back": Vector2(2.6, 0.42),
	},
	ArmorTactics.ARCHER:
	{
		&"Walk": Vector2(1.25, 0.61),
		&"Run": Vector2(4.8, 0.28),
		&"Side_L": Vector2(1.9, 0.52),
		&"Side_R": Vector2(1.9, 0.52),
		&"Back": Vector2(1.9, 0.54),
	},
	ArmorTactics.MAGE:
	{
		&"Walk": Vector2(1.25, 0.62),
		&"Run": Vector2(4.8, 0.29),
		&"Side_L": Vector2(1.7, 0.56),
		&"Side_R": Vector2(1.7, 0.56),
		&"Back": Vector2(1.6, 0.58),
	},
}
## Onde os pés (esquerdo e direito) ficam na guarda de cada classe: para a esquerda e para a
## frente, em metros.
const GUARDS: Dictionary[String, Array] = {
	ArmorTactics.WARRIOR: [Vector2(0.09, 0.34), Vector2(-0.2, -0.32)],
	ArmorTactics.ASSASSIN: [Vector2(0.26, -0.4), Vector2(-0.16, 0.34)],
	ArmorTactics.ARCHER: [Vector2(0.1, 0.32), Vector2(-0.18, -0.3)],
	ArmorTactics.MAGE: [Vector2(0.12, 0.24), Vector2(-0.16, -0.22)],
}
## No passo de lado cada pé anda no trilho dele: o esquerdo, isto (m) à frente do quadril; o
## direito, atrás. De costas, esta parte disso, com os pés mais abertos (x) que para a frente.
const RAILS: Dictionary[String, float] = {
	ArmorTactics.WARRIOR: 0.15,
	ArmorTactics.ASSASSIN: -0.17,
	ArmorTactics.ARCHER: 0.15,
	ArmorTactics.MAGE: 0.15,
}
const STANCES: Dictionary[Way, Vector2] = {
	Way.AHEAD: Vector2(0.08, 0.0),
	Way.LEFT: Vector2(0.0, 1.0),
	Way.BACK: Vector2(0.12, 0.3),
	Way.RIGHT: Vector2(0.0, 1.0),
}
## O pé pousa a esta parte do passo adiante do corpo.
const LANDS: float = 0.46
## Entre quantos instantes do clipe novo procura o mais parecido, e quanto conta a distância do pé
## que nele está no ar: esse muda de lugar dando o passo.
const LOOKS: int = 32
const IN_THE_AIR: float = 0.3
## Para a frente, do mais lento ao mais rápido; nem toda classe tem todos.
const AHEAD_CLIPS: Array[StringName] = [&"Walk", &"Prowl", &"Run"]
const CLIP_BY_WAY: Dictionary[Way, StringName] = {
	Way.LEFT: &"Side_L", Way.BACK: &"Back", Way.RIGHT: &"Side_R"
}
## O ângulo (rad) de cada rumo, da frente do corpo para a esquerda.
const ANGLES: Dictionary[Way, float] = {
	Way.AHEAD: 0.0, Way.LEFT: PI * 0.5, Way.BACK: PI, Way.RIGHT: -PI * 0.5
}
## O rumo só troca passando isto (rad) da divisa, e a marcha, esta parte da velocidade dela: na
## beira, o clipe trocava a cada quadro.
const KEEPS_WAY: float = 0.2
const KEEPS_GEAR: float = 0.08
## O ritmo do clipe não passa disto; sai andando acima de STILL.y (m/s) e para abaixo de STILL.x.
const RATE: Vector2 = Vector2(0.55, 1.7)
const STILL: Vector2 = Vector2(0.12, 0.3)
const BLEND_SECONDS: float = 0.18
const STOP_SECONDS: float = 0.24
const STEP_SOUND: AudioStream = preload("res://art/audio/creatures/armor_step.tres")
const STEP_CHANNEL: StringName = &"armor_step"
const STEP_BUDGET_GAP: float = 0.14
const STEP_VOLUME_DB: float = -7.0
const STEP_UNIT_SIZE: float = 4.5
const STEP_MAX_DISTANCE: float = 24.0

var _body: CreatureBody
var _steps: Dictionary
var _gears: Array
var _role: String
var _way: Way = Way.AHEAD
var _gear: int = 0
var _is_moving: bool = false
var _step_player: AudioStreamPlayer3D
var _step_phase: float = 1.0


static func of_role(role: String, body: CreatureBody) -> ArmorGait:
	var gait: ArmorGait = ArmorGait.new()

	gait._role = role if STEPS.has(role) else ArmorTactics.WARRIOR
	gait._steps = STEPS[gait._role]
	gait._gears = AHEAD_CLIPS.filter(func(clip: StringName) -> bool: return clip in gait._steps)
	gait._body = body

	return gait


## O clipe deste quadro, com o corpo a speed (m/s, no tamanho do herói).
func pace(speed: float) -> void:
	var player: AnimationPlayer = _body._animation_player
	var clip: StringName = CreatureBody.IDLE_CLIP
	var rate: float = 1.0
	var way: float = 0.0

	_is_moving = speed > (STILL.x if _is_moving else STILL.y)

	if _is_moving:
		way = _heading()
		_turn_to(way)
		way = angle_difference(ANGLES[_way], way)
		clip = _clip_at(speed)
		rate = clampf(speed / _steps[clip].x, RATE.x, RATE.y)

	_turn_hips(way)

	if player.current_animation != clip:
		_change(player, clip)

	player.speed_scale = rate
	_track_step(player, clip)


## Plays one metallic armor footstep if the global armor_step voice budget allows it.
func play_step() -> bool:
	if _body == null or not _body.is_inside_tree():
		return false

	if not VoiceBudget.claim(STEP_CHANNEL, STEP_BUDGET_GAP):
		return false

	if _step_player == null:
		_step_player = AudioStreamPlayer3D.new()
		var wearer := _body.get_parent() as Creature
		_step_player.stream = (
			KeepSounds.bank(KeepSounds.role(wearer) + "_step")
			if KeepSounds.serves(wearer)
			else STEP_SOUND
		)
		_step_player.bus = Destruction.SOUND_BUS
		_step_player.volume_db = STEP_VOLUME_DB
		_step_player.unit_size = STEP_UNIT_SIZE
		_step_player.max_distance = STEP_MAX_DISTANCE
		_body.add_child(_step_player)

	_step_player.play()

	return true


func _track_step(player: AnimationPlayer, clip: StringName) -> void:
	if (
		not _is_moving
		or not player.is_playing()
		or not (clip in _steps)
		or player.current_animation_length <= 0.0
	):
		_step_phase = 1.0
		return

	var phase: float = fposmod(
		player.current_animation_position / player.current_animation_length * 2.0, 1.0
	)

	if phase < _step_phase:
		play_step()

	_step_phase = phase


## O rumo de agora (Way), para quem toca só o tronco por cima das pernas.
func way() -> Way:
	return _way


## Para onde o corpo vai, da frente dele (rad, para a esquerda).
func _heading() -> float:
	var velocity: Vector3 = Vector3.ZERO if _body._feet == null else _body._feet._pace

	if velocity.is_zero_approx():
		return ANGLES[_way]

	return StrideTurn.angle_from(_body.global_basis.z, velocity)


func _turn_to(heading: float) -> void:
	if absf(angle_difference(ANGLES[_way], heading)) < PI * 0.25 + KEEPS_WAY:
		return

	for way: Way in ANGLES:
		if (
			absf(angle_difference(ANGLES[way], heading))
			< absf(angle_difference(ANGLES[_way], heading))
		):
			_way = way


## O que falta do rumo do clipe até o do corpo é do quadril (StrideTurn).
func _turn_hips(way: float) -> void:
	if _body._feet != null and _body._feet._stride != null:
		_body._feet._stride.travel(way)


func _clip_at(speed: float) -> StringName:
	if _way != Way.AHEAD:
		return CLIP_BY_WAY[_way]

	while _gear < _gears.size() - 1 and speed > _limit(_gear) * (1.0 + KEEPS_GEAR):
		_gear += 1

	while _gear > 0 and speed < _limit(_gear - 1) * (1.0 - KEEPS_GEAR):
		_gear -= 1

	return _gears[_gear]


## A velocidade em que esta marcha e a seguinte tocam igualmente longe do ritmo delas.
func _limit(gear: int) -> float:
	return sqrt(_steps[_gears[gear]].x * _steps[_gears[gear + 1]].x)


## De um clipe para o outro a passada continua: o novo entra no instante em que o pé do chão está
## mais perto de onde estava (parada, na guarda).
func _change(player: AnimationPlayer, clip: StringName) -> void:
	var from: StringName = player.current_animation
	var feet: Array = GUARDS[_role]

	if clip == CreatureBody.IDLE_CLIP:
		player.play(clip, STOP_SECONDS)

		return

	if player.is_playing() and from in _steps:
		feet = _feet_at(from, player.current_animation_position / player.current_animation_length)

	player.play(clip, BLEND_SECONDS)
	player.seek(_nearest(clip, feet) * player.current_animation_length)
	if player.current_animation_length > 0.0:
		_step_phase = fposmod(
			player.current_animation_position / player.current_animation_length * 2.0, 1.0
		)


## O instante de clip (parte da volta) com os pés mais perto de feet.
func _nearest(clip: StringName, feet: Array) -> float:
	var best: float = 0.0
	var least: float = INF

	for look in LOOKS:
		var at: float = float(look) / LOOKS
		var there: Array = _feet_at(clip, at)
		var far: float = (
			feet[0].distance_squared_to(there[0]) * _weight(clip, at)
			+ feet[1].distance_squared_to(there[1]) * _weight(clip, at - 0.5)
		)

		if far < least:
			least = far
			best = at

	return best


## Onde está cada pé, do meio do corpo: a conta de footfall() em tools_src/armor_gaits.py.
func _feet_at(clip: StringName, at: float) -> Array:
	var step: Vector2 = _steps[clip]
	var way: Way = _way_of(clip)
	var ahead: Vector2 = Vector2.from_angle(PI * 0.5 - ANGLES[way])
	var left: Vector2 = STANCES[way] * Vector2(1.0, RAILS[_role])
	var length: float = _body._animation_player.get_animation(clip).length

	return [left + ahead * _gone(step, length, at), ahead * _gone(step, length, at - 0.5) - left]


func _weight(clip: StringName, at: float) -> float:
	return 1.0 if fposmod(at, 1.0) <= _steps[clip].y else IN_THE_AIR


## Quanto adiante do lugar dele está o pé que pousou há at da volta de length segundos.
static func _gone(step: Vector2, length: float, at: float) -> float:
	var own: float = fposmod(at, 1.0)
	var long: float = step.x * step.y * length
	var swung: float = (own - step.y) / (1.0 - step.y)

	if own <= step.y:
		return long * (LANDS - own / step.y)

	return lerpf(long * (LANDS - 1.0), long * LANDS, smoothstep(0.0, 1.0, swung))


static func _way_of(clip: StringName) -> Way:
	var way: Variant = CLIP_BY_WAY.find_key(clip)

	return Way.AHEAD if way == null else way as Way
