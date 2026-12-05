extends GutTest
## Boiar (WaterBuoyancy): madeira sobe e para na superfície, pedra afunda devagar, a água arrasta.

const WOOD: Destruction.Substance = Destruction.Substance.WOOD
const STONE: Destruction.Substance = Destruction.Substance.STONE


func test_submerged_share_is_clamped_and_proportional() -> void:
	assert_eq(WaterBuoyancy.submerged_share(0.0, 1.0, -3.0), 0.0, "acima da água: nada submerso")
	assert_eq(WaterBuoyancy.submerged_share(0.0, 1.0, 9.0), 1.0, "fundo: tudo submerso")
	assert_almost_eq(WaterBuoyancy.submerged_share(0.0, 2.0, 0.5), 0.25, 0.0001)


func test_wood_floats_and_stone_sinks() -> void:
	assert_true(WaterBuoyancy.floats(WOOD))
	assert_false(WaterBuoyancy.floats(STONE))
	assert_false(WaterBuoyancy.floats(Destruction.Substance.EARTH))


func test_wood_rises_when_deeper_than_its_balance() -> void:
	var accel: Vector3 = WaterBuoyancy.acceleration(WOOD, 1.0, Vector3.ZERO, Vector2.ZERO)

	assert_gt(accel.y, WaterBuoyancy.GRAVITY, "madeira inteira na água ganha mais que a gravidade")


func test_wood_balances_at_its_density_share() -> void:
	var balance: float = WaterBuoyancy.DENSITY_BY_SUBSTANCE[WOOD] / WaterBuoyancy.WATER_DENSITY
	var accel: Vector3 = WaterBuoyancy.acceleration(WOOD, balance, Vector3.ZERO, Vector2.ZERO)

	assert_almost_eq(accel.y, WaterBuoyancy.GRAVITY, 0.01, "no ponto de equilíbrio cancela o peso")


func test_stone_never_gains_more_than_its_weight() -> void:
	var accel: Vector3 = WaterBuoyancy.acceleration(STONE, 1.0, Vector3.ZERO, Vector2.ZERO)

	assert_lt(accel.y, WaterBuoyancy.GRAVITY, "pedra inteira na água ainda afunda")
	assert_gt(accel.y, 0.0, "mas a água a segura um pouco")


func test_drag_pulls_velocity_toward_the_flow() -> void:
	var still: Vector3 = WaterBuoyancy.acceleration(WOOD, 0.6, Vector3(3.0, 0.0, 0.0), Vector2.ZERO)
	var swept: Vector3 = WaterBuoyancy.acceleration(WOOD, 0.6, Vector3.ZERO, Vector2(0.0, 2.0))

	assert_lt(still.x, 0.0, "parada a corrente, o arrasto freia")
	assert_gt(swept.z, 0.0, "a correnteza empurra o que está parado")


func test_no_force_out_of_the_water() -> void:
	var accel: Vector3 = WaterBuoyancy.acceleration(WOOD, 0.0, Vector3(4.0, -2.0, 1.0), Vector2.ONE)

	assert_eq(accel, Vector3.ZERO)
