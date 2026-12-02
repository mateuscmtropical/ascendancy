class_name WildsFlowerFields
extends RefCounted
## Onde nascem as flores silvestres do mundo gerado: manchas de uma cor (ou mistas) e margaridas
## soltas, só pela semente. A grama de perto (WildsGrass) e a de longe (WildsFarGrass) consultam o
## mesmo mapa, então um campo de papoulas é vermelho a qualquer distância.

## Campos de flores silvestres: manchas grandes de papoulas vermelhas, centáureas azuis, violetas
## e prados mistos (papoula + centáurea + margarida), além de margaridas esparsas.
enum FieldKind { POPPY, CORNFLOWER, VIOLET, MIXED }

const DAISY_SHARE: float = 0.018
## Manchas largas de campos de flores silvestres (~30 a 50 m), não ruído uniforme.
const PATCH_FREQUENCY: float = 1.0 / 34.0
const PATCH_THRESHOLD: float = 0.16
const PATCH_CORE_THRESHOLD: float = 0.44
const PATCH_MIN_SHARE: float = 0.14
const PATCH_MAX_SHARE: float = 0.36
const PATCH_COLOR_FREQUENCY: float = 1.0 / 95.0
## Códigos de flor (GrassCover.flower_code): 1 margarida, 2 centáurea azul, 3 violeta, 4 papoula.
const DAISY_KIND: int = 1
const CORNFLOWER_KIND: int = 2
const VIOLET_KIND: int = 3
const POPPY_KIND: int = 4
## Limiares do ruído de tipo de campo: papoula (~31%), centáurea (~32%), misto (~22%),
## violeta (~15%).
const POPPY_FIELD_MAX: float = -0.14
const CORNFLOWER_FIELD_MAX: float = 0.1
const MIXED_FIELD_MAX: float = 0.28
const PURE_FIELD_KINDS: Dictionary[FieldKind, int] = {
	FieldKind.POPPY: POPPY_KIND,
	FieldKind.CORNFLOWER: CORNFLOWER_KIND,
	FieldKind.VIOLET: VIOLET_KIND,
}

var _patch_noise: FastNoiseLite = FastNoiseLite.new()
var _color_noise: FastNoiseLite = FastNoiseLite.new()


func _init(world_seed: int) -> void:
	_patch_noise.seed = world_seed
	_patch_noise.frequency = PATCH_FREQUENCY
	_color_noise.seed = world_seed + 1
	_color_noise.frequency = PATCH_COLOR_FREQUENCY


## Tipo de campo de flores silvestres na região (papoula, centáurea, violeta ou prado misto).
func field_kind_at(x: float, z: float) -> FieldKind:
	var pick: float = _color_noise.get_noise_2d(x, z)

	if pick < POPPY_FIELD_MAX:
		return FieldKind.POPPY

	if pick < CORNFLOWER_FIELD_MAX:
		return FieldKind.CORNFLOWER

	if pick < MIXED_FIELD_MAX:
		return FieldKind.MIXED

	return FieldKind.VIOLET


## Verdadeiro dentro do miolo de uma mancha de flores silvestres (usado pela vista closeup).
func is_in_flower_patch(x: float, z: float) -> bool:
	return _patch_noise.get_noise_2d(x, z) > PATCH_THRESHOLD + 0.1


## Que parte dos tufos tem a flor do campo no ponto: 0 fora das manchas.
func patch_share_at(x: float, z: float) -> float:
	var patch: float = _patch_noise.get_noise_2d(x, z)

	if patch <= PATCH_THRESHOLD:
		return 0.0

	return lerpf(
		PATCH_MIN_SHARE, PATCH_MAX_SHARE, smoothstep(PATCH_THRESHOLD, PATCH_CORE_THRESHOLD, patch)
	)


## Cor de flor do tufo no ponto: 0 sem flor, senão o código do GrassCover.
func flower_at(x: float, z: float, draw: float) -> float:
	var share: float = patch_share_at(x, z)

	if draw < share:
		var sub_draw: float = draw / maxf(share, 0.001)

		return GrassCover.flower_code(_flower_kind_in_field(field_kind_at(x, z), sub_draw))

	if draw > 1.0 - DAISY_SHARE:
		return GrassCover.flower_code(DAISY_KIND)

	return 0.0


func _flower_kind_in_field(field_kind: FieldKind, sub_draw: float) -> int:
	if field_kind == FieldKind.MIXED:
		if sub_draw < 0.42:
			return POPPY_KIND

		if sub_draw < 0.8:
			return CORNFLOWER_KIND

		return DAISY_KIND

	if sub_draw > 0.88:
		return DAISY_KIND

	return PURE_FIELD_KINDS[field_kind]
