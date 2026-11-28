// Aquarell-Material für das Gelände (M3, ADR-003: alles im Material, keine
// Bildschirm-Effekte). Lesbarkeit vor Kunst: Die Form des Geländes bleibt
// klar, der Stil liegt darüber.
//
// Bausteine:
//  - Pigmentflecken: großflächiges Rauschen lässt die Farbe dichter und
//    lichter werden, wie Pigment, das sich im Wasser sammelt.
//  - Ausgesparte Papierstellen: an manchen Stellen bleibt das Papier frei.
//  - Papierkorn: feine Struktur im Bild, als läge alles auf Papier.
//  - Weiche Lichtkante und kühle Schatten: Licht fällt in sanften Stufen,
//    Schatten werden indigo statt schwarz.
//  - Nebel ins Papier: mit der Entfernung läuft das Gelände in Papierfarbe
//    aus, mit unregelmäßigem Rand statt glattem Verlauf.
//
// Die globale Stärke `watercolor_strength` (0–1) schwächt alles ab
// (CLAUDE.md: Effekte müssen sich abschwächen lassen). Bei 0 bleibt ein
// schlichtes, lesbares Gelände mit normalem Licht und glattem Nebel.

shader_type spatial;
render_mode specular_disabled, fog_disabled;

global uniform float watercolor_strength;

uniform vec3 paper_color : source_color = vec3(0.937, 0.902, 0.824);   // #efe6d2
uniform vec3 shadow_tint : source_color = vec3(0.247, 0.373, 0.541);   // #3f5f8a
uniform float wash = 0.4;                  // Lasur: wie viel Papier durch die Farbe scheint
uniform float pigment_scale = 0.045;       // Größe der Pigmentflecken (1/m)
uniform float pigment_strength = 0.35;     // wie stark sie die Farbe verändern
uniform float reserve_amount = 0.4;       // wie deutlich Papierstellen frei bleiben
uniform float grain_strength = 0.07;       // Papierkorn
uniform float shadow_fill = 0.45;          // wie hell und kühl die Schatten sind
uniform float fog_start = 55.0;            // ab hier läuft das Gelände ins Papier aus (m)
uniform float fog_end = 190.0;             // hier ist es ganz Papier (m)
uniform float fog_edge = 22.0;             // Unregelmäßigkeit des Nebelrands (m)

varying vec3 world_position;

// --- Rauschen (ohne Texturen, läuft auf Compatibility) ---------------------

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amplitude * value_noise(p);
		p = p * 2.03 + vec2(17.1, 9.7);
		amplitude *= 0.5;
	}
	return sum;   // etwa 0 bis 0.94
}

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// --- Material ---------------------------------------------------------------

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float s = clamp(watercolor_strength, 0.0, 1.0);
	// Die Geländefarben kommen als sRGB-Vertexfarben (Palette aus CLAUDE.md).
	vec3 base = srgb_to_linear(COLOR.rgb);
	vec3 paper = paper_color;

	// Lasur: Aquarell deckt nicht, das Papier scheint durch die Farbe.
	base = mix(base, paper, wash * s);

	// Pigmentflecken: dichter (dunkler, satter) und lichter im Wechsel.
	float blot = fbm(world_position.xz * pigment_scale);
	vec3 pigment = base * mix(1.0, 0.72 + 0.6 * blot, pigment_strength * s);

	// Ausgesparte Papierstellen: wenige, kleine, weich begrenzte Inseln aus Papier.
	float reserve = smoothstep(0.68, 0.8, fbm(world_position.xz * 0.16 + vec2(31.0, 7.0)));
	pigment = mix(pigment, paper, reserve * reserve_amount * s);

	// Papierkorn im Bild: liegt auf dem Papier, nicht auf der Welt.
	float grain = value_noise(FRAGCOORD.xy * 0.55) * 0.6 + value_noise(FRAGCOORD.xy * 1.7) * 0.4;
	pigment *= 1.0 - grain_strength * s * (grain - 0.5) * 2.0;

	// Nebel ins Papier: unregelmäßiger Rand bei vollem Stil, glatt bei 0.
	float distance_to_camera = length(world_position - CAMERA_POSITION_WORLD);
	float edge = (fbm(world_position.xz * 0.03) - 0.47) * fog_edge * s;
	float fade = smoothstep(fog_start + edge, fog_end + edge, distance_to_camera);

	// Licht wirkt auf ALBEDO, das Papier kommt über EMISSION dazu:
	// Ergebnis = beleuchtetes Gelände · (1 − fade) + Papier · fade.
	ALBEDO = pigment * (1.0 - fade);
	EMISSION = paper * fade;
	ROUGHNESS = 1.0;
}

void light() {
	float s = clamp(watercolor_strength, 0.0, 1.0);
	float n_dot_l = dot(NORMAL, LIGHT);
	// Normales Licht (Lambert) und die weiche Aquarell-Stufe.
	float lambert = clamp(n_dot_l, 0.0, 1.0);
	float washed = smoothstep(-0.1, 0.35, n_dot_l) * 0.85 + lambert * 0.15;
	float lit = mix(lambert, washed, s) * ATTENUATION;
	// LIGHT_COLOR enthält in Godot 4 den Faktor PI.
	vec3 light_color = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += light_color * lit;
	// Kühle Schatten: Wo kein direktes Licht hinkommt, füllt ein Indigo-Ton auf.
	DIFFUSE_LIGHT += light_color * shadow_tint * (1.0 - lit) * shadow_fill * s;
}
