extends GutTest
## O castelo das armaduras vivas aberto (KeepDungeon; no mundo ele vai fechado, SealedKeep): girado
## meia volta no terreno em dois patamares, com as 60 armaduras nos postos, cada uma na classe dela
## e sem sair do piso, o chefe sentado no trono até o herói chegar, e a penumbra só lá dentro.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOSS: StringName = &"boss_2"
const LEDGER: String = "user://test_keep_dungeon_progress.cfg"
## Of the throne (keep_throne), from its middle: the top of the seat and where the seat and the slab
## for the feet end; the hips of who sits are this much over it.
const SEAT_TOP: float = 0.824
const SEAT_FRONT: float = 1.11
const SLAB_FRONT: float = 1.66
const HIPS_OVER_SEAT: float = 0.16
## Near enough for the fight to be awake and too far to start it.
const FAR_ENOUGH: float = 60.0

var _dungeon: KeepDungeon
var _hero: PlayerController


func before_all() -> void:
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))

	_dungeon = Dungeon.make(
		places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == BOSS)],
		ArmorKeepPlan
	)
	add_child(_dungeon)
	await wait_physics_frames(2)


func after_all() -> void:
	_dungeon.free()


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_hero.global_position = _dungeon.to_global(Vector3(-60.0, 12.8, 28.0))


func test_every_armor_has_its_class_and_a_floor_of_its_own() -> void:
	var pens: Array[CreaturePen] = _dungeon.guard_pens()
	var roles: Array = []
	var lost: Array = []

	for pen in pens:
		roles.append_array(Array(pen.roles))
		assert_eq(pen.roles.size(), pen.spots.size())
		assert_lte(Array(pen.roles).count(ArmorTactics.MAGE), 1, "a mage never mends a mage")
		lost.append_array(
			Array(pen.spots).filter(func(spot: Vector2) -> bool: return not _stands(pen, spot))
		)

	assert_eq(lost, [], "each on its floor, inside its pen")
	assert_eq(roles.size(), 60)

	for role in LivingArmorModel.MAIN_BY_ROLE:
		assert_gt(roles.count(role), 5, role)


## Os postos de uma sala são um bando só, e toda maga tem a quem curar (revisão de 22/12).
func test_the_posts_of_a_room_are_one_band_and_no_mage_is_alone() -> void:
	var roles_by_band: Dictionary[String, Array] = {}

	for pen in _dungeon.guard_pens():
		roles_by_band.get_or_add(pen.band, []).append_array(Array(pen.roles))

	assert_lt(roles_by_band.size(), _dungeon.guard_pens().size())

	for band in roles_by_band:
		if ArmorTactics.MAGE in roles_by_band[band]:
			assert_gt(roles_by_band[band].size(), 1, band)


func test_pens_of_one_band_share_the_group() -> void:
	var rings: CreatureRings = autofree(CreatureRings.new())
	var groups: Array = ["hall", "hall", ""].map(
		func(band: String) -> Array:
			var creature: Creature = autofree(Creature.new())
			var site: CreatureRings.Site = CreatureRings.Site.new(
				Creature.Species.LIVING_ARMOR, Vector3.ZERO
			)

			site.pen = autofree(CreaturePen.new())
			site.pen.band = band
			site.members.append(creature)

			return rings._band_with(creature, site)
	)

	assert_eq(groups[0].size(), 2)
	assert_same(groups[0], groups[1])
	assert_eq(groups[2].size(), 1)


## O chão do mundo não passa por cima de piso nem de degrau (a escada da casa do pedágio, 22/12).
func test_the_ground_never_rises_over_a_floor_or_a_step() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	var space: PhysicsDirectSpaceState3D = _dungeon.get_world_3d().direct_space_state
	var place: WildsPlace = terrain.clearing.pads.places[terrain.clearing.pads.places.find_custom(
		func(one: WildsPlace) -> bool: return one.boss_id == BOSS
	)]
	var origin: Vector2 = DungeonCatalog.origin_of(BOSS, place.center)
	var low: float = place.levels[0] + Dungeon.LIFT
	var buried: Array = []

	for spot: Vector3 in _spots_over_the_ground():
		var here: Vector3 = _dungeon.to_global(spot + Vector3.UP * 1.5)
		var hit: Dictionary = space.intersect_ray(
			PhysicsRayQueryParameters3D.create(here, here + Vector3.DOWN * 5.0, 1)
		)
		var ground: float = terrain.height_at(origin.x - spot.x, origin.y - spot.z) - low

		if not hit.is_empty() and ground > hit["position"].y - _dungeon.position.y + 0.01:
			buried.append([spot, snappedf(ground - hit["position"].y + _dungeon.position.y, 0.01)])

	assert_eq(buried, [])


## De metro em metro, as escadas que descem junto da emenda dos dois patamares.
func _spots_over_the_ground() -> Array:
	var spots: Array = []

	for room in _dungeon.keep.plan.rooms:
		if KeepPlan.is_stairs(room) and room["level"] == 4:
			var at: Rect2 = Rect2(room["at"][0])

			spots.append_array(
				range(at.size.x * 4 * at.size.y * 8).map(_spot_in.bind(at, room["level"]))
			)

	return spots


static func _spot_in(index: int, at: Rect2, level: int) -> Vector3:
	var wide: int = int(at.size.x * 4)
	@warning_ignore("integer_division")
	var step: Vector2 = Vector2(index % wide + 0.5, (index / wide) * 0.5 + 0.25)

	return Vector3(
		at.position.x * KeepPlan.TILE + step.x,
		level * KeepPlan.LEVEL,
		at.position.y * KeepPlan.TILE + step.y
	)


func test_no_pen_reaches_past_its_floor() -> void:
	var bad: Array = _dungeon.guard_pens().filter(
		func(pen: CreaturePen) -> bool:
			var corners: Array = range(4).map(
				func(index: int) -> Vector2:
					@warning_ignore("integer_division")
					return pen.area.position + pen.area.size * Vector2(index % 2, index / 2)
			)

			return not corners.all(func(corner: Vector2) -> bool: return _has_floor(pen, corner))
	)

	assert_eq(bad.map(func(pen: CreaturePen) -> Rect2: return pen.area), [])


func test_the_boss_sits_on_the_throne_until_the_hero_comes() -> void:
	var usual_ledger: String = BossLedger.path
	var throne: Node3D = _dungeon.keep.regions["H"].get_node(^"Throne")
	var fight: BossFight

	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)
	fight = _dungeon.station_boss(_hero)
	_hero.global_position = fight.boss.global_position + throne.global_basis.z * FAR_ENOUGH
	await wait_physics_frames(10)

	var seat: Vector3 = fight.boss.global_position
	var knight: KnightModel = fight.boss.find_children("*", "KnightModel", true, false)[0]
	var seated: Vector3 = _in_front_of(throne, knight, "pelvis")

	assert_almost_eq(seated.y, SEAT_TOP + HIPS_OVER_SEAT, 0.05, "neither in the seat nor over it")
	assert_between(seated.z, 0.4, SEAT_FRONT, "on the seat")
	assert_almost_eq(seated.x, 0.0, 0.1)

	for foot: String in ["foot_l", "foot_r"]:
		assert_between(_in_front_of(throne, knight, foot).z, SEAT_FRONT, SLAB_FRONT, foot)

	assert_eq(knight.arms().in_hand, KnightArms.SWORD, "across his knees")
	assert_gt(fight.boss.global_basis.z.dot(throne.global_basis.z.normalized()), 0.99)
	assert_false(fight.is_fighting())
	assert_lt(seat.distance_to(_dungeon.arena_center()), _dungeon.arena_radius, "near the middle")

	_hero.global_position = _dungeon.arena_center() + Vector3.UP * 0.1
	await wait_physics_frames(3)
	assert_true(fight.is_fighting())

	# O levantar começa sentado, e não ajoelhado, e acaba de pé.
	await wait_seconds(0.1)
	assert_lt(_in_front_of(throne, knight, "pelvis").distance_to(seated), 0.1)
	await wait_seconds(BossEntrance.seconds_of(fight.boss) - 0.3)
	assert_gt(_in_front_of(throne, knight, "pelvis").z, SLAB_FRONT, "down from the throne")
	assert_gt(_in_front_of(throne, knight, "pelvis").y, seated.y)
	assert_eq(knight.arms().in_hand, KnightArms.DAGGERS, "the first phase is of the daggers")

	fight.restore()
	await wait_physics_frames(3)
	assert_lt(fight.boss.global_position.distance_to(seat), 0.3, "seated again")

	fight.free()
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = usual_ledger


## A bone of his in metres of the world, from the middle of the throne on its floor: to its left,
## up and ahead.
func _in_front_of(throne: Node3D, knight: KnightModel, bone: String) -> Vector3:
	var skeleton: Skeleton3D = knight.find_child("*Skeleton*", true, false)
	var pose: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(bone))

	return (
		throne.global_transform.orthonormalized().affine_inverse()
		* (skeleton.global_transform * pose.origin)
	)


func test_the_steps_of_the_throne_carry_the_boss() -> void:
	var space: PhysicsDirectSpaceState3D = _dungeon.get_world_3d().direct_space_state

	for z: float in [320.0, 329.4, 330.9, 332.4, 333.5]:
		var here: Vector3 = _dungeon.to_global(Vector3(153.0, 3.0, z))
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			here, here + Vector3.DOWN * 4.0, 1
		)
		var hit: Dictionary = space.intersect_ray(ray)

		assert_almost_eq(_dungeon._arena_ground(here.x, here.z), hit["position"].y, 0.08, str(z))


## O herói sobe da relva do campo à torre em que a planta começa.
func test_the_outer_stair_leads_from_the_field_to_the_gate() -> void:
	var plan: KeepPlan = _dungeon.keep.plan
	var stair: Dictionary = plan.room_named("Siege stair")
	var exits: Array = plan.exits_of(stair).values()
	var top: Vector3i = exits[exits.find_custom(
		func(cell: Vector3i) -> bool: return cell.y == stair["level"]
	)]

	assert_eq(stair["low"], plan.ground_at(top), "its foot is on the ground of the hill")
	assert_eq(plan.shared_edges(stair, plan.room_named("Gate wall")).size(), 2)

	# A foto de 22/12 mostrou o pé dela murado: do campo até o primeiro degrau não há nada.
	var foot: Vector3 = Vector3(-24.0, stair["low"] * KeepPlan.LEVEL + 1.4, 30.0)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		_dungeon.to_global(foot), _dungeon.to_global(foot + Vector3(5.0, 0.0, 0.0)), 1
	)

	assert_eq(_dungeon.get_world_3d().direct_space_state.intersect_ray(ray), {})


func test_the_gloom_falls_inside_and_lifts_outside() -> void:
	var sky: DayNightCycle = DayNightCycle.new()
	var world: WorldEnvironment = WorldEnvironment.new()
	var camera: Camera3D = Camera3D.new()

	world.environment = Environment.new()
	world.environment.fog_aerial_perspective = 0.3
	sky.sun = DirectionalLight3D.new()
	sky.world_environment = world
	sky.time_scale = 0.0
	sky.start_time_of_day = 0.25
	add_child_autofree(world)
	add_child_autofree(sky.sun)
	add_child_autofree(sky)
	add_child_autofree(camera)
	camera.make_current()
	camera.global_position = _dungeon.to_global(Vector3(-120.0, 15.0, 28.0))
	_dungeon.follow_sky(sky)
	await wait_process_frames(3)

	var noon: float = sky.sun.light_energy

	assert_eq(_dungeon.gloom.amount, 0.0)
	camera.global_position = _dungeon.to_global(Vector3(20.0, 16.0, 40.0))
	_dungeon.gloom._process(GloomZone.FADE_SECONDS)
	assert_almost_eq(sky.sun.light_energy, GloomZone.LIGHT_ENERGY, 0.01)
	assert_gt(noon, GloomZone.LIGHT_ENERGY * 2.0)
	assert_eq(
		world.environment.fog_aerial_perspective, 0.0, "the far hills take the dark, not the sky"
	)

	camera.global_position = _dungeon.to_global(Vector3(-120.0, 15.0, 28.0))
	_dungeon.gloom._process(GloomZone.FADE_SECONDS)
	await wait_process_frames(3)
	assert_almost_eq(sky.sun.light_energy, noon, 0.01, "the day comes back")
	assert_almost_eq(world.environment.fog_aerial_perspective, 0.3, 0.001)
	_dungeon.follow_sky(null)


func test_every_plant_seen_from_the_keep_darkens_with_it() -> void:
	var globals: Array = RenderingServer.global_shader_parameter_get_list()

	assert_has(globals, GloomZone.PLANTS_GLOBAL)

	for shader in ["foliage_canopy.gdshaderinc", "tree_impostor.gdshader", "grass_blades.gdshader"]:
		var code: String = FileAccess.get_file_as_string("res://art/shaders/" + shader)

		assert_string_contains(code, "ALBEDO = in_gloom(")


func _stands(pen: CreaturePen, spot: Vector2) -> bool:
	return pen.area.has_point(spot) and _has_floor(pen, spot)


func _has_floor(pen: CreaturePen, spot: Vector2) -> bool:
	var here: Vector3 = Vector3(spot.x, pen.floor_height + 0.3, spot.y)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		here, here + Vector3.DOWN * 0.6, 1
	)

	return not _dungeon.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# Dono, 28/12: "deveria ser a sala da dungeon que o boss está, não um círculo fixo".
func test_the_fight_takes_the_whole_throne_hall_and_only_the_door_is_shut() -> void:
	var usual_ledger: String = BossLedger.path
	var hall: Rect2 = Rect2(140.0, 284.0, 32.0, 56.0)
	var fight: BossFight

	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)
	fight = _dungeon.station_boss(_hero)
	assert_eq(fight.room.doors.size(), 1, "the short hall is the only way in")
	_hero.global_position = _dungeon.to_global(Vector3(154.0, 0.1, 285.5))
	await wait_physics_frames(3)
	assert_false(fight.is_fighting(), "still in the doorway")
	_hero.global_position = _dungeon.to_global(Vector3(154.0, 0.1, 288.0))
	await wait_physics_frames(3)
	assert_true(fight.is_fighting(), "past the door it is the fight")

	for corner: Vector2 in [
		hall.position, Vector2(hall.end.x, hall.position.y), Vector2(hall.position.x, hall.end.y)
	]:
		var spot: Vector2 = corner.move_toward(hall.get_center(), 3.0)
		var stood: Vector3 = _dungeon.to_global(Vector3(spot.x, 0.1, spot.y))

		_hero.global_position = stood
		await wait_physics_frames(3)
		assert_true(fight.is_fighting(), "still the fight at %s" % spot)
		assert_almost_eq(_hero.global_position, stood, Vector3.ONE * 0.2, "nobody drags him back")

	_hero.global_position = _dungeon.to_global(Vector3(154.0, 0.1, 283.0))
	await wait_physics_frames(3)
	assert_almost_eq(
		_dungeon.to_local(_hero.global_position).z,
		284.0 + BossFight.EDGE,
		0.05,
		"the fog holds him"
	)
	fight.free()
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = usual_ledger


# Dono, 28/12: a escadaria do cavaleiro pedia pulo; os degraus são de 0,24 m.
func test_the_hero_walks_up_the_stairs_of_the_throne() -> void:
	_hero.global_position = _dungeon.to_global(Vector3(152.0, 0.05, 327.0))
	await wait_physics_frames(2)

	for tick in 120:
		var way: Vector3 = _dungeon.global_basis * Vector3.BACK * 5.2

		_hero.velocity = way + Vector3.DOWN * (0.0 if _hero.is_on_floor() else 2.0)
		_hero.climb_step(way / 60.0)
		_hero.move_and_slide()

	assert_almost_eq(
		_hero.global_position.y - _dungeon.global_position.y,
		ArmorKeepPlan.DAIS_RISE * ArmorKeepPlan.DAIS_STEPS,
		0.06
	)
