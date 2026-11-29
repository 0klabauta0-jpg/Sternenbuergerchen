// Paket L2 (Gelaende Stufe 4) Punkt 5: Wolkenschatten. Gemeinsam fuer Boden, Gebaeudehuellen und Modelle.
// Der globale Wert sb_cloud_shadow steht in project.godot (Abschnitt shader_globals) und wird von der Kartenansicht
// gesetzt: x = Staerke 0..1 (0 = aus, Vorgabe), y/z = Verschiebung in Welteinheiten (zieht langsam),
// w = Ortsfrequenz je Welteinheit. Solange x = 0 ist, liefert l2_cloud_amount() genau 0 und nichts aendert sich.
global uniform vec4 sb_cloud_shadow;

float l2_cloud_hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = (h ^ (h >> 16u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	h = h ^ (h >> 16u);
	return float(h & 16777215u) / 16777215.0;
}

float l2_cloud_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(l2_cloud_hash(i), l2_cloud_hash(i + vec2(1.0, 0.0)), u.x),
		mix(l2_cloud_hash(i + vec2(0.0, 1.0)), l2_cloud_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Anteil Wolkenschatten (0 = Sonne, 1 = voller Schatten) am Weltpunkt p = (x, z).
float l2_cloud_amount(vec2 p) {
	float s = sb_cloud_shadow.x;
	if (s <= 0.0) {
		return 0.0;
	}
	vec2 q = (p + sb_cloud_shadow.yz) * sb_cloud_shadow.w;
	float n = l2_cloud_noise(q) * 0.62 + l2_cloud_noise(q * 2.1 + vec2(9.3, 4.1)) * 0.38;
	return s * smoothstep(0.40, 0.80, n);
}

// Kuehler Ton im Wolkenschatten (Faktor auf den Albedo; sRGB-Verhaeltnisse, gamma = 1 oder 2,2).
vec3 l2_cloud_tint(vec2 p, float gamma) {
	return mix(vec3(1.0), pow(vec3(0.62, 0.68, 0.84), vec3(gamma)), l2_cloud_amount(p));
}
