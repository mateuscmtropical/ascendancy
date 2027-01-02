extends GutTest
## As mortes de quem tem corpo de gente (armaduras vivas, bandido, espantalho): toda queda acaba com
## o corpo inteiro no chão. A segunda queda deles parava no ar, a um palmo e meio do piso (vista no
## filme das mortes de 01/01), e agora cada classe de armadura tem a sua.

const TRUNK: Array[String] = ["pelvis", "spine_03", "Head"]
## O meio do tronco de quem está deitado (de bruços, de costas ou de lado) não passa disto (m).
const LYING: float = 0.36
## Nada do esqueleto fica abaixo do piso mais do que a sola de quem está em pé.
const SUNK: float = -0.06
## Depois do baque o corpo ainda quica, mas não levanta mais do que isto.
const BOUNCE: float = 0.15


func test_every_fall_ends_with_the_whole_body_on_the_ground() -> void:
	for who in _bodies():
		var body: CreatureBody = _bodies()[who].call()
		var skeleton: Skeleton3D = _skeleton(body)
		var player: AnimationPlayer = _player(body)

		for clip in body.death_clips():
			_show(player, clip, player.get_animation(clip).length)

			for bone in TRUNK:
				assert_lt(_height(skeleton, bone), LYING, "%s, %s: %s no chão" % [who, clip, bone])

			assert_gt(_lowest(skeleton), SUNK, "%s, %s: nada debaixo do piso" % [who, clip])


func test_the_dust_rises_when_the_body_lands_and_it_stays_down() -> void:
	for role in LivingArmorModel.BODY_BY_ROLE:
		var body: CreatureBody = _armor(role)
		var skeleton: Skeleton3D = _skeleton(body)
		var player: AnimationPlayer = _player(body)
		var length: float = player.get_animation(&"Death_B").length
		var thud: float = FallDust.thud_seconds(player.get_animation(&"Death_B"))
		var end: float

		_show(player, &"Death_B", length)
		end = _height(skeleton, TRUNK[1])

		for share: float in [0.0, 0.25, 0.5, 0.75]:
			_show(player, &"Death_B", lerpf(thud, length, share))
			assert_lt(_height(skeleton, TRUNK[1]) - end, LYING, "%s já caiu no baque" % role)

			if share > 0.0:
				assert_lt(_height(skeleton, TRUNK[1]) - end, BOUNCE, "%s não levanta" % role)


func test_each_armour_falls_in_its_own_way() -> void:
	var poses: Array[PackedVector3Array] = []

	for role in LivingArmorModel.BODY_BY_ROLE:
		var body: CreatureBody = _armor(role)
		var player: AnimationPlayer = _player(body)
		var pose: PackedVector3Array = []

		_show(player, &"Death_B", player.get_animation(&"Death_B").length)

		for bone in TRUNK:
			pose.append(_place(_skeleton(body), bone).snappedf(0.1))

		assert_false(pose in poses, "%s não repete a queda de outra" % role)
		poses.append(pose)


func test_an_empty_armour_is_heard_when_it_hits_the_floor() -> void:
	var armour: CreatureBody = _armor(ArmorTactics.MAGE)
	var player: AnimationPlayer = _player(armour)

	armour.die(1, func() -> void: pass)
	await wait_seconds(FallDust.thud_seconds(player.get_animation(&"Death_B")) - 0.2)
	assert_eq(_crashes().size(), 0, "calada enquanto escorrega pelo cajado")
	await wait_seconds(0.4)
	assert_eq(_crashes().size(), 1, "e o aço no piso, com a poeira")

	_bandit()._raise_dust()
	assert_eq(_crashes().size(), 1, "gente não cai com esse barulho")
	_crashes().map(func(crash: Node) -> void: crash.free())


func _crashes() -> Array[Node]:
	return get_tree().root.get_children().filter(
		func(node: Node) -> bool:
			return node is AudioStreamPlayer3D and node.stream.resource_path.contains("armor_fall")
	)


func _bodies() -> Dictionary[String, Callable]:
	var made: Dictionary[String, Callable] = {}

	for role in LivingArmorModel.BODY_BY_ROLE:
		made[role] = _armor.bind(role)

	made["bandit"] = _bandit

	return made


func _bandit() -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(Creature.Species.BANDIT, false)
	add_child_autofree(body)

	return body


func _armor(role: String) -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(Creature.Species.LIVING_ARMOR, false)
	(body.find_children("*", "LivingArmorModel", true, false)[0] as LivingArmorModel).role = role
	add_child_autofree(body)

	return body


func _show(player: AnimationPlayer, clip: StringName, seconds: float) -> void:
	# A armadura que dorme tem a animação desligada.
	player.active = true
	player.play(clip)
	player.seek(seconds, true)


func _skeleton(body: Node) -> Skeleton3D:
	return body.find_children("*", "Skeleton3D", true, false)[0]


func _player(body: Node) -> AnimationPlayer:
	return body.find_children("*", "AnimationPlayer", true, false)[0]


func _place(skeleton: Skeleton3D, bone: String) -> Vector3:
	return (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
	)


func _height(skeleton: Skeleton3D, bone: String) -> float:
	return _place(skeleton, bone).y


func _lowest(skeleton: Skeleton3D) -> float:
	var low: float = INF

	for bone in skeleton.get_bone_count():
		low = minf(low, (skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin).y)

	return low
