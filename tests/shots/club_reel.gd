extends "res://tests/shots/arsenal_reel.gd"


func _demonstrate() -> void:
	_arm(&"clava")
	await _combo("club", PUNCH, 4)
	await _charge("club_charge", PUNCH)
	_hands._set_grip(true, false)
	await _combo("long", PUNCH, 4)
	_arm(&"tuskbreaker", &"clava")
	await _combo("pair", WeaponHands.BLOCK_ACTION, 3)
