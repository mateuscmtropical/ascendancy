@tool
extends "res://features/mobs/creature_import.gd"
## A máscara, a sela e as meias são cores da malha sob a textura de pelo.


func _post_import(scene: Node) -> Object:
	var skin: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var coat: BaseMaterial3D = skin.mesh.surface_get_material(0)
	var player: AnimationPlayer = scene.find_child("AnimationPlayer", true, false)

	super(scene)
	coat.vertex_color_use_as_albedo = true
	# Com mistura determinística, ossos sem trilha voltam ao repouso mesmo depois do uivo.
	player.deterministic = true
	for clip in player.get_animation_list():
		_remove_rest_turns(player.get_animation(clip))
	player.get_animation(&"Trot").loop_mode = Animation.LOOP_LINEAR

	return scene


func _remove_rest_turns(clip: Animation) -> void:
	for track in range(clip.get_track_count() - 1, -1, -1):
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		if _at_rest(clip, track):
			clip.remove_track(track)


func _at_rest(clip: Animation, track: int) -> bool:
	for key in clip.track_get_key_count(track):
		var turn: Quaternion = clip.track_get_key_value(track, key)

		if not turn.is_equal_approx(Quaternion.IDENTITY):
			return false

	return true
