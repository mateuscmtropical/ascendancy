extends GutTest
## Os cortes de espada no padrão Disney (docs/review/disney_referencias.md): o corpo desenrola do
## chão para a ponta (o quadril gira mais rápido antes do tronco, e o tronco antes da mão), o
## clipe tem 60 chaves por segundo (o corte de 2 quadros passa pelo arco, não pula de corda em
## corda) e o golpe passa do ponto e volta (follow-through) sem mudar o quadro do golpe nem o
## comprimento do clipe, que o lutador usa (UnarmedFighter).

const MELEE_LIBRARY: AnimationLibrary = preload("res://art/animations/melee.glb")
const CHARACTER_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const SAMPLE_SECONDS: float = 1.0 / 120.0
const CUTS: Array[UnarmedFighter.Move] = [
	UnarmedFighter.Move.SLASH_DIAGONAL,
	UnarmedFighter.Move.SLASH_HORIZONTAL,
	UnarmedFighter.Move.SLASH_CHOP,
]
## Do quadril à mão da espada: cada um chega ao giro mais rápido depois do anterior.
const CHAIN: Array[StringName] = [&"pelvis", &"spine_03", &"hand_r"]
## Folga na ordem dos picos (s): meio quadro a 60 por segundo.
const PEAK_TOLERANCE_SECONDS: float = 1.0 / 120.0
## Do fim da armação ao golpe (s), onde a lâmina anda mais: chave a cada 1/60 s, com folga (o
## otimizador do import tira chaves das poses seguradas, não do golpe).
const STRIKE_WINDOW_SECONDS: float = 0.1
const MAX_KEY_GAP_SECONDS: float = 1.0 / 60.0 + 0.002
const KEYED_BONE: StringName = &"hand_r"

var _skeleton: Skeleton3D
var _player: AnimationPlayer


func before_each() -> void:
	var holder: Node3D = Node3D.new()
	var body: Node3D = CHARACTER_SCENE.instantiate()

	_player = AnimationPlayer.new()
	body.name = &"Body"
	holder.add_child(body)
	holder.add_child(_player)
	add_child_autofree(holder)
	_player.root_node = NodePath("../Body")
	_player.add_animation_library(&"melee", MELEE_LIBRARY)
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0]


func test_the_body_unwinds_from_the_hips_to_the_hand(
	cut: UnarmedFighter.Move = use_parameters(CUTS)
) -> void:
	var peaks: Array[float] = _fastest_moments(cut)

	assert_lte(peaks[0], peaks[1] + PEAK_TOLERANCE_SECONDS, "the hips lead the chest %s" % [peaks])
	assert_lte(peaks[1], peaks[2] + PEAK_TOLERANCE_SECONDS, "the chest leads the hand %s" % [peaks])


func test_the_strike_is_keyed_sixty_times_a_second(
	cut: UnarmedFighter.Move = use_parameters(CUTS)
) -> void:
	var clip: Animation = _player.get_animation(UnarmedFighter.ANIMATION_BY_MOVE[cut])
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[cut]
	var gap: float = _widest_key_gap(clip, strike - STRIKE_WINDOW_SECONDS, strike)

	assert_lte(gap, MAX_KEY_GAP_SECONDS, "the blade is drawn through its arc")


func test_the_cut_keeps_the_fighter_times(cut: UnarmedFighter.Move = use_parameters(CUTS)) -> void:
	var clip: Animation = _player.get_animation(UnarmedFighter.ANIMATION_BY_MOVE[cut])

	assert_almost_eq(clip.length, UnarmedFighter.LENGTH_SECONDS_BY_MOVE[cut], 1.0 / 60.0)


## Instante (s) em que cada osso de CHAIN gira mais rápido no mundo, da armação ao golpe.
func _fastest_moments(cut: UnarmedFighter.Move) -> Array[float]:
	var clip: StringName = UnarmedFighter.ANIMATION_BY_MOVE[cut]
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[cut]
	var peaks: Array[float] = []
	var fastest: Array[float] = []
	var before: Array[Quaternion] = _turns_at(clip, 0.0)

	peaks.resize(CHAIN.size())
	fastest.resize(CHAIN.size())
	fastest.fill(0.0)

	for sample in range(1, int(strike / SAMPLE_SECONDS) + 1):
		var now: Array[Quaternion] = _turns_at(clip, sample * SAMPLE_SECONDS)

		_keep_faster(before, now, sample * SAMPLE_SECONDS, fastest, peaks)
		before = now

	return peaks


func _keep_faster(
	before: Array[Quaternion],
	now: Array[Quaternion],
	seconds: float,
	fastest: Array[float],
	peaks: Array[float]
) -> void:
	for index in CHAIN.size():
		var speed: float = before[index].angle_to(now[index])

		if speed > fastest[index]:
			fastest[index] = speed
			peaks[index] = seconds


func _turns_at(clip: StringName, seconds: float) -> Array[Quaternion]:
	var turns: Array[Quaternion] = []

	_player.play(clip)
	_player.seek(seconds, true)

	for bone in CHAIN:
		var pose: Transform3D = _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))

		turns.append(pose.basis.get_rotation_quaternion())

	return turns


func _rotation_track(clip: Animation, bone: StringName) -> int:
	for track in clip.get_track_count():
		var is_turn: bool = clip.track_get_type(track) == Animation.TYPE_ROTATION_3D

		if is_turn and clip.track_get_path(track).get_concatenated_subnames() == bone:
			return track

	return -1


func _widest_key_gap(clip: Animation, from_seconds: float, to_seconds: float) -> float:
	var track: int = _rotation_track(clip, KEYED_BONE)
	var times: Array[float] = []
	var widest: float = 0.0

	for key in clip.track_get_key_count(track):
		var seconds: float = clip.track_get_key_time(track, key)

		if seconds >= from_seconds and seconds <= to_seconds:
			times.append(seconds)

	for index in range(1, times.size()):
		widest = maxf(widest, times[index] - times[index - 1])

	return widest if times.size() > 1 else INF
