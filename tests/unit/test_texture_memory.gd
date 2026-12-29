extends GutTest
## As texturas do mundo entram comprimidas na placa de vídeo (BC7): sem isso
## as grandes ocupavam 2,1 GB dos 6 GB do notebook do dono (25/12). O importador do Godot traz
## uma textura nova sem compressão, então a próxima esquecida cai aqui.

const ART: String = "res://art"
## Só na tela, em duas dimensões: lá ela é vista ponto a ponto.
const FLAT: String = "res://art/ui/"
## Lado em pixels a partir do qual a textura pesa.
const LARGE: int = 512
const VRAM_COMPRESSED: int = 2
## Ficam como foram pintadas: o mapa se vê em duas dimensões, bem de perto; as flores não têm lado
## múltiplo de 4; as outras duas guardam uma conta em cada cor, e a compressão as mistura.
const KEPT_WHOLE: PackedStringArray = [
	"res://art/map/floor1.webp",
	"res://art/nature/Flowers.png",
	"res://art/westfold/T_westfold_iron_ORM.png",
	"res://art/wilds/T_GroundDetail.png",
]


func test_every_large_texture_is_compressed_on_the_card() -> void:
	var seen: int = 0
	var heavy: PackedStringArray = PackedStringArray()

	for path in _textures_in(ART):
		var settings: ConfigFile = _settings_of(path)

		if (
			path in KEPT_WHOLE
			or path.begins_with(FLAT)
			or settings.get_value("params", "compress/mode", -1) == -1
		):
			continue

		seen += 1

		if (
			settings.get_value("params", "compress/mode") != VRAM_COMPRESSED
			and _side(path) >= LARGE
		):
			heavy.append(path)

	assert_gt(seen, 100, "achou as texturas")
	assert_eq(heavy, PackedStringArray(), "Import > Compress > Mode: VRAM Compressed, High Quality")


func _settings_of(path: String) -> ConfigFile:
	var settings: ConfigFile = ConfigFile.new()

	settings.load(path + ".import")

	return settings


## De uma folha de quadros (Texture2DArray), o lado de um quadro.
func _side(path: String) -> int:
	var texture: Texture = load(path)

	if texture is TextureLayered:
		var frames: TextureLayered = texture

		return maxi(frames.get_width(), frames.get_height())

	var whole: Texture2D = texture

	return maxi(whole.get_width(), whole.get_height())


func _textures_in(folder: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()

	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in ["png", "jpg", "webp"]:
			found.append(folder.path_join(file))

	for inner in DirAccess.get_directories_at(folder):
		found.append_array(_textures_in(folder.path_join(inner)))

	return found
