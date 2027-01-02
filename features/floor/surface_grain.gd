class_name SurfaceGrain
extends RefCounted
## O grão das superfícies lisas das masmorras (ferro, pano, osso, ouro, esgoto): normal, aspereza e
## variação de cor tirados de um ruído que fecha nas bordas, já que essas peças não têm UV. É a
## regra dos gráficos do dono (nada de cor chapada). Números do Claude, o dono não escolheu.

const SIZE: int = 256
## Tipo de ruído, frequência, relevo, metros por repetição e o mínimo da cor e da aspereza (0 a 1).
const LOOKS: Dictionary[String, Array] = {
	"iron": [FastNoiseLite.TYPE_CELLULAR, 0.05, 3.0, 0.6, 0.7, 0.6],
	"gold": [FastNoiseLite.TYPE_CELLULAR, 0.03, 1.5, 0.5, 0.8, 0.55],
	"gilt": [FastNoiseLite.TYPE_CELLULAR, 0.03, 0.9, 0.5, 0.84, 0.6],
	"bronze": [FastNoiseLite.TYPE_SIMPLEX, 0.045, 1.4, 0.7, 0.66, 0.6],
	"cloth": [FastNoiseLite.TYPE_SIMPLEX, 0.18, 4.0, 0.35, 0.72, 0.9],
	"canvas": [FastNoiseLite.TYPE_SIMPLEX, 0.14, 4.0, 0.45, 0.75, 0.9],
	"bone": [FastNoiseLite.TYPE_SIMPLEX, 0.05, 2.5, 0.3, 0.7, 0.75],
	"grass": [FastNoiseLite.TYPE_SIMPLEX, 0.09, 2.5, 0.4, 0.65, 0.85],
	"dark": [FastNoiseLite.TYPE_SIMPLEX, 0.03, 2.0, 1.0, 0.6, 0.9],
	"sewage": [FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.02, 1.2, 2.4, 0.7, 0.5],
	# Neve socada pelo vento: ondas largas e grão miúdo por cima.
	"frost": [FastNoiseLite.TYPE_SIMPLEX, 0.035, 5.0, 1.3, 0.62, 0.85],
	# Gelo de queda: placas e veios.
	"ice": [FastNoiseLite.TYPE_CELLULAR, 0.022, 2.6, 1.5, 0.6, 0.35],
	"rust": [FastNoiseLite.TYPE_SIMPLEX, 0.09, 4.0, 0.5, 0.55, 0.8],
	"ember": [FastNoiseLite.TYPE_CELLULAR, 0.06, 5.0, 0.4, 0.5, 0.8],
	"crystal": [FastNoiseLite.TYPE_CELLULAR, 0.02, 3.0, 0.5, 0.8, 0.4],
	# Só a aspereza: a madeira já tem cor e relevo.
	"wood": [FastNoiseLite.TYPE_SIMPLEX, 0.06, 1.0, 1.0, 1.0, 0.72],
}

static var _by_key: Dictionary[String, NoiseTexture2D] = {}


## Veste material com o grão de slot; o que ele não tem de textura passa a vir do ruído.
static func put_on(material: StandardMaterial3D, slot: String) -> void:
	var look: Array = LOOKS[slot]

	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE / float(look[3])
	material.albedo_texture = _shades(slot, look[4])
	material.normal_enabled = true
	material.normal_texture = _relief(slot)
	put_roughness_on(material, slot)


static func put_roughness_on(material: StandardMaterial3D, slot: String) -> void:
	material.roughness_texture = _shades(slot, LOOKS[slot][5])
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE


static func _relief(slot: String) -> NoiseTexture2D:
	var key: String = slot + "_relief"

	if not _by_key.has(key):
		_by_key[key] = _noise(slot)
		_by_key[key].as_normal_map = true
		_by_key[key].bump_strength = LOOKS[slot][2]

	return _by_key[key]


## Cinzas de lowest a branco, para multiplicar a cor ou a aspereza.
static func _shades(slot: String, lowest: float) -> NoiseTexture2D:
	var key: String = "%s_%.2f" % [slot, lowest]

	if not _by_key.has(key):
		_by_key[key] = _noise(slot)
		_by_key[key].color_ramp = Gradient.new()
		_by_key[key].color_ramp.set_color(0, Color(lowest, lowest, lowest))
		_by_key[key].color_ramp.set_color(1, Color.WHITE)

	return _by_key[key]


static func _noise(slot: String) -> NoiseTexture2D:
	var texture: NoiseTexture2D = NoiseTexture2D.new()
	var noise: FastNoiseLite = FastNoiseLite.new()

	noise.noise_type = LOOKS[slot][0]
	noise.frequency = LOOKS[slot][1]
	texture.width = SIZE
	texture.height = SIZE
	texture.seamless = true
	texture.noise = noise

	return texture
