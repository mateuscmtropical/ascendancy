class_name OpenWorld
extends Node3D
## O mundo aberto de um andar, montado num lugar só: relva, miudezas, árvores ao longe, marcas das
## magias, bichos, vida no ar, tempestade e som em volta do pedaço gerado (WildsStreamer). Cada
## andar (Hub, Wilds e os próximos) dá as peças da cena, a semente, o número do andar e, se tiver, a
## clareira da vila, chama open e depois start_at; mecânica nova do mundo entra aqui e vale para
## todos.

## As serras ficam a quilômetros: a câmera precisa enxergar até lá.
const CAMERA_FAR: float = 7000.0

## Peças da cena do andar, dadas antes de open.
var streamer: WildsStreamer
var horizon: WildsHorizon
var player: PlayerController
var day_night: DayNightCycle
## As cidades do andar (várias por andar), cada uma segura ou não; o andar as dá antes de open.
## Sem elas: a vila da clareira e as cidades e vilas do plano do andar, todas seguras.
var towns: Array[TownZone] = []

var grass: WildsGrass = WildsGrass.new()
var clutter: WildsNearClutter = WildsNearClutter.new()
var far_trees: WildsFarTrees = WildsFarTrees.new()
var skyline: TownSkyline = TownSkyline.new()
## Todos os bichos do andar; pens são os cercados da vila, dados antes de open.
var creatures: CreatureRings = CreatureRings.new()
var pens: Array[CreaturePen] = []
## Crateras e queimado das magias no chão gerado.
var scars: WildsScars = WildsScars.new()
## Borboletas, revoadas e folhas caindo em volta do foco.
var life: WorldLife = WorldLife.new()
var air: AirMotes = AirMotes.new()
var storm: Storm = Storm.new()
## Raios da tempestade que caem no chão e nas árvores.
var strikes: LightningStrikes = LightningStrikes.new()
## Colisão do chão onde há entulho solto, também longe do jogador.
var debris_ground: WildsDebrisGround = WildsDebrisGround.new()
## A água dos rios e lagos: cara do andar, batidas, boiar, cratera que enche, choque da explosão.
var water: WaterWorld = WaterWorld.new()
## Os soldados dos postos que os bandidos não tomaram.
var garrison: PostGarrison = PostGarrison.new()
## O povo das vilas do plano do andar.
var villagers: VillageFolk = VillageFolk.new()

## A colina que anda pelo laço do sul, onde o andar tem a estrada dela.
var barrow: OldBarrow
var road_life: RoadLife

## A rua de Glasshaven, onde o andar tem a cidade dela.
var glasshouse: GreatGlasshouse
var glassworks: Glassworks
var glasshaven: Glasshaven
var siege: HavenSiege

## O elo partido, o moinho e a fazenda no trigal, onde o andar tem o campo dele.
var westfold: Westfold
var waysides: Waysides
var roadsides: Roadsides
## As aldeias dos slimes grandes, na mata longe das cidades.
var almosteads: Almosteads
## Anchorfoot e a muralha da Corrente; também só no andar 1.
var anchorfoot: Anchorfoot
## A vila nas raízes da árvore que segura um elo, ao sul da estrada do norte.
var holdfast: Holdfast
var spirewick: Spirewick
## O Grande Lago, com a barca e a ilha; também só no andar 1.
var drowned_link: DrownedLink
var roc_country: RocCountry
## As garças que levam a um segredo, de noite.
var heron_trails: HeronTrails
## Os postos de vigia; o do norte é o do capitão da missão dos três fogos.
var posts: Array[WatchPost] = []
var north_post: WatchPost

## O aqueduto dela pelo campo, até a nascente na serra.
var arches: ArchesView

## O chafariz do largo da vila do leste, que a água deles enche.
var eastwater: EastwaterWell

## O carreteiro que os pedágios pararam, fora da porta de Eastwater.
var carter: StuckCarter

## Os lugares dos chefes do andar, inteiros na cena desde o começo (o marco se vê de longe).
var dungeons: Array[Dungeon] = []

var _clearing: WildsClearing
var _ground_clearing: WildsClearing


func open(world_seed: int, floor_index: int = 0, clearing: WildsClearing = null) -> void:
	_open_core(world_seed, floor_index, clearing)
	_open_dungeons()
	_open_westfold(floor_index)
	_open_glasshaven()
	_open_spirewick()
	_open_holdfast(floor_index)
	_open_lake()
	_open_link_towers()
	_open_posts()
	_open_creatures(world_seed)
	_open_camps()
	_open_crew(garrison, WildsPlace.Kind.POST)
	_open_crew(villagers, WildsPlace.Kind.VILLAGE)
	_open_barrow()
	see_far(player)
	_listen_to_map()


## Mesmo mundo de open(), mas cedendo um quadro entre cada masmorra, marco e espécie aquecida:
## usado pelo Boot atrás da tela de carregamento para não parar a thread principal por dezenas de s.
func open_staged(
	world_seed: int,
	floor_index: int = 0,
	clearing: WildsClearing = null,
	on_progress: Callable = Callable()
) -> void:
	var steps: Array[Callable] = []
	var done: int = 0

	_open_core(world_seed, floor_index, clearing)
	await get_tree().process_frame

	_append_dungeon_steps(steps)
	_append_westfold_steps(steps, floor_index)
	_append_glasshaven_steps(steps)
	steps.append(_open_spirewick)
	steps.append(_open_holdfast.bind(floor_index))
	steps.append(_open_lake)
	steps.append(_open_link_towers)
	steps.append(_open_posts)
	_append_creature_steps(steps, world_seed)
	_append_camp_steps(steps)
	steps.append(_open_crew.bind(garrison, WildsPlace.Kind.POST))
	steps.append(_open_crew.bind(villagers, WildsPlace.Kind.VILLAGE))
	_append_barrow_steps(steps)
	steps.append(
		func() -> void:
			see_far(player)
			_listen_to_map()
	)

	for step in steps:
		step.call()
		done += 1

		if on_progress.is_valid():
			on_progress.call(float(done) / float(maxi(steps.size(), 1)))

		await get_tree().process_frame


func _open_core(world_seed: int, floor_index: int, clearing: WildsClearing) -> void:
	_clearing = clearing

	if towns.is_empty():
		towns = _safe_towns(floor_index, clearing)

	if player != null:
		(player.get_node(^"PlayerCombat") as PlayerCombat).towns = towns
		(player.get_node(^"PlayerCombat") as PlayerCombat).waking.connect(start_at)
	streamer.open_world(world_seed, floor_index, clearing)
	## O relevo lê uma cópia da clareira com os lugares do plano do andar (cidades, postos,
	## acampamentos), também no mundo sem vila: relva e miudezas leem essa, para não nascerem nos
	## miolos. O som segue com a clareira da vila, como antes.
	_ground_clearing = streamer.terrain.clearing
	streamer.focus = player
	horizon.streamer = streamer
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	streamer.chunk_unloaded.connect(life.remove_chunk)
	_open_plants(world_seed)
	scars.streamer = streamer
	scars.grass = grass
	scars.clutter = clutter
	life.streamer = streamer
	life.day_night = day_night
	air.day_night = day_night
	strikes.streamer = streamer
	strikes.scars = scars
	debris_ground.streamer = streamer
	debris_ground.ground = scars.height_at
	storm.day_night = day_night
	storm.strikes = strikes
	_add(scars, "Scars")
	_add(life, "WorldLife")
	_add(air, "AirMotes")
	_add(strikes, "LightningStrikes")
	_add(storm, "Storm")
	_add(debris_ground, "DebrisGround")
	water.day_night = day_night
	water.open(
		streamer.terrain.rivers, floor_index, player, scars.height_at, _caster().explosion_spell
	)
	_add(water, "Water")
	_open_far_lake(streamer.terrain.great_lake)
	_caster().dragon_spell.blasted.connect(water.shock_at)
	storm.listen_to(_caster().explosion_spell)
	storm.listen_to(_caster().dragon_spell)
	storm.warm_under(player)


## Carrega o mundo em volta de spot, de uma vez (o jogador nasce ali).
func start_at(spot: Vector3) -> void:
	streamer.load_around(spot)


## Leva o jogador já nascido para o lugar livre mais perto de spot (x e z do mundo): o botão direito
## do mapa, para testar. Na espera o herói fica parado e fora da física: solto, o combate guardava o
## ponto no alto como lugar de acordar depois da morte.
func travel_to(spot: Vector2) -> void:
	(player.get_node("PlayerCombat") as PlayerCombat).let_go_of_the_fight()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	start_at(Vector3(spot.x, 0.0, spot.y))
	_put_player(Vector3(spot.x, _street_at(spot.x, spot.y) + TravelLanding.LOOK_FROM, spot.y))
	# A colisão dos pedaços novos só vale a partir do passo de física seguinte.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_put_player(TravelLanding.near(player.get_world_3d().direct_space_state, spot, _street_at))
	player.process_mode = Node.PROCESS_MODE_INHERIT


## Devolve o jogador ao ponto exato em que estava quando o jogo fechou; se o chão de lá não existe
## mais (em cima da Old Barrow, na barca, voando), ao lugar livre mais perto.
func return_to(here: Vector3) -> void:
	player.process_mode = Node.PROCESS_MODE_DISABLED
	start_at(here)
	_put_player(here)

	if await TravelLanding.finds_floor(player.get_world_3d(), here):
		player.process_mode = Node.PROCESS_MODE_INHERIT
	else:
		await travel_to(Vector2(here.x, here.z))


## A vila murada da clareira e cada cidade ou vila do plano, pela área construída (WildsPlace.core).
static func _safe_towns(floor_index: int, clearing: WildsClearing) -> Array[TownZone]:
	var safe: Array[TownZone] = []

	if clearing != null:
		safe.append(TownZone.new(WildsClearing.HUB_CITY_CUTOUT))

	for place in WildsPlace.all_of(FloorLayout.of_floor(floor_index + 1)):
		if place.kind in WildsPlace.KIND_BY_TOWN.values():
			safe.append(TownZone.new(place.core()))

	if Holdfast.is_on(floor_index, clearing):
		safe.append(TownZone.new(HoldfastGround.village()))

	return safe


func _put_player(here: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = here
	player.reset_physics_interpolation()


## Como ground_at, e dentro da cidade murada, onde nenhum pedaço carrega, o chão dela.
func _street_at(x: float, z: float) -> float:
	var height: float = ground_at(x, z)

	return streamer.terrain.clearing.ground_height if is_nan(height) else height


## O covil de uma criatura do andar: sabe do chão, das marcas e de quem perseguir; onde ela mora é
## do andar (settle ou settle_at, antes).
func add_lair(lair: BoitataLair, lair_name: String) -> void:
	lair.streamer = streamer
	lair.scars = scars
	lair.prey = player
	_add(lair, lair_name)


## Liga música, ambiente e voz da água (world_audio.tscn) a quem ouve e a este mundo.
func open_audio(world_audio: Node) -> void:
	var soundscape: Soundscape = world_audio.get_node("Soundscape")
	var water: WaterVoices = world_audio.get_node("WaterVoices")

	soundscape.listener = player
	soundscape.clearing = _clearing
	soundscape.day_night = day_night
	soundscape.combat = player.get_node_or_null(^"PlayerCombat") as PlayerCombat
	soundscape.listen_to_spells(_caster())
	water.listener = player
	water.rivers = streamer.terrain.rivers


## Chão que os bichos pisam em (x, z): o fundo da cratera onde houver uma (WildsScars), para
## descerem no buraco em vez de flutuar na altura do terreno de antes (o dono viu isso).
func ground_at(x: float, z: float) -> float:
	return scars.height_at(Vector3(x, 0.0, z))


## O mundo em volta do foco já está todo na cena.
func is_settled() -> bool:
	return streamer.is_settled() and horizon.is_settled() and far_trees.is_settled()


static func see_far(node: Node) -> void:
	for camera: Camera3D in node.find_children("*", "Camera3D", true, false):
		camera.far = CAMERA_FAR


func _listen_to_map() -> void:
	var map: WorldMapScreen = player.get_node_or_null(^"WorldMapScreen") as WorldMapScreen

	if map != null:
		map.travel_chosen.connect(travel_to)

		if barrow != null:
			map.barrow_spot = barrow.whereabouts


func _open_dungeons() -> void:
	for place: WildsPlace in _ground_clearing.pads.places:
		if place.kind == WildsPlace.Kind.DUNGEON:
			_open_one_dungeon(place)


func _open_one_dungeon(place: WildsPlace) -> void:
	_mount_dungeon(place)
	_station_dungeon_boss(dungeons.size() - 1)


func _mount_dungeon(place: WildsPlace) -> void:
	var dungeon: Dungeon = Dungeon.make(place)

	dungeons.append(dungeon)
	pens.append_array(dungeon.guard_pens())
	add_child(dungeon)
	dungeon.follow_sky(day_night)


func _station_dungeon_boss(index: int) -> void:
	dungeons[index].station_boss(player)


func _append_dungeon_steps(steps: Array[Callable]) -> void:
	var dungeon_index: int = 0

	for place: WildsPlace in _ground_clearing.pads.places:
		if place.kind != WildsPlace.Kind.DUNGEON:
			continue

		var plan: GDScript = DungeonCatalog.BY_BOSS[place.boss_id]["plan"]

		if plan == ArmorKeepPlan:
			for kit_path: String in DungeonKeep.KITS + KeepHalls.KITS:
				steps.append(DungeonKit.of.bind(kit_path))
		else:
			var constants: Dictionary = plan.get_script_constant_map()

			if constants.has("KIT"):
				steps.append(DungeonKit.of.bind(constants["KIT"]))

			for kit_path: String in constants.get("MORE_KITS", []):
				steps.append(DungeonKit.of.bind(kit_path))

		steps.append(_mount_dungeon.bind(place))
		steps.append(_station_dungeon_boss.bind(dungeon_index))
		dungeon_index += 1


func _append_westfold_steps(steps: Array[Callable], floor_index: int) -> void:
	if not WestfoldSite.is_on(floor_index, _ground_clearing):
		return

	steps.append(
		func() -> void:
			westfold = Westfold.new(streamer.terrain.height_at, day_night, player)
			add_child(westfold)
			pens.append_array(westfold.beast_pens(ground_at))
	)
	steps.append(
		func() -> void:
			anchorfoot = Anchorfoot.new(streamer.terrain.height_at, day_night, player)
			add_child(anchorfoot)
	)
	steps.append(
		func() -> void: add_child(OathRow.new(streamer.terrain.height_at, day_night, player))
	)
	steps.append(
		func() -> void:
			waysides = Waysides.new(streamer.terrain.height_at, day_night, player)
			add_child(waysides)
			pens.append_array(waysides.beast_pens(ground_at))
	)
	steps.append(
		func() -> void:
			roadsides = Roadsides.new(streamer.terrain.height_at, day_night, player)
			add_child(roadsides)
			pens.append_array(roadsides.beast_pens(ground_at))
	)
	steps.append(
		func() -> void:
			almosteads = Almosteads.new(streamer.terrain.height_at, day_night, player)
			add_child(almosteads)
			pens.append_array(almosteads.beast_pens(ground_at))
	)


func _append_glasshaven_steps(steps: Array[Callable]) -> void:
	var place: WildsPlace = GlasshavenSite.place_among(_ground_clearing.pads.places)

	if place == null:
		return

	steps.append(
		func() -> void:
			glasshaven = Glasshaven.new(place, day_night, player)
			glasshaven.gutters.storm = storm
			add_child(glasshaven)
	)
	steps.append(
		func() -> void:
			glasshouse = GreatGlasshouse.new(place, day_night, player)
			add_child(glasshouse)
	)
	steps.append(
		func() -> void:
			glassworks = Glassworks.new(place, day_night, player)
			add_child(glassworks)
	)
	steps.append(
		func() -> void:
			siege = HavenSiege.new(
				glasshaven.position,
				streamer.terrain.height_at,
				streamer.terrain.is_water_at,
				day_night,
				player
			)
			add_child(siege)
	)

	if _ground_clearing.trails != null:
		steps.append(
			func() -> void:
				arches = ArchesView.new(streamer.terrain.height_at, day_night, player)
				add_child(arches)
				pens.append_array(ArchesFinds.pens(arches.beacon, ground_at))
		)
		steps.append(_open_eastwater)


func _append_creature_steps(steps: Array[Callable], world_seed: int) -> void:
	steps.append(_open_creature_rings.bind(world_seed))

	for species in Creature.Species.values():
		steps.append(CreatureVanish._warm_species.bind(species, creatures))


func _append_camp_steps(steps: Array[Callable]) -> void:
	for place in CampBands.camps_among(_ground_clearing.pads.places):
		steps.append(_open_one_camp.bind(place))


func _append_barrow_steps(steps: Array[Callable]) -> void:
	var trails: WildsTrails = _ground_clearing.trails

	if trails == null or trails.halts.is_empty() or day_night == null:
		return

	steps.append(_open_barrow_body.bind(trails))
	steps.append(_open_road_life.bind(trails))


func _open_creatures(world_seed: int) -> void:
	_open_creature_rings(world_seed)
	CreatureVanish.warm(creatures)


func _open_creature_rings(world_seed: int) -> void:
	creatures.ground = ground_at
	# No sorteio nenhum pedaço carregou ainda: quem sabe da água é o terreno inteiro.
	creatures.is_water = streamer.terrain.is_water_at
	# A do relevo, com as estradas: sem elas o sorteio não sabe onde mora gente.
	creatures.clearing = _ground_clearing
	creatures.prey = player
	creatures.day_night = day_night
	creatures.pens = pens
	creatures.place_sites(world_seed)
	_free_bandit_sites()
	creatures.is_water = streamer.is_water_at
	_add(creatures, "Creatures")


## The leader's house and the loot of every bandit camp.
func _open_camps() -> void:
	for place in CampBands.camps_among(_ground_clearing.pads.places):
		_open_one_camp(place)


func _open_one_camp(place: WildsPlace) -> void:
	var house: CampHouse = CampHouse.make(place, streamer.terrain.height_at)

	CampLoot.all_of(place, streamer.terrain.height_at).map(add_child)

	if house != null:
		add_child(house)
		creatures.chief_fell.connect(house.take_the_key)
		streamer.camp_breakables.felled.connect(house.fall)


func _open_crew(crew: PlaceCrew, kind: WildsPlace.Kind) -> void:
	crew.places = PlaceCrew.places_of(kind, _ground_clearing.pads.places)
	crew.listener = player
	crew.ground = ground_at
	_add(crew, "Crew%s" % WildsPlace.Kind.find_key(kind).to_pascal_case())


## O chão dela é o do terreno inteiro: ela anda também onde nenhum pedaço carregou.
func _open_barrow() -> void:
	var trails: WildsTrails = _ground_clearing.trails

	if trails == null or trails.halts.is_empty() or day_night == null:
		return

	_open_barrow_body(trails)
	_open_road_life(trails)


func _open_barrow_body(trails: WildsTrails) -> void:
	barrow = OldBarrow.new(trails, day_night.cycle_seconds())
	barrow.clock = func() -> float:
		return day_night.game_seconds + day_night.start_time_of_day * day_night.cycle_seconds()
	barrow.ground = streamer.terrain.height_at
	barrow.listener = player
	add_child(barrow)

	if drowned_link != null:
		drowned_link.answer = barrow.answer
		drowned_link.sleeper.mate = func() -> Vector3: return barrow.body.head().global_position


func _open_road_life(trails: WildsTrails) -> void:
	road_life = RoadLife.new(trails, _ground_clearing.pads.places, barrow)
	road_life.day_seconds = day_night.cycle_seconds()
	road_life.listener = player
	road_life.ground.height = RoadBridges.footing.bind(streamer.terrain.height_at)
	road_life.ground.obstacles = streamer.obstacles_near
	road_life.ground.is_water = streamer.terrain.is_water_at
	add_child(road_life)


## Antes dos bichos: os espantalhos e os Linkmites são cercados dele.
func _open_westfold(floor_index: int) -> void:
	if not WestfoldSite.is_on(floor_index, _ground_clearing):
		return

	westfold = Westfold.new(streamer.terrain.height_at, day_night, player)
	add_child(westfold)
	pens.append_array(westfold.beast_pens(ground_at))
	anchorfoot = Anchorfoot.new(streamer.terrain.height_at, day_night, player)
	add_child(anchorfoot)
	add_child(OathRow.new(streamer.terrain.height_at, day_night, player))
	waysides = Waysides.new(streamer.terrain.height_at, day_night, player)
	add_child(waysides)
	roadsides = Roadsides.new(streamer.terrain.height_at, day_night, player)
	add_child(roadsides)
	pens.append_array(waysides.beast_pens(ground_at))
	pens.append_array(roadsides.beast_pens(ground_at))
	almosteads = Almosteads.new(streamer.terrain.height_at, day_night, player)
	add_child(almosteads)
	pens.append_array(almosteads.beast_pens(ground_at))


## Também antes dos bichos: há bandidos e Linkmites nos Arcos Longos.
func _open_glasshaven() -> void:
	var place: WildsPlace = GlasshavenSite.place_among(_ground_clearing.pads.places)

	if place != null:
		glasshaven = Glasshaven.new(place, day_night, player)
		glasshaven.gutters.storm = storm
		add_child(glasshaven)
		glasshouse = GreatGlasshouse.new(place, day_night, player)
		add_child(glasshouse)
		glassworks = Glassworks.new(place, day_night, player)
		add_child(glassworks)
		siege = HavenSiege.new(
			glasshaven.position,
			streamer.terrain.height_at,
			streamer.terrain.is_water_at,
			day_night,
			player
		)
		add_child(siege)

	if place != null and _ground_clearing.trails != null:
		arches = ArchesView.new(streamer.terrain.height_at, day_night, player)
		add_child(arches)
		pens.append_array(ArchesFinds.pens(arches.beacon, ground_at))
		_open_eastwater()


func _open_eastwater() -> void:
	var place: WildsPlace = EastwaterWell.place_among(_ground_clearing.pads.places)

	if place == null:
		return

	eastwater = EastwaterWell.new(place, streamer.terrain.height_at, day_night, player)
	add_child(eastwater)
	carter = StuckCarter.new(place, streamer.terrain.height_at, player)
	add_child(carter)
	arches.water.arrived.connect(eastwater.fill)

	if arches.water.has_arrived():
		eastwater.fill(true)


func _open_lake() -> void:
	if DrownedLink.is_on(streamer.terrain):
		drowned_link = DrownedLink.new(streamer.terrain, day_night, player)
		add_child(drowned_link)
		heron_trails = HeronTrails.new(streamer.terrain.height_at, day_night, player)
		add_child(heron_trails)


## As elo-torres e a Tower Roc, só no andar do Grande Lago.
func _open_link_towers() -> void:
	if DrownedLink.is_on(streamer.terrain):
		roc_country = RocCountry.new(day_night, player)
		add_child(roc_country)
		add_child(ForemanDig.new())


func _open_holdfast(floor_index: int) -> void:
	if Holdfast.is_on(floor_index, _ground_clearing):
		holdfast = Holdfast.new(streamer.terrain.height_at, day_night, player)
		add_child(holdfast)


func _open_spirewick() -> void:
	var place: WildsPlace = WildsSpirePlan.place_among(_ground_clearing.pads.places)

	if place != null:
		spirewick = Spirewick.new(place, day_night, player)
		add_child(spirewick)


func _open_posts() -> void:
	for place in WatchPost.posts_among(_ground_clearing.pads.places):
		var post: WatchPost = WatchPost.new(place, day_night)

		posts.append(post)
		add_child(post)

		if north_post == null and not post.is_taken():
			north_post = post
			post.post_captain(player)


## Bando sorteado em cima de pedra, barraca ou muro de acampamento e forte vai para o chão livre
## mais perto (WildsPads.free_spot): ali dentro ele nascia preso. Nos acampamentos os bandos são os
## das barracas (CampBands).
func _free_bandit_sites() -> void:
	var pads: WildsPads = _ground_clearing.pads
	var camps: Array[WildsPlace] = CampBands.camps_among(pads.places)
	var sites: Array[CreatureRings.Site] = CampBands.settle(creatures.sites(), camps)

	for site in sites:
		var spot: Vector2 = pads.free_spot(Vector2(site.spot.x, site.spot.z), site.spread)

		site.spot = Vector3(spot.x, site.spot.y, spot.y)

	creatures.use_sites(sites)


func _open_plants(world_seed: int) -> void:
	grass.world_seed = world_seed
	grass.streamer = streamer
	grass.clearing = _ground_clearing
	clutter.world_seed = world_seed
	clutter.streamer = streamer
	clutter.clearing = _ground_clearing
	far_trees.streamer = streamer
	far_trees.horizon = horizon
	_add(grass, "Grass")
	_add(clutter, "NearClutter")
	_add(far_trees, "FarTrees")
	skyline.streamer = streamer
	_add(skyline, "TownSkyline")


func _open_far_lake(lake: WildsGreatLake) -> void:
	if lake == null:
		return

	var far_lake: FarLake = FarLake.new(lake)

	far_lake.horizon = horizon
	_add(far_lake, "FarLake")


func _add(part: Node, part_name: String) -> void:
	part.name = part_name
	add_child(part)


func _caster() -> SpellCaster:
	return player.get_node("SpellCaster")


func _on_chunk_loaded(chunk: WildsChunk, _view: WildsChunkView) -> void:
	life.add_chunk(chunk)
