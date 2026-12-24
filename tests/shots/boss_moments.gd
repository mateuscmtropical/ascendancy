extends "res://tests/shots/dungeon_shots.gd"
## Prints de instantes de uma luta de chefe no lugar dele, no mundo de verdade: o golpe pedido, nos
## segundos pedidos, e o que acontece depois da queda. Os argumentos de dungeon_shots.gd, mais:
## --hero=x,y,z (onde o herói fica, na planta), --moments=golpe@1.5,1.9;slay@1.0,6.0 (os segundos
## contam do começo do golpe, ou da morte). As vistas de --views valem para cada instante.

## O progresso destes prints é só deles: o chefe morto num não pode faltar no seguinte.
const PROGRESS: String = "user://boss_moments.cfg"


func _init() -> void:
	BossLedger.path = PROGRESS
	DirAccess.remove_absolute(PROGRESS)


func _run() -> void:
	var fight: BossFight = _dungeon().get_node(^"BossFight")
	var hero: PlayerController = _wilds.open_world().player
	var spot: PackedFloat64Array = _arguments["--hero"].split_floats(",")
	var views: PackedStringArray = _arguments["--views"].split(";", false)
	var moments: PackedStringArray = _arguments["--moments"].split(";", false)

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

	get_tree().quit()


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
