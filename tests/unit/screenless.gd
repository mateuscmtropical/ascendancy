class_name Screenless
extends RefCounted
## Sem tela (--headless) o motor desenha de mentira, e esse desenhista guarda o material já apagado
## de um nó criado e apagado no mesmo quadro: quando a thread de desenho passa na hora errada, ele
## reclama. Na placa de vídeo o erro não existe. Um teste que monta e desmonta uma masmorra inteira
## com a thread rodando falhava por isso uma vez em cada cinco.

const RENDERER: String = "servers/rendering/dummy/"
## A conta de dependências do motor, que falha em volta das queixas dele. A queixa pode sair só depois
## do fim do teste, então esta também vem sozinha. O arquivo serve à placa de vídeo também: só se
## perdoa sem tela.
const AFTERMATH: String = "servers/rendering/storage/utilities.h"


## No fim do teste, com o get_errors() dele: só os erros de desenhar sem tela são perdoados.
static func forgive(errors: Array) -> void:
	var is_screenless: bool = DisplayServer.get_name() == "headless"

	for error: GutTrackedError in errors:
		if _is_from(error, RENDERER) or (is_screenless and _is_from(error, AFTERMATH)):
			error.handled = true


static func _is_from(error: GutTrackedError, place: String) -> bool:
	return str(error.file).contains(place)
