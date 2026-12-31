extends Node3D
## Usar um arquivo isolado. A cena de ensaio não acorda o animal no jogo.


func _ready() -> void:
	seed(3112)
	BossLedger.path = "user://review_sleeper.cfg"
	DirAccess.remove_absolute(BossLedger.path)
	$Camera.global_position = Vector3(57, 13, 45)
	$Camera.look_at(Vector3(0, 7, -9))
	$Ground.position.y = -2.0
	var sleeper := LakeSleeper.new($Camera)
	add_child(sleeper)
	sleeper.rise()
	for frame in 1380:
		await get_tree().physics_frame
		if frame % 180 == 0:
			print("PROBE sleeper ", frame, " ", sleeper.risen, " ", sleeper.head.position)
	DirAccess.remove_absolute(BossLedger.path)
	get_tree().quit()
