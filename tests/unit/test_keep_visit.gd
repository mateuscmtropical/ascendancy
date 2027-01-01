extends GutTest
## A demo da masmorra fechada (`jogar.bat --keep`, KeepVisit): o herói sai pronto para o Aldric, e o
## progresso de quem joga fica como estava.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _usual_ledger: String


func before_all() -> void:
	_usual_ledger = BossLedger.path


func after_all() -> void:
	DirAccess.remove_absolute(KeepVisit.LEDGER)
	BossLedger.path = _usual_ledger


func test_it_opens_only_when_asked() -> void:
	assert_true(KeepVisit.is_asked(["--seed=3", "--keep"]))
	assert_false(KeepVisit.is_asked(["--wilds"]))
	assert_eq(Boot.KEEP_ARGUMENT, KeepVisit.ARGUMENT)


func test_the_hero_is_ready_for_the_keep() -> void:
	var hero: PlayerController = PLAYER_SCENE.instantiate()
	var combat: PlayerCombat = hero.get_node(^"PlayerCombat")
	var bag: Inventory = hero.get_node(^"Inventory")
	var wheel: SpellWheel = hero.get_node(^"SpellWheel")

	add_child_autofree(hero)
	hero.set_physics_process(false)
	KeepVisit.outfit(combat, bag)
	assert_eq(combat.level, BossCatalog.of(KeepHalls.BOSS)["level"], "o nível do Aldric")
	assert_eq(combat.unspent_points, 0, "nada a escolher antes de jogar")
	assert_true(wheel.knows(hero.get_node(^"ExplosionSpell")), "a explosão cabe nos salões")
	assert_eq(bag.equipped_in(ItemCatalog.Slot.MAIN_HAND), KeepVisit.WEAPON)
	assert_eq(bag.count_of(&"health_potion"), KeepVisit.BAG[&"health_potion"])
	assert_almost_eq(
		combat.vitals.value(Vitals.Pool.HEALTH), combat.vitals.maximum(Vitals.Pool.HEALTH), 0.1
	)


## Os níveis dele são de antes de a demo começar: nada a comemorar na cara do portão. A faixa de
## "LEVEL UP" cobria o nome do primeiro salão e o "!" ficava a demo inteira no canto.
func test_no_level_is_cheered_at_the_gate() -> void:
	var hero: PlayerController = PLAYER_SCENE.instantiate()
	var combat: PlayerCombat = hero.get_node(^"PlayerCombat")
	var notice: LevelUpNotice = hero.get_node(^"LevelUpNotice")

	add_child_autofree(hero)
	hero.set_physics_process(false)
	watch_signals(combat)
	KeepVisit.outfit(combat, hero.get_node(^"Inventory") as Inventory)
	assert_signal_not_emitted(combat, "leveled_up")
	assert_eq(notice.pending_levels, 0)
	assert_false(notice._badge.visible, "nada a escolher")


## Vencido na demo, ele volta na próxima, e continua por vencer no jogo de quem a abriu.
func test_the_demo_never_touches_the_progress_of_who_plays() -> void:
	var was_beaten: bool = BossLedger.is_defeated(KeepHalls.BOSS)

	KeepVisit.start_over()
	BossLedger.record(KeepHalls.BOSS)
	assert_true(BossLedger.is_defeated(KeepHalls.BOSS))
	KeepVisit.start_over()
	assert_false(BossLedger.is_defeated(KeepHalls.BOSS), "a demo recomeça com ele no trono")
	BossLedger.path = _usual_ledger
	assert_eq(BossLedger.is_defeated(KeepHalls.BOSS), was_beaten)


## Atrás da tela de carregamento (Wilds.finish_opening) a masmorra já se ergue e se ensaia: quem
## joga a demo entra pelo portão sem esperar, e a primeira armadura que cai não trava a luta
## enquanto a placa aprende a desenhar o que ela deixa.
func test_the_demo_opens_with_the_keep_ready() -> void:
	var hero: PlayerController = PLAYER_SCENE.instantiate()
	var castle: SealedKeep = autofree(SealedKeep.new())
	var world: OpenWorld = autofree(OpenWorld.new())
	var told: Array[float] = []

	DungeonKit.of_all(KeepHalls.KITS)
	add_child_autofree(hero)
	hero.set_physics_process(false)
	castle.door = KeepDoor.make()
	castle.door.hero = hero
	add_child_autofree(castle.door)
	world.player = hero
	world.dungeons.assign([castle])

	await KeepVisit.prepare(world, func(share: float) -> void: told.append(share))
	assert_not_null(castle.door.halls)
	assert_almost_eq(told.back(), 1.0, 0.001, "a barra anda até o fim")

	castle.door.enter()
	assert_true(await wait_for_signal(castle.door.entered, 3.0), "sem espera")
	assert_eq(castle.door.halls.here(), KeepHalls.FIRE_ROOM)
	Screenless.forgive(get_errors())
