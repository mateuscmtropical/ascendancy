extends "res://tests/shots/arsenal_reel.gd"


func _demonstrate() -> void:
	_arm(&"adaga", &"alphas_fang")
	await _combo("crossed", WeaponHands.BLOCK_ACTION, 3)
	await _charge("fangs", WeaponHands.BLOCK_ACTION)
	_arm(&"lanca")
	await _combo("points", PUNCH, 3)
	await _charge("pierce", PUNCH)
	_arm(&"tidewarden", &"lanca")
	await _combo("double", WeaponHands.BLOCK_ACTION, 3)
