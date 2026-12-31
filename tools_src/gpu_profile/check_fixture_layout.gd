extends SceneTree
## Guardião da cópia de teste. Não ajusta buses, volumes, cenas ou assets do jogo.


func _initialize() -> void:
	call_deferred(&"_check")


func _check() -> void:
	for bus in [&"Master", &"Ambient", &"Effects", &"Music"]:
		if AudioServer.get_bus_index(bus) < 0:
			push_error("Bus original ausente no pacote de ensaio: " + str(bus))
			quit(2)
			return

	var charge := load("res://art/audio/explosion_charge.wav") as AudioStream
	if charge == null or absf(charge.get_length() - 23.0) > 0.001:
		push_error("Fixture local de carga da explosão ausente ou com duração incompatível")
		quit(2)
		return

	var layout := load("res://default_bus_layout.tres") as AudioBusLayout
	if layout == null:
		push_error("Recurso de layout de áudio original ausente")
		quit(2)
		return

	print("ASC_FIXTURE_LAYOUT_OK buses=4 charge_seconds=%.3f" % charge.get_length())
	quit()
