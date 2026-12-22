extends "res://tests/shots/place_world_shots.gd"
## A camp before, during and after an explosion in it (WildsCampBreakables). Arguments (after --):
## the ones of place_world_shots.gd (--shot-out, --place, --eye) and [--energy=<of the blast>]
## [--at=<out,side of the blast, from the camp's middle>]. Leaves <png>_0.png, _1.png and _2.png.

const BLAST_RADIUS: float = 6.0
const REACH: float = 10.0
## Seconds after the blast of each picture (the first is before it).
const MOMENTS: Array[float] = [0.0, 0.3, 5.0]


func _run() -> void:
	var place: WildsPlace = _find_place(_argument("--place=", "camp"))
	var output: String = _argument("--shot-out=", "user://camp.png").trim_suffix(".png")
	var eye: PackedFloat64Array = _argument("--eye=", "23,5,1,-16,-5,1.5").split_floats(",", false)
	var at: PackedFloat64Array = _argument("--at=", "0,0").split_floats(",", false)
	var blast: Impact
	var seconds: float = 0.0

	_camera.look_at_from_position(
		_spot(place, Vector3(eye[0], eye[1], eye[2])), _spot(place, Vector3(eye[3], eye[4], eye[5]))
	)

	while not _wilds.is_settled():
		await get_tree().process_frame

	await get_tree().create_timer(SETTLE_SECONDS).timeout
	blast = Impact.new(
		_spot(place, Vector3(at[0], at[1], -EYE_HEIGHT)),
		Vector3.DOWN,
		REACH,
		float(_argument("--energy=", "1600"))
	)
	blast.blast_radius = BLAST_RADIUS

	for moment in MOMENTS.size():
		await get_tree().create_timer(maxf(MOMENTS[moment] - seconds, 0.01)).timeout
		seconds = MOMENTS[moment]
		await _save("%s_%d.png" % [output, moment], str(moment))

		if moment == 0:
			await get_tree().physics_frame
			Destruction.strike(blast, self)

	get_tree().quit()
