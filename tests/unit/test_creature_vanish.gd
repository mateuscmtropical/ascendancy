extends GutTest
## O bicho morto não cai tombado: para, acende, se desfaz e solta faíscas (pedido do dono). Só as
## cópias dos materiais dele se desfazem; o vizinho da mesma espécie fica inteiro.


func test_a_dying_creature_vanishes_instead_of_falling() -> void:
	var dying: CreatureBody = _body(Vector3.ZERO)
	var neighbour: CreatureBody = _body(Vector3(3.0, 0.0, 0.0))
	var calls: Array[int] = [0]
	var effect: CreatureVanish = dying.vanish(func() -> void: calls[0] += 1)
	var player: AnimationPlayer = dying.find_child("AnimationPlayer", true, false)

	assert_false(dying.is_in_group(TargetLock.GROUP), "sai dos alvos da trava na hora")
	assert_false(dying.is_bar_shown(), "a barra some")

	if player != null:
		assert_ne(player.current_animation, &"Death", "não toca o tombo")

	assert_gt(effect.materials().size(), 0, "tem o que desfazer")

	await wait_seconds(CreatureVanish.HOLD_SECONDS + CreatureVanish.FADE_SECONDS + 0.1)

	for material in effect.materials():
		assert_eq(material.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS)
		assert_almost_eq(material.albedo_color.a, 0.0, 0.05, "sumiu")

	assert_eq(_lowest_alpha(neighbour), 1.0, "o vizinho continua inteiro")
	assert_true(_plays(effect, CreatureVanish.SOUND), "o sumiço tem som")

	await wait_seconds(CreatureVanish.SPARK_SECONDS)

	assert_eq(calls[0], 1, "avisou o fim uma vez")


## The glow inside is the creature's own colour: a fixed gold turned pig, zebra and horse into the
## same cream cloud (review of 13/12).
func test_it_glows_in_its_own_colour_while_dissolving() -> void:
	var dying: CreatureBody = _body(Vector3.ZERO)
	var effect: CreatureVanish = dying.vanish(func() -> void: pass)

	for material in effect.materials():
		assert_eq(material.emission, Color(material.albedo_color, 1.0), "glows in its own colour")
		assert_eq(material.emission_texture, material.albedo_texture, "and its own coat")


## Regression (filmed 01/01, among the lamps of the halls): the body was gone and its shadow lay on
## the floor for another second. One mesh casts it for the whole body (SingleShadow), and nobody put
## it out.
func test_the_shadow_goes_before_the_body_does() -> void:
	for is_by_fire: bool in [false, true]:
		var dying: CreatureBody = _body(Vector3.ZERO, Creature.Species.LIVING_ARMOR)
		var shades: Array = dying.find_children("*", "MeshInstance3D", true, false).filter(
			CreatureVanish._is_only_shadow
		)
		var effect: CreatureVanish = dying.vanish(func() -> void: pass, is_by_fire)

		assert_gt(shades.size(), 0)
		effect._fade(CreatureVanish.SHADOW_OFF_SHARE - 0.1)
		assert_true(shades.all(_is_shown), "still there, still dark under it")
		effect._fade(CreatureVanish.SHADOW_OFF_SHARE)
		assert_false(shades.any(_is_shown))


func test_the_warm_up_covers_every_species() -> void:
	var host: Node3D = add_child_autofree(Node3D.new())

	CreatureVanish.warm(host)

	assert_eq(host.get_child_count(), Creature.Species.size())
	assert_eq(get_tree().get_nodes_in_group(TargetLock.GROUP).size(), 0, "none is a lock target")


func _body(spot: Vector3, species: Creature.Species = Creature.Species.WOLF) -> CreatureBody:
	var body: CreatureBody = CreatureBody.new()

	body.build(species, false)
	add_child_autofree(body)
	body.position = spot

	return body


func _is_shown(mesh: MeshInstance3D) -> bool:
	return mesh.visible


func _lowest_alpha(body: CreatureBody) -> float:
	var lowest: float = 1.0

	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		lowest = minf(lowest, _mesh_alpha(mesh))

	return lowest


func _mesh_alpha(mesh: MeshInstance3D) -> float:
	var material: BaseMaterial3D = (
		mesh.get_active_material(0) as BaseMaterial3D if mesh.mesh != null else null
	)

	return material.albedo_color.a if material != null else 1.0


func _plays(effect: CreatureVanish, sound: AudioStream) -> bool:
	for player: AudioStreamPlayer3D in effect.find_children(
		"*", "AudioStreamPlayer3D", true, false
	):
		if player.stream == sound:
			return true

	return false
