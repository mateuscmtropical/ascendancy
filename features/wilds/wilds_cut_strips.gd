class_name WildsCutStrips
extends RefCounted
## As faixas que a grama perdeu (WildsGrass): onde cada uma começa e acaba, a meia largura e quando
## nasceu. A lâmina chega em trechos de 5,5 m e abre com a distância: o trecho que segue um corte
## guardado estica ele, e a faixa abre do começo para o fim. Sem isto um zigue-zague passava de
## WildsGrass.MAX_CUTS e a relva do começo dele voltava na hora.

## Quanto (m) a faixa esticada pode sair do lugar ou da largura do trecho que já estava lá, além da
## metade do degrau entre os dois trechos. Número do Claude, dono não escolheu.
const JOIN_SLACK: float = 0.25

## (x, z) do começo e do fim.
var lines: PackedVector4Array = PackedVector4Array()
## Meia largura no fim da faixa (a maior dela); negativa = queimado da bola de fogo.
var half_widths: PackedFloat32Array = PackedFloat32Array()
## Quanto a meia largura cresce do começo ao fim (0: faixa reta).
var widenings: PackedFloat32Array = PackedFloat32Array()

var _msecs: PackedInt64Array = PackedInt64Array()


func count() -> int:
	return lines.size()


func clear() -> void:
	lines.clear()
	half_widths.clear()
	widenings.clear()
	_msecs.clear()


## Guarda o trecho start-end, esticando o corte que ele continua; saem as faixas mais velhas que
## regrow_seconds e as que passam de max_count.
func add(
	start: Vector3, end: Vector3, half_width: float, max_count: int, regrow_seconds: float
) -> void:
	var now: int = Time.get_ticks_msec()
	var joined: int = _joined_by(Vector2(start.x, start.z), Vector2(end.x, end.z), half_width)

	if joined >= 0:
		widenings[joined] += half_width - half_widths[joined]
		half_widths[joined] = half_width
		lines[joined].z = end.x
		lines[joined].w = end.z

		return

	lines.append(Vector4(start.x, start.z, end.x, end.z))
	half_widths.append(half_width)
	widenings.append(0.0)
	_msecs.append(now)

	while lines.size() > max_count or now - _msecs[0] > regrow_seconds * 1000.0:
		lines.remove_at(0)
		half_widths.remove_at(0)
		widenings.remove_at(0)
		_msecs.remove_at(0)


## Funde o queimado start-end no último, se ele o continua ou o cobre (WildsGrassCuts.merged_burn).
func merge_burn(start: Vector3, end: Vector3, half_width: float, merge_length: float) -> bool:
	var last: int = lines.size() - 1
	var merged: Array

	if last < 0:
		return false

	merged = WildsGrassCuts.merged_burn(
		lines[last], half_widths[last], start, end, half_width, merge_length
	)

	if merged.is_empty():
		return false

	lines[last] = merged[0]
	half_widths[last] = merged[1]

	return true


## O corte que o trecho continua, o de ponta mais perto; -1 sem nenhum. Perto de quem corta, as
## lâminas de um risco saem quase juntas.
func _joined_by(start: Vector2, end: Vector2, half_width: float) -> int:
	var best: int = -1
	var best_gap: float = INF

	for index in lines.size():
		var gap: float = Vector2(lines[index].z, lines[index].w).distance_to(start)

		if gap < best_gap and _continues(index, start, end, half_width):
			best = index
			best_gap = gap

	return best


## Diz se a faixa index, esticada até end e aberta até half_width, ainda cobre o que cobria: a ponta
## de antes cai no lugar e na largura de antes. Só corte que não estreita (queimado não conta).
func _continues(index: int, start: Vector2, end: Vector2, half_width: float) -> bool:
	var line: Vector4 = lines[index]
	var line_start: Vector2 = Vector2(line.x, line.y)
	var line_end: Vector2 = Vector2(line.z, line.w)
	var step: float = half_width - half_widths[index]
	var side: float = line_end.distance_to(start)
	var share: float = line_start.distance_to(line_end) / maxf(line_start.distance_to(end), 0.001)
	var width_there: float = lerpf(half_widths[index] - widenings[index], half_width, share)

	return (
		half_widths[index] > 0.0
		and step >= 0.0
		and share < 1.0
		and side <= JOIN_SLACK + step
		and line_start.lerp(end, share).distance_to(line_end) <= JOIN_SLACK + side / 2.0
		and absf(width_there - half_widths[index]) <= JOIN_SLACK + step / 2.0
	)
