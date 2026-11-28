// Gemeinsame Bausteine des Aquarell-Stils (M3). Wird von Gelände, Gegenständen
// und Tusche-Konturen eingebunden, damit alles gleich verblasst, gleich
// beleuchtet wird und gleich ins Papier ausläuft.
//
// Läuft auf dem Compatibility-Renderer (ADR-003): keine Texturen, keine
// Bildschirm-Effekte, nur Rechnungen im Material.
//
// Packs dürfen diese Shader für ihre Grafiken nutzen (Stil-Baukasten).

// Stärke des Stils, 0–1 (project.godot → [shader_globals]). Bei 0 bleibt ein
// schlichtes, lesbares Bild (CLAUDE.md: Effekte müssen sich abschwächen lassen).
global uniform float watercolor_strength;

// Nebel ins Papier, für alle gleich (Meter).
const float WC_FOG_START = 55.0;
const float WC_FOG_END = 190.0;
const float WC_FOG_EDGE = 22.0;

float wc_strength() {
	return clamp(watercolor_strength, 0.0, 1.0);
}

// --- Rauschen ---------------------------------------------------------------

float wc_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float wc_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = wc_hash(i);
	float b = wc_hash(i + vec2(1.0, 0.0));
	float c = wc_hash(i + vec2(0.0, 1.0));
	float d = wc_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float wc_fbm(vec2 p) {
	float sum = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amplitude * wc_noise(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		amplitude *= 0.5;
	}
	return sum;   // etwa 0 bis 0.94
}

// --- Farbe ------------------------------------------------------------------

vec3 wc_srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// Papier #efe6d2 und Tusche #2b2622, linear.
vec3 wc_paper() {
	return wc_srgb_to_linear(vec3(0.937, 0.902, 0.824));
}

vec3 wc_ink() {
	return wc_srgb_to_linear(vec3(0.169, 0.149, 0.133));
}

// Papierkorn im Bild: liegt auf dem Papier, nicht auf der Welt.
// Gibt einen Faktor um 1 zurück, mit dem die Farbe multipliziert wird.
float wc_grain(vec2 frag_coord, float amount, float s) {
	float grain = wc_noise(frag_coord * 0.55) * 0.6 + wc_noise(frag_coord * 1.7) * 0.4;
	return 1.0 - amount * s * (grain - 0.5) * 2.0;
}

// Wie weit ein Punkt schon ins Papier ausgelaufen ist (0 = gar nicht, 1 = ganz).
// Bei vollem Stil mit unregelmäßigem Rand, bei 0 glatt.
float wc_paper_fade(vec3 world_position, vec3 camera_position, float s) {
	float distance_to_camera = length(world_position - camera_position);
	float edge = (wc_fbm(world_position.xz * 0.03) - 0.47) * WC_FOG_EDGE * s;
	return smoothstep(WC_FOG_START + edge, WC_FOG_END + edge, distance_to_camera);
}

// --- Licht ------------------------------------------------------------------

// Weiche Aquarell-Lichtkante mit kühlen Schatten. Ergebnis für DIFFUSE_LIGHT.
// light_color = LIGHT_COLOR aus light(); enthält in Godot 4 den Faktor PI.
vec3 wc_light(vec3 normal, vec3 light_dir, float attenuation, vec3 light_color,
		vec3 shadow_tint, float shadow_fill, float s) {
	float n_dot_l = dot(normal, light_dir);
	float lambert = clamp(n_dot_l, 0.0, 1.0);
	float washed = smoothstep(-0.1, 0.35, n_dot_l) * 0.85 + lambert * 0.15;
	float lit = mix(lambert, washed, s) * attenuation;
	vec3 color = light_color / PI;
	// Wo kein direktes Licht hinkommt, füllt ein kühler Ton auf.
	return color * lit + color * shadow_tint * (1.0 - lit) * shadow_fill * s;
}
