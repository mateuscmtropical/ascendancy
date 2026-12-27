extends GutTest
## Os golpes corpo a corpo da Brinebell e da Murkcap a 60 Hz: o corpo inteiro vai no golpe, cada
## acerto sai de um lado, a emenda de um golpe no outro não dá tranco, nenhuma ponta entra no chão e
## o que corta risca o ar.

const STEP: float = 1.0 / 60.0
const FLOOR_LIMIT: float = -0.03
## O último elo, da junta à ponta.
const LAST_LINK: float = 0.28
const MAX_SEAM: float = 0.12
const MAX_TIP_SPEED: float = 45.0
const TIPS: Dictionary[Creature.Species, Array] = {
	Creature.Species.BRINEBELL: ["sting0_3", "sting2_3", "sting5_3", "arm0_1"],
	Creature.Species.MURKCAP: ["root0_2", "root3_2", "root5_2"],
}
## O osso que diz para que lado o golpe vai.
const LEADS: Dictionary[Creature.Species, Array] = {
	Creature.Species.BRINEBELL: [&"lash", "sting0_3"],
	Creature.Species.MURKCAP: [&"butt", "cap"],
}
const CUTS: Dictionary[Creature.Species, Array] = {
	Creature.Species.BRINEBELL: [&"lash", &"whorl"],
	Creature.Species.MURKCAP: [&"butt", &"whip", &"top"],
}


func test_every_blow_moves_the_body_and_stays_off_the_ground() -> void:
	for species in TIPS:
		var creature: Creature = _spawn(species)

		for move: StringName in _melee(creature):
			var seen: Dictionary = _play(creature, move)

			assert_gt(seen["span"], 0.12, "%s: the body goes with it" % move)
			assert_gt(seen["low"], FLOOR_LIMIT, "%s: no tip in the ground" % move)
			gut.p(
				(
					"%s span %.2f low %.3f tips %.1f m/s"
					% [move, seen["span"], seen["low"], seen["speed"]]
				)
			)
			assert_lt(seen["speed"], MAX_TIP_SPEED, "%s: no jump of a tip" % move)


func test_a_linked_blow_starts_where_the_last_one_was() -> void:
	for species in TIPS:
		var creature: Creature = _spawn(species)

		for move: StringName in _melee(creature):
			for next: StringName in creature._artist._moves[move].get("then", []):
				_play(creature, move, true)

				var before: Transform3D = _body_of(creature)

				_begin(creature, next)
				_tick(creature)
				assert_lt(
					before.origin.distance_to(_body_of(creature).origin),
					MAX_SEAM,
					"%s to %s" % [move, next]
				)


func test_the_two_hits_come_from_two_sides() -> void:
	for species in LEADS:
		var creature: Creature = _spawn(species)
		var sides: Array[float] = []

		_begin(creature, LEADS[species][0])

		while creature._artist.is_striking():
			var done: int = creature._artist._done

			_tick(creature)

			if creature._artist._done > done:
				# A ponta chega um triz depois do corpo.
				for _late in 3:
					_tick(creature)

				sides.append(_bone(creature, LEADS[species][1]).x)

		assert_eq(sides.size(), 2)
		assert_lt(sides[0] * sides[1], 0.0, "%s" % [sides])


func test_what_cuts_draws_in_the_air() -> void:
	for species in CUTS:
		var creature: Creature = _spawn(species)

		for move: StringName in CUTS[species]:
			assert_true(_play(creature, move)["drew"], move)


func _melee(creature: Creature) -> Array:
	return creature._artist._moves.keys().filter(
		func(move: StringName) -> bool: return not creature._artist._moves[move].has("spits")
	)


## O golpe inteiro, ou só até o instante em que o seguinte entra (to_link).
func _play(creature: Creature, move: StringName, to_link: bool = false) -> Dictionary:
	var info: Dictionary = creature._artist._moves[move]
	var strikes: Array = info["strikes"]
	var link_at: float = info.get("carry", CreatureArtist.CARRY)
	var seen: Dictionary = {"span": 0.0, "low": INF, "speed": 0.0, "drew": false}
	var start: Transform3D
	var tips: Array

	link_at += info["recover"] if strikes.is_empty() else strikes[-1].x
	creature._artist.drop()
	creature._body._lift.transform = Transform3D.IDENTITY

	for _idle in 20:
		_model(creature).pose(STEP)

	start = _body_of(creature)
	tips = TIPS[creature.species].map(_bone.bind(creature, true))
	_begin(creature, move)

	while creature._artist.is_busy() and not (to_link and creature._artist._clock >= link_at):
		_tick(creature)

		var now: Transform3D = _body_of(creature)
		var spots: Array = TIPS[creature.species].map(_bone.bind(creature, true))
		var turned: float = start.basis.get_rotation_quaternion().angle_to(
			now.basis.get_rotation_quaternion()
		)

		seen["span"] = maxf(seen["span"], turned + start.origin.distance_to(now.origin))

		for chain: BoneChain in _chains(creature):
			var joint: Vector3 = _bone(
				creature, _model(creature).get("_bones").get_bone_name(chain.bones[-1])
			)

			seen["low"] = minf(seen["low"], joint.y + chain.ways[-1].y * LAST_LINK)

		for index in spots.size():
			seen["speed"] = maxf(seen["speed"], spots[index].distance_to(tips[index]) / STEP)

		for trail in _model(creature)._ribbons:
			seen["drew"] = seen["drew"] or (trail != null and trail.is_cutting_now())

		tips = spots

	return seen


func _begin(creature: Creature, move: StringName) -> void:
	creature._artist._begin(move)
	creature._artist._pace = 1.0
	creature._artist._hold_left = 0.0
	creature._artist._has_linked = true


func _tick(creature: Creature) -> void:
	creature.global_transform = Transform3D.IDENTITY
	creature._artist.act(STEP)
	creature.global_transform = Transform3D.IDENTITY
	_model(creature).pose(STEP)


func _model(creature: Creature) -> ArtModel:
	return creature._body._model as ArtModel


func _chains(creature: Creature) -> Array[BoneChain]:
	var model: ArtModel = _model(creature)

	return (model as BrinebellModel)._chains if model is BrinebellModel else model.get("_roots")


func _body_of(creature: Creature) -> Transform3D:
	return _model(creature)._body_in_creature


## A junta no espaço do bicho.
func _bone(first: Variant, second: Variant, is_mapped: bool = false) -> Vector3:
	var creature: Creature = second if is_mapped else first
	var tag: String = first if is_mapped else second
	var bones: Skeleton3D = _model(creature).get("_bones")
	var spot: Vector3 = bones.get_bone_global_pose(bones.find_bone(tag)).origin

	return creature.global_transform.affine_inverse() * bones.global_transform * spot


func _spawn(species: Creature.Species) -> Creature:
	var creature: Creature = Creature.new()
	var prey: Node3D = add_child_autofree(Node3D.new())

	prey.position = Vector3(0.0, 0.0, 2.4)
	creature.species = species
	creature.prey = prey
	creature.is_varied = false
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.group = [creature]
	creature.seed_random(23)
	add_child_autofree(creature)
	creature.set_physics_process(false)
	_model(creature).set_process(false)
	creature._mood = Creature.Mood.HUNT

	return creature
