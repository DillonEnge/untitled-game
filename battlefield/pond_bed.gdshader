shader_type spatial;
// The bowl of a pond: banks of wet mud and stones. sky_view.gd gives each point its way out from the middle in UV.x, 1 at the edge.
render_mode specular_disabled;

uniform vec3 mud : source_color = vec3(0.27, 0.21, 0.15);
// The part of the way out that the water reaches now.
uniform float filled = 0.9;
varying vec3 at;

float chance(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 17.0);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 grid = at.xz / 0.8;
	vec2 cut = fract(grid);
	float clod = chance(floor(grid) + 600.0 + (cut.x > cut.y ? 57.0 : 0.0));
	float close = 1.0 - smoothstep(0.3, 1.0, max(fwidth(grid.x), fwidth(grid.y)));
	vec3 color = mix(mud, vec3(0.36, 0.33, 0.29), step(0.93, clod) * close) * mix(1.0, 0.7 + 0.6 * clod, close);
	// Darkest at the water.
	ALBEDO = color * mix(0.45, 0.95, smoothstep(0.0, 0.16, UV.x - filled));
	ROUGHNESS = 1.0;
}
