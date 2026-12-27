class_name RiverbankPaint
extends Resource
## Paleta de margem: trechos de areia clara alternam com argila úmida em manchas largas. Só é
## lida na montagem dos vértices, nas margens; nenhum sampler, textura ou passe novo na GPU.

@export var deposits: Noise
@export_color_no_alpha var damp_clay := Color(0.39, 0.43, 0.34)
@export_color_no_alpha var pale_sand := Color(0.72, 0.64, 0.46)


func blend_at(base: Color, x: float, z: float, shore: float) -> Color:
	var deposit: float = deposits.get_noise_2d(x, z) if deposits != null else 0.0
	var patch: float = smoothstep(-0.36, 0.40, deposit)
	var pigment: Color = damp_clay.lerp(pale_sand, patch)

	# O alfa não é opacidade: WET_SHORE, capim e miudezas leem a máscara antiga.
	pigment.a = 1.0

	return base.lerp(pigment, shore)
