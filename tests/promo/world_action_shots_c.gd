class_name WorldActionShotsC
extends RefCounted
## Shots 23-33 (77.8-107.4 s): Late Act 3A & early Act 3B.

const SHOTS: Array[Dictionary] = [
	# 23. Exaggeration + Follow-through: full Cleave slicing the cottage from open south-east field.
	{
		"name": "cleave_cottage",
		"song_in": 77.8,
		"song_out": 80.6,
		"place": Vector2(199.85, 1.25),
		"facing_deg": 119.0,
		"time": 0.58,
		"lead_in": 1.1,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(2.8, 1.85, -3.2),
					"to": Vector3(2.0, 3.8, -4.4),
					"seconds": 2.8,
					"aim_from": Vector3(0.0, 1.6, 3.0),
					"aim_to": Vector3(0.0, 2.6, 11.4),
					"fov_from": 48.0,
					"fov_to": 54.0,
					"lag": 0.22,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-1.1, "go", [Vector3(0.0, 0.0, 3.6)], "run"],
			[-0.65, "cast", 1, Vector3(0.0, 1.8, 15.0), 1.25],
			[1.85, "go", [Vector3(4.5, 0.0, 8.0)], "run"],
		],
	},
	# 24. Staging + Follow-through: high 3/4 crane along the 24m ridge as whole hilltop slides off.
	{
		"name": "cleave_hill",
		"song_in": 80.6,
		"song_out": 83.6,
		"place": Vector2(219.6, -18.0),
		"facing_deg": -90.0,
		"time": 0.59,
		"lead_in": 1.15,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(4.2, 2.6, -4.6),
					"to": Vector3(7.5, 5.6, -3.0),
					"seconds": 3.0,
					"aim_from": Vector3(0.0, 1.8, 4.0),
					"aim_to": Vector3(0.0, 3.0, 14.0),
					"fov_from": 50.0,
					"fov_to": 58.0,
					"lag": 0.24,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-1.15, "go", [Vector3(0.0, 0.0, 3.6)], "run"],
			[-0.7, "cast", 1, Vector3(0.0, 2.0, 19.6), 1.4],
			[1.95, "go", [Vector3(-7.0, 0.0, 6.5)], "run"],
		],
	},
	# 25. Overlapping action: 3/4-front summon, Mula swooping in behind her, mount & gallop past.
	{
		"name": "summon_mid_battle",
		"song_in": 83.6,
		"song_out": 86.0,
		"place": Vector2(218.0, -16.0),
		"facing_deg": 55.0,
		"time": 0.60,
		"lead_in": 1.1,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": 118.0,
					"deg_per_second": -22.0,
					"distance": 4.8,
					"height": 1.85,
					"look_height": 1.45,
					"fov_from": 46.0,
					"fov_to": 52.0,
					"lag": 0.18,
					"seconds": 2.4,
					"clearance": 1.2,
				},
			],
		],
		"events":
		[
			[-1.1, "go", [Vector3(0.0, 0.0, 2.2)], "run"],
			[-0.8, "tap", "summon_mount"],
			[0.45, "mount"],
			[0.68, "go", [Vector3(1.0, 0.0, 56.0)], "run"],
			[1.55, "tap", "jump"],
		],
	},
	# 26. Appeal + Secondary action: 3/4-front firelit gallop & leap across moonlit forest clearing.
	{
		"name": "gallop_flames",
		"song_in": 86.0,
		"song_out": 88.5,
		"place": Vector2(-132.0, -96.0),
		"facing_deg": 135.0,
		"time": 0.61,
		"start": "mounted",
		"lead_in": 0.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "lead",
					"distance": 3.8,
					"height": 1.9,
					"side": 3.6,
					"look_height": 1.6,
					"fov_from": 46.0,
					"fov_to": 52.0,
					"lag": 0.14,
					"seconds": 2.5,
					"clearance": 1.4,
				},
			],
		],
		"events":
		[
			[-0.8, "go", [Vector3(2.0, 0.0, 26.0), Vector3(-2.5, 0.0, 92.0)], "run"],
			[1.1, "tap", "jump"],
		],
	},
	# 27. Exaggeration + Arcs: low-altitude Fire Turbo skim reflecting orange flames on the river.
	{
		"name": "turbo_river_skim",
		"song_in": 88.5,
		"song_out": 91.2,
		"place": Vector2(-324.0, -396.0),
		"facing_deg": 21.0,
		"time": 0.62,
		"start": "flying_mounted",
		"wide": true,
		"lead_in": 1.0,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "lead",
					"distance": 7.2,
					"height": 3.4,
					"side": -3.2,
					"look_height": 1.5,
					"fov_from": 54.0,
					"fov_to": 64.0,
					"roll_deg": 5.0,
					"lag": 0.16,
					"seconds": 2.7,
				},
			],
		],
		"events":
		[
			[-1.0, "go", [Vector3(-4.0, 22.0, 50.0), Vector3(8.0, 24.0, 125.0)], "run"],
			[-0.85, "double_tap", "jump"],
			[-0.65, "hold", "jump", 1.1],
			[0.35, "double_tap", "sprint"],
		],
	},
	# 28. Arcs + Slow-in/out: soaring climb toward the glowing moon into the 94s musical dip.
	{
		"name": "moonrise_ascent",
		"song_in": 91.2,
		"song_out": 94.0,
		"place": Vector2(-336.0, 96.0),
		"facing_deg": 62.0,
		"time": 0.63,
		"start": "flying_mounted",
		"wide": true,
		"lead_in": 1.0,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(-3.6, 2.8, -7.2),
					"to": Vector3(4.2, 4.4, -10.0),
					"seconds": 2.8,
					"aim_from": Vector3(0.0, 1.8, 0.0),
					"aim_to": Vector3(0.0, 3.8, 8.0),
					"fov_from": 52.0,
					"fov_to": 60.0,
					"lag": 0.3,
					"clearance": 1.8,
				},
			],
		],
		"events":
		[
			[-1.0, "go", [Vector3(-6.0, 44.0, 52.0), Vector3(12.0, 108.0, 175.0)], "run"],
			[-0.85, "double_tap", "jump"],
			[-0.65, "hold", "jump", 3.4],
		],
	},
	# --- ACT 3B: BREATHS & WORLD-SCALE SURGE (94.0 - 124.0 s) ---
	# 29. Timing + Staging: emotional 4s breath walking up to crest overlooking moonlit valley.
	{
		"name": "ridge_breath",
		"song_in": 94.0,
		"song_out": 98.0,
		"place": Vector2(-342.0, 94.3),
		"facing_deg": 106.0,
		"time": 0.64,
		"lead_in": 0.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": -35.0,
					"deg_per_second": 14.0,
					"distance": 3.4,
					"height": 1.55,
					"aim_from": Vector3(0.0, 1.35, 0.0),
					"aim_to": Vector3(0.0, 1.45, 5.0),
					"fov_from": 46.0,
					"fov_to": 54.0,
					"lag": 0.35,
					"seconds": 4.0,
					"hold_heading": true,
					"clearance": 1.3,
				},
			],
		],
		"events":
		[
			[-0.8, "mood", "focused"],
			[-0.8, "go", [Vector3(0.0, 0.0, 8.7)], "walk"],
			[2.2, "look_up", 18.0],
		],
	},
	# 30. Anticipation + Exaggeration: plunging off cliff crest into open valley with Fire Turbo.
	{
		"name": "ridge_turbo_dive",
		"song_in": 98.0,
		"song_out": 100.5,
		"place": Vector2(-336.0, 96.0),
		"facing_deg": 106.0,
		"time": 0.64,
		"start": "flying_mounted",
		"wide": true,
		"lead_in": 0.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": 72.0,
					"deg_per_second": 20.0,
					"distance": 8.4,
					"height": 2.8,
					"look_height": 1.5,
					"fov_from": 52.0,
					"fov_to": 62.0,
					"roll_deg": -7.0,
					"lag": 0.22,
					"seconds": 2.5,
				},
			],
		],
		"events":
		[
			[-0.8, "go", [Vector3(6.0, 8.0, 55.0), Vector3(-6.0, -24.0, 145.0)], "run"],
			[-0.65, "double_tap", "jump"],
			[-0.45, "hold", "jump", 0.6],
			[0.15, "double_tap", "sprint"],
			[0.25, "shake", 0.35],
		],
	},
	# 31. Follow-through + Appeal: early dismount straight into tight side-tracked flying kick.
	{
		"name": "forest_dismount_kick",
		"song_in": 100.5,
		"song_out": 102.8,
		"place": Vector2(362.0, -40.0),
		"facing_deg": 24.0,
		"time": 0.65,
		"start": "mounted",
		"lead_in": 0.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "side",
					"side": 3.4,
					"height": 1.55,
					"ahead": 0.8,
					"look_height": 1.25,
					"fov_from": 44.0,
					"fov_to": 48.0,
					"lag": 0.14,
					"seconds": 2.3,
					"clearance": 1.3,
				},
			],
		],
		"events":
		[
			[-0.8, "go", [Vector3(0.0, 0.0, 2.0)], "walk"],
			[-0.55, "dismount"],
			[-0.3, "mood", "effort"],
			[-0.25, "go", [Vector3(0.5, 0.0, 10.0), Vector3(-0.3, 0.0, 22.0)], "run"],
			[0.7, "tap", "attack_kick"],
			[1.05, "shake", 0.35],
			[1.4, "tap", "attack_punch"],
			[1.85, "tap", "attack_kick"],
		],
	},
	# 32. Anticipation + Staging: Fireball detonating cleanly into dense wilds trees at 20m.
	{
		"name": "fireball_pines",
		"song_in": 102.8,
		"song_out": 105.0,
		"place": Vector2(364.0, -36.0),
		"facing_deg": -90.0,
		"time": 0.65,
		"lead_in": 0.9,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(2.0, 1.7, -3.4),
					"to": Vector3(1.2, 2.3, -4.4),
					"seconds": 2.2,
					"aim_from": Vector3(0.0, 1.5, 4.0),
					"aim_to": Vector3(0.0, 2.0, 20.0),
					"fov_from": 46.0,
					"fov_to": 54.0,
					"lag": 0.2,
					"hold_heading": true,
					"clearance": 1.4,
				},
			],
		],
		"events":
		[
			[-0.9, "cast", 2, Vector3(0.0, 0.2, 20.0), 0.95],
			[1.5, "go", [Vector3(0.0, 0.0, 10.0)], "run"],
		],
	},
	# 33. Secondary action + Appeal: pre-cut Fireball ignites pines; heroine leaps past fire.
	{
		"name": "burning_timber",
		"song_in": 105.0,
		"song_out": 107.4,
		"place": Vector2(362.0, -24.0),
		"facing_deg": -45.0,
		"time": 0.66,
		"lead_in": 2.5,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "over_shoulder",
					"distance": 3.4,
					"height": 1.7,
					"side": -1.0,
					"look_ahead": 20.0,
					"aim_from": Vector3(0.0, 1.5, 0.0),
					"aim_to": Vector3(0.0, 1.8, 0.0),
					"fov_from": 52.0,
					"fov_to": 58.0,
					"lag": 0.22,
					"seconds": 2.4,
				},
			],
		],
		"events":
		[
			[-2.45, "cast", 2, Vector3(1.5, 2.0, 13.0), 0.5],
			[-0.45, "go", [Vector3(-7.5, 0.0, 12.0), Vector3(-9.0, 0.0, 34.0)], "run"],
			[0.85, "tap", "jump"],
			[1.65, "tap", "attack_punch"],
		],
	},
]
