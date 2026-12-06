class_name InputHints
## Nome da tecla ligada a uma ação, para os avisos na tela ("F: montar na mula"): o aviso segue o
## mapa de teclas (e a troca nas opções) em vez de uma letra escrita no texto.


## Primeira tecla da ação, como o teclado do jogador a chama; "?" se a ação não tem tecla.
static func key_of(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		var key: InputEventKey = event as InputEventKey

		if key == null:
			continue

		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode

		return OS.get_keycode_string(code)

	return "?"


## Aviso no formato "<tecla>: <o que faz>".
static func prompt(action: StringName, what: String) -> String:
	return "%s: %s" % [key_of(action), what]
