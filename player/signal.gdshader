shader_type canvas_item;

// The view from a soldier whose signal is going. The colors drain first, then static comes in and the edges go dark.
// lost is 0 for a full signal and 1 for none.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float lost = 0.0;
// Changes a few times a second, and the static with it.
uniform float beat = 0.0;

float chance(vec2 at) {
	vec3 p = fract(vec3(at.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec2 at = SCREEN_UV;
	// Late on, some rows slip to the side.
	float row = chance(vec2(floor(at.y * 60.0), beat));
	at.x += (row - 0.9) * 0.4 * step(0.9, row) * smoothstep(0.5, 1.0, lost);
	vec3 color = textureLod(screen, at, 0.0).rgb;
	color = mix(color, vec3(dot(color, vec3(0.3, 0.59, 0.11))), smoothstep(0.05, 0.7, lost));
	float grain = chance(floor(FRAGCOORD.xy * 0.5) + vec2(beat * 17.0, beat * 31.0));
	color = mix(color, vec3(grain * 0.5), smoothstep(0.3, 1.0, lost) * 0.8);
	float rim = smoothstep(0.75 - 0.6 * lost, 1.15 - 0.4 * lost, length(SCREEN_UV - 0.5) * 1.5);
	COLOR = vec4(color * (1.0 - rim * smoothstep(0.2, 0.9, lost)), 1.0);
}
