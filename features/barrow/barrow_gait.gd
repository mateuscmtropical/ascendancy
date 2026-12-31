class_name BarrowGait
extends RefCounted
## O passo da Old Barrow, função pura da distância andada: cada pata pousa em pontos fixos da
## estrada e fica plantada enquanto o corpo passa por cima (não escorrega nunca), depois sai do
## chão e vai para o próximo ponto. Passo de elefante: uma pata de cada vez, trás e frente do mesmo
## lado em seguida. Medidas do corpo: tools_src/build_old_barrow.py.

enum Leg { LEFT_HIND, LEFT_FRONT, RIGHT_HIND, RIGHT_FRONT }

## O passo que se quer; o de verdade cabe um número inteiro de vezes no laço (stride_for).
const STRIDE: float = 14.0
## Parte do passo em que a pata está no chão.
const DUTY: float = 0.7
const LIFT: float = 2.2
const UPPER: float = 4.6
const LOWER: float = 3.8
const ANKLE_HEIGHT: float = 0.9
## O ombro escorrega por baixo do casco até tanto, para a pata alcançar sem esticar.
const HIP_SLIDE: float = 1.8
const REACH: float = UPPER + LOWER - 0.06
## +x é a esquerda de quem olha para onde ela anda.
const HIPS: Dictionary[Leg, Vector3] = {
	Leg.LEFT_HIND: Vector3(6.2, 8.8, -9.0),
	Leg.LEFT_FRONT: Vector3(6.2, 8.8, 9.0),
	Leg.RIGHT_HIND: Vector3(-6.2, 8.8, -9.0),
	Leg.RIGHT_FRONT: Vector3(-6.2, 8.8, 9.0),
}
const PHASES: Dictionary[Leg, float] = {
	Leg.LEFT_HIND: 0.0,
	Leg.LEFT_FRONT: 0.25,
	Leg.RIGHT_HIND: 0.5,
	Leg.RIGHT_FRONT: 0.75,
}
## Para onde dobra: o cotovelo da frente para trás, o joelho de trás para a frente.
const BENDS: Dictionary[Leg, float] = {
	Leg.LEFT_HIND: 1.0,
	Leg.LEFT_FRONT: -1.0,
	Leg.RIGHT_HIND: 1.0,
	Leg.RIGHT_FRONT: -1.0,
}


static func stride_for(lap_length: float) -> float:
	return lap_length / roundf(lap_length / STRIDE)


## x = quantos passos a pata já deu, y = quanto do voo até o próximo pouso (0 plantada).
static func step_at(leg: Leg, travelled: float, stride: float) -> Vector2:
	var steps: float = travelled / stride + PHASES[leg]
	var share: float = steps - floorf(steps)

	return Vector2(floorf(steps), maxf(share - DUTY, 0.0) / (1.0 - DUTY))


## Em que distância da estrada a pata pousa no passo step (o meio do apoio passa debaixo do ombro).
static func plant_at(leg: Leg, step: float, stride: float) -> float:
	return (step + DUTY * 0.5 - PHASES[leg]) * stride + HIPS[leg].z


## O ombro puxado para o lado da pata quando ela está longe demais.
static func slid_hip(hip: Vector3, ankle: Vector3) -> Vector3:
	var flat: Vector3 = Vector3(ankle.x - hip.x, 0.0, ankle.z - hip.z)
	var drop: float = hip.y - ankle.y
	var allowed: float = sqrt(maxf(REACH * REACH - drop * drop, 0.0))

	return hip + flat.normalized() * clampf(flat.length() - allowed, 0.0, HIP_SLIDE)


## Onde fica o joelho entre o ombro e o tornozelo, dobrando para bend.
static func knee_of(hip: Vector3, ankle: Vector3, bend: Vector3) -> Vector3:
	var along: Vector3 = ankle - hip
	var span: float = clampf(along.length(), UPPER - LOWER + 0.1, REACH)
	var way: Vector3 = along.normalized()
	var share: float = (UPPER * UPPER - LOWER * LOWER + span * span) / (2.0 * span)
	var side: Vector3 = (bend - way * bend.dot(way)).normalized()

	return hip + way * share + side * sqrt(maxf(UPPER * UPPER - share * share, 0.0))


## Osso com o eixo y de bottom para top e a frente virada para ahead.
static func bone(top: Vector3, bottom: Vector3, ahead: Vector3) -> Transform3D:
	var up: Vector3 = (top - bottom).normalized()
	var aside: Vector3 = up.cross(ahead).normalized()

	return Transform3D(Basis(aside, up, aside.cross(up)), top)


## Colosso, 40–42,5 s. Descola do solo, passa alta e desce mais rápido.
## A ponta fica atrás no começo e volta a nivelar antes de receber o peso.
static func swing(phase: float) -> Vector2:
	var up := smoothstep(0.0, 0.54, phase)
	var down := smoothstep(0.6, 1.0, phase)
	var tip := smoothstep(0.0, 0.36, phase) * (1.0 - smoothstep(0.36, 0.87, phase))
	return Vector2(LIFT * up * (1.0 - down), 0.43 * tip)
