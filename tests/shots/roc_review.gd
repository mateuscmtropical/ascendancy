extends "res://tests/shots/roc_shots.gd"


func _run() -> void:
	var roc := _country.roc
	var nest := roc.tower().nest()
	_hero.set_physics_process(false)
	_hero.global_position = nest + Vector3.DOWN * 30.0
	$Ground.position = roc.tower().position
	seed(3112)
	roc.fly_to(roc.home)
	roc.follow(
		[
			nest + Vector3.UP * 1.5,
			nest + Vector3(0, 15, 32),
			nest + Vector3(36, 26, 62),
			nest + Vector3(72, 25, 38),
			nest + Vector3(48, 14, 0),
			nest + Vector3(14, 4, 0)
		]
	)
	for frame in 1080:
		await get_tree().physics_frame
		_camera.global_position = roc.global_position + Vector3(15, 6, 19)
		_camera.look_at(roc.global_position + Vector3.UP * 1.7)
		if frame % 120 == 0:
			print("PROBE roc ", frame, " ", roc.state, " ", roc.global_basis.y)
	get_tree().quit()
