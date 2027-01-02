extends GutTest
## Nenhuma armadura da masmorra se deixa surpreender (itens 34, 36 e 37 do dono, 01/01): só o cone à
## frente dela a acordava, e dava para ir por trás e bater primeiro. Aqui o herói chega a cada uma,
## em disparada e de dezesseis lados, e ela tem de acordar e encará-lo antes de a espada alcançar.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEDGER: String = "user://test_armor_presence_progress.cfg"
## O portão no mundo (ArmorKeepPlan), com os salões KeepDoor.DEPTH abaixo.
const GATE: Vector3 = Vector3(-3898.0, 29.6, 4315.5)
const SIDES: int = 16
## De mais longe que isto (m) ele não precisa vir; mais perto que o segundo, não há corrida.
const RUN_UP: Vector2 = Vector2(13.0, 4.5)
## A velocidade (m/s) do herói em disparada e o alcance da espada dele.
const SPRINT: float = 8.2
const BLADE: float = 2.6
const STEP: float = 1.0 / 60.0
## De frente: até aqui (graus) o escudo dela vale.
const FACING: float = 60.0
## Passo (m) ao medir o piso livre, a folga das paredes e o degrau que se sobe andando.
const PACE: float = 0.25
const ELBOW: float = 0.5
const RISER: float = 0.3
## De quantos lados, pelo menos, se chega a qualquer uma.
const FEWEST_WAYS: int = 5
const FIRST_HALL: String = "Hall of oaths"
## [até onde ele veio pelo tapete (x da planta), quantas estão acordadas].
const AWAKE_BY_STEP: Array[Array] = [[24.4, 0], [28.0, 2], [36.0, 2], [46.5, 2]]
## Passos que bastam para a que o vê dar por ele.
const NOTICING: int = 4

var _halls: KeepHalls
var _hero: PlayerController
var _usual_ledger: String


func before_all() -> void:
	_usual_ledger = BossLedger.path
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)
	_hero = PLAYER_SCENE.instantiate()
	add_child(_hero)
	_hero.set_physics_process(false)
	_halls = KeepHalls.raise()
	add_child(_halls)
	_halls.global_position = GATE + Vector3.DOWN * KeepDoor.DEPTH
	_halls.doorstep = GATE
	_halls.take_in(_hero, null)
	await wait_physics_frames(2)


func after_all() -> void:
	_halls.free()
	_hero.free()
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = _usual_ledger


func test_no_armor_of_the_halls_lets_the_hero_strike_first() -> void:
	for listed: Array in HallsDressing.GUARDS:
		await _run_at_it_from_every_side(listed)


## Item 33 (o dono: "só 3 armaduras no começo, poderia ter mais"): são seis; quem está na porta
## ainda escolhe se entra. Em 02/01 ele achou demais: por mais que avance pelo tapete, acorda só o
## primeiro par, e cada um dos outros quando o de antes cai (test_hall_seals.gd).
func test_the_first_hall_wakes_only_its_first_pair_however_far_he_walks() -> void:
	var band: HallGuards = _halls.guards[FIRST_HALL]

	_hero.global_position = _halls.global_position + Vector3(0.0, 90.0, 0.0)
	band.dismiss()
	HallsDressing.guards_of(FIRST_HALL).map(band._raise_one)
	assert_eq(band.band().size(), 6)

	for guard in band.band():
		guard.set_physics_process(false)

	await wait_physics_frames(1)

	for listed: Array in AWAKE_BY_STEP:
		assert_eq(_awake_with_hero_at(band, listed[0]), listed[1], "hero at x %.1f" % listed[0])

	band.dismiss()


func _awake_with_hero_at(band: HallGuards, along: float) -> int:
	_hero.global_position = _halls.to_global(Vector3(along, 0.05, 12.0))

	for guard in band.band():
		range(NOTICING).map(func(_step: int) -> void: guard._physics_process(STEP))

	return (
		band
		. band()
		. filter(func(guard: Creature) -> bool: return guard.mood() != Creature.Mood.WANDER)
		. size()
	)


func _run_at_it_from_every_side(listed: Array) -> void:
	var ways: int = 0

	for side in SIDES:
		var guard: Creature = await _raise(listed)
		var away: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * side / SIDES)
		var run_up: float = _free_way(guard, away)

		if run_up >= RUN_UP.y:
			ways += 1
			assert_true(
				_sprint_at(guard, away, run_up),
				"%s %s %s, from %d degrees" % [listed[0], listed[1], listed[3], 360 * side / SIDES]
			)

		guard.free()

	assert_gte(ways, FEWEST_WAYS, "ways to reach %s %s" % [listed[1], listed[3]])


func _raise(listed: Array) -> Creature:
	var band: HallGuards = _halls.guards[listed[0]]

	_hero.global_position = _halls.global_position + Vector3(0.0, 90.0, 0.0)
	band.dismiss()
	band._raise_one(listed)
	band.band()[0].set_physics_process(false)
	await wait_physics_frames(1)

	return band.band()[0]


## Quanto (m) se anda dela para fora neste rumo até a parede, um móvel ou a beira do piso.
func _free_way(guard: Creature, away: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = guard.get_world_3d().direct_space_state
	var chest: Vector3 = guard.global_position + Vector3.UP
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		chest + away * ELBOW, chest + away * (RUN_UP.x + ELBOW), Destruction.WORLD_LAYER
	)
	var hit: Dictionary = space.intersect_ray(ray)
	var reach: float = RUN_UP.x if hit.is_empty() else chest.distance_to(hit["position"]) - ELBOW
	var far: float = 0.0

	while far + PACE < reach and absf(_floor(guard, away, far + PACE)) < far * RISER + RISER:
		far += PACE

	return far


## A altura do piso far metros adiante, contada do pé dela.
func _floor(guard: Creature, away: Vector3, far: float) -> float:
	var spot: Vector3 = guard.position + away * far

	return HallsGround.height_at(spot.x, spot.z) - guard.position.y


## Se ela, acordada, o encarou antes de ele chegar com a espada.
func _sprint_at(guard: Creature, away: Vector3, run_up: float) -> bool:
	var stood: Vector3 = guard.global_position
	var far: float = run_up
	var is_met: bool = false

	while far > BLADE and not is_met:
		_hero.global_position = stood + away * far + Vector3.UP * _floor(guard, away, far)
		guard._physics_process(STEP)
		is_met = guard.mood() != Creature.Mood.WANDER and _turned_from_hero(guard) < FACING
		far -= SPRINT * STEP

	return is_met


func _turned_from_hero(guard: Creature) -> float:
	var to_hero: Vector3 = guard._flat(_hero.global_position - guard.global_position)

	return rad_to_deg(guard.global_basis.z.angle_to(to_hero))


## Quem passa a galope pela retaguarda ainda acorda as ajoelhadas, mesmo sem entrar no cone.
func test_riding_past_the_statue_and_tomb_wakes_the_kneeling_guards() -> void:
	var speed: float = RideTuning.SPEED_BY_STANCE[PlayerController.Stance.SPRINT]
	for listed: Array in HallsDressing.GUARDS:
		if listed[2] != "kneel":
			continue
		var guard := await _raise(listed)
		var back := -guard.global_basis.z
		var stood := guard.global_position
		var far := _free_way(guard, back)
		assert_gt(far, BLADE)
		while far > BLADE:
			_hero.global_position = stood + back * far + Vector3.UP * _floor(guard, back, far)
			guard._physics_process(STEP)
			far -= speed * RideTuning.TURBO_SPEED_SCALE * STEP
		assert_ne(guard.mood(), Creature.Mood.WANDER, str(listed))
		guard.free()
