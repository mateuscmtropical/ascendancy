class_name WildsFloraRule
extends RefCounted
## Como uma espécie de planta (ou pedra) se espalha pelo mundo gerado: quantas por hectare em cada
## bioma, em que clima, de que tamanho, e a fruta que carrega.

## Plantas por hectare no campo (x), na floresta (y) e no planalto de pedra (z).
var density: Vector3 = Vector3.ZERO
## Faixa de temperatura (-1 frio a 1 quente) em que a espécie nasce.
var temperature: Vector2 = Vector2(-1.0, 1.0)
var scale: Vector2 = Vector2.ONE
## Chão mais inclinado que isto (y da normal) não segura a planta.
var min_flatness: float = 0.75
## Raio do tronco em que o jogador esbarra, na escala 1; 0 = atravessa.
var trunk_radius: float = 0.0
## Quanto a base afunda no chão, na escala 1 (esconde o pé em ladeira).
var sink: float = 0.05
## Companheiras que nascem em volta (pináculos em grupo): até quantas e a que distância.
var cluster_size: int = 0
var cluster_reach: float = 0.0
## WildsFlora.Fruit pendurada, ou -1; quantas por planta; centro e raios da copa na escala 1.
var fruit: int = -1
var fruit_count: int = 0
var canopy_center: Vector3 = Vector3.ZERO
var canopy_radius: Vector3 = Vector3.ONE


func _init(per_hectare: Vector3, scale_range: Vector2 = Vector2.ONE) -> void:
	density = per_hectare
	scale = scale_range


func in_climate(coldest: float, warmest: float) -> WildsFloraRule:
	temperature = Vector2(coldest, warmest)

	return self


func with_trunk(radius: float) -> WildsFloraRule:
	trunk_radius = radius

	return self


func on_slopes(flatness: float, sunk: float) -> WildsFloraRule:
	min_flatness = flatness
	sink = sunk

	return self


func in_clusters(size: int, reach: float) -> WildsFloraRule:
	cluster_size = size
	cluster_reach = reach

	return self


func bearing(fruit_kind: int, count: int, center: Vector3, radius: Vector3) -> WildsFloraRule:
	fruit = fruit_kind
	fruit_count = count
	canopy_center = center
	canopy_radius = radius

	return self


## Plantas por hectare num ponto que é forest_share floresta e highland_share planalto.
func density_at(forest_share: float, highland_share: float) -> float:
	return lerpf(lerpf(density.x, density.y, forest_share), density.z, highland_share)


func peak_density() -> float:
	return maxf(density.x, maxf(density.y, density.z))
