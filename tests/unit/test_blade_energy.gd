extends GutTest
## O azul da espada do cavaleiro é poder que se mexe (dono, 21/12), não aço pintado: material
## animado, línguas e fagulhas que vêm no próprio .glb, com a força de cada momento.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const KNIGHT: PackedScene = preload("res://features/floor/knight_model.tscn")
const SWORD: PackedScene = preload("res://art/weapons/espada_renegada.glb")
const BLADE_SHADER: Shader = preload("res://art/shaders/blade_energy.gdshader")


func test_the_blue_of_the_blade_is_the_animated_material_and_the_steel_is_not() -> void:
	var sword: Node3D = SWORD.instantiate()
	var energy: BladeEnergy = BladeEnergy.of(sword)

	add_child_autofree(sword)
	assert_not_null(energy)

	var blade: MeshInstance3D = BladeEnergy.blade_of(sword)
	var surface: int = PowerWisps.surface_of(blade.mesh)
	var blue: ShaderMaterial = blade.get_active_material(surface)

	assert_eq(blade.mesh.get_surface_count(), 2, "dark steel and power")
	assert_eq(blue.shader, BLADE_SHADER)
	assert_true(BLADE_SHADER.code.contains("TIME"), "it moves")
	assert_true(blade.get_active_material(1 - surface) is StandardMaterial3D, "the flat is steel")


func test_tongues_leave_both_edges_and_no_light_is_added() -> void:
	var sword: Node3D = SWORD.instantiate()

	add_child_autofree(sword)

	var tongues: MeshInstance3D = BladeEnergy.of(sword)._tongues
	var box: AABB = tongues.mesh.get_aabb()

	assert_lt(box.position.x, -0.1, "from the left wing")
	assert_gt(box.end.x, 0.1, "from the right wing")
	assert_gt(box.size.y, 1.0, "along the whole blade")
	assert_eq(sword.find_children("*", "Light3D", true, false), [])


func test_other_swords_have_no_energy() -> void:
	var plain: Node3D = (load("res://art/weapons/espada_longa.glb") as PackedScene).instantiate()

	add_child_autofree(plain)

	assert_null(BladeEnergy.of(plain))
	assert_null(BladeEnergy.of(null))


func test_power_is_weak_on_the_back_fair_in_the_hand_and_strong_in_a_cut() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var hands: WeaponHands
	var inventory: Inventory
	var strongest: float = 0.0

	add_child_autofree(player)
	player.set_physics_process(false)
	inventory = player.get_node("Inventory")
	hands = player.get_node("WeaponHands")
	inventory.add_item(&"oathbreaker", 1)
	inventory.equip(&"oathbreaker")
	hands.set_armed(false)
	await wait_process_frames(3)

	assert_almost_eq(hands._carried.main_energy().power, PowerWisps.STOWED, 0.001)

	hands.set_armed(true)
	await wait_process_frames(3)

	assert_almost_eq(hands._carried.main_energy().power, PowerWisps.HELD, 0.001)

	hands._fighter.request_attack(UnarmedFighter.Attack.SLASH)

	for frame in 90:
		hands._fighter.advance(1.0 / 60.0)
		await wait_process_frames(1)
		strongest = maxf(strongest, hands._carried.main_energy().power)

	assert_almost_eq(strongest, PowerWisps.CUTTING, 0.001)


func test_a_fast_blade_shows_more_power_and_trails_it() -> void:
	var sword: Node3D = SWORD.instantiate()
	var energy: BladeEnergy = BladeEnergy.of(sword)
	var still: float
	var drift: Vector3

	add_child_autofree(sword)
	energy.power = PowerWisps.HELD
	await wait_process_frames(20)
	still = energy._tongues.shown_power()

	for frame in 12:
		sword.position.x += 0.4
		await wait_process_frames(1)

	drift = energy._tongues.get_instance_shader_parameter(PowerWisps.DRIFT_PARAMETER)

	assert_gt(energy._tongues.shown_power(), still + 0.1)
	assert_lt(drift.x, -0.1, "the power stays behind the blade")


func test_the_knight_wields_the_same_power() -> void:
	var knight: KnightModel = KNIGHT.instantiate()
	var energy: BladeEnergy
	var surface: int

	add_child_autofree(knight)
	assert_eq(knight.find_children("*", "BladeEnergy", true, false).size(), 1)

	energy = knight.find_children("*", "BladeEnergy", true, false)[0]
	surface = PowerWisps.surface_of(energy._tongues.lit.mesh)
	PowerWisps.ignite(knight, PowerWisps.FURY)
	await wait_seconds(0.5)

	assert_eq(
		(energy._tongues.lit.get_active_material(surface) as ShaderMaterial).shader, BLADE_SHADER
	)
	assert_almost_eq(energy._tongues.shown_power(), 1.0, 0.01)


func test_the_blue_of_his_plates_is_running_power_too() -> void:
	var knight: KnightModel = KNIGHT.instantiate()
	var body: MeshInstance3D

	add_child_autofree(knight)
	body = knight.find_child("ForswornKnight", true, false)

	assert_gte(PowerWisps.surface_of(body.mesh), 0)
	assert_eq(
		knight.find_children("*", "PowerWisps", true, false).size(),
		6,
		"visor, shoulders, sword, daggers"
	)


func test_the_power_goes_away_with_the_one_who_dies() -> void:
	var knight: KnightModel = KNIGHT.instantiate()
	var wisps: PowerWisps

	add_child_autofree(knight)
	wisps = knight.find_children("*", "PowerWisps", true, false)[0]

	for part: PowerWisps in knight.find_children("*", "PowerWisps", true, false):
		part.gone = 1.0

	await wait_process_frames(2)

	assert_eq(wisps.shown_power(), 0.0)
	assert_eq(wisps.get_instance_shader_parameter(PowerWisps.BURN_PARAMETER), 0.0)
	assert_eq(wisps.lit.get_instance_shader_parameter(PowerWisps.GONE_PARAMETER), 1.0)
