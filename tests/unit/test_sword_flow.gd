extends GutTest
## Fluidez do corte de espada (docs/research/espada_fluida.md): o corpo avança no golpe, o corte
## alcança mais, o seguinte entra antes, quem anda solta a recuperação e esquiva e escudo cortam
## o golpe em qualquer quadro.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STEP_SECONDS: float = 1.0 / 60.0
const CUTS: Array[UnarmedFighter.Move] = [
	UnarmedFighter.Move.SLASH_DIAGONAL,
	UnarmedFighter.Move.SLASH_HORIZONTAL,
	UnarmedFighter.Move.SLASH_CHOP,
]

var _fighter: UnarmedFighter
var _started: Array[UnarmedFighter.Move] = []


func before_each() -> void:
	_started.clear()
	_fighter = UnarmedFighter.new()
	_fighter.move_started.connect(_started.append)
	add_child_autofree(_fighter)


func test_each_standing_cut_carries_the_body_exactly_its_lunge_distance() -> void:
	for cut in CUTS:
		_fighter.cancel()
		_start_cut(cut)

		assert_almost_eq(_travel_until_done(), UnarmedFighter.LUNGE_METERS_BY_MOVE[cut], 0.05)


func test_a_cut_lunges_forward_only_inside_its_window() -> void:
	_start_cut(UnarmedFighter.Move.SLASH_DIAGONAL)

	assert_eq(_fighter.lunge_speed(), 0.0, "parado no primeiro quadro")

	_advance(UnarmedFighter.STRIKE_SECONDS_BY_MOVE[UnarmedFighter.Move.SLASH_DIAGONAL] * 0.5)

	assert_gt(_fighter.lunge_speed(), 0.0, "no meio do armar o corpo já vai")

	_advance(1.0)

	assert_eq(_fighter.lunge_speed(), 0.0, "depois do acerto o corpo assenta")


func test_a_cut_started_on_the_move_does_not_lunge() -> void:
	_fighter.is_on_the_move = true
	_start_cut(UnarmedFighter.Move.SLASH_DIAGONAL)
	_advance(0.1)

	assert_eq(_fighter.lunge_speed(), 0.0, "andando, o corpo já segue sozinho")


func test_the_lunge_is_slower_than_any_sprint_and_ends_before_the_strike_settles() -> void:
	var peak: float = 0.0

	_start_cut(UnarmedFighter.Move.SLASH_CHOP)

	for step in 90:
		_fighter.advance(STEP_SECONDS)
		peak = maxf(peak, _fighter.lunge_speed())

	assert_lt(peak, 12.0, "arranque de golpe, não de teletransporte")


func test_the_cut_reaches_farther_than_before() -> void:
	var impact: Impact

	_start_cut(UnarmedFighter.Move.SLASH_DIAGONAL)
	impact = _fighter.impact_of(_fighter.current_move(), Vector3.ZERO, Vector3.FORWARD)

	assert_gt(-impact.origin.z + impact.radius, 2.2, "a borda do corte passa de 2,2 m")


func test_the_next_cut_enters_early_and_already_into_its_clip() -> void:
	var first: UnarmedFighter.Move = UnarmedFighter.Move.SLASH_DIAGONAL
	var chain: float = UnarmedFighter.CHAIN_SECONDS_BY_MOVE[first] - SlashFlow.CHAIN_EARLY_SECONDS

	_start_cut(first)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_advance(chain / SlashFlow.SLASH_SPEED - 0.05)

	assert_eq(_started.size(), 1, "ainda não")

	_advance(0.1)

	assert_eq(_started.size(), 2, "entrou antes do fim da continuação")
	assert_gte(_fighter.move_seconds(), SlashFlow.CHAIN_ENTRY_SECONDS)
	assert_lt(_fighter.move_seconds(), 0.15)


func test_a_press_made_early_is_kept_until_the_chain_point() -> void:
	_start_cut(UnarmedFighter.Move.SLASH_DIAGONAL)
	_advance(0.02)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_advance(UnarmedFighter.CHAIN_SECONDS_BY_MOVE[UnarmedFighter.Move.SLASH_DIAGONAL])

	assert_eq(_started.size(), 2, "o apertar guardado vira o segundo corte")


func test_walking_after_the_strike_drops_the_recovery() -> void:
	var cut: UnarmedFighter.Move = UnarmedFighter.Move.SLASH_DIAGONAL

	_start_cut(cut)
	_advance(UnarmedFighter.STRIKE_SECONDS_BY_MOVE[cut] + 0.05)
	_fighter.is_on_the_move = true
	_advance(0.01)

	assert_true(_fighter.is_attacking(), "antes do ponto de encadeamento segue o golpe")

	_advance(UnarmedFighter.CHAIN_SECONDS_BY_MOVE[cut])

	assert_false(_fighter.is_attacking(), "andando, a recuperação é solta")


func test_a_queued_cut_wins_over_walking() -> void:
	_start_cut(UnarmedFighter.Move.SLASH_DIAGONAL)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_fighter.is_on_the_move = true
	_advance(UnarmedFighter.CHAIN_SECONDS_BY_MOVE[UnarmedFighter.Move.SLASH_DIAGONAL])

	assert_eq(_started.size(), 2)


func test_the_shield_cuts_a_cut_at_any_moment() -> void:
	_start_cut(UnarmedFighter.Move.SLASH_DIAGONAL)
	_advance(0.05)
	_fighter.set_blocking(true)

	assert_false(_fighter.is_attacking())


func test_the_dodge_cuts_a_cut_at_any_moment() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController
	var player_fighter: UnarmedFighter

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	player = PLAYER_SCENE.instantiate()
	add_child_autofree(player)
	await wait_physics_frames(20)
	player_fighter = player.get_node("UnarmedFighter")
	player_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	player.get_node("PlayerDodge").start(Vector3.RIGHT)

	assert_false(player_fighter.is_attacking())


## Começa o corte pedido: os de trás da sequência entram encadeados pelo apertar guardado.
func _start_cut(cut: UnarmedFighter.Move) -> void:
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)

	while _fighter.current_move() != cut:
		_fighter.request_attack(UnarmedFighter.Attack.SLASH)
		_advance_to_next_move()


func _travel_until_done() -> float:
	var meters: float = 0.0

	for step in 60:
		meters += _fighter.lunge_speed() * STEP_SECONDS
		_fighter.advance(STEP_SECONDS)

	return meters


func _advance_to_next_move() -> void:
	var count: int = _started.size()

	while _started.size() == count:
		_fighter.advance(STEP_SECONDS)


func _advance(seconds: float) -> void:
	for step in ceili(seconds / STEP_SECONDS):
		_fighter.advance(STEP_SECONDS)
