shader_type spatial;
// Piatra treptelor de podium: culoare plata + uzura PICTATA in shader, nu
// granulatie. Trei straturi, toate late (pete, nu zgomot fin):
//   - pete mari, mai inchise si mai deschise, ca piatra batuta de vreme;
//   - murdarie spre baza, cu marginea rupta de aceleasi pete;
//   - muchii tocite, mai deschise, acolo unde spune culoarea de vertex
//     (COLOR.r = cat de „muchie" e punctul; mesh-ul o scrie pe rotunjiri).
// Un singur zgomot, citit triplanar in spatiul obiectului: treapta n-are UV.
// Costul e neglijabil — trei trepte, cateva sute de pixeli fiecare.

uniform vec3 base_color : source_color = vec3(0.6, 0.6, 0.6);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
// Deplaseaza petele: fiecare treapta isi are desenul ei.
uniform vec2 pattern_offset = vec2(0.0);
uniform float blotch : hint_range(0.0, 1.0) = 0.55;
uniform float pits : hint_range(0.0, 1.0) = 0.35;
uniform float grime : hint_range(0.0, 1.0) = 0.5;
// Pana la ce inaltime (m, de la sosea) urca murdaria.
uniform float grime_height = 0.55;
uniform vec3 grime_tint : source_color = vec3(0.42, 0.36, 0.30);
uniform float edge_wear : hint_range(0.0, 1.0) = 0.6;

varying vec3 o_pos;
varying vec3 o_nrm;

void vertex() {
	o_pos = VERTEX;
	o_nrm = NORMAL;
}

float tri(vec3 w, float scale) {
	float a = texture(noise_tex, o_pos.zy * scale + pattern_offset).r;
	float b = texture(noise_tex, o_pos.xz * scale + pattern_offset).r;
	float c = texture(noise_tex, o_pos.xy * scale + pattern_offset).r;
	return a * w.x + b * w.y + c * w.z;
}

void fragment() {
	vec3 w = pow(abs(normalize(o_nrm)), vec3(4.0));
	w /= (w.x + w.y + w.z);
	float big = tri(w, 0.19);
	float mid = tri(w, 0.83);
	float fine = tri(w, 2.9);

	vec3 col = base_color;
	// Pete mari: de la -blotch/2 la +blotch/4 in luminanta.
	float patch_v = smoothstep(0.30, 0.70, big * 0.65 + mid * 0.35);
	col *= mix(1.0 - blotch * 0.5, 1.0 + blotch * 0.25, patch_v);
	// Ciupituri: insule mici, inchise, unde zgomotul mediu si cel fin cad
	// amandoua jos. Raman pete, nu sare si piper.
	float pit = (1.0 - smoothstep(0.24, 0.40, fine)) * (1.0 - smoothstep(0.35, 0.60, mid));
	col *= 1.0 - pits * 0.55 * pit;
	// Murdarie la baza, cu marginea valurita.
	float g = 1.0 - smoothstep(0.0, grime_height, o_pos.y + (mid - 0.5) * 0.5);
	col = mix(col, col * grime_tint * 1.6, grime * 0.6 * g);
	// Muchii tocite: mai deschise, rupte de zgomot ca sa nu fie o dunga.
	float edge = COLOR.r * smoothstep(0.30, 0.62, mid * 0.55 + fine * 0.45 + COLOR.r * 0.22);
	col = mix(col, min(col * 1.35 + vec3(0.05), vec3(1.0)), edge * edge_wear);

	ALBEDO = col;
	ROUGHNESS = 0.94;
	SPECULAR = 0.2;
}
