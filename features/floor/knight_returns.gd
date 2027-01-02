class_name KnightReturns
extends RefCounted
## Out of the last blow of a chain the forsworn knight comes back to his guard and walks, and does
## not stay in the pose it left him in (BossFooting; "returns" in the BossCatalog). Owner,
## 2027-01-01: "não é encurtar a pose, e sim o tempo dela".

## In the clip of each blow: when it starts on its way back, and when he is on guard (s, measured).
const BY_CLIP: Dictionary[StringName, Vector2] = {
	&"twin_fangs": Vector2(1.25, 1.71),
	&"viper_lunge": Vector2(1.22, 1.56),
	&"forsworn_rush": Vector2(1.99, 2.45),
	&"whirling_fangs": Vector2(1.67, 1.97),
	&"fang_flurry": Vector2(2.10, 2.56),
	&"low_rake": Vector2(0.98, 1.39),
	&"parting_cut": Vector2(1.32, 1.5),
	&"falling_scissors": Vector2(1.87, 2.27),
	&"drawn_fangs": Vector2(1.48, 2.1),
	&"cross_cuts": Vector2(2.31, 2.67),
	&"held_overhead": Vector2(2.32, 2.9),
	&"lunging_thrust": Vector2(1.53, 1.88),
	&"wide_spin": Vector2(1.6, 1.99),
	&"low_reap": Vector2(1.7, 1.97),
	&"rising_cleave": Vector2(1.57, 1.98),
	&"broken_vow": Vector2(3.22, 3.77),
	&"falling_judgement": Vector2(1.8, 2.36),
	&"drawn_judgement": Vector2(1.87, 2.46),
	&"storm_verdict": Vector2(2.3, 3.0),
	&"waltz_fall": Vector2(2.2, 2.75),
}
