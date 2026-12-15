class_name ScorchMark
extends Decal
## Mancha de queimado que um fogo de magia deixa em qualquer superfície que não seja chão de
## cratera (parede, calçada da vila, tronco): carvão escuro de borda roída e, por cima, um anel de
## brasa que nasce aceso e esfria em poucos segundos. Depois de LINGER_SECONDS a mancha apaga e
## sai sozinha. Só cosmético. As texturas são feitas uma vez (ruído + queda radial) e
## compartilhadas por todas as manchas; no máximo MAX_MARKS na cena, a mais velha sai primeiro.

const GROUP: StringName = &"scorch_marks"
const MAX_MARKS: int = 12
## Lado da mancha pelo raio do estouro, e fundura da projeção (pega a superfície e o relevo dela).
const SIZE_SHARE: float = 1.8
const DEPTH_SHARE: float = 0.8
const MIN_DEPTH: float = 0.6
## Brilho da brasa logo depois do estouro, quanto ela demora a esfriar e quanto a mancha fica.
const GLOW_ENERGY: float = 3.0
const GLOW_SECONDS: float = 5.0
## Claude's numbers, owner did not choose: the review found the old 30 s mark read as a sticker
## left on the ground; it now starts fading at 10 s and is gone by 15 s.
const LINGER_SECONDS: float = 10.0
const FADE_SECONDS: float = 5.0
## Lado das texturas geradas, em pixels.
const TEXTURE_SIZE: int = 128
const CHAR_COLOR: Color = Color(0.09, 0.06, 0.07)
const SOOT_COLOR: Color = Color(0.22, 0.14, 0.13)
const EMBER_COLOR: Color = Color(1.0, 0.42, 0.1)

static var _albedo_texture: ImageTexture
static var _emission_texture: ImageTexture
## Imagens já assadas em segundo plano (OwnThreads), à espera de virar ImageTexture na thread
## principal (RenderingServer não aceita criação de textura fora dela).
static var _baked_images: Array[Image] = []
static var _bake_task: int = -1


func _init() -> void:
	normal_fade = 0.35
	upper_fade = 0.2
	lower_fade = 0.2
	distance_fade_enabled = true
	distance_fade_begin = 70.0
	distance_fade_length = 20.0
	cull_mask = 1
	_build_textures()
	texture_albedo = _albedo_texture
	texture_emission = _emission_texture
	emission_energy = 0.0
	add_to_group(GROUP)
	add_to_group(Destruction.RESTORABLE_GROUP)


## Começa a gerar as texturas em segundo plano (OwnThreads) para a primeira mancha não travar a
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


## Diz se as duas texturas já estão prontas para uso imediato.
static func are_textures_ready() -> bool:
	return _albedo_texture != null


## Lado da mancha para um estouro desse raio.
static func size_for(radius: float) -> Vector3:
	var side: float = radius * SIZE_SHARE

	return Vector3(side, maxf(radius * DEPTH_SHARE, MIN_DEPTH), side)


## Base do decal com o Y ao longo da normal (o decal projeta em -Y, para dentro da superfície) e
## o giro spin em volta dela, para as manchas não saírem todas iguais.
static func basis_for(normal: Vector3, spin: float) -> Basis:
	var up: Vector3 = normal.normalized()
	var helper: Vector3 = Vector3.RIGHT if absf(up.dot(Vector3.UP)) > 0.9 else Vector3.UP
	var side: Vector3 = helper.cross(up).normalized()
	var forward: Vector3 = side.cross(up)

	return Basis(side, up, forward).rotated(up, spin)


## Brilho da brasa age_seconds depois do estouro (esfria depressa no começo).
static func glow_for(age_seconds: float) -> float:
	var left: float = 1.0 - clampf(age_seconds / GLOW_SECONDS, 0.0, 1.0)

	return GLOW_ENERGY * left * left


## Põe uma mancha nova filha de parent em point, deitada na superfície de normal, do tamanho de
## um estouro de radius; tira a mais velha se já houver MAX_MARKS.
static func place(parent: Node, point: Vector3, normal: Vector3, radius: float) -> ScorchMark:
	var marks: Array[Node] = parent.get_tree().get_nodes_in_group(GROUP)
	var mark: ScorchMark = ScorchMark.new()
	var spin: float = randf() * TAU

	if marks.size() >= MAX_MARKS:
		marks[0].remove_from_group(GROUP)
		marks[0].queue_free()

	parent.add_child(mark)
	mark.global_transform = Transform3D(basis_for(normal, spin), point)
	mark.size = size_for(radius)
	mark.burn()

	return mark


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


## Carvão: queda radial com a borda roída por ruído; brasa: anel no meio do carvão, salpicado.
static func _build_textures() -> void:
	if _albedo_texture != null:
		return

	finish_prepare()

	if _albedo_texture != null:
		return

	_bake_all_images()
	_upload_baked_images()


## Gera as duas imagens na CPU (pode rodar em OwnThreads: só usa Image e FastNoiseLite).
static func _bake_all_images() -> void:
	_baked_images = _bake_images()


## Sobe as imagens já assadas para a placa; só roda na thread principal.
static func _upload_baked_images() -> void:
	_albedo_texture = ImageTexture.create_from_image(_baked_images[0])
	_emission_texture = ImageTexture.create_from_image(_baked_images[1])
	_baked_images.clear()


static func _bake_images() -> Array[Image]:
	var albedo: Image = Image.create_empty(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var emission: Image = Image.create_empty(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var noise: FastNoiseLite = FastNoiseLite.new()
	var pixel_count: int = TEXTURE_SIZE * TEXTURE_SIZE

	noise.seed = 7
	noise.frequency = 0.06
	noise.fractal_octaves = 3

	for pixel_index in pixel_count:
		@warning_ignore("integer_division")
		var pixel: Vector2i = Vector2i(pixel_index % TEXTURE_SIZE, pixel_index / TEXTURE_SIZE)
		var grain: float = noise.get_noise_2d(pixel.x, pixel.y) * 0.5 + 0.5
		var reach: float = _reach_of(pixel) + (grain - 0.5) * 0.35
		# Wide soft falloff: the edge melts into the ground instead of a cut-out outline.
		var cover: float = pow(1.0 - smoothstep(0.25, 1.0, reach), 1.5)
		var ember: float = smoothstep(0.62, 0.82, grain) * (1.0 - absf(reach - 0.45) / 0.3)

		albedo.set_pixelv(pixel, _char_color(reach, cover))
		emission.set_pixelv(pixel, EMBER_COLOR * clampf(ember, 0.0, 1.0) * cover)

	return [albedo, emission]


## Distância do pixel ao meio da textura, 0 no meio e 1 na borda.
static func _reach_of(pixel: Vector2i) -> float:
	var half: float = TEXTURE_SIZE * 0.5
	var offset: Vector2 = (Vector2(pixel) + Vector2.ONE * 0.5 - Vector2.ONE * half) / half

	return offset.length()


static func _char_color(reach: float, cover: float) -> Color:
	var color: Color = CHAR_COLOR.lerp(SOOT_COLOR, smoothstep(0.2, 0.8, reach))

	color.a = cover * 0.85

	return color
