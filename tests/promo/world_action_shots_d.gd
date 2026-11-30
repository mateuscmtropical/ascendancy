class_name WorldActionShotsD
extends RefCounted
## Shots 34-44 (107.4-136.0 s): Late Act 3B & Opera montage.

const SHOTS: Array[Dictionary] = [
	# 34. Solid drawing + Timing: whip-fast orbit around running punch & flying-kick combo.
	{
		"name": "sprint_punch_boulders",
		"song_in": 107.4,
		"song_out": 109.8,
		"place": Vector2(360.0, -36.0),
		"facing_deg": 8.0,
		"time": 0.66,
		"lead_in": 0.5,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": 122.0,
					"deg_per_second": -46.0,
					"distance": 4.1,
					"height": 1.45,
					"look_height": 1.25,
					"fov_from": 46.0,
					"fov_to": 54.0,
					"lag": 0.16,
					"seconds": 2.4,
				},
			],
		],
		"events":
		[
			[-0.5, "mood", "effort"],
			[-0.5, "go", [Vector3(0.4, 0.0, 7.0), Vector3(-0.6, 0.0, 18.0)], "run"],
			[0.15, "tap", "attack_punch"],
			[0.5, "tap", "attack_punch"],
			[0.95, "tap", "attack_punch"],
			[1.4, "tap", "attack_kick"],
			[1.76, "shake", 0.3],
		],
	},
	# 35. Follow-through + Secondary action: run-up Cleave flattening tall grass, then surge out.
	{
		"name": "cleave_grass_wave",
		"song_in": 109.8,
		"song_out": 112.4,
		"place": Vector2(360.0, -36.0),
		"facing_deg": 88.0,
		"time": 0.67,
		"lead_in": 0.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(-3.0, 1.35, -3.0),
					"to": Vector3(-4.0, 1.9, -1.8),
					"seconds": 2.6,
					"aim_from": Vector3(0.0, 1.25, 2.0),
					"aim_to": Vector3(0.0, 1.35, 6.5),
					"fov_from": 50.0,
					"fov_to": 58.0,
					"lag": 0.2,
					"hold_heading": true,
					"clearance": 1.3,
				},
			],
		],
		"events":
		[
			[-0.8, "mood", "effort"],
			[-0.8, "go", [Vector3(0.0, 0.0, 6.0)], "run"],
			[0.05, "cast", 1, Vector3(0.0, 1.2, 16.0), 0.95],
			[1.34, "shake", 0.35],
			[2.22, "go", [Vector3(0.5, 0.0, 14.0)], "run"],
		],
	},
	# 36. Anticipation: stride onto open clearing, charge medium Explosion; tilt to crimson rings.
	{
		"name": "mid_blast_charge",
		"song_in": 112.4,
		"song_out": 115.2,
		"place": Vector2(48.0, 156.0),
		"facing_deg": 20.0,
		"time": 0.67,
		"lead_in": 0.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": -28.0,
					"deg_per_second": 18.0,
					"distance": 4.6,
					"height": 1.25,
					"aim_from": Vector3(0.0, 1.4, 0.0),
					"aim_to": Vector3(0.0, 46.0, 75.0),
					"fov_from": 50.0,
					"fov_to": 70.0,
					"lag": 0.22,
					"seconds": 2.8,
					"hold_heading": true,
					"clearance": 1.25,
				},
			],
		],
		"events":
		[
			[-0.8, "mood", "effort"],
			[-0.8, "go", [Vector3(0.0, 0.0, 6.0)], "trot"],
			[0.25, "cast", 0, Vector3(0.0, -32.0, 65.0), 4.0],
		],
	},
	# 37. Exaggeration + Staging: high wide crane capturing clean blast & crater, then sprint in.
	{
		"name": "mid_blast_boom",
		"song_in": 115.2,
		"song_out": 118.2,
		"place": Vector2(48.0, 156.0),
		"facing_deg": 20.0,
		"time": 0.68,
		"wide": true,
		"lead_in": 1.6,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(-2.6, 1.45, -4.0),
					"to": Vector3(2.8, 1.75, -5.5),
					"seconds": 3.0,
					"aim_from": Vector3(0.0, 36.0, 76.0),
					"aim_to": Vector3(0.0, 48.0, 76.0),
					"fov_from": 68.0,
					"fov_to": 78.0,
					"lag": 0.24,
					"hold_heading": true,
					"clearance": 1.4,
				},
			],
		],
		"events":
		[
			[-1.5, "mood", "effort"],
			[-1.5, "cast", 0, Vector3(0.0, -32.0, 65.0), 1.6],
			[0.72, "shake", 0.55],
			[1.55, "go", [Vector3(-1.0, 0.0, 14.0)], "run"],
		],
	},
	# 38. Follow-through + Secondary action: sprinting into fresh fiery shockwave & embers.
	{
		"name": "shockwave_trees",
		"song_in": 118.2,
		"song_out": 120.5,
		"place": Vector2(52.0, 168.0),
		"facing_deg": 20.0,
		"time": 0.68,
		"lead_in": 2.5,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "side",
					"side": 3.0,
					"height": 1.85,
					"ahead": 1.6,
					"look_height": 1.35,
					"fov_from": 48.0,
					"fov_to": 56.0,
					"lag": 0.14,
					"seconds": 2.3,
					"clearance": 1.5,
				},
			],
		],
		"events":
		[
			[-2.4, "cast", 0, Vector3(0.0, -30.0, 48.0), 0.75],
			[-0.22, "mood", "effort"],
			[-0.22, "go", [Vector3(-1.2, 0.0, 12.0), Vector3(1.2, 0.0, 28.0)], "run"],
			[0.05, "shake", 0.35],
			[0.85, "tap", "jump"],
		],
	},
	# 39. Anticipation + Appeal: hush before the opera; dolly-in on blazing HandCharge & face.
	{
		"name": "opera_breath_hands",
		"song_in": 120.5,
		"song_out": 124.0,
		"place": Vector2(-336.0, 96.0),
		"facing_deg": 106.0,
		"time": 0.69,
		"lead_in": 0.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(3.3, 2.05, 1.9),
					"to": Vector3(2.2, 1.78, 1.1),
					"seconds": 3.5,
					"aim_from": Vector3(0.0, 1.22, 0.35),
					"aim_to": Vector3(0.0, 1.54, 0.05),
					"fov_from": 48.0,
					"fov_to": 41.0,
					"lag": 0.3,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-0.8, "mood", "focused"],
			[-0.8, "go", [Vector3(0.0, 0.0, 2.8)], "walk"],
			[0.35, "cast", 0, Vector3(0.0, -34.0, 115.0), 4.5],
			[1.6, "mood", "effort"],
		],
	},
	# --- ACT 4: OPERA CLIMAX & FINAL STRIKE (124.0 - 154.5 s) ---
	# 40. Exaggeration + Arcs: opera enters! High banking Fire Turbo sweep over moonlit river.
	{
		"name": "opera_turbo_bank",
		"song_in": 124.0,
		"song_out": 126.4,
		"place": Vector2(-288.0, -300.0),
		"facing_deg": 21.0,
		"time": 0.70,
		"start": "flying_mounted",
		"wide": true,
		"lead_in": 1.6,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": 55.0,
					"deg_per_second": 32.0,
					"distance": 6.2,
					"height": 2.2,
					"look_height": 1.4,
					"fov_from": 52.0,
					"fov_to": 64.0,
					"roll_deg": 10.0,
					"lag": 0.14,
					"seconds": 2.4,
				},
			],
		],
		"events":
		[
			[
				-1.6,
				"go",
				[
					Vector3(-12.0, 34.0, 65.0),
					Vector3(24.0, 36.0, 165.0),
					Vector3(46.0, 34.0, 270.0),
				],
				"run",
			],
			[-1.45, "double_tap", "jump"],
			[-1.25, "hold", "jump", 1.35],
			[0.2, "double_tap", "sprint"],
			[0.3, "shake", 0.4],
		],
	},
	# 41. Timing + Solid drawing: opera montage - flying kick & punches past temple pillars.
	{
		"name": "temple_flying_kick",
		"song_in": 126.4,
		"song_out": 128.6,
		"place": Vector2(192.0, -3.4),
		"facing_deg": 92.0,
		"time": 0.70,
		"lead_in": 0.6,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "side",
					"side": 4.4,
					"height": 1.25,
					"ahead": 0.8,
					"look_height": 1.3,
					"fov_from": 46.0,
					"fov_to": 58.0,
					"roll_deg": -4.0,
					"lag": 0.16,
					"seconds": 2.2,
				},
			],
		],
		"events":
		[
			[-0.6, "mood", "effort"],
			[-0.6, "go", [Vector3(0.3, 0.0, 8.0), Vector3(-0.3, 0.0, 24.0)], "run"],
			[0.45, "tap", "attack_kick"],
			[0.82, "shake", 0.4],
			[1.15, "tap", "attack_punch"],
			[1.55, "tap", "attack_punch"],
		],
	},
	# 42. Anticipation + Follow-through: run-up Fireball salvo blasting ruins temple, then charge.
	{
		"name": "ruins_fireball_salvo",
		"song_in": 128.6,
		"song_out": 131.0,
		"place": Vector2(198.0, 8.5),
		"facing_deg": 162.0,
		"time": 0.71,
		"lead_in": 1.0,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(2.1, 1.65, -3.0),
					"to": Vector3(-3.2, 2.9, -5.4),
					"seconds": 2.4,
					"aim_from": Vector3(0.0, 1.6, 2.0),
					"aim_to": Vector3(0.0, 2.2, 15.0),
					"fov_from": 48.0,
					"fov_to": 58.0,
					"lag": 0.18,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-0.95, "mood", "effort"],
			[-0.95, "go", [Vector3(0.0, 0.0, 4.0)], "run"],
			[-0.25, "cast", 2, Vector3(0.0, 2.0, 16.5), 0.8],
			[1.2, "shake", 0.45],
			[1.98, "go", [Vector3(-1.5, 0.0, 12.0)], "run"],
		],
	},
	# 43. Staging + Exaggeration: run-up electric cyan Cleave slicing rocks across dark hillside.
	{
		"name": "hillside_cleave",
		"song_in": 131.0,
		"song_out": 133.4,
		"place": Vector2(-336.0, 96.0),
		"facing_deg": 286.0,
		"time": 0.71,
		"lead_in": 0.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "over_shoulder",
					"distance": 3.4,
					"height": 1.7,
					"side": 1.0,
					"look_ahead": 30.0,
					"aim_from": Vector3(0.0, 1.6, 0.0),
					"aim_to": Vector3(0.0, 2.2, 0.0),
					"fov_from": 52.0,
					"fov_to": 58.0,
					"lag": 0.25,
					"seconds": 2.4,
					"hold_heading": true,
					"clearance": 1.35,
				},
			],
		],
		"events":
		[
			[-0.8, "mood", "effort"],
			[-0.8, "go", [Vector3(0.0, 0.0, 3.0)], "run"],
			[-0.15, "cast", 1, Vector3(0.0, 1.5, 16.0), 0.9],
			[1.09, "shake", 0.4],
			[2.02, "go", [Vector3(0.0, 0.0, 12.0)], "run"],
		],
	},
	# 44. Appeal + Arcs: fiery gallop leap with turbo burst across open starry highland crest.
	{
		"name": "fiery_gallop_leap",
		"song_in": 133.4,
		"song_out": 136.0,
		"place": Vector2(36.0, 132.0),
		"facing_deg": 22.0,
		"time": 0.72,
		"start": "mounted",
		"lead_in": 0.7,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "side",
					"side": -3.6,
					"height": 1.95,
					"ahead": 3.4,
					"look_height": 1.75,
					"fov_from": 46.0,
					"fov_to": 54.0,
					"roll_deg": 5.0,
					"lag": 0.03,
					"seconds": 2.6,
					"hold_heading": true,
					"clearance": 1.4,
				},
			],
		],
		"events":
		[
			[
				-0.7,
				"go",
				[
					Vector3(2.0, 0.0, 45.0),
					Vector3(5.0, 0.0, 120.0),
					Vector3(8.0, 0.0, 190.0),
				],
				"run",
			],
			[0.75, "double_tap", "sprint"],
			[1.05, "tap", "jump"],
			[1.1, "shake", 0.3],
		],
	},
]
