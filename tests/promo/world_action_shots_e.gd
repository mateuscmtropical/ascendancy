class_name WorldActionShotsE
extends RefCounted
## Shots 45-54 (136.0-181.4 s): Max Explosion & Peace Finale.

const SHOTS: Array[Dictionary] = [
	# 45. Staging + Anticipation: arriving at open valley overlook (120m unobstructed vista!).
	{
		"name": "valley_stand",
		"song_in": 136.0,
		"song_out": 139.0,
		"place": Vector2(-336.0, 96.0),
		"facing_deg": 106.0,
		"time": 0.72,
		"mula_at": Vector3(8.0, 0.0, -10.0),
		"lead_in": 0.6,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": 168.0,
					"deg_per_second": -8.0,
					"distance": 3.8,
					"height": 1.9,
					"look_height": 1.45,
					"fov_from": 48.0,
					"fov_to": 52.0,
					"lag": 0.22,
					"seconds": 3.0,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[0.05, "mood", "focused"],
			[0.05, "go", [Vector3(0.2, 0.0, 2.5), Vector3(0.4, 0.0, 4.5)], "walk"],
			[2.3, "mood", "effort"],
		],
	},
	# 46. Anticipation + Exaggeration: stride to rim, tight orbit around blazing HandCharge.
	{
		"name": "max_charge_orbit",
		"song_in": 139.0,
		"song_out": 142.5,
		"place": Vector2(-336.0, 96.0),
		"facing_deg": 106.0,
		"time": 0.73,
		"lead_in": 0.9,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": 152.0,
					"deg_per_second": -28.0,
					"distance": 3.8,
					"height": 1.9,
					"look_height": 1.45,
					"fov_from": 46.0,
					"fov_to": 54.0,
					"lag": 0.22,
					"seconds": 3.5,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-0.9, "mood", "effort"],
			[-0.9, "go", [Vector3(0.0, 0.0, 3.2)], "trot"],
			[0.0, "cast", 0, Vector3(0.0, -34.0, 115.0), 6.0],
		],
	},
	# 47. Staging + Slow-in/out: wide crane tilting up to frame ALL 5 stacked crimson circles.
	{
		"name": "crimson_circles_rise",
		"song_in": 142.5,
		"song_out": 145.5,
		"place": Vector2(-336.0, 96.0),
		"facing_deg": 286.0,
		"time": 0.73,
		"wide": true,
		"mula_at": Vector3(-14.0, 0.0, 10.0),
		"lead_in": 2.4,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "over_shoulder",
					"distance": 3.4,
					"height": 1.7,
					"side": -0.9,
					"look_ahead": 60.0,
					"aim_from": Vector3(0.0, 1.6, 0.0),
					"aim_to": Vector3(0.0, 7.0, 0.0),
					"fov_from": 56.0,
					"fov_to": 62.0,
					"lag": 0.3,
					"seconds": 3.0,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-2.3, "mood", "effort"],
			[-2.3, "cast", 0, Vector3(0.0, 16.0, 80.0), 7.0],
		],
	},
	# 48. Exaggeration + Timing: release -> 0.4s lava bolt -> 0.08s hit-stop -> MAX BOOM!
	{
		"name": "lava_bolt_detonate",
		"song_in": 145.5,
		"song_out": 148.5,
		"place": Vector2(-336.0, 96.0),
		"facing_deg": 286.0,
		"time": 0.74,
		"wide": true,
		"mula_at": Vector3(-14.0, 0.0, 10.0),
		"lead_in": 2.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "over_shoulder",
					"distance": 3.8,
					"height": 1.8,
					"side": -0.9,
					"look_ahead": 60.0,
					"aim_from": Vector3(0.0, 1.6, 0.0),
					"aim_to": Vector3(0.0, 14.0, 0.0),
					"fov_from": 58.0,
					"fov_to": 66.0,
					"lag": 0.3,
					"seconds": 3.0,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-2.6, "mood", "effort"],
			[-2.6, "cast", 0, Vector3(0.0, 16.0, 80.0), 3.1],
			[1.12, "shake", 0.85],
		],
	},
	# 49. Follow-through + Staging: grand aerial pull-back framing the ENTIRE mushroom cloud!
	{
		"name": "mushroom_cloud_full",
		"song_in": 148.5,
		"song_out": 152.0,
		"place": Vector2(-336.0, 96.0),
		"facing_deg": 286.0,
		"time": 0.74,
		"wide": true,
		"lead_in": 5.6,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "over_shoulder",
					"distance": 4.4,
					"height": 1.8,
					"side": -1.2,
					"look_ahead": 60.0,
					"aim_from": Vector3(0.0, 1.6, 0.0),
					"aim_to": Vector3(0.0, 22.0, 0.0),
					"fov_from": 66.0,
					"fov_to": 74.0,
					"lag": 0.3,
					"seconds": 3.5,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-5.4, "mood", "effort"],
			[-5.4, "cast", 0, Vector3(0.0, 16.0, 80.0), 2.8],
			[0.05, "shake", 0.3],
		],
	},
	# 50. Timing + Follow-through: 152s drop - run-up crisp final Cleave, sparks fade to peace.
	{
		"name": "final_cleave_drop",
		"song_in": 152.0,
		"song_out": 154.5,
		"place": Vector2(-336.0, 96.0),
		"facing_deg": 106.0,
		"time": 0.76,
		"lead_in": 0.9,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "orbit",
					"start_deg": 205.0,
					"deg_per_second": 26.0,
					"distance": 3.8,
					"height": 1.9,
					"look_height": 1.45,
					"fov_from": 48.0,
					"fov_to": 52.0,
					"lag": 0.22,
					"seconds": 2.5,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-0.85, "mood", "focused"],
			[-0.85, "go", [Vector3(0.0, 0.0, 3.2)], "trot"],
			[-0.3, "cast", 1, Vector3(0.0, 1.4, 14.0), 0.75],
			[0.78, "shake", 0.28],
			[1.2, "mood", "happy"],
		],
	},
	# --- ACT 5: PEACE & CONTEMPLATING THE STARS (154.5 - 181.4 s) ---
	# 51. Slow-in/out + Secondary action: calm moonlit wildflower walk & warm Mula glow.
	{
		"name": "peace_walk_mula",
		"song_in": 154.5,
		"song_out": 160.5,
		"place": Vector2(48.0, 156.0),
		"facing_deg": -138.0,
		"time": 0.93,
		"mula_at": Vector3(3.6, 0.0, 5.5),
		"clear_sky": true,
		"lead_in": 0.8,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "over_shoulder",
					"distance": 3.3,
					"height": 2.1,
					"side": -1.2,
					"look_ahead": 14.0,
					"aim_from": Vector3(0.0, 1.5, 0.0),
					"aim_to": Vector3(0.0, 3.4, 0.0),
					"fov_from": 48.0,
					"fov_to": 54.0,
					"lag": 0.45,
					"seconds": 6.0,
					"clearance": 1.5,
				},
			],
		],
		"events":
		[
			[-0.8, "mood", "happy"],
			[-0.8, "go", [Vector3(-0.3, 0.0, 5.5), Vector3(0.3, 0.0, 11.5)], "walk"],
		],
	},
	# 52. Staging + Appeal: walking along clear crest contour, then gazing peacefully at stars.
	{
		"name": "crest_arrival",
		"song_in": 160.5,
		"song_out": 167.0,
		"place": Vector2(-385.4, 82.0),
		"facing_deg": -138.0,
		"time": 0.95,
		"clear_sky": true,
		"lead_in": 0.6,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(-1.0, 2.0, -2.96),
					"to": Vector3(0.35, 1.35, -3.12),
					"seconds": 6.5,
					"aim_from": Vector3(0.0, 2.0, 8.0),
					"aim_to": Vector3(0.0, 5.2, 8.0),
					"fov_from": 50.0,
					"fov_to": 58.0,
					"lag": 0.45,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-0.6, "go", [Vector3(-1.0, 0.0, 3.0)], "walk"],
			[2.2, "face", Vector3(-3.4, 2.0, 10.0)],
			[2.5, "mood", "happy"],
			[2.8, "look_up", 34.0],
		],
	},
	# 53. Slow-in/out + Secondary action: tilting smoothly to Milky Way, golden orb & meteors.
	{
		"name": "milky_way_meteors",
		"song_in": 167.0,
		"song_out": 173.9,
		"place": Vector2(-385.4, 82.0),
		"facing_deg": -138.0,
		"time": 0.95,
		"sky": "meteors",
		"clear_sky": true,
		"lead_in": 0.5,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(0.35, 1.35, -3.12),
					"to": Vector3(-0.1, 1.05, -3.32),
					"seconds": 6.9,
					"aim_from": Vector3(0.0, 5.2, 8.0),
					"aim_to": Vector3(0.0, 7.2, 8.0),
					"fov_from": 58.0,
					"fov_to": 64.0,
					"lag": 0.45,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-0.5, "mood", "happy"],
			[-0.5, "look_up", 36.0],
			[2.8, "meteors"],
		],
	},
	# 54. Staging + Appeal: clear starry sky, golden orb & meteors; "Ascendancy" at 173.9s.
	{
		"name": "title_ascendancy",
		"song_in": 173.9,
		"song_out": 181.4,
		"place": Vector2(-385.4, 82.0),
		"facing_deg": -138.0,
		"time": 0.96,
		"sky": "meteors",
		"clear_sky": true,
		"lead_in": 0.5,
		"cameras":
		[
			[
				0.0,
				{
					"mode": "crane",
					"from": Vector3(-0.1, 1.05, -3.32),
					"to": Vector3(-0.35, 1.0, -3.44),
					"seconds": 7.5,
					"aim_from": Vector3(0.0, 7.2, 8.0),
					"aim_to": Vector3(0.0, 7.9, 8.0),
					"fov_from": 64.0,
					"fov_to": 66.0,
					"lag": 0.5,
					"hold_heading": true,
				},
			],
		],
		"events":
		[
			[-0.5, "mood", "happy"],
			[-0.5, "look_up", 38.0],
			[0.6, "meteors"],
		],
	},
]
