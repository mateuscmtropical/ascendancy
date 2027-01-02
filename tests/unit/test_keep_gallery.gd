extends GutTest
## A galeria de arte da masmorra fechada (item 41 do dono, 01/01: "não entendi direito o que são
## esses muros [...] Nessa sala talvez seja interessante uma galeria de arte, tipo museu, uma
## coleção de um nobre"). O que está no meio dela esconde o herói das arqueiras, como os muros
## escondiam, e não prende quem o caça.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEDGER: String = "user://test_keep_gallery_progress.cfg"
const KIT: String = "res://art/dungeons/gallery_kit.glb"
const GATE: Vector3 = Vector3(-3898.0, 29.6, 4315.5)
const ROOM: String = "Long gallery"
const STEP: float = 1.0 / 60.0
const WORLD: int = 1
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
## O que saiu dela.
const GONE: Array[String] = ["halls_breastwork", "trap_bolt", "sworn_rack"]
## O que está no meio do piso e quanto cada um tem do meio à beira (m), pelo lado mais largo.
const STANDS: Dictionary[String, float] = {
	"gallery_roc": 2.25,
	"gallery_knight": 1.25,
	"gallery_mage": 1.25,
	"gallery_wolf": 1.25,
	"gallery_case_blades": 1.1,
	"gallery_case_crown": 0.72,
}
const SEATS: Array[String] = ["gallery_bench", "gallery_easel"]
const FLAMES: Array[String] = ["hall_brazier", "hall_torch", "halls_corona"]
## Os olhos da arqueira e o peito do herói agachado atrás de alguma coisa.
const EYES: float = 1.5
const CHEST: float = 1.0
const BEHIND: float = 0.5
## De que distância do meio da peça a armadura sai, e a que chega do herói, do outro lado.
const APART: float = 2.4
const AT_HIM: float = 2.4
const LONGEST: float = 7.0
## A quanto (m) uma explosão a joga.
const THROWN: float = 1.6
## E em quanto tempo (s) as arqueiras têm de achar quem se escondeu delas.
const UNTIL_FOUND: float = 30.0

var _halls: KeepHalls
var _hero: PlayerController
var _combat: PlayerCombat
var _usual_ledger: String


func before_all() -> void:
	_usual_ledger = BossLedger.path
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)
	_hero = PLAYER_SCENE.instantiate()
	add_child(_hero)
	_hero.set_physics_process(false)
	_combat = _hero.get_node(^"PlayerCombat")
	_halls = KeepHalls.raise()
	add_child(_halls)
	_halls.global_position = GATE + Vector3.DOWN * KeepDoor.DEPTH
	_halls.doorstep = GATE
	_halls.take_in(_hero, null)
	await wait_physics_frames(2)


func after_all() -> void:
	_halls.free()
	_hero.free()
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = _usual_ledger


func after_each() -> void:
	_halls.guards[ROOM].dismiss()


func test_the_collection_took_the_place_of_the_low_walls() -> void:
	var shown: Array = (HallsPlan.pieces_of(ROOM) + HallsDressing.pieces_of(ROOM)).map(
		func(piece: Array) -> String: return piece[0]
	)

	for piece in GONE:
		assert_does_not_have(shown, piece)

	for piece: String in DungeonKit.of(KIT)._meshes:
		assert_has(shown, piece, "nothing of the collection is left in the cellar")


## Tela sem a folha das pinturas sai branca, e um canto fora da folha pega o quadro do lado.
func test_every_canvas_has_its_painting() -> void:
	for piece in ["gallery_west", "gallery_east", "gallery_south", "gallery_lake", "gallery_easel"]:
		var mesh: Mesh = DungeonKit.of(KIT).mesh_of(piece)
		var canvases: Array = range(mesh.get_surface_count()).filter(_is_canvas.bind(mesh))

		assert_eq(canvases.size(), 1, piece)

		for surface: int in canvases:
			var paint: ShaderMaterial = mesh.surface_get_material(surface)
			var spots: PackedVector2Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]
			var within: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)

			assert_eq(paint.get_shader_parameter(&"paintings"), DungeonSurfaces.PAINTINGS, piece)
			assert_true(
				Array(spots).all(func(at: Vector2) -> bool: return within.has_point(at)), piece
			)


func test_behind_each_of_them_no_archer_sees_him() -> void:
	var archers: Array = _listed(ArmorTactics.ARCHER)

	assert_eq(archers.size(), 3)

	for listed: Array in archers:
		var eye: Vector3 = _spot(listed[3], EYES)

		for piece in STANDS:
			var middle: Vector2 = _where(piece)
			var away: Vector2 = (middle - (listed[3] as Vector2)).normalized()
			var chest: Vector3 = _spot(middle + away * (STANDS[piece] + BEHIND), CHEST)

			assert_false(_hit(eye, chest).is_empty(), "%s from %s" % [piece, listed[3]])


## A menos de 5,5 m, mas com a ave no meio, ela ainda precisa contornar a peça para atirar.
func test_gallery_archer_does_not_flee_from_a_hidden_hero() -> void:
	var band: HallGuards = _halls.guards[ROOM]
	var middle: Vector2 = _where("gallery_roc")
	var archer: Creature

	band.dismiss()
	band._raise_one(_listed(ArmorTactics.ARCHER)[0])
	archer = band.band()[0]
	archer.set_physics_process(false)
	await wait_physics_frames(1)
	archer.tactics.post.wait(ArmorPost.WAITS_SECONDS + STEP, archer, true)
	archer.global_position = _spot(middle + Vector2.UP * 2.65, 0.0)
	_hero.global_position = _spot(middle + Vector2.DOWN * (STANDS["gallery_roc"] + BEHIND), 0.05)
	assert_lt(_gap(archer), ArmorSkirmish.FLEES_FROM[ArmorTactics.ARCHER])
	assert_false(ArmorTactics.sees(archer))
	archer.tactics._skirmish.move(STEP, archer)
	assert_false(archer.tactics._skirmish.is_fleeing())

	_hero.global_position = _spot(middle + Vector2.UP * 6.0, 0.05)
	assert_true(ArmorTactics.sees(archer))
	archer.tactics._skirmish.move(STEP, archer)
	assert_true(archer.tactics._skirmish.is_fleeing())


func test_gallery_archer_pacing_the_same_ground_still_gives_up() -> void:
	var band: HallGuards = _halls.guards[ROOM]
	var middle: Vector2 = _where("gallery_roc")
	var archer: Creature
	var half: float = ArmorTactics.LOSE_SECONDS / 2.0

	band.dismiss()
	band._raise_one(_listed(ArmorTactics.ARCHER)[0])
	archer = band.band()[0]
	archer.set_physics_process(false)
	await wait_physics_frames(1)
	_hero.global_position = _spot(middle + Vector2.DOWN * (STANDS["gallery_roc"] + BEHIND), 0.05)
	archer.global_position = _spot(middle + Vector2.UP * 6.0, 0.0)
	assert_false(archer.tactics.has_lost(half, archer))
	archer.global_position.z += 2.0
	assert_false(archer.tactics.has_lost(STEP, archer))
	archer.global_position.z -= 2.0
	assert_false(archer.tactics.has_lost(half, archer))
	archer.global_position.z += 2.0
	assert_true(archer.tactics.has_lost(half, archer))


## Com o relógio da caça correndo de verdade, ela não pode desistir no meio da descida.
func test_gallery_archers_reach_cover_before_giving_up() -> void:
	# Recuos longos que antes deixavam o herói ileso por 30 s mesmo com a caça renovada.
	const SEEDS := [24589, 59813, 64208]
	var band: HallGuards = _halls.guards[ROOM]
	var middle: Vector2 = _where("gallery_roc")

	band.dismiss()
	_listed(ArmorTactics.ARCHER).map(band._raise_one)
	await wait_physics_frames(2)
	_hero.global_position = _spot(middle + Vector2.DOWN * (STANDS["gallery_roc"] + BEHIND), 0.05)
	_combat.vitals.refill()

	for i in band.band().size():
		var archer: Creature = band.band()[i]

		archer.seed_random(SEEDS[i])
		archer.alert()

	for frame in roundi(UNTIL_FOUND / STEP):
		await get_tree().physics_frame

		if _combat.vitals.value(HEALTH) < _combat.vitals.maximum(HEALTH):
			gut.p("first hit in %.1f s" % ((frame + 1) * STEP))
			break

	assert_lt(_combat.vitals.value(HEALTH), _combat.vitals.maximum(HEALTH))


## Escondido, mas não a salvo: quem o perde de vista desce do patamar e dá a volta até vê-lo.
func test_behind_the_great_bird_the_archers_come_for_him() -> void:
	var band: HallGuards = _halls.guards[ROOM]
	var middle: Vector2 = _where("gallery_roc")
	var seconds: float = 0.0
	var hurt: float = 0.0

	band.dismiss()
	_listed(ArmorTactics.ARCHER).map(band._raise_one)
	await wait_physics_frames(2)
	_hero.global_position = _spot(middle + Vector2.DOWN * (STANDS["gallery_roc"] + BEHIND), 0.05)
	_combat.vitals.refill()
	band.band().map(func(armor: Creature) -> void: armor.alert())

	while hurt <= 0.0 and seconds < UNTIL_FOUND:
		await get_tree().physics_frame
		band.band().map(func(armor: Creature) -> void: armor.tactics._lost_share = 0.0)
		hurt = _combat.vitals.maximum(HEALTH) - _combat.vitals.value(HEALTH)
		seconds += STEP

	gut.p("they found him in %.1f s" % seconds)
	assert_gt(hurt, 0.0)


## Elas vão em linha reta até ele, sem malha de navegação: o que estiver no caminho tem de ser
## redondo ou estreito para escorregarem em volta.
func test_nothing_in_the_middle_holds_an_armor() -> void:
	var listed: Array = _listed(ArmorTactics.WARRIOR)[0]
	var slow: Array = []

	for piece in STANDS.keys() + SEATS:
		var middle: Vector2 = _where(piece)
		var far: float = STANDS.get(piece, 1.0) + APART

		for side: Vector2 in [Vector2.DOWN, Vector2.RIGHT]:
			var seconds: float = await _chase(listed, middle - side * far, middle + side * far)

			if seconds > LONGEST:
				slow.append([piece, side])

	assert_eq(slow, [])


## A explosão do herói jogava o guerreiro para dentro do pedestal da estátua, e dali ele lutava com
## o corpo enfiado nela.
func test_no_push_leaves_an_armor_inside_what_stands_there() -> void:
	var band: HallGuards = _halls.guards[ROOM]
	var inside: Array = []
	var armor: Creature

	band.dismiss()
	band._raise_one(_listed(ArmorTactics.WARRIOR)[0])
	armor = band.band()[0]
	armor.set_physics_process(false)
	await wait_physics_frames(1)

	for piece in STANDS:
		for side in 8:
			var away: Vector2 = Vector2.RIGHT.rotated(side * TAU / 8.0)
			var spot: Vector2 = _where(piece) + away * (STANDS[piece] + BEHIND)

			armor.global_position = _spot(spot, 0.0)
			armor.global_position += armor._body.slid(Vector3(-away.x, 0.0, -away.y) * THROWN)

			if _is_inside(armor):
				inside.append([piece, side])

	assert_eq(inside, [])


## Nenhum quadro gasta lâmpada: a luz das velas deles está na tela e no claro da parede.
func test_the_pictures_take_no_light_from_the_game() -> void:
	var flames: Array = HallsDressing.pieces_of(ROOM).filter(
		func(piece: Array) -> bool: return piece[0] in FLAMES
	)
	var lamps: Array = _halls.rooms[ROOM].find_children("*", "OmniLight3D", true, false)

	assert_eq(lamps.size(), flames.size())


## Quantos segundos o guerreiro leva de from até o herói em to.
func _chase(listed: Array, from: Vector2, to: Vector2) -> float:
	var band: HallGuards = _halls.guards[ROOM]
	var seconds: float = 0.0
	var armor: Creature

	band.dismiss()
	band._raise_one(listed)
	armor = band.band()[0]
	await wait_physics_frames(1)
	armor.global_position = _spot(_within(from), 0.0)
	_hero.global_position = _spot(_within(to), 0.05)
	armor.seed_random(3)
	armor.alert()

	while _gap(armor) > AT_HIM and seconds <= LONGEST:
		await get_tree().physics_frame
		armor.tactics._lost_share = 0.0
		_combat.vitals.refill()
		seconds += STEP

	return seconds


## O ponto do piso de baixo mais perto deste, longe das paredes e da escada.
static func _within(at: Vector2) -> Vector2:
	return at.clamp(Vector2(81.6, 27.5), Vector2(102.4, 70.4))


func _gap(armor: Creature) -> float:
	var away: Vector3 = armor.global_position - _hero.global_position

	return Vector2(away.x, away.z).length()


func _is_inside(armor: Creature) -> bool:
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()

	query.position = armor.global_position + Vector3.UP * BEHIND
	query.collision_mask = WORLD

	return not _halls.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()


static func _listed(role: String) -> Array:
	return HallsDressing.guards_of(ROOM).filter(func(one: Array) -> bool: return one[1] == role)


static func _where(piece: String) -> Vector2:
	var found: Array = HallsDressing.pieces_of(ROOM).filter(
		func(one: Array) -> bool: return one[0] == piece
	)
	var at: Vector3 = (found[0][1] as Transform3D).origin

	return Vector2(at.x, at.z)


static func _is_canvas(surface: int, mesh: Mesh) -> bool:
	var material: ShaderMaterial = mesh.surface_get_material(surface) as ShaderMaterial

	return material != null and material.shader == DungeonSurfaces.CANVAS_SHADER


func _spot(at: Vector2, lift: float) -> Vector3:
	return _halls.to_global(Vector3(at.x, HallsGround.height_at(at.x, at.y) + lift, at.y))


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return _halls.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, WORLD)
	)
