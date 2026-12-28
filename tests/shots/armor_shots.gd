extends Node3D
## As quatro classes de armadura viva lado a lado (guerreiro, assassino, arqueiro, mago), paradas
## num instante de um clipe. Argumentos (depois de --): --shot-out=<png>,
## --poses=Idle:0;Shoot:0.1;... (uma foto por pose; quem não tem o clipe fica no Idle).

const MODEL: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const ROLES: Array[String] = ["warrior", "assassin", "archer", "mage"]
const APART: float = 1.7
const TURN: float = 0.6

var _models: Array = []


func _ready() -> void:
	var out: String = ""
	var poses: String = "Idle:0"

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--shot-out="):
			out = argument.get_slice("=", 1)
		elif argument.begins_with("--poses="):
			poses = argument.get_slice("=", 1)

	_models = ROLES.map(_stand)

	for pose in poses.split(";"):
		await _shoot(pose, out)

	get_tree().quit()


func _stand(role: String) -> LivingArmorModel:
	var model: LivingArmorModel = MODEL.instantiate()

	model.role = role
	model.is_statue = true
	model.position.x = (ROLES.find(role) - (ROLES.size() - 1) * 0.5) * APART
	model.rotation.y = TURN
	add_child(model)

	return model


func _shoot(pose: String, out: String) -> void:
	for model: LivingArmorModel in _models:
		var player: AnimationPlayer = model._animation_player
		var clip: String = pose.get_slice(":", 0)

		player.active = true
		player.play(clip if player.has_animation(clip) else "Idle")
		player.seek(pose.get_slice(":", 1).to_float(), true)
		player.pause()

	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(
		"%s_%s.png" % [out.get_basename(), pose.get_slice(":", 0)]
	)
	print("SHOT %s" % pose)
