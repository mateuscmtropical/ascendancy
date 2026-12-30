class_name BarrowRoom
extends RefCounted
## O espaço embaixo da Old Barrow: quando ela deita, quem está debaixo da barriga vai sendo
## empurrado para o lado mais perto enquanto ainda cabe em pé, e a pata que voa empurra de lado
## quem estiver no caminho. Ninguém se machuca nem fica preso. Medidas do modelo (barriga a 4 m do
## chão, casco com 12,9 m de meia largura); velocidade e folgas são números do Claude.

## Meia largura e meio comprimento do que encosta no chão com ela deitada, já com o corpo do herói.
const UNDER: Vector2 = Vector2(13.4, 18.8)
const BELLY_Y: float = 4.0
## Altura livre de que o herói precisa.
const HEADROOM: float = 2.1
const PUSH_SPEED: float = 4.5
## Do meio da pata ao meio do herói.
const FOOT_CLEAR: float = 2.1
const FOOT_TALL: float = 4.0


## Empurra o herói para fora de baixo do tronco (hull) que está descendo (sit acima de 0).
static func leave_belly(hero: CharacterBody3D, hull: Transform3D, sit: float, delta: float) -> void:
	var spot: Vector3 = hull.affine_inverse() * hero.global_position
	var ahead: float = spot.z / UNDER.y
	var edge: float = UNDER.x * sqrt(maxf(1.0 - ahead * ahead, 0.0))
	var left: float = edge - absf(spot.x)
	var side: Vector3 = hull.basis.x * (1.0 if spot.x >= 0.0 else -1.0)

	if sit <= 0.0 or left <= 0.0 or spot.y > BELLY_Y + 1.0:
		return

	if BELLY_Y - BarrowBody.SIT_DROP * sit > HEADROOM:
		_slide(hero, side * minf(PUSH_SPEED * delta, left))
	else:
		hero.global_position += side * left


## A pata com a sola em sole, andando para ahead: quem está no caminho sai para o lado.
static func leave_foot(hero: CharacterBody3D, sole: Vector3, ahead: Vector3) -> void:
	var away: Vector3 = hero.global_position - sole
	var side: Vector3 = Vector3(ahead.z, 0.0, -ahead.x).normalized()
	var across: float = away.dot(side)
	var along: float = Vector2(away.x, away.z).length_squared() - across * across
	var wanted: float = sqrt(maxf(FOOT_CLEAR * FOOT_CLEAR - along, 0.0))

	if absf(across) < wanted and away.y > -FOOT_TALL and away.y < FOOT_TALL:
		_slide(hero, side * (wanted - absf(across)) * (1.0 if across >= 0.0 else -1.0))


## Anda motion sem atravessar parede; o que sobra escorrega por ela.
static func _slide(hero: CharacterBody3D, motion: Vector3) -> void:
	var hit: KinematicCollision3D = hero.move_and_collide(motion)

	if hit != null:
		hero.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
