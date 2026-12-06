class_name WaterPool
extends Node3D
## Água parada fora dos rios (bacia de chafariz, tanque, poço): um disco no nível deste nó, de
## raio `radius` em volta dele. Entra sozinho na lista que WaterWorld consulta, então respingo,
## anéis, o que boia, andar no raso e o choque de explosão valem aqui como no rio. Os anéis das
## batidas aparecem no material da superfície (`surface_material`, shader com water_hit_rings).

static var placed: Array[WaterPool] = []

@export var radius: float = 1.0
## Profundidade da bacia: um ponto mais fundo que isso abaixo da superfície está fora dela (no
## chafariz, embaixo da tigela de cima fica a bacia de baixo, não 3 m de água).
@export var depth: float = 1.0
@export var surface_material: ShaderMaterial


func _enter_tree() -> void:
	placed.append(self)


func _exit_tree() -> void:
	placed.erase(self)


## Nível da água sobre o ponto, ou WildsRivers.NO_WATER fora do disco.
func level_at(point: Vector3) -> float:
	var center: Vector3 = global_position
	var reach: float = radius * global_basis.get_scale().x
	var gap: float = Vector2(point.x - center.x, point.z - center.z).length()
	var is_below_bottom: bool = point.y < center.y - depth * global_basis.get_scale().y

	if gap >= reach or is_below_bottom:
		return WildsRivers.NO_WATER

	return center.y


## O nível mais alto das águas paradas sobre o ponto (WildsRivers.NO_WATER sem nenhuma).
static func level_of_pools(point: Vector3) -> float:
	var level: float = WildsRivers.NO_WATER

	for pool in placed:
		level = maxf(level, pool.level_at(point))

	return level


## A água parada mais perto de point: o centro dela, ou Vector3(NAN, ...) sem nenhuma.
static func nearest_center(point: Vector3) -> Vector3:
	var nearest: Vector3 = Vector3(NAN, NAN, NAN)
	var nearest_gap: float = INF

	for pool in placed:
		var gap: float = pool.global_position.distance_to(point)

		if gap < nearest_gap:
			nearest_gap = gap
			nearest = pool.global_position

	return nearest
