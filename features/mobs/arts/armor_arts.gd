class_name ArmorArts
extends RefCounted
## O repertório da armadura viva, por classe (ArmorTactics; ArtBook diz o formato). Os clipes são
## delas (tools_src/armor_moves.py), com todos os acertos dentro: os segundos daqui são os quadros
## de lá. Cada golpe termina onde o ligado começa (then). Referências, para o ritmo: os cavaleiros
## de Lothric e do Crisol, a Lâmina Negra, os dodges atirando de Devil May Cry, os catalisadores de
## Genshin Impact.
##
## O guerreiro abre caminho com o escudo, gira e bate com o peso todo; a assassina não para entre
## um golpe e outro e some num mortal; o arqueiro nunca atira duas vezes do mesmo lugar; a maga
## alterna o cajado e a palma. Números do Claude, dono não escolheu.

const WARRIOR: Dictionary = {
	"name": "living_armor",
	"power": 0.55,
	"chain": 4,
	"go_on": 0.75,
	"rest": 1.0,
	"moves":
	{
		# Afunda com a lâmina atrás e varre de baixo.
		&"windup_cut":
		{
			"clip": &"armor/Warrior_Sweep",
			"strikes": [Vector4(0.5, 0.7, 2.9, 130.0)],
			"steps": [Vector3(0.3, 0.5, 1.0)],
			"link": 0.18,
			"stop": 1.5,
			"recover": 0.7,
			"range": Vector2(0.0, 2.9),
			"then": [&"rise_and_fall", &"rim_punch", &"return_cut"],
		},
		&"measured_cuts":
		{
			"clip": &"armor/Warrior_Two_Cuts",
			"strikes": [Vector4(0.42, 0.5, 2.8, 120.0), Vector4(0.833, 0.65, 2.8, 140.0)],
			"steps": [Vector3(0.24, 0.42, 0.9), Vector3(0.62, 0.833, 0.9)],
			"link": 0.12,
			"stop": 1.5,
			"recover": 0.65,
			"range": Vector2(0.0, 2.9),
			"weight": 1.2,
			"then": [&"rim_punch", &"long_thrust", &"windup_cut"],
		},
		# Uma volta inteira num pé só, e de cima.
		&"return_cut":
		{
			"clip": &"armor/Warrior_Round_Cut",
			"strikes": [Vector4(0.5, 0.65, 2.8, 160.0)],
			"steps": [Vector3(0.14, 0.5, 1.2)],
			"link": 0.1,
			"stop": 1.5,
			"recover": 0.75,
			"range": Vector2(0.0, 2.9),
			"weight": 0.8,
			"rounds": true,
			"then": [&"rise_and_fall", &"rim_punch", &"statue_blow"],
		},
		# O corpo inteiro atrás do escudo.
		&"rim_punch":
		{
			"clip": &"armor/Warrior_Bash",
			"with": [&"off"],
			"strikes": [Vector4(0.34, 0.45, 2.2, 80.0)],
			"steps": [Vector3(0.16, 0.34, 1.3)],
			"link": 0.04,
			"stop": 1.1,
			"recover": 0.62,
			"range": Vector2(0.0, 2.6),
			"weight": 0.9,
			"breaks": true,
			"then": [&"windup_cut", &"long_thrust", &"measured_cuts"],
		},
		# Um salto baixo e comprido atrás do escudo, e a ponta entra quando ele pousa.
		&"long_thrust":
		{
			"clip": &"armor/Warrior_Thrust",
			"strikes": [Vector4(0.6, 0.85, 3.1, 40.0)],
			"steps": [Vector3(0.22, 0.58, 3.4)],
			"hop": 0.18,
			"link": 0.16,
			"stop": 1.8,
			"recover": 0.7,
			"range": Vector2(1.6, 5.2),
			"holds": true,
			"chases": true,
			"then": [&"return_cut", &"windup_cut"],
		},
		# Corre atrás do escudo, bate com ele, e a espada que vinha atrás dá a volta.
		&"iron_rush":
		{
			"clip": &"armor/Warrior_Rush",
			"with": [&"off", &"main"],
			"strikes": [Vector4(0.7, 0.45, 2.1, 80.0), Vector4(1.067, 0.75, 2.8, 150.0)],
			"steps": [Vector3(0.1, 0.7, 5.0), Vector3(0.88, 1.067, 0.7)],
			"stop": 1.2,
			"recover": 0.65,
			"range": Vector2(3.0, 6.6),
			"chases": true,
			"breaks": true,
			"then": [&"return_cut", &"rise_and_fall"],
		},
		# Sobe do quadril esquerdo, roda, e o revés cai em cima.
		&"rise_and_fall":
		{
			"clip": &"armor/Warrior_Rise_And_Fall",
			"strikes": [Vector4(0.4, 0.5, 2.8, 120.0), Vector4(0.9, 0.75, 2.9, 130.0)],
			"steps": [Vector3(0.22, 0.4, 0.8), Vector3(0.68, 0.9, 1.0)],
			"link": 0.1,
			"stop": 1.5,
			"recover": 0.7,
			"range": Vector2(0.0, 2.8),
			"then": [&"rim_punch", &"statue_blow", &"long_thrust"],
		},
		&"statue_blow":
		{
			"heavy": true,
			"clip": &"armor/Warrior_Statue_Blow",
			"strikes": [Vector4(0.95, 1.25, 2.9, 80.0)],
			"steps": [Vector3(0.72, 0.95, 1.4)],
			"link": 0.24,
			"stop": 1.5,
			"recover": 1.1,
			"range": Vector2(0.0, 3.2),
			"weight": 0.7,
			"breaks": true,
			"holds": true,
			"slams": true,
		},
	},
}
const ASSASSIN: Dictionary = {
	"name": "armor_assassin",
	"power": 0.5,
	"chain": 5,
	"go_on": 0.85,
	"rest": 0.9,
	"moves":
	{
		&"twin_stab":
		{
			"clip": &"armor/Assassin_Stabs",
			"with": [&"main", &"off"],
			"strikes": [Vector4(0.28, 0.45, 2.2, 80.0), Vector4(0.5, 0.45, 2.2, 80.0)],
			"steps": [Vector3(0.14, 0.28, 0.9), Vector3(0.36, 0.5, 0.6)],
			"link": 0.06,
			"stop": 1.1,
			"recover": 0.45,
			"range": Vector2(0.0, 2.4),
			"weight": 1.3,
			"then": [&"slice", &"spin_cut", &"closing_cut"],
		},
		# O revés que deixa os dois braços abertos...
		&"slice":
		{
			"clip": &"armor/Assassin_Slice",
			"strikes": [Vector4(0.3, 0.5, 2.2, 130.0)],
			"steps": [Vector3(0.16, 0.3, 0.8)],
			"link": 0.08,
			"stop": 1.1,
			"recover": 0.45,
			"range": Vector2(0.0, 2.3),
			"then": [&"closing_cut", &"twin_stab", &"spin_cut"],
		},
		# ...e os dois se fecham nele.
		&"closing_cut":
		{
			"clip": &"armor/Assassin_Rake",
			"with": [&"both"],
			"strikes": [Vector4(0.367, 0.7, 2.2, 110.0)],
			"steps": [Vector3(0.24, 0.367, 0.8)],
			"link": 0.14,
			"stop": 1.0,
			"recover": 0.5,
			"range": Vector2(0.0, 2.3),
			"weight": 0.8,
			"then": [&"spin_cut", &"slip_away", &"flurry"],
		},
		# Quase deitada na volta, uma lâmina depois da outra.
		&"spin_cut":
		{
			"clip": &"armor/Assassin_Spin",
			"with": [&"both"],
			"strikes": [Vector4(0.32, 0.35, 2.2, 360.0), Vector4(0.48, 0.45, 2.2, 360.0)],
			"steps": [Vector3(0.1, 0.48, 0.9)],
			"link": 0.06,
			"stop": 1.1,
			"recover": 0.5,
			"range": Vector2(0.0, 2.2),
			"weight": 0.7,
			"rounds": true,
			"then": [&"slip_away", &"twin_stab"],
		},
		&"dash_stab":
		{
			"clip": &"armor/Assassin_Dash",
			"strikes": [Vector4(0.42, 0.8, 2.3, 60.0)],
			"steps": [Vector3(0.2, 0.42, 5.0)],
			"stop": 1.0,
			"recover": 0.6,
			"range": Vector2(1.8, 6.0),
			"chases": true,
			"then": [&"flurry", &"slice", &"closing_cut"],
		},
		# Direita, esquerda, direita, e as duas de uma vez.
		&"flurry":
		{
			"clip": &"armor/Assassin_Flurry",
			"with": [&"main", &"off", &"main", &"both"],
			"strikes":
			[
				Vector4(0.3, 0.3, 2.2, 80.0),
				Vector4(0.467, 0.3, 2.2, 80.0),
				Vector4(0.633, 0.3, 2.2, 80.0),
				Vector4(0.98, 0.65, 2.3, 110.0),
			],
			"steps":
			[
				Vector3(0.14, 0.3, 0.8),
				Vector3(0.34, 0.467, 0.4),
				Vector3(0.5, 0.633, 0.4),
				Vector3(0.8, 0.98, 0.8),
			],
			"link": 0.06,
			"stop": 1.0,
			"recover": 0.55,
			"range": Vector2(0.0, 2.4),
			"weight": 0.7,
			"then": [&"slip_away"],
		},
		# Sai do chão com os joelhos dobrados e a lâmina no alto, e desce em cima dele.
		&"heart_seeker":
		{
			"heavy": true,
			"clip": &"armor/Assassin_Leap",
			"with": [&"both"],
			"strikes": [Vector4(0.72, 1.2, 2.3, 70.0)],
			"steps": [Vector3(0.2, 0.7, 5.0)],
			"hop": 1.25,
			"link": 0.1,
			"stop": 1.0,
			"recover": 0.8,
			"range": Vector2(1.8, 6.4),
			"weight": 0.9,
			"chases": true,
			"slams": true,
			"then": [&"spin_cut", &"slip_away"],
		},
		# Um mortal para trás; de lá ela volta voando.
		&"slip_away":
		{
			"clip": &"armor/Assassin_Away",
			"strikes": [],
			"steps": [Vector3(0.1, 0.44, -4.2)],
			"hop": 1.0,
			"recover": 0.52,
			"range": Vector2(0.0, 3.0),
			"weight": 0.25,
			"carry": 0.0,
			"then": [&"dash_stab", &"heart_seeker"],
		},
	},
}
## De onde sai o tiro, no osso da mão: a ponta da besta, a cabeça do cajado e a palma esquerda.
const BOLT_LEAVES: Array = ["hand_r", Vector3(-0.02, 0.68, 0.14)]
const ORB_LEAVES: Array = ["hand_r", Vector3(-0.02, 0.08, 1.16)]
const PALM_LEAVES: Array = ["hand_l", Vector3(0.0, 0.16, 0.0)]
const CROSSBOW: Dictionary = {
	"name": "armor_archer",
	"power": 0.7,
	"rest": 1.6,
	"chain": 3,
	"moves":
	{
		&"bolt":
		{
			"clip": &"armor/Archer_Bolt",
			"leaves": BOLT_LEAVES,
			"strikes": [Vector4(0.4, 1.0, 0.0, 0.0)],
			"recover": 0.9,
			"range": Vector2(5.0, 25.0),
			"weight": 1.2,
			"shoots": 1,
			"then": [&"quick_bolt", &"roll_bolt", &"three_bolts"],
		},
		# Um passo largo para o lado, baixo, e do quadril com uma mão só.
		&"quick_bolt":
		{
			"clip": &"armor/Archer_Hip",
			"leaves": BOLT_LEAVES,
			"strikes": [Vector4(0.28, 0.7, 0.0, 0.0)],
			"recover": 0.6,
			"range": Vector2(4.0, 25.0),
			"weight": 0.6,
			"shoots": 1,
			"then": [&"roll_bolt", &"three_bolts", &"bolt"],
		},
		# Escorrega para um joelho, e três de uma vez.
		&"three_bolts":
		{
			"clip": &"armor/Archer_Kneel",
			"leaves": BOLT_LEAVES,
			"strikes": [Vector4(0.65, 0.6, 0.0, 0.0)],
			"recover": 0.95,
			"range": Vector2(4.0, 16.0),
			"weight": 0.8,
			"shoots": 3,
		},
		# Salta para longe dele e atira do alto.
		&"step_bolt":
		{
			"clip": &"armor/Archer_Leap",
			"leaves": BOLT_LEAVES,
			"strikes": [Vector4(0.45, 0.8, 0.0, 0.0)],
			"steps": [Vector3(0.1, 0.6, -4.2)],
			"hop": 0.75,
			"recover": 0.75,
			"range": Vector2(0.0, 9.0),
			"weight": 0.9,
			"shoots": 1,
			"then": [&"roll_bolt", &"quick_bolt"],
		},
		# Rola para o lado e já levanta mirando.
		&"roll_bolt":
		{
			"clip": &"armor/Archer_Roll",
			"leaves": BOLT_LEAVES,
			"strikes": [Vector4(0.733, 0.8, 0.0, 0.0)],
			"aside": Vector3(0.05, 0.46, 3.2),
			"recover": 0.8,
			"range": Vector2(3.0, 20.0),
			"weight": 0.8,
			"shoots": 1,
			"then": [&"bolt", &"three_bolts"],
		},
		&"stock_kick":
		{
			"clip": &"armor/Archer_Kick",
			"with": [&"foot"],
			"strikes": [Vector4(0.38, 0.6, 2.3, 80.0)],
			"steps": [Vector3(0.2, 0.38, 0.5)],
			"stop": 1.2,
			"recover": 0.6,
			"range": Vector2(0.0, 2.4),
			"weight": 1.6,
			"breaks": true,
			"then": [&"step_bolt"],
		},
	},
}
const MAGE: Dictionary = {
	"name": "armor_mage",
	"power": 0.7,
	"rest": 1.7,
	"chain": 4,
	"moves":
	{
		# O cajado dá a volta por trás e por cima da cabeça, e aponta.
		&"orb":
		{
			"clip": &"armor/Mage_Orb",
			"leaves": ORB_LEAVES,
			"strikes": [Vector4(0.5, 1.0, 0.0, 0.0)],
			"recover": 0.7,
			"range": Vector2(3.0, 20.0),
			"weight": 1.2,
			"shoots": 1,
			"then": [&"second_orb", &"palm_orb", &"orb_fan"],
		},
		&"second_orb":
		{
			"clip": &"armor/Mage_Back_Orb",
			"leaves": ORB_LEAVES,
			"strikes": [Vector4(0.34, 0.7, 0.0, 0.0)],
			"link": 0.02,
			"recover": 0.6,
			"range": Vector2(3.0, 20.0),
			"weight": 0.3,
			"shoots": 1,
			"then": [&"palm_orb", &"orb_fan"],
		},
		# A mesma, com a outra mão: as duas se alternam.
		&"palm_orb":
		{
			"clip": &"armor/Mage_Palm_Orb",
			"with": [&"off"],
			"leaves": PALM_LEAVES,
			"strikes": [Vector4(0.34, 0.7, 0.0, 0.0)],
			"link": 0.02,
			"recover": 0.6,
			"range": Vector2(3.0, 20.0),
			"weight": 0.3,
			"shoots": 1,
			"then": [&"second_orb", &"orb_fan"],
		},
		# Ergue-se do chão com os braços abertos, e o pé do cajado desce nele.
		&"orb_fan":
		{
			"clip": &"armor/Mage_Fan",
			"leaves": ORB_LEAVES,
			"strikes": [Vector4(0.85, 0.65, 0.0, 0.0)],
			"steps": [Vector3(0.3, 0.84, -0.01)],
			"hop": 0.45,
			"recover": 0.75,
			"range": Vector2(3.0, 16.0),
			"weight": 0.8,
			"shoots": 3,
		},
		&"staff_sweep":
		{
			"clip": &"armor/Mage_Sweep",
			"strikes": [Vector4(0.45, 0.5, 2.8, 200.0), Vector4(0.95, 0.65, 2.8, 100.0)],
			"steps": [Vector3(0.26, 0.45, 0.7), Vector3(0.72, 0.95, 0.9)],
			"stop": 1.5,
			"recover": 0.58,
			"range": Vector2(0.0, 2.8),
			"weight": 1.6,
			"rounds": true,
			"then": [&"blink_back"],
		},
		# Gira no ar para longe, o cajado entre os dois.
		&"blink_back":
		{
			"clip": &"armor/Mage_Blink",
			"strikes": [],
			"steps": [Vector3(0.1, 0.46, -4.6)],
			"hop": 0.6,
			"recover": 0.54,
			"range": Vector2(0.0, 5.0),
			"weight": 0.5,
			"carry": 0.0,
			"then": [&"second_orb", &"palm_orb", &"orb_fan"],
		},
	},
}
