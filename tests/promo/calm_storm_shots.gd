class_name CalmStormShots
extends RefCounted
## Roteiro completo de "Hearth and Steel" (181,40 s — hearth_and_steel.ogg), cortado nos pontos
## medidos em hearth_beatmap.txt: calma (1.0..42.6), virada (48.0), luta (64.0), fôlego (94-98),
## ópera (124.0), queda súbita (152.0), entrada da paz (154.5), calma/estrelas (160.5/167.0/173.9).

const SHOTS: Array[Dictionary] = [
	# --- ATO 1: VIDA EM PAZ (0.0 - 48.0 s) ---
	{
		"name": "village_dawn",
		"song_at": 0.0,
		"seconds": 13.1,
		"time": 0.08,
		"spot": Vector2(-58.0, 52.0),
		"facing": 90.0,
		"camera":
		[
			[Vector3(1.8, 3.0, -5.2), Vector3(-4.0, 3.8, 16.0)],
			[Vector3(1.4, 2.2, 15.6), Vector3(-2.0, 2.8, 34.0)],
		],
		"events": [[0.0, "walk"]],
	},
	{
		"name": "square_life",
		"song_at": 12.7,
		"seconds": 6.2,
		"time": 0.14,
		"spot": Vector2(-24.0, 0.0),
		"facing": 90.0,
		"camera":
		[
			[Vector3(-2.8, 2.1, -4.6), Vector3(0.5, 2.2, 14.0)],
			[Vector3(1.4, 2.6, 5.0), Vector3(0.0, 3.2, 26.0)],
		],
		"events": [[0.0, "walk"]],
	},
	{
		"name": "farm_peace",
		"song_at": 18.5,
		"seconds": 7.0,
		"time": 0.20,
		"spot": Vector2(118.0, 32.0),
		"facing": 90.0,
		"camera":
		[
			[Vector3(1.5, 2.1, -4.2), Vector3(-0.5, 1.9, 14.0)],
			[Vector3(-1.2, 2.5, 6.0), Vector3(0.5, 2.2, 24.0)],
		],
		"events": [[0.0, "walk"]],
	},
	{
		"name": "meadow_walk",
		"song_at": 25.0,
		"seconds": 12.5,
		"time": 0.25,
		"spot": Vector2(48.0, 156.0),
		"facing": 17.0,
		"fov": 52.0,
		"camera":
		[
			[Vector3(-1.3, 1.25, -3.4), Vector3(0.4, 1.1, 8.0)],
			[Vector3(1.6, 3.0, 14.0), Vector3(0.0, 2.8, 34.0)],
		],
		"events": [[0.0, "walk"]],
	},
	{
		"name": "west_road_golden",
		"song_at": 37.0,
		"seconds": 11.5,
		"time": 0.42,
		"spot": Vector2(-142.0, -53.0),
		"facing": -78.0,
		"camera":
		[
			[Vector3(1.3, 2.0, -4.2), Vector3(0.0, 1.7, 14.0)],
			[Vector3(-0.5, 2.3, 10.2), Vector3(0.0, 2.0, 34.0)],
		],
		"events": [[0.0, "walk"], [9.0, "stop"]],
	},
	# --- ATO 2: ALGO DÁ ERRADO — A MULA CHEGA (48.0 - 64.0 s) ---
	{
		"name": "dusk_omen",
		"song_at": 48.0,
		"seconds": 6.4,
		"time": 0.495,
		"spot": Vector2(-180.0, -45.0),
		"facing": -102.0,
		"fov": 48.0,
		"camera":
		[
			[Vector3(-1.4, 1.7, -3.2), Vector3(0.0, 1.8, 22.0)],
			[Vector3(-0.9, 1.8, -1.2), Vector3(0.0, 1.9, 24.0)],
		],
		"events":
		[[0.0, "mule", Vector3(0, 0, 36), 180.0], [0.0, "mule_go", Vector3(0, 0, 22), "Walk"]],
	},
	{
		"name": "mula_arrival",
		"song_at": 54.0,
		"seconds": 6.0,
		"time": 0.52,
		"spot": Vector2(-195.0, -48.0),
		"facing": -98.0,
		"fov": 46.0,
		"camera":
		[
			[Vector3(4.8, 1.7, 7.2), Vector3(0.0, 1.8, 20.0)],
			[Vector3(3.8, 1.6, 2.8), Vector3(0.0, 1.8, 10.5)],
		],
		"events":
		[
			[0.0, "mule", Vector3(0, 0, 24), 180.0],
			[0.0, "mule_go", Vector3(0, 0, 10), "Run"],
			[0.0, "mula_turbo", true],
			[3.2, "mula_turbo", false],
			[3.4, "mule_anim", "Attack"],
		],
	},
	{
		"name": "stand_ground",
		"song_at": 59.5,
		"seconds": 5.0,
		"time": 0.55,
		"spot": Vector2(-60.0, -210.0),
		"facing": 0.0,
		"fov": 48.0,
		"camera":
		[
			[Vector3(-2.6, 1.7, -1.6), Vector3(0.0, 1.5, 4.0)],
			[Vector3(-2.0, 2.0, -4.4), Vector3(0.0, 1.7, 16.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(0, 0, 32), 180.0],
			[0.0, "mule_go", Vector3(0, 0, 14), "Run"],
			[1.6, "charge", "FireballSpell", Vector3(0, 1.4, 18)],
			[4.1, "release", "FireballSpell"],
		],
	},
	# --- ATO 3A: A LUTA COMEÇA (64.0 - 94.0 s) ---
	{
		"name": "first_fireball_hit",
		"song_at": 64.0,
		"seconds": 6.4,
		"flash": true,
		"time": 0.58,
		"spot": Vector2(-55.0, -215.0),
		"facing": 25.0,
		"fov": 52.0,
		"camera":
		[
			[Vector3(-2.6, 2.2, -5.0), Vector3(0.5, 1.8, 16.0)],
			[Vector3(3.8, 3.0, -3.5), Vector3(-1.0, 2.2, 16.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(3.5, 0, 22), 160.0],
			[0.0, "charge", "FireballSpell", Vector3(0, 1.2, 17)],
			[1.1, "release", "FireballSpell"],
			[1.8, "mule_go", Vector3(-5, 0, 12), "Run"],
			[3.5, "mule_anim", "Attack"],
		],
	},
	{
		"name": "cleave_trees",
		"song_at": 70.0,
		"seconds": 6.9,
		"time": 0.60,
		"spot": Vector2(-155.0, -52.0),
		"facing": -15.0,
		"fov": 52.0,
		"camera":
		[
			[Vector3(-1.8, 2.0, -4.2), Vector3(0.0, 1.6, 14.0)],
			[Vector3(1.2, 2.6, -5.2), Vector3(0.0, 1.8, 18.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(-5, 0, 20), 150.0],
			[0.0, "mule_go", Vector3(4, 0, 12), "Run"],
			[0.0, "run"],
			[1.0, "stop"],
			[1.1, "charge", "CleaveSpell", Vector3(0, 1.4, 16)],
			[2.7, "release", "CleaveSpell"],
			[3.3, "mule_anim", "Attack"],
		],
	},
	{
		"name": "ruins_clash_fireball",
		"song_at": 76.5,
		"seconds": 8.4,
		"flash": true,
		"time": 0.63,
		"spot": Vector2(195.0, 16.0),
		"facing": 135.0,
		"fov": 52.0,
		"camera":
		[
			[Vector3(-3.0, 2.3, -4.8), Vector3(0.0, 1.6, 15.0)],
			[Vector3(2.8, 2.8, -4.0), Vector3(1.0, 1.8, 15.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(-5, 0, 22), 140.0],
			[0.0, "mule_go", Vector3(6, 0, 11), "Run"],
			[0.0, "mula_turbo", true],
			[0.2, "charge", "FireballSpell", Vector3(0, 1.0, 16)],
			[1.5, "release", "FireballSpell"],
			[3.0, "mula_turbo", false],
			[3.2, "mule_anim", "Attack"],
			[3.8, "charge", "FireballSpell", Vector3(2, 1.2, 15)],
			[5.3, "release", "FireballSpell"],
		],
	},
	{
		"name": "cleave_hill",
		"song_at": 84.5,
		"seconds": 9.9,
		"time": 0.65,
		"spot": Vector2(200.0, -30.0),
		"facing": 0.0,
		"fov": 54.0,
		"camera":
		[
			[Vector3(-3.2, 2.2, -4.5), Vector3(0.0, 1.8, 12.0)],
			[Vector3(4.5, 3.6, -2.5), Vector3(0.0, 2.2, 13.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(-3.5, 0, 7.5), 160.0],
			[0.4, "mule_anim", "Attack"],
			[0.6, "charge", "CleaveSpell", Vector3(0, 1.5, 13)],
			[2.3, "release", "CleaveSpell"],
			[3.2, "mule_go", Vector3(5, 0, 8), "Run"],
		],
	},
	# --- ATO 3B: FÔLEGOS E SUBIDAS (94.0 - 124.0 s) ---
	{
		"name": "tense_breath",
		"song_at": 94.0,
		"seconds": 4.4,
		"time": 0.68,
		"spot": Vector2(-40.0, -230.0),
		"facing": 0.0,
		"fov": 44.0,
		"camera":
		[
			[Vector3(-2.2, 1.65, -2.8), Vector3(0.5, 1.6, 12.0)],
			[Vector3(-1.4, 1.6, -1.8), Vector3(0.0, 1.7, 14.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(3, 0, 18), 180.0],
			[0.0, "mule_go", Vector3(1, 0, 14), "Walk"],
			[2.0, "mule_go", Vector3(0, 0, 10), "Run"],
		],
	},
	{
		"name": "counter_barrage",
		"song_at": 98.0,
		"seconds": 7.4,
		"flash": true,
		"time": 0.70,
		"spot": Vector2(-168.0, -49.0),
		"facing": -18.0,
		"fov": 52.0,
		"camera":
		[
			[Vector3(-2.5, 2.1, -4.5), Vector3(0.0, 1.7, 16.0)],
			[Vector3(2.8, 2.5, -4.0), Vector3(-1.0, 1.7, 15.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(0, 0, 22), 180.0],
			[0.0, "mule_go", Vector3(-6, 0, 11), "Run"],
			[0.0, "charge", "FireballSpell", Vector3(-1, 1.2, 16)],
			[1.2, "release", "FireballSpell"],
			[2.6, "mule_anim", "Attack"],
			[3.0, "charge", "CleaveSpell", Vector3(-3, 1.4, 14)],
			[4.5, "release", "CleaveSpell"],
		],
	},
	{
		"name": "ruins_cottage_shatter",
		"song_at": 105.0,
		"seconds": 8.9,
		"time": 0.72,
		"spot": Vector2(203.0, 5.0),
		"facing": 138.0,
		"fov": 54.0,
		"camera":
		[
			[Vector3(-3.4, 2.4, -4.6), Vector3(0.0, 2.2, 14.0)],
			[Vector3(3.2, 3.0, -4.2), Vector3(0.0, 2.4, 15.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(4.5, 0, 13), -135.0],
			[0.0, "mule_go", Vector3(-5, 0, 10), "Run"],
			[0.2, "charge", "CleaveSpell", Vector3(0, 1.5, 15)],
			[1.8, "release", "CleaveSpell"],
			[3.2, "mule_anim", "Attack"],
			[3.8, "charge", "FireballSpell", Vector3(0, 2.0, 15)],
			[5.4, "release", "FireballSpell"],
		],
	},
	{
		"name": "storm_unleashed",
		"song_at": 113.5,
		"seconds": 7.4,
		"time": 0.74,
		"spot": Vector2(-252.0, -408.0),
		"facing": -148.0,
		"fov": 56.0,
		"camera":
		[
			[Vector3(-3.8, 2.8, -6.0), Vector3(0.0, 6.0, 55.0)],
			[Vector3(5.0, 5.2, -9.0), Vector3(0.0, 16.0, 60.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(-6, 0, 58), 160.0],
			[0.0, "mule_go", Vector3(12, 0, 48), "Run"],
			[0.0, "charge", "ExplosionSpell", Vector3(0, 0, 95)],
			[1.4, "release", "ExplosionSpell"],
		],
	},
	{
		"name": "calm_before_opera",
		"song_at": 120.5,
		"seconds": 3.9,
		"time": 0.75,
		"spot": Vector2(-170.0, -180.0),
		"facing": -140.0,
		"fov": 40.0,
		"camera":
		[
			[Vector3(-1.3, 1.55, 2.2), Vector3(0.0, 1.48, 0.0)],
			[Vector3(-0.7, 1.52, 1.45), Vector3(0.0, 1.50, 0.0)],
		],
		"events":
		[[0.0, "mule", Vector3(0, 0, 18), 180.0], [0.0, "mule_go", Vector3(0, 0, 8), "Run"]],
	},
	# --- ATO 4: CLÍMAX DA ÓPERA E GOLPE FINAL (124.0 - 154.5 s) ---
	{
		"name": "opera_onslaught_1",
		"song_at": 124.0,
		"seconds": 7.4,
		"flash": true,
		"time": 0.76,
		"spot": Vector2(-190.0, -47.0),
		"facing": -165.0,
		"fov": 54.0,
		"camera":
		[
			[Vector3(-3.0, 2.0, -4.8), Vector3(0.0, 1.8, 16.0)],
			[Vector3(3.4, 2.8, -4.0), Vector3(-1.0, 2.0, 14.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(4, 0, 24), 170.0],
			[0.0, "mule_go", Vector3(-4, 0, 11), "Run"],
			[0.0, "charge", "FireballSpell", Vector3(0, 1.2, 16)],
			[1.5, "release", "FireballSpell"],
			[2.8, "mule_anim", "Attack"],
			[3.3, "charge", "FireballSpell", Vector3(-2, 1.2, 13)],
			[4.9, "release", "FireballSpell"],
		],
	},
	{
		"name": "opera_onslaught_2",
		"song_at": 131.0,
		"seconds": 7.4,
		"time": 0.78,
		"spot": Vector2(-215.0, -50.0),
		"facing": -170.0,
		"fov": 54.0,
		"camera":
		[
			[Vector3(2.6, 2.2, -4.5), Vector3(0.0, 1.8, 16.0)],
			[Vector3(-2.8, 2.8, -4.8), Vector3(1.0, 2.0, 15.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(-5, 0, 22), 160.0],
			[0.0, "mule_go", Vector3(4, 0, 12), "Run"],
			[0.0, "run"],
			[0.8, "stop"],
			[0.9, "charge", "CleaveSpell", Vector3(0, 1.4, 16)],
			[2.4, "release", "CleaveSpell"],
			[3.2, "mule_anim", "Attack"],
			[3.7, "charge", "FireballSpell", Vector3(2, 1.2, 14)],
			[5.2, "release", "FireballSpell"],
		],
	},
	{
		"name": "final_charge_heroine",
		"song_at": 138.0,
		"seconds": 7.9,
		"time": 0.80,
		"spot": Vector2(363.0, -36.0),
		"facing": 96.0,
		"fov": 50.0,
		"camera":
		[
			[Vector3(-2.4, 1.65, 1.8), Vector3(0.0, 1.45, 0.2)],
			[Vector3(-3.4, 2.0, -1.6), Vector3(0.0, 4.5, 45.0)],
			[Vector3(-3.4, 2.8, -5.0), Vector3(0.0, 10.0, 95.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(-6, 0, 95), 90.0],
			[0.0, "mule_go", Vector3(4, 0, 95), "Run"],
			[0.2, "charge", "ExplosionSpell", Vector3(0, 0, 95)],
			[4.5, "mule_anim", "Attack"],
		],
	},
	{
		"name": "final_strike_drop",
		"song_at": 145.5,
		"seconds": 6.9,
		"time": 0.82,
		"spot": Vector2(363.0, -36.0),
		"facing": 96.0,
		"fov": 58.0,
		"camera":
		[
			[Vector3(-5.0, 3.6, -7.5), Vector3(0.0, 12.0, 95.0)],
			[Vector3(-8.5, 7.5, -14.0), Vector3(0.0, 42.0, 95.0)],
		],
		"events":
		[
			[0.0, "mule", Vector3(0, 0, 95), 180.0],
			[0.0, "charge", "ExplosionSpell", Vector3(0, 0, 95)],
			[2.5, "mule_anim", "Attack"],
			[4.6, "release", "ExplosionSpell"],
			[5.0, "mule_anim", "Death"],
		],
	},
	{
		"name": "mula_defeat_silence",
		"song_at": 152.0,
		"seconds": 3.2,
		"flash": true,
		"time": 0.84,
		"spot": Vector2(-185.0, -45.0),
		"facing": -98.0,
		"fov": 46.0,
		"camera":
		[
			[Vector3(4.5, 2.6, 5.5), Vector3(0.0, 1.1, 12.0)],
			[Vector3(3.0, 1.8, 7.5), Vector3(0.0, 0.65, 12.0)],
		],
		"events": [[0.0, "mule", Vector3(0, 0, 12), 145.0], [0.05, "mule_anim", "Death"]],
	},
	# --- ATO 5: PAZ E ESTRELAS (154.5 - 181.4 s) ---
	{
		"name": "peace_fireflies",
		"song_at": 154.5,
		"seconds": 6.5,
		"time": 0.92,
		"spot": Vector2(-55.0, -185.0),
		"facing": -145.0,
		"fov": 52.0,
		"camera":
		[
			[Vector3(-1.5, 1.6, -4.0), Vector3(0.0, 1.8, 12.0)],
			[Vector3(0.0, 1.5, 3.2), Vector3(0.0, 3.6, 18.0)],
		],
		"events": [[0.0, "mule_hide"], [0.0, "walk"], [4.0, "stop"], [4.6, "look_up", 24.0]],
	},
	{
		"name": "stargazing_finale",
		"song_at": 160.5,
		"seconds": 21.0,
		"time": 0.95,
		"spot": Vector2(48.0, 156.0),
		"facing": -145.0,
		"fov": 58.0,
		"camera":
		[
			[Vector3(0.0, 1.35, -3.2), Vector3(0.0, 2.8, 8.0)],
			[Vector3(0.0, 1.25, -2.8), Vector3(0.0, 5.4, 8.0)],
			[Vector3(0.0, 1.15, -2.5), Vector3(0.0, 8.2, 8.0)],
		],
		"events":
		[
			[0.0, "mule_hide"],
			[0.0, "look_up", 38.0],
			[6.5, "meteors"],
			[13.4, "meteors"],
		],
	},
]


static func all_shots() -> Array[Dictionary]:
	return SHOTS
