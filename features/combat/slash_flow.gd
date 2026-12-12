class_name SlashFlow
extends RefCounted
## Valores de fluidez do corte de espada (docs/research/espada_fluida.md): um botão por número,
## todos a ajustar jogando. As contas por golpe ficam no UnarmedFighter; aqui só o que não
## depende de qual golpe é.

## O avanço do corte parado começa nesta parte do tempo até o acerto e acaba tanto depois dele.
const LUNGE_START_SHARE: float = 0.1
const LUNGE_AFTER_STRIKE_SECONDS: float = 0.04
## O corte seguinte entra este tanto antes do fim da continuação e já com este tanto do clipe
## andado (pula o começo do armar quando vem encadeado).
const CHAIN_EARLY_SECONDS: float = 0.1
const CHAIN_ENTRY_SECONDS: float = 0.05
## Os cortes tocam um pouco mais rápido: menos tempo parado armando o golpe.
const SLASH_SPEED: float = 1.12


## Velocidade (m/s) do avanço de `meters` no instante `move_seconds` do clipe de um golpe que
## acerta em `strike_seconds`, tocado a `clip_speed`. Perfil em sino (1 - cos): soma exatamente
## `meters` e é zero fora da janela.
static func lunge_speed(
	meters: float, strike_seconds: float, move_seconds: float, clip_speed: float
) -> float:
	var start: float = strike_seconds * LUNGE_START_SHARE
	var window: float = strike_seconds + LUNGE_AFTER_STRIKE_SECONDS - start
	var share: float = (move_seconds - start) / window

	if share < 0.0 or share > 1.0:
		return 0.0

	return meters * clip_speed / window * (1.0 - cos(TAU * share))
