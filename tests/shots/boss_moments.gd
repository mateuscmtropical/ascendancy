extends "res://tests/shots/dungeon_shots.gd"
## Prints de instantes de uma luta de chefe no lugar dele, no mundo de verdade: o golpe pedido, nos
## segundos pedidos, e o que acontece depois da queda. Os argumentos de dungeon_shots.gd, mais:
## [--hero=x,y,z] (onde o herói fica, na planta; sem ele e sem --views, a câmera fica de lado),
## --moments=golpe@1.5,1.9;slay@1.0,6.0 (os segundos contam do começo do golpe, ou da morte). As
## vistas de --views valem para cada instante.

## O progresso destes prints é só deles: o chefe morto num não pode faltar no seguinte.
const PROGRESS: String = "user://boss_moments.cfg"
## Sem --hero e --views: o herói a tantos metros do meio da arena, e a câmera de lado, a tantos.
const HERO_AWAY: float = 4.0
const EYE_ASIDE: float = 7.5


func _init() -> void:
	BossLedger.path = PROGRESS
	DirAccess.remove_absolute(PROGRESS)


func _run() -> void:
	var fight: BossFight = _dungeon().get_node(^"BossFight")
	var hero: PlayerController = _wilds.open_world().player
	var spot: PackedFloat64Array = _arguments.get("--hero", "").split_floats(",", false)
	var views: PackedStringArray = _arguments.get("--views", "").split(";", false)
	var moments: PackedStringArray = _arguments["--moments"].split(";", false)

	if spot.is_empty():
		spot = _beside(fight, HERO_AWAY, 0.0)

	if views.is_empty():
		views = _side_view(fight)

	# Bicho entre o herói e a câmera DELE fica transparente; a câmera da foto é outra.
	(hero.find_children("*", "SightClearer", true, false)[0] as SightClearer)._left = INF
	# Um golpe perdido no print não pode matar o herói no meio dele.
	hero.get_node(^"PlayerCombat").vitals.max_by_pool[Vitals.Pool.HEALTH] = 9999.0
	hero.get_node(^"PlayerCombat").vitals.refill()
	hero.global_position = _dungeon().to_global(Vector3(spot[0], spot[1], spot[2]))
	await _shoot(views[0].get_slice(":", 0), views[0].get_slice(":", 1).split_floats(","))
	await _until(func() -> bool: return fight.boss.state() == Boss.State.CHASE)
	_hurt_to_the_end(fight.boss)
	await _until(func() -> bool: return fight.boss.state() == Boss.State.CHASE)

	for moment in moments:
		hero.global_position = _dungeon().to_global(Vector3(spot[0], spot[1], spot[2]))
		fight.boss.global_position = fight.boss.arena_center
		hero._turn_model_toward(fight.boss.global_position - hero.global_position, 1.0, 1.0)
		await _play_out(moment, fight.boss, views[0].get_slice(":", 0))

	# Sair de dentro do aviso do quadro desenhado trava a thread de desenho.
	await get_tree().process_frame
	get_tree().quit()


## O ponto da arena a ahead metros do meio (na planta, para o sul) e aside para o lado.
func _beside(fight: BossFight, ahead: float, aside: float) -> PackedFloat64Array:
	var middle: Vector3 = _dungeon().to_local(fight.boss.arena_center)

	return [middle.x + aside, middle.y, middle.z + ahead]


func _side_view(fight: BossFight) -> PackedStringArray:
	var eye: PackedFloat64Array = _beside(fight, HERO_AWAY * 0.5, EYE_ASIDE)
	# A foto vira com o lugar: o rumo da câmera é o da planta.
	var turn: float = 90.0 + rad_to_deg(_dungeon().global_rotation.y)

	return ["v:%f,%f,%f,%f,-6" % [eye[0], eye[1], eye[2], turn]]


## Os segundos são os da física: com a placa cheia, o quadro demora e o relógio da parede mente.
func _play_out(moment: String, boss: Boss, view: String) -> void:
	var move: String = moment.get_slice("@", 0)
	var started: int = Engine.get_physics_frames()

	if move == "slay":
		_hurt_to_the_end(boss)
	else:
		boss._start_move(StringName(move))

	for second in moment.get_slice("@", 1).split_floats(","):
		await _until(
			func() -> bool:
				return (
					Engine.get_physics_frames() - started
					>= second * Engine.physics_ticks_per_second
				)
		)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(
			"%s_%s_%s_%s.png" % [_arguments["--shot-out"].get_basename(), view, move, second]
		)
		print("SHOT %s %s" % [move, second])


## Tira o que resta da fase de agora: na primeira ele jura, na última ele cai.
func _hurt_to_the_end(boss: Boss) -> void:
	# Um golpe só não tira tudo (BossVitals.BLOW_CAP).
	while boss.state() != Boss.State.VOW and not boss.vitals.is_dead():
		boss.vitals.take_damage(boss.vitals.maximum(Vitals.Pool.HEALTH))


func _until(is_time: Callable) -> void:
	var limit: int = Time.get_ticks_msec() + int(MOST_WAIT_SECONDS * 1000.0)

	while not is_time.call() and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
