class_name Trailer4Shots
extends RefCounted
## Tomadas do trailer "Ascend" (plano em docs/trailer4_plano.md). Cada tomada é curta, jogada de
## verdade pelas entradas do jogo (HeroPilot) e filmada atrás dela; a interface fica escondida.
## O dia passa uma vez só: "time" cresce do nascer (0,02) à noite (0,78) e volta ao nascer (0,95).
## Campos: "name", "place" (x, z do mundo), "facing_deg" (0 = +z, 90 = +x), "time" (0 nascer, 0,25
## meio-dia, 0,5 pôr do sol, 0,75 meia-noite), "seconds" (ação depois de assentar), "armed",
## "rig" (move do CineRig, sempre atrás dela) e "events" ([segundo, tipo, argumentos...]):
## ahead (metros à frente, postura walk|trot|run), go (pontos x,z do mundo, postura), tap,
## hold (ação, segundos), spawn (espécie, quantos, metros à frente, espalhamento), hunt (liga ou
## desliga a caça ao bicho mais perto), cast (fatia 0 explosão, 1 corte, 2 bola de fogo; segundos
## de carga; ponto mirado opcional no espaço dela: x direita, y cima, z frente).

const KINDS: PackedStringArray = ["ahead", "go", "tap", "hold", "spawn", "hunt", "cast"]


static func all() -> Array[Dictionary]:
	var shots: Array[Dictionary] = []

	shots.append_array(Trailer4ShotsA.SHOTS)
	shots.append_array(Trailer4ShotsB.SHOTS)

	return shots
