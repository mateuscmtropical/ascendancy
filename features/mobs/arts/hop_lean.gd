class_name HopLean
extends Resource
## Para onde o corpo mole pende em cada pulo do golpe (ArtBody, squash): puxa para trás na
## armação, se atira para a frente no ar, endireita ao bater (achatado e pendido ele viraria um
## disco solto do chão) e balança até assentar. Um pulo pende para um lado, o seguinte para o outro.
## Só desenho: os acertos são do ArtBook.

@export_range(0.0, 45.0, 1.0, "suffix:deg") var back_degrees: float = 7.0
@export_range(0.0, 60.0, 1.0, "suffix:deg") var forward_degrees: float = 30.0
@export_range(0.0, 45.0, 1.0, "suffix:deg") var side_degrees: float = 12.0
## Quanto do pender do ar ainda resta quando ele bate no chão, e em que parte do pulo é o pico.
@export_range(0.0, 1.0, 0.05) var landing_share: float = 0.3
@export_range(0.1, 0.9, 0.05) var peak_share: float = 0.55
## Quanto antes do pulo ele começa a puxar, e em quanto tempo assenta depois.
@export_range(0.05, 0.6, 0.01, "suffix:s") var gather_seconds: float = 0.26
@export_range(0.05, 0.8, 0.01, "suffix:s") var settle_seconds: float = 0.36
## Idas e vindas até assentar.
@export_range(0.0, 3.0, 0.25) var swings: float = 1.25


## O giro (rad: x para a frente, z para o lado) neste instante dos pulos (sai do chão, cai). Cada
## trecho começa onde o anterior estava: emendado cedo, o pulo leva o balanço de antes.
func at(jumps: Array, clock: float) -> Vector2:
	var lean: Vector2 = Vector2.ZERO

	for index in jumps.size():
		var jump: Vector2 = jumps[index]
		var side: float = side_degrees * (1.0 if index % 2 == 0 else -1.0)
		var back: Vector2 = Vector2(-back_degrees, -side * 0.5)
		var ahead: Vector2 = Vector2(forward_degrees, side)

		if clock < jump.x:
			return _in_radians(lean.lerp(back, smoothstep(jump.x - gather_seconds, jump.x, clock)))

		if clock < jump.y:
			return _in_radians(_flying(back, ahead, inverse_lerp(jump.x, jump.y, clock)))

		lean = ahead * landing_share * _settling(clock - jump.y)

	return _in_radians(lean)


func _flying(back: Vector2, ahead: Vector2, share: float) -> Vector2:
	if share < peak_share:
		return back.lerp(ahead, smoothstep(0.0, peak_share, share))

	return ahead.lerp(ahead * landing_share, smoothstep(peak_share, 1.0, share))


func _settling(since: float) -> float:
	var share: float = clampf(since / settle_seconds, 0.0, 1.0)

	return pow(1.0 - share, 2.0) * cos(share * TAU * swings)


static func _in_radians(degrees: Vector2) -> Vector2:
	return Vector2(deg_to_rad(degrees.x), deg_to_rad(degrees.y))
