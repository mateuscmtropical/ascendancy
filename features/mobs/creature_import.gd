@tool
extends EditorScenePostImport
## Script de import das criaturas de `art/creatures`: o glTF não guarda quais clipes se repetem,
## então os de ficar parado e de andar viram laço aqui.

const LOOPING_CLIPS: Array[String] = ["Idle", "Walk", "Run"]


func _post_import(scene: Node) -> Object:
	var player: AnimationPlayer = (
		scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	)

	for clip_name in LOOPING_CLIPS:
		if player.has_animation(clip_name):
			player.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR

	return scene
