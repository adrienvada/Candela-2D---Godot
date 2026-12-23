shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Vue du dessus : l'écran n'affiche que ce que les yeux du personnage voient réellement.
// `distances` contient, pour 512 directions, la distance du premier obstacle à hauteur d'yeux.
uniform sampler2D profondeur : hint_depth_texture, filter_nearest;
uniform sampler2D distances : filter_nearest, repeat_enable;
uniform vec3 oeil;
uniform float lacet;
uniform float force = 1.0;
const float N = 512.0;
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	float z = texture(profondeur, SCREEN_UV).x;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 p = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec2 d = p.xz - oeil.xz; float r = length(d); float a = atan(-d.x, -d.y);
	float u = a / TAU * N; float vu = 0.0;
	for (int i = -2; i <= 2; i++) {
		float m = texture(distances, vec2((floor(u + float(i) * 0.7) + 0.5) / N, 0.5)).r;
		vu += smoothstep(m + 0.55, m + 0.30, r);
	}
	vu /= 5.0;
	float e = abs(mod(a - lacet + PI, TAU) - PI);
	float champ = max(smoothstep(1.62, 1.05, e), smoothstep(2.4, 1.2, r));
	ALBEDO = vec3(0.0); ALPHA = (1.0 - vu * champ) * force;
}
