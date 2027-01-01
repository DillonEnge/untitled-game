shader_type spatial;
// The bowl of a pond: banks of wet mud and stones. sky_view.gd gives each point its way out from the middle in UV.x, 1 at the edge.
render_mode specular_disabled;

uniform vec3 mud : source_color = vec3(0.27, 0.21, 0.15);
// The part of the way out that the water reaches now.
uniform float filled = 0.9;
varying vec3 at;
#include "res://battlefield/noise.gdshaderinc"

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float close = 1.0 - smoothstep(0.1, 0.5, fwidth(at.x) + fwidth(at.z));
	vec4 lump = grain(at * 1.7);
	vec2 stone = stones(at.xz * 2.1);
	// Only some of the stones lie bare. Mud covers the rest.
	float bare = smoothstep(0.45, 0.6, lump.x + 0.35 * (stone.y - 0.5)) * stone.x;
	vec3 color = mud * (0.6 + 0.7 * lump.x);
	color = mix(color, mix(vec3(0.3, 0.27, 0.23), vec3(0.42, 0.4, 0.37), stone.y) * (0.55 + 0.45 * stone.x), bare * close);
	NORMAL = normalize(NORMAL - 0.22 * close * (VIEW_MATRIX * vec4(lump.yzw, 0.0)).xyz);
	// Darkest at the water.
	ALBEDO = color * mix(0.45, 0.95, smoothstep(0.0, 0.16, UV.x - filled));
	ROUGHNESS = 1.0;
}
