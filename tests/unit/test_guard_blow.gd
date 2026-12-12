extends GutTest
## Golpe com o escudo erguido (pedido do dono, 12/12): o golpe sai e abre a guarda enquanto dura;
## acabado ele, o escudo volta sozinho se o botão segue apertado, e fica embaixo se foi solto.

const STEP_SECONDS: float = 1.0 / 60.0
const SLASH: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH

var _fighter: UnarmedFighter


func before_each() -> void:
	_fighter = UnarmedFighter.new()
	add_child_autofree(_fighter)


func test_raised_shield_cuts_the_blow_and_a_blow_opens_it_until_it_ends() -> void:
	_fighter.request_attack(SLASH)
	_fighter.set_blocking(true)

	assert_false(_fighter.is_attacking(), "raising the shield cuts the slash")
	assert_true(_fighter.is_blocking())

	_fighter.request_attack(SLASH)

	assert_true(_fighter.is_attacking(), "the blow leaves from behind the shield")
	assert_false(_fighter.is_blocking(), "and the guard is open while it lasts")

	_advance(UnarmedFighter.LENGTH_SECONDS_BY_MOVE[_fighter.current_move()] + STEP_SECONDS)

	assert_false(_fighter.is_attacking())
	assert_true(_fighter.is_blocking(), "the button still held, the shield comes back up")


func test_shield_let_go_during_the_blow_stays_down_after_it() -> void:
	_fighter.set_blocking(true)
	_fighter.request_attack(SLASH)
	_fighter.set_blocking(false)

	assert_true(_fighter.is_attacking(), "letting the shield go does not cut the blow")

	_advance(UnarmedFighter.LENGTH_SECONDS_BY_MOVE[_fighter.current_move()] + STEP_SECONDS)

	assert_false(_fighter.is_blocking())


func _advance(seconds: float) -> void:
	for step in ceili(seconds / STEP_SECONDS):
		_fighter.advance(STEP_SECONDS)
