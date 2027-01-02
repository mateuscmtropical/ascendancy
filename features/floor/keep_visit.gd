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


static func is_asked(arguments: PackedStringArray) -> bool:
	return ARGUMENT in arguments


## Antes de o mundo montar os chefes: na demo ninguém foi vencido ainda.
static func start_over() -> void:
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)


## O castelo fechado deste mundo.
static func castle_of(world: OpenWorld) -> SealedKeep:
	return world.dungeons.filter(func(one: Dungeon) -> bool: return one is SealedKeep).front()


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
