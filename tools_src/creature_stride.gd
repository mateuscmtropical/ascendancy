extends SceneTree
## Mede a velocidade do pé de apoio nos clipes de passo dos bichos de luta e imprime a tabela
## CreatureStride.SPEED_BY_CLIP. godot --headless --path . -s tools_src/creature_stride.gd


func _initialize() -> void:
	# O AnimationPlayer só pousa o esqueleto depois de um quadro na árvore.
	await process_frame

	for path in CreatureStride.MODELS:
		_measure_model(path)

	quit()


func _measure_model(path: String) -> void:
	var model: Node3D = (load(path) as PackedScene).instantiate()
	var player: AnimationPlayer

	root.add_child(model)
	player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer

	for clip in CreatureStride.GAIT_CLIPS:
		if player != null and player.has_animation(clip):
			print(
				(
					'STRIDE "%s" &"%s": %.3f'
					% [path, clip, CreatureStride.measure(model, player, clip)]
				)
			)

	model.free()
