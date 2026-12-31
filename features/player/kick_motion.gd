extends RefCounted
## Chutes construídos da guarda. Alvos em metros, relativos à raiz do esqueleto.
## +Z aponta para o oponente. A perna de apoio tem uma trajetória independente.

# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name

var hip: Vector3
var ankle: Vector3
var support: Vector3
var step: Vector3
var toes: Vector3
var yaw := 0.0
var pivot := 0.0
var lean := 0.0
var twist := 0.0
var opening := 0.0
var lift := 0.0
var extension := 0.0
var air := 0.0
var wind := 0.0


func _init(move: int, t: float, hit: float) -> void:
	var dt := t - hit
	match move:
		Move.FRONT_KICK:
			_push(dt)
		Move.ROUNDHOUSE_KICK:
			_whip(dt)
		Move.SIDE_KICK:
			_heel(dt)
		Move.FLYING_FRONT_KICK:
			_switch(dt)
		Move.FLYING_ROUNDHOUSE_KICK:
			_wheel(dt)
		Move.FLYING_SIDE_KICK:
			_scissors(dt)


## O pé direito recolhe sob o joelho, ainda alto, na ligação frontal → circular.
func _fold() -> void:
	hip = Vector3(0.12, 0.82, 0.14)
	ankle = Vector3(-0.07, 0.625, 0.47)
	toes = Vector3(-0.15, -0.7, 0.7)
	yaw = 12
	pivot = 22
	lean = 16
	twist = -10


func _link(move: Move) -> float:
	return MoveTimes.CHAIN_SECONDS_BY_MOVE[move] - MoveTimes.STRIKE_SECONDS_BY_MOVE[move]


func _push(dt: float) -> void:
	_fold()
	var link := _link(Move.FRONT_KICK)
	lift = smoothstep(-0.31, -0.10, dt) * (1.0 - smoothstep(link, 0.45, dt))
	opening = smoothstep(-0.20, -0.015, dt) * (1.0 - smoothstep(0.085, link, dt))
	extension = smoothstep(-0.085, 0.0, dt) * (1.0 - smoothstep(0.095, link, dt))
	hip = hip.lerp(Vector3(0.08, 0.86, 0.32), opening)
	ankle = ankle.lerp(Vector3(-0.035, 1.54, 0.93), extension)
	ankle.y += 0.11 * sin(extension * PI)
	toes = toes.lerp(Vector3(0.0, 0.9, 0.44), extension)
	lean += 29 * opening
	pivot += 13 * opening
	yaw += 6 * opening


func _whip(dt: float) -> void:
	_fold()
	# Ao abrir a próxima janela o pé direito já sustenta o lateral.
	var link := _link(Move.ROUNDHOUSE_KICK)
	lift = 1.0 - smoothstep(0.104, link, dt)
	step = _step(1.0 - smoothstep(link + 0.08, link + 0.26, dt))
	wind = smoothstep(-0.35, -0.12, dt)
	var sweep := smoothstep(-0.125, 0.125, dt)
	opening = smoothstep(-0.18, 0.045, dt) * (1.0 - smoothstep(0.09, link, dt))
	extension = smoothstep(-0.12, 0.0, dt) * (1.0 - smoothstep(0.045, 0.18, dt))
	hip = hip.lerp(Vector3(0.09, 0.84, 0.345), opening)
	ankle = ankle.lerp(Vector3(-0.56, 0.87, 0.39), wind)
	ankle += Vector3(
		1.02 * sweep - 0.53 * smoothstep(0.095, 0.225, dt), 0.67 * extension, 0.61 * extension
	)
	toes = toes.lerp(Vector3(0.53, 0.16, 0.83), wind)
	yaw += 78 * opening
	pivot += 102 * wind
	lean += 32 * opening
	twist += 45 * opening


func _step(weight: float) -> Vector3:
	return Vector3(0.0, 0.055 * sin(PI * weight), 0.37 * weight)


func _heel(dt: float) -> void:
	# Cruza o joelho à frente do peito e abre o calcanhar em linha reta.
	# O pé direito acaba de tocar o solo. Transferir o peso sem esperar na guarda.
	lift = (
		smoothstep(-MoveTimes.STRIKE_SECONDS_BY_MOVE[Move.SIDE_KICK], -0.115, dt)
		* (1.0 - smoothstep(0.19, 0.5, dt))
	)
	opening = smoothstep(-0.21, -0.01, dt) * (1.0 - smoothstep(0.095, 0.27, dt))
	extension = smoothstep(-0.11, 0.0, dt) * (1.0 - smoothstep(0.08, 0.19, dt))
	support = _step(1.0 - smoothstep(0.49, 0.64, dt))
	hip = Vector3(-0.10, 0.77, 0.08).lerp(Vector3(-0.04, 0.82, 0.32), opening)
	ankle = Vector3(0.015, 0.71, 0.495).lerp(Vector3(0.045, 1.51, 1.01), extension)
	toes = Vector3(0.83, -0.12, 0.25)
	pivot = -78
	yaw = -54 - 46 * opening
	lean = 19 + 38 * opening
	twist = -25 - 44 * opening


func _switch(dt: float) -> void:
	# A perna da frente sobe primeiro e dobra para baixo durante a troca.
	air = smoothstep(-0.32, -0.055, dt) * (1.0 - smoothstep(0.0, 0.205, dt))
	lift = smoothstep(-0.235, -0.085, dt) * (1.0 - smoothstep(0.135, 0.31, dt))
	opening = smoothstep(-0.155, 0.0, dt) * (1.0 - smoothstep(0.06, 0.215, dt))
	extension = smoothstep(-0.085, 0.0, dt) * (1.0 - smoothstep(0.08, 0.17, dt))
	support = Vector3(0.0, 0.65, 0.315).lerp(Vector3(0.0, 0.41, -0.29), opening) * air
	hip = Vector3(0.03, 0.81, 0.18).lerp(Vector3(0.02, 0.85, 0.255), opening)
	ankle = Vector3(-0.10, 0.825, 0.41).lerp(Vector3(-0.04, 1.78, 0.99), extension)
	toes = Vector3(0.05, 0.72, 0.65)
	lean = 18 + 25 * opening
	yaw = 8 + 27 * opening
	twist = -28 * opening


func _wheel(dt: float) -> void:
	# Recolhe os dois joelhos, abre o arco no alto e ultrapassa a linha do alvo.
	air = smoothstep(-0.31, -0.05, dt) * (1.0 - smoothstep(0.065, 0.29, dt))
	lift = smoothstep(-0.34, -0.13, dt) * (1.0 - smoothstep(0.18, 0.42, dt))
	opening = smoothstep(-0.23, 0.06, dt) * (1.0 - smoothstep(0.11, 0.38, dt))
	extension = smoothstep(-0.115, 0.0, dt) * (1.0 - smoothstep(0.035, 0.17, dt))
	wind = smoothstep(-0.34, -0.13, dt)
	var turn := smoothstep(-0.11, 0.11, dt)
	ankle = Vector3(
		-0.67 + 1.26 * turn - 0.6 * smoothstep(0.11, 0.265, dt),
		0.83 + 0.92 * extension,
		0.18 + 0.80 * extension + 0.30 * smoothstep(0.085, 0.22, dt)
	)
	support = Vector3(-0.015, 0.74, -0.28) * air
	hip = Vector3(0.0, 0.85, 0.20)
	toes = Vector3(0.74, 0.12, 0.65)
	yaw = -64 + 176 * opening
	lean = 12 + 34 * opening
	twist = -75 + 158 * opening


func _scissors(dt: float) -> void:
	# Uma perna se estende para trás enquanto a outra cruza a guarda no alto.
	air = smoothstep(-0.295, -0.055, dt) * (1.0 - smoothstep(0.045, 0.31, dt))
	lift = smoothstep(-0.35, -0.14, dt) * (1.0 - smoothstep(0.17, 0.45, dt))
	opening = smoothstep(-0.215, -0.005, dt) * (1.0 - smoothstep(0.05, 0.265, dt))
	extension = smoothstep(-0.12, 0.0, dt) * (1.0 - smoothstep(0.065, 0.19, dt))
	support = Vector3(-0.02, 0.56 + 0.38 * opening, -0.21 * opening) * air
	hip = Vector3(-0.04, 0.79, 0.135).lerp(Vector3(0.0, 0.88, 0.24), opening)
	ankle = Vector3(0.24, 0.85, 0.45).lerp(Vector3(0.05, 1.78, 1.02), extension)
	toes = Vector3(0.82, 0.15, 0.38)
	yaw = -18 - 80 * opening
	lean = 22 + 42 * opening
	twist = -80 * opening
