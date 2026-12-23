class_name ArchesGround
extends RefCounted
## O que os Arcos Longos mudam no relevo do andar 1: a garganta por onde o rio da serra do nordeste
## chega ao lago, com paredões dos dois lados e os arcos por cima, e o corte na serra, a vala de
## rocha por onde o canal passa, que no meio se abre na clareira da nascente. Conta pura de (x, z),
## pronta quando a classe carrega: as threads do mundo só leem. Números do Claude, o dono não
## escolheu nenhum.

## O meio do rio, da boca do lago à cabeceira: x, z, nível da água, meia largura do espelho.
const RIVER: Array[Vector4] = [
	Vector4(3576.0, -2700.0, -0.1, 7.5),
	Vector4(3640.0, -2752.0, 0.1, 7.5),
	Vector4(3710.0, -2822.0, 0.5, 7.0),
	Vector4(3780.0, -2872.0, 1.2, 6.5),
	Vector4(3856.0, -2893.0, 2.0, 6.0),
	Vector4(3930.0, -2914.0, 2.8, 6.0),
	Vector4(3996.0, -2890.0, 3.6, 5.5),
	Vector4(4070.0, -2872.0, 4.6, 5.5),
	Vector4(4150.0, -2908.0, 5.8, 5.0),
	Vector4(4236.0, -2888.0, 7.0, 5.0),
	Vector4(4312.0, -2918.0, 8.2, 6.5),
]
## A garganta começa (paredão aberto) e está inteira nestes x; antes dela o rio corre no campo.
const GORGE_MOUTH: Vector2 = Vector2(3696.0, 3800.0)
const MOUTH_WOBBLE: float = 46.0
## Dentro do lago a margem do rio some no fundo dele.
const LAKE_SHORE: Vector2 = Vector2(3562.0, 3588.0)
## O chão dos dois lados sobe até aqui, perto da beira, e volta ao natural nestes metros do rio.
const RIM_LEVEL: float = 17.5
const RIM_REACH: Vector2 = Vector2(58.0, 170.0)
const DEPTH: float = 1.15
## Do espelho ao pé do paredão: a margem por onde se anda.
const BANK: float = 4.2
const BANK_RISE: float = 0.7
## O paredão: largura de cada lance e da saliência no meio, e em que parte da altura ela fica.
const CLIFF: float = 5.0
const LEDGE: float = 3.2
const LEDGE_AT: Vector2 = Vector2(0.52, 0.58)
const OPEN_SLOPE: float = 3.4
const WOBBLE: float = 4.5
const WOBBLE_FREQUENCY: float = 1.0 / 31.0

## O meio do corte na serra, de norte a sul: z, x, meia largura do fundo.
const CUT: Array[Vector3] = [
	Vector3(-2380.0, 3901.2, 3.0),
	Vector3(-2320.0, 3899.0, 3.0),
	Vector3(-2250.0, 3890.0, 3.0),
	Vector3(-2205.0, 3885.0, 3.4),
	Vector3(-2190.0, 3884.0, 13.0),
	Vector3(-2160.0, 3884.0, 15.0),
	Vector3(-2145.0, 3884.5, 13.0),
	Vector3(-2130.0, 3886.0, 3.4),
	Vector3(-2080.0, 3894.0, 3.0),
	Vector3(-2020.0, 3903.0, 3.0),
	Vector3(-1970.0, 3908.0, 3.0),
]
const CUT_FLOOR: float = 31.95
const CUT_WALL: float = 4.0
const STEP: float = 10.0

static var _wobble: FastNoiseLite = _make_wobble()
## De STEP em STEP metros: (z do meio, água, meia largura) do rio por x e (x, meia largura) do corte
## por z.
static var _river: PackedVector3Array = _river_table()
static var _cut: PackedVector2Array = _cut_table()


## O chão natural (já com estrada) mudado pelas obras.
static func shaped(x: float, z: float, ground: float) -> float:
	if z < -2640.0 and z > -3120.0 and x > 3560.0 and x < 4500.0:
		return _in_gorge(x, z, ground)

	if z >= CUT[0].x and z <= CUT[-1].x and absf(x - 3893.0) < 60.0:
		return _in_cut(x, z, ground)

	return ground


## Metros do ponto ao meio do rio, e a água (y) e a meia largura (z) ali.
static func river_at(x: float, z: float) -> Vector3:
	var first: Vector4 = RIVER[0]
	var last: Vector4 = RIVER[-1]
	var spot: Vector3 = _blend(_river, (x - first.x) / STEP)
	var ahead: Vector3 = _blend(_river, (x - first.x) / STEP + 1.0)
	var slope: float = (ahead.x - spot.x) / STEP
	var away: float = absf(z - spot.x) / sqrt(1.0 + slope * slope)

	if x > last.x:
		away = Vector2(x - last.x, z - last.y).length()

	return Vector3(away, spot.y, spot.z)


## Parte da garganta ali: 0 no campo, 1 entre os paredões.
static func gorge_share(x: float) -> float:
	return smoothstep(GORGE_MOUTH.x, GORGE_MOUTH.y, x)


## O ponto está entre as beiras da garganta (a estrada passa por cima, na ponte).
static func is_in_gorge(x: float, z: float) -> bool:
	if gorge_share(x) < 0.5 or z > -2640.0 or z < -3120.0 or x > 4400.0:
		return false

	var river: Vector3 = river_at(x, z)

	return river.x < river.z + BANK + CLIFF * 2.0 + LEDGE


## Põe o rio da garganta entre os do mundo, da cabeceira ao lago.
static func pour(rivers: WildsRivers) -> void:
	var beds: PackedVector3Array = PackedVector3Array()

	for index in range(_river.size() - 1, -1, -1):
		beds.append(Vector3(RIVER[0].x + index * STEP, _river[index].y - DEPTH, _river[index].x))

	for step in beds.size() - 1:
		var from: Vector3 = _river[_river.size() - 1 - step]
		var to: Vector3 = _river[_river.size() - 2 - step]

		rivers.add_segment(
			[beds[step], beds[step + 1]],
			Vector2(from.z, to.z),
			Vector2(from.y, to.y),
			[WildsRiverLevels.side_at(beds, step), WildsRiverLevels.side_at(beds, step + 1)]
		)


## O meio do corte em z.
static func cut_x(z: float) -> float:
	return _cut_at(z).x


static func _in_gorge(x: float, z: float, ground: float) -> float:
	var river: Vector3 = river_at(x, z)

	if river.x > RIM_REACH.y:
		return ground

	var roll: float = _wobble.get_noise_2d(x * 0.3, z * 0.3)
	var share: float = gorge_share(x + roll * MOUTH_WOBBLE)
	var bump: float = _wobble.get_noise_2d(x, z) * WOBBLE * share
	var foot: float = river.z + BANK + maxf(bump * 0.5, -1.2)
	var reach: float = smoothstep(RIM_REACH.x, RIM_REACH.y, river.x)
	var lifted: float = maxf(ground, lerpf(RIM_LEVEL + roll * 1.6, ground, reach))
	var top: float = lerpf(ground, lifted, share)
	var bank: float = _bank(river)
	var width: float = lerpf(OPEN_SLOPE, 1.0, share)

	var cut: float = minf(top, lerpf(bank, top, _climb((river.x - foot - bump) / width)))

	return lerpf(ground, cut, smoothstep(LAKE_SHORE.x, LAKE_SHORE.y, x))


## Leito, beira molhada e margem.
static func _bank(river: Vector3) -> float:
	var rise: float = smoothstep(river.z * 0.55, river.z * 1.08, river.x)

	return river.y - DEPTH + (DEPTH + BANK_RISE) * rise


## 0 no pé do paredão, 1 na beira, com a saliência no meio.
static func _climb(away: float) -> float:
	if away <= CLIFF:
		return LEDGE_AT.x * smoothstep(-0.8, CLIFF, away)

	if away <= CLIFF + LEDGE:
		return lerpf(LEDGE_AT.x, LEDGE_AT.y, (away - CLIFF) / LEDGE)

	return lerpf(LEDGE_AT.y, 1.0, smoothstep(0.0, CLIFF, away - CLIFF - LEDGE))


static func _in_cut(x: float, z: float, ground: float) -> float:
	var middle: Vector2 = _cut_at(z)
	var away: float = absf(x - middle.x) - middle.y

	if ground <= CUT_FLOOR or away >= CUT_WALL:
		return ground

	return lerpf(CUT_FLOOR, ground, smoothstep(0.0, CUT_WALL, away))


static func _cut_at(z: float) -> Vector2:
	var spot: float = clampf((z - CUT[0].x) / STEP, 0.0, _cut.size() - 1.001)

	return _cut[int(spot)].lerp(_cut[int(spot) + 1], spot - int(spot))


static func _blend(table: PackedVector3Array, spot: float) -> Vector3:
	var held: float = clampf(spot, 0.0, table.size() - 1.001)

	return table[int(held)].lerp(table[int(held) + 1], held - int(held))


## Entre dois pontos a curva passa por eles sem quina (Catmull-Rom sobre o eixo que só cresce).
static func _river_table() -> PackedVector3Array:
	var table: PackedVector3Array = PackedVector3Array()
	var part: int = 0
	var count: int = floori((RIVER[-1].x - RIVER[0].x) / STEP) + 1

	for index in count + 1:
		var x: float = minf(RIVER[0].x + index * STEP, RIVER[-1].x)

		while part < RIVER.size() - 2 and x > RIVER[part + 1].x:
			part += 1

		var from: Vector4 = RIVER[part]
		var to: Vector4 = RIVER[part + 1]
		var before: Vector4 = RIVER[maxi(part - 1, 0)]
		var after: Vector4 = RIVER[mini(part + 2, RIVER.size() - 1)]
		var share: float = (x - from.x) / (to.x - from.x)

		table.append(
			Vector3(
				cubic_interpolate(from.y, to.y, before.y, after.y, share),
				lerpf(from.z, to.z, share),
				lerpf(from.w, to.w, share)
			)
		)

	return table


static func _cut_table() -> PackedVector2Array:
	var table: PackedVector2Array = PackedVector2Array()
	var part: int = 0
	var count: int = floori((CUT[-1].x - CUT[0].x) / STEP) + 1

	for index in count + 1:
		var z: float = minf(CUT[0].x + index * STEP, CUT[-1].x)

		while part < CUT.size() - 2 and z > CUT[part + 1].x:
			part += 1

		var share: float = (z - CUT[part].x) / (CUT[part + 1].x - CUT[part].x)

		table.append(
			Vector2(
				lerpf(CUT[part].y, CUT[part + 1].y, share),
				lerpf(CUT[part].z, CUT[part + 1].z, share)
			)
		)

	return table


static func _make_wobble() -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()

	noise.seed = 4171
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = WOBBLE_FREQUENCY
	noise.fractal_octaves = 2

	return noise
