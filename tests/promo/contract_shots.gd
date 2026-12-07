class_name ContractShots
extends RefCounted
## Tomadas do trailer "The Contract" (música aprovada: art/audio/music/temas/promo_contrato.ogg,
## 92,7 s; respiro em 50 s, soprano sozinha 51-62 s, clímax 63-88 s). Cada tomada é jogada de
## verdade pelas entradas do jogo e filmada pela câmera do próprio jogo, com a interface na tela
## (rastreador, barras, trava): a história é a missão andando. A edição
## (tools_src/cut_contract_trailer.py) escolhe os trechos nas batidas medidas da música.
## Campos: "place" (x, z do mundo), "facing_deg" (0 = +z, 90 = +x), "time" (0 nascer, 0,25
## meio-dia, 0,5 pôr do sol, 0,75 meia-noite), "seconds" (ação depois de assentar), "quests"
## (estado antes: missão -> "active" ou abatidos já contados), "hide_ui", "rig" (move do CineRig
## em vez da câmera do jogo) e "events" ([segundo, tipo, argumentos...]):
## go (pontos x,z do mundo, postura), tap/hold (ação, segundos), spawn (espécie, quantos, metros
## à frente, espalhamento), hunt (liga/desliga a caça ao bicho mais perto), cast (fatia 0
## explosão, 1 corte, 2 bola de fogo; segundos de carga), accept / hand_in (missão aberta).

const SHOTS: Array[Dictionary] = [
	{
		"name": "dawn_road",
		"place": Vector2(78.0, -55.0),
		"facing_deg": 60.0,
		"time": 0.04,
		"seconds": 7.0,
		"hide_ui": true,
		"rig": {"mode": "over_shoulder", "distance": 3.4, "height": 1.9, "side": 0.8, "lag": 0.3},
		"events": [[0.2, "go", [Vector2(88.0, -50.0), Vector2(93.0, -45.5)], "walk"]],
	},
	{
		"name": "contract",
		"place": Vector2(94.4, -46.2),
		"facing_deg": 40.0,
		"time": 0.06,
		"seconds": 6.0,
		"events": [[0.4, "tap", &"interact"], [3.6, "accept"]],
	},
	{
		"name": "gate_sprint",
		"place": Vector2(92.0, -57.0),
		"facing_deg": 90.0,
		"time": 0.08,
		"seconds": 6.5,
		"quests": {QuestCatalog.Quest.BOARS: 0},
		"events":
		[
			[
				0.1,
				"go",
				[Vector2(104.0, -57.0), Vector2(122.0, -57.0), Vector2(140.0, -58.0)],
				"sprint"
			],
			[2.6, "tap", &"toggle_weapon"],
		],
	},
	{
		"name": "boar_first",
		"place": Vector2(118.0, -57.0),
		"facing_deg": 90.0,
		"time": 0.1,
		"seconds": 13.0,
		"armed": true,
		"quests": {QuestCatalog.Quest.BOARS: 0},
		"events":
		[
			[0.0, "spawn", Creature.Species.BOAR, 2, 10.0, 2.0],
			[0.6, "tap", &"lock_target"],
			[0.7, "hunt", true],
			[4.4, "tap", &"dodge"],
		],
	},
	{
		"name": "boar_pack",
		"place": Vector2(150.0, -80.0),
		"facing_deg": 110.0,
		"time": 0.16,
		"seconds": 15.0,
		"armed": true,
		"quests": {QuestCatalog.Quest.BOARS: 2},
		"events":
		[
			[0.0, "spawn", Creature.Species.BOAR, 3, 11.0, 3.0],
			[0.5, "tap", &"lock_target"],
			[0.6, "hunt", true],
			[3.8, "tap", &"dodge"],
			[7.5, "tap", &"dodge"],
		],
	},
	{
		"name": "sunset_slimes",
		"place": Vector2(160.0, -30.0),
		"facing_deg": 80.0,
		"time": 0.47,
		"seconds": 11.0,
		"armed": true,
		"quests": {QuestCatalog.Quest.BOARS: 5, QuestCatalog.Quest.SLIMES: 0},
		"events":
		[
			[0.0, "spawn", Creature.Species.SLIME, 4, 15.0, 3.0],
			[0.3, "cast", 2, 1.2],
			[2.4, "tap", &"lock_target"],
			[2.5, "hunt", true],
			[6.5, "tap", &"dodge"],
		],
	},
	{
		"name": "moon_return",
		"place": Vector2(140.0, -57.0),
		"facing_deg": -90.0,
		"time": 0.71,
		"seconds": 9.0,
		"hide_ui": true,
		"quests": {QuestCatalog.Quest.BOARS: 5, QuestCatalog.Quest.SLIMES: 6},
		"rig": {"mode": "over_shoulder", "distance": 3.8, "height": 2.0, "side": -0.9, "lag": 0.35},
		"events": [[0.1, "go", [Vector2(120.0, -57.0), Vector2(100.0, -57.0)], "walk"]],
	},
	{
		"name": "tavern_bard",
		"place": Vector2(15.6, -61.5),
		"facing_deg": 0.0,
		"time": 0.66,
		"seconds": 8.0,
		"hide_ui": true,
		"events": [[0.5, "go", [Vector2(15.4, -59.4)], "walk"]],
	},
	{
		"name": "night_storm",
		"place": Vector2(135.0, -95.0),
		"facing_deg": 100.0,
		"time": 0.78,
		"seconds": 15.0,
		"armed": true,
		"quests": {QuestCatalog.Quest.BOARS: 5, QuestCatalog.Quest.SLIMES: 6},
		"events":
		[
			[0.0, "spawn", Creature.Species.SLIME, 5, 14.0, 3.5],
			[0.0, "spawn", Creature.Species.SLIME_BRUTE, 1, 18.0, 0.0],
			[0.3, "cast", 1, 0.9],
			[2.2, "cast", 2, 1.5],
			[4.4, "tap", &"lock_target"],
			[4.5, "hunt", true],
			[9.0, "tap", &"dodge"],
		],
	},
	{
		"name": "hand_in",
		"place": Vector2(94.4, -46.2),
		"facing_deg": 40.0,
		"time": 0.84,
		"seconds": 7.0,
		"xp": 60.0,
		"quests": {QuestCatalog.Quest.BOARS: 5},
		"events": [[0.4, "tap", &"interact"], [3.0, "hand_in"]],
	},
]
