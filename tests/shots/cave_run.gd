class_name CaveRun
extends CreatureFight
## O piloto do CreatureFight joga o lugar inteiro de um chefe: da porta ao salão, pelo caminho que
## os testes já andam (CaveTrail, KeepTrail), com todos os guardas acordando por si e as surpresas
## ligadas; no salão, o BossPilot luta até o chefe cair. Na estrada ele vai ao próximo ponto e luta
## com quem o caça; com menos de DRINKS_BELOW da vida, enche a vida e conta um gole. No fim imprime
## CORRIDA_DATA: tempo, goles, quem matou, quem feriu e onde ficou preso. Argumentos:
## --cave=<chefe do lugar>, --tactic= (na estrada), --boss-tactic= (roll, guard, parry...), --seed=.

const RUN_PREFIX: String = "CORRIDA_DATA "
const CAVE_ARGUMENT: String = "--cave="
const HOW_ARGUMENT: String = "--boss-tactic="
## A espada longa da loja, a mesma do BossArena.
const SWORD: StringName = &"espada_longa"
const LEDGER_PATH: String = "user://cave_run_progress.cfg"
const DRINKS_BELOW: float = 0.3
const RUN_SECONDS: float = 900.0
const BOSS_SECONDS: float = 420.0
const ARRIVES: float = 1.6
## Quem o caça até aqui, com o caminho livre, vale parar para lutar.
const FIGHTS_WITHIN: float = 15.0
## Com o chefe a menos disto ele luta mesmo com um banco ou um braseiro no meio.
const BESIDE: float = 5.0
## Sem chegar mais perto por STUCK_SECONDS, dá a volta; sem tirar vida de ninguém por
## QUARREL_SECONDS, larga a briga por GIVES_UP_FOR.
const STUCK_SECONDS: float = 5.0
const QUARREL_SECONDS: float = 9.0
const JUMPS_EVERY: float = 1.2
const GIVES_UP_FOR: float = 6.0

var boss_id: StringName = &"mini_south"
var how: BossArena.Tactic = BossArena.Tactic.ROLL

var _cave: Dungeon
var _station: BossFight
var _pilot: BossPilot
var _boss_seconds: float = 0.0
var _route: Array[Vector3] = []
var _next: int = 0
var _best: float = INF
var _stuck: float = 0.0
var _life: float = 0.0
var _frames: int = 0
var _blind: int = 0
var _quarrel: float = 0.0
var _ignores: float = 0.0
## Preso, a volta que o CaveTrail acha até o próximo ponto.
var _detour: Array[Vector3] = []
var _trail: CaveTrail
var _report: Dictionary = {
	"won": false, "drinks": 0, "stuck": {}, "hurt_by": {}, "killed": {}, "left": {}, "places": []
}


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(CAVE_ARGUMENT):
			boss_id = StringName(argument.trim_prefix(CAVE_ARGUMENT))

		if argument.begins_with(HOW_ARGUMENT):
			how = BossArena.TACTIC_BY_NAME[argument.trim_prefix(HOW_ARGUMENT)]

	BossLedger.path = LEDGER_PATH
	DirAccess.remove_absolute(LEDGER_PATH)
	$Ground.hide()
	$Floor.position.y = -500.0
	_raise_place()
	super()
	_grow_hero()
	_light_day()
	_station = _cave.station_boss(_player)
	_station.won.connect(_on_won)
	_pilot = BossPilot.new(_player, how, fight_seed)
	# As peças só batem depois de um passo de física.
	await get_tree().physics_frame
	_route = _trail.route(_cave, $Floor)
	_player.global_position = _route[0] + Vector3.UP * 0.2


## A caverna fica no zero do mundo; o castelo no ponto dele, com os postos já em metros de lá.
func _raise_place() -> void:
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))

	_cave = Dungeon.make(
		places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == boss_id)],
		DungeonCatalog.BY_BOSS[boss_id]["plan"]
	)

	if _cave is CaveDungeon:
		_cave.position = Vector3.ZERO

	add_child(_cave)
	_trail = KeepTrail.new(_cave) if _cave is KeepDungeon else CaveTrail.new(_cave)


## O dia do jogo, parado: sem ele a penumbra de lá de dentro não entra e a rocha fica preta como
## vista de fora (GloomZone, cave_rock.gdshader).
func _light_day() -> void:
	var day: DayNightCycle = DayNightCycle.new()

	day.sun = $Sun
	day.world_environment = $WorldEnvironment
	day.time_scale = 0.0
	add_child(day)
	_cave.follow_sky(day)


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
	(_player.get_node(^"Inventory") as Inventory).add_item(SWORD, 1)
	(_player.get_node(^"Inventory") as Inventory).equip(SWORD)
	_vitals.refill()


## No lugar dos bandos do chão plano, os guardas da caverna, cada um no posto dele.
func _spawn_group(_group_index: int) -> void:
	var bands: Dictionary[String, Array] = {}

	for pen: CreaturePen in _cave.guard_pens():
		var pack: Array[Creature] = []

		# A sala do castelo com mais de um posto é um bando só (CreatureRings._band_with).
		if not pen.band.is_empty():
			pack = bands.get_or_add(pen.band, pack)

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

	if _is_over or _route.is_empty():
		return

	_watch_camera()

	if _vitals.share(Vitals.Pool.HEALTH) < DRINKS_BELOW:
		_report["drinks"] += 1
		_report["places"].append(_here())
		_vitals.refill()

	if _boss_seconds > 0.0 or _next >= _route.size():
		_face_boss(delta)

		return

	if _seconds > RUN_SECONDS:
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


## No salão, a conta da estrada fecha e o piloto dos chefes joga até o fim da luta.
func _face_boss(delta: float) -> void:
	if _boss_seconds <= 0.0:
		_lower_shield()
		_walk(false, false)
		_close_road()

	_boss_seconds += delta

	if _boss_seconds > BOSS_SECONDS:
		_finish()

		return

	var foe: Vector3 = _station.boss.global_position
	var is_near: bool = foe.distance_to(_player.global_position) < BESIDE

	if _station.is_fighting() and (is_near or _is_clear(foe)):
		_detour.clear()
		_pilot.play(_station.boss, delta)

		return

	_pilot.let_go()
	_go_to_boss(delta)


## Com pilar ou degrau entre os dois, ou a luta por começar, vai até o chefe pelo chão.
func _go_to_boss(delta: float) -> void:
	_next = _route.size() - 1
	_route[_next] = _station.boss.global_position

	if _detour.is_empty():
		_detour = _trail.between(_player.global_position, _route[_next])

	_go_on(delta)


func _on_won() -> void:
	_report["won"] = true
	_finish()


func _close_road() -> void:
	_report["road"] = {
		"seconds": roundi(_seconds),
		"lost": snappedf(_summary.health_lost_share, 0.01),
		"drinks": _report["drinks"],
	}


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
	var target: Vector3 = _detour[0] if is_round else _route[_next]
	var away: Vector3 = (target - _player.global_position) * Vector3(1.0, 0.0, 1.0)

	_lower_shield()

	if away.length() < (ARRIVES * 0.4 if is_round else ARRIVES):
		_best = INF

		if is_round:
			_detour.pop_front()
		else:
			_next += 1

		return

	_look_at(target)
	_walk(true, false)
	_watch_way(target, delta)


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
		# O toque duplo (voo do dono) conta em relógio de verdade; aqui um segundo do jogo passa em
		# milésimos, e dois pulos separados virariam voo.
		_player._last_jump_press_seconds = -1.0

	if _stuck < STUCK_SECONDS:
		return

	_count_in("stuck", "%s %s" % [_here(), _against()])
	_stuck = 0.0
	_best = INF

	if not _detour.is_empty():
		_trail.shut(_detour[0])

	_go_round()


## A volta até o próximo ponto; se não há caminho daqui, até um vizinho dele, ou de mais atrás: quem
## cai da rampa sobe tudo de novo.
func _go_round() -> void:
	for shift: int in [0, 1, -1, 2, -2, -3, -4, -5, -6, -7, -8]:
		var index: int = clampi(_next + shift, 0, _route.size() - 1)

		_detour = _trail.between(_player.global_position, _route[index])

		if not _detour.is_empty():
			_next = index

			return

	_count_in("stuck", "%s no way to %s" % [_here(), _route[_next].snappedf(1.0)])


func _what(foe: Creature) -> String:
	var kind: String = Creature.Species.keys()[foe.species].to_lower()

	return "%s at %s" % [kind, foe.global_position.snappedf(0.1)]


## Em que ele esbarra, para achar a peça.
func _against() -> String:
	if _player.get_slide_collision_count() == 0:
		return "nothing"

	return str(_cave.get_path_to(_player.get_last_slide_collision().get_collider() as Node))


func _here() -> String:
	return str(Vector3i(_player.global_position.round()))


func _count_in(table: String, what: String, amount: float = 1.0) -> void:
	_report[table][what] = snappedf(_report[table].get(what, 0.0) + amount, 0.01)


func _on_creature_died(creature: Creature) -> void:
	super(creature)
	_count_in("killed", Creature.Species.keys()[creature.species].to_lower())


func _on_player_hurt(damage: float, from_point: Vector3) -> void:
	var striker: Node = _combat._last_striker
	var who: String = "place"

	super(damage, from_point)

	if striker is Boss:
		who = "boss"
	elif striker is Creature:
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

	if not _report.has("road"):
		_close_road()

	_pilot.let_go()
	_report["cave"] = boss_id
	_report["boss_left"] = snappedf(_station.boss.vitals.share(Vitals.Pool.HEALTH), 0.01)
	_report["flew"] = _player.is_flying
	_report["end"] = (
		"%s %s"
		% [_player.global_position.snappedf(0.1), _station.boss.global_position.snappedf(0.1)]
	)
	_report["boss_seconds"] = roundi(_boss_seconds)
	_report["reached"] = "%d/%d" % [_next, _route.size()]
	_report["seconds"] = roundi(_seconds)
	_report["guards"] = "%d/%d" % [_summary.kills, _summary.total]
	_report["lost"] = snappedf(_summary.health_lost_share, 0.01)
	_report["blind"] = snappedf(100.0 * _blind / maxi(_frames, 1), 0.1)
	_report["fell"] = _summary.has_player_died
	print(RUN_PREFIX, JSON.stringify(_report))
	DirAccess.remove_absolute(LEDGER_PATH)
	super()
