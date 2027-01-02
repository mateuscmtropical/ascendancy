extends GutTest
## O fogo da Explosão visto de perto, dentro de um salão (HallBlast), e a fumaça da bola de fogo que
## passa pela câmera.

const SCENE: PackedScene = preload("res://features/destruction/hall_blast.tscn")
const SMOKE: Shader = preload("res://art/shaders/smoke_puff.gdshader")
## O salão mais baixo dos que têm luta.
const ROOF: float = 14.0
const FRAME: float = 1.0 / 60.0

var _blast: HallBlast


func before_each() -> void:
	_blast = SCENE.instantiate()
	add_child_autofree(_blast)


func after_each() -> void:
	get_tree().call_group(ScorchMark.GROUP, &"queue_free")


## Quem conjura fica a ROOM_NEAREST do alvo: nem a bola mais aberta chega nele, e nenhuma nasce
## acima da abóbada.
func test_the_fire_stays_short_of_the_caster_and_under_the_vault() -> void:
	for place: Vector4 in HallBlast.BALLS:
		var widest: float = place.w * HallBlast.SWELL
		var reach: float = Vector2(place.x, place.z).length() + widest

		assert_lt(reach, ExplosionSpell.ROOM_NEAREST, str(place))
		assert_lt(place.y + place.w, ROOF, str(place))


## Uma puxa a outra: a do meio estoura primeiro e as outras em volta, cada uma no seu tempo.
func test_the_balls_burst_one_after_the_other() -> void:
	_blast.play()
	await wait_physics_frames(2)
	assert_true(_blast._balls[0].visible, "the big one first")
	assert_false(_blast._balls[-1].visible)
	assert_true(_blast._light.visible)

	await wait_seconds(HallBlast.CHAIN_SECONDS * HallBlast.BALLS.size())
	assert_true(_blast._balls[-1].visible)
	assert_almost_eq(_blast._balls[0].scale.x, HallBlast.BALLS[0].w, 0.5, "open all the way")


## O fogo fica com a maior parte da vida da bola; a fumaça, que tapa quem ainda luta, com menos de
## um segundo. Depois de SECONDS nada está aceso.
func test_the_smoke_is_short_and_nothing_is_left() -> void:
	var big: float = HallBlast.BALLS[0].w
	var life: float = HallBlast.life_of(big)
	var seconds: float = 0.0

	while float(_age_of(0)) < HallBlast.BREAK_AGE:
		seconds += FRAME
		_blast._shape(seconds, 0)

	assert_gt(seconds, life * 0.5, "the fire has most of it")
	assert_lt(life - seconds, 1.2, "the smoke goes away soon")

	_blast.play()
	await wait_seconds(HallBlast.SECONDS)

	for part: Node3D in _blast._balls + [_blast._light, _blast._ring]:
		assert_false(part.visible, part.name)


## A mancha do piso é um decalque de caixa alta: pintava de carvão, com um corte reto, o fogo que
## passa por dentro dela.
func test_the_scorch_on_the_floor_never_paints_the_fire() -> void:
	var scorch: ScorchMark = autofree(ScorchMark.new())

	for ball: MeshInstance3D in _blast._balls:
		assert_eq(ball.layers & scorch.cull_mask, 0)


## Um novelo inteiro com a câmera dentro cobria a tela de preto por quase um segundo. Dentro dele
## não sobra nada; a 20 m, a distância de uma luta a céu aberto, o da bola de nível III está
## inteiro.
func test_the_smoke_of_the_fireball_never_blacks_out_the_view() -> void:
	var near: Vector2 = _near_fade()
	var ball: float = FireballLevels.table().burst_radius[2]
	var widest_half: float = ball * Fireball.SMOKE_SIZE_SHARE * 1.8 * 0.5

	assert_gt(near.x, 1.0, "gone before the camera is inside")
	assert_lt(near.y * widest_half, 20.0, "whole in the open")


func _age_of(index: int) -> Variant:
	var age: Variant = _blast._balls[index].get_instance_shader_parameter(&"age")

	return age if age != null else 0.0


func _near_fade() -> Vector2:
	var found: RegExMatch = (
		RegEx.create_from_string("near_fade = vec2\\(([\\d.]+), ([\\d.]+)\\)").search(SMOKE.code)
	)

	assert_not_null(found, "the smoke knows how close the camera is")

	return Vector2(found.get_string(1).to_float(), found.get_string(2).to_float())
