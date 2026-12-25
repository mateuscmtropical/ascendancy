class_name WaysideFolk
extends WestfoldFolk
## A gente de um lugar da beira da estrada; quem acampa ou espera a chuva passar fica de noite.

var stays_at_night: bool = false


func _away_from(place: WildsPlace) -> float:
	if stays_at_night:
		return listener.global_position.distance_to(_farm.global_position)

	return super(place)
