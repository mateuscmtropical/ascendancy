class_name CaveRun
extends CreatureFight
## O piloto do CreatureFight joga uma caverna inteira: da boca ao salão do chefe, pelo caminho que
## os testes já andam, com todos os guardas dela acordando por si e as surpresas do lugar ligadas.
## Vai ao próximo ponto, luta com quem o caça e, com menos de DRINKS_BELOW da vida, enche a vida e
## conta um gole. No fim imprime CORRIDA_DATA: quanto tempo, quantos goles, quem matou, quem feriu
## e onde ficou preso. Argumentos: --cave=<chefe do lugar>, --tactic=, --seed=.

const RUN_PREFIX: String = "CORRIDA_DATA "
const CAVE_ARGUMENT: String = "--cave="
## O caminho de cada lugar: o teste dele e as constantes, em ordem.
const ROUTES: Dictionary[StringName, Array] = {
	&"mini_south": ["test_mine", "TO_THE_HALL", "DOWN_THE_RAMP", "TO_THE_ARENA"],
	&"mini_island": ["test_temple", "TO_THE_SANCTUM"],
	&"mini_southwest": ["test_ravine", "TO_THE_TANK"],
	&"mini_east": ["test_tower", "UP_THE_SHAFT"],
	&"mini_north": ["test_burrow", "TO_THE_ROOTS", "TO_THE_PIT", "TO_THE_DEN"],
	&"boss_3": ["test_mire", "TO_THE_CELLS", "DOWN_THE_WELL", "TO_THE_HALL"],
	&"floor_boss": ["test_citadel", "DOWN_TO_THE_TOWN", "UP_TO_THE_HALL"],
}
const LEDGER_PATH: String = "user://cave_run_progress.cfg"
const YARD: Vector3 = Vector3(80.0, 2.0, 70.0)
const STARTS_AWAY: float = 12.0
const DRINKS_BELOW: float = 0.3
const RUN_SECONDS: float = 600.0
const ARRIVES: float = 1.6
## Quem o caça até aqui, com o caminho livre, vale parar para lutar.
const FIGHTS_WITHIN: float = 15.0
## Sem chegar mais perto por STUCK_SECONDS, dá a volta; sem tirar vida de ninguém por
## QUARREL_SECONDS, larga a briga por GIVES_UP_FOR.
const STUCK_SECONDS: float = 5.0
const QUARREL_SECONDS: float = 9.0
const JUMPS_EVERY: float = 1.2
const GIVES_UP_FOR: float = 6.0

var boss_id: StringName = &"mini_south"

var _cave: CaveDungeon
var _route: Array[Vector2] = []
var _next: int = 0
var _best: float = INF
var _stuck: float = 0.0
var _life: float = 0.0
var _frames: int = 0
var _blind: int = 0
var _quarrel: float = 0.0
var _ignores: float = 0.0
## Preso, a volta que o CaveTrail acha até o próximo ponto.
var _detour: Array[Vector2] = []
var _trail: CaveTrail
var _report: Dictionary = {
	"drinks": 0, "stuck": {}, "hurt_by": {}, "killed": {}, "left": {}, "places": []
}


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(CAVE_ARGUMENT):
			boss_id = StringName(argument.trim_prefix(CAVE_ARGUMENT))

	BossLedger.path = LEDGER_PATH
	DirAccess.remove_absolute(LEDGER_PATH)
	$Ground.hide()
	$Floor.position.y = -500.0
	_raise_cave()
	super()
	_grow_hero()
	_cave.station_boss(_player)


func _raise_cave() -> void:
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))
	var names: Array = ROUTES[boss_id]
	var tested: Dictionary = (
		(load("res://tests/unit/%s.gd" % names[0]) as GDScript).get_script_constant_map()
	)

	for name: String in names.slice(1):
		_route.append_array(tested[name])

	_cave = Dungeon.make(
		places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == boss_id)]
	)
	_cave.position = Vector3.ZERO
	add_child(_cave)
	_trail = CaveTrail.new(_cave)
	_lay_yard(signf(_cave.arena_center().z))
	_player.position = _on_floor(_route[0])


## O terreiro diante da boca, onde esperam os guardas da porta: o herói começa no fundo dele.
func _lay_yard(inward: float) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = YARD
	shape.shape = box
	$Floor.add_child(shape)
	shape.global_position = Vector3(0.0, -YARD.y * 0.5, -inward * (YARD.z * 0.5 + 0.5))
	_route = _route.filter(func(spot: Vector2) -> bool: return spot.y * inward > 0.0)
	_route.push_front(Vector2(0.0, -inward * STARTS_AWAY))


func _on_floor(spot: Vector2) -> Vector3:
	var height: float = _cave.cave_floor.height_at(spot.x, spot.y)

	return Vector3(spot.x, (0.0 if is_nan(height) else height) + 0.2, spot.y)


## O herói no nível do chefe do lugar: metade dos pontos na vida, metade na força.
func _grow_hero() -> void:
	var level: int = BossCatalog.of(boss_id)["level"]
	var points: int = (level - 1) * PlayerCombat.POINTS_PER_LEVEL

	for past_level in range(1, level):
		_combat.earn_xp(PlayerCombat.XP_PER_LEVEL * past_level)

	(
		_combat
		. spend_points(
			{
				HeroAttributes.Stat.HEALTH: ceili(points * 0.5),
				HeroAttributes.Stat.STRENGTH: points / 2,
			}
		)
	)
	_vitals.refill()


## No lugar dos bandos do chão plano, os guardas da caverna, cada um no posto dele.
func _spawn_group(_group_index: int) -> void:
	for pen: CreaturePen in _cave.guard_pens():
		var pack: Array[Creature] = []

		for index in pen.spots.size():
			var creature: Creature = Creature.new()

			creature.species = pen.species
			creature.prey = _player
			pen.dress(creature, index)
			creature.position.y = pen.floor_at(creature.position.x, creature.position.z)
			creature.group = pack
			creature.seed_random(fight_seed + _creatures.size())
			pack.append(creature)
			creature.died.connect(_on_creature_died)
			_creatures.append(creature)
			add_child(creature)


func _physics_process(delta: float) -> void:
	var foe: Creature

	_seconds += delta
	_summary.seconds = _seconds
	_slash_wait = maxf(_slash_wait - delta, 0.0)
	_ignores = maxf(_ignores - delta, 0.0)

	if _is_over:
		return

	_watch_camera()

	if _vitals.share(Vitals.Pool.HEALTH) < DRINKS_BELOW:
		_report["drinks"] += 1
		_report["places"].append(_here())
		_vitals.refill()

	if _next >= _route.size() or _seconds > RUN_SECONDS:
		_finish()

		return

	foe = _hunter() if _ignores <= 0.0 else null

	if foe != null:
		species = foe.species
		_watch_fight(foe, delta)
		_detour.clear()
		_fight(foe, delta)

		return

	_go_on(delta)


## Rocha entre a cabeça dele e a câmera: a tela fica tapada, ou se vê o lado de fora.
func _watch_camera() -> void:
	var head: Vector3 = _camera_yaw.global_position
	var eye: Vector3 = get_viewport().get_camera_3d().global_position
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		head, eye, Destruction.WORLD_LAYER
	)

	_frames += 1
	ray.hit_back_faces = true

	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		_blind += 1


func _go_on(delta: float) -> void:
	var is_round: bool = not _detour.is_empty()
	var target: Vector3 = _on_floor(_detour[0] if is_round else _route[_next])

	_lower_shield()

	if _spot().distance_to(Vector2(target.x, target.z)) < (ARRIVES * 0.4 if is_round else ARRIVES):
		_best = INF

		if is_round:
			_detour.pop_front()
		else:
			_next += 1

		return

	_look_at(target)
	_walk(true, false)
	_watch_way(target, delta)


func _spot() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)


## O bicho que o caça mais perto, sem parede no meio.
func _hunter() -> Creature:
	var nearest: Creature
	var best: float = FIGHTS_WITHIN

	for creature in _creatures:
		var distance: float = creature.global_position.distance_to(_player.global_position)

		if (
			creature.mood() == Creature.Mood.HUNT
			and distance < best
			and _is_clear(creature.global_position)
		):
			best = distance
			nearest = creature

	return nearest


func _is_clear(spot: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		_player.global_position + Vector3.UP, spot + Vector3.UP, Destruction.WORLD_LAYER
	)

	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## A briga anda quando o bando perde vida; parada demais, larga e segue.
func _watch_fight(foe: Creature, delta: float) -> void:
	var life: float = 0.0

	for creature in _creatures:
		life += creature.vitals.value(Vitals.Pool.HEALTH)

	_quarrel = 0.0 if life < _life - 0.2 else _quarrel + delta
	_life = life

	if _quarrel < QUARREL_SECONDS:
		return

	_count_in("stuck", "%s %s" % [_here(), _what(foe)])
	_quarrel = 0.0
	_ignores = GIVES_UP_FOR


## O caminho anda quando ele chega mais perto do ponto; preso, pula e depois dá a volta.
func _watch_way(target: Vector3, delta: float) -> void:
	var left: float = _player.global_position.distance_to(target)

	if left < _best - 0.2:
		_best = left
		_stuck = 0.0

		return

	_stuck += delta

	# Um buraco na beira da rocha: quem joga pula.
	if fmod(_stuck, JUMPS_EVERY) > JUMPS_EVERY - delta:
		_press(&"jump", true)
		_press(&"jump", false)

	if _stuck < STUCK_SECONDS:
		return

	_count_in("stuck", "%s %s" % [_here(), _against()])
	_stuck = 0.0
	_best = INF

	if not _detour.is_empty():
		_trail.shut(_detour[0])

	_go_round()


## A volta até o próximo ponto; se dele não há caminho daqui, até um vizinho dele.
func _go_round() -> void:
	for shift: int in [0, 1, -1, 2, -2, -3]:
		var index: int = clampi(_next + shift, 0, _route.size() - 1)

		_detour = _trail.between(_spot(), _route[index])

		if not _detour.is_empty():
			_next = index

			return

	_count_in("stuck", "%s no way to %s" % [_here(), _route[_next]])


func _what(foe: Creature) -> String:
	var kind: String = Creature.Species.keys()[foe.species].to_lower()

	return "%s at %s" % [kind, foe.global_position.snappedf(0.1)]


## Em que ele esbarra, para achar a peça.
func _against() -> String:
	if _player.get_slide_collision_count() == 0:
		return "nothing"

	return str(_cave.get_path_to(_player.get_last_slide_collision().get_collider() as Node))


func _here() -> String:
	return "%d,%d" % [roundi(_player.global_position.x), roundi(_player.global_position.z)]


func _count_in(table: String, what: String, amount: float = 1.0) -> void:
	_report[table][what] = snappedf(_report[table].get(what, 0.0) + amount, 0.01)


func _on_creature_died(creature: Creature) -> void:
	super(creature)
	_count_in("killed", Creature.Species.keys()[creature.species].to_lower())


func _on_player_hurt(damage: float, from_point: Vector3) -> void:
	var striker: Node = _combat._last_striker
	var who: String = "place"

	super(damage, from_point)

	if striker is Creature:
		who = Creature.Species.keys()[(striker as Creature).species].to_lower()

	_count_in("hurt_by", who, damage / _vitals.maximum(Vitals.Pool.HEALTH))


func _finish() -> void:
	for creature in _creatures:
		_count_in(
			"left",
			(
				"%s %s"
				% [
					Creature.Species.keys()[creature.species].to_lower(),
					creature.global_position.snappedf(1.0)
				]
			)
		)

	_report["cave"] = boss_id
	_report["reached"] = "%d/%d" % [_next, _route.size()]
	_report["seconds"] = roundi(_seconds)
	_report["guards"] = "%d/%d" % [_summary.kills, _summary.total]
	_report["lost"] = snappedf(_summary.health_lost_share, 0.01)
	_report["blind"] = snappedf(100.0 * _blind / maxi(_frames, 1), 0.1)
	_report["fell"] = _summary.has_player_died
	print(RUN_PREFIX, JSON.stringify(_report))
	DirAccess.remove_absolute(LEDGER_PATH)
	super()
