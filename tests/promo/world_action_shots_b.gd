class_name WorldActionShotsB
extends RefCounted
## Shots 12-22 (48.0-77.8 s): Act 2 & early Act 3A.

const SHOTS: Array[Dictionary] = [
	# --- ACT 2: THINGS GO WRONG / ECLIPSE & TRIAL (48.0 - 65.0 s) ---
	# 12. Staging + Slow-in/out: solar eclipse darkens sky on 48s turn; front orbit frames eclipse.
	{
		"name": "eclipse_omen",
		"song_in": 48.0,
		"song_out": 51.0,
		"place": Vector2(-336.0, 96.0),
		"facing_deg": 95.0,
		"time": 0.485,
		"sky": "eclipse",
		"start": "flying_mounted",
		"lead_in": 0.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": 155.0,
					"deg_per_second": 20.0,
					"distance": 8.0,
					"height": 2.0,
					"aim_from": Vector3(0.0, 1.8, 0.0),
					"aim_to": Vector3(0.0, 9.5, -24.0),
					"fov_from": 48.0,
					"fov_to": 54.0,
					"lag": 0.32,
					"seconds": 3.0,
					"hold_heading": true,
					"clearance": 1.4,
				},
			],
		],
		"events":
		[
			[-0.8, "mood", "surprised"],
			[-0.8, "hold", "jump", 0.7],
			[-0.8, "go", [Vector3(4.0, 26.0, 48.0), Vector3(16.0, 34.0, 125.0)], "trot"],
			[1.2, "mood", "focused"],
		],
	},
	# 13. Exaggeration + Anticipation: fire turbo blasts open with FOV kick & flame plume.
	{
		"name": "turbo_ignite",
		"song_in": 51.0,
		"song_out": 54.0,
		"place": Vector2(-324.0, -396.0),
		"facing_deg": 21.0,
		"time": 0.51,
		"start": "flying_mounted",
		"wide": true,
		"lead_in": 1.0,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "chase",
					"distance": 6.4,
					"height": 2.6,
					"side": -5.2,
					"look_height": 1.6,
					"fov_from": 50.0,
					"fov_to": 62.0,
					"roll_deg": 6.0,
					"lag": 0.25,
					"seconds": 3.0,
				},
			],
		],
		"events":
		[
			[-1.0, "go", [Vector3(-4.0, 22.0, 50.0), Vector3(8.0, 24.0, 140.0)], "run"],
			[-0.85, "double_tap", "jump"],
			[-0.65, "hold", "jump", 1.1],
			[0.35, "double_tap", "sprint"],
			[0.45, "shake", 0.35],
		],
	},
	# 14. Arcs + Timing: steep canyon dive plunging from mountain pass toward the ruins arena.
	{
		"name": "canyon_dive",
		"song_in": 54.0,
		"song_out": 57.0,
		"place": Vector2(-336.0, 96.0),
		"facing_deg": 106.0,
		"time": 0.52,
		"start": "flying_mounted",
		"wide": true,
		"lead_in": 1.2,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "lead",
					"distance": 6.8,
					"height": 4.3,
					"side": 4.4,
					"look_height": 1.5,
					"fov_from": 54.0,
					"fov_to": 64.0,
					"roll_deg": -7.0,
					"lag": 0.18,
					"seconds": 3.0,
					"clearance": 1.4,
				},
			],
		],
		"events":
		[
			[-1.2, "go", [Vector3(4.0, 24.0, 55.0), Vector3(-6.0, -14.0, 155.0)], "run"],
			[-1.05, "double_tap", "jump"],
			[-0.85, "hold", "jump", 0.9],
			[0.45, "double_tap", "sprint"],
		],
	},
	# 15. Follow-through + Appeal: 3/4-front touchdown skid showing heroine & Mula fire rings.
	{
		"name": "ruins_landing",
		"song_in": 57.0,
		"song_out": 59.8,
		"place": Vector2(168.0, 22.0),
		"facing_deg": 90.0,
		"time": 0.505,
		"start": "flying_mounted",
		"lead_in": 0.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(4.6, 2.2, 6.4),
					"to": Vector3(3.4, 1.45, 4.8),
					"seconds": 2.8,
					"look_height": 1.65,
					"fov_from": 46.0,
					"fov_to": 42.0,
					"lag": 0.12,
					"clearance": 1.2,
				},
			],
		],
		"events":
		[
			[-0.8, "go", [Vector3(0.0, 3.0, 18.0), Vector3(0.0, 0.0, 76.0)], "run"],
			[1.0, "shake", 0.35],
		],
	},
	# 16. Anticipation + Solid drawing: dismount leap away from Mula into fierce guard & combos.
	{
		"name": "dismount_guard",
		"song_in": 59.8,
		"song_out": 62.4,
		"place": Vector2(192.0, 1.5),
		"facing_deg": 90.0,
		"time": 0.51,
		"start": "mounted",
		"lead_in": 0.9,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": 195.0,
					"deg_per_second": -26.0,
					"distance": 3.4,
					"height": 1.45,
					"look_height": 1.25,
					"fov_from": 44.0,
					"fov_to": 48.0,
					"lag": 0.18,
					"seconds": 2.6,
					"hold_heading": true,
					"clearance": 1.2,
				},
			],
		],
		"events":
		[
			[-0.9, "go", [Vector3(0.0, 0.0, 2.0)], "walk"],
			[-0.45, "dismount"],
			[-0.25, "mood", "focused"],
			[-0.2, "go", [Vector3(0.0, 0.0, 19.0)], "trot"],
			[0.05, "tap", "jump"],
			[0.95, "tap", "attack_punch"],
			[1.4, "tap", "attack_punch"],
			[1.85, "tap", "attack_kick"],
		],
	},
	# 17. Anticipation + Exaggeration: sprint on open meadow pushing tight on her blazing spark.
	{
		"name": "first_spark",
		"song_in": 62.4,
		"song_out": 65.0,
		"place": Vector2(174.0, 18.0),
		"facing_deg": 85.0,
		"time": 0.515,
		"lead_in": 0.6,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(-2.4, 1.45, 4.0),
					"to": Vector3(1.3, 1.5, 2.6),
					"seconds": 2.6,
					"aim_from": Vector3(0.0, 1.25, 0.0),
					"aim_to": Vector3(0.0, 1.5, 0.35),
					"fov_from": 46.0,
					"fov_to": 42.0,
					"lag": 0.16,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-0.6, "mood", "effort"],
			[-0.6, "go", [Vector3(0.0, 0.0, 7.5)], "run"],
			[0.45, "cast", 2, Vector3(0.0, 14.0, 20.0), 1.4],
		],
	},
	# --- ACT 3A: ACTION ESCALATES - STEEL, SPELLS & FLIGHT (65.0 - 94.0 s) ---
	# 18. Timing + Follow-through: 3/4-front punch-punch-kick shattering crates cleanly on camera.
	{
		"name": "crate_combo",
		"song_in": 65.0,
		"song_out": 67.5,
		"place": Vector2(202.0, 5.1),
		"facing_deg": 90.0,
		"time": 0.52,
		"lead_in": 0.6,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(-3.1, 1.5, 2.5),
					"to": Vector3(-3.4, 1.6, 1.0),
					"seconds": 2.5,
					"aim_from": Vector3(0.0, 1.15, 0.8),
					"aim_to": Vector3(0.0, 1.1, 1.4),
					"fov_from": 46.0,
					"fov_to": 50.0,
					"lag": 0.16,
					"hold_heading": true,
					"clearance": 1.2,
				},
			],
		],
		"events":
		[
			[-0.6, "mood", "effort"],
			[-0.6, "go", [Vector3(0.0, 0.0, 3.4)], "run"],
			[0.05, "tap", "attack_punch"],
			[0.42, "tap", "attack_punch"],
			[0.82, "tap", "attack_kick"],
			[1.15, "shake", 0.35],
			[1.48, "go", [Vector3(-2.6, 0.0, 3.8), Vector3(-5.0, 0.0, 14.0)], "run"],
		],
	},
	# 19. Anticipation + Exaggeration: open SW crane framing heroine's flying kick & bursting door.
	{
		"name": "flying_kick_door",
		"song_in": 67.5,
		"song_out": 70.0,
		"place": Vector2(208.6, 3.15),
		"facing_deg": 160.0,
		"time": 0.525,
		"lead_in": 0.4,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(-3.0, 1.55, -2.4),
					"to": Vector3(-2.6, 1.65, -0.6),
					"seconds": 2.5,
					"aim_from": Vector3(0.0, 1.25, 0.4),
					"aim_to": Vector3(0.0, 1.3, 1.1),
					"fov_from": 46.0,
					"fov_to": 50.0,
					"lag": 0.16,
					"hold_heading": true,
					"clearance": 1.2,
				},
			],
		],
		"events":
		[
			[-0.4, "mood", "effort"],
			[-0.4, "go", [Vector3(0.0, 0.0, 8.2)], "run"],
			[0.35, "tap", "attack_kick"],
			[0.72, "shake", 0.5],
			[0.95, "go", [Vector3(-2.4, 0.0, 1.0), Vector3(-5.0, 0.0, -8.0)], "run"],
			[1.55, "tap", "attack_punch"],
		],
	},
	# 20. Overlapping action: tight chest-height side tracking as punches & kick shatter fence bays.
	{
		"name": "fence_shatter",
		"song_in": 70.0,
		"song_out": 72.6,
		"place": Vector2(194.5, 12.4),
		"facing_deg": 89.0,
		"time": 0.53,
		"lead_in": 0.6,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "side",
					"side": 3.5,
					"height": 1.48,
					"ahead": 1.1,
					"look_height": 1.15,
					"fov_from": 44.0,
					"fov_to": 48.0,
					"lag": 0.14,
					"seconds": 2.6,
				},
			],
		],
		"events":
		[
			[-0.6, "go", [Vector3(0.0, 0.0, 10.0), Vector3(0.2, 0.0, 24.0)], "run"],
			[0.05, "tap", "attack_punch"],
			[0.45, "tap", "attack_punch"],
			[0.88, "tap", "attack_kick"],
			[1.25, "shake", 0.35],
			[1.45, "tap", "attack_punch"],
		],
	},
	# 21. Anticipation + Follow-through: Fireball grows between hands & blasts stone temple column.
	{
		"name": "fireball_temple",
		"song_in": 72.6,
		"song_out": 75.2,
		"place": Vector2(201.0, 9.0),
		"facing_deg": 180.0,
		"time": 0.57,
		"lead_in": 1.05,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(1.8, 1.65, -3.4),
					"to": Vector3(-2.6, 2.8, -5.6),
					"seconds": 2.6,
					"aim_from": Vector3(0.0, 1.7, 1.5),
					"aim_to": Vector3(0.0, 2.2, 9.5),
					"fov_from": 46.0,
					"fov_to": 56.0,
					"lag": 0.22,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-1.05, "go", [Vector3(0.0, 0.0, 4.0)], "run"],
			[-0.55, "cast", 2, Vector3(0.0, 2.0, 13.5), 1.05],
			[1.95, "go", [Vector3(-4.5, 0.0, 9.5)], "run"],
		],
	},
	# 22. Arcs + Staging: Cleave cleanly shearing the stone field wall in two from open south side.
	{
		"name": "cleave_wall",
		"song_in": 75.2,
		"song_out": 77.8,
		"place": Vector2(197.0, 0.7),
		"facing_deg": -120.0,
		"time": 0.58,
		"lead_in": 0.95,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(-2.8, 1.6, -3.5),
					"to": Vector3(-2.6, 2.3, -3.2),
					"seconds": 2.6,
					"aim_from": Vector3(0.0, 1.4, 2.0),
					"aim_to": Vector3(0.0, 1.5, 9.2),
					"fov_from": 48.0,
					"fov_to": 56.0,
					"lag": 0.2,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-0.95, "go", [Vector3(0.0, 0.0, 2.3)], "run"],
			[-0.5, "cast", 1, Vector3(0.0, 1.4, 11.5), 1.15],
			[1.9, "go", [Vector3(1.5, 0.0, 6.0)], "run"],
		],
	},
]
