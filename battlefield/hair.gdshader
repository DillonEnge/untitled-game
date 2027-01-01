shader_type spatial;
// The hair and the brows of head.glb. Its locks are modelled and its paint is baked into the vertices, so only the fine strands are added here.
render_mode shadows_disabled, fog_disabled;
#include "res://battlefield/noise.gdshaderinc"
varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec4 strand = grain(spot * vec3(2.4, 2.4, 0.35));
	ALBEDO = COLOR.rgb * (0.85 + 0.3 * strand.x);
	ROUGHNESS = 0.5;
	SPECULAR = 0.45;
}
