class_name GrassPusher
extends Node3D
## Abre o capim em volta de quem anda: a cada quadro grava no global de shader `grass_pusher` a
## posição dos pés (xyz) e o raio (w); o grass_blades.gdshader deita para fora e abaixa as lâminas
## dentro do raio, e só quando os pés estão perto do chão (pular ou voar por cima não abre nada).
## Montado na Mula o raio é o do corpo dela. Um só por cena: o do jogador.

const GLOBAL_NAME: StringName = &"grass_pusher"
const WALKING_RADIUS: float = 0.9
const RIDING_RADIUS: float = 1.6

## Quem anda: o raio cresce enquanto ele estiver montado (is_riding).
@export var player: PlayerController

var _last_sent: Vector4 = Vector4(INF, INF, INF, -1.0)


func _process(_delta: float) -> void:
	var is_riding: bool = player != null and player.is_riding()
	var value: Vector4 = pusher_value(global_position, is_riding)

	if _last_sent.w >= 0.0 and value.is_equal_approx(_last_sent):
		return

	_last_sent = value
	RenderingServer.global_shader_parameter_set(GLOBAL_NAME, value)


## Valor do global para pés em feet: xyz = pés, w = raio.
static func pusher_value(feet: Vector3, is_riding: bool) -> Vector4:
	var radius: float = RIDING_RADIUS if is_riding else WALKING_RADIUS

	return Vector4(feet.x, feet.y, feet.z, radius)
