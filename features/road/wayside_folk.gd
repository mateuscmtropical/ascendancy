class_name WaysideFolk
extends WestfoldFolk
## A gente de um lugar da beira da estrada; quem acampa ou espera a chuva passar fica de noite.

var stays_at_night: bool = false
## O que diz o primeiro deles a quem pede (FarmWords); vazio, ninguém fala.
var says: Array = []


func _init(farm: Node3D, day_night: DayNightCycle, who: Node3D) -> void:
	super(farm, day_night, who)
	local_manner = &"road"


func _away_from(place: WildsPlace) -> float:
	if stays_at_night:
		return listener.global_position.distance_to(_farm.global_position)

	return super(place)


func _stand_as(crew: Node3D, index: int, person: Dictionary) -> void:
	super(crew, index, person)

	if index == 0 and not says.is_empty():
		var talk: PlaceTalk = PlaceTalk.new(FarmWords.PROMPT, says, FarmWords.REACH, FarmWords.HIGH)

		crew.get_child(-1).add_child(talk)
