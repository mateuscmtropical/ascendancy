extends GutTest

const MODEL_SCENE: PackedScene = preload("res://features/player/character_model.tscn")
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


func _clips_of(gesture: Dictionary[StringName, Variant]) -> Array:
	return CLIP_KEYS.map(func(key: StringName) -> StringName: return gesture[key])
