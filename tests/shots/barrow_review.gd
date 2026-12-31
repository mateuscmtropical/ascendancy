extends Node3D
## Acompanhar uma passada inteira de cada lado sem atravessar o casco.

var _time := 0.18 * 1440.0 + 300.0


func _ready() -> void:
	seed(3112)
	var barrow := OldBarrow.new(WildsTrails.of_floor(1, Wilds.DEFAULT_SEED), 1440.0)
	barrow.clock = func() -> float: return _time
	barrow.ground = func(_x: float, _z: float) -> float: return 0.0
	barrow.listener = $Camera
	add_child(barrow)
	var hull := barrow.body.hull
	$Ground.global_position = hull.global_position * Vector3(1, 0, 1)
	for frame in 720:
		_time += 1.0 / 60.0
		var side := 1.0 if frame < 360 else -1.0
		var offset := Vector3(side * 38.0, 6.0, 17.0)
		$Camera.global_position = hull.global_position + hull.global_basis * offset
		$Camera.look_at(hull.global_position + Vector3.UP * 7.0)
		if frame % 120 == 0:
			print("PROBE barrow ", frame, " ", barrow.moment.travelled, " ", barrow.moment.speed)
		await get_tree().physics_frame
	get_tree().quit()
