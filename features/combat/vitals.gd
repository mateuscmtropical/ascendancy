class_name Vitals
extends Node
## Vida, mana e estamina de quem luta (jogador e bichos): quanto tem, quanto cabe, quanto volta
## sozinho por segundo e depois de quanto tempo sem gastar. Estamina zerada cansa: nada que custe
## estamina sai até ela voltar a TIRED_RECOVERY. Ninguém mais guarda uma cópia destes números: o
## HUD e a barra do bicho leem daqui.

signal changed
signal died

enum Pool { HEALTH, MANA, STAMINA }

## Energia que chega ao corpo vira dano igual até aqui; acima, só ABOVE_SHARE do que passa. A
## energia das magias racha montanha: no corpo de um bicho, seria morte certa sempre.
const FULL_DAMAGE_ENERGY: float = 100.0
const ABOVE_SHARE: float = 0.1
const TIRED_RECOVERY: float = 25.0

@export var max_by_pool: Dictionary[Pool, float] = {
	Pool.HEALTH: 100.0,
	Pool.MANA: 0.0,
	Pool.STAMINA: 0.0,
}
## Quanto volta por segundo.
@export var regen_by_pool: Dictionary[Pool, float] = {
	Pool.HEALTH: 0.0,
	Pool.MANA: 0.0,
	Pool.STAMINA: 0.0,
}
## Segundos sem gastar (ou sem apanhar, na vida) antes de começar a voltar.
@export var regen_delay_by_pool: Dictionary[Pool, float] = {
	Pool.HEALTH: 0.0,
	Pool.MANA: 0.0,
	Pool.STAMINA: 0.0,
}

var _value_by_pool: Dictionary[Pool, float] = {}
var _rest_seconds_by_pool: Dictionary[Pool, float] = {}
var _is_tired: bool = false


func _ready() -> void:
	refill()


func _process(delta: float) -> void:
	var was_changed: bool = false

	if is_dead():
		return

	for pool in max_by_pool:
		was_changed = _regenerate(pool, delta) or was_changed

	if _is_tired and value(Pool.STAMINA) >= TIRED_RECOVERY:
		_is_tired = false

	if was_changed:
		changed.emit()


static func damage_from_energy(energy: float) -> float:
	var above: float = maxf(energy - FULL_DAMAGE_ENERGY, 0.0)

	return minf(energy, FULL_DAMAGE_ENERGY) + above * ABOVE_SHARE


func value(pool: Pool) -> float:
	return _value_by_pool.get(pool, 0.0)


func maximum(pool: Pool) -> float:
	return max_by_pool.get(pool, 0.0)


func share(pool: Pool) -> float:
	var top: float = maximum(pool)

	return value(pool) / top if top > 0.0 else 0.0


func is_dead() -> bool:
	return value(Pool.HEALTH) <= 0.0


## Cansado: a estamina zerou e ainda não voltou a TIRED_RECOVERY.
func is_tired() -> bool:
	return _is_tired


## Gasta se tiver: mana precisa do valor inteiro; estamina só precisa não estar cansado (o golpe
## que zera a barra ainda sai, e aí cansa).
func spend(pool: Pool, amount: float) -> bool:
	var can_pay: bool = not _is_tired if pool == Pool.STAMINA else value(pool) >= amount

	if is_dead() or not can_pay:
		return false

	_set_value(pool, value(pool) - amount)

	if pool == Pool.STAMINA and value(pool) <= 0.0:
		_is_tired = true

	return true


func take_damage(amount: float) -> void:
	if is_dead() or amount <= 0.0:
		return

	_set_value(Pool.HEALTH, value(Pool.HEALTH) - amount)

	if is_dead():
		died.emit()


func refill() -> void:
	for pool in max_by_pool:
		_value_by_pool[pool] = max_by_pool[pool]
		_rest_seconds_by_pool[pool] = 0.0

	_is_tired = false
	changed.emit()


## Devolve amount à barra (comida, poção), até o máximo. Morto não se cura assim.
func restore(pool: Pool, amount: float) -> void:
	if is_dead() or amount <= 0.0:
		return

	_set_value(pool, value(pool) + amount)


## Sobe os máximos (nível novo) mantendo a parte cheia de cada barra. O máximo novo é sempre um
## número inteiro (200 × 1,1 dava 220,00000000000003 e o HUD, que arredonda a vida para cima,
## mostrava 221/220) e a vida nunca passa dele.
func scale_maximums(factor: float) -> void:
	for pool in max_by_pool:
		var kept_share: float = share(pool)

		max_by_pool[pool] = roundf(max_by_pool[pool] * factor)
		_value_by_pool[pool] = clampf(max_by_pool[pool] * kept_share, 0.0, max_by_pool[pool])

	changed.emit()


func _set_value(pool: Pool, amount: float) -> void:
	_value_by_pool[pool] = clampf(amount, 0.0, maximum(pool))
	_rest_seconds_by_pool[pool] = 0.0
	changed.emit()


func _regenerate(pool: Pool, delta: float) -> bool:
	var rest_seconds: float = _rest_seconds_by_pool.get(pool, 0.0) + delta
	var is_full: bool = value(pool) >= maximum(pool)

	_rest_seconds_by_pool[pool] = rest_seconds

	if is_full or rest_seconds < regen_delay_by_pool.get(pool, 0.0):
		return false

	_value_by_pool[pool] = minf(value(pool) + regen_by_pool.get(pool, 0.0) * delta, maximum(pool))

	return true
