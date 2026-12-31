extends SkeletonModifier3D
## Pequenos gestos depois do clipe. Só o pescoço gira, sem deslocar o apoio,
## as mãos nem o objeto que elas seguram. Dorme junto com o esqueleto.

var manner: StringName
var _body: CharacterModel
var _neck: int
var _clock: float
var _greeting: StringName
var _since: float = 2.0


func attach(body: CharacterModel, role: StringName) -> void:
	var rig := body.skeleton()
	_neck = rig.find_bone(&"neck_01")
	_body = body
	manner = role
	_clock = float(body.fidget_seed % 401) * 0.01
	rig.add_child(self)
	active = _neck >= 0 and role != &""


func greet(kind: StringName) -> void:
	_greeting = kind
	_since = 0.0
	active = _neck >= 0


func _process_modification_with_delta(delta: float) -> void:
	_clock += delta
	_since += delta
	var at := _body.animation_seconds() if manner == &"couple" else _clock
	var turn := pose(manner, at, _body.animation_phase(), _body.current_animation())
	if _since < 1.6:
		turn += pose(_greeting, _since, 0.0, &"")
	elif manner == &"":
		active = false
	if _neck < 0 or turn.length_squared() < 0.000001:
		return
	var rig := get_skeleton()
	if absf(turn.x) > 0.0005:
		CastTension.turn_bone_in_body(rig, _neck, Vector3.RIGHT, turn.x)
	if absf(turn.y) > 0.0005:
		CastTension.turn_bone_in_body(rig, _neck, Vector3.UP, turn.y)
	if absf(turn.z) > 0.0005:
		CastTension.turn_bone_in_body(rig, _neck, Vector3.BACK, turn.z)


## Entrada, sustentação e volta. As pontas têm velocidade nula.
static func pulse(t: float, start: float, top: float, release: float, end: float) -> float:
	return smoothstep(start, top, t) * (1.0 - smoothstep(release, end, t))


static func pose(role: StringName, seconds: float, phase: float, clip: StringName) -> Vector3:
	var turn := Vector3.ZERO
	match role:
		&"street":
			var t := fposmod(seconds, 5.6)
			turn = Vector3(0, 0.18, -0.035) * pulse(t, 1.0, 1.4, 1.95, 2.55)
		&"guest":
			if clip != &"ual1/Walk":
				var t := fposmod(seconds, 4.8)
				var listen := pulse(t, 0.2, 0.68, 1.7, 2.2)
				var nod := pulse(t, 1.0, 1.2, 1.22, 1.56)
				turn = Vector3(0.11 * nod, -0.12 * listen, 0.06 * listen)
		&"bard":
			var beat := TAU * TavernLute.STRUM_HERTZ * seconds / 4.0
			turn = Vector3(0.052 * sin(beat * 2.0 - 0.45), 0.0, 0.076 * sin(beat))
		&"welcome":
			var bow := pulse(seconds, 0.0, 0.27, 0.34, 0.73)
			turn = Vector3(0.19 * bow, 0.0, -0.04 * bow)
		&"offer":
			var tilt := pulse(seconds, 0.0, 0.32, 0.91, 1.55)
			turn = Vector3(
				-0.06 * tilt + 0.13 * pulse(seconds, 0.68, 0.88, 0.9, 1.3), 0, 0.11 * tilt
			)
		&"guard":
			if clip == &"melee/Shield_Hit":
				return Vector3(-0.1, 0.04, 0) * pulse(phase, 0.0, 0.17, 0.24, 0.75)
			if clip == &"melee/Slash_Diagonal":
				return Vector3(0.064, -0.064, 0) * pulse(phase, 0.0, 0.25, 0.32, 0.82)
			var t := fposmod(seconds, 7.4)
			var scan := pulse(t, 0.3, 0.9, 1.7, 2.5) - pulse(t, 2.8, 3.4, 4.3, 5.1)
			turn = Vector3(-0.027 * absf(scan), 0.24 * scan, 0)
		&"village":
			var t := fposmod(seconds, 5.0)
			var agree := pulse(t, 1.2, 1.44, 1.5, 1.78) + 0.53 * pulse(t, 1.8, 1.99, 2.0, 2.3)
			turn = Vector3(0.115 * agree, 0, -0.052 * pulse(t, 0.4, 0.9, 1.5, 2.6))
		&"road":
			var t := fposmod(seconds, 6.3)
			turn = Vector3(0.105, 0.095, 0) * pulse(t, 0.65, 1.12, 1.6, 2.28)
		&"carter":
			var t := fposmod(seconds, 5.1)
			turn = Vector3(0.13, -0.26, -0.06) * pulse(t, 0.32, 1.1, 2.1, 2.94)
		&"anchor":
			var t := fposmod(seconds, 7.5)
			var horizon := pulse(t, 1.2, 2.05, 3.3, 4.2)
			turn = Vector3(-0.105 * horizon, 0.2 * pulse(t, 1.55, 2.44, 3.2, 4.7), 0)
		&"glass":
			var t := fposmod(seconds, 5.8)
			var study := pulse(t, 0.35, 0.9, 1.8, 2.56)
			var tilt := pulse(t, 0.75, 1.2, 1.6, 2.2)
			turn = Vector3(0.14 * study, -0.085 * study, 0.095 * tilt)
		&"market":
			var t := fposmod(seconds, 5.3)
			var browse := pulse(t, 0.25, 0.73, 1.2, 1.8) - 0.65 * pulse(t, 2.0, 2.4, 3.0, 3.7)
			turn = Vector3(0.08 * absf(browse), 0.21 * browse, 0)
		&"worker":
			if clip != &"ual1/Idle":
				return Vector3(0.12, 0, 0) * pulse(phase, 0.14, 0.48, 0.7, 1.0)
			turn = Vector3(-0.06, 0.09, 0) * pulse(phase, 0.0, 0.27, 0.46, 0.86)
		&"holdfast":
			var t := fposmod(seconds, 6.7)
			var check := pulse(t, 0.7, 1.03, 1.85, 2.6)
			turn = Vector3(-0.035, -0.23, 0.043) * check
		&"spire":
			var t := fposmod(seconds, 8.2)
			turn = Vector3(-0.19, 0.13, 0.06) * pulse(t, 1.1, 2.1, 3.5, 4.7)
		&"field":
			if clip == &"ual2/TreeChopping":
				return Vector3(0.12, 0.04, 0) * pulse(phase, 0.2, 0.48, 0.6, 0.94)
			var t := fposmod(seconds, 6.2)
			turn = Vector3(0.13, -0.11, 0) * pulse(t, 1.2, 1.86, 2.5, 3.4)
		&"hop":
			if clip == &"combat/Saci_Hop":
				var push := pulse(phase, 0.0, 0.19, 0.21, 0.48)
				var land := pulse(phase, 0.59, 0.83, 0.85, 1.0)
				return Vector3(-0.105 * push + 0.12 * land, 0, -0.058 * push)
			turn = Vector3(0, 0.18, 0.12) * pulse(fposmod(seconds, 3.6), 0.2, 0.6, 1.1, 1.68)
		&"couple":
			var embraces := clip == &"combat/Couple_Embrace"
			var side := 1.0 if embraces else -1.0
			var t := fposmod(seconds + (0.0 if embraces else 4.0), 8.0)
			var listen := pulse(t, 0.3, 0.98, 2.54, 3.6)
			var answer := pulse(t, 2.3, 2.61, 2.68, 3.12)
			turn = Vector3(0.065 * answer, side * 0.105 * listen, -side * 0.033 * listen)
	return turn
