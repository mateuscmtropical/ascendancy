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
## core_half: metade do lado do chão achatado. Lugar cavado no morro: level_at, o ponto da planta
## (a boca) cuja altura natural vira o chão do miolo, e ring, o anel fixo (a rocha cobre o corte).
const BY_BOSS: Dictionary[StringName, Dictionary] = {
	&"boss_2":
	{
		"plan": preload("res://world/dungeons/castle_ruins_plan.gd"),
		"shift": Vector2(0.0, -5.0),
		"core_half": 48.0,
	},
	&"mini_north":
	{
		"plan": preload("res://world/dungeons/wolf_den_plan.gd"),
		"shift": Vector2(8.0, 0.0),
		"core_half": 42.0,
		"level_at": Vector2(-48.0, 8.0),
		"ring": 14.0,
	},
	&"mini_south":
	{
		"plan": preload("res://world/dungeons/abandoned_mine_plan.gd"),
		"shift": Vector2(3.0, 5.5),
		"core_half": 45.0,
		"level_at": Vector2(0.0, -27.0),
		"ring": 14.0,
	},
}
## Bicho solto não mora a menos disto do ponto de um chefe com lugar montado.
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
	return spots(layout).values().any(
		func(spot: Vector2) -> bool: return point.distance_to(spot) < KEEP_OUT
	)
