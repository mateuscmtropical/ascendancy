class_name QuestCatalog
extends RefCounted
## As missões do primeiro andar (pedido do dono: "o fazendeiro estar tendo problemas com javalis
## comendo a plantação, por exemplo, mas não se limitando a isso"). Todas de caça, como as
## primeiras de Skyrim, Witcher 3 e Monster Hunter (docs/review/missoes_referencias.md): derrubar
## `count` bichos de uma das espécies em `species`, voltar a quem pediu e receber moedas e XP.
## Cada missão tem quem pede: um morador que já existe na vila (`npc`, nó de Townsfolk; com
## `aboard`, da feira da Old Barrow; com `farm`, da fazenda de Westfold; com `spire`, de
## Spirewick; com `post`, do posto do norte; com `well`, do chafariz de Eastwater; com
## `gate`, da porta de Eastwater; com `kite`, da ponta do aqueduto de Glasshaven) ou um que o hub
## põe em `spot` virado para `facing` graus, com o corpo `body`. As falas gravadas ficam em
## art/audio/voices/quest_<voice>_<fala>.ogg (tools_src/generate_quest_voices.py); sem arquivo,
## a missão fica muda e só mostra o texto. Com `wall`, quem pede é de Anchorfoot. Com `item`,
## conta o que há na bolsa e a entrega leva (com `keep`, só mostra); com `craft`, a entrega ensina
## o ferreiro a reforçar arma (Temper).

enum Quest {
	BOARS,
	SLIMES,
	WOLVES,
	BANDITS,
	STOWAWAYS,
	HARVEST,
	WICK,
	FIRES,
	WATER,
	TOLL,
	IRON,
	EGG,
	KEY,
}
enum Line { OFFER, WAITING, DONE }

const VOICE_PATH: String = "res://art/audio/voices/quest_%s_%s.ogg"
const BODY_PATH: String = "res://art/characters/%s.gltf"
const LINE_NAMES: Dictionary[Line, String] = {
	Line.OFFER: "offer",
	Line.WAITING: "waiting",
	Line.DONE: "done",
}
const QUESTS: Dictionary[Quest, Dictionary] = {
	Quest.BOARS:
	{
		"giver": "Farmer Bram",
		"voice": "farmer",
		"body": "villager_male",
		"spot": Vector3(96.0, 0.0, -44.0),
		"facing": -90.0,
		"title": "Boars in the Turnips",
		"goal": "Drive off the boars raiding the fields",
		"species": [Creature.Species.BOAR],
		"count": 5,
		"coins": 30,
		"xp": 50.0,
		"lines":
		{
			Line.OFFER:
			(
				"Boars! Every night they tear up my turnips. Bring down five of them "
				+ "out past the gate and I'll pay you for your trouble."
			),
			Line.WAITING: "Still hearing them grunt out there. Keep at it.",
			Line.DONE: "Quiet fields at last. Here, you've earned every coin.",
		},
	},
	Quest.SLIMES:
	{
		"giver": "Herbalist Wren",
		"voice": "herbalist",
		"body": "villager_female",
		"spot": Vector3(-96.0, 0.0, -50.0),
		"facing": 90.0,
		"title": "Slime in the Meadow",
		"goal": "Clear out the slimes souring the herb meadows",
		"species": [Creature.Species.SLIME, Creature.Species.SLIME_BRUTE],
		"count": 8,
		"coins": 45,
		"xp": 70.0,
		"lines":
		{
			Line.OFFER:
			(
				"The slimes have crept into the far meadows and spoiled half my herbs. "
				+ "Thin them out, eight should do it."
			),
			Line.WAITING: "My herbs won't wait forever. Mind the big ones.",
			Line.DONE: "The meadow smells sweet again. Thank you, truly.",
		},
	},
	Quest.WOLVES:
	{
		"giver": "Hunter Kael",
		"voice": "hunter",
		"body": "adventurer_male",
		"spot": Vector3(96.0, 0.0, -64.0),
		"facing": -90.0,
		"title": "The Grey Pack",
		"goal": "Hunt the wolves stalking the road",
		"species": [Creature.Species.WOLF],
		"count": 4,
		"coins": 70,
		"xp": 110.0,
		"lines":
		{
			Line.OFFER:
			(
				"A grey pack has been stalking travellers past the slime fields. They "
				+ "hunt together, so watch your flanks. Four of them, and the road is "
				+ "safe."
			),
			Line.WAITING: "The pack's still out there. Never let them circle you.",
			Line.DONE: "Four wolves. That's fine hunting. Your share.",
		},
	},
	Quest.BANDITS:
	{
		"giver": "Guard",
		"voice": "guard",
		"npc": "Guard",
		"title": "Bandits on the Road",
		"goal": "Break the bandit camp",
		"species": [Creature.Species.BANDIT, Creature.Species.BANDIT_CHIEF],
		"count": 3,
		"coins": 100,
		"xp": 130.0,
		"lines":
		{
			Line.OFFER:
			(
				"Bandits are holding the far road and robbing the carts. The garrison "
				+ "can't spare a man. Deal with three of them and the town will pay."
			),
			Line.WAITING: "Carts are still coming back empty. The bandits are out there.",
			Line.DONE: "The road is open again. The town thanks you, and so do I.",
		},
	},
	Quest.STOWAWAYS:
	{
		"giver": "Maren of the Bell",
		"voice": "barrow",
		"npc": "BarrowKeeper",
		"aboard": true,
		"title": "Stowaways",
		"goal": "Knock the ragged goblins off Old Barrow",
		"band": BarrowRaid.BAND,
		"species": [Creature.Species.GOBLIN_RAGGED],
		"count": 3,
		"coins": 80,
		"xp": 120.0,
		"lines":
		{
			Line.OFFER:
			(
				"Hear my bell ring fast after dark? Goblins. They climb the old girl's tail and "
				+ "rob my guests. Ride with us one night and knock three of them off."
			),
			Line.WAITING: "They come at night, while she walks. Listen for the bell.",
			Line.DONE: "She walked the whole night without a stumble. This is yours, friend.",
		},
	},
	Quest.HARVEST:
	{
		"giver": "Odo the Miller",
		"voice": "miller",
		"npc": "Miller",
		"farm": true,
		"title": "The Late Harvest",
		"goal": "Cut down the Threshers walking the wheat at night",
		"species": [Creature.Species.THRESHER],
		"count": 4,
		"coins": 110,
		"xp": 160.0,
		"lines":
		{
			Line.OFFER:
			(
				"Count my scarecrows by day, then count them again after dark. They climb down. "
				+ "They only walk when nobody is looking, so look at them, friend. Cut down four."
			),
			Line.WAITING:
			"Keep your eyes on them. And if it goes badly, they burn. So does my wheat.",
			Line.DONE: "Four crosses standing empty. I will sleep tonight. Take this.",
		},
	},
	Quest.WICK:
	{
		"giver": "Ysolde, Keeper of the Candle",
		"voice": "keeper",
		"npc": "Keeper",
		"spire": true,
		"title": "The Last Window",
		"goal": "Carry a flame from the First Candle up to the Wick",
		"species": [],
		"count": 1,
		"coins": 140,
		"xp": 200.0,
		"lines":
		{
			Line.OFFER:
			(
				"Every dusk our windows wake, one by one, all the way up. All but the last. My knees "
				+ "gave out years ago. Take a flame from the First Candle and walk it to the top. "
				+ "Stay on the stair, or the wind will have it."
			),
			Line.WAITING: "Walk, do not leap. A candle likes a patient hand.",
			Line.DONE:
			"They saw it in Glasshaven, I am sure of it. The Wick burns again. Bless you.",
		},
	},
	Quest.FIRES:
	{
		"giver": "Captain Aldous Fenn",
		"voice": "captain",
		"npc": "Captain",
		"post": true,
		"title": "Three Fires",
		"goal": "Light the beacons of the three watch posts",
		"species": [],
		"count": 3,
		"coins": 260,
		"xp": 320.0,
		"lines":
		{
			Line.OFFER:
			(
				"Three towers, three fires. When all of them burn, the whole floor knows the road "
				+ "is held. Ours is laid and dry. So is the east one. The middle post fell to the "
				+ "bandits. Climb all three, and put a torch to them."
			),
			Line.WAITING: "I count them every night from the wall. I am still counting.",
			Line.DONE:
			"Three. I counted twice, to be sure. Tonight people will travel with their heads up.",
		},
	},
	Quest.WATER:
	{
		"giver": "Odile, Keeper of the Well",
		"voice": "wellkeeper",
		"npc": "Wellkeeper",
		"well": true,
		"title": "Water for Eastwater",
		"goal": "Open the three sluices of the Long Arches: spring, beacon, broken tower",
		"species": [],
		"count": 3,
		"coins": 300,
		"xp": 360.0,
		"lines":
		{
			Line.OFFER:
			(
				"My grandmother drank from this fountain. I sweep it. The spring in the hills "
				+ "never died, they only shut the sluices: one at the spring, one at the beacon, "
				+ "one below the broken tower. Walk the arches and open them. Mind the gaps."
			),
			Line.WAITING: "I put the buckets out every morning. Call it a habit. Or call it faith.",
			Line.DONE:
			"Listen. No, hush, listen! That is my grandmother's fountain. Drink. You first.",
		},
	},
	Quest.TOLL:
	{
		"giver": "Tobin the Carter",
		"voice": "carter",
		"npc": "Carter",
		"gate": true,
		"title": "The Toll",
		"goal": "Beat the bandits who bar the roads, twice",
		"species": [],
		"count": 2,
		"coins": 220,
		"xp": 280.0,
		"lines":
		{
			Line.OFFER:
			(
				"Fifteen coins to use a road my grandfather dug. Fifteen coming back. I carry "
				+ "turnips, friend. Do not pay them. Break the bar, twice if you can. Bandits "
				+ "only understand twice."
			),
			Line.WAITING: "Still barred? Then the turnips and I will sit here and age together.",
			Line.DONE:
			"No bar, no bandits, only road! Here. That is a year of tolls I will not be paying.",
		},
	},
	Quest.IRON:
	{
		"giver": "Hild the Striker",
		"voice": "striker",
		"body": "adventurer_female",
		"spot": Vector3(-88.0, 0.0, -73.5),
		"facing": 20.0,
		"title": "Iron from the Sky",
		"goal": "Bring three splinters of chain iron: they fall from the great chain",
		"species": [],
		"item": &"chain_iron",
		"count": 3,
		"coins": 120,
		"xp": 220.0,
		"craft": true,
		"lines":
		{
			Line.OFFER:
			(
				"Hear it groan at night? When the great chain groans, it sheds. A light comes down "
				+ "by the road, and there is iron under it no fire of ours ever made. Bring me "
				+ "three splinters. Be quick, the linkmites eat it. I want to try something."
			),
			Line.WAITING: "Follow the falling light. Or crack open whatever got there first.",
			Line.DONE:
			(
				"Look at it drink the heat! It folds into plain steel like butter. Bring your "
				+ "blade and more of this to the counter: we temper weapons now."
			),
		},
	},
	Quest.EGG:
	{
		"giver": "Nell with the Kite",
		"voice": "kite",
		"npc": "Nell",
		"kite": true,
		"title": "Nest Egg",
		"goal": "Win the great bird of the link towers: raw meat, three times",
		"species": [],
		"count": 3,
		"coins": 90,
		"xp": 260.0,
		"lines":
		{
			Line.OFFER:
			(
				"See my kite? She came to look at it. The big one! She has an egg up on the towers, "
				+ "so she is cross with everybody. I would be too. Bring her raw meat, three times, "
				+ "and do not touch the egg. Then tell me what her claws are like."
			),
			Line.WAITING: "Raw! Not cooked. She is a bird, not a guest.",
			Line.DONE:
			(
				"She let you hold on? You flew? I am going to sew all night. Come back and look up. "
				+ "You will know which one is mine."
			),
		},
	},
	Quest.KEY:
	{
		"giver": "Isaura, Reeve of Anchorfoot",
		"voice": "reeve",
		"npc": "Reeve",
		"wall": true,
		"title": "The Key",
		"goal": "Take the floor key from the Goblin King, who sits on the anchor behind the wall",
		"species": [],
		"item": &"floor_key_1",
		"keep": true,
		"count": 1,
		"coins": 500,
		"xp": 600.0,
		"lines":
		{
			Line.OFFER:
			(
				"You came all the way up. Good. Look behind me: that is the end of the chain, and "
				+ "there is a goblin sitting on it with a crown and our key. When he laughs, my "
				+ "cups move on the shelf. Bring me the key. No, show it to me. You keep it."
			),
			Line.WAITING: "He is still laughing. I have moved the cups to the floor.",
			Line.DONE:
			(
				"So it is real. My mother drew it for me once, with too many teeth. Put it away "
				+ "before somebody asks to hold it. Listen. The cups are quiet."
			),
		},
	},
}

static var _voices: Dictionary[String, AudioStream] = {}


static func voice_of(quest: Quest, line: Line) -> AudioStream:
	var path: String = VOICE_PATH % [QUESTS[quest]["voice"], LINE_NAMES[line]]

	if _voices.has(path):
		return _voices[path]

	var clip: AudioStream = load(path) as AudioStream if ResourceLoader.exists(path) else null

	_voices[path] = clip

	return clip


static func counts(quest: Quest, species: Creature.Species, fallen: Node = null) -> bool:
	var band: StringName = QUESTS[quest].get("band", &"")

	return (
		(QUESTS[quest]["species"] as Array).has(species)
		and (band.is_empty() or (fallen != null and fallen.is_in_group(band)))
	)
