// Aquarell-Material für Gegenstände (M3): Äpfel, später Pflanzen, Steine.
// Gleiches Licht, gleiches Papierkorn und gleicher Nebel wie das Gelände
// (watercolor_common.gdshaderinc), damit nichts wie ein Fremdkörper wirkt.
// Für die Kontur einen zweiten MeshInstance3D mit ink_outline.gdshader und
// cast_shadow = aus daneben setzen (siehe packs/inkora/visuals/apple.tscn).
//
// Packs dürfen dieses Material für ihre Grafiken nutzen (Stil-Baukasten).

shader_type spatial;
render_mode specular_disabled, fog_disabled;

#include "res://client/view/shaders/watercolor_common.gdshaderinc"

uniform vec3 albedo_color : source_color = vec3(0.71, 0.32, 0.23);
uniform vec3 shadow_tint : source_color = vec3(0.247, 0.373, 0.541);   // #3f5f8a
uniform float wash = 0.2;                  // Lasur: wie viel Papier durch die Farbe scheint
uniform float pigment_scale = 9.0;         // Pigmentflecken auf dem Gegenstand (1/m)
uniform float pigment_strength = 0.3;
uniform float grain_strength = 0.06;
uniform float shadow_fill = 0.5;
// Wind (M6): 0 = starr (Äpfel, Felsen). ground_offset = wie hoch der
// Ursprung dieses Meshs über dem Boden liegt (z. B. Kronenmitte 4,3 m).
uniform float sway = 0.0;
uniform float ground_offset = 0.0;

varying vec3 world_position;
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
	if (sway > 0.0) {
		vec3 offset = wc_wind(MODEL_MATRIX[3].xyz, ground_offset + VERTEX.y, sway, TIME);
		VERTEX += wc_world_to_local(MODEL_MATRIX, offset);
	}
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float s = wc_strength();
	vec3 paper = wc_paper();
	vec3 base = mix(albedo_color, paper, wash * s);
	// Flecken am Gegenstand selbst festmachen, damit sie beim Gehen nicht wandern.
	float blot = wc_fbm(local_position.xy * pigment_scale + local_position.z * 3.1);
	vec3 pigment = base * mix(1.0, 0.75 + 0.55 * blot, pigment_strength * s);
	pigment *= wc_grain(FRAGCOORD.xy, grain_strength, s);

	float fade = wc_paper_fade(world_position, CAMERA_POSITION_WORLD, s);
	ALBEDO = pigment * (1.0 - fade);
	EMISSION = wc_paper_lit() * fade;
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += wc_light(NORMAL, LIGHT, ATTENUATION, LIGHT_COLOR, shadow_tint, shadow_fill, wc_strength());
}
