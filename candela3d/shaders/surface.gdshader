shader_type spatial;
// Béton, brique, plâtre, acier : la même matière, salie en espace monde pour casser la répétition,
// et mouillée par endroits pour que les torches s'y reflètent.
uniform sampler2D t_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float echelle = 2.0;          // mètres couverts par la texture
uniform vec3 teinte : source_color = vec3(1.0);
uniform float gris = 0.0;             // désaturation de la photo d'origine
uniform vec4 bande : source_color = vec4(0.0); // peinture de soubassement (a = opacité)
uniform float bande_h = 1.25;
uniform float humide = 0.0;
uniform float relief = 1.0;
varying vec3 monde;
varying vec3 nmonde;
void vertex() { monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; nmonde = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec2 uv = UV / echelle;
	vec3 c = texture(t_c, uv).rgb; vec3 arm = texture(t_arm, uv).rgb;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), gris) * teinte;
	float g1 = texture(bruit, monde.xz * 0.083 + monde.y * 0.05).r;
	float g2 = texture(bruit, monde.zx * 0.31 + monde.y * 0.17).r;
	float mur = 1.0 - abs(nmonde.y);
	// Peinture écaillée du bas de mur
	float ec = smoothstep(0.62, 0.70, g2 * 0.6 + g1 * 0.5);
	float b = bande.a * mur * step(monde.y, bande_h) * (1.0 - ec);
	c = mix(c, bande.rgb * (0.75 + 0.5 * dot(c, vec3(0.33))), b);
	float filet = bande.a * mur * (1.0 - ec) * smoothstep(0.03, 0.02, abs(monde.y - bande_h)); c = mix(c, vec3(0.05), filet);
	// Crasse : au ras du sol, sous le plafond, et en coulures
	float coul = texture(bruit, vec2((monde.x + monde.z) * 0.9, monde.y * 0.06)).r;
	float sale = mur * (smoothstep(0.55, 0.0, monde.y) * 0.55 + smoothstep(0.52, 0.75, coul) * 0.35) + smoothstep(0.45, 0.8, g1) * 0.35;
	c *= 1.0 - clamp(sale, 0.0, 0.75);
	float eau = humide * (1.0 - mur) * smoothstep(0.50, 0.60, g1 * 0.7 + g2 * 0.3);
	ALBEDO = c * (1.0 - eau * 0.45);
	AO = arm.r;
	ROUGHNESS = mix(mix(arm.g, 0.45, b * 0.7), 0.06, eau);
	METALLIC = arm.b * (1.0 - b) * (1.0 - eau);
	SPECULAR = mix(0.4, 0.6, eau);
	NORMAL_MAP = texture(t_n, uv).rgb; NORMAL_MAP_DEPTH = relief * (1.0 - eau * 0.92);
}
