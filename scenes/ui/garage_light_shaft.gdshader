// Raza de soare din garaj: o felie de "aer luminat" (CarPreview._build_light_shaft).
//
// Volum fals: cateva dreptunghiuri paralele cu ecranul, la adancimi diferite,
// fiecare decupat la sectiunea razei la adancimea lui. Aditiv si foarte slab
// fiecare — impreuna dau ceata luminoasa dintre usa si podium. Un volum real
// (fog volumetric) costa pe mobil; asta costa cateva quad-uri intr-un meniu.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.6, 1.0);
uniform float strength = 0.05;
// Cat din latime se topeste pe fiecare margine (0..0.5).
uniform float edge_soft = 0.22;

void fragment() {
	float edge_x = smoothstep(0.0, edge_soft, UV.x) * smoothstep(1.0, 1.0 - edge_soft, UV.x);
	// UV.y = 0 sus (marginea razei), 1 jos (podeaua): sus se topeste moale,
	// jos se stinge spre podea, ca pata de pe beton sa ramana a luminii, nu a cetii.
	float edge_y = smoothstep(0.0, 0.35, UV.y) * mix(1.0, 0.35, UV.y);
	ALBEDO = tint.rgb;
	ALPHA = clamp(edge_x * edge_y * strength, 0.0, 1.0);
}
