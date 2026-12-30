class_name WornGround
extends RefCounted
## As clareiras de terra e areia no meio da relva dos campos abertos. De longe são elas que quebram
## o verde por igual; a relva não nasce no miolo delas.

const EARTH: Color = Color(0.7, 0.6, 0.4)
## Do ruído (0 a 1): onde a relva começa a rarear e onde já é só terra.
const RANGE: Vector2 = Vector2(0.36, 0.5)

static var _patches: FastNoiseLite = _make_patches()


## 0 na relva, 1 no miolo da terra nua.
static func share(x: float, z: float) -> float:
	return smoothstep(RANGE.x, RANGE.y, _patches.get_noise_2d(x, z * 1.5))


static func _make_patches() -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()

	noise.seed = 88
	noise.frequency = 0.016
	noise.fractal_octaves = 3

	return noise
