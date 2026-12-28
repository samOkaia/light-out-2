shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "lamp_vars.gdshaderinc"
varying vec3 vp;
void vertex() { vp = VERTEX; }
float cracks(vec2 p) {
	float a = 9.0, b = 9.0; vec2 i = floor(p);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 c = i + vec2(float(x), float(y)); vec2 h = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5); float d = distance(p, c + h); if (d < a) { b = a; a = d; } else b = min(b, d); }
	return b - a;
}
void fragment() {
	float f = abs(dot(normalize(NORMAL), VIEW)); float a = atan(vp.z, vp.x);
	float core = smoothstep(1.02 - on * 1.05, 1.18 - on * 0.95, f) * smoothstep(0.0, 0.10, on);                        // the glow shrinks from the edge to the middle
	float glint = smoothstep(0.80, 0.88, sin(a * 2.0 + 1.1) * smoothstep(-0.50, -0.36, vp.y));
	vec3 c = mix(vec3(0.16, 0.21, 0.32), vec3(0.55, 0.66, 0.86), max(pow(1.0 - f, 2.5), glint * 0.8)); float al = 0.16 + 0.55 * pow(1.0 - f, 2.0) + glint * 0.4;
	float k = cracks(vec2(a * 1.4 + vp.y * 3.0, vp.y * 9.0)); float ln = (1.0 - smoothstep(0.02, 0.07, k)) * crack; c = mix(c, vec3(0.72, 0.80, 0.95), ln); al = max(al, ln * 0.85);
	float s = soot * (0.93 + 0.05 * sin(vp.y * 60.0 + a * 3.0)); c = mix(c, vec3(0.020, 0.018, 0.024) + pow(1.0 - f, 3.0) * vec3(0.10, 0.13, 0.2), clamp(s, 0.0, 1.0)); al = mix(al, 0.93, soot);
	c = mix(c, hot(heat) * (1.0 - ln * 0.75), core); al = mix(al, 0.96, core);
	ALBEDO = c; ALPHA = clamp(al, 0.0, 1.0);
}
