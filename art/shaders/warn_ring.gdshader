shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// O aviso no chão de um golpe que vem de cima ou de um barril aceso: a sombra cresce até encher o anel e
// aí o golpe cai. progress anda de 0 a 1 no tempo do aviso.

uniform vec3 ring_color : source_color = vec3(1.0, 0.36, 0.1);
uniform vec3 shade_color : source_color = vec3(0.02, 0.01, 0.01);
uniform float glow = 2.2;
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;


void fragment() {
	float away = length(UV - vec2(0.5)) * 2.0;
	float edge = max(fwidth(away), 0.004);
	float turn = atan(UV.y - 0.5, UV.x - 0.5);
	float dashes = 0.65 + 0.35 * smoothstep(-0.2, 0.2, sin(turn * 18.0 + TIME * 3.0));
	float rim = smoothstep(0.88, 0.93, away) * (1.0 - smoothstep(1.0 - edge, 1.0, away)) * dashes;
	float filled = 1.0 - smoothstep(progress - 0.06, progress, away);
	float front = smoothstep(progress - 0.16, progress - 0.01, away) * filled;
	float shade = filled * 0.55 * (1.0 - 0.4 * away);

	ALBEDO = mix(shade_color, ring_color * glow, clamp(rim + front * 0.55, 0.0, 1.0));
	ALPHA = clamp(max(shade, rim * (0.45 + 0.55 * progress) + front * 0.5), 0.0, 1.0) * smoothstep(0.0, 0.12, progress + 0.02);
}
