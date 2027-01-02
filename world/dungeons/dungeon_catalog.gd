class_name DungeonCatalog
extends RefCounted
## As masmorras dos chefes de um andar: que lugar fica em cada ponto do plano do dono
## (world/floors/floorN_layout.json, `bosses`). Só entra aqui o lugar já montado; ponto sem lugar
## continua mundo aberto. Cada lugar é uma planta (world/dungeons/*_plan.gd) em metros locais.

## Os ids dos chefes na ordem em que o dono os desenhou no plano do andar 1.
const BOSS_IDS: Array[StringName] = [
	&"floor_boss",
	&"boss_2",
	&"boss_3",
	&"mini_north",
	&"mini_south",
	&"mini_southwest",
	&"mini_east",
	&"mini_island",
]
## plan: a planta; shift: do ponto do dono ao zero da planta (o meio do lugar cai no ponto dele);
## core_half: metade do lado do chão achatado (0 em quem molda o próprio chão, GROUND na planta,
## BossGround); step: quanto a metade sul dele fica acima da norte (a masmorra em dois patamares);
## keep_out: até onde não mora bicho solto, quando não é KEEP_OUT; closed: só a casca fica no mundo,
## e a masmorra é outra, atrás da porta dela (SealedKeep).
const BY_BOSS: Dictionary[StringName, Dictionary] = {
	&"floor_boss":
	{
		"plan": preload("res://world/dungeons/citadel_plan.gd"),
		"shift": Vector2(-8.0, 28.0),
		"core_half": 0.0,
	},
	&"boss_2":
	{
		"plan": preload("res://world/dungeons/armor_keep_plan.gd"),
		# 131,5: a rampa entre os patamares começa meio metro antes da escada da casa do pedágio.
		# Em 132 o chão do mundo passava até 20 cm acima dos primeiros degraus.
		"shift": Vector2(102.0, 131.5),
		"core_half": 212.0,
		"step": 12.8,
		"keep_out": 290.0,
		"closed": true,
	},
	&"boss_3":
	{
		"plan": preload("res://world/dungeons/mire_plan.gd"),
		"shift": Vector2(16.0, 18.0),
		"core_half": 0.0,
	},
	&"mini_east":
	{
		"plan": preload("res://world/dungeons/tower_plan.gd"),
		"shift": Vector2(-26.0, 28.0),
		"core_half": 0.0,
	},
	&"mini_island":
	{
		"plan": preload("res://world/dungeons/temple_plan.gd"),
		"shift": Vector2(0.0, -16.0),
		"core_half": 0.0,
	},
	&"mini_southwest":
	{
		"plan": preload("res://world/dungeons/ravine_plan.gd"),
		"shift": Vector2(70.0, 24.0),
		"core_half": 0.0,
	},
	&"mini_south":
	{
		"plan": preload("res://world/dungeons/mine_plan.gd"),
		"shift": Vector2(0.0, -38.0),
		"core_half": 0.0,
	},
	&"mini_north":
	{
		"plan": preload("res://world/dungeons/burrow_plan.gd"),
		"shift": Vector2(0.0, 58.0),
		"core_half": 0.0,
	},
}
## Bicho solto não mora a menos disto (lado a lado) do ponto de um chefe com lugar montado.
const KEEP_OUT: float = 90.0


## Os chefes do plano que já têm lugar montado: id -> ponto do dono (x, z).
static func spots(layout: FloorLayout) -> Dictionary[StringName, Vector2]:
	var found: Dictionary[StringName, Vector2] = {}

	for index in mini(layout.bosses.size(), BOSS_IDS.size()):
		if BY_BOSS.has(BOSS_IDS[index]):
			found[BOSS_IDS[index]] = FloorLayout.spot_of(layout.bosses[index])

	return found


## O zero da planta no mundo (x, z).
static func origin_of(boss_id: StringName, spot: Vector2) -> Vector2:
	return spot + BY_BOSS[boss_id]["shift"]


static func is_near_one(layout: FloorLayout, point: Vector2) -> bool:
	for index in mini(layout.bosses.size(), BOSS_IDS.size()):
		var boss: StringName = BOSS_IDS[index]

		if not BY_BOSS.has(boss):
			continue
		var away: Vector2 = (point - FloorLayout.spot_of(layout.bosses[index])).abs()
		if maxf(away.x, away.y) < BY_BOSS[boss].get("keep_out", KEEP_OUT):
			return true
	return false
