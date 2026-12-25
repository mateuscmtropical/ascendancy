class_name BeaconGlow
extends Node3D
## O fogo grande de um farol: a chama das fogueiras (WildsCampFire) em tamanho maior e um clarão que
## se vê de longe, só quando a luz dele está acesa. Números do Claude.

const FLAME_SCALE: float = 2.4
const HALO: float = 13.0
const COLOR: Color = Color(1.0, 0.55, 0.2)
const STRENGTH: float = 1.6
## Tremor do clarão: quanto e a que ritmos.
const FLICKER: float = 0.12
const RHYTHM: Vector2 = Vector2(6.1, 10.7)

var _lamp: OmniLight3D
var _halo: MeshInstance3D = MeshInstance3D.new()
var _seconds: float = 0.0


## lamp: a luz que o anoitecer acende (LampRow).
func _init(lamp: OmniLight3D) -> void:
	var fire: WildsCampFire = WildsCampFire.new()
	var quad: QuadMesh = QuadMesh.new()

	name = "BeaconGlow"
	_lamp = lamp
	fire.scale = Vector3.ONE * FLAME_SCALE
	fire.position.y = -0.7
	add_child(fire)
	quad.size = Vector2.ONE * HALO
	quad.material = _shine()
	_halo.mesh = quad
	_halo.position.y = 1.2
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.visible = false
	add_child(_halo)


func _process(delta: float) -> void:
	_halo.visible = _lamp.visible

	if _halo.visible:
		_seconds += delta
		_halo.scale = (
			Vector3.ONE * (1.0 + FLICKER * sin(_seconds * RHYTHM.x) * sin(_seconds * RHYTHM.y))
		)


static func _shine() -> StandardMaterial3D:
	var look: StandardMaterial3D = StandardMaterial3D.new()
	var fade: GradientTexture2D = GradientTexture2D.new()

	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0, 0.1, 0.35, 1.0])
	fade.gradient.colors = PackedColorArray(
		[
			Color.WHITE,
			Color(1.0, 1.0, 1.0, 0.3),
			Color(1.0, 1.0, 1.0, 0.07),
			Color(1.0, 1.0, 1.0, 0.0),
		]
	)
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	look.billboard_keep_scale = true
	look.disable_fog = true
	look.albedo_texture = fade
	look.albedo_color = Color(COLOR.r * STRENGTH, COLOR.g * STRENGTH, COLOR.b * STRENGTH, 0.8)

	return look
