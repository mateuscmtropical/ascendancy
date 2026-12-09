class_name VoiceBudget
extends RefCounted
## Fila curta das vozes repetidas do mundo (o dono ouvia sons sobrepostos: o bando inteiro gritava
## no mesmo instante e a manada mugia junta). Cada canal (o aviso de golpe dos bichos, o acerto,
## o chamado dos bichos de pasto) só começa um som depois de gap segundos do último do mesmo canal;
## quem chega antes fica calado (o bicho ainda age, só não grita junto).

static var _last_msec_by_channel: Dictionary[StringName, int] = {}


## Pode começar um som no canal agora? Se pode, marca o começo.
static func claim(channel: StringName, gap_seconds: float) -> bool:
	var now: int = Time.get_ticks_msec()
	var last: int = _last_msec_by_channel.get(channel, -1000000)

	if now - last < int(gap_seconds * 1000.0):
		return false

	_last_msec_by_channel[channel] = now

	return true


static func clear() -> void:
	_last_msec_by_channel.clear()
