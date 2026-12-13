class_name Trailer4Rigs
extends RefCounted
## Movimentos de câmera do trailer "Ascend" (CineRig): todos atrás dela, vendo o que ela vê.

const SHOULDER: Dictionary = {
	"mode": "over_shoulder", "distance": 3.2, "height": 1.75, "side": 0.8, "lag": 0.25
}
const SHOULDER_LEFT: Dictionary = {
	"mode": "over_shoulder", "distance": 3.4, "height": 1.8, "side": -0.8, "lag": 0.25
}
const SHOULDER_WIDE: Dictionary = {
	"mode": "over_shoulder", "distance": 4.6, "height": 2.4, "side": 0.6, "lag": 0.3
}
const LOOK_AROUND: Dictionary = {
	"mode": "over_shoulder",
	"distance": 3.0,
	"height": 1.7,
	"side": 0.7,
	"lag": 0.3,
	"sweep": Vector2(22.0, 3.0)
}
const CHASE: Dictionary = {"mode": "chase", "distance": 4.4, "height": 1.9, "lag": 0.3}
const CRANE_BACK: Dictionary = {
	"mode": "crane",
	"from": Vector3(1.6, 1.6, -3.4),
	"to": Vector3(-1.4, 2.7, -5.0),
	"seconds": 3.0,
	"aim_from": Vector3(0.0, 1.5, 3.0),
	"aim_to": Vector3(0.0, 2.2, 12.0),
	"fov_from": 46.0,
	"fov_to": 56.0,
	"lag": 0.22,
	"hold_heading": true
}
const CRANE_SKY: Dictionary = {
	"mode": "crane",
	"from": Vector3(0.8, 1.5, -3.2),
	"to": Vector3(1.2, 1.9, -6.5),
	"seconds": 30.0,
	"aim_from": Vector3(0.0, 1.8, 5.0),
	"aim_to": Vector3(0.0, 24.0, 60.0),
	"fov_from": 50.0,
	"fov_to": 66.0,
	"lag": 0.4,
	"hold_heading": true
}
