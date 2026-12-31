extends "res://tests/shots/creature_arts.gd"
## Cada entrada do livro, sem encadear outra antes de terminar o recuo.


func _ready() -> void:
	seed(3112)
	_read_arguments()
	_look_at_all(Vector2(6.0, 4.4), 4.4)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	add_child(floor_body)
	_review.call_deferred()


func _review() -> void:
	var camera := get_viewport().get_camera_3d()
	var book := _book()
	var failed := false
	for move: StringName in book["moves"]:
		var actor := _spawn(Vector3.ZERO)
		var artist := actor._artist
		actor._mood = Creature.Mood.HUNT
		if actor._body._model is ThresherModel:
			(actor._body._model as ThresherModel)._wake()
		if actor.tactics is LockjawTactics:
			(actor.tactics as LockjawTactics)._wake(actor)
		actor.set_physics_process(false)
		camera.position = Vector3(0, 1.48, 30)
		for frame in 15:
			await get_tree().physics_frame
		artist.longest = 1
		artist._begin(move)
		artist._hold_at = INF
		var count := 0
		for frame in 320:
			await get_tree().physics_frame
			if not artist.is_busy():
				break
			actor._physics_process(STEP)
			count = maxi(count, artist._done)
			camera.position.x = actor.position.x
		var expected: int = book["moves"][move]["strikes"].size()
		print("ART ", move, " ", count, "/", expected)
		if count != expected or artist.is_busy():
			failed = true
		actor.prey.queue_free()
		actor.queue_free()
	print("ART REVIEW ", "FAILED" if failed else "COMPLETE")
	get_tree().quit(1 if failed else 0)
