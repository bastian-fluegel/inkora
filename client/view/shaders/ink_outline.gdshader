// Tusche-Kontur (M3). Als eigener MeshInstance3D mit demselben Mesh und
// cast_shadow = aus verwenden, nicht als next_pass: Im Schattendurchgang
// würde die Hülle sonst für die Schattenkamera aufgebläht und Flecken werfen.
//
// Technik „umgedrehte Hülle“: Das Modell wird entlang seiner Normalen etwas
// aufgebläht und nur von hinten gezeichnet. Wo das Modell vor dem Himmel oder
// vor weiter entferntem Gelände steht, schaut die Hülle als Linie hervor.
// Keine Bildschirm-Effekte, läuft auf Compatibility (ADR-003).
//
// Die Linie ist im Bild ungefähr gleich breit, egal wie weit weg (width_px),
// und schwankt leicht, damit sie gezeichnet statt gerechnet wirkt. Mit der
// Entfernung läuft sie wie alles andere ins Papier aus. Bei Stil-Stärke 0
// verschwindet sie.

shader_type spatial;
render_mode unshaded, cull_front, fog_disabled;

#include "res://client/view/shaders/watercolor_common.gdshaderinc"

uniform float width_px = 1.6;          // Linienbreite in Pixeln, bezogen auf 1080 Pixel Bildhöhe
uniform float wobble = 0.55;           // wie stark die Breite schwankt (0–1)
uniform float wobble_scale = 0.35;     // wie schnell sie schwankt (1/m)
uniform float thin_start = 20.0;       // ab hier wird die Linie dünner und blasser (m)
uniform float thin_end = 90.0;         // hier ist sie am dünnsten und blassesten (m)

const float REFERENCE_HEIGHT = 1080.0;
// 1 / tan(Bildwinkel / 2) für die Kamera mit 75° (first_person_player.tscn).
const float FOCAL = 1.303;

// Wind (M6): dieselben Werte wie im Material des Modells setzen.
uniform float sway = 0.0;
uniform float ground_offset = 0.0;

varying vec3 world_position;

void vertex() {
	float s = wc_strength();
	if (sway > 0.0) {
		vec3 offset = wc_wind(MODEL_MATRIX[3].xyz, ground_offset + VERTEX.y, sway, TIME);
		VERTEX += wc_world_to_local(MODEL_MATRIX, offset);
	}
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float distance_to_camera = max(length(world_position - CAMERA_POSITION_WORLD), 0.05);
	// Meter pro Pixel in dieser Entfernung, bezogen auf 1080 Pixel Bildhöhe.
	// Absichtlich ohne VIEWPORT_SIZE, MODELVIEW_MATRIX und PROJECTION_MATRIX:
	// Die lieferten im Vertex-Shader unter Compatibility (Godot 4.7) keine
	// brauchbaren Werte. Entfernung über die Kameraposition, Brennweite aus dem
	// festen Bildwinkel der Kamera.
	float meters_per_pixel = 2.0 * distance_to_camera / (REFERENCE_HEIGHT * FOCAL);
	float wobble_factor = 1.0 + wobble * (wc_noise(world_position.xz * wobble_scale + world_position.y * 0.3) - 0.5) * 2.0;
	// Nach hinten leichter, wie in einer Zeichnung: dünner mit der Entfernung.
	float thinning = 1.0 - 0.65 * smoothstep(thin_start, thin_end, distance_to_camera);
	VERTEX += NORMAL * width_px * meters_per_pixel * wobble_factor * thinning * s;
}

void fragment() {
	float s = wc_strength();
	if (s < 0.01) {
		discard;   // ohne Stil keine Linie (sonst flimmert die Hülle auf dem Modell)
	}
	float fade = wc_paper_fade(world_position, CAMERA_POSITION_WORLD, s);
	// Linien werden früher blass als das Gelände, damit die Ferne ruhig bleibt.
	float distance_to_camera = length(world_position - CAMERA_POSITION_WORLD);
	float pale = 0.75 * smoothstep(thin_start, thin_end, distance_to_camera);
	ALBEDO = mix(wc_ink(), wc_paper_lit(), max(fade, pale));
}
