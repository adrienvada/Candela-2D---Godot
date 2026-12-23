shader_type canvas_item;
// Ce que l'œil ajoute à l'image : grain et perte des couleurs dans le noir, éblouissement, douleur.
uniform sampler2D ecran : hint_screen_texture, filter_linear;
uniform float noir = 0.0;
uniform float ebloui = 0.0;
uniform vec2 source = vec2(0.5);
uniform float remanence = 0.0;
uniform float douleur = 0.0;
uniform float agonie = 0.0;
uniform float rapport = 1.777;
uniform float grain = 1.0;
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment() {
	vec2 uv = SCREEN_UV; vec2 c = uv - 0.5; float r = length(c * vec2(rapport, 1.0));
	vec3 k = texture(ecran, uv).rgb;
	float ab = (ebloui * 0.006 + douleur * 0.008) * r; k.r = texture(ecran, uv + c * ab).r; k.b = texture(ecran, uv - c * ab).b;
	float l = dot(k, vec3(0.2126, 0.7152, 0.0722));
	k = mix(k, l * vec3(0.72, 0.92, 1.25), (1.0 - smoothstep(0.0, 0.14, l)) * 0.75);          // vision scotopique
	float g = h(floor(FRAGCOORD.xy / 1.5) + fract(TIME) * 911.0) - 0.5;
	k += g * grain * (0.007 + 0.008 * noir) * (1.0 - smoothstep(0.0, 0.35, l));
	float ds = length((uv - source) * vec2(rapport, 1.0));
	k += vec3(1.0, 0.97, 0.90) * ebloui * (0.32 * exp(-ds * 4.0) + 0.9 * exp(-ds * 11.0) + 0.015);
	k = mix(k, k * vec3(0.35, 0.55, 0.45), remanence * exp(-ds * 7.0));                              // tache qui reste
	float v = smoothstep(0.35, 1.05, r); k *= 1.0 - v * 0.55;
	float gris = dot(k, vec3(0.33)); k = mix(k, vec3(gris), agonie * 0.65);
	k = mix(k, vec3(0.28, 0.0, 0.0), clamp(douleur * (0.10 + v * 0.8) + agonie * v * 0.35, 0.0, 0.85));
	COLOR = vec4(k, 1.0);
}
