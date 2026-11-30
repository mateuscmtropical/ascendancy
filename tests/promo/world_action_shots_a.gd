class_name WorldActionShotsA
extends RefCounted
## Shots 1-11 (0.0-48.0 s): Act 1 - Peaceful Living World.

const SHOTS: Array[Dictionary] = [
	# --- ACT 1: PEACEFUL LIVING WORLD (0.0 - 48.0 s) ---
	# 1. Secondary action + Staging: live motion on frame 1, open shop street (z=-64).
	{
		"name": "village_street_run",
		"song_in": 0.0,
		"song_out": 4.5,
		"place": Vector2(-78.0, -53.0),
		"facing_deg": 90.0,
		"time": 0.09,
		"lead_in": 1.2,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "over_shoulder",
					"distance": 3.6,
					"height": 1.8,
					"side": 1.0,
					"look_ahead": 18.0,
					"aim_from": Vector3(-1.5, 1.9, 0.0),
					"aim_to": Vector3(-1.0, 2.2, 0.0),
					"fov_from": 50.0,
					"fov_to": 54.0,
					"lag": 0.28,
					"seconds": 4.5,
				},
			],
		],
		"events":
		[
			[-1.2, "mood", "happy"],
			[
				-1.2,
				"go",
				[Vector3(0.0, 0.0, 16.0), Vector3(0.0, 0.0, 32.0), Vector3(0.0, 0.0, 48.0)],
				"trot",
			],
		],
	},
	# 2. Staging + Slow-in/out: well past doors before cut, gliding down marble nave into sunbeams.
	{
		"name": "cathedral_sunbeams",
		"song_in": 4.5,
		"song_out": 8.5,
		"place": Vector2(7.0, 0.0),
		"facing_deg": 90.0,
		"time": 0.14,
		"lead_in": 3.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "over_shoulder",
					"distance": 2.8,
					"height": 1.85,
					"side": 0.0,
					"look_ahead": 22.0,
					"aim_from": Vector3(0.0, 2.0, 0.0),
					"aim_to": Vector3(0.0, 6.4, 0.0),
					"sweep": Vector2(14.0, 4.5),
					"fov_from": 52.0,
					"fov_to": 56.0,
					"lag": 0.38,
					"clearance": -40.0,
					"seconds": 4.0,
				},
			],
		],
		"events":
		[
			[
				-3.8,
				"go",
				[Vector3(0.0, 0.0, 6.0), Vector3(0.0, 0.0, 24.0), Vector3(0.0, 0.0, 46.0)],
				"trot",
				"navmesh",
			],
			[1.8, "look_up", 20.0],
		],
	},
	# 3. Arcs + Secondary action: open esplanade & cathedral forecourt, zero palms.
	{
		"name": "square_bustle",
		"song_in": 8.5,
		"song_out": 12.7,
		"place": Vector2(-16.0, 0.0),
		"facing_deg": 90.0,
		"time": 0.18,
		"lead_in": 1.0,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(-0.9, 1.65, -3.5),
					"to": Vector3(0.9, 2.35, -4.0),
					"seconds": 4.2,
					"aim_from": Vector3(0.0, 1.6, 10.0),
					"aim_to": Vector3(0.0, 5.2, 24.0),
					"fov_from": 50.0,
					"fov_to": 55.0,
					"lag": 0.32,
				},
			],
		],
		"events":
		[
			[
				-1.0,
				"go",
				[Vector3(0.5, 0.0, 8.0), Vector3(-0.5, 0.0, 16.0), Vector3(0.0, 0.0, 24.0)],
				"trot",
				"navmesh",
			],
			[2.2, "tap", "jump"],
		],
	},
	# 4. Secondary action + Appeal: open north lane framing monjolo & spinning water wheel behind.
	{
		"name": "farm_alive",
		"song_in": 12.7,
		"song_out": 17.3,
		"place": Vector2(118.0, 23.0),
		"facing_deg": 94.0,
		"time": 0.22,
		"lead_in": 1.0,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "side",
					"side": -4.6,
					"height": 2.0,
					"ahead": 1.2,
					"look_height": 1.5,
					"fov_from": 48.0,
					"fov_to": 54.0,
					"lag": 0.28,
					"seconds": 4.6,
				},
			],
		],
		"events":
		[
			[-1.0, "mood", "happy"],
			[
				-1.0,
				"go",
				[
					Vector3(0.6, 0.0, 8.0),
					Vector3(1.4, 0.0, 17.0),
					Vector3(4.0, 0.0, 24.0),
					Vector3(14.0, 0.0, 26.0),
					Vector3(28.0, 0.0, 26.0)
				],
				"run",
			],
			[2.2, "tap", "jump"],
		],
	},
	# 5. Arcs + Secondary action: grass parting, wildflowers, butterflies & falling petals.
	{
		"name": "meadow_sprint",
		"song_in": 17.3,
		"song_out": 21.5,
		"place": Vector2(360.0, -36.0),
		"facing_deg": 18.0,
		"time": 0.26,
		"lead_in": 1.0,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "lead",
					"distance": 5.4,
					"height": 1.15,
					"side": 1.4,
					"look_height": 1.2,
					"fov_from": 50.0,
					"fov_to": 56.0,
					"lag": 0.24,
					"seconds": 4.2,
				},
			],
		],
		"events":
		[
			[
				-1.0,
				"go",
				[Vector3(-2.5, 0.0, 12.0), Vector3(2.0, 0.0, 26.0), Vector3(-1.0, 0.0, 42.0)],
				"run",
			],
			[1.8, "tap", "jump"],
		],
	},
	# 6. Staging + Slow-in/out: closer river-side crane tracking her sprint through red poppies.
	{
		"name": "river_fauna",
		"song_in": 21.5,
		"song_out": 25.0,
		"place": Vector2(-324.0, -396.0),
		"facing_deg": 21.0,
		"time": 0.30,
		"lead_in": 1.0,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(-2.6, 2.8, -3.6),
					"to": Vector3(-4.0, 4.2, -4.6),
					"seconds": 3.5,
					"look_height": 1.4,
					"fov_from": 48.0,
					"fov_to": 54.0,
					"lag": 0.24,
				},
			],
		],
		"events":
		[
			[
				-1.0,
				"go",
				[
					Vector3(-5.0, 0.0, 10.0),
					Vector3(-13.0, 0.0, 15.0),
					Vector3(-22.0, 0.0, 18.0),
					Vector3(-30.0, 0.0, 20.0)
				],
				"run"
			],
			[1.6, "tap", "jump"],
		],
	},
	# 7. Anticipation + Appeal: Mula swoops in on beat -> mounts & bursts into 125m gallop!
	{
		"name": "summon_mula",
		"song_in": 25.0,
		"song_out": 29.0,
		"place": Vector2(48.0, 156.0),
		"facing_deg": 24.0,
		"time": 0.36,
		"lead_in": 1.3,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": -28.0,
					"deg_per_second": 24.0,
					"distance": 5.6,
					"height": 1.85,
					"look_height": 1.5,
					"fov_from": 48.0,
					"fov_to": 55.0,
					"lag": 0.28,
					"clearance": 1.3,
					"seconds": 4.0,
				},
			],
		],
		"events":
		[
			[-1.25, "tap", "summon_mount"],
			[-1.2, "mount"],
			[-1.1, "mood", "happy"],
			[
				-1.0,
				"go",
				[Vector3(-8.0, 0.0, 36.0), Vector3(-2.0, 0.0, 82.0), Vector3(-6.0, 0.0, 125.0)],
				"run",
			],
		],
	},
	# 8. Follow-through + Appeal: real mounted gallop in wide open wildflowers, clear sky above.
	{
		"name": "mount_gallop",
		"song_in": 29.0,
		"song_out": 33.0,
		"place": Vector2(66.0, 174.0),
		"facing_deg": 18.0,
		"time": 0.40,
		"start": "mounted",
		"lead_in": 1.0,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "side",
					"side": 6.0,
					"height": 1.8,
					"ahead": 2.0,
					"look_height": 1.6,
					"fov_from": 50.0,
					"fov_to": 56.0,
					"lag": 0.24,
					"clearance": 1.3,
					"seconds": 4.0,
				},
			],
		],
		"events":
		[
			[
				-1.0,
				"go",
				[Vector3(-3.0, 0.0, 22.0), Vector3(4.0, 0.0, 48.0), Vector3(-2.0, 0.0, 76.0)],
				"run",
			],
		],
	},
	# 9. Anticipation + Arcs: gallop into dramatic golden-hour leap along N-S crest, clear of rock.
	{
		"name": "ridge_leap",
		"song_in": 33.0,
		"song_out": 37.0,
		"place": Vector2(-266.0, 222.0),
		"facing_deg": 0.0,
		"time": 0.43,
		"start": "mounted",
		"lead_in": 1.0,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "side",
					"side": -4.2,
					"height": 3.2,
					"ahead": 0.8,
					"look_height": 1.8,
					"fov_from": 48.0,
					"fov_to": 56.0,
					"lag": 0.22,
					"clearance": 1.8,
					"seconds": 4.0,
				},
			],
		],
		"events":
		[
			[
				-1.0,
				"go",
				[
					Vector3(0.0, 0.0, 20.0),
					Vector3(1.5, 0.0, 40.0),
					Vector3(3.0, 0.0, 60.0),
					Vector3(4.5, 0.0, 80.0),
				],
				"run",
			],
			[1.7, "tap", "jump"],
		],
	},
	# 10. Anticipation + Appeal: 3/4 front-side takeoff rising over lush sunlit green valley!
	{
		"name": "takeoff_flight",
		"song_in": 37.0,
		"song_out": 42.6,
		"place": Vector2(-260.0, 165.0),
		"facing_deg": 110.0,
		"time": 0.45,
		"start": "mounted",
		"wide": true,
		"lead_in": 1.0,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": 112.0,
					"deg_per_second": -14.0,
					"distance": 6.2,
					"height": 3.6,
					"look_height": 1.6,
					"fov_from": 48.0,
					"fov_to": 58.0,
					"roll_deg": -4.0,
					"lag": 0.28,
					"clearance": 1.6,
					"seconds": 5.6,
				},
			],
		],
		"events":
		[
			[-1.0, "go", [Vector3(0.0, 0.0, 16.0)], "run"],
			[0.3, "double_tap", "jump"],
			[0.6, "hold", "jump", 2.2],
			[0.6, "go", [Vector3(-12.0, 26.0, 62.0), Vector3(14.0, 44.0, 130.0)], "run"],
		],
	},
	# 11. Arcs + Appeal: real high 3/4 flight soaring over sunlit meadow, town & golden mountains!
	{
		"name": "golden_world_soar",
		"song_in": 42.6,
		"song_out": 48.0,
		"place": Vector2(48.0, 156.0),
		"facing_deg": -163.0,
		"time": 0.47,
		"start": "mounted",
		"wide": true,
		"lead_in": 3.0,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": 118.0,
					"deg_per_second": -15.0,
					"distance": 6.6,
					"height": 2.4,
					"look_height": 1.4,
					"fov_from": 52.0,
					"fov_to": 60.0,
					"roll_deg": 6.0,
					"lag": 0.3,
					"clearance": 2.0,
					"seconds": 5.4,
				},
			],
		],
		"events":
		[
			[-3.0, "double_tap", "jump"],
			[-2.7, "hold", "jump", 2.4],
			[
				-2.7,
				"go",
				[
					Vector3(-14.0, 46.0, 65.0),
					Vector3(20.0, 44.0, 150.0),
					Vector3(-10.0, 40.0, 235.0),
				],
				"run",
			],
		],
	},
]
