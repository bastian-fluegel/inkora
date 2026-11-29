// Aquarell-Material für das Gelände (M3, ADR-003: alles im Material, keine
// Bildschirm-Effekte). Lesbarkeit vor Kunst: Die Form des Geländes bleibt
// klar, der Stil liegt darüber.
//
// Bausteine:
//  - Lasur: Das Papier scheint durch die Farbe.
//  - Pigmentflecken: großflächiges Rauschen lässt die Farbe dichter und
//    lichter werden, wie Pigment, das sich im Wasser sammelt.
//  - Ausgesparte Papierstellen: an manchen Stellen bleibt das Papier frei.
//  - Papierkorn, weiche Lichtkante, kühle Schatten, Nebel ins Papier:
//    aus watercolor_common.gdshaderinc, für alles im Tal gleich.
// Die Tusche-Kontur kommt als zweiter Durchgang (ink_outline.gdshader).

shader_type spatial;
render_mode specular_disabled, fog_disabled;

#include "res://client/view/shaders/watercolor_common.gdshaderinc"

uniform vec3 shadow_tint : source_color = vec3(0.247, 0.373, 0.541);   // #3f5f8a
uniform float wash = 0.4;                  // Lasur: wie viel Papier durch die Farbe scheint
uniform float pigment_scale = 0.045;       // Größe der Pigmentflecken (1/m)
uniform float pigment_strength = 0.35;     // wie stark sie die Farbe verändern
uniform float reserve_amount = 0.4;        // wie deutlich Papierstellen frei bleiben
uniform float grain_strength = 0.07;       // Papierkorn
uniform float shadow_fill = 0.62;          // wie hell und kühl die Schatten sind

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float s = wc_strength();
	vec3 paper = wc_paper();
	// Die Geländefarben kommen als sRGB-Vertexfarben (Palette aus CLAUDE.md).
	vec3 base = mix(wc_srgb_to_linear(COLOR.rgb), paper, wash * s);

	float blot = wc_fbm(world_position.xz * pigment_scale);
	vec3 pigment = base * mix(1.0, 0.72 + 0.6 * blot, pigment_strength * s);

	float reserve = smoothstep(0.68, 0.8, wc_fbm(world_position.xz * 0.16 + vec2(31.0, 7.0)));
	pigment = mix(pigment, paper, reserve * reserve_amount * s);
	pigment *= wc_grain(FRAGCOORD.xy, grain_strength, s);

	// Licht wirkt auf ALBEDO, das Papier kommt über EMISSION dazu:
	// Ergebnis = beleuchtetes Gelände · (1 − fade) + Papier · fade.
	float fade = wc_paper_fade(world_position, CAMERA_POSITION_WORLD, s);
	ALBEDO = pigment * (1.0 - fade);
	EMISSION = wc_paper_lit() * fade;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += wc_light(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, shadow_tint, shadow_fill, wc_strength());
}
