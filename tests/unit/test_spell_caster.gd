extends GutTest

const MODEL_SCENE: PackedScene = preload("res://features/player/character_model.tscn")
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const CLIP_KEYS: Array[StringName] = [&"charge", &"hold", &"release"]


func test_every_gesture_clip_exists_under_its_imported_name() -> void:
	var model: CharacterModel = MODEL_SCENE.instantiate()
	var animation_player: AnimationPlayer
	var clips: Array[StringName] = []

	add_child_autofree(model)
	animation_player = model.get_node("AnimationPlayer")
	clips.append_array(_clips_of(SpellCaster.EXPLOSION_GESTURE))
	clips.append_array(_clips_of(SpellCaster.CLEAVE_GESTURE))

	assert_eq(clips.size(), 6)
	assert_eq(
		clips.filter(
			func(clip: StringName) -> bool: return not animation_player.has_animation(clip)
		),
		[],
		"the importer drops a _Loop suffix: ask for the name it keeps"
	)


func test_charging_plants_the_feet_and_takes_the_whole_body() -> void:
	var player: PlayerController = _spawn_player()
	var spell: ExplosionSpell = player.get_node("ExplosionSpell")
	var caster: SpellCaster = player.get_node("SpellCaster")

	Input.action_press(&"move_forward")
	await wait_physics_frames(20)
	spell.begin_charge()
	# A freada é uma mola (GroundGait): 0,18 s de suavização assenta o corpo em ~0,7 s.
	await wait_physics_frames(40)
	Input.action_release(&"move_forward")

	assert_almost_eq(Vector2(player.velocity.x, player.velocity.z).length(), 0.0, 0.05)
	assert_true(caster.is_casting())
	assert_false(caster._is_on_upper_body, "standing still, the whole body plays the gesture")


## O mouse leva o alvo em vez de girar a câmera, até a mira travar.
func test_the_mouse_moves_the_explosion_until_it_locks() -> void:
	var player: PlayerController = _spawn_player()
	var spell: ExplosionSpell = player.get_node("ExplosionSpell")
	var caster: SpellCaster = player.get_node("SpellCaster")
	var before: Vector2

	spell.begin_charge()
	before = spell.aim_offset
	assert_eq(caster.take_mouse(Vector2(40.0, -100.0)), Vector2.ZERO)
	assert_gt(spell.aim_offset.x, before.x, "right")
	assert_lt(spell.aim_offset.y, before.y, "away, north")

	spell.locked_target = Vector3.ONE
	assert_eq(caster.take_mouse(Vector2(40.0, -100.0)), Vector2(40.0, -100.0), "look around")
	spell.cancel()
	assert_eq(caster.take_mouse(Vector2(0.0, -100.0)), Vector2(0.0, -100.0))


func test_the_body_faces_where_the_explosion_will_land() -> void:
	var player: PlayerController = _spawn_player()
	var spell: ExplosionSpell = player.get_node("ExplosionSpell")
	var caster: SpellCaster = player.get_node("SpellCaster")

	await wait_physics_frames(2)
	spell.begin_charge()
	spell.aim_offset = Vector2(120.0, 0.0)
	assert_almost_eq(caster.aim_at(Vector3.FORWARD), spell.aim_point(), Vector3.ONE * 0.01)
	assert_gt(caster.aim_at(Vector3.FORWARD).x, 100.0)
	spell.cancel()


func _clips_of(gesture: Dictionary[StringName, Variant]) -> Array:
	return CLIP_KEYS.map(func(key: StringName) -> StringName: return gesture[key])


func _spawn_player() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)

	return player
