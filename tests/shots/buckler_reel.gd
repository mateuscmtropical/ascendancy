extends "res://tests/shots/arsenal_reel.gd"


func _demonstrate() -> void:
	_arm(&"broquel")
	_hands._set_grip(false, true)
	await _combo("bash", PUNCH, 2)
	await _combo("shield_contact", PUNCH, 2, true)
	await _charge("shield_charge", PUNCH)
