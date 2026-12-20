extends Node3D
## A bola de fogo cheia ao lado do muro da cidade, no jogo de verdade (a praça), rente a ele: o
## rastro tem de queimar e cavar também na faixa de grama encostada no muro (dono, 20/12).
## Passar --character=male (a praça lê) e [--shot-out=<png>]; um print por instante de SHOT_TIMES e
## o último de cima.

const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const FROM_WALL: float = 4.0
const CAMERA_PITCH: float = -0.18
const CAST_AT: float = 4.0
const CHARGE_SECONDS: float = 2.6
## Depois de soltar.
const SHOT_TIMES: PackedFloat32Array = [0.6, 1.0, 2.5]
const SHOT_ARGUMENT: String = "--shot-out="


func _ready() -> void:
	var hub: Node3D = HUB_SCENE.instantiate()
	var wall: Rect2 = WildsClearing.HUB_CITY_CUTOUT
	var start: Vector3 = Vector3(wall.position.x - FROM_WALL, 0.0, wall.get_center().y + 30.0)
	var player: PlayerController
	var world: OpenWorld

	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	get_viewport().msaa_3d = Viewport.MSAA_2X
	add_child(hub)
	player = hub.get_node("Player")
	world = hub.get_node("OpenWorld")
	world.start_at(start)
	start.y = world.streamer.height_at(start.x, start.z) + 0.3
	player.global_position = start
	player.velocity = Vector3.ZERO
	player.get_node("CameraYaw").global_rotation.y = 0.0
	player.get_node("CharacterModel").rotation.y = PI
	player.get_node("CameraYaw/CameraPitch").rotation.x = CAMERA_PITCH
	_cast(player.get_node("FireballSpell"))


func _cast(spell: FireballSpell) -> void:
	var aim: Vector3

	await get_tree().create_timer(CAST_AT).timeout
	spell.begin_charge()
	await get_tree().create_timer(CHARGE_SECONDS).timeout
	aim = spell.global_position + Vector3.FORWARD * 22.0
	aim.y = spell.global_position.y
	spell.aim_at(aim)
	spell.release()

	for index in SHOT_TIMES.size():
		var waited: float = SHOT_TIMES[index - 1] if index > 0 else 0.0

		await get_tree().create_timer(SHOT_TIMES[index] - waited).timeout
		await RenderingServer.frame_post_draw
		_save(index)

	_look_from_above(spell.global_position)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_save(SHOT_TIMES.size())
	get_tree().quit()


func _look_from_above(point: Vector3) -> void:
	var camera: Camera3D = Camera3D.new()

	add_child(camera)
	camera.global_position = point + Vector3(-6.0, 26.0, -10.0)
	camera.rotation.x = -PI / 2.0
	camera.make_current()


func _save(index: int) -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(SHOT_ARGUMENT):
			var path: String = argument.trim_prefix(SHOT_ARGUMENT)

			path = "%s_%d.png" % [path.get_basename(), index]
			get_viewport().get_texture().get_image().save_png(path)
			print("SHOT ", path)
