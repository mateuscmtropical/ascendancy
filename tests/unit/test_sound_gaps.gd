extends GutTest
## Cobre as correções de sons mudos ou errados em bot/neon-sons usando sons já existentes no repo:
## power stance e armas contundentes, quebra de guarda/raspão, armaduras e projéteis, portas/baús/
## grades/elevador/névoa, Aldric (onda de fogo azul/roxo e fúria) e interface/subida de nível.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const SETTINGS_SCENE: PackedScene = preload("res://features/ui/settings_menu.tscn")


func before_each() -> void:
	VoiceBudget.clear()


func test_tempered_blunt_weapon_stays_blunt_and_finisher_does_not_cut() -> void:
	var fighter: UnarmedFighter = UnarmedFighter.new()
	var tempered_club: WieldedWeapon = WieldedWeapon.of(&"clava+2")
	var sword: WieldedWeapon = WieldedWeapon.of(&"espada_curta")

	add_child_autofree(fighter)
	assert_true(tempered_club.is_blunt)
	assert_true(WieldedWeapon.pair(tempered_club, tempered_club).is_blunt)
	assert_false(WieldedWeapon.pair(sword, tempered_club).is_blunt)

	fighter.weapon = tempered_club
	fighter.request_attack(UnarmedFighter.Attack.SLASH)
	assert_eq(
		BlowSounds.contact_of(fighter, BlowSounds.Matter.FLESH, CombatFeel.Weight.FINISHER),
		BlowSounds.BLUNT_FLESH
	)

	fighter.weapon = sword
	assert_eq(
		BlowSounds.contact_of(fighter, BlowSounds.Matter.FLESH, CombatFeel.Weight.FINISHER),
		BlowSounds.CUT_HEAVY
	)


func test_power_stance_swing_uses_heavy_and_adds_second_blade_layer() -> void:
	var world: Node3D = Node3D.new()
	var fighter: UnarmedFighter = UnarmedFighter.new()
	var swing_player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	var second: AudioStreamPlayer3D

	add_child_autofree(world)
	world.add_child(fighter)
	world.add_child(swing_player)
	fighter.weapon = WieldedWeapon.of(&"espada_curta")
	fighter.weapon_by_attack[UnarmedFighter.Attack.TWIN] = WieldedWeapon.pair(
		fighter.weapon, fighter.weapon
	)
	fighter.request_attack(UnarmedFighter.Attack.TWIN)

	assert_eq(BlowSounds.swing_of(fighter), BlowSounds.SWING_HEAVY)
	second = BlowSounds.play_swing(world, fighter, swing_player, Vector3.UP)
	assert_not_null(second)
	assert_eq(swing_player.stream, BlowSounds.SWING_HEAVY)
	assert_eq(second.stream, BlowSounds.SWING_LIGHT)
	assert_almost_eq(second.pitch_scale, BlowSounds.TWIN_SECOND_PITCH, 0.001)


func test_hero_guard_break_and_graze_each_play_sound() -> void:
	var world: Node3D = Node3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var combat: PlayerCombat
	var stagger: PlayerStagger
	var vitals: Vitals
	var fighter: UnarmedFighter

	add_child_autofree(world)
	world.add_child(player)
	await wait_physics_frames(2)
	combat = player.get_node(^"PlayerCombat")
	stagger = player.get_node(^"PlayerStagger")
	vitals = player.get_node(^"Vitals")
	fighter = player.get_node(^"UnarmedFighter")

	fighter.set_blocking(true)
	vitals.stamina_is_free = false
	vitals.spend(Vitals.Pool.STAMINA, vitals.value(Vitals.Pool.STAMINA))
	var before: int = _count_streams(world, BlowSounds.GUARD_BROKEN)
	combat._through_shield(80.0, combat.model.global_basis.z, 1.0)
	assert_eq(_count_streams(world, BlowSounds.GUARD_BROKEN), before + 1)

	var before_graze: int = _count_streams(world, BlowSounds.BLUNT_FLESH)
	stagger.graze(Vector3.BACK)
	assert_eq(_count_streams(world, BlowSounds.BLUNT_FLESH), before_graze + 1)


func test_boss_posture_break_plays_guard_broken() -> void:
	var world: Node3D = Node3D.new()
	var boss: Boss = Boss.new(&"boss_2")

	add_child_autofree(world)
	world.add_child(boss)
	boss.set_physics_process(false)
	boss._enter(Boss.State.CHASE)
	var before: int = _count_streams(world, BlowSounds.GUARD_BROKEN)
	boss.break_posture()
	assert_eq(_count_streams(world, BlowSounds.GUARD_BROKEN), before + 1)


func test_mage_mend_and_ice_shard_smash_play_sounds() -> void:
	var creature: Creature = Creature.new()
	var arrow: CreatureArrow = CreatureArrow.new()
	var root: Window = get_tree().root

	add_child_autofree(creature)
	var before_mend: int = _count_streams(root, ArmorSpells.MEND_SOUND)
	ArmorSpells.glow_on(creature, 0.5)
	assert_eq(_count_streams(root, ArmorSpells.MEND_SOUND), before_mend + 1)

	arrow.energy = 30.0
	arrow.shape = BoxMesh.new()
	arrow.target = Vector3.FORWARD * 5.0
	add_child_autofree(arrow)
	var before_ice: int = _count_streams(root, CreatureArrow.ICE_BREAK_SOUND)
	arrow._smash(Vector3.ZERO, Vector3.FORWARD)
	assert_eq(_count_streams(root, CreatureArrow.ICE_BREAK_SOUND), before_ice + 1)


func test_keep_door_gate_chest_lift_and_boss_fog_play_sounds() -> void:
	var root: Window = get_tree().root
	var kit: DungeonKit = DungeonKit.of_all(DungeonKeep.KITS)
	var door: KeepDoor = KeepDoor.make()
	var gate: DungeonGate = DungeonGate.make(kit, Vector3.ZERO, Vector3.BACK, 4.0)
	var chest: DungeonChest = DungeonChest.make(kit)
	var lift: DungeonLift = DungeonLift.make(
		kit, 3.0, PackedFloat32Array([0.0, 4.0]), Vector3.RIGHT * 2.0, 0
	)
	var fog: BossFog = BossFog.new(BossRoom.round_of(Vector3.ZERO, 8.0))

	for node: Node in [door, gate, chest, lift, fog]:
		add_child_autofree(node)

	var before_wood: int = _count_streams(root, KeepDoor.DOOR_WOOD)
	door._sound_door(Vector3.ZERO)
	assert_eq(_count_streams(root, KeepDoor.DOOR_WOOD), before_wood + 1)

	var before_chain: int = _count_streams(root, HallGate.CHAIN)
	gate._open()
	assert_eq(_count_streams(root, HallGate.CHAIN), before_chain + 1)

	var before_chest: int = _count_streams(root, DungeonChest.OPEN_SOUND)
	chest._open()
	assert_eq(_count_streams(root, DungeonChest.OPEN_SOUND), before_chest + 1)

	before_chain = _count_streams(root, HallGate.CHAIN)
	lift.go_to(1)
	assert_eq(_count_streams(root, HallGate.CHAIN), before_chain + 1)
	var before_arrive: int = _count_streams(root, Destruction.KNOCK_WOOD)
	lift._arrive()
	assert_eq(_count_streams(root, Destruction.KNOCK_WOOD), before_arrive + 1)

	var before_fog: int = _count_streams(root, BossFog.WHOOSH_SOUND)
	fog.close_in()
	assert_eq(_count_streams(root, BossFog.WHOOSH_SOUND), before_fog + 1)
	fog.lift()
	assert_eq(_count_streams(root, BossFog.WHOOSH_SOUND), before_fog + 2)


func test_aldric_fire_wave_and_rage_voice_differentiate_blue_and_purple_fire() -> void:
	var root: Window = get_tree().root
	var world: Node3D = Node3D.new()
	var boss: Boss = Boss.new(&"boss_2")
	var wave_blue: WaveRing
	var wave_purple: WaveRing
	var voice: KnightVoice
	var model: KnightModel

	add_child_autofree(world)
	world.add_child(boss)
	boss.set_physics_process(false)
	await wait_process_frames(2)
	voice = boss._voice as KnightVoice
	model = boss._boss_body()._model as KnightModel

	var before_pyre: int = _count_streams(root, KnightPyre.SOUND)
	wave_blue = WaveRing.spread(world, Vector3.ZERO, boss, null)
	wave_blue.burn(false)
	assert_eq(_count_streams(root, KnightPyre.SOUND), before_pyre + 1)
	var blue_pitch: float = _last_stream(root, KnightPyre.SOUND).pitch_scale

	wave_purple = WaveRing.spread(world, Vector3.ZERO, boss, null)
	wave_purple.burn(true)
	assert_eq(_count_streams(root, KnightPyre.SOUND), before_pyre + 2)
	var purple_pitch: float = _last_stream(root, KnightPyre.SOUND).pitch_scale
	assert_lt(purple_pitch, blue_pitch)

	model.arm(KnightArms.SWORD)
	voice._burn(1.0)
	var calm_pitch: float = voice._burning.pitch_scale
	var calm_db: float = voice._burning.volume_db
	model.kindle()
	voice._burn(1.0)
	assert_lt(voice._burning.pitch_scale, calm_pitch)
	assert_gt(voice._burning.volume_db, calm_db)

	voice._cue_players.clear()
	voice.cue(&"roar")
	assert_true(voice._cue_players.has(&"roar"))
	assert_true(voice._cue_players.has(&"blaze"))
	assert_true(voice._cue_players.has(&"crackle"))


func test_ui_buses_level_points_settings_resume_and_quick_use_wheel_sounds() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var notice: LevelUpNotice
	var toast: LootToast
	var wheel: QuickUseWheel
	var inventory: Inventory
	var combat: PlayerCombat
	var settings: SettingsMenu = SETTINGS_SCENE.instantiate()
	var rows_heard: Array[InventorySounds.Kind] = []
	var wheel_heard: Array[InventorySounds.Kind] = []

	add_child_autofree(player)
	add_child_autofree(settings)
	await wait_physics_frames(2)
	notice = player.get_node(^"LevelUpNotice")
	toast = player.get_node(^"LootToast")
	wheel = player.get_node(^"QuickUseWheel")
	inventory = player.get_node(^"Inventory")
	combat = player.get_node(^"PlayerCombat")

	assert_eq(notice._sound.bus, &"Effects")
	assert_eq(toast._sound.bus, &"Effects")

	notice.point_rows()._sounds.played.connect(rows_heard.append)
	combat.unspent_points = 2
	notice.point_rows().add(HeroAttributes.Stat.HEALTH)
	notice.point_rows().remove(HeroAttributes.Stat.HEALTH)
	notice.point_rows().add(HeroAttributes.Stat.STRENGTH)
	notice.point_rows().undo()
	notice.point_rows().add(HeroAttributes.Stat.MANA)
	notice.point_rows().confirm()
	assert_eq(
		rows_heard,
		[
			InventorySounds.Kind.SELECT,
			InventorySounds.Kind.UNEQUIP,
			InventorySounds.Kind.SELECT,
			InventorySounds.Kind.CLOSE,
			InventorySounds.Kind.SELECT,
			InventorySounds.Kind.EQUIP,
		]
	)

	settings.visible = true
	settings._on_resume_pressed()
	assert_false(settings.visible)
	assert_eq(settings._interface_sound.stream, SettingsMenu.CLOSE_SOUND)

	inventory.add_item(&"bread", 1)
	wheel._sounds.played.connect(wheel_heard.append)
	wheel.open()
	wheel.point(Vector2(0.0, -RadialDial.AIM_REACH))
	wheel.close()
	assert_eq(
		wheel_heard,
		[InventorySounds.Kind.OPEN, InventorySounds.Kind.HOVER, InventorySounds.Kind.CLOSE]
	)


func _count_streams(parent: Node, stream: AudioStream) -> int:
	var count: int = 0

	for child in parent.get_children():
		if child is AudioStreamPlayer3D and (child as AudioStreamPlayer3D).stream == stream:
			count += 1

	return count


func _last_stream(parent: Node, stream: AudioStream) -> AudioStreamPlayer3D:
	var found: AudioStreamPlayer3D = null

	for child in parent.get_children():
		if child is AudioStreamPlayer3D and (child as AudioStreamPlayer3D).stream == stream:
			found = child as AudioStreamPlayer3D

	return found
