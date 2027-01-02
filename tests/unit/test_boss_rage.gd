extends GutTest
## O berserk do cavaleiro (rage no BossCatalog): bate mais forte sem matar de vida cheia, não larga
## a corrente, troca de arma pela distância e no fim dela anda em volta do herói sem atacar; e os
## sons dele (KnightVoice).

const STEP: float = 1.0 / 60.0


class Target:
	extends Node3D
	var blows: Array[Impact] = []

	func _ready() -> void:
		add_to_group(Destruction.WORLD_IMPACT_GROUP)

	func take_world_impact(impact: Impact, _context: Node3D) -> void:
		blows.append(impact)


const OFTEN_HEARD: Array[StringName] = [&"step", &"effort", &"cut_daggers", &"cut_sword", &"ward"]

var _boss: Boss
var _target: Target
var _rage: Dictionary = BossCatalog.of(&"boss_2")["rage"]


func before_each() -> void:
	_target = Target.new()
	add_child_autofree(_target)
	_boss = Boss.new(&"boss_2")
	_boss.prey = _target
	_boss.ground = func(_x: float, _z: float) -> float: return 0.0
	_boss.seed_random(7)
	add_child_autofree(_boss)
	_boss.set_physics_process(false)
	_target.position = Vector3(0.0, 0.0, 2.0)
	_boss.rouse()
	_step(Boss.RISE_SECONDS + 0.05)
	_boss.phase = 3
	BossVow.finish(_boss)


func test_his_blows_hit_harder_and_none_kills_from_full_health() -> void:
	for move: StringName in BossCatalog.moves_in_phase(&"boss_2", 3):
		for strike: Vector4 in KnightMoves.MOVES[move]["strikes"]:
			var angry: float = BossStrike.angered(strike, _rage).y

			assert_almost_eq(angry, minf(strike.y * 1.25, 99.0), 0.001, move)

	assert_eq(BossCatalog.rage_of(&"boss_2", 2), {})
	_boss._start_move(&"wide_spin")
	_boss._tempo.rest()
	_step(1.0)
	assert_almost_eq(_target.blows[0].energy, 99.0, 0.01)


func test_near_he_goes_on_with_the_daggers_and_far_with_the_sword() -> void:
	assert_true(_followers(&"cross_cuts", 2.0).has(&"drawn_fangs"))
	assert_false(_followers(&"cross_cuts", 6.0).has(&"drawn_fangs"))
	assert_eq(_boss._weapon, KnightArms.SWORD)
	_boss._start_move(&"drawn_fangs")
	assert_eq(_boss._weapon, KnightArms.DAGGERS)
	assert_true(_followers(&"twin_fangs", 6.0).has(&"drawn_judgement"))
	assert_false(_followers(&"twin_fangs", 2.0).has(&"drawn_judgement"))


func test_every_blow_can_go_on_near_and_far() -> void:
	for move: StringName in BossCatalog.moves_in_phase(&"boss_2", 3):
		var info: Dictionary = KnightMoves.MOVES[move]

		# his strings of blows go on by themselves to their end (test_knight_storm.gd,
		# test_knight_waltz.gd)
		if KnightModel.STORM.has_animation(move) or KnightModel.WALTZ.has_animation(move):
			continue

		_boss._weapon = info.get("draws", info["with"])
		# quem recua no golpe (parting_cut) acaba longe do herói
		assert_gt(_ways_on(move, 2.5 + _retreat(info)).size(), 0, "%s, near" % move)
		assert_gt(_ways_on(move, 5.0).size(), 0, "%s, far" % move)


## Dono, 01/01: "só fazer ele sem atacar nesse período é melhor, tipo andando analisando o
## oponente"; "no Elden Ring e DMC é assim, o boss para e se movimenta, não fica cansado".
func test_after_the_chain_he_walks_round_the_hero_and_does_not_strike(
	blow: StringName = use_parameters([&"cross_cuts", &"storm_verdict", &"drawn_fangs"])
) -> void:
	var player: AnimationPlayer = _boss._boss_body()._animation_player
	var walked: float = 0.0
	var place: Vector3

	_target.position = Vector3(0.0, 0.0, 3.0)
	_boss._weapon = KnightMoves.MOVES[blow]["with"]
	_boss._start_move(blow)
	_boss._clock = KnightMoves.MOVES[blow]["strikes"][-1].x
	player.play(blow)
	player.seek(_boss._clock, true)
	_boss._strikes_done = KnightMoves.MOVES[blow]["strikes"].size()
	_boss._chain = 99

	for tick in roundi(1.0 / STEP):
		_move_on(player)

	assert_true(_boss.is_recovering())
	assert_eq(String(player.current_animation), "Walk", "a second later he is walking")

	# the hero goes on hitting him: in the other phases he would have answered
	for hit in 40:
		_boss._footing.take_blow(_boss)

	for tick in roundi(0.8 / STEP):
		place = _boss.global_position
		_move_on(player)
		walked += _boss.global_position.distance_to(place)

	assert_true(_boss.is_recovering(), "he does not strike for 1.9 s")
	assert_gt(walked, 1.0)
	assert_lt(
		_boss.global_basis.z.angle_to(_target.global_position - _boss.global_position),
		0.3,
		"his eyes on the hero"
	)
	_step(0.4)
	assert_false(_boss.is_recovering())


func test_broken_in_the_middle_of_a_change_he_keeps_the_new_weapon() -> void:
	_boss._start_move(&"drawn_fangs")
	_boss._poise = 1.0
	_boss._health_before = _boss.vitals.value(Vitals.Pool.HEALTH) + 5.0
	_boss._stagger(false)

	assert_eq(_boss.state(), Boss.State.BROKEN)
	assert_eq(_boss._boss_body()._model.arms().in_hand, KnightArms.DAGGERS)


func test_the_link_runs_on_into_the_blow() -> void:
	var body: BossBody = _boss._boss_body()
	var player: AnimationPlayer = body._animation_player
	var goes_in: float = KnightMoves.MOVES[&"wide_spin"]["link"]

	_boss._start_move(&"cross_cuts")
	_boss._start_move(&"wide_spin", true)
	assert_eq(player.current_animation, "wide_spin_from_cross_cuts")
	goes_in += player.current_animation_length
	player.advance(player.current_animation_length + 0.01)

	assert_eq(player.current_animation, "wide_spin")
	assert_almost_eq(player.current_animation_position, goes_in, 0.05)
	assert_true(body._is_busy)


## Dono, 21/12: "as variações de cada som parecem o mesmo som".
func test_no_sound_of_his_is_always_the_same_one() -> void:
	for sound: StringName in KnightVoice.VOLUMES:
		var heard: AudioStreamRandomizer = load(KnightVoice.SET_PATH % sound)

		assert_gte(heard.streams_count, 5 if sound in OFTEN_HEARD else 3, sound)


func test_every_sound_of_his_is_there_and_plays() -> void:
	var voice: KnightVoice = _boss._voice as KnightVoice

	assert_not_null(voice)
	await wait_process_frames(2)

	for sound: StringName in KnightVoice.VOLUMES:
		voice.cue(sound)
		assert_not_null(voice._cue_players[sound].stream, sound)

	voice._cue_players.clear()
	voice.cue(&"cut")
	assert_true(voice._cue_players.has(&"cut_sword"))


func _followers(move: StringName, distance: float) -> Dictionary[StringName, bool]:
	var seen: Dictionary[StringName, bool] = {}

	_target.position = Vector3(0.0, 0.0, distance)

	for turn in 60:
		_boss._weapon = KnightMoves.MOVES[move]["with"]
		_boss._start_move(move)
		_boss._follow_up()
		seen[_boss.current_move()] = true

	_boss._weapon = KnightMoves.MOVES[move]["with"]

	return seen


func _retreat(info: Dictionary) -> float:
	return info.get("steps", []).reduce(
		func(sum: float, step: Vector3) -> float: return sum - minf(step.z, 0.0), 0.0
	)


func _ways_on(move: StringName, distance: float) -> Array:
	var in_reach: Array = BossCatalog.moves_in_reach(&"boss_2", 3, distance, false, _boss._weapon)

	return KnightMoves.MOVES[move]["then"][3].filter(in_reach.has)


func _step(seconds: float) -> void:
	for tick in ceili(seconds / STEP):
		_boss._physics_process(STEP)


func _move_on(player: AnimationPlayer) -> void:
	_boss._physics_process(STEP)
	player.advance(STEP)
