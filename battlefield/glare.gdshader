shader_type spatial;
// The glare round the lamp, on a square that always faces the camera, and the beam under it, on a cone.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 tint = vec3(1.0);
uniform float force = 1.0;
uniform bool beam = false;
// Down the beam from 0 at the lamp to 1, and how squarely its side faces the camera.
varying float along;
varying vec3 side;
varying vec3 spot;

void vertex() {
	along = 0.5 - VERTEX.y / 250.0;
	side = MODEL_NORMAL_MATRIX * NORMAL;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (!beam) {
		// Drawn a little nearer than the lamp, so its reflector does not cut the glare in half.
		vec4 middle = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
		middle.xyz -= normalize(middle.xyz) * min(30.0, length(middle.xyz) * 0.5);
		POSITION = PROJECTION_MATRIX * (middle + vec4(VERTEX.xy, 0.0, 0.0));
	}
}

void fragment() {
	float bright;
	if (beam) {
		// Strongest at the lamp and through the middle, and gone before the far end.
		float left = 1.0 - along;
		bright = 0.12 * left * left * pow(abs(dot(normalize(side), normalize(CAMERA_POSITION_WORLD - spot))), 2.0);
	} else {
		float far = length(UV - 0.5) * 2.0;
		float edge = max(0.0, 1.0 - far);
		bright = 3.0 * exp(-far * far * 220.0) + 0.7 * exp(-far * 5.0) * edge + 0.1 * edge * edge;
	}
	ALBEDO = mix(tint, vec3(1.0), clamp(bright - 0.6, 0.0, 1.0)) * bright * force;
}
