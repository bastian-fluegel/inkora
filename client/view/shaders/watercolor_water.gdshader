// Aquarell-Material für den Teich (ADR-013): eine Lasur in Indigo, in der
// Pigmentflecken langsam treiben, dazu ein paar feine Tusche-Kräusel.
// Keine Spiegelung, kein Bildschirm-Effekt (ADR-003). Bei watercolor_strength 0
// bleibt eine schlichte, ruhige blaugraue Fläche.

shader_type spatial;
render_mode specular_disabled, fog_disabled, cull_disabled;

#include "res://client/view/shaders/watercolor_common.gdshaderinc"

uniform vec3 water_color : source_color = vec3(0.247, 0.373, 0.541);   // Indigo #3f5f8a
uniform vec3 shallow_color : source_color = vec3(0.49, 0.62, 0.66);
uniform vec3 shadow_tint : source_color = vec3(0.247, 0.373, 0.541);
uniform vec2 pond_center = vec2(-22.0, -30.0);
uniform float pond_radius = 15.0;
uniform float wash = 0.22;              // wie viel Papier durch die Lasur scheint
uniform float pigment_scale = 0.18;     // treibende Flecken (1/m)
uniform float drift_speed = 0.12;       // Meter pro Sekunde, mit dem Wind
uniform float ripple_strength = 0.35;   // feine Tusche-Kräusel

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	if (distance(p, pond_center) > pond_radius) {
		discard;  // außerhalb der Mulde liegt ohnehin Gelände darüber
	}
	float s = wc_strength();
	vec3 paper = wc_paper();
	// Zur Mitte hin dunkler: die Tiefe ahnt man nur.
	float depth_hint = 1.0 - smoothstep(0.0, pond_radius, distance(p, pond_center));
	vec3 base = mix(shallow_color, water_color, 0.35 + 0.65 * depth_hint);
	base = mix(base, paper, wash * s);

	// Pigment treibt langsam mit dem Wind; zwei Lagen gegeneinander.
	float t = TIME * drift_speed * (0.4 + wind_strength) * s;
	float blot_a = wc_fbm(p * pigment_scale + vec2(t, t * 0.6));
	float blot_b = wc_fbm(p * pigment_scale * 1.7 - vec2(t * 0.7, -t * 0.4) + 11.3);
	float blot = mix(blot_a, blot_b, 0.5);
	vec3 pigment = base * mix(1.0, 0.72 + 0.6 * blot, 0.45 * s);

	// Kräusel: schmale Linien entlang der Höhenlinien des Rauschens.
	float field = wc_fbm(p * 0.55 + vec2(t * 1.6, -t));
	float line = smoothstep(0.455, 0.49, abs(fract(field * 5.0) - 0.5));
	pigment = mix(pigment, wc_ink(), line * ripple_strength * s * 0.5);
	// Helle ausgesparte Stellen, wie stehen gelassenes Papier auf dem Wasser.
	float spare = smoothstep(0.68, 0.78, blot_b);
	pigment = mix(pigment, paper, spare * 0.55 * s);
	pigment *= wc_grain(FRAGCOORD.xy, 0.05, s);

	float fade = wc_paper_fade(world_position, CAMERA_POSITION_WORLD, s);
	ALBEDO = pigment * (1.0 - fade);
	EMISSION = wc_paper_lit() * fade;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += wc_light(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, shadow_tint, 0.7, wc_strength());
}
