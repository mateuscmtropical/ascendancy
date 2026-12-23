class_name HavenLamps
extends LampRow
## A luz dos postes das duas avenidas de Glasshaven (WildsHavenPlan.avenue_lamps). Acendem uma
## depois da outra, como as lanternas da rua feita à mão, e só pesam perto de quem olha.
## Números do Claude; o dono não escolheu nenhum.

const LIGHT: Color = Color(1.0, 0.72, 0.4)
const ENERGY: float = 2.4
const REACH: float = 13.0
const DECAY: float = 0.9
## Do chão ao meio da lanterna do poste.
const LANTERN: float = 3.55
const FADE_BEGIN: float = 60.0
const FADE_LENGTH: float = 20.0


## origin: onde fica no mundo o nó que recebe a fileira.
static func of(place: WildsPlace, origin: Vector3, day_night: DayNightCycle) -> HavenLamps:
	var lamps: Array[OmniLight3D] = []

	for spot in WildsHavenPlan.of(place).avenue_lamps:
		var lamp: OmniLight3D = OmniLight3D.new()

		lamp.position = (
			Vector3(spot.x, place.floor_at(spot.x, spot.y) + LANTERN, spot.y) - origin
		)
		lamp.light_color = LIGHT
		lamp.light_energy = ENERGY
		lamp.omni_range = REACH
		lamp.omni_attenuation = DECAY
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = FADE_BEGIN
		lamp.distance_fade_length = FADE_LENGTH
		lamps.append(lamp)

	return HavenLamps.new(lamps, day_night)
