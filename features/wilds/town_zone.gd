class_name TownZone
extends RefCounted
## Uma cidade do andar (cada andar tem várias): a área dentro dos muros, no chão (x, z), e se ela é
## segura. Segura (o padrão) = lá dentro ninguém luta nem morre: as armas se guardam, a roda de
## magias não abre e os bichos desistem (PlayerCombat). As poucas cidades sem lei põem false.

var area: Rect2
var is_safe: bool


func _init(town_area: Rect2, is_town_safe: bool = true) -> void:
	area = town_area
	is_safe = is_town_safe


## O ponto (x, z) está dentro de uma cidade segura desta lista?
static func is_in_safe_town(towns: Array[TownZone], point: Vector2) -> bool:
	return towns.any(
		func(town: TownZone) -> bool: return town.is_safe and town.area.has_point(point)
	)
