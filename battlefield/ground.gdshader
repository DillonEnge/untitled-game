shader_type spatial;
// Trampled grass and mud in low poly facets, burned where war_view.gd says. The facets are STEP meters wide, so distance and speed still read from the table and on foot.
render_mode specular_disabled;

const float STEP = 4.0;
uniform vec3 mud : source_color = vec3(0.27, 0.21, 0.15);
uniform vec3 grass : source_color = vec3(0.23, 0.28, 0.13);
uniform vec3 straw : source_color = vec3(0.35, 0.35, 0.17);
uniform vec3 burnt : source_color = vec3(0.085, 0.07, 0.06);
// Red is how green the ground is, green is how burned, and blue is where a trench may be.
uniform sampler2D ground_map : filter_linear, repeat_disable;
const vec2 TABLE = vec2(540.0, 288.0);
// Where fires stand, on the ground.
uniform vec2 fires[24];
// 1 in the dark, when their light reaches farther.
uniform float night = 0.0;
// The clouds, as air_view.gd draws them, and the lamp or the moon that throws their shadows.
uniform sampler2D air_new : filter_linear, repeat_disable;
uniform vec3 lamp = vec3(0.0, 360.0, 0.0);
uniform float cloud_shade = 0.0;
// The winding river, as in Rules.river_x, and half its width. river_view.gd draws its bed in the gap left here.
uniform vec4 bends = vec4(0.0);
uniform float river = 4.0;
// The middle of each dug trench and which way it runs. trench.sculta fills the opening left here.
uniform vec4 pits[64];
uniform int pit_count = 0;
varying vec3 at;
varying float top;

float chance(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 17.0);
}

float patches(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(chance(cell), chance(cell + vec2(1.0, 0.0)), f.x), mix(chance(cell + vec2(0.0, 1.0)), chance(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	top = NORMAL.y;
}

// One shade for each half of each square, which splits along either diagonal.
float facets(vec2 grid) {
	vec2 cell = floor(grid) + 600.0;
	vec2 inside = fract(grid);
	bool far_half = chance(cell + 7.0) > 0.5 ? inside.x + inside.y > 1.0 : inside.x > inside.y;
	return chance(cell + (far_half ? 57.0 : 0.0));
}

void fragment() {
	float off = at.x - bends.x * sin(at.z * bends.y) - bends.z * sin(at.z * bends.w);
	if (top > 0.5 && abs(off) < river + 0.1) {
		discard;
	}
	if (top > 0.5 && texture(ground_map, at.xz / TABLE + 0.5).b > 0.01) {
		for (int i = 0; i < pit_count; i++) {
			vec2 off = at.xz - pits[i].xy;
			vec2 side = abs(vec2(dot(off, pits[i].zw), off.y * pits[i].z - off.x * pits[i].w));
			if (side.x < 5.1 && side.y < 1.35) {
				discard;
			}
		}
	}
	// The last meters lean toward the river, so the light of the lamp tells one bank from the other.
	float lean = top > 0.5 ? 1.0 - smoothstep(river + 0.5, river + 6.0, abs(off)) : 0.0;
	if (lean > 0.0) {
		NORMAL = normalize((VIEW_MATRIX * vec4(-sign(off) * lean * 0.6, 1.0, 0.0, 0.0)).xyz);
	}
	vec2 grid = at.xz / STEP;
	// Too small to see far off, where facets would only shimmer.
	float near = 1.0 - smoothstep(0.3, 1.0, max(fwidth(grid.x), fwidth(grid.y)));
	float facet = facets(grid);
	// Clods underfoot.
	float clod = facets(grid * 5.0);
	float close = 1.0 - smoothstep(0.05, 0.2, max(fwidth(grid.x), fwidth(grid.y)));
	// One mix of colors for each facet, but a burn keeps its round edge.
	vec2 middle = (floor(grid) + 0.5) * STEP;
	float green = texture(ground_map, middle / TABLE + 0.5).r + (facet - 0.5) * 0.35;
	float burn = texture(ground_map, at.xz / TABLE + 0.5).g;
	vec3 color = mix(grass, straw, smoothstep(0.35, 0.8, patches(at.xz / 27.0 + 50.0)));
	color = mix(mud, color, smoothstep(0.3, 0.6, green));
	color = mix(color, burnt, burn * 0.92);
	ALBEDO = color * mix(1.0, 0.82 + 0.36 * facet, near) * mix(1.0, 0.72 + 0.56 * clod, close);
	// Where the way to the light passes the clouds.
	vec2 over = at.xz + (lamp.xz - at.xz) * 43.0 / max(lamp.y, 60.0);
	ALBEDO *= 1.0 - cloud_shade * smoothstep(0.1, 0.7, texture(air_new, over / TABLE + 0.5).r * 2.0);
	// Rain darkens the ground and stands in puddles, which dry last and shine back what light there is.
	float wet = texture(air_new, at.xz / TABLE + 0.5).a;
	ALBEDO *= mix(1.0, 0.55, smoothstep(0.05, 0.6, wet));
	float puddle = smoothstep(0.7, 0.75, patches(at.xz / 2.3 + 20.0) * 0.6 + patches(at.xz / 9.0) * 0.4 + 0.07 * wet) * smoothstep(0.25, 0.6, wet);
	ALBEDO = mix(ALBEDO, vec3(0.13, 0.17, 0.21), puddle * 0.8);
	// Damp and stained by the oil.
	ALBEDO *= mix(1.0, 0.6, lean * lean);
	ROUGHNESS = 1.0;
	float heat = 0.0;
	for (int i = 0; i < 24; i++) {
		vec2 off = at.xz - fires[i];
		heat += exp(-dot(off, off) / mix(26.0, 70.0, night));
	}
	EMISSION = vec3(0.9, 0.3, 0.07) * min(heat, 1.0) * (0.35 + 0.2 * facet) * mix(1.0, 1.2, night);
}
