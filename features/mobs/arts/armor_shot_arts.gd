class_name ArmorShotArts
extends RefCounted
## O repertório das armaduras vivas que lutam de longe (ArmorTactics; ArtBook diz o formato; as de
## lâmina na mão estão em ArmorArts). Os clipes são delas (tools_src/armor_moves.py), e os segundos
## daqui são os quadros de lá. Referências, para o ritmo: os dodges atirando de Devil May Cry, os
## catalisadores de Genshin Impact e a lança do vídeo do dono (staff_vault).
##
## O arqueiro nunca atira duas vezes do mesmo lugar; a maga alterna o cajado e a palma, e quem chega
## perto leva o cajado e os pés dela. Números do Claude, dono não escolheu.

## De onde sai o tiro, no osso da mão: a ponta da besta, a cabeça do cajado e a palma esquerda.
const BOLT_LEAVES: Array = ["hand_r", Vector3(-0.02, 0.68, 0.14)]
const ORB_LEAVES: Array = ["hand_r", Vector3(-0.02, 0.08, 1.16)]
const PALM_LEAVES: Array = ["hand_l", Vector3(0.0, 0.16, 0.0)]
## O orbe solto na fuga prende os pés do herói por isto (s).
const PARTING_BINDS: float = 1.3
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
			"stop": 1.4,
			"recover": 0.58,
			"range": Vector2(0.0, 2.8),
			"weight": 1.6,
			"rounds": true,
			"then": [&"blink_back", &"staff_vault"],
		},
		# Varre rente, finca o cajado e dá duas voltas deitada em redor dele, com os pés na frente.
		&"staff_vault":
		{
			"clip": &"armor/Mage_Vault",
			"with": [&"main", &"foot"],
			"strikes":
			[
				Vector4(0.347, 0.4, 2.8, 360.0),
				Vector4(0.7, 0.4, 2.5, 360.0),
				Vector4(0.913, 0.5, 2.5, 360.0),
			],
			"steps": [Vector3(0.18, 0.347, 0.7)],
			"link": 0.1,
			"stop": 1.4,
			"recover": 0.87,
			"range": Vector2(0.0, 2.7),
			"weight": 1.3,
			"rounds": true,
			"then": [&"blink_back"],
		},
		# Correndo dele, de costas (ArmorTactics): a palma para trás por cima do ombro esquerdo, ou o
		# cajado do outro lado; quem corre atrás leva os dois.
		&"parting_orb":
		{
			"clip": &"armor/Mage_Parting",
			"with": [&"off"],
			"leaves": PALM_LEAVES,
			"roams": true,
			"asked": true,
			"prey_at": PI,
			"binds": PARTING_BINDS,
			"strikes": [Vector4(0.45, 0.6, 0.0, 0.0)],
			"recover": 0.42,
			"range": Vector2(0.0, 11.0),
			"carry": 0.2,
			"chain": 2,
			"shoots": 1,
			"then": [&"parting_staff"],
		},
		&"parting_staff":
		{
			"clip": &"armor/Mage_Parting_Staff",
			"leaves": ORB_LEAVES,
			"roams": true,
			"asked": true,
			"prey_at": -PI,
			"binds": PARTING_BINDS,
			"strikes": [Vector4(0.45, 0.6, 0.0, 0.0)],
			"recover": 0.42,
			"range": Vector2(0.0, 11.0),
			"carry": 0.2,
			"chain": 2,
			"shoots": 1,
			"then": [&"parting_orb"],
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
		# Correu dele até não poder mais (ArmorSkirmish): o cajado no chão, e ela pendurada nele,
		# arfando. É a vez do herói.
		&"catch_breath":
		{
			"clip": &"armor/Mage_Winded",
			"strikes": [],
			"asked": true,
			"recover": 2.0,
			"blend": 0.16,
			"range": Vector2(0.0, 11.0),
			"carry": 0.0,
		},
	},
}
