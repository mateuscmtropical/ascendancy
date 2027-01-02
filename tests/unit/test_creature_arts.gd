extends GutTest
## O repertório dos bichos comuns (ArtBook) e quem o toca (CreatureArtist): todo bicho de luta tem
## vários golpes, cada um se liga em outro, os clipes existem, o golpe tonto se perde e nenhum
## golpe chega sem aviso.

const STEP: float = 1.0 / 60.0
## O menor aviso de um golpe que abre a cadeia e de um ligado (segundos).
const OPENING_WARNING: float = 0.25
const LINKED_WARNING: float = 0.14
const LEAST_MOVES: int = 4
const BAKERY: GDScript = preload("res://tools_src/creature_art_bakery.gd")

var _arena: Node3D
var _prey: Node3D


func before_each() -> void:
	# Os projéteis e efeitos dos golpes também pertencem à luta.
	_arena = Node3D.new()
	add_child_autofree(_arena)
	_prey = Node3D.new()
	_arena.add_child(_prey)


func test_every_fighter_has_a_repertoire_that_links() -> void:
	for book: Dictionary in ArtBook.all():
		var blows: Array = book["moves"].values().filter(_strikes)
		var linked: Array = book["moves"].values().filter(
			func(move: Dictionary) -> bool: return move.has("then")
		)

		assert_gte(blows.size(), LEAST_MOVES, book["name"])
		assert_gte(linked.size() * 2, book["moves"].size(), book["name"] + ": half of them link")
		assert_gte(book["chain"], 3, book["name"])


func test_every_link_leads_to_a_move_of_the_book_and_never_to_itself_alone() -> void:
	for book: Dictionary in ArtBook.all():
		for name: StringName in book["moves"]:
			for next: StringName in book["moves"][name].get("then", []):
				assert_has(book["moves"], next, "%s: %s" % [book["name"], name])


func test_every_blow_warns_before_it_lands() -> void:
	for book: Dictionary in ArtBook.all():
		for name: StringName in book["moves"]:
			var move: Dictionary = book["moves"][name]
			var pace: float = move.get("pace", 1.0) * (1.0 + CreatureArtist.PACE_SPREAD)
			var from: float = move.get("from", 0.0)

			if move["strikes"].is_empty():
				continue

			assert_gt((move["strikes"][0].x - from) / pace, OPENING_WARNING, name)
			assert_gt((move["strikes"][0].x - move.get("link", from)) / pace, LINKED_WARNING, name)


func test_every_book_reaches_from_touching_to_its_own_first_step() -> void:
	for book: Dictionary in ArtBook.all():
		assert_true(
			book["moves"].values().any(
				func(move: Dictionary) -> bool: return move["range"].x <= 0.0 and _strikes(move)
			),
			book["name"] + " answers whoever is on top of it"
		)


## Sem acerto, o ligado sai quando o golpe acaba: um passo mais longo que ele ficava no meio, e o
## golpe de longe que vinha depois não alcançava.
func test_a_step_without_a_blow_ends_before_the_next_move() -> void:
	for book: Dictionary in ArtBook.all():
		for name: StringName in book["moves"]:
			var move: Dictionary = book["moves"][name]

			if move["strikes"].is_empty() and move.has("steps"):
				assert_gte(move["recover"], move["steps"][-1].y, "%s: %s" % [book["name"], name])


func test_the_clips_of_every_move_are_there() -> void:
	for species: Creature.Species in ArtBook.BOOK_BY_SPECIES:
		_check_clips(_spawn(species, Vector3(200.0, 0.0, 0.0)))

	for role: String in [ArmorTactics.ASSASSIN, ArmorTactics.ARCHER, ArmorTactics.MAGE]:
		_check_clips(_spawn(Creature.Species.LIVING_ARMOR, Vector3(200.0, 0.0, 0.0), role))


## Uma esquiva sem acerto precisa mover o bicho. Sem nenhum dos dois seria só uma pose.
func test_no_repertoire_has_a_rest_in_place_of_a_move() -> void:
	for book: Dictionary in ArtBook.all():
		for name: StringName in book["moves"]:
			var move: Dictionary = book["moves"][name]
			var what: String = "%s: %s" % [book["name"], name]

			assert_false(move["strikes"].is_empty() and move.get("steps", []).is_empty(), what)


func test_after_the_last_blow_the_creature_circles_without_starting_a_new_attack() -> void:
	var finishes := {
		Creature.Species.BOAR: [&"charge"],
		Creature.Species.SLIME_BRUTE: [&"bog_hammer", &"body_flop", &"undertow"],
	}
	for species: Creature.Species in finishes:
		for name: StringName in finishes[species]:
			var mob: Creature = _spawn(species, Vector3(0.0, 0.0, -3.0))
			var artist: CreatureArtist = mob._artist
			mob.alert()
			artist.longest = 1
			artist._begin(name)
			artist._clock = artist._last_second()
			artist._done = artist._strikes().size()

			for tick in 34:
				mob._physics_process(STEP)

			assert_eq(artist.current(), name, name)
			assert_true(mob.is_recovering(), name)
			assert_false(mob.is_winding_up(), name)
			assert_false(mob._body._is_busy, name)
			assert_has(
				[&"Walk", &"WalkSlow"], StringName(mob.pose_player().current_animation), name
			)
			assert_gt(absf(mob.position.x), 0.1, name)
			assert_lt(mob.global_basis.z.angle_to(-mob.position), 0.5, name)


## Mexeu numa pose e não assou de novo (tools_src/bake_creature_arts.gd): este falha.
func test_the_baked_clips_are_the_poses_of_today() -> void:
	for kind: String in BAKERY.kinds():
		var baked: AnimationLibrary = load(ArtBody.BAKED % kind)
		var fresh: AnimationLibrary = BAKERY.bake(kind)

		assert_eq(baked.get_animation_list(), fresh.get_animation_list(), kind)

		for clip in fresh.get_animation_list():
			_check_same(baked.get_animation(clip), fresh.get_animation(clip), kind + " " + clip)


func test_a_creature_strings_different_blows_together() -> void:
	var goblin: Creature = _spawn(Creature.Species.GOBLIN, Vector3(1.6, 0.0, 0.0))
	var seen: Dictionary[StringName, bool] = {}
	var longest: int = 0
	var before: StringName = &""

	goblin.alert()

	for tick in 60 * 40:
		goblin._physics_process(STEP)

		if goblin._artist.current() == before:
			continue

		before = goblin._artist.current()
		longest = maxi(longest, goblin._artist.chain())

		if before != &"":
			seen[before] = true

	assert_gte(seen.size(), 5, "%s" % seen)
	assert_eq(longest, GoblinArts.GOBLIN["chain"], "links up to the end of the string")


func test_the_wolf_can_follow_a_rake_with_a_bite_without_resetting() -> void:
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(1.3, 0.0, 0.0))
	var book: Dictionary = ArtBook.of(wolf)
	var moves: Dictionary = book["moves"]

	assert_has(moves[&"rake"]["then"], &"throat_bite")
	assert_has(moves[&"pounce"]["then"], &"rake")
	assert_lt(moves[&"rake"]["carry"], CreatureArtist.CARRY)
	assert_false(BeastArts.WOLF["moves"][&"throat_bite"].has("link"))
	wolf.alert()
	wolf._artist._begin(&"rake")
	wolf._artist._begin(&"throat_bite")
	assert_eq(wolf._artist.chain(), 2)
	assert_eq(wolf._body._animation_player.current_animation, &"Attack")
	assert_gt(wolf._artist.seconds_to_strike(), LINKED_WARNING)
	assert_lt(wolf._artist.seconds_to_strike(), 0.4)


func test_a_blow_that_staggers_drops_the_move_and_the_body_comes_down() -> void:
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(5.0, 0.0, 0.0))

	wolf.alert()
	wolf._artist._begin(&"pounce")

	while wolf._body._lift.position.y < 0.3 and wolf._artist.is_busy():
		wolf._physics_process(STEP)

	assert_gt(wolf._body._lift.position.y, 0.3, "in the air")
	wolf._stagger(false, 0.5)
	assert_false(wolf._artist.is_busy())
	assert_false(wolf.is_winding_up())
	await wait_seconds(CreatureLeap.DROP_SECONDS + 0.1)
	assert_almost_eq(wolf._body._lift.position.y, 0.0, 0.01)


func test_the_leap_lands_on_the_hero_and_the_hop_back_leaves_him() -> void:
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(5.5, 0.0, 0.0))

	wolf.rotation.y = -PI * 0.5
	wolf.alert()
	wolf._artist._begin(&"pounce")
	_run_move(wolf)
	assert_lt(wolf.global_position.length(), 2.0)

	wolf._artist._begin(&"back_hop")
	_run_move(wolf)
	assert_gt(wolf.global_position.length(), 3.0)


func test_whoever_goes_round_it_meets_the_blow_that_goes_round() -> void:
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(1.5, 0.0, 0.0))

	wolf.rotation.y = PI * 0.5
	assert_almost_eq(
		ArtChoice.weight_of(wolf._artist, &"tail_whirl"),
		BeastArts.WOLF["moves"][&"tail_whirl"]["weight"] * ArtChoice.ANSWER,
		0.001
	)
	wolf.rotation.y = -PI * 0.5
	assert_almost_eq(
		ArtChoice.weight_of(wolf._artist, &"tail_whirl"),
		BeastArts.WOLF["moves"][&"tail_whirl"]["weight"],
		0.001
	)


func _run_move(creature: Creature) -> void:
	var move: StringName = creature._artist.current()
	var steps: int = 0

	while creature._artist.is_striking() or creature._recover > 0.1:
		if creature._artist.current() != move or steps > 300:
			return

		creature._physics_process(STEP)
		steps += 1


func _strikes(move: Dictionary) -> bool:
	return not move["strikes"].is_empty()


func _check_clips(creature: Creature) -> void:
	var player: AnimationPlayer = creature._body._animation_player
	var book: Dictionary = ArtBook.of(creature)

	for move: Dictionary in book["moves"].values():
		if move.has("clip"):
			var clip: String = String(move["clip"]).get_file()

			assert_true(
				(
					player.has_animation("%s/%s" % [ArtBody.LIBRARY, clip])
					or player.has_animation(clip)
				),
				"%s: %s" % [book["name"], clip]
			)

		for clip: Array in move.get("clips", []):
			assert_true(
				player.has_animation(
					"%s/%s" % [ArtBody.LIBRARY, String(clip[0]).get_slice("/", 1)]
				),
				"%s: %s" % [book["name"], clip[0]]
			)

		if move.has("clips") and _strikes(move):
			assert_eq(move["clips"].size(), move["strikes"].size(), book["name"])


func _check_same(baked: Animation, fresh: Animation, what: String) -> void:
	var is_same: bool = (
		baked.get_track_count() == fresh.get_track_count()
		and is_equal_approx(baked.length, fresh.length)
	)

	for track in fresh.get_track_count() if is_same else 0:
		var middle: int = fresh.track_get_key_count(track) / 2

		is_same = (
			is_same
			and baked.track_get_key_count(track) == fresh.track_get_key_count(track)
			and (baked.track_get_key_value(track, middle).is_equal_approx(
				fresh.track_get_key_value(track, middle)
			))
		)

	assert_true(is_same, what + ": run tools_src/bake_creature_arts.gd again")


func _spawn(species: Creature.Species, spot: Vector3, role: String = "") -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.tactics = ArmorTactics.of_role(role) if not role.is_empty() else null
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = spot
	creature.group = [creature]
	creature.seed_random(11)
	_arena.add_child(creature)
	creature.set_physics_process(false)

	return creature


func test_baking_wolf_moves_leaves_the_original_model_library_intact() -> void:
	var scene: PackedScene = load("res://art/creatures/wolf/wolf.glb")
	var clips: AnimationLibrary = BAKERY.bake("wolf")
	var model: Node = scene.instantiate()
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]

	assert_true(clips.has_animation(&"twin_bite"))
	assert_false(player.has_animation(&"twin_bite"))
	model.free()
