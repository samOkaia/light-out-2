shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
uniform vec3 eye;
varying float a;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float h = fract(o.x * 7.13 + o.z * 3.77);
	vec3 box = vec3(18.0, 11.0, 18.0); vec3 p = o; p.y -= TIME * (11.0 + h * 4.0); p.x += TIME * 1.1;
	p = eye + mod(p - eye, box) - box * vec3(0.5, 0.42, 0.5);
	vec3 up = normalize(vec3(-0.09, 1.0, 0.0)); vec3 side = normalize(cross(up, eye - p)); float d = distance(p, eye);
	float px = d * 0.0011; float w = max(0.0045, px);
	vec3 v = p + side * VERTEX.x * w + up * VERTEX.y * (0.42 + h * 0.25);
	a = (0.0045 / w) * smoothstep(0.7, 2.0, d) * (1.0 - smoothstep(6.0, 9.0, d)) * step(0.05, v.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v, 1.0);
}
void fragment() { ALBEDO = vec3(0.42, 0.55, 0.95) * a * 0.34; }
