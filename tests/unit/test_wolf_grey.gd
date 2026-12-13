extends GutTest
## O lobo cinza anda e morde como um canídeo: ordem lateral das pisadas, jarrete para trás e mordida
## fechada no fim do aviso. Os três casos falham no modelo de antes das pernas novas.

const MODEL: PackedScene = preload("res://art/creatures/wolf_grey/wolf_grey.glb")
const KEY_SECONDS: float = 1.0 / 30.0
## Pé a menos disto do ponto mais baixo dele no ciclo está no chão.
const STANCE_BAND: float = 0.012
## Sequência lateral: traseira, dianteira do mesmo lado, traseira do outro, dianteira do outro.
const LATERAL_SEQUENCE: Array[String] = ["hindfoot.L", "forefoot.L", "hindfoot.R", "forefoot.R"]
const HIND_LEGS: Array[String] = ["L", "R"]
const GAITS: Array[String] = ["Walk", "Run"]
## O jarrete fica atrás da linha do joelho até a pata pelo menos isto, em todo quadro do passo.
const LEAST_HOCK_SETBACK: float = 0.01
const BITE_SECONDS: float = 0.4
const BITE_TOLERANCE_DEGREES: float = 4.0
const LEAST_GAPE_DEGREES: float = 20.0

var _model: Node3D
var _player: AnimationPlayer
var _skeleton: Skeleton3D


func before_each() -> void:
	_model = MODEL.instantiate()
	add_child_autofree(_model)
	_player = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_skeleton = _model.find_child("Skeleton3D", true, false) as Skeleton3D


func test_the_walk_sets_the_feet_down_in_lateral_sequence() -> void:
	var length: float = _player.get_animation("Walk").length
	var landings: Array = LATERAL_SEQUENCE.map(_landing_second)
	var first: float = landings[0]
	var after_first: Array = landings.map(
		func(second: float) -> float: return fposmod(second - first, length)
	)

	for index in after_first.size() - 1:
		assert_lt(
			after_first[index],
			after_first[index + 1],
			"%s lands before %s" % [LATERAL_SEQUENCE[index], LATERAL_SEQUENCE[index + 1]]
		)


func test_the_hock_stays_behind_the_knee_and_the_paw(gait: String = use_parameters(GAITS)) -> void:
	var setbacks: Array = HIND_LEGS.map(_least_hock_setback.bind(gait))

	assert_gt(setbacks.min(), LEAST_HOCK_SETBACK, "%s: hock points backwards" % gait)


func test_the_bite_is_shut_as_the_warning_ends() -> void:
	var jaw: int = _skeleton.find_bone("jaw")
	var shut: Quaternion = _jaw_at(jaw, 0.0)
	var gapes: Array = range(roundi(BITE_SECONDS / KEY_SECONDS)).map(
		func(key: int) -> float: return _degrees_between(shut, _jaw_at(jaw, key * KEY_SECONDS))
	)

	assert_gt(gapes.max(), LEAST_GAPE_DEGREES, "the jaw opens during the warning")
	assert_lt(
		_degrees_between(shut, _jaw_at(jaw, BITE_SECONDS)),
		BITE_TOLERANCE_DEGREES,
		"and is shut when the bite lands"
	)


func _jaw_at(jaw: int, seconds: float) -> Quaternion:
	_player.play("Attack")
	_player.seek(seconds, true)

	return _skeleton.get_bone_pose_rotation(jaw)


func _degrees_between(from: Quaternion, to: Quaternion) -> float:
	return rad_to_deg(from.angle_to(to))


## O instante do ciclo do andar em que a pata pousa (primeiro quadro no chão depois de um no ar).
func _landing_second(foot: String) -> float:
	var heights: Array = _heights_of(_skeleton.find_bone(foot), "Walk")
	var lowest: float = heights.min()
	var keys: Array = range(heights.size()).filter(
		func(key: int) -> bool:
			return heights[key] < lowest + STANCE_BAND and heights[key - 1] >= lowest + STANCE_BAND
	)

	assert_eq(keys.size(), 1, "%s lands once a cycle" % foot)

	return (keys[0] if not keys.is_empty() else 0) * KEY_SECONDS


func _heights_of(bone: int, clip: String) -> Array:
	_player.play(clip)

	return range(roundi(_player.get_animation(clip).length / KEY_SECONDS)).map(
		func(key: int) -> float:
			_player.seek(key * KEY_SECONDS, true)

			return _skeleton.get_bone_global_pose(bone).origin.y
	)


## Quanto o jarrete fica para trás da linha do joelho até a pata, no pior quadro do clipe (para a
## frente do bicho é +Z).
func _least_hock_setback(side: String, clip: String) -> float:
	var knee: int = _skeleton.find_bone("shin.%s" % side)
	var hock: int = _skeleton.find_bone("hock.%s" % side)
	var paw: int = _skeleton.find_bone("hindfoot.%s" % side)

	_player.play(clip)

	var keys: Array = range(roundi(_player.get_animation(clip).length / KEY_SECONDS))
	var setbacks: Array = keys.map(
		func(key: int) -> float:
			_player.seek(key * KEY_SECONDS, true)

			return _setback(
				_skeleton.get_bone_global_pose(knee).origin,
				_skeleton.get_bone_global_pose(hock).origin,
				_skeleton.get_bone_global_pose(paw).origin
			)
	)

	return setbacks.min()


## Distância do jarrete à linha joelho-pata no plano de lado, positiva com ele para trás.
func _setback(knee: Vector3, hock: Vector3, paw: Vector3) -> float:
	var leg: Vector2 = Vector2(paw.z - knee.z, paw.y - knee.y).normalized()
	var backwards: Vector2 = Vector2(leg.y, -leg.x)

	return Vector2(hock.z - knee.z, hock.y - knee.y).dot(backwards)
