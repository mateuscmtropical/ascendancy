class_name WildsPlaceForms
extends RefCounted
## As medidas e as cores das peças de cidade e vila feitas de formas simples, onde a arte ainda não
## tem modelo: cerca, pórtico, canteiro, varal, fileira de horta, lenha, meda de feno, poço, quadro
## de avisos, janela, tina de flores e espantalho. Só dados; quem monta a malha é WildsPlaceShapes.

enum Form { BOX, PRISM, CYLINDER, CONE, BALL }

const WOOD: Color = Color(0.5, 0.34, 0.2)
const DARK_WOOD: Color = Color(0.33, 0.22, 0.14)
const PALE_WOOD: Color = Color(0.72, 0.56, 0.36)
const STONE: Color = Color(0.66, 0.62, 0.56)
const DARK_STONE: Color = Color(0.48, 0.46, 0.44)
const PLASTER: Color = Color(0.93, 0.89, 0.79)
const ROOF: Color = Color(0.66, 0.29, 0.18)
const SLATE: Color = Color(0.33, 0.38, 0.5)
const SOIL: Color = Color(0.36, 0.25, 0.17)
const LEAF: Color = Color(0.36, 0.58, 0.2)
const DARK_LEAF: Color = Color(0.2, 0.4, 0.15)
const PALE_LEAF: Color = Color(0.58, 0.72, 0.3)
const HAY: Color = Color(0.86, 0.7, 0.34)
const LINEN: Color = Color(0.95, 0.93, 0.88)
const BLUE_CLOTH: Color = Color(0.33, 0.5, 0.68)
const RED_CLOTH: Color = Color(0.74, 0.28, 0.22)
const FLOWER: Color = Color(0.82, 0.3, 0.38)
const SALVIA: Color = Color(0.82, 0.12, 0.12)
const PALE_FLOWER: Color = Color(0.98, 0.82, 0.4)
const SHUTTER: Color = Color(0.2, 0.42, 0.4)
const GLASS: Color = Color(0.2, 0.29, 0.42)
const LAMP: Color = Color(1.0, 0.82, 0.45)
## Cada forma: [Form, tamanho, meio, cor, giro em graus (opcional)]. Cerca e fileira de horta têm
## comprimento 1 em X e a escala da peça as estica.
const FORMS: Dictionary[StringName, Array] = {
	&"fence":
	[
		[Form.BOX, Vector3(0.055, 1.15, 0.13), Vector3(-0.47, 0.5, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(1.0, 0.1, 0.05), Vector3(0.0, 0.36, 0.0), WOOD],
		[Form.BOX, Vector3(1.0, 0.1, 0.05), Vector3(0.0, 0.76, 0.0), WOOD],
		[Form.BOX, Vector3(0.05, 0.86, 0.035), Vector3(-0.32, 0.5, 0.045), PALE_WOOD],
		[Form.BOX, Vector3(0.05, 0.93, 0.035), Vector3(-0.17, 0.52, 0.045), PALE_WOOD],
		[Form.BOX, Vector3(0.05, 0.84, 0.035), Vector3(-0.02, 0.49, 0.045), PALE_WOOD],
		[Form.BOX, Vector3(0.05, 0.92, 0.035), Vector3(0.13, 0.52, 0.045), PALE_WOOD],
		[Form.BOX, Vector3(0.05, 0.87, 0.035), Vector3(0.28, 0.5, 0.045), PALE_WOOD],
		[Form.BOX, Vector3(0.05, 0.91, 0.035), Vector3(0.43, 0.51, 0.045), PALE_WOOD],
	],
	&"village_gate":
	[
		[Form.BOX, Vector3(1.5, 0.5, 1.5), Vector3(-4.5, 0.2, 0.0), DARK_STONE],
		[Form.BOX, Vector3(1.5, 0.5, 1.5), Vector3(4.5, 0.2, 0.0), DARK_STONE],
		[Form.BOX, Vector3(1.15, 2.9, 1.15), Vector3(-4.5, 1.6, 0.0), STONE],
		[Form.BOX, Vector3(1.15, 2.9, 1.15), Vector3(4.5, 1.6, 0.0), STONE],
		[Form.BOX, Vector3(1.45, 0.25, 1.45), Vector3(-4.5, 3.1, 0.0), DARK_STONE],
		[Form.BOX, Vector3(1.45, 0.25, 1.45), Vector3(4.5, 3.1, 0.0), DARK_STONE],
		[Form.BOX, Vector3(0.45, 2.0, 0.45), Vector3(-4.5, 4.1, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(0.45, 2.0, 0.45), Vector3(4.5, 4.1, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(10.6, 0.42, 0.42), Vector3(0.0, 4.5, 0.0), WOOD],
		[Form.BOX, Vector3(10.0, 0.28, 0.32), Vector3(0.0, 5.15, 0.0), WOOD],
		[
			Form.BOX,
			Vector3(0.22, 1.6, 0.22),
			Vector3(-3.6, 3.95, 0.0),
			WOOD,
			Vector3(0.0, 0.0, -45.0)
		],
		[
			Form.BOX,
			Vector3(0.22, 1.6, 0.22),
			Vector3(3.6, 3.95, 0.0),
			WOOD,
			Vector3(0.0, 0.0, 45.0)
		],
		[
			Form.PRISM,
			Vector3(2.7, 1.25, 11.6),
			Vector3(0.0, 5.95, 0.0),
			ROOF,
			Vector3(0.0, 90.0, 0.0)
		],
		[Form.BOX, Vector3(3.4, 0.95, 0.14), Vector3(0.0, 3.62, 0.0), PALE_WOOD],
		[Form.BOX, Vector3(3.6, 0.12, 0.2), Vector3(0.0, 4.12, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(3.6, 0.12, 0.2), Vector3(0.0, 3.12, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(0.34, 0.5, 0.34), Vector3(-2.75, 3.85, 0.0), LAMP],
		[Form.BOX, Vector3(0.34, 0.5, 0.34), Vector3(2.75, 3.85, 0.0), LAMP],
		[Form.BOX, Vector3(0.46, 0.1, 0.46), Vector3(-2.75, 4.15, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(0.46, 0.1, 0.46), Vector3(2.75, 4.15, 0.0), DARK_WOOD],
	],
	&"flower_bed":
	[
		[Form.BOX, Vector3(2.3, 0.2, 0.9), Vector3(0.0, 0.08, 0.0), STONE],
		[Form.BOX, Vector3(2.1, 0.06, 0.7), Vector3(0.0, 0.18, 0.0), SOIL],
		[Form.BALL, Vector3(0.5, 0.34, 0.66), Vector3(-0.84, 0.28, 0.0), LEAF],
		[Form.BALL, Vector3(0.5, 0.34, 0.66), Vector3(-0.42, 0.28, 0.0), DARK_LEAF],
		[Form.BALL, Vector3(0.5, 0.34, 0.66), Vector3(0.0, 0.28, 0.0), LEAF],
		[Form.BALL, Vector3(0.5, 0.34, 0.66), Vector3(0.42, 0.28, 0.0), DARK_LEAF],
		[Form.BALL, Vector3(0.5, 0.34, 0.66), Vector3(0.84, 0.28, 0.0), LEAF],
		[Form.CONE, Vector3(0.13, 0.42, 0.13), Vector3(-0.98, 0.56, 0.2), SALVIA],
		[Form.CONE, Vector3(0.13, 0.34, 0.13), Vector3(-0.86, 0.56, -0.22), SALVIA],
		[Form.CONE, Vector3(0.13, 0.48, 0.13), Vector3(-0.75, 0.56, 0.02), SALVIA],
		[Form.CONE, Vector3(0.13, 0.42, 0.13), Vector3(-0.64, 0.56, 0.2), SALVIA],
		[Form.CONE, Vector3(0.13, 0.34, 0.13), Vector3(-0.52, 0.56, -0.22), SALVIA],
		[Form.CONE, Vector3(0.13, 0.48, 0.13), Vector3(-0.4, 0.56, 0.02), SALVIA],
		[Form.CONE, Vector3(0.13, 0.42, 0.13), Vector3(-0.29, 0.56, 0.2), SALVIA],
		[Form.CONE, Vector3(0.13, 0.34, 0.13), Vector3(-0.17, 0.56, -0.22), SALVIA],
		[Form.CONE, Vector3(0.13, 0.48, 0.13), Vector3(-0.06, 0.56, 0.02), SALVIA],
		[Form.CONE, Vector3(0.13, 0.42, 0.13), Vector3(0.06, 0.56, 0.2), SALVIA],
		[Form.CONE, Vector3(0.13, 0.34, 0.13), Vector3(0.17, 0.56, -0.22), SALVIA],
		[Form.CONE, Vector3(0.13, 0.48, 0.13), Vector3(0.29, 0.56, 0.02), SALVIA],
		[Form.CONE, Vector3(0.13, 0.42, 0.13), Vector3(0.4, 0.56, 0.2), SALVIA],
		[Form.CONE, Vector3(0.13, 0.34, 0.13), Vector3(0.52, 0.56, -0.22), SALVIA],
		[Form.CONE, Vector3(0.13, 0.48, 0.13), Vector3(0.63, 0.56, 0.02), SALVIA],
		[Form.CONE, Vector3(0.13, 0.42, 0.13), Vector3(0.75, 0.56, 0.2), SALVIA],
		[Form.CONE, Vector3(0.13, 0.34, 0.13), Vector3(0.86, 0.56, -0.22), SALVIA],
		[Form.CONE, Vector3(0.13, 0.48, 0.13), Vector3(0.98, 0.56, 0.02), SALVIA],
	],
	&"clothesline":
	[
		[Form.BOX, Vector3(0.12, 2.2, 0.12), Vector3(-2.4, 1.05, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(0.12, 2.2, 0.12), Vector3(2.4, 1.05, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(0.1, 0.1, 0.9), Vector3(-2.4, 2.05, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(0.1, 0.1, 0.9), Vector3(2.4, 2.05, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(4.8, 0.03, 0.03), Vector3(0.0, 2.02, 0.35), PALE_WOOD],
		[Form.BOX, Vector3(4.8, 0.03, 0.03), Vector3(0.0, 2.02, -0.35), PALE_WOOD],
		[
			Form.BOX,
			Vector3(1.1, 1.25, 0.04),
			Vector3(-1.5, 1.4, 0.35),
			LINEN,
			Vector3(4.0, 0.0, 0.0)
		],
		[
			Form.BOX,
			Vector3(0.8, 0.8, 0.04),
			Vector3(-0.3, 1.62, 0.35),
			BLUE_CLOTH,
			Vector3(-5.0, 0.0, 0.0)
		],
		[
			Form.BOX,
			Vector3(1.3, 1.1, 0.04),
			Vector3(1.2, 1.47, 0.35),
			LINEN,
			Vector3(5.0, 0.0, 0.0)
		],
		[
			Form.BOX,
			Vector3(0.7, 0.9, 0.04),
			Vector3(-0.9, 1.57, -0.35),
			RED_CLOTH,
			Vector3(5.0, 0.0, 0.0)
		],
		[
			Form.BOX,
			Vector3(1.2, 1.2, 0.04),
			Vector3(0.6, 1.42, -0.35),
			LINEN,
			Vector3(-4.0, 0.0, 0.0)
		],
	],
	&"crop_row":
	[
		[
			Form.PRISM,
			Vector3(0.95, 0.24, 1.0),
			Vector3(0.0, 0.08, 0.0),
			SOIL,
			Vector3(0.0, 90.0, 0.0)
		],
		[Form.BALL, Vector3(0.17, 0.42, 0.42), Vector3(-0.39, 0.3, 0.0), LEAF],
		[Form.BALL, Vector3(0.19, 0.5, 0.48), Vector3(-0.13, 0.33, 0.03), PALE_LEAF],
		[Form.BALL, Vector3(0.17, 0.4, 0.4), Vector3(0.13, 0.29, -0.02), LEAF],
		[Form.BALL, Vector3(0.18, 0.46, 0.44), Vector3(0.38, 0.31, 0.02), PALE_LEAF],
	],
	&"woodpile":
	[
		[
			Form.CYLINDER,
			Vector3(0.34, 1.5, 0.34),
			Vector3(-0.72, 0.17, 0.0),
			WOOD,
			Vector3(90.0, 0.0, 0.0)
		],
		[
			Form.CYLINDER,
			Vector3(0.36, 1.4, 0.36),
			Vector3(-0.36, 0.18, 0.0),
			PALE_WOOD,
			Vector3(90.0, 0.0, 0.0)
		],
		[
			Form.CYLINDER,
			Vector3(0.34, 1.5, 0.34),
			Vector3(0.0, 0.17, 0.0),
			WOOD,
			Vector3(90.0, 0.0, 0.0)
		],
		[
			Form.CYLINDER,
			Vector3(0.36, 1.45, 0.36),
			Vector3(0.36, 0.18, 0.0),
			DARK_WOOD,
			Vector3(90.0, 0.0, 0.0)
		],
		[
			Form.CYLINDER,
			Vector3(0.34, 1.5, 0.34),
			Vector3(0.72, 0.17, 0.0),
			PALE_WOOD,
			Vector3(90.0, 0.0, 0.0)
		],
		[
			Form.CYLINDER,
			Vector3(0.34, 1.4, 0.34),
			Vector3(-0.54, 0.47, 0.0),
			DARK_WOOD,
			Vector3(90.0, 0.0, 0.0)
		],
		[
			Form.CYLINDER,
			Vector3(0.35, 1.5, 0.35),
			Vector3(-0.18, 0.48, 0.0),
			PALE_WOOD,
			Vector3(90.0, 0.0, 0.0)
		],
		[
			Form.CYLINDER,
			Vector3(0.34, 1.45, 0.34),
			Vector3(0.18, 0.47, 0.0),
			WOOD,
			Vector3(90.0, 0.0, 0.0)
		],
		[
			Form.CYLINDER,
			Vector3(0.35, 1.5, 0.35),
			Vector3(0.54, 0.48, 0.0),
			WOOD,
			Vector3(90.0, 0.0, 0.0)
		],
		[
			Form.CYLINDER,
			Vector3(0.34, 1.4, 0.34),
			Vector3(-0.36, 0.77, 0.0),
			WOOD,
			Vector3(90.0, 0.0, 0.0)
		],
		[
			Form.CYLINDER,
			Vector3(0.34, 1.5, 0.34),
			Vector3(0.0, 0.77, 0.0),
			DARK_WOOD,
			Vector3(90.0, 0.0, 0.0)
		],
		[
			Form.CYLINDER,
			Vector3(0.34, 1.4, 0.34),
			Vector3(0.36, 0.77, 0.0),
			PALE_WOOD,
			Vector3(90.0, 0.0, 0.0)
		],
	],
	&"haystack":
	[
		[Form.CYLINDER, Vector3(2.7, 1.3, 2.7), Vector3(0.0, 0.6, 0.0), HAY],
		[Form.CONE, Vector3(3.0, 1.9, 3.0), Vector3(0.0, 2.1, 0.0), HAY],
		[Form.BOX, Vector3(0.12, 3.6, 0.12), Vector3(0.0, 1.8, 0.0), DARK_WOOD],
	],
	&"well":
	[
		[Form.CYLINDER, Vector3(2.0, 0.95, 2.0), Vector3(0.0, 0.45, 0.0), STONE],
		[Form.CYLINDER, Vector3(2.25, 0.16, 2.25), Vector3(0.0, 0.98, 0.0), DARK_STONE],
		[Form.CYLINDER, Vector3(1.5, 0.04, 1.5), Vector3(0.0, 1.06, 0.0), SLATE],
		[Form.BOX, Vector3(0.16, 2.2, 0.16), Vector3(-0.95, 1.9, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(0.16, 2.2, 0.16), Vector3(0.95, 1.9, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(2.0, 0.14, 0.14), Vector3(0.0, 2.35, 0.0), WOOD],
		[
			Form.PRISM,
			Vector3(2.1, 0.9, 2.7),
			Vector3(0.0, 3.35, 0.0),
			ROOF,
			Vector3(0.0, 90.0, 0.0)
		],
		[Form.CYLINDER, Vector3(0.36, 0.36, 0.36), Vector3(0.0, 1.5, 0.0), PALE_WOOD],
	],
	&"notice_board":
	[
		[Form.BOX, Vector3(0.14, 2.3, 0.14), Vector3(-1.0, 1.1, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(0.14, 2.3, 0.14), Vector3(1.0, 1.1, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(2.1, 1.1, 0.08), Vector3(0.0, 1.45, 0.0), WOOD],
		[
			Form.PRISM,
			Vector3(0.7, 0.36, 2.6),
			Vector3(0.0, 2.35, 0.0),
			ROOF,
			Vector3(0.0, 90.0, 0.0)
		],
		[
			Form.BOX,
			Vector3(0.46, 0.6, 0.02),
			Vector3(-0.62, 1.5, 0.06),
			LINEN,
			Vector3(0.0, 0.0, 3.0)
		],
		[
			Form.BOX,
			Vector3(0.5, 0.42, 0.02),
			Vector3(0.02, 1.6, 0.06),
			LINEN,
			Vector3(0.0, 0.0, -4.0)
		],
		[
			Form.BOX,
			Vector3(0.42, 0.56, 0.02),
			Vector3(0.64, 1.42, 0.06),
			PALE_WOOD,
			Vector3(0.0, 0.0, 2.0)
		],
	],
	&"side_window":
	[
		[Form.BOX, Vector3(1.16, 1.36, 0.12), Vector3(0.0, 1.8, 0.0), LINEN],
		[Form.BOX, Vector3(0.96, 1.16, 0.14), Vector3(0.0, 1.8, 0.0), GLASS],
		[Form.BOX, Vector3(0.06, 1.16, 0.18), Vector3(0.0, 1.8, 0.0), LINEN],
		[Form.BOX, Vector3(0.96, 0.06, 0.18), Vector3(0.0, 1.95, 0.0), LINEN],
		[Form.BOX, Vector3(1.4, 0.12, 0.3), Vector3(0.0, 2.54, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(0.5, 1.3, 0.16), Vector3(-0.86, 1.8, 0.0), SHUTTER],
		[Form.BOX, Vector3(0.5, 1.3, 0.16), Vector3(0.86, 1.8, 0.0), SHUTTER],
		[Form.BOX, Vector3(1.3, 0.24, 0.34), Vector3(0.0, 1.0, 0.14), WOOD],
		[Form.BALL, Vector3(0.74, 0.34, 0.36), Vector3(-0.3, 1.14, 0.15), DARK_LEAF],
		[Form.BALL, Vector3(0.74, 0.3, 0.36), Vector3(0.32, 1.14, 0.16), LEAF],
		[Form.BALL, Vector3(0.14, 0.14, 0.14), Vector3(-0.5, 1.27, 0.15), FLOWER],
		[Form.BALL, Vector3(0.14, 0.14, 0.14), Vector3(-0.26, 1.32, 0.27), LINEN],
		[Form.BALL, Vector3(0.14, 0.14, 0.14), Vector3(-0.02, 1.27, 0.15), PALE_FLOWER],
		[Form.BALL, Vector3(0.14, 0.14, 0.14), Vector3(0.24, 1.32, 0.27), FLOWER],
		[Form.BALL, Vector3(0.14, 0.14, 0.14), Vector3(0.48, 1.27, 0.15), LINEN],
	],
	&"flower_tub":
	[
		[Form.CYLINDER, Vector3(0.8, 0.5, 0.8), Vector3(0.0, 0.25, 0.0), WOOD],
		[Form.CYLINDER, Vector3(0.86, 0.07, 0.86), Vector3(0.0, 0.4, 0.0), DARK_STONE],
		[Form.BALL, Vector3(0.86, 0.5, 0.86), Vector3(0.0, 0.6, 0.0), DARK_LEAF],
		[Form.BALL, Vector3(0.5, 0.44, 0.5), Vector3(0.12, 0.74, 0.08), LEAF],
		[Form.BALL, Vector3(0.16, 0.16, 0.16), Vector3(-0.24, 0.82, 0.18), FLOWER],
		[Form.BALL, Vector3(0.15, 0.15, 0.15), Vector3(0.1, 0.96, 0.16), LINEN],
		[Form.BALL, Vector3(0.16, 0.16, 0.16), Vector3(0.3, 0.84, -0.08), FLOWER],
		[Form.BALL, Vector3(0.15, 0.15, 0.15), Vector3(-0.12, 0.84, -0.22), PALE_FLOWER],
		[Form.BALL, Vector3(0.15, 0.15, 0.15), Vector3(0.02, 0.78, 0.36), PALE_FLOWER],
		[Form.BALL, Vector3(0.14, 0.14, 0.14), Vector3(-0.36, 0.7, -0.02), LINEN],
	],
	&"scarecrow":
	[
		[Form.BOX, Vector3(0.1, 2.0, 0.1), Vector3(0.0, 1.0, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(1.5, 0.09, 0.09), Vector3(0.0, 1.42, 0.0), DARK_WOOD],
		[Form.BOX, Vector3(0.62, 0.75, 0.3), Vector3(0.0, 1.22, 0.0), RED_CLOTH],
		[Form.BOX, Vector3(1.3, 0.2, 0.2), Vector3(0.0, 1.45, 0.0), RED_CLOTH],
		[Form.BALL, Vector3(0.4, 0.42, 0.4), Vector3(0.0, 1.85, 0.0), HAY],
		[Form.CYLINDER, Vector3(0.8, 0.05, 0.8), Vector3(0.0, 2.0, 0.0), HAY],
		[Form.CONE, Vector3(0.44, 0.4, 0.44), Vector3(0.0, 2.2, 0.0), HAY],
	],
}
