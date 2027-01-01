class_name ArmorArts
extends RefCounted
## O repertório das armaduras vivas de lâmina na mão, por classe (ArmorTactics; ArtBook diz o
## formato; quem atira está em ArmorShotArts). Os clipes são delas (tools_src/armor_moves.py), com
## todos os acertos dentro: os segundos daqui são os quadros de lá. Cada golpe termina onde o ligado
## começa (then). Referências, para o ritmo: os cavaleiros de Lothric e do Crisol, a Lâmina Negra e
## o vídeo do dono com espada, adagas e lança (oath_chain, dragged_edge, heel_wheel, grave_spiral).
##
## O guerreiro abre caminho com o escudo, gira e bate com o peso todo; a assassina não para entre
## um golpe e outro e some num mortal. Números do Claude, dono não escolheu.

## A distância de quem só sai a pedido, nunca por sorteio.
const NEVER: Vector2 = Vector2(INF, INF)
const WARRIOR: Dictionary = {
	"name": "living_armor",
	"power": 0.55,
	"chain": 4,
	"go_on": 0.75,
	"rush": 1.12,
	"rest": 1.35,
	"moves":
	{
		# Afunda com a lâmina atrás e varre de baixo.
		&"windup_cut":
		{
			"clip": &"armor/Warrior_Sweep",
			"strikes": [Vector4(0.5, 0.7, 2.9, 130.0)],
			"steps": [Vector3(0.3, 0.5, 1.0)],
			"link": 0.18,
			"stop": 1.35,
			"recover": 0.7,
			"range": Vector2(0.0, 2.9),
			"then": [&"rise_and_fall", &"rim_punch", &"oath_chain"],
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
			"strikes": [Vector4(0.533, 0.65, 2.8, 160.0)],
			"steps": [Vector3(0.14, 0.533, 1.2)],
			"link": 0.1,
			"stop": 1.35,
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
			"with": [&"face"],
			"strikes": [Vector4(0.34, 0.45, 2.2, 80.0)],
			"steps": [Vector3(0.16, 0.34, 1.3)],
			"link": 0.04,
			"stop": 1.1,
			"recover": 0.62,
			"range": Vector2(0.0, 2.6),
			"weight": 0.9,
			"breaks": true,
			"then": [&"windup_cut", &"oath_chain", &"measured_cuts"],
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
			"with": [&"face", &"main"],
			"strikes": [Vector4(0.7, 0.45, 2.1, 80.0), Vector4(1.067, 0.75, 2.8, 150.0)],
			"steps": [Vector3(0.1, 0.7, 5.0), Vector3(0.88, 1.067, 0.7)],
			"stop": 1.2,
			"recover": 0.65,
			"range": Vector2(3.0, 7.2),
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
			"stop": 1.4,
			"recover": 0.7,
			"range": Vector2(0.0, 2.8),
			"then": [&"rim_punch", &"statue_blow", &"long_thrust"],
		},
		# Sobe do quadril, desce em passada comprida, dá a volta rente e sobe de novo: uma frase só.
		&"oath_chain":
		{
			"clip": &"armor/Warrior_Chain",
			"strikes":
			[
				Vector4(0.42, 0.4, 2.8, 120.0),
				Vector4(0.833, 0.5, 2.8, 140.0),
				Vector4(1.4, 0.5, 2.9, 360.0),
				Vector4(1.813, 0.6, 2.8, 120.0),
			],
			"steps":
			[
				Vector3(0.24, 0.42, 0.9),
				Vector3(0.62, 0.833, 0.9),
				Vector3(1.15, 1.4, 1.0),
				Vector3(1.64, 1.813, 0.8),
			],
			"link": 0.12,
			"stop": 1.5,
			"recover": 0.75,
			"range": Vector2(0.0, 3.0),
			"weight": 0.8,
			"rounds": true,
			"then": [&"rim_punch", &"long_thrust"],
		},
		# Corre curvado com a ponta riscando o chão, rasga de baixo e cai de cima depois da volta.
		&"dragged_edge":
		{
			"clip": &"armor/Warrior_Drag",
			"strikes": [Vector4(0.62, 0.55, 2.8, 110.0), Vector4(1.167, 0.85, 2.9, 100.0)],
			"steps": [Vector3(0.08, 0.6, 5.6), Vector3(0.65, 1.083, 1.2)],
			"hops": [0.0, 0.6],
			"stop": 1.4,
			"recover": 0.83,
			"range": Vector2(3.4, 7.2),
			"chases": true,
			"slams": true,
			"then": [&"return_cut", &"rise_and_fall"],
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
	"rush": 1.1,
	"rest": 0.9,
	"ends": &"catch_breath",
	"moves":
	{
		&"twin_stab":
		{
			"clip": &"armor/Assassin_Stabs",
			"with": [&"main", &"off"],
			"strikes": [Vector4(0.28, 0.45, 2.2, 80.0), Vector4(0.5, 0.45, 2.2, 80.0)],
			"steps": [Vector3(0.14, 0.28, 0.9), Vector3(0.36, 0.5, 0.6)],
			"link": 0.06,
			"stop": 1.4,
			"recover": 0.45,
			"range": Vector2(0.0, 2.4),
			"weight": 1.3,
			"then": [&"slice", &"heel_wheel", &"closing_cut"],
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
			"then": [&"closing_cut", &"heel_wheel", &"spin_cut"],
		},
		# ...e os dois se fecham nele.
		&"closing_cut":
		{
			"clip": &"armor/Assassin_Rake",
			"with": [&"both"],
			"strikes": [Vector4(0.367, 0.7, 2.2, 110.0)],
			"steps": [Vector3(0.24, 0.367, 0.8)],
			"link": 0.14,
			"stop": 0.95,
			"recover": 0.5,
			"range": Vector2(0.0, 2.3),
			"weight": 0.8,
			"then": [&"spin_cut", &"slip_away", &"grave_spiral"],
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
		# As duas de cima para o lado, a mão no chão, e o calcanhar dá a volta rente por cima dela.
		&"heel_wheel":
		{
			"clip": &"armor/Assassin_Wheel",
			"with": [&"both", &"foot"],
			"strikes": [Vector4(0.32, 0.45, 2.2, 110.0), Vector4(0.647, 0.5, 2.3, 360.0)],
			"steps": [Vector3(0.16, 0.32, 0.8), Vector3(0.36, 0.52, 1.2)],
			"link": 0.06,
			"stops": [1.05, 0.95],
			"recover": 0.55,
			"range": Vector2(0.0, 2.4),
			"weight": 0.9,
			"rounds": true,
			"breaks": true,
			"then": [&"slip_away", &"twin_stab", &"flurry"],
		},
		&"dash_stab":
		{
			"clip": &"armor/Assassin_Dash",
			"strikes": [Vector4(0.42, 0.8, 2.3, 60.0)],
			"steps": [Vector3(0.2, 0.42, 5.0)],
			"stop": 1.0,
			"recover": 0.6,
			"range": Vector2(1.8, 6.4),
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
			"stops": [1.4, 1.4, 1.4, 1.0],
			"recover": 0.55,
			"range": Vector2(0.0, 2.4),
			"weight": 0.7,
			"then": [&"slip_away"],
		},
		# As duas cravadas no chão, e de lá ela se arranca deitada no ar, rodando no próprio corpo;
		# cai em pé e as duas se cruzam.
		&"grave_spiral":
		{
			"heavy": true,
			"clip": &"armor/Assassin_Screw",
			"with": [&"both"],
			"strikes":
			[
				Vector4(0.52, 0.5, 2.1, 90.0),
				Vector4(1.067, 0.25, 2.0, 90.0),
				Vector4(1.333, 0.25, 2.0, 90.0),
				Vector4(1.767, 0.7, 2.3, 120.0),
			],
			"steps": [Vector3(0.133, 0.487, 1.6), Vector3(0.867, 1.567, 5.0)],
			"hops": [0.5, 0.5],
			"link": 0.1,
			"stop": 1.2,
			"recover": 0.83,
			"range": Vector2(0.0, 4.6),
			"weight": 0.6,
			"chases": true,
			"slams": 1,
			"then": [&"slip_away"],
		},
		# Sai do chão de braços cruzados, abre no alto, e as duas descem com o peso todo.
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
		# O fim de toda cadeia: um punho no chão, a cabeça pendurada, o peito arfando. É a vez do herói
		# (ends): sem isto ela saía de lado na hora, e não havia quando bater nela.
		&"catch_breath":
		{
			"clip": &"armor/Assassin_Winded",
			"strikes": [],
			"recover": 1.05,
			"blend": 0.2,
			"range": NEVER,
		},
	},
}
