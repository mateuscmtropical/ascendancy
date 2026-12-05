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
## Inclinação das paredes do sulco em U que a bola pesada deixa (pedido do dono): o relevo vem
## da luz no mapa de normal, sem cavar o chão.
const GROOVE_SLOPE: float = 3.0
## Escuro nas paredes e beirada de terra levantada clara: o U se lê mesmo com o sol a pino.
const WALL_SHADE: float = 0.55
const LIP_COLOR: Color = Color(0.36, 0.25, 0.15)

static var _albedo_texture: ImageTexture
static var _emission_texture: ImageTexture
static var _normal_texture: ImageTexture


func _init() -> void:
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
	texture_normal = _normal_texture
	emission_energy = 0.0
	add_to_group(GROUP)
	add_to_group(Destruction.RESTORABLE_GROUP)


## Base do trecho: Y ao longo da normal do chão (o decal projeta em -Y) e Z ao longo do voo.
## Tira os trechos a até radius metros de center (a cratera do estouro cobre o chão ali).
static func clear_around(tree: SceneTree, center: Vector3, radius: float) -> void:
	for piece in tree.get_nodes_in_group(GROUP):
		if piece.global_position.distance_to(center) < radius:
			piece.remove_from_group(GROUP)
			piece.queue_free()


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
	var pieces: Array[Node] = parent.get_tree().get_nodes_in_group(GROUP)
	var piece: ScorchTrail = ScorchTrail.new()
	var basis: Basis = basis_along(normal, to - from)

	if pieces.size() >= MAX_PIECES:
		pieces[0].remove_from_group(GROUP)
		pieces[0].queue_free()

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
	var albedo: Image
	var emission: Image
	var normal: Image
	var noise: FastNoiseLite = FastNoiseLite.new()
	var ash_noise: FastNoiseLite = FastNoiseLite.new()
	var pixel_count: int = TEXTURE_SIZE.x * TEXTURE_SIZE.y

	if _albedo_texture != null:
		return

	albedo = Image.create_empty(TEXTURE_SIZE.x, TEXTURE_SIZE.y, false, Image.FORMAT_RGBA8)
	emission = Image.create_empty(TEXTURE_SIZE.x, TEXTURE_SIZE.y, false, Image.FORMAT_RGBA8)
	normal = Image.create_empty(TEXTURE_SIZE.x, TEXTURE_SIZE.y, false, Image.FORMAT_RGBA8)
	noise.seed = 11
	noise.frequency = 0.08
	noise.fractal_octaves = 3
	ash_noise.seed = 29
	ash_noise.frequency = 0.35

	for pixel_index in pixel_count:
		@warning_ignore("integer_division")
		var pixel: Vector2i = Vector2i(pixel_index % TEXTURE_SIZE.x, pixel_index / TEXTURE_SIZE.x)
		var grain: float = noise.get_noise_2d(pixel.x, pixel.y) * 0.5 + 0.5
		var signed_across: float = (pixel.x + 0.5) / TEXTURE_SIZE.x * 2.0 - 1.0
		var across: float = absf(signed_across)
		var reach: float = _rounded_reach(across, pixel.y) + (grain - 0.5) * 0.4
		var cover: float = 1.0 - smoothstep(0.86, 1.0, reach)
		var ember_grain: float = ash_noise.get_noise_2d(pixel.x * 0.35, pixel.y * 0.35) * 0.5 + 0.5
		var ember: float = (
			smoothstep(0.58, 0.68, ember_grain) * (1.0 - smoothstep(0.6, 0.85, across))
		)
		var ash_grain: float = ash_noise.get_noise_2d(pixel.x, pixel.y) * 0.5 + 0.5
		var speck: float = 0.4 if ash_grain > 0.62 else (-1.0 if ash_grain < 0.3 else 0.0)
		var side: float = across + (grain - 0.5) * 0.35

		albedo.set_pixelv(pixel, _char_color(side, cover, speck))
		emission.set_pixelv(pixel, ScorchMark.EMBER_COLOR * clampf(ember, 0.0, 1.0) * cover)
		normal.set_pixelv(pixel, _groove_normal(signed_across))

	_albedo_texture = ImageTexture.create_from_image(albedo)
	_emission_texture = ImageTexture.create_from_image(emission)
	_normal_texture = ImageTexture.create_from_image(normal)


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
	color = color.darkened(
		WALL_SHADE * smoothstep(0.35, 0.75, side) * (1.0 - smoothstep(0.8, 0.9, side))
	)
	color = color.lerp(LIP_COLOR, smoothstep(0.82, 0.92, side))
	color.a = cover

	return color


## Normal (codificada em cor) do sulco em U: fundo -(1 - x²)², paredes viradas para o meio e a
## beirada de terra levantada virada para fora.
static func _groove_normal(signed_across: float) -> Color:
	var wall: float = 4.0 * signed_across * (1.0 - signed_across * signed_across)
	var from_lip: float = (absf(signed_across) - 0.92) / 0.06
	var lip: float = (
		-0.25 * exp(-from_lip * from_lip) * 2.0 * from_lip / 0.06 * signf(signed_across)
	)
	var tilted: Vector3 = Vector3(-(wall + lip * 0.1) * GROOVE_SLOPE, 0.0, 1.0).normalized()

	return Color(tilted.x * 0.5 + 0.5, 0.5, tilted.z * 0.5 + 0.5)
