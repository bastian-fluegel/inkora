// Warme, bräunliche Abdunklung an den Bildrändern wie in Tuschtal
// (box-shadow inset … rgba(120,92,55,.32)). Kein Weichzeichner, nur eine
// halbdurchsichtige Fläche über dem Bild. Folgt der Stil-Stärke.

shader_type canvas_item;

global uniform float watercolor_strength;

uniform vec4 tint : source_color = vec4(0.47, 0.36, 0.22, 0.34);
uniform float inner = 0.42;   // ab hier beginnt die Abdunklung (Abstand zur Mitte)
uniform float outer = 0.78;   // hier ist sie voll

void fragment() {
	vec2 offset = (UV - vec2(0.5)) * vec2(1.0, 0.85);
	float edge = smoothstep(inner, outer, length(offset) * 1.4);
	COLOR = vec4(tint.rgb, tint.a * edge * clamp(watercolor_strength, 0.0, 1.0));
}
