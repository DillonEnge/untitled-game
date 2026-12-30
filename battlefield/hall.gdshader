shader_type spatial;
// The match hall with its lights down. What light it has is fixed, a little stronger round the table than at the seats, and
// the lamp over the table spills some on what is near. It costs no light source.
render_mode unshaded, fog_disabled;

uniform vec3 paint : source_color = vec3(0.5);
uniform float glow = 0.0;
// 1 for flags and banners, whose folds would hardly show in so little light.
uniform float cloth = 0.0;
// Where the lamp is, and how bright in w.
uniform vec4 lamp = vec4(0.0);
uniform vec3 lamp_color = vec3(1.0);
varying vec3 normal_at;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_at = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(normal_at);
	float key = 0.5 + 0.35 * n.y + 0.15 * abs(n.z);
	float pool = mix(0.34, 0.7, 1.0 - smoothstep(400.0, 1900.0, length(at.xz)));
	vec3 to = lamp.xyz - at;
	float spill = lamp.w * (0.25 + 0.75 * max(dot(n, normalize(to)), 0.0)) / (1.0 + dot(to, to) / 160000.0);
	key *= 1.0 + cloth * 0.8 * dot(n, vec3(0.75, 0.35, 0.56));
	vec3 light = key * pool * vec3(0.9, 0.92, 1.0) + spill * lamp_color;
	ALBEDO = paint * COLOR.rgb * mix(light, vec3(1.5), glow);
}
