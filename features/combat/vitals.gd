class_name Vitals
extends Node
## Vida, mana e estamina de quem luta (jogador e bichos): quanto tem, quanto cabe, quanto volta
## sozinho por segundo e depois de quanto tempo sem gastar. Estamina zerada cansa: nada que custe
## estamina sai até ela voltar a TIRED_RECOVERY. Ninguém mais guarda uma cópia destes números: o
## HUD e a barra do bicho leem daqui. A roupa (PlayerOutfit) soma máximos à parte
## (bonus_by_pool, que o nível não multiplica), dá defesa e pode frear a volta das barras.

signal changed
signal died

enum Pool { HEALTH, MANA, STAMINA }

## Energia que chega ao corpo vira dano igual até aqui; acima, só ABOVE_SHARE do que passa. A
## energia das magias racha montanha: no corpo de um bicho, seria morte certa sempre.
const FULL_DAMAGE_ENERGY: float = 100.0
const ABOVE_SHARE: float = 0.1
const TIRED_RECOVERY: float = 25.0
## Defesa D deixa passar DEFENSE_SCALE / (DEFENSE_SCALE + D) do dano: 0 deixa tudo, 100 a metade.
## Nunca zera o dano, e cada ponto vale menos que o anterior (como a defesa do Diablo e do Souls).
const DEFENSE_SCALE: float = 100.0

@export var max_by_pool: Dictionary[Pool, float] = {
	Pool.HEALTH: 100.0,
	Pool.MANA: 0.0,
	Pool.STAMINA: 0.0,
}:
	set(value):
		max_by_pool = value
		_refresh_process()
## Quanto volta por segundo.
@export var regen_by_pool: Dictionary[Pool, float] = {
	Pool.HEALTH: 0.0,
	Pool.MANA: 0.0,
	Pool.STAMINA: 0.0,
}:
	set(value):
		regen_by_pool = value
		_refresh_process()
## Segundos sem gastar (ou sem apanhar, na vida) antes de começar a voltar.
@export var regen_delay_by_pool: Dictionary[Pool, float] = {
	Pool.HEALTH: 0.0,
	Pool.MANA: 0.0,
	Pool.STAMINA: 0.0,
}

## Somado ao máximo de cada barra (roupa); o nível sobe só max_by_pool.
var bonus_by_pool: Dictionary[Pool, float] = {}
## Quanto da volta por segundo vale (roupa pesada freia a estamina).
var regen_scale_by_pool: Dictionary[Pool, float] = {}:
	set(value):
		regen_scale_by_pool = value
		_refresh_process()
## Defesa de quem apanha (after_defense); 0 sem roupa.
var defense: float = 0.0
## Fora de combate a estamina não gasta nem cansa (PlayerCombat liga a cada passo; pedido do dono).
var stamina_is_free: bool = false
## Modo deus do painel de admin (o tgm do console de Skyrim e Fallout): não apanha e nada gasta.
var god_mode: bool = false

## O que uma arma conjurada bebe por segundo (ConjuredWeapon); enquanto bebe, a barra não volta.
var _drain_by_pool: Dictionary[Pool, float] = {}
var _value_by_pool: Dictionary[Pool, float] = {}
var _rest_seconds_by_pool: Dictionary[Pool, float] = {}
var _is_tired: bool = false


func _ready() -> void:
	refill()


func _process(delta: float) -> void:
	var was_changed: bool = false

	if is_dead():
		set_process(false)

		return

	for pool in max_by_pool:
		was_changed = _regenerate(pool, delta) or was_changed

	if _is_tired and value(Pool.STAMINA) >= TIRED_RECOVERY:
		_is_tired = false

	if was_changed:
		changed.emit()

	_refresh_process()


## room: quantas vezes FULL_DAMAGE_ENERGY o golpe ainda vale inteiro (Impact.damage_room).
static func damage_from_energy(energy: float, room: float = 1.0) -> float:
	var full: float = FULL_DAMAGE_ENERGY * room

	return minf(energy, full) + maxf(energy - full, 0.0) * ABOVE_SHARE


## O dano que passa pela defesa.
func after_defense(amount: float) -> float:
	return amount * passing_share(defense)


## Quanto do dano passa por uma defesa (1 sem defesa).
static func passing_share(defense_points: float) -> float:
	return DEFENSE_SCALE / (DEFENSE_SCALE + maxf(defense_points, 0.0))


## Troca o que a roupa soma ao máximo da barra; a barra não passa do máximo novo.
func set_bonus(pool: Pool, amount: float) -> void:
	bonus_by_pool[pool] = amount
	_value_by_pool[pool] = minf(value(pool), maximum(pool))
	_refresh_process()
	changed.emit()


## A barra passa a descer amount por segundo, e para de voltar sozinha; 0, volta ao normal.
func set_drain(pool: Pool, amount: float) -> void:
	_drain_by_pool[pool] = maxf(amount, 0.0)
	_refresh_process()


func value(pool: Pool) -> float:
	return _value_by_pool.get(pool, 0.0)


func maximum(pool: Pool) -> float:
	return max_by_pool.get(pool, 0.0) + bonus_by_pool.get(pool, 0.0)


func share(pool: Pool) -> float:
	var top: float = maximum(pool)

	return value(pool) / top if top > 0.0 else 0.0


func is_dead() -> bool:
	return value(Pool.HEALTH) <= 0.0


## Cansado: a estamina zerou e ainda não voltou a TIRED_RECOVERY.
func is_tired() -> bool:
	return _is_tired and not stamina_is_free


## Gasta se tiver: mana precisa do valor inteiro; estamina só precisa não estar cansado (o golpe
## que zera a barra ainda sai, e aí cansa).
func spend(pool: Pool, amount: float) -> bool:
	var can_pay: bool = not is_tired() if pool == Pool.STAMINA else value(pool) >= amount

	if is_dead() or not can_pay:
		return false

	if god_mode or (pool == Pool.STAMINA and stamina_is_free):
		return true

	_set_value(pool, value(pool) - amount)

	if pool == Pool.STAMINA and value(pool) <= 0.0:
		_is_tired = true
		_refresh_process()

	return true


func take_damage(amount: float) -> void:
	if is_dead() or amount <= 0.0 or god_mode:
		return

	_set_value(Pool.HEALTH, value(Pool.HEALTH) - amount)

	if is_dead():
		set_process(false)
		died.emit()


## A barra como ficou guardada; a vida nunca volta em zero.
func recall(pool: Pool, amount: float) -> void:
	_set_value(pool, maxf(amount, 1.0) if pool == Pool.HEALTH else amount)


func refill() -> void:
	for pool in max_by_pool:
		_value_by_pool[pool] = maximum(pool)
		_rest_seconds_by_pool[pool] = 0.0

	_is_tired = false
	_refresh_process()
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
		set_base_maximum(pool, max_by_pool[pool] * factor)


## One pool's maximum before the clothes' bonus (a level point put on it), keeping how full it is.
func set_base_maximum(pool: Pool, amount: float) -> void:
	var kept_share: float = share(pool)
	var before: float = max_by_pool[pool]

	max_by_pool[pool] = roundf(amount)

	# A bigger bar takes the same time to fill, or a high level would wait minutes for it.
	if before > 0.0:
		regen_by_pool[pool] = regen_by_pool.get(pool, 0.0) * max_by_pool[pool] / before

	_value_by_pool[pool] = clampf(maximum(pool) * kept_share, 0.0, maximum(pool))
	_refresh_process()
	changed.emit()


func _set_value(pool: Pool, amount: float) -> void:
	_value_by_pool[pool] = clampf(amount, 0.0, maximum(pool))
	_rest_seconds_by_pool[pool] = 0.0
	_refresh_process()
	changed.emit()


func _refresh_process() -> void:
	set_process(_needs_process())


func _needs_process() -> bool:
	if is_dead():
		return false

	if _is_tired and value(Pool.STAMINA) >= TIRED_RECOVERY:
		return true

	for pool in max_by_pool:
		if _drain_by_pool.get(pool, 0.0) > 0.0:
			return true

		var regen: float = regen_by_pool.get(pool, 0.0) * regen_scale_by_pool.get(pool, 1.0)
		if regen > 0.0 and value(pool) < maximum(pool):
			return true

	return false


func _regenerate(pool: Pool, delta: float) -> bool:
	var rest_seconds: float = _rest_seconds_by_pool.get(pool, 0.0) + delta
	var current: float = value(pool)
	var drain: float = _drain_by_pool.get(pool, 0.0)
	_rest_seconds_by_pool[pool] = rest_seconds

	if drain > 0.0 and not god_mode:
		_value_by_pool[pool] = maxf(current - drain * delta, 0.0)

		return true

	var top: float = maximum(pool)
	if current >= top or rest_seconds < regen_delay_by_pool.get(pool, 0.0):
		return false

	var regen: float = regen_by_pool.get(pool, 0.0) * regen_scale_by_pool.get(pool, 1.0)
	_value_by_pool[pool] = minf(current + regen * delta, top)

	return true
