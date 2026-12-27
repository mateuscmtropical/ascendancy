class_name PoseRigs
extends RefCounted
## Os esqueletos sem arma do PoseClips (que diz o formato).

const WOLF: Dictionary = {
	"legs":
	[
		["shoulder.L", "forearm.L", "forefoot.L", Vector3(0, 0, -1)],
		["shoulder.R", "forearm.R", "forefoot.R", Vector3(0, 0, -1)],
		["thigh.L", "shin.L", "hindfoot.L", Vector3(0, 0, 1)],
		["thigh.R", "shin.R", "hindfoot.R", Vector3(0, 0, 1)],
	],
}
## hands, de quem luta de mãos livres: [braço, antebraço, ponta da mão em repouso, cotovelo, nome na
## pose]; stretches, os ossos que saem do lugar quando o braço estica.
const SLIME: Dictionary = {
	"legs":
	[
		["thigh.L", "shin.L", "foot.L", Vector3(0.3, 0, 1)],
		["thigh.R", "shin.R", "foot.R", Vector3(-0.3, 0, 1)]
	],
	"hands":
	[
		["arm.L", "forearm.L", Vector3(0.47, 0.66, 0), Vector3(0.6, -0.5, -0.6), "hand.L"],
		["arm.R", "forearm.R", Vector3(-0.47, 0.66, 0), Vector3(-0.6, -0.5, -0.6), "hand.R"]
	],
	"stretches": ["forearm.L", "forearm.R"],
}
