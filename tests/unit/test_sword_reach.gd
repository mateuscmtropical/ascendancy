extends GutTest
## O corte de espada: andando ele vai no tronco e o corpo segue; o alcance nunca pega atrás do
## corpo; com a mira travada ele desce ou sobe até o alvo à frente.

var _fighter: UnarmedFighter


func before_each() -> void:
	_fighter = UnarmedFighter.new()
	add_child_autofree(_fighter)


func test_a_cut_started_walking_keeps_the_body_travelling() -> void:
	_fighter.is_on_the_move = true
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)

	assert_false(_fighter.is_committed(), "the cut rides on the walking legs")
	assert_false(_fighter.holds_feet(), "the body keeps travelling")


func test_a_cut_started_standing_owns_the_body_but_a_light_blade_frees_the_feet() -> void:
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)

	assert_true(_fighter.is_committed())
	assert_false(_fighter.holds_feet(), "the short sword never slows the walk (owner request)")


func test_a_heavy_weapon_cut_holds_the_feet() -> void:
	_fighter.weapon_weight = UnarmedFighter.HEAVY_WEAPON_WEIGHT
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)

	assert_true(_fighter.holds_feet())


func test_the_cut_never_reaches_behind_the_body() -> void:
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)

	var impact: Impact = _fighter.impact_of(_fighter.current_move(), Vector3.ZERO, Vector3.FORWARD)
	var nearest_forward: float = -(impact.origin.z) - impact.radius

	assert_gt(nearest_forward, 0.1, "the back edge of the cut stays in front of the body")


func test_a_locked_cut_goes_down_to_a_low_target() -> void:
	var low_target: Vector3 = Vector3(0.0, -0.6, -1.4)
	var impact: Impact

	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_fighter.aim_point = low_target
	impact = _fighter.impact_of(_fighter.current_move(), Vector3.ZERO, Vector3.FORWARD)

	assert_lt(impact.direction.y, -0.4, "aimed downward")
	assert_lt(impact.origin.distance_to(low_target), impact.radius, "the target is inside the cut")


func test_a_locked_target_behind_the_body_is_not_hit() -> void:
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_fighter.aim_point = Vector3(0.0, 1.0, 1.0)

	var impact: Impact = _fighter.impact_of(_fighter.current_move(), Vector3.ZERO, Vector3.FORWARD)

	assert_lt(impact.origin.z, 0.0, "still cuts in front")
