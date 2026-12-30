shader_type spatial;
// Shade where things meet: under a hull, along a wall, in a trench. It is one square over the whole picture, drawn after
// everything solid and before glass, smoke and cloud, so it never shows what a cloud hides.
// Godot's own version works for near things only, and would show through the clouds.
render_mode unshaded, blend_mul, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
const int LOOKS = 14;
const float FORCE = 3.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

vec3 place(vec2 uv, mat4 back) {
	vec4 at = back * vec4(vec3(uv, texture(depth_tex, uv).r) * 2.0 - 1.0, 1.0);
	return at.xyz / at.w;
}

void fragment() {
	vec3 at = place(SCREEN_UV, INV_PROJECTION_MATRIX);
	float far = -at.z;
	// Everything is flat facets, so the slope of the surface is the slope of the depth. The nearer neighbor on each side is on the same one.
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 r = place(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - at;
	vec3 l = at - place(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 u = place(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX) - at;
	vec3 d = at - place(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	vec3 up = normalize(cross(abs(r.z) < abs(l.z) ? r : l, abs(u.z) < abs(d.z) ? u : d));
	up *= sign(dot(up, -at));
	// How far a corner reaches, in meters: more from the table, or nobody there would see it.
	float reach = clamp(far * 0.04, 0.8, 9.0);
	vec2 wide = reach / far * 0.5 * vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]);
	float turn = 6.283 * fract(52.9829 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584))));
	float shut = 0.0;
	for (int i = 0; i < LOOKS; i++) {
		float along = (float(i) + 0.5) / float(LOOKS);
		float angle = turn + float(i) * 2.4;
		vec3 off = place(SCREEN_UV + vec2(cos(angle), sin(angle)) * along * wide, INV_PROJECTION_MATRIX) - at;
		float away = length(off);
		shut += max(0.0, dot(off, up) / max(away, 0.001) - 0.22) * (1.0 - smoothstep(reach * 0.5, reach * 1.6, away));
	}
	float open = clamp(1.0 - FORCE * shut / float(LOOKS), 0.25, 1.0);
	// The hall is dark already.
	ALBEDO = vec3(mix(open, 1.0, smoothstep(500.0, 900.0, far)));
}
