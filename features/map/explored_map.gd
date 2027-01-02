class_name ExploredMap
extends RefCounted
## O que o jogador já viu do andar: uma imagem cinza do mundo inteiro (WildsTerrain.WORLD_HALF_SIZE)
## em casas de CELL metros, preta onde ele não passou. Como no Valheim, andar abre um círculo em
## volta dele, e o que abriu fica aberto, também de uma sessão para a outra (open_book). Só conhece
## posições; quem desenha é o WorldMapScreen.

## Casa pequena o bastante para a borda do círculo sair redonda. Números do Claude, dono não
## escolheu.
const CELL: float = 20.0
## Até onde se abre à volta do jogador, e quanto da beira desbota (parte do raio).
const REVEAL_RADIUS: float = 240.0
const EDGE_SHARE: float = 0.35
const NO_TASK: int = -1
const SIDE: int = int(WildsTerrain.WORLD_HALF_SIZE * 2.0 / CELL)

var image: Image = Image.create(SIDE, SIDE, false, Image.FORMAT_L8)
var texture: ImageTexture = ImageTexture.create_from_image(image)

var _last_cell: Vector2i = Vector2i(-1, -1)
var _is_kept: bool = false
## Abriu algo que ainda não está no disco.
var _has_news: bool = false
var _writing: int = NO_TASK


## Onde o ponto (x, z) do mundo cai no mapa, de 0 a 1 nos dois eixos.
static func uv_of(point: Vector2) -> Vector2:
	return point / (WildsTerrain.WORLD_HALF_SIZE * 2.0) + Vector2(0.5, 0.5)


## Abre o mapa em volta de point. Só trabalha quando ele muda de casa; devolve se trabalhou.
func reveal_around(point: Vector2, radius: float = REVEAL_RADIUS) -> bool:
	var cell: Vector2i = Vector2i(uv_of(point) * SIDE)

	if cell == _last_cell:
		return false

	var reach: int = ceili(radius / CELL)
	var min_x: int = maxi(cell.x - reach, 0)
	var max_x: int = mini(cell.x + reach, SIDE - 1)
	var min_y: int = maxi(cell.y - reach, 0)
	var max_y: int = mini(cell.y + reach, SIDE - 1)
	var radius_sq: float = radius * radius
	var half_world: float = WildsTerrain.WORLD_HALF_SIZE
	var edge_start: float = 1.0 - EDGE_SHARE
	var inv_radius: float = 1.0 / radius
	var changed: bool = false

	_last_cell = cell

	for y in range(min_y, max_y + 1):
		var dz: float = (float(y) + 0.5) * CELL - half_world - point.y
		var dz_sq: float = dz * dz

		if dz_sq >= radius_sq:
			continue

		for x in range(min_x, max_x + 1):
			var dx: float = (float(x) + 0.5) * CELL - half_world - point.x
			var dist_sq: float = dx * dx + dz_sq

			if dist_sq >= radius_sq:
				continue

			var before: float = image.get_pixel(x, y).r

			# Casas já brancas não podem ficar mais claras (rota percorrida outra vez).
			if before >= 1.0:
				continue

			var light: float = 1.0 - smoothstep(edge_start, 1.0, sqrt(dist_sq) * inv_radius)

			if light > before:
				image.set_pixel(x, y, Color(light, light, light))

				if light == 1.0 or image.get_pixel(x, y).r > before:
					changed = true

	if changed:
		texture.update(image)
		_has_news = true

	return true


## O mapa fica do lado do progresso (BossLedger.path): progress_map.png.
static func file_path() -> String:
	return BossLedger.path.get_basename() + "_map.png"


## Junta o que ficou guardado ao que já se abriu e passa a guardar (keep). Arquivo que não se lê ou
## de outro tamanho não vale: o mapa segue em branco.
func open_book() -> void:
	var kept: Image = Image.new()

	_is_kept = true

	if not FileAccess.file_exists(file_path()):
		return

	if kept.load_png_from_buffer(FileAccess.get_file_as_bytes(file_path())) != OK:
		return

	if kept.get_size() != image.get_size():
		return

	kept.convert(Image.FORMAT_L8)
	image.set_data(
		SIDE, SIDE, false, Image.FORMAT_L8, _brightest(image.get_data(), kept.get_data())
	)
	texture.update(image)


## Escreve o que há de novo, numa thread. Com wait, só volta com o arquivo pronto (o jogo fechando).
func keep(wait: bool = false) -> void:
	if _writing != NO_TASK and (wait or WorkerThreadPool.is_task_completed(_writing)):
		WorkerThreadPool.wait_for_task_completion(_writing)
		_writing = NO_TASK

	if not _is_kept or not _has_news or _writing != NO_TASK:
		return

	_has_news = false

	if wait:
		_write(image, file_path())
	else:
		_writing = WorkerThreadPool.add_task(
			_write.bind(image.duplicate(), file_path()), false, "Explored map"
		)


## Tudo aberto, a pedido do painel de admin: só para olhar, daqui em diante nada disso vai ao disco.
func reveal_all() -> void:
	keep(true)
	_is_kept = false
	image.fill(Color.WHITE)
	texture.update(image)


## Quanto se vê do ponto: 0 nunca passou perto, 1 aberto.
func share_at(point: Vector2) -> float:
	var cell: Vector2i = Vector2i(uv_of(point) * SIDE)

	return image.get_pixelv(cell).r if _is_inside(cell) else 0.0


static func _brightest(one: PackedByteArray, other: PackedByteArray) -> PackedByteArray:
	# Áreas nunca vistas são sequências de zeros; áreas já abertas costumam coincidir.
	# Processe oito células de uma vez só quando o máximo byte a byte já é conhecido.
	var end: int = one.size() - one.size() % 8
	for offset in range(0, end, 8):
		var a: int = one.decode_s64(offset)
		var b: int = other.decode_s64(offset)
		if a == b or b == 0 or a == -1:
			continue
		if a == 0 or b == -1:
			one.encode_s64(offset, b)
			continue
		# Em cada byte, o oitavo bit evita empréstimo entre vizinhos na subtração dos 7 menores.
		# O oitavo decide primeiro; se empatar, o carry dos 7 menores escolhe o maior.
		const LOW: int = 0x7f7f7f7f7f7f7f7f
		const FIRST: int = 0x0101010101010101
		var differ: int = a ^ b
		var carry: int = ((a & LOW) | ~LOW) - (b & LOW)
		var choose_a: int = (((differ & a) | (~differ & carry)) >> 7) & FIRST
		var mask: int = choose_a * 255
		one.encode_s64(offset, (a & mask) | (b & ~mask))
	for index in range(end, one.size()):
		one[index] = maxi(one[index], other[index])

	return one


## Primeiro ao lado, depois no lugar: fechar o jogo no meio nunca deixa um mapa pela metade.
static func _write(picture: Image, path: String) -> void:
	var fresh: String = path + ".new"

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if picture.save_png(fresh) != OK or DirAccess.rename_absolute(fresh, path) != OK:
		push_error("Could not save the explored map to %s" % path)


static func _is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < SIDE and cell.y >= 0 and cell.y < SIDE
