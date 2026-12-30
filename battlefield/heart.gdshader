shader_type spatial;
// The hearts, which stand on the battlefield and in its haze.
render_mode shadows_disabled;
#include "res://battlefield/flesh.gdshaderinc"
// How far the lower chambers (x) and the upper ones (y) are pressed together. See BoardView.squeeze().
uniform vec2 squeeze = vec2(0.0);

// The heart pumps: the upper chambers press, then the lower ones wring themselves toward their top, and a bulge runs up the vessels.
// It moves each point by its place alone, so all parts of heart.sculta stay joined.
void vertex() {
	vec3 p = VERTEX;
	float low = 1.0 - smoothstep(13.0, 18.0, p.y);
	float upper = smoothstep(14.0, 17.0, p.y) * (1.0 - smoothstep(20.0, 23.0, p.y));
	float wring = 0.2 * squeeze.x * low * clamp((17.0 - p.y) / 15.0, 0.0, 1.0);
	p.xz = mat2(vec2(cos(wring), sin(wring)), vec2(-sin(wring), cos(wring))) * p.xz;
	p.xz *= 1.0 - 0.17 * squeeze.x * low - 0.12 * squeeze.y * upper;
	p.y += (17.0 - p.y) * 0.1 * squeeze.x * low;
	p.xz *= 1.0 + 0.07 * squeeze.x * smoothstep(20.0, 24.0, p.y) * (1.0 - smoothstep(26.0, 31.0, p.y));
	VERTEX = p;
}
