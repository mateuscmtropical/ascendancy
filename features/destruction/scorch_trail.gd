class_name ScorchTrail
extends Decal
## Um trecho do rastro preto que a bola de fogo deixa na grama por onde passa baixo (FireballTrail):
## faixa de carvão comprida, de beira roída, deitada no chão ao longo do voo, com brasas que nascem
## acesas e esfriam. Os trechos se sobrepõem um pouco e somem nas pontas, para o rastro sair
## contínuo. Some sozinho depois de LINGER_SECONDS ou no restore. Só cosmético; as texturas são
## feitas uma vez e compartilhadas, no máximo MAX_PIECES trechos na cena (o mais velho sai).

const GROUP: StringName = &"scorch_trail"
const MAX_PIECES: int = 96
## Fundura da projeção: pega o chão e o relevo dele sem atravessar para o outro lado do morro.
const DEPTH: float = 1.6
## Brasa logo que a bola passa, quanto demora a esfriar, quanto o rastro fica e o apagar.
const GLOW_ENERGY: float = 2.4
const GLOW_SECONDS: float = 12.0
const LINGER_SECONDS: float = 60.0
const FADE_SECONDS: float = 6.0
## Textura: largura (através do rastro) e comprimento (ao longo dele), em pixels.
const TEXTURE_SIZE: Vector2i = Vector2i(128, 256)
## A redonda cobre até ~18 m: mais pixels, senão a brasa vira quadradinhos de perto.
const ROUND_TEXTURE_SIZE: Vector2i = Vector2i(256, 256)
## Terra queimada (pedido do dono: terra, não grama queimada): miolo de terra torrada quase preta
## com cinza e carvão salpicados, clareando para terra marrom nas beiras. A cor vai só pela
## distância às beiras, não às pontas: trechos encavalados não fazem listra.
const BURNT_SOIL_COLOR: Color = Color(0.07, 0.05, 0.04)
const CHARCOAL_COLOR: Color = Color(0.03, 0.028, 0.03)
const ASH_COLOR: Color = Color(0.3, 0.29, 0.28)
const SOIL_COLOR: Color = Color(0.26, 0.17, 0.1)
## Quanto cada trecho passa do vizinho de cada lado: as pontas redondas se encavalam e a beira do
## rastro sai em ondas, não reta (pedido do dono: "arredondado, não esse retão").
const END_FADE: float = 0.6
## Parte das pontas de cada trecho que vira meia-lua (fração do comprimento da textura).
const CAP_SHARE: float = 0.3
## Largura de cada trecho sorteada entre (1 - WIDTH_JITTER) e (1 + WIDTH_JITTER) da pedida.
const WIDTH_JITTER: float = 0.22
## A mancha que cresce pode acompanhar o pequeno deslocamento da bola nas mãos se a folga
## do raio novo ainda cobrir a pegada anterior (metade fica de margem para a beira roída).
const GROW_CENTER_SHARE: float = 0.5
const GROW_PLANE_EPSILON: float = 0.001

static var _albedo_texture: ImageTexture
static var _emission_texture: ImageTexture
## A mancha redonda embaixo da bola carregando (place_round): brasa só num anel, o meio escuro
## deixa o círculo mágico aparecer.
static var _round_albedo: ImageTexture
static var _round_emission: ImageTexture
## Imagens já assadas em segundo plano (OwnThreads), à espera de virar ImageTexture na thread
## principal (RenderingServer não aceita criação de textura fora dela).
static var _baked_images: Array[Image] = []
static var _bake_task: int = -1
static var _next_sequence: int = 0

## Ordem de criação, que independe do pai (a ordem dos grupos na SceneTree é da árvore).
var _sequence: int


func _init() -> void:
	_sequence = _next_sequence
	_next_sequence += 1
	normal_fade = 0.3
	upper_fade = 0.3
	lower_fade = 0.3
	distance_fade_enabled = true
	distance_fade_begin = 80.0
	distance_fade_length = 25.0
	cull_mask = 1
	_build_textures()
	texture_albedo = _albedo_texture
	texture_emission = _emission_texture
	emission_energy = 0.0
	add_to_group(GROUP)
	add_to_group(Destruction.RESTORABLE_GROUP)


## Começa a gerar as texturas em segundo plano (OwnThreads) para o primeiro rastro não travar a
## tela. Seguro chamar várias vezes; só a thread principal chama.
static func prepare() -> void:
	if _bake_task >= 0 or _albedo_texture != null or not _baked_images.is_empty():
		return

	_bake_task = OwnThreads.start(_bake_all_images)


## Sobe as texturas assim que a thread acabar, sem travar; devolve true quando já estão prontas.
static func poll_prepare() -> bool:
	if _albedo_texture != null:
		return true

	if _bake_task >= 0 and OwnThreads.is_done(_bake_task):
		finish_prepare()

		return true

	return false


## Espera o preparo em curso acabar (se houver) e sobe as imagens para ImageTexture.
static func finish_prepare() -> void:
	if _bake_task >= 0:
		OwnThreads.wait_for(_bake_task)
		_bake_task = -1

	if _albedo_texture == null and not _baked_images.is_empty():
		_upload_baked_images()


## Diz se as quatro texturas já estão prontas para uso imediato.
static func are_textures_ready() -> bool:
	return _albedo_texture != null


## Base do trecho: Y ao longo da normal do chão (o decal projeta em -Y) e Z ao longo do voo.
## Tira os trechos a até radius metros de center (a cratera do estouro cobre o chão ali).
static func clear_around(tree: SceneTree, center: Vector3, radius: float) -> void:
	for piece in tree.get_nodes_in_group(GROUP):
		if piece.global_position.distance_to(center) < radius:
			_discard(piece)


static func basis_along(normal: Vector3, along: Vector3) -> Basis:
	var up: Vector3 = normal.normalized()
	var forward: Vector3 = (along - up * along.dot(up)).normalized()

	if forward.is_zero_approx():
		forward = ScorchMark.basis_for(up, 0.0).z

	return Basis(up.cross(forward).normalized(), up, forward)


## Lado do trecho de from a to com essa largura: um pouco mais comprido para emendar no vizinho.
static func size_for(length: float, width: float) -> Vector3:
	return Vector3(width, DEPTH, length * (1.0 + END_FADE))


## Brilho da brasa age_seconds depois de a bola passar.
static func glow_for(age_seconds: float) -> float:
	var left: float = 1.0 - clampf(age_seconds / GLOW_SECONDS, 0.0, 1.0)

	return GLOW_ENERGY * left * left


## Trecho novo filho de parent entre os pontos do chão from e to (normal do chão), com a largura
## dada; tira o mais velho se já houver MAX_PIECES.
static func place(
	parent: Node, from: Vector3, to: Vector3, normal: Vector3, width: float
) -> ScorchTrail:
	var piece: ScorchTrail = ScorchTrail.new()
	var basis: Basis = basis_along(normal, to - from)

	_make_room(parent)

	# Metade das vezes de ponta-cabeça: a mesma textura não se repete igual trecho após trecho.
	if randf() < 0.5:
		basis = basis.rotated(basis.y, PI)

	parent.add_child(piece)
	piece.global_transform = Transform3D(basis, (from + to) * 0.5)
	piece.size = size_for(
		from.distance_to(to), width * randf_range(1.0 - WIDTH_JITTER, 1.0 + WIDTH_JITTER)
	)
	piece.burn()

	return piece


## Mancha redonda de raio radius em center (normal do chão), embaixo da bola carregando: fica
## em brasa (hold_glow) até a bola sair, e só então esfria (burn).
static func place_round(
	parent: Node, center: Vector3, normal: Vector3, radius: float
) -> ScorchTrail:
	var piece: ScorchTrail = ScorchTrail.new()

	_make_room(parent)
	piece.texture_albedo = _round_albedo
	piece.texture_emission = _round_emission
	parent.add_child(piece)
	piece.global_transform = Transform3D(basis_along(normal, Vector3.FORWARD), center)
	piece.size = Vector3(radius * 2.0, DEPTH, radius * 2.0)
	piece.hold_glow()

	return piece


## Os dois tipos de rastro contam no mesmo limite. Esconde já, antes do queue_free no fim do
## quadro: mesmo vários trechos criados no quadro não deixam mais de MAX_PIECES projetores ativos.
static func _make_room(parent: Node) -> void:
	var pieces: Array[Node] = parent.get_tree().get_nodes_in_group(GROUP)
	var excess: int = maxi(pieces.size() - MAX_PIECES + 1, 0)
	for index in excess:
		var oldest: ScorchTrail = pieces[0]
		for piece: ScorchTrail in pieces:
			if piece._sequence < oldest._sequence:
				oldest = piece
		pieces.erase(oldest)
		_discard(oldest)


static func _discard(piece: ScorchTrail) -> void:
	piece.hide()
	piece.remove_from_group(GROUP)
	piece.queue_free()


## Reaproveita só uma mancha redonda da mesma carga, no mesmo plano e ainda dentro da pegada nova.
## Não apaga a mancha de outro lugar nem a faixa comprida deixada por uma bola que já passou.
func grow_round_if_contained(center: Vector3, normal: Vector3, radius: float) -> bool:
	if is_queued_for_deletion() or texture_albedo != _round_albedo:
		return false

	var offset: Vector3 = center - global_position
	var up: Vector3 = global_basis.y.normalized()
	var growth: float = radius - size.x * 0.5
	if not up.is_equal_approx(normal.normalized()) or absf(offset.dot(up)) > GROW_PLANE_EPSILON:
		return false
	if growth < 0.0 or offset.length() > growth * GROW_CENTER_SHARE:
		return false

	global_position = center
	size = Vector3(radius * 2.0, DEPTH, radius * 2.0)
	return true


## Brasa acesa sem esfriar (a bola ainda está em cima).
func hold_glow() -> void:
	emission_energy = GLOW_ENERGY


## Acende a brasa e agenda o esfriar, o apagar e a saída.
func burn() -> void:
	var tween: Tween = create_tween()

	emission_energy = GLOW_ENERGY
	tween.tween_method(_cool, 0.0, GLOW_SECONDS, GLOW_SECONDS)
	tween.tween_interval(LINGER_SECONDS - GLOW_SECONDS)
	tween.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	tween.tween_callback(queue_free)


func restore() -> void:
	queue_free()


func _cool(age_seconds: float) -> void:
	emission_energy = glow_for(age_seconds)


## Mancha comprida de pontas redondas (meia-lua em cada ponta), opaca no miolo para os trechos
## encavalados não fazerem listras: carvão com cinza no meio, terra e capim seco na beira roída;
## brasa salpicada no meio.
static func _build_textures() -> void:
	if _albedo_texture != null:
		return

	finish_prepare()

	if _albedo_texture != null:
		return

	_bake_all_images()
	_upload_baked_images()


## Gera as quatro imagens na CPU (pode rodar em OwnThreads: só usa Image e FastNoiseLite).
static func _bake_all_images() -> void:
	var images: Array[Image] = []

	images.append_array(_bake_images(TEXTURE_SIZE, false))
	images.append_array(_bake_images(ROUND_TEXTURE_SIZE, true))
	_baked_images = images


## Sobe as imagens já assadas para a placa; só roda na thread principal.
static func _upload_baked_images() -> void:
	_albedo_texture = ImageTexture.create_from_image(_baked_images[0])
	_emission_texture = ImageTexture.create_from_image(_baked_images[1])
	_round_albedo = ImageTexture.create_from_image(_baked_images[2])
	_round_emission = ImageTexture.create_from_image(_baked_images[3])
	_baked_images.clear()


## Cor e brasa da mancha comprida (pontas em meia-lua) ou redonda, ainda em Image na CPU.
static func _bake_images(texture_size: Vector2i, is_round: bool) -> Array[Image]:
	var albedo: Image = Image.create_empty(
		texture_size.x, texture_size.y, false, Image.FORMAT_RGBA8
	)
	var emission: Image = Image.create_empty(
		texture_size.x, texture_size.y, false, Image.FORMAT_RGBA8
	)
	var noise: FastNoiseLite = FastNoiseLite.new()
	var ash_noise: FastNoiseLite = FastNoiseLite.new()

	noise.seed = 11
	noise.frequency = 0.08
	noise.fractal_octaves = 3
	ash_noise.seed = 29
	ash_noise.frequency = 0.35

	for pixel_index in texture_size.x * texture_size.y:
		@warning_ignore("integer_division")
		var pixel: Vector2i = Vector2i(pixel_index % texture_size.x, pixel_index / texture_size.x)
		var grain: float = noise.get_noise_2d(pixel.x, pixel.y) * 0.5 + 0.5
		var across: float = absf((pixel.x + 0.5) / texture_size.x * 2.0 - 1.0)
		var down: float = absf((pixel.y + 0.5) / texture_size.y * 2.0 - 1.0)
		var shape: float = Vector2(across, down).length() if is_round else across
		var reach: float = (
			(shape if is_round else _rounded_reach(across, pixel.y)) + (grain - 0.5) * 0.4
		)
		var cover: float = 1.0 - smoothstep(0.86, 1.0, reach)
		var ember_grain: float = ash_noise.get_noise_2d(pixel.x * 0.35, pixel.y * 0.35) * 0.5 + 0.5
		var ember_band: float = (
			smoothstep(0.35, 0.55, shape) * (1.0 - smoothstep(0.75, 0.9, shape))
			if is_round
			else 1.0 - smoothstep(0.6, 0.85, across)
		)
		var ember: float = smoothstep(0.52, 0.74, ember_grain) * ember_band
		var ash_grain: float = ash_noise.get_noise_2d(pixel.x, pixel.y) * 0.5 + 0.5
		var speck: float = 0.4 if ash_grain > 0.62 else (-1.0 if ash_grain < 0.3 else 0.0)
		var side: float = shape + (grain - 0.5) * 0.35

		albedo.set_pixelv(pixel, _char_color(side, cover, speck))
		emission.set_pixelv(pixel, ScorchMark.EMBER_COLOR * clampf(ember, 0.0, 1.0) * cover)

	return [albedo, emission]


## Distância à linha do meio (0 no meio, 1 na beira) com as pontas fechadas em meia-lua: perto
## da ponta conta também quanto falta até ela.
static func _rounded_reach(across: float, row: int) -> float:
	var along: float = (row + 0.5) / TEXTURE_SIZE.y
	var into_cap: float = 1.0 - clampf(minf(along, 1.0 - along) / CAP_SHARE, 0.0, 1.0)

	return Vector2(across, into_cap).length()


## side: 0 no meio, 1 na beira; speck: cinza (positivo) ou carvão (negativo) salpicado.
static func _char_color(side: float, cover: float, speck: float) -> Color:
	var ground: Color = BURNT_SOIL_COLOR.lerp(ASH_COLOR, maxf(speck, 0.0))
	var color: Color

	ground = ground.lerp(CHARCOAL_COLOR, maxf(-speck, 0.0))
	color = ground.lerp(SOIL_COLOR, smoothstep(0.6, 0.95, side))
	color.a = cover

	return color
