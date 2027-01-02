class_name KeepVisit
extends RefCounted
## A demo da masmorra fechada (`jogar.bat --keep`): o mundo gerado abre com o herói diante do portão
## das treze espadas, já no nível em que se enfrenta o Aldric, com a espada longa, poções e a
## inteligência que a explosão pede. É o mundo de --wilds, que não lê nem grava o herói, e os chefes
## vencidos vão para um registro só da demo, apagado a cada vez: quem a joga encontra o progresso
## dele como o deixou, e o Aldric sempre no trono. Números do Claude.

const ARGUMENT: String = "--keep"
const LEDGER: String = "user://keep_visit_progress.cfg"
## A quantos metros do portão ele nasce, de frente para ele.
const ARRIVAL: float = 34.0
const GATE_LOOK: float = 9.0
## Os pontos dos níveis que ele já tem: o 14 de inteligência abre a explosão.
const SPENT: Dictionary[HeroAttributes.Stat, int] = {
	HeroAttributes.Stat.HEALTH: 3,
	HeroAttributes.Stat.STRENGTH: 2,
	HeroAttributes.Stat.INTELLIGENCE: 4,
}
const WEAPON: StringName = &"espada_longa"
const BAG: Dictionary[StringName, int] = {
	&"espada_longa": 1, &"health_potion": 5, &"mana_potion": 4
}

## Verdadeiro enquanto o jogo corre na demo do castelo (--keep ou atalho em jogo).
static var is_demo_mode: bool = false
static var _boot_requested: bool = false


static func is_asked(arguments: PackedStringArray) -> bool:
	return ARGUMENT in arguments


static func is_requested(arguments: PackedStringArray) -> bool:
	return _boot_requested or is_asked(arguments)


static func request_demo() -> void:
	_boot_requested = true


static func clear_request() -> void:
	_boot_requested = false


## Antes de o mundo montar os chefes: na demo ninguém foi vencido ainda.
static func start_over() -> void:
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)


## O castelo fechado deste mundo.
static func castle_of(world: OpenWorld) -> SealedKeep:
	for dungeon in world.dungeons:
		if dungeon is SealedKeep:
			return dungeon

	return null


## Onde ele nasce, no chão do mundo: o do relevo, que os pedaços de lá ainda não carregaram.
static func arrival(castle: SealedKeep, terrain: WildsTerrain) -> Vector3:
	var spot: Vector3 = castle.door.to_global(Vector3(0.0, 0.0, ARRIVAL))

	return Vector3(spot.x, terrain.height_at(spot.x, spot.z), spot.z)


## O herói pronto para a masmorra, de pé onde já está, olhando para o portão.
static func begin(world: OpenWorld) -> void:
	var gate: Vector3 = castle_of(world).door.global_position
	var combat: PlayerCombat = world.player.get_node(^"PlayerCombat") as PlayerCombat

	outfit(combat, world.player.get_node(^"Inventory") as Inventory)
	combat.home = world.player.global_transform
	combat.camera.look_toward(gate + Vector3.UP * GATE_LOOK)
	combat.model.global_rotation.y = atan2(
		gate.x - world.player.global_position.x, gate.z - world.player.global_position.z
	)


## Atrás da tela de carregamento: os salões montados e ensaiados (KeepDoor.make_ready) e as figuras
## do que as armaduras deixam. Quem joga a demo entra pelo portão sem esperar, e nada trava a luta.
static func prepare(world: OpenWorld, on_progress: Callable = Callable()) -> void:
	(world.player.get_node(^"LootToast") as LootToast).prepare_icons()
	await castle_of(world).door.make_ready(on_progress)


## Os níveis vêm de uma vez, e não ganhos: subir cada um tocaria o som e abriria a faixa dele.
static func outfit(combat: PlayerCombat, bag: Inventory) -> void:
	combat.set_level(BossCatalog.of(KeepHalls.BOSS)["level"])
	combat.unspent_points = PlayerCombat.POINTS_PER_LEVEL * (combat.level - 1)
	combat.spend_points(SPENT)
	BAG.keys().map(func(item: StringName) -> void: bag.add_item(item, BAG[item]))
	bag.equip(WEAPON)
	combat.vitals.refill()


## A travessia e a queda ainda vão mover o herói. Só a seguir se pode reiniciar.
static func can_restart(world: OpenWorld) -> bool:
	var castle: SealedKeep = castle_of(world)

	if castle == null or castle.door == null or world.player == null:
		return false

	return (
		not PlayerCombat.is_fallen(world.player)
		and not castle.door.titles.is_crossing()
		and not castle.door.passage.is_running()
	)


## Reinicia a demo do castelo no portão: zera o registro da demo, restaura salões e chefe,
## recompõe o equipamento e coloca o herói diante do portão olhando para ele.
static func restart(world: OpenWorld, spawn_lift: float = 0.3) -> bool:
	if not can_restart(world):
		return false

	var castle: SealedKeep = castle_of(world)
	var door: KeepDoor = castle.door
	var combat: PlayerCombat = world.player.get_node(^"PlayerCombat") as PlayerCombat
	var bag: Inventory = world.player.get_node(^"Inventory") as Inventory
	var notice: LevelUpNotice = world.player.get_node_or_null(^"LevelUpNotice") as LevelUpNotice
	var spot: Vector3 = _arrival_spot(world, castle)

	is_demo_mode = true
	start_over()
	combat.let_go_of_the_fight()
	_reset_halls(door)
	if world.streamer != null and world.streamer.terrain != null:
		world.start_at(spot)
	world.player.global_transform = Transform3D(Basis(), spot + Vector3.UP * spawn_lift)
	world.player.reset_physics_interpolation()
	world.player.velocity = Vector3.ZERO
	world.player.is_input_enabled = true
	world.player.set_physics_process(true)
	_restock(combat, bag)
	if notice != null:
		notice.forget_levels()
	combat.home = world.player.global_transform
	_face_gate(world.player, combat, door.global_position)
	door.give.reset()
	if door.halls != null:
		door.halls._physics_process(0.0)

	return true


static func _arrival_spot(world: OpenWorld, castle: SealedKeep) -> Vector3:
	if world.streamer != null and world.streamer.terrain != null:
		return arrival(castle, world.streamer.terrain)

	return castle.door.to_global(Vector3(0.0, 0.0, ARRIVAL))


static func _reset_halls(door: KeepDoor) -> void:
	if door.halls == null:
		return

	door.halls.restore()
	if door.halls.fight != null:
		door.halls.fight.restore()


static func _restock(combat: PlayerCombat, bag: Inventory) -> void:
	combat.set_level(BossCatalog.of(KeepHalls.BOSS)["level"])
	combat.xp = 0.0
	combat.unspent_points = 0
	for stat: HeroAttributes.Stat in HeroAttributes.NAME_BY_STAT:
		combat.attributes.set_level(
			stat, HeroAttributes.START_LEVEL + SPENT.get(stat, 0), combat.vitals
		)
	for item: StringName in BAG:
		var missing: int = BAG[item] - bag.count_of(item)

		if missing > 0:
			bag.add_item(item, missing)
	bag.equip(WEAPON)
	combat.vitals.refill()


static func _face_gate(player: PlayerController, combat: PlayerCombat, gate: Vector3) -> void:
	combat.camera.look_toward(gate + Vector3.UP * GATE_LOOK)
	combat.model.global_rotation.y = atan2(
		gate.x - player.global_position.x, gate.z - player.global_position.z
	)
