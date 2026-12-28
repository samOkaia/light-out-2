shader_type spatial;
render_mode unshaded;
#include "lamp_vars.gdshaderinc"
uniform float wire = 0.0;      // 1: the filament, 0: the white enamel inside the hood
varying vec3 vp;
void vertex() { vp = VERTEX; }
void fragment() {
	if (wire > 0.5) { float mid = 1.0 - smoothstep(0.03, 0.10, distance(vp, vec3(0.0, -0.425, 0.0))); ALBEDO = vec3(0.03, 0.03, 0.035) + hot(heat * mix(0.55, 1.0, mid)) * 1.6; }
	else {
		// the enamel shows the bulb: brightest close to it. The light draws back from the rim inward.
		float r = length(vp.xz); float a = atan(vp.z, vp.x); float ed = mix(0.10, 0.46, clamp(on, 0.0, 1.0)); float w = 0.030 + 0.03 * on;
		float g = (1.0 - smoothstep(ed - w, ed + w, r)) * smoothstep(0.0, 0.12, on); g *= mix(1.15, 0.62, smoothstep(0.10, 0.36, r)); g = floor(g * 5.0 + 0.5) / 5.0 * 0.5 + g * 0.5;
		float worn = smoothstep(0.35, 0.9, sin(a * 7.0 + r * 40.0) * sin(a * 3.0 + 1.0) * sin(r * 61.0 + a * 2.0) + 0.25); float rib = 0.86 + 0.14 * smoothstep(-0.6, 0.6, sin(a * 20.0));
		vec3 cold = mix(vec3(0.026, 0.036, 0.062), vec3(0.016, 0.013, 0.014), worn) * (0.55 + 0.45 * COLOR.r) * rib; cold *= 1.0 - soot * 0.65;
		ALBEDO = cold + hot(heat) * vec3(0.92, 0.66, 0.40) * g * rib * (1.0 - worn * 0.35);
	}
}
